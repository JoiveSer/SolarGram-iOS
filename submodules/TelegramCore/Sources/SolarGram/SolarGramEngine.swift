import Foundation
import Postbox
import SwiftSignalKit
internal import TelegramApi

public extension TelegramEngine.Messages {
    func solarApplyStoryAutoHideToAll() -> Signal<Int, NoError> {
        let hiddenIds = SolarSettingsStore.shared.snapshot.autoHideStoryUserIds.map { PeerId($0) }
        guard !hiddenIds.isEmpty else {
            return .single(0)
        }
        let account = self.account
        return account.postbox.transaction { transaction -> [Stories.Item] in
            let entries = transaction.getStoryItems(peerId: account.peerId)
            return entries.compactMap { entry -> Stories.Item? in
                guard case let .item(item) = entry.value.get(Stories.StoredItem.self) else {
                    return nil
                }
                return item
            }
        }
        |> mapToSignal { items -> Signal<Int, NoError> in
            let signals: [Signal<Int, NoError>] = items.map { item in
                let base = item.privacy?.base ?? .everyone
                let existing = item.privacy?.additionallyIncludePeers ?? []
                let merged: [EnginePeer.Id]
                if base == .everyone || base == .contacts {
                    merged = Array(Set(existing + hiddenIds))
                } else {
                    let hiddenSet = Set(hiddenIds)
                    merged = existing.filter { !hiddenSet.contains($0) }
                }
                let updatedPrivacy = EngineStoryPrivacy(base: base, additionallyIncludePeers: merged)
                return _internal_editStoryPrivacy(account: account, id: item.id, privacy: updatedPrivacy)
                |> map { _ -> Int in 0 }
                |> `catch` { _ -> Signal<Int, NoError> in .single(0) }
                |> then(.single(1))
            }
            return combineLatest(signals)
            |> map { counts in counts.reduce(0, +) }
        }
    }
}

public extension TelegramEngine.Peers {
    func solarBanUserInAllOwnedChannels(userId: Int64) -> Signal<Int, NoError> {
        let account = self.account
        let targetUserPeerId = PeerId(userId)
        let banFlags = TelegramChatBannedRightsFlags(rawValue: TelegramChatBannedRightsFlags.banReadMessages.rawValue)
        let bannedRights = TelegramChatBannedRights(flags: banFlags, untilDate: Int32.max)

        let publicSignal = _internal_adminedPublicChannels(account: account, scope: .all)
        |> map { channels -> [PeerId] in
            return channels.compactMap { item in
                if case let .channel(channel) = item.peer,
                   channel.flags.contains(.isCreator) || (channel.adminRights?.rights.contains(.canBanUsers) == true) {
                    return channel.id
                }
                return nil
            }
        }

        let chatListSignal = account.viewTracker.tailChatListView(groupId: .root, count: 250)
        |> take(1)
        |> map { view, _ -> [PeerId] in
            let engineList = EngineChatList(view, accountPeerId: account.peerId)
            return engineList.items.compactMap { item -> PeerId? in
                if case let .channel(channel) = item.renderedPeer.chatMainPeer,
                   channel.flags.contains(.isCreator) || (channel.adminRights?.rights.contains(.canBanUsers) == true) {
                    return channel.id
                }
                return nil
            }
        }

        return combineLatest(publicSignal, chatListSignal)
        |> mapToSignal { publicIds, listIds -> Signal<Int, NoError> in
            let uniqueIds = Array(Set(publicIds + listIds))
            guard !uniqueIds.isEmpty else {
                return .single(0)
            }
            let signals: [Signal<Int, NoError>] = uniqueIds.map { channelId in
                return _internal_updateChannelMemberBannedRights(
                    account: account,
                    peerId: channelId,
                    memberId: targetUserPeerId,
                    rights: bannedRights
                )
                |> map { result -> Int in
                    return result.1 != nil ? 1 : 0
                }
            }
            return combineLatest(signals)
            |> map { results in results.reduce(0, +) }
        }
    }

    func solarFormatPeerIdText(peerId: PeerId) -> String {
        let mode = SolarSettingsStore.shared.snapshot.peerIdDisplayMode
        switch mode {
        case .hidden:
            return ""
        case .rawId:
            return "\(peerId.id._internalGetInt64Value())"
        case .botApi:
            let raw = peerId.id._internalGetInt64Value()
            switch peerId.namespace {
            case Namespaces.Peer.CloudChannel:
                return "-100\(raw)"
            case Namespaces.Peer.CloudGroup:
                return "-\(raw)"
            default:
                return "\(raw)"
            }
        }
    }
}
