import Foundation
import Postbox
import SwiftSignalKit

public enum SolarSessionRuntime {
    /// Unique identifier for the current app process launch.
    public static let currentLaunchId: String = UUID().uuidString
}

/// Local Postbox tombstone marking a deleted message retained by Anti-Recall.
/// Never serialized onto Telegram MTProto wire payloads.
public final class SolarDeletedMessageAttribute: MessageAttribute {
    public let deletedAt: Int64
    public let sessionId: String
    public let isSessionOnly: Bool

    public init(deletedAt: Int64, sessionId: String, isSessionOnly: Bool) {
        self.deletedAt = deletedAt
        self.sessionId = sessionId
        self.isSessionOnly = isSessionOnly
    }

    public init(decoder: PostboxDecoder) {
        self.deletedAt = decoder.decodeInt64ForKey("d", orElse: 0)
        self.sessionId = decoder.decodeStringForKey("s", orElse: "")
        self.isSessionOnly = decoder.decodeInt32ForKey("o", orElse: 0) != 0
    }

    public func encode(_ encoder: PostboxEncoder) {
        encoder.encodeInt64(self.deletedAt, forKey: "d")
        encoder.encodeString(self.sessionId, forKey: "s")
        encoder.encodeInt32(self.isSessionOnly ? 1 : 0, forKey: "o")
    }

    public var isExpiredForCurrentLaunch: Bool {
        return self.isSessionOnly && self.sessionId != SolarSessionRuntime.currentLaunchId
    }
}

public extension Message {
    var solarDeletedAttribute: SolarDeletedMessageAttribute? {
        return self.attributes.first(where: { $0 is SolarDeletedMessageAttribute }) as? SolarDeletedMessageAttribute
    }

    var solarIsDeleted: Bool {
        return self.solarDeletedAttribute != nil
    }

    var solarIsExpiredSessionOnly: Bool {
        return self.solarDeletedAttribute?.isExpiredForCurrentLaunch == true
    }
}

public extension EngineMessage {
    var solarIsDeleted: Bool {
        return self.attributes.contains(where: { $0 is SolarDeletedMessageAttribute })
    }

    var solarIsExpiredSessionOnly: Bool {
        guard let attr = self.attributes.first(where: { $0 is SolarDeletedMessageAttribute }) as? SolarDeletedMessageAttribute else {
            return false
        }
        return attr.isExpiredForCurrentLaunch
    }
}

func solarPurgeExpiredSessionMessages(postbox: Postbox) -> Signal<Void, NoError> {
    let pendingIds = SolarMessageVault.shared.consumeExpiredSessionMessageIds(currentLaunchId: SolarSessionRuntime.currentLaunchId)
    guard !pendingIds.isEmpty else {
        return .complete()
    }
    return solarDeleteRetainedMessages(postbox: postbox, refs: pendingIds)
}

/// Deletes messages on this device only: the server has deleted them already.
func solarDeleteRetainedMessages(postbox: Postbox, refs: [SolarPendingSessionMessageRef]) -> Signal<Void, NoError> {
    return postbox.transaction { transaction -> Void in
        var idsToDelete: [MessageId] = []
        for entry in refs {
            let messageId = MessageId(peerId: PeerId(entry.peerId), namespace: entry.namespace, id: entry.messageId)
            guard let message = transaction.getMessage(messageId) else {
                continue
            }
            if message.solarIsExpiredSessionOnly || (entry.sessionId == SolarMessageVault.erasedSessionId && message.solarIsDeleted) {
                idsToDelete.append(messageId)
            }
        }
        if !idsToDelete.isEmpty {
            _internal_deleteMessages(transaction: transaction, mediaBox: postbox.mediaBox, ids: idsToDelete, deleteMedia: true)
        }
    }
}
