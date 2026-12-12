import Foundation
import Postbox
import SwiftSignalKit

/// The chats this account opened last, newest first. Kept on this device only, and only while the setting is on.
public final class SolarRecentChatsStore: @unchecked Sendable {
    public static let shared = SolarRecentChatsStore()

    private static let maxCount = 50

    private let lock = NSLock()
    private let defaults: UserDefaults = .standard
    private let versionPromise = ValuePromise<Int>(0, ignoreRepeated: false)

    public var updated: Signal<Int, NoError> {
        return self.versionPromise.get()
    }

    public init() {
    }

    private static let storageKeyPrefix = "solargram.recent-chats."

    private func storageKey(accountPeerId: EnginePeer.Id) -> String {
        return "\(SolarRecentChatsStore.storageKeyPrefix)\(accountPeerId.toInt64())"
    }

    private func load(accountPeerId: EnginePeer.Id) -> [Int64] {
        let values = self.defaults.array(forKey: self.storageKey(accountPeerId: accountPeerId)) as? [NSNumber] ?? []
        return values.map { (value: NSNumber) -> Int64 in
            return value.int64Value
        }
    }

    public func peerIds(accountPeerId: EnginePeer.Id) -> [EnginePeer.Id] {
        self.lock.lock()
        let values = self.load(accountPeerId: accountPeerId)
        self.lock.unlock()
        return values.map { (value: Int64) -> EnginePeer.Id in
            return EnginePeer.Id(value)
        }
    }

    public func recordOpened(peerId: EnginePeer.Id, accountPeerId: EnginePeer.Id) {
        guard SolarSettingsStore.shared.snapshot.rememberRecentChats else {
            return
        }
        let rawPeerId = peerId.toInt64()
        self.lock.lock()
        var values = self.load(accountPeerId: accountPeerId)
        let isChanged = values.first != rawPeerId
        if isChanged {
            values.removeAll(where: { $0 == rawPeerId })
            values.insert(rawPeerId, at: 0)
            let stored: [NSNumber] = values.prefix(SolarRecentChatsStore.maxCount).map { (value: Int64) -> NSNumber in
                return NSNumber(value: value)
            }
            self.defaults.set(stored, forKey: self.storageKey(accountPeerId: accountPeerId))
        }
        self.lock.unlock()
        if isChanged {
            self.versionPromise.set(0)
        }
    }

    public func clear(accountPeerId: EnginePeer.Id) {
        self.lock.lock()
        self.defaults.removeObject(forKey: self.storageKey(accountPeerId: accountPeerId))
        self.lock.unlock()
        self.versionPromise.set(0)
    }

    public func clearAll() {
        self.lock.lock()
        for key in self.defaults.dictionaryRepresentation().keys where key.hasPrefix(SolarRecentChatsStore.storageKeyPrefix) {
            self.defaults.removeObject(forKey: key)
        }
        self.lock.unlock()
        self.versionPromise.set(0)
    }
}
