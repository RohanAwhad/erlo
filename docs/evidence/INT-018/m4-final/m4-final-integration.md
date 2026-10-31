# Integration evidence: M4 (INT-018 final)

Reviewer-owned integration for approved spec draft 3 (`docs/transcription-history-spec.md`, SHA-256
`67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408`), milestone M4 (T-007, §10.1/§9.1,
G5-G12). Written by the independent BUILD_REVIEWER from its own runs; builder logs were not used as evidence.

## Environment

- Workspace (unchanged): `source_root=/Users/rawhad/1_Projects/personal_projects/superwhisper`,
  `worktree_root=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history`,
  `branch=hai/INT-018-transcription-history`, `base_commit=c1053c5b030ab2374b9b00d678b77e3730c2dbe3`.
- Tested HEAD: `f2d50077bcf3593846a8edd96a2187db3dd58e91` (`feat: add history tab with per-tile copy and clear (INT-018 M3)`);
  upstream is the same commit (`0 0` ahead/behind); nothing staged; no commit/push by the builder or reviewer.
- M4a builder diff (13 files, before reviewer test authoring; `git diff HEAD` excluding the reviewer test
  file): SHA-256 `53e50a2d4aabe1ab4e7e5e8a12bcc0e1fa0da73dc7cf9c9cf723ce5ac3ab27f2`;
  `13 files changed, 286 insertions(+), 52 deletions(-)`; `git diff --cached` empty.
- Full tested snapshot including the reviewer-owned T-007 methods: `git diff HEAD` SHA-256
  `f6e94f61d3c9c4ccd3e045ba2fdd8949d4ff1106ff0abe0e4f0539abaa1ebb37`;
  `14 files changed, 877 insertions(+), 52 deletions(-)`.
- Reviewer test file: current `Tests/EchoTests/MainPageIntegrationTests.swift` SHA-256
  `924184ddef2c981a8ba0813611a7c26abf9d5b4bdb28c7afa094cfaadaa4f87c`, mode `100644`, 89,979 bytes;
  pre-authoring (HEAD) blob `4d3cb09f32084bd58b2d3279cadc24b75b215c6a`, content SHA-256
  `dd82fd3cb77c3c1c6d27901c19b7e910edac4e6fed07041b61d3c37115b6cb76`; working-tree file mode `644`.
  Per-file hashes of all tested modified files: `logs/hai-build-loop/INT-018/m4-review/tested-file-hashes.sha256`.
- In-scope untracked files: **none** (`git ls-files --others --exclude-standard` is empty). Only `.build/`,
  `.hai/node_modules/` and `logs/` are ignored artifacts.
- Authority: `.hai/state.yaml` SHA-256 `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`,
  `captured_through: seq-1482`; `npm run validate-state -- state.yaml` exit 0
  (`valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions`);
  `worktree.py verify` identity matched and `source_changes: []` (start and end of review).
- Spec approval: `docs/evidence/INT-018/spec-approved.json` SHA-256
  `3794a31fb9ed65e2c1a574f2625e6a57360a610143b8eaac20ba7f202d417ebd` (`SPEC_APPROVED`);
  spec-review-r3 SHA-256 `e43a22b75adfd54ddb5e497be785cd472f222eb5f53a324ec9a5b62e055635a8` (matches the handoff).
- Runtime/toolchain: macOS 26.7.1 (build 25G241), arm64, Swift 6.2.3 (swiftlang-6.2.3.3.21 clang-1700.6.3.2).
- Environment variable names present for the runs: `ECHO_TEST_ROOT` (passed per command as an absolute run-owned
  descendant of the worktree `logs/`); no provider/ADC/credential variables were present (`OPENAI_*`, `GOOGLE_*`,
  `VERTEX_*`, `CFFIXED_USER_HOME` absent). No values recorded.
- Mode: fully offline. No live provider/HTTP, microphone, TCC, clipboard, login-item, install, release, PR or GitHub
  mutation was performed. No live calls were authorized or made. `gh issue view 8` was read-only.

## Fixture

- T-007 fixture: a reviewer-owned `HistoryIntegrationFixture` in `Tests/EchoTests/MainPageIntegrationTests.swift`
  (lines 1204-1517) built on the real `EchoAppDelegate`/`EchoWindowController`/`HistoryPageView`, real
  `DictationController`, real `TextPaster.insertAtCursor(text, dependencies:)`, the production
  `DictationDependencies.recordSeam(historyStore:)`, a real `TranscriptionHistoryStore` over
  `<run-dir>/transcription-history.json`, and injected spies only at the documented boundaries (provider result,
  pasteboard sink, config/login/permission/monitor).
- Run-owned isolation: every fixture uses `TestPaths.makeDirectory()` under
  `ECHO_TEST_ROOT=<worktree>/logs/hai-build-loop/INT-018/m4-review/echo-test-root`; unique `UUID()` directories;
  synthetic config (`provider=openai`, `apiKey=fixture-key`, `model=fixture-model`), synthetic audio files and
  synthetic transcript strings only; no user config/ADC/shell profile is read or written.
- Clock is injected (`HistoryTestClock`: monotonic 10/11 for hold timing; dates 100/200/300/500/600 for
  order/clear boundaries). The corrupt-store variant seeds fixed corrupt bytes before launch and never points at a
  real user's history.
- Cleanup: each T-007 fixture removes its own run directory (`fixture.cleanup()`; audio files are removed by the
  production consumer cleanup and checked at shutdown). The shared run root and its EchoLogger logs are retained
  as evidence under the git-ignored `logs/`.

## Commands and results

All commands run with cwd = worktree; `ECHO_TEST_ROOT=<worktree>/logs/hai-build-loop/INT-018/m4-review/echo-test-root`.
Raw logs are in `logs/hai-build-loop/INT-018/m4-review/`.

| Gate | Exact command | Exit | Executed | Evidence |
|---|---|---|---|---|
| G0 identity | `python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$PWD"` | 0 | n/a | `snapshot-and-authority.log:1-22`; identity matched, `source_changes: []` |
| G0 state | `(cd .hai && npm run validate-state -- state.yaml)` | 0 | n/a | `snapshot-and-authority.log:23-25` |
| G0 hashes | `shasum -a 256 .hai/state.yaml docs/transcription-history-spec.md` | 0 | n/a | `snapshot-and-authority.log:26-30`; exact expected hashes |
| G0 issue | `gh -R RohanAwhad/superwhisper-clone issue view 8 --json number,title,state,milestone,labels` | 0 | n/a | `g0-issue.json`; #8 `OPEN`, milestone `v1.0.0`, label `enhancement`; no mutation |
| G1 compile | `swift build` | 0 | n/a | `g1-build.log` (`Build complete!`) |
| G2 store | `swift test --filter 'EchoTests.TranscriptionHistoryStoreTests'` | 0 | **17, 0 failures** | `g2-store.log:47` |
| G2 state | `swift test --filter 'EchoTests.MainPageStateTests'` | 0 | **20, 0 failures** | `g2-state.log` |
| G2 flow | `swift test --filter 'EchoTests.AppStoreFlowTests'` | 0 | **25, 0 failures** | `g2-flow.log:62` |
| G3 paster | `swift test --filter 'EchoTests.TextPasterTests'` | 0 | **5, 0 failures** | `g3-paster.log` |
| G3 behavior | `swift test --filter 'EchoTests.DictationControllerBehaviorTests'` | 0 | **10, 0 failures** | `g3-behavior.log` |
| G3 feedback | `swift test --filter 'EchoTests.DictationFeedbackTests'` | 0 | **9, 0 failures** | `g3-feedback.log` |
| G4 view | `swift test --filter 'EchoTests.MainPageViewTests'` | 0 | **20, 0 failures** | `g4-view.log:52` |
| G4 runtime | `swift test --filter 'EchoTests.MainPageRuntimeTests'` | 0 | **20, 0 failures** | `g4-runtime.log:52` |
| G5 integration | `swift test --filter 'EchoTests.MainPageIntegrationTests'` | 0 | **21, 0 failures** | `g5-integration.log:52-54`; 8 new T-007 methods + 13 retained |
| G6 lifecycle | `swift test --filter 'EchoTests.WindowLifecycleTests'` | 0 | **11, 0 failures** | `g6-lifecycle.log:34` |
| G6 config | `swift test --filter 'EchoTests.AppConfigTests'` | 0 | **13, 0 failures** | `g6-config.log` |
| G6 provider | `swift test --filter 'EchoTests.ProviderConnectionTests'` | 0 | **16, 0 failures** | `g6-provider.log` |
| G6 vertex | `swift test --filter 'EchoTests.VertexAuthTests'` | 0 | **11, 0 failures** | `g6-vertex.log` |
| G6 login | `swift test --filter 'EchoTests.LaunchAtLoginTests'` | 0 | **46, 0 failures** | `g6-login.log:104` |
| G6 menu | `swift test --filter 'EchoTests.EchoMainMenuTests'` | 0 | **4, 0 failures** | `g6-menu.log` |
| G6 speech service | `swift test --filter 'EchoTests.SpeechServiceTests'` | 0 | **21, 0 failures** | `g6-speech-service.log` |
| G6 speech playback | `swift test --filter 'EchoTests.SpeechPlaybackTests'` | 0 | **7, 0 failures** | `g6-speech-playback.log` |
| G7 discovery | `swift test list > test-list.log; grep -c 'EchoTests\.'` | 0 | **328** (>269 baseline) | `test-list.log`; `discovery-count.txt` |
| G7 full | `swift test` | 0 | **328, 0 failures (0 unexpected), 0 skips** | `full-test.log:741-743`; no `failed`/`skipped` case lines |
| G8 release | `swift build -c release` | 0 | n/a | `g8-release.log` (`Build complete!`) |
| G9 | spec §12 G9 checks 1-7 incl. added-catch over Sources **and** Tests | 0 | n/a | `g9-audit.log`; two `NSPasteboard` files; 7 source + 2 test baseline catches; no new catch; scope exactly 14 M files + no untracked |
| G10 | docs content review (read the four docs + INSTALL against the shipped behavior) | n/a | n/a | See `m4-review-final.md` §G10; no stale fallback promise; one optional wording NIT |
| G11 | `npm run validate-state` + `shasum -a 256 .hai/state.yaml` | 0 | n/a | `snapshot-and-authority.log:23-30`; unchanged authority |
| G12 | disclosure package | n/a | n/a | `m4-review-final.md` |

Every filtered run above executed >0 tests. No filter exited 0 with zero tests.

## Use cases

T-007 covers exactly UC-001/002/003/006/007/008/011/013 (spec §9.1/§10.1); other UCs are executed by their owning
suites, which passed in the gates above. All T-007 methods are listed individually in `t007-individual-summary.log`
(each `Executed 1 test, 0 failures`).

| Spec use case | Execution method | Expected | Actual | Result | Evidence |
|---|---|---|---|---|---|
| UC-001 | T-007 `testUC001DictationInsertsAndAppendsToHistoryWithoutPasteboard` | one trimmed entry committed before insertion; status reports insertion; newest tile rendered; zero pasteboard | file has one entry `synthetic history dictation`; insertion spy saw the file at insertion (`historyTextsAtInsertion`); status `inserted at the cursor`; rendered tile/copy/count present; `pasteboardWrites == []`; absent store showed empty state + Clear disabled | PASS | `t007-testUC001...log`; `MainPageIntegrationTests.swift:638-685`; echo log `:3,:4` |
| UC-002 | T-007 `testUC002NoPostEventSavesHistoryAndReportsSaved` | saved; `.notInserted(post_event_access_missing)`; saved-to-history guidance; zero clipboard; copyable tile | entry persisted; `context()` observed the file inside `insertAtCursor`; `type` never called; status exactly `saved to history — grant Accessibility/PostEvent access to insert at the cursor`; tile copyable; `pasteboardWrites == []` | PASS | `t007-testUC002...log`; `MainPageIntegrationTests.swift:687-710`; echo log `:18` |
| UC-003 | T-007 `testUC003TypingFailureSavesHistoryWithoutPasteboard` | saved; `.notInserted(typing_failed)`; distinct guidance; no fallback | real `insertAtCursor` called `type` once and returned `typing_failed`; entry persisted and visible at type time; status exactly `saved to history — couldn't type at the cursor; check the target app accepts text input`; `pasteboardWrites == []` | PASS | `t007-testUC003...log`; `MainPageIntegrationTests.swift:712-737`; echo log `:40` |
| UC-006 | T-007 `testUC006ClearThenCompletionAppearsAfter` | Clear empties file/state/rendered page; later dictation appears | clear wrote an empty version-1 document; state empty, status `History cleared`, empty label visible, Clear disabled; later dictation (date 300 > completedAt 200) persisted, projected and rendered as the only tile | PASS | `t007-testUC006...log`; `MainPageIntegrationTests.swift:791-823` |
| UC-007 | T-007 `testUC007CopyWritesExactlyOneTileThenClearEmptiesFileAndState` | exactly one sink write with that tile's text; other actions zero writes; failure surfaced; Clear empties | successful older-tile copy wrote exactly one `older tile text` and status `Copied to clipboard`; a following dictation added no write; a forced sink failure showed `Couldn't copy — clipboard write failed`; Clear wrote version-1 empty document, empty state, disabled Clear | PASS | `t007-testUC007...log`; `MainPageIntegrationTests.swift:739-789` |
| UC-008 | T-007 `testUC008CorruptStoreBannerPreservesBytes` | unreadable banner names run-owned path; bytes preserved; Clear disabled; dictation inserts but reports save failure | banner contains the run-owned history path; Clear disabled; bytes identical before/after load and after a dictation; status `inserted at the cursor, but the history save failed — the history file is unreadable`; count hidden | PASS | `t007-testUC008...log`; `MainPageIntegrationTests.swift:825-852`; echo log `:82-84` |
| UC-011 | T-007 `testUC011RelaunchLoadsPersistedHistory` | two dictations persist newest-first with ids/timestamps; relaunch tab defaults to Setup; no duplicates | first launch stored `second persisted` then `first persisted`; a fresh runtime/store over the same directory loaded both with identical ids/timestamps and rendered order; default tab `.setup` | PASS | `t007-testUC011...log`; `MainPageIntegrationTests.swift:854-885` |
| UC-013 | T-007 `testUC013CombinedInsertionAndStoreFailureClaimsNeither` | both failures in status; no saved/copied claim; nothing stored; zero pasteboard | corrupt store + no PostEvent: status `couldn't insert (Accessibility/PostEvent access missing) and the history save failed — the history file is unreadable; check the history file and log`; no typed text, no save claim, bytes unchanged, zero writes | PASS | `t007-testUC013...log`; `MainPageIntegrationTests.swift:887-908`; echo log `:127` |
| UC-004 | T-001 (not T-007) | cap/order/FIFO | `testSeededFullHistoryDropsOnlyOldestEntryAtProductionCap` etc. pass | PASS | `g2-store.log` (17/0) |
| UC-005 | T-001 + T-005 | long Unicode round-trip; full-text tile | `testLongMultilineUnicodeTextRoundTripsByteIdentical`; `testHistoryTabShowsNewestFirstTilesAndCopyButtons` pass | PASS | `g2-store.log`, `g4-view.log` |
| UC-009 | T-001 + T-003/T-004 | read-only append failure surfaced; no saved claim | `testAppendAndClearFailClosedWhenDirectoryIsNotWritable`, typed failure/status suites pass | PASS | `g2-store.log`, `g3-*` |
| UC-010 | T-009 (not T-007) | Setup default; preserved lifecycle; no third state page | `WindowLifecycleTests` 11/0, `MainPageViewTests` 20/0, `EchoMainMenuTests` 4/0 | PASS (offline) | `g6-*`, `g4-view.log` |
| UC-012 | T-001 + T-010 | no transcript text in logs/diagnostics | `testHistoryLogsExcludeTranscriptText` passes; review log grep found no transcript text | PASS (offline) | `g2-store.log`; log audit below |
| UC-014 | T-009 (`EchoMainMenuTests`) + T-010 audit | standard menu preserved/user-initiated; only tile Copy writes | menu tests pass; G9 confirms `NSText.` only in `EchoMainMenu.swift`, no programmatic menu invocation, `NSPasteboard` only the Service read + Copy sink | PASS (offline) | `g6-menu.log`; `g9-audit.log` |

Rendered-state note: all T-007 tile/copy/clear assertions read the actual offscreen `EchoWindowController` window's
view tree (identifiers `history-page`, `history-tile-<id>`, `history-text-<id>`, `history-copy-<id>`, `history-count`,
`history-empty`, `history-unreadable`, `history-clear`) after clicking the real `main-tab-selector`; no reducer-only
simulation is used for the UC rows above.

## Live calls and timings

None. No live provider/model/API call, microphone capture, real clipboard, TCC query/mutation, login-item operation,
install, release, PR or issue mutation was performed. `gh issue view 8` was a read-only JSON query. The T-007 suite
uses only injected fixtures and a fake provider closure; all HTTP in the existing integration suite is the fake
`ReviewHTTP` transport. No secret values were recorded.

## Log review

- `logs/hai-build-loop/INT-018/m4-review/full-test.log:741-743`: `Executed 328 tests, with 0 failures (0 unexpected)`;
  no `Test Case ... failed` lines and no executed skips (`XCTSkip` exists only pre-existing in the no-screen branch,
  which did not run).
- `logs/hai-build-loop/INT-018/m4-review/g5-integration.log:52-54`: `Executed 21 tests, with 0 failures` (8 T-007 +
  13 retained integration methods).
- `logs/hai-build-loop/INT-018/m4-review/echo-test-root/echo-tests-448426FB-EC75-4D1B-93DE-EC6A9989BD80.log:3`: the
  only save record for the UC-001 run is `history_saved id=<uuid> chars=27 total=1` — no transcript text, matching
  SD-014 (`:1` is `history_load condition=readable count=0`).
- Same echo log `:18`: `text_output fixture frontmost=com.example.target post=false
  method=insertion_unavailable:post_event_access_missing reason=post_event_access_missing` (UC-002), and `:40`:
  `... post=true method=insertion_unavailable:typing_failed reason=typing_failed` (UC-003) — typed vocabulary only.
- Same echo log `:82`: `history_load condition=unreadable count=0 cap=1000 dropped=0 duplicates=0
  reason=decode_failed`; `:83-84` shows no write and insertion still attempted (UC-008). `:127` shows the combined
  missing-PostEvent path (UC-013).
- `logs/hai-build-loop/INT-018/m4-review/probe-clear-residual.log`: reviewer probe against the real `AppStore`
  (compile 0, run 0): `A after-late-pre-clear-terminal=[]` (M3-001 resurrection absent),
  `B after-clear-arrives-late=["post-clear save"]`, `C live-after-ambiguous-save=[]`,
  `C after-reload=["committed after clear"]` (disclosed residual).
- Grep over all EchoLogger files under the run root for every synthetic transcript string used by T-007 returned no
  matches; the test log contains only ids/counts/reasons/paths. This is the offline half of UC-012/MV-009.
- `logs/hai-build-loop/INT-018/m4-review/g9-audit.log`: two `NSPasteboard` files only (`AppDelegate.swift` Service
  read, `MainPageRuntime.swift` Copy sink), no test pasteboard reference, removed vocabulary absent, `NSText.` only
  the four preserved menu selectors, no added `catch` in Sources or Tests, 7 source + 2 test baseline catches, scope
  exactly the expected 14 modified files, no untracked files, protected files unchanged.
- No unexpected warnings/errors/unhandled rejections in any gate log (`grep -nE 'warning:|error:|failed'` on
  `full-test.log` and the filter logs produced no test-source warnings; the compiler emitted only the existing
  `capture 'self' was never used` warnings in retained fixtures).

## Failures and retries

- Attempt 1 (G5 authoring iteration): `testUC002NoPostEventSavesHistoryAndReportsSaved` asserted
  `insertionAttempts == 0`; the real `insertAtCursor` calls `context()` before branching on `canPostEvents`, so the
  actual count was 1. Test expectation corrected to "the real insertAtCursor ran and observed the missing
  permission" (typedTexts still empty), which is the behavior the spec requires. Rerun: 21/21.
- Attempt 1 (G5 authoring iteration): `testUC007...` asserted `history-tile-<id>.isHiddenOrHasHiddenAncestor` after
  Clear; `HistoryPageView.rebuildTiles` removes cleared tile views, so the identifier no longer exists (XCTUnwrap
  failure). Assertion corrected to assert the rendered tile list is empty. Rerun: 21/21.
- No product-code failure was observed; no production/test/doc file was changed to obtain green. The two fixes were
  to the reviewer's own new assertions. All later individual and suite runs passed (`t007-individual-summary.log`).

## Residual human UX checks

Physical/OS checks that automation cannot honestly prove are recorded as NOT RUN in `m4-review-final.md` §MV:
MV-001, MV-002, MV-003, MV-005, MV-006b, MV-007, MV-008 and MV-009 need an installed/signed app, real TCC/microphone,
a real clipboard, a live provider or a next-login run; no install/TCC/mic/clipboard/live-provider action was
authorized. MV-006a is the offline acceptance basis and is covered (T-001/T-005/T-007).

## Cleanup

- T-007 fixture directories and synthetic audio files were removed by each fixture's `cleanup()`/production consumer
  cleanup; a post-run search for the T-007 transcript strings under the run root found nothing.
- The run root, EchoLogger logs, gate logs, probe source/binary and summaries were retained under the git-ignored
  `logs/hai-build-loop/INT-018/m4-review/` as evidence.
- No servers, services or background processes were started. No worktree files outside `logs/` were created. The
  temporary `/tmp/baseline-echetests` extraction used for the baseline-name audit was removed.
- `git status --porcelain -uall` after the review shows exactly the 13 M4a paths plus the reviewer-owned
  `Tests/EchoTests/MainPageIntegrationTests.swift`; no staged changes; no untracked files; HEAD remains `f2d5007`.
