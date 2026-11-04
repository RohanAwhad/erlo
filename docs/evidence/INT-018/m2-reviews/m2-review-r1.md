# INT-018 M2 independent build review — round 1

**Verdict: `PASS_WITH_WARN`**

| Field | Value |
|---|---|
| Milestone | M2 — Clipboard-free dictation output + production composition |
| Round | 1 |
| Workspace | source_root `/Users/rawhad/1_Projects/personal_projects/superwhisper`; worktree_root `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history`; branch `hai/INT-018-transcription-history`; base `c1053c5b030ab2374b9b00d678b77e3730c2dbe3` |
| Session | `session-8b477f33-0abf-4948-8d48-b06deba89da4` |
| Tree reviewed | HEAD `90734d9536fdb863a364dfe0e564487c686391aa` (= upstream, accepted M1) plus **12 modified, 0 new** uncommitted M2 paths |
| Spec | `docs/transcription-history-spec.md`, draft 3, 1104 lines, SHA-256 `67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408` (recomputed) |
| Authority | `.hai/state.yaml`, SHA-256 `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`, `captured_through: seq-1482` (recomputed) |
| Workspace verification | `worktree.py verify` rc 0, identity matched, **`source_changes: []`**; source checkout clean (0 status lines; on `docs/hud-mockups`) |
| State validation | rc 0: `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions` |
| Gates | **G1 PASS; G3 PASS (5/10/9 executed, 0 failures); full suite 307/307 PASS, 0 skips; discovery 307** |
| Commit/push | none: HEAD `90734d9` = upstream; 0 ahead; nothing staged; no untracked files |

## Summary

The M2 contract is implemented as the approved spec describes and I independently reproduced the important
behaviors against the actual module. `TextPaster` no longer has a pasteboard, `Cmd+V` or clipboard-only path; a
compiled probe against the real `Echo` module shows a no-PostEvent call returns
`.notInserted(.postEventAccessMissing)` with `type` never invoked, and a typing failure returns
`.notInserted(.typingFailed)` with no fallback. `DictationController` awaits the history save before insertion
(`record` then `output` in the call ledger), carries both typed results in one terminal `.output(insertion:history:)`,
and a failed save does not abort insertion. `DictationDependencies.recordSeam(historyStore:)` trims and refuses empty
text before the store and uses the injected clock, and both `.live(transcribe:historyStore:)` and
`DictationController(transcribe:historyStore:…)` require the store; the one production construction site in
`MainPageRuntime.live()` passes the same store instance to the runtime and to `makeController`. The reducer folds an
accepted terminal `.output` into `state.history` with first-insert/duplicate-id idempotence and the `.failed`
condition/status transitions; the four SD-008 status combinations are derived exclusively from the typed values.
The output diagnostic is now the pure `OutputTestReportBuilder` plus `insertAtCursor`, with no pasteboard read.

All M2 gates pass, the full suite is green (307/307, 0 failures, 0 skips), all 269 baseline method names (and all 298
M1-start names) remain discoverable, the diff is exactly the 12 expected paths, contains no added `do`/`catch`, no
pasteboard in tests, and nothing is staged or committed. M1R2-001, M1R2-002 and M1R2-004 are fixed; M1R2-003 is
correctly untouched and remains an M3 residual.

Three non-blocking WARNs remain: a cancellation/retirement that lands during the awaited store save commits the entry
but publishes no terminal update, so the entry is not folded into `state.history` until the next `.historyLoaded`
(acceptable per R-003/§4.4, but untested); the fold-only-accepted-update guard can omit a committed entry if a late
terminal update is rejected (state is not corrupted and the store is authoritative); and the old fallback promise at
`EchoWindowController.swift:184` plus README/SETUP/troubleshooting still describes clipboard fallbacks (explicitly
M4/G10 scope, unchanged here by design). No `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED` was
established.

## Findings

### M2-001 — `WARN`: a cancellation/retirement during the awaited store save keeps the committed entry but publishes no terminal update, so `state.history` misses it until the next load

- **Category:** `WARN` (real residual; acceptable documented two-way choice, no data loss).
- **Location:** `Sources/superwhisper/DictationController.swift:438-440` (record, then `guard !isRetired, !Task.isCancelled, sessionID == transcribingSession else { return }` before insertion/publish); `Sources/superwhisper/AppStore.swift:163-168` (fold only on the accepted terminal update).
- **Evidence:** I drove the real `DictationController` from the built `Echo` module with a record seam that suspends inside `recordTranscript`, called `shutdown()` while the save was in flight, then released it: `cancel-during-save-probe/probe.log:9-12` shows `recorded=["cancel-during-save"]`, `outputs=[]`, `outcomes=["cancelled"]` (no `.output`), and only the recording/transcribing statuses. The entry is committed to the store; no terminal update exists, so the reducer never folds it. The store file is authoritative and the next `runtime.start()` `.historyLoaded` will show it.
- **Spec judgment:** consistent with §4.4/R-003. The save attempt began while the session was live and had reached the output stage; R-003 only forbids recording for sessions cancelled/retired **before** the output stage, and the transcript returned before cancellation. Suppressing insertion and the terminal update after retirement is the correct existing cancellation semantics (publishing or typing after retirement would be worse). This is therefore an acceptable two-way choice, not a spec contradiction. The consequence is a stale `HistoryProjection` for the rest of the session after a cancel/quit racing a save.
- **Impact:** no data loss; a just-saved transcript can be absent from the History tab until relaunch. No M2 gate covers this edge; the spec's own cancellation cases (cancel/retire before the output stage) are covered.
- **Correction / carry:** add one regression test for this path (record seam suspending; shutdown; assert saved-once, no output, no `.output` update) and have M3 either reconcile/load in the consumer or document reload-only visibility. **Owner: M3 (test + consumer behavior); the M2 code behavior itself may stay as-is.**

### M2-002 — `WARN`: folding only the accepted terminal update can omit a committed entry when a late terminal update is rejected; state is not corrupted

- **Category:** `WARN` (narrow race; store remains correct; reload recovers).
- **Location:** `Sources/superwhisper/AppStore.swift:163-168` (`if state.dictation.latest == update, case let .output(_, history) …`).
- **Evidence:** `reducer-probe/probe.log` against the real module: an accepted terminal folds `["committed"]`; a duplicate replay stays `["committed"]` (id dedupe); after a newer accepted update (`sequence=3`), a late terminal carrying a committed `saved` entry is rejected and `entries` stay `["committed"]` (the second committed entry is omitted), while a stale-generation `.failed(.unreadableExistingFile)` leaves `condition=readable` and `statusText=nil`. The reducer never partially applies or corrupts state.
- **Spec judgment:** T-004/SD-008 require the fold for `.dictationUpdated`; the accepted-only guard is a defensible safety choice (it prevents a stale terminal from re-adding an entry after a user Clear). It does not violate a stated requirement; it does create a UI/store divergence in a rare delivery-order case.
- **Impact:** a saved tile may be missing from `state.history` until the next launch; the file/next load is correct.
- **Correction / carry:** consider folding `.saved` by entry id even when the update is rejected by the sequence/session guard (the store success is the authority) or reloading history after retirement; add a negative reducer test asserting both "no corruption" and "no silent omission". **Owner: M3 (consumer/projection); M2 fold tests pass as specified.**

### M2-003 — `WARN`: the removed clipboard-fallback promise still appears in the setup UI and docs; M4/G10 owns it

- **Category:** `WARN` (explicitly deferred to M4 by the approved milestone chunking; no M2 UI/doc change was expected).
- **Location:** `Sources/superwhisper/UI/EchoWindowController.swift:184` ("Clipboard-only output may still be available."); `README.md:15,45,185`; `docs/SETUP.md:25,205,455-456,459,474`; `docs/troubleshooting-permissions.md:33`.
- **Evidence:** the strings are unchanged (`sed` output in this review's command log); `git diff HEAD --name-only -- Sources/superwhisper/UI` is empty; the spec assigns removal of exactly these strings to G10/T-010 (M4).
- **Impact:** between M2 and M4 the setup page and docs still advertise a fallback that no longer exists, which is a misleading (not a behavioral) inconsistency. M2's G1/G3 gates do not cover docs/UI.
- **Correction / carry:** remove/rewrite these strings in M4's G10/T-010 pass. **Owner: M4.**

### M2-004 — `NIT`: no test covers the mid-save cancellation edge or the rejected-late-terminal fold omission

- **Category:** `NIT` (test completeness; neither case is required by T-002/T-003/T-004).
- **Location:** `Tests/EchoTests/DictationControllerBehaviorTests.swift` (no suspending-record/shutdown case); `Tests/EchoTests/MainPageStateTests.swift`/`AppStoreFlowTests.swift` (no rejected-terminal fold case).
- **Evidence:** the new tests cover retire-before-key-up (`DictationControllerBehaviorTests.swift:261`), shutdown during transcribe (`DictationFeedbackTests.swift` "shutdown suppresses inflight"), and accepted-update folds; the probes above show the two uncovered consequences.
- **Correction:** fold the regression tests into M3 or a small M2 follow-up. **Owner: M3.**

### M2-005 — `NIT`: additive no-record assertions were added inside eight baseline methods instead of as new methods

- **Category:** `NIT` (no weakening; SD-015's "genuinely new coverage is added only as new methods/new suites" is a preference, and all 269 names remain).
- **Location:** `DictationControllerBehaviorTests.swift:24,100,133`, `DictationFeedbackTests.swift:64,86,198,229`, `MainPageRuntimeTests.swift:27`; `MainPageViewTests.swift:514` is the declared fixture-only literal.
- **Evidence:** `test-preservation.log` shows zero missing baseline/M1-start names, 307 discovered, and every changed method's `XCTAssert` count is ≥ baseline (e.g. 5→9, 2→7, 20→23, 5→10, 8→12). The eight additive edits only insert `recordedTexts.isEmpty`/no-record assertions; the ninth changed method (`testReadyHintIsNonActionable`) is the §10.2-declared fixture-only literal and keeps its 16 assertions.
- **Correction:** no action required at M2; keep new coverage as new methods in M3/M4 where practical. **Owner: none (record only).**

### M2-006 — `NIT`: T-006's store-less-init compile/source audit is not implemented as a test

- **Category:** `NIT` (verified by inspection; T-006/G4 is an M3 gate).
- **Location:** `Sources/superwhisper/DictationController.swift:261-279,320-335`; `Sources/superwhisper/MainPageRuntime.swift:493-494`.
- **Evidence:** `grep -rn 'DictationController('` shows the only production construction is the store-backed one in `MainPageRuntime.live()`; `.live` has no store-less overload and `DictationDependencies` has a non-optional `recordTranscript`. `MainPageRuntimeTests.testProductionRecordSeamCommitsToRealStoreAndRejectsEmptyText` proves the seam is not a no-op, but no test asserts the *absence* of a store-less init at the source level.
- **Correction:** add the source/compile-shape audit in the M3/T-006 pass if the spec expects it. **Owner: M3.**

### M2-007 — `NIT`: the seam's defensive empty-text rejection still reports the spec-fixed `.writeFailed` (carried M1R2-001)

- **Category:** `NIT` (documented, tested, no behavioral impact; SR3-010 forbids a new failure case).
- **Location:** `Sources/superwhisper/DictationController.swift:248-259`; test `Tests/EchoTests/MainPageRuntimeTests.swift:298-317`.
- **Evidence:** the seam logs `history_record_rejected reason=empty_text` and returns `.failure(.writeFailed)`; the controller never offers empty text (the empty-transcript branch returns earlier), and the test asserts the store is unchanged.
- **Correction:** none; keep the log/reason and the precondition note. **Owner: none (record only).**

No other findings. No `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED`, or `HAI_CHANGE_REQUESTED`.

## Diff integrity and scope

`git status --porcelain=v1` shows exactly the 12 expected paths and nothing else:

| Status | Path |
|---|---|
| `M` | `Sources/superwhisper/AppState.swift` |
| `M` | `Sources/superwhisper/AppStore.swift` |
| `M` | `Sources/superwhisper/DictationController.swift` |
| `M` | `Sources/superwhisper/MainPageRuntime.swift` |
| `M` | `Tests/EchoTests/AppStoreFlowTests.swift` |
| `M` | `Tests/EchoTests/DictationControllerBehaviorTests.swift` |
| `M` | `Tests/EchoTests/DictationFeedbackTests.swift` |
| `M` | `Tests/EchoTests/MainPageIntegrationTests.swift` |
| `M` | `Tests/EchoTests/MainPageRuntimeTests.swift` |
| `M` | `Tests/EchoTests/MainPageStateTests.swift` |
| `M` | `Tests/EchoTests/MainPageViewTests.swift` |
| `M` | `Tests/EchoTests/TextPasterTests.swift` |

- `git diff HEAD --stat`: 12 files, 656 insertions(+), 172 deletions(-). `git diff --cached --stat`: empty. `git ls-files --others --exclude-standard`: empty. `git diff HEAD --check`: rc 0.
- **No** UI change (`EchoWindowController.swift`, `EchoMainMenu.swift`, `HistoryPageView.swift` absent), **no** spec/`.hai`/README/SETUP/AGENTS/devlogs/Package change. `EchoWindowController.swift:184` is unchanged, as M3/M4 scope requires.
- M1's `TranscriptionHistory.swift` is unchanged: `586fadca476356989aac0d82bf55215ee9b603c73df1e1e43a37c97d8464a3a2` equals `git show 90734d9:…` and the M1 r2 record (`m1-review-r2.md:170`).
- Nothing staged; HEAD `90734d9` equals `@{u}`; `git rev-list --count '@{u}..HEAD'` = 0. Source checkout `git status --porcelain` is empty on `docs/hud-mockups`.

## Clipboard-free output (R-008/SD-007)

- `TextPaster` has no pasteboard, `Cmd+V`, `clipboardOnly`, `copy`, or `commandV`: `grep` finds no `copiedToClipboard|clipboard_only|cmdv_fallback|copyToClipboard|pasteWithCommandV` in `Sources` or `Tests` (rc 1, negated expected rc 0); `vKeyCode`/`pasteWithCommandV` are gone; the only `NSText.` hits are the four preserved `EchoMainMenu.swift` selectors, and there is no `perform(#selector(NSText.…))`, `NSApp.sendAction`, `sendAction(` or `performActionForItem` anywhere in `Sources/superwhisper`.
- `grep -rl 'NSPasteboard' Sources/superwhisper` returns exactly `AppDelegate.swift` (pre-existing Service read, `:116`) and `MainPageRuntime.swift` (history Copy sink, `:513`); `grep NSPasteboard Tests/EchoTests` is empty.
- `insertAtCursor` logs `text_output <context> post=… method=…` plus ` reason=…` for a typed failure, so the old clipboard field is gone and the required fields remain (`DictationController.swift:105-118`).
- **Independent compiled probe** (`textpaster-probe/probe.swift`, linked against the actual built `Echo` module): no PostEvent → `notInserted(Echo.TextInsertionFailure.postEventAccessMissing)`, `logValue=insertion_unavailable:post_event_access_missing`, `typeCalls=0`; `Dependencies` Mirror labels are exactly `["canPostEvents","context","type"]`; PostEvent+typing success → `.inserted` with one type call; typing failure → `notInserted(.typingFailed)` with no fallback. `textpaster-probe/probe.log:1-8`.
- Zero pasteboard interaction is structural: the file contains no pasteboard API, the injected `Dependencies` has no clipboard member, and the built module was exercised without any pasteboard call.

## Record-before-insert and typed outcome (R-003/R-007/R-010/SD-006/SD-008)

- Pipeline order: `let history = await recordHistory(text)` at `DictationController.swift:438`, the retirement/cancellation guard at `:439`, then `dependencies.outputText(text)` and one terminal `outcome = .output(insertion: insertion, history: history)` at `:441-442`; the `.failure` save path never aborts insertion. `recordHistory` (`:478-485`) maps the typed store result to `.saved`/`.failed` and passes `dependencies.now()`.
- Exactly once per live terminal dictation: the call is inside the non-empty-success branch only; short hold/missing audio/empty/failed transcription/start failure/shutdown-before-output all return before it. Tests: `DictationControllerBehaviorTests.swift:24,100,133,261-280` (short/failed/empty/retired), `DictationFeedbackTests.swift:64,86,198,229` (start/short/missing/shutdown), `MainPageRuntimeTests.swift:27` (cancelled consumer). The tests assert `recordedTexts` is empty on every non-recording path.
- Failed save does not abort insertion: `DictationControllerBehaviorTests.swift:191-224` asserts `events == ["record", "output"]`, the inserted outcome, and no "saved" claim.
- One terminal update carries both typed results: `.output(insertion:history:)` at `DictationController.swift:167`; asserted at `DictationControllerBehaviorTests.swift:68-78,166-190,226-259` and `DictationFeedbackTests.swift:33-46`.
- Seam contract (M1R2-001): `recordSeam` trims and guards empty before `historyStore.append`, logs only `reason=empty_text`, and passes the injected date (`DictationController.swift:248-259`); `MainPageRuntimeTests.swift:298-317` proves it commits to a real run-owned store and rejects whitespace-only text without changing the store. The controller's record-before-output tests assert the injected clock date (`DictationControllerBehaviorTests.swift:64-66`).
- Production composition (SD-016): `DictationDependencies.live(transcribe:historyStore:)` requires the store (`:261-279`); `DictationController(transcribe:historyStore:…)` requires it (`:320-335`); `MainPageRuntime.live()` constructs exactly one store (`MainPageRuntime.swift:456`), captures the same instance in `makeController` (`:493-494`) and stores it in `MainPageDependencies` (`:511`). `grep` confirms the only production controller construction is that store-backed one; there is no store-less overload or no-op default.
- The disclosed mid-save cancellation choice is discussed as M2-001: I reproduced it with the real controller (`cancel-during-save-probe/probe.log:9-12`); it keeps the committed entry, suppresses insertion/output, and publishes only the existing `.cancelled` update. Consistent with §4.4/R-003 (the session was live when it reached the output stage; the prohibition covers only sessions cancelled/retired *before* the output stage) and it avoids publishing/inserting after cancellation.

## Status derivation (SD-008/UC-013)

`AppState.swift:58-94` derives all four combinations from the typed values, with no string parsing anywhere in `AppState`/`AppStore`/`SetupState`/`DictationController` (`grep` for `.contains(`/`hasPrefix(`/`split(`/`range(of:)` returns nothing):

| Combination | Message | Required content |
|---|---|---|
| inserted + saved | `inserted at the cursor` | insertion reported |
| inserted + failed | `inserted at the cursor, but the history save failed — the history file is unreadable / the history file could not be written` | insertion + named save failure, no saved claim |
| not-inserted + saved (PostEvent) | `saved to history — grant Accessibility/PostEvent access to insert at the cursor` | saved + reason/guidance, no "copied" |
| not-inserted + saved (typing) | `saved to history — couldn't type at the cursor; check the target app accepts text input` | saved + distinct typing guidance |
| not-inserted + failed | `couldn't insert (<reason>) and the history save failed — <failure>; check the history file and log` | both facts, neither "saved to history" nor "copied" |

Tests: `MainPageStateTests.swift:345-390` asserts every combination and the five-way distinctness; `AppStoreFlowTests.swift:318-348` asserts the accepted-update fold, duplicate-id idempotence, `.writeFailed` keeps entries + status, and `.unreadableExistingFile` flips the condition; `DictationControllerBehaviorTests.swift:191-259` asserts the controller-side messages and the no-"saved"/no-"copied" claims. No clipboard-derived branch or property remains (`OutputMethod`, `copiedToClipboard`, `clipboardOnly` are gone); the only remaining "Copied to clipboard" string is the explicit per-tile Copy status (`TranscriptionHistory.swift:100-101`), which R-009 permits.

## Reducer fold (M1R2-002)

`AppStore.swift:163-168` now sends the accepted `.dictationUpdated` through `state.dictation.accept(update)`, then folds `case .output(_, history)` into `state.history.record(history)` only when `state.dictation.latest == update`. `HistoryProjection.record` (M1, `TranscriptionHistory.swift:64-73`) inserts newest-first, ignores duplicate ids, flips `.unreadable`/sets status on `.failed`, and performs no I/O. `AppStoreFlowTests.swift:318-348` covers `.dictationUpdated` first-insert/dedupe/`.failed` and asserts `[]` effects; `MainPageStateTests.swift:298-343` drives the same transitions through `AppReducer.reduce`. A rejected/late update cannot corrupt state: my `reducer-probe` shows duplicate replay idempotent, late terminal omitted rather than misfolded, and a stale-generation `.failed` leaves the projection untouched (`reducer-probe/probe.log:1-4`). The omission consequence is recorded as M2-002.

## Output diagnostic (SD-013)

`MainPageRuntime.swift:17-41` is a pure `OutputTestReportBuilder.make(token:frontmost:permissions:result:)`: it emits `OUTPUT TEST token=…`, the frontmost/permission fields, `INFO method=<result.logValue>`, reason-specific TIP lines, and `TIP verify the token appeared at the cursor in the target app`. It has no clipboard field, no clipboard line and no pasteboard access. `liveOutputTest` (`:565-572`) calls `TextPaster.insertAtCursor(token)` and reads no pasteboard; the token is only typed through the no-clipboard path. `MainPageRuntimeTests.swift:369-393` asserts both `.inserted` and `.notInserted(.postEventAccessMissing)` reports contain the token/frontmost/ax/post/listen values and the visual-verify guidance and contain neither "clipboard" nor "pasteboard"; `grep -rniE 'clipboard_matches|INFO clipboard|clipboard check|verify.*clipboard' Sources Tests` returns nothing. The diagnostic is explicit-only (`AppEffect.executeOutputTest`); no test runs the live composition (tests inject the fixture `outputTest`), which is the spec's requirement.

## Test integrity and supersession ledger

- Baseline `c1053c5`: **269** method names; M1 start `90734d9`: **298**; current: **307**; discovery `swift test list | grep -c 'EchoTests\.'`: **307**. `comm` shows **0** baseline names missing and **0** M1-start names missing; the 9 additions are `testGivenDictationUpdatedWhenSentThenHistoryOutcomeFoldsWithoutEffects`, `testGivenHistoryStoreFailureWhenKeyUpThenInsertionStillAttempted`, `testGivenCombinedInsertionAndHistoryFailureWhenKeyUpThenBothFactsAreReported`, `testGivenRetiredControllerWhenKeyUpThenNoHistoryRecordOrOutput`, `testLaunchLoadsHistoryBeforeMonitoring`, `testOutputTestReportBuilderDescribesTypedInsertionWithoutClipboardVerification`, `testProductionRecordSeamCommitsToRealStoreAndRejectsEmptyText`, `testRuntimeDictationSavesThroughProductionRecordSeam`, `testDictationStatusCoversEveryTypedInsertionAndHistoryCombination`.
- No baseline method was deleted, renamed, skipped, disabled or moved; no `XCTSkip`/`XCTExpectFailure`/`sleep(` was added. The full log contains zero "skipped" lines.
- The 21 changed existing methods map to the §10.2 ledger: 5 `TextPasterTests` class-1 rewrites; `DictationControllerBehaviorTests.testGivenClipboardOnlyOutputWhenKeyUpThenExplainAccessibilityFallback` class 1; `DictationFeedbackTests.testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle` class 1; `MainPageViewTests.testTypedRuntimeOutcomeDoesNotReplaceSetupOrLoseClipboardFailureDistinction` class 1; `MainPageIntegrationTests.testUC008UC009FailureAndOutputFallbackRemainVisibleWithoutFullSetup` class 1; `testSuccessfulSessionPublishesTypedOrderedImmutableSnapshots` and `testActualTwoSessionUpdatesSurviveEveryDeliveryPermutationIncludingDelayedTerminal` class 2; `testGivenValidHoldWhenKeyUpThenTranscribeOutputAndReady` class 3; the rest are additive no-record assertions or the declared `testReadyHintIsNonActionable` fixture literal (M2-005).
- **Premise validity of the two disclosed class-1 rewrites:** `MainPageViewTests` baseline asserted clipboard-only/copy-failure status strings and `MainPageIntegrationTests` had `clipboard`/`copy-failed`/`command-v` rows — exactly what `DEC-066` ("remove every automatic clipboard interaction") and `DEC-068` ("history replaces the permission-missing clipboard-only fallback") invalidate. Both retain their scenario structure (phase matrix + no-page-replacement identity; the same eight-row loop with the `start`/`short`/`missing`/`empty`/`api` rows and expected strings) and are stronger: `XCTAssert` count 5→10 and 8→12, with new history-save/no-saved/zero-pasteboard assertions. Not convenient weakenings.
- Class-3 status text: baseline `"Status: transcription copied; output via unicode"` became `"Status: inserted at the cursor"`, exactly as the ledger records; `"Status: ready - hold right option"` and the recording/transcribing statuses are unchanged.
- No unledgered assertion weakening: 27 assertion lines were removed, 138 added; all removals are clipboard/`DictationOutcome` re-spellings or the replaced integration rows. Every changed method's `XCTAssert` count is ≥ baseline (`test-preservation.log`).
- No reviewer-owned T-007 methods exist yet: the seven §10.1 names (`testUC001DictationInsertsAndAppendsToHistoryWithoutPasteboard`, `testUC002NoPostEventSavesHistoryAndReportsSaved`, `testUC003TypingFailureSavesHistoryWithoutPasteboard`, `testUC006ClearThenCompletionAppearsAfter`, `testUC008CorruptStoreBannerPreservesBytes`, `testUC011RelaunchLoadsPersistedHistory`, `testUC013CombinedInsertionAndStoreFailureClaimsNeither`) return no matches; the builder did not author T-007 or the M3 T-005 additions.

## Test safety / offline behavior

- All test logs and fixture stores are under the run-owned `ECHO_TEST_ROOT=$PWD/logs/hai-build-loop/INT-018/m2-review-r1/echo-test-root`; `MainPageFixture` uses `TestPaths.makeDirectory()` and `TranscriptionHistoryStore.url(alongside: configURL)` (`MainPageRuntimeTests.swift:417-441`). `~/Library/Application Support/Echo/transcription-history.json` does not exist after the run.
- No `NSPasteboard`, `CGPreflight*`, `AXIsProcessTrusted`, `AVAudioRecorder`, `SMAppService`, `launchctl`, network provider call, `sleep`/`usleep`, `ProcessInfo`/`getenv`/`#if DEBUG` bypass in the changed tests or added source lines (`test-safety.log`; only pre-existing synthetic URLs and the pre-existing `XCTSkip` in an unrelated line remain). The only clipboard writes are the injected `copyTextToPasteboard` spies (`MainPageRuntimeTests.swift:505`, `MainPageIntegrationTests.swift:702`).
- Record-before-insert ordering, no-PostEvent/typing-failed typed results with zero clipboard call ledgers, and the store-failure path are all asserted as listed above.

## M1 review r2 findings — resolution

| Finding | Status | Evidence |
|---|---|---|
| M1R2-001 — seam must trim/guard empty and use the injected clock | **FIXED** | `DictationController.swift:248-259`; `MainPageRuntimeTests.swift:298-317`; `DictationControllerBehaviorTests.swift:64-66`; probe shows `.failure(.writeFailed)` with no store change |
| M1R2-002 — `.dictationUpdated` `.saved`/`.failed` fold | **FIXED** | `AppStore.swift:163-168`; `AppStoreFlowTests.swift:318-348`; `MainPageStateTests.swift:298-343` |
| M1R2-003 — copy effect writes before resolving the entry; duplicate-text/no-completion | **Correctly left to M3** | `MainPageRuntime.swift:354-359` is byte-for-byte the M1 shape (compare `git show 90734d9:…:320-331`); no M2 change; M3 owns it |
| M1R2-004 — load-before-first-render ordering test | **FIXED** | `MainPageRuntimeTests.testLaunchLoadsHistoryBeforeMonitoring` (`:319-344`) asserts the first render already has the entry/fileURL and `monitorsAtFirstRender == 0` |

## Gates (run by me; cwd = worktree, `ECHO_TEST_ROOT=$PWD/logs/hai-build-loop/INT-018/m2-review-r1/echo-test-root`)

| Gate | Command | Result | Evidence |
|---|---|---|---|
| G1 | `swift build` | rc 0; `Build complete! (0.18s)` | `g1-build.log` |
| G3 | `swift test --filter 'EchoTests.TextPasterTests'` | rc 0; **5 executed, 0 failures** | `g2-TextPasterTests.log` |
| G3 | `swift test --filter 'EchoTests.DictationControllerBehaviorTests'` | rc 0; **10 executed, 0 failures** | `g2-DictationControllerBehaviorTests.log` |
| G3 | `swift test --filter 'EchoTests.DictationFeedbackTests'` | rc 0; **9 executed, 0 failures** | `g2-DictationFeedbackTests.log` |
| G2 | `swift test --filter 'EchoTests.MainPageStateTests'` | rc 0; **20 executed, 0 failures** | `g2-MainPageStateTests.log` |
| G2 | `swift test --filter 'EchoTests.AppStoreFlowTests'` | rc 0; **22 executed, 0 failures** | `g2-AppStoreFlowTests.log` |
| G4 | `swift test --filter 'EchoTests.MainPageRuntimeTests'` | rc 0; **14 executed, 0 failures** | `g2-MainPageRuntimeTests.log` |
| G4 | `swift test --filter 'EchoTests.MainPageViewTests'` | rc 0; **16 executed, 0 failures** | `g2-MainPageViewTests.log` |
| G5 regression only | `swift test --filter 'EchoTests.MainPageIntegrationTests'` | rc 0; **13 executed, 0 failures** (pre-existing M1 integration tests; T-007 is M4 reviewer-owned and was not authored/executed) | `g2-MainPageIntegrationTests.log` |
| G7 discovery | `swift test list \| grep -c 'EchoTests\.'` | **307** (baseline 269; M1 298; +9) | `discovery-count.txt`, `test-list.log` |
| G7 full | `swift test` | rc 0; **307 executed, 0 failures, 0 skips**; `Test Suite 'All tests' passed` | `full-test.log` |
| G9 catch (Sources) | `git diff HEAD -U0 -- Sources/superwhisper \| grep -E '^\+[^+].*\bcatch\b'` | no matches; exactly the 7 pre-existing catches remain (`Transcriber.swift:376`; `SpeechService.swift:123,138,239,254`; `GeminiTranscriber.swift:73,88`) | `g9-audit.log` |
| G9 catch (Tests) | same over `Tests/EchoTests` | no matches (SR3-003 requirement covered) | `g9-audit.log` |
| Workspace | `worktree.py verify` | identity matched, `source_changes: []` | `workspace-authority-scope.log` |
| Authority | `(cd .hai && npm run validate-state -- state.yaml)`; `shasum -a 256` | rc 0; SHA unchanged `02aacad05d…`, `seq-1482` | `workspace-authority-scope.log` |
| Spec | `shasum -a 256 docs/transcription-history-spec.md` | unchanged `67b2871176…` | `workspace-authority-scope.log` |
| Scope | `git status --porcelain`; `git diff HEAD --stat/--check`; `git diff --cached`; `git ls-files --others` | 12 expected files; 656/172; `--check` rc 0; nothing staged/untracked | `workspace-authority-scope.log` |
| Commit | `git rev-parse HEAD '@{u}'`; `git rev-list --count '@{u}..HEAD'` | `90734d9…` = upstream; 0 ahead | `workspace-authority-scope.log` |
| Source checkout | `git -C <source_root> status --porcelain`; branch | empty; on `docs/hud-mockups` | `workspace-authority-scope.log` |

The builder's logs under `logs/hai-build-loop/INT-018/m2-builder/` agree with every count above (5/10/9, 20/22/14/16/13, discovery 307, full 307/0/0); they were not used as evidence beyond comparison.

## Spec trace coverage for M2 (G1/G3 and M2 scope)

| Requirement / contract | Verdict | Evidence |
|---|---|---|
| R-008 / SD-007: no automatic pasteboard interaction, no `Cmd+V`, no clipboard-only | **PASS** | `DictationController.swift:58-118`; G9 grep; compiled `textpaster-probe` |
| R-007 / DEC-068: insertion unavailable → offered to history, user told saved there, no clipboard fallback | **PASS** | `DictationController.swift:438-445`; `AppState.swift:65-68`; controller/integration tests |
| R-003 / SD-006: record once for live non-empty trimmed terminal, before insertion, clock-injected | **PASS** | `DictationController.swift:427-445,478-485`; behavior/feedback tests; probe |
| R-010 / SD-008: typed history result, no saved claim on failure, insertion still attempted | **PASS** | `DictationController.swift:438-442`; `DictationControllerBehaviorTests.swift:191-259`; `MainPageStateTests.swift:345-390` |
| §4.4: no record for empty/failed/short/missing/start-failure; no record/output for retired-before-output | **PASS** | controller/feedback tests with `recordedTexts` assertions |
| SD-016 / §3.2 / §6: `recordSeam`, store-required `.live` and controller init, same store in `mainController` | **PASS** | `DictationController.swift:248-279,320-335`; `MainPageRuntime.swift:456,493-494,511`; `MainPageRuntimeTests.swift:298-317` |
| T-002: five baseline `TextPaster` methods retained, typed outcomes, zero clipboard call ledger | **PASS** | `TextPasterTests.swift:6-64`; G3 5/5 |
| T-003: ordering/outcome/store-failure/combined/retire paths | **PASS** (with M2-001 edge) | `DictationControllerBehaviorTests.swift:38-280`; `DictationFeedbackTests.swift:93-137`; G3 10/9 |
| T-004 (M2 half): fold on `.dictationUpdated`, duplicate id, failures, four combinations | **PASS** (with M2-002 edge) | `AppStoreFlowTests.swift:318-348`; `MainPageStateTests.swift:298-390`; G2 20/22 |
| T-008: pure builder, typed method, visual-verify guidance, no clipboard text | **PASS** | `MainPageRuntime.swift:17-41,565-572`; `MainPageRuntimeTests.swift:369-393` |
| §10.2 ledger / SD-015: retain all 269 names, no unledgered weakening, class-1/2/3 only | **PASS** | `test-preservation.log`; name/assert-count comparison; G7 307/307 |
| §12 G1 / G3 | **PASS** | table above |
| G2/G4/G5/G6/G8/G9/G10/G11/G12 | M2 runs G2/G4 regressions and G9 audits; G5/G6/G8/G10/G12 are M4 by the approved chunking; no release build or docs touch in M2 | `workspace-authority-scope.log`; `g9-audit.log` |

## Why `PASS_WITH_WARN` (M2 done-gate justification)

The M2 done-gates are G1 (`swift build`) and G3 (the three clipboard-free output suites); both pass with nonzero
executed counts, and the full 307-test suite is green with no skips. The approved M2 scope (typed `TextPaster`
result, record seam and typed `DictationOutcome`, store-required production composition, runtime composition and
pasteboard-free diagnostic, rewritten tests/fixtures) is present and traceably tested. The three WARNs are not M2
contract failures: M2-001 and M2-002 are narrow projection/consumer consequences outside G3 (M3 owns the consumers;
no data loss and the store is authoritative), and M2-003 is the deliberately deferred M4/G10 docs/UI cleanup. They are
recorded with owners and corrections so they cannot be lost. No blocker-level defect was established.

## Commands run (exact; cwd = worktree unless noted)

```bash
python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$PWD"
(cd .hai && npm run validate-state -- state.yaml)
shasum -a 256 .hai/state.yaml docs/transcription-history-spec.md
git status --porcelain=v1; git diff HEAD --stat; git diff HEAD --check
git diff --cached --stat; git ls-files --others --exclude-standard
git rev-parse HEAD '@{u}'; git rev-list --count '@{u}..HEAD'
git -C /Users/rawhad/1_Projects/personal_projects/superwhisper status --porcelain
git show 90734d9:Sources/superwhisper/TranscriptionHistory.swift | shasum -a 256
git diff HEAD -U0 -- Sources/superwhisper | grep -E '^\+[^+].*\bcatch\b'
git diff HEAD -U0 -- Tests/EchoTests | grep -E '^\+[^+].*\bcatch\b'
grep -rn 'NSPasteboard' Sources/superwhisper; grep -rn 'NSPasteboard' Tests/EchoTests
grep -rnE 'copiedToClipboard|clipboard_only|cmdv_fallback|copyToClipboard|pasteWithCommandV' Sources Tests
grep -rn 'NSText\.' Sources/superwhisper
grep -rnE 'perform\(#selector\(NSText\.|NSApp\.sendAction|sendAction\(|performActionForItem' Sources/superwhisper
grep -rnE '\bcatch\b' Sources/superwhisper
grep -nE 'sleep|usleep|NSPasteboard|CGPreflight|AXIsProcessTrusted|AVAudioRecorder|SMAppService|launchctl|URLSession|ProcessInfo|getenv|#if DEBUG|XCTSkip|XCTExpectFailure' Tests/EchoTests/{TextPasterTests,DictationControllerBehaviorTests,DictationFeedbackTests,MainPageStateTests,AppStoreFlowTests,MainPageRuntimeTests,MainPageViewTests,MainPageIntegrationTests}.swift

export ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-018/m2-review-r1/echo-test-root"
swift build
swift test --filter 'EchoTests.TextPasterTests'
swift test --filter 'EchoTests.DictationControllerBehaviorTests'
swift test --filter 'EchoTests.DictationFeedbackTests'
swift test --filter 'EchoTests.MainPageStateTests'
swift test --filter 'EchoTests.AppStoreFlowTests'
swift test --filter 'EchoTests.MainPageRuntimeTests'
swift test --filter 'EchoTests.MainPageViewTests'
swift test --filter 'EchoTests.MainPageIntegrationTests'
swift test list > logs/hai-build-loop/INT-018/m2-review-r1/test-list.log
swift test list | grep -c 'EchoTests\.'
swift test

# Baseline/M1/current method-name comparison (git show c1053c5 / 90734d9 / working tree)
# Supersession/assert-count extraction scripts under logs/.../m2-review-r1/{count-asserts2.py,changed-methods2.py,show-method-diff.py}
# Independent compiled probes linked against the built Echo module (no real pasteboard touched):
swiftc -o .../textpaster-probe/probe .../textpaster-probe/probe.swift -I .build/arm64-apple-macosx/debug/Modules $(ls .build/arm64-apple-macosx/debug/Echo.build/*.o | grep -v AppDelegate.swift.o)
.../textpaster-probe/probe
.../reducer-probe/probe
.../cancel-during-save-probe/probe
```

## Evidence index

| Artifact | Purpose |
|---|---|
| `m2-review-r1.md` (this file) | verdict, findings, trace, gate evidence |
| `m2-review-r1/workspace-authority-scope.log` | worktree identity, state/spec hashes, validator, `seq-1482`, source checkout, HEAD/upstream, 12-path scope, `--check` |
| `m2-review-r1/g1-build.log` | G1 |
| `m2-review-r1/g2-*.log` | per-suite executed/failure counts |
| `m2-review-r1/full-test.log` | 307/307, 0 failures, 0 skips |
| `m2-review-r1/discovery-count.txt`, `test-list.log` | discovery 307, baseline names present |
| `m2-review-r1/test-preservation.log`, `baseline-methods-269.txt`, `m1-start-methods.txt`, `current-methods.txt`, `changed-existing-methods.txt`, `assert-counts.txt` | name retention, changed-method ledger mapping, before/after assertion counts |
| `m2-review-r1/g9-audit.log` | pasteboard surface, forbidden vocabulary, `NSText`/menu, added-catch audits, 7 baseline catches |
| `m2-review-r1/test-safety.log` | offline/no-sleep/no-bypass audit, run-owned store paths |
| `m2-review-r1/textpaster-probe/probe.swift`, `probe.log` | independent compiled probe: typed no-PostEvent/typing-failure, no fallback, dependency-label absence |
| `m2-review-r1/reducer-probe/probe.swift`, `probe.log` | accepted/duplicate/late/rejected fold behavior |
| `m2-review-r1/cancel-during-save-probe/probe.swift`, `probe.log` | mid-save cancellation: saved once, no output, `.cancelled` only |
| `m2-review-r1/echo-test-root/` | run-owned test fixtures/logs (git-ignored) |

## Reviewer file-edit confirmation

I edited **no** product source, test, spec, `.hai`, README, SETUP, AGENTS, devlogs, package, UI, `DictationController`
or `TextPaster` file. The only writes were reviewer-owned report/evidence artifacts under
`logs/hai-build-loop/INT-018/m2-review-r1/` and this report. `git status --porcelain` after all work remains exactly
the 12 reviewed M2 paths; `logs/` is git-ignored. The three compiled probes were built and run from that evidence
directory and did not touch the real pasteboard.
