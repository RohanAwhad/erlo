# M1 revision task-9 — frozen, fresh review pending

- C001..003 and W001 code repairs complete. **No milestone PASS self-assigned.** Source/Tests frozen after r2; no M2/UI/delegate/authority/devlog/commit/push changes or live/OS/provider/personal side effects.
- Same approved workspace/session/HEAD/authority: [snapshot:1–14](<r2/snapshot.json#L1-L14>). All26 tracked+untracked changed-code hashes and10 revision-delta files: [snapshot:15–54](<r2/snapshot.json#L15-L54>). Source unchanged during gates;93 prior evidence files byte-identical across failed and final attempts: [snapshot:55–58](<r2/snapshot.json#L55-L58>).

## Repairs / changed files

- C001: controller-global sequence admits later sessions without waiting for a delayed old idle; same-session phase guards retained. [SetupState.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/SetupState.swift>), [MainPageStateTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/MainPageStateTests.swift>), [DictationFeedbackTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/DictationFeedbackTests.swift>). Actual actor emits A1/2/3,B4/5/6; all720 delivery permutations assert prefix-latest, B outcome/output/cleanup and old-generation suppression, including reviewer1,2,4,5,6,3. The old pure test's impossible cross-session sequence assumptions were corrected, not carried into production.
- C002: malformed persisted endpoint provenance survives load/draft/copy/equality and locally rejects Test; **legacy dictation fallback URL is unchanged**. Valid-default→malformed invalidates Connected even with equal fallback URL. [Transcriber.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/Transcriber.swift>), [ProviderConnection.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/ProviderConnection.swift>), [ProviderConnectionTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/ProviderConnectionTests.swift>). Persisted→load→validator negative cases assert zero HTTP/token; absent/default and valid custom-base positive cases assert intended host and actual parser receipt.
- C003: ADC discriminator checked before authorized-user-specific fields. Real-shaped service_account/external_account fail unsupported/no refresh; missing authorized_user fields remain unreadable; legacy throwing API/cache/context-race tests retained. [VertexAuth.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Sources/superwhisper/VertexAuth.swift>), [VertexAuthTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/VertexAuthTests.swift>).
- W001: test-only `ECHO_TEST_ROOT` selects absolute worktree/logs descendant; absent gets unique UUID run root; log basename also unique. Lexical + component-by-component canonical containment rejects relative/outside/traversal/prefix/symlink escapes, including nonexistent leaf after symlink. No global fake production mode. [TestPaths.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/TestPaths.swift>), [TestPathsTests.swift](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/Tests/EchoTests/TestPathsTests.swift>).

## Final serial r2 gates

Exact argv, cwd, `ECHO_TEST_ROOT`, exits/counts and raw paths: [gate-results.json](<r2/gate-results.json>); executed driver [run-gates.py](<run-gates.py>). Build/discovery/filters/full all exit0.206 distinct discovered and206 executed, zero failures: [full summary](<r2/regression.log#L484-L497>).

| Exact command | Count / raw log |
|---|---|
| `swift build` | exit0 [build](<r2/build.log#L1-L9>) |
| `swift test --list-tests` |206 [prescribed discovery](<r2/discovery-deprecated.log>) |
| `swift test list` |206 [modern discovery](<r2/discovery-modern.log>) |
| `swift test --filter EchoTests.TestPathsTests` |4 [log](<r2/TestPathsTests.log#L19-L29>) |
| `swift test --filter EchoTests.MainPageStateTests` |10 [log](<r2/MainPageStateTests.log#L31-L41>) |
| `swift test --filter EchoTests.ProviderConnectionTests` |15 [log](<r2/ProviderConnectionTests.log#L41-L51>) |
| `swift test --filter EchoTests.DictationFeedbackTests` |9 [log](<r2/DictationFeedbackTests.log#L29-L39>) |
| `swift test --filter EchoTests.RecordingMeterTests` |6 [log](<r2/RecordingMeterTests.log#L23-L33>) |
| `swift test --filter EchoTests.LaunchAtLoginTests` |38 [log](<r2/LaunchAtLoginTests.log#L87-L97>) |
| `swift test --filter EchoTests.AppConfigTests` |12 [log](<r2/AppConfigTests.log#L35-L45>) |
| `swift test --filter EchoTests.VertexAuthTests` |11 [log](<r2/VertexAuthTests.log#L33-L43>) |
| `swift test --filter EchoTests.DictationControllerBehaviorTests` |7 [log](<r2/DictationControllerBehaviorTests.log#L25-L35>) |
| `swift test` |206 [log](<r2/regression.log#L484-L497>) |

- Worktree verify/version/whitespace commands also exit0; exact argv in [gate results](<r2/gate-results.json>). Only command warning is prescribed deprecated discovery flag ([line4](<r2/discovery-deprecated.log#L4>)); modern discovery/build have no source warnings. No new catch/unchecked annotations/test skips.
- `ECHO_TEST_ROOT` actually selected revision r2's own fixtures; only five process-unique log files remain, no credential/audio/profile/plist fixture files ([snapshot:59–66](<r2/snapshot.json#L59-L66>)). Read back actual [debug sink:32–44](<r2/fixtures/echo-tests-4B29F76A-1C7E-43E9-8AA0-63169C7CDB93.log#L32-L44>): configured root marker + fake-output ledger. Existing fixture failure messages are expected test inputs, not live calls.
- Fresh reviewer must select **its own** absolute execution-tree `logs` descendant through `ECHO_TEST_ROOT`; no builder path is hardcoded.
- Failed revision r1 preserved:4 TestPaths tests/1 symlink-escape assertion failure; fixed actual Foundation canonicalization gap, assertion unchanged. [Raw failure](<r1/TestPathsTests.log#L16-L30>), [retries](<retries.md>). r2 reran complete sequence. Jobs `bash-2e9f63daa60d42d7` (exit1) and `bash-8e25fd03163f418a` (exit0) both collected; no helpers/background writer remains.
- W002/MV001..006 real OS/live checks **NOT RUN** (permitted residual); M2 consumers still intentionally unmodified. Independent reviewer/lead owns verdict/acceptance. Builder inactive after task-9 completion.
