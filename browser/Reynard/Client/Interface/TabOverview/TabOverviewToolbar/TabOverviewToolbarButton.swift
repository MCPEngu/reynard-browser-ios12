//
//  TabOverviewToolbarButton.swift
//  Reynard
//
//  Created by Minh Ton on 10/6/26.
//

import UIKit

final class TabOverviewToolbarButton: UIButton {
    private enum UX {
        static let toolbarButtonSideLength: CGFloat = 42
        static let toolbarButtonCornerRadius: CGFloat = 21
        static let toolbarButtonBorderWidth: CGFloat = 1
        static let toolbarButtonSymbolPointSize: CGFloat = 17
        static let disabledToolbarButtonAlpha: CGFloat = 0.35
    }
    
    enum Action {
        case clear
        case add
        case done
    }
    
    private let action: Action
    private var legacyMenuDelegateStorage: AnyObject?
    var legacyActionSheetHandler: ((UIView) -> Void)?

    @available(iOS 13.0, *)
    private var legacyMenuDelegate: LegacyMenuDelegate? {
        get { legacyMenuDelegateStorage as? LegacyMenuDelegate }
        set { legacyMenuDelegateStorage = newValue }
    }
    
    init(action: Action) {
        self.action = action
        super.init(frame: .zero)
        if reynardIsAtLeastIOS(13, 4) {
            isPointerInteractionEnabled = true
        }
        configureAppearance()
        configureImage()
        configureConstraints()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func setActionEnabled(_ enabled: Bool) {
        isEnabled = enabled
        alpha = enabled ? 1 : UX.disabledToolbarButtonAlpha
    }
    
    @available(iOS 13.0, *)
    func installMenu(_ menu: UIMenu?) {
        if reynardIsAtLeastIOS(14) {
            self.menu = menu
            showsMenuAsPrimaryAction = menu != nil
        } else {
            if legacyMenuDelegate == nil {
                let delegate = LegacyMenuDelegate()
                addInteraction(UIContextMenuInteraction(delegate: delegate))
                addTarget(self, action: #selector(presentLegacyMenu), for: .touchUpInside)
                legacyMenuDelegate = delegate
            }
            legacyMenuDelegate?.menu = menu
        }
    }

    func installLegacyActionSheet(_ handler: ((UIView) -> Void)?) {
        legacyActionSheetHandler = handler
        removeTarget(self, action: #selector(presentIOS12ActionSheet), for: .touchUpInside)
        if handler != nil {
            addTarget(self, action: #selector(presentIOS12ActionSheet), for: .touchUpInside)
        }
    }

    @objc private func presentIOS12ActionSheet() {
        legacyActionSheetHandler?(self)
    }
    
    private func configureAppearance() {
        translatesAutoresizingMaskIntoConstraints = false
        tintColor = action == .done ? .systemBackground : .label
        backgroundColor = action == .done ? .label : .quaternarySystemFill
        layer.borderWidth = action == .done ? 0 : UX.toolbarButtonBorderWidth
        layer.borderColor = action == .done ? UIColor.clear.cgColor : UIColor.systemFill.cgColor
        layer.reynardSetContinuousCornerCurve()
        layer.cornerRadius = UX.toolbarButtonCornerRadius
    }
    
    private func configureImage() {
        setImage(UIImage.reynardSymbol(named: symbolName, pointSize: UX.toolbarButtonSymbolPointSize, weight: .regular), for: .normal)
        reynardSetPreferredSymbolConfiguration(pointSize: UX.toolbarButtonSymbolPointSize, weight: .regular)
    }
    
    private func configureConstraints() {
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: UX.toolbarButtonSideLength),
            heightAnchor.constraint(equalTo: widthAnchor),
        ])
    }
    
    private var symbolName: String {
        switch action {
        case .clear: return "reynard.trash"
        case .add: return "reynard.plus"
        case .done: return "reynard.checkmark"
        }
    }
    
    @available(iOS 13.0, *)
    @objc private func presentLegacyMenu() {
        guard let interaction = interactions.compactMap({ $0 as? UIContextMenuInteraction }).first else {
            return
        }
        
        let selector = NSSelectorFromString("_presentMenuAtLocation:")
        guard interaction.responds(to: selector) else {
            return
        }
        
        let center = NSValue(cgPoint: CGPoint(x: bounds.midX, y: bounds.midY))
        _ = interaction.perform(selector, with: center)
    }
}

@available(iOS 13.0, *)
private final class LegacyMenuDelegate: NSObject, UIContextMenuInteractionDelegate {
    var menu: UIMenu?
    
    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        configurationForMenuAtLocation location: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard let menu else {
            return nil
        }
        
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
            menu
        }
    }
}
