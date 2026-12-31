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

### Phase: Speak with Echo (INT-006) — text selection → spoken executive summary

- New feature: select text in any app, right-click **Services ▸ Speak with Echo**, and Echo reads back a short executive summary. Implemented via the hai-implement-intent pipeline (spec writer/reviewer PASS → M1/M2/M3 builder/reviewer PASS).
- Two Vertex `generateContent` calls, reusing the dictation ADC/token + project/location: `gemini-3.5-flash` summarizes (~1/3 length, gist not verbatim, one-sentence floor for short input — resolves the open question), then `gemini-3.8-flash-tts` returns a complete inline `audio/wav`. The 2.5 preview TTS models (raw PCM) are deliberately avoided. The summary model is pinned and does NOT follow the user-editable `gemini_model` (DEC-025).
- `SpeechService.swift`: `SpeakError`, `VertexSummarizer`, `VertexSpeechSynthesizer`, `SpeechPipeline` (summarize→synthesize→temp .wav), `SpeechFactory.makeSpeak` — mirrors `VertexGeminiTranscriber`/`TranscriberFactory` (config + DI inits, typed `Result`, pure request-body/extraction helpers).
- `SpeechPlayback.swift` + `UI/SpeechHudController.swift`: `AVAudioPlayer` wrapper with pure `clampedTime` seek math; non-activating floating `NSPanel` with four controls (back 10s / play-pause / forward 10s / close), Esc-to-close, mirrored onto `MPRemoteCommandCenter` + Now Playing. Audio only, no summary text (DEC-027); default voice, no picker (DEC-028); closing keeps the WAV for the session (ASM-005).
- Trigger is a macOS **Service** (`NSServices` added to both `scripts/package_release.sh` and `scripts/install_app.sh`; `NSApp.servicesProvider` + `NSUpdateDynamicServices` in `AppDelegate`). Reducer gains `AppEvent.speakSelectionRequested` → `AppEffect.speakSelection`; empty selection reports in the window status, never silently. Speak always uses Gemini/Vertex regardless of transcription provider (SD-2), sourced via `loadForDisplay()`; no project → actionable not-configured status.
- Dev limitation (documented): SwiftPM `swift run` binaries have no Info.plist, so the Service registers only from an installed `.app`.
- Tests: `SpeechServiceTests` (21), `SpeechPlaybackTests` (7), plus 2 reducer tests. Suite 85 → 115, all passing, no live network (mocked `dataLoader`/`tokenProvider`).

### Phase: Open Services Settings button

- Added an **Open Services Settings** button to the Echo window so a user can reach **Keyboard Shortcuts > Services** and switch on the "Speak with Echo" Service when it does not auto-appear in the right-click Services menu.
- `EchoWindowController` gains `onOpenServicesSettings` + the button (own row, since the second row is full); `AppDelegate.openServicesSettings()` opens `x-apple.systempreferences:com.apple.Keyboard-Settings.extension` (the Keyboard pane id confirmed in `System Settings.app/Contents/Resources/Sidebar.plist` on macOS 26) and sets a status hint. macOS has no deep link to the Services sheet itself, so this lands on Keyboard and the status names the last step.
- Mirrors the Open Privacy Settings / Input Monitoring UX; no reducer change (direct closure like `onRefreshStatus`, since enabling a Service cannot be requested programmatically). Build clean, 115 tests still pass.

### Phase: INT-006 completed + v0.3.0

- Marked INT-006 (Speak with Echo) `completed` in `.hai/state.yaml` (now 8/8 intents complete). Completion rests on live acceptance verified on this machine: the real `SpeechPipeline` ran against Vertex (`redhat-ai-analysis`) — `gemini-3.5-flash` summary (~1/3 on a 2404-char input) → `gemini-3.8-flash-tts` → a valid 24 kHz WAV that played — plus the installed app with the `speakSelection` Service registered in the pbs cache. The physical right-click Services trigger is the user's to exercise.
- Moved the INT-006 spec from the repo root to `docs/speak-with-echo-spec.md`.
- Bumped release version 0.2.2 -> 0.3.0 (`scripts/package_release.sh` default; `scripts/install_app.sh` bundle 0.3.0/build 5). Speak with Echo is the headline 0.3.0 feature.

Remaining: observed-refresh the HAI Project IR (`project.json`) to record the speech systems now on main.

### Phase: iPhone port — Phase 0 spike (keyboard mic), design A ruled out

- Goal: Echo on iPhone, transcription only (no Speak with Echo), cloud engine (OpenAI `gpt-4o-mini-transcribe`), transcript inserted into whatever text field has focus. Two candidate designs: **A** = the keyboard extension records, transcribes and inserts (one tap); **B** = the containing app records and the keyboard only inserts.
- **Result: design A is impossible. A keyboard extension can never capture microphone audio.** Apple's [Configuring open access for a custom keyboard](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard) lists "No access to microphone and speaker" among the restrictions in force *without* open access, and states that enabling `RequestsOpenAccess` gives the keyboard "all the capabilities in the preceding list" plus an additional set (Location Services, Contacts, **shared container**, server-side keystroke processing, iCloud) — the mic restriction carries forward. Full Access does not unlock it.
- Measured, three runs, two session categories, on the real device:
  - **v1** (`.record`/`.measurement`) reported `GATE PASS: 57,356 bytes` — a **false pass**. `xcrun devicectl device copy from` pulled the file off the phone: `audio bytes: 12`, duration `0.021769 sec`, `max_volume: -91.0 dB` (digital silence). The 57,344-byte offset is *reserved container space* — `AVAudioRecorder` preallocates the mdat, so file size reports success even for zero captured audio. **File size is not a valid pass metric.**
  - **v2** (`.record`, with `isMeteringEnabled` + `currentTime`): `record(): false`, `recorded: 0.00s`.
  - **v3** (`.playAndRecord`/`.defaultToSpeaker`/`.allowBluetooth`): identical failure.
- Working iOS scaffold, kept as the base for design B: `ios/project.yml` (XcodeGen 2.46.0) generating `Echo` (app) + `EchoKeyboard` (extension, `com.apple.keyboard-service`, `RequestsOpenAccess: true`), bundle IDs `com.rohanawhad.echo` / `com.rohanawhad.echo.keyboard`, team `X4S29CEYYG` (free Personal Team), deployment target iOS 26.0, device iPhone 13 Pro (`iPhone14,2`) on iOS 26.7.1.
- Gotchas worth not rediscovering:
  - `com.echo.app.ios` failed to register — bundle IDs are global; a team-scoped prefix is required.
  - Free Personal Team needs the dev cert trusted on device: Settings → General → VPN & Device Management → Developer App.
  - A keyboard extension cannot present a permission prompt, so the containing app must hold any grant first.
  - Pulling extension/app data off a device without Xcode: `xcrun devicectl device copy from --device <udid> --domain-type appDataContainer --domain-identifier <bundle-id> --source tmp --destination <local-dir>`.
  - `UIInputViewController.hasFullAccess` reports the Full Access toggle from inside the keyboard.
- Design B is bounded by the same doc: the extension still cannot record, but **the app and keyboard can share a container** under Full Access, and `textDocumentProxy.insertText` is unaffected. Recording therefore belongs in the containing app, and the keyboard's only job is insertion.

Remaining: pick design B's trigger surface and transcript channel (shared container vs pasteboard) and gate the background-recording question; observed-refresh the HAI Project IR to record the speech systems now on main.

### Phase: iPhone port — Phase 0b spike (App Group + background recording)

- **App Groups DO provision on a free Personal Team.** `ios/project.yml` carries `com.apple.security.application-groups = group.com.rohanawhad.echo` on both targets and builds/signs without complaint (team `X4S29CEYYG`); `codesign -d --entitlements` confirms the key in both the app and the `.appex`. At runtime `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)` returns a real container in both processes. **The app→keyboard channel works, and needs no pasteboard and no paste prompt.**
- **A background-launched app cannot start microphone capture.** `StartRecordingIntent` (`openAppWhenRun = false`, `UIBackgroundModes: [audio]`) fires correctly from a Shortcut, but the breadcrumb file records the failure precisely:
  ```
  state: background
  group: OK
  bgTask: started
  session FAIL: Session activation failed
  record(): false / recorded: 0.00s / peak: -160.0 dB
  ```
  The intent ran, background execution time was granted (`beginBackgroundTask` returned valid), the shared container was reachable — and `AVAudioSession.setActive(true)` was still refused. The `audio` background mode permits *continuing* an already-started recording, not *beginning* one. Read off the device with `xcrun devicectl device copy from --domain-type appGroupDataContainer --domain-identifier group.com.rohanawhad.echo --source last-recording.txt --destination <file>` (note: `--destination` must be a file, not a directory).
- Getting the intent to compile under Swift 6 needed computed rather than stored statics (`static var title: LocalizedStringResource { … }`); stored `static var` on an `AppIntent` trips "not concurrency-safe … nonisolated global shared mutable state".
- Net: of the three candidate capture sites, **two are closed** (keyboard extension, background launch) and only a **foreground app** can start capture. Intents, the shared container and insertion all work, so the remaining design question is purely the recording round trip.

### Phase: iPhone port — how the commercial apps do it (research)

- Read the vendors' own docs rather than guessing. **Both market leaders use the architecture the spikes arrived at**: keyboard = trigger + insertion, containing app = the only place capture starts.
  - **Wispr Flow** ([iOS 26.4 page](https://docs.wisprflow.ai/articles/6269634092-adapting-to-ios-26-4), [keyboard setup](https://docs.wisprflow.ai/articles/7453988911-Set-up-the-Flow-keyboard-on-iPhone)): "in other apps, **the keyboard opens Flow to record**"; "After you tap Start Flow, **Flow brings you back to where you were … with recording already running**"; fallback is "Swipe right across the bottom edge". "Dictation requires both keyboard Full Access and microphone permission."
  - **Superwhisper** ([iOS 26.4 page](https://superwhisper.com/docs/common-issues/ios-26-keyboard-changes)): "Superwhisper **used to return you to your app** after you started dictation. That behavior is no longer available." They cite FB22247647 for a `hostApplicationBundleID` bug.
- **A keyboard extension CAN open the containing app.** A device log captured from a commercial app ([write-up](https://dev.to/nr666_dev/an-ios-keyboard-extension-cannot-learn-the-host-apps-bundle-id-the-containing-app-can-4o9a), Sep 2026, iOS 26.5.2) shows their URL: `typeless://main/home?action=onStartVoiceRecording&hostAppBundleId=com.getupnote.ios`. So `extensionContext.open(url)` works from a keyboard — the claim that it is blocked is wrong or stale. This is public API and needs no entitlement beyond Full Access.
- **The auto-return is the fragile part, and it is all private API.** The host app's bundle ID does *not* exist in the keyboard extension (eight routes documented as dead ends: `_UIViewServiceViewControllerOperator._hostBundleID` → `NSNull`, `_hostAuditToken` → nil, `proc_pidpath` → `EPERM`, …). It *is* reachable from the containing app via KVO on `_UIRemoteKeyboards.currentState._sourceBundleIdentifier`, or slowly via `OSLogStore`. Both vendors ship a manual fallback, so a manual return is the honest v1.
- Chosen flow for Echo: keyboard **● dictate** → `extensionContext.open("echo://record")` → app activates the session in the foreground → user taps the `◀ App` breadcrumb to return → talk → keyboard **✓ stop** drops a `stop-request.txt` in the App Group (stopping needs no mic, so the sandbox allows it) → app stops, transcribes in the background, writes `transcript.txt` → keyboard **insert**.
- Implementation: `CFBundleURLTypes` (`echo`) in the app's Info.plist via `project.yml`; `RecordingService.handle(_:)` + `consumeStopRequest()` polled from the metering loop; the keyboard's four keys. `onOpenURL` is a **View** modifier, not a `Scene` one, and a cold launch can deliver the URL *after* `onAppear`, so `ContentView` also watches `pendingAutoStart` rather than only `scenePhase`.
- Key handling confirmed live: the baked key validates against OpenAI (HTTP 200, 141 models) and is gitignored before it existed; `git check-ignore ios/Echo/Secrets.swift` passes.

Remaining: verify the keyboard-trigger flow on device; observed-refresh the HAI Project IR to record the speech systems now on main.

### Phase: Main-page UI redesign — intent, Gemini renders, checkpoint

- Reframed the window as the app's **main page**, not a settings page: one state-driven surface with two views — **setup** (verdict banner "N steps left", AI engine card with live Test/Connected, Microphone, Keyboard access rows, disabled-until-ready CTA, Advanced diagnostics link) and **recording** shown in a **non-activating floating HUD** (waveform, timer, engine chip, release hint) so the target app keeps focus and the paste target cannot change. No third idle/ready view (DEC-029/030/035/036).
- Speak with Echo is gated and under development: removed from the UI for now and to be gated out of release builds (INT-010, DEC-033/034).
- UI renders generated with `gemini-3-pro-image` on the project's Vertex allowance (`redhat-ai-analysis`, `locations/global`). Availability probe: `gemini-3-pro-image`, `gemini-3.1-flash-image` and `gemini-2.5-flash-image` return 200, while `gemini-3.5-flash-image`, `gemini-3-pro-image-preview`, `gemini-3-flash-image` and `gemini-3.8-flash-image` 404. Renders and their prompts live under `docs/ui-drafts/` as the implementation reference (DEC-042).
- Setup gains a live check: a **Test** action with a **Connected** state backed by a real per-provider validation call (DEC-037).
- App lifecycle: the red X closes only the window and Echo keeps running (today `applicationShouldTerminateAfterLastWindowClosed` returns `true`, so it quits); clicking the Dock icon must reopen the window. Echo starts at login by default, showing the main window, with the login item switchable in the setup view (DEC-038..041). Implementation plan: `SMAppService` with a LaunchAgent fallback.
- HAI checkpoint: INT-009 (main page, 12 decisions) and INT-010 (gated Speak, 2 decisions) are active; evidence H33–H39, proposals A2/A3, research RES-011..013. Commits `2252f2b` (checkpoint) and `3ac962c` (window-close/login decisions); this phase adds the renders.
- Remaining: implement INT-009 (setup view + live Test/Connected, recording HUD, window-close/Dock-reopen, login item, remove the Speak button), gate the Speak Service in packaging, observed-refresh the HAI Project IR.

## 2026-10-30

### Phase: INT-009 isolated execution — authority and spec PASS

- Prepared `.hai-worktrees/INT-009-main-page`, branch `hai/INT-009-main-page`, from immutable base `6383933dd67055179ee30df315dbdf65ddbb3b18`; source checkout remains untouched. Active human session: `session-1cc5b908-5351-4702-bc4f-c77e9f208886`.
- Human selected **Show a ready/hotkey hint instead** for the render's undefined CTA. Captured H40/DEC-043 with exact question-result provenance; removed resolved ASM-007. Setup stays open; no click-to-record or click-to-close action is added.
- Canonical INT-009 contract is `spec.md`, draft 2, independently PASSed by `spec-review-r1`; exact spec/state hashes and complete build handoff are in `docs/evidence/INT-009/spec-approved.json`. All 15 requirements trace to actual approved records. The spec's draft status is preserved as reviewed; approval is recorded by the separate reviewer report/handoff, not writer self-approval.
- Baseline `swift build` and `swift test` passed (115 tests); baseline is not new-feature acceptance. M1 must narrowly isolate existing clipboard/log test effects before the new offline milestone/full-suite gates.
- Scope: backend/state contracts → actual setup/HUD/lifecycle consumers → reviewer-owned offline integration. Existing renders and other-intent contracts remain intact. Speak UI is excluded; INT-010's Service/release gate is a separate intent.
- Real provider calls, mic/global-focus/TCC/login/restart checks, installation and releases were not performed or authorized. Offline implementation acceptance must disclose these residual checks rather than claim live success.

### Phase: INT-009 M1 — backend contracts, independent PASS

- Added [setup/readiness state](<Sources/superwhisper/SetupState.swift>), [non-generating provider checks](<Sources/superwhisper/ProviderConnection.swift>) and [login policy/adapters](<Sources/superwhisper/LaunchAtLogin.swift>). Saved-vs-draft request identities, transient receipts, ADC context invalidation and desired-vs-observed login state are explicit; existing dictation eligibility remains separate from setup completion.
- [Dictation actor](<Sources/superwhisper/DictationController.swift>) now emits generation/session/sequence feedback, bounded metering and pinned engine/outcome data; retirement cancels sampling and prevents late output. Clipboard, log and temporary-file test boundaries are explicitly isolated, with per-run `ECHO_TEST_ROOT` confined to execution-tree logs.
- [Independent round 1](<docs/evidence/INT-009/m1-review-r1/integration.md>) correctly failed despite green unit gates: reordered sessions disappeared, malformed custom endpoints silently selected the default probe host, and realistic unsupported ADC layouts were misclassified. Repaired all three plus the test-root ownership warning; preserved every failed attempt. No authority/spec changes were needed.
- [Fresh independent round 2](<docs/evidence/INT-009/m1-review-r2/integration.md>) returned **PASS**: build, both discovery commands, all M1 filters and full **206/206** regression; all original 115 tests retained. Its own production-adapter composition passed **41 assertions**, including all **720** deliveries of two actual actor sessions. No open product findings; prescribed deprecated discovery flag is tooling noise, with clean modern discovery also run.
- M1 acceptance is offline/backend-only. Actual setup/HUD/lifecycle consumers remain M2, final integration M3; MV-001..006 remain **NOT RUN**. No app installation, real provider call, personal clipboard/output/microphone operation, TCC change or login registration was performed.

### Phase: INT-009 M2 — consumer wiring and independent repair loop

- Wired the actual [delegate](<Sources/superwhisper/AppDelegate.swift>), [production runtime](<Sources/superwhisper/MainPageRuntime.swift>), [setup controls](<Sources/superwhisper/UI/EchoWindowController.swift>) and [recording HUD](<Sources/superwhisper/UI/RecordingHudController.swift>) to the accepted backend/state contracts. Close/reopen, explicit Quit draining, real Test results and the login policy now have native consumers; no fake test coordinator substitutes for production wiring.
- Builder validation reached 232 passing tests after repairing the native login checkbox's nil→Off behavior and a direct-runtime queued-task case. [Independent M2 round 1](<docs/evidence/INT-009/m2-review-r1/integration.md>) still returned **FAIL**: both reviewer-owned native runs failed the same 2 of 111 checks despite green component gates.
- C001: actual delegate Quit deferred admission shutdown until another Task, allowing already queued login/permission effects to enter. C002: Test could observe a new saved provider but leave the next idle hotkey using the old actor until HTTP completed. W001: unsupported stack alignment displaced the title/subtitle from the document center. Same builder is repairing all three with native-boundary/frame regressions; a fresh reviewer must independently accept them.
- [README](<README.md>), [setup guide](<docs/SETUP.md>) and [agent guide](<AGENTS.md>) now describe the setup-vs-runtime distinction, saved Test/limited API receipt, persistent setup/nonactivating HUD, lifecycle, observed-vs-requested login and Advanced diagnostics. Existing Service/backend and INT-010 release work remain separate; no version/install/package change is claimed.
- M2 remains **unaccepted** at this entry. Final reviewer-owned T-009/T-011/M3 acceptance and observed Project IR reconciliation remain pending. Earlier failure packets and all physical/live **NOT RUN** limitations are retained.

### Phase: INT-009 M2 — repaired consumers, independent PASS

- Same builder repaired C001/C002/W001 and preserved the failed runs. A stronger held-consumer case exposed late output before asynchronous actor retirement; three narrow cancellation guards now honor synchronous Quit cancellation while always cleaning the consumed file. The analogous native Refresh/microphone-loss race was reproduced, then fixed by cancelling the tracked key tasks before detaching/rendering. Existing failure assertions were retained.
- [Fresh independent M2 round 2](<docs/evidence/INT-009/m2-review-r2/integration.md>) returned **PASS**: all 20 component/static commands; **240/240** tests, retaining original115/M1206/priorM2232; own compiled production/native integration **291/291**, expanded to **311/311**. It independently covered queued native effects, external settings during held Test, cancellation before actor shutdown, multiple retired consumers, login boundaries and all eight native heading geometries. No open code/spec/authority blocker or warning.
- Lead [reverified the exact frozen snapshot and evidence](<docs/evidence/INT-009/m2-lead-preacceptance.log>) before accepting M2: all82 source/test/docs/config/authority/checkpoint hashes+modes and98 reviewer artifacts matched. The independent reviewer used a fresh subagent context because the durable team had reached its member limit; no previous builder/reviewer context was reused.
- One optional documentation literal N001 (`authorized` versus emitted `granted` in the setup diagnostic example) is assigned to immediate M3 reconciliation. M3 still requires the named reviewer-owned integration suite, final documentation/use-case audit and release/debug/regression gates. MV-001..006 physical/live portions remain **NOT RUN**; no install, release, real provider or personal OS operation occurred.

### Phase: INT-009 M3 — final integration started

- Accepted M2 committed/pushed as `1091201687e6bc3717a3ccad4c034791287c741d`; [publication log](<docs/evidence/INT-009/m2-publication.log>) records the dedicated-branch push and clean post-publication status. Redundant evidence snapshots/build products remain local; no raw artifact was deleted.
- Resolved N001 by aligning the [setup example](<docs/SETUP.md#L187-L193>) with actual [live diagnostics](<Sources/superwhisper/MainPageRuntime.swift#L505-L509>) and the [permission display value](<Sources/superwhisper/AppState.swift#L30-L35>): `INFO microphone status=granted`. No product behavior changed.
- Final independent reviewer now owns the named T-009 integration suite and final T-001..012/UC-001..011 trace, documentation audit, debug/release/regression gates and residual ledger. Final acceptance and observed Project IR reconciliation remain pending at this entry.

### Phase: INT-009 M3 — final offline PASS; authorized live supplement

- [Final independent review](<docs/evidence/INT-009/m3-review-r1/integration.md>) returned exact **PASS**: new reviewer-owned integration13/13, full253/253, both discovery forms253, debug/release and all prescribed filters/validators. T-001..012 and UC-001..011 have concrete source/execution trace; original115/M1206/priorM2232/acceptedM2240 methods all retained. No unresolved product/spec/authority blocker, warning or nit; N001 is resolved.
- Lead read the complete integration suite/report and [reverified135 exact tested inputs plus154 sealed artifacts](<docs/evidence/INT-009/m3-lead-preacceptance.log>) before acceptance metadata changes. Failed scanner/compile-only reviewer harness attempts remain preserved; no old test or product source was changed by M3.
- During review, the user separately [authorized live behavior testing, screenshots and a PR](<docs/evidence/INT-009/live-validation/authorization.md>). That supplements, rather than rewrites, the immutable offline report. A separate app identity/profile, synthetic content and sanitized screenshots are planned; no installed-app replacement, automatic TCC/login changes or unscoped credential discovery. Actual live results, final observed IR reconciliation and draft PR publication remain pending at this entry.

### Phase: INT-009 final — live validation, reconciliation and delivery

- User separately authorized live behavior testing, screenshots and a PR, then chose to exercise the provider check by symlinking the existing ADC into the isolated profile for one Test. The release binary from the accepted M3 gate run was copied into a temporary bundle with a **distinct bundle identifier** and run against a private HOME, empty shell profiles and a scrubbed environment; a path probe verified confinement before launch. The installed app, real config and credential file were not replaced or modified.
- [Live results](<docs/evidence/INT-009/live-validation/live-validation.md>): the real setup window rendered the blocked state, the native **Test** button completed a real Vertex `countTokens` call and showed **Connected** with its API-check-only limit, close kept the process alive while a real Dock click reopened the same retained window, and a real right-Option hold produced the nonactivating HUD, then transcribed through the live API and inserted text. Actual next-login, TCC mutation, multi-display and physical keyboard traversal remain **NOT RUN**; one provider/model on one machine was exercised.
- [Project IR](<.hai/project.json>) revision 7 records the observed implementation: `int.cap.main_page` is supported by the code, the independent 253-test review and the live evidence, with the residual live checks named rather than implied. Human-approved intent/decisions in [.hai/state.yaml](<.hai/state.yaml>) were not rewritten.
- Branch delivery: M1 `69638897`, M2 `1091201687`, M3 final integration plus documentation and evidence on `hai/INT-009-main-page`; draft PR raised for review. No merge, release, install, version bump or INT-010 packaging work is claimed.

### Phase: INT-009 PR review round 2 — MEDIUM fixes

- Addressed the five MEDIUM findings from the second independent review at `92c8042`. (1) Restored a curated, tracked evidence set under [docs/evidence/INT-009](<docs/evidence/INT-009/README.md>) and repointed every `devlogs.md` evidence link at it, so the earlier `logs/` untracking no longer 404s the review trail. (2) Documented corrupt-`config.json` recovery in [README](<README.md>) and [SETUP §12.1](<docs/SETUP.md#121-recovering-from-an-unreadable-configjson>), and the save-error copy now points at it. (3) The login adapter now prefers `SMAppService.mainApp` when both backends are registered and repairs only its own verified legacy agent before the next toggle, instead of leaving the switch permanently unavailable. (4) The legacy plist is re-read and re-verified immediately before `launchctl` mutates it. (5) Config read-modify-write is serialized with `flock`, and the installer writes config/plist/Info.plist atomically via `mktemp` + `mv`.
- Also fixed adjacent documented defects: restored setup-window centering and visible-frame fit (R-003/MV-001), wired File → Close (⌘W) that the docs already promised (F-005), and normalized symlinked bundle verification for the login adapter (SD-008).
- Offline gates: **264/264** tests pass (added window-fit, ⌘W binding, dual-backend repair/repair-failure/swapped-plist/after-adoption/foreign-entry/removal-failure, concurrent config writers, and symlinked-install verification); debug and release builds green. The physical MV-001/MV-002/MV-005 checks still remain **NOT RUN**; no install, TCC or real login mutation was performed.

### Phase: Release v0.4.0.rc.1 — INT-009 main page (prerelease)

- Pulled the INT-009 merge as a fast-forward (`a4763dc`, PR #1) and verified it on main: `swift build` + `swift test` **264/264**, debug and release builds green.
- Built and installed locally from main with `scripts/install_app.sh` (Apple Development `X4S29CEYYG`): launch rendered the 700×892 setup window and logged `monitor_start` for the event-tap backends; config untouched (`OPENAI_API_KEY` unset, installer wrote no config).
- Bumped release version 0.3.0 -> `0.4.0.rc.1` (`scripts/package_release.sh` default; `scripts/install_app.sh` bundle `0.4.0.rc.1`/build 6; SETUP §5 examples); tagged `v0.4.0.rc.1`.
- Packaged `dist/Echo-0.4.0.rc.1.dmg` (signed, not notarized; `CFBundleVersion` build 6), SHA-256 `052f23ab968c416d40b3f57029830fbf79a449ec415694500ef9a4b078d533d6`; published the GitHub **prerelease** `v0.4.0.rc.1` with the DMG. `v0.3.0` remains Latest.
- Release-metadata fixes found during audit: [package_release.sh](scripts/package_release.sh) now keeps a numeric `CFBundleVersion` (`ECHO_BUILD`, default 6) and names Input Monitoring in its tester hint; [README](README.md) and [SETUP](docs/SETUP.md) no longer claim no release/install has been published.
- RC is test-only; final `v0.4.0` after the RC pass. INT-010 (Speak packaging gate) still outstanding. Live checks not covered by this release: actual next-login startup, TCC revoke/re-grant, multi-display/Spaces.

### Phase: Shareable install/uninstall runbooks

- Added [INSTALL.md](<INSTALL.md>) — an agent-facing install/update runbook derived from the manual friend prompt: version selection (prereleases need an explicit tag), DMG install + quarantine, credentials-first-seeding + merge-don't-clobber config rules, one-at-a-time Microphone/Accessibility/Input Monitoring grants, and verification/report format — updated to the INT-009 setup page (`Grant` buttons, Save→Test→Connected, Start-at-login default).
- Added [UNINSTALL.md](<UNINSTALL.md>) with a safe cleanup order: quit → login item → TCC reset while the bundle is still installed → delete bundle → config/log cleanup → leftover verification.
- Follow-up: the copy-paste agent prompts were pulled back out of both runbooks — they're sent personally for now; the repo files are pure runbooks.
- [README](README.md) now points to both; no product code changed.

### Phase: v0.4.0.rc.2 — advisory provider Test, persisted receipt, live permission refresh

- Friend's first-round install feedback drove three behavior fixes. (1) The provider Test is no longer a setup blocker: `SetupBlocker.engine` now means *saved provider settings* (readiness uses `config != nil`), so an untested/never-tested provider no longer shows a phantom step or orange banner; the AI engine card keeps Test/Connected/Retry and labels Test optional. (2) The last successful check persists: `ConnectionReceiptStore` writes `connection-receipt.json` next to `config.json` with provider/model/testedAt plus SHA-256 fingerprints of the validated settings and the Vertex ADC file; `MainPageRuntime` restores it at launch only while they match and saves it after a successful Test; in-session edits/saves/observed config/ADC changes still invalidate. (3) Permission rows refresh without relaunch: `applicationDidBecomeActive` re-reads permissions, and an Accessibility/Input Monitoring upgrade while monitoring recreates the controller+monitor; row copy now says Echo re-checks on return with quit/reopen only as fallback.
- Docs/runbook: README + SETUP §6/§7 + AGENTS describe advisory Test/persisted receipt/activation refresh; INSTALL.md requests all three grants in one pass, drops the scripted relaunch, and verifies with a single dictated sentence.
- Gates: `swift build`/`swift test` **269/269** (264 + 5 new: advisory readiness, receipt restore/dirty/mismatch, receipt-store fingerprint/ADC invalidation, launch restore + save-after-Test, real-delegate activation refresh); debug + release green.
- Release: bumped 0.4.0.rc.1 -> `0.4.0.rc.2` (package_release default, `ECHO_BUILD` 7; install bundle `0.4.0.rc.2`/build 7; SETUP examples); packaged `dist/Echo-0.4.0.rc.2.dmg`, SHA-256 `52ff0afd451d24e864a093bed5f7723f819b965ae0fe9c33d05a708fd8282948`; published the GitHub **prerelease** `v0.4.0.rc.2`. `v0.3.0` remains Latest.
- Not verified live in this RC: an actual TCC grant/revoke cycle (unit/integration only), next-login startup, multi-display.

### Phase: INT-018 transcription history — spec loop, M1-M4 and final PASS

- Canonical contract [docs/transcription-history-spec.md](docs/transcription-history-spec.md) (draft 3, sha256 `67b28711…`) was independently PASSed after three spec-review rounds (r1 FAIL: 1 HUMAN_ESCALATION + 5 SPEC_BLOCKER; r2 FAIL: 2 SPEC_BLOCKER; r3 PASS). The only human escalation (H51 "get rid of int 15,16,17,9") was resolved from the prior session's recorded question-tool selection `INT-019 — feedback triage workflow`; no `.hai` record was edited. Artifacts: [docs/evidence/INT-018](docs/evidence/INT-018/README.md).
- M1 `90734d9` "add transcription history store and state contracts": versioned fail-closed `transcription-history.json` store (1000-entry FIFO, full text, atomic writes, `fileURL` on every snapshot), `MainTab`/history projection, reducer events/effects and runtime load/clear/copy seams. Independent r1 found a real permission fail-open (permission-denied store read as absent and could be overwritten); repaired with `stat(2)`/read error classification plus file/parent-mode-000 regressions; r2 `PASS_WITH_WARN` (298/298 tests).
- M2 `5792c08` "make dictation output clipboard-free and record transcripts in history": `TextPaster` now returns typed `.inserted`/`.notInserted(reason)` and never touches the pasteboard; the trimmed transcript is saved through a required store seam before insertion; the outcome carries insertion + history results; four SD-008 statuses derive from typed values; the output diagnostic is a pure report builder with no clipboard read. Reviewer `PASS_WITH_WARN` (307/307).
- M3 `f2d5007` "add history tab with per-tile copy and clear": new I/O-free `HistoryPageView` (newest-first tiles, full wrapped text, per-tile Copy, count/Clear/status, empty and unreadable states naming the injected path), two-segment Setup/History tab strip preserving INT-009 identifiers/layout, copy resolves before the single sink write, delegate wiring. Reviewer `PASS_WITH_WARN`; new M3-001 Clear-vs-late-terminal ordering residual (316/316).
- M4 `edd4a05` "complete transcription history delivery and docs": successful-clear marker fixes the Clear/late-terminal ordering (4 regressions), stale clipboard-only copy removed from setup, README/SETUP/AGENTS/troubleshooting/INSTALL synced to shipped behavior, reviewer-authored T-007 integration (8 methods, UC-001/002/003/006/007/008/011/013) over the real chain. Final independent verdict **PASS**: G0-G12 green, **328/328** tests, release build green, G9 clipboard/menu/catch/scope audits clean.
- Disclosed residuals: M4-001 (a save initiated at/before Clear but committed after stays store-authoritative and appears on next load, never resurrects cleared text), M3-002/M3-003 (mid-save cancellation / rejected late terminal surface on next load), optional NITs (output-test docs wording, `INSTALL.md` allow-list, additive test label). Physical/live MV-001..MV-009 checks remain **NOT RUN**: no install/signed app, real TCC/mic/pasteboard/live provider/next-login operation was performed in this run.
- Delivery: branch `hai/INT-018-transcription-history`, base `c1053c5`, commits `8c4b1a7` (spec), `90734d9` (M1), `5792c08` (M2), `f2d5007` (M3), `edd4a05` (M4). No version bump, release, install, PR, issue mutation or live provider call was performed.

### Phase: INT-018 manual/live validation (human-authorized)

- The human authorized running the physical/manual checklist on 2026-10-31. The INT-018 release binary was run from an isolated preview bundle (`com.echo.int018test`, ad-hoc profile `CFFIXED_USER_HOME=/tmp/int018-live/home`, seeded history; real Gemini config + ADC copied in only for the live call) so the installed `Echo.app` and personal state were not used as the runtime profile.
- Live PASS: real dictation from synthetic speech through Gemini Vertex (recording file -> `history_saved` -> `text_output method=inserted`, inserted into a focused scratch app); the nonactivating recording HUD stayed behind another frontmost app; per-tile Copy wrote exactly that tile's text and was the only pasteboard write observed from the new build (clipboard SHA-256 unchanged across all three dictations); Clear emptied state + file (`{"version":1,"entries":[]}`) and persisted across relaunch; a corrupt history file showed the path-naming banner, hid the count, disabled Clear and kept the bytes unchanged; closing the window kept the app running and a Dock click reopened the same retained window with its History state; logs contained no transcript text.
- Not run live (disclosed): MV-002 insertion-unavailable messaging (permissions are inherited from the host process, so `canPostEvents == false` cannot be forced on the test bundle; offline T-003/T-004/T-007 cover it), MV-005 cap (impractical by hand; T-001 covers it), and the provider-Test/TCC-change/next-login portions of MV-007. The installed rc.2 Echo also binds the same hotkey; it was quit during clean runs (it wrote the first attempt's transcript to the clipboard, old-build behaviour) and relaunched afterwards.
- Evidence: curated report + Echo-window screenshots in [docs/evidence/INT-018/manual-validation](docs/evidence/INT-018/manual-validation/manual-validation.md); raw full-screen HUD capture and `echo_diagnostics.log` under the git-ignored `logs/hai-build-loop/INT-018/manual-validation/`. Cleanup: test apps quit, clipboard restored from the pre-test backup, volume restored, installed Echo relaunched, temp preview test deleted, branch clean.

### Phase: INT-014 clipboard-free dictation — spec loop, M1/M2 build loop and evidence package

- Canonical contract [docs/clipboard-free-dictation-spec.md](docs/clipboard-free-dictation-spec.md) (draft 3, sha256 `777a9ae4…`, 1190 lines) was independently PASSed after three spec-review rounds (r1 FAIL: 1 SPEC_BLOCKER + 10 WARN + 5 NIT; r2 FAIL: 1 SPEC_BLOCKER + 5 WARN + 3 NIT; r3 PASS: 0 blocker, 7 WARN, 4 NIT). Curated artifacts: [docs/evidence/INT-014](docs/evidence/INT-014/README.md).
- M1 `bd47af8` "add pasteboard-invariant audit guard for clipboard-free dictation": new [Tests/EchoTests/PasteboardInvariantTests.swift](Tests/EchoTests/PasteboardInvariantTests.swift) — one suite, 8 methods (T-001…T-008) auditing `Sources/superwhisper/**` (22 files) and `Tests/EchoTests/**` (27 baseline test files plus the new guard suite = 28) as source text against the 24-token family A, family B and the family-C menu allowances; complete per-file accounting with explicit zeros for AS-1/AS-2, brace-matched containment, fail-closed discovery floors 22/27, in-memory matcher fixtures, `#filePath` single-file exemption and its no-call rule (no UI-framework import; no family token after literal stripping), plus exactly one AGENTS.md clipboard-convention line naming the suite. Gates G0–G3 green; independent M1 review **PASS_WITH_WARN** (1 WARN + 4 NIT, no blocker) with 336/336 full suite and every negative control red.
- M2 review repairs: WARN-1 (the T-008 `#filePath` identity cross-check was red for symlink-canonicalised checkouts because only the root was standardised) fixed by standardising both the root and the candidate path — verified green in the worktree and in a fresh `/tmp` copy where the pre-fix function reproduces the red baseline; a hardcoded *different* file name still turns the suite red (mutation control), while a hardcoded own name stays green (the disclosed SR3-006 residual). NIT-1 fixed by construction — an absent allowed site now emits `missingRequiredSite` through `missingAllowedSites(in:allowedSites:)` and is asserted by T-001/T-006; NIT-4 fixed with literal 22/27 floor pins in T-005; NIT-2/NIT-3 recorded as accepted without weakening any assertion.
- Evidence package [docs/evidence/INT-014/clipboard-audit.md](docs/evidence/INT-014/clipboard-audit.md): enumerated site list (`AppDelegate.swift:119,121`; `MainPageRuntime.swift:523,524,525`; menu allowances `UI/EchoMainMenu.swift:81,86,92,97,102,107`), complete 24-token accounting and authority for AS-1/AS-2, ten gate rows G0–G9 with command/expected/observed/rc, executed counts, the R-010 read-through of all 11 current-state doc mentions (0 violations), residuals RX-1…RX-3 and ASM-L2/L3/L4, and the unresolved escalations. G5 is reviewer-run by contract, so its row (and G8's dependent row) are completed by the independent M2 review; no builder rc is claimed for them.
- M2 gates: G0 rc 0 (identity match, `source_changes: []`, state sha `02aacad0…` unchanged, validator green), G1 rc 0, G2 rc 0 (8/8), G3 rc 0, G4 rc 0 (**336/336**, `swift test list` 336), G6 rc 0 (docs tripwire clean; suite named once; convention bullet once), G7 rc 0 (cumulative `8bad157..HEAD` plus working tree contains only the allowed files; catch count 7), G9 rc 0 (authority unchanged, no `.hai` diff); T-009 preservation re-runs all rc 0 (TextPaster 5, MainPageRuntime 20, MainPageIntegration 21, TranscriptionHistoryStore 17, EchoMainMenu 4, MainPageView 20, WindowLifecycle 11). Offline MV-001/MV-002/MV-006/MV-007 checks PASS; MV-003/MV-004/MV-005 remain **NOT RUN**.
- Residuals and human-owned dispositions: INT-014 lifecycle closure (E-001), the stale body of GitHub issue #4 (E-002) and any shipped-build/release verification claim (E-003) remain **unresolved human escalations** — no `.hai` edit, no GitHub mutation and no release/install/TCC/live-provider action was performed. Disclosed limits: textual analysis is not an anti-obfuscation defence (ASM-L3), only the listed token families are matched (ASM-L4), `docs/RESEARCH_superwhisper_echo.md` stays historical (RX-1), `ios/` stays out of scope (RX-2), `.hai/project.json` observed-IR metadata stays stale (RX-3). No product source, `Package.swift`, `ios/`, `scripts/`, `.hai/` or other-spec file changed.
- M2 verdict **PASS** (independent review r1): 0 blockers, 0 new WARN, 4 documentation-only NITs (3 fixed afterwards: evidence-doc test-file count 27→28, stale gate-completion paragraph, devlogs r1 WARN count 11→10; the fourth — pre-existing baseline test *names* that mention clipboard fallbacks — is disclosed, not renamed, because §10.2 forbids touching baseline tests). The M1 `WARN-1` repair was proven load-bearing by mutation (green in the worktree and in a symlink-canonicalised `/tmp` copy; red when reverted; a hardcoded *different* exempt file name still turns the suite red).
- Final integrated verdict **PASS** (fresh reviewer over the whole run): all ten gates G0–G9 re-executed from the spec's own §12 blocks with the §12 preamble, 336/336 tests, `swift test list` 336, 328 baseline methods byte-identical, six mutation controls red (dictation `clearContents(` regression, new product pasteboard site, Services read removed, family-B token in a non-exempt test, reverted path fix, wrong exempt name), zero `.hai`/product/baseline diff, authority sha unchanged, no GitHub/release/install/TCC/live action. Five documentation-fidelity NITs were then fixed and the same reviewer re-verified the exact final tree with a **PASS** addendum (G6/G7/G8 re-run green); one further documentation-only NIT (the historical G7 status snapshot in [clipboard-audit.md](docs/evidence/INT-014/clipboard-audit.md) does not enumerate a later evidence-index edit; every G7 assertion passes) is disclosed, not fixed. Verbatim reviews: [m1](docs/evidence/INT-014/build-loop/m1-review-r1.md), [m2](docs/evidence/INT-014/build-loop/m2-review-r1.md), [final + addendum](docs/evidence/INT-014/build-loop/final-integration-review.md).
- Delivery: branch `hai/INT-014-clipboard-free-dictation`, base `8bad157`, commits `26ba81c` (approved spec + approval evidence), `bd47af8` (M1 guard + AGENTS line), `07ba442` (M2 guard repair + audit evidence + devlogs). Still unresolved and human-owned: INT-014 lifecycle closure (`E-001`), GitHub issue #4 disposition (`E-002`), shipped-build verification (`E-003`); no `.hai` write, GitHub mutation, release/install/TCC/live call, PR or merge was performed.
- Human closeout selections (question tool, recorded verbatim as `H52`): INT-014 lifecycle **close now on offline evidence**; GitHub issue **#4 close as superseded with a comment**; **authorize a follow-up live verification run** (option b). Recorded via the checkpoint protocol in `.hai/state.yaml`: `H52` added, INT-014 `lifecycle: active -> completed` with evidence `[H46, H51, H52]`, and `OBS-009` records the issue closure; validator green (`15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 9 observations, 4 unapproved actions, 54 evidence, 1 open questions`), state sha256 `1221dc7822844c1cd305f6af6fb3a472d7ec8ef9bd2a7990044d1d5e2a58e2d7`. No other human-approved record changed.
- GitHub issue #4 `fix: dictation must not overwrite the user's clipboard` was closed (state `CLOSED`, reason `COMPLETED`, 2026-11-04) with the authorized supersession comment (comment id `6638649895`): it cites H51/DEC-066/DEC-067, the merged INT-018 behavior, the executable INT-014 guard and the evidence paths, and makes no release or shipped-build claim. The authorized follow-up **live verification run** (`E-003` option b) was NOT performed in this run — it needs an isolated preview bundle plus install/TCC/provider authorization in its own run; MV-003/MV-004/MV-005 remain NOT RUN here.
- INT-018 closeout (human-authorized, `H53` "yes, and push to origin main"): INT-018 `lifecycle: active -> completed` with evidence `[H49, H50, H51, H53]`, and `OBS-010` records the GitHub issue #8 closure. Validator green (`15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 10 observations, 4 unapproved actions, 55 evidence, 1 open questions`), state sha256 `69f302c3c0ef414d5154f79ae19d9da8d24f7285a16f170d06056a0aca545c7f`.
- Delivery: branch `hai/INT-014-clipboard-free-dictation` was fast-forwarded into `main` and pushed to `origin/main` in the same human-authorized step (`H53`); INT-014 and INT-018 are both `completed` in the delivered `.hai/state.yaml`. GitHub issue #8 (`feat: transcription history with per-tile copy buttons`) was closed as delivered with a comment citing PR #10, the merged commits and the INT-018 final PASS. No release, tag, DMG, install, TCC, live-provider or PR action was performed by this run beyond the authorized pushes.

### Phase: Release v0.5.0 — transcription history and clipboard-free dictation

- Bumped 0.4.0.rc.2 -> `0.5.0` (first stable release since `v0.3.0`): [scripts/package_release.sh](scripts/package_release.sh) default `ECHO_VERSION` `0.5.0` and `ECHO_BUILD` `8`; [scripts/install_app.sh](scripts/install_app.sh) bundle `0.5.0`/build 8; [docs/SETUP.md](docs/SETUP.md) package examples and shipped-behavior note; [README.md](README.md) release line; [INSTALL.md](INSTALL.md) prerelease example.
- Release gate on the tagged commit: `swift build` + `swift test` **336/336** (328 baseline methods + the 8 `PasteboardInvariantTests` methods, 0 failures); debug and arm64 release builds green.
- Packaged `dist/Echo-0.5.0.dmg` (unsigned-notarization as before: signed with Apple Development `X4S29CEYYG`, not notarized; `CFBundleVersion` 8), SHA-256 `c11435c0260829c3be50a7f09a825fc5a2a505ed58ca1d765152f203cd58a674`; published the GitHub **release** `v0.5.0` (stable, not a prerelease, so it becomes Latest) with the DMG and install/credential notes.
- Contents: INT-009 setup page + nonactivating HUD/lifecycle (from rc.1), rc.2 advisory provider Test / remembered connection receipt / live permission refresh, plus **INT-018 transcription history** (newest-first tiles in a History tab, always-on saving, 1000-entry FIFO, Clear, per-tile Copy) and **INT-014 clipboard-free dictation** (dictation never reads or writes the pasteboard and has no `Cmd+V`/clipboard-only fallback; insertion-unavailable transcripts are kept in History and reported as saved; enforced by the executable source audit added in INT-014 so every `swift test` checks the boundary). Release notes: https://github.com/RohanAwhad/superwhisper-clone/releases/tag/v0.5.0
- Live/manual: the human exercised the delivered clipboard-free and history behavior on a test build before this release. Not live-verified for this artifact: a TCC revoke/re-grant cycle, next-login startup, multi-display. No Speak/Service packaging change (INT-010 gate remains pending) and no notarization.
- Release page [v0.5.0](https://github.com/RohanAwhad/superwhisper-clone/releases/tag/v0.5.0) also carries two copy-paste **agent prompts** (brand-new installation; update an existing installation) covering the private-repo download, SHA-256 check, signed-bundle install/replace, permission survival, credential handling and end-to-end dictation verification; `INSTALL.md`/`UNINSTALL.md` remain the authoritative runbooks.

### Phase: INT-022 amber-ember recording HUD palette — spec loop, M1/M2 and final PASS

- Canonical contract [docs/amber-ember-hud-spec.md](docs/amber-ember-hud-spec.md) (draft 4, sha256 `ed0fd603…`, 908 lines) was independently PASSed after four spec-review rounds (r1 FAIL: 1 HUMAN_ESCALATION + 1 SPEC_BLOCKER + 5 WARN + 8 NIT; r2 FAIL: 1 SPEC_BLOCKER + 4 NIT; r3 PASS with 2 NIT; r4 PASS 0 findings). The single human escalation — whether "no blue, teal, red or purple in the recording surface" also forbids backdrop hue bleeding through the translucent glass — was resolved by the human's explicit question-tool selection recorded as `H60` + `DEC-079` under INT-022 ("1. Nearly opaque (Recommended)", checkpoint `2eb760e`); the rejected ~10 % translucent reading is recorded as a future human-only choice. No other `.hai` human record changed.
- Contract: the HUD surface is **nearly opaque** warm smoked glass (`#402A10` at 0.97 over the pinned-dark `.hudWindow` material), ember dot `#E86A1F`, amber→honey waveform `#EE9733`/`#F4B45A`/`#F8D98C`, primary `#F7E9D2`, secondary `#D2B58A`, chip `#4A3524` at 0.62; all colours resolve from one shared `RecordingHudPalette`. The every-backdrop proof (glass box R 62-70 / G 41-48 / B 16-23, hue 22.9787°–41.7391°, max channel 70) means no backdrop can make the surface read blue/teal/red/purple; §2.5 records the scoped supersession of INT-009's red-dot/blue–teal HUD colour clauses while preserving every other INT-009 HUD clause. Layout, timing, controls, strings, tooltips, accessibility labels and the idle state are unchanged.
- M1 `2eb316b` "add warm amber-ember palette contract to the recording HUD": file-scope `RGB8` + `@MainActor` `RecordingHudPalette` (colours, predicate bounds, composite/luminance/contrast/hue helpers) and the waveform gradient consumer; 8 offline tests (T-001..T-004, T-007) covering palette values, the 14 published contrast ratios, the warm/low-brightness predicate with rule-isolating controls, the 4096-point every-backdrop grid, and offscreen waveform pixels. Independent M1 review **PASS** (2 test-strength NITs, both fixed in M2).
- M2 `e7120dc` "paint the recording HUD with the amber-ember palette": `.darkAqua` appearance pin, passive `RecordingHudGlassTintView` below the stack, dot/title/timer/hint/engine/chip recolouring, pure `hudFrame(in:)`/`positionPanel(in:)` placement seam, and T-005/T-005b/T-006 (suite now 11). Independent M2 review + reviewer-owned integration **PASS**: G0–G4 re-run by the reviewer, **347/347** tests (336 existing + 11 new, none weakened/skipped/re-pointed), release build green, G4 scope + comment-stripped palette-source audit clean. Evidence: [m2-review-r1.md](logs/hai-build-loop/INT-022/m2-review-r1.md), [m2-integration.md](logs/hai-build-loop/INT-022/m2-integration.md) (git-ignored).
- Disclosed residuals (non-blocking NITs, accepted without weakening): stale header comment in the new test file, a headless-host screen-path skip that records nothing, tint edge constraints/laid-out frame not directly asserted, and engine-label truncation/chip geometry not directly asserted. MV-001…MV-006 physical HUD/screen checks (light document, dark terminal, fullscreen video, appearance switch, Reduce Transparency, idle/tooltip/a11y at real brightness) remain **NOT RUN** in this run; no real screen pixels, TCC, microphone, clipboard, provider or release action was involved.
- Visual evidence (human-authorized screen capture, PR #13): a temporary, uncommitted XCTest harness drove the real
  `RecordingHudController` panel above synthetic light-document, dark-terminal and saturated-blue backdrops and
  `/usr/sbin/screencapture` captured the screen; the three panel crops are embedded in the draft PR and hosted on branch
  `evidence/INT-022-hud` (`3c2eb1d`) so this branch's G4 scope audit stays exact. No dictation, microphone, provider call,
  clipboard write or TCC grant was involved. Real fullscreen video, real apps at real brightness, appearance switching and
  Reduce Transparency remain NOT RUN.
- Delivery: branch `hai/INT-022-amber-ember-hud`, base `ce27890`, commits `2eb760e` (H60/DEC-079 checkpoint), `01f796b` (approved spec), `2eb316b` (M1), `e7120dc` (M2), plus this devlogs commit. No install, release, tag, DMG, PR, merge or live-provider action.

### Phase: INT-021 Input Monitoring registration — spec loop (5 rounds), M1/M2 build loop and final PASS

- Canonical contract [docs/input-monitoring-spec.md](docs/input-monitoring-spec.md) (draft 5, 1076 lines, sha256 `400349ca1cac68…`) received an independent **PASS** after five review rounds (r1 FAIL 11 SPEC_BLOCKER; r2 PASS authority + FAIL gates after the review was split to survive reviewer context exhaustion; r3 FAIL 1 SPEC_BLOCKER; r4 PASS with WARN/NITs; r5 PASS with one NIT). The contract implements `INT-021` with `DEC-076`/`DEC-077`/`DEC-078`: register Echo in Input Monitoring on the explicit Grant action, honest tri-state guidance, exact remaining actions, no pane from the Grant action, and Input Monitoring staying a required setup step.
- `DEC-076` was answered empirically on this machine (macOS 26.7.1) before the fix was chosen; raw evidence and the report are in the git-ignored `logs/hai-recon/INT-021/` and recorded as `OBS-011..OBS-014`. Findings: `IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)` on a never-asked bundled app raises the standard "Keystroke Receiving" prompt and lists the app in the pane within ~1 s (rows observed unchecked; `IOHIDCheckAccess` unknown→denied); `CGRequestListenEventAccess()` does the same for a fresh app; once a denied row exists **both** APIs return false without prompting, so only the user's pane toggle (or remove/re-add) can change it; the request returns in ~3 ms without the user's answer, so the boolean is not a decision; the hotkey half of `DEC-076` could only be re-read from the shipped diagnostics log (`listen-event access=false` with an active event tap and counted down/up events), which is disclosed as a limitation rather than a new experiment. Echo is currently listed and granted on this machine, so the empty-pane dead end is not reproducible locally.
- M1 `0d9ab38` "register Echo in Input Monitoring from the Grant action": `MainPagePermissions` now derives the tri-state structurally from `CGPreflightListenEventAccess()` + `IOHIDCheckAccess` (validating initializer, `listenEvents` computed, 16 construction sites migrated); the Input Monitoring Grant action performs exactly one `IOHIDRequestAccess` attempt, then one immediate re-read, never blocks, sleeps or opens a pane, and a per-permission in-flight guard stops duplicate taps; the Accessibility request path (including its `CGRequestListenEventAccess()` call and 750 ms settle) is preserved byte-identical; `PermissionGuidance`/`AppState`/`EchoWindowController` render state-specific remaining actions and honest hotkey/diagnostics copy. Independent M1 review **PASS** (0 blocker/WARN, 2 NITs), reviewer mutation check proved the in-flight-guard test fails when the guard is removed.
- M2 "documentation rewrite": `README.md`, `docs/SETUP.md` and `docs/troubleshooting-permissions.md` now state that Input Monitoring is required to complete setup, describe the request-then-toggle flow and the exact remaining action for each observed state (turn it on; toggle off/on or remove and re-add a stale row; Settings → Privacy & Security → Input Monitoring with the pane's Add control choosing Echo from Applications; quit and reopen when a grant needs a relaunch), keep the approved polling-fallback sentence verbatim, state that automatic listing at launch is deferred, and drop the stale claims (`listen-event access is optional`, "only affects hotkey release latency", "requests every permission", `CGRequestListenEventAccess()` opens the pane, "complete setup and event-driven hotkey access", "Only Microphone and PostEvent are required"). No Info.plist purpose string was added (macOS 26 has none) and no release/version/install work was done.
- Final integrated verdict **PASS** (fresh reviewer, spec §13 blocks verbatim): G1 build; G2 **344/344** tests, 0 failures, 0 skipped, all 8 pinned methods; G3 137 executed across the eight suites at/above minima; G4 docs audit (non-vacuity control: pre-change docs fail framing and 7/12 stale-claim patterns); G5; G6 (authority `feb7087b…` and must-not-change files clean); G7 (5 allowed paths); G8 (one IOHID request + re-read, no pane/sleep/CG, one preserved CG request). Reviewer-owned integration covered UC-001..UC-011 offline through the injected boundaries; `UC-001`'s real system-prompt half and the `UC-003` denied-fixture tap are disclosed as composed, and MV-001..MV-009 remain **NOT RUN** human checks (no real TCC grant/revoke/prompt/pane interaction was performed in this run).
- Residuals (disclosed, no gate impact): `BRF-NIT-1` conditional refresh guard at `MainPageRuntime.swift:401`; `BRF-NIT-2` `docs/SETUP.md` "only place" wording vs the preserved Accessibility listen-event request; `BRF-NIT-3` pre-existing generic README hotkey troubleshooting list still names Input Monitoring; spec `SR5-01` (gate-only negation window) and `BR1-NIT-1/2` from earlier rounds are recorded in the review files. `.hai/state.yaml` keeps `INT-021` `active` — lifecycle closure is human-owned and no `.hai` human-approved record was edited.
- Delivery: branch `hai/INT-021-input-monitoring`, base `ce27890`, commits `d847778` (approved spec + recon observations), `0d9ab38` (M1 code + tests); worktree `.hai-worktrees/INT-021-input-monitoring` retained with all gate/review/integration evidence. No version bump, release, DMG, install, TCC reset, live provider call, PR or merge was performed.

## 2026-11-06

### Phase: Right-Option combo cancellation, without an activation delay

- Human approved cancellation when right Option participates in a keyboard combo and explicitly accepted a brief HUD flash. Instant standalone activation and the existing minimum transcription hold remain unchanged; neither reverted PR #14 nor #15 was restored.
- [Hotkey monitor](<Sources/superwhisper/HotkeyMonitor.swift>) observes key-down/up as well as modifier events through the listen-only tap, global monitor and pass-through local monitor. Already-held keys block activation; another key cancels an admitted hold exactly once. A cancellation latch survives repeats and duplicate sources until stable Option release. Polling also detects sampled ordinary-key/modifier combos; the existing 35 ms timer, 4/24 release debounce, key-58 release fallback and final physical-state recheck are preserved.
- [Runtime](<Sources/superwhisper/MainPageRuntime.swift>) carries explicit press/cancel/release callbacks, revokes a queued start, serializes cleanup after actor entry and retains physical-hold suppression through pending configuration changes. Independent review caught initially blocked holds and new combos during an older transcription losing their latch on monitor replacement; both now pin replacement until release, without discarding the older transcription.
- [Dictation controller](<Sources/superwhisper/DictationController.swift#L456-L467>) adds reusable, idempotent recording-only cancellation: stop sampler/recorder, remove captured audio, publish idle with the existing cancelled outcome. No transcription, History save or insertion occurs for cancelled audio. Shutdown/retirement remains separate; the unchanged HUD hides from the normal recording projection.
- Added **25 regressions** across [native monitor tests](<Tests/EchoTests/HotkeyMonitorTests.swift>), [actor feedback tests](<Tests/EchoTests/DictationFeedbackTests.swift>) and [runtime/HUD tests](<Tests/EchoTests/MainPageRuntimeTests.swift>). Coverage includes both press orders, Delete/forward Delete/arrows/letters/modifiers, repeats, duplicate adapters, polling/release safeguards, queued cancellation, discarded audio, next-session reuse, previous-result preservation and settings changes during suppressed holds.
- Stabilization preserved the [clipboard source audit](<Tests/EchoTests/PasteboardInvariantTests.swift>) unchanged: command-key observation uses an explicit AppKit modifier-flag conversion rather than introducing its forbidden synthesis token. No audit exemption, weakened assertion or pasteboard API was added. [README](<README.md>) documents cancellation and its unreleased status.
- Validation passed: `swift build`; focused cancellation plus clipboard audit **64/64**; full `swift test` **380/380**, zero failures; `swift build -c release`; `git diff --check`. Local, ignored evidence: [full test result](<logs/option-combo-32AB2F16-708B-4CAA-BEFD-4FFC73352A2E/full-final.log#L855-L857>) and [release build](<logs/option-combo-32AB2F16-708B-4CAA-BEFD-4FFC73352A2E/release-final.log>).
- Native global/local delivery, physical word deletion/focus and live sided-key behavior still require a manual smoke check; poll-only fallback can miss a combo entirely between its samples. No app installation/relaunch, TCC/login changes, real microphone/provider/output operation, version bump, release, commit or PR was performed.
- Pre-existing adjacent follow-up, outside this combo patch: a new standalone Option hold rejected during a previous transcription is not latched by the busy-down path, so a pending configuration replacement after that result completes can re-admit that still-held clean key. Suppressed combo holds are covered and fixed; standalone busy-hold ownership was not changed.

### Phase: Local install and relaunch of the combo-cancellation build

- On explicit human authorization, gracefully terminated the existing Echo (PID 77326), ran the [installer](<scripts/install_app.sh>) with the same Apple Development identity and `OPENAI_API_KEY` unset to prevent environment-driven configuration replacement, then reopened [Echo](</Users/rawhad/Applications/Echo.app>). Signature verification passed; configuration and History SHA-256 hashes were unchanged across installation. No permissions reset or login-policy change was performed.
- Installed/current release executables share Mach-O UUID `A8386B75-0E3C-32EE-AA8B-C3294E49E6D7`; exactly one installed-bundle instance finished launching, PID 19719. Local evidence: [build identity](<logs/option-combo-install-7A4B4580-D13C-4D1C-9CFC-38227A650AEB/build-identity.log>) and [launch verification](<logs/option-combo-install-7A4B4580-D13C-4D1C-9CFC-38227A650AEB/launch.log#L1-L3>).
- [Startup diagnostics](</Users/rawhad/logs/echo_diagnostics.log#L17049-L17050>) at `2026-11-06T22:41:55Z` report readable History with 39 entries and `eventTap,globalMonitor,localMonitor,poll` started. Actual Option+Delete word deletion and clean dictation remain human smoke checks; no synthetic typing, live provider request or microphone test was initiated for validation.
- Post-install human smoke confirmation: the user reported “it seems to be working, great job” and explicitly authorized committing the current change and pushing to `main`. This is user-reported validation, not an automated native-keyboard test matrix.

### Phase: Release v0.6.0 (build 9)

- Human requested a new release, then explicitly selected `v0.6.0`. Reviewed the previous stable `v0.5.0` release and prerelease/tag/packaging conventions; retain a single arm64 DMG, annotated tag, checksum in release notes, credential guidance and both fresh-install/safe-update agent prompts. Publication target: [stable Latest v0.6.0](<https://github.com/RohanAwhad/superwhisper-clone/releases/tag/v0.6.0>).
- Net changes since `v0.5.0`: right-Option combo cancellation, amber-ember recording HUD and explicit Input Monitoring registration/recovery guidance. Reverted shortcut customization and polling-release PR behavior are excluded. Existing minimum hold, release debounce, clipboard-free output and History persistence remain unchanged.
- Updated [packager](<scripts/package_release.sh>), [installer](<scripts/install_app.sh>), [setup examples](<docs/SETUP.md>), [README](<README.md>) and [install runbook](<INSTALL.md>) for `0.6.0`/numeric build `9` and factual signing/permission guidance. The app inside the DMG is certificate-signed, not notarized; the script does not sign the DMG container. Historical release records and the separate iOS version are untouched.
- Release validation passed: shell syntax checks, `git diff --check`, `swift build`, full offline `swift test` **380/380** and explicit arm64 release build/packaging. Local [test result](<logs/release-v0.6.0-29F98CC6-ADBF-492D-8969-9D86BBB36199/swift-test.log#L855-L857>) and [packaging log](<logs/release-v0.6.0-29F98CC6-ADBF-492D-8969-9D86BBB36199/package.log>).
- Artifact: [Echo-0.6.0.dmg](<dist/Echo-0.6.0.dmg>), **866,879 bytes**, SHA-256 `17a2805102fd98b1ebb5a762382c7ebac788a361cf8608ff2547b7b96f94f0bb`. `hdiutil verify` passed. Read-only mount confirmed version `0.6.0`/build `9`, `com.echo.app`, macOS minimum `13.0`, arm64, team `X4S29CEYYG`, expected certificate/designated requirement and a valid strict signature.
- [Artifact audit](<logs/release-v0.6.0-29F98CC6-ADBF-492D-8969-9D86BBB36199/artifact-verification.log>) passed the strict app/payload allowlist, signed-output versus mounted-file hashes, linked-library path check and product/executable credential-pattern scans. The binary UUID matches the locally smoke-confirmed build; 25 product/packaging input hashes are recorded for final-tag provenance. Image was detached after verification; older DMGs and the running installed app were left untouched.
- [Release notes](<logs/release-v0.6.0-29F98CC6-ADBF-492D-8969-9D86BBB36199/release-notes.md>) retain both previous agent-prompt formats, now pinned to `v0.6.0`, build `9` and the exact checksum, with accurate signing and required Input Monitoring guidance. The install runbook's shell-profile check now lists matching filenames, never credential assignment values.
- User-reported smoke success applies to the earlier local signed install, not an exhaustive native matrix or a live test of this new DMG. No new installation, TCC reset, login mutation, microphone/provider test, iOS version change or runtime source edit was performed for packaging. Publication remains gated on exact tag/source provenance and uploaded/downloaded asset verification.

### Phase: v0.6.0 publication and post-upload verification

- Published [v0.6.0](<https://github.com/RohanAwhad/superwhisper-clone/releases/tag/v0.6.0>)
  as stable **Latest**, not draft/prerelease, at `2026-11-06T23:00:31Z`.
  Repository remains private; previous releases were not changed.
- Annotated tag `v0.6.0` peels to release commit
  `f51cc82f5a7279908796a3e719a66e496916c8bf`, containing the fix `36e1348`.
  The version commit and tag were pushed atomically; the tag is not retargeted.
- GitHub release ID `437145914`, asset ID `718857556`: exactly one uploaded
  [Echo-0.6.0.dmg](<https://github.com/RohanAwhad/superwhisper-clone/releases/download/v0.6.0/Echo-0.6.0.dmg>), 866,879 bytes.
- Local artifact, REST asset digest and fresh authenticated draft/published
  downloads all match SHA-256
  `17a2805102fd98b1ebb5a762382c7ebac788a361cf8608ff2547b7b96f94f0bb`.
- REST readback verifies Latest selection, stable/published state, reviewed body
  and both checksum-pinned install/update prompts, unchanged asset identity,
  size/digest, and the remote annotated tag's exact source commit.
- Clean-release-commit gates passed again: debug build, **380/380** offline
  tests, arm64 release build and identical raw executable checksum. All 25
  packaged product/script inputs match the committed source exactly.
- Local [published verification](<logs/release-v0.6.0-29F98CC6-ADBF-492D-8969-9D86BBB36199/published-verification.log#L1-L6>) and
  [clean-commit tests](<logs/release-v0.6.0-29F98CC6-ADBF-492D-8969-9D86BBB36199/tagged-swift-test.log>) retain evidence.
- No reinstall, TCC reset, provider call or login mutation was used to validate
  publication. This post-release audit is documentation only; the released app
  and immutable tag remain unchanged.

## 2026-12-16

### Recording reliability investigation, phases 1–4

- Mapped [70 cases](docs/recording-reliability.md), added opt-in `LOGGING_LEVEL=debug` diagnostics and [14 offline tests](Tests/EchoTests/RecordingReliabilityTests.swift), and extended the close-window test. No hotkey policy changes.
- Reproduced the premature stop in 10/10 independent simulated holds. Both Option key codes read up while the aggregate flag stayed set. Poll 24 ended capture at nominal 840 ms, hid the HUD and triggered transcription before the simulated 3 s release. A left-only sample during an active hold survived. [Local traces](logs/recording-reliability-k04HiHxV/verified-repetitions.log#L1-L10)
- Four strict expected failures remain open. Cases 09 and 10 cover the poll-only and false-event release paths, 22 sends zero-byte audio to transcription, and 30 starts a rejected hold after monitor replacement. The [initial run](logs/recording-reliability-k04HiHxV/unclassified.log#L662-L694) exposed all four before classification.
- Debug and release builds passed. [Full suite](logs/recording-reliability-k04HiHxV/final-full.log#L680-L719) ran 394 tests with four expected failures and no unexpected failures. The 10,000 seeded bounded-dropout scenarios and 1,000 recording cycles passed.
- Physical input, microphone, OS grants, live transcription, patch comparison and fixes remain outside this run. The affected machine's cause is unconfirmed.

### Recording reliability fixes, cases 09, 10, 22 and 30

- Kept right Option as the only activation key. An active hold now survives missing per-key samples while the Option flag is set. A positive final recheck also clears a stale release event. Genuine releases still work through polling alone.
- Reject and remove zero-byte captures before transcription. Defer monitor replacement until a press rejected during transcription is released, then use the newly selected provider for the next press.
- Removed all four expected-failure markers. Added coverage for discarded files and recovery, flag-only holds, the final release recheck and provider changes. Expanded randomized dropouts to 60 polls and 30 after a false release.
- [Ten independent reruns](logs/recording-fixes-MAJQtgF6/repetitions.log#L1-L10) kept the HUD visible at simulated 840 ms, then stopped and transcribed once at 3 s. [Full offline suite](logs/recording-fixes-MAJQtgF6/full.log#L896-L898) passed all 397 tests, including the previous 394 and three new methods. No expected failures or skips.
- [Release build and 75 focused tests](logs/recording-fixes-MAJQtgF6/release.log#L267-L276) passed, including 10,000 keyboard sequences and 1,000 recording cycles.
- No installation, physical input, microphone, permission changes or live provider checks. The [live checklist](docs/recording-reliability.md#live-follow-up-with-permission) remains open.

## 2026-12-29

### Phase: INT-023 live transcription HUD — approved spec and accepted M1; M2 docs

- Spec: [docs/live-transcription-hud-spec.md](<docs/live-transcription-hud-spec.md>) draft 2 approved after an independent SPEC_REVIEWER **PASS** (round 2; both round-1 spec blockers fixed; deferred WARN/NIT only), recorded in `logs/hai-build-loop/INT-023/spec-approved.md` and committed as `21006a0`.
- M1 accepted by independent review **PASS_WITH_WARN** (`logs/hai-build-loop/INT-023/m1-review-r2.md`): round 1 returned FAIL with four CODE_BLOCKERs in late-preview compensation and clear-epoch capture; all four were independently reproduced as fixed. Two deferred WARNs and one deferred NIT remain: BR2-01 (History projection same-id upsert with a different date replaces `recordedAt`; no production caller), BR2-02 (async clear-epoch fallback on non-production dependency construction), BR2-03 (three regression tests use fixed sleeps). No blocker remains.
- Accepted M1 behavior: 3.0 s whole-file preview ticks through the existing configured OpenAI/Gemini seam (no new provider, endpoint, permission or streaming service; one preview in flight); 15 s per-attempt timeout; previews are provisional and only HUD/History-draft, never inserted; the HUD stays visible through `.transcribing` holding the last accepted preview and, after the first preview, shows the borderless 25% waveform / 75% transcript split with at most the last three lines; History keeps one entry per session (first preview creates it, later previews update in place, final replaces it); the final gets at most one retry after a 0.8–1.2 s jittered gap only for transient failures; a failed or empty final keeps the last preview in History and inserts nothing; cancelled/short holds leave no entry.
- Tests: **439/439** offline tests passed, 0 failures, 0 skipped — 397 baseline + 42 new (11 preview, 14 History, 7 retry, 10 HUD). Three approved existing-expectation updates: `MainPageIntegrationTests.swift` (one `.transcribing` HUD expectation now presented), `MainPageViewTests.swift` (same expectation plus additive preview/frozen-level assertions) and `RecordingHudPaletteTests.swift` (additive identifier/control counts and preview geometry/accessibility expectations). `PasteboardInvariantTests` unchanged and passing. `swift build`, `git diff --check` and `worktree.py verify` clean.
- **G6 live verification: PASS** (`logs/hai-build-loop/INT-023/live/live-verification.md`). Real microphone plus configured Gemini and OpenAI endpoints; the real installed app and the env-gated harness covered MV-001…MV-008. Live testing found two real defects, both fixed in `947d3a3`: the in-progress m4a snapshot was rejected by Gemini (SD-002: AVAudioEngine PCM → decodable whole-buffer WAV snapshots, final still 16 kHz mono AAC m4a), and the leading ellipsis re-wrapped/clipped the last line (fit the ellipsis inside the column). 442/442 offline tests pass after the fixes (450/450 after the code-review R3 fixes); snapshot and HUD evidence (real-app screenshots under `logs/hai-build-loop/INT-023/live/`) is gitignored. MV-004 injected the transient fault at the transcribe seam; MV-002 was inspected against the dark app window only (light-document/light+dark terminal backdrops not captured). Test volume was temporarily raised for speaker→mic capture and restored; the History backup was restored byte-identical.

### Phase: INT-023 live HUD flow polish — post-merge feedback

- Human video review of the merged build reported: no padding between the waveform and transcript; preview text popping in as whole chunks; and a frozen/stuck first-preview transition around the 4s mark.
- Root cause of the stall (process sample): `EchoWindowController.render` always called `HistoryPageView.render`, even while the Setup tab was selected. The first preview added a History draft id, changing the tile signature and rebuilding ~600 tiles synchronously on the main thread (~4s). The HUD render queue waited behind it. Fix: the hidden History page is no longer rendered on dictation updates; switching to the History tab renders it on demand.
- Layout: `RecordingHudController.transcriptGap = 12` pt between the 25% waveform column and the 75% transcript column; the real-font wrap measurement subtracts the same gap.
- Flow: newly arrived preview characters (the newest line) fade in over up to 0.60s instead of popping in at full opacity. The label's attributed string holds the full text from the first frame (layout/accessibility are unchanged); earlier lines stay opaque, only the new line reveals, and `accessibilityDisplayShouldReduceMotion` skips the animation. A pending reveal is cancelled on a new preview or hide.
- Verified: real app right-Option hold (silence) showed the timer ticking 0:00→0:11 with no AX/unresponsive gap during first-preview and later previews (previously froze at 0:04 for ~4s). Offline suite: **451/451, 0 failures, 0 skipped**; new `testPreviewRevealAnimatesNewCharactersAndSettlesOpaque` plus gap assertions. The temporary live History entries from this verification were removed.

### Phase: INT-023 waveform viewport — trim, don't scale

- Human feedback after the flow polish: when the live transcript appears, the waveform was being shrunk to fit the 25% column. The bars should keep the compact bar pitch (bar width + gap + height) and the 25% column should be a clipped viewport on the newest (rightmost) quarter of the 40-bar waveform, shifted left into the old waveform column.
- First attempt (superseded): viewport at the compact bar pitch showing the newest 10 bars, with a short left→right settle scroll. Follow-up feedback: the 10 full-size bars felt too big/fast, and the scroll transition was disliked.
- Revised final: the preview column shows the newest **20 of 40 bars at half the compact bar pitch** (matching the supplied reference density); the scroll animation is gone. The first preview now performs a ~0.25s right→left **wipe**: a snapshot of the old compact HUD is pinned in a left-anchored clipping view whose width collapses, revealing the new split layout from the right. Later preview updates do not replay it. Reduce Motion skips the wipe and snap.
- Structure: `RecordingWaveformView.trailingBarFraction = 0.5`; `barStep` = column width / (40 × 0.5) = half the compact step; `trailingScrollOffset` is fixed at 20 (start index of the newest half). `beginPreviewWipeIfNeeded()` captures the old view image and runs on the main actor; `clearPreviewWipe()` runs on hide. Tests assert the half-pitch step, offset 20, reset on hide, and a mid-wipe snapshot check was run in a temp harness (not committed).
- Offline suite: **452/452, 0 failures, 0 skipped**; `swift build` clean.

### Phase: INT-023 live transcription becomes an opt-in toggle (default off)

- Human feedback after the waveform iterations: the live transcript inside the HUD is not wanted for normal use. Keep the mechanism but hide it behind a Setup-tab toggle.
- Added persisted `live_transcription_enabled` to `config.json` (default absent/false = off). `AppConfig.liveTranscriptionEnabled`, `PersistedConfig.liveTranscriptionEnabled`; `SetupDraft.config(preserving:)` keeps the saved value; save is a locked read-modify-write helper.
- Setup tab bottom: new **Live transcription** card with the checkbox **Show live transcription while recording** (identifier `live-transcription-enabled`). Off = one final transcription request at release, no preview loops, no snapshot calls, HUD stays the old full-width compact layout. On = the existing 3s whole-file preview + split HUD behaviour.
- `DictationController` gets `liveTranscriptionEnabled` (default true for test harness backwards compatibility; production reads `config.liveTranscriptionEnabled`). `startPreviewLoop` guard makes off cost zero preview calls. Toggling saves the config, re-observes it, and `savedSettingsObserved` sets `needsControllerReconfiguration` when the flag changes so the next idle session has the right controller.
- Tests: `testLiveTranscriptionDefaultsOffPersistsAndPreservesOtherFields` (default false, round-trip, field-preserving save) and `testDisabledLiveTranscriptionMakesOnlyTheFinalCall` (0 snapshot/preview calls; exactly the final recording URL). Full suite: **454/454, 0 failures, 0 skipped**.

### Phase: transcribing HUD feedback — no frozen "Listening..." on release

- Human demo: after releasing right Option (live preview off), the HUD sat frozen for 1–2 s of provider round-trip, then text appeared. Timer, "● Listening…", hint and waveform all stayed static, which reads as an app freeze.
- No token-free way removes the network latency (and live preview is explicitly default off). Fix the feedback layer instead: as soon as the projection reaches `.transcribing`, the HUD switches the header to "● Transcribing…" with a cycling ellipsis every 280 ms, changes the hint to "Finishing your transcript…", and shimmers the existing waveform alpha with a main-actor Task (40 ms tick). The `levels` array is unchanged (frozen recording data). On hide/next recording the Listening state, hint and waveform animation restore.
- Accessibility label switches to "Recording: transcribing". Existing recording-state strings and geometry are unchanged.
- Added `testTranscribingShowsActiveIndicatorInsteadOfFrozenListeningState`; full suite **455/455, 0 failures, 0 skipped**.


## 2026-12-30

### Phase: INT-024 rename to Erlo — M1 implementation

- Renamed the SwiftPM package, product, executable and test targets to `Erlo`/`ErloTests`, with `Sources/erlo` and `Tests/ErloTests`; renamed all Echo-derived Swift symbols, UI/menu/controller types, AppleScript/UI copy, paths, temporary filenames, queue labels, Services names and `ERLO_*` env vars. iOS scaffold, targets, bundle ids, app group, URL scheme, directories and `make_secrets.sh` now use Erlo.
- Added `LegacyIdentity.swift` as the single product-source home for retained legacy identifiers, plus the copy-forward `LegacyDataMigration`: required `config.json`, `transcription-history.json` and `connection-receipt.json` copies stage in same-directory temp files and publish only after every stage succeeds; legacy sources are never moved, deleted, merged or overwritten; a required failure halts startup with a local path-naming error; the diagnostics log copies best-effort after publish. Startup wiring runs before app-state creation in `ErloApp.main` and again idempotently in `MainPageDependencies.live()`.
- Added `LoginIdentityMigration` for the installer-not-run path: a verified previous-name launch agent is unloaded, its original plist byte-backed-up under `~/Library/Application Support/Erlo/Legacy/`, moved out of the canonical path, and the normal Erlo login item is registered only when the effective migrated preference is on. The installer verifies the previous-name agent before moving anything, backs up the original plist, moves a verified previous app to its timestamped legacy backup, installs `Erlo.app`, and retargets the same path/label agent to Erlo with enabled/disabled state preserved; foreign plists stay byte-identical. Its config guard writes env-derived config only when neither new nor legacy config exists.
- Rewrote live docs (README, INSTALL, UNINSTALL, SETUP, permission troubleshooting, recording reliability, AGENTS) with Erlo naming, migration/upgrade/rollback, retained-legacy-identifier tables inside SD-006 marker regions, new repository URL, independence statement and license link. Added MIT `LICENSE` (Copyright 2026 Rohan Awhad) and `docs/name-conflict-check.md` recording the preliminary RES-030 screen accepted by DEC-089, explicitly not legal clearance. Historical docs, `.hai` state, frozen specs/evidence/ui drafts and pre-existing devlogs bytes remain unchanged.
- Added `RenameMigrationTests` (12 tests), `BrandingAuditTests` (6), `RenameIdentityTests` (5) and `LoginIdentityMigrationTests` (7); updated every existing test copy/path expectation and `PasteboardInvariantTests` paths without weakening its audit. `swift build`, full `swift test` (**485 tests, 0 failures, 0 skipped**) and gates G-01–G-12 plus G-15 pass; exact gate outputs are in `logs/hai-build-loop/INT-024/gate-g-*.log`. Extra staged installer variants (enabled without flag, disabled, foreign plist, unverified old app, fresh flag, existing new config) pass in `logs/hai-build-loop/INT-024/extra-installer-variants.log`. Manual G-13/G-14, MV-* live install/TCC/login/GitHub checks and v1.0.0 tagging were not run (out of scope).

### Phase: Release v0.7.0 (build 10)

- Human requested a new release after merging the Erlo rename. Chose v0.7.0/build 10 because the v1.0.0 milestone still has open issues. Renamed the GitHub repository to `RohanAwhad/erlo` first so the live docs URL resolves; local origin now points at the new URL.
- Net changes since v0.6.0: optional live transcription preview (default off), HUD preview/waveform/transcription feedback polish, and the Echo to Erlo rename with upgrade-safe data/login migration, MIT license, and name-conflict record. Existing dictation, History, insertion and provider behavior are unchanged.
- Bumped live version anchors to 0.7.0/build 10 in the installer, packager defaults, setup examples, README release note, and identity test expectations. Historical specs, evidence and older devlog entries were left intact.
- Validation: swift build passed; full offline swift test 489/489, 0 failures, 0 skipped. The first run after the README wording change had a transient MainPageRuntime test failure; rerunning the focused test and the full suite passed.
- Packaged `dist/Erlo-0.7.0.dmg` (1,022,706 bytes) with SHA-256 `0422730f0a0951cbeb290bb813a9c17e41fc51cfdd4b1efd9c9c5527b6efae78`; hdiutil verify passed and read-only mount confirmed version 0.7.0/build 10, bundle id com.echo.app, executable Erlo, Apple Development team X4S29CEYYG, and valid strict signature.
- Local evidence: `/Users/rawhad/1_Projects/personal_projects/superwhisper/logs/release-v0.7.0.y5JLgy/` (swift-test.log, package.log, artifact.sha256, dmg-verify.log, release-notes.md). Manual TCC/next-login/live-provider checks remain unrun.

### Phase: v0.7.0 publication and post-upload verification

- Published [v0.7.0](https://github.com/RohanAwhad/erlo/releases/tag/v0.7.0) as stable **Latest**, not draft/prerelease, at 2026-12-31T05:55:41Z. GitHub release id 504972330.
- Annotated tag `v0.7.0` peels to release commit `53a7cb128a80635dc98ae1929d1973e36c7c7a43`; remote main is that commit. The tag was pushed before release creation and was not retargeted.
- Exactly one asset: `Erlo-0.7.0.dmg`, 1,022,706 bytes, with REST digest and fresh download SHA-256 `0422730f0a0951cbeb290bb813a9c17e41fc51cfdd4b1efd9c9c5527b6efae78`; downloaded bytes match the local DMG byte-for-byte.
- GitHub redirects the previous `RohanAwhad/superwhisper-clone` API path to `RohanAwhad/erlo`; local origin and all live docs use the new URL. No older release was edited.
- Evidence: `/Users/rawhad/1_Projects/personal_projects/superwhisper/logs/release-v0.7.0.y5JLgy/` (published-release-api.json, latest-release-api.json, published-checksum.txt, release-notes.md).

### Phase: Release v0.8.0 (build 11)

- Human selected the original **Ember Ribbon** icon for Erlo and requested v0.8.0. Added the Ember Ribbon `.icns` as the package resource and bundle icon, with dock icon wiring for `swift run`, plus a 1024px source icon and README mark.
- Package.swift now processes `Sources/erlo/Resources`; `ErloAppIcon` loads `AppIcon.icns`; `install_app.sh` and `package_release.sh` copy it to `Contents/Resources/AppIcon.icns` and declare `CFBundleIconFile=AppIcon`. New AppIconTests cover resource loading and bundle wiring.
- Bumped live version metadata to 0.8.0/build 11 across the installer, packager defaults, setup examples, README note and identity test expectations. All v0.7.0 behavior is unchanged.
- Validation: swift build passed; full offline swift test 491/491, 0 failures, 0 skipped. DMG verification passed; mounted app reports version 0.8.0/build 11, com.echo.app, executable Erlo, AppIcon.icns present and strict signature valid (team X4S29CEYYG).
- Packaged `dist/Erlo-0.8.0.dmg`, 3,343,642 bytes, SHA-256 `fd81ab6be29aaf20885c8be1276481de6fd7650b1d0736008790800e5f7cd9dd`. Evidence: `/Users/rawhad/1_Projects/personal_projects/superwhisper/logs/release-v0.8.0.wdPWZZ/`.

### Phase: v0.8.0 publication and post-upload verification

- Published [v0.8.0](https://github.com/RohanAwhad/erlo/releases/tag/v0.8.0) as stable **Latest**, not draft/prerelease, at 2026-12-31T06:55:29Z. GitHub release id 505019281.
- Annotated tag `v0.8.0` peels to release commit `68e4bb1e325a0bd163c0384789825f7b35d9e1a4`. Exactly one asset: `Erlo-0.8.0.dmg`, 3,343,642 bytes, SHA-256 `fd81ab6be29aaf20885c8be1276481de6fd7650b1d0736008790800e5f7cd9dd`. REST digest and fresh download match; downloaded bytes are identical to the local DMG.
- Evidence: `/Users/rawhad/1_Projects/personal_projects/superwhisper/logs/release-v0.8.0.wdPWZZ/`. No older release was edited.

### Phase: GitHub Pages landing page

- Added `docs/index.html`, `docs/.nojekyll`, and responsive Ember Ribbon web icon sizes; enabled GitHub Pages from `main` `/docs` at https://rohanawhad.github.io/erlo/. Repository homepage and description now point to the site.
- Added a stable unversioned `Erlo.dmg` asset to the v0.8.0 release so `/releases/latest/download/Erlo.dmg` keeps working for future versions.
- Verified with Playwright at 1440px and 390px (no horizontal overflow, correct CTA labels/hrefs, images load, no page errors). Clicking the live download button produced `Erlo.dmg` with SHA-256 `fd81ab6be29aaf20885c8be1276481de6fd7650b1d0736008790800e5f7cd9dd`.
