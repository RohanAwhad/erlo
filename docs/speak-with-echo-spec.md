# Spec — INT-006 "Speak with Echo reads a text selection aloud as an executive summary"

Status: reviewer-PASSed (rev 2) · Authority: `.hai/state.yaml` INT-006
(DEC-023..DEC-028), RES-006..RES-008, ASM-001/002/004/005 · Base commit: 574ca50
Rev 2 folds in the 6 spec-review warnings (W1 pin 3.5-flash, W2 empty-selection
surface, W3 pipeline DI init, W4 config source, W5 thinkingBudget scope, W6 HUD
structural test).

## 1. Intent (normative, from `.hai/state.yaml`)

INT-006: *Speak with Echo reads a text selection aloud as an executive summary.*

| id | decision | spec section |
|---|---|---|
| DEC-023 | Reached through a macOS Services menu item on the selection; v1 has no hotkey trigger | R1, R9 |
| DEC-024 | Speak an executive summary of roughly one third of the original, not a verbatim reading | R2, R3 |
| DEC-025 | Start with Gemini, using `gemini-3.5-flash` for the summary step | R2, R4 |
| DEC-026 | Playback offers pause/resume, back 10s, forward 10s, and close | R6, R7 |
| DEC-027 | Play audio only in this release; summary text in the HUD is deferred | R7 (non-goal) |
| DEC-028 | Use the default voice, no voice picker in this release | R5 |

Research/assumptions honored: RES-006 (Vertex serves `gemini-3.8-flash-tts`
returning a complete `audio/wav` inline; the 2.5 preview TTS models return raw
PCM — avoid), RES-007 (Services entry + `MPRemoteCommandCenter` + non-activating
panel), RES-008 (reuse `VertexTokenProvider`/`AppConfig`, dispatch like
`TranscriberFactory`), ASM-001/005 (one request, one file, kept for the session),
ASM-004 (`gemini-3.8-flash-tts` + default voice).

## 2. User-visible behavior (externally verifiable)

1. **R1 — Trigger.** With text selected in any app that exposes Services, the
   right-click **Services ▸ Speak with Echo** item (also in the app menu's
   Services submenu) sends the selection to Echo. Echo need not be frontmost and
   must not steal focus. (DEC-023, RES-007)
2. **R2 — Summarize.** Echo asks `gemini-3.5-flash` on Vertex for an *executive
   summary* of the selection — the gist, not a verbatim reading — targeting
   roughly one third of the original length. (DEC-024, DEC-025)
3. **R3 — Short-selection floor (resolves the open question).** For selections
   too short for "one third" to be meaningful, the summary is at least one concise
   sentence and never padded beyond the source meaning. This is a reversible local
   default (`SD-1`), recorded here, not a new human decision.
4. **R4 — Synthesize.** The summary text is converted to speech with
   `gemini-3.8-flash-tts` on Vertex, which returns a complete WAV. (RES-006)
5. **R5 — Default voice.** The default prebuilt voice is used; no picker. (DEC-028)
6. **R6 — Playback controls.** A small floating panel shows exactly four controls:
   **pause/resume**, **back 10s**, **forward 10s**, **close**. Esc also closes.
   They also respond to the system media keys / Now Playing widget. (DEC-026,
   RES-007)
7. **R7 — Audio only.** The panel plays audio and shows transient status
   ("Summarizing…", "Speaking", errors). It does **not** render the summary text
   (deferred, DEC-027).
8. **R8 — Keep for the session.** Closing the panel stops playback but keeps the
   generated audio file for the session, so the same summary can be replayed
   without re-calling the models. (ASM-005)
9. **R9 — Failure is transparent, never silent.** Post-trigger failures (no Gemini
   project, auth, transport, API, empty audio) each surface an actionable status
   **in the panel** plus a structured `EchoLogger` line. An **empty selection** is
   caught before any panel is shown and reported via the window runtime status +
   a log line (no panel for a no-op trigger). Nothing is swallowed.

### Non-goals (v1)
- No hotkey trigger (DEC-023); no summary-text display (DEC-027); no voice picker
  (DEC-028); no OpenAI speech path (DEC-025 "start with Gemini"); no chunking for
  very long inputs (ASM-001 — single request/file).

## 3. I/O contracts (new code)

All new transcription-style types mirror `VertexGeminiTranscriber`: a
config-based `init`, an explicit dependency `init` (injecting `tokenProvider` +
`dataLoader`), pure static `requestBody`/extraction helpers, and an `async`
method returning a typed `Result`. Host is always `aiplatform.googleapis.com`
(RES-006). The **summary** request pins `thinkingConfig.thinkingBudget = 0`; the
**TTS** request does not (it sets `responseModalities:["AUDIO"]` instead).

Two authority points a builder must not get wrong (from spec review):
- **W1/DEC-025:** `VertexSummarizer` pins the summary model to the constant
  `gemini-3.5-flash` — it must **not** read the user-editable `config.geminiModel`
  (that field is the *transcription* model and changing it must not move the
  summary off 3.5-flash). Only `geminiProject`/`geminiLocation` come from config.
- **W4/SD-2:** `AppDelegate.apply` builds the speak closure from
  `AppConfig.loadForDisplay()` (not readiness-gated `load()`), so Speak works even
  when the selected *transcription* provider is OpenAI; the empty-project guard
  (R9 `notConfigured`) then fires correctly instead of the closure never existing.

```
enum SpeakError: Error, Equatable {        // mirrors TranscriptionError
    case emptySelection
    case notConfigured(String)             // e.g. no Gemini project
    case transportUnavailable
    case api(statusCode: Int, reason: String)
    case malformedResponse
    case audioWriteFailed
    var shortReason: String { ... }        // for the status line
}

struct VertexSummarizer: Sendable {
    init(config: AppConfig, auth: VertexTokenProvider = .init(), session: URLSession = .shared)
    init(project:String, location:String, model:String,
         tokenProvider: @escaping () async throws -> String,
         dataLoader: @escaping (URLRequest) async throws -> (Data, URLResponse))
    static let promptPrefix: String                     // executive-summary + 1/3 + short-floor
    static func requestBody(text: String) -> Data       // generateContent, thinkingBudget 0
    func summarize(text: String) async -> Result<String, SpeakError>
}

struct VertexSpeechSynthesizer: Sendable {
    static let defaultModel = "gemini-3.8-flash-tts"
    init(config: AppConfig, auth: VertexTokenProvider = .init(), session: URLSession = .shared)
    init(project:String, location:String, model:String, voice:String?, ...)
    static func requestBody(text:String, voice:String?) -> Data   // responseModalities:["AUDIO"], speechConfig
    static func extractAudio(from: Data) -> Data?                  // base64 inline audio/* -> bytes
    func synthesize(text: String) async -> Result<Data, SpeakError>
}

struct SpeechPipeline: Sendable {           // summarize -> synthesize -> temp .wav URL
    init(config: AppConfig, auth: VertexTokenProvider = .init(), session: URLSession = .shared)
    init(summarizer: VertexSummarizer, synthesizer: VertexSpeechSynthesizer, hasProject: Bool)  // DI for offline success test
    func speak(text: String) async -> Result<URL, SpeakError>   // guards empty text + empty project
}
enum SpeechFactory {                         // mirrors TranscriberFactory
    static func makeSpeak(config: AppConfig) -> @Sendable (String) async -> Result<URL, SpeakError>
}

@MainActor final class SpeechPlayer {        // AVAudioPlayer wrapper
    @discardableResult func load(url: URL) -> Bool
    func play(); func pause(); func togglePlayPause()
    func skip(_ seconds: TimeInterval); func stop()
    var isPlaying: Bool { get }; var currentTime/duration: TimeInterval { get }
    static func clampedTime(current:TimeInterval, delta:TimeInterval, duration:TimeInterval) -> TimeInterval
}

@MainActor final class SpeechHudController { // non-activating NSPanel, 4 buttons, MPRemoteCommandCenter
    func showStatus(_ text: String)          // transient feedback, no focus steal
    func present(audioURL: URL)              // load + show + play
}
```

Reducer surface (mini-TCA, `AppStore.swift`):
```
AppEvent.speakSelectionRequested(String)     // from the Service callback
AppEffect.speakSelection(text: String)
```
`reduce`: trims the text; empty → `[]` with a "nothing selected" runtime status;
non-empty → `[.speakSelection(text:)]`. The async pipeline + HUD run in
`AppDelegate.apply`, keeping the reducer pure.

Service entry (`AppDelegate`, registered via `NSApp.servicesProvider` +
`NSUpdateDynamicServices`):
```
@objc func speakSelection(_ pasteboard: NSPasteboard, userData: String?,
                          error: AutoreleasingUnsafeMutablePointer<NSString>?)
```
reads `pasteboard.string(forType: .string)` and dispatches
`.speakSelectionRequested(_)`.

## 4. Done-gates / milestones

- **M1 — Speech backend.** `SpeechService.swift` (`SpeakError`, `VertexSummarizer`,
  `VertexSpeechSynthesizer`, `SpeechPipeline`, `SpeechFactory`) + unit tests
  (request bodies, extraction, success/empty/auth/api/transport paths, pipeline
  not-configured + success + short-circuit). `swift build && swift test` green.
- **M2 — Playback + HUD.** `SpeechPlayback.swift` (`SpeechPlayer` + `clampedTime`
  tests), `UI/SpeechHudController.swift` (non-activating panel, 4 controls, Esc,
  `MPRemoteCommandCenter`). Build green; pure seek-clamp math unit-tested, plus a
  lightweight structural assertion that the HUD declares exactly the four controls
  pause/back/forward/close (W6, mirrors `EchoMainMenuTests`).
- **M3 — Trigger + integration.** `AppStore` event/effect + reducer tests;
  `AppDelegate` Service provider + wiring + status/log; `NSServices` added to
  `scripts/package_release.sh` **and** `scripts/install_app.sh`; `README.md`,
  `docs/SETUP.md`, `devlogs.md` updated (incl. the `swift run` dev limitation:
  SwiftPM binaries have no Info.plist, so the Service registers only from the
  installed `.app`). `swift build && swift test` green.

## 5. Acceptance evidence
- `swift build` and `swift test` pass with the new tests (baseline 85 → higher),
  no live network in the suite (all `dataLoader`/`tokenProvider` mocked, as in
  `GeminiTranscriberTests`).
- Every normative R traces to an INT-006 decision (table in §1).
- Info.plist of a packaged build contains the `NSServices` `speakSelection` entry
  (grep check on the generated plist).

## 6. Local decisions (SD, reversible)
- **SD-1** short-selection floor (R3).
- **SD-2** Speak always uses Vertex/Gemini regardless of the *transcription*
  provider selection (DEC-025 "start with Gemini"); it reuses the configured
  `gemini_project`/`gemini_location` and ADC. No project configured → `R9`
  not-configured status.
- **SD-3** `gemini-3.8-flash-tts` + a single fixed default prebuilt voice
  (`Kore`), no picker (DEC-028). A named voice verified to return `audio/wav` is
  used in preference to omitting `speechConfig` (whose default-voice behavior was
  not verified), so the feature reliably produces audio. `requestBody` still
  omits `speechConfig` when the voice is `nil`, keeping that path open and tested
  for future flexibility.
