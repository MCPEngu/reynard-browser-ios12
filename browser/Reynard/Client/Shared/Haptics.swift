//
//  Haptics.swift
//  Reynard
//
//  Created by Minh Ton on 18/6/26.
//

import UIKit

enum Haptics {
    private static let impactGenerator: UIImpactFeedbackGenerator = {
        if reynardIsAtLeastIOS(13) {
            return UIImpactFeedbackGenerator(style: .rigid)
        }
        return UIImpactFeedbackGenerator(style: .medium)
    }()
    private static let notificationGenerator = UINotificationFeedbackGenerator()
    
    static func prepareRigid() {
        impactGenerator.prepare()
    }
    
    static func rigid() {
        impactGenerator.impactOccurred()
    }
    
    static func success() {
        notificationGenerator.notificationOccurred(.success)
    }
}
