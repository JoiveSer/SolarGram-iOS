import Foundation

/// SolarGram's own strings. The Russian source text is the key, so a string without a translation is still readable.
/// Languages without a table fall back to English. Translations: `SolarTranslations.swift`.
public final class SolarLocalization: @unchecked Sendable {
    public static let shared = SolarLocalization()

    private static let sourceLanguage = "ru"
    private static let fallbackLanguage = "en"

    private let lock = NSLock()
    private var languageCode: String
    private var tables: [String: [String: String]] = [:]

    public init() {
        self.languageCode = Self.resolve(Locale.preferredLanguages.first ?? Self.fallbackLanguage)
    }

    private static func resolve(_ code: String) -> String {
        let base = code.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? fallbackLanguage
        if base == sourceLanguage || solarTranslationTables[base] != nil {
            return base
        }
        return fallbackLanguage
    }

    /// Follows the interface language chosen in Telegram's settings.
    public func setLanguageCode(_ code: String) {
        let resolved = Self.resolve(code)
        self.lock.lock()
        self.languageCode = resolved
        self.lock.unlock()
    }

    public var currentLanguageCode: String {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.languageCode
    }

    public func text(_ key: String) -> String {
        self.lock.lock()
        defer { self.lock.unlock() }
        if self.languageCode == Self.sourceLanguage {
            return key
        }
        return self.tableLocked(self.languageCode)[key] ?? self.tableLocked(Self.fallbackLanguage)[key] ?? key
    }

    private func tableLocked(_ code: String) -> [String: String] {
        if let table = self.tables[code] {
            return table
        }
        var table: [String: String] = [:]
        if let json = solarTranslationTables[code], let decoded = try? JSONDecoder().decode([String: String].self, from: Data(json.utf8)) {
            table = decoded
        }
        self.tables[code] = table
        return table
    }
}

public func solarText(_ key: String) -> String {
    return SolarLocalization.shared.text(key)
}

/// `%@` placeholders are filled in order; `%1$@` forms let a translation reorder them.
public func solarText(_ key: String, _ arguments: String...) -> String {
    return String(format: SolarLocalization.shared.text(key), arguments: arguments.map { $0 as NSString })
}

/// Streamer mode hides the phone number wherever it is displayed. Actions (call, copy) keep the real one.
public func solarStreamerMaskedPhone(_ phone: String) -> String {
    if phone.isEmpty || !SolarSettingsStore.shared.snapshot.streamerHidesPersonalData {
        return phone
    }
    return "+••• ••• ••• ••••"
}

/// Streamer mode hides the user's own username.
public func solarStreamerMaskedOwnUsername(_ username: String) -> String {
    if username.isEmpty || !SolarSettingsStore.shared.snapshot.streamerHidesPersonalData {
        return username
    }
    return "@••••••"
}
