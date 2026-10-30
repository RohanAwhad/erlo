# Integration evidence: INT-009 M1 / independent review r1

**Verdict: FAIL.** Three code-only blockers below. No SPEC_CHANGE_REQUESTED or HAI_CHANGE_REQUESTED. This is M1 backend/component review, not unfinished M2/T-009 UI acceptance or global OS acceptance. No product/spec/state edits, commits or pushes.

## Environment and complete tested snapshot

- Workspace: source_root `/Users/rawhad/1_Projects/personal_projects/superwhisper`; worktree_root `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page`; branch `hai/INT-009-main-page`; base `6383933dd67055179ee30df315dbdf65ddbb3b18`. Session `session-1cc5b908-5351-4702-bc4f-c77e9f208886`.
- Verified identity before review and at completion: [initial verification](<logs/hai-build-loop/INT-009/m1-review-r1/worktree-verify-initial.json>), [final verification](<logs/hai-build-loop/INT-009/m1-review-r1/worktree-verify-final.json>); both source_changes empty. Source-baseline fingerprint is not the execution-tree authority hash.
- Tested HEAD `474f48d22406517124ab82c1fd3f2ce6bab02051`. [Unstaged binary diff](<logs/hai-build-loop/INT-009/m1-review-r1/tracked.diff>) SHA-256 `9186d0e482996c7ccc93987c42f6187284d337a1e0f365e3726d31e21af9b7cb`; [staged binary diff](<logs/hai-build-loop/INT-009/m1-review-r1/staged.diff>) empty SHA-256 `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`. Complete initial/final tracked-diff and untracked hashes/modes compare equal: [before](<logs/hai-build-loop/INT-009/m1-review-r1/snapshot-before.json>), [after](<logs/hai-build-loop/INT-009/m1-review-r1/snapshot-after.json>). Read complete tracked working diff and all listed untracked implementation/tests, plus surrounding implementation and applicable repository history/rules. Prior builder reports/logs are not acceptance evidence.
- Authority: actual [spec draft 2](<spec.md>) SHA-256 `f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff` mode `0600`; actual [state](<.hai/state.yaml>) SHA-256 `bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb` mode `0644`, captured_through `14949c9f-d950-4978-972f-23aab682bf3a`. Compatible separate [SPEC_APPROVED](<logs/hai-build-loop/INT-009/spec-approved.json#L10-L15>) and independent [spec PASS](<logs/hai-build-loop/INT-009/spec-review-r1.md#L1-L25>) read; draft status is not rewritten by reviewer.
- macOS 26.7.1 / build25G241, arm64; Apple Swift6.2.3 / driver1.127.14.1; Python3.14.4. Full environment-variable **names only** and versions: [environment](<logs/hai-build-loop/INT-009/m1-review-r1/environment.json#L1-L67>). No credential/environment values captured or used for provider configuration.
- Offline only, per review assignment and [spec:32,351–360](<spec.md#L351-L360>); no external-call authorization. No servers/personal services needed. Existing application never launched or installed.

Every initially in-scope untracked file (review evidence/generated artifacts excluded):

| File | Mode | SHA-256 |
|---|---|---|
| [Implementation checkpoint](<.hai/changes/change.main_page/checkpoints/0006-implementation.json>) | 0600 | `d4f04838f866da6c94d4973c8bcc010aa05cdcb8162dd70711e3faa73b1a87d8` |
| [LaunchAtLogin](<Sources/superwhisper/LaunchAtLogin.swift>) | 0600 | `9d4d0360a4e8b1093736b49b7014d97e528c66c8c5e8ef8ed046ad1b0d4251d1` |
| [ProviderConnection](<Sources/superwhisper/ProviderConnection.swift>) | 0600 | `88062f03162b1294c2e5cf787afc912349e7db81513d38445cc533acd2f9be70` |
| [SetupState](<Sources/superwhisper/SetupState.swift>) | 0600 | `271e953b72961a8efc2b9c3dd77fd7508e00b49c85e6ac03907b84ca640f6dc4` |
| [DictationFeedbackTests](<Tests/EchoTests/DictationFeedbackTests.swift>) | 0600 | `1981f4d612a5f1897d2bec281e63432e7236a44c08adbbd4418ca71620655ce4` |
| [LaunchAtLoginTests](<Tests/EchoTests/LaunchAtLoginTests.swift>) | 0600 | `65abb730cf0521431061a6ea002306cecc6e83e222439d2747a081b74b7f0769` |
| [MainPageStateTests](<Tests/EchoTests/MainPageStateTests.swift>) | 0600 | `16ed06d6a26248e199ffc5dcb9cf3e2bb06c76a486c7960d49e8af5cc0d90503` |
| [ProviderConnectionTests](<Tests/EchoTests/ProviderConnectionTests.swift>) | 0600 | `7c081e97f36590882f75eceb10c2137190435e7127f8829dc1646487c84a44f3` |
| [RecordingMeterTests](<Tests/EchoTests/RecordingMeterTests.swift>) | 0600 | `b50580182b9b5b48deeeb83393d3699c3df762d5cfd26c720256a590d690d831` |
| [TestPaths](<Tests/EchoTests/TestPaths.swift>) | 0600 | `fe5be60da8e996c266839f8eb492f746e24653fa4788a9fe98085485dd25e193` |

## Fixture and pre-execution safety

- Read and traced clipboard/log/files/HTTP/ADC/recorder/output/login boundaries before tests: [safety audit](<logs/hai-build-loop/INT-009/m1-review-r1/safety-audit.md>). New component tests inject real boundary closures; existing affected suites no longer touch personal clipboard/logs. Production `.live` factories remain real, not environment-switched test implementations. No unexpected default-live execution found.
- Reviewer runner [component probes](<logs/hai-build-loop/INT-009/m1-review-r1/component-probes.swift>) compiles actual backend source and composes actual reducer, persistence, provider validator, callback transport, in-process auth, login adapter and dictation actor/projection. Ephemeral URLSession has a URLProtocol accepting every request; unexpected fixture URLs fail locally. OAuth/ADC/config/audio are synthetic. Recorder/output/native-login/process operations are closures/ledgers, not real effects. No mic, audio playback, personal clipboard/event output, TCC or login mutation.
- Existing tests create UUID fixtures under their hardcoded worktree-local builder fixture root. Reviewer recorded starting logger byte offset `7848`, captured only own new bytes into [own diagnostics](<logs/hai-build-loop/INT-009/m1-review-r1/own-test-diagnostics.log>), and compared directory names before/after: [fixture ledger](<logs/hai-build-loop/INT-009/m1-review-r1/fixture-ledger.json#L1-L10>). Prior contents were neither inspected nor reused as proof. Ownership warning W001 below.

## Exact commands and results

All commands use the explicit absolute execution-root cwd above; commands and raw exit markers are retained in each log. [Gate invocation script](<logs/hai-build-loop/INT-009/m1-review-r1/run-gates.py>) and [structured results](<logs/hai-build-loop/INT-009/m1-review-r1/gate-results.json>) preserve exact argv.

| Command | Exit / nonzero count | Evidence |
|---|---|---|
| `python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page` | 0, both verifications | [final](<logs/hai-build-loop/INT-009/m1-review-r1/worktree-verify-final.json>) |
| `npm --prefix /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/.hai run validate-state -- /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/.hai/state.yaml` | 0; 10intents/43decisions/6instructions/44evidence | [validation](<logs/hai-build-loop/INT-009/m1-review-r1/state-validation.log#L1-L10>) |
| `swift build` | 0 | [build:4–9](<logs/hai-build-loop/INT-009/m1-review-r1/build.log#L4-L9>) |
| `swift test --list-tests` | 0; 197 discovered | [deprecated discovery:4–207](<logs/hai-build-loop/INT-009/m1-review-r1/discovery-deprecated.log#L4-L207>) |
| `swift test list` | 0; 197 discovered | [modern discovery](<logs/hai-build-loop/INT-009/m1-review-r1/discovery-modern.log>) |
| `swift test --filter 'EchoTests.MainPageStateTests'` | 0; 10/0 failures | [state:31–35](<logs/hai-build-loop/INT-009/m1-review-r1/MainPageStateTests.log#L31-L35>) |
| `swift test --filter 'EchoTests.ProviderConnectionTests'` | 0; 12/0 | [provider:35–39](<logs/hai-build-loop/INT-009/m1-review-r1/ProviderConnectionTests.log#L35-L39>) |
| `swift test --filter 'EchoTests.DictationFeedbackTests'` | 0; 8/0 | [feedback:27–31](<logs/hai-build-loop/INT-009/m1-review-r1/DictationFeedbackTests.log#L27-L31>) |
| `swift test --filter 'EchoTests.RecordingMeterTests'` | 0; 6/0 | [meter:23–27](<logs/hai-build-loop/INT-009/m1-review-r1/RecordingMeterTests.log#L23-L27>) |
| `swift test --filter 'EchoTests.LaunchAtLoginTests'` | 0; 38/0 | [login:87–91](<logs/hai-build-loop/INT-009/m1-review-r1/LaunchAtLoginTests.log#L87-L91>) |
| `swift test --filter 'EchoTests.AppConfigTests'` | 0; 12/0 | [config:35–39](<logs/hai-build-loop/INT-009/m1-review-r1/AppConfigTests.log#L35-L39>) |
| `swift test --filter 'EchoTests.VertexAuthTests'` | 0; 10/0 | [auth:31–35](<logs/hai-build-loop/INT-009/m1-review-r1/VertexAuthTests.log#L31-L35>) |
| `swift test --filter 'EchoTests.DictationControllerBehaviorTests'` | 0; 7/0 | [controller:25–29](<logs/hai-build-loop/INT-009/m1-review-r1/DictationControllerBehaviorTests.log#L25-L29>) |
| `swift test` | 0; 197/0 | [regression:462–472](<logs/hai-build-loop/INT-009/m1-review-r1/regression.log#L462-L472>) |
| `swift build --scratch-path <execution-root>/logs/hai-build-loop/INT-009/m1-review-r1/fresh-build` | 0; fresh compilation, no warnings | [fresh build](<logs/hai-build-loop/INT-009/m1-review-r1/fresh-build.log>) |
| `swift test --scratch-path <same-absolute-path> list` | 0; fresh test compilation; 197 discovered; no warnings | [fresh discovery](<logs/hai-build-loop/INT-009/m1-review-r1/fresh-discovery.log>) |
| `swiftc -swift-version 6 -parse-as-library <actual backend source paths> <reviewer runner> -o <reviewer executable>` then executable | compile0; component execution1 (two reproduced defects); 17 passing assertions, 2 failing | [exact compile argv](<logs/hai-build-loop/INT-009/m1-review-r1/component-compile-attempt2.log#L1-L4>), [execution:3–35](<logs/hai-build-loop/INT-009/m1-review-r1/component-execution.log#L3-L35>) |
| Same actual backend source compilation with focused unsupported-ADC runner then executable | compile0; execution1; typed-failure mismatch, HTTP0 | [exact auth compile argv](<logs/hai-build-loop/INT-009/m1-review-r1/auth-type-compile-attempt2.log>), [execution:3–6](<logs/hai-build-loop/INT-009/m1-review-r1/auth-type-execution.log#L3-L6>) |

Fresh builds remove reliance on builder compilation/cached warning claims. Exact M1 commands still ran independently; scratch commands supplement, not replace them. Test discovery's deprecated-option warning is prescribed by the spec and paired with successful modern discovery; no product/compiler warning found.

## Use cases and trace coverage

| Spec / gate | Backend execution method / expected | Actual / result | Evidence |
|---|---|---|---|
| T-001; UC-001/009; R-001/002/004/008/010..012; SD-001/004/006 | 128 capability combinations, deduplicated output, settled/pending monitoring, saved/draft normalization/no-clobber, fallback eligibility and pure permission mappings | Covered by state10/config12 + full store/permission/seed regressions. No live UI/prompt claim | [state log](<logs/hai-build-loop/INT-009/m1-review-r1/MainPageStateTests.log>), [regression](<logs/hai-build-loop/INT-009/m1-review-r1/regression.log>) |
| T-002/003; UC-002/003; R-004/009; SD-001..003; F-002 | Actual custom OpenAI and OAuth→Vertex countTokens→matching receipt; dirty/revert/context invalidation; typed sanitized errors, timeout, custom paths and fresh ADC | Normal compositions PASS; boundary gaps C002/C003 FAIL | [component:3–13,29–31](<logs/hai-build-loop/INT-009/m1-review-r1/component-execution.log#L3-L31>), [provider12](<logs/hai-build-loop/INT-009/m1-review-r1/ProviderConnectionTests.log>), [auth mismatch](<logs/hai-build-loop/INT-009/m1-review-r1/auth-type-execution.log#L3-L6>) |
| T-004/005; UC-004/008; R-002/003/005/009; SD-005/007/009; F-003/004 | Actual actor snapshots, pinned engine, output trim/clipboard-only, bounded meter, injected clock/ticks, short/fail/missing/empty/shutdown/late result cleanup | feedback8/meter6/controller7 PASS; ordered actual actor composition PASS; reordered session projection C001 FAIL | [component:19–28](<logs/hai-build-loop/INT-009/m1-review-r1/component-execution.log#L19-L28>), [feedback](<logs/hai-build-loop/INT-009/m1-review-r1/DictationFeedbackTests.log>), [meter](<logs/hai-build-loop/INT-009/m1-review-r1/RecordingMeterTests.log>) |
| T-007; UC-006/007; R-007/008/011; SD-006/008; F-006/007 | Actual optional preference persistence + policy + actual adapter through fake native services, read-only queries, one-time On, explicit Off, latest operation and owned legacy logic/failure | 38 tests PASS; own persisted On/register then Off/unregister and no-clobber composition PASS. Actual login-launch window is M2; OS next-login NOT RUN | [component:14–18](<logs/hai-build-loop/INT-009/m1-review-r1/component-execution.log#L14-L18>), [login tests](<logs/hai-build-loop/INT-009/m1-review-r1/LaunchAtLoginTests.log>) |
| Relevant T-010 preservation/offline safety | Retained baseline tests; real transcribe request/parser/auth boundary and Edit menu retained; no skipped/deleted tests/gate weakening/new catch blocks | 197 tests PASS; complete tracked diff manually audited, no new catch blocks/unrelated refactors | [regression:462–472](<logs/hai-build-loop/INT-009/m1-review-r1/regression.log#L462-L472>), [tracked diff](<logs/hai-build-loop/INT-009/m1-review-r1/tracked.diff>) |
| UC-005/010/011; T-006/008/009/011/012 UI portions | Actual setup/HUD/window/controls composition | DEFERRED to M2/M3, not counted as an M1 failure or falsely claimed passed | [spec M2/M3](<spec.md#L397-L420>) |

Consumer-seam inspection: [reducer:73–78](<Sources/superwhisper/AppStore.swift#L73-L78>) discards beginTest's return, but exposes active identity via `setup.connection` and saved config via `setup.saved`. Own runner successfully composes a single ConnectionRequest from those values, invokes actual validator, and returns the result through the reducer. No need to edit private state or repeat beginTest. M2 still must wire real effects/controls; this absence alone is not an M1 blocker.

## Findings and concrete corrections

### M1-R1-C001 — CODE_BLOCKER — New session can disappear behind a delayed prior-session idle

- IDs: R-005/009, F-003/004, UC-004/008, SD-005/007/009, T-004; [ordering contract](<spec.md#L115-L124>).
- Code: [projection:172–184](<Sources/superwhisper/SetupState.swift#L172-L184>) requires previous accepted phase idle before accepting any different session; [actor sequence](<Sources/superwhisper/DictationController.swift#L510-L522>) is controller-global, not per-session.
- Reproduction uses **actual emitted actor updates**, not fabricated invalid phase transitions: ordered A1(recording),A2(transcribing),A3(idle),B4(recording),B5(transcribing),B6(idle). Deliver 1,2,4,5,6,3 as asynchronous MainActor callback work can reorder. Every B update is dropped, then older A3 becomes final; current B outcome/HUD is lost. Ordered baseline passes. [Raw delivery/FAIL:19–28](<logs/hai-build-loop/INT-009/m1-review-r1/component-execution.log#L19-L28>).
- Correction: establish and test an ordering/transition contract at this backend delivery/projection seam that admits a legitimately later session and rejects retired callbacks, or guarantees FIFO delivery before projection. Do not simply permit arbitrary phase regression or replay busy key-down. Add two-session delayed-terminal permutations from actual actor callbacks; assert newest session/output/outcome survives and old generation/session cannot resurrect. No full UI implementation required to prove it.

### M1-R1-C002 — CODE_BLOCKER — Malformed saved custom endpoint silently probes default OpenAI host

- IDs: R-004/009, F-002, UC-002/003, SD-001/002, T-002; explicit [no-default-host contract](<spec.md#L91-L96>).
- Code: [persisted-config init:64–70](<Sources/superwhisper/Transcriber.swift#L64-L70>) converts a present unparseable URL to nil, then [init:57–58](<Sources/superwhisper/Transcriber.swift#L57-L58>) supplies defaultEndpoint. New [probe builder:96–115](<Sources/superwhisper/ProviderConnection.swift#L96-L115>) cannot distinguish missing endpoint from corrupted/custom input.
- Reproduction: synthetic saved `endpoint: "https://["` loads effective `https://api.openai.com/v1/audio/transcriptions`, so probe is built for `https://api.openai.com/v1/models/gpt-4o-mini-transcribe`. **No HTTP request was sent** for this negative probe. [Raw:29–31](<logs/hai-build-loop/INT-009/m1-review-r1/component-execution.log#L29-L31>).
- Correction: retain/validate endpoint provenance for Test; only absent endpoint may use default. Present malformed/underivable custom endpoint must yield local unsupportedEndpoint / “Test unavailable for this endpoint”, without sending the configured credential to another host. Preserve existing dictation compatibility as required. Add persisted-config→load→validator regression, asserting zero HTTP/token calls, alongside valid custom-base coverage.

### M1-R1-C003 — CODE_BLOCKER — Unsupported ADC type is classified as unreadable for its real schema

- IDs: R-004/009, F-002, UC-003, SD-002/003, T-003; typed [ADC failure contract](<spec.md#L88-L95>).
- Code: [loadCredentials:124–130](<Sources/superwhisper/VertexAuth.swift#L124-L130>) decodes all authorized-user fields before checking type. Existing [matrix:167–174](<Tests/EchoTests/VertexAuthTests.swift#L167-L174>) supplies authorized-user fields with only `type` changed, imitating the implementation schema rather than a service-account document.
- Reproduction: well-formed synthetic service_account JSON with project_id/private_key/client_email/client_id, without authorized_user client_secret/refresh_token, yields adcUnreadable instead of adcUnsupported; HTTP calls0. [Raw:3–6](<logs/hai-build-loop/INT-009/m1-review-r1/auth-type-execution.log#L3-L6>), [runner](<logs/hai-build-loop/INT-009/m1-review-r1/auth-type-probe.swift>).
- Correction: decode/check the type discriminator before authorized-user-specific required fields. Unsupported types return adcUnsupported; malformed/incomplete authorized_user still returns adcUnreadable. Add real-shaped unsupported-type fixture(s), assert no refresh/network, retain current auth cache/race tests. No support for new credential types is requested.

### M1-R1-W001 — WARN — Test sink ownership is hardcoded to builder root

- IDs: SD-010, M1 offline safety/evidence ownership. [TestPaths:8–20](<Tests/EchoTests/TestPaths.swift#L8-L20>) sends every runner to one builder fixture root and logger. Contained/safe here, but conflates independent run artifacts and could collide with concurrent work. Own raw stdout logs are separate; byte-sliced diagnostic provenance and before/after directory ledger preserve this review's ownership.
- Concrete cheap correction, builder owner before fresh review: allow explicit per-run isolated fixture/log root selection with a safe worktree-local default; do not replace production services via a hidden global test-mode flag. Reviewer should select its own root and assert no writes outside it.

### M1-R1-W002 — WARN — Authorized offline evidence does not establish physical/live acceptance

- IDs: MV-001..006, R-003/004/005/007/008/012. Real provider availability/billing/audio capability, actual mic levels/output/global focus/Spaces, TCC prompts/relaunch, native SM/launchctl approval and next real login were **NOT RUN**: not authorized and unsafe to infer from fakes. Human/orchestrator owns any separately authorized residual run. UI structural checks belong M2/M3. This permitted residual alone would not fail M1; observed C001..003 do.

## Live calls, log inspection, failures and retries

- Live calls: **none**. Fixture requests were one custom-host metadata GET, two OAuth refresh POSTs and one Vertex countTokens POST, all intercepted in-process. Each request timeout15s; [HTTP ledger:9–13](<logs/hai-build-loop/INT-009/m1-review-r1/component-execution.log#L9-L13>). No generating/audio request or shell auth process. No claims about real endpoint availability/timing.
- Reviewed all own gate summaries and diagnostic suffix. [Diagnostics:28–43](<logs/hai-build-loop/INT-009/m1-review-r1/own-test-diagnostics.log#L28-L43>) are expected fixture negative tests (403/auth/missing-file/transport/quota/decode), not escaped live failures. [Diagnostics:44–55](<logs/hai-build-loop/INT-009/m1-review-r1/own-test-diagnostics.log#L44-L55>) identify injected offline output paths. No unexplained retries/crashes/unhandled errors in product gates. Full regression197/0.
- First component-runner compile failed due reviewer URLProtocol capturing non-Sendable self inside lock closure: [attempt1:3–17](<logs/hai-build-loop/INT-009/m1-review-r1/component-compile.log#L3-L17>). Preserved [original runner](<logs/hai-build-loop/INT-009/m1-review-r1/component-probes.swift.attempt1>) and [original invocation](<logs/hai-build-loop/INT-009/m1-review-r1/run-components.py.attempt1>); corrected reviewer-only capture to immutable request. Retry compile0, no warnings; execution1 because C001/C002, not harness error. Original Python wrapper reported0 despite compiler1; raw compiler exit1 was investigated, retry wrapper propagates result. No failed history overwritten.
- First focused auth compile omitted SetupDraft dependency: [attempt1:3–11](<logs/hai-build-loop/INT-009/m1-review-r1/auth-type-compile.log#L3-L11>). Retried with the same complete backend dependency set as main runner: compile0, execution1 because C003. No product source changed to make probes run or pass. Failing reproductions intentionally remain failing pending builder repair/fresh independent review.

## Cleanup and final verification

- No servers/app/background fixtures were started. All five managed build/probe jobs completed and results collected; no running jobs retained. Sessions invalidated/cancelled, reviewer UUID fixtures removed; [component cleanup:32–35](<logs/hai-build-loop/INT-009/m1-review-r1/component-execution.log#L32-L35>), [auth cleanup:4–6](<logs/hai-build-loop/INT-009/m1-review-r1/auth-type-execution.log#L4-L6>). Existing suite-created UUID directories returned to pre-run names: [ledger](<logs/hai-build-loop/INT-009/m1-review-r1/fixture-ledger.json>).
- Preserve raw command logs, failed attempts, runners/binaries and fresh-build artifacts as review evidence. No deletion outside owned UUID fixture paths; absolute targets checked in runner before removal. No personal files inspected or changed.
- Final source snapshot/authority equality and worktree identity reverified. Evidence file read back and checked against raw command logs before verdict. On handoff task6 is completed; reviewer stops writes. Builder must correct blockers and fresh reviewer must rerun affected gates; no self-fix or acceptance-by-summary.
