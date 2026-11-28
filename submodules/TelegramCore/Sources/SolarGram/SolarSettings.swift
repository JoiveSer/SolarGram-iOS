import Foundation
import SwiftSignalKit

public enum SolarDeletedSaveMode: Int, Codable, Equatable, Sendable, CaseIterable {
    case off = 0
    case untilRestart = 1
    case persistent = 2

    public var title: String {
        switch self {
        case .off: return "Выкл"
        case .untilRestart: return "Только до перезахода"
        case .persistent: return "Навсегда (перезаход)"
        }
    }
}

public enum SolarPeerIdDisplayMode: Int, Codable, Equatable, Sendable, CaseIterable {
    case hidden = 0
    case botApi = 1
    case rawId = 2

    public var title: String {
        switch self {
        case .hidden: return "Скрыт"
        case .botApi: return "Bot API (-100...)"
        case .rawId: return "Raw ID"
        }
    }
}

public struct SolarSettings: Codable, Equatable, Sendable {
    // Ghost Mode
    public var ghostHideReadReceipts: Bool
    public var ghostHideStoryViews: Bool
    public var ghostHideOnline: Bool
    public var ghostHideTyping: Bool
    public var ghostHideUploadProgress: Bool
    public var eternalOnline: Bool
    public var markReadAfterSend: Bool
    public var silentSendInGhostMode: Bool

    // Anti-Recall & History
    public var deletedSaveMode: SolarDeletedSaveMode
    public var saveEditHistory: Bool
    public var saveForBots: Bool
    public var saveMediaOnDelete: Bool
    public var deletedMessagePrefix: String
    public var editedMessageLabel: String
    public var semiTransparentDeleted: Bool

    // OutgoingGuard & Privacy
    public var stripTrackingOnSend: Bool
    public var antiCapsEnabled: Bool
    public var textReplacementsEnabled: Bool
    public var panguSpacingEnabled: Bool
    public var stripForeignAgentDisclaimer: Bool
    public var loginCodeLeakGuard: Bool
    public var forwardWithoutAuthor: Bool
    public var deleteForAllByDefault: Bool

    // SolarGram Exclusives
    public var chatStreaksEnabled: Bool
    public var activityRadarEnabled: Bool
    public var storyAutoHideEnabled: Bool
    public var autoHideStoryUserIds: [Int64]
    public var storyFeedHiddenPeerIds: [Int64]
    public var channelAutoBanEnabled: Bool
    public var channelBlockedUserIds: [Int64]
    public var duressPasscodeEnabled: Bool
    public var duressPinHash: String
    public var decoyModeActive: Bool
    public var hiddenChatIds: [Int64]
    public var hiddenChatsRevealed: Bool

    // Filters & Content
    public var regexFiltersEnabled: Bool
    public var regexIncludeChats: Bool
    public var regexCaseInsensitive: Bool
    public var regexPatterns: [String]
    public var filterZalgo: Bool
    public var disableAds: Bool
    public var disableStories: Bool
    public var forcedCopy: Bool
    public var localPremium: Bool
    public var streamerMode: Bool

    // Appearance & Helpers
    public var showMessageSeconds: Bool
    public var disableNumberRounding: Bool
    public var peerIdDisplayMode: SolarPeerIdDisplayMode
    public var stickerConfirmation: Bool
    public var gifConfirmation: Bool
    public var voiceConfirmation: Bool
    public var roundConfirmation: Bool

    public static let `default` = SolarSettings(
        ghostHideReadReceipts: false,
        ghostHideStoryViews: false,
        ghostHideOnline: false,
        ghostHideTyping: false,
        ghostHideUploadProgress: false,
        eternalOnline: false,
        markReadAfterSend: false,
        silentSendInGhostMode: false,
        deletedSaveMode: .persistent,
        saveEditHistory: true,
        saveForBots: false,
        saveMediaOnDelete: true,
        deletedMessagePrefix: "🧹",
        editedMessageLabel: "ред.",
        semiTransparentDeleted: false,
        stripTrackingOnSend: true,
        antiCapsEnabled: false,
        textReplacementsEnabled: true,
        panguSpacingEnabled: false,
        stripForeignAgentDisclaimer: false,
        loginCodeLeakGuard: true,
        forwardWithoutAuthor: false,
        deleteForAllByDefault: true,
        chatStreaksEnabled: true,
        activityRadarEnabled: true,
        storyAutoHideEnabled: true,
        autoHideStoryUserIds: [],
        storyFeedHiddenPeerIds: [],
        channelAutoBanEnabled: true,
        channelBlockedUserIds: [],
        duressPasscodeEnabled: false,
        duressPinHash: "",
        decoyModeActive: false,
        hiddenChatIds: [],
        hiddenChatsRevealed: false,
        regexFiltersEnabled: false,
        regexIncludeChats: false,
        regexCaseInsensitive: true,
        regexPatterns: [],
        filterZalgo: false,
        disableAds: true,
        disableStories: false,
        forcedCopy: true,
        localPremium: false,
        streamerMode: false,
        showMessageSeconds: false,
        disableNumberRounding: true,
        peerIdDisplayMode: .botApi,
        stickerConfirmation: false,
        gifConfirmation: false,
        voiceConfirmation: false,
        roundConfirmation: false
    )

    public init(
        ghostHideReadReceipts: Bool = false,
        ghostHideStoryViews: Bool = false,
        ghostHideOnline: Bool = false,
        ghostHideTyping: Bool = false,
        ghostHideUploadProgress: Bool = false,
        eternalOnline: Bool = false,
        markReadAfterSend: Bool = false,
        silentSendInGhostMode: Bool = false,
        deletedSaveMode: SolarDeletedSaveMode = .persistent,
        saveEditHistory: Bool = true,
        saveForBots: Bool = false,
        saveMediaOnDelete: Bool = true,
        deletedMessagePrefix: String = "🧹",
        editedMessageLabel: String = "ред.",
        semiTransparentDeleted: Bool = false,
        stripTrackingOnSend: Bool = true,
        antiCapsEnabled: Bool = false,
        textReplacementsEnabled: Bool = true,
        panguSpacingEnabled: Bool = false,
        stripForeignAgentDisclaimer: Bool = false,
        loginCodeLeakGuard: Bool = true,
        forwardWithoutAuthor: Bool = false,
        deleteForAllByDefault: Bool = true,
        chatStreaksEnabled: Bool = true,
        activityRadarEnabled: Bool = true,
        storyAutoHideEnabled: Bool = true,
        autoHideStoryUserIds: [Int64] = [],
        storyFeedHiddenPeerIds: [Int64] = [],
        channelAutoBanEnabled: Bool = true,
        channelBlockedUserIds: [Int64] = [],
        duressPasscodeEnabled: Bool = false,
        duressPinHash: String = "",
        decoyModeActive: Bool = false,
        hiddenChatIds: [Int64] = [],
        hiddenChatsRevealed: Bool = false,
        regexFiltersEnabled: Bool = false,
        regexIncludeChats: Bool = false,
        regexCaseInsensitive: Bool = true,
        regexPatterns: [String] = [],
        filterZalgo: Bool = false,
        disableAds: Bool = true,
        disableStories: Bool = false,
        forcedCopy: Bool = true,
        localPremium: Bool = false,
        streamerMode: Bool = false,
        showMessageSeconds: Bool = false,
        disableNumberRounding: Bool = true,
        peerIdDisplayMode: SolarPeerIdDisplayMode = .botApi,
        stickerConfirmation: Bool = false,
        gifConfirmation: Bool = false,
        voiceConfirmation: Bool = false,
        roundConfirmation: Bool = false
    ) {
        self.ghostHideReadReceipts = ghostHideReadReceipts
        self.ghostHideStoryViews = ghostHideStoryViews
        self.ghostHideOnline = ghostHideOnline
        self.ghostHideTyping = ghostHideTyping
        self.ghostHideUploadProgress = ghostHideUploadProgress
        self.eternalOnline = eternalOnline
        self.markReadAfterSend = markReadAfterSend
        self.silentSendInGhostMode = silentSendInGhostMode
        self.deletedSaveMode = deletedSaveMode
        self.saveEditHistory = saveEditHistory
        self.saveForBots = saveForBots
        self.saveMediaOnDelete = saveMediaOnDelete
        self.deletedMessagePrefix = deletedMessagePrefix
        self.editedMessageLabel = editedMessageLabel
        self.semiTransparentDeleted = semiTransparentDeleted
        self.stripTrackingOnSend = stripTrackingOnSend
        self.antiCapsEnabled = antiCapsEnabled
        self.textReplacementsEnabled = textReplacementsEnabled
        self.panguSpacingEnabled = panguSpacingEnabled
        self.stripForeignAgentDisclaimer = stripForeignAgentDisclaimer
        self.loginCodeLeakGuard = loginCodeLeakGuard
        self.forwardWithoutAuthor = forwardWithoutAuthor
        self.deleteForAllByDefault = deleteForAllByDefault
        self.chatStreaksEnabled = chatStreaksEnabled
        self.activityRadarEnabled = activityRadarEnabled
        self.storyAutoHideEnabled = storyAutoHideEnabled
        self.autoHideStoryUserIds = autoHideStoryUserIds
        self.storyFeedHiddenPeerIds = storyFeedHiddenPeerIds
        self.channelAutoBanEnabled = channelAutoBanEnabled
        self.channelBlockedUserIds = channelBlockedUserIds
        self.duressPasscodeEnabled = duressPasscodeEnabled
        self.duressPinHash = duressPinHash
        self.decoyModeActive = decoyModeActive
        self.hiddenChatIds = hiddenChatIds
        self.hiddenChatsRevealed = hiddenChatsRevealed
        self.regexFiltersEnabled = regexFiltersEnabled
        self.regexIncludeChats = regexIncludeChats
        self.regexCaseInsensitive = regexCaseInsensitive
        self.regexPatterns = regexPatterns
        self.filterZalgo = filterZalgo
        self.disableAds = disableAds
        self.disableStories = disableStories
        self.forcedCopy = forcedCopy
        self.localPremium = localPremium
        self.streamerMode = streamerMode
        self.showMessageSeconds = showMessageSeconds
        self.disableNumberRounding = disableNumberRounding
        self.peerIdDisplayMode = peerIdDisplayMode
        self.stickerConfirmation = stickerConfirmation
        self.gifConfirmation = gifConfirmation
        self.voiceConfirmation = voiceConfirmation
        self.roundConfirmation = roundConfirmation
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SolarSettings.default
        self.ghostHideReadReceipts = try c.decodeIfPresent(Bool.self, forKey: .ghostHideReadReceipts) ?? d.ghostHideReadReceipts
        self.ghostHideStoryViews = try c.decodeIfPresent(Bool.self, forKey: .ghostHideStoryViews) ?? d.ghostHideStoryViews
        self.ghostHideOnline = try c.decodeIfPresent(Bool.self, forKey: .ghostHideOnline) ?? d.ghostHideOnline
        self.ghostHideTyping = try c.decodeIfPresent(Bool.self, forKey: .ghostHideTyping) ?? d.ghostHideTyping
        self.ghostHideUploadProgress = try c.decodeIfPresent(Bool.self, forKey: .ghostHideUploadProgress) ?? d.ghostHideUploadProgress
        self.eternalOnline = try c.decodeIfPresent(Bool.self, forKey: .eternalOnline) ?? d.eternalOnline
        self.markReadAfterSend = try c.decodeIfPresent(Bool.self, forKey: .markReadAfterSend) ?? d.markReadAfterSend
        self.silentSendInGhostMode = try c.decodeIfPresent(Bool.self, forKey: .silentSendInGhostMode) ?? d.silentSendInGhostMode
        self.deletedSaveMode = try c.decodeIfPresent(SolarDeletedSaveMode.self, forKey: .deletedSaveMode) ?? d.deletedSaveMode
        self.saveEditHistory = try c.decodeIfPresent(Bool.self, forKey: .saveEditHistory) ?? d.saveEditHistory
        self.saveForBots = try c.decodeIfPresent(Bool.self, forKey: .saveForBots) ?? d.saveForBots
        self.saveMediaOnDelete = try c.decodeIfPresent(Bool.self, forKey: .saveMediaOnDelete) ?? d.saveMediaOnDelete
        self.deletedMessagePrefix = try c.decodeIfPresent(String.self, forKey: .deletedMessagePrefix) ?? d.deletedMessagePrefix
        self.editedMessageLabel = try c.decodeIfPresent(String.self, forKey: .editedMessageLabel) ?? d.editedMessageLabel
        self.semiTransparentDeleted = try c.decodeIfPresent(Bool.self, forKey: .semiTransparentDeleted) ?? d.semiTransparentDeleted
        self.stripTrackingOnSend = try c.decodeIfPresent(Bool.self, forKey: .stripTrackingOnSend) ?? d.stripTrackingOnSend
        self.antiCapsEnabled = try c.decodeIfPresent(Bool.self, forKey: .antiCapsEnabled) ?? d.antiCapsEnabled
        self.textReplacementsEnabled = try c.decodeIfPresent(Bool.self, forKey: .textReplacementsEnabled) ?? d.textReplacementsEnabled
        self.panguSpacingEnabled = try c.decodeIfPresent(Bool.self, forKey: .panguSpacingEnabled) ?? d.panguSpacingEnabled
        self.stripForeignAgentDisclaimer = try c.decodeIfPresent(Bool.self, forKey: .stripForeignAgentDisclaimer) ?? d.stripForeignAgentDisclaimer
        self.loginCodeLeakGuard = try c.decodeIfPresent(Bool.self, forKey: .loginCodeLeakGuard) ?? d.loginCodeLeakGuard
        self.forwardWithoutAuthor = try c.decodeIfPresent(Bool.self, forKey: .forwardWithoutAuthor) ?? d.forwardWithoutAuthor
        self.deleteForAllByDefault = try c.decodeIfPresent(Bool.self, forKey: .deleteForAllByDefault) ?? d.deleteForAllByDefault
        self.chatStreaksEnabled = try c.decodeIfPresent(Bool.self, forKey: .chatStreaksEnabled) ?? d.chatStreaksEnabled
        self.activityRadarEnabled = try c.decodeIfPresent(Bool.self, forKey: .activityRadarEnabled) ?? d.activityRadarEnabled
        self.storyAutoHideEnabled = try c.decodeIfPresent(Bool.self, forKey: .storyAutoHideEnabled) ?? d.storyAutoHideEnabled
        self.autoHideStoryUserIds = try c.decodeIfPresent([Int64].self, forKey: .autoHideStoryUserIds) ?? d.autoHideStoryUserIds
        self.storyFeedHiddenPeerIds = try c.decodeIfPresent([Int64].self, forKey: .storyFeedHiddenPeerIds) ?? d.storyFeedHiddenPeerIds
        self.channelAutoBanEnabled = try c.decodeIfPresent(Bool.self, forKey: .channelAutoBanEnabled) ?? d.channelAutoBanEnabled
        self.channelBlockedUserIds = try c.decodeIfPresent([Int64].self, forKey: .channelBlockedUserIds) ?? d.channelBlockedUserIds
        self.duressPasscodeEnabled = try c.decodeIfPresent(Bool.self, forKey: .duressPasscodeEnabled) ?? d.duressPasscodeEnabled
        self.duressPinHash = try c.decodeIfPresent(String.self, forKey: .duressPinHash) ?? d.duressPinHash
        self.decoyModeActive = try c.decodeIfPresent(Bool.self, forKey: .decoyModeActive) ?? d.decoyModeActive
        self.hiddenChatIds = try c.decodeIfPresent([Int64].self, forKey: .hiddenChatIds) ?? d.hiddenChatIds
        self.hiddenChatsRevealed = try c.decodeIfPresent(Bool.self, forKey: .hiddenChatsRevealed) ?? d.hiddenChatsRevealed
        self.regexFiltersEnabled = try c.decodeIfPresent(Bool.self, forKey: .regexFiltersEnabled) ?? d.regexFiltersEnabled
        self.regexIncludeChats = try c.decodeIfPresent(Bool.self, forKey: .regexIncludeChats) ?? d.regexIncludeChats
        self.regexCaseInsensitive = try c.decodeIfPresent(Bool.self, forKey: .regexCaseInsensitive) ?? d.regexCaseInsensitive
        self.regexPatterns = try c.decodeIfPresent([String].self, forKey: .regexPatterns) ?? d.regexPatterns
        self.filterZalgo = try c.decodeIfPresent(Bool.self, forKey: .filterZalgo) ?? d.filterZalgo
        self.disableAds = try c.decodeIfPresent(Bool.self, forKey: .disableAds) ?? d.disableAds
        self.disableStories = try c.decodeIfPresent(Bool.self, forKey: .disableStories) ?? d.disableStories
        self.forcedCopy = try c.decodeIfPresent(Bool.self, forKey: .forcedCopy) ?? d.forcedCopy
        self.localPremium = try c.decodeIfPresent(Bool.self, forKey: .localPremium) ?? d.localPremium
        self.streamerMode = try c.decodeIfPresent(Bool.self, forKey: .streamerMode) ?? d.streamerMode
        self.showMessageSeconds = try c.decodeIfPresent(Bool.self, forKey: .showMessageSeconds) ?? d.showMessageSeconds
        self.disableNumberRounding = try c.decodeIfPresent(Bool.self, forKey: .disableNumberRounding) ?? d.disableNumberRounding
        self.peerIdDisplayMode = try c.decodeIfPresent(SolarPeerIdDisplayMode.self, forKey: .peerIdDisplayMode) ?? d.peerIdDisplayMode
        self.stickerConfirmation = try c.decodeIfPresent(Bool.self, forKey: .stickerConfirmation) ?? d.stickerConfirmation
        self.gifConfirmation = try c.decodeIfPresent(Bool.self, forKey: .gifConfirmation) ?? d.gifConfirmation
        self.voiceConfirmation = try c.decodeIfPresent(Bool.self, forKey: .voiceConfirmation) ?? d.voiceConfirmation
        self.roundConfirmation = try c.decodeIfPresent(Bool.self, forKey: .roundConfirmation) ?? d.roundConfirmation
    }

    public var isAnyGhostFlagEnabled: Bool {
        return self.ghostHideReadReceipts
            || self.ghostHideStoryViews
            || self.ghostHideOnline
            || self.ghostHideTyping
            || self.ghostHideUploadProgress
    }

    public var saveDeletedMessages: Bool {
        get { return self.deletedSaveMode != .off }
        set { self.deletedSaveMode = newValue ? .persistent : .off }
    }
}

public final class SolarSettingsStore: @unchecked Sendable {
    public static let shared = SolarSettingsStore()

    private static let storageKey = "solargram.settings.v2"
    private static let legacyStorageKey = "solargram.settings.v1"

    private let lock = NSLock()
    private let defaults: UserDefaults
    private var currentValue: SolarSettings
    private let promise: ValuePromise<SolarSettings>

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let initial: SolarSettings
        if let data = defaults.data(forKey: Self.storageKey) ?? defaults.data(forKey: Self.legacyStorageKey),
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

    public func isChatHidden(_ peerId: Int64) -> Bool {
        let s = self.snapshot
        if s.duressPasscodeEnabled && s.decoyModeActive {
            return true
        }
        if !s.hiddenChatsRevealed && s.hiddenChatIds.contains(peerId) {
            return true
        }
        return false
    }
}
