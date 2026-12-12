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
    /// In ghost mode messages can go out as scheduled ones. They do not appear in the chat at once, so there is nothing to animate.
    var solarSendsThroughSchedule: Bool {
        guard SolarSettingsStore.shared.snapshot.sendsThroughScheduleInGhostMode else {
            return false
        }
        if case .scheduledMessages = self.presentationInterfaceState.subject {
            return false
        }
        guard self.presentationInterfaceState.sendPaidMessageStars == nil, self.presentationInterfaceState.interfaceState.postSuggestionState == nil else {
            return false
        }
        guard let peer = self.presentationInterfaceState.renderedPeer?.peer else {
            return false
        }
        return solarCanSendThroughSchedule(peer: EnginePeer(peer), accountPeerId: self.context.account.peerId)
    }

    /// The input field is normally cleared when the new message appears in the chat. A scheduled one does not, so it is cleared here.
    func solarFinishSendingThroughSchedule() {
        guard let action = self.layoutActionOnViewTransitionAction else {
            return
        }
        self.layoutActionOnViewTransitionAction = nil
        self.chatDisplayNode.historyNode.layoutActionOnViewTransition = nil
        action()
        self.requestLayout(transition: .animated(duration: 0.2, curve: .easeInOut))
    }

    func solarFinishSendingThroughSchedule(messageIds: [EngineMessage.Id?]) {
        guard SolarSettingsStore.shared.snapshot.sendsThroughScheduleInGhostMode else {
            return
        }
        if case .scheduledMessages = self.presentationInterfaceState.subject {
            return
        }
        if messageIds.contains(where: { $0?.namespace == Namespaces.Message.ScheduledLocal }) {
            self.solarFinishSendingThroughSchedule()
        }
    }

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
