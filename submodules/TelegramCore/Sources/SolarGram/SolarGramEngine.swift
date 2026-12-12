import Foundation
import Postbox
import SwiftSignalKit
internal import TelegramApi

public extension TelegramEngine.Messages {
    func solarApplyStoryAutoHideToAll() -> Signal<Int, NoError> {
        let hiddenIds = SolarSettingsStore.shared.snapshot.autoHideStoryUserIds.map {
            PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value($0))
        }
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
        let targetUserPeerId = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(userId))
        let banFlags = TelegramChatBannedRightsFlags(rawValue: TelegramChatBannedRightsFlags.banReadMessages.rawValue)
        let bannedRights = TelegramChatBannedRights(flags: banFlags, untilDate: Int32.max)

        let publicSignal: Signal<[PeerId], NoError> = _internal_adminedPublicChannels(account: account, scope: .all)
        |> map { (channels: [TelegramAdminedPublicChannel]) -> [PeerId] in
            return channels.compactMap { item -> PeerId? in
                if case let .channel(channel) = item.peer,
                   channel.flags.contains(.isCreator) || (channel.adminRights?.rights.contains(.canBanUsers) == true) {
                    return channel.id
                }
                return nil
            }
        }

        let chatListSignal: Signal<[PeerId], NoError> = account.viewTracker.tailChatListView(groupId: .root, count: 250)
        |> take(1)
        |> map { (pair: (ChatListView, ViewUpdateType)) -> [PeerId] in
            let engineList = EngineChatList(pair.0, accountPeerId: account.peerId)
            return engineList.items.compactMap { item -> PeerId? in
                if case let .channel(channel) = item.renderedPeer.chatMainPeer,
                   channel.flags.contains(.isCreator) || (channel.adminRights?.rights.contains(.canBanUsers) == true) {
                    return channel.id
                }
                return nil
            }
        }

        return combineLatest(publicSignal, chatListSignal)
        |> mapToSignal { (publicIds: [PeerId], listIds: [PeerId]) -> Signal<Int, NoError> in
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
            |> map { (results: [Int]) -> Int in
                return results.reduce(0, +)
            }
        }
    }

    func solarParseStoredPeerId(_ input: String, asEncodedPeerId: Bool) -> Int64? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if !asEncodedPeerId {
            guard let raw = Int64(trimmed), raw > 0 else { return nil }
            return raw
        }
        if trimmed.hasPrefix("-100"), let raw = Int64(trimmed.dropFirst(4)), raw > 0 {
            return PeerId(namespace: Namespaces.Peer.CloudChannel, id: PeerId.Id._internalFromInt64Value(raw)).toInt64()
        }
        if trimmed.hasPrefix("-"), let raw = Int64(trimmed.dropFirst(1)), raw > 0 {
            return PeerId(namespace: Namespaces.Peer.CloudGroup, id: PeerId.Id._internalFromInt64Value(raw)).toInt64()
        }
        if let raw = Int64(trimmed), raw > 0 {
            return PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(raw)).toInt64()
        }
        return nil
    }

    func solarFormatStoredIdForDisplay(_ storedId: Int64, isEncodedPeerId: Bool) -> String {
        guard isEncodedPeerId else {
            return "\(storedId)"
        }
        let peerId = PeerId(storedId)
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

public extension TelegramEngine.Messages {
    /// The messages this account itself wrote in one chat since `minDate`, newest first.
    ///
    /// The result is meant for deletion, so nothing in it relies on the server's filters alone:
    /// the chat, the author and the date of every message are checked here again.
    ///
    /// With `maxCount`, only that many newest messages are taken.
    func solarOwnMessageIds(peerId: EnginePeer.Id, minDate: Int32, maxCount: Int? = nil) -> Signal<[EngineMessage.Id], NoError> {
        let account = self.account
        let accountPeerId = account.peerId
        let isSupportedChat = peerId.namespace == Namespaces.Peer.CloudUser || peerId.namespace == Namespaces.Peer.CloudGroup || peerId.namespace == Namespaces.Peer.CloudChannel
        guard peerId != accountPeerId, isSupportedChat, minDate > 0 else {
            return .single([])
        }
        return solarCollectOwnMessages(account: account, peerId: peerId, minDate: minDate, maxCount: maxCount, state: nil, previousCount: 0)
        |> map { (messages: [Message]) -> [EngineMessage.Id] in
            var result: [EngineMessage.Id] = []
            for message in messages {
                guard message.id.peerId == peerId, message.id.namespace == Namespaces.Message.Cloud, message.timestamp >= minDate else {
                    continue
                }
                guard !message.flags.contains(.Incoming), let author = message.author, author.id == accountPeerId else {
                    continue
                }
                if message.media.contains(where: { $0 is TelegramMediaAction }) {
                    continue
                }
                result.append(message.id)
            }
            if let maxCount {
                return Array(result.sorted(by: { $0.id > $1.id }).prefix(maxCount))
            }
            return result
        }
    }
}

public extension TelegramEngine.Messages {
    /// The latest messages of a chat that are stored on this device, as "Name: text" lines, oldest first.
    func solarRecentChatText(peerId: EnginePeer.Id, count: Int) -> Signal<String, NoError> {
        return self.account.postbox.transaction { transaction -> String in
            let canCopyProtected = SolarSettingsStore.shared.snapshot.forcedCopy
            var lines: [String] = []
            transaction.scanTopMessages(peerId: peerId, namespace: Namespaces.Message.Cloud, limit: count * 4, { message in
                if lines.count >= count {
                    return false
                }
                let text = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty || (message.isCopyProtected() && !canCopyProtected) {
                    return true
                }
                let name: String = message.author?.debugDisplayTitle ?? ""
                lines.append(name.isEmpty ? text : "\(name): \(text)")
                return true
            })
            return lines.reversed().joined(separator: "\n")
        }
    }
}

private func solarCollectOwnMessages(account: Account, peerId: PeerId, minDate: Int32, maxCount: Int?, state: SearchMessagesState?, previousCount: Int) -> Signal<[Message], NoError> {
    let location: SearchMessagesLocation = .peer(peerId: peerId, fromId: account.peerId, tags: nil, reactions: nil, threadId: nil, minDate: minDate, maxDate: nil)
    return _internal_searchMessages(account: account, location: location, query: "", state: state, centerId: nil, limit: 100)
    |> take(1)
    |> mapToSignal { (result: SearchMessagesResult, updatedState: SearchMessagesState) -> Signal<[Message], NoError> in
        // No new messages without reaching the end means that the request failed.
        // With a limit, one extra page covers the service messages that are left out of the result.
        if result.completed || result.messages.count <= previousCount || (maxCount.flatMap { result.messages.count >= $0 + 100 } ?? false) {
            return .single(result.messages)
        }
        return solarCollectOwnMessages(account: account, peerId: peerId, minDate: minDate, maxCount: maxCount, state: updatedState, previousCount: result.messages.count)
    }
}

/// Folders that exist only on this device, on top of the account's own ones. They are added when the tabs are shown
/// and are never part of `ChatListFiltersState`, the only thing that is uploaded. The account's folders have ids up to 255.
public enum SolarLocalFolder: Int32, CaseIterable {
    case unread = 100001
    case unmuted = 100002
    case administered = 100006
    case groups = 100003
    case channels = 100004
    case bots = 100005

    public static func isLocal(id: Int32) -> Bool {
        return SolarLocalFolder(rawValue: id) != nil
    }

    public static var filters: [ChatListFilter] {
        return SolarLocalFolder.allCases.map { (folder: SolarLocalFolder) -> ChatListFilter in
            return folder.filter
        }
    }

    private var filter: ChatListFilter {
        let title: String
        var categories: ChatListFilterPeerCategories = .all
        var excludeMuted = false
        var excludeRead = false
        switch self {
        case .unread:
            title = solarText("Непрочитанные")
            excludeRead = true
        case .unmuted:
            title = solarText("Непрочитанные со звуком")
            excludeMuted = true
            excludeRead = true
        case .administered:
            title = solarText("Под моим управлением")
            categories = [.groups, .channels, .solarAdministered]
        case .groups:
            title = solarText("Группы")
            categories = .groups
        case .channels:
            title = solarText("Каналы")
            categories = .channels
        case .bots:
            title = solarText("Боты")
            categories = .bots
        }
        let data = ChatListFilterData(isShared: false, hasSharedLinks: false, categories: categories, excludeMuted: excludeMuted, excludeRead: excludeRead, excludeArchived: true, includePeers: ChatListFilterIncludePeers(), excludePeers: [], color: nil)
        return .filter(id: self.rawValue, title: ChatFolderTitle(text: title, entities: [], enableAnimations: false), emoticon: nil, data: data)
    }
}

/// Whether this account owns the group or channel or is an admin there.
public func solarIsAdministeredPeer(_ peer: Peer) -> Bool {
    if let group = peer as? TelegramGroup {
        switch group.role {
        case .creator, .admin:
            return true
        case .member:
            return false
        }
    } else if let channel = peer as? TelegramChannel {
        return channel.flags.contains(.isCreator) || channel.adminRights != nil
    } else {
        return false
    }
}

/// The featured packs for the emoji and sticker panels: none while only the packs the user has added are shown.
public func solarPanelFeaturedPacks(_ packs: Signal<[FeaturedStickerPackItem], NoError>) -> Signal<[FeaturedStickerPackItem], NoError> {
    let onlyAdded: Signal<Bool, NoError> = SolarSettingsStore.shared.signal
    |> map { settings -> Bool in
        return settings.showOnlyAddedEmojisAndStickers
    }
    |> distinctUntilChanged
    return combineLatest(packs, onlyAdded)
    |> map { packs, onlyAdded -> [FeaturedStickerPackItem] in
        return onlyAdded ? [] : packs
    }
}

/// Where stickers and emoji are searched for: only in the installed packs while only those are shown.
func solarStickerSearchScope(_ scope: SearchStickersScope) -> SearchStickersScope {
    if !scope.isEmpty && SolarSettingsStore.shared.snapshot.showOnlyAddedEmojisAndStickers {
        return [.installed]
    } else {
        return scope
    }
}

/// How many recent stickers stay on the device. The server keeps up to 200 of them itself.
func solarRecentStickersLimit() -> Int {
    return SolarSettingsStore.shared.snapshot.unlimitedRecentStickers ? 200 : 20
}

public func solarIsServiceUser(_ user: TelegramUser) -> Bool {
    if user.id.isReplies || user.id.isVerificationCodes {
        return true
    }
    if user.id.namespace == Namespaces.Peer.CloudUser {
        let raw = user.id.id._internalGetInt64Value()
        if raw == 777000 || raw == 333000 || raw == 42777 || raw == 4240004 {
            return true
        }
    }
    return user.flags.contains(.isSupport)
}

public func solarIsStreakEligiblePeer(_ peer: Peer?, accountPeerId: PeerId, onlyPrivate: Bool = SolarSettingsStore.shared.snapshot.streakOnlyPrivate) -> Bool {
    guard let peer else { return false }
    if peer.id == accountPeerId {
        return false
    }
    if let user = peer as? TelegramUser {
        if solarIsServiceUser(user) || user.botInfo != nil || user.isDeleted {
            return false
        }
        return true
    }
    if onlyPrivate {
        return false
    }
    if peer is TelegramGroup {
        return true
    }
    if let channel = peer as? TelegramChannel {
        if case .group = channel.info {
            return true
        }
        return false
    }
    return false
}

public extension EnginePeer {
    func solarIsStreakEligible(accountPeerId: EnginePeer.Id, onlyPrivate: Bool = SolarSettingsStore.shared.snapshot.streakOnlyPrivate) -> Bool {
        if self.id == accountPeerId {
            return false
        }
        switch self {
        case let .user(user):
            return !solarIsServiceUser(user) && user.botInfo == nil && !user.isDeleted
        case .legacyGroup:
            return !onlyPrivate
        case let .channel(channel):
            guard !onlyPrivate else { return false }
            if case .group = channel.info {
                return true
            }
            return false
        case .secretChat, .community:
            return false
        }
    }
}
