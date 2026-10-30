# INT-009 M1 — builder handoff, independent review pending

**Status: BUILDER_COMPLETE_PENDING_INDEPENDENT_REVIEW. No milestone PASS self-assigned. Source/Tests frozen after final r3.**

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
  branch: hai/INT-009-main-page
  base_commit: 6383933dd67055179ee30df315dbdf65ddbb3b18
session_id: session-1cc5b908-5351-4702-bc4f-c77e9f208886
HEAD: 474f48d22406517124ab82c1fd3f2ce6bab02051
spec_sha256: f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff
state_sha256: bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb
captured_through: 14949c9f-d950-4978-972f-23aab682bf3a
```

- Approved draft2 and complete external SPEC_APPROVED/review PASS read; reviewed draft header preserved. State/spec hashes unchanged. Worktree verification reports `source_changes: []` ([verify-r3](<verify-r3.log#L1-L24>)).
- Scope: M1 §12, T001..005/T007 + relevant retained regressions only. No UI/delegate consumers, authority/IR/devlog/docs/installer/package changes, app run/install/release/version bump, commit/push or source-root writes.
- Complete tracked+untracked 25-code-file SHA manifest, exact command strings, discovered suite counts and run records: [final-audit.json](<final-audit.json#L1-L181>). Protected tracked paths unchanged. The pre-existing untracked lead checkpoint was not edited.

## Implemented I/O and reversible choices

1. **Saved vs draft / receipt identity.** ProviderSetupState owns saved effective AppConfig, editable SetupDraft, opaque UUID request identity plus monotonically changing config/auth revisions, transient ConnectionState and save failure. Editing then reverting does not resurrect an old request. Successful Save resets to untested; siblings/diagnostics/login-only changes do not accidentally bless or invalidate unrelated provider settings. SetupReadiness deduplicates AX/PostEvent as one keyboard-output step, treats monitor start as Checking until settled, and remains separate from config+mic monitoring/poll/clipboard fallback eligibility. Busy-save state exposes deferred controller reconfiguration while preserving the old generation/engine snapshot.
2. **Real non-generating validation.** ProviderConnection builds actual OpenAI metadata GET and Vertex text-only countTokens POST, validates custom URL/base/path/auth inputs, requires exact model id/positive token count, and returns sanitized typed failures. Explicit injected HTTP/token are mandatory at the pure validator boundary; production liveValidator uses actual ephemeral URLSession transport with 15s request/resource limits. No generation/transcription/capture/output is used for Test.
3. **ADC compatibility.** VertexTokenProvider shares real form encoding, token parser/cache and typed-result refresh with its preserved throwing `accessToken` API. Path/existence/content fingerprint is actor-private; only an opaque context UUID leaves it. Changed ADC clears cached token; change during refresh fails rather than blessing a token from the retired context. Existing transcriber/speech auth switches were extended only for new typed cases.
4. **Optional login persistence.** PersistedConfig backward-decodes missing launch_at_login as nil. Typed preference load/save and typed draft Save use injected URLs, atomic writes and read-modify-write; all provider/login siblings survive. Existing malformed/unreadable config fails visibly and is not overwritten. Existing Bool save interfaces remain compatible.
5. **Desired vs observed login.** LoginPolicy is a focused value/effect state machine: nil→ready defaults once, Save completes before register, explicit Off wins, no startup repair loop for stored values, one pending mutation/latest queued request, request/revision guards, read-only status refresh and retained operation failures. Latest persistence failure triggers only a fresh status query, never registration.
6. **Real login adapter.** LoginItemAdapter.live verifies installed Echo bundle metadata/executable/path, then uses SMAppService.mainApp or adopts only exact owned legacy label/open arguments/verified bundle. It never creates a second backend or mutates foreign/conflicting/unverified entries. For legacy, native ServiceManagement eligibility/approval is combined with a read-only injected `launchctl print-disabled gui/<uid>` query and strict pure parser; neither native approval nor plist/override alone is proof of enabled. Explicit legacy load/unload -w uses literal argv, no shell interpolation. Unknown/unparseable status fails closed with visible reason. Native/files/process boundaries are all injected into actual adapter tests.
7. **Structured recording feedback.** DictationController keeps existing transcribe/status interfaces, adds immutable generation/session/sequence/phase/elapsed/level/engine/outcome snapshots, serialized recorder ownership, actual metering enabled, 20Hz monotonic injected ticks, pure normalization/history40, pinned engine/transcriber, duplicate-event guards and idempotent shutdown. Sampler stops before recorder stop/await; retired transcription suppresses output/UI but retains file ownership until result returns, then cleanup occurs once. Projection retains terminal outcomes rather than replacing them with generic Ready.
8. **Narrow offline isolation.** TestPaster dependencies capture clipboard/output/preflight/context rather than touching OS. Logger-emitting suites explicitly install a worktree-local destination through OfflineTestCase; no global production test-mode/fake-success branch exists. Existing actual config/ADC/profile/audio/WAV fixtures now use execution-tree TestPaths; SpeechPipeline gained only a temporaryDirectory seam for its existing WAV fixture. See [safety audit](<safety.md>) and actual fake-output log [lines99–110](<test-fixtures/echo-tests.log#L99-L110>).

## Exact final commands and evidence

All commands below used this exact cwd:

```text
/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
```

Environment: macOS26.7.1, Apple Swift6.2.3 ([OS](<os-version-r3.log#L1-L6>), [Swift](<swift-version-r3.log#L1-L5>)).

| Command | Result / executed count | Raw evidence |
|---|---|---|
| `python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page` | exit0; no source drift | [verify-r3](<verify-r3.log#L1-L24>) |
| `git diff --check` | exit0 | [diff-check-r3](<diff-check-r3.log#L1-L3>) |
| `swift build` | exit0; no source compiler warnings | [build-r3](<build-r3.log#L1-L13>) |
| `swift test --list-tests` | exit0; 197 distinct discovered tests | [prescribed discovery](<test-list-r3.log#L1-L210>) |
| `swift test list` | exit0; same197; no deprecated-option warning | [modern discovery](<modern-test-list-r3.log#L1-L203>) |
| `swift test --filter 'EchoTests.MainPageStateTests'` | exit0; 10/10, 0 failures | [state-r3](<state-r3.log#L29-L39>) |
| `swift test --filter 'EchoTests.ProviderConnectionTests'` | exit0; 12/12, 0 failures | [provider-r3](<provider-r3.log#L33-L43>) |
| `swift test --filter 'EchoTests.DictationFeedbackTests'` | exit0; 8/8, 0 failures | [feedback-r3](<feedback-r3.log#L25-L35>) |
| `swift test --filter 'EchoTests.RecordingMeterTests'` | exit0; 6/6, 0 failures | [meter-r3](<meter-r3.log#L21-L31>) |
| `swift test --filter 'EchoTests.LaunchAtLoginTests'` | exit0; 38/38, 0 failures | [login-r3](<login-r3.log#L85-L95>) |
| `swift test --filter 'EchoTests.AppConfigTests'` | exit0; 12/12, 0 failures | [config-r3](<config-r3.log#L33-L43>) |
| `swift test --filter 'EchoTests.VertexAuthTests'` | exit0; 10/10, 0 failures | [auth-r3](<auth-r3.log#L29-L39>) |
| `swift test --filter 'EchoTests.DictationControllerBehaviorTests'` | exit0; 7/7, 0 failures | [controller-r3](<controller-r3.log#L23-L33>) |
| `swift test` | exit0; **197/197 XCTest tests, zero failures** | [full-r3](<full-r3.log#L461-L474>) |
| `python3 /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/m1-builder/final-audit.py` | exit0; 25 changed code files; 197 unique discovered/executed; protected hashes unchanged | [audit script](<final-audit.py>), [manifest](<final-audit.json>) |

The empty Swift Testing runner tail is separate from XCTest's nonzero197; it is not a zero-discovery substitute. Expected synthetic API-error fixture prints are not live calls or failed assertions.

### T-ID trace / concrete coverage

- **T001:** MainPageStateTests exhaustively checks128 capability/pending combinations, singular/plural/checking/ready guidance, deduplicated keyboard output, fallback separation, normalization/failed Save/typed atomic sibling preservation, backward optional login decode and busy-save deferral. AppConfigTests12 retained.
- **T002:** ProviderConnectionTests covers real metadata builder/parser, custom base/port/model escaping, invalid URL/auth/model, missing/mismatched id, non-HTTP/malformed/HTTP401/403/429/5xx, callback transport/timeout via all-intercepting fake URLProtocol, exact one HTTP request, edit-revert and stale success/failure/request dedup/retry/launch reset.
- **T003:** ProviderConnectionTests covers exact scoped Vertex countTokens/text-only payload, auth/token validation, invalid identifiers, positive integer and API failures. VertexAuthTests10 uses real refresh form/parser/cache with injected HTTP and temporary ADC; covers missing/unreadable/unsupported/refresh/empty/malformed/transport/timeout/non-HTTP, changed context/cache and mid-refresh retirement.
- **T004:** DictationFeedbackTests8 + retained DictationControllerBehaviorTests7 cover ordered immutable feedback, actual-start gating, short/missing/empty/API/output/fallback/clipboard failure, busy/reentry/duplicate up, pinned engine, stop/shutdown retirement and exactly-once cleanup. MainPageStateTests busy-save test proves pending config does not replace active generation before idle.
- **T005:** RecordingMeterTests6 exercises actual normalization/history/elapsed helpers, exactly one sampler, manual clock/tick no sleeps, stop/short/shutdown/retired-generation suppression. MainPageStateTests projection test checks sequence/session/generation/phase guards and history40.
- **T007:** LaunchAtLoginTests38 covers default/persistence failure/explicit Off/latest queued operations/stale refresh/result guards/failure retention, real installed/native/legacy adapter via full fake dependencies, exact owned plist and command builders, native approval vs durable Disabled disagreement, malformed/unavailable read-only queries, conflict/foreign/orphan/unknown/bare path and filesystem/process failures. No real registration/process invocation.
- **Relevant T010 regression:** full197 includes all pre-existing suites. No test deletion, skip or weakened assertion to bypass gates. Clipboard assertions were retained against an explicit fake sink, with additional output-order/failure coverage. No new catch/do-catch or unchecked Sendable annotation was added.

## Changed code files (25)

### Sources
- [AppState.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/AppState.swift>) — root setup/login/projection and deferred-controller facts; phase Sendable.
- [AppStore.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/AppStore.swift>) — pure setup/test receipt/dictation transitions, settled monitor facts.
- [SetupState.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/SetupState.swift>) — focused pure draft/readiness/projection helpers.
- [ProviderConnection.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/ProviderConnection.swift>) — types, real probe builders/parser/transport factory.
- [VertexAuth.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/VertexAuth.swift>) — shared typed auth refresh and opaque context/cache invalidation.
- [Transcriber.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/Transcriber.swift>) — compatible typed persistence / optional login / no-clobber.
- [LaunchAtLogin.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/LaunchAtLogin.swift>) — specific login policy + real injectable installed/legacy adapter.
- [DictationController.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/DictationController.swift>) — actual meter/feedback/retirement/clipboard seam.
- [Logging.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/Logging.swift>) — explicit locked destination injection.
- [GeminiTranscriber.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/GeminiTranscriber.swift>) — new auth-case compatibility only.
- [SpeechService.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/SpeechService.swift>) — auth-case compatibility + existing fixture's temp destination only.

### Tests
- [MainPageStateTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/MainPageStateTests.swift>) (new10)
- [ProviderConnectionTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/ProviderConnectionTests.swift>) (new12)
- [DictationFeedbackTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/DictationFeedbackTests.swift>) (new8)
- [RecordingMeterTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/RecordingMeterTests.swift>) (new6)
- [LaunchAtLoginTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/LaunchAtLoginTests.swift>) (new38)
- [VertexAuthTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/VertexAuthTests.swift>) (10 total; isolated ADC/expanded shared auth coverage)
- [TextPasterTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/TextPasterTests.swift>) (5 total; full explicit fake output boundaries)
- [TestPaths.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/TestPaths.swift>) (new fixture/log destination helper)
- [AppConfigTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/AppConfigTests.swift>), [DictationControllerBehaviorTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/DictationControllerBehaviorTests.swift>), [GeminiTranscriberTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/GeminiTranscriberTests.swift>), [OpenAITranscriberTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/OpenAITranscriberTests.swift>), [ShellEnvSeedTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/ShellEnvSeedTests.swift>), [SpeechServiceTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/SpeechServiceTests.swift>) — explicit worktree fixtures/log sink; existing assertions retained.

## Failures, warnings and orchestration evidence

- r1 production build succeeded, but test-discovery compilation failed on a non-Sendable fixture closure captured by OSAllocatedUnfairLock. Fixed parameter @Sendable, without unchecked annotations. [Raw failure](<test-list-r1.log#L28-L51>), [retry record](<retries.md>). r2 passed all197; final pending-monitor correction was followed by full r3 rerun above. Earlier counts are not substituted for final evidence.
- Accepted-spec `--list-tests` emits a toolchain deprecation warning ([line2](<test-list-r3.log#L2>)); modern `swift test list` was additionally executed successfully with the same197. No source/compiler warning remained in final build/discovery. No formatter was run; manual diff/whitespace review used repo-local style.
- Plain-child steering/task API mismatch caused two login helper write scopes to overlap temporarily. FS stale/read-before-write guards prevented overwriting stale snapshots; both helpers conclusively finished before builder sequential reconciliation or any gate process. All helper/managed job results collected. Full incident and ownership record: [orchestration.md](<orchestration.md>), initial [plan.md](<plan.md>). No hidden failure/retry discarded.
- Current fixture root retains only the explicit [test log](<test-fixtures/echo-tests.log>); real credential/profile/audio/WAV/plist fixture files were cleaned. Worktree/evidence retained for reviewer. No run-owned service to stop.

## Explicit M2/M3 and live residuals — NOT RUN

- M2 UI/delegate lifecycle/HUD/Test/login consumers remain intentionally unmodified. The current reducer Test event establishes testing state only; M2 must use the returned ConnectionRequest boundary to emit/run the real validation effect, not create a duplicate test-only runner. LoginPolicy effects must be consumed by the actual delegate/effect runner. Provider refresh/Test must read saved config and the same auth actor's opaque credential context.
- M2 must preserve observed-order down/up delivery, capture controller generation in callbacks (including legacy onStatus), consume deferred reconfiguration only once idle, and invoke shutdown/retirement before replacement/Quit. These are established backend contracts, not claimed consumer integration.
- T006/T008/T009/T011/T012 and M3 reviewer-owned integration/release-build gate are deferred until assigned. No M2 work started.
- MV001..006 real visual/focus/installed-login/next-login/TCC/live-provider checks: **NOT RUN**, no authorization. Offline fake boundaries do not establish actual provider permissions/billing/audio capability, global focus/paste target, native consent/registration or next-login behavior. No app run, real registration/launchctl/TCC, capture/playback/output/clipboard, external/paid call, installation or release was executed.
- No spec/authority gap or human-authority change identified. Independent reviewer/lead owns milestone verdict, acceptance, publication and any accepted-boundary commit/push. Builder waits for findings or later M2 assignment.
