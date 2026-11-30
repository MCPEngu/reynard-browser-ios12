//
//  AddonRuntimeCommands.swift
//  Reynard
//
//  Created by Minh Ton on 17/6/26.
//

import Foundation

public extension AddonRuntime {
    func ensureBuiltIn(location: String, id: String) async throws -> Addon {
        let response = try await GeckoEventDispatcherWrapper.runtimeInstance.query(
            type: "GeckoView:WebExtension:EnsureBuiltIn",
            message: [
                "locationUri": location,
                "webExtensionId": id,
            ]
        )
        guard let payload = response as? [String: Any?],
              let addonPayload = payload["extension"] as? [String: Any?] else {
            throw GeckoHandlerError("Invalid built-in extension response")
        }
        return Addon(dictionary: addonPayload)
    }
    
    func list() async throws -> [Addon] {
        let response = try await GeckoEventDispatcherWrapper.runtimeInstance.query(type: "GeckoView:WebExtension:List")
        guard let payload = response as? [String: Any?] else {
            return Array(addonsByID.values)
        }
        
        let entries = payload["extensions"] as? [[String: Any?]] ?? []
        let listedAddonIDs = Set(entries.compactMap { $0["webExtensionId"] as? String })
        let staleAddonIDs = addonsByID.keys.filter { !listedAddonIDs.contains($0) }
        let removedAddons = staleAddonIDs.compactMap { removeAddon(byID: $0) }
        entries.forEach { _ = upsertAddon(from: $0) }
        removedAddons.forEach { notifyAddonDidUpdate($0) }
        return installedAddons
    }
    
    func cachedAddon(byID id: String) -> Addon? {
        return addonsByID[id]
    }
    
    func addon(byID id: String, forceRefresh: Bool = false) async throws -> Addon? {
        if !forceRefresh, let cached = addonsByID[id] {
            return cached
        }
        
        do {
            let response = try await GeckoEventDispatcherWrapper.runtimeInstance.query(
                type: "GeckoView:WebExtension:Get",
                message: ["extensionId": id]
            )
            if let payload = response as? [String: Any?],
               let addonPayload = payload["extension"] as? [String: Any?] {
                return upsertAddon(from: addonPayload)
            }
            NSLog("[REYNARD_DEBUG] AddonRuntime.addon(byID:%@) Get returned empty/invalid payload, falling back to list()", id)
        } catch {
            NSLog("[REYNARD_DEBUG] AddonRuntime.addon(byID:%@) Get failed (%@), falling back to list()", id, "\(error)")
        }
        
        do {
            let listed = try await list()
            return listed.first(where: { $0.id == id }) ?? addonsByID[id]
        } catch {
            NSLog("[REYNARD_DEBUG] AddonRuntime.addon(byID:%@) list() fallback failed: %@", id, "\(error)")
            if let cached = addonsByID[id] {
                return cached
            }
            throw error
        }
    }
    
    func install(url: String, installMethod: AddonInstallMethod? = nil) async throws -> Addon {
        installCounter += 1
        let response = try await GeckoEventDispatcherWrapper.runtimeInstance.query(
            type: "GeckoView:WebExtension:Install",
            message: [
                "locationUri": url,
                "installId": "reynard-\(installCounter)",
                "installMethod": installMethod?.rawValue as Any,
            ]
        )
        guard let payload = response as? [String: Any?],
              let addonPayload = payload["extension"] as? [String: Any?] else {
            throw GeckoHandlerError("Invalid install response")
        }
        let addon = upsertAddon(from: addonPayload)
        notifyAddonDidUpdate(addon)
        return addon
    }
    
    func enable(_ addon: Addon, source: AddonEnableSource = .user) async throws -> Addon {
        let updatedAddon = try await mutateAddon(
            type: "GeckoView:WebExtension:Enable",
            message: ["webExtensionId": addon.id, "source": source.rawValue]
        )
        notifyActionDelegateAttached(for: updatedAddon, force: true)
        return updatedAddon
    }
    
    func disable(_ addon: Addon, source: AddonEnableSource = .user) async throws -> Addon {
        let updatedAddon = try await mutateAddon(
            type: "GeckoView:WebExtension:Disable",
            message: ["webExtensionId": addon.id, "source": source.rawValue]
        )
        clearActionDelegateAttachment(for: updatedAddon.id)
        updatedAddon.browserAction = nil
        updatedAddon.pageAction = nil
        return updatedAddon
    }
    
    func setAllowedInPrivateBrowsing(_ addon: Addon, allowed: Bool) async throws -> Addon {
        try await mutateAddon(
            type: "GeckoView:WebExtension:SetPBAllowed",
            message: ["extensionId": addon.id, "allowed": allowed]
        )
    }
    
    func addOptionalPermissions(_ request: AddonPermissionChangeRequest, to addon: Addon) async throws -> Addon {
        try await mutateAddon(
            type: "GeckoView:WebExtension:AddOptionalPermissions",
            message: [
                "extensionId": addon.id,
                "permissions": request.permissions,
                "origins": request.origins,
                "dataCollectionPermissions": request.dataCollectionPermissions,
            ]
        )
    }
    
    func removeOptionalPermissions(_ request: AddonPermissionChangeRequest, from addon: Addon) async throws -> Addon {
        try await mutateAddon(
            type: "GeckoView:WebExtension:RemoveOptionalPermissions",
            message: [
                "extensionId": addon.id,
                "permissions": request.permissions,
                "origins": request.origins,
                "dataCollectionPermissions": request.dataCollectionPermissions,
            ]
        )
    }
    
    func uninstall(_ addon: Addon) async throws {
        _ = try await GeckoEventDispatcherWrapper.runtimeInstance.query(
            type: "GeckoView:WebExtension:Uninstall",
            message: ["webExtensionId": addon.id]
        )
        if let removedAddon = removeAddon(byID: addon.id) {
            notifyAddonDidUpdate(removedAddon)
        }
    }
    
    func update(_ addon: Addon) async throws -> Addon? {
        let response = try await GeckoEventDispatcherWrapper.runtimeInstance.query(
            type: "GeckoView:WebExtension:Update",
            message: ["webExtensionId": addon.id]
        )
        guard let payload = response as? [String: Any?],
              let addonPayload = payload["extension"] as? [String: Any?] else {
            return nil
        }
        let updatedAddon = upsertAddon(from: addonPayload)
        notifyAddonDidUpdate(updatedAddon)
        return updatedAddon
    }
    
    func clickAction(kind: AddonActionKind, addon: Addon) async throws -> String? {
        let event = kind == .browser ? "GeckoView:BrowserAction:Click" : "GeckoView:PageAction:Click"
        let response = try await GeckoEventDispatcherWrapper.runtimeInstance.query(
            type: event,
            message: ["extensionId": addon.id]
        )
        return response as? String
    }
}

extension AddonRuntime {
    func mutateAddon(type: String, message: [String: Any?]) async throws -> Addon {
        let targetID = (message["webExtensionId"] as? String) ?? (message["extensionId"] as? String) ?? "<unknown>"
        NSLog("[REYNARD_DEBUG] AddonRuntime.mutateAddon start type=%@ id=%@", type, targetID)
        do {
            let response = try await GeckoEventDispatcherWrapper.runtimeInstance.query(type: type, message: message)
            guard let payload = response as? [String: Any?],
                  let addonPayload = payload["extension"] as? [String: Any?] else {
                NSLog("[REYNARD_DEBUG] AddonRuntime.mutateAddon invalid response type=%@ id=%@", type, targetID)
                throw GeckoHandlerError("Invalid extension response")
            }
            let updatedAddon = upsertAddon(from: addonPayload)
            NSLog(
                "[REYNARD_DEBUG] AddonRuntime.mutateAddon success type=%@ id=%@ enabled=%d canBeEnabled=%d disabledFlags=%@",
                type,
                updatedAddon.id,
                updatedAddon.metaData.enabled ? 1 : 0,
                updatedAddon.metaData.canBeEnabled ? 1 : 0,
                updatedAddon.metaData.disabledFlags.joined(separator: ",")
            )
            notifyAddonDidUpdate(updatedAddon)
            return updatedAddon
        } catch {
            NSLog("[REYNARD_DEBUG] AddonRuntime.mutateAddon error type=%@ id=%@ error=%@", type, targetID, "\(error)")
            throw error
        }
    }
}
