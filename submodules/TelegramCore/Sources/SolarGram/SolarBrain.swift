import Foundation
import Security
import SwiftSignalKit

public enum SolarBrainPreset: Int32, CaseIterable, Sendable {
    case summarize = 0
    case replyDrafts = 1
    case proofread = 2
    case explain = 3

    public var title: String {
        switch self {
        case .summarize:
            return solarText("Кратко пересказать")
        case .replyDrafts:
            return solarText("Предложить 3 ответа")
        case .proofread:
            return solarText("Исправить ошибки и смягчить тон")
        case .explain:
            return solarText("Объяснить и выписать, что сделать")
        }
    }

    fileprivate var systemPrompt: String {
        switch self {
        case .summarize:
            return "You are SolarBrain, a concise assistant. Summarize the text into crisp bullet points in the original language. Do not invent facts."
        case .replyDrafts:
            return "You are SolarBrain. Generate 3 concise, natural reply drafts (short, neutral, detailed) in the language of the message."
        case .proofread:
            return "You are SolarBrain. Rewrite the message clearly, fix grammar/typos, and remove harsh or caps-heavy tone while preserving meaning."
        case .explain:
            return "You are SolarBrain. Explain the message clearly, translate key technical or foreign phrases if any, and list any action items."
        }
    }
}

public enum SolarBrainError {
    case notConfigured
    case network(String)
    case server(Int)
    case emptyAnswer

    public var text: String {
        switch self {
        case .notConfigured:
            return solarText("Проверьте адрес сервера и модель в настройках SolarBrain.")
        case let .network(description):
            return solarText("Не удалось получить ответ: %@", description)
        case let .server(code):
            return solarText("Сервер вернул ошибку %@", "\(code)")
        case .emptyAnswer:
            return solarText("Сервер вернул пустой ответ")
        }
    }
}

/// A redirect could take the message and the key to a server the user did not type, so none is followed.
private final class SolarBrainSessionDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

public enum SolarBrain {
    private static let keychainService = "org.solargram.brain.v1"
    private static let maxTextLength = 4000
    private static let maxChatTextLength = 12000

    /// The address the user typed, or nil unless it is https (plain http only to this device itself).
    public static func endpointUrl(_ value: String) -> URL? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased(), !host.isEmpty else {
            return nil
        }
        guard url.user == nil, url.password == nil else {
            return nil
        }
        if scheme == "https" {
            return url
        }
        let loopbackHosts: [String] = ["127.0.0.1", "localhost", "::1", "[::1]"]
        if scheme == "http" && loopbackHosts.contains(host) {
            return url
        }
        return nil
    }

    /// The key belongs to one server. An address that arrives some other way (an imported backup) does not get it.
    private static func keychainQuery(endpoint: URL) -> [String: Any] {
        let scheme = endpoint.scheme?.lowercased() ?? ""
        let host = endpoint.host?.lowercased() ?? ""
        let port = endpoint.port ?? (scheme == "https" ? 443 : 80)
        return [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: SolarBrain.keychainService,
            kSecAttrAccount as String: "\(scheme)://\(host):\(port)",
            kSecAttrSynchronizable as String: false
        ]
    }

    public static func apiKey(endpoint: String) -> String {
        guard let url = SolarBrain.endpointUrl(endpoint) else {
            return ""
        }
        var query = SolarBrain.keychainQuery(endpoint: url)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else {
            return ""
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    @discardableResult
    public static func setApiKey(_ key: String, endpoint: String) -> Bool {
        guard let url = SolarBrain.endpointUrl(endpoint) else {
            return false
        }
        let query = SolarBrain.keychainQuery(endpoint: url)
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound
        }
        let data = Data(trimmed.utf8)
        let updateStatus = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }
        guard updateStatus == errSecItemNotFound else {
            return false
        }
        var insert = query
        insert[kSecValueData as String] = data
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(insert as CFDictionary, nil) == errSecSuccess
    }

    public static func ask(preset: SolarBrainPreset, text: String) -> Signal<String, SolarBrainError> {
        return self.request(preset: preset, text: String(text.prefix(SolarBrain.maxTextLength)))
    }

    /// Summarizes the text made by `solarRecentChatText`. When it is too long, the newest messages are kept.
    public static func summarizeChat(text: String) -> Signal<String, SolarBrainError> {
        return self.request(preset: .summarize, text: String(text.suffix(SolarBrain.maxChatTextLength)))
    }

    private static func request(preset: SolarBrainPreset, text: String) -> Signal<String, SolarBrainError> {
        return Signal { subscriber in
            let settings = SolarSettingsStore.shared.snapshot
            let model = settings.solarBrainModel.trimmingCharacters(in: .whitespacesAndNewlines)
            guard settings.solarBrainEnabled, !model.isEmpty, let url = SolarBrain.endpointUrl(settings.solarBrainEndpoint) else {
                subscriber.putError(.notConfigured)
                return EmptyDisposable
            }
            let messages: [[String: String]] = [
                ["role": "system", "content": preset.systemPrompt],
                ["role": "user", "content": text]
            ]
            let payload: [String: Any] = [
                "model": model,
                "messages": messages,
                "stream": false
            ]
            guard let body = try? JSONSerialization.data(withJSONObject: payload, options: []) else {
                subscriber.putError(.notConfigured)
                return EmptyDisposable
            }

            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 45.0)
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let key = SolarBrain.apiKey(endpoint: settings.solarBrainEndpoint)
            if !key.isEmpty {
                request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            }

            let session = URLSession(configuration: .ephemeral, delegate: SolarBrainSessionDelegate(), delegateQueue: nil)
            let task = session.dataTask(with: request, completionHandler: { data, response, error in
                if let error {
                    subscriber.putError(.network(error.localizedDescription))
                    return
                }
                if let response = response as? HTTPURLResponse, response.statusCode < 200 || response.statusCode >= 300 {
                    subscriber.putError(.server(response.statusCode))
                    return
                }
                guard let data, let answer = SolarBrain.answer(from: data) else {
                    subscriber.putError(.emptyAnswer)
                    return
                }
                subscriber.putNext(answer)
                subscriber.putCompletion()
            })
            task.resume()
            session.finishTasksAndInvalidate()
            return ActionDisposable {
                task.cancel()
            }
        }
    }

    /// Understands OpenAI's `chat/completions` and Ollama's `/api/chat` and `/api/generate`.
    private static func answer(from data: Data) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: data, options: [])) as? [String: Any] else {
            return nil
        }
        var candidates: [String] = []
        if let choices = root["choices"] as? [[String: Any]], let message = choices.first?["message"] as? [String: Any], let content = message["content"] as? String {
            candidates.append(content)
        }
        if let message = root["message"] as? [String: Any], let content = message["content"] as? String {
            candidates.append(content)
        }
        if let content = root["response"] as? String {
            candidates.append(content)
        }
        for candidate in candidates {
            let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return trimmed
            }
        }
        return nil
    }
}
