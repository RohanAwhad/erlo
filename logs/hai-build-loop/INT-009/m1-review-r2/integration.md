PASS

# INT-009 M1 — independent BUILD_REVIEWER round 2

## Environment / reviewed snapshot

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
  branch: hai/INT-009-main-page
  base_commit: 6383933dd67055179ee30df315dbdf65ddbb3b18
session_id: session-1cc5b908-5351-4702-bc4f-c77e9f208886
HEAD: 474f48d22406517124ab82c1fd3f2ce6bab02051
spec_sha256: f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff
spec_mode: "0600"
state_sha256: bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb
state_mode: "0644"
captured_through: 14949c9f-d950-4978-972f-23aab682bf3a
tracked_working_diff_sha256: 5e251ab10295db49bdd9f6f6f602e37d1fa6b99068640f95207da384994d8bdd
base_to_HEAD_diff_sha256: 90ae2526772608a204e44b8045c99217c325da68981d0bcce3dfca0e5b7cb28d
staged_diff: empty
```

- Scope is [§12 M1](<spec.md#L378-L395>): T-001..005/T-007 plus preservation/offline safety. All 16 tracked modified files' complete [working diff](<logs/hai-build-loop/INT-009/m1-review-r2/before-tracked.diff>) and every untracked source/test below were reviewed with surrounding production code. [Base→HEAD diff](<logs/hai-build-loop/INT-009/m1-review-r2/before-base-head.diff>) contains accepted authority/spec/operational history, not new product code. Read actual [authority](<.hai/state.yaml>), full [SPEC_APPROVED](<logs/hai-build-loop/INT-009/spec-approved.json>), [independent spec PASS](<logs/hai-build-loop/INT-009/spec-review-r1.md#L1-L30>), [AGENTS](<AGENTS.md>) and [history](<devlogs.md>); builder summaries/results were not correctness evidence.
- Verified worktree before any review action and in own gate [log:5–27](<logs/hai-build-loop/INT-009/m1-review-r2/worktree-verify.log#L5-L27>). Its source baseline hash is NOT the execution authority hash. Actual state validator independently passed [log:6–11](<logs/hai-build-loop/INT-009/m1-review-r2/state-validation.log#L6-L11>).
- Apple Swift 6.2.3, arm64 macOS 26 target: [versions:5–8](<logs/hai-build-loop/INT-009/m1-review-r2/versions.log#L5-L8>). Explicit execution-root cwd/argv and exact environment **NAMES** are retained in each command log:1–4, including [build:1–4](<logs/hai-build-loop/INT-009/m1-review-r2/build.log#L1-L4>) and [integration:1–3](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L1-L3>); no secret values dumped.
- Offline only. Read [TestPaths](<Tests/EchoTests/TestPaths.swift#L10-L51>) and all test I/O first; [safety audit](<logs/hai-build-loop/INT-009/m1-review-r2/safety-audit.md>) records boundary tracing. `ECHO_TEST_ROOT=<worktree_root>/logs/hai-build-loop/INT-009/m1-review-r2/fixtures`; `SWIFTPM_BUILD_DIR=<worktree_root>/logs/hai-build-loop/INT-009/m1-review-r2/fresh-build`. UUID fixture directories/logs, no shared builder/r1 outputs. No global fake mode. Production defaults still resolve to URLSession/ADC, AudioRecorder/TextPaster and SMAppService/Process; only explicit test transports/files/token/services/clock/ticks/output replace those boundaries.

### Every in-scope untracked source/test (unchanged throughout review)

| File | SHA-256 | Mode |
|---|---|---|
| [LaunchAtLogin.swift](<Sources/superwhisper/LaunchAtLogin.swift>) | `9d4d0360a4e8b1093736b49b7014d97e528c66c8c5e8ef8ed046ad1b0d4251d1` | 0600 |
| [ProviderConnection.swift](<Sources/superwhisper/ProviderConnection.swift>) | `b6ea5d06988c61ab5605d67f374564a7d2c7434a041886f02f3e24a54d405389` | 0600 |
| [SetupState.swift](<Sources/superwhisper/SetupState.swift>) | `76ecc328f0d74128e742fa96088796425556ed7587d1ffb11a73df8a6bd93a33` | 0600 |
| [DictationFeedbackTests.swift](<Tests/EchoTests/DictationFeedbackTests.swift>) | `d7cadf5601899ff4cbb9cca38b57fdd593966400d6150bcd99c7d643280dc8c0` | 0600 |
| [LaunchAtLoginTests.swift](<Tests/EchoTests/LaunchAtLoginTests.swift>) | `65abb730cf0521431061a6ea002306cecc6e83e222439d2747a081b74b7f0769` | 0600 |
| [MainPageStateTests.swift](<Tests/EchoTests/MainPageStateTests.swift>) | `a73d43e13b859af73c81661e0335a686e7fcdc0e1a56971617e3b34eff2a81f2` | 0600 |
| [ProviderConnectionTests.swift](<Tests/EchoTests/ProviderConnectionTests.swift>) | `b4ad9f62d84f4e3c2c5f05aed46a2691af7c9ea09abc9a864cf22af2bc1f19ad` | 0600 |
| [RecordingMeterTests.swift](<Tests/EchoTests/RecordingMeterTests.swift>) | `b50580182b9b5b48deeeb83393d3699c3df762d5cfd26c720256a590d690d831` | 0600 |
| [TestPaths.swift](<Tests/EchoTests/TestPaths.swift>) | `5910010dbf5dfb75cc81cfda8ee751e7036cdc81b54423325ec515882cf29f2b` | 0600 |
| [TestPathsTests.swift](<Tests/EchoTests/TestPathsTests.swift>) | `ab743049b4d45d3083b4644c0eb0267c8e3321bef79b7aafc88dcd28540f834f` | 0600 |

Complete tracked/source/test/authority SHA/modes and prior artifact fingerprints: [before snapshot](<logs/hai-build-loop/INT-009/m1-review-r2/before.json>), [after snapshot](<logs/hai-build-loop/INT-009/m1-review-r2/after.json>). Independent machine [verification](<logs/hai-build-loop/INT-009/m1-review-r2/verified-summary.json#L20-L145>) confirms all 96 source/test/authority/operational files identical in bytes/mode/mtime; all **3,237 preexisting artifact files identical**, including old failed evidence. No source/spec/state/devlog edit, commit/push, server, app run/install/release or live/personal service operation.

## Commands / nonzero counts

All rows exit 0; filters are the exact `swift test --filter 'EchoTests.<suite>'` form prescribed by M1. [Gate runner](<logs/hai-build-loop/INT-009/m1-review-r2/control.py>) retains argv; [gate results](<logs/hai-build-loop/INT-009/m1-review-r2/gate-results.json>) independently checked against raw logs, not trusted as a summary.

| Command/suite | Result | Raw evidence |
|---|---|---|
| `swift build` | fresh production compile/link, no product warnings | [build:5–33](<logs/hai-build-loop/INT-009/m1-review-r2/build.log#L5-L33>) |
| `swift test --list-tests`; `swift test list` | each discovers same 206 unique methods | [prescribed:42–249](<logs/hai-build-loop/INT-009/m1-review-r2/discovery-deprecated.log#L42-L249>), [modern:8–215](<logs/hai-build-loop/INT-009/m1-review-r2/discovery-modern.log#L8-L215>) |
| `MainPageStateTests` | 10/0 failures | [state:11–42](<logs/hai-build-loop/INT-009/m1-review-r2/MainPageStateTests.log#L11-L42>) |
| `ProviderConnectionTests` | 15/0 | [probe:11–52](<logs/hai-build-loop/INT-009/m1-review-r2/ProviderConnectionTests.log#L11-L52>) |
| `DictationFeedbackTests` | 9/0 | [feedback:11–40](<logs/hai-build-loop/INT-009/m1-review-r2/DictationFeedbackTests.log#L11-L40>) |
| `RecordingMeterTests` | 6/0 | [meter:11–34](<logs/hai-build-loop/INT-009/m1-review-r2/RecordingMeterTests.log#L11-L34>) |
| `LaunchAtLoginTests` | 38/0 | [login:11–98](<logs/hai-build-loop/INT-009/m1-review-r2/LaunchAtLoginTests.log#L11-L98>) |
| `AppConfigTests` | 12/0 | [config:36–46](<logs/hai-build-loop/INT-009/m1-review-r2/AppConfigTests.log#L36-L46>) |
| `VertexAuthTests` | 11/0 | [auth:34–44](<logs/hai-build-loop/INT-009/m1-review-r2/VertexAuthTests.log#L34-L44>) |
| `DictationControllerBehaviorTests` | 7/0 | [controller:26–36](<logs/hai-build-loop/INT-009/m1-review-r2/DictationControllerBehaviorTests.log#L26-L36>) |
| `TestPathsTests` | 4/0 | [roots:11–30](<logs/hai-build-loop/INT-009/m1-review-r2/TestPathsTests.log#L11-L30>) |
| `swift test` | 206/0; original 115 methods retained, no skips | [regression:480–498](<logs/hai-build-loop/INT-009/m1-review-r2/regression.log#L480-L498>), [retention:99–113](<logs/hai-build-loop/INT-009/m1-review-r2/verified-summary.json#L99-L113>) |
| Own production composition `swiftc -swift-version 6 -parse-as-library …` then own executable | 41 assertions/0 failures, all 720 actor deliveries; compile clean | [compile argv/result:1–5](<logs/hai-build-loop/INT-009/m1-review-r2/component-compile-attempt3.log#L1-L5>), [execution:4–64](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L4-L64>) |
| `git diff --check`; `git diff --cached --check`; ownership/count/source-scope verification | clean, no new catch blocks; reference/other-intent/packaging/monitor/menu/package bytes preserved | [verification program](<logs/hai-build-loop/INT-009/m1-review-r2/verify-evidence.py>), [verified hashes:114–125](<logs/hai-build-loop/INT-009/m1-review-r2/verified-summary.json#L114-L125>) |

The trailing Swift Testing framework's “0 tests” is not the XCTest count; discovery and XCTest totals above are separately verified. Prescribed deprecated flag emits one tool warning [discovery:5](<logs/hai-build-loop/INT-009/m1-review-r2/discovery-deprecated.log#L5>); modern discovery is clean. This is disclosed tooling noise, not a product defect or weakened acceptance.

## Findings / independent resolution proof

**Open CODE_BLOCKER: none. SPEC_CHANGE_REQUESTED: none. HAI_CHANGE_REQUESTED: none. Open product WARN/NIT: none.** No correction requested in this snapshot. Stable r1 IDs below are resolved by current code plus **own executions**, not by the previous packet or builder reports.

- **C001 resolved.** [Projection:173–190](<Sources/superwhisper/SetupState.swift#L173-L190>) accepts increasing controller-global sequence across sessions while retaining same-session phase/generation guards. Actual [actor:359–457](<Sources/superwhisper/DictationController.swift#L359-L457>) produced A1record/A2transcribe/A3idle/B4record/B5transcribe/B6idle; own delivery `1,2,4,5,6,3` remains at B6; **all 720** permutations of these real emitted values converge. Own [raw:24–34](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L24-L34>); independently executed [regression:11–12](<logs/hai-build-loop/INT-009/m1-review-r2/DictationFeedbackTests.log#L11-L12>) additionally asserts distinct A/B outcomes and each delivery prefix. No invented invalid actor timeline.
- **C002 resolved.** Actual JSON loader [config:68–79](<Sources/superwhisper/Transcriber.swift#L68-L79>) retains malformed override separately from legacy dictation fallback; [probe:96–112](<Sources/superwhisper/ProviderConnection.swift#L96-L112>) rejects it; [connection equality:221–227](<Sources/superwhisper/ProviderConnection.swift#L221-L227>) includes it. Own persisted `https://[` fails unsupported with **zero HTTP**, cannot Test/connect after late old receipt; unrelated save retains marker. Truly absent endpoint alone permits canonical fixture probe; default→custom retires its receipt. Own [raw:8–15](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L8-L15>); [filter:15–26](<logs/hai-build-loop/INT-009/m1-review-r2/ProviderConnectionTests.log#L15-L26>) covers broader invalid/custom/model-escaping variants.
- **C003 resolved.** [ADC loader:124–134](<Sources/superwhisper/VertexAuth.swift#L124-L134>) decodes type before authorized-user-only fields. Own realistic service_account (no client_secret/refresh_token), external_account and impersonated documents each produce `adcUnsupported`, no token/provider HTTP and no external credential-source access: [raw:20–22](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L20-L22>), [fixture sources:186–191](<logs/hai-build-loop/INT-009/m1-review-r2/component-probes.swift#L186-L191>). Fresh real ADC refresh/context invalidation and both actual provider transcription implementations also execute offline [raw:16–23,50–60](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L16-L60>).
- **W001 resolved.** [TestPaths:10–51](<Tests/EchoTests/TestPaths.swift#L10-L51>) validates explicit strict worktree/logs descendants (including symlink prefixes), generates unique default roots/log names, and only injects paths/log sinks. Own [4 root tests:11–24](<logs/hai-build-loop/INT-009/m1-review-r2/TestPathsTests.log#L11-L24>) plus all prior-artifact fingerprints establish r2 ownership without mutating r1/builder evidence.

## Relevant UC / trace map (M1 backend portions only)

Own [driver](<logs/hai-build-loop/INT-009/m1-review-r2/component-probes.swift>) compiles actual config/store/readiness/probe/auth/login/actor/projection/TextPaster implementations, not duplicate behavior. HTTP uses URLProtocol intercept-all (unknown routes fail, never forward); real login adapter uses injected filesystem/native/process closures; recorder/clock/ticks/output are explicit fakes. No UI/delegate run or physical validation is inferred.

| UC / T / requirements | Verified outcome | Own raw evidence |
|---|---|---|
| UC-001/009; T-001; R-001/002/010..012 backend | exhaustive 128 capability combinations, AX/Post dedup, pending-monitor/fallback and no-clobber/save failures; actual store receipt+capability readiness feeds default login only after settled | [state:11–30](<logs/hai-build-loop/INT-009/m1-review-r2/MainPageStateTests.log#L11-L30>), [composition:40–44](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L40-L44>) |
| UC-002/003; T-002/003; R-004/009 | custom OpenAI metadata + OAuth→Vertex text-only countTokens, request/auth/model/status/parser matrix; edits/reverts/config/ADC changes retire receipts; unsupported ADC never HTTP | [composition:5–23](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L5-L23>), [probe matrix:11–40](<logs/hai-build-loop/INT-009/m1-review-r2/ProviderConnectionTests.log#L11-L40>) |
| UC-004/008; T-004/005; R-002/003/005/009 backend | real actor/transcriber→trimmed fake-output once; 20Hz contract/40-sample bound, finite normalization/time; one sampler; busy save pins engine; recording/transcribing shutdown cleanup, no late output/read/restart | [composition:24–39](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L24-L39>), [meter:11–22](<logs/hai-build-loop/INT-009/m1-review-r2/RecordingMeterTests.log#L11-L22>), [feedback:13–28](<logs/hai-build-loop/INT-009/m1-review-r2/DictationFeedbackTests.log#L13-L28>) |
| UC-006/007; T-007; R-007/008/011 backend | persistence before one register; no incomplete-setup default; rapid Off/On/Off latest-wins, retired On ignored, stored Off survives new policy; real native/legacy adapter, no duplicate/foreign mutation, truthful errors/approval/OS-disable | [composition:40–49](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L40-L49>), [login:11–86](<logs/hai-build-loop/INT-009/m1-review-r2/LaunchAtLoginTests.log#L11-L86>) |
| T-010 preservation | provider/config/seeding, Edit menu, permission guidance, dictation/output and speech regression retained; physical effects isolated before suite run | [regression:486–498](<logs/hai-build-loop/INT-009/m1-review-r2/regression.log#L486-L498>), [safety audit](<logs/hai-build-loop/INT-009/m1-review-r2/safety-audit.md>) |

UC-005 close/Dock lifecycle, UC-010 ready-hint actual control interaction, UC-011 redesigned surfaces, and UI/HUD/launch-window portions of UC-001/004/006/009 are **M2/M3 deferred**, not proved here and not M1 blockers. T-006/008/009/011/012 final-consumer/release-build gates are not relabeled as complete.

## Raw log review / failed attempts / cleanup

- Read own application diagnostics, not just XCTest stdout: [component diagnostics:1–9](<logs/hai-build-loop/INT-009/m1-review-r2/component-diagnostics-attempt3.log#L1-L9>) confirms fake clipboard-only branch after recording, then suspended shutdown with no later output. [Full-suite diagnostics:16–31](<logs/hai-build-loop/INT-009/m1-review-r2/fixtures/echo-tests-69838FD7-EDA8-4893-990C-F1129CD8613C.log#L16-L31>) contains expected injected 401/403/429, missing-file/ADC, transport/decode failures and synthetic speech write; [33–44](<logs/hai-build-loop/INT-009/m1-review-r2/fixtures/echo-tests-69838FD7-EDA8-4893-990C-F1129CD8613C.log#L33-L44>) exercises fake output branches. These are intentional negative fixtures, not escaped calls or unexplained retries. All five unique test log files were read; fixture-root probe appears [root log:1](<logs/hai-build-loop/INT-009/m1-review-r2/fixtures/echo-tests-0E80007F-8746-44DC-A146-CDB57D5CD6B0.log#L1>).
- Reviewer driver attempt1 **did not execute**: Swift6 rejected review-helper's non-Sendable predicate, plus unused-return warning [failed compile:4–23](<logs/hai-build-loop/INT-009/m1-review-r2/component-compile-attempt1.log#L4-L23>). Preserved [source attempt1](<logs/hai-build-loop/INT-009/m1-review-r2/component-probes.swift.attempt1>); corrected only reviewer evidence with `@Sendable` and explicit discarded result. Attempt2 clean compile/execution, 38/0 [raw:57–60](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt2.log#L57-L60>); preserved [source attempt2](<logs/hai-build-loop/INT-009/m1-review-r2/component-probes.swift.attempt2>). Attempt3 adds actual readiness→login bridge, clean compile and **41/0** [raw:40–64](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L40-L64>). No product self-fix or builder retry occurred. Initial r2 directory discovery reported expected nonexistent directory before creation; no gate failed.
- Live provider calls/timing: **NOT RUN, no authorization**. All 11 final runner HTTP entries are intercepted fixture traffic [raw:50–60](<logs/hai-build-loop/INT-009/m1-review-r2/component-execution-attempt3.log#L50-L60>); nothing proves real endpoint permissions, ADC credentials, mic, focus, paste, login or OS behavior.
- **MV-001 NOT RUN:** actual setup visual/fixed-width/responder-chain and non-actionable hint UX. **MV-002 NOT RUN:** real HUD/focus/physical meter/target output. **MV-003 NOT RUN:** installed close/Dock/Quit. **MV-004 NOT RUN:** physical TCC/settings/relaunch. **MV-005 NOT RUN:** installed main/legacy login registration, consent, restart/next-login. **MV-006 NOT RUN:** real provider checks and failure recovery. These are expressly permitted offline residuals, owner human/orchestrator after separate authorization; fixture success is not live/physical acceptance.
- All managed jobs collected: `bash-9fa54758f5f44040`, `bash-48e2c9fe0459487f`, `bash-3e95bb51b9d2431a` (review-helper compile failure), `bash-b06daf0d7e7d48ef`, `bash-12930618486443ae`, `bash-b1b611c30ac74d14`, `bash-1cfe014e294b4385`. No servers/services started; no process kill needed. Component fixture directories removed after explicit ownership precondition; URLSession invalidated, fake meter streams terminated; only five unique diagnostics logs remain in chosen fixture root [manifest:126–132](<logs/hai-build-loop/INT-009/m1-review-r2/verified-summary.json#L126-L132>). Compiler/raw artifacts retained intentionally.
- Reviewer verified this report against raw logs and complete before/after fingerprints; final evidence is checksum-frozen by [freeze manifest](<logs/hai-build-loop/INT-009/m1-review-r2/frozen-sha256.json>). Verdict is **M1 offline PASS**, not final product/UI/live acceptance.
