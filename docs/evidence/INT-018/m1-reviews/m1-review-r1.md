# INT-018 M1 independent build review — transcription history store/state contracts

**Verdict: `FAIL`**

| Field | Value |
|---|---|
| Milestone | M1 — Transcription history store + state/reducer contracts |
| Workspace | source_root `/Users/rawhad/1_Projects/personal_projects/superwhisper`; worktree_root `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history`; branch `hai/INT-018-transcription-history`; base `c1053c5b030ab2374b9b00d678b77e3730c2dbe3` |
| Session | `session-8b477f33-0abf-4948-8d48-b06deba89da4` |
| Tree reviewed | HEAD `8c4b1a73ec2a25cf8b15ccb511a7ef45b5e033a5` plus the 7 modified + 2 new uncommitted M1 paths |
| Spec | `docs/transcription-history-spec.md`, draft 3, 1104 lines, SHA-256 `67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408` |
| Authority | `.hai/state.yaml`, SHA-256 `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`, `captured_through: seq-1482` |
| Workspace verification | `worktree.py verify` rc 0, identity matched, **`source_changes: []`** |
| State validation | rc 0: `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions` |
| Gates | **G1 PASS, G2 PASS; full suite 295/295 PASS** — but overall `FAIL` because R-010/§4.1 fail-closed is violated |
| Commit/push | none: HEAD `8c4b1a7` = upstream `origin/hai/INT-018-transcription-history`; 0 commits ahead; nothing staged |

## Summary

The M1 store, state/reducer additions, and runtime composition are mostly faithful to the approved shape: the version-1 document, coding keys, newest-first/cap/FIFO behavior, defensive load ordering/capping, clear semantics, typed history events/effects, `MainTab`, the single production store/sink, and load-before-refresh are present. The clean build and all specified filters pass, the full suite is 295/295, and all 269 baseline test method names remain.

One **CODE_BLOCKER** makes M1 unaccepted: `TranscriptionHistoryStore.readFromDisk()` uses `FileManager.fileExists` as its absence test. On a parent-directory permission denial (`chmod 000`), Foundation reports `fileExists=false`; the store returns `.readable`/empty and caches that state. If permissions are then restored, `append`/`clearAll` write through that cached readable state and **overwrite the existing unreadable file**. This directly violates §4.1 (“permission denial … yields `.unreadableExistingFile`” and “never overwritten, truncated, replaced or deleted”) and R-010. I reproduced it against the actual `TranscriptionHistory.swift` source.

Four **WARN**s are residual M2/M3/observability risks accepted as non-blocking at M1; two **NIT**s are low-impact test polish. None of the WARNs substitutes for the blocker.

## Findings

### M1-001 — `CODE_BLOCKER`: permission-denied store path is treated as absent/readable and can be overwritten

- **Category:** `CODE_BLOCKER`
- **Location:** `Sources/superwhisper/TranscriptionHistory.swift:225-232` (absence check + read), `:213-218` (cached `loadForMutation`), `:181-197` and `:200-210` (append/clear), `:259-264` (write).
- **Spec:** `docs/transcription-history-spec.md:383-396` — “Any decode/read failure, non-file path, **permission denial** or unknown version yields `.unreadableExistingFile`”; “an existing unreadable/unknown-version file is never rewritten, truncated, replaced or deleted.”
- **Evidence:** With the containing directory at mode 000, Foundation reports the file as absent (`permission-probe/foundation-probe.log:1-2`). The actual store then logs `history_load condition=readable count=0` (`logs/hai-build-loop/INT-018/m1-review-r1/permission-store-probe/probe.log:2-4`), and after restoring the directory permissions, `append` succeeds and the original bytes are gone (`permission-store-probe/probe.log:5-7`). The same cached-readable state lets `clearAll` replace the original document with `{"version":1,"entries":[]}` (`permission-clear-probe/probe.log:1-5`). Probe source is under `logs/hai-build-loop/INT-018/m1-review-r1/permission-*-probe/`; it compiles the actual `Sources/superwhisper/TranscriptionHistory.swift` with only `EchoLogger` stubbed.
- **Impact:** A transient/permanent directory-permission denial (or an ACL/stat failure) can make an existing 127-byte history file appear empty; after permissions are restored the cached `.readable` state permits a destructive append or Clear. This is the exact no-overwrite guarantee R-010/§4.1 promises to protect, and the test at `Tests/EchoTests/TranscriptionHistoryStoreTests.swift:198-219` covers only a **write**-denied directory (mode 500), not a **read/stat**-denied one (mode 000).
- **Correction:** Do not use `fileExists` as the sole absent-file test. Attempt the read and classify the error: `NSFileReadNoSuchFileError`/`ENOENT` → absent/readable-empty; `EACCES`/`EPERM`/other stat-or-read failures → `.unreadableExistingFile`, or stat explicitly and map `errno`. Never cache `.readable` for an indeterminate path. Add a regression test that creates a file, sets the parent directory to `0o000`, asserts `load()` is `.unreadable` with the original bytes intact, asserts append/clear fail `.unreadableExistingFile`, restores permissions, and confirms the original bytes are still intact (and a fresh store can read them). Also add a file-mode-000 case.
- **Disposition:** CODE_BLOCKER; resolvable within the approved spec. Return to builder. No spec or `.hai` change is required.

### M1-002 — `WARN`: defensive empty/non-finite append is mislabeled as a filesystem `.writeFailed`

- **Category:** `WARN`
- **Location:** `Sources/superwhisper/TranscriptionHistory.swift:174-180`.
- **Evidence:** `append("")`, `append("  \n\t ")`, and a non-finite date all return `.failure(.writeFailed)` (`logs/hai-build-loop/INT-018/m1-review-r1/empty-append-probe/probe.log:1-3`). The comment itself says there is no dedicated empty-text failure. Spec §4.5 (`docs/transcription-history-spec.md:452-453`) requires a defensive guard; the handoff residual **SR3-010** (`docs/evidence/INT-018/spec-approved.json:498`) says “defensive empty-append guard returns no history entry and must not fabricate a `HistoryStoreFailure` case; treat empty text as never reaching the store seam.”
- **Impact:** If the M2 seam ever passes empty/whitespace text or a non-finite clock, the store reports a false filesystem write failure; the history status would say the file could not be written and the log would be misleading. No data corruption and no current production caller reaches the path because the seam is M2.
- **Correction:** Keep the primary guard at the M2 seam and make the store’s defensive path unable to produce a fabricated write-failure status (or document the residual explicitly in the M2 seam/test). Do not add a new `HistoryStoreFailure` case without resolving SR3-010. Add a negative test at the seam.
- **Disposition:** WARN; must be closed before M2 wires `recordSeam`.

### M1-003 — `WARN`: T-004’s dictation-driven history transition is deferred to M2 and tested only through the helper

- **Category:** `WARN`
- **Location:** `Sources/superwhisper/AppStore.swift:57` (`.dictationUpdated` still routes only to the existing dictation projection); `Tests/EchoTests/MainPageStateTests.swift:298-314` calls `state.history.record(.saved(...))` directly rather than sending a `.dictationUpdated` event.
- **Evidence:** Spec T-004 (`docs/transcription-history-spec.md:767`) requires `.dictationUpdated` with `.saved` to insert first and ignore duplicate ids; the M1 test comment (`MainPageStateTests.swift:306-307`) says this is folded in “once the dictation update carries it.” The handoff M1 scope excludes output-path changes (`docs/evidence/INT-018/spec-approved.json`, `milestone_chunking` M1), and M2 owns the typed `DictationOutcome`.
- **Impact:** The M1 tests prove the projection mutation and dedupe helper, not the reducer-level event wiring. A future M2 wiring regression would not be caught by this test. No M1 G2 filter was skipped: all three filters ran and passed.
- **Correction:** In M2, add a `.dictationUpdated`-driven test with `.saved` first-insertion, duplicate-id idempotence, and `.failed` status/condition; do not count the direct `record` call as T-004 coverage.
- **Disposition:** WARN, owner M2; acceptable only as a disclosed milestone boundary.

### M1-004 — `WARN`: copy effect writes before resolving the entry; duplicate texts pick the first entry and a miss sends no completion

- **Category:** `WARN`
- **Location:** `Sources/superwhisper/MainPageRuntime.swift:329-334`.
- **Evidence:** The sink is invoked at `:332` **before** `first(where: { $0.text == text })` at `:333`; if that lookup fails, the function returns without `.historyCopyCompleted`, leaving status stale even though the pasteboard was already written. With two entries containing identical text (allowed by §4.4’s “identical dictations are distinct entries” and no text dedupe), the lookup resolves the newest/first entry, not the clicked one. The reducer ignores the entry in `historyCopyCompleted` (`AppStore.swift:99`), so the current visible clipboard content is still identical; there is no duplicate/stale-copy test.
- **Impact:** Latent status/identity ambiguity for M3, and a clipboard write with no completion on a stale event. The copied bytes for duplicate texts are still the requested text, so I am not classifying it as a blocker for M1.
- **Correction:** Resolve the entry before writing (and fail/complete explicitly if absent), or carry the entry (or id) through the effect instead of only `String`; add duplicate-text and stale-entry tests. If carrying the entry requires a signature change, route the narrow delta through the spec loop because §6 currently fixes `.copyHistoryText(String)`.
- **Disposition:** WARN, owner M3; fix cheaply before M3.

### M1-005 — `WARN`: load-before-first-render is correct by inspection but has no M1/M3 test yet

- **Category:** `WARN`
- **Location:** `Sources/superwhisper/MainPageRuntime.swift:72-84`; `Tests/EchoTests/MainPageRuntimeTests.swift:319-404` adds only fixture fields, no history-ordering test.
- **Evidence:** `start()` sends `.historyLoaded(await store.load())` at `:77`; `MainPageRuntime.send` renders immediately after reduction, and `refresh()`/`makeMonitor` come later (`:83`, `:271-274`). This satisfies F-006 by code. The new fixture (`MainPageRuntimeTests.swift:324-340`, `:400-401`) provides a real store and sink, but the only new runtime coverage is compilation; T-006’s `testLaunchLoadsHistoryBeforeMonitoring` is assigned to M3 and was not run.
- **Impact:** The ordering the spec makes a launch invariant is not executed by a test at M1. Full-suite green does not prove it.
- **Correction:** Add the T-006 launch test in M3 (or move it into M1 if the runtime change remains here): a store load spy plus a render ledger, assert the first render already carries `entries`/`fileURL` and that no monitor/refresh occurred before load returns.
- **Disposition:** WARN, owner M3; code is correct.

### M1-006 — `NIT`: the “loaded” flow test uses an impossible unreadable snapshot with entries

- **Category:** `NIT`
- **Location:** `Tests/EchoTests/AppStoreFlowTests.swift:244-253`.
- **Evidence:** `.historyLoaded(TranscriptionHistorySnapshot(entries: [entry], cap: 4, condition: .unreadable, ...))` expects the entries to remain. A real unreadable snapshot is empty (`TranscriptionHistory.swift:166-170`). This test’s purpose is field copying, but the impossible combination can mask an invariant.
- **Impact:** Low; it does not affect production behavior and the separate state test covers unreadable-empty.
- **Correction:** Use `entries: []` for the unreadable assertion, or split readable-with-entries and unreadable-empty cases.

### M1-007 — `NIT`: unknown-version `clearAll` failure is not explicitly asserted

- **Category:** `NIT`
- **Location:** `Tests/EchoTests/TranscriptionHistoryStoreTests.swift:166-175`.
- **Evidence:** T-001 says corrupt/unknown version append/clear fail closed; this test asserts unknown-version load/append and corrupt-store clear, but not unknown-version clear. The code path is the same cached `.unreadable` guard, so risk is low.
- **Impact:** Minor test completeness gap.
- **Correction:** Add `await unknownStore.clearAll() == .failure(.unreadableExistingFile)` and unchanged bytes.

No `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED` finding was established. The permission failure is an implementation defect against already-approved §4.1; the spec and `.hai` state do not need to change.

## Builder two-way choices — dispositions

| Choice | Review disposition |
|---|---|
| (a) `HistoryRecordOutcome` in `TranscriptionHistory.swift` | **Acceptable.** It is a typed contract adjacent to `TranscriptionHistoryEntry`/`HistoryStoreFailure`; the spec’s interface sketch is non-normative on placement, and no import/cycle issue exists. |
| (b) Dictation-driven transitions/status deferred to M2 | **Acceptable boundary, WARN M1-003.** M1’s handoff scope explicitly excludes output-path changes; the code comment at `MainPageRuntime.swift:430-431` and the test comment disclose the deferral. No G1/G2 filter was skipped. T-004’s `.dictationUpdated` half must be added in M2. |
| (c) `.copyHistoryText(String)` with entry resolved by exact text | **WARN M1-004.** The payload is fixed by the approved §6 sketch, and duplicate texts copy the same bytes, so no user-visible copy-content bug in M1. Still, resolving after writing and selecting `first(where:)` is ambiguous for duplicate/stale entries; fix before M3. |
| (d) Empty-trim append returns `.failure(.writeFailed)` | **WARN M1-002, not a blocker.** No valid M2 seam should pass empty text, and no data is changed. It does fabricate a write-failed result/log and conflicts with SR3-010’s “no fabricated case” disposition; close it before M2. |
| (e) `statusText` persistence on save | **Acceptable per literal §4.3.** §4.3 lists load, copy, clear, or launch as the clearing actions and does not list a successful dictation save; the builder’s behavior matches that text. No finding. The resulting stale “Copied/Couldn’t save” text after a later save is a UX consideration for M3/M4, not an M1 contract breach. |

## Gate results (independently run)

All commands used `cwd = /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history` and `ECHO_TEST_ROOT=$PWD/logs/hai-build-loop/INT-018/m1-review-r1/echo-test-root`.

| Gate | Command | Result | Evidence |
|---|---|---|---|
| G1 | `swift build` | rc 0; `Build complete! (0.19s)` | `logs/hai-build-loop/INT-018/m1-review-r1/g1-build.log:1-4` |
| G2 store | `swift test --filter 'EchoTests.TranscriptionHistoryStoreTests'` | rc 0; **14 executed, 0 failures** | `g2-TranscriptionHistoryStoreTests.log:37,39,41` |
| G2 state | `swift test --filter 'EchoTests.MainPageStateTests'` | rc 0; **19 executed, 0 failures** | `g2-MainPageStateTests.log:46,48,50` |
| G2 flow | `swift test --filter 'EchoTests.AppStoreFlowTests'` | rc 0; **21 executed, 0 failures** | `g2-AppStoreFlowTests.log:50,52,54` |
| Full | `swift test` | rc 0; **295 executed, 0 failures, 0 skips** | `full-test.log:675-677` |
| Discovery | `swift test list \| grep -c 'EchoTests\\.'` | **295** (> 269) | `test-list.log` (295 matching lines) |

No filter reported 0 executed tests. No test skip or failure line appears in the full log. The only “error” text is expected synthetic 401/429 transcriber fixture output, not a test failure.

### Builder log cross-check

The builder’s claimed logs agree with my independent run: `m1-builder/g2-store.log:66` 14/0, `g2-state.log:50` 19/0, `g2-flow.log:54` 21/0, and `full-test-final.log:675-677` 295/0. I did not rely on them for the verdict; I reproduced the counts above. The builder’s `full-test.log` and `full-test-final.log` both claim 295/0 and their suite/tail lines are consistent.

## Diff integrity and scope

`git status --short` shows exactly the 9 expected paths:

| Status | Path | M1 role |
|---|---|---|
| `M` | `Sources/superwhisper/AppState.swift` | `MainTab`, `selectedMainTab`, `history` |
| `M` | `Sources/superwhisper/AppStore.swift` | history events/effects/reducer/status |
| `M` | `Sources/superwhisper/MainPageRuntime.swift` | store/sink composition, load, clear/copy effects |
| `M` | `Tests/EchoTests/AppStoreFlowTests.swift` | 5 new history/tab tests |
| `M` | `Tests/EchoTests/MainPageIntegrationTests.swift` | fixture fields only (no M1 test behavior) |
| `M` | `Tests/EchoTests/MainPageRuntimeTests.swift` | fixture store/sink only (no new test) |
| `M` | `Tests/EchoTests/MainPageStateTests.swift` | 7 new history/tab tests |
| `??` | `Sources/superwhisper/TranscriptionHistory.swift` | new 277-line store/model/status file |
| `??` | `Tests/EchoTests/TranscriptionHistoryStoreTests.swift` | new 310-line, 14-test suite |

- `git diff HEAD --stat`: 7 files, 287 insertions, 3 deletions; new files add 587 lines.
- `git diff --cached --stat`: empty.
- `git diff HEAD --check`: rc 0.
- No `Package.swift`, README, `docs/SETUP.md`, `AGENTS.md`, `devlogs.md`, spec, `.hai`, `spec.md`, `docs/speak-with-echo-spec.md`, UI, `DictationController.swift`, or `EchoMainMenu.swift` change.
- The M1 source surface is the new `TranscriptionHistory.swift` plus the three narrowed modifications to `AppState.swift`/`AppStore.swift`/`MainPageRuntime.swift`; no UI or dictation output change.
- New-file SHA-256: `TranscriptionHistory.swift` `10a7124f62498c0b52c75189877220a2fd1242a7c3a383a7c874b40a97927e31`; `TranscriptionHistoryStoreTests.swift` `c76b52c093bb95a789d76ffeb6247574289768d19bbb2028c3119859ed583d07`.
- `git diff HEAD --name-status` and `git ls-files --others --exclude-standard` are saved in `scope.log:1-31`.

## Store contract trace (M1)

| Requirement / clause | Verdict | Evidence |
|---|---|---|
| §4.1 version-1 document, keys `id`/`recorded_at` number/`text` | PASS | `TranscriptionHistory.swift:3-19,133-136,259-264`; `TranscriptionHistoryStoreTests.swift:38-62,119-133` |
| §4.1 newest-first, cap 1000, FIFO drop-oldest, dropped id logged | PASS | `TranscriptionHistory.swift:183-197,267-276`; tests `:64-98`; log test `:285-300` |
| §4.1 load re-sort `(time desc, document order)`, cap in memory only, never writes | PASS | `TranscriptionHistory.swift:224-257`; tests `:100-117,302-309` |
| §4.1 absent file = empty readable, no create | PASS | `TranscriptionHistory.swift:225-226`; test `:135-145` |
| §4.1 corrupt JSON / unknown version / non-file path = unreadable; append/clear fail closed; bytes preserved | PASS for these cases | `TranscriptionHistory.swift:228-232`; tests `:147-196` |
| §4.1 permission denial = unreadable; never overwrite | **FAIL** | M1-001; probe logs; test `:198-219` covers only write denial |
| §4.1 read-only dir = `.writeFailed`, memory unchanged | PASS | `TranscriptionHistory.swift:190-193,259-264`; test `:198-219` |
| §4.1 atomic whole-document write | PASS by implementation | `TranscriptionHistory.swift:259-264` (`Data.write(options:.atomic)`) |
| §4.2 clear empty doc / idempotent / creates absent / unreadable fail | PASS | `TranscriptionHistory.swift:200-210`; test `:221-249` |
| §4.2 `fileURL` on every snapshot path | PASS | `TranscriptionHistory.swift:220-222`; tests `:60,142,156,171,185,280-282` |
| §4.5 trim, whitespace-only/duplicate-id/non-finite validation; no text logging | PASS except defensive false failure | `TranscriptionHistory.swift:175-180,237-247`; tests `:251-300`; M1-002 |
| §4.5 no transcript text in logs/status | PASS | log test `:285-300`; `HistoryStatusText` contains no text |
| R-001 full text/cap | PASS | tests above |
| R-002 newest/FIFO | PASS | tests above |
| R-004 Clear | PASS (store/state portion) | tests `:221-249`, `MainPageStateTests.swift:331-357` |
| R-005 persistence/load | PASS | round-trip/reload tests |
| R-010 commit-before-claim/failure surface/no overwrite | **FAIL** on no-overwrite/permission | M1-001 |
| R-003/R-007/R-008 dictation save/output | Deferred to M2, no M1 change | `AppStore.swift:57`; M2 handoff |
| R-009 copy sink | Partial: sink/effect exists; no UI/test | `MainPageRuntime.swift:329-334,486-490`; M1-004/005 |
| R-006 tab | Partial: transient `MainTab` default/no effects; UI is M3 | `AppState.swift:52-55,78-79`; `AppStore.swift:86-88`; tests |
| R-011/R-012 preservation | PASS (full suite, no UI change) | 295/295 |
| R-013 docs | Deferred M4 | no doc change |
| R-014 issue disposition | Out of M1 code scope | handoff §2.4 |

## State/reducer trace (M1)

| Contract | Verdict | Evidence |
|---|---|---|
| `MainTab` default `.setup`; tab event no effects | PASS | `AppState.swift:52-55,78`; `AppStore.swift:86-88`; `MainPageStateTests.swift:261-271`; `AppStoreFlowTests.swift:228-237` |
| `historyLoaded` copies entries/cap/condition/fileURL, clears status | PASS | `TranscriptionHistory.swift:56-62`; `AppStore.swift:89-91`; tests `MainPageStateTests.swift:273-296`, `AppStoreFlowTests.swift:239-255` |
| clear request → `.clearHistory`; success/failure state/status | PASS | `AppStore.swift:92-96`; tests `MainPageStateTests.swift:331-357`, `AppStoreFlowTests.swift:257-292` |
| copy request emits exactly `.copyHistoryText(entry.text)`, no other text | PASS | `AppStore.swift:97-98`; tests `MainPageStateTests.swift:349-350`, `AppStoreFlowTests.swift:294-300` |
| copy completion status | PASS | `AppStore.swift:99-101`; tests `:352-356`, `:302-307` |
| duplicate entry id idempotent | PASS at projection helper level | `TranscriptionHistory.swift:91-95`; `MainPageStateTests.swift:309-312`; event-level deferred (M1-003) |
| `.failed(.writeFailed)` keeps entries/status; `.unreadable` flips condition | PASS | `TranscriptionHistory.swift:65-73`; tests `MainPageStateTests.swift:317-329` |
| unreadable hides count/disables Clear | State-level only; UI M3 | `HistoryProjection.condition`; no UI in M1 |
| no reducer I/O, no status-string parsing | PASS | grep of `AppStore.swift`/`AppState.swift`; `MainPageStateTests.swift:378-394` |
| `statusText` lifecycle (§4.3) | PASS literally; no save clear | `TranscriptionHistory.swift:56-89`; M1 choice (e) |

## Runtime composition trace (§3.2/§6)

| Contract | Verdict | Evidence |
|---|---|---|
| `MainPageDependencies` gains concrete store + sink | PASS | `MainPageRuntime.swift:38-39`; both test literals updated (`MainPageRuntimeTests.swift:400-401`, `MainPageIntegrationTests.swift:681-682`) |
| `.live()` constructs exactly one default-URL store | PASS | `MainPageRuntime.swift:430-432` |
| `.live()` NSPasteboard sink | PASS | `MainPageRuntime.swift:486-490`; no `NSPasteboard` in tests (`grep Tests/EchoTests` empty) |
| `start()` awaits load and sends `.historyLoaded` before first render/refresh/monitor | PASS by inspection; no test (M1-005) | `MainPageRuntime.swift:72-84`; `send` renders before effects; `refresh` at `:83`; monitor at `:271-274` |
| clear effect once through store + completion | PASS by inspection; no test | `MainPageRuntime.swift:324-328` |
| copy effect once through sink + completion | PASS for ordinary entry; WARN for duplicate/stale (M1-004) | `MainPageRuntime.swift:329-334` |
| no double-send/leak | PASS for normal path; no test | same |
| `makeController` deliberately unchanged (M2) | Acceptable M1 boundary; non-silent | `MainPageRuntime.swift:430-431` comment; handoff M2 scope; M1-003 |

## Test integrity, preservation, and isolation

- Baseline at `c1053c5` had **269** test method names; current has **295**; `comm -23` shows **no removed baseline method**. The four modified test files each retained their baseline counts and added only new methods: `AppStoreFlowTests` 16→21, `MainPageStateTests` 12→19, `MainPageRuntimeTests` 10→10 (fixture only), `MainPageIntegrationTests` 13→13 (fixture only). Evidence: `test-preservation.log:1-9`.
- No baseline method body was changed in the M1 diff except the two runtime/integration fixture initializers; all new coverage is additive. `git diff HEAD -- Tests` confirms.
- No `XCTSkip`, `throw XCTSkip`, `XCTExpectFailure`, or `sleep` in the changed/new test files (`grep` returned none), and the full log has no skip line. Full suite reports 0 failures, no skips.
- New store tests use the real actor over unique `TestPaths` directories; no test writes the production `~/Library/Application Support/Echo` path. The only `defaultFileURL` access is a path-component assertion (`TranscriptionHistoryStoreTests.swift:276-277`); the real history file is absent (`~/Library/Application Support/Echo/transcription-history.json` not present after the run).
- No test calls `NSPasteboard` (`grep Tests/EchoTests` empty). Runtime fixtures use only the injected `copyTextToPasteboard` spy (`MainPageRuntimeTests.swift:325,401`; `MainPageIntegrationTests.swift:682`). No real microphone/TCC/login/provider call is introduced by the M1 tests; the existing full suite’s synthetic provider errors are fixture-driven.
- `ECHO_TEST_ROOT` was an absolute descendant of the worktree’s ignored `logs/`; `TestPaths` accepted it and all test artifacts landed under `logs/hai-build-loop/INT-018/m1-review-r1/echo-test-root/`.
- Tautology check: the store tests assert exact document keys, bytes, counts, file existence, and reloads rather than only checking return values. The main weakness is M1-003’s direct helper test (no `.dictationUpdated` event) and M1-001’s missing read-denial test.

## Workspace, authority, and publication checks

- `worktree.py verify`: identity matched; `source_changes: []` (`workspace-authority.log:2-28`).
- `.hai` validator rc 0; SHA-256 and `captured_through` match the handoff exactly (`workspace-authority.log:30-49`).
- Spec SHA-256 matches; 1104 lines; header still reads draft 3/AWAITING_INDEPENDENT_REVIEW. That is expected per the handoff README: approval is recorded by `docs/evidence/INT-018/spec-approved.json` and r3, not by editing the reviewed spec. No drift found.
- HEAD is the spec boundary `8c4b1a7`; upstream is the same commit; 0 commits ahead; nothing staged (`scope.log:32-37`). The builder did not commit or push.
- Source checkout `/Users/rawhad/1_Projects/personal_projects/superwhisper` is clean (`git status --short` empty), but it is on `docs/hud-mockups` at `ea16e80`, not the run branch; no M1 source change was made there (`scope.log:40-44`). This is an observation, not a source-checkout change.
- No spec, `.hai`, README, SETUP, AGENTS, devlogs, package, UI, or DictationController change appears in status. No stray tracked/untracked artifact outside the expected 9 paths and ignored `logs/`.

## Commands run (exact; all cwd = worktree unless noted)

```bash
python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$PWD"
(cd .hai && npm run validate-state -- state.yaml)
shasum -a 256 .hai/state.yaml docs/transcription-history-spec.md
git status --short
git diff HEAD --stat
git diff HEAD --name-status
git diff --cached --stat
git ls-files --others --exclude-standard
git diff HEAD --check
git rev-parse HEAD
git rev-parse '@{u}'
git rev-list --count '@{u}..HEAD'
git -C /Users/rawhad/1_Projects/personal_projects/superwhisper status --short

export ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-018/m1-review-r1/echo-test-root"
swift build
swift test --filter 'EchoTests.TranscriptionHistoryStoreTests'
swift test --filter 'EchoTests.MainPageStateTests'
swift test --filter 'EchoTests.AppStoreFlowTests'
swift test
swift test list | grep -c 'EchoTests\.'
```

Additional reviewer-owned evidence probes (compiled with the actual `TranscriptionHistory.swift` and a stub `EchoLogger`; no product file edited):

```bash
swiftc Sources/superwhisper/TranscriptionHistory.swift logs/.../permission-store-probe/probe.swift -o logs/.../permission-store-probe/probe
logs/.../permission-store-probe/probe <probe-dir>
# same for permission-clear-probe and empty-append-probe
swift -e 'import Foundation; ... FileManager.default.fileExists ...' <mode-000-path>
```

## Evidence index

| Artifact | Purpose |
|---|---|
| `logs/hai-build-loop/INT-018/m1-review-r1/workspace-authority.log` | worktree identity, state validator, hashes, `seq-1482` |
| `logs/hai-build-loop/INT-018/m1-review-r1/scope.log` | 9-path status, diff stat, staged/untracked, HEAD/upstream, source checkout |
| `logs/hai-build-loop/INT-018/m1-review-r1/test-preservation.log` | 269 baseline names / 295 current / zero removed / 26 added |
| `logs/hai-build-loop/INT-018/m1-review-r1/g1-build.log` | G1 |
| `logs/hai-build-loop/INT-018/m1-review-r1/g2-*.log` | G2 counts |
| `logs/hai-build-loop/INT-018/m1-review-r1/full-test.log` | 295/295 full suite |
| `logs/hai-build-loop/INT-018/m1-review-r1/test-list.log` | discovery |
| `logs/hai-build-loop/INT-018/m1-review-r1/permission-probe/foundation-probe.log` | `fileExists=false` under mode-000 parent |
| `logs/hai-build-loop/INT-018/m1-review-r1/permission-store-probe/probe.log` | readable-empty load then append overwrite |
| `logs/hai-build-loop/INT-018/m1-review-r1/permission-clear-probe/probe.log` | readable-empty load then clear overwrite |
| `logs/hai-build-loop/INT-018/m1-review-r1/empty-append-probe/probe.log` | empty/whitespace/non-finite → `.writeFailed` |

## Verdict rationale

`FAIL` because M1-001 is an implementation defect against approved R-010/§4.1 and can destroy the user’s only history copy under a permission-denial/restore sequence. G1, G2, and the full suite passing do not cure that contract violation. The WARNs are recorded for the next milestone: M2 must close M1-002 and M1-003; M3 must close M1-004 and M1-005. No spec or `.hai` change is requested.

## Reviewer file-edit confirmation

I edited **no** product source, test, spec, `.hai`, README, SETUP, AGENTS, devlogs, or package file. The only writes were reviewer evidence/report artifacts under `logs/hai-build-loop/INT-018/m1-review-r1/` and this report. The `logs/...probe` binaries and logs are reviewer-owned evidence.
