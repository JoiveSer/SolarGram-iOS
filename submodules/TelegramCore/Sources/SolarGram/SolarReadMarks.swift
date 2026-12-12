import Foundation
import Postbox
import SwiftSignalKit
internal import TelegramApi

/// Remembers when other people read the user's outgoing messages and opened their media.
/// The server only reports the read boundary, so a message is dated by the first boundary that covered it.
public final class SolarReadMarkStore: @unchecked Sendable {
    public static let shared = SolarReadMarkStore()

    private struct Mark: Codable {
        let maxId: Int32
        let date: Int32
    }

    private struct Storage: Codable {
        var history: [String: [Mark]] = [:]
        var contents: [String: [Mark]] = [:]
    }

    private static let maxMarksPerChat = 400

    private let lock = NSLock()
    private let saveQueue = DispatchQueue(label: "solargram.read-marks", qos: .utility)
    private let fileURL: URL
    private var storage = Storage()
    private var isSaveScheduled = false

    public init() {
        let dir = (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true))
            .appendingPathComponent("SolarMessageVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("read_marks.json", isDirectory: false)
        if let data = try? Data(contentsOf: self.fileURL), let decoded = try? JSONDecoder().decode(Storage.self, from: data) {
            self.storage = decoded
        }
    }

    private func key(accountPeerId: PeerId, peerId: PeerId) -> String {
        return "\(accountPeerId.toInt64()):\(peerId.toInt64())"
    }

    func recordHistoryRead(accountPeerId: PeerId, messageId: MessageId, date: Int32?) {
        guard SolarSettingsStore.shared.snapshot.spySaveReadMarks, messageId.peerId != accountPeerId else {
            return
        }
        let key = self.key(accountPeerId: accountPeerId, peerId: messageId.peerId)
        let mark = Mark(maxId: messageId.id, date: date ?? Int32(Date().timeIntervalSince1970))
        self.lock.lock()
        var marks = self.storage.history[key] ?? []
        if let last = marks.last, last.maxId >= mark.maxId {
            self.lock.unlock()
            return
        }
        marks.append(mark)
        if marks.count > Self.maxMarksPerChat {
            marks.removeFirst(marks.count - Self.maxMarksPerChat)
        }
        self.storage.history[key] = marks
        self.lock.unlock()
        self.scheduleSave()
    }

    func recordContentsRead(accountPeerId: PeerId, messageId: MessageId, date: Int32?) {
        guard SolarSettingsStore.shared.snapshot.spySaveReadMarks, messageId.peerId != accountPeerId else {
            return
        }
        let key = self.key(accountPeerId: accountPeerId, peerId: messageId.peerId)
        self.lock.lock()
        var marks = self.storage.contents[key] ?? []
        if marks.contains(where: { $0.maxId == messageId.id }) {
            self.lock.unlock()
            return
        }
        marks.append(Mark(maxId: messageId.id, date: date ?? Int32(Date().timeIntervalSince1970)))
        if marks.count > Self.maxMarksPerChat {
            marks.removeFirst(marks.count - Self.maxMarksPerChat)
        }
        self.storage.contents[key] = marks
        self.lock.unlock()
        self.scheduleSave()
    }

    public func historyReadDate(accountPeerId: PeerId, messageId: MessageId) -> Int32? {
        guard messageId.namespace == Namespaces.Message.Cloud else {
            return nil
        }
        self.lock.lock()
        defer { self.lock.unlock() }
        guard let marks = self.storage.history[self.key(accountPeerId: accountPeerId, peerId: messageId.peerId)] else {
            return nil
        }
        // The oldest kept mark also covers everything before it, so it says nothing about when those were read.
        guard let index = marks.firstIndex(where: { $0.maxId >= messageId.id }), index > 0 || marks[index].maxId == messageId.id else {
            return nil
        }
        return marks[index].date
    }

    public func contentsReadDate(accountPeerId: PeerId, messageId: MessageId) -> Int32? {
        guard messageId.namespace == Namespaces.Message.Cloud else {
            return nil
        }
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.storage.contents[self.key(accountPeerId: accountPeerId, peerId: messageId.peerId)]?.first(where: { $0.maxId == messageId.id })?.date
    }

    public func clearAll() {
        self.lock.lock()
        self.storage = Storage()
        try? FileManager.default.removeItem(at: self.fileURL)
        self.lock.unlock()
        self.scheduleSave()
    }

    private func scheduleSave() {
        self.lock.lock()
        if self.isSaveScheduled {
            self.lock.unlock()
            return
        }
        self.isSaveScheduled = true
        self.lock.unlock()
        self.saveQueue.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self else {
                return
            }
            self.lock.lock()
            self.isSaveScheduled = false
            let copy = self.storage
            self.lock.unlock()
            if let encoded = try? JSONEncoder().encode(copy) {
                try? encoded.write(to: self.fileURL, options: [.atomic])
            }
        }
    }
}

/// With read receipts hidden, replying still gives away that the chat was read. The "mark as read after sending"
/// setting sends the receipt at that point: after a message, a reaction, a vote or a bot button.
func solarMarkReadAfterAction(account: Account, peerId: PeerId) {
    guard SolarSettingsStore.shared.snapshot.markReadAfterSend, SolarSettingsStore.shared.shouldHideReadReceipts(peerId: peerId.toInt64()) else {
        return
    }
    guard peerId != account.peerId, peerId.namespace != Namespaces.Peer.SecretChat else {
        return
    }
    let network = account.network
    let stateManager = account.stateManager
    let _ = (account.postbox.transaction { transaction -> (Api.InputPeer, Int32)? in
        guard let peer = transaction.getPeer(peerId), let inputPeer = apiInputPeer(peer) else {
            return nil
        }
        guard let topId = transaction.getTopPeerMessageId(peerId: peerId, namespace: Namespaces.Message.Cloud) else {
            return nil
        }
        return (inputPeer, topId.id)
    }
    |> mapToSignal { value -> Signal<Void, NoError> in
        guard let (inputPeer, maxId) = value else {
            return .complete()
        }
        if case let .inputPeerChannel(data) = inputPeer {
            return network.request(Api.functions.channels.readHistory(channel: .inputChannel(.init(channelId: data.channelId, accessHash: data.accessHash)), maxId: maxId))
            |> `catch` { _ -> Signal<Api.Bool, NoError> in
                return .complete()
            }
            |> mapToSignal { _ -> Signal<Void, NoError> in
                return .complete()
            }
        }
        return network.request(Api.functions.messages.readHistory(peer: inputPeer, maxId: maxId))
        |> map(Optional.init)
        |> `catch` { _ -> Signal<Api.messages.AffectedMessages?, NoError> in
            return .single(nil)
        }
        |> mapToSignal { result -> Signal<Void, NoError> in
            if let result, case let .affectedMessages(data) = result {
                stateManager?.addUpdateGroups([.updatePts(pts: data.pts, ptsCount: data.ptsCount)])
            }
            return .complete()
        }
    }).startStandalone()
}
