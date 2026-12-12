import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import AccountContext
import ChatControllerInteraction
import WallpaperBackgroundNode
import MediaEditor

/// Draws the message (or the whole album) over the chat wallpaper and opens the share sheet with the picture.
/// The bubble is drawn by the same renderer that puts messages into stories.
func solarShareMessageShot(context: AccountContext, messages: [EngineRawMessage], controllerInteraction: ChatControllerInteraction) {
    guard let parentView = controllerInteraction.navigationController()?.view else {
        return
    }
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    let isDark = presentationData.theme.overallDarkAppearance
    let fallbackColor = presentationData.theme.chatList.backgroundColor
    let background = solarWallpaperSnapshot(controllerInteraction.presentationContext.backgroundNode)

    let renderer = DrawingMessageRenderer(context: context, messages: messages.map { EngineMessage($0) }, parentView: parentView)
    renderer.render(completion: { [weak parentView] result in
        let bubble = isDark ? result.nightImage : result.dayImage
        let image = solarComposeMessageShot(bubble: bubble, bubbleSize: result.size, background: background, fallbackColor: fallbackColor)

        let activityController = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let window = parentView?.window {
            activityController.popoverPresentationController?.sourceView = window
            activityController.popoverPresentationController?.sourceRect = CGRect(origin: CGPoint(x: window.bounds.width / 2.0, y: window.bounds.height - 1.0), size: CGSize(width: 1.0, height: 1.0))
        }
        context.sharedContext.applicationBindings.presentNativeController(activityController)
    })
}

private func solarWallpaperSnapshot(_ backgroundNode: WallpaperBackgroundNode?) -> UIImage? {
    guard let view = backgroundNode?.view, view.window != nil, view.bounds.width > 1.0, view.bounds.height > 1.0 else {
        return nil
    }
    let size = view.bounds.size
    let renderer = UIGraphicsImageRenderer(size: size)
    return renderer.image { _ in
        view.drawHierarchy(in: CGRect(origin: CGPoint(), size: size), afterScreenUpdates: false)
    }
}

private func solarComposeMessageShot(bubble: UIImage, bubbleSize: CGSize, background: UIImage?, fallbackColor: UIColor) -> UIImage {
    let inset: CGFloat = 12.0
    let size = CGSize(width: bubbleSize.width + inset * 2.0, height: bubbleSize.height + inset * 2.0)

    let format = UIGraphicsImageRendererFormat()
    format.scale = 3.0
    format.opaque = true
    let renderer = UIGraphicsImageRenderer(size: size, format: format)
    return renderer.image { rendererContext in
        fallbackColor.setFill()
        rendererContext.fill(CGRect(origin: CGPoint(), size: size))

        if let background, background.size.width > 0.0, background.size.height > 0.0 {
            let scale = max(size.width / background.size.width, size.height / background.size.height)
            let fittedSize = CGSize(width: background.size.width * scale, height: background.size.height * scale)
            background.draw(in: CGRect(origin: CGPoint(x: (size.width - fittedSize.width) / 2.0, y: (size.height - fittedSize.height) / 2.0), size: fittedSize))
        }
        bubble.draw(in: CGRect(origin: CGPoint(x: inset, y: inset), size: bubbleSize))
    }
}
