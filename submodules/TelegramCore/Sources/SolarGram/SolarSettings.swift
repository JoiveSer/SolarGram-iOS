import Foundation
import SwiftSignalKit

public let solarGramVersion = "1.2"

public enum SolarDeletedSaveMode: Int, Codable, Equatable, Sendable, CaseIterable {
    case off = 0
    case untilRestart = 1
    case persistent = 2

    public var title: String {
        switch self {
        case .off: return solarText("Выкл")
        case .untilRestart: return solarText("До перезапуска приложения")
        case .persistent: return solarText("Сохранять навсегда")
        }
    }
}

/// What the emergency PIN does on the lock screen.
public enum SolarDuressAction: Int, Codable, Equatable, Sendable, CaseIterable {
    case decoy = 0
    case eraseData = 1

    public var title: String {
        switch self {
        case .decoy: return solarText("Открывает ложный режим без чатов")
        case .eraseData: return solarText("Стирает данные и закрывает приложение")
        }
    }
}

public enum SolarPeerIdDisplayMode: Int, Codable, Equatable, Sendable, CaseIterable {
    case hidden = 0
    case botApi = 1
    case rawId = 2

    public var title: String {
        switch self {
        case .hidden: return solarText("Скрыт")
        case .botApi: return "Bot API (-100...)"
        case .rawId: return "Raw ID"
        }
    }
}

/// Who translates messages. Anything but Telegram falls back to Telegram when it fails.
public enum SolarTranslationProvider: Int, Codable, Equatable, Sendable, CaseIterable {
    case telegram = 0
    case system = 1
    case google = 2
}

/// The design of the system font the app is drawn in. It is read once, when the app starts.
public enum SolarAppFont: Int, Codable, Equatable, Sendable, CaseIterable {
    case system = 0
    case rounded = 1
    case serif = 2
    case monospaced = 3
}

public enum SolarChatExclusionMode: Int, Codable, Equatable, Sendable, CaseIterable {
    case globalDefault = 0
    case forceAllow = 1
    case forceBlock = 2

    public var title: String {
        switch self {
        case .globalDefault: return solarText("Как глобально")
        case .forceAllow: return solarText("Всегда разрешать")
        case .forceBlock: return solarText("Всегда скрывать")
        }
    }
}

public struct SolarTextReplacement: Codable, Equatable, Sendable {
    public var pattern: String
    public var replacement: String

    public init(pattern: String, replacement: String) {
        self.pattern = pattern
        self.replacement = replacement
    }
}

public struct SolarSettings: Codable, Equatable, Sendable {
    // Anonymous Controls (Ghost Mode + Privacy Hardening)
    public var ghostHideReadReceipts: Bool
    public var ghostHideStoryViews: Bool
    public var ghostHideOnline: Bool
    public var ghostHideTyping: Bool
    public var ghostHideUploadProgress: Bool
    public var eternalOnline: Bool
    public var markReadAfterSend: Bool
    public var silentSendInGhostMode: Bool
    public var sendOfflinePacketAfterOnline: Bool
    public var suggestGhostModeBeforeViewingStory: Bool
    public var spySaveReadMarks: Bool
    public var forceRelayCalls: Bool
    public var callConfirmation: Bool
    public var stripImageExif: Bool
    public var disableLinkPreviews: Bool
    public var autoRejectSecretChats: Bool
    public var confirmExternalLinks: Bool
    public var hideFromBlocked: Bool
    public var outgoingNoForwards: Bool
    public var anonymousSectionPasscodeEnabled: Bool
    public var anonymousPasscodeHash: String

    // Anti-Recall & History
    public var deletedSaveMode: SolarDeletedSaveMode
    public var saveEditHistory: Bool
    public var saveForBots: Bool
    public var saveMediaOnDelete: Bool
    public var saveMediaPrivate: Bool
    public var saveMediaGroups: Bool
    public var saveMediaChannels: Bool
    public var saveMediaBots: Bool
    public var saveMediaStickers: Bool
    public var attachmentsMaxSizeMb: Int
    public var keepOneViewMedia: Bool
    public var deletedMessagePrefix: String
    public var editedMessageLabel: String
    public var semiTransparentDeleted: Bool
    public var antiRecallExcludedPeerIds: [Int64]
    public var readExclusionModes: [Int64: Int]
    public var typingExclusionModes: [Int64: Int]
    public var storyExclusionModes: [Int64: Int]

    // OutgoingGuard & Privacy
    public var stripTrackingOnSend: Bool
    public var antiCapsEnabled: Bool
    public var textReplacementsEnabled: Bool
    public var customTextReplacements: [SolarTextReplacement]
    public var panguSpacingEnabled: Bool
    public var stripForeignAgentDisclaimer: Bool
    public var loginCodeLeakGuard: Bool
    public var forwardWithoutAuthor: Bool
    public var deleteForAllByDefault: Bool

    // SolarGram Exclusives & Streaks
    public var chatStreaksEnabled: Bool
    public var streakMinDays: Int
    public var streakOnlyPrivate: Bool
    public var streakPinnedPeerIds: [Int64]
    public var activityRadarEnabled: Bool
    public var presenceOnlineAlerts: Bool
    public var presenceWatchedPeerIds: [Int64]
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
    public var unreadChatsFirst: Bool
    public var hideBirthdays: Bool
    public var hideGiftsUi: Bool
    public var hideSimilarChannels: Bool
    public var disableGreetingSticker: Bool
    public var copyUsernameAsLink: Bool
    public var hidePremiumStatuses: Bool
    public var disableCustomBackgrounds: Bool
    public var hideShareButton: Bool
    public var phishingGuard: Bool
    public var hideReactionsInChannels: Bool
    public var hideReactionsInGroups: Bool
    public var hideReactionsInPrivateChats: Bool
    public var shadowBannedPeerIds: [Int64]
    public var hideAllChatsFolder: Bool
    public var rememberLastSeen: Bool
    public var unlimitedRecentStickers: Bool
    public var translationProvider: SolarTranslationProvider
    public var solarBrainEnabled: Bool
    public var solarBrainEndpoint: String
    public var solarBrainModel: String
    public var localFolders: Bool
    public var randomFileNames: Bool
    public var streamerMaskPrivacy: Bool
    public var streamerMaskNotifications: Bool
    public var streamerHideFromCapture: Bool
    public var simpleReplies: Bool
    public var hideChannelBottomButton: Bool
    public var showMessageDetailsInContextMenu: Bool
    public var showRepeatMessageInContextMenu: Bool
    public var showHideMessageInContextMenu: Bool
    public var showShareAsPictureInContextMenu: Bool
    public var showForwardWithoutAuthorInContextMenu: Bool
    public var showEditHistoryInContextMenu: Bool
    public var showAttachButtonInMessageField: Bool
    public var showCommandsButtonInMessageField: Bool
    public var showEmojiButtonInMessageField: Bool
    public var showMicrophoneButtonInMessageField: Bool
    public var showAutoDeleteButtonInMessageField: Bool
    public var showGiftButtonInMessageField: Bool
    public var showAiEditorButtonInMessageField: Bool
    public var appFont: SolarAppFont
    public var avatarCorners: Int
    public var singleCornerRadius: Bool
    public var rememberRecentChats: Bool
    public var useScheduledMessages: Bool
    public var onlineBlink: Bool
    public var duressAction: SolarDuressAction
    public var blockExternalLookups: Bool
    public var openSpoilers: Bool
    public var improveLinkPreviews: Bool
    public var removeMessageTail: Bool
    public var replaceBottomInfoWithIcons: Bool
    public var quickAdminShortcuts: Bool
    public var showOnlyAddedEmojisAndStickers: Bool
    public var uploadSpeedBoost: Bool
    public var downloadSpeedBoost: Bool
    public var disableOpenLinkWarning: Bool
    public var displayGhostStatus: Bool
    public var hideNotificationCounters: Bool

    public static let `default` = SolarSettings(
        ghostHideReadReceipts: false,
        ghostHideStoryViews: false,
        ghostHideOnline: false,
        ghostHideTyping: false,
        ghostHideUploadProgress: false,
        eternalOnline: false,
        markReadAfterSend: false,
        silentSendInGhostMode: false,
        sendOfflinePacketAfterOnline: false,
        suggestGhostModeBeforeViewingStory: false,
        spySaveReadMarks: true,
        forceRelayCalls: true,
        callConfirmation: false,
        stripImageExif: true,
        disableLinkPreviews: false,
        autoRejectSecretChats: false,
        confirmExternalLinks: true,
        hideFromBlocked: false,
        outgoingNoForwards: false,
        anonymousSectionPasscodeEnabled: false,
        anonymousPasscodeHash: "",
        deletedSaveMode: .persistent,
        saveEditHistory: true,
        saveForBots: false,
        saveMediaOnDelete: true,
        saveMediaPrivate: true,
        saveMediaGroups: true,
        saveMediaChannels: false,
        saveMediaBots: false,
        saveMediaStickers: false,
        attachmentsMaxSizeMb: 64,
        keepOneViewMedia: true,
        deletedMessagePrefix: "🧹",
        editedMessageLabel: "",
        semiTransparentDeleted: false,
        antiRecallExcludedPeerIds: [],
        readExclusionModes: [:],
        typingExclusionModes: [:],
        storyExclusionModes: [:],
        stripTrackingOnSend: true,
        antiCapsEnabled: false,
        textReplacementsEnabled: true,
        customTextReplacements: [],
        panguSpacingEnabled: false,
        stripForeignAgentDisclaimer: false,
        loginCodeLeakGuard: true,
        forwardWithoutAuthor: false,
        deleteForAllByDefault: true,
        chatStreaksEnabled: true,
        streakMinDays: 2,
        streakOnlyPrivate: false,
        streakPinnedPeerIds: [],
        activityRadarEnabled: true,
        presenceOnlineAlerts: false,
        presenceWatchedPeerIds: [],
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
        roundConfirmation: false,
        unreadChatsFirst: false,
        hideBirthdays: false,
        hideGiftsUi: false,
        hideSimilarChannels: false,
        disableGreetingSticker: false,
        copyUsernameAsLink: false,
        hidePremiumStatuses: false,
        disableCustomBackgrounds: false,
        hideShareButton: false,
        phishingGuard: true,
        hideReactionsInChannels: false,
        hideReactionsInGroups: false,
        hideReactionsInPrivateChats: false,
        shadowBannedPeerIds: [],
        hideAllChatsFolder: false,
        rememberLastSeen: false,
        unlimitedRecentStickers: false,
        translationProvider: .telegram,
        solarBrainEnabled: false,
        solarBrainEndpoint: "",
        solarBrainModel: "",
        localFolders: false,
        randomFileNames: false,
        streamerMaskPrivacy: true,
        streamerMaskNotifications: true,
        streamerHideFromCapture: true,
        simpleReplies: false,
        hideChannelBottomButton: false,
        showMessageDetailsInContextMenu: true,
        showRepeatMessageInContextMenu: true,
        showHideMessageInContextMenu: true,
        showShareAsPictureInContextMenu: true,
        showForwardWithoutAuthorInContextMenu: true,
        showEditHistoryInContextMenu: true,
        showAttachButtonInMessageField: true,
        showCommandsButtonInMessageField: true,
        showEmojiButtonInMessageField: true,
        showMicrophoneButtonInMessageField: true,
        showAutoDeleteButtonInMessageField: true,
        showGiftButtonInMessageField: true,
        showAiEditorButtonInMessageField: true,
        appFont: .system,
        avatarCorners: 23,
        singleCornerRadius: false,
        rememberRecentChats: false,
        useScheduledMessages: false,
        onlineBlink: false,
        duressAction: .decoy,
        blockExternalLookups: true,
        openSpoilers: false,
        improveLinkPreviews: false,
        removeMessageTail: false,
        replaceBottomInfoWithIcons: true,
        quickAdminShortcuts: true,
        showOnlyAddedEmojisAndStickers: false,
        uploadSpeedBoost: false,
        downloadSpeedBoost: false,
        disableOpenLinkWarning: false,
        displayGhostStatus: true,
        hideNotificationCounters: false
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
        sendOfflinePacketAfterOnline: Bool = false,
        suggestGhostModeBeforeViewingStory: Bool = false,
        spySaveReadMarks: Bool = true,
        forceRelayCalls: Bool = true,
        callConfirmation: Bool = false,
        stripImageExif: Bool = true,
        disableLinkPreviews: Bool = false,
        autoRejectSecretChats: Bool = false,
        confirmExternalLinks: Bool = true,
        hideFromBlocked: Bool = false,
        outgoingNoForwards: Bool = false,
        anonymousSectionPasscodeEnabled: Bool = false,
        anonymousPasscodeHash: String = "",
        deletedSaveMode: SolarDeletedSaveMode = .persistent,
        saveEditHistory: Bool = true,
        saveForBots: Bool = false,
        saveMediaOnDelete: Bool = true,
        saveMediaPrivate: Bool = true,
        saveMediaGroups: Bool = true,
        saveMediaChannels: Bool = false,
        saveMediaBots: Bool = false,
        saveMediaStickers: Bool = false,
        attachmentsMaxSizeMb: Int = 64,
        keepOneViewMedia: Bool = true,
        deletedMessagePrefix: String = "🧹",
        editedMessageLabel: String = "",
        semiTransparentDeleted: Bool = false,
        antiRecallExcludedPeerIds: [Int64] = [],
        readExclusionModes: [Int64: Int] = [:],
        typingExclusionModes: [Int64: Int] = [:],
        storyExclusionModes: [Int64: Int] = [:],
        stripTrackingOnSend: Bool = true,
        antiCapsEnabled: Bool = false,
        textReplacementsEnabled: Bool = true,
        customTextReplacements: [SolarTextReplacement] = [],
        panguSpacingEnabled: Bool = false,
        stripForeignAgentDisclaimer: Bool = false,
        loginCodeLeakGuard: Bool = true,
        forwardWithoutAuthor: Bool = false,
        deleteForAllByDefault: Bool = true,
        chatStreaksEnabled: Bool = true,
        streakMinDays: Int = 2,
        streakOnlyPrivate: Bool = false,
        streakPinnedPeerIds: [Int64] = [],
        activityRadarEnabled: Bool = true,
        presenceOnlineAlerts: Bool = false,
        presenceWatchedPeerIds: [Int64] = [],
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
        roundConfirmation: Bool = false,
        unreadChatsFirst: Bool = false,
        hideBirthdays: Bool = false,
        hideGiftsUi: Bool = false,
        hideSimilarChannels: Bool = false,
        disableGreetingSticker: Bool = false,
        copyUsernameAsLink: Bool = false,
        hidePremiumStatuses: Bool = false,
        disableCustomBackgrounds: Bool = false,
        hideShareButton: Bool = false,
        phishingGuard: Bool = true,
        hideReactionsInChannels: Bool = false,
        hideReactionsInGroups: Bool = false,
        hideReactionsInPrivateChats: Bool = false,
        shadowBannedPeerIds: [Int64] = [],
        hideAllChatsFolder: Bool = false,
        rememberLastSeen: Bool = false,
        unlimitedRecentStickers: Bool = false,
        translationProvider: SolarTranslationProvider = .telegram,
        solarBrainEnabled: Bool = false,
        solarBrainEndpoint: String = "",
        solarBrainModel: String = "",
        localFolders: Bool = false,
        randomFileNames: Bool = false,
        streamerMaskPrivacy: Bool = true,
        streamerMaskNotifications: Bool = true,
        streamerHideFromCapture: Bool = true,
        simpleReplies: Bool = false,
        hideChannelBottomButton: Bool = false,
        showMessageDetailsInContextMenu: Bool = true,
        showRepeatMessageInContextMenu: Bool = true,
        showHideMessageInContextMenu: Bool = true,
        showShareAsPictureInContextMenu: Bool = true,
        showForwardWithoutAuthorInContextMenu: Bool = true,
        showEditHistoryInContextMenu: Bool = true,
        showAttachButtonInMessageField: Bool = true,
        showCommandsButtonInMessageField: Bool = true,
        showEmojiButtonInMessageField: Bool = true,
        showMicrophoneButtonInMessageField: Bool = true,
        showAutoDeleteButtonInMessageField: Bool = true,
        showGiftButtonInMessageField: Bool = true,
        showAiEditorButtonInMessageField: Bool = true,
        appFont: SolarAppFont = .system,
        avatarCorners: Int = 23,
        singleCornerRadius: Bool = false,
        rememberRecentChats: Bool = false,
        useScheduledMessages: Bool = false,
        onlineBlink: Bool = false,
        duressAction: SolarDuressAction = .decoy,
        blockExternalLookups: Bool = true,
        openSpoilers: Bool = false,
        improveLinkPreviews: Bool = false,
        removeMessageTail: Bool = false,
        replaceBottomInfoWithIcons: Bool = true,
        quickAdminShortcuts: Bool = true,
        showOnlyAddedEmojisAndStickers: Bool = false,
        uploadSpeedBoost: Bool = false,
        downloadSpeedBoost: Bool = false,
        disableOpenLinkWarning: Bool = false,
        displayGhostStatus: Bool = true,
        hideNotificationCounters: Bool = false
    ) {
        self.ghostHideReadReceipts = ghostHideReadReceipts
        self.ghostHideStoryViews = ghostHideStoryViews
        self.ghostHideOnline = ghostHideOnline
        self.ghostHideTyping = ghostHideTyping
        self.ghostHideUploadProgress = ghostHideUploadProgress
        self.eternalOnline = eternalOnline
        self.markReadAfterSend = markReadAfterSend
        self.silentSendInGhostMode = silentSendInGhostMode
        self.sendOfflinePacketAfterOnline = sendOfflinePacketAfterOnline
        self.suggestGhostModeBeforeViewingStory = suggestGhostModeBeforeViewingStory
        self.spySaveReadMarks = spySaveReadMarks
        self.forceRelayCalls = forceRelayCalls
        self.callConfirmation = callConfirmation
        self.stripImageExif = stripImageExif
        self.disableLinkPreviews = disableLinkPreviews
        self.autoRejectSecretChats = autoRejectSecretChats
        self.confirmExternalLinks = confirmExternalLinks
        self.hideFromBlocked = hideFromBlocked
        self.outgoingNoForwards = outgoingNoForwards
        self.anonymousSectionPasscodeEnabled = anonymousSectionPasscodeEnabled
        self.anonymousPasscodeHash = anonymousPasscodeHash
        self.deletedSaveMode = deletedSaveMode
        self.saveEditHistory = saveEditHistory
        self.saveForBots = saveForBots
        self.saveMediaOnDelete = saveMediaOnDelete
        self.saveMediaPrivate = saveMediaPrivate
        self.saveMediaGroups = saveMediaGroups
        self.saveMediaChannels = saveMediaChannels
        self.saveMediaBots = saveMediaBots
        self.saveMediaStickers = saveMediaStickers
        self.attachmentsMaxSizeMb = attachmentsMaxSizeMb
        self.keepOneViewMedia = keepOneViewMedia
        self.deletedMessagePrefix = deletedMessagePrefix
        self.editedMessageLabel = editedMessageLabel
        self.semiTransparentDeleted = semiTransparentDeleted
        self.antiRecallExcludedPeerIds = antiRecallExcludedPeerIds
        self.readExclusionModes = readExclusionModes
        self.typingExclusionModes = typingExclusionModes
        self.storyExclusionModes = storyExclusionModes
        self.stripTrackingOnSend = stripTrackingOnSend
        self.antiCapsEnabled = antiCapsEnabled
        self.textReplacementsEnabled = textReplacementsEnabled
        self.customTextReplacements = customTextReplacements
        self.panguSpacingEnabled = panguSpacingEnabled
        self.stripForeignAgentDisclaimer = stripForeignAgentDisclaimer
        self.loginCodeLeakGuard = loginCodeLeakGuard
        self.forwardWithoutAuthor = forwardWithoutAuthor
        self.deleteForAllByDefault = deleteForAllByDefault
        self.chatStreaksEnabled = chatStreaksEnabled
        self.streakMinDays = streakMinDays
        self.streakOnlyPrivate = streakOnlyPrivate
        self.streakPinnedPeerIds = streakPinnedPeerIds
        self.activityRadarEnabled = activityRadarEnabled
        self.presenceOnlineAlerts = presenceOnlineAlerts
        self.presenceWatchedPeerIds = presenceWatchedPeerIds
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
        self.unreadChatsFirst = unreadChatsFirst
        self.hideBirthdays = hideBirthdays
        self.hideGiftsUi = hideGiftsUi
        self.hideSimilarChannels = hideSimilarChannels
        self.disableGreetingSticker = disableGreetingSticker
        self.copyUsernameAsLink = copyUsernameAsLink
        self.hidePremiumStatuses = hidePremiumStatuses
        self.disableCustomBackgrounds = disableCustomBackgrounds
        self.hideShareButton = hideShareButton
        self.phishingGuard = phishingGuard
        self.hideReactionsInChannels = hideReactionsInChannels
        self.hideReactionsInGroups = hideReactionsInGroups
        self.hideReactionsInPrivateChats = hideReactionsInPrivateChats
        self.shadowBannedPeerIds = shadowBannedPeerIds
        self.hideAllChatsFolder = hideAllChatsFolder
        self.rememberLastSeen = rememberLastSeen
        self.unlimitedRecentStickers = unlimitedRecentStickers
        self.translationProvider = translationProvider
        self.solarBrainEnabled = solarBrainEnabled
        self.solarBrainEndpoint = solarBrainEndpoint
        self.solarBrainModel = solarBrainModel
        self.localFolders = localFolders
        self.randomFileNames = randomFileNames
        self.streamerMaskPrivacy = streamerMaskPrivacy
        self.streamerMaskNotifications = streamerMaskNotifications
        self.streamerHideFromCapture = streamerHideFromCapture
        self.simpleReplies = simpleReplies
        self.hideChannelBottomButton = hideChannelBottomButton
        self.showMessageDetailsInContextMenu = showMessageDetailsInContextMenu
        self.showRepeatMessageInContextMenu = showRepeatMessageInContextMenu
        self.showHideMessageInContextMenu = showHideMessageInContextMenu
        self.showShareAsPictureInContextMenu = showShareAsPictureInContextMenu
        self.showForwardWithoutAuthorInContextMenu = showForwardWithoutAuthorInContextMenu
        self.showEditHistoryInContextMenu = showEditHistoryInContextMenu
        self.showAttachButtonInMessageField = showAttachButtonInMessageField
        self.showCommandsButtonInMessageField = showCommandsButtonInMessageField
        self.showEmojiButtonInMessageField = showEmojiButtonInMessageField
        self.showMicrophoneButtonInMessageField = showMicrophoneButtonInMessageField
        self.showAutoDeleteButtonInMessageField = showAutoDeleteButtonInMessageField
        self.showGiftButtonInMessageField = showGiftButtonInMessageField
        self.showAiEditorButtonInMessageField = showAiEditorButtonInMessageField
        self.appFont = appFont
        self.avatarCorners = avatarCorners
        self.singleCornerRadius = singleCornerRadius
        self.rememberRecentChats = rememberRecentChats
        self.useScheduledMessages = useScheduledMessages
        self.onlineBlink = onlineBlink
        self.duressAction = duressAction
        self.blockExternalLookups = blockExternalLookups
        self.openSpoilers = openSpoilers
        self.improveLinkPreviews = improveLinkPreviews
        self.removeMessageTail = removeMessageTail
        self.replaceBottomInfoWithIcons = replaceBottomInfoWithIcons
        self.quickAdminShortcuts = quickAdminShortcuts
        self.showOnlyAddedEmojisAndStickers = showOnlyAddedEmojisAndStickers
        self.uploadSpeedBoost = uploadSpeedBoost
        self.downloadSpeedBoost = downloadSpeedBoost
        self.disableOpenLinkWarning = disableOpenLinkWarning
        self.displayGhostStatus = displayGhostStatus
        self.hideNotificationCounters = hideNotificationCounters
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
        self.sendOfflinePacketAfterOnline = try c.decodeIfPresent(Bool.self, forKey: .sendOfflinePacketAfterOnline) ?? d.sendOfflinePacketAfterOnline
        self.suggestGhostModeBeforeViewingStory = try c.decodeIfPresent(Bool.self, forKey: .suggestGhostModeBeforeViewingStory) ?? d.suggestGhostModeBeforeViewingStory
        self.spySaveReadMarks = try c.decodeIfPresent(Bool.self, forKey: .spySaveReadMarks) ?? d.spySaveReadMarks
        self.forceRelayCalls = try c.decodeIfPresent(Bool.self, forKey: .forceRelayCalls) ?? d.forceRelayCalls
        self.callConfirmation = try c.decodeIfPresent(Bool.self, forKey: .callConfirmation) ?? d.callConfirmation
        self.stripImageExif = try c.decodeIfPresent(Bool.self, forKey: .stripImageExif) ?? d.stripImageExif
        self.disableLinkPreviews = try c.decodeIfPresent(Bool.self, forKey: .disableLinkPreviews) ?? d.disableLinkPreviews
        self.autoRejectSecretChats = try c.decodeIfPresent(Bool.self, forKey: .autoRejectSecretChats) ?? d.autoRejectSecretChats
        self.confirmExternalLinks = try c.decodeIfPresent(Bool.self, forKey: .confirmExternalLinks) ?? d.confirmExternalLinks
        self.hideFromBlocked = try c.decodeIfPresent(Bool.self, forKey: .hideFromBlocked) ?? d.hideFromBlocked
        self.outgoingNoForwards = try c.decodeIfPresent(Bool.self, forKey: .outgoingNoForwards) ?? d.outgoingNoForwards
        self.anonymousSectionPasscodeEnabled = try c.decodeIfPresent(Bool.self, forKey: .anonymousSectionPasscodeEnabled) ?? d.anonymousSectionPasscodeEnabled
        self.anonymousPasscodeHash = try c.decodeIfPresent(String.self, forKey: .anonymousPasscodeHash) ?? d.anonymousPasscodeHash
        self.deletedSaveMode = try c.decodeIfPresent(SolarDeletedSaveMode.self, forKey: .deletedSaveMode) ?? d.deletedSaveMode
        self.saveEditHistory = try c.decodeIfPresent(Bool.self, forKey: .saveEditHistory) ?? d.saveEditHistory
        self.saveForBots = try c.decodeIfPresent(Bool.self, forKey: .saveForBots) ?? d.saveForBots
        self.saveMediaOnDelete = try c.decodeIfPresent(Bool.self, forKey: .saveMediaOnDelete) ?? d.saveMediaOnDelete
        self.saveMediaPrivate = try c.decodeIfPresent(Bool.self, forKey: .saveMediaPrivate) ?? d.saveMediaPrivate
        self.saveMediaGroups = try c.decodeIfPresent(Bool.self, forKey: .saveMediaGroups) ?? d.saveMediaGroups
        self.saveMediaChannels = try c.decodeIfPresent(Bool.self, forKey: .saveMediaChannels) ?? d.saveMediaChannels
        self.saveMediaBots = try c.decodeIfPresent(Bool.self, forKey: .saveMediaBots) ?? d.saveMediaBots
        self.saveMediaStickers = try c.decodeIfPresent(Bool.self, forKey: .saveMediaStickers) ?? d.saveMediaStickers
        self.attachmentsMaxSizeMb = try c.decodeIfPresent(Int.self, forKey: .attachmentsMaxSizeMb) ?? d.attachmentsMaxSizeMb
        self.keepOneViewMedia = try c.decodeIfPresent(Bool.self, forKey: .keepOneViewMedia) ?? d.keepOneViewMedia
        self.deletedMessagePrefix = try c.decodeIfPresent(String.self, forKey: .deletedMessagePrefix) ?? d.deletedMessagePrefix
        self.editedMessageLabel = try c.decodeIfPresent(String.self, forKey: .editedMessageLabel) ?? d.editedMessageLabel
        if self.editedMessageLabel == "ред." {
            // The default of 1.1. An empty label is Telegram's own one, in the interface language.
            self.editedMessageLabel = ""
        }
        self.semiTransparentDeleted = try c.decodeIfPresent(Bool.self, forKey: .semiTransparentDeleted) ?? d.semiTransparentDeleted
        self.antiRecallExcludedPeerIds = try c.decodeIfPresent([Int64].self, forKey: .antiRecallExcludedPeerIds) ?? d.antiRecallExcludedPeerIds
        self.readExclusionModes = try c.decodeIfPresent([Int64: Int].self, forKey: .readExclusionModes) ?? d.readExclusionModes
        self.typingExclusionModes = try c.decodeIfPresent([Int64: Int].self, forKey: .typingExclusionModes) ?? d.typingExclusionModes
        self.storyExclusionModes = try c.decodeIfPresent([Int64: Int].self, forKey: .storyExclusionModes) ?? d.storyExclusionModes
        self.stripTrackingOnSend = try c.decodeIfPresent(Bool.self, forKey: .stripTrackingOnSend) ?? d.stripTrackingOnSend
        self.antiCapsEnabled = try c.decodeIfPresent(Bool.self, forKey: .antiCapsEnabled) ?? d.antiCapsEnabled
        self.textReplacementsEnabled = try c.decodeIfPresent(Bool.self, forKey: .textReplacementsEnabled) ?? d.textReplacementsEnabled
        self.customTextReplacements = try c.decodeIfPresent([SolarTextReplacement].self, forKey: .customTextReplacements) ?? d.customTextReplacements
        self.panguSpacingEnabled = try c.decodeIfPresent(Bool.self, forKey: .panguSpacingEnabled) ?? d.panguSpacingEnabled
        self.stripForeignAgentDisclaimer = try c.decodeIfPresent(Bool.self, forKey: .stripForeignAgentDisclaimer) ?? d.stripForeignAgentDisclaimer
        self.loginCodeLeakGuard = try c.decodeIfPresent(Bool.self, forKey: .loginCodeLeakGuard) ?? d.loginCodeLeakGuard
        self.forwardWithoutAuthor = try c.decodeIfPresent(Bool.self, forKey: .forwardWithoutAuthor) ?? d.forwardWithoutAuthor
        self.deleteForAllByDefault = try c.decodeIfPresent(Bool.self, forKey: .deleteForAllByDefault) ?? d.deleteForAllByDefault
        self.chatStreaksEnabled = try c.decodeIfPresent(Bool.self, forKey: .chatStreaksEnabled) ?? d.chatStreaksEnabled
        self.streakMinDays = max(1, try c.decodeIfPresent(Int.self, forKey: .streakMinDays) ?? d.streakMinDays)
        self.streakOnlyPrivate = try c.decodeIfPresent(Bool.self, forKey: .streakOnlyPrivate) ?? d.streakOnlyPrivate
        self.streakPinnedPeerIds = try c.decodeIfPresent([Int64].self, forKey: .streakPinnedPeerIds) ?? d.streakPinnedPeerIds
        self.activityRadarEnabled = try c.decodeIfPresent(Bool.self, forKey: .activityRadarEnabled) ?? d.activityRadarEnabled
        self.presenceOnlineAlerts = try c.decodeIfPresent(Bool.self, forKey: .presenceOnlineAlerts) ?? d.presenceOnlineAlerts
        self.presenceWatchedPeerIds = try c.decodeIfPresent([Int64].self, forKey: .presenceWatchedPeerIds) ?? d.presenceWatchedPeerIds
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
        self.unreadChatsFirst = try c.decodeIfPresent(Bool.self, forKey: .unreadChatsFirst) ?? d.unreadChatsFirst
        self.hideBirthdays = try c.decodeIfPresent(Bool.self, forKey: .hideBirthdays) ?? d.hideBirthdays
        self.hideGiftsUi = try c.decodeIfPresent(Bool.self, forKey: .hideGiftsUi) ?? d.hideGiftsUi
        self.hideSimilarChannels = try c.decodeIfPresent(Bool.self, forKey: .hideSimilarChannels) ?? d.hideSimilarChannels
        self.disableGreetingSticker = try c.decodeIfPresent(Bool.self, forKey: .disableGreetingSticker) ?? d.disableGreetingSticker
        self.copyUsernameAsLink = try c.decodeIfPresent(Bool.self, forKey: .copyUsernameAsLink) ?? d.copyUsernameAsLink
        self.hidePremiumStatuses = try c.decodeIfPresent(Bool.self, forKey: .hidePremiumStatuses) ?? d.hidePremiumStatuses
        self.disableCustomBackgrounds = try c.decodeIfPresent(Bool.self, forKey: .disableCustomBackgrounds) ?? d.disableCustomBackgrounds
        self.hideShareButton = try c.decodeIfPresent(Bool.self, forKey: .hideShareButton) ?? d.hideShareButton
        self.phishingGuard = try c.decodeIfPresent(Bool.self, forKey: .phishingGuard) ?? d.phishingGuard
        self.hideReactionsInChannels = try c.decodeIfPresent(Bool.self, forKey: .hideReactionsInChannels) ?? d.hideReactionsInChannels
        self.hideReactionsInGroups = try c.decodeIfPresent(Bool.self, forKey: .hideReactionsInGroups) ?? d.hideReactionsInGroups
        self.hideReactionsInPrivateChats = try c.decodeIfPresent(Bool.self, forKey: .hideReactionsInPrivateChats) ?? d.hideReactionsInPrivateChats
        self.shadowBannedPeerIds = try c.decodeIfPresent([Int64].self, forKey: .shadowBannedPeerIds) ?? d.shadowBannedPeerIds
        self.hideAllChatsFolder = try c.decodeIfPresent(Bool.self, forKey: .hideAllChatsFolder) ?? d.hideAllChatsFolder
        self.rememberLastSeen = try c.decodeIfPresent(Bool.self, forKey: .rememberLastSeen) ?? d.rememberLastSeen
        self.unlimitedRecentStickers = try c.decodeIfPresent(Bool.self, forKey: .unlimitedRecentStickers) ?? d.unlimitedRecentStickers
        self.translationProvider = try c.decodeIfPresent(SolarTranslationProvider.self, forKey: .translationProvider) ?? d.translationProvider
        self.solarBrainEnabled = try c.decodeIfPresent(Bool.self, forKey: .solarBrainEnabled) ?? d.solarBrainEnabled
        self.solarBrainEndpoint = try c.decodeIfPresent(String.self, forKey: .solarBrainEndpoint) ?? d.solarBrainEndpoint
        self.solarBrainModel = try c.decodeIfPresent(String.self, forKey: .solarBrainModel) ?? d.solarBrainModel
        self.localFolders = try c.decodeIfPresent(Bool.self, forKey: .localFolders) ?? d.localFolders
        self.randomFileNames = try c.decodeIfPresent(Bool.self, forKey: .randomFileNames) ?? d.randomFileNames
        self.streamerMaskPrivacy = try c.decodeIfPresent(Bool.self, forKey: .streamerMaskPrivacy) ?? d.streamerMaskPrivacy
        self.streamerMaskNotifications = try c.decodeIfPresent(Bool.self, forKey: .streamerMaskNotifications) ?? d.streamerMaskNotifications
        self.streamerHideFromCapture = try c.decodeIfPresent(Bool.self, forKey: .streamerHideFromCapture) ?? d.streamerHideFromCapture
        self.simpleReplies = try c.decodeIfPresent(Bool.self, forKey: .simpleReplies) ?? d.simpleReplies
        self.hideChannelBottomButton = try c.decodeIfPresent(Bool.self, forKey: .hideChannelBottomButton) ?? d.hideChannelBottomButton
        self.showMessageDetailsInContextMenu = try c.decodeIfPresent(Bool.self, forKey: .showMessageDetailsInContextMenu) ?? d.showMessageDetailsInContextMenu
        self.showRepeatMessageInContextMenu = try c.decodeIfPresent(Bool.self, forKey: .showRepeatMessageInContextMenu) ?? d.showRepeatMessageInContextMenu
        self.showHideMessageInContextMenu = try c.decodeIfPresent(Bool.self, forKey: .showHideMessageInContextMenu) ?? d.showHideMessageInContextMenu
        self.showShareAsPictureInContextMenu = try c.decodeIfPresent(Bool.self, forKey: .showShareAsPictureInContextMenu) ?? d.showShareAsPictureInContextMenu
        self.showForwardWithoutAuthorInContextMenu = try c.decodeIfPresent(Bool.self, forKey: .showForwardWithoutAuthorInContextMenu) ?? d.showForwardWithoutAuthorInContextMenu
        self.showEditHistoryInContextMenu = try c.decodeIfPresent(Bool.self, forKey: .showEditHistoryInContextMenu) ?? d.showEditHistoryInContextMenu
        self.showAttachButtonInMessageField = try c.decodeIfPresent(Bool.self, forKey: .showAttachButtonInMessageField) ?? d.showAttachButtonInMessageField
        self.showCommandsButtonInMessageField = try c.decodeIfPresent(Bool.self, forKey: .showCommandsButtonInMessageField) ?? d.showCommandsButtonInMessageField
        self.showEmojiButtonInMessageField = try c.decodeIfPresent(Bool.self, forKey: .showEmojiButtonInMessageField) ?? d.showEmojiButtonInMessageField
        self.showMicrophoneButtonInMessageField = try c.decodeIfPresent(Bool.self, forKey: .showMicrophoneButtonInMessageField) ?? d.showMicrophoneButtonInMessageField
        self.showAutoDeleteButtonInMessageField = try c.decodeIfPresent(Bool.self, forKey: .showAutoDeleteButtonInMessageField) ?? d.showAutoDeleteButtonInMessageField
        self.showGiftButtonInMessageField = try c.decodeIfPresent(Bool.self, forKey: .showGiftButtonInMessageField) ?? d.showGiftButtonInMessageField
        self.showAiEditorButtonInMessageField = try c.decodeIfPresent(Bool.self, forKey: .showAiEditorButtonInMessageField) ?? d.showAiEditorButtonInMessageField
        self.appFont = try c.decodeIfPresent(SolarAppFont.self, forKey: .appFont) ?? d.appFont
        self.avatarCorners = try c.decodeIfPresent(Int.self, forKey: .avatarCorners) ?? d.avatarCorners
        self.singleCornerRadius = try c.decodeIfPresent(Bool.self, forKey: .singleCornerRadius) ?? d.singleCornerRadius
        self.rememberRecentChats = try c.decodeIfPresent(Bool.self, forKey: .rememberRecentChats) ?? d.rememberRecentChats
        self.useScheduledMessages = try c.decodeIfPresent(Bool.self, forKey: .useScheduledMessages) ?? d.useScheduledMessages
        self.onlineBlink = try c.decodeIfPresent(Bool.self, forKey: .onlineBlink) ?? d.onlineBlink
        // An unreadable value must never mean "erase".
        self.duressAction = (try? c.decodeIfPresent(SolarDuressAction.self, forKey: .duressAction)) ?? .decoy
        self.blockExternalLookups = try c.decodeIfPresent(Bool.self, forKey: .blockExternalLookups) ?? d.blockExternalLookups
        self.openSpoilers = try c.decodeIfPresent(Bool.self, forKey: .openSpoilers) ?? d.openSpoilers
        self.improveLinkPreviews = try c.decodeIfPresent(Bool.self, forKey: .improveLinkPreviews) ?? d.improveLinkPreviews
        self.removeMessageTail = try c.decodeIfPresent(Bool.self, forKey: .removeMessageTail) ?? d.removeMessageTail
        self.replaceBottomInfoWithIcons = try c.decodeIfPresent(Bool.self, forKey: .replaceBottomInfoWithIcons) ?? d.replaceBottomInfoWithIcons
        self.quickAdminShortcuts = try c.decodeIfPresent(Bool.self, forKey: .quickAdminShortcuts) ?? d.quickAdminShortcuts
        self.showOnlyAddedEmojisAndStickers = try c.decodeIfPresent(Bool.self, forKey: .showOnlyAddedEmojisAndStickers) ?? d.showOnlyAddedEmojisAndStickers
        self.uploadSpeedBoost = try c.decodeIfPresent(Bool.self, forKey: .uploadSpeedBoost) ?? d.uploadSpeedBoost
        self.downloadSpeedBoost = try c.decodeIfPresent(Bool.self, forKey: .downloadSpeedBoost) ?? d.downloadSpeedBoost
        self.disableOpenLinkWarning = try c.decodeIfPresent(Bool.self, forKey: .disableOpenLinkWarning) ?? d.disableOpenLinkWarning
        self.displayGhostStatus = try c.decodeIfPresent(Bool.self, forKey: .displayGhostStatus) ?? d.displayGhostStatus
        self.hideNotificationCounters = try c.decodeIfPresent(Bool.self, forKey: .hideNotificationCounters) ?? d.hideNotificationCounters
    }

    /// What streamer mode hides. Each part does something only while the mode itself is on.
    public var streamerHidesPersonalData: Bool {
        return self.streamerMode && self.streamerMaskPrivacy
    }

    public var streamerHidesNotificationText: Bool {
        return self.streamerMode && self.streamerMaskNotifications
    }

    public var streamerHidesFromCapture: Bool {
        return self.streamerMode && self.streamerHideFromCapture
    }

    public var isAnyGhostFlagEnabled: Bool {
        return self.ghostHideReadReceipts
            || self.ghostHideStoryViews
            || self.ghostHideOnline
            || self.ghostHideTyping
            || self.ghostHideUploadProgress
    }

    public var isFullGhostEnabled: Bool {
        return self.ghostHideReadReceipts
            && self.ghostHideStoryViews
            && self.ghostHideOnline
            && self.ghostHideTyping
            && self.ghostHideUploadProgress
    }

    public var activeAnonymousControlCount: Int {
        var count = 0
        if self.ghostHideReadReceipts { count += 1 }
        if self.ghostHideStoryViews { count += 1 }
        if self.ghostHideOnline { count += 1 }
        if self.ghostHideTyping { count += 1 }
        if self.ghostHideUploadProgress { count += 1 }
        if !self.markReadAfterSend { count += 1 }
        if self.forceRelayCalls { count += 1 }
        if self.stripImageExif { count += 1 }
        if self.disableLinkPreviews { count += 1 }
        if self.autoRejectSecretChats { count += 1 }
        if self.confirmExternalLinks { count += 1 }
        if self.outgoingNoForwards { count += 1 }
        return count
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
    private var localAccountPeerIds = Set<Int64>()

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

    var isZalgoFilterEnabled: Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.currentValue.filterZalgo
    }

    /// Read for every visible name, so it does not copy the whole settings value.
    public var hidesPremiumStatuses: Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.currentValue.hidePremiumStatuses
    }

    /// Read for every spoiler that is drawn.
    public var opensSpoilers: Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.currentValue.openSpoilers
    }

    public func registerLocalAccountPeerId(_ peerId: Int64) {
        self.lock.lock()
        self.localAccountPeerIds.insert(peerId)
        self.lock.unlock()
    }

    public func isLocalAccountPeerId(_ peerId: Int64) -> Bool {
        self.lock.lock()
        let result = self.localAccountPeerIds.contains(peerId)
        self.lock.unlock()
        return result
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

    public func isSavingExcluded(_ peerId: Int64) -> Bool {
        let s = self.snapshot
        let bare = peerId & 0xFFFFFFFF
        return s.antiRecallExcludedPeerIds.contains(peerId) || s.antiRecallExcludedPeerIds.contains(bare)
    }

    public func setSavingExcluded(_ peerId: Int64, excluded: Bool) {
        self.update { s in
            let bare = peerId & 0xFFFFFFFF
            s.antiRecallExcludedPeerIds.removeAll { $0 == peerId || $0 == bare }
            if excluded {
                s.antiRecallExcludedPeerIds.append(peerId)
            }
        }
    }

    public func readExclusion(for peerId: Int64) -> SolarChatExclusionMode {
        let s = self.snapshot
        let raw = s.readExclusionModes[peerId] ?? s.readExclusionModes[peerId & 0xFFFFFFFF] ?? 0
        return SolarChatExclusionMode(rawValue: raw) ?? .globalDefault
    }

    public func setReadExclusion(_ peerId: Int64, mode: SolarChatExclusionMode) {
        self.update { s in
            let bare = peerId & 0xFFFFFFFF
            s.readExclusionModes.removeValue(forKey: bare)
            if mode == .globalDefault {
                s.readExclusionModes.removeValue(forKey: peerId)
            } else {
                s.readExclusionModes[peerId] = mode.rawValue
            }
        }
    }

    public func typingExclusion(for peerId: Int64) -> SolarChatExclusionMode {
        let s = self.snapshot
        let raw = s.typingExclusionModes[peerId] ?? s.typingExclusionModes[peerId & 0xFFFFFFFF] ?? 0
        return SolarChatExclusionMode(rawValue: raw) ?? .globalDefault
    }

    public func setTypingExclusion(_ peerId: Int64, mode: SolarChatExclusionMode) {
        self.update { s in
            let bare = peerId & 0xFFFFFFFF
            s.typingExclusionModes.removeValue(forKey: bare)
            if mode == .globalDefault {
                s.typingExclusionModes.removeValue(forKey: peerId)
            } else {
                s.typingExclusionModes[peerId] = mode.rawValue
            }
        }
    }

    public func storyExclusion(for peerId: Int64) -> SolarChatExclusionMode {
        let s = self.snapshot
        let raw = s.storyExclusionModes[peerId] ?? s.storyExclusionModes[peerId & 0xFFFFFFFF] ?? 0
        return SolarChatExclusionMode(rawValue: raw) ?? .globalDefault
    }

    public func setStoryExclusion(_ peerId: Int64, mode: SolarChatExclusionMode) {
        self.update { s in
            let bare = peerId & 0xFFFFFFFF
            s.storyExclusionModes.removeValue(forKey: bare)
            if mode == .globalDefault {
                s.storyExclusionModes.removeValue(forKey: peerId)
            } else {
                s.storyExclusionModes[peerId] = mode.rawValue
            }
        }
    }

    public func shouldHideReadReceipts(peerId: Int64?) -> Bool {
        let s = self.snapshot
        if let peerId {
            switch self.readExclusion(for: peerId) {
            case .forceAllow: return false
            case .forceBlock: return true
            case .globalDefault: break
            }
        }
        return s.ghostHideReadReceipts
    }

    public func shouldHideTyping(peerId: Int64?) -> Bool {
        let s = self.snapshot
        if let peerId {
            switch self.typingExclusion(for: peerId) {
            case .forceAllow: return false
            case .forceBlock: return true
            case .globalDefault: break
            }
        }
        return s.ghostHideTyping
    }

    public func shouldHideStoryViews(peerId: Int64?) -> Bool {
        let s = self.snapshot
        if let peerId {
            switch self.storyExclusion(for: peerId) {
            case .forceAllow: return false
            case .forceBlock: return true
            case .globalDefault: break
            }
        }
        return s.ghostHideStoryViews
    }

    public func setAllGhostFlags(_ enabled: Bool) {
        self.update { s in
            s.ghostHideReadReceipts = enabled
            s.ghostHideStoryViews = enabled
            s.ghostHideOnline = enabled
            s.ghostHideTyping = enabled
            s.ghostHideUploadProgress = enabled
        }
    }

    public func exportBackupJsonString() -> String? {
        let s = self.snapshot
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(s) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    public func importBackupJsonString(_ json: String) -> Bool {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(SolarSettings.self, from: data) else {
            return false
        }
        self.update { current in
            let duressAction = current.duressAction
            current = decoded
            // Erasing is confirmed in the settings, so a backup cannot turn it on.
            if duressAction != .eraseData {
                current.duressAction = .decoy
            }
        }
        return true
    }
}
