import Foundation
import Postbox
import SwiftSignalKit
internal import TelegramApi

/// Bans users from the "channel blacklist" as soon as they show up in a channel or group the user moderates:
/// on a message, on joining and on a join request.
final class SolarAutoBanCenter: @unchecked Sendable {
    static let shared = SolarAutoBanCenter()

    struct Request {
        let accountPeerId: PeerId
        let chatPeerId: PeerId
        let userId: PeerId
        let isJoinRequest: Bool
    }

    private static let repeatInterval: Double = 60.0

    private let lock = NSLock()
    private let pipe = ValuePipe<Request>()
    private var recentRequests: [String: Double] = [:]

    func requests(accountPeerId: PeerId) -> Signal<Request, NoError> {
        return self.pipe.signal()
        |> filter { $0.accountPeerId == accountPeerId }
    }

    private func blockedIds() -> Set<Int64>? {
        let settings = SolarSettingsStore.shared.snapshot
        guard settings.channelAutoBanEnabled, !settings.channelBlockedUserIds.isEmpty else {
            return nil
        }
        return Set(settings.channelBlockedUserIds)
    }

    func observeMessages(accountPeerId: PeerId, messages: [StoreMessage]) {
        guard let blockedIds = self.blockedIds() else {
            return
        }
        for message in messages {
            let chatPeerId = message.id.peerId
            guard chatPeerId.namespace == Namespaces.Peer.CloudChannel else {
                continue
            }
            var userIds: [PeerId] = []
            if let authorId = message.authorId {
                userIds.append(authorId)
            }
            for media in message.media {
                if let action = media as? TelegramMediaAction, case let .addedMembers(peerIds) = action.action {
                    userIds.append(contentsOf: peerIds)
                }
            }
            for userId in userIds {
                self.enqueue(accountPeerId: accountPeerId, chatPeerId: chatPeerId, userId: userId, isJoinRequest: false, blockedIds: blockedIds)
            }
        }
    }

    func observeJoinRequests(accountPeerId: PeerId, chatPeerId: PeerId, userIds: [Int64]) {
        guard let blockedIds = self.blockedIds(), chatPeerId.namespace == Namespaces.Peer.CloudChannel else {
            return
        }
        for userId in userIds {
            self.enqueue(accountPeerId: accountPeerId, chatPeerId: chatPeerId, userId: PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(userId)), isJoinRequest: true, blockedIds: blockedIds)
        }
    }

    private func enqueue(accountPeerId: PeerId, chatPeerId: PeerId, userId: PeerId, isJoinRequest: Bool, blockedIds: Set<Int64>) {
        guard userId != accountPeerId, userId.namespace == Namespaces.Peer.CloudUser, blockedIds.contains(userId.id._internalGetInt64Value()) else {
            return
        }
        let key = "\(accountPeerId.toInt64()):\(chatPeerId.toInt64()):\(userId.toInt64()):\(isJoinRequest)"
        let timestamp = CFAbsoluteTimeGetCurrent()
        self.lock.lock()
        if let previous = self.recentRequests[key], timestamp - previous < Self.repeatInterval {
            self.lock.unlock()
            return
        }
        self.recentRequests = self.recentRequests.filter { timestamp - $0.value < Self.repeatInterval }
        self.recentRequests[key] = timestamp
        self.lock.unlock()
        self.pipe.putNext(Request(accountPeerId: accountPeerId, chatPeerId: chatPeerId, userId: userId, isJoinRequest: isJoinRequest))
    }
}

func solarManagedAutoBan(account: Account) -> Signal<Never, NoError> {
    return SolarAutoBanCenter.shared.requests(accountPeerId: account.peerId)
    |> mapToQueue { [weak account] request -> Signal<Never, NoError> in
        guard let account else {
            return .complete()
        }
        return solarPerformAutoBan(account: account, request: request)
    }
}

private func solarPerformAutoBan(account: Account, request: SolarAutoBanCenter.Request) -> Signal<Never, NoError> {
    return account.postbox.transaction { transaction -> (Api.InputPeer, Api.InputUser, String)? in
        guard let channel = transaction.getPeer(request.chatPeerId) as? TelegramChannel, channel.hasPermission(.banMembers) else {
            return nil
        }
        guard let user = transaction.getPeer(request.userId), let inputPeer = apiInputPeer(channel), let inputUser = apiInputUser(user) else {
            return nil
        }
        return (inputPeer, inputUser, channel.title)
    }
    |> mapToSignal { value -> Signal<Never, NoError> in
        guard let (inputPeer, inputUser, title) = value else {
            return .complete()
        }
        let declineRequest: Signal<Never, NoError>
        if request.isJoinRequest {
            declineRequest = account.network.request(Api.functions.messages.hideChatJoinRequest(flags: 0, peer: inputPeer, userId: inputUser))
            |> map(Optional.init)
            |> `catch` { _ -> Signal<Api.Updates?, NoError> in
                return .single(nil)
            }
            |> ignoreValues
        } else {
            declineRequest = .complete()
        }
        let rights = TelegramChatBannedRights(flags: [.banReadMessages], untilDate: Int32.max)
        let ban: Signal<Never, NoError> = _internal_updateChannelMemberBannedRights(account: account, peerId: request.chatPeerId, memberId: request.userId, rights: rights)
        |> beforeNext { result in
            guard result.1 != nil else {
                return
            }
            SolarActivityRadarStore.shared.record(SolarActivityEvent(
                peerId: request.userId.toInt64(),
                peerTitle: title,
                kind: .autoBan,
                details: solarText("Автобан: пользователь %@ из чёрного списка", "\(request.userId.id._internalGetInt64Value())")
            ))
        }
        |> ignoreValues
        return declineRequest
        |> then(ban)
    }
}
