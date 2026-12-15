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

struct GmailAPIClient {
    let session: GmailSession
    private let baseURL = URL(string: "https://gmail.googleapis.com/gmail/v1/users/me/")!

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

    func send(to: String, subject: String, body: String) async throws {
        guard to.contains("@") else { throw GmailAPIError.invalidMessage }
        let safeSubject = subject.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
        let rawMessage = [
            "To: \(to)",
            "Subject: \(safeSubject)",
            "MIME-Version: 1.0",
            "Content-Type: text/plain; charset=UTF-8",
            "Content-Transfer-Encoding: 8bit",
            "",
            body
        ].joined(separator: "\r\n")
        let encoded = Data(rawMessage.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let payload = try JSONSerialization.data(withJSONObject: ["raw": encoded])
        var request = URLRequest(url: baseURL.appendingPathComponent("messages/send"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(try await session.validAccessToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = payload
        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response, data: data)
    }

    private func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw GmailAPIError.server("服务器响应无效。")
        }
        guard (200..<300).contains(http.statusCode) else {
            let detail = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? [String: Any]
            let message = detail?["message"] as? String ?? "Gmail API 请求失败（HTTP \(http.statusCode)）。"
            if http.statusCode == 401 { throw GmailAPIError.unauthorized }
            throw GmailAPIError.server(message)
        }
    }
}
