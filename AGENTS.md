# AGENTS.md

## Purpose
- This file is for agentic coding agents working in `superwhisper`.
- Prefer minimal diffs and repo-local conventions over broad refactors.
- Read implementation code first; do not rely only on docs.

## Repository Lay of the Land
- Build system: Swift Package Manager (`Package.swift`).
- Product: executable `Echo`.
- Main source path: `Sources/superwhisper/` (module-per-concern, no monolith).
  - [AppDelegate.swift](<Sources/superwhisper/AppDelegate.swift>) — retained windows, native lifecycle/control wiring, Service registration, `@main`
  - [MainPageRuntime.swift](<Sources/superwhisper/MainPageRuntime.swift>) — production effect runner and explicit config/auth/permission/monitor/actor/login I/O boundaries
  - [AppState.swift](<Sources/superwhisper/AppState.swift>), [AppStore.swift](<Sources/superwhisper/AppStore.swift>) — state, reducer, typed events/effects
  - [SetupState.swift](<Sources/superwhisper/SetupState.swift>) — saved/draft connection receipts, setup readiness, ordered recording projection
  - [DictationShortcut.swift](<Sources/superwhisper/DictationShortcut.swift>) — pure binding/capture/reserved model, exact begin/end predicates and persisted shortcut shape
  - [ProviderConnection.swift](<Sources/superwhisper/ProviderConnection.swift>) — non-generating HTTP probes and sanitized typed results
  - [LaunchAtLogin.swift](<Sources/superwhisper/LaunchAtLogin.swift>) — desired/observed login policy, installed-app and verified legacy adapters
  - [DictationController.swift](<Sources/superwhisper/DictationController.swift>) — serialized recorder/meter, sequenced actor feedback, text output and retirement
  - [TranscriptionHistory.swift](<Sources/superwhisper/TranscriptionHistory.swift>) — versioned history document, 1000-entry actor store, transient projection/status text
  - `HotkeyMonitor.swift` — event tap + global monitor + poll backends
  - `Transcriber.swift` — `AppConfig`/`PersistedConfig`, `OpenAITranscriber`, `TranscriberFactory` (provider dispatch)
  - `GeminiTranscriber.swift` — `VertexGeminiTranscriber` (Gemini on Vertex AI)
  - `VertexAuth.swift` — `VertexTokenProvider` (ADC OAuth token minting + cache)
  - `ShellEnvSeed.swift` — first-run config seeding from shell profiles
  - `Logging.swift`
  - [EchoWindowController.swift](<Sources/superwhisper/UI/EchoWindowController.swift>) — persistent setup cards plus the Setup/History tab shell; [HistoryPageView.swift](<Sources/superwhisper/UI/HistoryPageView.swift>) — newest-first history tiles, per-tile Copy, Clear and the unreadable banner; [RecordingHudController.swift](<Sources/superwhisper/UI/RecordingHudController.swift>) — read-only nonactivating recording HUD
  - [EchoMainMenu.swift](<Sources/superwhisper/UI/EchoMainMenu.swift>) — app/Edit responder actions; existing speech Service/backend is separate from INT-009 UI
- Installer script: `scripts/install_app.sh`; release packaging: `scripts/package_release.sh` (`dist/Echo-<version>.dmg`).
- Runtime config path: `~/Library/Application Support/Echo/config.json`.
- Diagnostics log path: `~/logs/echo_diagnostics.log`.
- Tests: [EchoTests](<Tests/EchoTests>) — XCTest behavior, native controls/lifecycle and injected production adapters; discover the current count with `swift test list`.
- CI status: no `.github/workflows/` files checked in.
- Setup & orientation (install, permissions, credentials for both providers): `docs/SETUP.md`.
- Permission troubleshooting: `docs/troubleshooting-permissions.md`.
- Project history lives in `devlogs.md`; read it at session start.

## Build, Run, Lint, Test Commands

### Prerequisites
- macOS 13+.
- Swift 6.2+ (`swift --version`).

### Build
- Debug build: `swift build`
- Release build: `swift build -c release`
- Clean artifacts: `swift package clean`
- Resolve dependencies only: `swift package resolve`

### Run
- Run app from package: `swift run`
- Run explicit executable: `swift run Echo`
- Build and install app bundle: `./scripts/install_app.sh`
- Legacy installer launch agent: `./scripts/install_app.sh --launch-at-login`
- Installed app also has the setup login switch/default; its saved preference is distinct from actual OS registration. Bare SwiftPM execution reports login registration unavailable.
- Build release DMG: `./scripts/package_release.sh` (version via `ECHO_VERSION`)
- The installer signs with a detected `Apple Development` identity (override with
  `ECHO_SIGNING_IDENTITY`) and falls back to ad-hoc only when none exists. Ad-hoc
  signing ties TCC permissions to the binary hash, so Microphone / Accessibility /
  PostEvent / Input Monitoring must be re-granted after every rebuild. If a rebuild
  breaks hotkey or cursor insertion, read `docs/troubleshooting-permissions.md`
  before changing code — it is almost never a code bug.

### Test
- Run all tests: `swift test`
- List available tests: `swift test list` (`swift test --list-tests` is deprecated).
- Run one suite: `swift test --filter 'EchoTests.MainPageViewTests'`
- Run one method: `swift test --filter 'EchoTests.MainPageViewTests/testReadyHintIsNonActionable'`
- Alternate single-test syntax: `swift test -s 'EchoTests.MainPageViewTests/testReadyHintIsNonActionable'`
- Run tests with coverage: `swift test --enable-code-coverage`
- Print coverage JSON path: `swift test --show-codecov-path`
- Set `ECHO_TEST_ROOT` to an absolute, run-owned descendant of this checkout's `logs/` to isolate evidence. [TestPaths.swift](<Tests/EchoTests/TestPaths.swift>) rejects escapes and otherwise uses unique run/fixture/log paths. This selects artifacts only, not fake product behavior.

### Lint / Formatting
- No linter config exists in-repo (`.swiftlint.yml` not found).
- No formatter config exists in-repo (`.swift-format` not found).
- If `swift-format` is installed, use:
  - Lint: `swift format lint --recursive Sources Tests Package.swift`
  - Format: `swift format format --in-place --recursive Sources Tests Package.swift`
- If `swift-format` is unavailable, gate changes with `swift build` and manual style checks.

### Recommended Verification Loop
- Fast compile check: `swift build`
- Full local check: `swift build && swift test`
- Manual runtime smoke (`swift run`, permissions, dictation, next login) needs explicit authorization when it can touch personal OS/config/provider state; do not make it an automated test prerequisite.

## Code Style Guidelines

### Imports
- Keep imports at file top.
- Use stable ordering (prefer alphabetical).
- Avoid unused imports.

### File Organization
- Keep changes local; avoid spreading a small feature across many files.
- The codebase is already split by domain (config, audio capture, transcription, monitor, UI); extend the existing module rather than adding new ones.
- Extract only when it improves correctness or reuse.

### Types and Contracts
- Define function I/O contracts early (inputs, outputs, optionality).
- Prefer `struct` for data containers and config.
- Prefer `enum` for stateless namespaces/helpers.
- Prefer `final class` for reference lifecycle/controllers.
- Prefer `actor` for async mutable state coordination.
- Add explicit types to stored properties and key constants.

### Naming
- Types/protocols: `UpperCamelCase`.
- Variables/functions/properties: `lowerCamelCase`.
- Boolean names should be predicate-like (`isRecording`, `didStartRecorder`).
- Action methods should be verb-led (`runDiagnostics`, `refreshState`).
- UI callback closures should follow `on<Action>` naming.

### Control Flow and Formatting
- Use `guard` for invalid state and early exits.
- Keep happy path straight; return early on failures.
- Avoid deep nesting when a guard/return keeps flow clearer.
- Match existing multiline style (trailing commas, one argument per line when long).

### Optionals
- Prefer `guard let` / `if let` over force unwrap.
- Return `nil` or `false` for recoverable failures.
- Use force unwrap only for proven invariants.

### Error Handling
- For recoverable runtime paths, this repo often uses `try?` + explicit status/log updates.
- Do not add `do/catch` blocks without explicit user instruction.
- Surface useful failure context in logs or status text.
- Keep failures transparent; avoid hiding root causes with unnecessary abstraction.

### Concurrency and Threading
- UI updates must happen on `@MainActor`.
- Use `Task {}` to bridge async work from callbacks.
- Use `[weak self]` for escaping closures tied to UI lifecycle.
- Avoid shared mutable state outside actors/MainActor boundaries.

### Logging and Diagnostics
- Prefer `EchoLogger.log` for operational diagnostics.
- Keep logs concise and structured (include key values).
- Keep user-facing diagnostics actionable.
- Reserve `print` for temporary console feedback, not long-term diagnostics.

### Networking and I/O
- Build requests explicitly (method, headers, body).
- Keep API payloads typed (`Decodable`/`Codable`).
- Validate boundary inputs (config content, URLs, API key emptiness).
- Clean up temp artifacts after use.

### AppKit/UI Conventions
- Keep window/controller wiring explicit in app delegate setup; the runtime owns production effects.
- Use selector-based actions and typed closures; rendering itself must not perform I/O.
- Use structured recording generation/session/sequence and outcomes, never parse status strings to drive the HUD.
- Setup completion is separate from runtime eligibility and never requires a provider Test: readiness tracks saved settings + OS permissions, the last successful Test receipt persists (`connection-receipt.json`, fingerprinted against saved settings/ADC) and permissions are re-read on app activation. Ready guidance has no action; close is not Quit; recording feedback never activates the setup window.
- Keep desired login preference separate from observed OS state; refresh does not silently reconcile.
- Clipboard convention: dictation never reads or writes the pasteboard and has no `Cmd+V` fallback. The only Echo-initiated pasteboard write in the dictation/history feature is the explicit per-tile History **Copy** action; the standard Edit-menu text-field responder actions (`EchoMainMenu` Copy/Cut/Paste/Select All/Undo/Redo) are preserved, user-initiated only, and never invoked programmatically by dictation, history, output or diagnostic code.
  - `PasteboardInvariantTests` enforces this convention by auditing `Sources/superwhisper` and `Tests/EchoTests` source text on every `swift test`; it must pass, so a new pasteboard API site or a removed preserved site fails the suite — never delete, skip, weaken or exempt it.
- History privacy and persistence: never log transcript text — log ids, character counts, entry counts, typed methods/reasons and the history file path only. History is always on and persists at `~/Library/Application Support/Echo/transcription-history.json`, newest-first, capped at 1000 entries (oldest dropped FIFO); an unreadable file is never overwritten, truncated or deleted.

### Testing Guidelines
- Add tests under `Tests/EchoTests`.
- Prioritize behavior tests for core dataflow and edge cases.
- Inject true transport/auth/config/permission/monitor/recorder/output/login boundaries; exercise the actual delegate/runtime/adapters, not a duplicate coordinator.
- Native controls/layout may be constructed offscreen; inject presentation and Service-registration spies. Never call real login/TCC/microphone/clipboard/provider operations from tests.
- Keep test logs/temp files under the chosen root via `OfflineTestCase`/`TestPaths`; no user config, ADC or shell profiles.
- In iteration loops, run single tests via `swift test --filter` and verify a nonzero executed count.
- Cover at least: key hold timing, missing config, transcription empty result, insertion-unavailable output (saved to History, no clipboard), stale receipts/feedback, native Quit admission and owned-audio cleanup.
- Offline native flags/fixtures do not establish global focus, TCC, next-login or live-provider success; disclose unrun manual checks.

### Git / Patch Hygiene
- Keep patches surgical; avoid unrelated cleanup.
- Do not rename/reformat unrelated code in feature patches.
- Preserve existing behavior unless task explicitly changes behavior.
- Update `README.md` and `devlogs.md` when user-facing behavior changes.

## Cursor / Copilot Rules
- Checked for Cursor rules in `.cursor/rules/` and `.cursorrules`.
- Checked for Copilot rules in `.github/copilot-instructions.md`.
- None of these rule files currently exist in this repository.
- If added later, merge their instructions into this file and treat them as repo-local policy.

## Agent Done Checklist
- `swift build` passes.
- `swift test` passes.
- New behavior documented in `README.md` when relevant.
- `devlogs.md` updated for meaningful phase-level work.
- Diff is minimal and matches conventions above.
