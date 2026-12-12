import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import AccountContext
import LocalizedPeerData

private final class SolarRecentChatsArguments {
    let setEnabled: (Bool) -> Void
    let openChat: (EnginePeer.Id) -> Void
    let clear: () -> Void

    init(setEnabled: @escaping (Bool) -> Void, openChat: @escaping (EnginePeer.Id) -> Void, clear: @escaping () -> Void) {
        self.setEnabled = setEnabled
        self.openChat = openChat
        self.clear = clear
    }
}

private enum SolarRecentChatsSection: Int32 {
    case main
    case chats
    case actions
}

private enum SolarRecentChatsEntry: ItemListNodeEntry {
    case enabled(Bool)
    case enabledFooter
    case chat(Int32, EnginePeer.Id, String)
    case empty
    case clear

    var section: ItemListSectionId {
        switch self {
        case .enabled, .enabledFooter:
            return SolarRecentChatsSection.main.rawValue
        case .chat, .empty:
            return SolarRecentChatsSection.chats.rawValue
        case .clear:
            return SolarRecentChatsSection.actions.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .enabled: return 0
        case .enabledFooter: return 1
        case .empty: return 2
        case let .chat(index, _, _): return 100 + index
        case .clear: return 10000
        }
    }

    static func < (lhs: SolarRecentChatsEntry, rhs: SolarRecentChatsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarRecentChatsArguments
        switch self {
        case let .enabled(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Запоминать открытые чаты"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.setEnabled($0) })
        case .enabledFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Последние 50 открытых чатов. Список хранится только на этом устройстве.")), sectionId: self.section)
        case let .chat(_, peerId, title):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: title, label: "", sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openChat(peerId) })
        case .empty:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Недавних чатов пока нет.")), sectionId: self.section)
        case .clear:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Очистить историю"), kind: .destructive, alignment: .center, sectionId: self.section, style: .blocks, action: { arguments.clear() })
        }
    }
}

public func solarRecentChatsController(context: AccountContext) -> ViewController {
    let accountPeerId = context.account.peerId
    var openChatImpl: ((EnginePeer.Id) -> Void)?

    let arguments = SolarRecentChatsArguments(
        setEnabled: { value in
            SolarSettingsStore.shared.update { s in s.rememberRecentChats = value }
            if !value {
                SolarRecentChatsStore.shared.clear(accountPeerId: accountPeerId)
            }
        },
        openChat: { peerId in
            openChatImpl?(peerId)
        },
        clear: {
            SolarRecentChatsStore.shared.clear(accountPeerId: accountPeerId)
        }
    )

    let peersSignal: Signal<[EnginePeer], NoError> = SolarRecentChatsStore.shared.updated
    |> mapToSignal { _ -> Signal<[EnginePeer], NoError> in
        let peerIds = SolarRecentChatsStore.shared.peerIds(accountPeerId: accountPeerId)
        if peerIds.isEmpty {
            return .single([])
        }
        return context.engine.data.get(EngineDataMap(peerIds.map(TelegramEngine.EngineData.Item.Peer.Peer.init(id:))))
        |> map { (peers: [EnginePeer.Id: EnginePeer?]) -> [EnginePeer] in
            return peerIds.compactMap { (peerId: EnginePeer.Id) -> EnginePeer? in
                return peers[peerId] ?? nil
            }
        }
    }

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        peersSignal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, peers -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        var entries: [SolarRecentChatsEntry] = [.enabled(settings.rememberRecentChats), .enabledFooter]
        // A chat hidden from the chat list must not show up here either, and in decoy mode none does.
        let visiblePeers = peers.filter { !SolarSettingsStore.shared.isChatHidden($0.id.toInt64()) }
        if visiblePeers.isEmpty {
            entries.append(.empty)
        } else {
            for (index, peer) in visiblePeers.enumerated() {
                entries.append(.chat(Int32(index), peer.id, peer.displayTitle(strings: updatedPresentationData.strings, displayOrder: updatedPresentationData.nameDisplayOrder)))
            }
            entries.append(.clear)
        }

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text(solarText("Недавние чаты")),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: false), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    openChatImpl = { [weak controller] peerId in
        let _ = (context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: peerId))
        |> deliverOnMainQueue).startStandalone(next: { [weak controller] peer in
            guard let peer, let navigationController = controller?.navigationController as? NavigationController else {
                return
            }
            context.sharedContext.navigateToChatController(NavigateToChatControllerParams(navigationController: navigationController, context: context, chatLocation: .peer(peer)))
        })
    }
    return controller
}
