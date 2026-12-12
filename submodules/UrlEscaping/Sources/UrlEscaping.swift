import Foundation

/// The links tapped last whose visible text does not name another site. The opener asks this class, because it gets
/// only the address and not the text. An answer is given once and lapses after a few seconds.
private final class HonestUrlLabels: @unchecked Sendable {
    private static let lifetime: CFAbsoluteTime = 10.0

    private let lock = NSLock()
    private var notedAt: [String: CFAbsoluteTime] = [:]

    func note(_ url: String, isHonest: Bool) {
        let timestamp = CFAbsoluteTimeGetCurrent()
        self.lock.lock()
        self.notedAt = self.notedAt.filter { timestamp - $0.value < HonestUrlLabels.lifetime }
        self.notedAt[url] = isHonest ? timestamp : nil
        self.lock.unlock()
    }

    func consume(_ url: String) -> Bool {
        let timestamp = CFAbsoluteTimeGetCurrent()
        self.lock.lock()
        defer {
            self.lock.unlock()
        }
        guard let notedAt = self.notedAt.removeValue(forKey: url) else {
            return false
        }
        return timestamp - notedAt < HonestUrlLabels.lifetime
    }
}

private let honestUrlLabels = HonestUrlLabels()

/// Whether `url` has just been tapped in a text that does not name another site, as "telegram.org" over a link to
/// evil.org would. Answers true once; false when nothing is known about the text.
public func consumeHonestUrlLabel(_ url: String) -> Bool {
    return honestUrlLabels.consume(url)
}

/// The site name `string` begins with, or nil when it does not look like an address.
private func siteName(in string: String) -> String? {
    var value = string.lowercased()
    for dot in ["\u{2024}", "\u{3002}", "\u{ff0e}", "\u{ff61}"] {
        value = value.replacingOccurrences(of: dot, with: ".")
    }
    if let scheme = value.range(of: "://") {
        value = String(value[scheme.upperBound...])
    }
    if let end = value.firstIndex(where: { "/?#:".contains($0) }) {
        value = String(value[..<end])
    }
    value = value.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    if value.hasPrefix("www.") {
        value.removeFirst(4)
    }
    let parts = value.components(separatedBy: ".")
    guard parts.count > 1, !parts.contains(""), let last = parts.last, last.count > 1, !last.allSatisfy({ $0.isNumber }) else {
        return nil
    }
    return value
}

private func isHonestUrlLabel(url: String, text: String) -> Bool {
    guard let linkSite = siteName(in: url) else {
        return false
    }
    for word in text.components(separatedBy: CharacterSet.whitespacesAndNewlines) {
        if let site = siteName(in: word), site != linkSite, !linkSite.hasSuffix("." + site) {
            return false
        }
    }
    return true
}

public func doesUrlMatchText(url: String, text: String, fullText: String) -> Bool {
    if fullText.range(of: "\u{202e}") != nil {
        honestUrlLabels.note(url, isHonest: false)
        return false
    }
    honestUrlLabels.note(url, isHonest: isHonestUrlLabel(url: url, text: text))
    let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~:/?#[]@!$&'()*+,;=%")
    if !url.unicodeScalars.allSatisfy({ allowed.contains($0) }) {
        return false
    }
    if url == text {
        return true
    }
    return false
}

public extension CharacterSet {
    static let urlQueryValueAllowed: CharacterSet = {
        let generalDelimitersToEncode = ":#[]@"
        let subDelimitersToEncode = "!$&'()*+,;="
        
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: generalDelimitersToEncode + subDelimitersToEncode)
        
        return allowed
    }()
}

public func isValidUrl(_ url: String, validSchemes: [String: Bool] = ["http": true, "https": true, "tonsite": true]) -> Bool {
    if let escapedUrl = url.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed), let url = URL(string: escapedUrl), let scheme = url.scheme?.lowercased(), let requiresTopLevelDomain = validSchemes[scheme], let host = url.host, (!requiresTopLevelDomain || host.contains(".")) && url.user == nil {
        if requiresTopLevelDomain {
            let components = host.components(separatedBy: ".")
            let domain = (components.last ?? "")
            if domain.isEmpty {
                return false
            }
        }
        return true
    } else {
        return false
    }
}

public func explicitUrl(_ url: String) -> String {
    var url = url
    if !url.lowercased().hasPrefix("http:") && !url.lowercased().hasPrefix("https:") && !url.lowercased().hasPrefix("tonsite:") && url.range(of: "://") == nil {
        if let parsedUrl = URL(string: "http://\(url)"), parsedUrl.host?.hasSuffix(".ton") == true {
            url = "tonsite://\(url)"
        } else {
            url = "https://\(url)"
        }
    }
    return url
}

private let validUrlSet: CharacterSet = {
    var set = CharacterSet(charactersIn: "a".unicodeScalars.first! ... "z".unicodeScalars.first!)
    set.insert(charactersIn: "A".unicodeScalars.first! ... "Z".unicodeScalars.first!)
    set.insert(charactersIn: "0".unicodeScalars.first! ... "9".unicodeScalars.first!)
    set.insert(charactersIn: ".?!@#$^&%*-+=,:;'\"`<>()[]{}/\\|~ ")
    return set
}()

public func urlEncodedStringFromString(_ string: String) -> String {
    var nsString: NSString = string as NSString
    if let value = nsString.removingPercentEncoding {
        nsString = value as NSString
    }
    return nsString.addingPercentEncoding(withAllowedCharacters: validUrlSet) ?? ""
}
