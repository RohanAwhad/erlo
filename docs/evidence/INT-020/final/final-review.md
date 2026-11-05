VERDICT: PASS

# INT-020 — final independent integrated review

Reviewer: independent final-review agent (no prior role in this run). Every claim below was re-derived
from the tree, the commits and commands run at review time; no prior report, builder claim or cached
result was trusted. Reviewed 2026-11-05, session `session-6efac402-fdb9-406f-9935-0ca902b6af06`.

## Scope and identity (re-derived)

- worktree `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`,
  branch `hai/INT-020-dictation-shortcut`, base `9a268e5442a35285aad2f26ac46689427d019633`, HEAD
  `2531ef67ed063c2bebc16aecf4b691cb084ad697`.
- `worktree.py verify` → exit 0, all four identity fields match, `"source_changes": []`.
- `.hai/state.yaml` sha256 `9c427a0c…fad`, 1365 lines; validator (both the skill copy and the worktree's own
  `bun .hai/scripts/validate-state.ts`) prints exactly
  `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`.
- `docs/dictation-shortcut-spec.md` sha256 `4c3a790c…2d87`, 942 lines.
- `git status --porcelain` empty at start and end of review. Only write made by this review:
  the git-ignored `logs/hai-build-loop/INT-020/` evidence directory (`.gitignore:9`).
- All eleven suites, the full suite, all 23 G8 use cases and every static gate were re-run on this tree.

## Findings

### F-001 — WARN — the tracked M3 r2 review copy is a stale mid-write snapshot

- **Evidence:** `cmp docs/evidence/INT-020/m3/m3-review-r2.md logs/hai-build-loop/INT-020/m3-review-r2.md`
  → differ. Tracked: 218 lines, sha `52b6fce7…`; raw: 231 lines, sha `87d03f0a…`. The raw report itself
  says (lines 33–53) that the indexed copy "is a **stale 218-line snapshot** taken mid-write … the
  authoritative final report is this 231-line copy" and asks the orchestrator to refresh it;
  `git show --stat 2d19484` shows the 218-line copy was committed. The delta is the
  `## Post-review tree movement` section (post-commit gate re-run at `2531ef6`) plus citation/paragraph
  fixes. Verdict (`PASS`), findings `M3R2-001/002/003`, gate results (9/8/6/9/19/31/24/23/8/26/25,
  397/0/0) and the documentation-accuracy table are identical in both copies.
- **Impact:** the tracked audit trail is a superset-free subset: it omits the post-commit verification but
  claims nothing the final tree contradicts. No gate, verdict or behavioural claim changes, and every
  number it reports was independently reproduced at final HEAD by this review.
- **Correction (doc-only, non-blocking):** re-copy the 231-line raw report over the tracked file so the
  delivered evidence set is faithful to the reviewer's final deliverable.

### F-002 — NIT — devlogs labels M2 round 1 `FAIL`; the artifact says `PASS_WITH_WARN`

- **Evidence:** `devlogs.md:475` ("M2 r1 FAIL, r2 FAIL, r3 FAIL …, r4 **PASS**") vs
  `docs/evidence/INT-020/m2/m2-review-r1.md:1` (`VERDICT: PASS_WITH_WARN`) and `:447`.
- **Impact:** conservative mislabel (overstates failure), inherited from the round-1 correction wording.
  Does not alter the M3-001 substance (r3 FAIL / r4 PASS / boundary pair / `9bdf232` attribution are
  correct). Already disclosed as `M3R2-001`.
- **Correction:** `M2 r1 PASS_WITH_WARN`.

### F-003 — NIT — devlogs credits count recording to the wrong residual ID

- **Evidence:** `devlogs.md:476` "Current suite counts (recorded per M2R3-003)"; `M2R3-003` is the
  `makeMonitor` pass-through, the count residual is `M2R3-004` (`m2-review-r3.md:318-319`).
- **Impact:** none on counts, which are correct and reproduced. Disclosed as `M3R2-002`.
- **Correction:** cite `M2R3-004`.

### F-004 — NIT — the G8 evidence names two methods by their pre-rename names

- **Evidence:** `docs/evidence/INT-020/m3/m3-integration.md` UC-001/UC-002 rows name
  `testUC004CaptureActiveGateBlocksInstalledMonitorThroughDelegate` /
  `testUC004CaptureCompletionSuppressionBlocksTheHeldChordThroughDelegate`; the current methods are
  `MainPageIntegrationTests.swift:694` `testShortcutCaptureGateBlocksTheInstalledMonitorThroughDelegate`
  and `:734` `testShortcutCompletionSuppressionBlocksTheHeldChordThroughDelegate`. The file is a
  pre-commit snapshot (HEAD `9bdf232`, 270/10), so its names were true then. Disclosed as `M3R2-003`.
- **Verification:** this review re-ran all 23 use-case filters under the current names → 23 executed,
  23 exit 0, 0 failures (`final-review-tests/g8-usecases.txt`).
- **Correction:** add the rename mapping in a future addendum (the reviewer may not edit evidence files).

### F-005 — NIT — one new force-`try` in test cleanup

- **Evidence:** `Tests/EchoTests/MainPageIntegrationTests.swift:1312`
  (`let remaining = try! FileManager.default.contentsOfDirectory(…)`), added by this run.
- **Impact:** none — not a `try`/`catch` or `do`/`catch` block, so `C-002` is unaffected; the directory
  exists in the fixture lifecycle. Repo style prefers `try?` for recoverable test cleanup.
- **Correction:** optional `try?` with a fail assertion.

### F-006 — NIT — the final G7 re-evaluation is vacuous by construction

- **Evidence:** the recorded form (`m1/g7-pin-deviation.md:26-40`) captures `B=$(git rev-parse HEAD)` at
  the start of a milestone and checks `git log B..HEAD` empty; at the delivered HEAD, `B == HEAD`, so the
  devlog's "HEAD..HEAD empty" is trivially true. The literal spec pin (`HEAD == 9a268e5`) is unsatisfied
  by design.
- **Verification:** the deviation record is honest (it states the literal pin fails and why), and the
  substantive intent is proven directly by this review instead: exactly six documented run commits
  after `9a268e5`, no others; `Sources/` unchanged since `9bdf232`; `dist` absent; no install/TCC/release
  command in the run logs.
- **Correction:** at final delivery, restate G7 as the six-commit inventory rather than `HEAD..HEAD`.

## Gate execution table

| # | Command (cwd = worktree root) | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `worktree.py verify --worktree-root <worktree>` | 0 | identity match; `"source_changes": []` | same | YES |
| 2 | `shasum -a 256 .hai/state.yaml`; `wc -l` | 0 | `9c427a0c…fad`; 1365 | `9c427a0c…fad`; 1365 | YES |
| 3 | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | 0 | exact 16/71/7/18/7/10/4/59/1 summary | exact | YES |
| 4 | skill-copy `tsx scripts/validate-state.ts` on same file | 0 | identical summary | identical | YES |
| 5 | `shasum -a 256 docs/dictation-shortcut-spec.md`; `wc -l` | 0 | `4c3a790c…2d87`; 942 | same | YES |
| 6 | `git status --porcelain` (start and end) | 0 | empty | empty | YES |
| 7 | `git log --oneline 9a268e5..HEAD` | 0 | exactly `4a1eb42, 1ef5e01, 31b74ba, 9bdf232, 2d19484, 2531ef6` | six run commits | YES |
| 8 | `git diff --stat 9a268e5..HEAD` | 0 | 42 files; only `Sources/`, `Tests/`, `docs/`, `README.md`, `AGENTS.md`, `devlogs.md`, `.hai/state.yaml` | intent files only | YES |
| 9 | `git diff 9a268e5..HEAD -- .hai/state.yaml` | 0 | +23/−1, exactly 3 hunks (captured_through, H60, DEC-079/080); no other `.hai` path changed | authorized checkpoint | YES |
| 10 | `swift build` | 0 | `Build complete!` | exit 0 | YES |
| 11 | `swift test list \| grep -c 'EchoTests\.'` | 0 | 397 | 397 | YES |
| 12 | `swift test` | 0 | Executed **397**, 0 failures (0 unexpected), 0 skipped | 397/0/0 | YES |
| 13 | `--filter EchoTests.ShortcutMatcherTests` | 0 | 9 executed, 0 failures | 9 | YES |
| 14 | `--filter EchoTests.ShortcutCaptureReducerTests` | 0 | 8 / 0 | 8 | YES |
| 15 | `--filter EchoTests.ShortcutReservedClassifierTests` | 0 | 6 / 0 | 6 | YES |
| 16 | `--filter EchoTests.ShortcutPressTrackerTests` | 0 | 9 / 0 | 9 | YES |
| 17 | `--filter EchoTests.AppConfigTests` | 0 | 19 / 0 | 19 | YES |
| 18 | `--filter EchoTests.MainPageRuntimeTests` | 0 | 31 / 0 | 31 | YES |
| 19 | `--filter EchoTests.MainPageViewTests` | 0 | 24 / 0 | 24 | YES |
| 20 | `--filter EchoTests.MainPageStateTests` | 0 | 23 / 0 | 23 | YES |
| 21 | `--filter EchoTests.PasteboardInvariantTests` | 0 | 8 / 0 | 8 | YES |
| 22 | `--filter EchoTests.MainPageIntegrationTests` | 0 | 26 / 0 | 26 | YES |
| 23 | `--filter EchoTests.AppStoreFlowTests` | 0 | 25 / 0 | 25 | YES |
| 24 | family-B token grep over `Sources Tests` | 0 | 8 hits, all in `PasteboardInvariantTests.swift` (table `:134-139`, probe `:923,926`) | guard only | YES |
| 25 | guard `shasum` + `git show 9a268e5:…` + `git status --` | 0 | `3be0d7ddd386…248a` both; status clean | base-identical `3be0d7d…` | YES |
| 26 | `grep -rn NSPasteboard Sources` now vs base | 0 | 2 vs 2; no hit in the tracked diff | no new site | YES |
| 27 | C-002: added lines `catch`/`do {`; whole-tree `catch` counts | 0 | 0 added; 9 now = 9 base; `try!` in `Sources` 0 = 0 | no new block | YES |
| 28 | `git diff Package.swift`; `git diff --name-status -- Sources Tests` | 0 | empty; only `A DictationShortcut.swift`, `A DictationShortcutTests.swift` | no dep/target change | YES |
| 29 | `test -e dist` | 1 | absent | absent | YES |
| 30 | G6 greps (README/SETUP/AGENTS/devlogs) | 0 | right Option always presented as default; SETUP documents `dictation_shortcut`; AGENTS has exactly one `DictationShortcut.swift` line (`:16`) and zero right-Option matches | G6 | YES |
| 31 | `cmp` tracked G8 vs `logs/…/m3-integration.md` | 0 | identical (158 lines, both tracks) | identical | YES |
| 32 | 23 targeted G8 use-case filters (current names) | 0 each | 23/23 pass, 0 failures | 23/23 | YES |
| 33 | tracked-vs-raw evidence `cmp` (m1 r1/r2, m2 r1–r4, m3 r1, spec r1–r4) | 0 | 13/13 identical | identical | YES |
| 34 | tracked-vs-raw `cmp` m3 r2 | 1 | 218-line tracked vs 231-line raw | see F-001 | NO (WARN) |
| 35 | test-line audit `git diff 9a268e5..HEAD -- Tests` | 0 | 13 deleted lines accounted: 2 mandated §11.1 expectations (`AppStoreFlowTests:65`, HUD hint), 1 strengthening (History empty `isEmpty`→exact equality), 10 mechanical fixture/wiring renames; no test method deleted or skipped | additive only | YES |
| 36 | `grep XCTSkip` now vs base | 0 | one pre-existing `MainPageViewTests:32`, not triggered (0 skipped) | none added | YES |
| 37 | secrets / live-action scans (diff, evidence, run logs) | 0 | no key/token/BEGIN match; no `install_app.sh`, `tccutil`, `launchctl`, `package_release.sh` executed; no `URLSession`/real provider in the integration region; `GlobalShortcutMonitor` only constructed with injected state and `stop()`-only | offline | YES |

## Requirement coverage (final tree)

| Req | Realization (code) | Executable evidence | Status |
|---|---|---|---|
| R-001 | `DictationShortcut.swift:171` default; `:238-243` unreadable/default → rightOption; `Transcriber.swift:83` absent→`.default` | `AppConfigTests/testAbsent…`, `MainPageRuntimeTests/testMonitorIsBuiltWithRightOptionByDefault`, `MainPageStateTests/testDefaultCopyMatchesBase…` | PASS |
| R-002 | `DictationShortcut.swift:75-127` nine bindable modifier keys (`fn`=63), `:181-194` factories, `:191-193` Caps Lock 57 excluded, no pre-block path | `ShortcutMatcherTests/testFunctionKeyBindingIsBindableAndExact`, `testMultiModifierOnlyBinding`; `ShortcutCaptureReducerTests` (8) | PASS |
| R-003 | `DictationShortcut.swift:211-220` exact begin (sided set + flag set; key case exact flags + key), `:223-230` end on bound-key release only; `ShortcutPressTracker:280-325` mid-hold extra modifier neither ends nor restarts | `ShortcutMatcherTests/testExtraModifierNegativeControl…`, `ShortcutPressTrackerTests/testExtraModifierMidHold…` | PASS |
| R-004 | `EchoWindowController.swift:337-407` record/cancel gate, `:348-370` typed start failure; `HotkeyMonitor.swift:316-361` local monitor returns `nil` (consumes); reducer Escape = 53 (`DictationShortcut.swift:360`) | `MainPageViewTests/testCaptureRecordingStateAndCancelRestore`; `ShortcutCaptureReducerTests` (8) | PASS (consumption proven by inspection + live MV-002 NOT RUN) |
| R-005 | `Transcriber.swift:223-255` flock RMW preserving siblings, `:257-277` atomic write, `:326-430` lenient `PersistedDictationShortcut` (encode omits `is_valid`) | `AppConfigTests` (19: default, round-trip incl. `fn`, siblings, unusable, reset, concurrent) | PASS |
| R-006 | `MainPageRuntime.swift:180-207` forced rebuild + suppression; `:325-406` deferral at `:331` while `sessionInFlight`; `:392-397` one-shot consume | `testShortcutSaveDuringLiveSessionDefersRebuildUntilRelease`, `testUnchangedShortcutSaveDuringLiveSession…` | PASS |
| R-007 | `AppState.swift:131-135` status, `:184-200` idle line (defaulted `shortcut:`); `SetupState.swift:160-180` guidance; `AppStore.swift:147-160` threading; UI card copy | `MainPageStateTests` (3), `MainPageViewTests` (4), `AppStoreFlowTests:65` | PASS |
| R-008 | `DictationShortcut.swift:456-490` table/classifier; `MainPageRuntime.swift:194-196` one log at save; `EchoWindowController.swift:446` advisory | `ShortcutReservedClassifierTests` (6); reserved-save + hand-edit sections of `MainPageRuntimeTests` | PASS |
| R-009 | `MainPageRuntime.swift:43-…` `HotkeyDiagnostics`, `:131-132` unreadable log once, `:688-695` live diagnostics; `EchoWindowController.swift:432-446` write-failure/unreadable/warning surfaces | all four surfaces: `testDiagnosticsReportTheEffectiveShortcut`, `testShortcutSaveFailureRendersBesideControl`, `testShortcutCardShowsDefaultAndSavedBinding`, `testUnusableShortcutFieldIsReported…` | PASS |
| R-010 | `MainPageRuntime.swift:202-207` reset; `EchoWindowController.swift:89,341-346` Reset control | `MainPageIntegrationTests/testUC008Reset…`, `AppConfigTests/testShortcutResetOmitsField` | PASS |
| R-011 | no unrelated product change: `Sources` diff since `9bdf232` empty; disclosed deltas only (HUD `:91`, History `:12`, status append, blocker naming, two case fixes) | full suite 397/0/0; `git diff` audit | PASS |
| R-012 | `README.md:13,62`; `docs/SETUP.md:22,33,263,404,451-455`; `AGENTS.md:16` | G6 chained greps (row 30) | PASS |
| C-001 | guard byte-identical `3be0d7d…`; token grep guard-only; no `NSPasteboard` added (2=2) | rows 24–26 | PASS |
| C-002 | 0 added `catch`/`do{}`; 9=9 total `catch`; no `try!` in `Sources` | row 27 | PASS |
| C-003 | offline: no `URLSession`/provider in the new integration region; monitor fixtures injected, real monitor never started | row 37 | PASS |
| C-004 | `Package.swift` untouched; two new files in the existing `Echo` target | row 28 | PASS |
| C-005 | `devlogs.md:472-480` INT-020 entry present, factual apart from F-002/F-003 NITs | row 30 + findings | PASS |

No requirement lacks a realization or a test. No test is tautological or source-text-only: the new suites
assert observable values (monitor counts/stop counts, config bytes, rendered strings, state projections),
and every sampled negative control can fail.

## Milestone / verdict consistency

| Milestone | Recorded verdicts | Boundary in evidence | Consistent? |
|---|---|---|---|
| M1 | r1 `PASS_WITH_WARN` (`m1-review-r1.md:1`), r2 `PASS_WITH_WARN` (`r2:1,270`), both reviewed at `4a1eb42` | `1ef5e01` carries the reviewed M1 content | YES |
| M2 | r1 `PASS_WITH_WARN` (`m2-review-r1.md:1,447`), r2 `FAIL` (`M2R2-001`), r3 `FAIL` (`M2R3-001`), r4 `PASS` (`m2-review-r4.md:1`) | `31b74ba` + `9bdf232` (`m2-review-r4.md:237-238`) | YES |
| M3 | r1 `FAIL` (`M3-001`: devlog false r3-PASS claim), r2 `PASS` (`m3-review-r2.md:1`) | `2d19484` (+ `2531ef6` evidence index; `Sources` unchanged) | YES |

The M2 premature-commit correction is accurate and complete: `git log --format` shows `31b74ba` at
01:52:30 and `9bdf232` at 02:19:10; `git show --stat 31b74ba` contains the 249-line `m2-review-r3.md` PASS
draft, while `9bdf232` replaces it with the 351-line-changed FAIL report, adds `m2-review-r4.md` (280
lines), adds `boundary-correction.md`, and carries the runtime fix (`MainPageRuntime.swift` +35/−,
`AppStore.swift`, two test files). The record names the premature commit, the wrong acceptance label, the
fix and the deferred r4 acceptance, and does not hide the process violation.

## Delivery integrity

- **Commits:** exactly the six expected run commits, in order, none extra (`git log 9a268e5..HEAD`).
- **Scope:** 42 paths, all inside the intent's source/test/doc/evidence surface plus the single authorized
  `.hai` checkpoint. `Package.swift`, `scripts/`, `dist/`, other sources untouched.
- **`.hai` delta:** `+23/−1` across exactly three hunks — `captured_through`, `H60`, `DEC-079`/`DEC-080`;
  every base INT-020 record is byte-identical. Matches `spec-approved.json` and
  `source-reconciliation.md`.
- **Test integrity:** `336 → 397` discovered (+61 methods; spec minimum 47). The 13 deleted test lines are
  fully accounted: the two §11.1-mandated expectation changes, the one disclosed strengthening replacement
  (History empty state `isEmpty` → exact binding-neutral equality), and ten mechanical
  fixture/wiring/`MainPageMonitorFixture`→`ShortcutMonitoring` renames. No method deleted, renamed away,
  skipped or weakened; no `XCTSkip`/`XCTExpectFailure` added; the pre-existing `XCTSkip` guard never fired
  (0 skipped).
- **No live action:** `dist` absent; no installer/TCC/launchctl/release command in the run logs; no live
  provider call (the `OpenAI API error (…)` lines are canned fixtures, `OpenAITranscriberTests.swift:64-83`
  and `MainPageIntegrationTests.swift:571`); integration HTTP is the in-process `ReviewHTTP`; the two
  `GlobalShortcutMonitor` constructions use injected key/flag state and are never `start()`ed. No secret or
  env value in the tracked diff or evidence. `MV-001`…`MV-007` are declared **NOT RUN** in
  `spec-approved.json`, `m3-integration.md` and `devlogs.md:479`.

## Residual / disclosure audit

| Residual | Disclosed where | Accurate? | Hidden blocker? |
|---|---|---|---|
| `M2R4-001` open NIT (latch-clear/exactly-once edges lack committed regression) | `m2-review-r4.md`, `devlogs.md:480` | yes, NIT; the one-shot behaviour is otherwise covered by `testUnchangedShortcutSave…` | no |
| `M2R4-002` open NIT (SD-007 mechanism wording split) | same | yes, doc-only | no |
| `M2R2-002`, `M2R2-004`, `M2R3-003`, `M2R3-004` accepted NITs | `m2-review-r4.md`, `devlogs.md:480` | yes | no |
| `M2-006` (pre-held `fn` seed) live-only premise | `m2-review-r4.md`, README | yes, needs MV-001/003/007 | no |
| `M1R2-001` accepted WARN (single-owner monitor / poll `keyState` authority) | `m1-review-r2.md` | yes, explicitly live-only | no |
| G7 literal-pin deviation | `m1/g7-pin-deviation.md`, `devlogs.md:477` | yes (honest, states the pin fails) | no |
| Source-checkout drift (two advances + ID renumbering) | `spec/source-reconciliation.md`, `spec-approved.json` | yes; re-verified `source_changes: []` | no |
| Delivery note: source checkout lacks this run's `H60`/`DEC-079`/`DEC-080` | `source-reconciliation.md` delivery note, `spec-approved.json` | yes: source `.hai/state.yaml` `d9edfe8f…` (1523 lines) has zero hits for those IDs and 13 for INT-021/022; the source is now clean at `ce27890` (`be3e4f2` + the formerly uncommitted `d9edfe8f` content), so the reconciliation narrative's commit point moved but the content claim holds | no |
| M2 premature commit | `m2/boundary-correction.md` | yes, complete | no |
| M3 tracked r2 copy staleness | raw `m3-review-r2.md:33-53` only | yes, but the tracked copy was not refreshed | no (F-001 WARN) |

`M2R3-001`, `M2R3-002`, `M2R3-005` are recorded closed by the r4 review and are confirmed fixed here
(`MainPageRuntime.swift:185-199`, `:333-338`, `:360-364`).

## Honesty checks

- `devlogs.md:474-480` is factual on every material claim: spec r4 PASS and pins, M1/M2 commits, r3
  FAIL/`M2R3-001`, r4 PASS, the boundary pair, `9bdf232` as the fix, suite counts (31, 397), 397/0/0,
  the residual list and the absence of any live claim. Two NIT-level labelling errors remain (F-002,
  F-003); neither adds a PASS or understates a failure.
- No evidence file claims a live check. `m3-integration.md` marks UC-003/005/008 as "partial" and lists
  the residual human checks rather than overclaiming.
- 13 of 14 tracked evidence copies are byte-identical to their raw logs; the exception is disclosed by
  the raw reviewer itself (F-001).

## Final delivery statement

- **Spec accepted:** `docs/dictation-shortcut-spec.md`, draft 3 revision 3c, sha256
  `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`, 942 lines, spec-review r4 `PASS`.
- **Authority:** `.hai/state.yaml` sha256 `9c427a0c…fad`, 1365 lines, validator exact
  `16/71/7/18/7/10/4/59/1`, `captured_through:
  session-6efac402-fdb9-406f-9935-0ca902b6af06#question-int020-spec-conflicts`.
- **Milestone verdicts:** M1 r1/r2 `PASS_WITH_WARN`; M2 r1 `PASS_WITH_WARN`, r2/r3 `FAIL`, r4 `PASS`
  (boundary `31b74ba` + `9bdf232`); M3 r1 `FAIL`, r2 `PASS` (boundary `2d19484`). **Final integrated
  verdict: PASS.**
- **Tests:** 397 discovered, 397 executed, 0 failures, 0 unexpected, 0 skipped, reproduced by this review
  at HEAD `2531ef6`; all eleven suites green at 9/8/6/9/19/31/24/23/8/26/25.
- **Commits:** `4a1eb42`, `1ef5e01`, `31b74ba`, `9bdf232`, `2d19484`, `2531ef6` on
  `hai/INT-020-dictation-shortcut`, base `9a268e5442a35285aad2f26ac46689427d019633`, worktree
  `.hai-worktrees/INT-020-dictation-shortcut`, tree clean at HEAD.
- **Findings:** 1 `WARN` (F-001), 5 `NIT` (F-002…F-006); zero `CODE_BLOCKER`, zero
  `SPEC_CHANGE_REQUESTED`, zero `HAI_CHANGE_REQUESTED`.
- **Remains human-owned:** `MV-001`…`MV-007` (physical install/Input Monitoring grant, real key replay,
  reserved-conflict and `fn` hold-to-talk, quit/relaunch, conflict paths) — all **NOT RUN**; the
  branch-to-`main` merge, which must carry this branch's `H60`/`DEC-079`/`DEC-080` checkpoint into the
  source project of record as a union with its INT-021/INT-022 records; refreshing the stale tracked M3 r2
  copy (F-001); and any release/packaging action.
