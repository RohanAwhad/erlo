# Superwhisper / Echo — Deep Research Report

> Generated: 2026-08-12 | Session: opencode research session | Related topics: macOS dictation, Swift, hold-to-talk, OpenAI Whisper API
> Sources: 0 web + 22 code files (8 source, 6 test, 2 fixtures, Package.swift, install script, README, devlogs, AGENTS.md, git history)
> Research artifacts: /tmp/opencode/deepresearch/superwhisper_echo-V452/{breadth-structure,breadth-dataflow,breadth-integrations,breadth-tests-state}.md

## TL;DR

- **What it is**: A macOS 13+ Swift app (SPM package `Echo`, dir `superwhisper`) that does hold-right-option → record mic → OpenAI Whisper transcription → auto-insert text at the cursor. ~2,180 lines total, built in 2 days (11 commits, 2026-02-21→22), dormant since.
- **Architecture**: hand-rolled mini-TCA — pure `AppReducer` (event → effects) + `EchoAppDelegate.apply(effects:)` as the single effect runner; `DictationController` is an **actor** with closure-injected dependency seams; zero external SPM deps.
- **Hotkey**: 3 redundant backends (CGEventTap + NSEvent global monitor + 35ms key-state poll) feeding one debounced state machine; release is poll-confirmed (~140–840ms latency).
- **Output**: 3-tier insertion — chunked synthetic Unicode CGEvent keystrokes → Cmd+V → clipboard-only. Clipboard written first, always.
- **Quality**: 31 tests cover pure logic well; but the most intricate untested code (HotkeyMonitor) and 3 confirmed defects (config clobber, dead `listenEventAccess`, stale AGENTS.md) are the main gaps. No CI, no linter, no code signing beyond ad-hoc.

## Overview

Echo (repo dir `superwhisper`, remote `superwhisper-clone`) is a personal macOS dictation utility: hold the right Option key, speak, release, and the transcribed text lands in the frontmost app. The repo began as a clone-style recreation of the commercial SuperWhisper app and was renamed to Echo mid-build (devlogs.md:22-26), leaving the directory and remote with the old name.

It is unusually disciplined for a 2-day MVP: an Elm/TCA-style unidirectional store, an actor-isolated dictation state machine, pure decision functions with exhaustive enums, injected closure seams for testability, and 31 Given-When-Then tests. It ships zero external dependencies — everything (networking, multipart encoding, hotkey capture, text injection) is hand-rolled on Foundation + Apple frameworks. Deployment is via a hand-written shell installer that assembles the `.app` bundle (heredoc Info.plist + ad-hoc codesign for TCC identity stability) and can pre-seed the API key from env vars.

## Key Findings

### Architecture: mini-TCA, hand-rolled

- `AppState` (AppState.swift:52-66) is a single root struct; **all** mutations flow through pure static `AppReducer.reduce(state:event:)` → `[AppEffect]` (AppStore.swift:43-118). `AppStore` itself is a 13-line `@MainActor` class wrapper (AppStore.swift:149-161).
- `EchoAppDelegate.apply(effects:)` (AppDelegate.swift:246-308) is the single imperative effect runner: start/stop monitoring, permission prompts, diagnostics, output test.
- Derived UI text is computed deterministically: `AppRefreshSnapshot` built inside the reducer (AppStore.swift:131-146) → pure `AppBehavior.permissionText/runtimeText` (AppState.swift:93-134).
- `DictationController` is an **actor** (DictationController.swift:173); its transition decisions are pure functions `DictationBehavior.keyDownDecision/keyUpDecision` (AppState.swift:160-186). Cross-boundary hops use `Task { @MainActor in ... }` (AppDelegate.swift:187-190).
- Runtime carriers are force-marked `@unchecked Sendable` (`AudioRecorder`, `GlobalModifierMonitor`) rather than made actors — accepted risk noted in devlogs.md:114.
- **Caveat**: hotkey events both dispatch store events *and* directly call controller methods (AppDelegate.swift:196-219) — dictation side effects bypass the store; the store only tracks counts/status text.

### Data flow: key press → recording → HTTP → insertion

Verified call chains (from breadth-dataflow.md, cross-checked against source):

1. **Key down**: CGEventTap/globalMonitor/poll → `processPressedState` edge detection (HotkeyMonitor.swift:168-174) → `onKeyDown` → `Task { await controller.handleKeyDown() }` → `DictationBehavior.keyDownDecision` (idle only) → `AVAudioRecorder.record()` → `/tmp/echo-<UUID>.m4a` (AAC, 16kHz mono).
2. **Key up**: release is **poll-confirmed, never event-confirmed** — a flagsChanged release event only sets `sawEventReleaseCandidate`; `onKeyUp` fires after 4 consecutive key-up polls (~140ms), or 24 polls (~840ms) if no release event was seen (HotkeyMonitor.swift:183-205). Left Option (58) counts as "still held" during a right-Option hold (HotkeyMonitor.swift:196-198).
3. **Transcribe**: min hold 0.15s (AppState.swift:161) → `OpenAITranscriber.transcribe(audioURL:)` — `Data(contentsOf:)`, POST to `/v1/audio/transcriptions`, `Bearer` auth, hand-built multipart (`model` + `file`, `audio/m4a`, UUID boundary) (Transcriber.swift:94-163). Response: single-field `{ text: String }` (Transcriber.swift:136-138).
4. **Insert**: clipboard write always first → chunked synthetic Unicode CGEvent keystrokes (≤120 UTF-16 units, 1.5ms sleeps, `.cghidEventTap`) → Cmd+V fallback → clipboard-only (DictationController.swift:52-132). AX APIs are used only for trust checks, never for insertion.
5. **Status → UI**: `onStatus` string → `.runtimeOverrideUpdated` event → reducer → `runtimeLabel.stringValue` (AppDelegate.swift:186-192, AppStore.swift:87-90, EchoWindowController.swift:39-42).

### Integrations & permissions

- **OpenAI only** network integration; defaults `gpt-4o-mini-transcribe` + `https://api.openai.com/v1/audio/transcriptions` (Transcriber.swift:8-9), overridable via config but clobbered on save (see Gotchas).
- **Config**: plaintext JSON at `~/Library/Application Support/Echo/config.json` (`openai_api_key`, `openai_transcription_model`, `openai_transcription_endpoint`). Not Keychain.
- **Permissions**: Microphone (AVCaptureDevice), Accessibility (AXIsProcessTrusted), Input Monitoring (CGRequestListenEventAccess), Post Events (CGRequestPostEventAccess) — all in-app prompted; `NSMicrophoneUsageDescription` is the only UsageDescription in the installer-generated Info.plist.
- **Diagnostics**: real probes (180ms live mic capture, hotkey monitor probe, output test that types a token into the frontmost app) logged to `~/logs/echo_diagnostics.log` (AppDelegate.swift:92-149).

### Test coverage (31 tests / 6 files)

- **Well covered**: reducer/effects (13 tests), dictation decisions (6), controller happy/short-hold/busy paths (3), transcriber 200/401 with fixtures (2), multipart happy path (1).
- **Zero coverage**: `HotkeyMonitor` (the most intricate logic in the codebase), `AppDelegate` effect layer, `EchoWindowController`, `EchoLogger`, `AppConfig.load/save`, `AudioRecorder`, `TextPaster`.
- Seams: `DataLoader` closure (Transcriber.swift:78), `DictationDependencies` closure bag (DictationController.swift:135-171), Bundle fixtures.

## Current vs. Recommended

| Area | Current | Recommended | Evidence | Expected impact |
|---|---|---|---|---|
| Hotkey capture | 3 backends + poll debounce, `@unchecked Sendable` mutable state, zero tests | Extract the state machine (`processPressedState`) behind an injected `isPressedProvider`/clock seam; unit-test all threshold branches | HotkeyMonitor.swift:168-206; tests-t-state matrix | Highest-risk logic becomes verifiable; no behavior change |
| Config save | `save(apiKey:)` always writes hardcoded default model/endpoint, clobbering installer-set overrides | Persist current in-memory model/endpoint (or read-modify-write); add a regression test | Transcriber.swift:45-49 (verified) | Fixes half-wired config feature |
| API errors | All failures collapse to `nil` → "no transcription returned"; non-2xx body printed to stdout only | Decode OpenAI `{error}` JSON; log status + body to `EchoLogger`; surface distinct message per failure class | Transcriber.swift:114-133 | Actionable errors in diagnostics log |
| Logging | `EchoLogger` file append, but DictationController uses bare `print` for the same events | Route dictation status through `EchoLogger`; single formatter/handle strategy | DictationController.swift:195-264 vs AGENTS.md guidance | Post-mortem debugging works |
| Dead state | `listenEventAccess` stored + snapshotted, never rendered | Render it in permission text or remove | AppState.swift:57, AppStore.swift:137, AppState.swift:93-134 | Removes silent dead data |
| Docs | AGENTS.md says "no Tests/ directory" — false since 2026-02-22; devlogs 6 months stale | Update AGENTS.md test section; add devlog entry for this research + defects | AGENTS.md:12; breadth-structure.md | Docs match reality |
| API key storage | Plaintext JSON | Keychain (Security framework) — flagged as optional hardening | Transcriber.swift:11-12 | Security improvement |
| Release latency | Up to ~840ms when no release event observed | Fine as-is; optionally lower ×6 multiplier with event-tap health tracking | HotkeyMonitor.swift:191 | UX responsiveness |
| CI | None | GitHub Actions `swift build && swift test` on push | Repo has zero `.github/` | Regression safety net |

## Gotchas & Pitfalls

1. **Config clobber (confirmed defect)**: entering a new API key in the UI rewrites model/endpoint to defaults, silently discarding any `OPENAI_TRANSCRIPTION_MODEL`/`OPENAI_TRANSCRIPTION_ENDPOINT` set at install (Transcriber.swift:45-49).
2. **App dies with the window**: `applicationShouldTerminateAfterLastWindowClosed = true` (AppDelegate.swift:49-51) — closing the window stops dictation; no menu-bar mode.
3. **Release latency worst case ~840ms**: if the event tap never delivers a release event, 24 consecutive polls are needed (HotkeyMonitor.swift:191).
4. **Main-thread `usleep`**: diagnostics audio probe (180ms) and output-test scheduling run on the main thread (AppDelegate.swift:133) — brief UI stalls.
5. **Temp files leak** if the process dies mid-transcription (`/tmp/echo-*.m4a`); cleanup only on happy/short-hold paths.
6. **TCC identity depends on the installer**: fixed bundle ID `com.echo.app` + ad-hoc codesign; rebuilding via a different path breaks granted permissions.
7. **No request timeout/retry** beyond URLSession's default 60s; a hung connection blocks the transcribing phase.
8. **`try?` swallows stage info** at file read / network / decode — impossible to tell which stage failed from logs.
9. **Non-2xx API bodies go to stdout only**, never to the diagnostics log.
10. **EchoLogger is unsynchronized** (new FileHandle per line, no lock) across main thread + actor + event-tap writers — theoretical interleaving risk (Logging.swift:23-30).

## Design Decisions (as-built rationale)

| Decision | Choice | Why (evidence) |
|---|---|---|
| Hotkey backend | CGEventTap + NSEvent + 35ms poll fusion | Evolved from Input Monitoring failures; UI copy explicitly tells users to enable Input Monitoring (AppState.swift:129-133) |
| Release detection | Poll-confirmed with event-sourced threshold reduction | Event taps can drop release events; polling is the reliable ground truth (devlogs.md:58-68) |
| Insertion | Unicode keystrokes first, Cmd+V second, clipboard last | Works in terminals where paste fails; clipboard written first as safety net |
| App identity | Windowed regular-policy app, not menu-bar | Chosen deliberately after menu-bar-first phase was reworked (devlogs.md:34-41) |
| State pattern | Hand-rolled mini-TCA, zero deps | Functional architecture without framework sprawl |
| Testing | Closure seams, not protocol mocks | Minimal DI surface, matches functional-ish style |

## Next Steps: Implementation

Recommended priority order (each is a small, surgical patch):

1. **Fix config clobber** (Transcriber.swift `save`) + add `AppConfigTests` — smallest, clear-cut defect.
2. **HotkeyMonitor seam + tests**: extract `processPressedState` into a testable pure core (inject `(Bool, source)` pairs + clock), port the 5 state branches as unit tests.
3. **Route dictation `print` calls through `EchoLogger`**; log API error body + status to the diagnostics file.
4. **Docs sync**: fix stale AGENTS.md test-status claim; add devlogs.md entry.
5. Optional: GitHub Actions CI (`swift build && swift test`), `listenEventAccess` rendering/removal, Keychain for API key.

## Sources

Code (all line numbers verified against working tree at commit `4635e0f`):
1. Package.swift:1-28 — package/targets/deps
2. Sources/superwhisper/AppDelegate.swift:13-330 — lifecycle, effects, diagnostics, @main
3. Sources/superwhisper/AppState.swift:52-186 — state, snapshot, behaviors
4. Sources/superwhisper/AppStore.swift:43-161 — reducer, store, effects
5. Sources/superwhisper/DictationController.swift:7-270 — recorder, paster, actor controller
6. Sources/superwhisper/HotkeyMonitor.swift:5-219 — triple-backend monitor
7. Sources/superwhisper/Transcriber.swift:3-163 — config, transcriber, multipart
8. Sources/superwhisper/Logging.swift:4-31
9. Sources/superwhisper/UI/EchoWindowController.swift:3-138
10. Tests/EchoTests/{AppBehaviorTests,AppStoreFlowTests,DictationBehaviorTests,DictationControllerBehaviorTests,MultipartBodyTests,OpenAITranscriberTests}.swift
11. Tests/EchoTests/Fixtures/{transcription_success,transcription_error}.json
12. scripts/install_app.sh:4-105
13. README.md, devlogs.md:1-138, AGENTS.md
14. Git: 11 commits de42c77→4635e0f (2026-02-21→22), remote github.com/RohanAwhad/superwhisper-clone.git

Research agent reports:
- /tmp/opencode/deepresearch/superwhisper_echo-V452/breadth-structure.md
- /tmp/opencode/deepresearch/superwhisper_echo-V452/breadth-dataflow.md
- /tmp/opencode/deepresearch/superwhisper_echo-V452/breadth-integrations.md
- /tmp/opencode/deepresearch/superwhisper_echo-V452/breadth-tests-state.md
