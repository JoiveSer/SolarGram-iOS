import Foundation
import Postbox
import SwiftSignalKit

public struct SolarArchivedAttachment: Codable, Equatable, Sendable {
    public let id: String
    public let storedFileName: String
    public let displayName: String
    public let mimeType: String
    public let sizeBytes: Int64

    public init(id: String, storedFileName: String, displayName: String, mimeType: String, sizeBytes: Int64) {
        self.id = id
        self.storedFileName = storedFileName
        self.displayName = displayName
        self.mimeType = mimeType
        self.sizeBytes = sizeBytes
    }
}

public struct SolarMessageRecord: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case deleted
        case edited
    }

    public let id: String
    public let peerId: Int64
    public let namespace: Int32
    public let messageId: Int32
    public let messageTimestamp: Int32
    public let capturedAt: Int64
    public let kind: Kind
    public let peerTitle: String
    public let authorName: String
    public let text: String
    public let attachments: [SolarArchivedAttachment]
    public let isSessionOnly: Bool
    public let sessionId: String

    public init(
        id: String,
        peerId: Int64,
        namespace: Int32,
        messageId: Int32,
        messageTimestamp: Int32,
        capturedAt: Int64,
        kind: Kind,
        peerTitle: String,
        authorName: String,
        text: String,
        attachments: [SolarArchivedAttachment],
        isSessionOnly: Bool,
        sessionId: String
    ) {
        self.id = id
        self.peerId = peerId
        self.namespace = namespace
        self.messageId = messageId
        self.messageTimestamp = messageTimestamp
        self.capturedAt = capturedAt
        self.kind = kind
        self.peerTitle = peerTitle
        self.authorName = authorName
        self.text = text
        self.attachments = attachments
        self.isSessionOnly = isSessionOnly
        self.sessionId = sessionId
    }
}

public struct SolarPendingSessionMessageRef: Codable, Equatable, Sendable {
    public let peerId: Int64
    public let namespace: Int32
    public let messageId: Int32
    public let sessionId: String
}

public final class SolarMessageVault: @unchecked Sendable {
    public static let shared = SolarMessageVault()

    private static let maxPersistentRecords = 2500
    /// Stands in for a launch id, so that the messages are deleted on the next launch if they are not deleted before.
    static let erasedSessionId = "erased"
    private static let maxAttachmentCopyBytes: Int64 = 64 * 1024 * 1024

    private let lock = NSLock()
    private let rootDir: URL
    private let attachmentsDir: URL
    private let recordsURL: URL
    private let sessionIndexURL: URL

    private var persistentRecords: [SolarMessageRecord] = []
    private var sessionRecords: [SolarMessageRecord] = []
    private var pendingSessionRefs: [SolarPendingSessionMessageRef] = []

    public init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        self.rootDir = appSupport.appendingPathComponent("SolarMessageVault", isDirectory: true)
        self.attachmentsDir = self.rootDir.appendingPathComponent("Attachments", isDirectory: true)
        self.recordsURL = self.rootDir.appendingPathComponent("persistent_records.json", isDirectory: false)
        self.sessionIndexURL = self.rootDir.appendingPathComponent("session_pending_cleanup.json", isDirectory: false)

        try? FileManager.default.createDirectory(at: self.rootDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: self.attachmentsDir, withIntermediateDirectories: true)

        if let data = try? Data(contentsOf: self.recordsURL),
           let decoded = try? JSONDecoder().decode([SolarMessageRecord].self, from: data) {
            self.persistentRecords = decoded
        }
        if let sData = try? Data(contentsOf: self.sessionIndexURL),
           let sDecoded = try? JSONDecoder().decode([SolarPendingSessionMessageRef].self, from: sData) {
            self.pendingSessionRefs = sDecoded
        }
    }

    public func consumeExpiredSessionMessageIds(currentLaunchId: String) -> [SolarPendingSessionMessageRef] {
        self.lock.lock()
        let expired = self.pendingSessionRefs.filter { $0.sessionId != currentLaunchId }
        if !expired.isEmpty {
            self.pendingSessionRefs.removeAll(where: { $0.sessionId != currentLaunchId })
            self.saveSessionIndexLocked()
        }
        self.lock.unlock()
        return expired
    }

    public func deletedRecords(peerId: Int64? = nil) -> [SolarMessageRecord] {
        self.lock.lock()
        let combined = (self.sessionRecords + self.persistentRecords)
            .filter { $0.kind == .deleted }
            .filter { peerId == nil || $0.peerId == peerId }
            .sorted { $0.capturedAt > $1.capturedAt }
        self.lock.unlock()
        return combined
    }

    public func editedRecords(peerId: Int64, messageId: Int32) -> [SolarMessageRecord] {
        self.lock.lock()
        let list = (self.sessionRecords + self.persistentRecords)
            .filter { $0.kind == .edited && $0.peerId == peerId && $0.messageId == messageId }
            .sorted { $0.capturedAt > $1.capturedAt }
        self.lock.unlock()
        return list
    }

    public func allEditedRecords(peerId: Int64? = nil) -> [SolarMessageRecord] {
        self.lock.lock()
        let list = (self.sessionRecords + self.persistentRecords)
            .filter { $0.kind == .edited }
            .filter { peerId == nil || $0.peerId == peerId }
            .sorted { $0.capturedAt > $1.capturedAt }
        self.lock.unlock()
        return list
    }

    public func attachmentURL(storedFileName: String) -> URL? {
        let candidate = self.attachmentsDir.appendingPathComponent(storedFileName, isDirectory: false)
        return FileManager.default.fileExists(atPath: candidate.path) ? candidate : nil
    }

    public func statsSummary() -> (deletedCount: Int, editedCount: Int, persistentCount: Int, sessionCount: Int) {
        self.lock.lock()
        let all = self.sessionRecords + self.persistentRecords
        let d = all.filter { $0.kind == .deleted }.count
        let e = all.filter { $0.kind == .edited }.count
        let p = self.persistentRecords.count
        let s = self.sessionRecords.count
        self.lock.unlock()
        return (d, e, p, s)
    }

    public func clearAll() {
        self.lock.lock()
        self.persistentRecords.removeAll()
        self.sessionRecords.removeAll()
        self.pendingSessionRefs.removeAll()
        try? FileManager.default.removeItem(at: self.recordsURL)
        try? FileManager.default.removeItem(at: self.sessionIndexURL)
        try? FileManager.default.removeItem(at: self.attachmentsDir)
        try? FileManager.default.createDirectory(at: self.attachmentsDir, withIntermediateDirectories: true)
        self.lock.unlock()
    }

    /// Empties the archive and returns the messages that it kept in the chats. They are still to be deleted there.
    func eraseEverything() -> [SolarPendingSessionMessageRef] {
        self.lock.lock()
        var refs: [SolarPendingSessionMessageRef] = self.pendingSessionRefs.map { ref -> SolarPendingSessionMessageRef in
            return SolarPendingSessionMessageRef(peerId: ref.peerId, namespace: ref.namespace, messageId: ref.messageId, sessionId: Self.erasedSessionId)
        }
        for record in self.sessionRecords + self.persistentRecords where record.kind == .deleted {
            refs.append(SolarPendingSessionMessageRef(peerId: record.peerId, namespace: record.namespace, messageId: record.messageId, sessionId: Self.erasedSessionId))
        }
        self.persistentRecords.removeAll()
        self.sessionRecords.removeAll()
        self.pendingSessionRefs = refs
        self.saveSessionIndexLocked()
        try? FileManager.default.removeItem(at: self.recordsURL)
        try? FileManager.default.removeItem(at: self.attachmentsDir)
        try? FileManager.default.createDirectory(at: self.attachmentsDir, withIntermediateDirectories: true)
        self.lock.unlock()
        return refs
    }

    func forgetErasedMessages() {
        self.lock.lock()
        self.pendingSessionRefs.removeAll(where: { $0.sessionId == Self.erasedSessionId })
        self.saveSessionIndexLocked()
        self.lock.unlock()
    }

    private func isExpiringOrSecret(_ message: Message, keepOneViewMedia: Bool) -> Bool {
        if message.id.peerId.namespace == Namespaces.Peer.SecretChat {
            return true
        }
        if keepOneViewMedia {
            return false
        }
        return message.attributes.contains {
            $0 is AutoremoveTimeoutMessageAttribute
                || $0 is AutoclearTimeoutMessageAttribute
                || $0 is EphemeralMessageAttribute
                || $0 is EphemeralReplacementMessageAttribute
                || $0 is EphemeralOutgoingMessageAttribute
        }
    }

    private func shouldCaptureMedia(transaction: Transaction, message: Message, settings: SolarSettings) -> Bool {
        guard settings.saveMediaOnDelete else {
            return false
        }
        let peer = transaction.getPeer(message.id.peerId)
        if let user = peer as? TelegramUser {
            if user.botInfo != nil {
                return settings.saveMediaBots
            }
            return settings.saveMediaPrivate
        } else if peer is TelegramGroup {
            return settings.saveMediaGroups
        } else if let channel = peer as? TelegramChannel {
            if case .broadcast = channel.info {
                return settings.saveMediaChannels
            }
            return settings.saveMediaGroups
        }
        return settings.saveMediaPrivate
    }

    private func captureAttachments(transaction: Transaction, mediaBox: MediaBox, message: Message, persistent: Bool) -> [SolarArchivedAttachment] {
        let settings = SolarSettingsStore.shared.snapshot
        guard persistent && self.shouldCaptureMedia(transaction: transaction, message: message, settings: settings) else {
            return []
        }
        let maxBytes = Int64(max(1, settings.attachmentsMaxSizeMb)) * 1024 * 1024
        var results: [SolarArchivedAttachment] = []
        var items: [(MediaResource, String, String)] = []
        for media in message.media {
            if let image = media as? TelegramMediaImage, let rep = largestImageRepresentation(image.representations) {
                items.append((rep.resource, "photo_\(message.id.id).jpg", "image/jpeg"))
            } else if let file = media as? TelegramMediaFile {
                if (file.isSticker || file.isAnimatedSticker) && !settings.saveMediaStickers {
                    continue
                }
                let name = file.fileName ?? (file.isVideo ? "video_\(message.id.id).mp4" : "file_\(message.id.id)")
                items.append((file.resource, name, file.mimeType))
            }
        }
        for (resource, displayName, mimeType) in items.prefix(4) {
            guard let sourcePath = mediaBox.completedResourcePath(resource) else {
                continue
            }
            let sourceUrl = URL(fileURLWithPath: sourcePath)
            guard let attrs = try? FileManager.default.attributesOfItem(atPath: sourcePath),
                  let fileSize = (attrs[.size] as? NSNumber)?.int64Value,
                  fileSize > 0 && fileSize <= maxBytes else {
                continue
            }
            let safeName = displayName.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: ":", with: "_")
            let storedName = "\(message.id.peerId.toInt64())_\(message.id.id)_\(UUID().uuidString.prefix(8))_\(safeName)"
            let destUrl = self.attachmentsDir.appendingPathComponent(storedName, isDirectory: false)
            if (try? FileManager.default.copyItem(at: sourceUrl, to: destUrl)) != nil {
                results.append(SolarArchivedAttachment(
                    id: UUID().uuidString,
                    storedFileName: storedName,
                    displayName: displayName,
                    mimeType: mimeType,
                    sizeBytes: fileSize
                ))
            }
        }
        return results
    }

    private func peerDisplayTitle(transaction: Transaction, peerId: PeerId) -> String {
        guard let peer = transaction.getPeer(peerId) else {
            return "Peer \(peerId.toInt64())"
        }
        if let user = peer as? TelegramUser {
            let parts = [user.firstName, user.lastName].compactMap { $0 }.filter { !$0.isEmpty }
            return parts.isEmpty ? (user.username ?? "User \(peerId.toInt64())") : parts.joined(separator: " ")
        } else if let group = peer as? TelegramGroup {
            return group.title
        } else if let channel = peer as? TelegramChannel {
            return channel.title
        }
        return "Peer \(peerId.toInt64())"
    }

    private func authorDisplayName(message: Message) -> String {
        guard let author = message.author else {
            return ""
        }
        if let user = author as? TelegramUser {
            let parts = [user.firstName, user.lastName].compactMap { $0 }.filter { !$0.isEmpty }
            return parts.isEmpty ? (user.username ?? "User") : parts.joined(separator: " ")
        } else if let channel = author as? TelegramChannel {
            return channel.title
        }
        return ""
    }

    func archiveEdit(transaction: Transaction, mediaBox: MediaBox, previous: Message, updated: StoreMessage) {
        let settings = SolarSettingsStore.shared.snapshot
        guard settings.saveEditHistory, !SolarSettingsStore.shared.isSavingExcluded(previous.id.peerId.toInt64()) else {
            return
        }
        guard previous.id.namespace == Namespaces.Message.Cloud, !self.isExpiringOrSecret(previous, keepOneViewMedia: settings.keepOneViewMedia) else {
            return
        }
        let isBot = (transaction.getPeer(previous.id.peerId) as? TelegramUser)?.botInfo != nil
            || (previous.author as? TelegramUser)?.botInfo != nil
        if isBot && !settings.saveForBots {
            return
        }
        guard updated.text != previous.text else {
            return
        }
        let persistent = settings.deletedSaveMode != .untilRestart
        let attachments = self.captureAttachments(transaction: transaction, mediaBox: mediaBox, message: previous, persistent: persistent)
        let record = SolarMessageRecord(
            id: UUID().uuidString,
            peerId: previous.id.peerId.toInt64(),
            namespace: previous.id.namespace,
            messageId: previous.id.id,
            messageTimestamp: previous.timestamp,
            capturedAt: Int64(Date().timeIntervalSince1970),
            kind: .edited,
            peerTitle: self.peerDisplayTitle(transaction: transaction, peerId: previous.id.peerId),
            authorName: self.authorDisplayName(message: previous),
            text: previous.text,
            attachments: attachments,
            isSessionOnly: !persistent,
            sessionId: SolarSessionRuntime.currentLaunchId
        )
        self.appendRecord(record, persistent: persistent)
    }

    func retainDeletedMessage(transaction: Transaction, mediaBox: MediaBox, message: Message) -> Bool {
        let settings = SolarSettingsStore.shared.snapshot
        let mode = settings.deletedSaveMode
        guard mode != .off, !SolarSettingsStore.shared.isSavingExcluded(message.id.peerId.toInt64()) else {
            return false
        }
        guard message.id.namespace == Namespaces.Message.Cloud, !self.isExpiringOrSecret(message, keepOneViewMedia: settings.keepOneViewMedia) else {
            return false
        }
        if message.isCopyProtected() && !settings.forcedCopy {
            return false
        }
        let isBot = (transaction.getPeer(message.id.peerId) as? TelegramUser)?.botInfo != nil
            || (message.author as? TelegramUser)?.botInfo != nil
        if isBot && !settings.saveForBots {
            return false
        }

        // Ignore pure service actions with no text and no media
        let hasMeaningfulMedia = message.media.contains { !($0 is TelegramMediaAction) }
        guard !message.text.isEmpty || hasMeaningfulMedia else {
            return false
        }

        if let existingAttr = message.solarDeletedAttribute {
            // Already retained as deleted: keep unless it belongs to an expired SessionOnly launch
            return !existingAttr.isExpiredForCurrentLaunch
        }

        let isSessionOnly = (mode == .untilRestart)
        let persistent = (mode == .persistent)
        let now = Int64(Date().timeIntervalSince1970)
        let launchId = SolarSessionRuntime.currentLaunchId

        let attachments = self.captureAttachments(transaction: transaction, mediaBox: mediaBox, message: message, persistent: persistent)
        let displayText: String
        if !message.text.isEmpty {
            displayText = message.text
        } else if message.media.contains(where: { $0 is TelegramMediaImage }) {
            displayText = solarText("[Фото]")
        } else if let file = message.media.first(where: { $0 is TelegramMediaFile }) as? TelegramMediaFile {
            if file.isVoice {
                displayText = solarText("[Голосовое сообщение]")
            } else if file.isInstantVideo {
                displayText = solarText("[Видеосообщение]")
            } else if file.isVideo {
                displayText = solarText("[Видео]")
            } else if file.isSticker {
                displayText = solarText("[Стикер]")
            } else {
                displayText = solarText("[Файл: %@]", "\(file.fileName ?? solarText("вложение"))")
            }
        } else {
            displayText = solarText("[Сообщение]")
        }

        let record = SolarMessageRecord(
            id: UUID().uuidString,
            peerId: message.id.peerId.toInt64(),
            namespace: message.id.namespace,
            messageId: message.id.id,
            messageTimestamp: message.timestamp,
            capturedAt: now,
            kind: .deleted,
            peerTitle: self.peerDisplayTitle(transaction: transaction, peerId: message.id.peerId),
            authorName: self.authorDisplayName(message: message),
            text: displayText,
            attachments: attachments,
            isSessionOnly: isSessionOnly,
            sessionId: launchId
        )
        self.appendRecord(record, persistent: persistent)

        if isSessionOnly {
            self.recordPendingSessionCleanup(peerId: message.id.peerId.toInt64(), namespace: message.id.namespace, messageId: message.id.id, sessionId: launchId)
        }

        transaction.updateMessage(message.id, update: { previous in
            var attributes = previous.attributes.filter { !($0 is SolarDeletedMessageAttribute) }
            attributes.append(SolarDeletedMessageAttribute(deletedAt: now, sessionId: launchId, isSessionOnly: isSessionOnly))
            var flags = StoreMessageFlags(previous.flags)
            flags.remove(.TopIndexable)
            flags.remove(.CountedAsIncoming)
            return .update(StoreMessage(updating: previous, attributes: attributes, tags: previous.tags))
        })

        return true
    }

    func archiveHistoryRange(transaction: Transaction, mediaBox: MediaBox, peerId: PeerId, namespace: MessageId.Namespace, maxId: MessageId.Id) -> Set<MessageId> {
        let settings = SolarSettingsStore.shared.snapshot
        guard settings.deletedSaveMode != .off, namespace == Namespaces.Message.Cloud else {
            return []
        }
        var retained = Set<MessageId>()
        transaction.withAllMessages(peerId: peerId, { message in
            if message.id.namespace == namespace && message.id.id <= maxId {
                if self.retainDeletedMessage(transaction: transaction, mediaBox: mediaBox, message: message) {
                    retained.insert(message.id)
                }
            }
            return true
        })
        return retained
    }

    private func recordPendingSessionCleanup(peerId: Int64, namespace: Int32, messageId: Int32, sessionId: String) {
        self.lock.lock()
        let ref = SolarPendingSessionMessageRef(peerId: peerId, namespace: namespace, messageId: messageId, sessionId: sessionId)
        if !self.pendingSessionRefs.contains(ref) {
            self.pendingSessionRefs.append(ref)
            self.saveSessionIndexLocked()
        }
        self.lock.unlock()
    }

    private func appendRecord(_ record: SolarMessageRecord, persistent: Bool) {
        self.lock.lock()
        if persistent {
            self.persistentRecords.removeAll {
                $0.kind == record.kind && $0.peerId == record.peerId && $0.messageId == record.messageId && $0.text == record.text
            }
            self.persistentRecords.insert(record, at: 0)
            if self.persistentRecords.count > Self.maxPersistentRecords {
                self.persistentRecords.removeLast(self.persistentRecords.count - Self.maxPersistentRecords)
            }
            self.savePersistentLocked()
        } else {
            self.sessionRecords.insert(record, at: 0)
            if self.sessionRecords.count > 500 {
                self.sessionRecords.removeLast(self.sessionRecords.count - 500)
            }
        }
        self.lock.unlock()
    }

    private func savePersistentLocked() {
        if let data = try? JSONEncoder().encode(self.persistentRecords) {
            try? data.write(to: self.recordsURL, options: [.atomic])
        }
    }

    private func saveSessionIndexLocked() {
        if let data = try? JSONEncoder().encode(self.pendingSessionRefs) {
            try? data.write(to: self.sessionIndexURL, options: [.atomic])
        }
    }
}
