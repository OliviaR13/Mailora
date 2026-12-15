import Foundation

struct GmailMessageList: Decodable, Sendable {
    let messages: [MessageReference]?
    let nextPageToken: String?
    let resultSizeEstimate: Int?
}

struct MessageReference: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let threadId: String?
}

struct GmailMessage: Decodable, Identifiable, Sendable {
    let id: String
    let threadId: String?
    let snippet: String?
    let internalDate: String?
    let labelIds: [String]?
    let payload: MessagePayload?

    var subject: String { payload?.header("Subject") ?? "(无主题)" }
    var sender: String { payload?.header("From") ?? "未知发件人" }
    var recipient: String { payload?.header("To") ?? "" }
    var isUnread: Bool { labelIds?.contains("UNREAD") ?? false }
    var bodyText: String { payload?.plainTextBody ?? snippet ?? "" }

    var date: Date? {
        guard let internalDate, let milliseconds = Double(internalDate) else { return nil }
        return Date(timeIntervalSince1970: milliseconds / 1_000)
    }

    /// Display name from a `Name <address>` header, falling back to the address.
    var senderName: String {
        let raw = sender
        guard let open = raw.firstIndex(of: "<") else { return raw }
        let name = raw[..<open].trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
        if !name.isEmpty { return name }
        return String(raw[raw.index(after: open)...].prefix { $0 != ">" })
    }

    var senderInitial: String {
        senderName.first.map { String($0).uppercased() } ?? "?"
    }
}

struct MessagePayload: Decodable, Sendable {
    let mimeType: String?
    let headers: [MessageHeader]?
    let body: MessageBody?
    let parts: [MessagePayload]?

    func header(_ name: String) -> String? {
        headers?.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.value
    }

    /// Prefers text/plain; falls back to a tag-stripped text/html part.
    var plainTextBody: String? {
        if let text = bodyPart(mimeType: "text/plain") { return text }
        if let html = bodyPart(mimeType: "text/html") { return Self.stripHTML(html) }
        return nil
    }

    private func bodyPart(mimeType target: String) -> String? {
        if mimeType == target,
           let encoded = body?.data,
           let decoded = Data(base64URLEncoded: encoded),
           let text = String(data: decoded, encoding: .utf8) {
            return text
        }
        for part in parts ?? [] {
            if let text = part.bodyPart(mimeType: target) { return text }
        }
        return nil
    }

    private static func stripHTML(_ html: String) -> String {
        var text = html
        let rules: [(pattern: String, template: String)] = [
            ("(?is)<(script|style).*?</\\1>", ""),
            ("(?i)<br\\s*/?>", "\n"),
            ("(?i)</(p|div|tr|li)>", "\n"),
            ("<[^>]+>", ""),
            ("&nbsp;", " "),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&#39;", "'"),
            ("&amp;", "&"),
            ("[ \\t]+\n", "\n"),
            ("\n{3,}", "\n\n")
        ]
        for rule in rules {
            text = text.replacingOccurrences(of: rule.pattern, with: rule.template, options: .regularExpression)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct MessageHeader: Decodable, Sendable {
    let name: String
    let value: String
}

struct MessageBody: Decodable, Sendable {
    let data: String?
    let size: Int?
}

struct GmailProfile: Decodable, Sendable {
    let emailAddress: String
    let messagesTotal: Int?
    let threadsTotal: Int?
}
