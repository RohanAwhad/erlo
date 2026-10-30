# INT-009 M3 independent review plan

## Identity and authority

- source_root: `/Users/rawhad/1_Projects/personal_projects/superwhisper`
- worktree_root / every project cwd: `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page`
- branch: `hai/INT-009-main-page`; immutable base: `6383933dd67055179ee30df315dbdf65ddbb3b18`.
- human session: `session-1cc5b908-5351-4702-bc4f-c77e9f208886`.
- frozen M2 HEAD: `1091201687e6bc3717a3ccad4c034791287c741d`; M1: `69638897ef2604be2dc149260a78ada82550b7ec`.
- Execution authority: [state](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/.hai/state.yaml>) SHA-256 `bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb`, captured through `14949c9f-d950-4978-972f-23aab682bf3a`.
- Reviewed draft 2 [spec](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/spec.md>) SHA-256 `f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff`; independent [spec review](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/spec-review-r1.md>) and [handoff](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/spec-approved.json>) establish approval, not the historical draft header or source-baseline fingerprints.
- Initial frozen differences: [setup guide](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/docs/SETUP.md>) diagnostic literal `granted`; factual appended [devlog](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/devlogs.md>); untracked lead checkpoints 0020/0021. Source/old tests remain M2. No concurrent writer/gate, per lead handoff.

## Ownership and sequencing

Only the new [MainPageIntegrationTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/MainPageIntegrationTests.swift>) and this review subtree may be written. No product/old tests/docs/spec/state/foreign evidence/checkpoint edits, no board changes, delegation, commits or push. A product defect receives FAIL/CODE_BLOCKER and frozen handoff, not a reviewer patch.

1. Read whole authority/spec and actual production/test paths; inspect base diff and safety seams. Verify exact worktree and state.
2. Run fresh isolated baseline component/static/debug/full gates before authoring or executing T-009.
3. Author a focused MainActor XCTest/OfflineTestCase suite. Reuse audited fixture primitives only at I/O boundaries; no duplicate reducer/coordinator and no mocked Connected boolean. Preserve any failed own-harness attempts.
4. Freeze suite, record full tracked diff plus exact in-scope untracked bytes/hashes/modes and HEAD before final gates. No suite edits while any gate runs.
5. Execute final named suite/debug/full/release/discovery/component/state/HAI/static gates; confirm tested snapshot unchanged afterward.
6. Audit T-001..012 and UC-001..011 with exact discovered/executed methods/counts/log lines; independently derive baseline retention; inspect logs, record MV limits, clean only owned fixture data after consumers drain, verify report, freeze all writes and hand off.

## Typed I/O and real path for the reviewer-owned runner

Input: native `NSButton.performClick`, `NSSegmentedControl.sendAction`, `NSTextFieldDelegate.controlTextDidChange`, actual `NSApplicationDelegate` launch/close/reopen/Quit callbacks, and captured `ModifierMonitoring` down/up closures. Config values are `PersistedConfig`/`SetupDraft` at unique injected URLs; HTTP receives `URLRequest` and returns `Result<ProbeHTTPReply, ConnectionFailure>` or `(Data, URLResponse)` for the existing transcription loaders. Clock/meter inputs are deterministic scalar samples.

Production path: actual `EchoAppDelegate` callbacks -> `MainPageRuntime` -> `AppStore` / `AppReducer` / `ProviderSetupState` / `LoginPolicy` -> real `AppConfig` persistence, `ProviderConnection` builder/parser, `VertexTokenProvider` ADC refresh/cache/context, `LoginItemAdapter`, `DictationController`, `OpenAITranscriber` / `VertexGeminiTranscriber` -> actual `EchoWindowController` and `RecordingHudController`. Output: native labels/field visibility/frames/panel flags, revision-bound receipt/model/time, actual requested/observed login state, ordered generation/session feedback, trimmed text in an output spy, owned audio removal and exactly one termination reply after consumers finish.

Reuse candidates after direct audit: `TestPaths`/`OfflineTestCase`, `FeedbackRuntime` locked clock/meter/output primitives, `MainPageMonitorFixture`, production-runtime observation continuations and existing login-system fixtures. `MainPageFixture` may provision unique config/ADC or compose targeted native regression checks. Where its transcribe closure is a final-result fake, add a small I/O composition in the new suite for actual OpenAI/Vertex transcribers and request/parse assertions. The new fixture must not implement state transitions, connection acceptance, login policy, actor lifecycle or rendering.

### True fake boundaries / safety ledger

- Config/ADC/profile/audio/plist: unique directories below the owned `fixtures` root, explicit injection; real config/auth/parse logic retained. Synthetic content is clearly fake. No personal config, ADC, profiles or secrets.
- HTTP/OAuth: in-memory request capture/controlled replies/held continuations only. No live URLSession fallback; errors/timeouts supplied at transport boundaries, then decoded by production code. Existing URLProtocol component test intercepts every request before network.
- Microphone/monitor/TCC: injected recorder start/stop/meter, captured monitor callbacks, permission snapshots/request spies. No live recorder, global hook, prompt, settings launch or installation.
- Output: only captured text and deliberate output-test spies; no pasteboard, keystroke or target-app interaction.
- Login: actual adapter with injected bundle-info/plist/status/register/unregister/process boundaries; no SMAppService or launchctl operation. Preference writes remain real only at injected config URL.
- Presentation/Services/termination: offscreen native construction allowed; `EchoApplicationIO` and HUD show/hide are spies. Never app.run, activate, real window show, Service registration or real terminate reply.
- Clock: existing deterministic fixture/tick streams and event-driven continuations; no sleeps/polling for tests or jobs. Background jobs collected only after completion notifications. No child agents.
- Shared logging: `OfflineTestCase` configures `EchoLogger` via `TestPaths`; `ECHO_TEST_ROOT` explicitly targets this subtree. Log only environment variable NAMES, never values.

## Planned UC coverage (IDs retained)

| UC | Native integration assertions, complemented by freshly executed component matrices |
|---|---|
| UC-001 | Missing config/permissions; select provider, edit long key/Vertex fields, explicit save, fixed width; no automatic probe/default login/green; same setup content. |
| UC-002 | Both Test paths through real metadata or ADC + text-only countTokens; exact requests/auth/model/time/proof limits and visible Connected; then actual transcriber request/parse path with fake transport and output. |
| UC-003 | Repeat Test deduplication; typed failure/timeout/Retry; edit/save/provider/external config/ADC invalidation and supersession; idle actor replaced before held probe returns; invalid/missing observed config blocks old actor. |
| UC-004 | Monitor callbacks -> actual actor/session/meter -> HUD only recording; elapsed/pinned engine/native values; release hides before held transcription; one trimmed output; no setup activation/content swap. Physical external focus remains NOT RUN. |
| UC-005 | Native close retains owner/monitor; Dock reuses setup with HUD visible; queued native Test/login/Grant/output and down/up then Quit before yielding are rejected; exactly one reply after all owned consumers drain; late provider cannot reconnect. |
| UC-006 | Absent preference only defaults on after current checklist completes, once; actual adapter observed result; refresh never re-registers; manual/login launch callback uses same setup path. |
| UC-007 | Off before completion wins; native desired versus actual status; approval/unavailable/errors/Retry/legacy ownership; refresh never counteracts external disable. |
| UC-008 | Actual recorder failures, short/missing audio, empty/failed transcription and fallback; busy save pins old config, rejected down not replayed; permission-loss/Quit cancel held consumer released from synchronous retirement render before actor.shutdown; multiple retired consumers drain; cancellation cannot suppress shutdown cleanup. |
| UC-009 | AX/PostEvent and ListenEvent distinct; full checklist stricter than poll/clipboard runtime; native Grant/Refresh effects and visible relaunch guidance. |
| UC-010 | Blocked -> ready -> blocked, retained setup, native non-actionable hint with no target/action/gesture, no Start button; hint interaction causes no capture/close/output. |
| UC-011 | Actual setup/HUD contain no Speak/Services affordance; disclosure alone no I/O; explicit diagnostics/output/privacy buttons reach only injected boundaries, no third page. |

## Commands and isolation

Own evidence base: `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/m3-review-r1`.
Own `ECHO_TEST_ROOT`: same base plus `/fixtures`. Separate fresh baseline and final scratch/build/module-cache/home/cache/config/security directories. Every argv/cwd/env-NAMES/exit/count is recorded in raw logs. Swift commands append explicit `--scratch-path`, `--cache-path`, `--config-path`, `--security-path`, `--disable-keychain`, `--disable-netrc` isolation arguments without changing the requested gate. State validator uses the audited relative spelling of its own absolute TMPDIR within `.hai` to avoid macOS Unix socket path length; no global/personal temp use.

- `python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page`
- `npm --prefix /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/.hai run validate-state -- /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/.hai/state.yaml`
- `hai validate` (read-only; executable/argv recorded).
- `swift build`; `swift test --list-tests`; `swift test list`; `swift test`.
- `swift test --filter` each exact suite: `EchoTests.MainPageStateTests`, `EchoTests.ProviderConnectionTests`, `EchoTests.DictationFeedbackTests`, `EchoTests.RecordingMeterTests`, `EchoTests.MainPageViewTests`, `EchoTests.MainPageViewTests/testReadyHintIsNonActionable`, `EchoTests.LaunchAtLoginTests`, `EchoTests.WindowLifecycleTests`, `EchoTests.MainPageRuntimeTests`, `EchoTests.AppConfigTests`, `EchoTests.VertexAuthTests`, `EchoTests.DictationControllerBehaviorTests`.
- Final required order: `swift test --filter 'EchoTests.MainPageIntegrationTests'`; `swift build`; `swift test`; `swift build -c release`, followed by both discovery forms and all named filters/read-only validators/static checks for that frozen snapshot.
- Scoped `git diff --check` against immutable base and HEAD for product/docs/tests/package; staged check; explicit untracked new suite whitespace/forbidden test-control checks. Historical raw logs/diffs are immutable, not reformatted to satisfy whitespace checks.
- Retention from base/M1/M2 Git object test method sets and prior-M2 raw discovery; old current-M2 test/fixture bytes identical; original assertion changes audited as safety isolation rather than weakened coverage. Packaging/selected reference/other-intent spec hashes unchanged.

## Acceptance limit

Only exact PASS satisfies final offline implementation acceptance. MV-001..006 physical/native UX, focus/Spaces, TCC, real login and live-provider checks remain NOT RUN without separate authorization. Offscreen labels/frames are structural/layout evidence, never physical-focus or rendered-glyph proof; no new cached-glyph screenshot claim. Lead alone performs subsequent final acceptance, devlog/observed-IR/checkpoints/commit/push.
