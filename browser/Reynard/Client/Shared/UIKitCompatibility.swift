//
//  UIKitCompatibility.swift
//  Reynard
//
//  iOS 12 UIKit compatibility helpers.
//

import UIKit

enum ReynardSymbolWeight {
    case ultraLight
    case regular
    case medium
    case semibold
    case bold
}

extension CALayer {
    func reynardSetContinuousCornerCurve() {
        if #available(iOS 13.0, *) {
            cornerCurve = .continuous
        }
    }
}

extension UIImage {
    static func reynardSymbol(
        named name: String,
        pointSize: CGFloat = 20,
        weight: ReynardSymbolWeight = .regular
    ) -> UIImage? {
        if #available(iOS 13.0, *) {
            let symbolWeight: UIImage.SymbolWeight
            switch weight {
            case .ultraLight: symbolWeight = .ultraLight
            case .regular: symbolWeight = .regular
            case .medium: symbolWeight = .medium
            case .semibold: symbolWeight = .semibold
            case .bold: symbolWeight = .bold
            }
            let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: symbolWeight)
            return UIImage(named: name)?.applyingSymbolConfiguration(config) ?? UIImage(named: name)
        }
        return LegacySymbolRenderer.image(named: name, pointSize: pointSize) ?? UIImage(named: name)
    }

    static func reynardSystemImage(
        named name: String,
        pointSize: CGFloat = 17,
        weight: ReynardSymbolWeight = .regular
    ) -> UIImage? {
        if #available(iOS 13.0, *) {
            let symbolWeight: UIImage.SymbolWeight
            switch weight {
            case .ultraLight: symbolWeight = .ultraLight
            case .regular: symbolWeight = .regular
            case .medium: symbolWeight = .medium
            case .semibold: symbolWeight = .semibold
            case .bold: symbolWeight = .bold
            }
            let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: symbolWeight)
            return UIImage(systemName: name, withConfiguration: config) ?? UIImage(named: name)
        }
        return LegacySymbolRenderer.image(named: name, pointSize: pointSize) ?? UIImage(named: name)
    }

    func reynardApplyingSymbolConfiguration(
        pointSize: CGFloat,
        weight: ReynardSymbolWeight = .regular
    ) -> UIImage {
        if #available(iOS 13.0, *) {
            let symbolWeight: UIImage.SymbolWeight
            switch weight {
            case .ultraLight: symbolWeight = .ultraLight
            case .regular: symbolWeight = .regular
            case .medium: symbolWeight = .medium
            case .semibold: symbolWeight = .semibold
            case .bold: symbolWeight = .bold
            }
            let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: symbolWeight)
            return applyingSymbolConfiguration(config) ?? self
        }
        return self
    }
}

extension UIButton {
    func reynardSetPreferredSymbolConfiguration(
        pointSize: CGFloat,
        weight: ReynardSymbolWeight = .regular
    ) {
        guard #available(iOS 13.0, *) else {
            return
        }
        let symbolWeight: UIImage.SymbolWeight
        switch weight {
        case .ultraLight: symbolWeight = .ultraLight
        case .regular: symbolWeight = .regular
        case .medium: symbolWeight = .medium
        case .semibold: symbolWeight = .semibold
        case .bold: symbolWeight = .bold
        }
        setPreferredSymbolConfiguration(
            UIImage.SymbolConfiguration(pointSize: pointSize, weight: symbolWeight),
            forImageIn: .normal
        )
    }
}

extension UIImageView {
    @available(iOS 17.0, *)
    func reynardAddDiscreteSymbolEffect<T: DiscreteSymbolEffect & SymbolEffect>(_ effect: T) {
        addSymbolEffect(effect)
    }
}

struct LegacyActionSheetItem {
    let title: String
    let style: UIAlertAction.Style
    let handler: () -> Void

    init(title: String, style: UIAlertAction.Style = .default, handler: @escaping () -> Void) {
        self.title = title
        self.style = style
        self.handler = handler
    }
}

extension UIViewController {
    func presentLegacyActionSheet(
        title: String? = nil,
        message: String? = nil,
        items: [LegacyActionSheetItem],
        sourceView: UIView?,
        sourceRect: CGRect? = nil
    ) {
        guard !items.isEmpty else { return }
        let alert = UIAlertController(title: title, message: message, preferredStyle: .actionSheet)
        for item in items {
            alert.addAction(UIAlertAction(title: item.title, style: item.style) { _ in
                item.handler()
            })
        }
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel))

        if let popover = alert.popoverPresentationController {
            let anchorView = sourceView ?? view!
            popover.sourceView = anchorView
            popover.sourceRect = sourceRect ?? CGRect(
                x: anchorView.bounds.midX,
                y: anchorView.bounds.midY,
                width: 1,
                height: 1
            )
        }
        present(alert, animated: true)
    }
}
