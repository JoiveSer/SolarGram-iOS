import Foundation
import CryptoKit

public struct SolarStreakInfo: Codable, Equatable, Sendable {
    public var current: Int
    public var best: Int
    public var lastDayKey: Int

    public init(current: Int = 0, best: Int = 0, lastDayKey: Int = 0) {
        self.current = current
        self.best = best
        self.lastDayKey = lastDayKey
    }
}

public final class SolarStreakStore: @unchecked Sendable {
    public static let shared = SolarStreakStore()

    private let lock = NSLock()
    private let fileURL: URL
    private var streaks: [Int64: SolarStreakInfo] = [:]

    public init() {
        let dir = (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true))
            .appendingPathComponent("SolarMessageVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("streaks.json", isDirectory: false)

        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode([Int64: SolarStreakInfo].self, from: data) {
            self.streaks = decoded
        }
    }

    public func observeMessage(peerId: Int64, timestamp: Int32) {
        guard SolarSettingsStore.shared.snapshot.chatStreaksEnabled else { return }
        let dayKey = Int(timestamp) / 86400
        guard dayKey > 18000 else { return }

        self.lock.lock()
        var info = self.streaks[peerId] ?? SolarStreakInfo()
        if info.lastDayKey == 0 {
            info = SolarStreakInfo(current: 1, best: 1, lastDayKey: dayKey)
        } else if dayKey == info.lastDayKey {
            self.lock.unlock()
            return
        } else if dayKey == info.lastDayKey + 1 {
            info.current += 1
            info.best = max(info.best, info.current)
            info.lastDayKey = dayKey
        } else if dayKey > info.lastDayKey + 1 {
            info.current = 1
            info.best = max(info.best, 1)
            info.lastDayKey = dayKey
        }
        self.streaks[peerId] = info
        if let encoded = try? JSONEncoder().encode(self.streaks) {
            try? encoded.write(to: self.fileURL, options: [.atomic])
        }
        self.lock.unlock()
    }

    public func info(for peerId: Int64) -> SolarStreakInfo? {
        guard SolarSettingsStore.shared.snapshot.chatStreaksEnabled else { return nil }
        let todayKey = Int(Date().timeIntervalSince1970) / 86400
        self.lock.lock()
        let value = self.streaks[peerId]
        self.lock.unlock()
        guard let value, todayKey - value.lastDayKey <= 1 else {
            return nil
        }
        return value
    }

    public func formatBadge(for peerId: Int64) -> String? {
        guard let info = self.info(for: peerId), info.current >= 1 else {
            return nil
        }
        return "🔥\(info.current)"
    }
}

public struct SolarActivityEvent: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case online
        case offline
        case message
        case profileActivity
        case autoBan
    }

    public let id: String
    public let peerId: Int64
    public let peerTitle: String
    public let kind: Kind
    public let details: String
    public let timestamp: Int64

    public init(id: String = UUID().uuidString, peerId: Int64, peerTitle: String, kind: Kind, details: String, timestamp: Int64 = Int64(Date().timeIntervalSince1970)) {
        self.id = id
        self.peerId = peerId
        self.peerTitle = peerTitle
        self.kind = kind
        self.details = details
        self.timestamp = timestamp
    }
}

public final class SolarActivityRadarStore: @unchecked Sendable {
    public static let shared = SolarActivityRadarStore()

    private static let maxEvents = 400
    private let lock = NSLock()
    private let fileURL: URL
    private var eventsList: [SolarActivityEvent] = []
    private var lastOnlineState: [Int64: Bool] = [:]

    public init() {
        let dir = (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true))
            .appendingPathComponent("SolarMessageVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("activity_radar.json", isDirectory: false)

        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode([SolarActivityEvent].self, from: data) {
            self.eventsList = decoded
        }
    }

    public func recordPresenceTransition(peerId: Int64, peerTitle: String, isOnline: Bool) {
        guard SolarSettingsStore.shared.snapshot.activityRadarEnabled else { return }
        self.lock.lock()
        let prev = self.lastOnlineState[peerId]
        if prev == isOnline {
            self.lock.unlock()
            return
        }
        self.lastOnlineState[peerId] = isOnline
        self.lock.unlock()

        if prev != nil || isOnline {
            self.record(SolarActivityEvent(
                peerId: peerId,
                peerTitle: peerTitle,
                kind: isOnline ? .online : .offline,
                details: isOnline ? "Появился(лась) в сети" : "Вышел(ла) из сети"
            ))
        }
    }

    public func record(_ event: SolarActivityEvent) {
        guard SolarSettingsStore.shared.snapshot.activityRadarEnabled else { return }
        self.lock.lock()
        self.eventsList.insert(event, at: 0)
        if self.eventsList.count > Self.maxEvents {
            self.eventsList.removeLast(self.eventsList.count - Self.maxEvents)
        }
        if let encoded = try? JSONEncoder().encode(self.eventsList) {
            try? encoded.write(to: self.fileURL, options: [.atomic])
        }
        self.lock.unlock()
    }

    public func events(for peerId: Int64? = nil) -> [SolarActivityEvent] {
        self.lock.lock()
        let result = self.eventsList.filter { peerId == nil || $0.peerId == peerId }
        self.lock.unlock()
        return result
    }

    public func clear() {
        self.lock.lock()
        self.eventsList.removeAll()
        try? FileManager.default.removeItem(at: self.fileURL)
        self.lock.unlock()
    }
}

public final class SolarRegexMatcher: @unchecked Sendable {
    public static let shared = SolarRegexMatcher()

    private let lock = NSLock()
    private var cachedPatterns: [String] = []
    private var cachedCaseInsensitive = true
    private var cachedExpressions: [NSRegularExpression] = []

    public init() {}

    public func matches(_ text: String, patterns: [String], caseInsensitive: Bool, deadline: TimeInterval) -> Bool {
        guard !patterns.isEmpty, !text.isEmpty, text.utf8.count <= 16_384 else {
            return false
        }
        self.lock.lock()
        if self.cachedPatterns != patterns || self.cachedCaseInsensitive != caseInsensitive {
            var options: NSRegularExpression.Options = [.anchorsMatchLines]
            if caseInsensitive {
                options.insert(.caseInsensitive)
            }
            self.cachedExpressions = patterns.prefix(32).compactMap {
                try? NSRegularExpression(pattern: $0, options: options)
            }
            self.cachedPatterns = patterns
            self.cachedCaseInsensitive = caseInsensitive
        }
        let expressions = self.cachedExpressions
        self.lock.unlock()

        let range = NSRange(text.startIndex ..< text.endIndex, in: text)
        for expression in expressions {
            if Date.timeIntervalSinceReferenceDate > deadline {
                return false
            }
            if expression.firstMatch(in: text, options: [], range: range) != nil {
                return true
            }
        }
        return false
    }

    public static func stripZalgo(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        let result = text.unicodeScalars.filter { $0.properties.generalCategory != .nonspacingMark }
        return String(String.UnicodeScalarView(result))
    }
}

public enum SolarDuressSecurity {
    public static func hashPin(_ pin: String) -> String {
        let data = Data(("solar-duress-salt:" + pin).utf8)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func checkDuressPin(_ code: String) -> Bool {
        let s = SolarSettingsStore.shared.snapshot
        guard s.duressPasscodeEnabled, !s.duressPinHash.isEmpty else {
            return false
        }
        return self.hashPin(code) == s.duressPinHash
    }
}
