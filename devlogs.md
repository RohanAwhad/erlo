## 2026-02-21

### Phase: Swift MVP bootstrap

- Initialized Swift executable package for `superwhisper`.
- Implemented global `left control` hold detection via event tap.
- Implemented press-to-record and release-to-stop flow with `AVAudioRecorder`.
- Added OpenAI multipart transcription request (`/v1/audio/transcriptions`).
- Added direct paste-to-cursor behavior using pasteboard + simulated `Cmd+V`.
- Added first-run permission prompting for microphone and accessibility.
- Added README with run/permission instructions.

### Phase: Menu bar app + install flow

- Switched hotkey from `left control` to `right option` (hold-to-record, release-to-transcribe).
- Converted runtime to a menu bar app lifecycle (`NSApplication` + app delegate).
- Added app menu with quick actions (open privacy settings, quit).
- Added config fallback file support at `~/Library/Application Support/SuperWhisper/config.json`.
- Added installer script `scripts/install_app.sh` to create `~/Applications/SuperWhisper.app`.
- Added optional login auto-start wiring via `./scripts/install_app.sh --launch-at-login`.

### Phase: Rename app identity

- Renamed app-facing name from `SuperWhisper` to `Echo`.
- Updated app support config directory to `~/Library/Application Support/Echo/config.json`.
- Updated installer-generated app bundle name to `~/Applications/Echo.app`.

### Phase: Discoverability improvements

- Added startup notification (`Echo is running`) after monitor initialization.
- Updated menu bar item icon to a visible waveform/mic symbol with text fallback.
- Kept a strongly retained app delegate instance to stabilize menu bar lifecycle.

### Phase: Window UI + in-app API key entry

- Replaced menu bar-first UX with a regular app window UI.
- Added secure API key input and save flow directly in app (`NSSecureTextField`).
- Added explicit UI actions to request microphone/accessibility and refresh status.
- Updated runtime status text to show ready/error/permission state in-window.
- Switched package executable identity to `Echo` and updated installer build path.
- Added ad-hoc codesign in installer to keep stable bundle identity for TCC.

### Phase: Diagnostics + hotkey reliability

- Added in-app `Run Diagnostics` button with pass/fail checks for config, monitor startup, and audio capture.
- Added diagnostics logging to `~/logs/echo_diagnostics.log`.
- Added hotkey event counters (`down/up`) to permission status text for live validation.
- Added runtime status updates on key-down/key-up (`recording` -> `transcribing` -> `ready`).
- Expanded option-key detection to accept both right-option and left-option keycodes.

### Phase: Background hotkey improvements

- Added polling-based key-state backend (`CGEventSource.keyState`) in addition to event tap/monitors.
- Added backend visibility in UI permission line and diagnostics output.
- Added clearer status transitions with capture byte count during transcription.
- Updated accessibility label behavior to show fallback-active state when hotkey events are observed.

### Phase: Active-window text insertion

- Added direct Unicode text injection to the active cursor target (works better in terminal and background app focus).
- Kept previous clipboard + `Cmd+V` approach as a fallback path.
- Added logging of frontmost app and insertion method for debugging paste behavior.

### Phase: Poll release debounce

- Added polling release debounce (4 consecutive `up` polls) before firing `onKeyUp`.
- Kept immediate `onKeyUp` for event-driven backends (`CGEventTap` / `NSEvent flagsChanged`).
- This reduces false short recordings caused by transient poll-state flapping while key is still held.

### Phase: Output-path diagnostics

- Added `Run Output Test` UI action to isolate cursor insertion without needing transcription.
- Added explicit post-event/listen-event access indicators in diagnostics and runtime permission line.
- Added output-path logging for AX/post/listen access and frontmost app during text insertion.

### Phase: Right-option stability refinement

- Switched hotkey registration to right-option key only for key-down activation.
- Changed release behavior to require poll-confirmed stable-up before firing `onKeyUp`.
- Event-source `keyUp` signals are now treated as release candidates, with final release confirmed by poll to avoid false quick-release while key remains held.

## 2026-02-22

### Phase: Functional state model + behavior-first tests

- Added a single `AppState` root object for runtime state (`config`, hotkey counters/backend, monitoring flag, permission/runtime/diagnostics text).
- Added pure behavior helpers for app gating/status derivation (`AppBehavior`) and dictation transitions (`DictationBehavior`).
- Refactored `EchoAppDelegate.refreshState` to use pure behavior functions for monitoring decisions and all status text generation.
- Refactored `DictationController` to use explicit `DictationState` (`idle`/`recording`/`transcribing`) instead of scattered booleans.
- Added injectable network boundary in `OpenAITranscriber` (`dataLoader`) with `URLSession` default for production.

### Phase: Automated test baseline (no manual verification required)

- Added `EchoTests` target in `Package.swift` and fixture resources under `Tests/EchoTests/Fixtures`.
- Added behavior tests for app readiness/monitoring/status text in `Tests/EchoTests/AppBehaviorTests.swift`.
- Added behavior tests for key-down/key-up dictation decisions in `Tests/EchoTests/DictationBehaviorTests.swift`.
- Added multipart body unit test in `Tests/EchoTests/MultipartBodyTests.swift`.
- Added transcriber fixture-backed tests in `Tests/EchoTests/OpenAITranscriberTests.swift`.
- Verified with `swift test` (all tests passing).

### Phase: Event-driven app state store

- Added `AppStore` + `AppReducer` with explicit `AppEvent` and `AppEffect` contracts in `Sources/superwhisper/AppStore.swift`.
- Expanded `AppState` to persist environment/permission snapshot values used for deterministic text derivation.
- Refactored `EchoAppDelegate` to dispatch refresh/hotkey/diagnostic events through `AppStore` and render from store state.
- Moved monitor start/stop decisions to reducer-emitted effects and added effect application wiring in app delegate.
- Added sequence behavior tests for event flows in `Tests/EchoTests/AppStoreFlowTests.swift`.
- Added `runtimeOverrideUpdated` event to update runtime status text directly from dictation callbacks without re-reading environment state.

### Phase: Dictation runtime seams + controller behavior tests

- Added `DictationDependencies` to separate dictation state transitions from runtime side effects (recording, transcription, output, file I/O, clock).
- Updated `DictationController` to consume injected dependencies while keeping the existing live initializer for app runtime.
- Marked runtime carriers as `Sendable` where needed for safe actor crossing (`AudioRecorder`, `TextPaster.OutputResult`, `DictationDependencies`).
- Added behavior tests for controller-level flows in `Tests/EchoTests/DictationControllerBehaviorTests.swift` (busy-on-reentry, short-hold ignore, valid-hold transcribe/output/ready).

### Phase: Effect-driven permissions/diagnostics/output-test flows

- Added new `AppEffect` paths for permission prompts, diagnostics execution, and output-test preparation/execution.
- Added new `AppEvent` transitions for diagnostics completion and output-test scheduling/completion (`outputTestPrepared`, `outputTestCompleted`).
- Refactored app delegate button handlers to dispatch events instead of invoking imperative handlers directly.
- Centralized effect execution in app delegate `apply(effects:)` while keeping reducer logic pure.

### Phase: Module split from monolith source file

- Split `Sources/superwhisper/superwhisper.swift` into focused modules:
  - `Sources/superwhisper/AppDelegate.swift`
  - `Sources/superwhisper/DictationController.swift`
  - `Sources/superwhisper/Transcriber.swift`
  - `Sources/superwhisper/HotkeyMonitor.swift`
  - `Sources/superwhisper/UI/EchoWindowController.swift`
  - `Sources/superwhisper/Logging.swift`
- Removed the old monolithic `Sources/superwhisper/superwhisper.swift` file.

### Phase: Store/effect integration behavior coverage expansion

- Expanded `Tests/EchoTests/AppStoreFlowTests.swift` to cover permission-request effects, diagnostics request/completion, and output-test request/prepare/complete event sequences.
- Verified event-to-effect contracts plus final state expectations for diagnostics/output pathways.

## 2026-10-01

### Phase: Restore standard Edit menu (fix API key paste)

- Root cause: the app built no `NSMenu` at all, so AppKit had no key-equivalent binding for Cmd+V. Typing worked (direct key input) but paste/copy/cut/select-all silently did nothing in the API key field; Cmd+Q was also unbound.
- Added `Sources/superwhisper/UI/EchoMainMenu.swift` building the application menu (About/Hide/Quit) and an Edit menu (Undo/Redo/Cut/Copy/Paste/Select All) with standard key equivalents routed through the responder chain.
- Wired it via `NSApplication.shared.mainMenu` in `EchoApp.main()`.
- Made `EchoWindowController` the window delegate and vend an `UndoManager` so the Undo/Redo items are enabled rather than permanently greyed out.
- Added `Tests/EchoTests/EchoMainMenuTests.swift` guarding the Edit menu bindings (paste -> Cmd+V -> `paste:` with nil target).
- Verified with `swift build` and `swift test` (34 tests passing).

### Phase: Surface transcription failures (diagnostics honesty)

- `OpenAITranscriber.transcribe` now returns `Result<String, TranscriptionError>` instead of an optional, distinguishing unreadable audio, transport failure, HTTP API failure, and malformed response.
- API failures are now written to `~/logs/echo_diagnostics.log` with status, short reason, and response body. Previously the error body went to stdout only, so a five-week quota outage was completely invisible in-app.
- Failure reason prefers OpenAI's specific `code` (`credit_balance_exhausted`, `invalid_api_key`) over the broader `type` (`invalid_request_error`).
- `DictationController` now reports `Status: transcription failed - <reason>` instead of the generic `Status: no transcription returned`.
- `GlobalModifierMonitor` exposes `hasEventTap` / `hasGlobalMonitor` / `hasEventDrivenBackend`; diagnostics now report PASS only when an event-driven backend actually started, replacing the previous check that could never fail because the poll backend always starts.
- Test coverage 34 -> 39 tests (added failure/logging and empty-transcript cases).

### Phase: Honest output-path reporting

- `TextPaster` now gates on `CGPreflightPostEventAccess()`. Without post-event access the synthetic keystrokes are silently dropped, so the previous code reported `method=unicode` for a paste that never happened.
- Replaced the stringly-typed `OutputResult.method` with an `OutputMethod` enum (`unicode` / `cmdv_fallback` / `clipboard_only`) so the diagnostics values are stable and typo-proof.
- Clipboard-only output now surfaces an actionable status: `Status: copied to clipboard - grant Accessibility to type automatically`, instead of implying the text was inserted.
- `pasteAtCursor` takes an injectable `canPostEvents` flag so the no-permission path is unit-testable without touching the real event stream.
- Test coverage 39 -> 42 tests.

### Phase: Permission recovery runbook

- Root-caused the post-rebuild permission loss: `install_app.sh` signs the bundle ad-hoc, so TCC identifies it by cdhash and any rebuild that changes the binary orphans every grant.
- Established that `CGPreflightPostEventAccess()` reads a **separate** TCC service from Accessibility. Once orphaned it is treated as denied rather than not-determined, so `CGRequestPostEventAccess()` silently stops re-prompting and the Accessibility pane toggle cannot revive it.
- Recorded the working recovery order: `tccutil reset Accessibility|PostEvent|ListenEvent` -> relaunch -> Request Accessibility -> **relaunch again** -> verify. The second relaunch is required because `CGPreflight*Access()` is cached per process at launch.
- Confirmed an identical rebuild (nothing to compile) preserves permissions, since the cdhash is unchanged.
- Added `docs/troubleshooting-permissions.md` and linked it from the README.
- Added `/logs/` to `.gitignore`.
- Known rough edge at the time: the `Request Accessibility` button no-opped when Accessibility was already granted but PostEvent or ListenEvent was missing — precisely the post-rebuild state it is needed for.

### Phase: Fix the Request Accessibility button

- Added pure `PermissionGuidance.paneToOpen(...)`, which resolves which System Settings pane fixes the remaining gap. Accessibility (covering PostEvent, required for typing) takes priority over Input Monitoring (release latency only).
- The button now requests each permission independently, then opens that pane and reports what is still missing, instead of silently doing nothing once `AXIsProcessTrusted()` is already true.
- Added `PermissionPane` carrying the `x-apple.systempreferences:...?Privacy_*` URLs.
- Test coverage 42 -> 48 tests.

### Phase: Stable code signing so permissions survive rebuilds

- Root cause of the recurring permission loss: `install_app.sh` signed ad-hoc, and an ad-hoc signature has no certificate, so TCC identifies the app by the binary cdhash — which changes on every rebuild and orphans all four grants.
- `install_app.sh` now signs with a detected `Apple Development` identity (override via `ECHO_SIGNING_IDENTITY`) and falls back to ad-hoc with an explicit warning when no identity exists.
- Verified the designated requirement is now `identifier "com.echo.app" and certificate leaf[subject.CN] = "Apple Development: ..."` with `TeamIdentifier=X4S29CEYYG`, i.e. stable across rebuilds rather than content-hashed. `codesign --verify` reports valid and satisfying its DR.
- Documented the ad-hoc vs certificate trade-off, how to check which mode is active, and the two remaining re-grant cases (switching signing modes, renewing the certificate).

### Phase: Documentation accuracy pass

- Corrected stale claims in `AGENTS.md`, which is now tracked and is the first thing an agent reads:
  - the main source path pointed at `Sources/superwhisper/superwhisper.swift`, deleted back in `4635e0f`;
  - the test status claimed no `Tests/` directory while `Tests/EchoTests` holds 48 tests;
  - the file-organization guidance still described the codebase as "largely single-file".
- Replaced the flat source path with the actual module list.
- Documented the signing model and the TCC failure mode in the Run section, so an agent facing a broken hotkey or missing cursor insertion reads `docs/troubleshooting-permissions.md` before assuming a code bug.

### Phase: Second transcription provider (Gemini on Vertex AI)

- Added a user-selectable transcription provider (OpenAI or Gemini-on-Vertex), so Echo works on either a personal OpenAI key or the company's Vertex access. Motivated by the OpenAI project having no transcription-model access (403 model_not_found).
- Tracked under HAI Change Set `change.gemini_provider` (intent delta `intent.gemini_provider.20261001`, IR r2); checkpoints record intent/reconciliation/contract/implementation/verification/reconciliation.
- Config: `AppConfig`/`PersistedConfig` gained `transcription_provider` + `gemini_project`/`gemini_location`/`gemini_model`; `openai_*` retained. Per-provider readiness (OpenAI needs a key; Gemini needs a project, which defaults) so a Gemini-only user without an OpenAI key still runs.
- Fixed the pre-existing `AppConfig.save` clobber: it is now read-modify-write, so saving the API key no longer discards provider/model/endpoint/gemini fields. Load/save are path-parameterized so tests never touch the real config.
- `VertexTokenProvider` (actor): mints Google OAuth tokens from the ADC `authorized_user` file by refreshing directly against `oauth2.googleapis.com/token` (no `gcloud` subprocess), cached until ~60s before expiry. Verified a manual refresh is ~0.15s vs ~0.8-1.1s for the subprocess.
- `VertexGeminiTranscriber`: inline base64 audio to `aiplatform.googleapis.com .../locations/<loc>/...:generateContent` (host is always `aiplatform.googleapis.com`; `{location}-aiplatform` 404s for `global`), `thinkingBudget: 0`, terse verbatim dictation prompt. Conforms to the existing seam `(URL) async -> Result<String, TranscriptionError>`.
- `TranscriberFactory` selects the transcriber by provider; `DictationController` now takes a provider-agnostic transcribe closure plus a `providerLabel`, and names the provider in failure status/log (e.g. `Gemini (Vertex) transcription failed - PERMISSION_DENIED`).
- UI: provider dropdown that persists the choice and rebuilds monitoring so the next dictation uses the new backend.
- Default Gemini model `gemini-2.5-flash` (~1.3s measured) for interactive latency; overridable.
- Tests 48 -> 71 (AppConfig clobber/round-trip, VertexAuth refresh+cache+errors, GeminiTranscriber parse/flow/mapping, provider-attributed failure). Live acceptance confirmed: real transcriber via real ADC returned an exact transcript from lightwell-devel in 1.24s.

### Phase: Shareable release (first-run env seeding + v0.1.0 DMG)

- Packaging for friends: `scripts/package_release.sh` builds the arm64 release, assembles `dist/Echo.app`, signs it (Apple Development, `ECHO_SIGNING_IDENTITY` override), runs `codesign --verify --deep --strict`, and wraps it in `dist/Echo-<version>.dmg` (drag-to-Applications, prints sha256). `/dist/` is gitignored. Signed but not notarized, so release notes cover the one-time `xattr -dr com.apple.quarantine` (or System Settings ▸ Open Anyway).
- First-run seeding: when `config.json` is absent, `ShellEnvSeed` reads `~/.zshenv` -> `~/.zprofile` -> `~/.zshrc` (later assignments win) plus the launch environment, and seeds `openai_api_key` from `OPENAI_API_KEY`, `gemini_project` from `GOOGLE_CLOUD_PROJECT`/`GCLOUD_PROJECT`/`CLOUDSDK_CORE_PROJECT`, `gemini_location` from `GOOGLE_VERTEX_LOCATION`/`VERTEX_LOCATION`/`GOOGLE_CLOUD_LOCATION`. Provider becomes gemini when a project is found, else openai. Only literal assignments are parsed (no command substitution); seeded values never overwrite an existing config; the outcome is logged as `env_seed ...`.
- Removed the baked-in `lightwell-devel` Gemini default: a hardcoded company project would silently send another user's audio there. `gemini_project` is now required for the Gemini provider (seeded from env or set in config.json); OpenAI flow unchanged.
- `AppConfig.write` made internal so the seeder reuses the same atomic write path.
- Tests 71 -> 78 (ShellEnvSeed parsing/mapping/precedence/no-clobber; AppConfig readiness updated for the required project).
- Docs: SETUP.md gains "Install from a prebuilt release (friends)" and §10.1 seeding reference; README updated.
- Distribution: GitHub draft release `v0.1.0` on the private repo with the DMG attached (friends must be collaborators to download).

### Phase: Provider-conditional settings UI + Vertex field editing

- The window now shows only the selected provider's fields: OpenAI -> API key box + Save API Key; Gemini -> project/location/model + Save Gemini Settings. Both states verified live via window captures.
- Added `AppConfig.save(geminiProject:geminiLocation:geminiModel:)`: read-modify-write, rejects an empty project, and an emptied location/model reverts to the default instead of persisting a blank.
- Prefill chain is persisted config -> shell profile/env scan -> defaults: added `ShellEnvSeed.scanValuesAtDefaultPaths()` (+ `openAIKey`/`geminiProject` accessors) and `AppConfig.loadForDisplay(from:)` (not readiness-gated), plus an `app_prefill ...` launch log line. This also un-sticks pre-blank-default configs: the project box shows the zshrc/env project for a one-click save.
- Saving the Gemini fields rebuilds monitoring (mirrors provider switching), so the next dictation uses the new values.
- Default Gemini model `gemini-2.5-flash` -> `gemini-3.5-flash` (constant, UI default, docs, tests).
- Tests 78 -> 84.

### Phase: Release v0.2.0

- Bumped the release version to 0.2.0 (package_release.sh default, install_app.sh bundle version/build) on top of the provider-conditional settings UI.
- Published `v0.2.0` with the DMG on the private repo; removed the superseded `v0.1.0` draft.

### Phase: SETUP.md now leads with the release install

- Replaced the clone-and-build setup flow in `docs/SETUP.md` with the release DMG install at §5 (download, drag to Applications, `xattr` de-quarantine, launch). Source-build details (`swift build`/`test`, `install_app.sh`, signing) reduced to a pointer at §4 to `AGENTS.md`.
- §3 prerequisites trimmed to release users (macOS + Apple Silicon + `gcloud` for Gemini); repo map refreshed (ShellEnvSeed.swift, package_release.sh, 84 tests).
- Section numbering preserved, so existing references (README §5/§10.1, release notes §9) stay valid.
- README/AGENTS.md pointer text updated; AGENTS.md gains ShellEnvSeed + package_release.sh and an `ECHO_VERSION` note.

### Phase: Release v0.2.1 (API key box width cap)

- The OpenAI API key field is now a fixed 460 pt wide, centered box: a long pasted key no longer stretches the layout. Verified live in the OpenAI provider state with a real long key prefilled, with zero Auto Layout conflicts on stderr.
- Version bumped to 0.2.1 (package_release.sh default, bundle 0.2.1/build 3); published `v0.2.1` with the DMG on the private repo.

### Phase: Release v0.2.2 (Request Input Monitoring button)

- Added a dedicated **Request Input Monitoring** button: it calls `CGRequestListenEventAccess()`, and when macOS silently ignores the request (stale TCC record after a rebuild) it falls back to opening the Input Monitoring pane — same stale-record handling as the Accessibility button.
- Wired through the established permission flow: new `AppEvent.inputMonitoringPermissionRequestTapped` -> `AppEffect.requestInputMonitoringPermission` (test coverage mirrors the Accessibility event test).
- Found in the field: a friend installing from the DMG needed the Input Monitoring grant but nothing in the UI pointed at it; the old button only surfaced it indirectly via the Accessibility flow's pane priority.
- Verified live: button renders in the permissions row, no Auto Layout conflicts. Tests 84 -> 85.
- Version bumped to 0.2.2 (bundle 0.2.2/build 4); published `v0.2.2` with the DMG.

### Phase: Intent checkpoint + Project IR refresh

- Captured the project's human intent in `.hai/state.yaml` (the checkpoint-intent format): 8 intents, 28 decisions, 6 instructions, 33 evidence records, all quotes verified verbatim against the session log. INT-001..INT-005 (two providers, release distribution, credential setup, permission buttons, docs) are `completed`; INT-006 ("Speak with Echo": selection -> executive summary -> audio) is `active` and unimplemented.
- The checkpoint viewer/scripts now live in `.hai/` (`npm run dev` for the dashboard, `npm run validate-state` / `verify-quotes` for checks). `scripts/fetch-dsh-session.ts` reads DSH session logs, since `fetch-session.ts` expects an opencode database.
- Refreshed the Project IR at HEAD as `obs.refresh.head.20261002` (r3 -> r4, 32 -> 44 nodes): added the release packager + un-notarized DMG path, first-run shell seeding, provider-conditional window fields, the three permission request buttons, the TCC relaunch constraint, and the certificate-signing / seed-precedence / no-notarization decisions.
- Corrected three nodes whose observations no longer held: the baked-in company Gemini default (removed), the `gemini-2.5-flash` model default (now `gemini-3.5-flash`), and the `config.save` clobber wording (fixed). Observed deltas may only patch an observation facet, so the current behavior is stated by refined child nodes (`decision.gemini_default_model`, `decision.provider_conditional_fields`).
- Open question carried in the intent doc: what a spoken summary should do for very short selections, where "one third of the original" is not a useful instruction.

## 2026-10-02

### Phase: Speak with Echo (INT-006): backend seam, playback controls, Services wiring

- Shipped the `INT-006` vertical slice: select text in any app, `Services ▸ Speak with Echo`, and Echo speaks an executive summary (~1/3 length) of that selection. Trigger is the Services item only — no hotkey, no media keys, no global event tap, and no permission beyond what dictation already needs.
- `Sources/superwhisper/SpeakWithEcho.swift` (AppKit-free): selection validation + pre-flight (empty / >100 000 chars / no `gemini_project` / busy), the one prompt, `aiplatform.googleapis.com` endpoints, and two `generateContent` clients — summary on `gemini-3.5-flash`, TTS on `gemini-3.8-flash-tts` with the single fixed voice `Kore` (`speechConfig.voiceConfig.prebuiltVoiceConfig`) and a 180 s timeout. Both calls use the persisted `gemini_location` and the existing `VertexTokenProvider` ADC token; the response parsers (`extractText`, `failureReason`) are reused, not copied.
- Playback seam: one `SpeakAudioPlaying` protocol with `extension AVAudioPlayer: SpeakAudioPlaying {}` (the requirement must be `@discardableResult func play() -> Bool` to conform at all), the pure clamped `SpeakPlaybackPosition.seek`, and `SpeakPlaybackController` with the four behaviours and a **one-shot** end-of-track guard. Ownership per case is deliberate: the delegate covers the natural end; the controller covers a forward seek that lands at the end **while playing** (measured on this platform: the seek applies, then the playhead wraps to 0 and replays the whole track, with the delegate firing only about a full track later) and a resume parked at the end (`play()` there restarts from the beginning with no callback). A forward seek to the end while **paused** only clamps — the panel stays open and the player stays paused.
- `@MainActor SpeakWithEchoCoordinator` owns pre-flight, the busy flag, both network stages and the single writer role for statuses and failure log lines (both injectable, so tests record instead of appending to `~/logs/echo_diagnostics.log`). The busy window spans the whole run: `isSpeaking || presenter.isPlaying`, released by the presenter's `onPlaybackEnded` hook. A pre-flight rejection reports but deliberately does **not** clear the flag, so a rejected second invocation cannot unblock the run already in flight.
- `Sources/superwhisper/UI/SpeakControlsPanel.swift`: `SpeakPanelConfiguration` (extracted so the pinned AppKit configuration is assertable without a window server), `SpeakControlsPanel` (`.nonactivatingPanel` + `.titled`, `.floating`, `hidesOnDeactivate = false`, `[.canJoinAllSpaces, .fullScreenAuxiliary]`, `canBecomeKey`, shown with `orderFrontRegardless()`), and `SpeakAudioPresenter` — the one `AVAudioPlayer`, the panel, the four control actions and the `audioPlayerDidFinishPlaying` hook with the `guard player === self.player` foreign-player guard.
- `AppDelegate.swift`: `registerServicesProvider()` (`NSApp.servicesProvider = self`), the `@objc speakWithEcho(_:userData:error:)` handler with the optional pointee `AutoreleasingUnsafeMutablePointer<NSString?>` (`NSString **` starts nil; the non-optional form traps on a test caller), the test-only `init(speakCoordinator:presenter:)`, and the coordinator's status routed through the existing `refreshState(runtimeOverride:)` path. Pre-flight rejections set the error out-parameter, but macOS console-logs it rather than alerting it, so the status line and the diagnostics log remain the only user-visible channels.
- `scripts/install_app.sh` and `scripts/package_release.sh` both declare the same `NSServices` array (`NSMessage` = `speakWithEcho`, `NSMenuItem.default` = `Speak with Echo`, `NSPortName` = `${APP_NAME}`, send types `NSStringPboardType` + `public.utf8-plain-text`). The rendered arrays are identical across the two install paths (verified by extracting each heredoc, expanding it and diffing the parsed arrays).
- Tests 85 → 141: 53 offline rows for the seam, the coordinator, the playback controller, the panel configuration and the Services handler, plus 3 `ECHO_LIVE_SPEAK=1`-gated live cases (summary, playable WAV, short-selection probe) that are counted as skipped in a default run. Default suite stays offline: every network and playback path is injected.
- Known limits recorded rather than papered over: audible/visible behaviour (the four controls really pausing and seeking, cross-app panel ordering, dismissal at the natural end) is a manual checklist item, and a failure that happens after the selector has returned (auth, HTTP, decode) has no channel other than the log line and the status line.
- Two disclosed edge observations, both conforming to the pinned boundaries: `trimmingCharacters(in: .whitespacesAndNewlines)` keeps invisible-but-not-whitespace scalars (`U+180E`, `U+2060`, `U+FEFF`), so an invisible-only selection is accepted; and an `audio/*` inline part whose `data` is the empty string yields empty bytes from `extractAudio` and fails later at the single decode gate as `audioUndecodable`.
