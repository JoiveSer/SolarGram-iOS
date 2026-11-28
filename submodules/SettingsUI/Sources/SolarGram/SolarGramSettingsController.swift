import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext
import UndoUI

// MARK: - Root Hub Controller

private final class SolarHubArguments {
    let openGhostMode: () -> Void
    let openAntiRecall: () -> Void
    let openOutgoingGuard: () -> Void
    let openExclusives: () -> Void
    let openFilters: () -> Void
    let openAppearance: () -> Void
    let openArchive: () -> Void
    let openRadar: () -> Void

    init(
        openGhostMode: @escaping () -> Void,
        openAntiRecall: @escaping () -> Void,
        openOutgoingGuard: @escaping () -> Void,
        openExclusives: @escaping () -> Void,
        openFilters: @escaping () -> Void,
        openAppearance: @escaping () -> Void,
        openArchive: @escaping () -> Void,
        openRadar: @escaping () -> Void
    ) {
        self.openGhostMode = openGhostMode
        self.openAntiRecall = openAntiRecall
        self.openOutgoingGuard = openOutgoingGuard
        self.openExclusives = openExclusives
        self.openFilters = openFilters
        self.openAppearance = openAppearance
        self.openArchive = openArchive
        self.openRadar = openRadar
    }
}

private enum SolarHubSection: Int32 {
    case categories
    case quickVault
    case about
}

private enum SolarHubEntry: ItemListNodeEntry {
    case header
    case ghostMode(String)
    case antiRecall(String)
    case outgoingGuard(String)
    case exclusives(String)
    case filters(String)
    case appearance(String)
    case categoriesFooter

    case vaultHeader
    case archive(String)
    case radar(String)
    case aboutText

    var section: ItemListSectionId {
        switch self {
        case .header, .ghostMode, .antiRecall, .outgoingGuard, .exclusives, .filters, .appearance, .categoriesFooter:
            return SolarHubSection.categories.rawValue
        case .vaultHeader, .archive, .radar:
            return SolarHubSection.quickVault.rawValue
        case .aboutText:
            return SolarHubSection.about.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .header: return 0
        case .ghostMode: return 1
        case .antiRecall: return 2
        case .outgoingGuard: return 3
        case .exclusives: return 4
        case .filters: return 5
        case .appearance: return 6
        case .categoriesFooter: return 7
        case .vaultHeader: return 10
        case .archive: return 11
        case .radar: return 12
        case .aboutText: return 20
        }
    }

    static func < (lhs: SolarHubEntry, rhs: SolarHubEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarHubArguments
        switch self {
        case .header:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "МОДУЛИ SOLARGRAM", sectionId: self.section)
        case let .ghostMode(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Режим призрака (Ghost Mode)", label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openGhostMode() })
        case let .antiRecall(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Анти-удаление и история", label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openAntiRecall() })
        case let .outgoingGuard(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Защита исходящих (OutgoingGuard)", label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openOutgoingGuard() })
        case let .exclusives(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Эксклюзивы SolarGram", label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openExclusives() })
        case let .filters(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Фильтры и контент", label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openFilters() })
        case let .appearance(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Интерфейс и подтверждения", label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openAppearance() })
        case .categoriesFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Нативный iOS-порт SolarGram v1.0.2 с прямыми хуками в TelegramCore, Postbox и UI без промежуточных обёрток."), sectionId: self.section)

        case .vaultHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ХРАНИЛИЩЕ И ЖУРНАЛЫ", sectionId: self.section)
        case let .archive(summary):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Архив сообщений (удалённые / правки)", label: summary, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openArchive() })
        case let .radar(summary):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Радар активности", label: summary, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openRadar() })

        case .aboutText:
            return ItemListTextItem(presentationData: presentationData, text: .plain("SolarGram iOS • 1:1 Parity • release-13.2 Core"), sectionId: self.section)
        }
    }
}

private func solarHubEntries(settings: SolarSettings) -> [SolarHubEntry] {
    let ghostCount = [
        settings.ghostHideReadReceipts,
        settings.ghostHideStoryViews,
        settings.ghostHideOnline,
        settings.ghostHideTyping,
        settings.ghostHideUploadProgress,
        settings.eternalOnline,
        settings.silentSendInGhostMode
    ].filter { $0 }.count
    let ghostStatus = ghostCount == 0 ? "Выкл" : "\(ghostCount) вкл"

    let outgoingCount = [
        settings.stripTrackingOnSend,
        settings.antiCapsEnabled,
        settings.textReplacementsEnabled,
        settings.panguSpacingEnabled,
        settings.stripForeignAgentDisclaimer,
        settings.loginCodeLeakGuard,
        settings.forwardWithoutAuthor,
        settings.deleteForAllByDefault
    ].filter { $0 }.count

    let exclusiveCount = [
        settings.chatStreaksEnabled,
        settings.activityRadarEnabled,
        settings.storyAutoHideEnabled,
        settings.channelAutoBanEnabled,
        settings.duressPasscodeEnabled
    ].filter { $0 }.count

    let filterCount = [
        settings.regexFiltersEnabled,
        settings.filterZalgo,
        settings.disableAds,
        settings.disableStories,
        settings.forcedCopy,
        settings.localPremium,
        settings.streamerMode
    ].filter { $0 }.count

    let stats = SolarMessageVault.shared.statsSummary()
    let radarCount = SolarActivityRadarStore.shared.events().count

    return [
        .header,
        .ghostMode(ghostStatus),
        .antiRecall(settings.deletedSaveMode.title),
        .outgoingGuard("\(outgoingCount) актив."),
        .exclusives("\(exclusiveCount) актив."),
        .filters("\(filterCount) актив."),
        .appearance(settings.peerIdDisplayMode.title),
        .categoriesFooter,
        .vaultHeader,
        .archive("\(stats.deletedCount + stats.editedCount)"),
        .radar("\(radarCount)"),
        .aboutText
    ]
}

public func solarGramSettingsController(context: AccountContext) -> ViewController {
    var pushControllerImpl: ((ViewController) -> Void)?

    let arguments = SolarHubArguments(
        openGhostMode: { pushControllerImpl?(solarGhostModeController(context: context)) },
        openAntiRecall: { pushControllerImpl?(solarAntiRecallController(context: context)) },
        openOutgoingGuard: { pushControllerImpl?(solarOutgoingGuardController(context: context)) },
        openExclusives: { pushControllerImpl?(solarExclusivesController(context: context)) },
        openFilters: { pushControllerImpl?(solarFiltersController(context: context)) },
        openAppearance: { pushControllerImpl?(solarAppearanceController(context: context)) },
        openArchive: { pushControllerImpl?(solarMessageArchiveController(context: context)) },
        openRadar: { pushControllerImpl?(solarActivityRadarController(context: context)) }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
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
            entries: solarHubEntries(settings: settings),
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    pushControllerImpl = { [weak controller] c in
        controller?.push(c)
    }
    return controller
}

// MARK: - 1. Ghost Mode Controller

private final class SolarBoolArguments {
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let customAction: ((Int) -> Void)?

    init(toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void, customAction: ((Int) -> Void)? = nil) {
        self.toggle = toggle
        self.customAction = customAction
    }
}

private enum SolarGhostSection: Int32 {
    case toggles
    case presets
}

private enum SolarGhostEntry: ItemListNodeEntry {
    case header
    case hideRead(Bool)
    case hideStories(Bool)
    case hideOnline(Bool)
    case hideTyping(Bool)
    case hideUpload(Bool)
    case eternalOnline(Bool)
    case markReadAfterSend(Bool)
    case silentSend(Bool)
    case footer
    case enableAll
    case disableAll

    var section: ItemListSectionId {
        switch self {
        case .header, .hideRead, .hideStories, .hideOnline, .hideTyping, .hideUpload, .eternalOnline, .markReadAfterSend, .silentSend, .footer:
            return SolarGhostSection.toggles.rawValue
        case .enableAll, .disableAll:
            return SolarGhostSection.presets.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .header: return 0
        case .hideRead: return 1
        case .hideStories: return 2
        case .hideOnline: return 3
        case .hideTyping: return 4
        case .hideUpload: return 5
        case .eternalOnline: return 6
        case .markReadAfterSend: return 7
        case .silentSend: return 8
        case .footer: return 9
        case .enableAll: return 10
        case .disableAll: return 11
        }
    }

    static func < (lhs: SolarGhostEntry, rhs: SolarGhostEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarBoolArguments
        switch self {
        case .header:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "СЕТЕВАЯ НЕВИДИМОСТЬ", sectionId: self.section)
        case let .hideRead(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Не читать сообщения (readHistory)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideReadReceipts, $0) })
        case let .hideStories(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Не отправлять просмотры сторис", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideStoryViews, $0) })
        case let .hideOnline(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Скрывать онлайн-статус", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideOnline, $0) })
        case let .hideTyping(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Скрывать «печатает...»", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideTyping, $0) })
        case let .hideUpload(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Скрывать отправку фото/видео/ГС", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideUploadProgress, $0) })
        case let .eternalOnline(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Вечный онлайн (Eternal Online)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.eternalOnline, $0) })
        case let .markReadAfterSend(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Читать чат при отправке ответа", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.markReadAfterSend, $0) })
        case let .silentSend(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Отправка без звука в Ghost-режиме", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.silentSendInGhostMode, $0) })
        case .footer:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Подавляет исходящие MTProto-запросы прямо в TelegramCore. При включённом «Скрывать онлайн» вечный онлайн блокируется."), sectionId: self.section)
        case .enableAll:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Включить полный Ghost Mode", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.customAction?(1) })
        case .disableAll:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Отключить все флаги призрака", kind: .destructive, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.customAction?(0) })
        }
    }
}

public func solarGhostModeController(context: AccountContext) -> ViewController {
    var presentUndoImpl: ((UndoOverlayContent) -> Void)?

    let arguments = SolarBoolArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        customAction: { action in
            let enable = action == 1
            SolarSettingsStore.shared.update { s in
                s.ghostHideReadReceipts = enable
                s.ghostHideStoryViews = enable
                s.ghostHideOnline = enable
                s.ghostHideTyping = enable
                s.ghostHideUploadProgress = enable
                if enable {
                    s.eternalOnline = false
                }
            }
            presentUndoImpl?(.succeed(text: enable ? "Полный Ghost Mode включён" : "Ghost Mode отключён", timeout: nil, customUndoText: nil))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let entries: [SolarGhostEntry] = [
            .header,
            .hideRead(settings.ghostHideReadReceipts),
            .hideStories(settings.ghostHideStoryViews),
            .hideOnline(settings.ghostHideOnline),
            .hideTyping(settings.ghostHideTyping),
            .hideUpload(settings.ghostHideUploadProgress),
            .eternalOnline(settings.eternalOnline),
            .markReadAfterSend(settings.markReadAfterSend),
            .silentSend(settings.silentSendInGhostMode),
            .footer,
            .enableAll,
            .disableAll
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text("Режим призрака"),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    presentUndoImpl = { [weak controller] content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }
    return controller
}

// MARK: - 2. Anti-Recall & History Controller

private final class SolarAntiRecallArguments {
    let selectMode: (SolarDeletedSaveMode) -> Void
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let setPrefix: (String) -> Void
    let setEditLabel: (String) -> Void
    let openArchive: () -> Void

    init(
        selectMode: @escaping (SolarDeletedSaveMode) -> Void,
        toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void,
        setPrefix: @escaping (String) -> Void,
        setEditLabel: @escaping (String) -> Void,
        openArchive: @escaping () -> Void
    ) {
        self.selectMode = selectMode
        self.toggle = toggle
        self.setPrefix = setPrefix
        self.setEditLabel = setEditLabel
        self.openArchive = openArchive
    }
}

private enum SolarAntiRecallSection: Int32 {
    case mode
    case options
    case labels
    case archive
}

private enum SolarAntiRecallEntry: ItemListNodeEntry {
    case modeHeader
    case modeOff(Bool)
    case modeUntilRestart(Bool)
    case modePersistent(Bool)
    case modeFooter

    case optionsHeader
    case saveEdits(Bool)
    case saveForBots(Bool)
    case saveMedia(Bool)
    case semiTransparent(Bool)

    case labelsHeader
    case deletedPrefix(String)
    case editedLabel(String)

    case openArchive(String)

    var section: ItemListSectionId {
        switch self {
        case .modeHeader, .modeOff, .modeUntilRestart, .modePersistent, .modeFooter:
            return SolarAntiRecallSection.mode.rawValue
        case .optionsHeader, .saveEdits, .saveForBots, .saveMedia, .semiTransparent:
            return SolarAntiRecallSection.options.rawValue
        case .labelsHeader, .deletedPrefix, .editedLabel:
            return SolarAntiRecallSection.labels.rawValue
        case .openArchive:
            return SolarAntiRecallSection.archive.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .modeHeader: return 0
        case .modeOff: return 1
        case .modeUntilRestart: return 2
        case .modePersistent: return 3
        case .modeFooter: return 4
        case .optionsHeader: return 10
        case .saveEdits: return 11
        case .saveForBots: return 12
        case .saveMedia: return 13
        case .semiTransparent: return 14
        case .labelsHeader: return 20
        case .deletedPrefix: return 21
        case .editedLabel: return 22
        case .openArchive: return 30
        }
    }

    static func < (lhs: SolarAntiRecallEntry, rhs: SolarAntiRecallEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarAntiRecallArguments
        switch self {
        case .modeHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "РЕЖИМ СОХРАНЕНИЯ УДАЛЁННЫХ", sectionId: self.section)
        case let .modeOff(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Выкл", titleColor: selected ? .accent : .primary, label: selected ? "Активно" : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.selectMode(.off) })
        case let .modeUntilRestart(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Только до перезахода", titleColor: selected ? .accent : .primary, label: selected ? "Активно" : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.selectMode(.untilRestart) })
        case let .modePersistent(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Навсегда (перезаход)", titleColor: selected ? .accent : .primary, label: selected ? "Активно" : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.selectMode(.persistent) })
        case .modeFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("• «Только до перезахода»: сообщение остаётся с пометкой 🧹 пока приложение открыто, а после перезахода удаляется из Postbox и базы.\n• «Навсегда (перезаход)»: сохраняется в Postbox и на диск в архив постоянно, переживает перезапуск iPhone."), sectionId: self.section)

        case .optionsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ПАРАМЕТРЫ АРХИВАЦИИ", sectionId: self.section)
        case let .saveEdits(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "История редактирований", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveEditHistory, $0) })
        case let .saveForBots(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Сохранять удалённое у ботов", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveForBots, $0) })
        case let .saveMedia(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Копировать медиа на диск при удалении", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveMediaOnDelete, $0) })
        case let .semiTransparent(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Полупрозрачный вид удалённых", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.semiTransparentDeleted, $0) })

        case .labelsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ПОМЕТКИ В ЧАТЕ", sectionId: self.section)
        case let .deletedPrefix(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: .glass, title: NSAttributedString(string: "Префикс", font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor), text: value, placeholder: "🧹", type: .regular(capitalization: false, autocorrection: false), returnKeyType: .done, clearType: .always, maxLength: 12, sectionId: self.section, textUpdated: { arguments.setPrefix($0) }, action: {})
        case let .editedLabel(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: .glass, title: NSAttributedString(string: "Метка", font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor), text: value, placeholder: "ред.", type: .regular(capitalization: false, autocorrection: false), returnKeyType: .done, clearType: .always, maxLength: 16, sectionId: self.section, textUpdated: { arguments.setEditLabel($0) }, action: {})

        case let .openArchive(summary):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Открыть архив сообщений", label: summary, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openArchive() })
        }
    }
}

public func solarAntiRecallController(context: AccountContext) -> ViewController {
    var pushControllerImpl: ((ViewController) -> Void)?

    let arguments = SolarAntiRecallArguments(
        selectMode: { mode in
            SolarSettingsStore.shared.update { s in s.deletedSaveMode = mode }
        },
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        setPrefix: { value in
            SolarSettingsStore.shared.update { s in s.deletedMessagePrefix = value }
        },
        setEditLabel: { value in
            SolarSettingsStore.shared.update { s in s.editedMessageLabel = value }
        },
        openArchive: {
            pushControllerImpl?(solarMessageArchiveController(context: context))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let stats = SolarMessageVault.shared.statsSummary()
        let entries: [SolarAntiRecallEntry] = [
            .modeHeader,
            .modeOff(settings.deletedSaveMode == .off),
            .modeUntilRestart(settings.deletedSaveMode == .untilRestart),
            .modePersistent(settings.deletedSaveMode == .persistent),
            .modeFooter,
            .optionsHeader,
            .saveEdits(settings.saveEditHistory),
            .saveForBots(settings.saveForBots),
            .saveMedia(settings.saveMediaOnDelete),
            .semiTransparent(settings.semiTransparentDeleted),
            .labelsHeader,
            .deletedPrefix(settings.deletedMessagePrefix),
            .editedLabel(settings.editedMessageLabel),
            .openArchive("\(stats.deletedCount + stats.editedCount) зап.")
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text("Анти-удаление"),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    pushControllerImpl = { [weak controller] c in
        controller?.push(c)
    }
    return controller
}

// MARK: - 3. OutgoingGuard Controller

private enum SolarOutgoingSection: Int32 {
    case textGuards
    case security
}

private enum SolarOutgoingEntry: ItemListNodeEntry {
    case textHeader
    case stripTracking(Bool)
    case antiCaps(Bool)
    case textReplacements(Bool)
    case panguSpacing(Bool)
    case stripDisclaimer(Bool)
    case textFooter

    case securityHeader
    case codeLeakGuard(Bool)
    case approveCodeOnce
    case forwardNoAuthor(Bool)
    case deleteForAll(Bool)
    case securityFooter

    var section: ItemListSectionId {
        switch self {
        case .textHeader, .stripTracking, .antiCaps, .textReplacements, .panguSpacing, .stripDisclaimer, .textFooter:
            return SolarOutgoingSection.textGuards.rawValue
        case .securityHeader, .codeLeakGuard, .approveCodeOnce, .forwardNoAuthor, .deleteForAll, .securityFooter:
            return SolarOutgoingSection.security.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .textHeader: return 0
        case .stripTracking: return 1
        case .antiCaps: return 2
        case .textReplacements: return 3
        case .panguSpacing: return 4
        case .stripDisclaimer: return 5
        case .textFooter: return 6
        case .securityHeader: return 10
        case .codeLeakGuard: return 11
        case .approveCodeOnce: return 12
        case .forwardNoAuthor: return 13
        case .deleteForAll: return 14
        case .securityFooter: return 15
        }
    }

    static func < (lhs: SolarOutgoingEntry, rhs: SolarOutgoingEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarBoolArguments
        switch self {
        case .textHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ФИЛЬТР ИСХОДЯЩЕГО ТЕКСТА", sectionId: self.section)
        case let .stripTracking(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Очищать UTM / трекеры в ссылках", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.stripTrackingOnSend, $0) })
        case let .antiCaps(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Anti-Caps / исправление раскладки", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.antiCapsEnabled, $0) })
        case let .textReplacements(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Автозамены (->, --, ...)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.textReplacementsEnabled, $0) })
        case let .panguSpacing(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Пробелы CJK / Latin (Pangu)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.panguSpacingEnabled, $0) })
        case let .stripDisclaimer(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Удалять шаблоны дисклеймеров", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.stripForeignAgentDisclaimer, $0) })
        case .textFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Применяется автоматически при постановке сообщения в очередь EnqueueMessage."), sectionId: self.section)

        case .securityHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "БЕЗОПАСНОСТЬ И ПЕРЕСЫЛКА", sectionId: self.section)
        case let .codeLeakGuard(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Блокировать утечку кода входа (777000)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.loginCodeLeakGuard, $0) })
        case .approveCodeOnce:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Разрешить отправку кода на 15 сек", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.customAction?(1) })
        case let .forwardNoAuthor(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Пересылать без автора по умолчанию", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.forwardWithoutAuthor, $0) })
        case let .deleteForAll(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Удалять у всех по умолчанию", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.deleteForAllByDefault, $0) })
        case .securityFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("При обнаружении свежего 5-значного кода от сервисного чата Telegram (777000) сообщение блокируется до отправки."), sectionId: self.section)
        }
    }
}

public func solarOutgoingGuardController(context: AccountContext) -> ViewController {
    var presentUndoImpl: ((UndoOverlayContent) -> Void)?

    let arguments = SolarBoolArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        customAction: { _ in
            SolarOutgoingGuard.shared.approveCodeLeakOnce()
            presentUndoImpl?(.info(title: nil, text: "Отправка кода разрешена на 15 секунд", timeout: nil, customUndoText: nil))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let entries: [SolarOutgoingEntry] = [
            .textHeader,
            .stripTracking(settings.stripTrackingOnSend),
            .antiCaps(settings.antiCapsEnabled),
            .textReplacements(settings.textReplacementsEnabled),
            .panguSpacing(settings.panguSpacingEnabled),
            .stripDisclaimer(settings.stripForeignAgentDisclaimer),
            .textFooter,
            .securityHeader,
            .codeLeakGuard(settings.loginCodeLeakGuard),
            .approveCodeOnce,
            .forwardNoAuthor(settings.forwardWithoutAuthor),
            .deleteForAll(settings.deleteForAllByDefault),
            .securityFooter
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text("OutgoingGuard"),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    presentUndoImpl = { [weak controller] content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }
    return controller
}

// MARK: - 4. SolarGram Exclusives Controller

private final class SolarExclusivesArguments {
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let updateDuressPinDraft: (String) -> Void
    let saveDuressPin: () -> Void
    let resetDecoyMode: () -> Void
    let openRadar: () -> Void
    let openStoryHideList: () -> Void
    let openStoryFeedHideList: () -> Void
    let openAutoBanList: () -> Void
    let openHiddenChatsList: () -> Void

    init(
        toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void,
        updateDuressPinDraft: @escaping (String) -> Void,
        saveDuressPin: @escaping () -> Void,
        resetDecoyMode: @escaping () -> Void,
        openRadar: @escaping () -> Void,
        openStoryHideList: @escaping () -> Void,
        openStoryFeedHideList: @escaping () -> Void,
        openAutoBanList: @escaping () -> Void,
        openHiddenChatsList: @escaping () -> Void
    ) {
        self.toggle = toggle
        self.updateDuressPinDraft = updateDuressPinDraft
        self.saveDuressPin = saveDuressPin
        self.resetDecoyMode = resetDecoyMode
        self.openRadar = openRadar
        self.openStoryHideList = openStoryHideList
        self.openStoryFeedHideList = openStoryFeedHideList
        self.openAutoBanList = openAutoBanList
        self.openHiddenChatsList = openHiddenChatsList
    }
}

private enum SolarExclusivesSection: Int32 {
    case modules
    case duress
    case hiddenChats
}

private enum SolarExclusivesEntry: ItemListNodeEntry {
    case modulesHeader
    case chatStreaks(Bool)
    case activityRadar(Bool)
    case openRadar(Int)
    case storyAutoHide(Bool)
    case storyHideList(Int)
    case storyFeedHideList(Int)
    case channelAutoBan(Bool)
    case autoBanList(Int)

    case duressHeader
    case duressEnabled(Bool)
    case duressPinInput(String, Bool)
    case saveDuressPin
    case resetDecoy(Bool)
    case duressFooter

    case hiddenHeader
    case hiddenRevealed(Bool)
    case hiddenChatsList(Int)

    var section: ItemListSectionId {
        switch self {
        case .modulesHeader, .chatStreaks, .activityRadar, .openRadar, .storyAutoHide, .storyHideList, .storyFeedHideList, .channelAutoBan, .autoBanList:
            return SolarExclusivesSection.modules.rawValue
        case .duressHeader, .duressEnabled, .duressPinInput, .saveDuressPin, .resetDecoy, .duressFooter:
            return SolarExclusivesSection.duress.rawValue
        case .hiddenHeader, .hiddenRevealed, .hiddenChatsList:
            return SolarExclusivesSection.hiddenChats.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .modulesHeader: return 0
        case .chatStreaks: return 1
        case .activityRadar: return 2
        case .openRadar: return 3
        case .storyAutoHide: return 4
        case .storyHideList: return 5
        case .storyFeedHideList: return 6
        case .channelAutoBan: return 7
        case .autoBanList: return 8
        case .duressHeader: return 20
        case .duressEnabled: return 21
        case .duressPinInput: return 22
        case .saveDuressPin: return 23
        case .resetDecoy: return 24
        case .duressFooter: return 25
        case .hiddenHeader: return 40
        case .hiddenRevealed: return 41
        case .hiddenChatsList: return 42
        }
    }

    static func < (lhs: SolarExclusivesEntry, rhs: SolarExclusivesEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarExclusivesArguments
        switch self {
        case .modulesHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "МОДУЛИ И КОНТРОЛЬ", sectionId: self.section)
        case let .chatStreaks(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Огоньки в чатах (Streaks)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.chatStreaksEnabled, $0) })
        case let .activityRadar(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Радар активности (Онлайн/Оффлайн)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.activityRadarEnabled, $0) })
        case let .openRadar(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Журнал Радара активности", label: "\(count)", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openRadar() })
        case let .storyAutoHide(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Авто-скрытие моих сторис", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.storyAutoHideEnabled, $0) })
        case let .storyHideList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "От кого скрывать мои сторис", label: "\(count) ID", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openStoryHideList() })
        case let .storyFeedHideList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Скрытые сторис в ленте", label: "\(count) ID", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openStoryFeedHideList() })
        case let .channelAutoBan(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Auto-Ban Guard каналов", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.channelAutoBanEnabled, $0) })
        case let .autoBanList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Список ЧС каналов (Global Ban)", label: "\(count) ID", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openAutoBanList() })

        case .duressHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "DURESS PASSCODE (ЛОЖНЫЙ ВХОД)", sectionId: self.section)
        case let .duressEnabled(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Включить экстренный PIN", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.duressPasscodeEnabled, $0) })
        case let .duressPinInput(pin, hasSaved):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "PIN", font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: pin,
                placeholder: hasSaved ? "Задан (введите новый для смены)" : "Введите 4-8 цифр",
                type: .password,
                returnKeyType: .done,
                clearType: .always,
                maxLength: 16,
                sectionId: self.section,
                textUpdated: { arguments.updateDuressPinDraft($0) },
                action: { arguments.saveDuressPin() }
            )
        case .saveDuressPin:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Сохранить Duress PIN", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.saveDuressPin() })
        case let .resetDecoy(isActive):
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: isActive ? "Выключить активный Decoy Mode сейчас" : "Decoy Mode выключен", kind: isActive ? .destructive : .disabled, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                if isActive {
                    arguments.resetDecoyMode()
                }
            })
        case .duressFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("При вводе экстренного код-пароля на экране блокировки iPhone приложение откроется в ложном режиме (все чаты скрыты), пока не будет введён настоящий код-пароль."), sectionId: self.section)

        case .hiddenHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "СКРЫТЫЕ ЧАТЫ (HIDDEN CHATS)", sectionId: self.section)
        case let .hiddenRevealed(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Временно показывать скрытые чаты", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hiddenChatsRevealed, $0) })
        case let .hiddenChatsList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Управление скрытыми чатами", label: "\(count) ID", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openHiddenChatsList() })
        }
    }
}

public func solarExclusivesController(context: AccountContext) -> ViewController {
    let pinAtomic = Atomic<String>(value: "")
    let pinPromise = ValuePromise<String>("", ignoreRepeated: true)

    var pushControllerImpl: ((ViewController) -> Void)?
    var presentUndoImpl: ((UndoOverlayContent) -> Void)?

    let arguments = SolarExclusivesArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        updateDuressPinDraft: { next in
            _ = pinAtomic.swap(next)
            pinPromise.set(next)
        },
        saveDuressPin: {
            let code = pinAtomic.with { $0 }.trimmingCharacters(in: .whitespacesAndNewlines)
            guard code.count >= 4 else {
                presentUndoImpl?(.info(title: nil, text: "Минимум 4 символа для Duress PIN", timeout: nil, customUndoText: nil))
                return
            }
            let hash = SolarDuressSecurity.hashPin(code)
            SolarSettingsStore.shared.update { s in
                s.duressPinHash = hash
                s.duressPasscodeEnabled = true
            }
            _ = pinAtomic.swap("")
            pinPromise.set("")
            presentUndoImpl?(.succeed(text: "Duress PIN сохранён (SHA-256)", timeout: nil, customUndoText: nil))
        },
        resetDecoyMode: {
            SolarSettingsStore.shared.update { s in s.decoyModeActive = false }
            presentUndoImpl?(.succeed(text: "Decoy Mode сброшен", timeout: nil, customUndoText: nil))
        },
        openRadar: {
            pushControllerImpl?(solarActivityRadarController(context: context))
        },
        openStoryHideList: {
            pushControllerImpl?(solarIdListManagerController(
                context: context,
                title: "Скрывать мои сторис",
                footer: "Выбранные пользователи автоматически исключаются из новых историй, а кнопка выше применяет список ко всем уже опубликованным сторис.",
                keyPath: \.autoHideStoryUserIds,
                batchAction: .applyStoryAutoHide
            ))
        },
        openStoryFeedHideList: {
            pushControllerImpl?(solarIdListManagerController(
                context: context,
                title: "Скрыть сторис в ленте",
                footer: "Истории этих пользователей и каналов не отображаются в верхней ленте чатов (поддерживаются Bot API ID с -100...).",
                keyPath: \.storyFeedHiddenPeerIds,
                batchAction: .none,
                storesEncodedPeerIds: true
            ))
        },
        openAutoBanList: {
            pushControllerImpl?(solarIdListManagerController(
                context: context,
                title: "ЧС каналов (Auto-Ban)",
                footer: "Нажмите на ID из списка, чтобы мгновенно забанить пользователя во всех ваших каналах, где вы владелец или админ с правом бана.",
                keyPath: \.channelBlockedUserIds,
                batchAction: .banInAllChannels
            ))
        },
        openHiddenChatsList: {
            pushControllerImpl?(solarIdListManagerController(
                context: context,
                title: "Скрытые чаты",
                footer: "Чаты из этого списка скрыты из списка диалогов, если не включён тумблер временного показа (поддерживаются ID пользователей и -100... каналов/групп).",
                keyPath: \.hiddenChatIds,
                batchAction: .none,
                storesEncodedPeerIds: true
            ))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        pinPromise.get()
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, pinDraft -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let entries: [SolarExclusivesEntry] = [
            .modulesHeader,
            .chatStreaks(settings.chatStreaksEnabled),
            .activityRadar(settings.activityRadarEnabled),
            .openRadar(SolarActivityRadarStore.shared.events().count),
            .storyAutoHide(settings.storyAutoHideEnabled),
            .storyHideList(settings.autoHideStoryUserIds.count),
            .storyFeedHideList(settings.storyFeedHiddenPeerIds.count),
            .channelAutoBan(settings.channelAutoBanEnabled),
            .autoBanList(settings.channelBlockedUserIds.count),
            .duressHeader,
            .duressEnabled(settings.duressPasscodeEnabled),
            .duressPinInput(pinDraft, !settings.duressPinHash.isEmpty),
            .saveDuressPin,
            .resetDecoy(settings.decoyModeActive),
            .duressFooter,
            .hiddenHeader,
            .hiddenRevealed(settings.hiddenChatsRevealed),
            .hiddenChatsList(settings.hiddenChatIds.count)
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text("Эксклюзивы SolarGram"),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    pushControllerImpl = { [weak controller] c in
        controller?.push(c)
    }
    presentUndoImpl = { [weak controller] content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }
    return controller
}

// MARK: - 5. Filters & Content Controller

private enum SolarFiltersSection: Int32 {
    case regex
    case content
}

private enum SolarFiltersEntry: ItemListNodeEntry {
    case regexHeader
    case regexEnabled(Bool)
    case regexIncludeChats(Bool)
    case regexCaseInsensitive(Bool)
    case managePatterns(Int)
    case filterZalgo(Bool)

    case contentHeader
    case disableAds(Bool)
    case disableStories(Bool)
    case forcedCopy(Bool)
    case localPremium(Bool)
    case streamerMode(Bool)
    case contentFooter

    var section: ItemListSectionId {
        switch self {
        case .regexHeader, .regexEnabled, .regexIncludeChats, .regexCaseInsensitive, .managePatterns, .filterZalgo:
            return SolarFiltersSection.regex.rawValue
        case .contentHeader, .disableAds, .disableStories, .forcedCopy, .localPremium, .streamerMode, .contentFooter:
            return SolarFiltersSection.content.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .regexHeader: return 0
        case .regexEnabled: return 1
        case .regexIncludeChats: return 2
        case .regexCaseInsensitive: return 3
        case .managePatterns: return 4
        case .filterZalgo: return 5
        case .contentHeader: return 10
        case .disableAds: return 11
        case .disableStories: return 12
        case .forcedCopy: return 13
        case .localPremium: return 14
        case .streamerMode: return 15
        case .contentFooter: return 16
        }
    }

    static func < (lhs: SolarFiltersEntry, rhs: SolarFiltersEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarBoolArguments
        switch self {
        case .regexHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ФИЛЬТРАЦИЯ СООБЩЕНИЙ", sectionId: self.section)
        case let .regexEnabled(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Regex-фильтры сообщений", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.regexFiltersEnabled, $0) })
        case let .regexIncludeChats(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Применять Regex и в личных чатах", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.regexIncludeChats, $0) })
        case let .regexCaseInsensitive(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Игнорировать регистр", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.regexCaseInsensitive, $0) })
        case let .managePatterns(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Редактор Regex-правил", label: "\(count)", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.customAction?(1) })
        case let .filterZalgo(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Очищать Zalgo-текст", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.filterZalgo, $0) })

        case .contentHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "КОНТЕНТ И КЛИЕНТСКИЕ ФЛАГИ", sectionId: self.section)
        case let .disableAds(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Убрать рекламу в каналах", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableAds, $0) })
        case let .disableStories(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Скрыть панель историй в списке чатов", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableStories, $0) })
        case let .forcedCopy(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Принудительное копирование", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.forcedCopy, $0) })
        case let .localPremium(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Локальный Premium (без серверных лимитов)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.localPremium, $0) })
        case let .streamerMode(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Режим стримера (маскировка)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.streamerMode, $0) })
        case .contentFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Принудительное копирование работает для обычных каналов и групп, не затрагивая Секретные чаты."), sectionId: self.section)
        }
    }
}

public func solarFiltersController(context: AccountContext) -> ViewController {
    var pushControllerImpl: ((ViewController) -> Void)?

    let arguments = SolarBoolArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        customAction: { _ in
            pushControllerImpl?(solarRegexFiltersManagerController(context: context))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let entries: [SolarFiltersEntry] = [
            .regexHeader,
            .regexEnabled(settings.regexFiltersEnabled),
            .regexIncludeChats(settings.regexIncludeChats),
            .regexCaseInsensitive(settings.regexCaseInsensitive),
            .managePatterns(settings.regexPatterns.count),
            .filterZalgo(settings.filterZalgo),
            .contentHeader,
            .disableAds(settings.disableAds),
            .disableStories(settings.disableStories),
            .forcedCopy(settings.forcedCopy),
            .localPremium(settings.localPremium),
            .streamerMode(settings.streamerMode),
            .contentFooter
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text("Фильтры и контент"),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    pushControllerImpl = { [weak controller] c in
        controller?.push(c)
    }
    return controller
}

// MARK: - 6. Appearance & Helpers Controller

private final class SolarAppearanceArguments {
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let setPeerIdMode: (SolarPeerIdDisplayMode) -> Void

    init(
        toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void,
        setPeerIdMode: @escaping (SolarPeerIdDisplayMode) -> Void
    ) {
        self.toggle = toggle
        self.setPeerIdMode = setPeerIdMode
    }
}

private enum SolarAppearanceSection: Int32 {
    case display
    case peerIdFormat
    case confirmations
}

private enum SolarAppearanceEntry: ItemListNodeEntry {
    case displayHeader
    case showSeconds(Bool)
    case disableRounding(Bool)

    case peerIdHeader
    case peerIdHidden(Bool)
    case peerIdBotApi(Bool)
    case peerIdRaw(Bool)

    case confirmHeader
    case confirmStickers(Bool)
    case confirmGif(Bool)
    case confirmVoice(Bool)
    case confirmRound(Bool)

    var section: ItemListSectionId {
        switch self {
        case .displayHeader, .showSeconds, .disableRounding:
            return SolarAppearanceSection.display.rawValue
        case .peerIdHeader, .peerIdHidden, .peerIdBotApi, .peerIdRaw:
            return SolarAppearanceSection.peerIdFormat.rawValue
        case .confirmHeader, .confirmStickers, .confirmGif, .confirmVoice, .confirmRound:
            return SolarAppearanceSection.confirmations.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .displayHeader: return 0
        case .showSeconds: return 1
        case .disableRounding: return 2
        case .peerIdHeader: return 10
        case .peerIdHidden: return 11
        case .peerIdBotApi: return 12
        case .peerIdRaw: return 13
        case .confirmHeader: return 20
        case .confirmStickers: return 21
        case .confirmGif: return 22
        case .confirmVoice: return 23
        case .confirmRound: return 24
        }
    }

    static func < (lhs: SolarAppearanceEntry, rhs: SolarAppearanceEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarAppearanceArguments
        switch self {
        case .displayHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ОТОБРАЖЕНИЕ ЧИСЛА И ВРЕМЕНИ", sectionId: self.section)
        case let .showSeconds(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Показывать секунды в чатах", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showMessageSeconds, $0) })
        case let .disableRounding(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Точные числа (без 1.2K)", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableNumberRounding, $0) })

        case .peerIdHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "PEER ID В ПРОФИЛЯХ", sectionId: self.section)
        case let .peerIdHidden(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Скрыт", titleColor: selected ? .accent : .primary, label: selected ? "Активно" : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setPeerIdMode(.hidden) })
        case let .peerIdBotApi(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Bot API (-100...)", titleColor: selected ? .accent : .primary, label: selected ? "Активно" : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setPeerIdMode(.botApi) })
        case let .peerIdRaw(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Raw ID", titleColor: selected ? .accent : .primary, label: selected ? "Активно" : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setPeerIdMode(.rawId) })

        case .confirmHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ПОДТВЕРЖДЕНИЕ ОТПРАВКИ", sectionId: self.section)
        case let .confirmStickers(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Подтверждать отправку стикеров", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.stickerConfirmation, $0) })
        case let .confirmGif(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Подтверждать отправку GIF", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.gifConfirmation, $0) })
        case let .confirmVoice(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Подтверждать голосовые", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.voiceConfirmation, $0) })
        case let .confirmRound(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Подтверждать видеокружки", value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.roundConfirmation, $0) })
        }
    }
}

public func solarAppearanceController(context: AccountContext) -> ViewController {
    let arguments = SolarAppearanceArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        setPeerIdMode: { mode in
            SolarSettingsStore.shared.update { s in s.peerIdDisplayMode = mode }
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let entries: [SolarAppearanceEntry] = [
            .displayHeader,
            .showSeconds(settings.showMessageSeconds),
            .disableRounding(settings.disableNumberRounding),
            .peerIdHeader,
            .peerIdHidden(settings.peerIdDisplayMode == .hidden),
            .peerIdBotApi(settings.peerIdDisplayMode == .botApi),
            .peerIdRaw(settings.peerIdDisplayMode == .rawId),
            .confirmHeader,
            .confirmStickers(settings.stickerConfirmation),
            .confirmGif(settings.gifConfirmation),
            .confirmVoice(settings.voiceConfirmation),
            .confirmRound(settings.roundConfirmation)
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text("Интерфейс и помощники"),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    return ItemListController(context: context, state: signal)
}
