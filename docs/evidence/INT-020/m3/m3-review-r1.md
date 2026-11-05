VERDICT: FAIL

# INT-020 M3 — independent build review (round 1)

## Scope, tree and pins

Reviewed the uncommitted M3 work on top of accepted M2 HEAD
`9bdf232215a4bf72eb8ccad8bab14e4670767cbd` in worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`
(branch `hai/INT-020-dictation-shortcut`, base `9a268e5442a35285aad2f26ac46689427d019633`).
The tree was quiescent and identical at the start and end:

- `git status --porcelain`: exactly ` M AGENTS.md`, ` M README.md`,
  ` M Tests/EchoTests/MainPageIntegrationTests.swift`, ` M devlogs.md`, ` M docs/SETUP.md`
  (`pins.txt:2-8`). 270 insertions / 10 deletions; no staged diff and no untracked file.
- `worktree.py verify` exit 0, identity matches, `"source_changes": []`
  (`worktree-verify.json`). The recorded and current source inputs are identical (source-root
  `.hai/state.yaml` `d9edfe8f…`, `spec.md` `f0a9c357…`; the execution tree's authority is the
  newer `9c427a0c…` below, as documented in M1/M2 reviews).
- `.hai/state.yaml` sha256 `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`,
  1365 lines; validator exit 0 with the exact summary
  `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`
  (`pins.txt:9-14`).
- `docs/dictation-shortcut-spec.md` sha256 `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`,
  942 lines (`pins.txt:15-17`).
- Pasteboard guard `Tests/EchoTests/PasteboardInvariantTests.swift` clean, sha256 `3be0d7dd…`
  equals `HEAD` and the pinned literal (`pins.txt:18-20`).

**Product code (`Sources/`) is unchanged since `9bdf232`; `.hai`, the spec and `Package.swift`
are unchanged; only the five M3 files are modified.** M3 is tests+docs only, as scoped.

## Findings

### M3-001 — CODE_BLOCKER — devlogs falsely reports an M2 round-3 PASS and acceptance

- **Category:** CODE_BLOCKER (documentation deliverable; C-005/R-012 M3 scope; no product code change)
- **Ref:** `devlogs.md:475`
- **Observation:** the entry says the M2 independent reviews were `r1/r2 FAIL, r3 **PASS**, accepting M2
  and its NIT dispositions`. That is false in two ways. The reviewer's final r3 report is `VERDICT: FAIL`
  with `M2R3-001` (CODE_BLOCKER: an unchanged capture completion did not rebuild the monitor, so the
  held chord could start a dictation); the premature `31b74ba` commit and the correction are recorded in
  `docs/evidence/INT-020/m2/boundary-correction.md:5-19`. M2 was accepted only by round 4: `m2-review-r4.md:1`
  is `VERDICT: PASS`, and `:237-238` states the accepted boundary is `31b74ba` **plus this round's fix
  commit** (HEAD `9bdf232`). The same line presents `31b74ba` as the M2 commit carrying the one-shot capture-completion
  suppression; the fix that makes that suppression hold for an unchanged capture completion is
  `9bdf232` (M2 r4 §1; `git log --oneline -4`).
- **Impact:** the required M3 devlog is not factual and makes a reviewer-PASS claim that the evidence
  contradicts. Future agents/humans reading project history would believe r3 passed and M2 was accepted
  before its fix — exactly the premature-acceptance error `boundary-correction.md` was written to correct.
  This fails acceptance criterion 3 ("devlogs is factual and makes no PASS/live claims").
- **Correction:** rewrite the sentence to `r1/r2 FAIL, r3 FAIL (M2R3-001), r4 PASS at boundary
  31b74ba + 9bdf232`; attribute the suppression fix to `9bdf232`; do not describe `31b74ba` alone as
  accepted M2.

### M3-002 — WARN — devlogs suite counts are stale against the accepted M2 fix

- **Ref:** `devlogs.md:476` (`MainPageRuntime 29 … discovery **395**`) and `:477`
  (`full swift test **395 executed**`).
- **Actual:** `MainPageRuntimeTests` is **31** (`suites.log:264`; 29 + the two M2 fix tests), and discovery
  and full execution are **397** (`discovery.txt:1`; `full-test.log:894,896`). `MainPageIntegrationTests`
  26 and the other listed counts are correct. The devlog entry was evidently written before `9bdf232`
  and not refreshed.
- **Impact:** documentation/evidence summary only; no product or gate impact. The 11 listed suites are a
  subset of the 397-method discovery; the stated 29/395 matches the pre-fix tree, not HEAD.
- **Correction:** update `MainPageRuntime` to 31 and discovery/full to 397, and record `9bdf232` as the
  suppression fix boundary; or drop the count/attribution sentence.

### M3-003 — WARN — devlogs residual list misstates which M2 items were closed and which remain open

- **Ref:** `devlogs.md:479`
- **Observation:** it lists `M2R3-001` and `M2R3-002` as "accepted M2 NITs … remain as recorded".
  `M2R3-001` was a CODE_BLOCKER and is CLOSED by `9bdf232` (M2 r4 §1); `M2R3-002` was a NIT and is
  CLOSED (both latches clear on the no-owner/ineligible paths). The open M2 NITs after r4 are
  `M2R4-001` (committed coverage for the latch-clear/exactly-once edges) and `M2R4-002` (SD-007 wording);
  `M2R2-002`, `M2R2-004`, `M2R3-003` and `M2R3-004` are the accepted/closed older items, and
  `M2-006`/`M1R2-001` are live-only premises.
- **Impact:** project-history inaccuracy; no gate impact. It hides the two genuinely open NITs while
  presenting a fixed blocker as an accepted NIT.
- **Correction:** record the M2 r4 residual table accurately (see the dispositions in this review).

### M3-004 — NIT — devlogs points G8 evidence at the wrong directory

- **Ref:** `devlogs.md:479` (`G8's … evidence … pending under docs/evidence/INT-020/m3/`)
- **Observation:** G8 evidence is reviewer-owned raw evidence under `logs/hai-build-loop/INT-020/`
  (git-ignored), as this review's `m3-integration.md` is; `docs/evidence/INT-020/m3/` is empty. The
  git-ignored logs are the evidence location in the spec (§13 G8) and this run.
- **Impact:** none on gates; a reader looking in `docs/evidence/INT-020/m3/` finds nothing.
- **Correction:** point at `logs/hai-build-loop/INT-020/m3-integration.md` (and say the docs/evidence
  directory is not the G8 location).

### M3-005 — NIT — SETUP's Setup-page group list omits the new Dictation shortcut card

- **Ref:** `docs/SETUP.md:28-29` says Setup is "grouped into AI engine, Microphone, Keyboard access and
  Launch at login"; `README.md:17` now includes "Dictation shortcut" in the equivalent list, and the card
  exists at `EchoWindowController.swift:567-571`.
- **Impact:** minor documentation inconsistency; §10.2 and line 22 do mention the card, so the feature is
  discoverable.
- **Correction:** add "Dictation shortcut" to the SETUP grouping sentence.

### M3-006 — NIT — two integration method names labelled UC-004 prove the capture gate/suppression, not UC-004's exactness

- **Ref:** `Tests/EchoTests/MainPageIntegrationTests.swift:693` and `:733`
  (`testUC004CaptureActiveGate…`, `testUC004CaptureCompletionSuppression…`).
- **Observation:** UC-004 is the exactness negative-control/mid-hold scenario. These two methods prove
  R-004's capture-consumption gate and R-006/M2R3-001's held-chord suppression; UC-004's exactness is
  proven by `ShortcutMatcherTests/testExtraModifierNegativeControlForDefaultAndCustomBinding` and
  `ShortcutPressTrackerTests/testExtraModifierMidHoldKeepsRecordingUntilBoundKeyReleases` (both run in
  `integration-run.log:209,229`). The methods are good tests; only the UC label overstates them.
- **Impact:** test naming/coverage mapping only; no behaviour or gate impact.
- **Correction:** rename to `testShortcutCaptureGate…`/`testShortcutCompletionSuppression…`, or document
  the split mapping in the test comments. Optionally add a composition-level exactness negative.

## Use-case coverage

| UC | Offline status | Evidence and reason |
|---|---|---|
| UC-001 | **offline-proven** (live TCC/focus residual) | absent field → right Option and no write; first monitor `.rightOption`; exact default R-007 copy; a default-monitor hold starts and completes dictation through the real delegate (`integration-run.log:9,29,49,69`). Live install/key/insertion is MV-001/MV-006. |
| UC-002 | **offline-proven** (split coverage) | ⌘⇧D capture through the real Record button → persisted `key_combination`, siblings intact, no `is_valid`, monitor replaced with `suppressInitialBegin == true`, card/subtitle/ready/idle status/hotkey status renamed; diagnostics TIP custom; the captured chord dictates on the next hold (`integration-run.log:89,109,129,249`). The UC-002 method does not itself assert diagnostics or insertion; those are separate tests. |
| UC-003 | **partial** | fn-alone capture persists `["function"]` and renders `fn`; right-Option/fn/key-combination round-trip; a saved binding is used by the first monitor after a fresh runtime (`integration-run.log:149,169,189,409,429,449`). No existing test drives a modifier-only/fn session after relaunch; MV-004/MV-007 remain. |
| UC-004 | **offline-proven** (logic + composition) | extra-modifier negatives and mid-hold tracking are pure-tested; the capture gate blocks the installed monitor; the held captured chord is suppressed, release disarms, next hold dictates (`integration-run.log:69,209,229,249`). Real key events remain MV-003. |
| UC-005 | **partial** | ⌘Space warning renders beside the card with Spotlight text; reserved save keeps/installs the binding and logs once; hand-edited reserved warns without logging (`integration-run.log:189,269,289`). No session is driven with the reserved binding; live Spotlight conflict remains MV-005. |
| UC-006 | **offline-proven** (fresh-runtime equivalent) | saved chord restored on the first monitor build by a fresh runtime and by a fresh delegate launch (`integration-run.log:189,309`). Real quit/relaunch is MV-004. |
| UC-007 | **offline-proven** | live session keeps the old monitor; new binding saved immediately; exactly one rebuild on release with the new binding; next session uses it (`integration-run.log:329`). Live audio/session is MV-003/MV-004. |
| UC-008 | **partial** | reset removes the field and restores right Option; write failure keeps the old binding; unreadable value is preserved, effective right Option and advisory; view renders `Hotkey unavailable for ⇧⌘D` (`integration-run.log:309,349,369,389`). No fixture drives `monitor.start() == false`; the runtime trigger is only rendered, not exercised. |

The five new delegate methods are genuine composition tests, not a duplicate coordinator: they drive the
actual `EchoAppDelegate` → `EchoWindowController` → `MainPageRuntime` with injected capture source,
monitor factory, HTTP/audio/login/config seams, and assert file contents, rendered copy, monitor
binding/suppression, audio start/output, HUD presentation, hotkey counters and callbacks. Gaps are the
mapping/coverage notes above, not mirror-implementation tests.

## Gate execution

All commands from the worktree root with
`ECHO_TEST_ROOT=<worktree>/logs/hai-build-loop/INT-020/m3-review-r1-tests`. Expected counts are the
task's: 9/8/6/9/19/31/24/23/8/26/25; discovery/full 397, 0 failures, 0 skipped.

| # | Gate / command | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `worktree.py verify` | 0 | identity match; `"source_changes": []` | no drift | YES |
| 2 | validator + state sha + lines | 0 | exact summary; `9c427a0c…`; 1365 | exact | YES |
| 3 | spec sha + lines | 0 | `4c3a790c…`; 942 | spec pin | YES |
| 4 | `git status --porcelain` (start/end) | 0 | 5 modified; quiescent | five M3 files | YES |
| 5 | `swift build` | 0 | `Build complete!` | exit 0 | YES |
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
| 21 | G5.2 C-002 tracked+untracked do/catch | 0 | empty | no new do/catch | YES |
| 22 | G5.3 path tripwire | 0 | all 5 paths admitted | allowlist | YES |
| 23 | G5.4 guard status + sha vs HEAD + pin | 0 | clean; `3be0d7dd…` = HEAD = pin | C-001 | YES |
| 24 | G5.5 `NSPasteboard` in intent files | 0 | empty | none | YES |
| 25 | added `NSPasteboard` / `XCTSkip` / `try/catch` / deleted files / `Sources` diff | 1/1/1/0/0 | all none | none | YES |
| 26 | test-line audit; method count; `git diff --check` | 0 | 2 fixture-wiring lines removed; 21→26; clean | no deleted/weakened test | YES |
| 27 | G6 chained doc greps | 0 | key in SETUP; README/SETUP/devlogs mention right Option; AGENTS empty; one `DictationShortcut.swift` line | prose check | YES (devlogs prose aside) |
| 28 | G7 boundary form (`B=$(git rev-parse HEAD)`, empty `git log B..HEAD`, no `dist`) | 0 | empty; no `dist` | no milestone commit | YES |
| 29 | G7 literal spec pin (HEAD == `9a268e5…`) | 1 | HEAD `9bdf232`; four boundary commits | documented deviation | YES (documented) |
| 30 | offline-safety audit | 0 | no live monitor start; no live deps; no pasteboard in new region | offline | YES |
| 31 | G8 evidence file | — | `logs/hai-build-loop/INT-020/m3-integration.md`; agrees with raw logs | reviewer-owned | YES |

## Documentation accuracy check

| Document | Claim checked | Result |
|---|---|---|
| `README.md:13,62` | right Option is the default; card named; ready hint names the hold key | **accurate** |
| `README.md:17` | Setup includes Dictation shortcut | **accurate** |
| `docs/SETUP.md:22,33,262,403,472` | right Option default in instructions; config row | **accurate** |
| `docs/SETUP.md:443-460` | card, Record/Cancel/Escape, Reset, `dictation_shortcut` shapes, `fn`/modifier-only vs Caps Lock, reserved advisory, next-session take-effect | **accurate** against `EchoWindowController.swift:378-448,567-571`, `DictationShortcut.swift`, `MainPageRuntime.swift:185-210,325-406` |
| `docs/SETUP.md:28-29` | Setup page grouping | **stale** — omits Dictation shortcut (M3-005) |
| `AGENTS.md:16` | exactly one `DictationShortcut.swift` repo-map line; no right-Option line | **accurate** (`grep -c` = 1; `grep -in` = 0) |
| `devlogs.md:474-479` | spec approval, M1/M2 history, M3, counts, gates, residuals | **not factual** — M3-001…M3-004 |
| G6 prose | every current-instruction right-Option mention describes the default | **accurate** for README/SETUP; devlogs historical mentions are history; the new devlog entry also calls it the default |

## Test-integrity check

- **Additions only:** `MainPageIntegrationTests` 21→26 methods; no test method deleted, renamed, skipped
  or expected to fail. The two removed lines are `ReviewNativeFixture` fixture wiring (`capture` captured
  and the window controller constructed with the injected capture seam), replaced with equal-or-stronger
  wiring (`g6-g7-integrity.log:33-39`).
- **No weakening:** no `XCTSkip`/`XCTExpectFailure`; no new `do`/`catch` in `Sources` or `Tests`; no new
  `NSPasteboard` site; guard byte-identical (`3be0d7dd…`); no dependency/target change; full suite 397/0/0
  with no skipped tests.
- **Behavioural, not mirror:** the five new methods assert persisted JSON (including absence of `is_valid`
  and sibling preservation), rendered native controls, monitor factory binding and one-shot suppression,
  audio start/output, HUD presentation, hotkey counters and capture callbacks through the real delegate.
- **Coverage gaps are recorded, not hidden:** UC-002 diagnostics/insertion are split across tests; UC-003
  has no fn/modifier-only post-relaunch session; UC-005 has no reserved-binding session; UC-008 has no
  runtime `monitor.start() == false` fixture; the two UC-004 names overstate their scope (M3-006).

## Scope check

- `git diff --name-only HEAD -- Sources` is empty; only the five M3 files are modified.
- `.hai`, `docs/dictation-shortcut-spec.md`, `Package.swift`/`Package.resolved` are clean; no `dist`; no
  install/launchctl/tccutil/signing/provider/live action was run (G7 and the command history above).
- M3 remains tests+docs only; the product work is the accepted M1/M2 boundary at `9bdf232`.

## Residual dispositions

| Residual | Category | Disposition |
|---|---|---|
| **M3-001** (devlogs false r3 PASS/acceptance) | CODE_BLOCKER | **Open — blocks M3 acceptance.** Correct `devlogs.md:475` to r3 FAIL / r4 PASS at `31b74ba + 9bdf232`; re-review after the edit. |
| **M3-002** (stale counts / fix attribution) | WARN | **Open/fix cheaply.** Update 29→31, 395→397, and attribute suppression to `9bdf232`. No product impact. |
| **M3-003** (wrong residual list) | WARN | **Open/fix cheaply.** Use the M2 r4 residual table (below). |
| **M3-004** (G8 path) | NIT | **Open/fix cheaply.** Point at `logs/hai-build-loop/INT-020/m3-integration.md`. |
| **M3-005** (SETUP grouping) | NIT | **Open/fix cheaply.** Add Dictation shortcut to `docs/SETUP.md:28-29`. |
| **M3-006** (UC-004 labels) | NIT | **Accepted** naming residue; exactness is covered by the pure suites. Rename/document optionally. |
| M2R4-001 (latch-clear/exactly-once test coverage) | NIT | **Open, accepted:** still no committed coverage for the no-owner clear and exactly-once rebuild; the harmful held-chord path is covered. No gate impact. |
| M2R4-002 (SD-007 mechanism wording) | NIT | **Open, accepted:** documentation-only; the reducer/runtime split is recorded in comments; SD-007 is agent-owned. |
| M2R3-003 (live `makeMonitor` pass-through) | NIT | **Partially addressed:** the new delegate tests assert the factory binding/suppression, but the `.live()` one-line pass-through is still not directly exercised; accepted. |
| M2R3-004 (G2 parenthetical T-008 count) | NIT | **Closed for evidence:** current counts recorded (PressTracker 9; full table in this review); no spec amendment needed. |
| M2R2-002 (deinit latch) | NIT | **Accepted/unchanged:** unreachable with the retained app-lifetime controller and `windowWillClose`. |
| M2R2-004 (AppDelegate capture-gate wire) | NIT | **CLOSED by M3:** `testUC004CaptureActiveGate…` drives the real button → delegate gate → runtime and asserts the installed monitor is blocked until cancel. |
| M2-006 / M1R2-001 (pre-held `fn`/poll `keyState` authority) | NIT/WARN | **Live-only:** no offline proof; MV-001/MV-003/MV-007 must run before calling the feature live-verified. |
| G7 literal spec pin | Documented deviation | **Accepted:** `g7-pin-deviation.md` and `boundary-correction.md`; boundary-relative G7 is green at `B=9bdf232`. Not an M3 defect. |
| MV-001…MV-007 | Live checks | **NOT RUN**; all seven remain residuals for human UX verification. |

## Evidence supporting the verdict

- **Pins/status:** `logs/hai-build-loop/INT-020/m3-review-r1-tests/pins.txt:2-20`;
  `worktree-verify.json`; `versions.txt`.
- **Build/suites/full:** `build.log:3`; `suites.log:28,62,92,128,184,264,330,412,446,516,585`;
  `discovery.txt:1`; `full-test.log:894,896` (`Executed 397 tests, with 0 failures`; no skipped).
- **Gates/hygiene:** `g5.log:1-32`; `g6-g7-integrity.log:1-48`; `offline-safety.log:1-18`.
- **Use cases:** `integration-run.log:9,29,49,69,89,109,129,149,169,189,209,229,249,269,289,309,329,349,369,389,409,429,449`
  (23 targeted passes, 0 failures); full integration evidence in
  `logs/hai-build-loop/INT-020/m3-integration.md`.
- **Docs:** `README.md:13,17,62`; `docs/SETUP.md:22,28-29,33,262,403,443-460,472`;
  `AGENTS.md:16`; `devlogs.md:474-479`.
- **False-history contradiction:** `docs/evidence/INT-020/m2/boundary-correction.md:5-19`;
  `docs/evidence/INT-020/m2/m2-review-r4.md:1,237-238`; `git log --oneline -4` (`9bdf232`, `31b74ba`,
  `1ef5e01`, `4a1eb42`).
- **Composition/test refs:** `AppDelegate.swift:68-70`; `EchoWindowController.swift:378-448,567-571`;
  `MainPageRuntime.swift:185-210,325-406`; `MainPageIntegrationTests.swift:638-833,1109-1317`;
  `MainPageRuntimeTests.swift:622-1000`; `MainPageViewTests.swift:797-960`;
  `AppConfigTests.swift:204-380`; `DictationShortcut.swift:211-229,280-287`.

**Conclusion:** The product and test work is green and the five delegate-level integration methods are
sound composition tests (with the coverage notes above). M3 cannot be accepted as written because the
required devlog is factually wrong about the M2 review history/acceptance (M3-001, a false PASS claim), and
it carries stale counts/attribution/residuals and a wrong G8 path. Fix the devlogs (and the cheap
NITs), then re-review; no product or test change is required for this verdict.
