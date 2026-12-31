import Darwin
import Foundation

enum TranscriptionProvider: String, Codable, CaseIterable, Sendable {
    case openai
    case gemini

    var displayName: String {
        switch self {
        case .openai:
            return "OpenAI"
        case .gemini:
            return "Gemini (Vertex)"
        }
    }
}

enum ConfigPersistenceFailure: Error, Equatable, Sendable {
    case invalidExistingConfig
    case invalidProviderSettings
    case writeFailed
}

struct AppConfig: Equatable, Sendable {
    let provider: TranscriptionProvider
    // OpenAI
    let apiKey: String
    let model: String
    let endpoint: URL
    // Dictation retains its legacy URL fallback; Test must not silently use that fallback.
    let malformedEndpointOverride: String?
    // Gemini on Vertex AI
    let geminiProject: String
    let geminiLocation: String
    let geminiModel: String
    /// Opt-in live preview. Default off: one transcription request at release, no 3s preview calls.
    let liveTranscriptionEnabled: Bool

    static let defaultModel = "gpt-4o-mini-transcribe"
    static let defaultEndpoint = "https://api.openai.com/v1/audio/transcriptions"
    /// No default project: a hardcoded one would silently send another user's
    /// audio to this developer's company project. Seeded from the shell
    /// environment (see `ShellEnvSeed`) or set in `config.json`.
    static let defaultGeminiProject = ""
    static let defaultGeminiLocation = "global"
    static let defaultGeminiModel = "gemini-3.5-flash"

    static let configFileURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/\(LegacyIdentity.supportDirectoryName)/config.json")

    init(
        provider: TranscriptionProvider = .openai,
        apiKey: String = "",
        model: String? = nil,
        endpoint: URL? = nil,
        geminiProject: String? = nil,
        geminiLocation: String? = nil,
        geminiModel: String? = nil,
        malformedEndpointOverride: String? = nil,
        liveTranscriptionEnabled: Bool = false
    ) {
        self.provider = provider
        self.apiKey = apiKey
        self.model = model ?? Self.defaultModel
        self.endpoint = endpoint ?? URL(string: Self.defaultEndpoint)!
        self.malformedEndpointOverride = malformedEndpointOverride
        self.geminiProject = geminiProject ?? Self.defaultGeminiProject
        self.geminiLocation = geminiLocation ?? Self.defaultGeminiLocation
        self.geminiModel = geminiModel ?? Self.defaultGeminiModel
        self.liveTranscriptionEnabled = liveTranscriptionEnabled
    }

    init(persisted: PersistedConfig) {
        let endpoint = persisted.endpoint.flatMap(URL.init(string:))
        self.init(
            provider: TranscriptionProvider(rawValue: persisted.provider ?? "") ?? .openai,
            apiKey: persisted.apiKey ?? "",
            model: persisted.model,
            endpoint: endpoint,
            geminiProject: persisted.geminiProject,
            geminiLocation: persisted.geminiLocation,
            geminiModel: persisted.geminiModel,
            malformedEndpointOverride: endpoint == nil ? persisted.endpoint : nil,
            liveTranscriptionEnabled: persisted.liveTranscriptionEnabled ?? false
        )
    }

    /// Whether the selected provider has the minimum configuration to run.
    /// OpenAI needs an API key; Gemini needs a project (which has a default).
    var isReady: Bool {
        switch provider {
        case .openai:
            return !apiKey.isEmpty
        case .gemini:
            return !geminiProject.isEmpty
        }
    }

    static func load() -> AppConfig? {
        load(from: configFileURL)
    }

    static func load(from url: URL) -> AppConfig? {
        guard let fileData = try? Data(contentsOf: url),
              let persisted = try? JSONDecoder().decode(PersistedConfig.self, from: fileData)
        else {
            return nil
        }

        let config = AppConfig(persisted: persisted)
        return config.isReady ? config : nil
    }

    /// Like `load(from:)` but not gated on readiness, so the window can
    /// display seeded/edited values (with defaults applied) even while the
    /// config is not runnable yet.
    static func loadForDisplay() -> AppConfig? {
        loadForDisplay(from: configFileURL)
    }

    static func loadForDisplay(from url: URL) -> AppConfig? {
        guard let fileData = try? Data(contentsOf: url),
              let persisted = try? JSONDecoder().decode(PersistedConfig.self, from: fileData)
        else {
            return nil
        }

        return AppConfig(persisted: persisted)
    }

    /// Persists the OpenAI API key without disturbing any other field
    /// (read-modify-write). Returns false for an empty key.
    static func save(apiKey: String) -> Bool {
        save(apiKey: apiKey, to: configFileURL)
    }

    static func save(apiKey: String, to url: URL) -> Bool {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            return false
        }

        return withConfigLock(at: url) {
            guard var persisted = try? readPersisted(from: url).get() else { return false }
            persisted.apiKey = trimmedKey
            return write(persisted, to: url)
        }
    }

    /// Persists the selected provider without disturbing any other field.
    /// Does not require an API key, so a Gemini-only user can switch providers.
    static func save(provider: TranscriptionProvider) -> Bool {
        save(provider: provider, to: configFileURL)
    }

    static func save(provider: TranscriptionProvider, to url: URL) -> Bool {
        withConfigLock(at: url) {
            guard var persisted = try? readPersisted(from: url).get() else { return false }
            persisted.provider = provider.rawValue
            return write(persisted, to: url)
        }
    }

    /// Persists the Gemini/Vertex settings without disturbing any other field.
    /// Returns false for an empty project id (the provider requires one).
    /// An emptied location or model falls back to the default rather than
    /// persisting a blank string.
    static func save(geminiProject: String, geminiLocation: String, geminiModel: String) -> Bool {
        save(geminiProject: geminiProject, geminiLocation: geminiLocation, geminiModel: geminiModel, to: configFileURL)
    }

    static func save(geminiProject: String, geminiLocation: String, geminiModel: String, to url: URL) -> Bool {
        let trimmedProject = geminiProject.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedProject.isEmpty else {
            return false
        }

        let trimmedLocation = geminiLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = geminiModel.trimmingCharacters(in: .whitespacesAndNewlines)

        return withConfigLock(at: url) {
            guard var persisted = try? readPersisted(from: url).get() else { return false }
            persisted.geminiProject = trimmedProject
            persisted.geminiLocation = trimmedLocation.isEmpty ? nil : trimmedLocation
            persisted.geminiModel = trimmedModel.isEmpty ? nil : trimmedModel
            return write(persisted, to: url)
        }
    }

    static func save(draft: SetupDraft, to url: URL) -> Result<AppConfig, ConfigPersistenceFailure> {
        withConfigLock(at: url) {
            readPersisted(from: url).flatMap { persisted in
                var updated = persisted
                let normalized = draft.config(preserving: AppConfig(persisted: persisted), normalize: true)
                guard normalized.isReady else { return .failure(.invalidProviderSettings) }
                updated.provider = draft.provider.rawValue
                switch draft.provider {
                case .openai: updated.apiKey = normalized.apiKey
                case .gemini:
                    updated.geminiProject = normalized.geminiProject
                    updated.geminiLocation = normalized.geminiLocation
                    updated.geminiModel = normalized.geminiModel
                }
                guard write(updated, to: url) else { return .failure(.writeFailed) }
                return .success(AppConfig(persisted: updated))
            }
        }
    }

    static func loadLoginPreference(from url: URL) -> Result<Bool?, ConfigPersistenceFailure> {
        readPersisted(from: url).map(\.launchAtLogin)
    }

    static func save(liveTranscriptionEnabled: Bool, to url: URL) -> Result<Void, ConfigPersistenceFailure> {
        withConfigLock(at: url) {
            readPersisted(from: url).flatMap { persisted in
                var updated = persisted
                updated.liveTranscriptionEnabled = liveTranscriptionEnabled
                return write(updated, to: url) ? .success(()) : .failure(.writeFailed)
            }
        }
    }

    static func save(launchAtLogin: Bool, to url: URL) -> Result<Void, ConfigPersistenceFailure> {
        withConfigLock(at: url) {
            readPersisted(from: url).flatMap { persisted in
                var updated = persisted
                updated.launchAtLogin = launchAtLogin
                return write(updated, to: url) ? .success(()) : .failure(.writeFailed)
            }
        }
    }

    static func configLockFileURL(for url: URL) -> URL {
        url.deletingLastPathComponent().appendingPathComponent(".\(url.lastPathComponent).lock")
    }

    /// Serializes read-modify-write of the shared config file. `.atomic` stops torn
    /// reads, but without a lock two Erlo writers can still lose each other's fields.
    /// The installer and shell-env seeding bypass this lock (the installer writes
    /// atomically), so this is not full cross-process coordination. Not reentrant:
    /// a nested save on the same URL would deadlock, so keep save calls flat.
    private static func withConfigLock<T>(at url: URL, _ body: () -> T) -> T {
        let lockURL = configLockFileURL(for: url)
        try? FileManager.default.createDirectory(at: lockURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        // O_CLOEXEC keeps spawned helpers (e.g. launchctl) from inheriting the lock fd.
        let descriptor = open(lockURL.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { return body() }
        defer {
            _ = flock(descriptor, LOCK_UN)
            _ = close(descriptor)
        }
        // Fall through unlocked only on non-EINTR errors (e.g. unsupported filesystem);
        // locking is a best-effort field-preservation guard, not a data-safety gate.
        while flock(descriptor, LOCK_EX) == -1, errno == EINTR {}
        return body()
    }

    private static func readPersisted(from url: URL) -> Result<PersistedConfig, ConfigPersistenceFailure> {
        guard FileManager.default.fileExists(atPath: url.path) else { return .success(PersistedConfig()) }
        guard let data = try? Data(contentsOf: url),
              let persisted = try? JSONDecoder().decode(PersistedConfig.self, from: data) else {
            return .failure(.invalidExistingConfig)
        }
        return .success(persisted)
    }

    static func write(_ persisted: PersistedConfig, to url: URL) -> Bool {
        let directory = url.deletingLastPathComponent()
        guard (try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)) != nil else {
            return false
        }

        guard let encoded = try? JSONEncoder().encode(persisted) else {
            return false
        }

        return (try? encoded.write(to: url, options: .atomic)) != nil
    }
}

struct PersistedConfig: Codable {
    var provider: String?
    var apiKey: String?
    var model: String?
    var endpoint: String?
    var geminiProject: String?
    var geminiLocation: String?
    var geminiModel: String?
    var launchAtLogin: Bool?
    var liveTranscriptionEnabled: Bool?

    init(
        provider: String? = nil,
        apiKey: String? = nil,
        model: String? = nil,
        endpoint: String? = nil,
        geminiProject: String? = nil,
        geminiLocation: String? = nil,
        geminiModel: String? = nil,
        launchAtLogin: Bool? = nil,
        liveTranscriptionEnabled: Bool? = nil
    ) {
        self.provider = provider
        self.apiKey = apiKey
        self.model = model
        self.endpoint = endpoint
        self.geminiProject = geminiProject
        self.geminiLocation = geminiLocation
        self.geminiModel = geminiModel
        self.launchAtLogin = launchAtLogin
        self.liveTranscriptionEnabled = liveTranscriptionEnabled
    }

    enum CodingKeys: String, CodingKey {
        case provider = "transcription_provider"
        case apiKey = "openai_api_key"
        case model = "openai_transcription_model"
        case endpoint = "openai_transcription_endpoint"
        case geminiProject = "gemini_project"
        case geminiLocation = "gemini_location"
        case geminiModel = "gemini_model"
        case launchAtLogin = "launch_at_login"
        case liveTranscriptionEnabled = "live_transcription_enabled"
    }
}

enum TranscriptionError: Error, Equatable {
    case audioUnreadable
    case transportUnavailable
    case api(statusCode: Int, reason: String)
    case malformedResponse

    /// Short, user-facing reason suitable for the runtime status line.
    var shortReason: String {
        switch self {
        case .audioUnreadable:
            return "captured audio unreadable"
        case .transportUnavailable:
            return "network request failed"
        case let .api(statusCode, reason):
            return reason.isEmpty ? "HTTP \(statusCode)" : reason
        case .malformedResponse:
            return "unreadable API response"
        }
    }
}

struct OpenAIErrorEnvelope: Decodable {
    struct Payload: Decodable {
        let message: String?
        let type: String?
        let code: String?
    }

    let error: Payload
}

struct OpenAITranscriber: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    let config: AppConfig
    let dataLoader: DataLoader

    init(config: AppConfig, session: URLSession = .shared) {
        self.init(config: config) { request in
            try await session.data(for: request)
        }
    }

    init(config: AppConfig, dataLoader: @escaping DataLoader) {
        self.config = config
        self.dataLoader = dataLoader
    }

    static func mimeType(for audioURL: URL) -> String {
        switch audioURL.pathExtension.lowercased() {
        case "wav": return "audio/wav"
        case "mp3": return "audio/mpeg"
        default: return "audio/m4a"
        }
    }

    func transcribe(audioURL: URL) async -> Result<String, TranscriptionError> {
        guard let fileData = try? Data(contentsOf: audioURL) else {
            ErloLogger.log("transcription_failed stage=file_read file=\(audioURL.lastPathComponent)")
            return .failure(.audioUnreadable)
        }

        var request = URLRequest(url: config.endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = MultipartBody.make(
            boundary: boundary,
            model: config.model,
            fileName: audioURL.lastPathComponent,
            fileData: fileData,
            mimeType: Self.mimeType(for: audioURL)
        )

        let responseResult: (Data, URLResponse)
        do {
            responseResult = try await dataLoader(request)
        } catch {
            ErloLogger.log("transcription_failed stage=transport error=\(error.localizedDescription)")
            return .failure(.transportUnavailable)
        }

        let (data, response) = responseResult
        guard let httpResponse = response as? HTTPURLResponse else {
            ErloLogger.log("transcription_failed stage=response_not_http")
            return .failure(.malformedResponse)
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            let reason = Self.failureReason(statusCode: httpResponse.statusCode, body: data)
            let flattenedBody = body.replacingOccurrences(of: "\n", with: " ")
            print("OpenAI API error (\(httpResponse.statusCode)): \(body)")
            ErloLogger.log("transcription_failed provider=openai stage=api status=\(httpResponse.statusCode) reason=\(reason) body=\(flattenedBody)")
            return .failure(.api(statusCode: httpResponse.statusCode, reason: reason))
        }

        guard let decoded = try? JSONDecoder().decode(TranscriptionResponse.self, from: data) else {
            ErloLogger.log("transcription_failed stage=decode status=\(httpResponse.statusCode)")
            return .failure(.malformedResponse)
        }

        return .success(decoded.text)
    }

    /// Prefers OpenAI's specific `code` (e.g. `invalid_api_key`,
    /// `credit_balance_exhausted`) over the broader `type`
    /// (e.g. `invalid_request_error`), falling back to the raw HTTP status.
    private static func failureReason(statusCode: Int, body: Data) -> String {
        guard let envelope = try? JSONDecoder().decode(OpenAIErrorEnvelope.self, from: body) else {
            return "HTTP \(statusCode)"
        }

        if let code = envelope.error.code, !code.isEmpty {
            return code
        }

        if let type = envelope.error.type, !type.isEmpty {
            return type
        }

        return "HTTP \(statusCode)"
    }
}

struct TranscriptionResponse: Decodable {
    let text: String
}

/// Builds the backend-agnostic transcribe closure for the configured provider,
/// so the DictationController never knows which backend it is using.
enum TranscriberFactory {
    static func makeTranscribe(
        config: AppConfig
    ) -> @Sendable (URL) async -> Result<String, TranscriptionError> {
        switch config.provider {
        case .openai:
            let transcriber = OpenAITranscriber(config: config)
            return { await transcriber.transcribe(audioURL: $0) }
        case .gemini:
            let transcriber = VertexGeminiTranscriber(config: config)
            return { await transcriber.transcribe(audioURL: $0) }
        }
    }
}

enum MultipartBody {
    static func make(
        boundary: String,
        model: String,
        fileName: String,
        fileData: Data,
        mimeType: String
    ) -> Data {
        var body = Data()

        body.append(string: "--\(boundary)\r\n")
        body.append(string: "Content-Disposition: form-data; name=\"model\"\r\n\r\n")
        body.append(string: "\(model)\r\n")

        body.append(string: "--\(boundary)\r\n")
        body.append(string: "Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n")
        body.append(string: "Content-Type: \(mimeType)\r\n\r\n")
        body.append(fileData)
        body.append(string: "\r\n")

        body.append(string: "--\(boundary)--\r\n")
        return body
    }
}

private extension Data {
    mutating func append(string: String) {
        if let data = string.data(using: .utf8) {
            append(data)
        }
    }
}
