import Foundation

/// Speak with Echo: reads a text selection aloud as an executive summary,
/// summarised with Gemini and synthesised to speech on Vertex AI.
///
/// This file holds the feature's AppKit-free seam — validation, prompt,
/// endpoints, the two `generateContent` clients and the injectable dependency
/// bundle. The Services handler, the playback controller and the controls panel
/// are separate (`AppDelegate.swift`, `UI/SpeakControlsPanel.swift`).
enum SpeakWithEchoService {
    static let menuName = "Speak with Echo"      // must equal NSServices.NSMenuItem.default
    static let messageName = "speakWithEcho"     // must equal NSServices.NSMessage
}

enum SpeakWithEchoError: Error, Equatable, Sendable {
    case emptySelection
    case selectionTooLong(characterCount: Int)
    case notConfigured
    case busy
    case transportUnavailable
    case api(statusCode: Int, reason: String)
    case malformedResponse
    case emptySummary
    case audioUndecodable       // AVAudioPlayer(data:) could not decode the bytes
    case playbackUnavailable    // decoded, but AVAudioPlayer.play() returned false

    /// Short, user-facing reason suitable for the runtime status line and for
    /// the Services `error` out-parameter.
    var shortReason: String {
        switch self {
        case .emptySelection:
            return "nothing selected"
        case let .selectionTooLong(characterCount):
            return "selection too long (\(characterCount) characters; limit \(SpeakWithEchoSelection.maximumCharacters))"
        case .notConfigured:
            return "gemini_project is not configured"
        case .busy:
            return "already speaking"
        case .transportUnavailable:
            return "network request failed"
        case let .api(statusCode, reason):
            return reason.isEmpty ? "HTTP \(statusCode)" : reason
        case .malformedResponse:
            return "unreadable API response"
        case .emptySummary:
            return "summary was empty"
        case .audioUndecodable:
            return "generated audio could not be decoded"
        case .playbackUnavailable:
            return "audio could not start playing"
        }
    }
}

extension SpeakWithEchoError {
    /// The feature's one auth-failure mapping, mirroring
    /// `VertexGeminiTranscriber.map(authError:)` rather than extracting it from
    /// that working, tested path.
    static func fromVertexAuth(_ error: Error) -> SpeakWithEchoError {
        guard let authError = error as? VertexTokenProvider.VertexAuthError else {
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
        case .malformedTokenResponse:
            return .malformedResponse
        }
    }
}

struct SpeakRequest: Equatable, Sendable {
    let selection: String   // trimmed, non-empty, <= SpeakWithEchoSelection.maximumCharacters
    let project: String     // non-empty
    let location: String    // non-empty
}

/// What the presentation seam reports back, so a decode failure and a start
/// failure cannot be conflated.
enum SpeakPlaybackStart: Equatable, Sendable {
    case started
    case undecodableAudio
    case outputUnavailable
}

enum SpeakWithEchoSelection {
    static let maximumCharacters = 100_000

    /// Trims leading/trailing whitespace and newlines, then rejects an empty or
    /// oversized selection. Nothing else about the selection is inspected — its
    /// language and content are never examined.
    static func validate(_ raw: String) -> Result<String, SpeakWithEchoError> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failure(.emptySelection)
        }

        guard trimmed.count <= maximumCharacters else {
            return .failure(.selectionTooLong(characterCount: trimmed.count))
        }

        return .success(trimmed)
    }
}

/// Synchronous and network-free: emptiness, size, config, busy, in that order.
enum SpeakWithEchoPreflight {
    static func check(
        config: AppConfig?,
        selection: String,
        isBusy: Bool
    ) -> Result<SpeakRequest, SpeakWithEchoError> {
        let trimmed: String
        switch SpeakWithEchoSelection.validate(selection) {
        case let .success(value):
            trimmed = value
        case let .failure(error):
            return .failure(error)
        }

        // `loadForDisplay()` is the right reader here: the speech path is
        // Gemini-based whatever `transcription_provider` says, and requiring
        // only a non-empty project keeps a Gemini-configured, OpenAI-dictating
        // app working.
        guard let config, !config.geminiProject.isEmpty else {
            return .failure(.notConfigured)
        }

        guard !isBusy else {
            return .failure(.busy)
        }

        return .success(
            SpeakRequest(
                selection: trimmed,
                project: config.geminiProject,
                location: config.geminiLocation
            )
        )
    }
}

enum SpeakWithEchoPrompt {
    /// One prompt for every selection length: no threshold, no short-selection
    /// branch, no verbatim mode.
    static let summarize = """
    Summarize the text that follows as an executive summary of roughly one third of its length.
    Keep the main claim and the facts, names and numbers that carry its meaning; drop repetition and
    detail a listener can infer. Write flowing prose that can be read aloud: no headings, no bullet
    points, no markdown, no preamble, no closing remarks, and no reference to these instructions.
    If the text is already too short to compress, return it essentially unchanged.
    Output only the summary.
    """
}

enum SpeakWithEchoEndpoints {
    /// Host is always `aiplatform.googleapis.com`; the `{location}-aiplatform`
    /// form 404s for the `global` location where these models live.
    static let host = "https://aiplatform.googleapis.com"

    static func generateContent(project: String, location: String, model: String) -> URL {
        URL(string:
            "\(host)/v1/projects/\(project)"
            + "/locations/\(location)/publishers/google/models/\(model):generateContent"
        )!
    }
}

/// Summarises the selection with Gemini on Vertex AI, reusing the existing
/// transport idiom and the transcriber's response parsers. Logging and status
/// belong to the coordinator, so nothing here writes them.
struct VertexTextSummarizer: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    typealias TokenProvider = @Sendable () async throws -> String

    /// `DEC-025` names the model unconditionally; `gemini_model` is the
    /// user-editable *transcription* field, so it is deliberately not read here.
    static let model = "gemini-3.5-flash"

    let project: String
    let location: String
    let model: String
    let tokenProvider: TokenProvider
    let dataLoader: DataLoader

    init(config: AppConfig, auth: VertexTokenProvider = VertexTokenProvider(), session: URLSession = .shared) {
        self.init(
            project: config.geminiProject,
            location: config.geminiLocation,
            model: Self.model,
            tokenProvider: { try await auth.accessToken() },
            dataLoader: { request in try await session.data(for: request) }
        )
    }

    init(
        project: String,
        location: String,
        model: String = VertexTextSummarizer.model,
        tokenProvider: @escaping TokenProvider,
        dataLoader: @escaping DataLoader
    ) {
        self.project = project
        self.location = location
        self.model = model
        self.tokenProvider = tokenProvider
        self.dataLoader = dataLoader
    }

    func summarize(_ text: String) async -> Result<String, SpeakWithEchoError> {
        let token: String
        do {
            token = try await tokenProvider()
        } catch {
            return .failure(Self.map(authError: error))
        }

        var request = URLRequest(url: SpeakWithEchoEndpoints.generateContent(project: project, location: location, model: model))
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.requestBody(text: text)

        let responseResult: (Data, URLResponse)
        do {
            responseResult = try await dataLoader(request)
        } catch {
            return .failure(.transportUnavailable)
        }

        let (data, response) = responseResult
        guard let httpResponse = response as? HTTPURLResponse else {
            return .failure(.malformedResponse)
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            let reason = VertexGeminiTranscriber.failureReason(statusCode: httpResponse.statusCode, body: data)
            return .failure(.api(statusCode: httpResponse.statusCode, reason: reason))
        }

        guard let summary = VertexGeminiTranscriber.extractText(from: data) else {
            return .failure(.malformedResponse)
        }

        guard !summary.isEmpty else {
            return .failure(.emptySummary)
        }

        return .success(summary)
    }

    static func requestBody(text: String) -> Data {
        let payload: [String: Any] = [
            "contents": [
                [
                    "role": "user",
                    "parts": [["text": "\(SpeakWithEchoPrompt.summarize)\n\n\(text)"]],
                ],
            ],
            "generationConfig": [
                "temperature": 0,
                "maxOutputTokens": 65536,
                "thinkingConfig": ["thinkingBudget": 0],
            ],
        ]
        return (try? JSONSerialization.data(withJSONObject: payload)) ?? Data()
    }

    static func map(authError: Error) -> SpeakWithEchoError {
        SpeakWithEchoError.fromVertexAuth(authError)
    }
}

/// Synthesises the summary to speech on Vertex AI as one complete audio buffer
/// with one fixed voice. Nothing here writes the diagnostics log or status: the
/// coordinator owns both.
struct VertexSpeechSynthesizer: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    typealias TokenProvider = @Sendable () async throws -> String

    /// The TTS model that returns a complete `audio/wav` part inline.
    static let model = "gemini-3.8-flash-tts"
    /// One fixed built-in voice for everyone: the API selects a voice
    /// explicitly, so "default" means no picker, not an omitted `speechConfig`.
    static let voiceName = "Kore"
    /// TTS generation for a multi-minute summary can exceed URLSession's 60 s default.
    static let requestTimeout: TimeInterval = 180

    let project: String
    let location: String
    let voiceName: String
    let tokenProvider: TokenProvider
    let dataLoader: DataLoader

    init(config: AppConfig, auth: VertexTokenProvider = VertexTokenProvider(), session: URLSession = .shared) {
        self.init(
            project: config.geminiProject,
            location: config.geminiLocation,
            voiceName: Self.voiceName,
            tokenProvider: { try await auth.accessToken() },
            dataLoader: { request in try await session.data(for: request) }
        )
    }

    init(
        project: String,
        location: String,
        voiceName: String = VertexSpeechSynthesizer.voiceName,
        tokenProvider: @escaping TokenProvider,
        dataLoader: @escaping DataLoader
    ) {
        self.project = project
        self.location = location
        self.voiceName = voiceName
        self.tokenProvider = tokenProvider
        self.dataLoader = dataLoader
    }

    func synthesize(_ text: String) async -> Result<Data, SpeakWithEchoError> {
        let token: String
        do {
            token = try await tokenProvider()
        } catch {
            return .failure(Self.map(authError: error))
        }

        var request = URLRequest(url: SpeakWithEchoEndpoints.generateContent(project: project, location: location, model: Self.model))
        request.httpMethod = "POST"
        request.timeoutInterval = Self.requestTimeout
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.requestBody(text: text, voiceName: voiceName)

        let responseResult: (Data, URLResponse)
        do {
            responseResult = try await dataLoader(request)
        } catch {
            return .failure(.transportUnavailable)
        }

        let (data, response) = responseResult
        guard let httpResponse = response as? HTTPURLResponse else {
            return .failure(.malformedResponse)
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            let reason = VertexGeminiTranscriber.failureReason(statusCode: httpResponse.statusCode, body: data)
            return .failure(.api(statusCode: httpResponse.statusCode, reason: reason))
        }

        guard let audio = Self.extractAudio(from: data) else {
            return .failure(.malformedResponse)
        }

        // Playability is decided by the single decode gate downstream; the
        // received format is recorded here because nothing else ever sees it,
        // so an unexpected headerless format stays diagnosable.
        EchoLogger.log("speak_synthesis_audio mime=\(audio.mimeType) bytes=\(audio.bytes.count)")

        return .success(audio.bytes)
    }

    /// Deliberately minimal, per the documented TTS surface: the text models'
    /// `temperature`/`thinkingConfig` are not TTS fields and would 400.
    static func requestBody(text: String, voiceName: String) -> Data {
        let payload: [String: Any] = [
            "contents": [
                [
                    "role": "user",
                    "parts": [["text": text]],
                ],
            ],
            "generationConfig": [
                "responseModalities": ["AUDIO"],
                "speechConfig": [
                    "voiceConfig": [
                        "prebuiltVoiceConfig": ["voiceName": voiceName],
                    ],
                ],
            ],
        ]
        return (try? JSONSerialization.data(withJSONObject: payload)) ?? Data()
    }

    /// Accepts any `audio/*` inline part; whether the bytes are playable is
    /// decided by the caller's decode gate, not here.
    static func extractAudio(from data: Data) -> (mimeType: String, bytes: Data)? {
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
                  let mimeType = inline["mimeType"] as? String,
                  mimeType.hasPrefix("audio/"),
                  let base64 = inline["data"] as? String,
                  let bytes = Data(base64Encoded: base64)
            else {
                continue
            }

            return (mimeType, bytes)
        }

        return nil
    }

    static func map(authError: Error) -> SpeakWithEchoError {
        SpeakWithEchoError.fromVertexAuth(authError)
    }
}

/// The coordinator's injection seam: one closure per stage, so the whole run can
/// be driven offline. The live wiring is added with the presenter it needs.
struct SpeakWithEchoDependencies: Sendable {
    let summarize: @Sendable (String) async -> Result<String, SpeakWithEchoError>
    let synthesize: @Sendable (String) async -> Result<Data, SpeakWithEchoError>
    /// Reports *why* playback could not start, so a decode failure and a start
    /// failure stay distinct: `.undecodableAudio` → `.audioUndecodable`,
    /// `.outputUnavailable` → `.playbackUnavailable`.
    let play: @Sendable (Data) async -> SpeakPlaybackStart
}
