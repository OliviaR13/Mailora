import Foundation

enum GmailAPIError: LocalizedError {
    case unauthorized
    case server(String)
    case invalidMessage

    var errorDescription: String? {
        switch self {
        case .unauthorized: return "登录状态已失效，请重新连接 Gmail。"
        case .server(let message): return message
        case .invalidMessage: return "邮件内容无效。"
        }
    }
}

struct GmailAPIClient: Sendable {
    let session: GmailSession
    private let baseURL = URL(string: "https://gmail.googleapis.com/gmail/v1/users/me/")!

    // MARK: Typed endpoints

    func inboxReferences(maxResults: Int = 30) async throws -> [MessageReference] {
        let list: GmailMessageList = try await get("messages", query: [
            URLQueryItem(name: "maxResults", value: String(maxResults)),
            URLQueryItem(name: "labelIds", value: "INBOX")
        ])
        return list.messages ?? []
    }

    /// Lightweight fetch (headers + snippet) used for the inbox list.
    func metadata(id: String) async throws -> GmailMessage {
        var query = [URLQueryItem(name: "format", value: "metadata")]
        for header in ["From", "To", "Subject", "Date"] {
            query.append(URLQueryItem(name: "metadataHeaders", value: header))
        }
        return try await get("messages/\(id)", query: query)
    }

    /// Full fetch including body parts, used when opening a message.
    func message(id: String) async throws -> GmailMessage {
        try await get("messages/\(id)", query: [URLQueryItem(name: "format", value: "full")])
    }

    func profile() async throws -> GmailProfile {
        try await get("profile")
    }

    func send(to: String, subject: String, body: String) async throws {
        let recipient = to.trimmingCharacters(in: .whitespacesAndNewlines)
        guard recipient.contains("@"), !recipient.contains(where: \.isNewline) else {
            throw GmailAPIError.invalidMessage
        }
        let rawMessage = [
            "To: \(recipient)",
            "Subject: \(Self.encodeHeader(subject))",
            "MIME-Version: 1.0",
            "Content-Type: text/plain; charset=UTF-8",
            "Content-Transfer-Encoding: 8bit",
            "",
            body
        ].joined(separator: "\r\n")
        let payload = try JSONSerialization.data(withJSONObject: [
            "raw": Data(rawMessage.utf8).base64URLEncodedString
        ])
        var request = URLRequest(url: baseURL.appendingPathComponent("messages/send"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(try await session.validAccessToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = payload
        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response, data: data)
    }

    // MARK: Transport

    func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        let endpoint = path.split(separator: "/").reduce(baseURL) { url, component in
            url.appendingPathComponent(String(component))
        }
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = query.isEmpty ? nil : query
        var request = URLRequest(url: components.url!)
        request.httpMethod = "GET"
        request.setValue("Bearer \(try await session.validAccessToken())", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response, data: data)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw GmailAPIError.server("服务器响应无效。")
        }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 { throw GmailAPIError.unauthorized }
            let detail = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? [String: Any]
            let message = detail?["message"] as? String ?? "Gmail API 请求失败（HTTP \(http.statusCode)）。"
            throw GmailAPIError.server(message)
        }
    }

    /// Strips line breaks (header injection) and RFC 2047-encodes non-ASCII text.
    private static func encodeHeader(_ value: String) -> String {
        let flat = value
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
        if flat.allSatisfy(\.isASCII) { return flat }
        return "=?UTF-8?B?\(Data(flat.utf8).base64EncodedString())?="
    }
}
