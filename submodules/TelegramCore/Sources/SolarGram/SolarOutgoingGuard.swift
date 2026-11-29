import Foundation

public final class SolarOutgoingGuard: @unchecked Sendable {
    public static let shared = SolarOutgoingGuard()

    private struct ObservedCode {
        let code: String
        let receivedAt: TimeInterval
    }

    private static let trackingParams: Set<String> = [
        "utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content",
        "utm_id", "fbclid", "gclid", "dclid", "msclkid", "yclid", "mc_cid",
        "mc_eid", "_hsenc", "_hsmi", "igshid", "si", "ref_src", "ref_url",
        "spm", "from", "Feature"
    ]

    private static let preserveSignedParams: Set<String> = [
        "x-amz-algorithm", "x-amz-credential", "x-amz-date", "x-amz-expires",
        "x-amz-signedheaders", "x-amz-signature", "sig", "signature", "token", "hash"
    ]

    private static let replacements: [(String, String)] = [
        (":shrug:", "¯\\_(ツ)_/¯"),
        (":lenny:", "( ͡° ͜ʖ ͡°)"),
        (":tableflip:", "(╯°□°）╯︵ ┻━┻"),
        (":unflip:", "┬─┬ノ( º _ ºノ)"),
        (":check:", "✓"),
        (":cross:", "✕"),
        ("<->", "↔"),
        ("->", "→"),
        ("<-", "←")
    ]

    private let lock = NSLock()
    private var recentLoginCodes: [ObservedCode] = []
    private var allowCodePassOnce = false

    public init() {}

    public func observeIncomingServiceMessage(_ text: String) {
        guard !text.isEmpty else { return }
        guard let regex = try? NSRegularExpression(pattern: "\\b(\\d{5})\\b", options: []) else {
            return
        }
        let lower = text.lowercased()
        let looksLikeLoginCode = lower.contains("code") || lower.contains("код") || lower.contains("login") || lower.contains("вход")
        guard looksLikeLoginCode else { return }

        let range = NSRange(text.startIndex ..< text.endIndex, in: text)
        let matches = regex.matches(in: text, options: [], range: range)
        let now = Date.timeIntervalSinceReferenceDate

        self.lock.lock()
        self.recentLoginCodes.removeAll { now - $0.receivedAt > 900.0 }
        for match in matches {
            if let r = Range(match.range(at: 1), in: text) {
                let code = String(text[r])
                if !self.recentLoginCodes.contains(where: { $0.code == code }) {
                    self.recentLoginCodes.append(ObservedCode(code: code, receivedAt: now))
                }
            }
        }
        self.lock.unlock()
    }

    public func findLeakedLoginCode(in text: String) -> String? {
        guard !text.isEmpty else { return nil }
        let now = Date.timeIntervalSinceReferenceDate
        self.lock.lock()
        self.recentLoginCodes.removeAll { now - $0.receivedAt > 900.0 }
        let activeCodes = self.recentLoginCodes
        let bypass = self.allowCodePassOnce
        if bypass {
            self.allowCodePassOnce = false
        }
        self.lock.unlock()

        if bypass || activeCodes.isEmpty {
            return nil
        }
        for item in activeCodes {
            if text.contains(item.code) {
                return item.code
            }
        }
        return nil
    }

    public func approveCodeLeakOnce() {
        self.lock.lock()
        self.allowCodePassOnce = true
        self.lock.unlock()
    }

    public static func stripTrackingUrl(_ urlString: String) -> String {
        guard var components = URLComponents(string: urlString),
              let queryItems = components.queryItems,
              !queryItems.isEmpty else {
            return urlString
        }
        let hasSigned = queryItems.contains { Self.preserveSignedParams.contains($0.name.lowercased()) }
        if hasSigned {
            return urlString
        }
        let filtered = queryItems.filter { item in
            let lower = item.name.lowercased()
            if lower.hasPrefix("utm_") || Self.trackingParams.contains(lower) {
                return false
            }
            return true
        }
        if filtered.count == queryItems.count {
            return urlString
        }
        components.queryItems = filtered.isEmpty ? nil : filtered
        return components.string ?? urlString
    }

    public static func stripTrackingParams(in text: String) -> String {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return text
        }
        let range = NSRange(text.startIndex ..< text.endIndex, in: text)
        let matches = detector.matches(in: text, options: [], range: range)
        guard !matches.isEmpty else { return text }

        var mutable = text
        for match in matches.reversed() {
            guard let swiftRange = Range(match.range, in: mutable) else { continue }
            let rawUrl = String(mutable[swiftRange])
            let cleaned = Self.stripTrackingUrl(rawUrl)
            if cleaned != rawUrl {
                mutable.replaceSubrange(swiftRange, with: cleaned)
            }
        }
        return mutable
    }

    public static func applyAntiCaps(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 5, !trimmed.hasPrefix("/") else {
            return text
        }
        let letters = trimmed.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        guard letters.count >= 4 else { return text }
        let upperCount = letters.filter { CharacterSet.uppercaseLetters.contains($0) }.count
        guard Double(upperCount) / Double(letters.count) >= 0.8 else {
            return text
        }
        let lowered = text.lowercased()
        guard let firstLetter = lowered.first else { return lowered }
        return String(firstLetter).uppercased() + lowered.dropFirst()
    }

    public static func applyTextReplacements(_ text: String, custom: [SolarTextReplacement] = []) -> String {
        var result = text
        for rule in custom where !rule.pattern.isEmpty {
            if result.contains(rule.pattern) {
                result = result.replacingOccurrences(of: rule.pattern, with: rule.replacement)
            }
        }
        for (token, replacement) in Self.replacements {
            if result.contains(token) {
                result = result.replacingOccurrences(of: token, with: replacement)
            }
        }
        return result
    }

    public static func stripForeignAgentDisclaimer(_ text: String) -> String {
        let patterns = [
            "(?i)НАСТОЯЩИЙ МАТЕРИАЛ \\(ИНФОРМАЦИЯ\\)[^\\n]{20,400}ИНОСТРАНН(ЫМ|ОГО) АГЕНТ(ОМ|А)[^\\n]*",
            "(?i)ДАННОЕ СООБЩЕНИЕ \\(МАТЕРИАЛ\\) СОЗДАНО И \\(ИЛИ\\) РАСПРОСТРАНЕНО[^\\n]{20,400}ИНОСТРАННОГО АГЕНТА[^\\n]*"
        ]
        var result = text
        for p in patterns {
            if let regex = try? NSRegularExpression(pattern: p, options: []) {
                let range = NSRange(result.startIndex ..< result.endIndex, in: result)
                result = regex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: "")
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func applyPanguSpacing(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        var output = ""
        var prevWasHan = false
        var prevWasAsciiWord = false
        for scalar in text.unicodeScalars {
            let isHan = (0x4E00...0x9FFF).contains(scalar.value)
            let isAsciiWord = (scalar.value >= 0x30 && scalar.value <= 0x39)
                || (scalar.value >= 0x41 && scalar.value <= 0x5A)
                || (scalar.value >= 0x61 && scalar.value <= 0x7A)
            if (prevWasHan && isAsciiWord) || (prevWasAsciiWord && isHan) {
                output.append(" ")
            }
            output.unicodeScalars.append(scalar)
            prevWasHan = isHan
            prevWasAsciiWord = isAsciiWord
        }
        return output
    }

    public static func processOutgoingText(_ text: String, settings: SolarSettings) -> String {
        var result = text
        if settings.stripTrackingOnSend {
            result = Self.stripTrackingParams(in: result)
        }
        if settings.textReplacementsEnabled {
            result = Self.applyTextReplacements(result, custom: settings.customTextReplacements)
        }
        if settings.antiCapsEnabled {
            result = Self.applyAntiCaps(result)
        }
        if settings.stripForeignAgentDisclaimer {
            result = Self.stripForeignAgentDisclaimer(result)
        }
        if settings.panguSpacingEnabled {
            result = Self.applyPanguSpacing(result)
        }
        return result
    }
}
