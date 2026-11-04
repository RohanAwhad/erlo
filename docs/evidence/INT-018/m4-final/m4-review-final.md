# INT-018 M4 (final) independent build review

Role: independent `BUILD_REVIEWER` (not the builder). Milestone: **M4 — final integrated verification**.
Date: 2026-10-31 (America/New_York). Reviewer session: `session-8b477f33-0abf-4948-8d48-b06deba89da4`.

- Workspace: `source_root=/Users/rawhad/1_Projects/personal_projects/superwhisper`,
  `worktree_root=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history`,
  `branch=hai/INT-018-transcription-history`, `base_commit=c1053c5b030ab2374b9b00d678b77e3730c2dbe3`.
- Contract: approved spec draft 3 `docs/transcription-history-spec.md` (SHA-256
  `67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408`; `SPEC_APPROVED` handoff
  `docs/evidence/INT-018/spec-approved.json`; reviewer r3 PASS). Authority `.hai/state.yaml` SHA-256
  `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`, `captured_through: seq-1482`.
- Tested snapshot: HEAD `f2d50077bcf3593846a8edd96a2187db3dd58e91` (`f2d5007`, accepted M3), nothing staged,
  no commits by the builder or reviewer. M4a builder diff (13 files) SHA-256
  `53e50a2d4aabe1ab4e7e5e8a12bcc0e1fa0da73dc7cf9c9cf723ce5ac3ab27f2`; full tested diff including the
  reviewer-owned T-007 methods (14 files) SHA-256
  `f6e94f61d3c9c4ccd3e045ba2fdd8949d4ff1106ff0abe0e4f0539abaa1ebb37`. Exact hashes/modes and per-file hashes are
  in `logs/hai-build-loop/INT-018/m4-review/snapshot-and-authority.log`,
  `.../tested-file-hashes.sha256`, and the integration evidence file.
- Integration evidence (reviewer-written, verified against raw logs):
  `logs/hai-build-loop/INT-018/m4-final-integration.md`.

## Verdict

**`PASS`**

Every M4 done gate G0-G12 passes with independently executed evidence, all 328 tests pass (0 failures, 0 skips),
the reviewer-owned T-007 integration methods pass through the real composition seams, and no
`CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED` remains. One new cross-event residual
(`M4-001`) is recorded as a `WARN` and explicitly resolved as a spec-permitted, disclosed, fail-closed behavior
(store authoritative, no data loss, self-heals on reload); it does not fail any done gate. Optional polish is
recorded as `NIT` (`M4-002`…`M4-009`) with no gate impact. Carried M2 residuals `M3-002`/`M3-003` remain
spec-consistent accepted residuals (already covered by M3 regression tests), and carried M3 NITs
`M3-005`/`M3-006`/`M3-007` remain optional.

## Summary of work reviewed

- **M4a clear-ordering fix** (`lastSuccessfulClearAt`, `historyCleared(..., completedAt:)`, projection
  record/clear filters, 4 regression tests): correct for both delivery orders; the disclosed ambiguous-save
  residual is a WARN accepted as the fail-closed side of an unavoidable in-flight ordering window; it never
  resurrects cleared text and never loses stored text.
- **M4a UI copy**: the removed clipboard fallback promise is gone from `EchoWindowController` (lines 203/205 now
  describe saving to the History tab); the two added view assertions strengthen the permission-branch test.
- **M4a docs**: README, SETUP, AGENTS, troubleshooting and INSTALL describe the shipped History behavior and the
  removed fallbacks; no stale fallback promise remains. One optional wording NIT (`M4-002`).
- **Reviewer-owned T-007**: 8 new methods in `Tests/EchoTests/MainPageIntegrationTests.swift` exercise the real
  reducer → runtime effect runner → fixture provider → real `DictationController` → real
  `TextPaster.insertAtCursor` (injected deps) → production `recordSeam` → real `TranscriptionHistoryStore` →
  `.dictationUpdated` → offscreen rendered `EchoWindowController`/`HistoryPageView`, reading the real files and
  rendered views. All 8 pass individually and as part of G5 (21/21).
- **Final integrated scope**: complete `c1053c5..tree` diff is the approved patch surface (8 sources, tests, docs,
  spec/evidence); no unrelated refactor, no `.hai`/spec/menu/package drift, no weakened tests, no run-owned
  artifacts outside git-ignored `logs/`, no live calls/install/TCC/login/issue mutation, no commit/push.

## Findings

Stable IDs continue the milestone sequence. Carried findings keep their original IDs.

| ID | Category | Location | Impact | Correction / disposition |
|---|---|---|---|---|
| M4-001 | `WARN` (accepted, disclosed) | `Sources/superwhisper/TranscriptionHistory.swift:55-62,76,84-107`; `Sources/superwhisper/MainPageRuntime.swift:348-356` | A save initiated at/before a successful Clear but committed after `clearAll` is in the authoritative store, yet its pre-clear `recordedAt` is `<= completedAt`, so the live projection suppresses it until the next `historyLoaded` (relaunch). No data loss; a cleared tile can never reappear; the failure is on the safe side. Reachable only in the narrow overlap window (the date is sampled before the append hop while `clearAll` runs/samples its completion marker). | Accepted residual. Store is authoritative (R-005), Clear removes everything committed at completion (R-004), no saved claim precedes commit (R-010), and SD-009's post-clear appearance holds for dictations started after Clear (proved by T-007 `testUC006ClearThenCompletionAppearsAfter`). A fully exact live projection would need a store commit-generation/epoch API (a new contract), not warranted by the done-gates. Owner: human/next iteration if the UX is to be tightened; disclosed in the code comment and this report. A theoretical wall-clock-step (NTP) limitation inherits the same Date-based marker; negligible and no gate impact. |
| M4-002 | `NIT` | `README.md:195-196`; `docs/SETUP.md:223` | G10/T-010 asks docs to describe the output diagnostic's changed limitation as "verify visually, no clipboard check"; the docs describe the test as inserting a token and tell the user to switch to the target app, but do not say "verify visually" or "no clipboard check" explicitly. No stale clipboard-verification promise exists. | Optional one-sentence docs polish ("watch for the token; there is no clipboard check"). No gate failure: the behavior is described and no removed promise remains. Owner: docs follow-up (reviewer may not edit docs). |
| M4-003 | `NIT` | `INSTALL.md:162-166,202-205,219-221` | Spec §12 G9's enumerated allow-list names README/SETUP/AGENTS/troubleshooting but not INSTALL.md, yet M4a edits INSTALL.md to remove the old `clipboard-only` fallback text. The edits are accurate and match this milestone's docs scope (the M4 prompt names INSTALL). | Treated as in-scope docs accuracy, not creep; future spec revisions should add `INSTALL.md` to the G9 allow-list. Owner: spec/next revision. |
| M4-004 | `NIT` | `docs/transcription-history-spec.md:739` (§9.1) vs `Tests/EchoTests/TranscriptionHistoryStoreTests.swift:204` | §9.1 names T-001's read-only-directory test `testAppendFailsClosedWhenDirectoryIsNotWritable`; the implemented additive method is `testAppendAndClearFailClosedWhenDirectoryIsNotWritable`. §10.1 declares additive/new-suite labels non-normative, and the required behavior (append and clear fail closed, in-memory entries unchanged) is asserted and passes. | Trace-label drift only; no action. Owner: spec editorial. |
| M4-005 | `NIT` (carried M3-005) | `Sources/superwhisper/AppStore.swift:76,99-104`; `MainPageRuntime.swift:357-366` | Copy identity is text-keyed and the completion payload is optional; with duplicate text the first same-text entry is resolved. The copied bytes are exactly the clicked tile's text (identical for duplicates), exactly one sink call happens, misses/failures are surfaced. | Accepted local compatibility-boundary choice (§6 non-normative); owner: human/optional if per-tile identity is later required. |
| M4-006 | `NIT` (carried M3-006) | `Tests/EchoTests/MainPageViewTests.swift:708-753`; `Sources/superwhisper/UI/HistoryPageView.swift:34-54` | The "render performs no I/O" test proves no file creation and tile identity is stable; it cannot prove a read did not occur. The independent source audit (AppKit-only, projection values only, G9 `NSPasteboard` surface) is the actual proof. | Accepted evidence-strength note; optional call-ledger harness later. Owner: optional. |
| M4-007 | `NIT` (carried M3-007) | `Tests/EchoTests/MainPageRuntimeTests.swift:614-632` | The T-006 source/compile-shape audit's positive `contains` checks are formatting-sensitive; the negative store-less checks would miss a multi-line declaration. Source read confirms no store-less production factory/init exists. | Accepted; no behavior impact. Owner: optional. |
| M4-008 | `NIT` (carried M1R2-001/M2-007) | `Sources/superwhisper/TranscriptionHistory.swift:204-211` | The defensive empty/non-finite append guard returns the spec-fixed `.writeFailed` (no new failure case) and logs the real reason; the production seam trims and rejects empty text before the store, so the guard is unreachable in production. | Accepted per SR3-010 (no new error case); owner: optional. |
| M4-009 | `NIT` (carried M2-005) | several baseline test methods (e.g. `Tests/EchoTests/DictationControllerBehaviorTests.swift`, `TextPasterTests.swift`) | Additive no-record assertions were placed inside baseline methods rather than as new methods; no assertion, scenario or name was removed or weakened. | Accepted; owner: optional. |
| M3-002 | `WARN` (carried, accepted) | `Sources/superwhisper/DictationController.swift:438-439,456-470`; `AppStore.swift:168-173` | A shutdown/cancellation during the awaited save commits the entry but publishes only `.cancelled`, so the live projection misses it until the next load. Regression test `testMidSaveCancellationRecoversCommittedEntryOnNextLoad` covers it; store authoritative, no data loss. | Spec-consistent with R-003/§4.4/SD-006 (the save began while live and reached the output stage; no rollback is invented). Accepted residual; owner: human/optional reconciliation. |
| M3-003 | `WARN` (carried, accepted) | `Sources/superwhisper/AppStore.swift:168-173`; `Sources/superwhisper/SetupState.swift:188-208` | A sequence/generation-rejected late terminal carrying a committed `.saved` entry is not folded, so the tile can be absent from state until reload. Regression test `testRejectedLateTerminalUpdateCannotCorruptStateAndRecoversOnNextLoad` covers it; no corruption/data loss. | Spec-consistent (T-004 folds accepted updates; store authoritative; dedupe by id). Accepted residual; owner: human/optional. |

No other findings. No `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED`.

## M4a change audit (13 files, +286/−52)

Exact builder diff paths and per-file hashes: `logs/hai-build-loop/INT-018/m4-review/tested-file-hashes.sha256`.
M4a is exactly the builder-reported 13 files: `AGENTS.md`, `INSTALL.md`, `README.md`,
`Sources/superwhisper/{AppStore,MainPageRuntime,TranscriptionHistory,UI/EchoWindowController}.swift`,
`Tests/EchoTests/{AppStoreFlowTests,MainPageRuntimeTests,MainPageStateTests,MainPageViewTests}.swift`,
`docs/{SETUP.md,troubleshooting-permissions.md}`. No new source/test files; no `.hai`, spec, `Package.swift`,
`EchoMainMenu.swift`, HUD, devlogs or unrelated file changed.

### Clear-ordering fix — correctness

- `HistoryProjection` gains `lastSuccessfulClearAt` (`TranscriptionHistory.swift:55-62`). `record(.saved)` folds
  only entries with `recordedAt > lastSuccessfulClearAt` (`:73-82,104-107`); a successful `completeClear`
  removes projected entries with `recordedAt <= completedAt` and records the marker (`:84-98`); a failed clear
  changes neither (`:94-97`).
- `MainPageRuntime` samples `completedAt` **after** `clearAll` returns (`MainPageRuntime.swift:348-356`), and the
  event carries it through the reducer (`AppStore.swift:71-75,99-101`). Each mutation is one store-actor method
  with no suspension between read/mutate/write, so commit order equals completion order (SD-004).
- Delivery-order matrix (verified by reading and by a reviewer probe against the real `AppStore`,
  `logs/hai-build-loop/INT-018/m4-review/probe-clear-residual.swift`, compile 0/run 0):
  - save commits before clear, terminal accepted before clear → Clear removes it; projection/store empty. PASS.
  - save commits before clear, terminal accepted **after** clear → `recordedAt <= marker` suppresses it; store is
    empty; no resurrection (the M3-001 defect is fixed). Probe `A ... = []`. PASS.
  - save commits after clear, terminal accepted before the clear completion event → `recordedAt > marker` keeps
    it; store keeps it (append after `clearAll`). Probe `B ... = ["post-clear save"]`. PASS.
  - save commits after clear (ambiguous initiation), `recordedAt <= marker` → projection suppresses; store keeps
    it; reload shows it. Probe `C live = []`, `C after-reload = ["committed after clear"]` — the disclosed
    residual M4-001.
- The four regression tests are real and detect the defect class:
  `AppStoreFlowTests.testLateTerminalForPreClearSaveCannotResurrectClearedHistoryOrDisagreeWithStore`
  (`AppStoreFlowTests.swift:354`), `...testSaveAfterSuccessfulClearAppearsAndPreClearTerminalIsRemovedByTheClear`
  (`:402`), `...testPostClearSaveAcceptedBeforeClearCompletionSurvivesTheClear` (`:428`), and
  `MainPageRuntimeTests.testRuntimeClearSuppressesLatePreClearTerminalAndProjectsPostClearSave`
  (`MainPageRuntimeTests.swift:488`). Each passes individually (`m4a-regression-summary.log`: 1/0 each) and in
  G2/G4. No skips/sleeps; no product assertion weakened (the existing `historyCleared` call sites only gained the
  mechanical `completedAt:` argument).

**Judgment against F-005/R-004/R-005/R-010/SD-009:** acceptable residual (WARN), not a spec violation needing a
fix. At clear completion the store and projection contain no committed history (R-004); the store remains
authoritative and preserves the ambiguous save across relaunch (R-005); no "saved" claim precedes the commit
(R-010); SD-009's "a transcription finishing after Clear is saved afterwards and appears" holds for dictations
initiated after Clear (T-007 UC-006). The only deviation is a delayed tile (until reload) in the overlap window,
on the fail-closed side; the alternative would either resurrect possibly-cleared text (the M3-001 bug) or require
a new store commit-generation contract. No done gate exercises that window.

### Stale UI copy and test integrity

- `EchoWindowController.swift:203` now says insertion-unavailable dictation is "saved to the History tab instead
  of being inserted"; `:205` adds "Until insertion works, transcripts are saved to the History tab." The old
  "Clipboard-only output may still be available" string is absent (G9 vocabulary grep and source read).
- `MainPageViewTests.swift:201-206` gained two assertions (detail contains "saved to the History tab"; does not
  contain "Clipboard-only"). No assertion was removed or weakened; the M4a diff has zero removed test assertion
  lines except the mechanical `historyCleared` argument. The superseded-premise integration method
  `testUC008UC009FailureAndOutputFallbackRemainVisibleWithoutFullSetup` keeps its 8-row loop and retained expected
  strings (M2/M3 ledger; unchanged by M4a).

### Documentation audit (G10)

Verified by reading the actual diff and current files, not grep alone:

| Old promise location | Current state |
|---|---|
| `README.md:15` "`Cmd+V` fallback" | line 15: "no clipboard write and no `Cmd+V` fallback" |
| `README.md:45` "polling/clipboard-only dictation may remain available" | lines 63-66: no fallback; without Accessibility/PostEvent the transcript is saved to History |
| `README.md:185` "copying to the clipboard instead of typing" | lines 204-207: "insertion no longer happening — the transcript is still saved to the History tab" |
| `docs/SETUP.md:25` "`Cmd+V` and clipboard-only fallbacks" | lines 24-26: synthetic Unicode, no clipboard write/Cmd+V |
| `docs/SETUP.md:205` "polling/clipboard-only dictation" | lines 216-221: dictation runs; keyboard access only controls insertion; saved to History |
| `docs/SETUP.md:455-456` clipboard status example | lines 467-469: `method=inserted` / `Status: inserted at the cursor` |
| `docs/SETUP.md:459` `method=clipboard_only` guidance | lines 475-477: `insertion_unavailable:post_event_access_missing` / `typing_failed`, transcript in History |
| `docs/SETUP.md:474` troubleshooting row | line 491: saved to History but not inserted row |
| `docs/troubleshooting-permissions.md:33` "copied to clipboard" | line 33: "saved to history — grant Accessibility/PostEvent…"; line 37: "No clipboard fallback is involved." |
| `EchoWindowController.swift:184` "Clipboard-only output may still be available" | current lines 203/205: saved to the History tab |

The docs also describe the History tab, Copy/Clear, the store path and version, 1000-entry FIFO, full-text
preservation, no automatic clipboard interaction, unreadable-file recovery (`docs/SETUP.md` §12.2,
`README.md` §History), the changed output-test limitation (implicitly: token insertion, switch to target app), and
the removed troubleshooting rows. `AGENTS.md` names the new store/History page and records the clipboard/history
conventions. `INSTALL.md` replaces its own fallback text. `devlogs.md` and
`docs/RESEARCH_superwhisper_echo.md` retain historical clipboard descriptions; they are project history/baseline
research, not current product docs, and are outside R-013/T-010. No stale current promise remains. NIT M4-002
covers the only wording gap.

## Reviewer-owned T-007 integration

Authored only in `Tests/EchoTests/MainPageIntegrationTests.swift` (reviewer-owned file); fixture
`HistoryIntegrationFixture`/`HistoryOutputSpy` at lines 1204-1517. The chain is real: `EchoAppDelegate` +
`EchoWindowController` + `MainPageRuntime` reducer/effect runner; injected provider result; real
`DictationController`; real `TextPaster.insertAtCursor(text, dependencies:)` with injected `canPostEvents`/`type`
spies; the production `DictationDependencies.recordSeam(historyStore:)`; a real `TranscriptionHistoryStore` on a
run-owned file; terminal `.dictationUpdated`; offscreen rendered `HistoryPageView`/window. Assertions read the
real JSON file and the rendered view tree; no reducer-only simulation is used for the UC rows.

| T-007 method | Result | Key assertions |
|---|---|---|
| `testUC001DictationInsertsAndAppendsToHistoryWithoutPasteboard` | **1/0 PASS** | absent store empty state; one trimmed entry committed before insertion (file observed inside `insertAtCursor`); status `inserted at the cursor`; full-text tile/copy/count/order; zero pasteboard |
| `testUC002NoPostEventSavesHistoryAndReportsSaved` | **1/0 PASS** | real `insertAtCursor` returns `post_event_access_missing`; `type` never called; save committed before the insertion attempt; exact saved-to-history guidance; copyable tile; zero pasteboard |
| `testUC003TypingFailureSavesHistoryWithoutPasteboard` | **1/0 PASS** | real typing attempt returns `typing_failed`; entry saved and visible at type time; distinct guidance from UC-002; zero pasteboard |
| `testUC007CopyWritesExactlyOneTileThenClearEmptiesFileAndState` | **1/0 PASS** | exactly one sink write with the older tile's text; dictation after copy adds none; forced sink failure surfaced; Clear writes version-1 empty doc and empty state, disables Clear |
| `testUC006ClearThenCompletionAppearsAfter` | **1/0 PASS** | Clear empties file/state/rendered page; a later dictation (after completion) persists, projects and renders as the newest tile |
| `testUC008CorruptStoreBannerPreservesBytes` | **1/0 PASS** | banner names the run-owned path (not the production default); clear disabled; bytes unchanged before/after load and after a save failure; status reports insertion + save failure; count hidden |
| `testUC011RelaunchLoadsPersistedHistory` | **1/0 PASS** | two dictations persist newest-first; fresh runtime/store over the same directory loads identical ids/timestamps/text; Setup is the default tab; rendered order; no duplicates |
| `testUC013CombinedInsertionAndStoreFailureClaimsNeither` | **1/0 PASS** | combined status states both failures, no "saved to history"/"copied"; nothing stored; bytes preserved; zero pasteboard |

Coverage ownership is exactly the §9.1 set UC-001/002/003/006/007/008/011/013; T-007 makes no claim for
UC-004/009/010/012 (owned by T-001/T-005/T-009/T-010). Individual-run evidence:
`logs/hai-build-loop/INT-018/m4-review/t007-individual-summary.log`; suite: `g5-integration.log:52-54`.

## Gates (run by me; cwd = worktree; `ECHO_TEST_ROOT=<worktree>/logs/hai-build-loop/INT-018/m4-review/echo-test-root`)

| Gate | Exact command | Result | Evidence |
|---|---|---|---|
| G0 identity | `python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$PWD"` | rc 0; identity matched; `source_changes: []` (start and end) | `snapshot-and-authority.log:1-22` |
| G0 state | `(cd .hai && npm run validate-state -- state.yaml)` | rc 0; `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions` | `snapshot-and-authority.log:23-25` |
| G0 hashes | `shasum -a 256 .hai/state.yaml docs/transcription-history-spec.md` | state `02aacad05d…`; spec `67b2871176…`; `captured_through: seq-1482` | `snapshot-and-authority.log:26-30` |
| G0 issue | `gh -R RohanAwhad/superwhisper-clone issue view 8 --json number,title,state,milestone,labels` | #8 `OPEN`, `v1.0.0`, `enhancement`; read-only, no mutation | `g0-issue.json` |
| G1 compile | `swift build` | rc 0; `Build complete!` | `g1-build.log` |
| G2 store | `swift test --filter 'EchoTests.TranscriptionHistoryStoreTests'` | **17 executed, 0 failures** | `g2-store.log:47` |
| G2 state | `swift test --filter 'EchoTests.MainPageStateTests'` | **20 executed, 0 failures** | `g2-state.log:52` |
| G2 flow | `swift test --filter 'EchoTests.AppStoreFlowTests'` | **25 executed, 0 failures** | `g2-flow.log:62` |
| G3 paster | `swift test --filter 'EchoTests.TextPasterTests'` | **5 executed, 0 failures** | `g3-paster.log:22` |
| G3 behavior | `swift test --filter 'EchoTests.DictationControllerBehaviorTests'` | **10 executed, 0 failures** | `g3-behavior.log:32` |
| G3 feedback | `swift test --filter 'EchoTests.DictationFeedbackTests'` | **9 executed, 0 failures** | `g3-feedback.log:30` |
| G4 view | `swift test --filter 'EchoTests.MainPageViewTests'` | **20 executed, 0 failures** (640×560 layout retained) | `g4-view.log:52` |
| G4 runtime | `swift test --filter 'EchoTests.MainPageRuntimeTests'` | **20 executed, 0 failures** | `g4-runtime.log:52` |
| G5 integration | `swift test --filter 'EchoTests.MainPageIntegrationTests'` | **21 executed, 0 failures** (8 new T-007 + 13 retained) | `g5-integration.log:52-54` |
| G6 lifecycle | `swift test --filter 'EchoTests.WindowLifecycleTests'` | **11 executed, 0 failures** | `g6-lifecycle.log:34` |
| G6 config | `swift test --filter 'EchoTests.AppConfigTests'` | **13 executed, 0 failures** | `g6-config.log:38` |
| G6 provider | `swift test --filter 'EchoTests.ProviderConnectionTests'` | **16 executed, 0 failures** | `g6-provider.log:44` |
| G6 vertex | `swift test --filter 'EchoTests.VertexAuthTests'` | **11 executed, 0 failures** | `g6-vertex.log:34` |
| G6 login | `swift test --filter 'EchoTests.LaunchAtLoginTests'` | **46 executed, 0 failures** | `g6-login.log:104` |
| G6 menu | `swift test --filter 'EchoTests.EchoMainMenuTests'` | **4 executed, 0 failures** | `g6-menu.log:20` |
| G6 speech service | `swift test --filter 'EchoTests.SpeechServiceTests'` | **21 executed, 0 failures** | `g6-speech-service.log:54` |
| G6 speech playback | `swift test --filter 'EchoTests.SpeechPlaybackTests'` | **7 executed, 0 failures** | `g6-speech-playback.log:26` |
| G7 discovery | `swift test list > test-list.log; grep -c 'EchoTests\.' test-list.log` | **328** (269 baseline + 59 additive; >269) | `test-list.log`; `discovery-count.txt` |
| G7 full | `swift test` | rc 0; **328 executed, 0 failures (0 unexpected), 0 skips** | `full-test.log:741-743`; no failed/skipped case lines |
| G8 release | `swift build -c release` | rc 0; `Build complete! (8.73s)`; `Linking Echo` | `g8-release.log` |
| G9 pasteboard surface | `grep -rl 'NSPasteboard' Sources/superwhisper \| sort`; `! grep -rn 'NSPasteboard' Tests/EchoTests` | exactly `AppDelegate.swift` (Service read) and `MainPageRuntime.swift` (Copy sink); tests none; rc 0 | `g9-audit.log:1-6` |
| G9 vocabulary | `! grep -rn 'copiedToClipboard\|clipboard_only\|cmdv_fallback\|copyToClipboard\|pasteWithCommandV' Sources Tests` | no matches; rc 0 | `g9-audit.log:7-8` |
| G9 NSText/menu | `grep -rn 'NSText\.' Sources/superwhisper`; filtered and programmatic-invocation greps | only `EchoMainMenu.swift:92,97,102,107`; filtered/programmatic greps empty (rc 0) | `g9-audit.log:9-18` |
| G9 added catch | `test -z "$(git diff HEAD -U0 -- Sources/superwhisper \| grep -E '^\+[^+].*\bcatch\b')"`; same for `Tests/EchoTests`; untracked source check | all rc 0 (no added catch) | `g9-audit.log:19-25` |
| G9 baseline catch | `grep -rnE '\bcatch\b' Sources/superwhisper`; `… Tests/EchoTests` | 7 source catches at the spec baseline locations; 2 pre-existing test catches (`VertexAuthTests.swift:236,238`) | `g9-audit.log:26-38` |
| G9 scope | `git status --porcelain=v1 -uall`; `git diff HEAD --stat`; `git diff --cached --stat`; `git ls-files --others --exclude-standard` | exactly the 13 M4a paths + reviewer test; 14 files, +877/−52; staged empty; no untracked | `g9-audit.log:39-71` |
| G9 protected | `git diff HEAD --stat -- .hai docs/transcription-history-spec.md docs/speak-with-echo-spec.md spec.md Sources/superwhisper/UI/EchoMainMenu.swift Package.swift devlogs.md` | empty | `g9-audit.log:72-77` |
| G10 docs | read README/SETUP/AGENTS/troubleshooting/INSTALL against shipped behavior | PASS (no stale fallback promise; NIT M4-002) | this report §Documentation audit |
| G11 authority | validate-state + `shasum -a 256 .hai/state.yaml` | rc 0; unchanged `02aacad05d…`; no `.hai` diff | `snapshot-and-authority.log:23-30` |
| G12 disclosure | this report + integration evidence | PASS | `m4-review-final.md`, `m4-final-integration.md` |

Every filtered run executed >0 tests; no gate exited 0 with zero tests. The two G9 `!`/`test -z` checks were
recorded as exit 0, per the spec's expected-state rule.

## UC → test trace (§9.1 reconciled)

| UC | Owning suite/method(s) executed | Result |
|---|---|---|
| UC-001 | T-007 `testUC001DictationInsertsAndAppendsToHistoryWithoutPasteboard`; T-001/T-002/T-003 | PASS |
| UC-002 | T-007 `testUC002NoPostEventSavesHistoryAndReportsSaved`; T-003/T-004 | PASS |
| UC-003 | T-007 `testUC003TypingFailureSavesHistoryWithoutPasteboard`; T-002/T-003/T-004 | PASS |
| UC-004 | T-001 `testSeededFullHistoryDropsOnlyOldestEntryAtProductionCap`, `testAppendKeepsNewestFirstAndCapsAtConfiguredLimit`, `testLoadSortsByRecordedTimeAndPreservesDocumentOrderForTies` | PASS |
| UC-005 | T-001 `testLongMultilineUnicodeTextRoundTripsByteIdentical`; T-005 full-text/copy assertions | PASS |
| UC-006 | T-001 clear/corrupt-store tests; T-004 clear events; T-005 Clear control; T-006 `testClearEffectEmptiesStoreAndState`; T-007 `testUC006ClearThenCompletionAppearsAfter` | PASS |
| UC-007 | T-005 copy click; T-006 `testCopyEffectWritesExactlyTheTileTextThroughInjectedSink`; T-007 `testUC007CopyWritesExactlyOneTileThenClearEmptiesFileAndState`; T-002/T-003 zero-pasteboard ledgers | PASS |
| UC-008 | T-001 `testCorruptAndUnknownVersionStoresAreUnreadableAndNeverOverwritten`; T-005 banner; T-007 `testUC008CorruptStoreBannerPreservesBytes` | PASS |
| UC-009 | T-001 `testAppendAndClearFailClosedWhenDirectoryIsNotWritable`; T-003 `.failed`; T-004 failure status; T-007 claim-half via UC-013 | PASS |
| UC-010 | T-005 tab/setup assertions; T-009 `WindowLifecycleTests`/baseline layout; T-007 does not execute | PASS (offline) |
| UC-011 | T-001 round-trips; T-006 `testLaunchLoadsHistoryBeforeMonitoring`; T-007 `testUC011RelaunchLoadsPersistedHistory` | PASS |
| UC-012 | T-001 `testHistoryLogsExcludeTranscriptText`; T-010 source/doc audit; physical log inspection NOT RUN | PASS (offline) |
| UC-013 | T-003 combined outcome; T-004 four SD-008 combinations; T-007 `testUC013CombinedInsertionAndStoreFailureClaimsNeither` | PASS |
| UC-014 | T-009 `EchoMainMenuTests`; T-010 `NSText`/programmatic-invocation audit (G9) | PASS (offline) |

T-001..T-010 trace (concrete evidence): T-001 `TranscriptionHistoryStoreTests` 17/0; T-002 `TextPasterTests` 5/0;
T-003 `DictationControllerBehaviorTests` 10/0 + `DictationFeedbackTests` 9/0; T-004 `MainPageStateTests` 20/0 +
`AppStoreFlowTests` 25/0; T-005 `MainPageViewTests` 20/0; T-006 `MainPageRuntimeTests` 20/0; T-007 8 methods 1/0
each + suite 21/0; T-008 pure `OutputTestReportBuilder` assertions in the passing suites + source audit;
T-009 preservation suites (G6) 0 failures; T-010 docs/source audit (G9/G10) PASS. The §10.2 supersession ledger is
satisfied: all 269 baseline `func test…` names are present ("missing" set empty in
`baseline-method-names.txt`/`current-method-names.txt`), 59 additive names, no skips/sleeps added, and removed
assertion lines are only the ledgered clipboard/`DictationOutcome` re-spellings (M2 review `m2-review-r1.md:170-177`;
M3 review `m3-review-r1.md:325-360`). `MainPageIntegrationTests.testUC008UC009FailureAndOutputFallbackRemainVisibleWithoutFullSetup`
keeps its 8-row loop (5 retained + `no-post-events`/`typing-failed`/`history-failed`); its assertions became
equal-or-stronger and no other row/string changed.

## Manual verification (MV-001..MV-009)

Physical/live checks were not authorized (no install, re-sign, TCC reset, microphone, real clipboard, live
provider or next-login run). Offline-provable parts are marked PASS with evidence; physical parts are NOT RUN, not
fabricated.

| MV | Offline basis | Physical status |
|---|---|---|
| MV-001 / UC-001 | PASS — T-007 UC-001 + T-002/T-003 | **NOT RUN** — needs installed/signed app, real TCC, microphone, focus and clipboard |
| MV-002 / UC-002 | PASS — T-007 UC-002 + T-004 | **NOT RUN** — needs a real withheld PostEvent grant |
| MV-003 / UC-007 | PASS — T-007 UC-007, T-005, T-006 (injected sink; exactly one write) | **NOT RUN** — needs the real system pasteboard |
| MV-004 / UC-006/011 | PASS — T-007 UC-006/UC-011, T-001, T-006 | **NOT RUN** — needs a real app relaunch/quit and the user's real App Support dir |
| MV-005 / UC-004 | PASS — T-001 seeded 1000-entry cap test | **NOT RUN** — optional/impractical by hand |
| MV-006a / UC-008 | PASS — T-001 corrupt/unknown-version tests, T-005 banner, T-007 UC-008 | offline acceptance basis |
| MV-006b / UC-008 | covered by the same offline evidence | **NOT RUN** — no `CFFIXED_USER_HOME` app launch/install; would touch a second app identity/TCC (not authorized) |
| MV-007 / UC-010/014 | PASS — G6 `WindowLifecycleTests` 11/0, `MainPageViewTests` 20/0, `EchoMainMenuTests` 4/0; G9 menu audit | **NOT RUN** — needs real Dock/close/login/TCC/Edit-menu interaction |
| MV-008 / UC-005 | PASS — T-001 long/Unicode round-trip; T-005 full-text tile; docs audited | **NOT RUN** — needs a real long dictation and clipboard paste |
| MV-009 / UC-012 | PASS (offline) — T-001 `testHistoryLogsExcludeTranscriptText`; review log grep found no transcript text | **NOT RUN** — physical inspection of `~/logs/echo_diagnostics.log` after live dictations; no live run permitted |

No physical PASS is claimed. Residual human checks remain as listed; they do not affect the offline acceptance
basis (MV-006a) or the done gates.

## Final integrated scope audit (`c1053c5` → current tree)

- Complete changed path set: 8 source paths (2 new: `TranscriptionHistory.swift`, `UI/HistoryPageView.swift`; 6
  edited: `AppDelegate`, `AppState`, `AppStore`, `DictationController`, `MainPageRuntime`, `UI/EchoWindowController`),
  7 modified + 2 new test paths, spec + evidence artifacts, `README.md`, `docs/SETUP.md`, `AGENTS.md`,
  `docs/troubleshooting-permissions.md`, `INSTALL.md`. `Package.swift`, `EchoMainMenu.swift`,
  `RecordingHudController.swift`, `.hai`, `spec.md`, `docs/speak-with-echo-spec.md`, `UNINSTALL.md` unchanged.
- No unrelated refactor/reformat/temporary markers: added source/test lines contain no `TODO`/`FIXME`/`print`/
  `XCTSkip`/`sleep`/`usleep`/`.only`; only the pre-existing no-screen `XCTSkip` exists and did not execute.
- Test integrity: 269/269 baseline method names retained; 328 discovered; no deleted/renamed/skipped/disabled
  baseline method; removed assertion lines are only the §10.2 ledger classes (M2/M3 reviews verified the
  equal-or-stronger counts; M4a's 4 regression tests are additive and 2 view assertions were added).
- No project/commit drift: HEAD `f2d5007` and upstream the same; `git diff --cached` empty; no untracked files;
  only expected 14 modified files; `logs/` (all reviewer evidence), `.build/`, `.hai/node_modules/` are ignored.
  Source checkout `/Users/rawhad/.../superwhisper` status is clean (`0` lines).
- No live external call, install, re-sign, TCC/login mutation, release, DMG, PR, push or GitHub issue mutation. The
  only GitHub interaction was the read-only `issue view 8` (still `OPEN`, `v1.0.0`, `enhancement`).
- No builder or reviewer commit; no branch change; no stash.

## G12 disclosure package

- Spec: draft 3, reviewer r3 PASS, path/SHA above; approval handoff `docs/evidence/INT-018/spec-approved.json`
  (`SPEC_APPROVED`, SHA `3794a31f…`). The spec file's own line 3 still reads "AWAITING_INDEPENDENT_REVIEW"; the
  approval is the handoff/review artifact, as recorded at M3 (unchanged, out of scope).
- Authority: `.hai/state.yaml` SHA `02aacad05d…`, `captured_through: seq-1482`; validator rc 0; no `.hai` diff.
  The Revision-2 table (`SR-001`…`SR-014`) and Revision-3 table (`SR2-001`…`SR2-015`) are preserved in the spec
  (`docs/transcription-history-spec.md:53-90`); the handoff's `residual_warn_nits` disposes `SR3-001`…`SR3-012`
  (T-007's exact names/ownership honored; Clear disabled empty; Tests-scope added-catch check with the 2 baseline
  test catches recorded; INSTALL is the only extra docs path — see M4-003).
- Every gate's exact command, expected state, exit status and executed count is above; G9 `!`/`test -z` checks are
  recorded as exit 0.
- Supersession ledger: M2 review `logs/hai-build-loop/INT-018/m2-review-r1.md:170-177` (21 changed baseline methods
  mapped to classes 1/2/3; 27 removed/138 added assertion lines, every removal clipboard/re-spelling; per-method
  counts ≥ baseline) and M3 review `m3-review-r1.md:325-360` (name preservation, no skips/sleeps, zero removed
  view assertions). My independent check reproduces 269 baseline names present + 59 additive.
- No commit, push, release, install, TCC/login mutation, live provider call, PR or GitHub issue mutation occurred.
- Reviewer evidence: `logs/hai-build-loop/INT-018/m4-review/` (gate logs, snapshot, issue JSON, probe source/binary/
  output, summaries, method-name sets, per-file hashes) and the two reports.

## Log review (raw logs, cited)

- `logs/hai-build-loop/INT-018/m4-review/full-test.log:741-743`: 328 executed, 0 failures, 0 unexpected; no
  `Test Case ... failed` and no executed skip.
- `.../g5-integration.log:52-54`: 21 executed, 0 failures.
- `.../echo-test-root/echo-tests-448426FB-EC75-4D1B-93DE-EC6A9989BD80.log:1`: `history_load condition=readable
  count=0 cap=1000`; `:3`: `history_saved id=<uuid> chars=27 total=1` (no transcript text); `:4`:
  `text_output fixture frontmost=com.example.target post=true method=inserted`; `:18`: `post=false
  method=insertion_unavailable:post_event_access_missing reason=post_event_access_missing`; `:40`: `post=true
  method=insertion_unavailable:typing_failed reason=typing_failed`; `:82`: `history_load condition=unreadable …
  reason=decode_failed`; `:127`: combined missing-PostEvent path. All vocabulary is typed ids/counts/reasons;
  no transcript text appears in any run log (grep for every synthetic T-007 string found nothing).
- `.../probe-clear-residual.log`: `A after-late-pre-clear-terminal=[]`; `B after-clear-arrives-late=["post-clear
  save"]`; `C live-after-ambiguous-save=[]`; `C after-reload=["committed after clear"]`.
- `.../g9-audit.log:1-77`: all checks as tabulated (two `NSPasteboard` files, no test reference, no removed
  vocabulary, `NSText.` only the preserved menu, no added catch, 7 source + 2 test baseline catches, expected
  scope, protected files empty).
- No unexpected warnings/errors/unhandled rejections/failed requests in gate logs; the only compiler warnings seen
  during the first compile were the pre-existing `capture 'self' was never used` warnings in retained fixtures
  (reviewer-authored warnings were corrected before the final runs).

## Failures and retries (reviewer test authoring)

1. First G5 iteration: `testUC002…` expected `insertionAttempts == 0`, but the real `insertAtCursor` calls
   `context()` before branching on `canPostEvents`, so 1 is correct; the assertion was corrected to "the real
   insertAtCursor ran and observed the missing permission" while keeping `typedTexts.isEmpty`. Rerun: all pass.
2. First G5 iteration: `testUC007…` asserted a cleared tile view's hidden state, but `HistoryPageView.rebuildTiles`
   removes cleared views; the assertion was corrected to assert the rendered tile list is empty. Rerun: all pass.
No product/test/doc file was changed to obtain green; both corrections were to the reviewer's own new assertions.
Details: `m4-final-integration.md` §Failures and retries.

## Reviewer file-edit confirmation

I wrote only:
- `Tests/EchoTests/MainPageIntegrationTests.swift` (8 reviewer-owned T-007 methods + the private fixture/spies,
  lines 638-1517; additive only; no existing method/assertion changed), and
- evidence/report files under `logs/hai-build-loop/INT-018/` (`m4-review-final.md`, `m4-final-integration.md`,
  `m4-review/**`).

I edited **no** production source, other test, doc, spec, `.hai`, `Package.swift`, `README.md`, `AGENTS.md`,
`INSTALL.md`, `devlogs.md`, or git state. `git status --porcelain -uall` shows exactly the 13 M4a paths plus
`Tests/EchoTests/MainPageIntegrationTests.swift`; nothing staged; no untracked non-log files; HEAD remains
`f2d5007`.

## Cleanup

- T-007 fixture directories and audio files were removed by fixture cleanup; a search for T-007 transcript strings
  under the run root found none. Evidence logs/summaries/probe remain under git-ignored `logs/`.
- The temporary `/tmp/baseline-echetests` extraction was removed. No servers/processes were started or left.
- Test-root artifacts from retained suites remain under the git-ignored `logs/` run root only; nothing outside
  `logs/` was created.

## Verdict rationale

`PASS`. All M4 done gates G0-G12 pass with independently executed evidence: 328/328 tests (0 failures, 0 skips),
21/21 reviewer-owned integration tests including the eight required T-007 methods, release build, exact G9
clipboard/menu/catch/scope audits, unchanged authority, and a verified disclosure package. The approved contract
(M4a clear fix + docs) is implemented correctly for both delivery orders; the sole new residual is the disclosed
fail-closed overlap (M4-001), explicitly resolved as spec-permitted: it never resurrects cleared text, never loses
stored text, and reappears on reload, and no done gate requires live in-session reconciliation. Carried residuals
(M3-002/M3-003) are spec-consistent and regression-tested; carried NITs are optional polish. No
`CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED` remains. What remains for the human is the
physical/live MV checklist (MV-001/002/003/005/006b/007/008/009, NOT RUN for lack of authorization) and the
optional polish in M4-001/M4-002 and the carried NITs; none blocks offline acceptance.
