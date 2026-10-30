import CryptoKit
import Foundation

/// In-process ADC refresh, shared by transcription and the non-generating API check.
actor VertexTokenProvider {
    struct ADCCredentials: Decodable {
        let clientId: String
        let clientSecret: String
        let refreshToken: String
        let type: String

        enum CodingKeys: String, CodingKey {
            case clientId = "client_id"
            case clientSecret = "client_secret"
            case refreshToken = "refresh_token"
            case type
        }
    }

    enum VertexAuthError: Error, Equatable {
        case adcMissing
        case adcUnreadable
        case unsupportedCredentialType(String)
        case refreshFailed(statusCode: Int, reason: String)
        case malformedTokenResponse
        case transportUnavailable
        case timeout
        case nonHTTP
        case credentialContextChanged
    }

    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    static let defaultADCURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/gcloud/application_default_credentials.json")

    private let adcURL: URL
    private let http: ProbeHTTP
    private let tokenEndpoint = URL(string: "https://oauth2.googleapis.com/token")!
    private var cachedToken: String?
    private var cachedExpiry: Date = .distantPast
    private var context: ADCContext?
    private var contextIdentity: UUID = UUID()

    // Private fingerprint never appears in a request identity, display value or log.
    private struct ADCContext: Equatable {
        let path: String
        let exists: Bool
        let digest: Data?
    }

    init(adcURL: URL = VertexTokenProvider.defaultADCURL, session: URLSession? = nil) {
        self.adcURL = adcURL
        self.http = ProviderConnection.liveHTTP(session: session ?? ProviderConnection.liveSession())
    }

    init(adcURL: URL = VertexTokenProvider.defaultADCURL, dataLoader: @escaping DataLoader) {
        self.adcURL = adcURL
        self.http = { request in
            guard let (data, response) = try? await dataLoader(request) else { return .failure(.transport) }
            return .success(ProbeHTTPReply(data: data, statusCode: (response as? HTTPURLResponse)?.statusCode))
        }
    }

    init(adcURL: URL, http: @escaping ProbeHTTP) {
        self.adcURL = adcURL
        self.http = http
    }

    /// Refresh/Test observes this opaque context. Contents and their digest remain actor-private.
    func credentialContext() -> UUID {
        let data = try? Data(contentsOf: adcURL)
        let observed = ADCContext(path: adcURL.standardizedFileURL.path,
                                  exists: FileManager.default.fileExists(atPath: adcURL.path),
                                  digest: data.map { Data(SHA256.hash(data: $0)) })
        if context != observed {
            context = observed
            contextIdentity = UUID()
            cachedToken = nil
            cachedExpiry = .distantPast
        }
        return contextIdentity
    }

    func accessToken(now: Date = Date()) async throws -> String {
        try await tokenResult(now: now).get()
    }

    func connectionToken(now: Date = Date()) async -> Result<String, ConnectionFailure> {
        await tokenResult(now: now).mapError { error in
            switch error {
            case .adcMissing: return .adcMissing
            case .adcUnreadable: return .adcUnreadable
            case .unsupportedCredentialType: return .adcUnsupported
            case let .refreshFailed(status, reason): return .tokenRefresh(statusCode: status, code: ProviderConnection.sanitizedCode(reason))
            case .malformedTokenResponse: return .tokenRefresh(statusCode: nil, code: nil)
            case .transportUnavailable: return .transport
            case .timeout: return .timeout
            case .nonHTTP: return .nonHTTP
            case .credentialContextChanged: return .authContextChanged
            }
        }
    }

    private func tokenResult(now: Date) async -> Result<String, VertexAuthError> {
        let identity = credentialContext()
        if let cachedToken, now < cachedExpiry.addingTimeInterval(-60) { return .success(cachedToken) }
        let loaded = loadCredentials()
        guard case let .success(credentials) = loaded else { return loaded.map { _ in "" } }
        let reply = await http(refreshRequest(credentials))
        let parsed = reply.mapError { failure -> VertexAuthError in
            switch failure {
            case .timeout: return .timeout
            default: return .transportUnavailable
            }
        }.flatMap(Self.parseToken)
        guard identity == credentialContext() else { return .failure(.credentialContextChanged) }
        return parsed.map { token in
            cachedToken = token.accessToken
            cachedExpiry = now.addingTimeInterval(TimeInterval(token.expiresIn))
            return token.accessToken
        }
    }

    private struct ADCType: Decodable { let type: String }

    private func loadCredentials() -> Result<ADCCredentials, VertexAuthError> {
        guard let data = try? Data(contentsOf: adcURL) else {
            return .failure(FileManager.default.fileExists(atPath: adcURL.path) ? .adcUnreadable : .adcMissing)
        }
        guard let discriminator = try? JSONDecoder().decode(ADCType.self, from: data) else { return .failure(.adcUnreadable) }
        guard discriminator.type == "authorized_user" else { return .failure(.unsupportedCredentialType(discriminator.type)) }
        guard let credentials = try? JSONDecoder().decode(ADCCredentials.self, from: data) else { return .failure(.adcUnreadable) }
        guard !credentials.clientId.isEmpty, !credentials.clientSecret.isEmpty, !credentials.refreshToken.isEmpty else { return .failure(.adcUnreadable) }
        return .success(credentials)
    }

    private func refreshRequest(_ credentials: ADCCredentials) -> URLRequest {
        var request = URLRequest(url: tokenEndpoint, timeoutInterval: ProviderConnection.timeout)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formEncode([
            "client_id": credentials.clientId,
            "client_secret": credentials.clientSecret,
            "refresh_token": credentials.refreshToken,
            "grant_type": "refresh_token",
        ])
        return request
    }

    private static func parseToken(_ reply: ProbeHTTPReply) -> Result<TokenResponse, VertexAuthError> {
        guard let status = reply.statusCode else { return .failure(.nonHTTP) }
        guard (200 ... 299).contains(status) else {
            let envelope = try? JSONDecoder().decode(TokenErrorEnvelope.self, from: reply.data)
            return .failure(.refreshFailed(statusCode: status, reason: ProviderConnection.sanitizedCode(envelope?.error) ?? "token refresh failed"))
        }
        guard let token = try? JSONDecoder().decode(TokenResponse.self, from: reply.data),
              !token.accessToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !token.accessToken.contains(where: { $0.isNewline }), token.expiresIn > 0 else { return .failure(.malformedTokenResponse) }
        return .success(token)
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let expiresIn: Int
        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case expiresIn = "expires_in"
        }
    }

    private struct TokenErrorEnvelope: Decodable { let error: String? }

    private static func formEncode(_ fields: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let encoded = fields.map { key, value in
            let escapedKey = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let escapedValue = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(escapedKey)=\(escapedValue)"
        }
        return Data(encoded.joined(separator: "&").utf8)
    }
}
