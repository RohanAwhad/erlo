# AGENTS.md

## Purpose
- This file is for agentic coding agents working in `superwhisper`.
- Prefer minimal diffs and repo-local conventions over broad refactors.
- Read implementation code first; do not rely only on docs.

## Repository Lay of the Land
- Build system: Swift Package Manager (`Package.swift`).
- Product: executable `Echo`.
- Main source path: `Sources/superwhisper/` (module-per-concern, no monolith).
  - `AppDelegate.swift` — lifecycle, effect runner, diagnostics, `@main`
  - `AppState.swift` — root state, snapshot, pure behavior helpers
  - `AppStore.swift` — reducer, `AppEvent`, `AppEffect`
  - `DictationController.swift` — recorder, text output, dictation actor
  - `HotkeyMonitor.swift` — event tap + global monitor + poll backends
  - `Transcriber.swift` — `AppConfig`/`PersistedConfig`, `OpenAITranscriber`, `TranscriberFactory` (provider dispatch)
  - `GeminiTranscriber.swift` — `VertexGeminiTranscriber` (Gemini on Vertex AI)
  - `VertexAuth.swift` — `VertexTokenProvider` (ADC OAuth token minting + cache)
  - `ShellEnvSeed.swift` — first-run config seeding from shell profiles
  - `Logging.swift`
  - `SpeakWithEcho.swift` — "Speak with Echo": selection validation/pre-flight, the Vertex summary + TTS clients, the AppKit-free playback seam (`SpeakPlaybackController`, `SpeakControlsLayout`) and `SpeakWithEchoCoordinator`
  - `UI/SpeakControlsPanel.swift` — `SpeakControlsPanel`, `SpeakPanelConfiguration`, `SpeakAudioPresenter` (the four controls' panel)
  - `UI/EchoWindowController.swift`, `UI/EchoMainMenu.swift`
- Installer script: `scripts/install_app.sh`; release packaging: `scripts/package_release.sh` (`dist/Echo-<version>.dmg`).
- Runtime config path: `~/Library/Application Support/Echo/config.json`.
- Diagnostics log path: `~/logs/echo_diagnostics.log`.
- Test status: `Tests/EchoTests` (141 tests: 85 pre-existing + 53 offline Speak with Echo + 3 `ECHO_LIVE_SPEAK=1`-gated live cases that are skipped by default) — run with `swift test`.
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
- Install + launch at login: `./scripts/install_app.sh --launch-at-login`
- Build release DMG: `./scripts/package_release.sh` (version via `ECHO_VERSION`)
- The installer signs with a detected `Apple Development` identity (override with
  `ECHO_SIGNING_IDENTITY`) and falls back to ad-hoc only when none exists. Ad-hoc
  signing ties TCC permissions to the binary hash, so Microphone / Accessibility /
  PostEvent / Input Monitoring must be re-granted after every rebuild. If a rebuild
  breaks hotkey or cursor insertion, read `docs/troubleshooting-permissions.md`
  before changing code — it is almost never a code bug.

### Test
- Run all tests: `swift test`
- List available tests: `swift test --list-tests`
- Run one test target/case: `swift test --filter 'EchoTests.DictationControllerTests'`
- Run one single test method: `swift test --filter 'EchoTests.DictationControllerTests/testHandleKeyUpTranscribes'`
- Alternate single-test syntax: `swift test -s 'EchoTests.DictationControllerTests/testHandleKeyUpTranscribes'`
- Run tests with coverage: `swift test --enable-code-coverage`
- Print coverage JSON path: `swift test --show-codecov-path`
- The `EchoTests` target exists; prefer `--filter` on a suite while iterating.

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
- Runtime smoke check: `swift run` then verify window launch + hold-to-talk flow manually.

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
- Do not add broad catch-and-ignore patterns.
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
- Keep window/controller wiring explicit in app delegate setup.
- Use selector-based button actions and route behavior via closures.
- Centralize status string updates through a refresh function.
- Preserve current permission-gating flow for microphone/accessibility/input monitoring.

### Testing Guidelines
- Add tests under `Tests/EchoTests`.
- Prioritize behavior tests for core dataflow and edge cases.
- Isolate OS-bound behavior behind small adapters when unit-testing.
- In iteration loops, run single tests via `swift test --filter`.
- Cover at least: key hold timing, missing config, transcription empty result, and output-path fallback.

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
