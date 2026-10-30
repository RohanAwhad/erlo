import CryptoKit
import Foundation

struct ConnectionIdentity: Equatable, Sendable {
    let requestID: UUID
    let configRevision: UInt64
    let authRevision: UInt64
}

struct ConnectionRequest: Equatable, Sendable {
    let identity: ConnectionIdentity
    let config: AppConfig
}

struct ConnectionReceipt: Equatable, Sendable {
    let provider: TranscriptionProvider
    let model: String
    let testedAt: Date
}

enum ConnectionFailure: Error, Equatable, Sendable {
    case invalidConfiguration
    case unsupportedEndpoint
    case adcMissing
    case adcUnreadable
    case adcUnsupported
    case authContextChanged
    case tokenRefresh(statusCode: Int?, code: String?)
    case emptyToken
    case transport
    case timeout
    case nonHTTP
    case rejected(statusCode: Int, code: String?)
    case malformedSuccess

    var message: String {
        switch self {
        case .invalidConfiguration: return "Save valid provider settings before testing"
        case .unsupportedEndpoint: return "Test unavailable for this endpoint"
        case .adcMissing: return "ADC missing — sign in with application-default login"
        case .adcUnreadable: return "ADC unreadable — check your application-default credentials"
        case .adcUnsupported: return "ADC credential type is unsupported"
        case .authContextChanged: return "ADC changed during the check — test again"
        case let .tokenRefresh(status, code): return "ADC refresh failed\(status.map { " (HTTP \($0))" } ?? "")\(code.map { " — \($0)" } ?? "")"
        case .emptyToken: return "ADC returned an empty access token"
        case .transport: return "Connection failed — check your network and retry"
        case .timeout: return "Connection timed out after 15 seconds — retry"
        case .nonHTTP: return "Provider returned a non-HTTP response"
        case let .rejected(status, code): return "API check failed (HTTP \(status))\(code.map { " — \($0)" } ?? "")"
        case .malformedSuccess: return "Provider returned an unreadable API check response"
        }
    }
}

struct ProbeHTTPReply: Sendable {
    let data: Data
    let statusCode: Int?
}

typealias ProbeHTTP = @Sendable (URLRequest) async -> Result<ProbeHTTPReply, ConnectionFailure>
typealias ProbeToken = @Sendable () async -> Result<String, ConnectionFailure>

enum ProviderConnection {
    static let timeout: TimeInterval = 15

    static func validate(
        _ request: ConnectionRequest,
        http: ProbeHTTP,
        token: ProbeToken,
        now: @Sendable () -> Date = { Date() }
    ) async -> Result<ConnectionReceipt, ConnectionFailure> {
        let built = buildRequest(config: request.config)
        guard case var .success(httpRequest) = built else {
            return built.flatMap { _ in .failure(.invalidConfiguration) }
        }
        if request.config.provider == .gemini {
            switch await token() {
            case let .failure(failure): return .failure(failure)
            case let .success(value):
                guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      !value.contains(where: { $0.isNewline }) else { return .failure(.emptyToken) }
                httpRequest.setValue("Bearer \(value)", forHTTPHeaderField: "Authorization")
            }
        }
        return await http(httpRequest).flatMap { reply in
            parse(reply, config: request.config, testedAt: now())
        }
    }

    static func buildRequest(config: AppConfig) -> Result<URLRequest, ConnectionFailure> {
        switch config.provider {
        case .openai:
            guard !config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !config.apiKey.contains(where: { $0.isNewline }), validModel(config.model) else {
                return .failure(.invalidConfiguration)
            }
            guard config.malformedEndpointOverride == nil,
                  var components = URLComponents(url: config.endpoint, resolvingAgainstBaseURL: false),
                  ["http", "https"].contains(components.scheme?.lowercased() ?? ""),
                  components.host?.isEmpty == false,
                  components.user == nil, components.password == nil,
                  components.query == nil, components.fragment == nil,
                  components.path.hasSuffix("/audio/transcriptions"),
                  !components.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }),
                  let escaped = config.model.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) else {
                return .failure(.unsupportedEndpoint)
            }
            let segments = components.percentEncodedPath.split(separator: "/", omittingEmptySubsequences: false)
            guard segments.count >= 3,
                  segments.last.flatMap({ String($0).removingPercentEncoding }) == "transcriptions",
                  String(segments[segments.count - 2]).removingPercentEncoding == "audio" else { return .failure(.unsupportedEndpoint) }
            components.percentEncodedPath = segments.dropLast(2).joined(separator: "/") + "/models/" + escaped
            guard let url = components.url else { return .failure(.unsupportedEndpoint) }
            var request = URLRequest(url: url, timeoutInterval: timeout)
            request.httpMethod = "GET"
            request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
            return .success(request)
        case .gemini:
            guard validVertexSegment(config.geminiProject), validVertexSegment(config.geminiLocation),
                  validVertexSegment(config.geminiModel),
                  let url = URL(string: "https://aiplatform.googleapis.com/v1/projects/\(config.geminiProject)/locations/\(config.geminiLocation)/publishers/google/models/\(config.geminiModel):countTokens") else {
                return .failure(.invalidConfiguration)
            }
            var request = URLRequest(url: url, timeoutInterval: timeout)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = Data(#"{"contents":[{"role":"user","parts":[{"text":"Echo connection check."}]}]}"#.utf8)
            return .success(request)
        }
    }

    static func parse(_ reply: ProbeHTTPReply, config: AppConfig, testedAt: Date) -> Result<ConnectionReceipt, ConnectionFailure> {
        guard let status = reply.statusCode else { return .failure(.nonHTTP) }
        guard (200 ... 299).contains(status) else {
            return .failure(.rejected(statusCode: status, code: sanitizedProviderCode(reply.data)))
        }
        switch config.provider {
        case .openai:
            guard let model = try? JSONDecoder().decode(ModelMetadata.self, from: reply.data),
                  !model.id.isEmpty, model.id == config.model else { return .failure(.malformedSuccess) }
        case .gemini:
            guard let count = try? JSONDecoder().decode(TokenCount.self, from: reply.data), count.totalTokens > 0 else {
                return .failure(.malformedSuccess)
            }
        }
        return .success(ConnectionReceipt(provider: config.provider, model: config.selectedModel, testedAt: testedAt))
    }

    private struct ModelMetadata: Decodable { let id: String }
    private struct TokenCount: Decodable { let totalTokens: Int }
    private struct ProviderError: Decodable {
        struct Detail: Decodable { let code: String?; let type: String?; let status: String? }
        let error: Detail
    }

    static func sanitizedCode(_ code: String?) -> String? {
        let allowed: Set<String> = ["invalid_api_key", "model_not_found", "insufficient_quota", "credit_balance_exhausted", "rate_limit_exceeded", "invalid_request_error", "authentication_error", "permission_denied", "PERMISSION_DENIED", "UNAUTHENTICATED", "NOT_FOUND", "RESOURCE_EXHAUSTED", "INVALID_ARGUMENT", "UNAVAILABLE", "INTERNAL", "invalid_grant", "invalid_client", "unauthorized_client", "access_denied"]
        return code.flatMap { allowed.contains($0) ? $0 : nil }
    }

    private struct VertexProviderError: Decodable {
        struct Detail: Decodable { let status: String? }
        let error: Detail
    }

    private static func sanitizedProviderCode(_ data: Data) -> String? {
        let vertex = try? JSONDecoder().decode(VertexProviderError.self, from: data)
        if let status = sanitizedCode(vertex?.error.status) { return status }
        guard let error = try? JSONDecoder().decode(ProviderError.self, from: data) else { return nil }
        return sanitizedCode(error.error.code) ?? sanitizedCode(error.error.type)
    }

    private static func validModel(_ value: String) -> Bool {
        !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !value.contains(where: { $0.isNewline || $0.isWhitespace }) &&
            !value.contains(where: { "?#%\\".contains($0) }) &&
            !value.split(separator: "/", omittingEmptySubsequences: false).contains(where: { $0 == "." || $0 == ".." || $0.isEmpty })
    }

    static func validVertexSegment(_ value: String) -> Bool {
        !value.isEmpty && value != "." && value != ".." && value.unicodeScalars.allSatisfy {
            CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.").contains($0)
        }
    }

    static func liveHTTP(session: URLSession) -> ProbeHTTP {
        { request in
            await withCheckedContinuation { continuation in
                session.dataTask(with: request) { data, response, error in
                    if let error {
                        let failure: ConnectionFailure = (error as? URLError)?.code == .timedOut ? .timeout : .transport
                        continuation.resume(returning: .failure(failure))
                        return
                    }
                    continuation.resume(returning: .success(ProbeHTTPReply(data: data ?? Data(), statusCode: (response as? HTTPURLResponse)?.statusCode)))
                }.resume()
            }
        }
    }

    static func liveSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }

    static func liveValidator(auth: VertexTokenProvider = VertexTokenProvider()) -> @Sendable (ConnectionRequest) async -> Result<ConnectionReceipt, ConnectionFailure> {
        let http = liveHTTP(session: liveSession())
        return { request in
            await validate(request, http: http, token: { await auth.connectionToken() })
        }
    }
}

extension AppConfig {
    var selectedModel: String { provider == .openai ? model : geminiModel }
    var engineLabel: String { "\(provider.displayName) · \(selectedModel)" }

    func hasSameConnectionSettings(as other: AppConfig) -> Bool {
        guard provider == other.provider else { return false }
        switch provider {
        case .openai:
            return apiKey == other.apiKey && model == other.model && endpoint == other.endpoint &&
                malformedEndpointOverride == other.malformedEndpointOverride
        case .gemini: return geminiProject == other.geminiProject && geminiLocation == other.geminiLocation && geminiModel == other.geminiModel
        }
    }

    /// Stable digest of the settings a Test actually validates. API keys are hashed,
    /// never stored, so editing a key invalidates a persisted receipt.
    var connectionSettingsFingerprint: String {
        let canonical: String
        switch provider {
        case .openai:
            canonical = ["openai", model, endpoint.absoluteString, malformedEndpointOverride ?? "-",
                         Self.digest(apiKey)].joined(separator: "|")
        case .gemini:
            canonical = ["gemini", geminiProject, geminiLocation, geminiModel].joined(separator: "|")
        }
        return Self.digest(canonical)
    }

    private static func digest(_ string: String) -> String {
        SHA256.hash(data: Data(string.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// Last successful API check, persisted next to `config.json`. It is advisory state:
/// restore only when the saved settings (and, for Vertex, the ADC file) still match.
struct PersistedConnectionReceipt: Codable, Equatable, Sendable {
    let provider: String
    let model: String
    let testedAt: Date
    let settingsFingerprint: String
    let adcFingerprint: String?
}

enum ConnectionReceiptStore {
    static func url(alongside configURL: URL) -> URL {
        configURL.deletingLastPathComponent().appendingPathComponent("connection-receipt.json")
    }

    static func load(matching config: AppConfig, configURL: URL,
                     adcURL: URL = VertexTokenProvider.defaultADCURL) -> ConnectionReceipt? {
        guard let data = try? Data(contentsOf: url(alongside: configURL)),
              let persisted = try? decoder.decode(PersistedConnectionReceipt.self, from: data),
              persisted.provider == config.provider.rawValue,
              persisted.model == config.selectedModel,
              persisted.settingsFingerprint == config.connectionSettingsFingerprint,
              persisted.adcFingerprint == adcFingerprint(for: config.provider, at: adcURL) else { return nil }
        return ConnectionReceipt(provider: config.provider, model: persisted.model, testedAt: persisted.testedAt)
    }

    @discardableResult
    static func save(_ receipt: ConnectionReceipt, for config: AppConfig, configURL: URL,
                     adcURL: URL = VertexTokenProvider.defaultADCURL) -> Bool {
        let persisted = PersistedConnectionReceipt(
            provider: receipt.provider.rawValue, model: receipt.model, testedAt: receipt.testedAt,
            settingsFingerprint: config.connectionSettingsFingerprint,
            adcFingerprint: adcFingerprint(for: receipt.provider, at: adcURL))
        guard (try? FileManager.default.createDirectory(at: configURL.deletingLastPathComponent(),
                                                       withIntermediateDirectories: true)) != nil,
              let encoded = try? encoder.encode(persisted) else { return false }
        return (try? encoded.write(to: url(alongside: configURL), options: .atomic)) != nil
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static func adcFingerprint(for provider: TranscriptionProvider, at url: URL) -> String? {
        guard provider == .gemini, let data = try? Data(contentsOf: url) else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
