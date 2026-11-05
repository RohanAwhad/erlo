VERDICT: PASS

# INT-020 M3 — independent build review (round 2)

## Scope, tree and pins

Reviewed the uncommitted M3 tree after the round-1 documentation fixes, on top of accepted M2 HEAD
`9bdf232215a4bf72eb8ccad8bab14e4670767cbd` (branch `hai/INT-020-dictation-shortcut`, base
`9a268e5442a35285aad2f26ac46689427d019633`, worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`).

- `worktree.py verify`: exit 0; all four identity fields match; `"source_changes": []` (recorded and current
  source inputs identical: source-root `.hai/state.yaml` `d9edfe8f…`, `spec.md` `f0a9c357…`; the execution
  tree's authority is the newer `9c427a0c…`, as recorded in M1/M2 and the spec).
- `git status --porcelain` identical at start and end: exactly 5 modified paths — `AGENTS.md`, `README.md`,
  `docs/SETUP.md`, `devlogs.md`, `Tests/EchoTests/MainPageIntegrationTests.swift`
  (`m3-review-r2-tests/summary.txt:2-7,49-54`). 277 insertions / 14 deletions; the status block contains no
  staged and no untracked entry.
- `.hai/state.yaml` sha256 `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`, 1365 lines;
  validator exit 0 with the exact summary `valid: 16 intents, 71 decisions, 7 instructions, 18 research,
  7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`
  (`summary.txt:8-9`). Spec sha256 `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`,
  942 lines (`summary.txt:10`).
- Pasteboard guard `Tests/EchoTests/PasteboardInvariantTests.swift` clean, sha256
  `3be0d7ddd38673f5a284c8e8ba0be6f18a39bad99ae8afdd78619b60be95248a` = `HEAD` = pinned literal
  (`summary.txt:11-12`).

Since round 1 the test file changed by exactly one line: the mapping comment at
`MainPageIntegrationTests.swift:693` (the two renamed methods moved `:693→:694` and `:733→:734`; the fixture
moved `:1109→:1110` and `:1138→:1139`), and the per-file arithmetic reconciles the round-1 `270/10` with the
current `277/14` (devlogs +4, SETUP +2/−4, tests +1). No test body or assertion changed; the product
`Sources/` diff is empty.

## Findings

### M3R2-001 — NIT — devlogs labels M2 round 1 as `FAIL`; the evidence file says `PASS_WITH_WARN`

- **Ref:** `devlogs.md:475` (`M2 r1 FAIL, r2 FAIL, r3 FAIL …, r4 **PASS**`) vs
  `docs/evidence/INT-020/m2/m2-review-r1.md:1` (`VERDICT: PASS_WITH_WARN`) and `:447` ("M2 is accepted with
  the explicit residual dispositions above"), byte-identical to `logs/hai-build-loop/INT-020/m2-review-r1.md`
  (sha256 `c98f3e8e…`).
- **Assessment:** strictly inaccurate, but conservative (it overstates failure, never claims a pass) and
  inherited verbatim from the round-1 correction wording (`m3-review-r1.md:51-53` prescribed "r1/r2 FAIL").
  It does not alter the M3-001 substance: `r3 FAIL (M2R3-001)`, `r4 PASS`, boundary `31b74ba + 9bdf232` and
  the `9bdf232` fix attribution are all correct. No gate or acceptance impact.
- **Recommendation (optional, pre-commit):** `M2 r1 PASS_WITH_WARN, r2 FAIL, r3 FAIL …, r4 PASS`.

### M3R2-002 — NIT — the suite-count sentence credits the wrong residual ID

- **Ref:** `devlogs.md:476` ("Current suite counts (recorded per M2R3-003)"). `M2R3-003` is the live
  `makeMonitor` pass-through; the count-recording residual is `M2R3-004`
  (`docs/evidence/INT-020/m2/m2-review-r3.md:318-319`; r4 table `m2-review-r4.md:227-228`). The counts
  themselves are correct and are reproduced below. **Recommendation:** cite `M2R3-004`.

### M3R2-003 — NIT — G8 evidence file still names the two renamed tests by their round-1 names

- **Ref:** `logs/hai-build-loop/INT-020/m3-integration.md` use-case rows
  `testUC004CaptureActiveGateBlocksInstalledMonitorThroughDelegate` /
  `testUC004CaptureCompletionSuppressionBlocksTheHeldChordThroughDelegate`; those methods are now
  `MainPageIntegrationTests.swift:694` `testShortcutCaptureGateBlocksTheInstalledMonitorThroughDelegate` and
  `:734` `testShortcutCompletionSuppressionBlocksTheHeldChordThroughDelegate`.
- **Assessment:** the file is a round-1 snapshot (its `270/10` figure and method names were true then), so it
  is not false history; only its labels no longer resolve against the current tree. This review re-ran all 23
  use-case filters on the current tree with the new names: **23 executed, 0 failures**
  (`m3-review-r2-tests/integration-run-r2.log:461`), so the evidence's results reproduce. No gate impact; note
  the rename mapping in any future addendum (this reviewer may not edit evidence files).

## Round-1 closure table

| Finding | Category | Round-1 requirement | Evidence at | Status |
|---|---|---|---|---|
| M3-001 | CODE_BLOCKER | r3 FAIL + r4 PASS, M2 boundary `31b74ba + 9bdf232`, suppression fix attributed to `9bdf232`, no false PASS | `devlogs.md:475` | **CLOSED** |
| M3-002 | WARN | counts 31 / discovery+full 397 | `devlogs.md:476-477`; `summary.txt:18,24,26` | **CLOSED** |
| M3-003 | WARN | accurate M2 r4 residual table | `devlogs.md:480` vs `m2-review-r4.md:220-233` | **CLOSED** (only label NIT M3R2-002) |
| M3-004 | NIT | G8 path = `logs/hai-build-loop/INT-020/m3-integration.md` | `devlogs.md:480`; file exists, 158 lines | **CLOSED** |
| M3-005 | NIT | SETUP grouping names Dictation shortcut | `docs/SETUP.md:28-33` | **CLOSED** |
| M3-006 | NIT | rename two UC-004 methods and/or document the mapping | `Tests/EchoTests/MainPageIntegrationTests.swift:693-694,734` | **CLOSED** (renamed + one-line mapping comment) |

M3-001 is accurate against every cited source: `boundary-correction.md:5-19` (r3 FAIL/M2R3-001, premature
`31b74ba`, acceptance deferred), `m2-review-r4.md:1,237-238` (`PASS`; boundary = `31b74ba` + fix commit), and
`git log` (`9bdf232 fix: suppress the monitored chord on every capture completion`, `31b74ba feat: wire …`).
No PASS claim exists for M3 and no live claim is made (`devlogs.md:480`: "This M3 entry claims no reviewer
PASS for M3 …"; `:479`: MV-001…MV-007 NOT RUN).

## Gate execution

All commands from the worktree root with
`ECHO_TEST_ROOT=<worktree>/logs/hai-build-loop/INT-020/m3-review-r2-tests`; raw logs in that directory.

| # | Gate / command | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `worktree.py verify` | 0 | identity match; `"source_changes": []` | no drift | YES |
| 2 | G0a validator + state sha + lines | 0 | exact summary; `9c427a0c…`; 1365 | exact | YES |
| 3 | spec sha + lines | — | `4c3a790c…`; 942 | spec pin | YES |
| 4 | `git status --porcelain` (start/end) | 0 | 5 modified; quiescent | five M3 files | YES |
| 5 | `swift build` | 0 | `Build complete! (0.14s)` | exit 0 | YES |
| 6 | `ShortcutMatcherTests` | 0 | 9 / 0 | 9 / 0 | YES |
| 7 | `ShortcutCaptureReducerTests` | 0 | 8 / 0 | 8 / 0 | YES |
| 8 | `ShortcutReservedClassifierTests` | 0 | 6 / 0 | 6 / 0 | YES |
| 9 | `ShortcutPressTrackerTests` | 0 | 9 / 0 | 9 / 0 | YES |
| 10 | `AppConfigTests` | 0 | 19 / 0 | 19 / 0 | YES |
| 11 | `MainPageRuntimeTests` | 0 | 31 / 0 | 31 / 0 | YES |
| 12 | `MainPageViewTests` | 0 | 24 / 0 | 24 / 0 | YES |
| 13 | `MainPageStateTests` | 0 | 23 / 0 | 23 / 0 | YES |
| 14 | `PasteboardInvariantTests` | 0 | 8 / 0 | 8 / 0 | YES |
| 15 | `MainPageIntegrationTests` | 0 | 26 / 0 | 26 / 0 | YES |
| 16 | `AppStoreFlowTests` | 0 | 25 / 0 | 25 / 0 | YES |
| 17 | `swift test list \| grep -c 'EchoTests\.'` | 0 | 397 | 397 | YES |
| 18 | `swift test` | 0 | 397 executed, 0 failures, 0 skipped | 397/0/0 | YES |
| 19 | family-B token grep | 0 | 8 hits, all in the guard table/probes | only the guard | YES |
| 20 | G5.1 `.hai` tripwire | 0 | empty | authorized only | YES |
| 21 | G5.2 C-002 tracked+untracked `do/catch` | 0 | empty | no new `do/catch` | YES |
| 22 | G5.3 path tripwire | 0 | all 5 paths admitted | allowlist | YES |
| 23 | G5.4 guard status + sha vs `HEAD` + pin | 0 | clean; `3be0d7dd…` = HEAD = pin | C-001 | YES |
| 24 | G5.5 `NSPasteboard` in intent files | 0 | empty | none | YES |
| 25 | added `NSPasteboard` (Sources+Tests) | — | 0 | none | YES |
| 26 | added `XCTSkip`/`XCTExpectFailure`/`try?`/`catch` | — | 0 | none | YES |
| 27 | deleted files / `Sources` diff / `.hai`+spec+Package diff | 0/0/0 | all empty | none | YES |
| 28 | test-line audit; method count; `git diff --check` | 0 | 2 removed lines = fixture wiring; 21→26; clean | no weakened test | YES |
| 29 | G6 chained doc greps | 0 | key in SETUP; README/SETUP/devlogs mention right Option; AGENTS empty | mechanical | YES |
| 30 | G6 prose check (15 mentions) | — | README/SETUP current instructions say default; devlogs historical entries are history; new entry says default | prose | YES |
| 31 | G7 boundary form (`B=$(git rev-parse HEAD)`, empty `git log B..HEAD`, no `dist`) | 0 | empty; no `dist` | no milestone commit | YES |
| 32 | G7 literal spec pin (`HEAD == 9a268e5…`) | 1 | HEAD `9bdf232`; four boundary commits | documented deviation | YES (documented) |
| 33 | G8 evidence agreement + re-run of 23 use-case filters | 0 | counts/pins agree; 23/23 passes on the current tree | reviewer-owned | YES |
| 34 | Offline-safety audit | — | no live monitor start, no real key/TCC/mic/provider/pasteboard; only run-owned `logs/` writes | offline | YES |

## Documentation accuracy check

| Document | Claim checked | Result |
|---|---|---|
| `devlogs.md:474` | spec r4 PASS (2026-11-04), DEC-079/DEC-080, no `.hai` rewrite | **accurate** (`spec-approved.json`) |
| `devlogs.md:475` | M1 `1ef5e01`, M2 `31b74ba`, r3 FAIL/M2R3-001, r4 PASS, boundary pair, fix = `9bdf232` | **accurate** for the M3-001 substance; r1 label NIT (M3R2-001) |
| `devlogs.md:476` | five methods' behaviour; suite counts 31 / 397 | **accurate** (this run); residual-ID NIT (M3R2-002) |
| `devlogs.md:477` | build green; suites 0 failures; 397/0/0; C-001/C-002/scope/G6 clean; no product change | **accurate** (gates 5-31) |
| `devlogs.md:478` | README/SETUP/AGENTS sync scope | **accurate** |
| `devlogs.md:479` | M3 scope; G8 location; MV-001…MV-007 NOT RUN; no live action | **accurate** |
| `devlogs.md:480` | residual table; G8 path; no M3 PASS claim | **accurate** (`m2-review-r4.md:220-233`) |
| `docs/SETUP.md:22,28-33,263,404,444-460,473` | right Option default; Setup grouping includes Dictation shortcut; §10.2 card/Record/Cancel/Escape/Reset, `dictation_shortcut` shapes, `fn`/modifier-only, Caps Lock excluded, reserved advisory, next-session take-effect | **accurate** against `EchoWindowController.swift:378-448,567-571`, `DictationShortcut.swift`, `MainPageRuntime.swift:185-210,325-406` |
| `README.md:13,17,62` | right Option is the default; Setup includes Dictation shortcut; ready hint names the hold key | **accurate** |
| `AGENTS.md:16` | exactly one `DictationShortcut.swift` repo-map line; no right-Option line | **accurate** (`grep -c` = 1; `grep -in` = 0) |
| G6 prose | every current-instruction mention describes right Option as the default | **accurate** for README/SETUP and the new devlog entry; older devlog mentions are history |

## Test-integrity check

- **Additions only:** `MainPageIntegrationTests` 21→26 methods. The only two removed lines are the
  `ReviewNativeFixture` wiring that injected the capture seam and constructed the real window controller
  (`m3-review-r2-tests/test-removals.txt:1-2`), replaced by equal-or-stronger wiring (`capture` captured and
  `windowController.makeCaptureSource`/`heldModifierState` set). No test method deleted, skipped or expected
  to fail.
- **No weakening:** no `XCTSkip`/`XCTExpectFailure`, no new `do`/`catch` or `try?` in `Sources`/`Tests`, no new
  `NSPasteboard` site, guard byte-identical (`3be0d7dd…`), no dependency/target change; full suite 397/0/0 with
  zero skips.
- **Rename mapping confirmed:** the two renamed methods carry identical bodies; the only change since round 1
  is the mapping comment at `:693`; both run green in the 26-method suite and in the 23 targeted use cases.
- **Behavioural, not mirror:** the five methods drive the real `EchoAppDelegate` → `EchoWindowController` →
  `MainPageRuntime` chain with injected capture/monitor/HTTP/audio/config seams and assert persisted JSON,
  rendered controls and copy, monitor binding/suppression, audio/HUD and callbacks.

## Scope check

- `git diff --name-only HEAD -- Sources` empty; `.hai`, the spec, `Package.swift`/`Package.resolved` unchanged;
  only the 5 M3 files modified; no staged diff; no untracked file; no `dist`.
- No install, `launchctl`, `tccutil`, signing, provider, microphone, pasteboard or real key-monitor action was
  taken by this review; writes are limited to run-owned, git-ignored `logs/`.
- M3 remains tests+docs only; product content is the accepted M1/M2 boundary at `9bdf232`.

## Residual dispositions

| Residual | Category | Disposition |
|---|---|---|
| **M3R2-001** (devlogs `r1 FAIL` label) | NIT | **Accepted, non-blocking.** Optional one-word fix before the boundary commit; inherited from the round-1 correction. |
| **M3R2-002** (`M2R3-003` vs `M2R3-004`) | NIT | **Accepted, non-blocking.** Optional citation fix. |
| **M3R2-003** (G8 file uses round-1 test names) | NIT | **Accepted, non-blocking.** Results reproduce with the rename mapping; add an addendum if the file is next touched. |
| **M2R4-001** (latch-clear/exactly-once committed coverage) | NIT | **Open, accepted:** the harmful held-chord path is covered; no gate impact. |
| **M2R4-002** (SD-007 mechanism wording) | NIT | **Open, accepted:** documentation-only; reducer/runtime split recorded in comments. |
| **M2R3-003** (live `makeMonitor` pass-through) | NIT | **Accepted/unchanged:** factory binding/suppression asserted through the delegate tests; `.live()` pass-through not directly exercised. |
| **M2R3-004** (G2 count parenthetical) | NIT | **Closed for evidence:** current counts recorded in `devlogs.md:476` and this review. |
| **M2R2-002** (deinit latch) | NIT | **Accepted/unchanged:** unreachable with the retained app-lifetime controller. |
| **M2-006 / M1R2-001** (pre-held `fn`/poll `keyState` authority) | NIT/WARN | **Live-only:** no offline proof; MV-001/MV-003/MV-007 must run before calling the feature live-verified. |
| **G7 literal spec pin** | Documented deviation | **Accepted:** `g7-pin-deviation.md` and `boundary-correction.md`; boundary-relative G7 is green at `B=9bdf232`. |
| **MV-001…MV-007** | Live checks | **NOT RUN**; all seven remain residuals for human UX verification. |

## Boundary statement

- **M3 is ACCEPTED at the commit that will carry exactly these five paths on top of `9bdf232`**
  (`AGENTS.md`, `README.md`, `docs/SETUP.md`, `devlogs.md`, `Tests/EchoTests/MainPageIntegrationTests.swift`).
  That commit does not exist yet: `git log 9bdf232..HEAD` is empty, the tree is quiescent, `dist` is absent, so
  G7's boundary-relative form is satisfied at `B=HEAD=9bdf232`; the literal spec pin remains the recorded
  deviation.
- The accepted M2 boundary remains `31b74ba` + `9bdf232`; M3 adds no product code, no `.hai`/spec change and
  no commit/push action.
- The two optional devlog label fixes (M3R2-001/002) are documentation polish; if applied, they change only
  `devlogs.md:475-476` and do not require re-running any gate. They do not affect this verdict.

## Evidence supporting the verdict

- **Pins/status:** `m3-review-r2-tests/summary.txt:1-12,42-46`; `worktree-verify` output above.
- **Build/suites/discovery/full:** `m3-review-r2-tests/build.log:3`; `summary.txt:13-23` (counts
  9/8/6/9/19/31/24/23/8/26/25, all 0 failures); `discovery.txt:1`; `full-test.log:894,896`;
  `summary.txt:24-27` (397/0/0, zero skipped).
- **Gates/hygiene:** `summary.txt:28-42,47-48`; `g5_1.log`…`g5_5.log` (empty, exit 0); `familyB.txt:1-8`;
  `test-removals.txt:1-2`; `g6.log`; `g6-mentions.txt:1-15`; `g7.log`; `g7-literal.log`.
- **Integration:** `logs/hai-build-loop/INT-020/m3-integration.md` (round-1 G8 evidence, verified against
  `m3-review-r1-tests/pins.txt:2-20`, `suites.log:28,62,92,128,184,264,330,412,446,516,585`,
  `integration-run.log:9,29,69,249,449`);
  `m3-review-r2-tests/integration-run-r2.log:461` (23/23 use cases re-run with the renamed methods).
- **Round-1 closure:** `m3-review-r1.md:34-111`; `devlogs.md:472-480`; `docs/SETUP.md:28-33`;
  `MainPageIntegrationTests.swift:693-694,734`.
- **Evidence basis:** `docs/evidence/INT-020/m2/boundary-correction.md:5-19`;
  `m2-review-r4.md:1,220-238`; `m2-review-r1.md:1,447`; `m2-review-r3.md:318-319`; `git log --oneline -4`.
- **Product/test refs:** `AppDelegate.swift:68-70`; `EchoWindowController.swift:378-448,567-571`;
  `MainPageRuntime.swift:185-210,325-406`; `MainPageIntegrationTests.swift:638-833,1110-1319`.

**Conclusion:** Every round-1 finding is closed; the M3-001 false PASS/acceptance claim and fix
mis-attribution are corrected, the counts and residual table now match the accepted M2 r4 state, and the G8
path is right. Product code is untouched, all static/build/test/hygiene gates are green at 397/0/0, no test
was deleted or weakened, and the 23 use cases reproduce on the final tree. The three remaining items are
non-blocking documentation-label NITs. **M3 is accepted** for the five-file boundary commit.
