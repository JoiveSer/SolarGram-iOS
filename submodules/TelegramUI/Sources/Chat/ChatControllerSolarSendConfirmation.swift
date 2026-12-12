import Foundation
import UIKit
import Display
import TelegramCore
import AccountContext
import PresentationDataUtils

enum SolarSendConfirmationKind {
    case sticker
    case gif
    case voice
    case round

    var isEnabled: Bool {
        let settings = SolarSettingsStore.shared.snapshot
        switch self {
        case .sticker:
            return settings.stickerConfirmation
        case .gif:
            return settings.gifConfirmation
        case .voice:
            return settings.voiceConfirmation
        case .round:
            return settings.roundConfirmation
        }
    }

    var text: String {
        switch self {
        case .sticker:
            return solarText("Отправить этот стикер?")
        case .gif:
            return solarText("Отправить эту GIF?")
        case .voice:
            return solarText("Отправить голосовое сообщение?")
        case .round:
            return solarText("Отправить видеосообщение?")
        }
    }
}

extension ChatControllerImpl {
    /// Runs `completion` at once unless the user asked to confirm this kind of message first.
    func presentSolarSendConfirmationIfNeeded(_ kind: SolarSendConfirmationKind, completion: @escaping () -> Void) {
        guard kind.isEnabled else {
            completion()
            return
        }
        self.present(textAlertController(
            context: self.context,
            updatedPresentationData: self.updatedPresentationData,
            title: nil,
            text: kind.text,
            actions: [
                TextAlertAction(type: .genericAction, title: self.presentationData.strings.Common_Cancel, action: {}),
                TextAlertAction(type: .defaultAction, title: solarText("Отправить"), action: completion)
            ]
        ), in: .window(.root))
    }

    /// SolarGram's confirmation, then the stock paid message alert.
    func presentSendAlertsIfNeeded(_ kind: SolarSendConfirmationKind, completion: @escaping (Bool) -> Void) {
        self.presentSolarSendConfirmationIfNeeded(kind, completion: { [weak self] in
            self?.presentPaidMessageAlertIfNeeded(completion: completion)
        })
    }
}
