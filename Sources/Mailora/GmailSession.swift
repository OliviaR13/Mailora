import AuthenticationServices
import Combine
import CryptoKit
import Foundation
import UIKit

@MainActor
final class GmailSession: NSObject, ObservableObject {
    @Published private(set) var accessToken: String?
    @Published private(set) var emailAddress: String?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let clientID = Bundle.main.object(forInfoDictionaryKey: "GOOGLE_CLIENT_ID") as? String ?? ""
    private let callbackScheme = Bundle.main.object(forInfoDictionaryKey: "GOOGLE_REVERSED_CLIENT_ID") as? String ?? ""
    private var authSession: ASWebAuthenticationSession?
    private var currentVerifier: String?
    private var tokenExpiry = Date.distantPast
    private var redirectURI: String { "\(callbackScheme):/oauthredirect" }

    override init() {
        super.init()
        if let token = KeychainStore.read(account: "refresh_token") {
            Task { await refreshAccessToken(using: token) }
        }
    }

    func signIn() {
        guard clientID.contains(".apps.googleusercontent.com"),
              !clientID.hasPrefix("your-client-id"),
              callbackScheme.hasPrefix("com.googleusercontent.apps.") else {
            errorMessage = "请先在 Config/Secrets.xcconfig 中配置 Google iOS OAuth Client ID 和反向回调 Scheme。"
            return
        }

        let verifier = Self.randomURLSafeString(length: 64)
        currentVerifier = verifier
        let challenge = Self.base64URL(SHA256.hash(data: Data(verifier.utf8)))
        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email https://www.googleapis.com/auth/gmail.readonly https://www.googleapis.com/auth/gmail.send"),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256")
        ]
        guard let url = components.url else {
            errorMessage = "无法创建 Google 登录地址。"
            return
        }

        authSession = ASWebAuthenticationSession(url: url, callbackURLScheme: callbackScheme) { [weak self] callback, error in
            guard let self else { return }
            Task { @MainActor in
                if let error {
                    self.errorMessage = error.localizedDescription
                    return
                }
                guard let callback,
                      let code = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
                        .queryItems?.first(where: { $0.name == "code" })?.value,
                      let verifier = self.currentVerifier else {
                    self.errorMessage = "Google 登录未返回授权码。"
                    return
                }
                await self.exchangeCode(code, verifier: verifier)
            }
        }
        authSession?.presentationContextProvider = self
        authSession?.prefersEphemeralWebBrowserSession = false
        authSession?.start()
    }

    func signOut() {
        accessToken = nil
        emailAddress = nil
        tokenExpiry = .distantPast
        KeychainStore.delete(account: "refresh_token")
    }

    func validAccessToken() async throws -> String {
        if let accessToken, tokenExpiry > Date().addingTimeInterval(60) { return accessToken }
        guard let refreshToken = KeychainStore.read(account: "refresh_token") else {
            throw GmailAPIError.unauthorized
        }
        try await refreshAccessTokenThrowing(using: refreshToken)
        guard let accessToken else { throw GmailAPIError.unauthorized }
        return accessToken
    }

    private func exchangeCode(_ code: String, verifier: String) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let payload = try await tokenRequest([
                "client_id": clientID,
                "code": code,
                "code_verifier": verifier,
                "grant_type": "authorization_code",
                "redirect_uri": redirectURI
            ])
            try applyTokenResponse(payload, preserveRefreshToken: false)
            await loadProfile()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func refreshAccessToken(using refreshToken: String) async {
        do {
            try await refreshAccessTokenThrowing(using: refreshToken)
            await loadProfile()
        } catch {
            signOut()
            errorMessage = error.localizedDescription
        }
    }

    private func refreshAccessTokenThrowing(using refreshToken: String) async throws {
        let payload = try await tokenRequest([
            "client_id": clientID,
            "refresh_token": refreshToken,
            "grant_type": "refresh_token"
        ])
        try applyTokenResponse(payload, preserveRefreshToken: true)
    }

    private func tokenRequest(_ parameters: [String: String]) async throws -> [String: Any] {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = parameters.map {
            "\(Self.formEncode($0.key))=\(Self.formEncode($0.value))"
        }.joined(separator: "&").data(using: .utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error_description"] as? String
            throw GmailAPIError.server(message ?? "Google OAuth 请求失败。")
        }
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    private func applyTokenResponse(_ payload: [String: Any], preserveRefreshToken: Bool) throws {
        guard let token = payload["access_token"] as? String else {
            throw GmailAPIError.server("Google 未返回 access token。")
        }
        accessToken = token
        tokenExpiry = Date().addingTimeInterval(payload["expires_in"] as? Double ?? 3_600)
        if let refresh = payload["refresh_token"] as? String {
            try KeychainStore.save(refresh, account: "refresh_token")
        } else if !preserveRefreshToken {
            throw GmailAPIError.server("未取得 refresh token，请撤销应用授权后重新登录。")
        }
    }

    private func loadProfile() async {
        do {
            let profile: GmailProfile = try await GmailAPIClient(session: self).get("profile")
            emailAddress = profile.emailAddress
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private static func randomURLSafeString(length: Int) -> String {
        let bytes = (0..<length).map { _ in UInt8.random(in: 0...255) }
        return String(base64URL(Data(bytes)).prefix(length))
    }

    private static func base64URL<D: Sequence>(_ data: D) -> String where D.Element == UInt8 {
        Data(data).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func formEncode(_ value: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=?")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}

extension GmailSession: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? UIWindow()
    }
}
