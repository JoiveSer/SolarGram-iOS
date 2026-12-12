import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext
import UndoUI
import LocalAuth

// MARK: - Root Hub Controller

private final class SolarHubArguments {
    let openAnonymousControls: () -> Void
    let enableFullAnonymity: () -> Void
    let disableGhostFlags: () -> Void
    let openAntiRecall: () -> Void
    let openStreaksManager: () -> Void
    let openOutgoingGuard: () -> Void
    let openExclusives: () -> Void
    let openFilters: () -> Void
    let openAppearance: () -> Void
    let openSolarBrain: () -> Void
    let openRecentChats: () -> Void
    let openArchive: () -> Void
    let openRadar: () -> Void
    let exportBackup: () -> Void
    let importBackup: () -> Void
    let openCredits: () -> Void

    init(
        openAnonymousControls: @escaping () -> Void,
        enableFullAnonymity: @escaping () -> Void,
        disableGhostFlags: @escaping () -> Void,
        openAntiRecall: @escaping () -> Void,
        openStreaksManager: @escaping () -> Void,
        openOutgoingGuard: @escaping () -> Void,
        openExclusives: @escaping () -> Void,
        openFilters: @escaping () -> Void,
        openAppearance: @escaping () -> Void,
        openSolarBrain: @escaping () -> Void,
        openRecentChats: @escaping () -> Void,
        openArchive: @escaping () -> Void,
        openRadar: @escaping () -> Void,
        exportBackup: @escaping () -> Void,
        importBackup: @escaping () -> Void,
        openCredits: @escaping () -> Void
    ) {
        self.openAnonymousControls = openAnonymousControls
        self.enableFullAnonymity = enableFullAnonymity
        self.disableGhostFlags = disableGhostFlags
        self.openAntiRecall = openAntiRecall
        self.openStreaksManager = openStreaksManager
        self.openOutgoingGuard = openOutgoingGuard
        self.openExclusives = openExclusives
        self.openFilters = openFilters
        self.openAppearance = openAppearance
        self.openSolarBrain = openSolarBrain
        self.openRecentChats = openRecentChats
        self.openArchive = openArchive
        self.openRadar = openRadar
        self.exportBackup = exportBackup
        self.importBackup = importBackup
        self.openCredits = openCredits
    }
}

private enum SolarHubSection: Int32 {
    case quickShield
    case categories
    case quickVault
    case about
}

private enum SolarHubEntry: ItemListNodeEntry {
    case shieldHeader
    case shieldEnableAll
    case shieldDisableGhost(Bool)
    case shieldFooter(Int, Bool, Int)

    case categoriesHeader
    case anonymousControls(String, String?)
    case antiRecall(String)
    case streaksManager(String)
    case exclusives(String)
    case outgoingGuard(String)
    case filters(String, String?)
    case appearance(String)
    case solarBrain(String)
    case recentChats
    case categoriesFooter

    case vaultHeader
    case archive(String)
    case radar(String)
    case exportBackup
    case importBackup
    case credits
    case aboutText

    var section: ItemListSectionId {
        switch self {
        case .shieldHeader, .shieldEnableAll, .shieldDisableGhost, .shieldFooter:
            return SolarHubSection.quickShield.rawValue
        case .categoriesHeader, .anonymousControls, .antiRecall, .streaksManager, .exclusives, .outgoingGuard, .filters, .appearance, .solarBrain, .recentChats, .categoriesFooter:
            return SolarHubSection.categories.rawValue
        case .vaultHeader, .archive, .radar, .exportBackup, .importBackup:
            return SolarHubSection.quickVault.rawValue
        case .credits, .aboutText:
            return SolarHubSection.about.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .shieldHeader: return 0
        case .shieldEnableAll: return 1
        case .shieldDisableGhost: return 2
        case .shieldFooter: return 3
        case .categoriesHeader: return 10
        case .anonymousControls: return 11
        case .antiRecall: return 12
        case .streaksManager: return 13
        case .exclusives: return 14
        case .outgoingGuard: return 15
        case .filters: return 16
        case .appearance: return 17
        case .solarBrain: return 18
        case .recentChats: return 19
        case .categoriesFooter: return 20
        case .vaultHeader: return 30
        case .archive: return 31
        case .radar: return 32
        case .exportBackup: return 33
        case .importBackup: return 34
        case .credits: return 49
        case .aboutText: return 50
        }
    }

    static func < (lhs: SolarHubEntry, rhs: SolarHubEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarHubArguments
        switch self {
        case .shieldHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ЩИТ ПРИВАТНОСТИ"), sectionId: self.section)
        case .shieldEnableAll:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("🛡 Включить максимальную анонимность"), kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.enableFullAnonymity() })
        case let .shieldDisableGhost(anyGhost):
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Выключить режим призрака"), kind: anyGhost ? .destructive : .disabled, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                if anyGhost {
                    arguments.disableGhostFlags()
                }
            })
        case let .shieldFooter(activeCount, localPrem, vaultCount):
            let premState = localPrem ? "ON" : "OFF"
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Включено защит: %@ из 12 • Локальный Premium: %@ • В архиве: %@", "\(activeCount)", "\(premState)", "\(vaultCount)")), sectionId: self.section)

        case .categoriesHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("РАЗДЕЛЫ SOLARGRAM"), sectionId: self.section)
        case let .anonymousControls(status, badge):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.security, title: "Anonymous Controls", titleBadge: badge, label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openAnonymousControls() })
        case let .antiRecall(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.deleteChats, title: solarText("Удалённые сообщения и медиа"), label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openAntiRecall() })
        case let .streaksManager(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.stories, title: solarText("Огоньки 🔥"), titleBadge: "ADMIN", label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openStreaksManager() })
        case let .exclusives(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.notifications, title: solarText("Радар, истории, баны и PIN-код"), label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openExclusives() })
        case let .outgoingGuard(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.privateChats, title: solarText("Исходящие сообщения"), label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openOutgoingGuard() })
        case let .filters(status, badge):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.premium, title: solarText("Фильтры и локальный Premium"), titleBadge: badge, label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openFilters() })
        case let .appearance(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.appearance, title: solarText("Интерфейс и подтверждения"), label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openAppearance() })
        case let .solarBrain(status):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.aiTools, title: "SolarBrain", label: status, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openSolarBrain() })
        case .recentChats:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.clock, title: solarText("Недавние чаты"), label: "", sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openRecentChats() })
        case .categoriesFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Неофициальный клиент Telegram с открытым исходным кодом.")), sectionId: self.section)

        case .vaultHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("АРХИВ И РЕЗЕРВНАЯ КОПИЯ"), sectionId: self.section)
        case let .archive(summary):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.savedMessages, title: solarText("Архив сообщений (удалённые / правки)"), label: summary, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openArchive() })
        case let .radar(summary):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.clock, title: solarText("Журнал Радара активности"), label: summary, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openRadar() })
        case .exportBackup:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.dataAndStorage, title: solarText("Экспорт настроек SolarGram (JSON)"), label: solarText("Поделиться"), labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.exportBackup() })
        case .importBackup:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.devices, title: solarText("Импорт настроек SolarGram (JSON)"), label: solarText("Вставить"), labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.importBackup() })

        case .credits:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.support, title: solarText("Благодарности и открытый код"), label: "", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openCredits() })
        case .aboutText:
            return ItemListTextItem(presentationData: presentationData, text: .plain("SolarGram \(solarGramVersion) • iOS"), sectionId: self.section)
        }
    }
}

private func solarHubEntries(settings: SolarSettings) -> [SolarHubEntry] {
    let activeAnon = settings.activeAnonymousControlCount
    let anonStatus = settings.anonymousSectionPasscodeEnabled ? solarText("🔒 вкл.: %@", "\(activeAnon)") : solarText("вкл.: %@", "\(activeAnon)")
    let anonBadge: String? = settings.anonymousSectionPasscodeEnabled ? "PIN" : (settings.isFullGhostEnabled ? "FULL" : nil)

    let outgoingCount = [
        settings.stripTrackingOnSend,
        settings.antiCapsEnabled,
        settings.textReplacementsEnabled,
        settings.panguSpacingEnabled,
        settings.loginCodeLeakGuard,
        settings.forwardWithoutAuthor,
        settings.deleteForAllByDefault
    ].filter { $0 }.count

    let exclusiveCount = [
        settings.chatStreaksEnabled,
        settings.activityRadarEnabled,
        settings.presenceOnlineAlerts,
        settings.storyAutoHideEnabled,
        settings.channelAutoBanEnabled,
        settings.duressPasscodeEnabled
    ].filter { $0 }.count

    let filterCount = [
        settings.regexFiltersEnabled,
        settings.filterZalgo,
        settings.stripForeignAgentDisclaimer,
        settings.disableAds,
        settings.disableStories,
        settings.forcedCopy,
        settings.localPremium,
        settings.streamerMode
    ].filter { $0 }.count

    let stats = SolarMessageVault.shared.statsSummary()
    let vaultCount = stats.deletedCount + stats.editedCount
    let radarCount = SolarActivityRadarStore.shared.events().count
    let streakCount = SolarStreakStore.shared.allStreaks().count

    return [
        .shieldHeader,
        .shieldEnableAll,
        .shieldDisableGhost(settings.isAnyGhostFlagEnabled),
        .shieldFooter(activeAnon, settings.localPremium, vaultCount),
        .categoriesHeader,
        .anonymousControls(anonStatus, anonBadge),
        .antiRecall(solarText("%@ • %@ МБ", "\(settings.deletedSaveMode.title)", "\(settings.attachmentsMaxSizeMb)")),
        .streaksManager(settings.chatStreaksEnabled ? solarText("вкл.: %@", "\(streakCount)") : solarText("Выкл")),
        .exclusives(solarText("вкл.: %@", "\(exclusiveCount)")),
        .outgoingGuard(solarText("вкл.: %@", "\(outgoingCount)")),
        .filters(solarText("вкл.: %@", "\(filterCount)"), settings.localPremium ? "PREM" : nil),
        .appearance(settings.peerIdDisplayMode.title),
        .solarBrain(settings.solarBrainEnabled ? settings.solarBrainModel : solarText("Выкл")),
        .recentChats,
        .categoriesFooter,
        .vaultHeader,
        .archive("\(vaultCount)"),
        .radar("\(radarCount)"),
        .exportBackup,
        .importBackup,
        .credits,
        .aboutText
    ]
}

public func solarGramSettingsController(context: AccountContext) -> ViewController {
    let controllerBox = SolarControllerBox()
    let unlockedAnonAtomic = Atomic<Bool>(value: false)

    let presentUndo: (UndoOverlayContent) -> Void = { content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controllerBox.controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }

    let promptAnonPasscodeAndOpen: () -> Void = {
        let settings = SolarSettingsStore.shared.snapshot
        if !settings.anonymousSectionPasscodeEnabled || unlockedAnonAtomic.with({ $0 }) {
            controllerBox.controller?.push(solarAnonymousControlsController(context: context))
            return
        }
        if !settings.anonymousPasscodeHash.isEmpty {
            guard let host = solarTopMostHost(from: controllerBox.controller) else { return }
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let alert = UIAlertController(
                title: "Anonymous Controls 🔒",
                message: solarText("Введите PIN-код, чтобы открыть настройки анонимности."),
                preferredStyle: .alert
            )
            alert.addTextField { tf in
                tf.placeholder = solarText("PIN-код")
                tf.isSecureTextEntry = true
                tf.keyboardType = .numberPad
            }
            alert.addAction(UIAlertAction(title: solarText("Открыть"), style: .default) { [weak alert] _ in
                let entered = (alert?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if SolarDuressSecurity.checkAnonymousPin(entered) {
                    _ = unlockedAnonAtomic.swap(true)
                    controllerBox.controller?.push(solarAnonymousControlsController(context: context))
                } else {
                    presentUndo(.info(title: nil, text: solarText("Неверный PIN-код"), timeout: nil, customUndoText: nil))
                }
            })
            if LocalAuth.biometricAuthentication != nil {
                alert.addAction(UIAlertAction(title: "Face ID / Touch ID", style: .default) { _ in
                    let _ = (LocalAuth.auth(reason: solarText("Доступ к настройкам анонимности SolarGram"))
                    |> deliverOnMainQueue).startStandalone(next: { ok, _ in
                        if ok {
                            _ = unlockedAnonAtomic.swap(true)
                            controllerBox.controller?.push(solarAnonymousControlsController(context: context))
                        }
                    })
                })
            }
            alert.addAction(UIAlertAction(title: presentationData.strings.Common_Cancel, style: .cancel, handler: nil))
            host.present(alert, animated: true)
            return
        }
        if LocalAuth.biometricAuthentication != nil {
            let _ = (LocalAuth.auth(reason: solarText("Доступ к настройкам анонимности SolarGram"))
            |> deliverOnMainQueue).startStandalone(next: { ok, _ in
                if ok {
                    _ = unlockedAnonAtomic.swap(true)
                    controllerBox.controller?.push(solarAnonymousControlsController(context: context))
                }
            })
        } else {
            controllerBox.controller?.push(solarAnonymousControlsController(context: context))
        }
    }

    let arguments = SolarHubArguments(
        openAnonymousControls: promptAnonPasscodeAndOpen,
        enableFullAnonymity: {
            SolarSettingsStore.shared.update { s in
                s.ghostHideReadReceipts = true
                s.ghostHideStoryViews = true
                s.ghostHideOnline = true
                s.ghostHideTyping = true
                s.ghostHideUploadProgress = true
                s.eternalOnline = false
                s.sendOfflinePacketAfterOnline = false
                s.forceRelayCalls = true
                s.stripImageExif = true
                s.disableLinkPreviews = true
                s.confirmExternalLinks = true
                s.outgoingNoForwards = true
            }
            presentUndo(.succeed(text: solarText("Максимальная анонимность включена"), timeout: nil, customUndoText: nil))
        },
        disableGhostFlags: {
            SolarSettingsStore.shared.setAllGhostFlags(false)
            presentUndo(.info(title: nil, text: solarText("Режим призрака выключен"), timeout: nil, customUndoText: nil))
        },
        openAntiRecall: { controllerBox.controller?.push(solarAntiRecallController(context: context)) },
        openStreaksManager: { controllerBox.controller?.push(solarStreaksManagerController(context: context)) },
        openOutgoingGuard: { controllerBox.controller?.push(solarOutgoingGuardController(context: context)) },
        openExclusives: { controllerBox.controller?.push(solarExclusivesController(context: context)) },
        openFilters: { controllerBox.controller?.push(solarFiltersController(context: context)) },
        openAppearance: { controllerBox.controller?.push(solarAppearanceController(context: context)) },
        openSolarBrain: { controllerBox.controller?.push(solarBrainController(context: context)) },
        openRecentChats: { controllerBox.controller?.push(solarRecentChatsController(context: context)) },
        openArchive: { controllerBox.controller?.push(solarMessageArchiveController(context: context)) },
        openRadar: { controllerBox.controller?.push(solarActivityRadarController(context: context)) },
        exportBackup: {
            guard let json = SolarSettingsStore.shared.exportBackupJsonString() else {
                presentUndo(.info(title: nil, text: solarText("Не удалось подготовить файл настроек"), timeout: nil, customUndoText: nil))
                return
            }
            UIPasteboard.general.string = json
            let tempUrl = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("solargram_settings_v\(solarGramVersion).json")
            try? json.data(using: .utf8)?.write(to: tempUrl, options: [.atomic])
            if let host = solarTopMostHost(from: controllerBox.controller) {
                let activity = UIActivityViewController(activityItems: [tempUrl], applicationActivities: nil)
                if let popover = activity.popoverPresentationController {
                    popover.sourceView = host.view
                    popover.sourceRect = CGRect(x: host.view.bounds.midX, y: host.view.bounds.midY, width: 1, height: 1)
                }
                host.present(activity, animated: true)
            }
            presentUndo(.copy(text: solarText("Настройки скопированы в буфер обмена")))
        },
        importBackup: {
            guard let host = solarTopMostHost(from: controllerBox.controller) else { return }
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let alert = UIAlertController(
                title: solarText("Импорт настроек SolarGram"),
                message: solarText("Вставьте содержимое резервной копии или нажмите «Из буфера обмена»."),
                preferredStyle: .alert
            )
            alert.addTextField { tf in
                tf.placeholder = "{ \"ghostHideOnline\": true, ... }"
            }
            alert.addAction(UIAlertAction(title: solarText("Импортировать"), style: .default) { [weak alert] _ in
                let text = alert?.textFields?.first?.text ?? ""
                if SolarSettingsStore.shared.importBackupJsonString(text) {
                    presentUndo(.succeed(text: solarText("Настройки SolarGram импортированы"), timeout: nil, customUndoText: nil))
                } else {
                    presentUndo(.info(title: nil, text: solarText("Это не резервная копия SolarGram"), timeout: nil, customUndoText: nil))
                }
            })
            alert.addAction(UIAlertAction(title: solarText("Из буфера обмена"), style: .default) { _ in
                let clip = UIPasteboard.general.string ?? ""
                if SolarSettingsStore.shared.importBackupJsonString(clip) {
                    presentUndo(.succeed(text: solarText("Настройки импортированы"), timeout: nil, customUndoText: nil))
                } else {
                    presentUndo(.info(title: nil, text: solarText("В буфере обмена нет резервной копии SolarGram"), timeout: nil, customUndoText: nil))
                }
            })
            alert.addAction(UIAlertAction(title: presentationData.strings.Common_Cancel, style: .cancel, handler: nil))
            host.present(alert, animated: true)
        },
        openCredits: { controllerBox.controller?.push(solarCreditsController(context: context)) }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        SolarStreakStore.shared.updatedSignal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, _ -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let controllerState = ItemListControllerState(
            presentationData: itemListPresentationData,
            title: .text("SolarGram \(solarGramVersion)"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: itemListPresentationData,
            entries: solarHubEntries(settings: settings),
            style: .blocks,
            animateChanges: true
        )
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(context: context, state: signal)
    controllerBox.controller = controller
    return controller
}

// MARK: - 1. Anonymous Controls Controller (Ghost Mode + Privacy Hardening)

private final class SolarBoolArguments {
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let customAction: ((Int) -> Void)?

    init(toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void, customAction: ((Int) -> Void)? = nil) {
        self.toggle = toggle
        self.customAction = customAction
    }
}

private final class SolarAnonArguments {
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let updatePinDraft: (String) -> Void
    let savePin: () -> Void
    let clearPin: () -> Void
    let openPerChatExclusions: (SolarPerChatPrivacyKind) -> Void
    let applyPreset: (Bool) -> Void

    init(
        toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void,
        updatePinDraft: @escaping (String) -> Void,
        savePin: @escaping () -> Void,
        clearPin: @escaping () -> Void,
        openPerChatExclusions: @escaping (SolarPerChatPrivacyKind) -> Void,
        applyPreset: @escaping (Bool) -> Void
    ) {
        self.toggle = toggle
        self.updatePinDraft = updatePinDraft
        self.savePin = savePin
        self.clearPin = clearPin
        self.openPerChatExclusions = openPerChatExclusions
        self.applyPreset = applyPreset
    }
}

private enum SolarGhostSection: Int32 {
    case stealth
    case hardening
    case perChat
    case passcode
    case presets
    case delivery
    case onlineBlink
    case externalLookups
    case openLinks
    case ghostStatus
}

private enum SolarGhostEntry: ItemListNodeEntry {
    case stealthHeader
    case hideRead(Bool)
    case hideStories(Bool)
    case hideOnline(Bool)
    case sendOfflineAfterOnline(Bool)
    case hideTyping(Bool)
    case hideUpload(Bool)
    case eternalOnline(Bool)
    case markReadAfterSend(Bool)
    case silentSend(Bool)
    case spySaveReadMarks(Bool)
    case stealthFooter

    case useScheduledMessages(Bool)
    case useScheduledMessagesFooter
    case onlineBlink(Bool)
    case onlineBlinkFooter
    case displayGhostStatus(Bool)
    case displayGhostStatusFooter

    case hardeningHeader
    case forceRelayCalls(Bool)
    case callConfirmation(Bool)
    case stripImageExif(Bool)
    case randomFileNames(Bool)
    case disableLinkPreviews(Bool)
    case autoRejectSecretChats(Bool)
    case confirmExternalLinks(Bool)
    case hideFromBlocked(Bool)
    case outgoingNoForwards(Bool)
    case suggestGhostBeforeStory(Bool)
    case hardeningFooter

    case blockExternalLookups(Bool)
    case blockExternalLookupsFooter

    case disableOpenLinkWarning(Bool)
    case disableOpenLinkWarningFooter

    case perChatHeader
    case readExclusions(Int)
    case typingExclusions(Int)
    case storyExclusions(Int)
    case perChatFooter

    case passcodeHeader
    case passcodeEnabled(Bool)
    case passcodeInput(String, Bool)
    case savePasscode
    case clearPasscode(Bool)
    case passcodeFooter

    case enableAll
    case disableAll

    var section: ItemListSectionId {
        switch self {
        case .stealthHeader, .hideRead, .hideStories, .hideOnline, .sendOfflineAfterOnline, .hideTyping, .hideUpload, .eternalOnline, .markReadAfterSend, .silentSend, .spySaveReadMarks, .stealthFooter:
            return SolarGhostSection.stealth.rawValue
        case .useScheduledMessages, .useScheduledMessagesFooter:
            return SolarGhostSection.delivery.rawValue
        case .onlineBlink, .onlineBlinkFooter:
            return SolarGhostSection.onlineBlink.rawValue
        case .hardeningHeader, .forceRelayCalls, .callConfirmation, .stripImageExif, .randomFileNames, .disableLinkPreviews, .autoRejectSecretChats, .confirmExternalLinks, .hideFromBlocked, .outgoingNoForwards, .suggestGhostBeforeStory, .hardeningFooter:
            return SolarGhostSection.hardening.rawValue
        case .blockExternalLookups, .blockExternalLookupsFooter:
            return SolarGhostSection.externalLookups.rawValue
        case .disableOpenLinkWarning, .disableOpenLinkWarningFooter:
            return SolarGhostSection.openLinks.rawValue
        case .displayGhostStatus, .displayGhostStatusFooter:
            return SolarGhostSection.ghostStatus.rawValue
        case .perChatHeader, .readExclusions, .typingExclusions, .storyExclusions, .perChatFooter:
            return SolarGhostSection.perChat.rawValue
        case .passcodeHeader, .passcodeEnabled, .passcodeInput, .savePasscode, .clearPasscode, .passcodeFooter:
            return SolarGhostSection.passcode.rawValue
        case .enableAll, .disableAll:
            return SolarGhostSection.presets.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .stealthHeader: return 0
        case .hideRead: return 1
        case .hideStories: return 2
        case .hideOnline: return 3
        case .sendOfflineAfterOnline: return 4
        case .hideTyping: return 5
        case .hideUpload: return 6
        case .eternalOnline: return 7
        case .markReadAfterSend: return 8
        case .silentSend: return 9
        case .spySaveReadMarks: return 10
        case .stealthFooter: return 11
        case .useScheduledMessages: return 12
        case .useScheduledMessagesFooter: return 14
        case .onlineBlink: return 15
        case .onlineBlinkFooter: return 16
        case .displayGhostStatus: return 17
        case .displayGhostStatusFooter: return 18

        case .hardeningHeader: return 20
        case .forceRelayCalls: return 21
        case .callConfirmation: return 22
        case .stripImageExif: return 23
        case .randomFileNames: return 24
        case .disableLinkPreviews: return 25
        case .autoRejectSecretChats: return 26
        case .confirmExternalLinks: return 27
        case .hideFromBlocked: return 28
        case .outgoingNoForwards: return 29
        case .suggestGhostBeforeStory: return 30
        case .hardeningFooter: return 31
        case .blockExternalLookups: return 32
        case .blockExternalLookupsFooter: return 33
        case .disableOpenLinkWarning: return 34
        case .disableOpenLinkWarningFooter: return 35

        case .perChatHeader: return 40
        case .readExclusions: return 41
        case .typingExclusions: return 42
        case .storyExclusions: return 43
        case .perChatFooter: return 44

        case .passcodeHeader: return 60
        case .passcodeEnabled: return 61
        case .passcodeInput: return 62
        case .savePasscode: return 63
        case .clearPasscode: return 64
        case .passcodeFooter: return 65

        case .enableAll: return 80
        case .disableAll: return 81
        }
    }

    static func < (lhs: SolarGhostEntry, rhs: SolarGhostEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarAnonArguments
        switch self {
        case .stealthHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("РЕЖИМ ПРИЗРАКА"), sectionId: self.section)
        case let .hideRead(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Не отправлять отметки о прочтении"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideReadReceipts, $0) })
        case let .hideStories(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Не отправлять просмотры историй"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideStoryViews, $0) })
        case let .hideOnline(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать, что я в сети"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideOnline, $0) })
        case let .sendOfflineAfterOnline(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Уходить из сети сразу после входа (~1,5 с)"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.sendOfflinePacketAfterOnline, $0) })
        case let .hideTyping(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать «печатает...»"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideTyping, $0) })
        case let .hideUpload(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать отправку фото, видео и голосовых"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.ghostHideUploadProgress, $0) })
        case let .eternalOnline(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Всегда в сети"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.eternalOnline, $0) })
        case let .markReadAfterSend(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Читать чат, когда я отвечаю"), value: v, sectionId: self.section, style: .blocks, updated: { value in
                arguments.toggle(\.markReadAfterSend, value)
                if value {
                    arguments.toggle(\.useScheduledMessages, false)
                }
            })
        case let .silentSend(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Отправлять без звука в режиме призрака"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.silentSendInGhostMode, $0) })
        case let .spySaveReadMarks(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Запоминать, когда прочитали мои сообщения"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.spySaveReadMarks, $0) })
        case .stealthFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Если «Читать чат, когда я отвечаю» выключено, собеседник получит ответ, но его сообщения останутся непрочитанными. «Всегда в сети» не работает вместе со «Скрывать, что я в сети».")), sectionId: self.section)

        case let .useScheduledMessages(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Отправлять через отложенные"), value: v, sectionId: self.section, style: .blocks, updated: { value in
                arguments.toggle(\.useScheduledMessages, value)
                if value {
                    arguments.toggle(\.markReadAfterSend, false)
                }
            })
        case .useScheduledMessagesFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("В режиме призрака сообщения отправляются как отложенные примерно через 12 секунд, с медиа дольше. Так вы не появляетесь в сети. Не используйте при плохой связи.")), sectionId: self.section)
        case let .onlineBlink(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Появляться в сети на ~1,5 с"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.onlineBlink, $0) })
        case .onlineBlinkFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Когда вы отправляете сообщение в режиме призрака, вы ненадолго появляетесь в сети и сразу уходите. Работает, если скрыто, что вы в сети, или включён уход из сети сразу после входа.")), sectionId: self.section)
        case let .displayGhostStatus(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Показывать состояние режима призрака"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.displayGhostStatus, $0) })
        case .displayGhostStatusFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Пока включена хотя бы одна настройка режима призрака, рядом с заголовком списка чатов стоит 👻. Это видите только вы.")), sectionId: self.section)

        case .hardeningHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ПРИВАТНОСТЬ"), sectionId: self.section)
        case let .forceRelayCalls(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Звонки только через серверы Telegram (скрыть IP)"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.forceRelayCalls, $0) })
        case let .callConfirmation(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Подтверждать исходящие звонки"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.callConfirmation, $0) })
        case let .stripImageExif(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Удалять метаданные (EXIF, GPS) из фото"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.stripImageExif, $0) })
        case let .randomFileNames(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Случайные имена отправляемых файлов"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.randomFileNames, $0) })
        case let .disableLinkPreviews(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Не запрашивать предпросмотр ссылок"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableLinkPreviews, $0) })
        case let .autoRejectSecretChats(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Отклонять секретные чаты"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.autoRejectSecretChats, $0) })
        case let .confirmExternalLinks(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Спрашивать перед открытием ссылок"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.confirmExternalLinks, $0) })
        case let .hideFromBlocked(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать сообщения от заблокированных"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideFromBlocked, $0) })
        case let .outgoingNoForwards(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Запрещать пересылку моих сообщений"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.outgoingNoForwards, $0) })
        case let .suggestGhostBeforeStory(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Предупреждать, что просмотр истории будет виден"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.suggestGhostModeBeforeViewingStory, $0) })
        case .hardeningFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("«Запрещать пересылку моих сообщений» работает в чатах, где Telegram это поддерживает: сообщение нельзя переслать и сохранить.")), sectionId: self.section)

        case let .blockExternalLookups(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Не обращаться к сторонним сервисам"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.blockExternalLookups, $0) })
        case .blockExternalLookupsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Приложение не будет само загружать значки мест с Foursquare, значки программ из App Store и предпросмотр ссылок на X, Instagram и TikTok в секретных чатах: его загрузят серверы Telegram.")), sectionId: self.section)

        case let .disableOpenLinkWarning(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Не спрашивать перед открытием ссылок"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableOpenLinkWarning, $0) })
        case .disableOpenLinkWarningFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Веб-ссылки открываются сразу, даже если текст ссылки отличается от адреса. Работает, когда выключено «Спрашивать перед открытием ссылок». Если включена защита от мошенников, вопрос остаётся для кнопок, подозрительных адресов и ссылок, в тексте которых указан другой сайт.")), sectionId: self.section)

        case .perChatHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ПРАВИЛА ДЛЯ ОТДЕЛЬНЫХ ЧАТОВ"), sectionId: self.section)
        case let .readExclusions(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Отметки о прочтении"), label: solarText("чатов: %@", "\(count)"), labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openPerChatExclusions(.readReceipts) })
        case let .typingExclusions(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Статус «печатает...»"), label: solarText("чатов: %@", "\(count)"), labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openPerChatExclusions(.typingIndicator) })
        case let .storyExclusions(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Просмотр историй"), label: solarText("чатов: %@", "\(count)"), labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openPerChatExclusions(.storyViews) })
        case .perChatFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Правила можно менять и в профиле контакта или группы.")), sectionId: self.section)

        case .passcodeHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("БЛОКИРОВКА РАЗДЕЛА"), sectionId: self.section)
        case let .passcodeEnabled(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Спрашивать PIN-код или Face ID"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.anonymousSectionPasscodeEnabled, $0) })
        case let .passcodeInput(draft, hasSaved):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "PIN", font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: draft,
                placeholder: hasSaved ? solarText("Задан (введите новый для смены)") : solarText("От 4 до 12 цифр"),
                type: .password,
                returnKeyType: .done,
                clearType: .always,
                maxLength: 16,
                sectionId: self.section,
                textUpdated: { arguments.updatePinDraft($0) },
                action: { arguments.savePin() }
            )
        case .savePasscode:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Сохранить PIN-код"), kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.savePin() })
        case let .clearPasscode(hasSaved):
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: hasSaved ? solarText("Удалить PIN-код") : solarText("PIN-код не задан"), kind: hasSaved ? .destructive : .disabled, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                if hasSaved {
                    arguments.clearPin()
                }
            })
        case .passcodeFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("PIN-код хранится только на этом устройстве в виде хеша. Если включён Face ID или Touch ID, раздел можно открыть и так.")), sectionId: self.section)

        case .enableAll:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Включить все функции призрака"), kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.applyPreset(true) })
        case .disableAll:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Выключить все функции призрака"), kind: .destructive, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.applyPreset(false) })
        }
    }
}

public func solarAnonymousControlsController(context: AccountContext) -> ViewController {
    let controllerBox = SolarControllerBox()
    let pinAtomic = Atomic<String>(value: "")
    let pinPromise = ValuePromise<String>("", ignoreRepeated: true)

    let presentUndo: (UndoOverlayContent) -> Void = { content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controllerBox.controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }

    let arguments = SolarAnonArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        updatePinDraft: { next in
            _ = pinAtomic.swap(next)
            pinPromise.set(next)
        },
        savePin: {
            let code = pinAtomic.with { $0 }.trimmingCharacters(in: .whitespacesAndNewlines)
            guard code.count >= 4 else {
                presentUndo(.info(title: nil, text: solarText("Минимум 4 символа"), timeout: nil, customUndoText: nil))
                return
            }
            let hash = SolarDuressSecurity.hashPin(code)
            SolarSettingsStore.shared.update { s in
                s.anonymousPasscodeHash = hash
                s.anonymousSectionPasscodeEnabled = true
            }
            _ = pinAtomic.swap("")
            pinPromise.set("")
            presentUndo(.succeed(text: solarText("PIN-код сохранён"), timeout: nil, customUndoText: nil))
        },
        clearPin: {
            SolarSettingsStore.shared.update { s in
                s.anonymousPasscodeHash = ""
                s.anonymousSectionPasscodeEnabled = false
            }
            presentUndo(.info(title: nil, text: solarText("PIN-код удалён"), timeout: nil, customUndoText: nil))
        },
        openPerChatExclusions: { kind in
            controllerBox.controller?.push(solarPerChatPrivacyController(context: context, kind: kind))
        },
        applyPreset: { enable in
            if enable {
                SolarSettingsStore.shared.update { s in
                    s.ghostHideReadReceipts = true
                    s.ghostHideStoryViews = true
                    s.ghostHideOnline = true
                    s.ghostHideTyping = true
                    s.ghostHideUploadProgress = true
                    s.eternalOnline = false
                    s.sendOfflinePacketAfterOnline = false
                    s.forceRelayCalls = true
                    s.stripImageExif = true
                    s.disableLinkPreviews = true
                    s.confirmExternalLinks = true
                    s.outgoingNoForwards = true
                }
                presentUndo(.succeed(text: solarText("Максимальная анонимность включена"), timeout: nil, customUndoText: nil))
            } else {
                SolarSettingsStore.shared.setAllGhostFlags(false)
                presentUndo(.info(title: nil, text: solarText("Режим призрака выключен"), timeout: nil, customUndoText: nil))
            }
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        pinPromise.get()
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, pinDraft -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let entries: [SolarGhostEntry] = [
            .stealthHeader,
            .hideRead(settings.ghostHideReadReceipts),
            .hideStories(settings.ghostHideStoryViews),
            .hideOnline(settings.ghostHideOnline),
            .sendOfflineAfterOnline(settings.sendOfflinePacketAfterOnline),
            .hideTyping(settings.ghostHideTyping),
            .hideUpload(settings.ghostHideUploadProgress),
            .eternalOnline(settings.eternalOnline),
            .markReadAfterSend(settings.markReadAfterSend),
            .silentSend(settings.silentSendInGhostMode),
            .spySaveReadMarks(settings.spySaveReadMarks),
            .stealthFooter,
            .useScheduledMessages(settings.useScheduledMessages),
            .useScheduledMessagesFooter,
            .onlineBlink(settings.onlineBlink),
            .onlineBlinkFooter,
            .displayGhostStatus(settings.displayGhostStatus),
            .displayGhostStatusFooter,
            .hardeningHeader,
            .forceRelayCalls(settings.forceRelayCalls),
            .callConfirmation(settings.callConfirmation),
            .stripImageExif(settings.stripImageExif),
            .randomFileNames(settings.randomFileNames),
            .disableLinkPreviews(settings.disableLinkPreviews),
            .autoRejectSecretChats(settings.autoRejectSecretChats),
            .confirmExternalLinks(settings.confirmExternalLinks),
            .hideFromBlocked(settings.hideFromBlocked),
            .outgoingNoForwards(settings.outgoingNoForwards),
            .suggestGhostBeforeStory(settings.suggestGhostModeBeforeViewingStory),
            .hardeningFooter,
            .blockExternalLookups(settings.blockExternalLookups),
            .blockExternalLookupsFooter,
            .disableOpenLinkWarning(settings.disableOpenLinkWarning),
            .disableOpenLinkWarningFooter,
            .perChatHeader,
            .readExclusions(settings.readExclusionModes.count),
            .typingExclusions(settings.typingExclusionModes.count),
            .storyExclusions(settings.storyExclusionModes.count),
            .perChatFooter,
            .passcodeHeader,
            .passcodeEnabled(settings.anonymousSectionPasscodeEnabled),
            .passcodeInput(pinDraft, !settings.anonymousPasscodeHash.isEmpty),
            .savePasscode,
            .clearPasscode(!settings.anonymousPasscodeHash.isEmpty),
            .passcodeFooter,
            .enableAll,
            .disableAll
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text("Anonymous Controls"),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    controllerBox.controller = controller
    return controller
}

public func solarGhostModeController(context: AccountContext) -> ViewController {
    return solarAnonymousControlsController(context: context)
}

// MARK: - 2. Anti-Recall & History Controller

private final class SolarAntiRecallArguments {
    let selectMode: (SolarDeletedSaveMode) -> Void
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let pickMaxSize: () -> Void
    let setPrefix: (String) -> Void
    let setEditLabel: (String) -> Void
    let openExcludedChats: () -> Void
    let openArchive: () -> Void

    init(
        selectMode: @escaping (SolarDeletedSaveMode) -> Void,
        toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void,
        pickMaxSize: @escaping () -> Void,
        setPrefix: @escaping (String) -> Void,
        setEditLabel: @escaping (String) -> Void,
        openExcludedChats: @escaping () -> Void,
        openArchive: @escaping () -> Void
    ) {
        self.selectMode = selectMode
        self.toggle = toggle
        self.pickMaxSize = pickMaxSize
        self.setPrefix = setPrefix
        self.setEditLabel = setEditLabel
        self.openExcludedChats = openExcludedChats
        self.openArchive = openArchive
    }
}

private enum SolarAntiRecallSection: Int32 {
    case mode
    case options
    case mediaRules
    case labels
    case exclusions
    case archive
}

private enum SolarAntiRecallEntry: ItemListNodeEntry {
    case modeHeader
    case modeOff(Bool)
    case modeUntilRestart(Bool)
    case modePersistent(Bool)
    case modeFooter

    case optionsHeader
    case saveEdits(Bool)
    case saveForBots(Bool)
    case semiTransparent(Bool)

    case mediaHeader
    case saveMedia(Bool)
    case keepOneViewMedia(Bool)
    case saveMediaPrivate(Bool)
    case saveMediaGroups(Bool)
    case saveMediaChannels(Bool)
    case saveMediaBots(Bool)
    case saveMediaStickers(Bool)
    case mediaMaxSize(Int)
    case mediaFooter

    case labelsHeader
    case deletedPrefix(String)
    case editedLabel(String)
    case marksAsIcons(Bool)
    case labelsFooter

    case exclusionsHeader
    case excludedChats(Int)
    case exclusionsFooter

    case openArchive(String)

    var section: ItemListSectionId {
        switch self {
        case .modeHeader, .modeOff, .modeUntilRestart, .modePersistent, .modeFooter:
            return SolarAntiRecallSection.mode.rawValue
        case .optionsHeader, .saveEdits, .saveForBots, .semiTransparent:
            return SolarAntiRecallSection.options.rawValue
        case .mediaHeader, .saveMedia, .keepOneViewMedia, .saveMediaPrivate, .saveMediaGroups, .saveMediaChannels, .saveMediaBots, .saveMediaStickers, .mediaMaxSize, .mediaFooter:
            return SolarAntiRecallSection.mediaRules.rawValue
        case .labelsHeader, .deletedPrefix, .editedLabel, .marksAsIcons, .labelsFooter:
            return SolarAntiRecallSection.labels.rawValue
        case .exclusionsHeader, .excludedChats, .exclusionsFooter:
            return SolarAntiRecallSection.exclusions.rawValue
        case .openArchive:
            return SolarAntiRecallSection.archive.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .modeHeader: return 0
        case .modeOff: return 1
        case .modeUntilRestart: return 2
        case .modePersistent: return 3
        case .modeFooter: return 4

        case .optionsHeader: return 10
        case .saveEdits: return 11
        case .saveForBots: return 12
        case .semiTransparent: return 13

        case .mediaHeader: return 20
        case .saveMedia: return 21
        case .keepOneViewMedia: return 22
        case .saveMediaPrivate: return 23
        case .saveMediaGroups: return 24
        case .saveMediaChannels: return 25
        case .saveMediaBots: return 26
        case .saveMediaStickers: return 27
        case .mediaMaxSize: return 28
        case .mediaFooter: return 29

        case .labelsHeader: return 40
        case .deletedPrefix: return 41
        case .editedLabel: return 42
        case .marksAsIcons: return 43
        case .labelsFooter: return 44

        case .exclusionsHeader: return 50
        case .excludedChats: return 51
        case .exclusionsFooter: return 52

        case .openArchive: return 60
        }
    }

    static func < (lhs: SolarAntiRecallEntry, rhs: SolarAntiRecallEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarAntiRecallArguments
        switch self {
        case .modeHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("УДАЛЁННЫЕ СООБЩЕНИЯ"), sectionId: self.section)
        case let .modeOff(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Выкл"), titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.selectMode(.off) })
        case let .modeUntilRestart(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("До перезапуска приложения"), titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.selectMode(.untilRestart) })
        case let .modePersistent(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Сохранять навсегда"), titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.selectMode(.persistent) })
        case .modeFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("• «До перезапуска приложения»: удалённое сообщение остаётся в чате с пометкой 🧹, пока приложение не закрыто.\n• «Сохранять навсегда»: сообщение остаётся в чате и в архиве.")), sectionId: self.section)

        case .optionsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ЧТО СОХРАНЯТЬ"), sectionId: self.section)
        case let .saveEdits(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("История правок"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveEditHistory, $0) })
        case let .saveForBots(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Удалённые сообщения ботов"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveForBots, $0) })
        case let .semiTransparent(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Показывать удалённые полупрозрачными"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.semiTransparentDeleted, $0) })

        case .mediaHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("МЕДИА ИЗ УДАЛЁННЫХ СООБЩЕНИЙ"), sectionId: self.section)
        case let .saveMedia(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Сохранять медиа"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveMediaOnDelete, $0) })
        case let .keepOneViewMedia(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Сохранять одноразовые фото и видео"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.keepOneViewMedia, $0) })
        case let .saveMediaPrivate(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("В личных чатах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveMediaPrivate, $0) })
        case let .saveMediaGroups(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("В группах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveMediaGroups, $0) })
        case let .saveMediaChannels(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("В каналах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveMediaChannels, $0) })
        case let .saveMediaBots(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("В чатах с ботами"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveMediaBots, $0) })
        case let .saveMediaStickers(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Стикеры и GIF"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.saveMediaStickers, $0) })
        case let .mediaMaxSize(mb):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Максимальный размер файла"), label: solarText("%@ МБ", "\(mb)"), labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.pickMaxSize() })
        case .mediaFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Отключите лишнее, чтобы большие файлы из каналов не занимали память iPhone.")), sectionId: self.section)

        case .labelsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ПОМЕТКИ В ЧАТЕ"), sectionId: self.section)
        case let .deletedPrefix(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: .glass, title: NSAttributedString(string: solarText("Удалено"), font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor), text: value, placeholder: "🧹", type: .regular(capitalization: false, autocorrection: false), returnKeyType: .done, clearType: .always, maxLength: 12, sectionId: self.section, textUpdated: { arguments.setPrefix($0) }, action: {})
        case let .editedLabel(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: .glass, title: NSAttributedString(string: solarText("Изменено"), font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor), text: value, placeholder: presentationData.strings.Conversation_MessageEditedLabel, type: .regular(capitalization: false, autocorrection: false), returnKeyType: .done, clearType: .always, maxLength: 16, sectionId: self.section, textUpdated: { arguments.setEditLabel($0) }, action: {})
        case let .marksAsIcons(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Значки вместо текста"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.replaceBottomInfoWithIcons, $0) })
        case .labelsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Рядом со временем будут карандаш и корзина. Если вы задали свою пометку, останется она.")), sectionId: self.section)

        case .exclusionsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ИСКЛЮЧЕНИЯ"), sectionId: self.section)
        case let .excludedChats(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Чаты, где ничего не сохраняется"), label: solarText("чатов: %@", "\(count)"), labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openExcludedChats() })
        case .exclusionsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("В этих чатах удалённые и изменённые сообщения не сохраняются, как в обычном Telegram.")), sectionId: self.section)

        case let .openArchive(summary):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: PresentationResourcesSettings.savedMessages, title: solarText("Открыть архив сообщений"), label: summary, labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openArchive() })
        }
    }
}

public func solarAntiRecallController(context: AccountContext) -> ViewController {
    let controllerBox = SolarControllerBox()

    let arguments = SolarAntiRecallArguments(
        selectMode: { mode in
            SolarSettingsStore.shared.update { s in s.deletedSaveMode = mode }
        },
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        pickMaxSize: {
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let sheet = ActionSheetController(presentationData: presentationData)
            let sizes = [8, 16, 32, 64, 128, 256, 512]
            let items = sizes.map { size in
                ActionSheetButtonItem(title: solarText("%@ МБ", "\(size)"), color: .accent, action: { [weak sheet] in
                    sheet?.dismissAnimated()
                    SolarSettingsStore.shared.update { s in s.attachmentsMaxSizeMb = size }
                })
            }
            sheet.setItemGroups([
                ActionSheetItemGroup(items: items),
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: presentationData.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                    })
                ])
            ])
            controllerBox.controller?.present(sheet, in: .window(.root), with: nil)
        },
        setPrefix: { value in
            SolarSettingsStore.shared.update { s in s.deletedMessagePrefix = value }
        },
        setEditLabel: { value in
            SolarSettingsStore.shared.update { s in s.editedMessageLabel = value }
        },
        openExcludedChats: {
            controllerBox.controller?.push(solarIdListManagerController(
                context: context,
                title: solarText("Не сохранять удалённое"),
                footer: solarText("В выбранных чатах удалённые сообщения и правки не сохраняются."),
                keyPath: \.antiRecallExcludedPeerIds,
                batchAction: .none,
                storesEncodedPeerIds: true
            ))
        },
        openArchive: {
            controllerBox.controller?.push(solarMessageArchiveController(context: context))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let stats = SolarMessageVault.shared.statsSummary()
        let entries: [SolarAntiRecallEntry] = [
            .modeHeader,
            .modeOff(settings.deletedSaveMode == .off),
            .modeUntilRestart(settings.deletedSaveMode == .untilRestart),
            .modePersistent(settings.deletedSaveMode == .persistent),
            .modeFooter,
            .optionsHeader,
            .saveEdits(settings.saveEditHistory),
            .saveForBots(settings.saveForBots),
            .semiTransparent(settings.semiTransparentDeleted),
            .mediaHeader,
            .saveMedia(settings.saveMediaOnDelete),
            .keepOneViewMedia(settings.keepOneViewMedia),
            .saveMediaPrivate(settings.saveMediaPrivate),
            .saveMediaGroups(settings.saveMediaGroups),
            .saveMediaChannels(settings.saveMediaChannels),
            .saveMediaBots(settings.saveMediaBots),
            .saveMediaStickers(settings.saveMediaStickers),
            .mediaMaxSize(settings.attachmentsMaxSizeMb),
            .mediaFooter,
            .labelsHeader,
            .deletedPrefix(settings.deletedMessagePrefix),
            .editedLabel(settings.editedMessageLabel),
            .marksAsIcons(settings.replaceBottomInfoWithIcons),
            .labelsFooter,
            .exclusionsHeader,
            .excludedChats(settings.antiRecallExcludedPeerIds.count),
            .exclusionsFooter,
            .openArchive(solarText("записей: %@", "\(stats.deletedCount + stats.editedCount)"))
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text(solarText("Удалённые сообщения и медиа")),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    controllerBox.controller = controller
    return controller
}

// MARK: - 3. OutgoingGuard Controller

private final class SolarOutgoingArguments {
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let openCustomReplacements: () -> Void
    let approveCodeOnce: () -> Void

    init(
        toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void,
        openCustomReplacements: @escaping () -> Void,
        approveCodeOnce: @escaping () -> Void
    ) {
        self.toggle = toggle
        self.openCustomReplacements = openCustomReplacements
        self.approveCodeOnce = approveCodeOnce
    }
}

private enum SolarOutgoingSection: Int32 {
    case textGuards
    case security
    case linkPreviews
    case files
}

private enum SolarOutgoingEntry: ItemListNodeEntry {
    case textHeader
    case stripTracking(Bool)
    case antiCaps(Bool)
    case textReplacements(Bool)
    case customReplacements(Int)
    case panguSpacing(Bool)
    case textFooter

    case improveLinkPreviews(Bool)
    case improveLinkPreviewsFooter

    case securityHeader
    case codeLeakGuard(Bool)
    case phishingGuard(Bool)
    case approveCodeOnce
    case forwardNoAuthor(Bool)
    case deleteForAll(Bool)
    case securityFooter

    case filesHeader
    case uploadSpeedBoost(Bool)
    case downloadSpeedBoost(Bool)
    case filesFooter

    var section: ItemListSectionId {
        switch self {
        case .textHeader, .stripTracking, .antiCaps, .textReplacements, .customReplacements, .panguSpacing, .textFooter:
            return SolarOutgoingSection.textGuards.rawValue
        case .improveLinkPreviews, .improveLinkPreviewsFooter:
            return SolarOutgoingSection.linkPreviews.rawValue
        case .securityHeader, .codeLeakGuard, .phishingGuard, .approveCodeOnce, .forwardNoAuthor, .deleteForAll, .securityFooter:
            return SolarOutgoingSection.security.rawValue
        case .filesHeader, .uploadSpeedBoost, .downloadSpeedBoost, .filesFooter:
            return SolarOutgoingSection.files.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .textHeader: return 0
        case .stripTracking: return 1
        case .antiCaps: return 2
        case .textReplacements: return 3
        case .customReplacements: return 4
        case .panguSpacing: return 5
        case .textFooter: return 7
        case .improveLinkPreviews: return 8
        case .improveLinkPreviewsFooter: return 9
        case .securityHeader: return 10
        case .codeLeakGuard: return 11
        case .phishingGuard: return 12
        case .approveCodeOnce: return 13
        case .forwardNoAuthor: return 14
        case .deleteForAll: return 15
        case .securityFooter: return 16
        case .filesHeader: return 20
        case .uploadSpeedBoost: return 21
        case .downloadSpeedBoost: return 22
        case .filesFooter: return 23
        }
    }

    static func < (lhs: SolarOutgoingEntry, rhs: SolarOutgoingEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarOutgoingArguments
        switch self {
        case .textHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ИСХОДЯЩИЙ ТЕКСТ"), sectionId: self.section)
        case let .stripTracking(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Удалять трекеры из ссылок"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.stripTrackingOnSend, $0) })
        case let .antiCaps(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Anti-Caps: убирать КАПС"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.antiCapsEnabled, $0) })
        case let .textReplacements(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Автозамены (:shrug:, -->, !=)"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.textReplacementsEnabled, $0) })
        case let .customReplacements(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Мои автозамены"), label: "\(count)", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openCustomReplacements() })
        case let .panguSpacing(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Пробелы между иероглифами и латиницей"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.panguSpacingEnabled, $0) })
        case .textFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Применяется при отправке. Код, ссылки и упоминания не меняются, форматирование сохраняется.")), sectionId: self.section)

        case let .improveLinkPreviews(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Улучшать предпросмотр ссылок"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.improveLinkPreviews, $0) })
        case .improveLinkPreviewsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Предпросмотр ссылок на X, TikTok, Reddit, Instagram и Pixiv берётся с сайтов-зеркал, где видны фото и видео. Сама ссылка в сообщении не меняется.")), sectionId: self.section)

        case .securityHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("БЕЗОПАСНОСТЬ И ПЕРЕСЫЛКА"), sectionId: self.section)
        case let .codeLeakGuard(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Защита от отправки кода входа"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.loginCodeLeakGuard, $0) })
        case let .phishingGuard(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Предупреждать о мошенниках и фальшивой поддержке"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.phishingGuard, $0) })
        case .approveCodeOnce:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Разрешить отправку кода на 15 секунд"), kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.approveCodeOnce() })
        case let .forwardNoAuthor(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Пересылать без указания автора"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.forwardWithoutAuthor, $0) })
        case let .deleteForAll(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Удалять у всех по умолчанию"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.deleteForAllByDefault, $0) })
        case .securityFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Если в сообщении есть код входа, который Telegram прислал за последние 15 минут, приложение остановит отправку и спросит подтверждение.")), sectionId: self.section)

        case .filesHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Файлы").uppercased(), sectionId: self.section)
        case let .uploadSpeedBoost(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Ускорить отправку файлов"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.uploadSpeedBoost, $0) })
        case let .downloadSpeedBoost(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Ускорить загрузку файлов"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.downloadSpeedBoost, $0) })
        case .filesFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Большие файлы передаются большим числом частей сразу. Ограничения скорости на серверах Telegram остаются.")), sectionId: self.section)
        }
    }
}

public func solarOutgoingGuardController(context: AccountContext) -> ViewController {
    let controllerBox = SolarControllerBox()

    let arguments = SolarOutgoingArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        openCustomReplacements: {
            controllerBox.controller?.push(solarTextReplacementsManagerController(context: context))
        },
        approveCodeOnce: {
            SolarOutgoingGuard.shared.approveCodeLeakOnce()
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            controllerBox.controller?.present(UndoOverlayController(presentationData: presentationData, content: .info(title: nil, text: solarText("Отправка кода разрешена на 15 секунд"), timeout: nil, customUndoText: nil), elevatedLayout: false, action: { _ in return false }), in: .current)
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let entries: [SolarOutgoingEntry] = [
            .textHeader,
            .stripTracking(settings.stripTrackingOnSend),
            .antiCaps(settings.antiCapsEnabled),
            .textReplacements(settings.textReplacementsEnabled),
            .customReplacements(settings.customTextReplacements.count),
            .panguSpacing(settings.panguSpacingEnabled),
            .textFooter,
            .improveLinkPreviews(settings.improveLinkPreviews),
            .improveLinkPreviewsFooter,
            .securityHeader,
            .codeLeakGuard(settings.loginCodeLeakGuard),
            .phishingGuard(settings.phishingGuard),
            .approveCodeOnce,
            .forwardNoAuthor(settings.forwardWithoutAuthor),
            .deleteForAll(settings.deleteForAllByDefault),
            .securityFooter,
            .filesHeader,
            .uploadSpeedBoost(settings.uploadSpeedBoost),
            .downloadSpeedBoost(settings.downloadSpeedBoost),
            .filesFooter
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text("OutgoingGuard"),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    controllerBox.controller = controller
    return controller
}

// MARK: - 4. SolarGram Exclusives Controller

private final class SolarExclusivesArguments {
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let updateDuressPinDraft: (String) -> Void
    let saveDuressPin: () -> Void
    let selectDuressAction: () -> Void
    let resetDecoyMode: () -> Void
    let openStreaksManager: () -> Void
    let openRadar: () -> Void
    let openRadarWatched: () -> Void
    let openStoryHideList: () -> Void
    let openStoryFeedHideList: () -> Void
    let openAutoBanList: () -> Void
    let openHiddenChatsList: () -> Void

    init(
        toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void,
        updateDuressPinDraft: @escaping (String) -> Void,
        saveDuressPin: @escaping () -> Void,
        selectDuressAction: @escaping () -> Void,
        resetDecoyMode: @escaping () -> Void,
        openStreaksManager: @escaping () -> Void,
        openRadar: @escaping () -> Void,
        openRadarWatched: @escaping () -> Void,
        openStoryHideList: @escaping () -> Void,
        openStoryFeedHideList: @escaping () -> Void,
        openAutoBanList: @escaping () -> Void,
        openHiddenChatsList: @escaping () -> Void
    ) {
        self.toggle = toggle
        self.updateDuressPinDraft = updateDuressPinDraft
        self.saveDuressPin = saveDuressPin
        self.selectDuressAction = selectDuressAction
        self.resetDecoyMode = resetDecoyMode
        self.openStreaksManager = openStreaksManager
        self.openRadar = openRadar
        self.openRadarWatched = openRadarWatched
        self.openStoryHideList = openStoryHideList
        self.openStoryFeedHideList = openStoryFeedHideList
        self.openAutoBanList = openAutoBanList
        self.openHiddenChatsList = openHiddenChatsList
    }
}

private enum SolarExclusivesSection: Int32 {
    case modules
    case duress
    case hiddenChats
}

private enum SolarExclusivesEntry: ItemListNodeEntry {
    case modulesHeader
    case chatStreaks(Bool)
    case openStreaksManager(Int)
    case activityRadar(Bool)
    case presenceOnlineAlerts(Bool)
    case radarWatchedList(Int)
    case openRadar(Int)
    case storyAutoHide(Bool)
    case storyHideList(Int)
    case storyFeedHideList(Int)
    case channelAutoBan(Bool)
    case autoBanList(Int)

    case duressHeader
    case duressEnabled(Bool)
    case duressPinInput(String, Bool)
    case saveDuressPin
    case duressAction(SolarDuressAction)
    case resetDecoy(Bool)
    case duressFooter(SolarDuressAction)

    case hiddenHeader
    case hiddenRevealed(Bool)
    case hiddenChatsList(Int)

    var section: ItemListSectionId {
        switch self {
        case .modulesHeader, .chatStreaks, .openStreaksManager, .activityRadar, .presenceOnlineAlerts, .radarWatchedList, .openRadar, .storyAutoHide, .storyHideList, .storyFeedHideList, .channelAutoBan, .autoBanList:
            return SolarExclusivesSection.modules.rawValue
        case .duressHeader, .duressEnabled, .duressPinInput, .saveDuressPin, .duressAction, .resetDecoy, .duressFooter:
            return SolarExclusivesSection.duress.rawValue
        case .hiddenHeader, .hiddenRevealed, .hiddenChatsList:
            return SolarExclusivesSection.hiddenChats.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .modulesHeader: return 0
        case .chatStreaks: return 1
        case .openStreaksManager: return 2
        case .activityRadar: return 3
        case .presenceOnlineAlerts: return 4
        case .radarWatchedList: return 5
        case .openRadar: return 6
        case .storyAutoHide: return 7
        case .storyHideList: return 8
        case .storyFeedHideList: return 9
        case .channelAutoBan: return 10
        case .autoBanList: return 11
        case .duressHeader: return 20
        case .duressEnabled: return 21
        case .duressPinInput: return 22
        case .saveDuressPin: return 23
        case .duressAction: return 24
        case .resetDecoy: return 25
        case .duressFooter: return 26
        case .hiddenHeader: return 40
        case .hiddenRevealed: return 41
        case .hiddenChatsList: return 42
        }
    }

    static func < (lhs: SolarExclusivesEntry, rhs: SolarExclusivesEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarExclusivesArguments
        switch self {
        case .modulesHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("МОДУЛИ И КОНТРОЛЬ"), sectionId: self.section)
        case let .chatStreaks(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Огоньки в чатах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.chatStreaksEnabled, $0) })
        case let .openStreaksManager(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Редактор огоньков 🔥"), label: "\(count)", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openStreaksManager() })
        case let .activityRadar(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Радар активности (кто в сети)"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.activityRadarEnabled, $0) })
        case let .presenceOnlineAlerts(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Уведомлять, когда контакт в сети"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.presenceOnlineAlerts, $0) })
        case let .radarWatchedList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("За кем следить"), label: solarText("чатов: %@", "\(count)"), labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openRadarWatched() })
        case let .openRadar(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Журнал Радара активности"), label: "\(count)", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openRadar() })
        case let .storyAutoHide(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать мои истории от выбранных людей"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.storyAutoHideEnabled, $0) })
        case let .storyHideList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("От кого скрывать мои истории"), label: "\(count) ID", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openStoryHideList() })
        case let .storyFeedHideList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Чьи истории не показывать"), label: "\(count) ID", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openStoryFeedHideList() })
        case let .channelAutoBan(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Автобан в моих каналах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.channelAutoBanEnabled, $0) })
        case let .autoBanList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Чёрный список для моих каналов"), label: "\(count) ID", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openAutoBanList() })

        case .duressHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ЭКСТРЕННЫЙ PIN-КОД"), sectionId: self.section)
        case let .duressEnabled(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Включить экстренный PIN-код"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.duressPasscodeEnabled, $0) })
        case let .duressPinInput(pin, hasSaved):
            return ItemListSingleLineInputItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: NSAttributedString(string: "PIN", font: Font.regular(17.0), textColor: presentationData.theme.list.itemPrimaryTextColor),
                text: pin,
                placeholder: hasSaved ? solarText("Задан (введите новый для смены)") : solarText("От 4 до 8 цифр"),
                type: .password,
                returnKeyType: .done,
                clearType: .always,
                maxLength: 16,
                sectionId: self.section,
                textUpdated: { arguments.updateDuressPinDraft($0) },
                action: { arguments.saveDuressPin() }
            )
        case .saveDuressPin:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Сохранить экстренный PIN-код"), kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { arguments.saveDuressPin() })
        case let .duressAction(action):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Что делает экстренный PIN-код"), label: action.title, labelStyle: .multilineDetailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.selectDuressAction() })
        case let .resetDecoy(isActive):
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: isActive ? solarText("Выключить ложный режим") : solarText("Ложный режим выключен"), kind: isActive ? .destructive : .disabled, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                if isActive {
                    arguments.resetDecoyMode()
                }
            })
        case let .duressFooter(action):
            let text: String
            switch action {
            case .decoy:
                text = solarText("Если ввести экстренный PIN-код на экране блокировки, откроется ложный режим: все чаты скрыты, пока не введён настоящий код-пароль.")
            case .eraseData:
                text = solarText("Если ввести экстренный PIN-код на экране блокировки, с этого устройства сотрутся архив удалённых и изменённых сообщений, журнал активности, отметки о прочтении и недавние чаты, а приложение закроется. Аккаунты и обычные чаты останутся.")
            }
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)

        case .hiddenHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("СКРЫТЫЕ ЧАТЫ"), sectionId: self.section)
        case let .hiddenRevealed(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Временно показать скрытые чаты"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hiddenChatsRevealed, $0) })
        case let .hiddenChatsList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Список скрытых чатов"), label: "\(count) ID", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openHiddenChatsList() })
        }
    }
}

public func solarExclusivesController(context: AccountContext) -> ViewController {
    let controllerBox = SolarControllerBox()
    let pinAtomic = Atomic<String>(value: "")
    let pinPromise = ValuePromise<String>("", ignoreRepeated: true)

    let presentUndo: (UndoOverlayContent) -> Void = { content in
        let presentationData = context.sharedContext.currentPresentationData.with { $0 }
        controllerBox.controller?.present(UndoOverlayController(presentationData: presentationData, content: content, elevatedLayout: false, action: { _ in return false }), in: .current)
    }

    let arguments = SolarExclusivesArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        updateDuressPinDraft: { next in
            _ = pinAtomic.swap(next)
            pinPromise.set(next)
        },
        saveDuressPin: {
            let code = pinAtomic.with { $0 }.trimmingCharacters(in: .whitespacesAndNewlines)
            guard code.count >= 4 else {
                presentUndo(.info(title: nil, text: solarText("Минимум 4 символа"), timeout: nil, customUndoText: nil))
                return
            }
            let hash = SolarDuressSecurity.hashPin(code)
            SolarSettingsStore.shared.update { s in
                s.duressPinHash = hash
                s.duressPasscodeEnabled = true
            }
            _ = pinAtomic.swap("")
            pinPromise.set("")
            presentUndo(.succeed(text: solarText("Экстренный PIN-код сохранён"), timeout: nil, customUndoText: nil))
        },
        selectDuressAction: {
            let presentationData = context.sharedContext.currentPresentationData.with { $0 }
            let confirmErasing: () -> Void = {
                controllerBox.controller?.present(textAlertController(
                    context: context,
                    title: solarText("Стирать данные?"),
                    text: solarText("Когда вы введёте экстренный PIN-код на экране блокировки, приложение без вопросов сотрёт архив сообщений, журнал активности, отметки о прочтении и недавние чаты, а затем закроется. Вернуть стёртое нельзя."),
                    actions: [
                        TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {}),
                        TextAlertAction(type: .destructiveAction, title: solarText("Стирать"), action: {
                            SolarSettingsStore.shared.update { s in s.duressAction = .eraseData }
                        })
                    ]
                ), in: .window(.root))
            }
            let sheet = ActionSheetController(presentationData: presentationData)
            let items: [ActionSheetItem] = SolarDuressAction.allCases.map { (action: SolarDuressAction) -> ActionSheetItem in
                return ActionSheetButtonItem(title: action.title, color: action == .eraseData ? .destructive : .accent, action: { [weak sheet] in
                    sheet?.dismissAnimated()
                    switch action {
                    case .decoy:
                        SolarSettingsStore.shared.update { s in s.duressAction = .decoy }
                    case .eraseData:
                        confirmErasing()
                    }
                })
            }
            sheet.setItemGroups([
                ActionSheetItemGroup(items: items),
                ActionSheetItemGroup(items: [
                    ActionSheetButtonItem(title: presentationData.strings.Common_Cancel, color: .accent, font: .bold, action: { [weak sheet] in
                        sheet?.dismissAnimated()
                    })
                ])
            ])
            controllerBox.controller?.present(sheet, in: .window(.root))
        },
        resetDecoyMode: {
            SolarSettingsStore.shared.update { s in s.decoyModeActive = false }
            presentUndo(.succeed(text: solarText("Ложный режим выключен"), timeout: nil, customUndoText: nil))
        },
        openStreaksManager: {
            controllerBox.controller?.push(solarStreaksManagerController(context: context))
        },
        openRadar: {
            controllerBox.controller?.push(solarActivityRadarController(context: context))
        },
        openRadarWatched: {
            controllerBox.controller?.push(solarIdListManagerController(
                context: context,
                title: solarText("За кем следить"),
                footer: solarText("Когда кто-то из этого списка появится в сети, придёт уведомление, даже если общая настройка выключена."),
                keyPath: \.presenceWatchedPeerIds,
                batchAction: .none,
                storesEncodedPeerIds: true,
                onlyPrivateChats: true
            ))
        },
        openStoryHideList: {
            controllerBox.controller?.push(solarIdListManagerController(
                context: context,
                title: solarText("От кого скрывать мои истории"),
                footer: solarText("Эти люди не увидят ваши новые истории. Кнопка выше скроет от них и уже опубликованные."),
                keyPath: \.autoHideStoryUserIds,
                batchAction: .applyStoryAutoHide,
                onlyPrivateChats: true
            ))
        },
        openStoryFeedHideList: {
            controllerBox.controller?.push(solarIdListManagerController(
                context: context,
                title: solarText("Чьи истории не показывать"),
                footer: solarText("Истории этих пользователей и каналов не показываются над списком чатов."),
                keyPath: \.storyFeedHiddenPeerIds,
                batchAction: .none,
                storesEncodedPeerIds: true
            ))
        },
        openAutoBanList: {
            controllerBox.controller?.push(solarIdListManagerController(
                context: context,
                title: solarText("Чёрный список каналов"),
                footer: solarText("Нажмите на запись, чтобы забанить пользователя во всех каналах, где у вас есть право банить."),
                keyPath: \.channelBlockedUserIds,
                batchAction: .banInAllChannels,
                onlyPrivateChats: true
            ))
        },
        openHiddenChatsList: {
            controllerBox.controller?.push(solarIdListManagerController(
                context: context,
                title: solarText("Скрытые чаты"),
                footer: solarText("Этих чатов нет в списке, пока не включён временный показ."),
                keyPath: \.hiddenChatIds,
                batchAction: .none,
                storesEncodedPeerIds: true
            ))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal,
        pinPromise.get(),
        SolarStreakStore.shared.updatedSignal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings, pinDraft, _ -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let entries: [SolarExclusivesEntry] = [
            .modulesHeader,
            .chatStreaks(settings.chatStreaksEnabled),
            .openStreaksManager(SolarStreakStore.shared.allStreaks().count),
            .activityRadar(settings.activityRadarEnabled),
            .presenceOnlineAlerts(settings.presenceOnlineAlerts),
            .radarWatchedList(settings.presenceWatchedPeerIds.count),
            .openRadar(SolarActivityRadarStore.shared.events().count),
            .storyAutoHide(settings.storyAutoHideEnabled),
            .storyHideList(settings.autoHideStoryUserIds.count),
            .storyFeedHideList(settings.storyFeedHiddenPeerIds.count),
            .channelAutoBan(settings.channelAutoBanEnabled),
            .autoBanList(settings.channelBlockedUserIds.count),
            .duressHeader,
            .duressEnabled(settings.duressPasscodeEnabled),
            .duressPinInput(pinDraft, !settings.duressPinHash.isEmpty),
            .saveDuressPin,
            .duressAction(settings.duressAction),
            .resetDecoy(settings.decoyModeActive),
            .duressFooter(settings.duressAction),
            .hiddenHeader,
            .hiddenRevealed(settings.hiddenChatsRevealed),
            .hiddenChatsList(settings.hiddenChatIds.count)
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text(solarText("Радар, истории и PIN-код")),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    controllerBox.controller = controller
    return controller
}

// MARK: - 5. Filters & Content Controller

private enum SolarFiltersSection: Int32 {
    case regex
    case content
}

private enum SolarFiltersEntry: ItemListNodeEntry {
    case regexHeader
    case regexEnabled(Bool)
    case regexIncludeChats(Bool)
    case regexCaseInsensitive(Bool)
    case managePatterns(Int)
    case filterZalgo(Bool)
    case stripDisclaimer(Bool)
    case shadowBanList(Int)

    case contentHeader
    case openSpoilers(Bool)
    case disableAds(Bool)
    case disableStories(Bool)
    case forcedCopy(Bool)
    case localPremium(Bool)
    case streamerMode(Bool)
    case streamerMaskPrivacy(Bool)
    case streamerMaskNotifications(Bool)
    case streamerHideFromCapture(Bool)
    case contentFooter

    var section: ItemListSectionId {
        switch self {
        case .regexHeader, .regexEnabled, .regexIncludeChats, .regexCaseInsensitive, .managePatterns, .filterZalgo, .stripDisclaimer, .shadowBanList:
            return SolarFiltersSection.regex.rawValue
        case .contentHeader, .openSpoilers, .disableAds, .disableStories, .forcedCopy, .localPremium, .streamerMode, .streamerMaskPrivacy, .streamerMaskNotifications, .streamerHideFromCapture, .contentFooter:
            return SolarFiltersSection.content.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .regexHeader: return 0
        case .regexEnabled: return 1
        case .regexIncludeChats: return 2
        case .regexCaseInsensitive: return 3
        case .managePatterns: return 4
        case .filterZalgo: return 5
        case .stripDisclaimer: return 6
        case .shadowBanList: return 7
        case .contentHeader: return 9
        case .openSpoilers: return 10
        case .disableAds: return 11
        case .disableStories: return 12
        case .forcedCopy: return 13
        case .localPremium: return 14
        case .streamerMode: return 15
        case .streamerMaskPrivacy: return 16
        case .streamerMaskNotifications: return 17
        case .streamerHideFromCapture: return 18
        case .contentFooter: return 19
        }
    }

    static func < (lhs: SolarFiltersEntry, rhs: SolarFiltersEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarBoolArguments
        switch self {
        case .regexHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ФИЛЬТРАЦИЯ СООБЩЕНИЙ"), sectionId: self.section)
        case let .regexEnabled(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать сообщения по фильтрам Regex"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.regexFiltersEnabled, $0) })
        case let .regexIncludeChats(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Применять и в личных чатах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.regexIncludeChats, $0) })
        case let .regexCaseInsensitive(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Не учитывать регистр"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.regexCaseInsensitive, $0) })
        case let .managePatterns(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Фильтры"), label: "\(count)", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.customAction?(1) })
        case let .filterZalgo(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Убирать Zalgo (искажённый текст)"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.filterZalgo, $0) })
        case let .stripDisclaimer(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать плашки иноагентов"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.stripForeignAgentDisclaimer, $0) })
        case let .shadowBanList(count):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Чьи сообщения скрыты"), label: "\(count)", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.customAction?(2) })

        case .contentHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("КОНТЕНТ"), sectionId: self.section)
        case let .openSpoilers(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Открывать спойлеры"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.openSpoilers, $0) })
        case let .disableAds(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Убрать рекламу"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableAds, $0) })
        case let .disableStories(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрыть истории над списком чатов"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableStories, $0) })
        case let .forcedCopy(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Разрешить копирование в защищённых чатах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.forcedCopy, $0) })
        case let .localPremium(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Локальный Premium"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.localPremium, $0) })
        case let .streamerMode(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Режим стримера"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.streamerMode, $0) })
        case let .streamerMaskPrivacy(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Стример: скрывать номер и имя"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.streamerMaskPrivacy, $0) })
        case let .streamerMaskNotifications(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Стример: скрывать уведомления"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.streamerMaskNotifications, $0) })
        case let .streamerHideFromCapture(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Стример: скрывать на записи экрана"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.streamerHideFromCapture, $0) })
        case .contentFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Копирование работает в каналах и группах с защитой, но не в секретных чатах. Локальный Premium меняет только вид приложения и не снимает лимиты сервера. Режим стримера скрывает ваш номер, имя пользователя и текст уведомлений, а само приложение не видно на записи экрана.")), sectionId: self.section)
        }
    }
}

public func solarFiltersController(context: AccountContext) -> ViewController {
    var pushControllerImpl: ((ViewController) -> Void)?

    let arguments = SolarBoolArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        customAction: { action in
            if action == 2 {
                pushControllerImpl?(solarIdListManagerController(
                    context: context,
                    title: solarText("Чьи сообщения скрыты"),
                    footer: solarText("Сообщения этих людей не видны только вам. Добавить человека можно и в его профиле."),
                    keyPath: \.shadowBannedPeerIds,
                    batchAction: .none,
                    storesEncodedPeerIds: true,
                    onlyPrivateChats: true
                ))
                return
            }
            pushControllerImpl?(solarRegexFiltersManagerController(context: context))
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        var entries: [SolarFiltersEntry] = [
            .regexHeader,
            .regexEnabled(settings.regexFiltersEnabled),
            .regexIncludeChats(settings.regexIncludeChats),
            .regexCaseInsensitive(settings.regexCaseInsensitive),
            .managePatterns(settings.regexPatterns.count),
            .filterZalgo(settings.filterZalgo),
            .stripDisclaimer(settings.stripForeignAgentDisclaimer),
            .shadowBanList(settings.shadowBannedPeerIds.count),
            .contentHeader,
            .openSpoilers(settings.openSpoilers),
            .disableAds(settings.disableAds),
            .disableStories(settings.disableStories),
            .forcedCopy(settings.forcedCopy),
            .localPremium(settings.localPremium),
            .streamerMode(settings.streamerMode)
        ]
        if settings.streamerMode {
            entries.append(.streamerMaskPrivacy(settings.streamerMaskPrivacy))
            entries.append(.streamerMaskNotifications(settings.streamerMaskNotifications))
            entries.append(.streamerHideFromCapture(settings.streamerHideFromCapture))
        }
        entries.append(.contentFooter)

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text(solarText("Фильтры и контент")),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    let controller = ItemListController(context: context, state: signal)
    pushControllerImpl = { [weak controller] c in
        controller?.push(c)
    }
    return controller
}

// MARK: - 6. Appearance & Helpers Controller

private final class SolarAppearanceArguments {
    let toggle: (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void
    let setPeerIdMode: (SolarPeerIdDisplayMode) -> Void
    let setTranslationProvider: (SolarTranslationProvider) -> Void
    let setAppFont: (SolarAppFont) -> Void
    let setAvatarCorners: (Int) -> Void

    init(
        toggle: @escaping (WritableKeyPath<SolarSettings, Bool>, Bool) -> Void,
        setPeerIdMode: @escaping (SolarPeerIdDisplayMode) -> Void,
        setTranslationProvider: @escaping (SolarTranslationProvider) -> Void,
        setAppFont: @escaping (SolarAppFont) -> Void,
        setAvatarCorners: @escaping (Int) -> Void
    ) {
        self.toggle = toggle
        self.setPeerIdMode = setPeerIdMode
        self.setTranslationProvider = setTranslationProvider
        self.setAppFont = setAppFont
        self.setAvatarCorners = setAvatarCorners
    }
}

private enum SolarAppearanceSection: Int32 {
    case display
    case tweaks
    case peerIdFormat
    case chats
    case confirmations
    case reactions
    case messages
    case translation
    case messageMenu
    case messageField
    case appFont
    case avatarCorners
}

/// The shape of an avatar with these corners, for the settings.
private func solarAvatarCornersPreviewImage(theme: PresentationTheme, corners: Int) -> UIImage? {
    return generateImage(CGSize(width: 30.0, height: 30.0), rotatedContext: { size, context in
        context.clear(CGRect(origin: CGPoint(), size: size))
        context.setFillColor(theme.list.itemAccentColor.cgColor)
        context.addPath(SolarAvatarShape.previewPath(in: CGRect(origin: CGPoint(), size: size), corners: corners))
        context.fillPath()
    })
}

private enum SolarAppearanceEntry: ItemListNodeEntry {
    case displayHeader
    case showSeconds(Bool)
    case disableRounding(Bool)
    case unreadChatsFirst(Bool)
    case hideAllChatsFolder(Bool)
    case rememberLastSeen(Bool)
    case unlimitedRecentStickers(Bool)
    case localFolders(Bool)
    case displayFooter

    case tweaksHeader
    case hideBirthdays(Bool)
    case hideGiftsUi(Bool)
    case hideSimilarChannels(Bool)
    case disableGreetingSticker(Bool)
    case copyUsernameAsLink(Bool)
    case hidePremiumStatuses(Bool)
    case disableCustomBackgrounds(Bool)
    case hideShareButton(Bool)
    case simpleReplies(Bool)
    case hideChannelBottomButton(Bool)

    case reactionsHeader
    case hideReactionsInChannels(Bool)
    case hideReactionsInGroups(Bool)
    case hideReactionsInPrivateChats(Bool)

    case messagesHeader
    case removeMessageTail(Bool)

    case translationHeader
    case translationTelegram(Bool)
    case translationSystem(Bool)
    case translationGoogle(Bool)
    case translationFooter

    case peerIdHeader
    case peerIdHidden(Bool)
    case peerIdBotApi(Bool)
    case peerIdRaw(Bool)

    case chatsHeader
    case quickAdminShortcuts(Bool)
    case hideNotificationCounters(Bool)
    case onlyAddedStickers(Bool)
    case chatsFooter

    case confirmHeader
    case confirmStickers(Bool)
    case confirmGif(Bool)
    case confirmVoice(Bool)
    case confirmRound(Bool)

    case messageMenuHeader
    case menuMessageDetails(Bool)
    case menuRepeatMessage(Bool)
    case menuHideMessage(Bool)
    case menuShareAsPicture(Bool)
    case menuForwardWithoutAuthor(Bool)
    case menuEditHistory(Bool)

    case messageFieldHeader
    case fieldAttach(Bool)
    case fieldCommands(Bool)
    case fieldEmoji(Bool)
    case fieldMicrophone(Bool)
    case fieldAutoDelete(Bool)
    case fieldGift(Bool)
    case fieldAiEditor(Bool)
    case messageFieldFooter

    case appFontHeader
    case appFontOption(SolarAppFont, Bool)
    case appFontFooter

    case avatarCornersHeader
    case avatarCornersValue(Int)
    case avatarCornersSlider(Int)
    case singleCornerRadius(Bool)
    case avatarCornersFooter

    var section: ItemListSectionId {
        switch self {
        case .displayHeader, .showSeconds, .disableRounding, .unreadChatsFirst, .hideAllChatsFolder, .rememberLastSeen, .unlimitedRecentStickers, .localFolders, .displayFooter:
            return SolarAppearanceSection.display.rawValue
        case .tweaksHeader, .hideBirthdays, .hideGiftsUi, .hideSimilarChannels, .disableGreetingSticker, .copyUsernameAsLink, .hidePremiumStatuses, .disableCustomBackgrounds, .hideShareButton, .simpleReplies, .hideChannelBottomButton:
            return SolarAppearanceSection.tweaks.rawValue
        case .reactionsHeader, .hideReactionsInChannels, .hideReactionsInGroups, .hideReactionsInPrivateChats:
            return SolarAppearanceSection.reactions.rawValue
        case .messagesHeader, .removeMessageTail:
            return SolarAppearanceSection.messages.rawValue
        case .translationHeader, .translationTelegram, .translationSystem, .translationGoogle, .translationFooter:
            return SolarAppearanceSection.translation.rawValue
        case .peerIdHeader, .peerIdHidden, .peerIdBotApi, .peerIdRaw:
            return SolarAppearanceSection.peerIdFormat.rawValue
        case .chatsHeader, .quickAdminShortcuts, .hideNotificationCounters, .onlyAddedStickers, .chatsFooter:
            return SolarAppearanceSection.chats.rawValue
        case .confirmHeader, .confirmStickers, .confirmGif, .confirmVoice, .confirmRound:
            return SolarAppearanceSection.confirmations.rawValue
        case .messageMenuHeader, .menuMessageDetails, .menuRepeatMessage, .menuHideMessage, .menuShareAsPicture, .menuForwardWithoutAuthor, .menuEditHistory:
            return SolarAppearanceSection.messageMenu.rawValue
        case .messageFieldHeader, .fieldAttach, .fieldCommands, .fieldEmoji, .fieldMicrophone, .fieldAutoDelete, .fieldGift, .fieldAiEditor, .messageFieldFooter:
            return SolarAppearanceSection.messageField.rawValue
        case .appFontHeader, .appFontOption, .appFontFooter:
            return SolarAppearanceSection.appFont.rawValue
        case .avatarCornersHeader, .avatarCornersValue, .avatarCornersSlider, .singleCornerRadius, .avatarCornersFooter:
            return SolarAppearanceSection.avatarCorners.rawValue
        }
    }

    var stableId: Int32 {
        switch self {
        case .displayHeader: return 0
        case .showSeconds: return 1
        case .disableRounding: return 2
        case .unreadChatsFirst: return 3
        case .hideAllChatsFolder: return 4
        case .rememberLastSeen: return 5
        case .unlimitedRecentStickers: return 6
        case .localFolders: return 7
        case .displayFooter: return 8
        case .tweaksHeader: return 9
        case .hideBirthdays: return 10
        case .hideGiftsUi: return 11
        case .hideSimilarChannels: return 12
        case .disableGreetingSticker: return 13
        case .copyUsernameAsLink: return 14
        case .hidePremiumStatuses: return 15
        case .disableCustomBackgrounds: return 16
        case .hideShareButton: return 17
        case .simpleReplies: return 18
        case .hideChannelBottomButton: return 19
        case .reactionsHeader: return 40
        case .hideReactionsInChannels: return 41
        case .hideReactionsInGroups: return 42
        case .hideReactionsInPrivateChats: return 43
        case .messagesHeader: return 44
        case .removeMessageTail: return 45
        case .translationHeader: return 50
        case .translationTelegram: return 51
        case .translationSystem: return 52
        case .translationGoogle: return 53
        case .translationFooter: return 54
        case .peerIdHeader: return 20
        case .peerIdHidden: return 21
        case .peerIdBotApi: return 22
        case .peerIdRaw: return 23
        case .chatsHeader: return 24
        case .quickAdminShortcuts: return 25
        case .hideNotificationCounters: return 26
        case .onlyAddedStickers: return 27
        case .chatsFooter: return 29
        case .confirmHeader: return 30
        case .confirmStickers: return 31
        case .confirmGif: return 32
        case .confirmVoice: return 33
        case .confirmRound: return 34
        case .messageMenuHeader: return 60
        case .menuMessageDetails: return 61
        case .menuRepeatMessage: return 62
        case .menuHideMessage: return 63
        case .menuShareAsPicture: return 64
        case .menuForwardWithoutAuthor: return 65
        case .menuEditHistory: return 66
        case .messageFieldHeader: return 70
        case .fieldAttach: return 71
        case .fieldCommands: return 72
        case .fieldEmoji: return 73
        case .fieldMicrophone: return 74
        case .fieldAutoDelete: return 75
        case .fieldGift: return 76
        case .fieldAiEditor: return 77
        case .messageFieldFooter: return 78
        case .appFontHeader: return 90
        case let .appFontOption(font, _): return 91 + Int32(font.rawValue)
        case .appFontFooter: return 99
        case .avatarCornersHeader: return 100
        case .avatarCornersValue: return 101
        case .avatarCornersSlider: return 102
        case .singleCornerRadius: return 103
        case .avatarCornersFooter: return 104
        }
    }

    static func < (lhs: SolarAppearanceEntry, rhs: SolarAppearanceEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarAppearanceArguments
        switch self {
        case .displayHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ЧИСЛА, ЧАТЫ И ВРЕМЯ"), sectionId: self.section)
        case let .showSeconds(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Показывать секунды во времени сообщений"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showMessageSeconds, $0) })
        case let .disableRounding(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Точные числа вместо 1.2K"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableNumberRounding, $0) })
        case let .unreadChatsFirst(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Непрочитанные чаты вверху списка"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.unreadChatsFirst, $0) })
        case let .hideAllChatsFolder(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрыть папку «Все чаты»"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideAllChatsFolder, $0) })
        case let .rememberLastSeen(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Запоминать, когда люди были в сети"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.rememberLastSeen, $0) })
        case let .unlimitedRecentStickers(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Больше недавних стикеров"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.unlimitedRecentStickers, $0) })
        case let .localFolders(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Локальные папки"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.localFolders, $0) })
        case .displayFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Локальные папки: непрочитанные, непрочитанные со звуком, под моим управлением, группы, каналы и боты. Они есть только на этом устройстве и не попадают в ваш аккаунт.")), sectionId: self.section)

        case .tweaksHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ЛИШНЕЕ В ИНТЕРФЕЙСЕ"), sectionId: self.section)
        case let .hideBirthdays(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать дни рождения"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideBirthdays, $0) })
        case let .hideGiftsUi(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать подарки"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideGiftsUi, $0) })
        case let .hideSimilarChannels(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать похожие каналы"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideSimilarChannels, $0) })
        case let .disableGreetingSticker(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Убрать стикер приветствия"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableGreetingSticker, $0) })
        case let .copyUsernameAsLink(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Копировать имя пользователя как ссылку t.me"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.copyUsernameAsLink, $0) })
        case let .hidePremiumStatuses(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать статусы Premium"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hidePremiumStatuses, $0) })
        case let .disableCustomBackgrounds(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Отключить обои собеседников"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.disableCustomBackgrounds, $0) })
        case let .hideShareButton(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрыть кнопку «Поделиться» сбоку"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideShareButton, $0) })
        case let .simpleReplies(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Простые ответы без цветов"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.simpleReplies, $0) })
        case let .hideChannelBottomButton(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрыть нижнюю кнопку в каналах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideChannelBottomButton, $0) })

        case .reactionsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Скрывать реакции").uppercased(), sectionId: self.section)
        case let .hideReactionsInChannels(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("В каналах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideReactionsInChannels, $0) })
        case let .hideReactionsInGroups(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("В группах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideReactionsInGroups, $0) })
        case let .hideReactionsInPrivateChats(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("В личных чатах"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideReactionsInPrivateChats, $0) })

        case .messagesHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Вид сообщений").uppercased(), sectionId: self.section)
        case let .removeMessageTail(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Убрать хвостик у сообщений"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.removeMessageTail, $0) })

        case .translationHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Кто переводит сообщения").uppercased(), sectionId: self.section)
        case let .translationTelegram(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Telegram", titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setTranslationProvider(.telegram) })
        case let .translationSystem(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Переводчик Apple (iOS 18 и новее)"), titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setTranslationProvider(.system) })
        case let .translationGoogle(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Google", titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setTranslationProvider(.google) })
        case .translationFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Переводчик Apple работает на устройстве. Google получает текст сообщений, которые вы переводите. Если перевести не получилось, это делает Telegram.")), sectionId: self.section)

        case .peerIdHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("ID В ПРОФИЛЕ"), sectionId: self.section)
        case let .peerIdHidden(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрыт"), titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setPeerIdMode(.hidden) })
        case let .peerIdBotApi(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Bot API (-100...)", titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setPeerIdMode(.botApi) })
        case let .peerIdRaw(selected):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Raw ID", titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setPeerIdMode(.rawId) })

        case .chatsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Чаты").uppercased(), sectionId: self.section)
        case let .quickAdminShortcuts(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Быстрые кнопки администратора"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.quickAdminShortcuts, $0) })
        case let .hideNotificationCounters(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрывать счётчики на вкладках папок"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.hideNotificationCounters, $0) })
        case let .onlyAddedStickers(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Только добавленные эмодзи и стикеры"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showOnlyAddedEmojisAndStickers, $0) })
        case .chatsFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Кнопки администратора: недавние действия и список администраторов в меню «Ещё» в профиле ваших групп и каналов.")), sectionId: self.section)

        case .confirmHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("СПРАШИВАТЬ ПЕРЕД ОТПРАВКОЙ"), sectionId: self.section)
        case let .confirmStickers(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Стикеров"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.stickerConfirmation, $0) })
        case let .confirmGif(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("GIF"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.gifConfirmation, $0) })
        case let .confirmVoice(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Голосовых сообщений"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.voiceConfirmation, $0) })
        case let .confirmRound(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Видеосообщений"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.roundConfirmation, $0) })

        case .messageMenuHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Меню сообщения").uppercased(), sectionId: self.section)
        case let .menuMessageDetails(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Детали сообщения"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showMessageDetailsInContextMenu, $0) })
        case let .menuRepeatMessage(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Повторить сообщение"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showRepeatMessageInContextMenu, $0) })
        case let .menuHideMessage(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Скрыть у себя"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showHideMessageInContextMenu, $0) })
        case let .menuShareAsPicture(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Поделиться как картинкой"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showShareAsPictureInContextMenu, $0) })
        case let .menuForwardWithoutAuthor(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("В Избранное без автора"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showForwardWithoutAuthorInContextMenu, $0) })
        case let .menuEditHistory(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("История правок"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showEditHistoryInContextMenu, $0) })

        case .messageFieldHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Кнопки в поле ввода").uppercased(), sectionId: self.section)
        case let .fieldAttach(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Прикрепить"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showAttachButtonInMessageField, $0) })
        case let .fieldCommands(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Команды"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showCommandsButtonInMessageField, $0) })
        case let .fieldEmoji(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Эмодзи"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showEmojiButtonInMessageField, $0) })
        case let .fieldMicrophone(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Голосовое"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showMicrophoneButtonInMessageField, $0) })
        case let .fieldAutoDelete(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Автоудаление"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showAutoDeleteButtonInMessageField, $0) })
        case let .fieldGift(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Подарок"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showGiftButtonInMessageField, $0) })
        case let .fieldAiEditor(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("ИИ-редактор"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.showAiEditorButtonInMessageField, $0) })
        case .messageFieldFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Кнопка ИИ-редактора стоит над кнопкой «Прикрепить» и скрывается вместе с ней.")), sectionId: self.section)

        case .appFontHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Шрифт приложения").uppercased(), sectionId: self.section)
        case let .appFontOption(font, selected):
            let title: String
            switch font {
            case .system:
                title = solarText("По умолчанию")
            case .rounded:
                title = solarText("Округлый")
            case .serif:
                title = solarText("С засечками")
            case .monospaced:
                title = solarText("Моноширинный")
            }
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: title, titleColor: selected ? .accent : .primary, label: selected ? solarText("Активно") : "", labelStyle: selected ? .coloredText(presentationData.theme.list.itemAccentColor) : .text, sectionId: self.section, style: .blocks, disclosureStyle: .none, action: { arguments.setAppFont(font) })
        case .appFontFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("Новый шрифт появится после перезапуска приложения.")), sectionId: self.section)

        case .avatarCornersHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: solarText("Углы аватаров").uppercased(), sectionId: self.section)
        case let .avatarCornersValue(corners):
            let title: String
            if corners <= 0 {
                title = solarText("Квадрат")
            } else if corners >= SolarAvatarShape.circleCorners {
                title = solarText("Круг")
            } else {
                title = "\(corners)"
            }
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: solarAvatarCornersPreviewImage(theme: presentationData.theme, corners: corners), title: title, label: "", sectionId: self.section, style: .blocks, disclosureStyle: .none, action: nil)
        case let .avatarCornersSlider(corners):
            return BubbleSettingsRadiusItem(theme: presentationData.theme, value: max(0, min(SolarAvatarShape.circleCorners, corners)), displayIcons: false, sectionId: self.section, updated: { arguments.setAvatarCorners($0) }, valueCount: SolarAvatarShape.circleCorners + 1, firstValue: 0, valueStep: 1, markPositions: false)
        case let .singleCornerRadius(v):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Одинаковые углы"), value: v, sectionId: self.section, style: .blocks, updated: { arguments.toggle(\.singleCornerRadius, $0) })
        case .avatarCornersFooter:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("У форумов будет такая же форма аватара, как у чатов.") + "\n\n" + solarText("Новая форма аватаров появится после перезапуска приложения.")), sectionId: self.section)
        }
    }
}

public func solarAppearanceController(context: AccountContext) -> ViewController {
    let arguments = SolarAppearanceArguments(
        toggle: { keyPath, next in
            SolarSettingsStore.shared.update { s in s[keyPath: keyPath] = next }
        },
        setPeerIdMode: { mode in
            SolarSettingsStore.shared.update { s in s.peerIdDisplayMode = mode }
        },
        setTranslationProvider: { provider in
            SolarSettingsStore.shared.update { s in s.translationProvider = provider }
        },
        setAppFont: { font in
            SolarSettingsStore.shared.update { s in s.appFont = font }
        },
        setAvatarCorners: { corners in
            SolarSettingsStore.shared.update { s in s.avatarCorners = corners }
        }
    )

    let signal = combineLatest(queue: .mainQueue(),
        context.sharedContext.presentationData,
        SolarSettingsStore.shared.signal
    )
    |> deliverOnMainQueue
    |> map { presentationData, settings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        var updatedPresentationData = presentationData
        updatedPresentationData = updatedPresentationData.withUpdated(theme: updatedPresentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        let entries: [SolarAppearanceEntry] = [
            .displayHeader,
            .showSeconds(settings.showMessageSeconds),
            .disableRounding(settings.disableNumberRounding),
            .unreadChatsFirst(settings.unreadChatsFirst),
            .hideAllChatsFolder(settings.hideAllChatsFolder),
            .rememberLastSeen(settings.rememberLastSeen),
            .unlimitedRecentStickers(settings.unlimitedRecentStickers),
            .localFolders(settings.localFolders),
            .displayFooter,
            .tweaksHeader,
            .hideBirthdays(settings.hideBirthdays),
            .hideGiftsUi(settings.hideGiftsUi),
            .hideSimilarChannels(settings.hideSimilarChannels),
            .disableGreetingSticker(settings.disableGreetingSticker),
            .copyUsernameAsLink(settings.copyUsernameAsLink),
            .hidePremiumStatuses(settings.hidePremiumStatuses),
            .disableCustomBackgrounds(settings.disableCustomBackgrounds),
            .hideShareButton(settings.hideShareButton),
            .simpleReplies(settings.simpleReplies),
            .hideChannelBottomButton(settings.hideChannelBottomButton),
            .peerIdHeader,
            .peerIdHidden(settings.peerIdDisplayMode == .hidden),
            .peerIdBotApi(settings.peerIdDisplayMode == .botApi),
            .peerIdRaw(settings.peerIdDisplayMode == .rawId),
            .chatsHeader,
            .quickAdminShortcuts(settings.quickAdminShortcuts),
            .hideNotificationCounters(settings.hideNotificationCounters),
            .onlyAddedStickers(settings.showOnlyAddedEmojisAndStickers),
            .chatsFooter,
            .confirmHeader,
            .confirmStickers(settings.stickerConfirmation),
            .confirmGif(settings.gifConfirmation),
            .confirmVoice(settings.voiceConfirmation),
            .confirmRound(settings.roundConfirmation),
            .reactionsHeader,
            .hideReactionsInChannels(settings.hideReactionsInChannels),
            .hideReactionsInGroups(settings.hideReactionsInGroups),
            .hideReactionsInPrivateChats(settings.hideReactionsInPrivateChats),
            .messagesHeader,
            .removeMessageTail(settings.removeMessageTail),
            .translationHeader,
            .translationTelegram(settings.translationProvider == .telegram),
            .translationSystem(settings.translationProvider == .system),
            .translationGoogle(settings.translationProvider == .google),
            .translationFooter,
            .messageMenuHeader,
            .menuMessageDetails(settings.showMessageDetailsInContextMenu),
            .menuRepeatMessage(settings.showRepeatMessageInContextMenu),
            .menuHideMessage(settings.showHideMessageInContextMenu),
            .menuShareAsPicture(settings.showShareAsPictureInContextMenu),
            .menuForwardWithoutAuthor(settings.showForwardWithoutAuthorInContextMenu),
            .menuEditHistory(settings.showEditHistoryInContextMenu),
            .messageFieldHeader,
            .fieldAttach(settings.showAttachButtonInMessageField),
            .fieldCommands(settings.showCommandsButtonInMessageField),
            .fieldEmoji(settings.showEmojiButtonInMessageField),
            .fieldMicrophone(settings.showMicrophoneButtonInMessageField),
            .fieldAutoDelete(settings.showAutoDeleteButtonInMessageField),
            .fieldGift(settings.showGiftButtonInMessageField),
            .fieldAiEditor(settings.showAiEditorButtonInMessageField),
            .messageFieldFooter,
            .appFontHeader,
            .appFontOption(.system, settings.appFont == .system),
            .appFontOption(.rounded, settings.appFont == .rounded),
            .appFontOption(.serif, settings.appFont == .serif),
            .appFontOption(.monospaced, settings.appFont == .monospaced),
            .appFontFooter,
            .avatarCornersHeader,
            .avatarCornersValue(settings.avatarCorners),
            .avatarCornersSlider(settings.avatarCorners),
            .singleCornerRadius(settings.singleCornerRadius),
            .avatarCornersFooter
        ]

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text(solarText("Интерфейс")),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks, animateChanges: true), arguments)
        )
    }

    return ItemListController(context: context, state: signal)
}
