import AVFoundation
import Foundation

/// Speak with Echo: reads a text selection aloud as an executive summary,
/// summarised with Gemini and synthesised to speech on Vertex AI.
///
/// This file holds the feature's AppKit-free seam — validation, prompt,
/// endpoints, the two `generateContent` clients, the injectable dependency
/// bundle, the playback controller and the coordinator. AppKit itself stays in
/// the UI file: the Services handler is `AppDelegate.swift` and the panel plus
/// the presenter are `UI/SpeakControlsPanel.swift`.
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
/// transport idiom and the transcriber's response parsers. Status belongs to the
/// coordinator and failures are logged there; the only line this file writes is
/// the synthesiser's `speak_synthesis_audio` record, which exists because the
/// received mime type is visible nowhere else.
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
/// be driven offline. `live` is the production wiring.
struct SpeakWithEchoDependencies: Sendable {
    let summarize: @Sendable (String) async -> Result<String, SpeakWithEchoError>
    let synthesize: @Sendable (String) async -> Result<Data, SpeakWithEchoError>
    /// Reports *why* playback could not start, so a decode failure and a start
    /// failure stay distinct: `.undecodableAudio` → `.audioUndecodable`,
    /// `.outputUnavailable` → `.playbackUnavailable`.
    let play: @Sendable (Data) async -> SpeakPlaybackStart

    /// The live wiring: one ADC token provider and one shared session behind both
    /// `generateContent` calls, and a playback step that hops to the main actor
    /// because the presenter is `@MainActor` while this closure is `@Sendable`.
    static func live(
        project: String,
        location: String,
        presenter: SpeakAudioPresenter
    ) -> SpeakWithEchoDependencies {
        let auth = VertexTokenProvider()
        let session = URLSession.shared
        let summarizer = VertexTextSummarizer(
            project: project,
            location: location,
            tokenProvider: { try await auth.accessToken() },
            dataLoader: { request in try await session.data(for: request) }
        )
        let synthesizer = VertexSpeechSynthesizer(
            project: project,
            location: location,
            tokenProvider: { try await auth.accessToken() },
            dataLoader: { request in try await session.data(for: request) }
        )

        return SpeakWithEchoDependencies(
            summarize: { text in await summarizer.summarize(text) },
            synthesize: { text in await synthesizer.synthesize(text) },
            play: { data in await MainActor.run { presenter.play(data) } }
        )
    }
}

// MARK: - Playback seam

/// The player seam the four control behaviours drive, so pause/resume, the ±10 s
/// seeks and the end-of-track rules are unit-testable with a fake player instead
/// of a window server. One protocol, one conformance — not a hierarchy.
protocol SpeakAudioPlaying: AnyObject {
    var currentTime: TimeInterval { get set }
    var duration: TimeInterval { get }
    var isPlaying: Bool { get }

    // `AVAudioPlayer.play()` is `open func play() -> Bool`, so the requirement has to
    // match that signature — a `() -> ()` requirement does not conform. The return is
    // discardable at the call sites that only start audio.
    @discardableResult func play() -> Bool
    func pause()
    func stop()
}

extension AVAudioPlayer: SpeakAudioPlaying {}

enum SpeakPlaybackPosition {
    /// `DEC-026`'s "10 seconds".
    static let skipInterval: TimeInterval = 10

    /// Pure and total: the target is clamped to `[0, duration]`, and `reachedEnd`
    /// describes the *target*, not the direction. Only `skipForward` acts on it, so a
    /// backward seek in a zero-duration track returning `(0, true)` is inert by
    /// contract.
    static func seek(
        current: TimeInterval,
        delta: TimeInterval,
        duration: TimeInterval
    ) -> (target: TimeInterval, reachedEnd: Bool) {
        let boundedDuration = max(duration, 0)
        let target = min(max(current + delta, 0), boundedDuration)
        return (target, target >= boundedDuration)
    }
}

/// Owns one player and the four control behaviours. No AppKit, so the seek,
/// pause/resume and end-of-track rules are testable with a fake player. End-of-track
/// is one-shot: `onEndOfTrack` fires at most once per playback, whichever route
/// triggered it.
@MainActor
final class SpeakPlaybackController {
    private let player: SpeakAudioPlaying
    private let onEndOfTrack: () -> Void

    private(set) var didEnd = false

    init(player: SpeakAudioPlaying, onEndOfTrack: @escaping () -> Void) {
        self.player = player
        self.onEndOfTrack = onEndOfTrack
    }

    var pauseResumeTitle: String {
        player.isPlaying ? "Pause" : "Resume"
    }

    /// Pause keeps the position; resume continues from it. A player parked at the end
    /// is ended instead of resumed: measured, `play()` there restarts the track from
    /// the beginning with no callback, which `SD-005` forbids as an accidental replay.
    func togglePauseResume() {
        guard !didEnd else {
            return
        }

        guard player.isPlaying else {
            if atEnd() {
                end()
            } else {
                player.play()
            }
            return
        }

        player.pause()
    }

    /// Clamped at 0; never changes the play/pause state.
    func skipBackward(by delta: TimeInterval) {
        guard !didEnd else {
            return
        }

        player.currentTime = SpeakPlaybackPosition.seek(
            current: player.currentTime,
            delta: -delta,
            duration: player.duration
        ).target
    }

    /// Clamps to `duration`. While playing, a target at the end ends the track here
    /// rather than waiting for the delegate: measured, the seek applies but the
    /// playhead then wraps to 0 and replays the whole track, with the delegate firing
    /// only about a full track later. While paused it only clamps — no signal, and the
    /// panel stays open.
    func skipForward(by delta: TimeInterval) {
        guard !didEnd else {
            return
        }

        let target = SpeakPlaybackPosition.seek(
            current: player.currentTime,
            delta: delta,
            duration: player.duration
        )
        player.currentTime = target.target

        if target.reachedEnd, player.isPlaying {
            end()
        }
    }

    /// The delegate path: the natural end of the track while playing.
    func handlePlaybackFinished() {
        end()
    }

    /// The Close control: stops playback and ends the track.
    func close() {
        end()
    }

    private func atEnd() -> Bool {
        player.currentTime >= max(player.duration, 0)
    }

    /// The one-shot end-of-track guard: the first route wins, every later one is inert.
    private func end() {
        guard !didEnd else {
            return
        }

        didEnd = true
        player.stop()
        onEndOfTrack()
    }
}

enum SpeakControlsLayout {
    /// Exactly the four control titles, in order. The pause/resume title is the
    /// toggle's own label — a fixed control title, never selection or summary content
    /// — and the panel has no other text-bearing view (`R-011`).
    static func titles(pauseResumeTitle: String) -> [String] {
        [pauseResumeTitle, "Back 10s", "Forward 10s", "Close"]
    }
}

// MARK: - Coordinator

/// Owns one run: pre-flight, the busy flag, the two network stages and the hand-off to
/// the presenter. It is the **sole** writer of stage statuses and of the one diagnostic
/// failure line per failure, so both channels are injectable and a test can observe
/// them without touching the diagnostics log.
@MainActor
final class SpeakWithEchoCoordinator {
    private let presenter: SpeakAudioPresenter
    private let onStatus: (String) -> Void
    private let log: (String) -> Void
    private let loadConfig: () -> AppConfig?
    private let makeDependencies: (SpeakRequest, SpeakAudioPresenter) -> SpeakWithEchoDependencies
    private let isPlaybackActive: () -> Bool

    /// Set on acceptance, cleared by `playbackDidEnd()` or by a failure that happens
    /// before playback starts.
    private(set) var isSpeaking = false

    /// `makeDependencies: nil` means the live wiring
    /// (`SpeakWithEchoDependencies.live(project:location:presenter:)`);
    /// `isPlaybackActive: nil` means `{ presenter.isPlaying }`.
    init(
        presenter: SpeakAudioPresenter,
        onStatus: @escaping (String) -> Void,
        log: @escaping (String) -> Void = { EchoLogger.log($0) },
        loadConfig: @escaping () -> AppConfig? = { AppConfig.loadForDisplay() },
        makeDependencies: ((SpeakRequest, SpeakAudioPresenter) -> SpeakWithEchoDependencies)? = nil,
        isPlaybackActive: (() -> Bool)? = nil
    ) {
        self.presenter = presenter
        self.onStatus = onStatus
        self.log = log
        self.loadConfig = loadConfig
        self.makeDependencies = makeDependencies ?? { request, presenter in
            SpeakWithEchoDependencies.live(project: request.project, location: request.location, presenter: presenter)
        }
        self.isPlaybackActive = isPlaybackActive ?? { presenter.isPlaying }
    }

    /// The busy window covers the whole run — the network stages **and** playback — so
    /// a missed completion hook cannot silently unblock it.
    func busy() -> Bool {
        isSpeaking || isPlaybackActive()
    }

    /// Called through the presenter's `onPlaybackEnded` hook exactly once per playback.
    func playbackDidEnd() {
        isSpeaking = false
    }

    /// Synchronous pre-flight, then a detached run. On `.failure` the single diagnostic
    /// line and the single status for the rejection have already been written, so the
    /// caller only has to forward `error.shortReason` to its `error` out-parameter.
    func start(selection: String) -> Result<SpeakRequest, SpeakWithEchoError> {
        switch SpeakWithEchoPreflight.check(config: loadConfig(), selection: selection, isBusy: busy()) {
        case let .failure(error):
            // Reported, but the flag is deliberately left alone: a rejection of a second
            // invocation must not unblock the run already in flight.
            reportFailure(error)
            return .failure(error)
        case let .success(request):
            presenter.onPlaybackEnded = { [weak self] in
                self?.playbackDidEnd()
            }
            isSpeaking = true
            run(request)
            return .success(request)
        }
    }

    private func run(_ request: SpeakRequest) {
        let dependencies = makeDependencies(request, presenter)

        Task { @MainActor in
            transition(to: "Status: summarizing selection…", logLine: "speak_with_echo_stage=summarizing")

            let summaryResult = await dependencies.summarize(request.selection)
            let summary: String
            switch summaryResult {
            case let .success(text):
                summary = text
            case let .failure(error):
                failRun(error)
                return
            }

            transition(to: "Status: generating speech…", logLine: "speak_with_echo_stage=synthesizing")

            let audioResult = await dependencies.synthesize(summary)
            let audio: Data
            switch audioResult {
            case let .success(bytes):
                audio = bytes
            case let .failure(error):
                failRun(error)
                return
            }

            let playback = await dependencies.play(audio)
            switch playback {
            case .started:
                transition(
                    to: "Status: speaking (Pause, Back 10s, Forward 10s, Close)",
                    logLine: "speak_with_echo_stage=speaking"
                )
            case .undecodableAudio:
                failRun(.audioUndecodable)
            case .outputUnavailable:
                failRun(.playbackUnavailable)
            }
        }
    }

    /// One status and one diagnostic line per stage transition. `SD-011`: lengths,
    /// statuses and reasons only — never the selection, the summary or the audio.
    private func transition(to status: String, logLine: String) {
        log(logLine)
        onStatus(status)
    }

    /// One failure line and one status per failure.
    private func reportFailure(_ error: SpeakWithEchoError) {
        let reason = error.shortReason
        log("speak_with_echo_failed reason=\(reason)")
        onStatus("Status: speak with echo failed - \(reason)")
    }

    /// A run that failed before playback clears the busy flag, so a rejected run does
    /// not block every later one.
    private func failRun(_ error: SpeakWithEchoError) {
        isSpeaking = false
        reportFailure(error)
    }
}
