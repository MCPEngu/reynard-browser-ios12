//
//  UIApplication+Presentation.swift
//  Reynard
//
//  Created by Minh Ton on 18/6/26.
//

import UIKit

extension UIApplication {
    func topViewController() -> UIViewController? {
        let keyWindow: UIWindow?
        if reynardIsAtLeastIOS(13) {
            keyWindow = connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .filter { $0.activationState == .foregroundActive }
                .flatMap(\.windows)
                .first(where: \.isKeyWindow)
        } else {
            keyWindow = self.keyWindow ?? windows.first(where: \.isKeyWindow) ?? windows.first
        }
        
        return topViewController(in: keyWindow)
    }
    
    func topViewController(in window: UIWindow?) -> UIViewController? {
        guard let rootViewController = window?.rootViewController else {
            return nil
        }
        
        return topViewController(from: rootViewController)
    }
    
    func topViewController(from rootViewController: UIViewController) -> UIViewController {
        var controller = rootViewController
        while let presentedController = controller.presentedViewController,
              !presentedController.isBeingDismissed {
            controller = presentedController
        }
        return controller
    }
}
