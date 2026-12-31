import Foundation

/// "Speak with Erlo": turn a text selection into a short spoken executive
/// summary. Two Vertex `generateContent` calls, both on
/// `aiplatform.googleapis.com` and reusing the same ADC token + project/location
/// as the dictation transcriber (see `VertexGeminiTranscriber`):
///   1. `gemini-3.5-flash` summarizes the text (~1/3 length, gist not verbatim),
///   2. `gemini-3.8-flash-tts` synthesizes the summary into a complete WAV.
/// The summary model is intentionally pinned and does NOT follow the
/// user-editable `AppConfig.geminiModel` (that is the transcription model).

enum SpeakError: Error, Equatable {
    case emptySelection
    case notConfigured(String)
    case transportUnavailable
    case api(statusCode: Int, reason: String)
    case malformedResponse
    case audioWriteFailed

    /// Short, user-facing reason for the playback panel's status line.
    var shortReason: String {
        switch self {
        case .emptySelection:
            return "nothing selected"
        case let .notConfigured(reason):
            return reason
        case .transportUnavailable:
            return "network request failed"
        case let .api(statusCode, reason):
            return reason.isEmpty ? "HTTP \(statusCode)" : reason
        case .malformedResponse:
            return "unreadable API response"
        case .audioWriteFailed:
            return "could not save speech audio"
        }
    }

    /// Maps a Vertex auth failure onto an actionable `SpeakError`, mirroring
    /// `VertexGeminiTranscriber.map(authError:)` but in this feature's error type.
    static func map(authError: Error) -> SpeakError {
        guard let authError = authError as? VertexTokenProvider.VertexAuthError else {
            return .transportUnavailable
        }

        switch authError {
        case .adcMissing:
            return .api(statusCode: 401, reason: "gemini auth: ADC missing (run: gcloud auth application-default login)")
        case .adcUnreadable:
            return .api(statusCode: 401, reason: "gemini auth: ADC unreadable")
        case let .unsupportedCredentialType(type):
            return .api(statusCode: 401, reason: "gemini auth: unsupported ADC type \(type)")
        case let .refreshFailed(statusCode, reason):
            return .api(statusCode: statusCode, reason: "gemini auth: \(reason)")
        case .malformedTokenResponse, .nonHTTP:
            return .malformedResponse
        case .transportUnavailable, .timeout, .credentialContextChanged:
            return .transportUnavailable
        }
    }
}

/// Summarizes selected text via `gemini-3.5-flash` on Vertex AI.
struct VertexSummarizer: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    typealias TokenProvider = @Sendable () async throws -> String

    /// Pinned by DEC-025; deliberately independent of `AppConfig.geminiModel`.
    static let summaryModel = "gemini-3.5-flash"

    let project: String
    let location: String
    let model: String
    let tokenProvider: TokenProvider
    let dataLoader: DataLoader

    /// Asks for the gist, not a verbatim reading (DEC-024), at roughly one third
    /// the length, with a one-sentence floor for very short input (SD-1, the
    /// resolved open question). Output is plain spoken prose: no markdown,
    /// headings, or bullet points, since it is going straight to text-to-speech.
    static let promptPrefix = """
    You are preparing a short spoken briefing. Write an executive summary of the \
    text below: capture the key points and takeaways in your own words rather than \
    reading it back verbatim. Aim for about one third of the original length; if the \
    text is already very short, use a single concise sentence and never pad it. \
    Write plain spoken prose in the same language as the text, with no markdown, \
    no headings, no bullet points, and no preamble like "Here is the summary". \
    Output only the summary.

    TEXT:
    """

    init(config: AppConfig, auth: VertexTokenProvider = VertexTokenProvider(), session: URLSession = .shared) {
        self.project = config.geminiProject
        self.location = config.geminiLocation
        self.model = Self.summaryModel
        self.tokenProvider = { try await auth.accessToken() }
        self.dataLoader = { request in try await session.data(for: request) }
    }

    init(
        project: String,
        location: String,
        model: String = VertexSummarizer.summaryModel,
        tokenProvider: @escaping TokenProvider,
        dataLoader: @escaping DataLoader
    ) {
        self.project = project
        self.location = location
        self.model = model
        self.tokenProvider = tokenProvider
        self.dataLoader = dataLoader
    }

    func summarize(text: String) async -> Result<String, SpeakError> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failure(.emptySelection)
        }

        let token: String
        do {
            token = try await tokenProvider()
        } catch {
            let mapped = SpeakError.map(authError: error)
            ErloLogger.log("speak_failed stage=auth op=summarize reason=\(mapped.shortReason)")
            return .failure(mapped)
        }

        var request = URLRequest(url: Self.endpointURL(project: project, location: location, model: model))
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.requestBody(text: trimmed)

        let responseResult: (Data, URLResponse)
        do {
            responseResult = try await dataLoader(request)
        } catch {
            ErloLogger.log("speak_failed stage=transport op=summarize error=\(error.localizedDescription)")
            return .failure(.transportUnavailable)
        }

        let (data, response) = responseResult
        guard let httpResponse = response as? HTTPURLResponse else {
            return .failure(.malformedResponse)
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            let reason = VertexGeminiTranscriber.failureReason(statusCode: httpResponse.statusCode, body: data)
            ErloLogger.log("speak_failed stage=api op=summarize status=\(httpResponse.statusCode) reason=\(reason)")
            return .failure(.api(statusCode: httpResponse.statusCode, reason: reason))
        }

        guard let summary = VertexGeminiTranscriber.extractText(from: data), !summary.isEmpty else {
            ErloLogger.log("speak_failed stage=decode op=summarize status=\(httpResponse.statusCode)")
            return .failure(.malformedResponse)
        }

        return .success(summary)
    }

    static func endpointURL(project: String, location: String, model: String) -> URL {
        URL(string:
            "https://aiplatform.googleapis.com/v1/projects/\(project)"
            + "/locations/\(location)/publishers/google/models/\(model):generateContent"
        )!
    }

    static func requestBody(text: String) -> Data {
        let payload: [String: Any] = [
            "contents": [
                [
                    "role": "user",
                    "parts": [["text": "\(promptPrefix)\n\(text)"]],
                ],
            ],
            "generationConfig": [
                "temperature": 0,
                "maxOutputTokens": 2048,
                "thinkingConfig": ["thinkingBudget": 0],
            ],
        ]
        return (try? JSONSerialization.data(withJSONObject: payload)) ?? Data()
    }
}

/// Synthesizes speech from text via `gemini-3.8-flash-tts` on Vertex AI, which
/// returns a complete `audio/wav` part inline (RES-006 — no PCM/WAV assembly).
struct VertexSpeechSynthesizer: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    typealias TokenProvider = @Sendable () async throws -> String

    static let defaultModel = "gemini-3.8-flash-tts"
    /// A single fixed prebuilt voice, no picker (DEC-028). Verified live to
    /// return `audio/wav` on `gemini-3.8-flash-tts`.
    static let defaultVoice = "Kore"

    let project: String
    let location: String
    let model: String
    let voice: String?
    let tokenProvider: TokenProvider
    let dataLoader: DataLoader

    init(config: AppConfig, auth: VertexTokenProvider = VertexTokenProvider(), session: URLSession = .shared) {
        self.project = config.geminiProject
        self.location = config.geminiLocation
        self.model = Self.defaultModel
        self.voice = Self.defaultVoice
        self.tokenProvider = { try await auth.accessToken() }
        self.dataLoader = { request in try await session.data(for: request) }
    }

    init(
        project: String,
        location: String,
        model: String = VertexSpeechSynthesizer.defaultModel,
        voice: String? = VertexSpeechSynthesizer.defaultVoice,
        tokenProvider: @escaping TokenProvider,
        dataLoader: @escaping DataLoader
    ) {
        self.project = project
        self.location = location
        self.model = model
        self.voice = voice
        self.tokenProvider = tokenProvider
        self.dataLoader = dataLoader
    }

    func synthesize(text: String) async -> Result<Data, SpeakError> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failure(.emptySelection)
        }

        let token: String
        do {
            token = try await tokenProvider()
        } catch {
            let mapped = SpeakError.map(authError: error)
            ErloLogger.log("speak_failed stage=auth op=synthesize reason=\(mapped.shortReason)")
            return .failure(mapped)
        }

        var request = URLRequest(url: VertexSummarizer.endpointURL(project: project, location: location, model: model))
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.requestBody(text: trimmed, voice: voice)

        let responseResult: (Data, URLResponse)
        do {
            responseResult = try await dataLoader(request)
        } catch {
            ErloLogger.log("speak_failed stage=transport op=synthesize error=\(error.localizedDescription)")
            return .failure(.transportUnavailable)
        }

        let (data, response) = responseResult
        guard let httpResponse = response as? HTTPURLResponse else {
            return .failure(.malformedResponse)
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            let reason = VertexGeminiTranscriber.failureReason(statusCode: httpResponse.statusCode, body: data)
            ErloLogger.log("speak_failed stage=api op=synthesize status=\(httpResponse.statusCode) reason=\(reason)")
            return .failure(.api(statusCode: httpResponse.statusCode, reason: reason))
        }

        guard let audio = Self.extractAudio(from: data), !audio.isEmpty else {
            ErloLogger.log("speak_failed stage=decode op=synthesize status=\(httpResponse.statusCode)")
            return .failure(.malformedResponse)
        }

        return .success(audio)
    }

    static func requestBody(text: String, voice: String?) -> Data {
        var generationConfig: [String: Any] = [
            "responseModalities": ["AUDIO"],
        ]
        if let voice, !voice.isEmpty {
            generationConfig["speechConfig"] = [
                "voiceConfig": ["prebuiltVoiceConfig": ["voiceName": voice]],
            ]
        }

        let payload: [String: Any] = [
            "contents": [
                [
                    "role": "user",
                    "parts": [["text": text]],
                ],
            ],
            "generationConfig": generationConfig,
        ]
        return (try? JSONSerialization.data(withJSONObject: payload)) ?? Data()
    }

    /// Returns the decoded bytes of the first inline `audio/*` part of the first
    /// candidate (the completed WAV), or nil when no audio part is present.
    static func extractAudio(from data: Data) -> Data? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]]
        else {
            return nil
        }

        for part in parts {
            guard let inline = part["inlineData"] as? [String: Any],
                  let mime = inline["mimeType"] as? String,
                  mime.hasPrefix("audio/"),
                  let encoded = inline["data"] as? String,
                  let decoded = Data(base64Encoded: encoded)
            else {
                continue
            }
            return decoded
        }
        return nil
    }
}

/// Chains summarize -> synthesize -> a temp WAV file on disk. The file is kept
/// for the session so the playback panel can replay without re-calling the
/// models (ASM-005); cleanup is left to the OS temp dir.
struct SpeechPipeline: Sendable {
    let summarizer: VertexSummarizer
    let synthesizer: VertexSpeechSynthesizer
    let hasProject: Bool
    let temporaryDirectory: URL

    init(config: AppConfig, auth: VertexTokenProvider = VertexTokenProvider(), session: URLSession = .shared) {
        self.summarizer = VertexSummarizer(config: config, auth: auth, session: session)
        self.synthesizer = VertexSpeechSynthesizer(config: config, auth: auth, session: session)
        self.hasProject = !config.geminiProject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        self.temporaryDirectory = FileManager.default.temporaryDirectory
    }

    init(summarizer: VertexSummarizer, synthesizer: VertexSpeechSynthesizer, hasProject: Bool,
         temporaryDirectory: URL = FileManager.default.temporaryDirectory) {
        self.summarizer = summarizer
        self.synthesizer = synthesizer
        self.hasProject = hasProject
        self.temporaryDirectory = temporaryDirectory
    }

    func speak(text: String) async -> Result<URL, SpeakError> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failure(.emptySelection)
        }
        guard hasProject else {
            return .failure(.notConfigured("set a Gemini project id in Erlo to use Speak with Erlo"))
        }

        let summary: String
        switch await summarizer.summarize(text: trimmed) {
        case let .success(text):
            summary = text
        case let .failure(error):
            return .failure(error)
        }

        let audio: Data
        switch await synthesizer.synthesize(text: summary) {
        case let .success(data):
            audio = data
        case let .failure(error):
            return .failure(error)
        }

        let url = temporaryDirectory
            .appendingPathComponent("erlo-speak-\(UUID().uuidString).wav")
        guard (try? audio.write(to: url, options: .atomic)) != nil else {
            ErloLogger.log("speak_failed stage=write bytes=\(audio.count)")
            return .failure(.audioWriteFailed)
        }

        ErloLogger.log("speak_ok summary_chars=\(summary.count) audio_bytes=\(audio.count) file=\(url.lastPathComponent)")
        return .success(url)
    }
}

/// Builds the backend-agnostic speak closure, mirroring `TranscriberFactory`.
/// v1 always uses Vertex/Gemini (DEC-025), independent of the transcription
/// provider selection.
enum SpeechFactory {
    static func makeSpeak(config: AppConfig) -> @Sendable (String) async -> Result<URL, SpeakError> {
        let pipeline = SpeechPipeline(config: config)
        return { await pipeline.speak(text: $0) }
    }
}
