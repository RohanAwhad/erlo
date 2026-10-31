# INT-018 M1 independent build review — round 2

**Verdict: `PASS_WITH_WARN`**

| Field | Value |
|---|---|
| Milestone | M1 — Transcription history store + state/reducer contracts |
| Round | 2 (follow-up to r1 `FAIL`, report `f3b8e62d0e4c3c02d098b1a567e9b11fd29f33cb31fcfeaa80d14ba794e13f20`) |
| Workspace | source_root `/Users/rawhad/1_Projects/personal_projects/superwhisper`; worktree_root `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history`; branch `hai/INT-018-transcription-history`; base `c1053c5b030ab2374b9b00d678b77e3730c2dbe3` |
| Session | `session-8b477f33-0abf-4948-8d48-b06deba89da4` |
| Tree reviewed | HEAD `8c4b1a73ec2a25cf8b15ccb511a7ef45b5e033a5` plus the 7 modified + 2 new uncommitted M1 paths |
| Spec | `docs/transcription-history-spec.md`, 1104 lines, SHA-256 `67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408` (recomputed) |
| Authority | `.hai/state.yaml`, SHA-256 `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`, `captured_through: seq-1482` (recomputed) |
| Workspace verification | `worktree.py verify` rc 0, identity matched, **`source_changes: []`**; source checkout clean (0 status lines; on `docs/hud-mockups` at `ea16e80`, no M1 edit) |
| State validation | rc 0: `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions` |
| Gates | **G1 PASS; G2 PASS (17/19/21 executed, 0 failures); full suite 298/298 PASS, 0 skips; discovery 298** |
| Commit/push | none: HEAD `8c4b1a7` = upstream `origin/hai/INT-018-transcription-history`; 0 ahead; nothing staged |

## Summary

The r1 `CODE_BLOCKER` (M1-001) is **genuinely fixed**. `TranscriptionHistoryStore` now classifies the store path with `stat(2)`: only `ENOENT` is absent; every other stat errno is `.unreadable`; a non-regular (directory) path is `.unreadable`; read failures are classified (missing → absent, anything else → unreadable); decode/unknown-version → unreadable. `load()` caches `.unreadable` with `entries: []` and the configured `fileURL`; `append`/`clearAll` consume that cached condition and fail `.unreadableExistingFile` without writing.

I did not rely on the repair report or cached output. I re-read the code, recompiled and re-ran the **exact r1 probe scenarios** against the fixed source (the r1 probes' own sources), and wrote a fresh independent 54-check probe covering parent-directory `000`, file `000`, first-access append/clear, directory store path, decode failure, unknown version, `ENOTDIR`, absent store, and a delete-during-load stress loop. All 54 checks passed and the original bytes survived every denial/restore sequence. Both new permission regression tests pass individually and in-suite (17/17), restore permissions in `defer`, and are not skips.

The two r1 NITs (M1-006 impossible unreadable-with-entries snapshot; M1-007 unknown-version `clearAll`) are repaired and verified. The four r1 WARNs remain, by design, as milestone-boundary residuals now owned explicitly by M2 (M1-002, M1-003) and M3 (M1-004, M1-005); none is a new defect and none blocks M1. No new `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED`, or `HAI_CHANGE_REQUESTED` finding was established. All 269 baseline test method names still exist (298 total, +29), the diff is exactly the 9 expected paths, contains no added `do`/`catch`, no added skips/sleeps, and is clean under `git diff HEAD --check`.

M1 is accepted **with the explicitly carried WARNs below**, because G1/G2 pass and the spec-preservation gate holds; the residuals are excluded from M1 scope by the approved milestone chunking and are recorded with named owners.

## Findings

### M1R2-001 — `WARN` (carried r1 M1-002): defensive empty/whitespace/non-finite append still returns the spec-fixed `.writeFailed`, but now logs the real reason and documents the M2 precondition

- **Category:** `WARN` (carried; not a blocker).
- **Location:** `Sources/superwhisper/TranscriptionHistory.swift:180-193`; regression test `Tests/EchoTests/TranscriptionHistoryStoreTests.swift:327-342`.
- **Evidence:** Replaying the r1 empty-append probe against the fixed source gives `.writeFailed` for `""`, `" \n\t "`, and a non-finite date, with distinct `history_append_rejected reason=empty_text` / `reason=non_finite_timestamp` lines and no file created (`logs/.../m1-review-r2/r1-scenario-replay/empty-append.log:1-9`). The new comment at `:182-185` states both rejections are unreachable in production because the M2 seam offers only non-empty trimmed transcripts and a finite clock, that the failure enum is spec-fixed, and that `.writeFailed` is kept for the store contract while the real reason is logged.
- **Impact:** If the M2 seam ever passed empty/whitespace text or a non-finite date, the *store* would report a filesystem write failure even though nothing was attempted; the user-facing status would say "the history file could not be written". No data is changed, the enum is fixed by §4.2, and no production caller exists until M2 wires `recordSeam`; §4.5 explicitly places the primary guard at the seam.
- **Correction / carry:** M2 must trim and reject empty text before `append` (the existing controller empty-transcript path already returns before the output stage; M2 must preserve it) and must pass a finite clock; add the negative seam test. Keep the spec-fixed enum and the distinct log line. This is **explicitly carried**, not silently dropped: the code comment records the precondition, SR3-010 (`docs/evidence/INT-018/spec-approved.json:498-501`) carries "treat empty text as never reaching the store seam … no new error case", and the M2 scope in the same file assigns the seam. **Owner: M2.**

### M1R2-002 — `WARN` (carried r1 M1-003): T-004's dictation-driven history transition is still M2 work and is tested only through the `HistoryProjection.record` helper

- **Category:** `WARN` (carried; disclosed milestone boundary).
- **Location:** `Sources/superwhisper/AppStore.swift:57` (`.dictationUpdated` routes only to the existing dictation projection; no history outcome fold), `Tests/EchoTests/MainPageStateTests.swift:298-314` (calls `state.history.record(.saved(...))` directly).
- **Evidence:** The test comment still says the typed save outcome is "folded into the projection by the reducer once the dictation update carries it". The M1 handoff scope explicitly excludes output-path changes, and M2 owns typed `DictationOutcome`/`recordSeam` (`docs/evidence/INT-018/spec-approved.json` milestone chunking M2).
- **Impact:** M1 proves the projection mutation/dedupe/cap helper, not the reducer-level `.dictationUpdated` wiring. A future M2 wiring regression would not be caught by this test. No M1 G2 filter was skipped (all three ran, 19/19 state and 21/21 flow).
- **Correction:** In M2 add `.dictationUpdated` cases with `.saved` first-insertion, duplicate-id idempotence, `.failed(.unreadableExistingFile)` condition flip, and `.failed(.writeFailed)` entries-preserved/status; do not count the direct helper call as T-004 event coverage. **Owner: M2.**

### M1R2-003 — `WARN` (carried r1 M1-004): copy effect writes the pasteboard before resolving the entry; duplicate texts resolve the first entry and a miss sends no completion

- **Category:** `WARN` (carried; latent M3 bug, not an M1 blocker).
- **Location:** `Sources/superwhisper/MainPageRuntime.swift:329-334`; reducer ignores the entry at `Sources/superwhisper/AppStore.swift:99-101`.
- **Evidence:** `let copied = dependencies.copyTextToPasteboard(text)` runs before `state.history.entries.first(where: { $0.text == text })`; if the lookup fails the function returns without `.historyCopyCompleted`, leaving the status stale after the pasteboard was already written. With duplicate texts (allowed by §4.4; no text dedupe) the lookup resolves the newest matching entry, not necessarily the clicked tile. The reducer discards the entry (`case let .historyCopyCompleted(_, succeeded:)`), so M1 user-visible clipboard bytes are still exactly the requested text and there is no M1 status/identity consumer.
- **Impact:** At M1 the effect is produced only by the reducer and is synchronous on the `@MainActor` runtime; no M1 event can interleave and remove the entry between request and effect, so this is unreachable from the M1 runtime and from the (M3) UI. It is a latent status/identity ambiguity for M3, where tile-scoped copy status or duplicate/stale events become observable.
- **Correction:** Resolve the entry before writing, or carry the entry (or id) through `.copyHistoryText`; fail/complete explicitly if absent; add duplicate-text and stale-entry tests. If carrying the entry needs a signature change from §6's fixed `.copyHistoryText(String)`, route the narrow delta through the spec loop. **Owner: M3.**

### M1R2-004 — `WARN` (carried r1 M1-005): load-before-first-render is correct by inspection but still has no M1/M3 ordering test

- **Category:** `WARN` (carried; test-completeness).
- **Location:** `Sources/superwhisper/MainPageRuntime.swift:72-84`; fixture-only additions at `Tests/EchoTests/MainPageRuntimeTests.swift:321-401` and `Tests/EchoTests/MainPageIntegrationTests.swift:677-682`.
- **Evidence:** `start()` sends `.historyLoaded(await dependencies.historyStore.load())` as its first event, before `prepareConfiguration()`/`refresh()`/monitor creation; `send` renders after reduction. The new runtime fixture supplies a real run-owned store and spy sink, but no new M1 runtime test asserts the ordering; T-006 is assigned to M2/M3 and was not run.
- **Impact:** The launch invariant F-006 is correct by code but not executed by a test at M1. Full-suite green does not prove ordering.
- **Correction:** Add the T-006 launch test when the runtime consumer lands: a load spy plus render ledger, assert the first render already carries `entries`/`fileURL` and that no monitor/refresh happened before load returns. **Owner: M2/M3.**

No other finding. No `SPEC_CHANGE_REQUESTED`, no `HAI_CHANGE_REQUESTED`, no new `CODE_BLOCKER`.

## r1 findings — independent resolution verification

### M1-001 `CODE_BLOCKER` — **FIXED and verified**

**Code (read, not trusted):** `TranscriptionHistory.swift:237-330`.

- `classifyStorePath()` (`:299-310`) calls `stat(2)` on `fileURL.path`. `status == 0` + `S_IFREG` → `.file`; `status == 0` + non-regular → `.unreadable("not_a_file")`; `errno == ENOENT` → `.absent`; any other errno → `.unreadable(statFailureReason)` with `permission_denied` for `EACCES`/`EPERM`, `is_directory` for `EISDIR`, else `stat_failed`.
- `readFromDisk()` (`:237-293`): `.absent` → readable empty; `.unreadable` → unreadable; `.file` → `Data(contentsOf:)`. Read failure: only a missing-file error (`NSFileNoSuchFileError`, `NSFileReadNoSuchFileError`, POSIX `ENOENT`; `:320-330`) is treated as genuinely absent; every other read error → `.unreadable("read_failed")`. Decode failure → `decode_failed`; `version != 1` → `unknown_version`; non-finite date/blank text are dropped+counted; duplicate ids keep first.
- `load()` (`:165-178`) caches only the two definitive outcomes: readable with normalized entries, or **unreadable with `entries: []` and a snapshot that still carries the configured `fileURL`** (`snapshot(...)` at `:233-235`). `append`/`clearAll` go through `loadForMutation()` and fail `.unreadableExistingFile` without calling `write` when the cached condition is unreadable (`:194-195`, `:214-215`).

**Exact r1 scenario replay (r1 probe sources recompiled against the fixed `TranscriptionHistory.swift`):**

| r1 probe | r1 result | r2 result on fixed source |
|---|---|---|
| parent dir `000`, load, restore, append same actor | `readable/0`, append succeeded, original bytes replaced | `history_load condition=unreadable … reason=permission_denied`; append `unreadableExistingFile`; `finalHasOriginal=true finalHasReplacement=false` (`r1-scenario-replay/permission-store-probe.log:1-7`) |
| parent dir `000`, load, restore, clear same actor | readable/0 then clear rewrote `{"version":1,"entries":[]}` | load unreadable/0; clear `unreadableExistingFile`; `finalHasOriginal=true`; final bytes are the seeded 127-byte original document (`r1-scenario-replay/permission-clear-probe.log:1-6`) |

**Fresh independent probe (54/54 PASS; `permission-probe/probe.log`):**

- **A. parent dir `000`:** load `.unreadable`, 0 entries, configured `fileURL`; append/clear `.unreadableExistingFile`; original 179 bytes preserved; a *cached* append after permission restore still fails; a fresh `load()` returns readable `["newer","older"]`; a later append succeeds and a fresh store sees `["after restore","newer","older"]`, version 1, 3 ids.
- **B. file mode `000` (stat succeeds, read fails):** load `.unreadable` with `reason=read_failed`; append/clear fail closed; cached append after restore fails; bytes preserved; fresh load restores `["newer","older"]`; later append preserves originals.
- **C. store path is a directory:** `.unreadable` (`not_a_file`), append/clear fail closed, directory still a directory, no file created inside.
- **D. read succeeds but decode fails:** `.unreadable` (`decode_failed`), append/clear fail closed, corrupt bytes preserved.
- **E. unknown version `2`:** `.unreadable` (`unknown_version`), append/clear fail closed, bytes preserved.
- **F. `ENOTDIR`** (a regular file used as a path component): `.unreadable` (`stat_failed`), append/clear fail closed, blocking file untouched.
- **G. absent store:** readable/0, load creates nothing, append creates the file.
- **I. first access is append/clear with no prior `load()`** on a denied parent: both fail `.unreadableExistingFile` and bytes preserved; first-access append on a corrupt store also fails closed (satisfies §4.2 "First access … no append/clear can bypass it").
- **H. delete-during-load stress, 300 loads:** 296 full reads, 4 absent/empty outcomes, 0 unreadable, 0 crashes; every unreadable outcome's `clearAll` failed closed. See the race judgment below.

**Added regression tests (assert, not skip):** `testFilePermissionDenialIsUnreadableAndFailsClosed` (`TranscriptionHistoryStoreTests.swift:227-273`) and `testParentDirectoryPermissionDenialIsUnreadableAndFailsClosed` (`:275-325`) create a real document, assert `isReadableFile == false`, assert `.unreadable`/empty/configured `fileURL`, assert append and clear `.unreadableExistingFile`, restore permissions, assert original bytes unchanged, assert a cached append still fails, then a fresh `load()` returns `["newer","older"]` and a later append yields `["after restore","newer","older"]`. Both use `defer` to restore file/dir permissions (file test `:230-233`, parent test `:280-284`; parent restores the containing dir *before* the file, which is the correct order). Both also assert the log reason (`read_failed` / `permission_denied`). I ran both individually: `Executed 1 test, with 0 failures` each, `passed` lines present. No `XCTSkip`/`XCTExpectFailure`, and no `000` directories or files were left behind under the run root after the full suite (`find … -perm 000` empty).

**Edge-case judgment (spec §4.1/§4.2/R-010):**

- **Directory at the store path:** stat succeeds but is non-regular → `.unreadable("not_a_file")` → append/clear fail closed and no file is created inside. Correct fail-closed per "non-file path … yields `.unreadableExistingFile`".
- **Read succeeds, decode fails:** `.unreadable("decode_failed")` → no write; correct per "valid JSON of the declared shape" + corruption policy.
- **File removed between stat and read (race):** the only read error treated as absent is a missing-file error; at read time the file genuinely does not exist, so the absent-file contract applies and the store never writes during `load`. All other read errors (e.g. `EACCES` on a `000` file) fail closed as `.unreadable`, verified in B. My stress loop produced 4 absent-by-observation loads and 296 full reads, never an unsafe write; the `stat`-ENOENT vs read-ENOENT split is not externally distinguishable, but both map to "no existing file at observation time", which preserves R-010's no-overwrite guarantee (there is no unreadable existing document to destroy). I judge this **fail-closed/acceptable per §4.1/§4.2/R-010**, with no correction required. The store's single-writer model (ASM-L1) means an external remover is outside the contract; the store itself performs no write on load and fails closed on every indeterminate stat/read condition.
- **ENOENT on a dangling symlink:** follows the same absent rule (no existing regular file); not a spec case requiring fail-closed. No finding.

### M1-002 `WARN` — **observability/documentation half repaired; residual carried as M1R2-001**

See M1R2-001. The probe replay confirms `.writeFailed` is still returned, but the distinct `history_append_rejected reason=…` lines and the M2-precondition comment are present, and the test asserts the log reasons and that nothing was written. The residual (store can still surface a false filesystem failure if the M2 seam misbehaves) is explicitly carried to M2.

### M1-006 `NIT` — **FIXED**

`AppStoreFlowTests.testGivenHistoryLoadedWhenSentThenProjectionPopulatesWithoutEffects` now sends a readable snapshot with entries and a **separate** unreadable snapshot with `entries: []` and asserts the invariant explicitly (`Tests/EchoTests/AppStoreFlowTests.swift:239-263`). `MainPageStateTests.historyLoadedCopiesSnapshotProjectionAndClearsStatus` likewise pairs readable-with-entries and unreadable-empty (`MainPageStateTests.swift:273-296`). A grep found no remaining `condition: .unreadable` snapshot with non-empty entries in `Tests/EchoTests`.

### M1-007 `NIT` — **FIXED**

`testCorruptAndUnknownVersionStoresAreUnreadableAndNeverOverwritten` now asserts unknown-version `clearAll()` fails `.unreadableExistingFile` **and** that the unknown-version file's bytes are unchanged (`TranscriptionHistoryStoreTests.swift:175-181`). The corrupt-store clear is also asserted (`:159-164`). Risk closed.

### Carried r1 WARNs — explicitly recorded and owned

| r1 finding | r2 disposition | Owner / record |
|---|---|---|
| M1-002 empty/non-finite append false `.writeFailed` | **WARN, carried** as M1R2-001; distinct logs + M2-precondition comment/tests added | M2; code comment `TranscriptionHistory.swift:182-185`; SR3-010 `spec-approved.json:498-501`; test `TranscriptionHistoryStoreTests.swift:327-342` |
| M1-003 dictation-driven `.dictationUpdated` history transition | **WARN, carried** as M1R2-002; unchanged M1 scope | M2; `AppStore.swift:57`; test comment `MainPageStateTests.swift:304-306`; milestone chunking M2 in `spec-approved.json` |
| M1-004 copy effect order / duplicate text / no completion on miss | **WARN, carried** as M1R2-003; unchanged code, correctly still unsafe-by-inspection for M3 | M3; `MainPageRuntime.swift:329-334`; milestone chunking M3 (T-006/T-005) |
| M1-005 load-before-first-render ordering test | **WARN, carried** as M1R2-004; code correct, fixture only | M2/M3; `MainPageRuntime.swift:72-84`; T-006 |

None of these was silently dropped: the r1 report persists, this report records each with a named owner and correction, and the approved milestone chunking assigns the corresponding work to M2/M3.

## Gate results (independently run)

All commands used `cwd = /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history` and `ECHO_TEST_ROOT=$PWD/logs/hai-build-loop/INT-018/m1-review-r2/echo-test-root`.

| Gate | Command | Result | Evidence |
|---|---|---|---|
| G1 | `swift build` | rc 0; `Build complete! (0.17s)` | `m1-review-r2/g1-build.log:1-4` |
| G2 store | `swift test --filter 'EchoTests.TranscriptionHistoryStoreTests'` | rc 0; **17 executed, 0 failures** (17 passed lines) | `g2-TranscriptionHistoryStoreTests.log` summary |
| G2 state | `swift test --filter 'EchoTests.MainPageStateTests'` | rc 0; **19 executed, 0 failures** | `g2-MainPageStateTests.log` summary |
| G2 flow | `swift test --filter 'EchoTests.AppStoreFlowTests'` | rc 0; **21 executed, 0 failures** | `g2-AppStoreFlowTests.log` summary |
| Full | `swift test` | rc 0; **298 executed, 0 failures, 0 skips**; `Test Suite 'All tests' passed` | `full-test.log:680-683` |
| Discovery | `swift test list \| grep -c 'EchoTests\.'` | **298** (baseline 269; expected ≥298) | `discovery-count.txt`; `test-list.log` |
| Individual new regressions | `swift test --filter '…/testParentDirectoryPermissionDenialIsUnreadableAndFailsClosed'`, `…/testFilePermissionDenialIsUnreadableAndFailsClosed'` | 1 executed / 0 failures each, `passed` lines present | command output captured in this report; `gate-summary.log` |

No filter executed 0 tests. No `skipped`/`XCTSkip`/failure line appears in the full log. The only “error” text is the baseline synthetic 401/429 provider-fixture output, not a test failure.

## Test integrity and preservation

- **Baseline 269 method names at `c1053c5`; current 298; `comm -23` shows zero missing.** Added 29 methods. Baseline per-file deltas in changed files: `AppStoreFlowTests` 16→21 (+5 new names, no rename), `MainPageStateTests` 12→19 (+7 new names, no rename); `MainPageRuntimeTests` 10→10 and `MainPageIntegrationTests` 13→13 have **no method-name delta** (fixture initializer changes only). The new `TranscriptionHistoryStoreTests` contributes 17. Evidence: `test-preservation.log`.
- `git diff HEAD -- Tests` shows only additive hunks plus the two fixture-initializer field additions (`MainPageRuntimeTests.swift:321-401`, `MainPageIntegrationTests.swift:677-682`); no baseline test body was changed, deleted, renamed, or weakened.
- No `XCTSkip`, `XCTExpectFailure`, or `sleep(` in the changed/new test files or added hunks; the full log has no skip line.
- New tests are behavior tests: they drive the real actor over unique `TestPaths` directories and assert exact document keys/bytes/counts/file existence/reloads, not just return values. The two permission regressions assert the actual permission-denied behavior (and would fail, not skip, on a filesystem that ignores POSIX mode bits).
- No real user directory, pasteboard, microphone, TCC, login, provider, or network call is introduced: no `NSPasteboard` in `Tests/EchoTests`; the store's `defaultFileURL` is touched only for path-component assertions (`TranscriptionHistoryStoreTests.swift:399-400`), and `~/Library/Application Support/Echo/transcription-history.json` does not exist after the run. The runtime/integration fixtures use run-owned `TestPaths` stores and spy sinks. No test-only bypass (`ProcessInfo`/`ECHO_TEST`/`#if DEBUG`/getenv) exists in the new store or tests.
- Permission tests clean up in teardown (`defer` restoring `0o644`/`0o755`), and the full suite left no `000` dirs/files under the run root.

## Diff integrity and scope

`git status --porcelain` shows exactly the 9 expected paths:

| Status | Path |
|---|---|
| `M` | `Sources/superwhisper/AppState.swift` |
| `M` | `Sources/superwhisper/AppStore.swift` |
| `M` | `Sources/superwhisper/MainPageRuntime.swift` |
| `M` | `Tests/EchoTests/AppStoreFlowTests.swift` |
| `M` | `Tests/EchoTests/MainPageIntegrationTests.swift` |
| `M` | `Tests/EchoTests/MainPageRuntimeTests.swift` |
| `M` | `Tests/EchoTests/MainPageStateTests.swift` |
| `??` | `Sources/superwhisper/TranscriptionHistory.swift` |
| `??` | `Tests/EchoTests/TranscriptionHistoryStoreTests.swift` |

- `git diff HEAD --stat`: 7 files, 295 insertions, 3 deletions; new files add 783 lines. `git diff HEAD --check`: rc 0.
- No `Package.swift`, README, `docs/SETUP.md`, `AGENTS.md`, `devlogs.md`, spec, `.hai`, `docs/transcription-history-spec.md`, UI, `DictationController.swift`, `TextPaster`, or `EchoMainMenu.swift` change. The only modified source files are `AppState`/`AppStore`/`MainPageRuntime`; no output-path/UI change.
- **No new `do`/`catch`:** diff-scoped grep over `Sources` **and** `Tests` added lines returned none; `grep '\bcatch\b'` over both new files returned none. The new code uses `try?`/`Result { try … }` consistent with repo style, no `do/catch`.
- New-file SHA-256: `TranscriptionHistory.swift` `586fadca476356989aac0d82bf55215ee9b603c73df1e1e43a37c97d8464a3a2`; `TranscriptionHistoryStoreTests.swift` `4acdf71e842a26f6499da2cbef1f006e4077cb846ff165c15928dca297f640ec`.
- Nothing staged (`git diff --cached --stat` empty); HEAD `8c4b1a7` equals upstream; 0 commits ahead. No commit/push.

## Store contract trace (M1)

| Requirement / clause | Verdict | Evidence |
|---|---|---|
| §4.1 version-1 document, keys `id`/`recorded_at` number/`text` | PASS | `TranscriptionHistory.swift:3-19,133-136,332-337`; tests `:38-62,119-133` |
| §4.1 newest-first, cap 1000, FIFO drop-oldest, dropped id logged | PASS | `:180-211,340-349`; tests `:64-98,77-98`; log test `:408-423` |
| §4.1 load re-sort `(time desc, document order)`, cap in memory only, never writes | PASS | `:237-293`; tests `:100-117,425-432` |
| §4.1 absent file = empty readable, no create on load | PASS | `:238-240`; test `:135-145`; probe G1-G2 |
| §4.1 corrupt JSON / unknown version / non-file path = unreadable; append/clear fail closed; bytes preserved | PASS | `:241-245,261-268,299-310`; tests `:147-202`; probes C/D/E |
| §4.1 permission denial (parent, file, stat/read errors) = unreadable; never overwrite/truncate/replace/delete | **PASS (fixed)** | `:247-318`; tests `:227-325`; probes A/B/I; exact r1 replay |
| §4.1 read-only dir = `.writeFailed`, memory unchanged | PASS | `:332-338`; test `:204-225` |
| §4.1 atomic whole-document write | PASS by implementation | `:332-338` (`Data.write(options:.atomic)`) |
| §4.2 clear empty doc / idempotent / creates absent / unreadable fail | PASS | `:213-224`; test `:344-372` |
| §4.2 first access validates (append/clear cannot bypass) | PASS | `:226-231`; probe I1-I5 |
| §4.2 `fileURL` on every snapshot path | PASS | `:233-235`; tests `:60,142,156,171,185,389-406` |
| §4.5 trim, whitespace-only/duplicate-id/non-finite validation | PASS except the carried false-failure signal | `:180-193,269-292`; tests `:327-342,374-387`; M1R2-001 |
| §4.5 no transcript text in logs/status | PASS | log test `:408-423`; `HistoryStatusText` has no text |
| R-001 full text/cap | PASS | tests above |
| R-002 newest/FIFO | PASS | tests above |
| R-004 Clear | PASS (store/state portion) | tests `:344-372`, `MainPageStateTests.swift:331-357` |
| R-005 persistence/load | PASS | round-trip/reload tests |
| R-010 commit-before-claim/failure surface/no overwrite | PASS at M1 store/state level; transcript-driven claim is M2 | append returns success only after `write`; permission no-overwrite verified; M2 owns dictation status |
| R-003/R-007/R-008 dictation save/output | Deferred to M2, no M1 change | `AppStore.swift:57`; M2 handoff |
| R-009 copy sink | Partial: sink/effect exists; M3 UI/test | `MainPageRuntime.swift:329-334,486-490`; M1R2-003 |
| R-006 tab | Partial: transient `MainTab` default/no effects; UI is M3 | `AppState.swift:52-55,78-79`; `AppStore.swift:86-88`; tests |
| R-011/R-012 preservation | PASS | 298/298, 269 baseline names retained, no UI change |
| R-013 docs | Deferred M4 | no doc change |

## State/reducer trace (M1)

| Contract | Verdict | Evidence |
|---|---|---|
| `MainTab` default `.setup`; tab event no effects | PASS | `AppState.swift:52-55,78`; `AppStore.swift:86-88`; `MainPageStateTests.swift:261-271`; `AppStoreFlowTests.swift:228-237` |
| `historyLoaded` copies entries/cap/condition/fileURL, clears status | PASS | `TranscriptionHistory.swift:56-62`; `AppStore.swift:89-91`; tests `MainPageStateTests.swift:273-296`, `AppStoreFlowTests.swift:239-263` |
| clear request → `.clearHistory`; success/failure state/status | PASS | `AppStore.swift:92-96`; tests `MainPageStateTests.swift:331-357`, `AppStoreFlowTests.swift:265-301` |
| copy request emits exactly `.copyHistoryText(entry.text)` | PASS | `AppStore.swift:97-98`; tests `MainPageStateTests.swift:349-350`, `AppStoreFlowTests.swift:302-310` |
| copy completion status | PASS (entry deliberately ignored; M1R2-003 for M3 identity) | `AppStore.swift:99-101`; tests `:351-356`, `:311-316` |
| duplicate entry id idempotent | PASS at projection helper; event-level M2 | `TranscriptionHistory.swift:91-95`; `MainPageStateTests.swift:309-312`; M1R2-002 |
| `.failed(.writeFailed)` keeps entries/status; `.failed(.unreadableExistingFile)` flips condition | PASS | `TranscriptionHistory.swift:65-73`; tests `MainPageStateTests.swift:317-329` |
| no reducer I/O, no status-string parsing | PASS | `MainPageStateTests.swift:378-394`; grep of reducer |
| `statusText` lifecycle (§4.3) | PASS literally; no save clear (accepted M1 choice) | `TranscriptionHistory.swift:56-89` |
| SD-008 four insertion/history combinations | Deferred M2 (requires typed `DictationOutcome`) | M2 scope; M1R2-002 |

## Runtime composition trace (§3.2/SD-016 at M1)

| Contract | Verdict | Evidence |
|---|---|---|
| `MainPageDependencies` gains concrete store + sink | PASS | `MainPageRuntime.swift:38-39`; both test fixture initializers updated |
| `.live()` constructs exactly one store at `defaultFileURL` | PASS | `MainPageRuntime.swift:430-432,485` |
| `.live()` NSPasteboard sink; only explicit Copy writes | PASS | `MainPageRuntime.swift:486-490`; no `NSPasteboard` in tests |
| `start()` awaits load and sends `.historyLoaded` before first render/refresh/monitor | PASS by inspection; no M1 test (M1R2-004) | `MainPageRuntime.swift:72-84`; `send` renders before effects |
| clear effect once through store + completion | PASS | `MainPageRuntime.swift:324-328` |
| copy effect once through sink + completion (ordinary entry) | PASS; duplicate/stale WARN | `MainPageRuntime.swift:329-334` |
| no double-send/leak | PASS for the normal path | one `.historyLoaded` send at start guarded by `didStart`; one completion per effect |
| `makeController` store-backed composition | **Deferred to M2** by approved milestone chunking (M1 excludes output path); non-silent | `MainPageRuntime.swift:467-472`; `spec-approved.json` M2 scope; single store instance comment `:429-431` |

## M1 requirement trace coverage

- **M1 scope** (from `docs/evidence/INT-018/spec-approved.json` milestone chunking): new `TranscriptionHistory.swift`; `AppState`/`AppStore` history projection+events+effects; new store tests; state/flow extensions; **no output-path or UI change**. The reviewed tree matches this scope exactly (9 paths).
- **Done gates for M1:** G1 (`swift build`) PASS; G2 (`TranscriptionHistoryStoreTests`, `MainPageStateTests`, `AppStoreFlowTests`) PASS with nonzero executed tests (17/19/21); full suite 298/298; 269 baseline names retained (SD-015). G0 authority/workspace PASS. G7 discovery/full PASS. Release build (G8) is not an M1 gate; no release run performed.
- **T-001** store assertions: covered (document shape, cap/FIFO/tie/order, round-trip, absent/read-only/corrupt/unknown/non-file/permission, clear idempotence, validation, `fileURL`, log privacy, load-read-only).
- **T-004** M1 half: covered (tab default/no effects, historyLoaded, clear/copy effects/status, failure handling, no reducer I/O/string parsing). The `.dictationUpdated`/`.saved` half and the four SD-008 combinations remain M2 (M1R2-002), consistent with the M2 scope.
- **T-002/T-003/T-005/T-006/T-007** (UI/output/integration) are M2/M3/M4 by the approved chunking; not M1 gates and not claimed here.
- **F-006** ordering is correct by inspection; its test is M2/M3 (M1R2-004).

## Why `PASS_WITH_WARN` (M1 done-gate justification)

- The r1 `CODE_BLOCKER` is fixed and independently reproduced as fixed; no data-loss path remains for the tested permission/corruption/path cases.
- G1 compiles, G2's three filters pass with nonzero counts (17/19/21), the full suite is 298/298 with 0 failures/skips, and all 269 baseline method names remain (spec preservation, SD-015). Diff integrity holds: exactly 9 paths, no forbidden files, no added `do/catch`, no skips/sleeps, clean `--check`, nothing staged/committed.
- The four residual WARNs are explicitly assigned to M2 (M1R2-001, M1R2-002) and M3 (M1R2-003, M1R2-004); two are declared milestone boundaries in the approved chunking, and none is an M1 store/state contract violation. The r1 NITs are fixed.
- Explicit residual for acceptance: M1 accepts a store whose defensive empty/non-finite guard reports the spec-fixed `.writeFailed` (logged truthfully) until M2 enforces the seam precondition; it accepts that the dictation-driven history fold and the launch-ordering/copy-identity tests land with M2/M3. M1's own contracts (§4.1/§4.2/§4.3/§4.5 store/state, T-001, T-004 M1 half) are satisfied.

## Commands run (exact; cwd = worktree unless noted)

```bash
python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$PWD"
(cd .hai && npm run validate-state -- state.yaml)
shasum -a 256 .hai/state.yaml docs/transcription-history-spec.md
git status --porcelain=v1
git diff HEAD --name-status
git diff HEAD --stat
git diff HEAD --check
git diff --cached --stat
git ls-files --others --exclude-standard
git rev-parse HEAD '@{u}'
git rev-list --count '@{u}..HEAD'
git -C /Users/rawhad/1_Projects/personal_projects/superwhisper status --porcelain

export ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-018/m1-review-r2/echo-test-root"
swift build
swift test --filter 'EchoTests.TranscriptionHistoryStoreTests'
swift test --filter 'EchoTests.MainPageStateTests'
swift test --filter 'EchoTests.AppStoreFlowTests'
swift test
swift test list | grep -c 'EchoTests\.'
swift test --filter 'EchoTests.TranscriptionHistoryStoreTests/testParentDirectoryPermissionDenialIsUnreadableAndFailsClosed'
swift test --filter 'EchoTests.TranscriptionHistoryStoreTests/testFilePermissionDenialIsUnreadableAndFailsClosed'

# r1 exact-scenario replay: compile r1 probe sources against the fixed actual store
swiftc -parse-as-library Sources/superwhisper/TranscriptionHistory.swift logs/.../m1-review-r1/permission-store-probe/probe.swift -o logs/.../m1-review-r2/r1-scenario-replay/permission-store-probe
swiftc -parse-as-library Sources/superwhisper/TranscriptionHistory.swift logs/.../m1-review-r1/permission-clear-probe/probe.swift -o logs/.../m1-review-r2/r1-scenario-replay/permission-clear-probe
swiftc -parse-as-library Sources/superwhisper/TranscriptionHistory.swift logs/.../m1-review-r1/empty-append-probe/probe.swift -o logs/.../m1-review-r2/r1-scenario-replay/empty-probe
# run each with a fresh run-owned directory under m1-review-r2/r1-scenario-replay/

# fresh independent probe (actual store + stub EchoLogger)
swiftc -parse-as-library Sources/superwhisper/TranscriptionHistory.swift logs/.../m1-review-r2/permission-probe/probe.swift -o logs/.../m1-review-r2/permission-probe/probe
logs/.../m1-review-r2/permission-probe/probe "$PWD/logs/.../m1-review-r2/permission-probe/run"

# diff-scoped catch/skip/sleep audits (Sources + Tests + new files)
git diff HEAD -U0 -- Sources Tests | grep -E '^\+[^+].*\bcatch\b'
git diff HEAD | grep -E '^\+.*(XCTSkip|XCTExpectFailure)'
grep -rnE '\bsleep\(|XCTSkip|XCTExpectFailure' Tests/EchoTests/TranscriptionHistoryStoreTests.swift Tests/EchoTests/AppStoreFlowTests.swift Tests/EchoTests/MainPageStateTests.swift
find "$PWD/logs/hai-build-loop/INT-018/m1-review-r2/echo-test-root" -type d -perm 000
find "$PWD/logs/hai-build-loop/INT-018/m1-review-r2/echo-test-root" -type f -perm 000
```

## Evidence index

| Artifact | Purpose |
|---|---|
| `m1-review-r2.md` (this file) | round-2 verdict and full trace |
| `logs/.../m1-review-r2/workspace-authority.log` | worktree identity, state validator, state/spec hashes, `seq-1482`, source checkout clean |
| `logs/.../m1-review-r2/scope.log` | 9-path status, diff stat, staged/untracked, HEAD/upstream/ahead, new-file hashes, forbidden-path grep |
| `logs/.../m1-review-r2/test-preservation.log` | 269 baseline names, 298 current, zero missing, +29, per-file deltas, no skip markers |
| `logs/.../m1-review-r2/g1-build.log` | G1 |
| `logs/.../m1-review-r2/g2-*.log`, `gate-summary.log` | G2 counts, full suite, discovery 298 |
| `logs/.../m1-review-r2/full-test.log` | 298/298, 0 failures/skips |
| `logs/.../m1-review-r2/discovery-count.txt` | discovery = 298 |
| `logs/.../m1-review-r2/permission-probe/probe.swift`, `probe.log` | fresh 54-check independent probe (parent/file 000, first access, dir/decode/unknown/ENOTDIR/absent/race) |
| `logs/.../m1-review-r2/r1-scenario-replay/permission-store-probe.log` | exact r1 append-overwrite scenario now fails closed, bytes preserved |
| `logs/.../m1-review-r2/r1-scenario-replay/permission-clear-probe.log` | exact r1 clear-overwrite scenario now fails closed, bytes preserved |
| `logs/.../m1-review-r2/r1-scenario-replay/empty-append.log` | M1-002 current behavior: `.writeFailed` + distinct reason logs, no file |
| `logs/.../m1-review-r2/g2-*.log`, individual test output | 17/19/21 executed, 0 failures; new permission tests pass individually |
| `logs/.../m1-review-r1/*` | predecessor evidence (not trusted; the relevant probes were recompiled/re-run against the fixed source) |

## Verdict rationale

`PASS_WITH_WARN`. The only r1 blocker is genuinely fixed and independently re-verified against the actual fixed store, including the exact r1 overwrite sequence, both permission modes, first-access mutations, and directory/decode/race edges. Both r1 NITs are fixed, the build and all required filters and the full suite pass (298/298, 0 skips), all 269 baseline test names survive, and the diff is exactly the approved M1 path set with no added `do/catch`, skips, sleeps, or forbidden file changes. The remaining WARNs are explicit, owned M2/M3 residuals (seam guard precondition, dictation-driven transitions, copy identity/completion, launch-ordering test); they do not violate M1's store/state contract and do not block the M1 done-gates.

## Reviewer file-edit confirmation

I edited **no** product source, test, spec, `.hai`, README, SETUP, AGENTS, devlogs, package, UI, `DictationController`, or `TextPaster` file. The only writes were reviewer-owned report/evidence artifacts under `logs/hai-build-loop/INT-018/m1-review-r2/` and this report. `git status --porcelain` after all work remained exactly the 9 reviewed paths; `logs/` is git-ignored.
