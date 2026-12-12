import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import AccountContext
import PresentationDataUtils
import OverlayStatusController
import ChatControllerInteraction

/// Asks what to do with the text, sends it to the server from the SolarBrain settings and shows the answer.
func solarPresentBrainActions(context: AccountContext, text: String, controllerInteraction: ChatControllerInteraction) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    guard let host = SolarBrain.endpointUrl(SolarSettingsStore.shared.snapshot.solarBrainEndpoint)?.host else {
        solarPresentBrainText(context: context, text: SolarBrainError.notConfigured.text, isAnswer: false, controllerInteraction: controllerInteraction)
        return
    }

    let actionSheet = ActionSheetController(presentationData: presentationData)
    var items: [ActionSheetItem] = [
        ActionSheetTextItem(title: solarText("Текст сообщения отправится на сервер %@.", host), parseMarkdown: false)
    ]
    for preset in SolarBrainPreset.allCases {
        items.append(ActionSheetButtonItem(title: preset.title, color: .accent, action: { [weak actionSheet, weak controllerInteraction] in
            actionSheet?.dismissAnimated()
            if let controllerInteraction {
                solarRunBrainPreset(context: context, preset: preset, text: text, controllerInteraction: controllerInteraction)
            }
        }))
    }
    actionSheet.setItemGroups([
        ActionSheetItemGroup(items: items),
        ActionSheetItemGroup(items: [
            ActionSheetButtonItem(title: presentationData.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak actionSheet] in
                actionSheet?.dismissAnimated()
            })
        ])
    ])
    controllerInteraction.presentController(actionSheet, nil)
}

private func solarRunBrainPreset(context: AccountContext, preset: SolarBrainPreset, text: String, controllerInteraction: ChatControllerInteraction) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    let disposable = MetaDisposable()
    var cancelImpl: (() -> Void)?
    let statusController = OverlayStatusController(theme: presentationData.theme, type: .loading(cancelled: {
        cancelImpl?()
    }))
    cancelImpl = { [weak statusController] in
        disposable.dispose()
        statusController?.dismiss()
    }
    controllerInteraction.presentController(statusController, nil)

    disposable.set((SolarBrain.ask(preset: preset, text: text)
    |> deliverOnMainQueue).start(next: { [weak statusController, weak controllerInteraction] answer in
        statusController?.dismiss()
        if let controllerInteraction {
            solarPresentBrainText(context: context, text: answer, isAnswer: true, controllerInteraction: controllerInteraction)
        }
    }, error: { [weak statusController, weak controllerInteraction] error in
        statusController?.dismiss()
        if let controllerInteraction {
            solarPresentBrainText(context: context, text: error.text, isAnswer: false, controllerInteraction: controllerInteraction)
        }
    }))
}

private func solarPresentBrainText(context: AccountContext, text: String, isAnswer: Bool, controllerInteraction: ChatControllerInteraction) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    var actions: [TextAlertAction] = []
    if isAnswer {
        actions.append(TextAlertAction(type: .defaultAction, title: solarText("Копировать"), action: {
            UIPasteboard.general.string = text
        }))
    }
    actions.append(TextAlertAction(type: .genericAction, title: presentationData.strings.Common_OK, action: {}))
    controllerInteraction.presentController(textAlertController(context: context, title: "SolarBrain", text: text, actions: actions, actionLayout: .vertical), nil)
}
