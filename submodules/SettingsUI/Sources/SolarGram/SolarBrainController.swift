import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import AccountContext

private final class SolarBrainArguments {
    let setEnabled: (Bool) -> Void
    let setEndpoint: (String) -> Void
    let setModel: (String) -> Void
    let setKey: (String) -> Void

    init(
        setEnabled: @escaping (Bool) -> Void,
        setEndpoint: @escaping (String) -> Void,
        setModel: @escaping (String) -> Void,
        setKey: @escaping (String) -> Void
    ) {
        self.setEnabled = setEnabled
        self.setEndpoint = setEndpoint
        self.setModel = setModel
        self.setKey = setKey
    }
}

private enum SolarBrainSection: Int32 {
    case main
    case server
}

private enum SolarBrainEntry: ItemListNodeEntry {
    case enabled(Bool)
    case enabledFooter
    case serverHeader
    case endpoint(String)
    case model(String)
    case key(String)
    case serverFooter(Bool)

    var section: ItemListSectionId {
        switch self {
        case .enabled, .enabledFooter:
            return SolarBrainSection.main.rawValue
        case .serverHeader, .endpoint, .model, .key, .serverFooter:
            return SolarBrainSection.server.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .enabled: return 0
        case .enabledFooter: return 1
        case .serverHeader: return 2
        case .endpoint: return 3
        case .model: return 4
        case .key: return 5
        case .serverFooter: return 6
        }
    }

    static func < (lhs: SolarBrainEntry, rhs: SolarBrainEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarBrainArguments
        let textColor = presentationData.theme.list.itemPrimaryTextColor
        switch self {
        case let .enabled(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("SolarBrain в меню сообщения"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.setEnabled($0) })
        case .enabledFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Пересказывает сообщение, предлагает ответы, исправляет текст и объясняет непонятное. Текст отправляется на ваш сервер, только когда вы выбираете действие.")), sectionId: self.section)
        case .serverHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Сервер").uppercased(), sectionId: self.section)
        case let .endpoint(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: .glass, title: NSAttributedString(string: solarText("Адрес"), font: Font.regular(17.0), textColor: textColor), text: value, placeholder: "https://.../v1/chat/completions", type: .regular(capitalization: false, autocorrection: false), returnKeyType: .done, clearType: .onFocus, maxLength: 512, sectionId: self.section, textUpdated: { arguments.setEndpoint($0) }, action: {})
        case let .model(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: .glass, title: NSAttributedString(string: solarText("Модель"), font: Font.regular(17.0), textColor: textColor), text: value, placeholder: "gpt-4o-mini", type: .regular(capitalization: false, autocorrection: false), returnKeyType: .done, clearType: .onFocus, maxLength: 128, sectionId: self.section, textUpdated: { arguments.setModel($0) }, action: {})
        case let .key(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: .glass, title: NSAttributedString(string: solarText("Ключ"), font: Font.regular(17.0), textColor: textColor), text: value, placeholder: solarText("Необязательно"), type: .password, returnKeyType: .done, clearType: .onFocus, maxLength: 512, sectionId: self.section, textUpdated: { arguments.setKey($0) }, action: {})
        case let .serverFooter(isValid):
            let text = isValid ? solarText("Подойдёт любой сервер, совместимый с OpenAI. Ключ хранится в связке ключей этого устройства и отправляется только на этот сервер.") : solarText("Введите адрес, который начинается с https://. После этого можно будет указать ключ.")
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        }
    }
}

public func solarBrainController(context: AccountContext) -> ViewController {
    let keyVersion = ValuePromise<Int>(0, ignoreRepeated: false)

    let arguments = SolarBrainArguments(
        setEnabled: { value in
            SolarSettingsStore.shared.update { s in s.solarBrainEnabled = value }
        },
        setEndpoint: { value in
            SolarSettingsStore.shared.update { s in s.solarBrainEndpoint = value.trimmingCharacters(in: .whitespacesAndNewlines) }
        },
        setModel: { value in
            SolarSettingsStore.shared.update { s in s.solarBrainModel = value.trimmingCharacters(in: .whitespacesAndNewlines) }
        },
        setKey: { value in
            SolarBrain.setApiKey(value, endpoint: SolarSettingsStore.shared.snapshot.solarBrainEndpoint)
            keyVersion.set(0)
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        keyVersion.get()
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, _ -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let isValid = SolarBrain.endpointUrl(settings.solarBrainEndpoint) != nil
        var entries: [SolarBrainEntry] = [
            .enabled(settings.solarBrainEnabled),
            .enabledFooter,
            .serverHeader,
            .endpoint(settings.solarBrainEndpoint),
            .model(settings.solarBrainModel)
        ]
        if isValid {
            entries.append(.key(SolarBrain.apiKey(endpoint: settings.solarBrainEndpoint)))
        }
        entries.append(.serverFooter(isValid))

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text("SolarBrain"),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: false), arguments)
        )
    }

    return ItemListController(context: context, state: signal)
}
