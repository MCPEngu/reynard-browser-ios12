//
//  LegacySymbolRenderer.swift
//  Reynard
//
//  Renders vector SF Symbol templates from LegacySymbols.json on iOS 12.
//

import UIKit

@objc(ReynardLegacySymbolRenderer)
final class LegacySymbolRenderer: NSObject {
    private static let cache = NSCache<NSString, UIImage>()
    private static let symbols: [String: [String]] = {
        guard let url = Bundle.main.url(forResource: "LegacySymbols", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: [String]] else {
            return [:]
        }
        return parsed
    }()

    private static let systemNameFallbackMap: [String: String] = [
        "checkmark": "reynard.checkmark"
    ]

    @objc(imageNamed:)
    static func image(named name: String) -> UIImage? {
        return image(named: name, pointSize: 20)
    }

    @objc(imageNamed:pointSize:)
    static func image(named name: String, pointSize: CGFloat) -> UIImage? {
        let resolvedName = systemNameFallbackMap[name] ?? name
        let roundedSize = max(12, ceil(pointSize))
        let cacheKey = "\(resolvedName)@\(Int(roundedSize))" as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached
        }

        guard let commands = symbols[resolvedName], !commands.isEmpty else {
            return nil
        }

        let inset: CGFloat = max(1, floor(roundedSize * 0.08))
        let drawSize = max(1, roundedSize - inset * 2)
        let path = UIBezierPath()

        for entry in commands {
            let parts = entry.split(separator: " ")
            guard let op = parts.first else { continue }
            switch op {
            case "M" where parts.count == 3:
                if let x = Double(parts[1]), let y = Double(parts[2]) {
                    path.move(to: CGPoint(x: inset + CGFloat(x) * drawSize, y: inset + CGFloat(y) * drawSize))
                }
            case "L" where parts.count == 3:
                if let x = Double(parts[1]), let y = Double(parts[2]) {
                    path.addLine(to: CGPoint(x: inset + CGFloat(x) * drawSize, y: inset + CGFloat(y) * drawSize))
                }
            case "C" where parts.count == 7:
                if let x1 = Double(parts[1]), let y1 = Double(parts[2]),
                   let x2 = Double(parts[3]), let y2 = Double(parts[4]),
                   let x = Double(parts[5]), let y = Double(parts[6]) {
                    path.addCurve(
                        to: CGPoint(x: inset + CGFloat(x) * drawSize, y: inset + CGFloat(y) * drawSize),
                        controlPoint1: CGPoint(x: inset + CGFloat(x1) * drawSize, y: inset + CGFloat(y1) * drawSize),
                        controlPoint2: CGPoint(x: inset + CGFloat(x2) * drawSize, y: inset + CGFloat(y2) * drawSize)
                    )
                }
            case "Q" where parts.count == 5:
                if let x1 = Double(parts[1]), let y1 = Double(parts[2]),
                   let x = Double(parts[3]), let y = Double(parts[4]) {
                    path.addQuadCurve(
                        to: CGPoint(x: inset + CGFloat(x) * drawSize, y: inset + CGFloat(y) * drawSize),
                        controlPoint: CGPoint(x: inset + CGFloat(x1) * drawSize, y: inset + CGFloat(y1) * drawSize)
                    )
                }
            case "Z":
                path.close()
            default:
                break
            }
        }

        let canvasSize = CGSize(width: roundedSize, height: roundedSize)
        let renderer = UIGraphicsImageRenderer(size: canvasSize)
        let image = renderer.image { _ in
            UIColor.black.setFill()
            path.fill()
        }.withRenderingMode(.alwaysTemplate)

        cache.setObject(image, forKey: cacheKey)
        return image
    }
}
