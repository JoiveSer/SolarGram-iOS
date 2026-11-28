import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext
import AlertUI
import UndoUI

private enum SolarArchiveFilter: Int, Equatable {
    case all = 0
    case deleted = 1
    case edited = 2
}

private final class SolarArchiveControllerArguments {
    let selectFilter: (SolarArchiveFilter) -> Void
    let openRecord: (SolarMessageRecord) -> Void
    let requestClearAll: () -> Void

    init(
        selectFilter: @escaping (SolarArchiveFilter) -> Void,
        openRecord: @escaping (SolarMessageRecord) -> Void,
        requestClearAll: @escaping () -> Void
    ) {
        self.selectFilter = selectFilter
        self.openRecord = openRecord
        self.requestClearAll = requestClearAll
    }
}

private enum SolarArchiveSection: Int32 {
    case filter
    case records
    case actions
}

private enum SolarArchiveEntry: ItemListNodeEntry {
    case filterHeader
    case filterOption(Int32, String, SolarArchiveFilter, Bool)
    case filterFooter(String)
    case recordsHeader(String)
    case record(Int32, SolarMessageRecord)
    case emptyNotice
    case clearAll

    var section: ItemListSectionId {
        switch self {
        case .filterHeader, .filterOption, .filterFooter:
            return SolarArchiveSection.filter.rawValue
        case .recordsHeader, .record, .emptyNotice:
            return SolarArchiveSection.records.rawValue
        case .clearAll:
            return SolarArchiveSection.actions.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .filterHeader: return 0
        case let .filterOption(idx, _, _, _): return 1 + idx
        case .filterFooter: return 10
        case .recordsHeader: return 20
        case .emptyNotice: return 21
        case let .record(idx, _): return 100 + idx
        case .clearAll: return 10000
        }
    }

    static func < (lhs: SolarArchiveEntry, rhs: SolarArchiveEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarArchiveControllerArguments
        switch self {
        case .filterHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ФИЛЬТР АРХИВА", sectionId: self.section)
        case let .filterOption(_, title, filter, selected):
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: title,
                titleColor: selected ? .accent : .primary,
                label: selected ? "●" : "",
                labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text,
                sectionId: self.section,
                style: .blocks,
                disclosureStyle: .none,
                action: {
                    arguments.selectFilter(filter)
                }
            )
        case let .filterFooter(text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        case let .recordsHeader(title):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: title, sectionId: self.section)
        case let .record(_, record):
            let kindBadge = record.kind == .deleted ? "🧹 Удалено" : "✏️ Правка"
            let ttlBadge = record.isSessionOnly ? "сессия" : "навсегда"
            let formatter = DateFormatter()
            formatter.dateFormat = "dd.MM HH:mm"
            let timeText = formatter.string(from: Date(timeIntervalSince1970: TimeInterval(record.capturedAt)))
            let preview = record.text
                .replacingOccurrences(of: "\n", with: " ")
                .prefix(46)
            let authorPart = record.authorName.isEmpty ? "" : "\(record.authorName): "
            let titleText = "\(record.peerTitle) • \(kindBadge) (\(ttlBadge))"
            let labelText = "\(timeText) • \(authorPart)\(preview)"
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: titleText,
                label: labelText,
                labelStyle: .multilineDetailText,
                sectionId: self.section,
                style: .blocks,
                disclosureStyle: .arrow,
                action: {
                    arguments.openRecord(record)
                }
            )
        case .emptyNotice:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Архив пока пуст. Удалённые сообщения и история редактирования появятся здесь автоматически."), sectionId: self.section)
        case .clearAll:
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: "Очистить весь архив SolarGram",
                kind: .destructive,
                alignment: .center,
                sectionId: self.section,
                style: .blocks,
                action: {
                    arguments.requestClearAll()
                }
            )
        }
    }
}

private func solarArchiveEntries(filter: SolarArchiveFilter, revision: Int) -> [SolarArchiveEntry] {
    _ = revision
    let stats = SolarMessageVault.shared.statsSummary()
    let deleted = SolarMessageVault.shared.deletedRecords()
    let edited = SolarMessageVault.shared.allEditedRecords()

    let records: [SolarMessageRecord]
    switch filter {
    case .all:
        records = (deleted + edited).sorted { $0.capturedAt > $1.capturedAt }
    case .deleted:
        records = deleted
    case .edited:
        records = edited
    }

    var entries: [SolarArchiveEntry] = [
        .filterHeader,
        .filterOption(0, "Все записи (\(deleted.count + edited.count))", .all, filter == .all),
        .filterOption(1, "Удалённые сообщения (\(stats.deletedCount))", .deleted, filter == .deleted),
        .filterOption(2, "История правок (\(stats.editedCount))", .edited, filter == .edited),
        .filterFooter("На диске (навсегда): \(stats.persistentCount) • В RAM (до перезахода): \(stats.sessionCount)"),
        .recordsHeader("ЗАПИСИ (\(min(records.count, 150)))"),
    ]

    if records.isEmpty {
        entries.append(.emptyNotice)
    } else {
        for (idx, record) in records.prefix(150).enumerated() {
            entries.append(.record(Int32(idx), record))
        }
    }

    entries.append(.clearAll)
    return entries
}

public func solarMessageArchiveController(context: AccountContext) -> ViewController {
    let filterPromise = ValuePromise<SolarArchiveFilter>(.all, ignoreRepeated: true)
    let revisionPromise = ValuePromise<Int>(0, ignoreRepeated: false)
    let currentRevision = Atomic<Int>(value: 0)

    var presentControllerImpl: ((ViewController, Any?) -> Void)?
    var presentUndoImpl: ((UndoOverlayContent) -> Void)?
    var presentActivityImpl: (([Any]) -> Void)?

    let arguments = SolarArchiveControllerArguments(
        selectFilter: { filter in
            filterPromise.set(filter)
        },
        openRecord: { record in
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let formatter = DateFormatter()
            formatter.dateFormat = "dd.MM.yyyy HH:mm:ss"
            let dateText = formatter.string(from: Date(timeIntervalSince1970: TimeInterval(record.capturedAt)))
            let kindLabel = record.kind == .deleted ? "Удалённое сообщение" : "Старая версия (правка)"
            let ttlLabel = record.isSessionOnly ? "Только до перезахода" : "Сохранено навсегда"
            var detailLines: [String] = [
                "Чат: \(record.peerTitle) (\(record.peerId))",
                "Тип: \(kindLabel) • \(ttlLabel)",
                "Зафиксировано: \(dateText)"
            ]
            if !record.authorName.isEmpty {
                detailLines.append("Автор: \(record.authorName)")
            }
            if !record.attachments.isEmpty {
                let attList = record.attachments.map { "\($0.displayName) (\($0.sizeBytes / 1024) КБ)" }.joined(separator: ", ")
                detailLines.append("Вложения: \(attList)")
            }
            detailLines.append("")
            detailLines.append(record.text.isEmpty ? "[без текста]" : record.text)
            let summaryText = detailLines.joined(separator: "\n")

            var actions: [TextAlertAction] = [
                TextAlertAction(type: .defaultAction, title: "Копировать текст", action: {
                    UIPasteboard.general.string = record.text.isEmpty ? summaryText : record.text
                    presentUndoImpl?(.copy(text: "Текст скопирован"))
                })
            ]

            let attachmentUrls = record.attachments.compactMap { SolarMessageVault.shared.attachmentURL(storedFileName: $0.storedFileName) }
            if !attachmentUrls.isEmpty {
                actions.append(TextAlertAction(type: .genericAction, title: "Экспортировать медиа (\(attachmentUrls.count))", action: {
                    presentActivityImpl?(attachmentUrls)
                }))
            }
            actions.append(TextAlertAction(type: .genericAction, title: presentationData.strings.Common_OK, action: {}))

            presentControllerImpl?(textAlertController(
                context: context,
                title: record.peerTitle,
                text: summaryText,
                actions: actions,
                actionLayout: .vertical
            ), nil)
        },
        requestClearAll: {
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let actionSheet = ActionSheetController(presentationData: presentationData)
            actionSheet.setItemGroups([
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: "Очистить весь архив SolarGram", color: .destructive, action: { [weak actionSheet] in
                        actionSheet?.dismissAnimated()
                        SolarMessageVault.shared.clearAll()
                        let next = currentRevision.modify { $0 + 1 }
                        revisionPromise.set(next)
                        presentUndoImpl?(.succeed(text: "Архив очищен", timeout: nil, customUndoText: nil))
                    })
                ]),
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: presentationData.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak actionSheet] in
                        actionSheet?.dismissAnimated()
                    })
                ])
            ])
            presentControllerImpl?(actionSheet, nil)
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        filterPromise.get(),
        revisionPromise.get()
    )
    |> deliverOnMainQueue
    |> map { presentationData, filter, revision -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let controllerState = ItemListControllerState(
            presentationData: itemListPresentationData,
            title: .text("Архив сообщений"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: itemListPresentationData,
            entries: solarArchiveEntries(filter: filter, revision: revision),
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    presentControllerImpl = { [weak controller] c, a in
        controller?.present(c, in: .window(.root), with: a)
    }
    presentUndoImpl = { [weak controller] content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }
    presentActivityImpl = { [weak controller] items in
        let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller?.view.window?.rootViewController?.present(activity, animated: true)
    }
    return controller
}

// MARK: - Activity Radar Controller

private final class SolarRadarArguments {
    let openEvent: (SolarActivityEvent) -> Void
    let clearEvents: () -> Void

    init(openEvent: @escaping (SolarActivityEvent) -> Void, clearEvents: @escaping () -> Void) {
        self.openEvent = openEvent
        self.clearEvents = clearEvents
    }
}

private enum SolarRadarSection: Int32 {
    case events
    case actions
}

private enum SolarRadarEntry: ItemListNodeEntry {
    case header(Int)
    case event(Int32, SolarActivityEvent)
    case empty
    case clear

    var section: ItemListSectionId {
        switch self {
        case .header, .event, .empty:
            return SolarRadarSection.events.rawValue
        case .clear:
            return SolarRadarSection.actions.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .header: return 0
        case .empty: return 1
        case let .event(idx, _): return 100 + idx
        case .clear: return 10000
        }
    }

    static func < (lhs: SolarRadarEntry, rhs: SolarRadarEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarRadarArguments
        switch self {
        case let .header(count):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ЖУРНАЛ РАДАРА (\(count))", sectionId: self.section)
        case let .event(_, event):
            let formatter = DateFormatter()
            formatter.dateFormat = "dd.MM HH:mm:ss"
            let timeStr = formatter.string(from: Date(timeIntervalSince1970: TimeInterval(event.timestamp)))
            let icon: String
            switch event.kind {
            case .online: icon = "🟢"
            case .offline: icon = "⚫️"
            case .message: icon = "💬"
            case .profileActivity: icon = "🛡️"
            case .autoBan: icon = "🔨"
            }
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: "\(icon) \(event.peerTitle)",
                label: "\(timeStr) • \(event.details)",
                labelStyle: .multilineDetailText,
                sectionId: self.section,
                style: .blocks,
                disclosureStyle: .none,
                action: {
                    arguments.openEvent(event)
                }
            )
        case .empty:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Событий пока нет. При активном Радаре фиксируются выходы в сеть/оффлайн, срабатывания Leak Guard и Auto-Ban."), sectionId: self.section)
        case .clear:
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: "Очистить журнал Радара",
                kind: .destructive,
                alignment: .center,
                sectionId: self.section,
                style: .blocks,
                action: {
                    arguments.clearEvents()
                }
            )
        }
    }
}

public func solarActivityRadarController(context: AccountContext) -> ViewController {
    let revisionPromise = ValuePromise<Int>(0, ignoreRepeated: false)
    let currentRevision = Atomic<Int>(value: 0)

    var presentUndoImpl: ((UndoOverlayContent) -> Void)?

    let arguments = SolarRadarArguments(
        openEvent: { event in
            UIPasteboard.general.string = "\(event.peerId)"
            presentUndoImpl?(.copy(text: "ID \(event.peerId) скопирован"))
        },
        clearEvents: {
            SolarActivityRadarStore.shared.clear()
            let next = currentRevision.modify { $0 + 1 }
            revisionPromise.set(next)
            presentUndoImpl?(.succeed(text: "Журнал Радара очищен", timeout: nil, customUndoText: nil))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        revisionPromise.get()
    )
    |> deliverOnMainQueue
    |> map { presentationData, _ -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let events = SolarActivityRadarStore.shared.events()
        var entries: [SolarRadarEntry] = [.header(events.count)]
        if events.isEmpty {
            entries.append(.empty)
        } else {
            for (idx, event) in events.prefix(150).enumerated() {
                entries.append(.event(Int32(idx), event))
            }
        }
        entries.append(.clear)

        let controllerState = ItemListControllerState(
            presentationData: itemListPresentationData,
            title: .text("Радар активности"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: itemListPresentationData,
            entries: entries,
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    presentUndoImpl = { [weak controller] content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }
    return controller
}

// MARK: - Numeric Peer/User ID List Manager Controller

public enum SolarIdListBatchAction {
    case none
    case applyStoryAutoHide
    case banInAllChannels
}

private final class SolarIdListArguments {
    let updateDraft: (String) -> Void
    let addDraft: () -> Void
    let removeId: (Int64) -> Void
    let runBatchForId: ((Int64) -> Void)?
    let runGlobalBatch: (() -> Void)?

    init(
        updateDraft: @escaping (String) -> Void,
        addDraft: @escaping () -> Void,
        removeId: @escaping (Int64) -> Void,
        runBatchForId: ((Int64) -> Void)?,
        runGlobalBatch: (() -> Void)?
    ) {
        self.updateDraft = updateDraft
        self.addDraft = addDraft
        self.removeId = removeId
        self.runBatchForId = runBatchForId
        self.runGlobalBatch = runGlobalBatch
    }
}

private enum SolarIdListSection: Int32 {
    case add
    case items
}

private enum SolarIdListEntry: ItemListNodeEntry {
    case addHeader
    case inputField(String)
    case addButton
    case batchButton(String)
    case footer(String)
    case listHeader(Int)
    case idRow(Int32, Int64, String, Bool)
    case emptyNotice

    var section: ItemListSectionId {
        switch self {
        case .addHeader, .inputField, .addButton, .batchButton, .footer:
            return SolarIdListSection.add.rawValue
        case .listHeader, .idRow, .emptyNotice:
            return SolarIdListSection.items.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .addHeader: return 0
        case .inputField: return 1
        case .addButton: return 2
        case .batchButton: return 3
        case .footer: return 4
        case .listHeader: return 10
        case .emptyNotice: return 11
        case let .idRow(idx, _, _, _): return 100 + idx
        }
    }

    static func < (lhs: SolarIdListEntry, rhs: SolarIdListEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarIdListArguments
        switch self {
        case .addHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ДОБАВИТЬ ID", sectionId: self.section)
        case let .inputField(value):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "ID", font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: value,
                placeholder: "Например: 123456789 или -100...",
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .done,
                clearType: .always,
                sectionId: self.section,
                textUpdated: { next in
                    arguments.updateDraft(next)
                },
                action: {
                    arguments.addDraft()
                }
            )
        case .addButton:
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: "Добавить в список",
                kind: .generic,
                alignment: .natural,
                sectionId: self.section,
                style: .blocks,
                action: {
                    arguments.addDraft()
                }
            )
        case let .batchButton(title):
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: title,
                kind: .generic,
                alignment: .natural,
                sectionId: self.section,
                style: .blocks,
                action: {
                    arguments.runGlobalBatch?()
                }
            )
        case let .footer(text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        case let .listHeader(count):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "АКТИВНЫЙ СПИСОК (\(count))", sectionId: self.section)
        case let .idRow(_, idValue, displayTitle, supportsBan):
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: displayTitle,
                label: supportsBan ? "Действия" : "Удалить",
                labelStyle: .detailText,
                sectionId: self.section,
                style: .blocks,
                disclosureStyle: .none,
                action: {
                    if supportsBan {
                        arguments.runBatchForId?(idValue)
                    } else {
                        arguments.removeId(idValue)
                    }
                }
            )
        case .emptyNotice:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Список пуст. Вы также можете добавлять пользователей прямо из экрана их профиля («SolarGram: Защита и Сторис»)."), sectionId: self.section)
        }
    }
}

public func solarIdListManagerController(
    context: AccountContext,
    title: String,
    footer: String,
    keyPath: WritableKeyPath<SolarSettings, [Int64]>,
    batchAction: SolarIdListBatchAction,
    storesEncodedPeerIds: Bool = false
) -> ViewController {
    let draftAtomic = Atomic<String>(value: "")
    let draftPromise = ValuePromise<String>("", ignoreRepeated: true)

    var presentControllerImpl: ((ViewController, Any?) -> Void)?
    var presentUndoImpl: ((UndoOverlayContent) -> Void)?

    let addAction: () -> Void = {
        let trimmed = draftAtomic.with { $0 }.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsedId = context.engine.peers.solarParseStoredPeerId(trimmed, asEncodedPeerId: storesEncodedPeerIds) else {
            presentUndoImpl?(.info(title: nil, text: "Введите корректный числовой ID (например: 123456789 или -100...)", timeout: nil, customUndoText: nil))
            return
        }
        SolarSettingsStore.shared.update { settings in
            var list = settings[keyPath: keyPath]
            if !list.contains(parsedId) {
                list.append(parsedId)
                settings[keyPath: keyPath] = list
            }
        }
        _ = draftAtomic.swap("")
        draftPromise.set("")
        presentUndoImpl?(.succeed(text: "ID \(trimmed) добавлен", timeout: nil, customUndoText: nil))
    }

    let arguments = SolarIdListArguments(
        updateDraft: { next in
            _ = draftAtomic.swap(next)
            draftPromise.set(next)
        },
        addDraft: addAction,
        removeId: { idValue in
            SolarSettingsStore.shared.update { settings in
                var list = settings[keyPath: keyPath]
                list.removeAll { $0 == idValue }
                settings[keyPath: keyPath] = list
            }
            presentUndoImpl?(.succeed(text: "ID \(idValue) удалён", timeout: nil, customUndoText: nil))
        },
        runBatchForId: batchAction == .banInAllChannels ? { idValue in
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let sheet = ActionSheetController(presentationData: presentationData)
            sheet.setItemGroups([
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: "Забанить \(idValue) во всех моих каналах", color: .destructive, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                        let _ = (context.engine.peers.solarBanUserInAllOwnedChannels(userId: idValue)
                        |> deliverOnMainQueue).startStandalone(next: { count in
                            presentUndoImpl?(.succeed(text: "Забанен в \(count) каналах", timeout: nil, customUndoText: nil))
                        })
                    }),
                    ActionSheetButtonItem(title: "Удалить из списка", color: .accent, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                        SolarSettingsStore.shared.update { settings in
                            var list = settings[keyPath: keyPath]
                            list.removeAll { $0 == idValue }
                            settings[keyPath: keyPath] = list
                        }
                    })
                ]),
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: presentationData.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                    })
                ])
            ])
            presentControllerImpl?(sheet, nil)
        } : nil,
        runGlobalBatch: batchAction == .applyStoryAutoHide ? {
            let _ = (context.engine.messages.solarApplyStoryAutoHideToAll()
            |> deliverOnMainQueue).startStandalone(next: { updated in
                presentUndoImpl?(.succeed(text: "Скрытие применено (сторис обновлено: \(updated))", timeout: nil, customUndoText: nil))
            })
        } : nil
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        draftPromise.get()
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, draft -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let ids = settings[keyPath: keyPath]
        var entries: [SolarIdListEntry] = [
            .addHeader,
            .inputField(draft),
            .addButton
        ]
        if batchAction == .applyStoryAutoHide && !ids.isEmpty {
            entries.append(.batchButton("Применить ко всем моим активным сторис"))
        }
        entries.append(.footer(footer))
        entries.append(.listHeader(ids.count))
        if ids.isEmpty {
            entries.append(.emptyNotice)
        } else {
            for (idx, value) in ids.enumerated() {
                let displayTitle = context.engine.peers.solarFormatStoredIdForDisplay(value, isEncodedPeerId: storesEncodedPeerIds)
                entries.append(.idRow(Int32(idx), value, displayTitle, batchAction == .banInAllChannels))
            }
        }

        let controllerState = ItemListControllerState(
            presentationData: itemListPresentationData,
            title: .text(title),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: itemListPresentationData,
            entries: entries,
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    presentControllerImpl = { [weak controller] c, a in
        controller?.present(c, in: .window(.root), with: a)
    }
    presentUndoImpl = { [weak controller] content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }
    return controller
}

// MARK: - Regex Filters Manager Controller

private final class SolarRegexListArguments {
    let updateDraft: (String) -> Void
    let addPattern: () -> Void
    let removePatternAt: (Int) -> Void

    init(
        updateDraft: @escaping (String) -> Void,
        addPattern: @escaping () -> Void,
        removePatternAt: @escaping (Int) -> Void
    ) {
        self.updateDraft = updateDraft
        self.addPattern = addPattern
        self.removePatternAt = removePatternAt
    }
}

private enum SolarRegexListSection: Int32 {
    case add
    case patterns
}

private enum SolarRegexListEntry: ItemListNodeEntry {
    case addHeader
    case input(String)
    case addButton
    case footer
    case listHeader(Int)
    case pattern(Int32, String)
    case emptyNotice

    var section: ItemListSectionId {
        switch self {
        case .addHeader, .input, .addButton, .footer:
            return SolarRegexListSection.add.rawValue
        case .listHeader, .pattern, .emptyNotice:
            return SolarRegexListSection.patterns.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .addHeader: return 0
        case .input: return 1
        case .addButton: return 2
        case .footer: return 3
        case .listHeader: return 10
        case .emptyNotice: return 11
        case let .pattern(idx, _): return 100 + idx
        }
    }

    static func < (lhs: SolarRegexListEntry, rhs: SolarRegexListEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarRegexListArguments
        switch self {
        case .addHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ДОБАВИТЬ REGEX", sectionId: self.section)
        case let .input(value):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "Шаблон", font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: value,
                placeholder: "(?i)ставки|казино|реклама",
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .done,
                clearType: .always,
                sectionId: self.section,
                textUpdated: { next in
                    arguments.updateDraft(next)
                },
                action: {
                    arguments.addPattern()
                }
            )
        case .addButton:
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: "Добавить Regex-правило",
                kind: .generic,
                alignment: .natural,
                sectionId: self.section,
                style: .blocks,
                action: {
                    arguments.addPattern()
                }
            )
        case .footer:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Сообщения, текст которых совпадает с любым из правил, скрываются в ленте чатов."), sectionId: self.section)
        case let .listHeader(count):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "ПРАВИЛА (\(count))", sectionId: self.section)
        case let .pattern(idx, pattern):
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: pattern,
                label: "Удалить",
                labelStyle: .detailText,
                sectionId: self.section,
                style: .blocks,
                disclosureStyle: .none,
                action: {
                    arguments.removePatternAt(Int(idx))
                }
            )
        case .emptyNotice:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Список Regex-фильтров пуст."), sectionId: self.section)
        }
    }
}

public func solarRegexFiltersManagerController(context: AccountContext) -> ViewController {
    let draftAtomic = Atomic<String>(value: "")
    let draftPromise = ValuePromise<String>("", ignoreRepeated: true)

    var presentUndoImpl: ((UndoOverlayContent) -> Void)?

    let addAction: () -> Void = {
        let pattern = draftAtomic.with { $0 }.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pattern.isEmpty else {
            presentUndoImpl?(.info(title: nil, text: "Введите регулярное выражение", timeout: nil, customUndoText: nil))
            return
        }
        guard (try? NSRegularExpression(pattern: pattern, options: [])) != nil else {
            presentUndoImpl?(.info(title: nil, text: "Синтаксическая ошибка в Regex", timeout: nil, customUndoText: nil))
            return
        }
        SolarSettingsStore.shared.update { settings in
            if !settings.regexPatterns.contains(pattern) {
                settings.regexPatterns.append(pattern)
            }
        }
        _ = draftAtomic.swap("")
        draftPromise.set("")
        presentUndoImpl?(.succeed(text: "Правило добавлено", timeout: nil, customUndoText: nil))
    }

    let arguments = SolarRegexListArguments(
        updateDraft: { next in
            _ = draftAtomic.swap(next)
            draftPromise.set(next)
        },
        addPattern: addAction,
        removePatternAt: { index in
            SolarSettingsStore.shared.update { settings in
                guard index >= 0 && index < settings.regexPatterns.count else { return }
                settings.regexPatterns.remove(at: index)
            }
            presentUndoImpl?(.succeed(text: "Правило удалено", timeout: nil, customUndoText: nil))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        draftPromise.get()
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, draft -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        var entries: [SolarRegexListEntry] = [
            .addHeader,
            .input(draft),
            .addButton,
            .footer,
            .listHeader(settings.regexPatterns.count)
        ]
        if settings.regexPatterns.isEmpty {
            entries.append(.emptyNotice)
        } else {
            for (idx, pattern) in settings.regexPatterns.enumerated() {
                entries.append(.pattern(Int32(idx), pattern))
            }
        }

        let controllerState = ItemListControllerState(
            presentationData: itemListPresentationData,
            title: .text("Regex-правила"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: itemListPresentationData,
            entries: entries,
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    presentUndoImpl = { [weak controller] content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }
    return controller
}
