//
//  LegacyWindowBootstrap.swift
//  Reynard
//
//  iOS 12 single-window lifecycle driver (since libxul owns UIApplicationMain with AppShellDelegate
//  and iOS 12 has no UIScene / UIWindowScene).
//

import UIKit

enum LegacyWindowBootstrap {
    private static var browserWindow: BrowserWindow?
    private static var window: UIWindow?
    private static var observers: [NSObjectProtocol] = []

    static func installIfNeeded() {
        guard #unavailable(iOS 13.0) else {
            return
        }
        guard observers.isEmpty else {
            return
        }

        let center = NotificationCenter.default
        observers.append(
            center.addObserver(
                forName: UIApplication.didFinishLaunchingNotification,
                object: nil,
                queue: .main
            ) { _ in
                installWindow()
            }
        )
        observers.append(
            center.addObserver(
                forName: UIApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { _ in
                guard let browserWindow else { return }
                BrowserWindowManager.shared.activate(browserWindow)
                browserWindow.sceneDidBecomeActive()
            }
        )
        observers.append(
            center.addObserver(
                forName: UIApplication.willResignActiveNotification,
                object: nil,
                queue: .main
            ) { _ in
                browserWindow?.sceneWillResignActive()
            }
        )
        observers.append(
            center.addObserver(
                forName: UIApplication.willEnterForegroundNotification,
                object: nil,
                queue: .main
            ) { _ in
                browserWindow?.setForeground(true)
            }
        )
        observers.append(
            center.addObserver(
                forName: UIApplication.didEnterBackgroundNotification,
                object: nil,
                queue: .main
            ) { _ in
                browserWindow?.setForeground(false)
            }
        )
        observers.append(
            center.addObserver(
                forName: UIApplication.didChangeStatusBarOrientationNotification,
                object: nil,
                queue: .main
            ) { _ in
                browserWindow?.interfaceOrientationDidChange(to: UIApplication.shared.statusBarOrientation)
            }
        )
        observers.append(
            center.addObserver(
                forName: Notification.Name("GeckoView.OpenURL"),
                object: nil,
                queue: .main
            ) { notification in
                guard let incomingURL = notification.object as? URL else { return }
                handleIncomingURL(incomingURL)
            }
        )
    }

    static func installWindow() {
        guard #unavailable(iOS 13.0) else {
            return
        }
        guard browserWindow == nil else {
            return
        }

        JITController.shared.startBackgroundAudioIfNeeded()
        let bw = BrowserWindowManager.shared.connectLegacyWindow()
        browserWindow = bw
        window = bw.window
        BrowserWindowManager.shared.activate(bw)
        bw.sceneDidBecomeActive()
    }

    @discardableResult
    static func handleIncomingURL(_ incomingURL: URL) -> Bool {
        guard let resolvedURL = resolvedBrowserURL(from: incomingURL) else {
            return false
        }
        if browserWindow == nil {
            installWindow()
        }
        browserWindow?.openExternalURL(resolvedURL)
        return true
    }

    private static func resolvedBrowserURL(from incomingURL: URL) -> URL? {
        guard let scheme = incomingURL.scheme?.lowercased() else {
            return nil
        }

        if scheme == "http" || scheme == "https" {
            return incomingURL
        }

        guard scheme == "reynard",
              let components = URLComponents(url: incomingURL, resolvingAgainstBaseURL: false),
              let encodedURL = components.queryItems?.first(where: { $0.name == "url" })?.value else {
            return nil
        }

        return URL(string: encodedURL)
    }
}
