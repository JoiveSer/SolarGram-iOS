import Foundation
import Postbox
import SwiftSignalKit
import MtProtoKit

extension SolarSettings {
    /// Messages are handed to the server as scheduled ones, which it delivers itself: the account does not come online.
    public var sendsThroughScheduleInGhostMode: Bool {
        return self.useScheduledMessages && self.isAnyGhostFlagEnabled
    }
}

/// Saved Messages, secret chats, bots and the direct messages of a channel are always written to directly.
public func solarCanSendThroughSchedule(peer: EnginePeer, accountPeerId: EnginePeer.Id) -> Bool {
    if peer.id == accountPeerId {
        return false
    }
    switch peer {
    case let .user(user):
        return user.botInfo == nil
    case .legacyGroup:
        return true
    case let .channel(channel):
        return !channel.flags.contains(.isMonoforum)
    default:
        return false
    }
}

private func solarCanSendThroughSchedule(attributes: [MessageAttribute], media: [Media]) -> Bool {
    for attribute in attributes {
        if attribute is OutgoingScheduleInfoMessageAttribute
            || attribute is OutgoingQuickReplyMessageAttribute
            || attribute is EphemeralOutgoingMessageAttribute
            || attribute is PaidStarsMessageAttribute
            || attribute is SuggestedPostMessageAttribute
            || attribute is AutoremoveTimeoutMessageAttribute
            || attribute is AutoclearTimeoutMessageAttribute {
            return false
        }
    }
    for item in media {
        if let map = item as? TelegramMediaMap, map.liveBroadcastingTimeout != nil {
            return false
        }
    }
    return true
}

private func solarEnqueuedMedia(_ message: EnqueueMessage) -> Media? {
    switch message {
    case let .message(_, _, _, mediaReference, _, _, _, _, _, _):
        return mediaReference?.media
    case .forward:
        return nil
    }
}

private func solarGhostScheduleTime(network: Network, delay: Int32) -> Int32 {
    // Everything is slower through a proxy.
    let proxySettings: MTSocksProxySettings? = network.context.apiEnvironment.socksProxySettings
    let effectiveDelay = proxySettings != nil ? (delay * 6 + 4) / 5 : delay
    return Int32(network.context.globalTime()) + effectiveDelay
}

/// The delay leaves time for the upload: 12 seconds for a text, and for a file at least 7 more, depending on its size.
private func solarGhostScheduleDelay(messages: [EnqueueMessage]) -> Int32 {
    var hasUploads = false
    var uploadSize: Int64 = 0
    for message in messages {
        guard let media = solarEnqueuedMedia(message) else {
            continue
        }
        if let file = media as? TelegramMediaFile {
            if file.fileId.namespace == Namespaces.Media.LocalFile {
                hasUploads = true
                uploadSize += file.size ?? 0
            }
        } else if let image = media as? TelegramMediaImage {
            if image.imageId.namespace == Namespaces.Media.LocalImage {
                hasUploads = true
            }
        } else if media is TelegramMediaPaidContent {
            hasUploads = true
        }
    }
    guard hasUploads else {
        return 12
    }
    let uploadTime = (Double(uploadSize) / 1024.0 / 1024.0 * 0.7).rounded(.up)
    return 12 + Int32(max(6.0, uploadTime)) + 1
}

/// The messages of one call go out together, so either all of them are scheduled, for the same moment, or none.
func solarApplyGhostSchedule(transaction: Transaction, account: Account, peerId: PeerId, messages: [(Bool, EnqueueMessage)]) -> [(Bool, EnqueueMessage)] {
    guard SolarSettingsStore.shared.snapshot.sendsThroughScheduleInGhostMode else {
        return messages
    }
    guard let peer = transaction.getPeer(peerId), solarCanSendThroughSchedule(peer: EnginePeer(peer), accountPeerId: account.peerId) else {
        return messages
    }
    for (_, message) in messages {
        let media: [Media] = solarEnqueuedMedia(message).map { (media: Media) -> [Media] in [media] } ?? []
        if !solarCanSendThroughSchedule(attributes: message.attributes, media: media) {
            return messages
        }
    }
    let scheduleTime = solarGhostScheduleTime(network: account.network, delay: solarGhostScheduleDelay(messages: messages.map { $0.1 }))
    return messages.map { (isTransformed: Bool, message: EnqueueMessage) -> (Bool, EnqueueMessage) in
        return (isTransformed, message.withUpdatedAttributes { attributes in
            var attributes = attributes
            attributes.append(OutgoingScheduleInfoMessageAttribute(scheduleTime: scheduleTime, repeatPeriod: nil))
            return attributes
        })
    }
}

/// The same for a message that does not go through the pending queue. Its files are already uploaded.
func solarStandaloneGhostScheduleTime(network: Network, peer: Peer, accountPeerId: PeerId, attributes: [MessageAttribute], media: [Media]) -> Int32? {
    guard SolarSettingsStore.shared.snapshot.sendsThroughScheduleInGhostMode else {
        return nil
    }
    guard solarCanSendThroughSchedule(peer: EnginePeer(peer), accountPeerId: accountPeerId), solarCanSendThroughSchedule(attributes: attributes, media: media) else {
        return nil
    }
    return solarGhostScheduleTime(network: network, delay: 12)
}
