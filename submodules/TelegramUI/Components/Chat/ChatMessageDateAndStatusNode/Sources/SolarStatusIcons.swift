import Foundation
import UIKit
import Display
import SwiftSignalKit

/// The marks of an edited and of a deleted message next to its time. The raw values are SF Symbol names.
enum SolarStatusIcon: String {
    case edited = "pencil"
    case deleted = "trash"
}

private let solarStatusIconCache = Atomic<[String: UIImage]>(value: [:])

private func solarStatusIconImage(_ icon: SolarStatusIcon, pointSize: CGFloat) -> UIImage? {
    let key = "\(icon.rawValue)-\(pointSize)"
    if let image = solarStatusIconCache.with({ $0[key] }) {
        return image
    }
    let configuration = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
    guard let symbol = UIImage(systemName: icon.rawValue, withConfiguration: configuration)?.withTintColor(.white, renderingMode: .alwaysOriginal) else {
        return nil
    }
    // A plain bitmap: the text node takes the image as a mask and fills it with the text's color.
    guard let image = generateImage(symbol.size, rotatedContext: { size, context in
        context.clear(CGRect(origin: CGPoint(), size: size))
        UIGraphicsPushContext(context)
        symbol.draw(in: CGRect(origin: CGPoint(), size: size))
        UIGraphicsPopContext()
    }) else {
        return nil
    }
    let _ = solarStatusIconCache.modify { current in
        var current = current
        current[key] = image
        return current
    }
    return image
}

/// The icons as text in the given font, each followed by a space. An em space, as wide as the icon, holds its place.
func solarStatusIconsString(_ icons: [SolarStatusIcon], font: UIFont, color: UIColor) -> NSAttributedString {
    let result = NSMutableAttributedString()
    for icon in icons {
        guard let image = solarStatusIconImage(icon, pointSize: floor(font.pointSize * 0.9)) else {
            continue
        }
        result.append(NSAttributedString(string: "\u{2003}", attributes: [.font: font, .foregroundColor: color, .attachment: image]))
        result.append(NSAttributedString(string: " ", attributes: [.font: font, .foregroundColor: color]))
    }
    return result
}
