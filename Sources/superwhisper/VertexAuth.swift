import Foundation

/// Mints Google OAuth access tokens from an Application Default Credentials
/// (ADC) `authorized_user` file, refreshing directly against Google's token
/// endpoint — no `gcloud` subprocess.
///
/// `gcloud auth application-default print-access-token` costs ~0.8-1.1s per call
/// and is unreachable under a GUI app's minimal PATH; reading the ADC JSON and
/// doing the refresh in-process is fast (~0.15s) and dependency-free. Tokens are
/// cached until shortly before expiry.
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
    }

    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    static let defaultADCURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/gcloud/application_default_credentials.json")

    private let adcURL: URL
    private let dataLoader: DataLoader
    private let tokenEndpoint = URL(string: "https://oauth2.googleapis.com/token")!

    private var cachedToken: String?
    private var cachedExpiry: Date = .distantPast

    init(adcURL: URL = VertexTokenProvider.defaultADCURL, session: URLSession = .shared) {
        self.adcURL = adcURL
        self.dataLoader = { request in try await session.data(for: request) }
    }

    init(adcURL: URL = VertexTokenProvider.defaultADCURL, dataLoader: @escaping DataLoader) {
        self.adcURL = adcURL
        self.dataLoader = dataLoader
    }

    /// Returns a valid access token, refreshing only when the cached one is
    /// missing or within 60s of expiry.
    func accessToken(now: Date = Date()) async throws -> String {
        if let cachedToken, now < cachedExpiry.addingTimeInterval(-60) {
            return cachedToken
        }

        let credentials = try loadCredentials()
        guard credentials.type == "authorized_user" else {
            throw VertexAuthError.unsupportedCredentialType(credentials.type)
        }

        let (token, expiresIn) = try await refresh(credentials)
        cachedToken = token
        cachedExpiry = now.addingTimeInterval(expiresIn)
        return token
    }

    private func loadCredentials() throws -> ADCCredentials {
        guard let data = try? Data(contentsOf: adcURL) else {
            if !FileManager.default.fileExists(atPath: adcURL.path) {
                throw VertexAuthError.adcMissing
            }
            throw VertexAuthError.adcUnreadable
        }

        guard let credentials = try? JSONDecoder().decode(ADCCredentials.self, from: data) else {
            throw VertexAuthError.adcUnreadable
        }

        return credentials
    }

    private func refresh(_ credentials: ADCCredentials) async throws -> (token: String, expiresIn: TimeInterval) {
        var request = URLRequest(url: tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formEncode([
            "client_id": credentials.clientId,
            "client_secret": credentials.clientSecret,
            "refresh_token": credentials.refreshToken,
            "grant_type": "refresh_token",
        ])

        let (data, response) = try await dataLoader(request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw VertexAuthError.malformedTokenResponse
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            let reason = Self.refreshFailureReason(data)
            throw VertexAuthError.refreshFailed(statusCode: httpResponse.statusCode, reason: reason)
        }

        guard let token = try? JSONDecoder().decode(TokenResponse.self, from: data) else {
            throw VertexAuthError.malformedTokenResponse
        }

        return (token.accessToken, TimeInterval(token.expiresIn))
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let expiresIn: Int

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case expiresIn = "expires_in"
        }
    }

    private struct TokenErrorEnvelope: Decodable {
        let error: String?
        let errorDescription: String?

        enum CodingKeys: String, CodingKey {
            case error
            case errorDescription = "error_description"
        }
    }

    private static func refreshFailureReason(_ data: Data) -> String {
        guard let envelope = try? JSONDecoder().decode(TokenErrorEnvelope.self, from: data) else {
            return "token refresh failed"
        }
        return envelope.error ?? envelope.errorDescription ?? "token refresh failed"
    }

    private static func formEncode(_ fields: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let encoded = fields.map { key, value in
            let escapedKey = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let escapedValue = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(escapedKey)=\(escapedValue)"
        }
        return encoded.joined(separator: "&").data(using: .utf8) ?? Data()
    }
}
