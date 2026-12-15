import Foundation

struct GmailMessageList: Decodable {
    let messages: [MessageReference]?
    let nextPageToken: String?
    let resultSizeEstimate: Int?
}

struct MessageReference: Decodable, Identifiable, Hashable {
    let id: String
    let threadId: String?
}

struct GmailMessage: Decodable, Identifiable {
    let id: String
    let threadId: String?
    let snippet: String?
    let internalDate: String?
    let payload: MessagePayload?

    var subject: String { payload?.header("Subject") ?? "(无主题)" }
    var sender: String { payload?.header("From") ?? "未知发件人" }
    var recipient: String { payload?.header("To") ?? "" }
    var date: Date? {
        guard let internalDate, let milliseconds = Double(internalDate) else { return nil }
        return Date(timeIntervalSince1970: milliseconds / 1_000)
    }
    var bodyText: String { payload?.plainTextBody ?? snippet ?? "" }
}

struct MessagePayload: Decodable {
    let mimeType: String?
    let headers: [MessageHeader]?
    let body: MessageBody?
    let parts: [MessagePayload]?

    func header(_ name: String) -> String? {
        headers?.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.value
    }

    var plainTextBody: String? {
        if mimeType == "text/plain", let data = body?.data, let decoded = Self.decodeBase64URL(data) {
            return String(data: decoded, encoding: .utf8)
        }
        for part in parts ?? [] {
            if let text = part.plainTextBody { return text }
        }
        return nil
    }

    private static func decodeBase64URL(_ value: String) -> Data? {
        var normalized = value.replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = normalized.count % 4
        if remainder > 0 { normalized += String(repeating: "=", count: 4 - remainder) }
        return Data(base64Encoded: normalized)
    }
}

struct MessageHeader: Decodable {
    let name: String
    let value: String
}

struct MessageBody: Decodable {
    let data: String?
    let size: Int?
}

struct GmailProfile: Decodable {
    let emailAddress: String
    let messagesTotal: Int?
    let threadsTotal: Int?
}
