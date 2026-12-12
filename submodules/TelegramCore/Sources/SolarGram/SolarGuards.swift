import Foundation
import CryptoKit
import SwiftSignalKit

public struct SolarStreakInfo: Codable, Equatable, Sendable {
    public var current: Int
    public var best: Int
    public var lastOutDay: Int
    public var lastInDay: Int
    public var lastStreakDay: Int
    public var isManualOverride: Bool
    public var isManualPinned: Bool
    public var peerTitle: String

    // Backward-compatible property mapped to lastStreakDay
    public var lastDayKey: Int {
        get { return self.lastStreakDay }
        set { self.lastStreakDay = newValue }
    }

    public init(
        current: Int = 0,
        best: Int = 0,
        lastOutDay: Int = 0,
        lastInDay: Int = 0,
        lastStreakDay: Int = 0,
        isManualOverride: Bool = false,
        isManualPinned: Bool = false,
        peerTitle: String = ""
    ) {
        self.current = current
        self.best = best
        self.lastOutDay = lastOutDay
        self.lastInDay = lastInDay
        self.lastStreakDay = lastStreakDay
        self.isManualOverride = isManualOverride
        self.isManualPinned = isManualPinned
        self.peerTitle = peerTitle
    }

    private enum CodingKeys: String, CodingKey {
        case current
        case best
        case lastOutDay
        case lastInDay
        case lastStreakDay
        case lastDayKey
        case isManualOverride
        case isManualPinned
        case peerTitle
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.current = try c.decodeIfPresent(Int.self, forKey: .current) ?? 0
        self.best = try c.decodeIfPresent(Int.self, forKey: .best) ?? self.current
        let legacyDay = try c.decodeIfPresent(Int.self, forKey: .lastDayKey) ?? 0
        self.lastStreakDay = try c.decodeIfPresent(Int.self, forKey: .lastStreakDay) ?? legacyDay
        self.lastOutDay = try c.decodeIfPresent(Int.self, forKey: .lastOutDay) ?? self.lastStreakDay
        self.lastInDay = try c.decodeIfPresent(Int.self, forKey: .lastInDay) ?? self.lastStreakDay
        self.isManualOverride = try c.decodeIfPresent(Bool.self, forKey: .isManualOverride) ?? false
        self.isManualPinned = try c.decodeIfPresent(Bool.self, forKey: .isManualPinned) ?? false
        self.peerTitle = try c.decodeIfPresent(String.self, forKey: .peerTitle) ?? ""
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(self.current, forKey: .current)
        try c.encode(self.best, forKey: .best)
        try c.encode(self.lastOutDay, forKey: .lastOutDay)
        try c.encode(self.lastInDay, forKey: .lastInDay)
        try c.encode(self.lastStreakDay, forKey: .lastStreakDay)
        try c.encode(self.isManualOverride, forKey: .isManualOverride)
        try c.encode(self.isManualPinned, forKey: .isManualPinned)
        try c.encode(self.peerTitle, forKey: .peerTitle)
    }
}

public final class SolarStreakStore: @unchecked Sendable {
    public static let shared = SolarStreakStore()

    private let lock = NSLock()
    private let fileURL: URL
    private var streaks: [Int64: SolarStreakInfo] = [:]
    private let revisionPromise = ValuePromise<Int>(0, ignoreRepeated: false)
    private var revisionCounter: Int = 0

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

    public var updatedSignal: Signal<Int, NoError> {
        return self.revisionPromise.get()
    }

    /// Converts Unix epoch seconds into a DST-safe local timezone integer day index (days since civil epoch).
    public static func localDayKey(for timestamp: Int32) -> Int {
        guard timestamp > 0 else { return 0 }
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        guard let y0 = comps.year, let m0 = comps.month, let d0 = comps.day else {
            return Int(timestamp) / 86400
        }
        return Self.daysFromCivil(year: y0, month: m0, day: d0)
    }

    public static func todayLocalDayKey() -> Int {
        return Self.localDayKey(for: Int32(Date().timeIntervalSince1970))
    }

    private static func daysFromCivil(year: Int, month: Int, day: Int) -> Int {
        var y = year
        if month <= 2 {
            y -= 1
        }
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    private func persistLocked() -> Int {
        if let encoded = try? JSONEncoder().encode(self.streaks) {
            try? encoded.write(to: self.fileURL, options: [.atomic])
        }
        self.revisionCounter += 1
        return self.revisionCounter
    }

    public func observeMessage(
        peerId: Int64,
        isOutgoing: Bool,
        isEligible: Bool,
        timestamp: Int32,
        peerTitle: String? = nil
    ) {
        let settings = SolarSettingsStore.shared.snapshot
        guard settings.chatStreaksEnabled else { return }

        if !isEligible {
            self.lock.lock()
            var bump: Int?
            if let existing = self.streaks[peerId], !existing.isManualOverride {
                self.streaks.removeValue(forKey: peerId)
                bump = self.persistLocked()
            }
            self.lock.unlock()
            if let bump {
                self.revisionPromise.set(bump)
            }
            return
        }

        let msgDay = Self.localDayKey(for: timestamp)
        let today = Self.todayLocalDayKey()
        guard msgDay >= today - 1 && msgDay <= today + 1 else { return }

        self.lock.lock()
        var info = self.streaks[peerId] ?? SolarStreakInfo()
        var changed = false

        if let peerTitle, !peerTitle.isEmpty, info.peerTitle != peerTitle {
            info.peerTitle = peerTitle
            changed = true
        }

        if isOutgoing {
            if msgDay > info.lastOutDay {
                info.lastOutDay = msgDay
                changed = true
            }
        } else {
            if msgDay > info.lastInDay {
                info.lastInDay = msgDay
                changed = true
            }
        }

        if info.lastOutDay == msgDay && info.lastInDay == msgDay && info.lastStreakDay < msgDay {
            if info.lastStreakDay == msgDay - 1 {
                info.current += 1
            } else if !info.isManualPinned {
                info.current = 1
            } else {
                info.current += 1
            }
            info.best = max(info.best, info.current)
            info.lastStreakDay = msgDay
            changed = true
        }

        var bump: Int?
        if changed {
            self.streaks[peerId] = info
            bump = self.persistLocked()
        }
        self.lock.unlock()

        if let bump {
            self.revisionPromise.set(bump)
        }
    }

    /// Admin streak override: directly sets current, best, and optional freeze/pin for any chat.
    public func setManualStreak(
        peerId: Int64,
        current: Int,
        best: Int? = nil,
        pinned: Bool? = nil,
        peerTitle: String? = nil
    ) {
        let today = Self.todayLocalDayKey()
        let clampedCurrent = max(0, current)

        self.lock.lock()
        var info = self.streaks[peerId] ?? SolarStreakInfo()
        info.current = clampedCurrent
        let resolvedBest = best ?? info.best
        info.best = max(clampedCurrent, resolvedBest)
        info.lastOutDay = today
        info.lastInDay = today
        info.lastStreakDay = today
        info.isManualOverride = true
        if let pinned {
            info.isManualPinned = pinned
        }
        if let peerTitle, !peerTitle.isEmpty {
            info.peerTitle = peerTitle
        }
        self.streaks[peerId] = info
        let bump = self.persistLocked()
        self.lock.unlock()

        SolarSettingsStore.shared.update { s in
            if info.isManualPinned {
                if !s.streakPinnedPeerIds.contains(peerId) {
                    s.streakPinnedPeerIds.append(peerId)
                }
            } else {
                s.streakPinnedPeerIds.removeAll { $0 == peerId }
            }
        }
        self.revisionPromise.set(bump)
    }

    public func resetStreak(peerId: Int64) {
        self.lock.lock()
        var bump: Int?
        if self.streaks.removeValue(forKey: peerId) != nil {
            bump = self.persistLocked()
        }
        self.lock.unlock()

        SolarSettingsStore.shared.update { s in
            s.streakPinnedPeerIds.removeAll { $0 == peerId }
        }
        if let bump {
            self.revisionPromise.set(bump)
        }
    }

    public func clearAllStreaks() {
        self.lock.lock()
        self.streaks.removeAll()
        let bump = self.persistLocked()
        self.lock.unlock()

        SolarSettingsStore.shared.update { s in
            s.streakPinnedPeerIds.removeAll()
        }
        self.revisionPromise.set(bump)
    }

    public func allStreaks() -> [(peerId: Int64, info: SolarStreakInfo)] {
        let today = Self.todayLocalDayKey()
        let pinnedSet = Set(SolarSettingsStore.shared.snapshot.streakPinnedPeerIds)
        self.lock.lock()
        let items = self.streaks.map { (peerId, stored) -> (Int64, SolarStreakInfo) in
            var copy = stored
            let pinned = copy.isManualPinned || pinnedSet.contains(peerId)
            if !pinned && copy.lastStreakDay < today - 1 {
                copy.current = 0
            }
            return (peerId, copy)
        }
        self.lock.unlock()
        return items.sorted {
            if $0.1.current != $1.1.current {
                return $0.1.current > $1.1.current
            }
            return $0.1.best > $1.1.best
        }
    }

    public func info(for peerId: Int64, isEligible: Bool = true) -> SolarStreakInfo? {
        let settings = SolarSettingsStore.shared.snapshot
        guard settings.chatStreaksEnabled else { return nil }

        let today = Self.todayLocalDayKey()
        self.lock.lock()
        let stored = self.streaks[peerId]
        self.lock.unlock()

        guard var value = stored else {
            return nil
        }
        if !isEligible && !value.isManualOverride {
            return nil
        }
        let pinned = value.isManualPinned || settings.streakPinnedPeerIds.contains(peerId)
        if !pinned && value.lastStreakDay < today - 1 {
            value.current = 0
        }
        if value.current == 0 && value.best == 0 && !value.isManualOverride {
            return nil
        }
        return value
    }

    public func formatBadge(for peerId: Int64, isEligible: Bool = true) -> String? {
        let settings = SolarSettingsStore.shared.snapshot
        guard settings.chatStreaksEnabled,
              let info = self.info(for: peerId, isEligible: isEligible) else {
            return nil
        }
        let pinned = info.isManualPinned || settings.streakPinnedPeerIds.contains(peerId)
        let threshold = (info.isManualOverride || pinned) ? 1 : max(1, settings.streakMinDays)
        guard info.current >= threshold else {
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
    private let onlineAlertPromise = ValuePromise<SolarActivityEvent?>(nil, ignoreRepeated: false)

    public var onlineAlertSignal: Signal<SolarActivityEvent?, NoError> {
        return self.onlineAlertPromise.get()
    }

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
        let settings = SolarSettingsStore.shared.snapshot
        guard settings.activityRadarEnabled || settings.presenceOnlineAlerts || settings.presenceWatchedPeerIds.contains(peerId) else { return }
        self.lock.lock()
        let prev = self.lastOnlineState[peerId]
        if prev == isOnline {
            self.lock.unlock()
            return
        }
        self.lastOnlineState[peerId] = isOnline
        self.lock.unlock()

        if prev != nil || isOnline {
            let event = SolarActivityEvent(
                peerId: peerId,
                peerTitle: peerTitle,
                kind: isOnline ? .online : .offline,
                details: isOnline ? solarText("В сети") : solarText("Не в сети")
            )
            if settings.activityRadarEnabled {
                self.record(event)
            }
            if isOnline && prev == false && (settings.presenceOnlineAlerts || settings.presenceWatchedPeerIds.contains(peerId)) {
                self.onlineAlertPromise.set(event)
            }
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

    /// Nil when the code is not the emergency PIN.
    public static func matchedAction(_ code: String) -> SolarDuressAction? {
        guard self.checkDuressPin(code) else {
            return nil
        }
        return SolarSettingsStore.shared.snapshot.duressAction
    }

    public static func checkAnonymousPin(_ code: String) -> Bool {
        let s = SolarSettingsStore.shared.snapshot
        guard s.anonymousSectionPasscodeEnabled, !s.anonymousPasscodeHash.isEmpty else {
            return true
        }
        return self.hashPin(code) == s.anonymousPasscodeHash
    }
}

public final class SolarHiddenMessageStore: @unchecked Sendable {
    public static let shared = SolarHiddenMessageStore()

    private let lock = NSLock()
    private let fileURL: URL
    private var hiddenKeys: Set<String> = []
    private let versionPromise = ValuePromise<Int>(0, ignoreRepeated: false)
    private var versionCounter: Int = 0

    public var versionSignal: Signal<Int, NoError> {
        return self.versionPromise.get()
    }

    public init() {
        let dir = (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true))
            .appendingPathComponent("SolarMessageVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("hidden_messages.json", isDirectory: false)
        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            self.hiddenKeys = Set(decoded)
        }
    }

    private func makeKey(peerId: Int64, messageId: Int32) -> String {
        return "\(peerId):\(messageId)"
    }

    public func hide(peerId: Int64, messageId: Int32) {
        let key = self.makeKey(peerId: peerId, messageId: messageId)
        self.lock.lock()
        let inserted = self.hiddenKeys.insert(key).inserted
        var bump: Int?
        if inserted {
            if let data = try? JSONEncoder().encode(Array(self.hiddenKeys)) {
                try? data.write(to: self.fileURL, options: [.atomic])
            }
            self.versionCounter += 1
            bump = self.versionCounter
        }
        self.lock.unlock()
        if let bump {
            self.versionPromise.set(bump)
        }
    }

    public func isHidden(peerId: Int64, messageId: Int32) -> Bool {
        let key = self.makeKey(peerId: peerId, messageId: messageId)
        self.lock.lock()
        let result = self.hiddenKeys.contains(key)
        self.lock.unlock()
        return result
    }

    public func clearAll() {
        self.lock.lock()
        self.hiddenKeys.removeAll()
        try? FileManager.default.removeItem(at: self.fileURL)
        self.versionCounter += 1
        let bump = self.versionCounter
        self.lock.unlock()
        self.versionPromise.set(bump)
    }

    public var count: Int {
        self.lock.lock()
        let c = self.hiddenKeys.count
        self.lock.unlock()
        return c
    }
}

/// The last exact online time this device has seen for a person, kept for when Telegram starts to hide it.
public final class SolarLastSeenStore: @unchecked Sendable {
    public static let shared = SolarLastSeenStore()

    private let lock = NSLock()
    private let saveQueue = DispatchQueue(label: "org.solargram.last-seen", qos: .utility)
    private let fileURL: URL
    private var timestamps: [Int64: Int32] = [:]
    private var isSaveScheduled = false

    public init() {
        let dir = (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true))
            .appendingPathComponent("SolarMessageVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("last_seen.json", isDirectory: false)
        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode([Int64: Int32].self, from: data) {
            self.timestamps = decoded
        }
    }

    public func record(_ values: [Int64: Int32]) {
        self.lock.lock()
        var isChanged = false
        for (peerId, timestamp) in values where timestamp > self.timestamps[peerId] ?? 0 {
            self.timestamps[peerId] = timestamp
            isChanged = true
        }
        let shouldSchedule = isChanged && !self.isSaveScheduled
        if shouldSchedule {
            self.isSaveScheduled = true
        }
        self.lock.unlock()

        // Presences arrive in bursts: they are written together.
        if shouldSchedule {
            self.saveQueue.asyncAfter(deadline: .now() + 3.0) { [weak self] in
                self?.save()
            }
        }
    }

    private func save() {
        self.lock.lock()
        self.isSaveScheduled = false
        let values = self.timestamps
        self.lock.unlock()
        if let data = try? JSONEncoder().encode(values) {
            try? data.write(to: self.fileURL, options: [.atomic])
        }
    }

    public func clearAll() {
        self.lock.lock()
        self.timestamps.removeAll()
        try? FileManager.default.removeItem(at: self.fileURL)
        self.lock.unlock()
    }

    public func timestamp(for peerId: Int64) -> Int32? {
        self.lock.lock()
        let result = self.timestamps[peerId]
        self.lock.unlock()
        return result
    }
}

public final class SolarBlockedPeerStore: @unchecked Sendable {
    public static let shared = SolarBlockedPeerStore()

    private let lock = NSLock()
    private let fileURL: URL
    private var blockedIds: Set<Int64> = []

    public init() {
        let dir = (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true))
            .appendingPathComponent("SolarMessageVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("blocked_peers.json", isDirectory: false)
        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode([Int64].self, from: data) {
            self.blockedIds = Set(decoded)
        }
    }

    public func setBlocked(peerId: Int64, blocked: Bool) {
        self.lock.lock()
        let changed: Bool
        if blocked {
            changed = self.blockedIds.insert(peerId).inserted
        } else {
            changed = self.blockedIds.remove(peerId) != nil
        }
        if changed, let data = try? JSONEncoder().encode(Array(self.blockedIds)) {
            try? data.write(to: self.fileURL, options: [.atomic])
        }
        self.lock.unlock()
    }

    public func isBlocked(_ peerId: Int64) -> Bool {
        self.lock.lock()
        let result = self.blockedIds.contains(peerId)
        self.lock.unlock()
        return result
    }
}
