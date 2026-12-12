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
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ФИЛЬТР АРХИВА"), sectionId: self.section)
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
            let kindBadge = record.kind == .deleted ? solarText("🧹 Удалено") : solarText("✏️ Правка")
            let ttlBadge = record.isSessionOnly ? solarText("до перезапуска") : solarText("навсегда")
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
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Архив пока пуст. Удалённые сообщения и история редактирования появятся здесь автоматически.")), sectionId: self.section)
        case .clearAll:
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: solarText("Очистить весь архив SolarGram"),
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
        .filterOption(0, solarText("Все записи (%@)", "\(deleted.count + edited.count)"), .all, filter == .all),
        .filterOption(1, solarText("Удалённые сообщения (%@)", "\(stats.deletedCount)"), .deleted, filter == .deleted),
        .filterOption(2, solarText("История правок (%@)", "\(stats.editedCount)"), .edited, filter == .edited),
        .filterFooter(solarText("На диске (навсегда): %@ • В памяти (до перезапуска): %@", "\(stats.persistentCount)", "\(stats.sessionCount)")),
        .recordsHeader(solarText("ЗАПИСИ (%@)", "\(min(records.count, 150))")),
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
            let kindLabel = record.kind == .deleted ? solarText("Удалённое сообщение") : solarText("Старая версия (правка)")
            let ttlLabel = record.isSessionOnly ? solarText("До перезапуска приложения") : solarText("Сохранено навсегда")
            var detailLines: [String] = [
                solarText("Чат: %@ (%@)", "\(record.peerTitle)", "\(record.peerId)"),
                solarText("Тип: %@ • %@", "\(kindLabel)", "\(ttlLabel)"),
                solarText("Сохранено: %@", "\(dateText)")
            ]
            if !record.authorName.isEmpty {
                detailLines.append(solarText("Автор: %@", "\(record.authorName)"))
            }
            if !record.attachments.isEmpty {
                let attList = record.attachments.map { solarText("%@ (%@ КБ)", "\($0.displayName)", "\($0.sizeBytes / 1024)") }.joined(separator: ", ")
                detailLines.append(solarText("Вложения: %@", "\(attList)"))
            }
            detailLines.append("")
            detailLines.append(record.text.isEmpty ? solarText("[без текста]") : record.text)
            let summaryText = detailLines.joined(separator: "\n")

            var actions: [TextAlertAction] = [
                TextAlertAction(type: .defaultAction, title: solarText("Копировать текст"), action: {
                    UIPasteboard.general.string = record.text.isEmpty ? summaryText : record.text
                    presentUndoImpl?(.copy(text: solarText("Текст скопирован")))
                })
            ]

            let attachmentUrls = record.attachments.compactMap { SolarMessageVault.shared.attachmentURL(storedFileName: $0.storedFileName) }
            if !attachmentUrls.isEmpty {
                actions.append(TextAlertAction(type: .genericAction, title: solarText("Экспортировать медиа (%@)", "\(attachmentUrls.count)"), action: {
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
                    ActionSheetButtonItem(title: solarText("Очистить весь архив SolarGram"), color: .destructive, action: { [weak actionSheet] in
                        actionSheet?.dismissAnimated()
                        SolarMessageVault.shared.clearAll()
                        let next = currentRevision.modify { $0 + 1 }
                        revisionPromise.set(next)
                        presentUndoImpl?(.succeed(text: solarText("Архив очищен"), timeout: nil, customUndoText: nil))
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
            title: .text(solarText("Архив сообщений")),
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
    case emptyHistory
    case clear

    var section: ItemListSectionId {
        switch self {
        case .header, .event, .empty, .emptyHistory:
            return SolarRadarSection.events.rawValue
        case .clear:
            return SolarRadarSection.actions.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .header: return 0
        case .empty: return 1
        case .emptyHistory: return 2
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
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ЖУРНАЛ РАДАРА (%@)", "\(count)"), sectionId: self.section)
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
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Событий пока нет. Здесь появятся входы в сеть и выходы из неё, срабатывания защиты кода входа и автобана.")), sectionId: self.section)
        case .emptyHistory:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Пока ничего не записано. Журнал ведётся, когда включён радар активности.")), sectionId: self.section)
        case .clear:
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: solarText("Очистить журнал Радара"),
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

/// With `historyPeerId`, shows only when that person came online and went offline.
public func solarActivityRadarController(context: AccountContext, historyPeerId: Int64? = nil) -> ViewController {
    let revisionPromise = ValuePromise<Int>(0, ignoreRepeated: false)
    let currentRevision = Atomic<Int>(value: 0)

    var presentUndoImpl: ((UndoOverlayContent) -> Void)?

    let arguments = SolarRadarArguments(
        openEvent: { event in
            if historyPeerId != nil {
                return
            }
            UIPasteboard.general.string = "\(event.peerId)"
            presentUndoImpl?(.copy(text: solarText("ID %@ скопирован", "\(event.peerId)")))
        },
        clearEvents: {
            SolarActivityRadarStore.shared.clear()
            let next = currentRevision.modify { $0 + 1 }
            revisionPromise.set(next)
            presentUndoImpl?(.succeed(text: solarText("Журнал Радара очищен"), timeout: nil, customUndoText: nil))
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

        var events = SolarActivityRadarStore.shared.events(for: historyPeerId)
        if historyPeerId != nil {
            events.removeAll(where: { $0.kind != .online && $0.kind != .offline })
        }
        var entries: [SolarRadarEntry] = [.header(events.count)]
        if events.isEmpty {
            entries.append(historyPeerId != nil ? .emptyHistory : .empty)
        } else {
            for (idx, event) in events.prefix(150).enumerated() {
                entries.append(.event(Int32(idx), event))
            }
        }
        if historyPeerId == nil {
            entries.append(.clear)
        }

        let controllerState = ItemListControllerState(
            presentationData: itemListPresentationData,
            title: .text(historyPeerId != nil ? solarText("Когда был в сети") : solarText("Радар активности")),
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

// MARK: - Shared UI & Peer Resolution Helpers

internal final class SolarControllerBox: @unchecked Sendable {
    weak var controller: ViewController?
    init() {}
}

internal func solarTopMostHost(from controller: ViewController?) -> UIViewController? {
    guard let controller else { return nil }
    var host = controller.view.window?.rootViewController
    while let presented = host?.presentedViewController {
        host = presented
    }
    return host
}

private func solarResolveEnginePeerId(_ storedId: Int64, storesEncodedPeerIds: Bool) -> EnginePeer.Id {
    if storesEncodedPeerIds && (storedId >> 32) != 0 {
        return EnginePeer.Id(storedId)
    }
    let bare = abs(storedId & 0xFFFFFFFF)
    return EnginePeer.Id(namespace: Namespaces.Peer.CloudUser, id: EnginePeer.Id.Id._internalFromInt64Value(bare))
}

internal func solarPresentStreakEditorAlert(
    peerId64: Int64,
    peerTitle: String,
    controller: ViewController?,
    presentationData: PresentationData,
    onUpdated: @escaping (String) -> Void
) {
    guard let host = solarTopMostHost(from: controller) else { return }
    let existing = SolarStreakStore.shared.info(for: peerId64, isEligible: true)
    let currentStr = existing.map { "\($0.current)" } ?? "10"
    let bestStr = existing.map { "\($0.best)" } ?? currentStr

    let alert = UIAlertController(
        title: solarText("Изменить огонёк"),
        message: solarText("Чат: %@\nПервое поле: текущий огонёк в днях.\nВторое поле: рекорд (можно оставить пустым).", "\(peerTitle)"),
        preferredStyle: .alert
    )
    alert.addTextField { tf in
        tf.placeholder = solarText("Текущий огонёк, например 100")
        tf.keyboardType = .numberPad
        tf.text = currentStr
    }
    alert.addTextField { tf in
        tf.placeholder = solarText("Рекорд (необязательно)")
        tf.keyboardType = .numberPad
        tf.text = bestStr
    }

    alert.addAction(UIAlertAction(title: solarText("Сохранить"), style: .default) { [weak alert] _ in
        let curVal = Int((alert?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        let bestText = (alert?.textFields?.dropFirst().first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let bestVal = bestText.isEmpty ? nil : Int(bestText)
        SolarStreakStore.shared.setManualStreak(peerId: peerId64, current: curVal, best: bestVal, pinned: false, peerTitle: peerTitle)
        onUpdated(solarText("Огонёк установлен: 🔥%@", "\(max(0, curVal))"))
    })

    alert.addAction(UIAlertAction(title: solarText("Сохранить и закрепить 📌"), style: .default) { [weak alert] _ in
        let curVal = Int((alert?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        let bestText = (alert?.textFields?.dropFirst().first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let bestVal = bestText.isEmpty ? nil : Int(bestText)
        SolarStreakStore.shared.setManualStreak(peerId: peerId64, current: curVal, best: bestVal, pinned: true, peerTitle: peerTitle)
        onUpdated(solarText("Огонёк закреплён: 🔥%@ 📌", "\(max(0, curVal))"))
    })

    if existing != nil {
        alert.addAction(UIAlertAction(title: solarText("Сбросить огонёк"), style: .destructive) { _ in
            SolarStreakStore.shared.resetStreak(peerId: peerId64)
            onUpdated(solarText("Огонёк сброшен"))
        })
    }

    alert.addAction(UIAlertAction(title: presentationData.strings.Common_Cancel, style: .cancel, handler: nil))
    host.present(alert, animated: true)
}

// MARK: - Numeric Peer/User ID List Manager Controller (with Native Peer Picker)

public enum SolarIdListBatchAction {
    case none
    case applyStoryAutoHide
    case banInAllChannels
}

private final class SolarIdListArguments {
    let context: AccountContext
    let pickPeer: () -> Void
    let updateDraft: (String) -> Void
    let addDraft: () -> Void
    let removeId: (Int64) -> Void
    let runBatchForId: ((Int64) -> Void)?
    let runGlobalBatch: (() -> Void)?

    init(
        context: AccountContext,
        pickPeer: @escaping () -> Void,
        updateDraft: @escaping (String) -> Void,
        addDraft: @escaping () -> Void,
        removeId: @escaping (Int64) -> Void,
        runBatchForId: ((Int64) -> Void)?,
        runGlobalBatch: (() -> Void)?
    ) {
        self.context = context
        self.pickPeer = pickPeer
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
    case pickPeerButton
    case inputField(String)
    case addButton
    case batchButton(String)
    case footer(String)
    case listHeader(Int)
    case idRow(Int32, Int64, String, String, EnginePeer?, Bool)
    case emptyNotice

    var section: ItemListSectionId {
        switch self {
        case .addHeader, .pickPeerButton, .inputField, .addButton, .batchButton, .footer:
            return SolarIdListSection.add.rawValue
        case .listHeader, .idRow, .emptyNotice:
            return SolarIdListSection.items.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .addHeader: return 0
        case .pickPeerButton: return 1
        case .inputField: return 2
        case .addButton: return 3
        case .batchButton: return 4
        case .footer: return 5
        case .listHeader: return 10
        case .emptyNotice: return 11
        case let .idRow(idx, _, _, _, _, _): return 100 + idx
        }
    }

    static func < (lhs: SolarIdListEntry, rhs: SolarIdListEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarIdListArguments
        switch self {
        case .addHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ДОБАВИТЬ ИЗ ЧАТОВ ИЛИ ПО ID"), sectionId: self.section)
        case .pickPeerButton:
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: solarText("Выбрать чат или контакт..."),
                kind: .generic,
                alignment: .natural,
                sectionId: self.section,
                style: .blocks,
                action: {
                    arguments.pickPeer()
                }
            )
        case let .inputField(value):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "ID", font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: value,
                placeholder: solarText("Или введите ID: 123456789 / -100..."),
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
                title: solarText("Добавить по ID"),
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
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("СПИСОК (%@)", "\(count)"), sectionId: self.section)
        case let .idRow(_, idValue, title, subtitle, peer, supportsBan):
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                icon: nil,
                context: peer != nil ? arguments.context : nil,
                iconPeer: peer,
                title: title,
                label: supportsBan ? solarText("Действия") : subtitle,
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
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Список пуст. Выберите чат или контакт либо добавьте пользователя с экрана его профиля.")), sectionId: self.section)
        }
    }
}

public func solarIdListManagerController(
    context: AccountContext,
    title: String,
    footer: String,
    keyPath: WritableKeyPath<SolarSettings, [Int64]>,
    batchAction: SolarIdListBatchAction,
    storesEncodedPeerIds: Bool = false,
    onlyPrivateChats: Bool = false
) -> ViewController {
    let draftAtomic = Atomic<String>(value: "")
    let draftPromise = ValuePromise<String>("", ignoreRepeated: true)

    var pushControllerImpl: ((ViewController) -> Void)?
    var presentControllerImpl: ((ViewController, Any?) -> Void)?
    var presentUndoImpl: ((UndoOverlayContent) -> Void)?

    let addAction: () -> Void = {
        let trimmed = draftAtomic.with { $0 }.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsedId = context.engine.peers.solarParseStoredPeerId(trimmed, asEncodedPeerId: storesEncodedPeerIds) else {
            presentUndoImpl?(.info(title: nil, text: solarText("Введите числовой ID, например 123456789 или -100..."), timeout: nil, customUndoText: nil))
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
        presentUndoImpl?(.succeed(text: solarText("ID %@ добавлен", "\(trimmed)"), timeout: nil, customUndoText: nil))
    }

    let arguments = SolarIdListArguments(
        context: context,
        pickPeer: {
            var filter: ChatListNodePeersFilter = [.excludeSavedMessages]
            if onlyPrivateChats {
                filter.insert(.onlyPrivateChats)
            }
            let picker = context.sharedContext.makePeerSelectionController(PeerSelectionControllerParams(
                context: context,
                filter: filter,
                hasChatListSelector: !onlyPrivateChats,
                hasContactSelector: true,
                hasGlobalSearch: true,
                title: title
            ))
            picker.peerSelected = { [weak picker] peer, _ in
                picker?.dismiss()
                let value = storesEncodedPeerIds ? peer.id.toInt64() : peer.id.id._internalGetInt64Value()
                SolarSettingsStore.shared.update { settings in
                    var list = settings[keyPath: keyPath]
                    if !list.contains(value) {
                        list.append(value)
                        settings[keyPath: keyPath] = list
                    }
                }
                presentUndoImpl?(.succeed(text: solarText("Добавлен в список"), timeout: nil, customUndoText: nil))
            }
            pushControllerImpl?(picker)
        },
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
            presentUndoImpl?(.succeed(text: solarText("Запись удалена"), timeout: nil, customUndoText: nil))
        },
        runBatchForId: batchAction == .banInAllChannels ? { idValue in
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let sheet = ActionSheetController(presentationData: presentationData)
            sheet.setItemGroups([
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: solarText("Забанить %@ во всех моих каналах", "\(idValue)"), color: .destructive, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                        let _ = (context.engine.peers.solarBanUserInAllOwnedChannels(userId: idValue)
                        |> deliverOnMainQueue).startStandalone(next: { count in
                            presentUndoImpl?(.succeed(text: solarText("Забанен в каналах: %@", "\(count)"), timeout: nil, customUndoText: nil))
                        })
                    }),
                    ActionSheetButtonItem(title: solarText("Удалить из списка"), color: .accent, action: { [weak sheet] in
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
                presentUndoImpl?(.succeed(text: solarText("Готово. Обновлено историй: %@", "\(updated)"), timeout: nil, customUndoText: nil))
            })
        } : nil
    )

    let resolvedPeersSignal: Signal<[EnginePeer.Id: EnginePeer?], NoError> = SolarSettingsStore.shared.signal
    |> map { settings in
        return settings[keyPath: keyPath]
    }
    |> distinctUntilChanged
    |> mapToSignal { ids -> Signal<[EnginePeer.Id: EnginePeer?], NoError> in
        if ids.isEmpty {
            return .single([:])
        }
        let peerIds = ids.map { solarResolveEnginePeerId($0, storesEncodedPeerIds: storesEncodedPeerIds) }
        return context.engine.data.get(EngineDataMap(peerIds.map(TelegramEngine.EngineData.Item.Peer.Peer.init(id:))))
    }

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        draftPromise.get(),
        resolvedPeersSignal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, draft, resolvedPeers -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let ids = settings[keyPath: keyPath]
        var entries: [SolarIdListEntry] = [
            .addHeader,
            .pickPeerButton,
            .inputField(draft),
            .addButton
        ]
        if batchAction == .applyStoryAutoHide && !ids.isEmpty {
            entries.append(.batchButton(solarText("Применить ко всем моим активным историям")))
        }
        entries.append(.footer(footer))
        entries.append(.listHeader(ids.count))
        if ids.isEmpty {
            entries.append(.emptyNotice)
        } else {
            for (idx, value) in ids.enumerated() {
                let engineId = solarResolveEnginePeerId(value, storesEncodedPeerIds: storesEncodedPeerIds)
                let peer = resolvedPeers[engineId] ?? nil
                let idText = context.engine.peers.solarFormatStoredIdForDisplay(value, isEncodedPeerId: storesEncodedPeerIds)
                let titleText = peer?.displayTitle(strings: updatedPresentationData.strings, displayOrder: .firstLast) ?? idText
                let subtitleText = peer != nil ? solarText("%@ • Удалить", "\(idText)") : solarText("Удалить")
                entries.append(.idRow(Int32(idx), value, titleText, subtitleText, peer, batchAction == .banInAllChannels))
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
    pushControllerImpl = { [weak controller] c in
        controller?.push(c)
    }
    presentControllerImpl = { [weak controller] c, a in
        controller?.present(c, in: .window(.root), with: a)
    }
    presentUndoImpl = { [weak controller] content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }
    return controller
}

// MARK: - Admin Chat Streaks Manager Controller

private final class SolarStreaksManagerArguments {
    let context: AccountContext
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let pickMinDays: () -> Void
    let addViaPicker: () -> Void
    let addViaIdPrompt: () -> Void
    let editStreak: (Int64, String) -> Void
    let resetAll: () -> Void

    init(
        context: AccountContext,
        toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void,
        pickMinDays: @escaping () -> Void,
        addViaPicker: @escaping () -> Void,
        addViaIdPrompt: @escaping () -> Void,
        editStreak: @escaping (Int64, String) -> Void,
        resetAll: @escaping () -> Void
    ) {
        self.context = context
        self.toggle = toggle
        self.pickMinDays = pickMinDays
        self.addViaPicker = addViaPicker
        self.addViaIdPrompt = addViaIdPrompt
        self.editStreak = editStreak
        self.resetAll = resetAll
    }
}

private enum SolarStreaksSection: Int32 {
    case settings
    case adminActions
    case list
}

private enum SolarStreaksEntry: ItemListNodeEntry {
    case settingsHeader
    case enabled(Bool)
    case onlyPrivate(Bool)
    case minDays(Int)
    case settingsFooter

    case adminHeader
    case pickChatButton
    case addByIdButton
    case resetAllButton(Int)

    case listHeader(Int)
    case row(Int32, Int64, String, String, EnginePeer?)
    case emptyNotice

    var section: ItemListSectionId {
        switch self {
        case .settingsHeader, .enabled, .onlyPrivate, .minDays, .settingsFooter:
            return SolarStreaksSection.settings.rawValue
        case .adminHeader, .pickChatButton, .addByIdButton, .resetAllButton:
            return SolarStreaksSection.adminActions.rawValue
        case .listHeader, .row, .emptyNotice:
            return SolarStreaksSection.list.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .settingsHeader: return 0
        case .enabled: return 1
        case .onlyPrivate: return 2
        case .minDays: return 3
        case .settingsFooter: return 4
        case .adminHeader: return 10
        case .pickChatButton: return 11
        case .addByIdButton: return 12
        case .resetAllButton: return 13
        case .listHeader: return 20
        case .emptyNotice: return 21
        case let .row(idx, _, _, _, _): return 100 + idx
        }
    }

    static func < (lhs: SolarStreaksEntry, rhs: SolarStreaksEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarStreaksManagerArguments
        switch self {
        case .settingsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ПРАВИЛА ОГОНЬКОВ 🔥"), sectionId: self.section)
        case let .enabled(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Показывать огоньки в списке чатов"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.chatStreaksEnabled, $0) })
        case let .onlyPrivate(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Только в личных чатах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.streakOnlyPrivate, $0) })
        case let .minDays(days):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Показывать начиная с"), label: solarText("от %@ дн.", "\(days)"), labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.pickMinDays() })
        case .settingsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("День засчитывается, если за него написали оба. Избранное, боты, каналы и служебные чаты не учитываются.")), sectionId: self.section)

        case .adminHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("РЕДАКТОР ОГОНЬКОВ"), sectionId: self.section)
        case .pickChatButton:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Выбрать чат и задать огонёк..."), kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.addViaPicker() })
        case .addByIdButton:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Задать огонёк по ID..."), kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.addViaIdPrompt() })
        case let .resetAllButton(count):
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Сбросить все огоньки (%@)", "\(count)"), kind: count > 0 ? .destructive : .disabled, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                if count > 0 {
                    arguments.resetAll()
                }
            })

        case let .listHeader(count):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ОГОНЬКИ (%@)", "\(count)"), sectionId: self.section)
        case let .row(_, peerId, title, detail, peer):
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                icon: nil,
                context: peer != nil ? arguments.context : nil,
                iconPeer: peer,
                title: title,
                label: detail,
                labelStyle: .detailText,
                sectionId: self.section,
                style: .blocks,
                disclosureStyle: .arrow,
                action: {
                    arguments.editStreak(peerId, title)
                }
            )
        case .emptyNotice:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Огоньков пока нет. Переписывайтесь каждый день или задайте значение вручную.")), sectionId: self.section)
        }
    }
}

public func solarStreaksManagerController(context: AccountContext) -> ViewController {
    let controllerBox = SolarControllerBox()

    let presentUndo: (UndoOverlayContent) -> Void = { content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controllerBox.controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }

    let showEditor: (Int64, String) -> Void = { peerId64, peerTitle in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        solarPresentStreakEditorAlert(
            peerId64: peerId64,
            peerTitle: peerTitle,
            controller: controllerBox.controller,
            presentationData: presentationData,
            onUpdated: { message in
                presentUndo(.succeed(text: message, timeout: nil, customUndoText: nil))
            }
        )
    }

    let arguments = SolarStreaksManagerArguments(
        context: context,
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        pickMinDays: {
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let sheet = ActionSheetController(presentationData: presentationData)
            let choices = [1, 2, 3, 5, 7, 14, 30]
            let items = choices.map { days in
                ActionSheetButtonItem(title: solarText("От %@ дн.", "\(days)"), color: .accent, action: { [weak sheet] in
                    sheet?.dismissAnimated()
                    SolarSettingsStore.shared.update { s in s.streakMinDays = days }
                })
            }
            sheet.setItemGroups([
                ActionSheetItemGroup(items: items),
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: presentationData.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                    })
                ])
            ])
            controllerBox.controller?.present(sheet, in: .window(.root), with: nil)
        },
        addViaPicker: {
            let picker = context.sharedContext.makePeerSelectionController(PeerSelectionControllerParams(
                context: context,
                filter: [.excludeSavedMessages, .excludeBots],
                hasChatListSelector: true,
                hasContactSelector: true,
                hasGlobalSearch: true,
                title: solarText("Выберите чат для огонька 🔥")
            ))
            picker.peerSelected = { [weak picker] peer, _ in
                picker?.dismiss()
                let presentationData = context.sharedContext.currentPresentationData.with { $0 }
                let title = peer.displayTitle(strings: presentationData.strings, displayOrder: .firstLast)
                Queue.mainQueue().after(0.15) {
                    showEditor(peer.id.toInt64(), title)
                }
            }
            controllerBox.controller?.push(picker)
        },
        addViaIdPrompt: {
            guard let host = solarTopMostHost(from: controllerBox.controller) else { return }
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let alert = UIAlertController(
                title: solarText("Задать огонёк по ID"),
                message: solarText("Введите ID пользователя, канала или группы (например -100...)."),
                preferredStyle: .alert
            )
            alert.addTextField { tf in
                tf.placeholder = solarText("Например: 123456789 или -100...")
                tf.keyboardType = .numbersAndPunctuation
            }
            alert.addAction(UIAlertAction(title: solarText("Далее"), style: .default) { [weak alert] _ in
                let raw = (alert?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard let parsed = context.engine.peers.solarParseStoredPeerId(raw, asEncodedPeerId: true) else {
                    presentUndo(.info(title: nil, text: solarText("Некорректный ID"), timeout: nil, customUndoText: nil))
                    return
                }
                showEditor(parsed, solarText("Чат %@", "\(raw)"))
            })
            alert.addAction(UIAlertAction(title: presentationData.strings.Common_Cancel, style: .cancel, handler: nil))
            host.present(alert, animated: true)
        },
        editStreak: { peerId, peerTitle in
            showEditor(peerId, peerTitle)
        },
        resetAll: {
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let sheet = ActionSheetController(presentationData: presentationData)
            sheet.setItemGroups([
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: solarText("Сбросить все огоньки"), color: .destructive, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                        SolarStreakStore.shared.clearAllStreaks()
                        presentUndo(.info(title: nil, text: solarText("Все огоньки сброшены"), timeout: nil, customUndoText: nil))
                    })
                ]),
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: presentationData.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                    })
                ])
            ])
            controllerBox.controller?.present(sheet, in: .window(.root), with: nil)
        }
    )

    let resolvedPeersSignal: Signal<[EnginePeer.Id: EnginePeer?], NoError> = SolarStreakStore.shared.updatedSignal
    |> mapToSignal { _ -> Signal<[EnginePeer.Id: EnginePeer?], NoError> in
        let items = SolarStreakStore.shared.allStreaks()
        if items.isEmpty {
            return .single([:])
        }
        let ids = items.map { solarResolveEnginePeerId($0.peerId, storesEncodedPeerIds: true) }
        return context.engine.data.get(EngineDataMap(ids.map(TelegramEngine.EngineData.Item.Peer.Peer.init(id:))))
    }

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        SolarStreakStore.shared.updatedSignal,
        resolvedPeersSignal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, _, resolvedPeers -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let items = SolarStreakStore.shared.allStreaks()
        var entries: [SolarStreaksEntry] = [
            .settingsHeader,
            .enabled(settings.chatStreaksEnabled),
            .onlyPrivate(settings.streakOnlyPrivate),
            .minDays(settings.streakMinDays),
            .settingsFooter,
            .adminHeader,
            .pickChatButton,
            .addByIdButton,
            .resetAllButton(items.count),
            .listHeader(items.count)
        ]

        if items.isEmpty {
            entries.append(.emptyNotice)
        } else {
            for (idx, item) in items.enumerated() {
                let engineId = solarResolveEnginePeerId(item.peerId, storesEncodedPeerIds: true)
                let peer = resolvedPeers[engineId] ?? nil
                let fallbackId = context.engine.peers.solarFormatStoredIdForDisplay(item.peerId, isEncodedPeerId: true)
                let resolvedTitle = peer?.displayTitle(strings: updatedPresentationData.strings, displayOrder: .firstLast)
                    ?? (item.info.peerTitle.isEmpty ? solarText("Чат %@", "\(fallbackId)") : item.info.peerTitle)
                let pinned = item.info.isManualPinned || settings.streakPinnedPeerIds.contains(item.peerId)
                let pinMark = pinned ? " 📌" : ""
                let adminMark = item.info.isManualOverride ? " · Admin" : ""
                let detail = solarText("🔥 %@ дн. • макс %@%@%@", "\(item.info.current)", "\(item.info.best)", "\(pinMark)", "\(adminMark)")
                entries.append(.row(Int32(idx), item.peerId, resolvedTitle, detail, peer))
            }
        }

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text(solarText("Огоньки 🔥")),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    controllerBox.controller = controller
    return controller
}

// MARK: - Custom Text Replacements Manager Controller

private final class SolarTextReplacementsArguments {
    let updatePattern: (String) -> Void
    let updateReplacement: (String) -> Void
    let addRule: () -> Void
    let removeRuleAt: (Int) -> Void

    init(
        updatePattern: @escaping (String) -> Void,
        updateReplacement: @escaping (String) -> Void,
        addRule: @escaping () -> Void,
        removeRuleAt: @escaping (Int) -> Void
    ) {
        self.updatePattern = updatePattern
        self.updateReplacement = updateReplacement
        self.addRule = addRule
        self.removeRuleAt = removeRuleAt
    }
}

private enum SolarTextReplacementsSection: Int32 {
    case add
    case rules
}

private enum SolarTextReplacementsEntry: ItemListNodeEntry {
    case addHeader
    case patternInput(String)
    case replacementInput(String)
    case addButton
    case footer
    case rulesHeader(Int)
    case rule(Int32, SolarTextReplacement)
    case emptyNotice

    var section: ItemListSectionId {
        switch self {
        case .addHeader, .patternInput, .replacementInput, .addButton, .footer:
            return SolarTextReplacementsSection.add.rawValue
        case .rulesHeader, .rule, .emptyNotice:
            return SolarTextReplacementsSection.rules.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .addHeader: return 0
        case .patternInput: return 1
        case .replacementInput: return 2
        case .addButton: return 3
        case .footer: return 4
        case .rulesHeader: return 10
        case .emptyNotice: return 11
        case let .rule(idx, _): return 100 + idx
        }
    }

    static func < (lhs: SolarTextReplacementsEntry, rhs: SolarTextReplacementsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarTextReplacementsArguments
        switch self {
        case .addHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ДОБАВИТЬ СВОЮ АВТОЗАМЕНУ"), sectionId: self.section)
        case let .patternInput(value):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: solarText("Заменить"), font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: value,
                placeholder: solarText("Например: /shrug или =>"),
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .next,
                clearType: .always,
                sectionId: self.section,
                textUpdated: { arguments.updatePattern($0) },
                action: {}
            )
        case let .replacementInput(value):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: solarText("На"), font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: value,
                placeholder: solarText("Например: ¯\\_(ツ)_/¯ или ⇒"),
                type: .regular(capitalization: false, autocorrection: false),
                returnKeyType: .done,
                clearType: .always,
                sectionId: self.section,
                textUpdated: { arguments.updateReplacement($0) },
                action: { arguments.addRule() }
            )
        case .addButton:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Добавить замену"), kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.addRule() })
        case .footer:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Свои замены применяются при отправке вместе со встроенными (:shrug:, :lenny:, --> →, <-- ←, != ≠).")), sectionId: self.section)
        case let .rulesHeader(count):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("МОИ ЗАМЕНЫ (%@)", "\(count)"), sectionId: self.section)
        case let .rule(idx, rule):
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: "\(rule.pattern)  →  \(rule.replacement)",
                label: solarText("Удалить"),
                labelStyle: .detailText,
                sectionId: self.section,
                style: .blocks,
                disclosureStyle: .none,
                action: {
                    arguments.removeRuleAt(Int(idx))
                }
            )
        case .emptyNotice:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Своих замен пока нет. Работают только встроенные.")), sectionId: self.section)
        }
    }
}

private struct SolarReplacementDraftState: Equatable {
    let pattern: String
    let replacement: String
}

public func solarTextReplacementsManagerController(context: AccountContext) -> ViewController {
    let patternAtomic = Atomic<String>(value: "")
    let replacementAtomic = Atomic<String>(value: "")
    let draftPromise = ValuePromise<SolarReplacementDraftState>(SolarReplacementDraftState(pattern: "", replacement: ""), ignoreRepeated: false)
    var presentUndoImpl: ((UndoOverlayContent) -> Void)?

    let addAction: () -> Void = {
        let pattern = patternAtomic.with { $0 }
        let replacement = replacementAtomic.with { $0 }
        guard !pattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            presentUndoImpl?(.info(title: nil, text: solarText("Введите текст, который нужно заменять"), timeout: nil, customUndoText: nil))
            return
        }
        SolarSettingsStore.shared.update { s in
            s.customTextReplacements.removeAll { $0.pattern == pattern }
            s.customTextReplacements.append(SolarTextReplacement(pattern: pattern, replacement: replacement))
            s.textReplacementsEnabled = true
        }
        _ = patternAtomic.swap("")
        _ = replacementAtomic.swap("")
        draftPromise.set(SolarReplacementDraftState(pattern: "", replacement: ""))
        presentUndoImpl?(.succeed(text: solarText("Замена добавлена"), timeout: nil, customUndoText: nil))
    }

    let arguments = SolarTextReplacementsArguments(
        updatePattern: { next in
            _ = patternAtomic.swap(next)
            draftPromise.set(SolarReplacementDraftState(pattern: next, replacement: replacementAtomic.with { $0 }))
        },
        updateReplacement: { next in
            _ = replacementAtomic.swap(next)
            draftPromise.set(SolarReplacementDraftState(pattern: patternAtomic.with { $0 }, replacement: next))
        },
        addRule: addAction,
        removeRuleAt: { index in
            SolarSettingsStore.shared.update { s in
                guard index >= 0 && index < s.customTextReplacements.count else { return }
                s.customTextReplacements.remove(at: index)
            }
            presentUndoImpl?(.succeed(text: solarText("Замена удалена"), timeout: nil, customUndoText: nil))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        draftPromise.get()
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, drafts -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        var entries: [SolarTextReplacementsEntry] = [
            .addHeader,
            .patternInput(drafts.pattern),
            .replacementInput(drafts.replacement),
            .addButton,
            .footer,
            .rulesHeader(settings.customTextReplacements.count)
        ]
        if settings.customTextReplacements.isEmpty {
            entries.append(.emptyNotice)
        } else {
            for (idx, item) in settings.customTextReplacements.enumerated() {
                entries.append(.rule(Int32(idx), item))
            }
        }

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text(solarText("Мои автозамены")),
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

// MARK: - Per-Chat Anonymous Overrides Manager Controller

public enum SolarPerChatPrivacyKind {
    case readReceipts
    case typingIndicator
    case storyViews

    var title: String {
        switch self {
        case .readReceipts: return solarText("Отметки о прочтении по чатам")
        case .typingIndicator: return solarText("Статус «печатает...» по чатам")
        case .storyViews: return solarText("Просмотр историй по чатам")
        }
    }
}

private final class SolarPerChatPrivacyArguments {
    let context: AccountContext
    let pickPeer: () -> Void
    let editPeer: (Int64, String) -> Void

    init(context: AccountContext, pickPeer: @escaping () -> Void, editPeer: @escaping (Int64, String) -> Void) {
        self.context = context
        self.pickPeer = pickPeer
        self.editPeer = editPeer
    }
}

private enum SolarPerChatPrivacySection: Int32 {
    case actions
    case list
}

private enum SolarPerChatPrivacyEntry: ItemListNodeEntry {
    case addButton
    case footer
    case listHeader(Int)
    case peerRow(Int32, Int64, String, String, EnginePeer?)
    case emptyNotice

    var section: ItemListSectionId {
        switch self {
        case .addButton, .footer:
            return SolarPerChatPrivacySection.actions.rawValue
        case .listHeader, .peerRow, .emptyNotice:
            return SolarPerChatPrivacySection.list.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .addButton: return 0
        case .footer: return 1
        case .listHeader: return 10
        case .emptyNotice: return 11
        case let .peerRow(idx, _, _, _, _): return 100 + idx
        }
    }

    static func < (lhs: SolarPerChatPrivacyEntry, rhs: SolarPerChatPrivacyEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarPerChatPrivacyArguments
        switch self {
        case .addButton:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Выбрать чат и задать правило..."), kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.pickPeer() })
        case .footer:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Правило для чата важнее общей настройки. Например, можно отправлять отметки о прочтении только близким, даже когда режим призрака включён.")), sectionId: self.section)
        case let .listHeader(count):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ЧАТЫ СО СВОИМ ПРАВИЛОМ (%@)", "\(count)"), sectionId: self.section)
        case let .peerRow(_, peerId, title, modeTitle, peer):
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                icon: nil,
                context: peer != nil ? arguments.context : nil,
                iconPeer: peer,
                title: title,
                label: modeTitle,
                labelStyle: .detailText,
                sectionId: self.section,
                style: .blocks,
                disclosureStyle: .arrow,
                action: { arguments.editPeer(peerId, title) }
            )
        case .emptyNotice:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Отдельных правил пока нет, действуют общие настройки.")), sectionId: self.section)
        }
    }
}

public func solarPerChatPrivacyController(context: AccountContext, kind: SolarPerChatPrivacyKind) -> ViewController {
    let controllerBox = SolarControllerBox()

    let currentMap: (SolarSettings) -> [Int64: Int] = { s in
        switch kind {
        case .readReceipts: return s.readExclusionModes
        case .typingIndicator: return s.typingExclusionModes
        case .storyViews: return s.storyExclusionModes
        }
    }

    let applyMode: (Int64, SolarChatExclusionMode) -> Void = { peerId64, mode in
        switch kind {
        case .readReceipts:
            SolarSettingsStore.shared.setReadExclusion(peerId64, mode: mode)
        case .typingIndicator:
            SolarSettingsStore.shared.setTypingExclusion(peerId64, mode: mode)
        case .storyViews:
            SolarSettingsStore.shared.setStoryExclusion(peerId64, mode: mode)
        }
    }

    let openModeSheet: (Int64, String) -> Void = { peerId64, peerTitle in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        let sheet = ActionSheetController(presentationData: presentationData)
        sheet.setItemGroups([
            ActionSheetItemGroup(items: [
                ActionSheetButtonItem(title: solarText("Как в общих настройках"), color: .accent, action: { [weak sheet] in
                    sheet?.dismissAnimated()
                    applyMode(peerId64, .globalDefault)
                }),
                ActionSheetButtonItem(title: solarText("Всегда разрешать в «%@»", "\(peerTitle)"), color: .accent, action: { [weak sheet] in
                    sheet?.dismissAnimated()
                    applyMode(peerId64, .forceAllow)
                }),
                ActionSheetButtonItem(title: solarText("Всегда скрывать в «%@»", "\(peerTitle)"), color: .destructive, action: { [weak sheet] in
                    sheet?.dismissAnimated()
                    applyMode(peerId64, .forceBlock)
                })
            ]),
            ActionSheetItemGroup(items: [
                ActionSheetButtonItem(title: presentationData.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak sheet] in
                    sheet?.dismissAnimated()
                })
            ])
        ])
        controllerBox.controller?.present(sheet, in: .window(.root), with: nil)
    }

    let arguments = SolarPerChatPrivacyArguments(
        context: context,
        pickPeer: {
            let picker = context.sharedContext.makePeerSelectionController(PeerSelectionControllerParams(
                context: context,
                filter: kind == .storyViews ? [.onlyPrivateChats, .excludeSavedMessages] : [.excludeSavedMessages],
                hasChatListSelector: kind != .storyViews,
                hasContactSelector: true,
                hasGlobalSearch: true,
                title: kind.title
            ))
            picker.peerSelected = { [weak picker] peer, _ in
                picker?.dismiss()
                let presentationData = context.sharedContext.currentPresentationData.with { $0 }
                let title = peer.displayTitle(strings: presentationData.strings, displayOrder: .firstLast)
                Queue.mainQueue().after(0.15) {
                    openModeSheet(peer.id.toInt64(), title)
                }
            }
            controllerBox.controller?.push(picker)
        },
        editPeer: { peerId64, title in
            openModeSheet(peerId64, title)
        }
    )

    let resolvedPeersSignal: Signal<[EnginePeer.Id: EnginePeer?], NoError> = SolarSettingsStore.shared.signal
    |> map { Array(currentMap($0).keys).sorted() }
    |> distinctUntilChanged
    |> mapToSignal { keys -> Signal<[EnginePeer.Id: EnginePeer?], NoError> in
        if keys.isEmpty {
            return .single([:])
        }
        let ids = keys.map { solarResolveEnginePeerId($0, storesEncodedPeerIds: true) }
        return context.engine.data.get(EngineDataMap(ids.map(TelegramEngine.EngineData.Item.Peer.Peer.init(id:))))
    }

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        resolvedPeersSignal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, resolvedPeers -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let rawMap = currentMap(settings)
        let sortedKeys = rawMap.keys.sorted()
        var entries: [SolarPerChatPrivacyEntry] = [
            .addButton,
            .footer,
            .listHeader(sortedKeys.count)
        ]

        if sortedKeys.isEmpty {
            entries.append(.emptyNotice)
        } else {
            for (idx, peerId64) in sortedKeys.enumerated() {
                let rawMode = rawMap[peerId64] ?? 0
                let mode = SolarChatExclusionMode(rawValue: rawMode) ?? .globalDefault
                let engineId = solarResolveEnginePeerId(peerId64, storesEncodedPeerIds: true)
                let peer = resolvedPeers[engineId] ?? nil
                let fallbackId = context.engine.peers.solarFormatStoredIdForDisplay(peerId64, isEncodedPeerId: true)
                let title = peer?.displayTitle(strings: updatedPresentationData.strings, displayOrder: .firstLast) ?? fallbackId
                entries.append(.peerRow(Int32(idx), peerId64, title, mode.title, peer))
            }
        }

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text(kind.title),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    controllerBox.controller = controller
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
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("НОВЫЙ ФИЛЬТР"), sectionId: self.section)
        case let .input(value):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: solarText("Шаблон"), font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: value,
                placeholder: solarText("ставки|казино|реклама"),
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
                title: solarText("Добавить фильтр"),
                kind: .generic,
                alignment: .natural,
                sectionId: self.section,
                style: .blocks,
                action: {
                    arguments.addPattern()
                }
            )
        case .footer:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Сообщения, которые подходят хотя бы под одно правило, скрываются в чатах.")), sectionId: self.section)
        case let .listHeader(count):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ПРАВИЛА (%@)", "\(count)"), sectionId: self.section)
        case let .pattern(idx, pattern):
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: pattern,
                label: solarText("Удалить"),
                labelStyle: .detailText,
                sectionId: self.section,
                style: .blocks,
                disclosureStyle: .none,
                action: {
                    arguments.removePatternAt(Int(idx))
                }
            )
        case .emptyNotice:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Фильтров пока нет.")), sectionId: self.section)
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
            presentUndoImpl?(.info(title: nil, text: solarText("Введите регулярное выражение"), timeout: nil, customUndoText: nil))
            return
        }
        guard (try? NSRegularExpression(pattern: pattern, options: [])) != nil else {
            presentUndoImpl?(.info(title: nil, text: solarText("Ошибка в регулярном выражении"), timeout: nil, customUndoText: nil))
            return
        }
        SolarSettingsStore.shared.update { settings in
            if !settings.regexPatterns.contains(pattern) {
                settings.regexPatterns.append(pattern)
            }
        }
        _ = draftAtomic.swap("")
        draftPromise.set("")
        presentUndoImpl?(.succeed(text: solarText("Замена добавлена"), timeout: nil, customUndoText: nil))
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
            presentUndoImpl?(.succeed(text: solarText("Замена удалена"), timeout: nil, customUndoText: nil))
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
            title: .text(solarText("Фильтры Regex")),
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
