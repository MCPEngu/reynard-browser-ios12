//
//  ContextMenuCoordinator.swift
//  Reynard
//
//  Created by Minh Ton on 16/6/26.
//

import GeckoView
import UIKit

protocol ContextMenuCoordinatorHost: AnyObject {
    func captureSourceTabThumbnail()
    func contextMenuOpenLink(_ url: URL, disposition: TabOpenDisposition)
    func contextMenuPresentShareSheet(items: [Any], sourceView: UIView, sourceRect: CGRect)
    func contextMenuRestoreInteraction(for session: GeckoSession)
    func contextMenuExpandToolbar()
}

final class ContextMenuCoordinator: NSObject {
    private enum UX {
        static let targetedPreviewSideLength: CGFloat = 1
    }
    
    @available(iOS 13.0, *)
    private final class MenuInteraction: UIContextMenuInteraction {
        @available(iOS 14.0, *)
        override var menuAppearance: UIContextMenuInteraction.appearance {
            if (delegate as? ContextMenuCoordinator)?.pendingContext?.allowsPreview == false {
                return .compact
            }
            
            return super.menuAppearance
        }
    }
    
    private weak var host: ContextMenuCoordinatorHost?
    private let sessionManager: SessionManager
    private unowned let contentView: ContentView
    private unowned let tabManager: TabManager
    private let tabActions: ContextMenuTabActions
    private var pendingContext: ContextMenuContext?
    private var interactionStorage: AnyObject?
    private var linkPreview: LinkPreviewViewController?
    private var isCommitting = false
    private var isPresenting = false

    @available(iOS 13.0, *)
    private var interaction: UIContextMenuInteraction? {
        get { interactionStorage as? UIContextMenuInteraction }
        set { interactionStorage = newValue }
    }
    
    init(
        host: ContextMenuCoordinatorHost,
        sessionManager: SessionManager,
        contentView: ContentView,
        tabManager: TabManager
    ) {
        self.host = host
        self.sessionManager = sessionManager
        self.contentView = contentView
        self.tabManager = tabManager
        tabActions = ContextMenuTabActions(tabManager: tabManager, sessionManager: sessionManager)
        super.init()
    }
    
    func configure() {
        guard #available(iOS 13.0, *) else {
            return
        }
        guard interaction == nil else {
            return
        }
        
        let interaction = MenuInteraction(delegate: self)
        contentView.addWebViewInteraction(interaction)
        self.interaction = interaction
    }
    
    func present(at point: CGPoint, target: ContextMenuContext.Target, allowsPreview: Bool) {
        guard #available(iOS 13.0, *) else {
            presentLegacyActionSheet(at: point, target: target, allowsPreview: allowsPreview)
            return
        }
        guard let interaction,
              let interactionView = interaction.view,
              let host,
              let window = interactionView.window else {
            return
        }
        
        let sourcePoint = allowsPreview
        ? contentView.convert(point, from: window.screen.coordinateSpace)
        : interaction.location(in: contentView)
        let context = ContextMenuContext(target: target, point: sourcePoint, allowsPreview: allowsPreview)
        closePreview()
        pendingContext = context
        isCommitting = false
        isPresenting = true
        
        let selector = NSSelectorFromString("_presentMenuAtLocation:")
        guard interaction.responds(to: selector) else {
            isPresenting = false
            pendingContext = nil
            return
        }
        
        Haptics.rigid()
        
        let location = interactionView.convert(context.point, from: contentView)
        let implementation = interaction.method(for: selector)
        typealias PresentMenu = @convention(c) (AnyObject, Selector, CGPoint) -> Void
        let presentMenu = unsafeBitCast(implementation, to: PresentMenu.self)
        presentMenu(interaction, selector, location)
        host.contextMenuExpandToolbar()
    }
    
    private func openLinkPreview(disposition: TabOpenDisposition) {
        guard let host else {
            return
        }
        
        if pendingContext?.allowsPreview != true || !Prefs.BrowsingSettings.showLinkPreviews {
            guard case .link(let url) = pendingContext?.target else {
                return
            }
            
            isCommitting = true
            host.contextMenuOpenLink(url, disposition: disposition)
            return
        }
        
        guard let preview = linkPreview else {
            return
        }
        
        isCommitting = true
        host.captureSourceTabThumbnail()
        guard let session = preview.releaseSession() else {
            isCommitting = false
            return
        }
        
        tabActions.openPreviewSession(
            session,
            url: preview.pageURL,
            title: preview.pageTitle,
            disposition: disposition
        )
        linkPreview = nil
    }
    
    @available(iOS 13.0, *)
    private func makeTargetedPreview() -> UITargetedPreview? {
        let sourcePoint = pendingContext?.point ?? CGPoint(
            x: contentView.bounds.midX,
            y: contentView.bounds.midY
        )
        let target = UIPreviewTarget(container: contentView, center: sourcePoint)
        let parameters = UIPreviewParameters()
        parameters.backgroundColor = .clear
        let previewFrame = CGRect(
            x: 0,
            y: 0,
            width: UX.targetedPreviewSideLength,
            height: UX.targetedPreviewSideLength
        )
        parameters.visiblePath = UIBezierPath(rect: previewFrame)
        
        let view = UIView(frame: previewFrame)
        view.backgroundColor = .clear
        return UITargetedPreview(view: view, parameters: parameters, target: target)
    }
    
    private func closePreview() {
        linkPreview?.closeSession()
        linkPreview = nil
    }
    
    private func restoreSelectedTabInteraction() {
        DispatchQueue.main.async { [weak self] in
            guard let self,
                  let session = tabManager.selectedTab?.session else {
                return
            }
            
            host?.contextMenuRestoreInteraction(for: session)
        }
    }
    
    private func endPresentation() {
        if !isCommitting {
            closePreview()
            restoreSelectedTabInteraction()
        } else {
            isCommitting = false
        }
        pendingContext = nil
    }
    private func presentLegacyActionSheet(
        at point: CGPoint,
        target: ContextMenuContext.Target,
        allowsPreview: Bool
    ) {
        guard let host,
              let window = contentView.window,
              let presenter = UIApplication.shared.topViewController(in: window) else {
            return
        }
        let sourcePoint = allowsPreview
            ? contentView.convert(point, from: window.screen.coordinateSpace)
            : point
        let sourceRect = CGRect(origin: sourcePoint, size: CGSize(width: 1, height: 1))
        let newTabDisposition = Prefs.BrowsingSettings.openLinksInNewTabsBehavior == .openInBackground
            ? TabOpenDisposition.backgroundTab
            : .newTab

        var items: [LegacyActionSheetItem] = []
        var title: String?

        switch target {
        case .link(let url):
            title = url.absoluteString
            items.append(LegacyActionSheetItem(title: NSLocalizedString("Open Link in New Tab", comment: "")) { [weak host] in
                host?.contextMenuOpenLink(url, disposition: newTabDisposition)
            })
            items.append(LegacyActionSheetItem(title: NSLocalizedString("Open Link in New Private Tab", comment: "")) { [weak host] in
                host?.contextMenuOpenLink(url, disposition: .newPrivateTab)
            })
            items.append(LegacyActionSheetItem(title: NSLocalizedString("Copy Link", comment: "")) {
                UIPasteboard.general.string = url.absoluteString
            })
            items.append(LegacyActionSheetItem(title: NSLocalizedString("Share Link", comment: "")) { [weak host, weak contentView] in
                guard let contentView else { return }
                host?.contextMenuPresentShareSheet(items: [url], sourceView: contentView, sourceRect: sourceRect)
            })
        case .image(let imageURL, let linkURL):
            title = (linkURL ?? imageURL).absoluteString
            if let linkURL {
                items.append(LegacyActionSheetItem(title: NSLocalizedString("Open Link in New Tab", comment: "")) { [weak host] in
                    host?.contextMenuOpenLink(linkURL, disposition: newTabDisposition)
                })
                items.append(LegacyActionSheetItem(title: NSLocalizedString("Open Link in New Private Tab", comment: "")) { [weak host] in
                    host?.contextMenuOpenLink(linkURL, disposition: .newPrivateTab)
                })
            }
            items.append(LegacyActionSheetItem(title: NSLocalizedString("Open Image in New Tab", comment: "")) { [weak host] in
                host?.contextMenuOpenLink(imageURL, disposition: .newTab)
            })
            items.append(LegacyActionSheetItem(title: NSLocalizedString("Copy Image URL", comment: "")) {
                UIPasteboard.general.string = imageURL.absoluteString
            })
            items.append(LegacyActionSheetItem(title: NSLocalizedString("Share Image URL", comment: "")) { [weak host, weak contentView] in
                guard let contentView else { return }
                host?.contextMenuPresentShareSheet(items: [imageURL], sourceView: contentView, sourceRect: sourceRect)
            })
        }

        Haptics.rigid()
        host.contextMenuExpandToolbar()
        presenter.presentLegacyActionSheet(
            title: title,
            items: items,
            sourceView: contentView,
            sourceRect: sourceRect
        )
    }
}

@available(iOS 13.0, *)
extension ContextMenuCoordinator: UIContextMenuInteractionDelegate {
    @objc(_contextMenuInteraction:styleForMenuWithConfiguration:)
    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        styleForMenuWithConfiguration configuration: UIContextMenuConfiguration
    ) -> _UIContextMenuStyle? {
        guard interaction === self.interaction,
              let context = pendingContext,
              !context.allowsPreview else {
            return nil
        }
        
        let alignment: UIRectEdge = context.point.x > contentView.bounds.midX ? .right : .left
        let style = _UIContextMenuStyle.default()
        style._preferredAnchor = ContextMenuAnchor(
            attachment: .bottom,
            alignment: alignment,
            attachmentOffset: 0,
            alignmentOffset: 0,
            gravity: 0
        )
        return style
    }
    
    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        configurationForMenuAtLocation location: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard interaction === self.interaction,
              isPresenting,
              let context = pendingContext,
              let host else {
            return nil
        }
        isPresenting = false
        let newTabDisposition = Prefs.BrowsingSettings.openLinksInNewTabsBehavior == .openInBackground
        ? TabOpenDisposition.backgroundTab
        : .newTab
        
        if case let .image(url, _) = context.target,
           let session = tabManager.selectedTab?.session,
           let imageConfiguration = ImagePreviewMenu.configuration(
            for: context,
            session: session,
            showsPreview: context.allowsPreview && Prefs.BrowsingSettings.showImagePreviews,
            isPrivate: tabManager.selectedTab?.isPrivate ?? false,
            sourceView: contentView,
            shareImage: { [weak host] image, sourceView, sourceRect in
                host?.contextMenuPresentShareSheet(
                    items: [image],
                    sourceView: sourceView,
                    sourceRect: sourceRect
                )
            },
            openLinkInNewTab: { [weak host] url in
                host?.contextMenuOpenLink(url, disposition: newTabDisposition)
            },
            openLinkInNewPrivateTab: { [weak host] url in
                host?.contextMenuOpenLink(url, disposition: .newPrivateTab)
            },
            openImageInNewTab: { [weak host] in
                host?.contextMenuOpenLink(url, disposition: .newTab)
            }
           ) {
            return imageConfiguration
        }
        
        return LinkPreviewMenu.configuration(
            for: context,
            showsPreview: context.allowsPreview && Prefs.BrowsingSettings.showLinkPreviews,
            isPrivate: tabManager.selectedTab?.isPrivate ?? false,
            sessionManager: sessionManager,
            sourceView: contentView,
            onPreviewCreated: { [weak self] preview in
                self?.linkPreview = preview
            },
            openInNewTab: { [weak self] in
                self?.openLinkPreview(disposition: newTabDisposition)
            },
            openInNewPrivateTab: { [weak self] in
                self?.openLinkPreview(disposition: .newPrivateTab)
            },
            shareLink: { [weak host] url, sourceView, sourceRect in
                host?.contextMenuPresentShareSheet(
                    items: [url],
                    sourceView: sourceView,
                    sourceRect: sourceRect
                )
            }
        )
    }
    
    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        willPerformPreviewActionForMenuWith configuration: UIContextMenuConfiguration,
        animator: UIContextMenuInteractionCommitAnimating
    ) {
        animator.preferredCommitStyle = .pop
        guard interaction === self.interaction,
              let host,
              let preview = animator.previewViewController as? LinkPreviewViewController else {
            return
        }
        
        isCommitting = true
        if preview.hasCommittedPage,
           let session = preview.releaseSession() {
            tabActions.openPreviewSession(
                session,
                url: preview.pageURL,
                title: preview.pageTitle,
                disposition: .currentTab
            )
        } else {
            preview.closeSession()
            host.contextMenuOpenLink(preview.targetURL, disposition: .currentTab)
        }
        linkPreview = nil
        
        animator.addCompletion { [weak self] in
            self?.isCommitting = false
            self?.pendingContext = nil
        }
    }
    
    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        previewForHighlightingMenuWithConfiguration configuration: UIContextMenuConfiguration
    ) -> UITargetedPreview? {
        guard interaction === self.interaction else {
            return nil
        }
        
        return makeTargetedPreview()
    }
    
    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        previewForDismissingMenuWithConfiguration configuration: UIContextMenuConfiguration
    ) -> UITargetedPreview? {
        guard interaction === self.interaction else {
            return nil
        }
        
        return makeTargetedPreview()
    }
    
    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        willEndFor configuration: UIContextMenuConfiguration,
        animator: UIContextMenuInteractionAnimating?
    ) {
        guard interaction === self.interaction else {
            return
        }
        
        guard let animator else {
            endPresentation()
            return
        }
        
        animator.addCompletion { [weak self] in
            self?.endPresentation()
        }
    }
}
