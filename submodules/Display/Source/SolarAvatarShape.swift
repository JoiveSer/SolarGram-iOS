import Foundation
import UIKit
import AsyncDisplayKit

/// The shape of round avatars, from SolarGram's settings: a circle, a square, or a square with rounded corners between
/// the two.
///
/// Configured once at launch, before the first avatar is drawn, and only read afterwards, from any thread.
public enum SolarAvatarShape {
    /// The setting's value for Telegram's circle; 0 is a square.
    public static let circleCorners: Int = 23

    /// The corner radius over the avatar's side; nil for Telegram's circle.
    public private(set) static var cornerFraction: CGFloat?

    /// Forums and channels' direct messages take the shape of the other chats.
    public private(set) static var usesSameShapeForForums: Bool = false

    public static func configure(corners: Int, usesSameShapeForForums: Bool) {
        self.cornerFraction = self.fraction(corners: corners)
        self.usesSameShapeForForums = usesSameShapeForForums
    }

    private static func fraction(corners: Int) -> CGFloat? {
        if corners >= self.circleCorners {
            return nil
        }
        return CGFloat(max(0, corners)) / CGFloat(self.circleCorners) * 0.5
    }

    /// The corner radius of an avatar with this side.
    public static func cornerRadius(side: CGFloat) -> CGFloat {
        return side * (self.cornerFraction ?? 0.5)
    }

    /// The corner radius over the side of a chat's avatar; `isForum` covers channels' direct messages too.
    public static func chatCornerFraction(isForum: Bool) -> CGFloat {
        if isForum && !self.usesSameShapeForForums {
            return 0.25
        }
        return self.cornerFraction ?? 0.5
    }

    /// The corner radius of a chat's avatar with this side; `isForum` covers channels' direct messages too.
    public static func cornerRadius(side: CGFloat, isForum: Bool) -> CGFloat {
        if isForum && !self.usesSameShapeForForums {
            return floor(side * 0.25)
        }
        return self.cornerRadius(side: side)
    }

    /// The outline of an avatar in `rect`, moved outwards by `outset` (for a cutout around the avatar).
    public static func path(in rect: CGRect, outset: CGFloat = 0.0) -> CGPath {
        return self.path(in: rect, outset: outset, cornerFraction: self.cornerFraction)
    }

    /// The outline the setting's value gives, for the settings' preview.
    public static func previewPath(in rect: CGRect, corners: Int) -> CGPath {
        return self.path(in: rect, outset: 0.0, cornerFraction: self.fraction(corners: corners))
    }

    private static func path(in rect: CGRect, outset: CGFloat, cornerFraction: CGFloat?) -> CGPath {
        let pathRect = rect.insetBy(dx: -outset, dy: -outset)
        guard let cornerFraction else {
            return CGPath(ellipseIn: pathRect, transform: nil)
        }
        // Not UIBezierPath: it turns a rounded rect into a circle well before the radius reaches half of the side.
        let cornerRadius = max(0.0, min(min(pathRect.width, pathRect.height) * 0.5, min(rect.width, rect.height) * cornerFraction + outset))
        return CGPath(roundedRect: pathRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    }

    /// Fills the avatar's outline with the context's fill color.
    public static func fill(in rect: CGRect, outset: CGFloat = 0.0, context: CGContext) {
        context.beginPath()
        context.addPath(self.path(in: rect, outset: outset))
        context.fillPath()
    }
}

/// An avatar that is a navigation bar button of its own, such as a chat's: the button's glass follows its shape.
public protocol SolarAvatarButtonNode: ASDisplayNode {
    /// The radius of the glass's corners; nil for the bar's own circle.
    var solarGlassCornerRadius: CGFloat? { get }
}
