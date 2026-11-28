import Foundation
import SwiftSignalKit

public struct SolarSettings: Codable, Equatable, Sendable {
    public var ghostHideReadReceipts: Bool
    public var ghostHideStoryViews: Bool
    public var ghostHideOnline: Bool
    public var ghostHideTyping: Bool

    public var saveDeletedMessages: Bool
    public var saveEditHistory: Bool
    public var deletedMessagePrefix: String

    public var autoHideStoryUserIds: [Int64]
    public var channelAutoBanEnabled: Bool
    public var chatStreaksEnabled: Bool
    public var activityRadarEnabled: Bool
    public var duressPasscodeEnabled: Bool

    public static let `default` = SolarSettings(
        ghostHideReadReceipts: false,
        ghostHideStoryViews: false,
        ghostHideOnline: false,
        ghostHideTyping: false,
        saveDeletedMessages: true,
        saveEditHistory: true,
        deletedMessagePrefix: "🧹",
        autoHideStoryUserIds: [],
        channelAutoBanEnabled: false,
        chatStreaksEnabled: true,
        activityRadarEnabled: false,
        duressPasscodeEnabled: false
    )

    public var isAnyGhostFlagEnabled: Bool {
        return self.ghostHideReadReceipts
            || self.ghostHideStoryViews
            || self.ghostHideOnline
            || self.ghostHideTyping
    }
}

public final class SolarSettingsStore: @unchecked Sendable {
    public static let shared = SolarSettingsStore()

    private static let storageKey = "solargram.settings.v1"

    private let lock = NSLock()
    private let defaults: UserDefaults
    private var currentValue: SolarSettings
    private let promise: ValuePromise<SolarSettings>

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let initial: SolarSettings
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(SolarSettings.self, from: data) {
            initial = decoded
        } else {
            initial = .default
        }
        self.currentValue = initial
        self.promise = ValuePromise<SolarSettings>(initial, ignoreRepeated: true)
    }

    public var snapshot: SolarSettings {
        self.lock.lock()
        let copy = self.currentValue
        self.lock.unlock()
        return copy
    }

    public var signal: Signal<SolarSettings, NoError> {
        return self.promise.get()
    }

    public func update(_ transform: (inout SolarSettings) -> Void) {
        self.lock.lock()
        var next = self.currentValue
        transform(&next)
        let changed = next != self.currentValue
        if changed {
            self.currentValue = next
            if let encoded = try? JSONEncoder().encode(next) {
                self.defaults.set(encoded, forKey: Self.storageKey)
            }
        }
        self.lock.unlock()

        if changed {
            self.promise.set(next)
        }
    }
}
