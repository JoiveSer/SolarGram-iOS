import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext

private final class SolarGramSettingsControllerArguments {
    let toggleValue: (KeyPath<SolarSettings, Bool>, WritableKeyPath<SolarSettings, Bool>, Bool) -> Void

    init(toggleValue: @escaping (KeyPath<SolarSettings, Bool>, WritableKeyPath<SolarSettings, Bool>, Bool) -> Void) {
        self.toggleValue = toggleValue
    }
}

private enum SolarGramSettingsSection: Int32 {
    case ghostMode
    case antiRecall
    case exclusives
    case info
}

private enum SolarGramSettingsEntry: ItemListNodeEntry {
    case ghostHeader
    case ghostHideRead(Bool)
    case ghostHideStories(Bool)
    case ghostHideOnline(Bool)
    case ghostHideTyping(Bool)
    case ghostFooter

    case antiRecallHeader
    case saveDeleted(Bool)
    case saveEdits(Bool)
    case antiRecallFooter

    case exclusivesHeader
    case chatStreaks(Bool)
    case activityRadar(Bool)
    case channelAutoBan(Bool)
    case duressPin(Bool)
    case exclusivesFooter

    case infoText

    var section: ItemListSectionId {
        switch self {
        case .ghostHeader, .ghostHideRead, .ghostHideStories, .ghostHideOnline, .ghostHideTyping, .ghostFooter:
            return SolarGramSettingsSection.ghostMode.rawValue
        case .antiRecallHeader, .saveDeleted, .saveEdits, .antiRecallFooter:
            return SolarGramSettingsSection.antiRecall.rawValue
        case .exclusivesHeader, .chatStreaks, .activityRadar, .channelAutoBan, .duressPin, .exclusivesFooter:
            return SolarGramSettingsSection.exclusives.rawValue
        case .infoText:
            return SolarGramSettingsSection.info.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .ghostHeader: return 0
        case .ghostHideRead: return 1
        case .ghostHideStories: return 2
        case .ghostHideOnline: return 3
        case .ghostHideTyping: return 4
        case .ghostFooter: return 5
        case .antiRecallHeader: return 6
        case .saveDeleted: return 7
        case .saveEdits: return 8
        case .antiRecallFooter: return 9
        case .exclusivesHeader: return 10
        case .chatStreaks: return 11
        case .activityRadar: return 12
        case .channelAutoBan: return 13
        case .duressPin: return 14
        case .exclusivesFooter: return 15
        case .infoText: return 16
        }
    }

    static func < (lhs: SolarGramSettingsEntry, rhs: SolarGramSettingsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarGramSettingsControllerArguments
        switch self {
        case .ghostHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "GHOST MODE", sectionId: self.section)
        case let .ghostHideRead(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Не читать сообщения", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.ghostHideReadReceipts, \.ghostHideReadReceipts, next)
            })
        case let .ghostHideStories(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Не смотреть истории", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.ghostHideStoryViews, \.ghostHideStoryViews, next)
            })
        case let .ghostHideOnline(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Скрывать онлайн-статус", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.ghostHideOnline, \.ghostHideOnline, next)
            })
        case let .ghostHideTyping(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Скрывать набор текста", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.ghostHideTyping, \.ghostHideTyping, next)
            })
        case .ghostFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Подавляет отправку readHistory, readStories, updateStatus и setTyping на уровне TelegramCore."), sectionId: self.section)

        case .antiRecallHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ANTI-RECALL & HISTORY", sectionId: self.section)
        case let .saveDeleted(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Сохранять удалённые сообщения", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.saveDeletedMessages, \.saveDeletedMessages, next)
            })
        case let .saveEdits(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "История редактирования", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.saveEditHistory, \.saveEditHistory, next)
            })
        case .antiRecallFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Флаги сохраняются локально; перехват updateDeleteMessages и снапшоты Postbox подключаются на следующем этапе."), sectionId: self.section)

        case .exclusivesHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "SOLARGRAM MODULES", sectionId: self.section)
        case let .chatStreaks(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Огоньки в чатах (Streaks)", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.chatStreaksEnabled, \.chatStreaksEnabled, next)
            })
        case let .activityRadar(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Радар активности и профилей", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.activityRadarEnabled, \.activityRadarEnabled, next)
            })
        case let .channelAutoBan(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Auto-Ban Guard для каналов", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.channelAutoBanEnabled, \.channelAutoBanEnabled, next)
            })
        case let .duressPin(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Экстренный PIN (Duress Mode)", value: value, sectionId: self.section, style: .blocks, updated: { next in
                arguments.toggleValue(\.duressPasscodeEnabled, \.duressPasscodeEnabled, next)
            })
        case .exclusivesFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Архитектурные переключатели модулей SolarGram-iOS. Полный пайплайн описан в docs/IOS_PORTING_PLAN.md."), sectionId: self.section)

        case .infoText:
            return ItemListTextItem(presentationData: presentationData, text: .plain("SolarGram iOS • release-13.2 base • Sideload Ready"), sectionId: self.section)
        }
    }
}

private func solarGramSettingsEntries(settings: SolarSettings) -> [SolarGramSettingsEntry] {
    return [
        .ghostHeader,
        .ghostHideRead(settings.ghostHideReadReceipts),
        .ghostHideStories(settings.ghostHideStoryViews),
        .ghostHideOnline(settings.ghostHideOnline),
        .ghostHideTyping(settings.ghostHideTyping),
        .ghostFooter,

        .antiRecallHeader,
        .saveDeleted(settings.saveDeletedMessages),
        .saveEdits(settings.saveEditHistory),
        .antiRecallFooter,

        .exclusivesHeader,
        .chatStreaks(settings.chatStreaksEnabled),
        .activityRadar(settings.activityRadarEnabled),
        .channelAutoBan(settings.channelAutoBanEnabled),
        .duressPin(settings.duressPasscodeEnabled),
        .exclusivesFooter,

        .infoText,
    ]
}

public func solarGramSettingsController(context: AccountContext) -> ViewController {
    let arguments = SolarGramSettingsControllerArguments(
        toggleValue: { _, keyPath, next in
            SolarSettingsStore.shared.update { settings in
                settings[keyPath: keyPath] = next
            }
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        let updatedTheme = updatedPresentationData.theme.withModalBlocksBackground()
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedTheme)

        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)
        let controllerState = ItemListControllerState(
            presentationData: itemListPresentationData,
            title: .text("SolarGram Settings"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: itemListPresentationData,
            entries: solarGramSettingsEntries(settings: settings),
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    return ItemListController(context: context, state: signal)
}
