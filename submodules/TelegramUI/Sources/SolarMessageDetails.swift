import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import TelegramStringFormatting
import AccountContext
import ContextUI
import AppBundle
import UndoUI
import ChatControllerInteraction

private struct SolarMessageDetail {
    let title: String
    let value: String
}

/// What is known about a message, in groups: the post's counters, the message itself, its media. Empty groups are left out.
private func solarMessageDetailGroups(context: AccountContext, presentationData: PresentationData, message: EngineRawMessage) -> [[SolarMessageDetail]] {
    let dateFormatter = DateFormatter()
    dateFormatter.dateFormat = "dd.MM.yyyy HH:mm:ss"
    let formatDate: (Int32) -> String = { timestamp in
        return dateFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(timestamp)))
    }

    var counters: [SolarMessageDetail] = []
    var editDate: Int32?
    for attribute in message.attributes {
        if let attribute = attribute as? ViewCountMessageAttribute, attribute.count > 0 {
            counters.append(SolarMessageDetail(title: solarText("Просмотры"), value: "\(attribute.count)"))
        } else if let attribute = attribute as? ForwardCountMessageAttribute, attribute.count > 0 {
            counters.append(SolarMessageDetail(title: solarText("Репосты"), value: "\(attribute.count)"))
        } else if let attribute = attribute as? EditedMessageAttribute, !attribute.isHidden {
            editDate = attribute.date
        }
    }

    var main: [SolarMessageDetail] = []
    main.append(SolarMessageDetail(title: "ID", value: "\(message.id.id)"))
    main.append(SolarMessageDetail(title: solarText("ID чата"), value: solarMessageDetailsPeerId(context: context, peerId: message.id.peerId)))
    if let author = message.author {
        main.append(SolarMessageDetail(title: solarText("ID отправителя"), value: solarMessageDetailsPeerId(context: context, peerId: author.id)))
    }
    main.append(SolarMessageDetail(title: solarText("Дата"), value: formatDate(message.timestamp)))
    if let editDate {
        main.append(SolarMessageDetail(title: solarText("Дата изменения"), value: formatDate(editDate)))
    }
    if let forwardInfo = message.forwardInfo, forwardInfo.psaType == nil {
        main.append(SolarMessageDetail(title: solarText("Дата оригинала"), value: formatDate(forwardInfo.date)))
    }
    if !message.flags.contains(.Incoming) {
        let readMarks = SolarReadMarkStore.shared
        if let date = readMarks.historyReadDate(accountPeerId: context.account.peerId, messageId: message.id) {
            main.append(SolarMessageDetail(title: solarText("Прочитано"), value: formatDate(date)))
        }
        if let date = readMarks.contentsReadDate(accountPeerId: context.account.peerId, messageId: message.id) {
            main.append(SolarMessageDetail(title: solarText("Просмотрено / прослушано"), value: formatDate(date)))
        }
    }

    var mediaDetails: [SolarMessageDetail] = []
    if let file = solarMessageDetailsFile(message.effectiveMedia) {
        if let size = file.size, size > 0 {
            mediaDetails.append(SolarMessageDetail(title: solarText("Размер файла"), value: dataSizeString(size, formatting: DataSizeStringFormatting(presentationData: presentationData))))
        }
        if !file.mimeType.isEmpty {
            mediaDetails.append(SolarMessageDetail(title: solarText("Тип MIME"), value: file.mimeType))
        }
        if let fileName = file.fileName, !fileName.isEmpty {
            mediaDetails.append(SolarMessageDetail(title: solarText("Имя файла"), value: fileName))
        }
        if let dimensions = file.dimensions, dimensions.width > 0, dimensions.height > 0 {
            mediaDetails.append(SolarMessageDetail(title: solarText("Разрешение"), value: "\(dimensions.width)x\(dimensions.height)"))
        }
        if let datacenter = solarDatacenterName(resource: file.resource) {
            mediaDetails.append(SolarMessageDetail(title: solarText("Дата-центр"), value: datacenter))
        }
        if let ownerId = solarStickerPackOwnerId(file: file) {
            mediaDetails.append(SolarMessageDetail(title: solarText("Автор набора"), value: "ID \(ownerId)"))
        }
    } else if let image = solarMessageDetailsImage(message.effectiveMedia), let representation = largestImageRepresentation(image.representations) {
        if let size = representation.resource.size, size > 0 {
            mediaDetails.append(SolarMessageDetail(title: solarText("Размер файла"), value: dataSizeString(size, formatting: DataSizeStringFormatting(presentationData: presentationData))))
        }
        mediaDetails.append(SolarMessageDetail(title: solarText("Тип MIME"), value: "image/jpeg"))
        if representation.dimensions.width > 0 && representation.dimensions.height > 0 {
            mediaDetails.append(SolarMessageDetail(title: solarText("Разрешение"), value: "\(representation.dimensions.width)x\(representation.dimensions.height)"))
        }
        if let datacenter = solarDatacenterName(resource: representation.resource) {
            mediaDetails.append(SolarMessageDetail(title: solarText("Дата-центр"), value: datacenter))
        }
    }

    return [counters, main, mediaDetails].filter { !$0.isEmpty }
}

/// In the format chosen for profiles. Profiles can hide the id, the details always have it.
private func solarMessageDetailsPeerId(context: AccountContext, peerId: EnginePeer.Id) -> String {
    let text = context.engine.peers.solarFormatPeerIdText(peerId: peerId)
    return text.isEmpty ? "\(peerId.id._internalGetInt64Value())" : text
}

/// The message's own file, or the one of its link preview.
private func solarMessageDetailsFile(_ media: [EngineRawMedia]) -> TelegramMediaFile? {
    for item in media {
        if let file = item as? TelegramMediaFile {
            return file
        } else if let webpage = item as? TelegramMediaWebpage, case let .Loaded(content) = webpage.content, let file = content.file {
            return file
        }
    }
    return nil
}

private func solarMessageDetailsImage(_ media: [EngineRawMedia]) -> TelegramMediaImage? {
    for item in media {
        if let image = item as? TelegramMediaImage {
            return image
        } else if let webpage = item as? TelegramMediaWebpage, case let .Loaded(content) = webpage.content, let image = content.image {
            return image
        }
    }
    return nil
}

private func solarDatacenterName(resource: TelegramMediaResource) -> String? {
    guard let cloudResource = resource as? TelegramMultipartFetchableResource, cloudResource.datacenterId > 0 else {
        return nil
    }
    let location: String
    switch cloudResource.datacenterId {
    case 1, 3:
        location = "Miami FL, USA"
    case 2, 4:
        location = "Amsterdam, NL"
    case 5:
        location = "Singapore, SG"
    default:
        return "DC\(cloudResource.datacenterId)"
    }
    return "DC\(cloudResource.datacenterId), \(location)"
}

/// The id of a sticker or emoji pack contains the id of the account that made it (found by the TDesktop-x64 project).
private func solarStickerPackOwnerId(file: TelegramMediaFile) -> UInt64? {
    for attribute in file.attributes {
        var reference: StickerPackReference?
        if case let .Sticker(_, packReference, _) = attribute {
            reference = packReference
        } else if case let .CustomEmoji(_, _, _, packReference) = attribute {
            reference = packReference
        }
        if case let .id(id, _) = reference {
            let packId = UInt64(bitPattern: id)
            var ownerId = packId >> 32
            if (packId >> 16) & 0xff == 0x3f {
                ownerId |= 0x80000000
            }
            if (packId >> 24) & 0xff != 0 {
                ownerId += 0x100000000
            }
            return ownerId == 0 ? nil : ownerId
        }
    }
    return nil
}

/// The second level of the message menu: one row for each detail, a tap copies its value.
func solarMessageDetailsMenuItems(context: AccountContext, message: EngineRawMessage, controllerInteraction: ChatControllerInteraction) -> [ContextMenuItem] {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    let groups = solarMessageDetailGroups(context: context, presentationData: presentationData, message: message)

    let copy: (ContextControllerProtocol?, String) -> Void = { [weak controllerInteraction] controller, text in
        controller?.dismiss(completion: {
            UIPasteboard.general.string = text
            controllerInteraction?.displayUndo(.copy(text: solarText("Скопировано")))
        })
    }

    var items: [ContextMenuItem] = []
    items.append(.action(ContextMenuActionItem(text: presentationData.strings.Common_Back, icon: { theme in
        return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Back"), color: theme.actionSheet.primaryTextColor)
    }, iconPosition: .left, action: { c, _ in
        c?.popItems()
    })))

    for group in groups {
        items.append(.separator)
        for detail in group {
            items.append(.action(ContextMenuActionItem(text: detail.title, textLayout: .secondLineWithAttributedValue(NSAttributedString(string: detail.value)), icon: { _ in
                return nil
            }, action: { c, _ in
                copy(c, detail.value)
            })))
        }
    }

    if message.isCopyProtected() {
        items.append(.separator)
        let noAction: ((ContextMenuActionItem.Action) -> Void)? = nil
        items.append(.action(ContextMenuActionItem(text: solarText("Пересылка запрещена"), textLayout: .multiline, textFont: .small, icon: { _ in
            return nil
        }, action: noAction)))
    }

    items.append(.separator)
    let fullText = groups.map { group -> String in
        return group.map { "\($0.title): \($0.value)" }.joined(separator: "\n")
    }.joined(separator: "\n\n")
    items.append(.action(ContextMenuActionItem(text: solarText("Копировать всё"), icon: { theme in
        return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Copy"), color: theme.actionSheet.primaryTextColor)
    }, action: { c, _ in
        copy(c, fullText)
    })))
    return items
}
