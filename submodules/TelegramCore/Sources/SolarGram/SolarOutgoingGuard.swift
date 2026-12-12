import Foundation
import Postbox
import SwiftSignalKit

/// A message that was held back because it contains a recent Telegram login code.
public struct SolarBlockedCodeMessage {
    public let accountPeerId: PeerId
    public let peerId: PeerId
    public let message: EnqueueMessage
    public let code: String
}

/// Filters applied to outgoing text, and to text on display. The same rules as `outgoing_guard.cpp` on Desktop.
public final class SolarOutgoingGuard: @unchecked Sendable {
    public static let shared = SolarOutgoingGuard()

    private struct ObservedCode {
        let code: String
        var receivedAt: TimeInterval
    }

    private struct TextEdit {
        let range: NSRange
        let replacement: String

        var delta: Int {
            return (self.replacement as NSString).length - self.range.length
        }
    }

    private static let codeLifetime: TimeInterval = 15.0 * 60.0
    private static let maxTrackedCodes = 12
    private static let approvalLifetime: TimeInterval = 15.0

    private static let trackingParams: Set<String> = [
        "fbclid", "gclid", "dclid", "msclkid", "twclid", "yclid", "ysclid",
        "mc_cid", "mc_eid", "igshid", "ref_src", "si", "mkt_tok"
    ]

    private static let replacements: [String: String] = [
        ":shrug:": "¯\\_(ツ)_/¯",
        ":lenny:": "( ͡° ͜ʖ ͡°)",
        ":tableflip:": "(╯°□°)╯︵ ┻━┻",
        ":unflip:": "┬─┬ ノ( ゜-゜ノ)",
        ":disapprove:": "ಠ_ಠ",
        ":check:": "✓",
        ":cross:": "✗",
        ":tm:": "™",
        "<-->": "↔",
        "-->": "→",
        "<--": "←",
        "!=": "≠"
    ]

    private static let loginCodeWords = ["code", "код", "login", "вход", "password", "código", "codigo", "codice", "kod"]

    private static let urlRegex = try? NSRegularExpression(pattern: "https?://[^\\s<>\"'\\)\\]]+", options: [.caseInsensitive])
    private static let codeSpanRegex = try? NSRegularExpression(pattern: "`[^`]*`", options: [])
    private static let replacementRegex = try? NSRegularExpression(pattern: ":shrug:|:lenny:|:tableflip:|:unflip:|:disapprove:|:check:|:cross:|:tm:|<-->|-->|<--|!=", options: [])
    private static let loginCodeRegex = try? NSRegularExpression(pattern: "(?<!\\d)\\d{5}(?!\\d)", options: [])
    private static let zalgoRegex = try? NSRegularExpression(pattern: "\\p{Mn}{3,}|[\\u202A-\\u202E\\u2066-\\u2069\\u200E\\u200F\\u061C]", options: [])
    private static let disclaimerRegex = try? NSRegularExpression(
        pattern: "(?:^|\\n+)[ \\t]*(?:18\\+[ \\t]+)?ДАННОЕ[ \\t]+СООБЩЕНИЕ[ \\t]*\\([ \\t]*МАТЕРИАЛ[ \\t]*\\)[ \\t]+СОЗДАНО[ \\t]+И[ \\t]*(?:\\([ \\t]*ИЛИ[ \\t]*\\)[ \\t]*)?РАСПРОСТРАНЕНО[^\\n]{0,480}?ИНОСТРАННОГО[ \\t]+АГЕНТА\\.?[ \\t]*(?=\\n|$)",
        options: [.caseInsensitive]
    )

    private let lock = NSLock()
    private var recentLoginCodes: [ObservedCode] = []
    private var approvedUntil: TimeInterval = 0.0
    private let blockedMessagePipe = ValuePipe<SolarBlockedCodeMessage>()

    public init() {}

    // MARK: - Login code guard

    public var blockedMessages: Signal<SolarBlockedCodeMessage, NoError> {
        return self.blockedMessagePipe.signal()
    }

    func reportBlockedMessage(_ message: SolarBlockedCodeMessage) {
        self.blockedMessagePipe.putNext(message)
    }

    public func observeIncomingServiceMessage(_ text: String) {
        let lower = text.lowercased()
        guard Self.loginCodeWords.contains(where: { lower.contains($0) }), let regex = Self.loginCodeRegex else {
            return
        }
        let string = text as NSString
        let codes = regex.matches(in: text, options: [], range: NSRange(location: 0, length: string.length)).map { string.substring(with: $0.range) }
        let now = Date.timeIntervalSinceReferenceDate

        self.lock.lock()
        self.pruneExpiredCodesLocked(now: now)
        for code in codes {
            if let index = self.recentLoginCodes.firstIndex(where: { $0.code == code }) {
                self.recentLoginCodes[index].receivedAt = now
            } else {
                if self.recentLoginCodes.count >= Self.maxTrackedCodes {
                    self.recentLoginCodes.removeFirst()
                }
                self.recentLoginCodes.append(ObservedCode(code: code, receivedAt: now))
            }
        }
        self.lock.unlock()
    }

    public func findLeakedLoginCode(in text: String) -> String? {
        let now = Date.timeIntervalSinceReferenceDate
        self.lock.lock()
        self.pruneExpiredCodesLocked(now: now)
        let codes = self.recentLoginCodes.map(\.code)
        let isApproved = now < self.approvedUntil
        self.lock.unlock()

        if isApproved || codes.isEmpty {
            return nil
        }

        // "1 2 3-4.5" gives the code away just as well.
        var digitsOnly = ""
        for scalar in text.unicodeScalars {
            if scalar.value >= 0x30 && scalar.value <= 0x39 {
                digitsOnly.unicodeScalars.append(scalar)
            } else if scalar != " " && scalar != "-" && scalar != "." && scalar != "_" {
                digitsOnly.append(" ")
            }
        }
        for code in codes {
            guard let regex = try? NSRegularExpression(pattern: "(?<!\\d)\(code)(?!\\d)", options: []) else {
                continue
            }
            for candidate in [text, digitsOnly] {
                if regex.firstMatch(in: candidate, options: [], range: NSRange(location: 0, length: (candidate as NSString).length)) != nil {
                    return code
                }
            }
        }
        return nil
    }

    public func approveCodeLeakOnce() {
        self.lock.lock()
        self.approvedUntil = Date.timeIntervalSinceReferenceDate + Self.approvalLifetime
        self.lock.unlock()
    }

    private func pruneExpiredCodesLocked(now: TimeInterval) {
        self.recentLoginCodes.removeAll { now - $0.receivedAt > Self.codeLifetime }
    }

    // MARK: - Outgoing text

    public static func processOutgoingText(_ text: String, entities: [MessageTextEntity], settings: SolarSettings) -> (text: String, entities: [MessageTextEntity]) {
        var result = (text: text, entities: entities)
        if settings.stripTrackingOnSend {
            result = self.stripTrackingParams(result.text, entities: result.entities)
        }
        if settings.antiCapsEnabled {
            result.text = self.applyAntiCaps(result.text, entities: result.entities)
        }
        if settings.textReplacementsEnabled {
            result = self.applyTextReplacements(result.text, entities: result.entities, custom: settings.customTextReplacements)
        }
        if settings.panguSpacingEnabled {
            result = self.applyPanguSpacing(result.text, entities: result.entities)
        }
        return result
    }

    /// Rebuilding the URL with `URLComponents` would re-encode it, so the query is edited as text.
    public static func stripTrackingUrl(_ url: String) -> String {
        guard let queryStart = url.firstIndex(of: "?") else {
            return url
        }
        let afterQuestion = url.index(after: queryStart)
        let queryEnd = url[afterQuestion...].firstIndex(of: "#") ?? url.endIndex
        var kept: [Substring] = []
        var isChanged = false
        for part in url[afterQuestion ..< queryEnd].split(separator: "&", omittingEmptySubsequences: false) {
            let key = part.prefix(while: { $0 != "=" })
            let name = (String(key).removingPercentEncoding ?? String(key)).lowercased()
            if name == "signature" || name == "sig" || name.hasPrefix("x-amz-") || name.hasPrefix("x-goog-") {
                // Removing anything would break the signature.
                return url
            }
            if name.hasPrefix("utm_") || self.trackingParams.contains(name) {
                isChanged = true
            } else if !part.isEmpty {
                kept.append(part)
            }
        }
        if !isChanged {
            return url
        }
        let query = kept.isEmpty ? "" : "?" + kept.joined(separator: "&")
        return String(url[..<queryStart]) + query + String(url[queryEnd...])
    }

    private static func stripTrackingParams(_ text: String, entities: [MessageTextEntity]) -> (text: String, entities: [MessageTextEntity]) {
        let cleanedEntities = entities.map { entity -> MessageTextEntity in
            if case let .TextUrl(url) = entity.type, url.lowercased().hasPrefix("http") {
                return MessageTextEntity(range: entity.range, type: .TextUrl(url: self.stripTrackingUrl(url)))
            }
            return entity
        }
        let string = text as NSString
        var edits: [TextEdit] = []
        for range in self.urlRanges(in: text) {
            let url = string.substring(with: range)
            let cleaned = self.stripTrackingUrl(url)
            if cleaned != url {
                edits.append(TextEdit(range: range, replacement: cleaned))
            }
        }
        return self.applyEdits(edits, text: text, entities: cleanedEntities)
    }

    private static func applyAntiCaps(_ text: String, entities: [MessageTextEntity]) -> String {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("/") {
            return text
        }
        let protected = self.protectedOffsets(text: text, entities: entities)

        var letterCount = 0
        var uppercaseCount = 0
        var offset = 0
        for character in text {
            if character.isLetter && !protected.contains(offset) {
                letterCount += 1
                if character.isUppercase {
                    uppercaseCount += 1
                }
            }
            offset += character.utf16.count
        }
        if letterCount < 4 || uppercaseCount * 100 < letterCount * 75 {
            return text
        }

        var result = ""
        var isSentenceStart = true
        offset = 0
        for character in text {
            let length = character.utf16.count
            if character.isLetter && !protected.contains(offset) {
                let mapped = isSentenceStart ? character.uppercased() : character.lowercased()
                // Entities are stored as UTF-16 offsets, so the length has to stay.
                result += mapped.utf16.count == length ? mapped : String(character)
                isSentenceStart = false
            } else {
                if character == "." || character == "!" || character == "?" || character == "\n" {
                    isSentenceStart = true
                }
                result.append(character)
            }
            offset += length
        }
        return result
    }

    private static func applyTextReplacements(_ text: String, entities: [MessageTextEntity], custom: [SolarTextReplacement]) -> (text: String, entities: [MessageTextEntity]) {
        var result = (text: text, entities: entities)

        for rule in custom where !rule.pattern.isEmpty {
            let string = result.text as NSString
            let protected = self.protectedOffsets(text: result.text, entities: result.entities)
            var edits: [TextEdit] = []
            var location = 0
            while location < string.length {
                let range = string.range(of: rule.pattern, options: [], range: NSRange(location: location, length: string.length - location))
                if range.location == NSNotFound || range.length == 0 {
                    break
                }
                if !protected.contains(range.location) {
                    edits.append(TextEdit(range: range, replacement: rule.replacement))
                }
                location = NSMaxRange(range)
            }
            result = self.applyEdits(edits, text: result.text, entities: result.entities)
        }

        if let regex = self.replacementRegex {
            let string = result.text as NSString
            let protected = self.protectedOffsets(text: result.text, entities: result.entities)
            var edits: [TextEdit] = []
            for match in regex.matches(in: result.text, options: [], range: NSRange(location: 0, length: string.length)) {
                if !protected.contains(match.range.location), let replacement = self.replacements[string.substring(with: match.range)] {
                    edits.append(TextEdit(range: match.range, replacement: replacement))
                }
            }
            result = self.applyEdits(edits, text: result.text, entities: result.entities)
        }
        return result
    }

    private static func applyPanguSpacing(_ text: String, entities: [MessageTextEntity]) -> (text: String, entities: [MessageTextEntity]) {
        let protected = self.protectedOffsets(text: text, entities: entities)
        var edits: [TextEdit] = []
        var isPreviousHan = false
        var isPreviousLatin = false
        var offset = 0
        for scalar in text.unicodeScalars {
            let isHan = scalar.properties.isIdeographic
            let isLatin = (scalar.value >= 0x30 && scalar.value <= 0x39)
                || (scalar.value >= 0x41 && scalar.value <= 0x5A)
                || (scalar.value >= 0x61 && scalar.value <= 0x7A)
            if ((isPreviousHan && isLatin) || (isPreviousLatin && isHan)) && !protected.contains(offset) {
                edits.append(TextEdit(range: NSRange(location: offset, length: 0), replacement: " "))
            }
            isPreviousHan = isHan
            isPreviousLatin = isLatin
            offset += scalar.utf16.count
        }
        return self.applyEdits(edits, text: text, entities: entities)
    }

    // MARK: - Displayed text

    /// Hides Zalgo and statutory disclaimers. Every hidden unit becomes a word joiner, so the length stays the same and
    /// entities, quotes and selections keep pointing at the right place.
    public static func displayText(_ text: String, settings: SolarSettings) -> String {
        if text.isEmpty || !(settings.filterZalgo || settings.stripForeignAgentDisclaimer) {
            return text
        }
        var ranges: [NSRange] = []
        let string = text as NSString
        let fullRange = NSRange(location: 0, length: string.length)
        if settings.filterZalgo, let regex = self.zalgoRegex {
            ranges.append(contentsOf: regex.matches(in: text, options: [], range: fullRange).map(\.range))
        }
        if settings.stripForeignAgentDisclaimer, string.length >= 32, let regex = self.disclaimerRegex {
            for match in regex.matches(in: text, options: [], range: fullRange) {
                var range = match.range
                if range.location == 0 {
                    while NSMaxRange(range) < string.length, let scalar = Unicode.Scalar(string.character(at: NSMaxRange(range))), CharacterSet.whitespacesAndNewlines.contains(scalar) {
                        range.length += 1
                    }
                }
                ranges.append(range)
            }
        }
        if ranges.isEmpty {
            return text
        }
        let result = NSMutableString(string: string)
        for range in ranges {
            result.replaceCharacters(in: range, with: String(repeating: "\u{2060}", count: range.length))
        }
        return result as String
    }

    public static func displayName(_ name: String) -> String {
        guard SolarSettingsStore.shared.isZalgoFilterEnabled, let regex = self.zalgoRegex else {
            return name
        }
        return regex.stringByReplacingMatches(in: name, options: [], range: NSRange(location: 0, length: (name as NSString).length), withTemplate: "")
    }

    // MARK: - Helpers

    private static func urlRanges(in text: String) -> [NSRange] {
        guard let regex = self.urlRegex else {
            return []
        }
        let string = text as NSString
        return regex.matches(in: text, options: [], range: NSRange(location: 0, length: string.length)).map { match -> NSRange in
            var range = match.range
            while range.length > 0, let scalar = Unicode.Scalar(string.character(at: NSMaxRange(range) - 1)), ".,;!?".unicodeScalars.contains(scalar) {
                range.length -= 1
            }
            return range
        }
    }

    /// UTF-16 offsets that must be sent exactly as typed: code, links, mentions and the like.
    private static func protectedOffsets(text: String, entities: [MessageTextEntity]) -> IndexSet {
        var result = IndexSet()
        for range in self.urlRanges(in: text) where range.length > 0 {
            result.insert(integersIn: range.location ..< NSMaxRange(range))
        }
        if let regex = self.codeSpanRegex {
            for match in regex.matches(in: text, options: [], range: NSRange(location: 0, length: (text as NSString).length)) {
                result.insert(integersIn: match.range.location ..< NSMaxRange(match.range))
            }
        }
        for entity in entities where !entity.range.isEmpty {
            switch entity.type {
            case .Code, .Pre, .Url, .Email, .Mention, .Hashtag, .BotCommand, .CustomEmoji:
                result.insert(integersIn: entity.range)
            default:
                break
            }
        }
        return result
    }

    /// `edits` are sorted and do not overlap.
    private static func applyEdits(_ edits: [TextEdit], text: String, entities: [MessageTextEntity]) -> (text: String, entities: [MessageTextEntity]) {
        if edits.isEmpty {
            return (text, entities)
        }
        let result = NSMutableString(string: text)
        for edit in edits.reversed() {
            result.replaceCharacters(in: edit.range, with: edit.replacement)
        }
        func adjusted(_ position: Int) -> Int {
            var shift = 0
            for edit in edits {
                if position >= NSMaxRange(edit.range) {
                    shift += edit.delta
                } else if position > edit.range.location {
                    let relative = position - edit.range.location
                    shift += min(relative, edit.range.length + edit.delta) - relative
                }
            }
            return position + shift
        }
        let updatedEntities = entities.compactMap { entity -> MessageTextEntity? in
            let lowerBound = max(0, min(adjusted(entity.range.lowerBound), result.length))
            let upperBound = max(lowerBound, min(adjusted(entity.range.upperBound), result.length))
            if lowerBound == upperBound {
                return nil
            }
            return MessageTextEntity(range: lowerBound ..< upperBound, type: entity.type)
        }
        return (result as String, updatedEntities)
    }
}
