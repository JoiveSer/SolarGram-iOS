import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import PresentationDataUtils
import AccountContext

/// Every project whose code or ideas SolarGram uses. Anything new that gets ported belongs here and in README.md.
private struct SolarCredit: Equatable {
    let name: String
    let url: String
    let details: String
}

private func solarCredits() -> [SolarCredit] {
    return [
        SolarCredit(name: "Telegram for iOS", url: "https://github.com/TelegramMessenger/Telegram-iOS", details: solarText("Основа приложения: официальный клиент Telegram.")),
        SolarCredit(name: "AyuGram", url: "https://github.com/AyuGram/AyuGramDesktop", details: solarText("Режим призрака, сохранение удалённых сообщений и правок, исчезающие медиа, даты прочтения, Regex-фильтры, режим стримера, подтверждения отправки.")),
        SolarCredit(name: "Partisan Telegram / Vartagram", url: "https://github.com/wrwrabbit/tdesktop", details: solarText("Экстренный PIN-код и скрытые чаты.")),
        SolarCredit(name: "SereinGram", url: "https://github.com/eltavine/SereinGram", details: solarText("Очистка ссылок от трекеров, маскировка в режиме стримера, пробелы между иероглифами и латиницей.")),
        SolarCredit(name: "Ghostgram", url: "https://github.com/ichmagmaus111/GhostgramPC", details: solarText("Вечный онлайн, пересылка без автора, Anti-Caps.")),
        SolarCredit(name: "LuxuryGram", url: "https://github.com/GofMan5/LuxuryGram", details: solarText("Звонки через серверы Telegram, подтверждение звонков, повтор сообщения.")),
        SolarCredit(name: "Kotatogram", url: "https://github.com/kotatogram/kotatogram-desktop", details: solarText("Автозамены в тексте.")),
        SolarCredit(name: "Forkgram", url: "https://github.com/crazypeace/forkgram-tdesktop", details: solarText("Удаление у всех по умолчанию.")),
        SolarCredit(name: "entinyGram / Donutgram", url: "https://github.com/entaytion/entinyGram", details: solarText("Журнал присутствия контактов.")),
        SolarCredit(name: "Novagram / Nagram", url: "https://github.com/confeden/Novagram", details: solarText("Удаление метаданных из фото, копирование в защищённых чатах.")),
        SolarCredit(name: "64Gram / NFGram", url: "https://github.com/TDesktop-x64/tdesktop", details: solarText("Точные счётчики, автор набора стикеров в подробностях сообщения, скрытие дней рождения, подарков и похожих каналов.")),
        SolarCredit(name: "Regram", url: "https://github.com/RegramDev/Regram", details: solarText("Ограничение времени работы Regex-фильтров.")),
        SolarCredit(name: "decoder-dev/Telegram-iOS", url: "https://github.com/decoder-dev/Telegram-iOS", details: solarText("Защита от отправки кода входа."))
    ]
}

private final class SolarCreditsArguments {
    let openUrl: (String) -> Void

    init(openUrl: @escaping (String) -> Void) {
        self.openUrl = openUrl
    }
}

private enum SolarCreditsEntry: ItemListNodeEntry {
    case sourceCode(String)
    case sourceCodeInfo
    case credit(Int32, SolarCredit)
    case creditInfo(Int32, SolarCredit)

    var section: ItemListSectionId {
        switch self {
        case .sourceCode, .sourceCodeInfo:
            return 0
        case let .credit(index, _), let .creditInfo(index, _):
            return index + 1
        }
    }

    var stableId: Int32 {
        switch self {
        case .sourceCode: return 0
        case .sourceCodeInfo: return 1
        case let .credit(index, _): return 2 + index * 2
        case let .creditInfo(index, _): return 3 + index * 2
        }
    }

    static func < (lhs: SolarCreditsEntry, rhs: SolarCreditsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! SolarCreditsArguments
        switch self {
        case let .sourceCode(url):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: solarText("Исходный код SolarGram"), label: "GitHub", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openUrl(url) })
        case .sourceCodeInfo:
            return ItemListTextItem(presentationData: presentationData, text: .plain(solarText("SolarGram — неофициальный клиент. Он построен на официальном коде Telegram и на работе авторов открытых клиентов ниже. Спасибо им.")), sectionId: self.section)
        case let .credit(_, credit):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: credit.name, label: "", labelStyle: .detailText, sectionId: self.section, style: .blocks, disclosureStyle: .arrow, action: { arguments.openUrl(credit.url) })
        case let .creditInfo(_, credit):
            return ItemListTextItem(presentationData: presentationData, text: .plain(credit.details), sectionId: self.section)
        }
    }
}

public func solarCreditsController(context: AccountContext) -> ViewController {
    let arguments = SolarCreditsArguments(openUrl: { url in
        context.sharedContext.openExternalUrl(context: context, urlContext: .generic, url: url, forceExternal: true, presentationData: context.sharedContext.currentPresentationData.with { $0 }, navigationController: nil, dismissInput: {})
    })

    let signal = context.sharedContext.presentationData
    |> deliverOnMainQueue
    |> map { presentationData -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let updatedPresentationData = presentationData.withUpdated(theme: presentationData.theme.withModalBlocksBackground())
        let itemListPresentationData = ItemListPresentationData(updatedPresentationData)

        var entries: [SolarCreditsEntry] = [
            .sourceCode("https://github.com/JoiveSer/SolarGram-iOS"),
            .sourceCodeInfo
        ]
        for (index, credit) in solarCredits().enumerated() {
            entries.append(.credit(Int32(index), credit))
            entries.append(.creditInfo(Int32(index), credit))
        }

        return (
            ItemListControllerState(
                presentationData: itemListPresentationData,
                title: .text(solarText("Благодарности")),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: updatedPresentationData.strings.Common_Back)
            ),
            (ItemListNodeState(presentationData: itemListPresentationData, entries: entries, style: .blocks), arguments)
        )
    }

    return ItemListController(context: context, state: signal)
}
