# INT-021 — Input Monitoring: register Echo, honest tri-state, exact remaining action

Version: **draft 5 (spec-loop round 5)**. Status: **AWAITING_INDEPENDENT_REVIEW; not spec-approved.**
This writer does not claim an independent review of this revision and does not claim `PASS`.
Round 1 (`FAIL`) [spec-review-r1.md](<../logs/hai-build-loop/INT-021/spec-review-r1.md>); round 2 was reviewed
three ways: [spec-review-r2.md](<../logs/hai-build-loop/INT-021/spec-review-r2.md>) `PASS`,
[spec-review-r2-authority.md](<../logs/hai-build-loop/INT-021/spec-review-r2-authority.md>) `PASS`, and
[spec-review-r2-gates.md](<../logs/hai-build-loop/INT-021/spec-review-r2-gates.md>) `FAIL` (`SR2B-01`); round 3
was reviewed twice: [spec-review-r3-authority.md](<../logs/hai-build-loop/INT-021/spec-review-r3-authority.md>)
`PASS` (24/24 round-2 findings resolved, 0 WARN, 3 NIT) and
[spec-review-r3-gates.md](<../logs/hai-build-loop/INT-021/spec-review-r3-gates.md>) `FAIL`
(1 SPEC_BLOCKER `SR3B-01`, 3 WARN, 2 NIT); round 4 was reviewed once:
[spec-review-r4.md](<../logs/hai-build-loop/INT-021/spec-review-r4.md>) `PASS` (1 WARN `SR4-01`, 3 NIT).
Revision 5 applies the bounded round-4 gate-robustness corrections per the four disposition tables below; it
changes no human record, no requirement and no gate count, and asks no new human question.

Canonical contract for this run: **this file**. It does not modify, replace or re-review
[spec.md](<../spec.md>) (INT-009), [clipboard-free-dictation-spec.md](<clipboard-free-dictation-spec.md>)
(INT-014), [transcription-history-spec.md](<transcription-history-spec.md>) (INT-018) or
[speak-with-echo-spec.md](<speak-with-echo-spec.md>) (INT-006). Those remain their own contracts.

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-021-input-monitoring
  branch: hai/INT-021-input-monitoring
  base_commit: ce27890a33b7802e8e2333fd5f1c129eb9e6601c
session_id: session-bf85e9b2-b58b-4849-8683-34ea8c7a1449
```

**Execution identity.** Branch `hai/INT-021-input-monitoring`, base/authoritative state commit
`ce27890a33b7802e8e2333fd5f1c129eb9e6601c` (`ce27890`), HEAD `ce27890` at drafting. Every command in this
document runs with the absolute `worktree_root` above as cwd. The source checkout is never the implementation
root and this run never writes there. `git status --porcelain` at drafting: ` M .hai/state.yaml` and
`?? docs/input-monitoring-spec.md`; no code changes.

**Authority.** Authority file `<worktree_root>/.hai/state.yaml`, SHA-256
`feb7087bd790f59ba5f3d8bd450fb109498da9e33ac2f46ccb7cbd5627531e0f`, pinned by that exact content hash plus the
authoritative state commit `ce27890a33b7802e8e2333fd5f1c129eb9e6601c`. The base commit `ce27890` **already
contains** `INT-021` and `DEC-076`..`DEC-078` (checkpoints `a21cad1`, `be3e4f2`, `ce27890`); the working-tree
delta adds only `OBS-011`..`OBS-014` (`git diff --stat -- .hai/state.yaml` = 1 file changed, 37 insertions). The
file's legacy `snapshot.captured_through: seq-203` is stale metadata from an earlier capture and is **not** used
as a freshness or coverage claim; no newer `captured_through` value is invented. The SHA-256 above is the exact
reviewed content.

Repository validator, run in `<worktree_root>/.hai` as `npm run validate-state -- state.yaml`, exited 0 and
printed:

```
valid: 18 intents, 72 decisions, 7 instructions, 24 research, 12 assumptions, 14 observations, 4 unapproved actions, 61 evidence, 1 open questions
```

Human-approved `INT-*`/`DEC-*`/`INS-*` records and their `H*` evidence are normative. `agent_context.assumptions`
(`ASM-*`) are soft and malleable, `research` (`RES-*`) is factual context, `observations` (`OBS-*`) are
outcomes, and `unapproved_actions` (`ACT-*`) are neither instructions nor precedent. Nothing in this document
upgrades an `ASM-*`, `RES-*`, `OBS-*` or `ACT-*` into a requirement.

**Normative language.** `MUST`/`MUST NOT`/`SHALL` statements in §3 are normative and each carries a `Trace:`
line to `INT-021`/`DEC-076`/`DEC-077`/`DEC-078` (or, for preservation requirements, to `INT-021`'s scope boundary
plus the `INT-009`/`R-012` contract this run must not break). Everything else — sketches, exact copy examples,
recon notes, test names — is non-normative unless it restates a numbered requirement or a done gate.

### Revision 2 disposition

Round-1 review: [spec-review-r1.md](<../logs/hai-build-loop/INT-021/spec-review-r1.md>) — verdict `FAIL`, 11
`SPEC_BLOCKER` + 5 `WARN` + 2 `NIT`, 0 `HUMAN_ESCALATION`. Every finding is dispositioned below. Stable IDs
`R-001..R-010`, `C-001..C-011`, `F-001..F-008`, `T-001..T-011`, `UC-001..UC-010`, `SD-001..SD-004`,
`SD-007..SD-008`, `G1..G7`, `MV-001..MV-007`, `MV-009` keep their meaning (wording refined where the review
required it). Retired: `SD-005`, `SD-006`, `MV-008`. Added: `C-012`, `SD-009..SD-013`, `UC-011`, `MV-008a`,
`MV-008b`, `G8`. No human record is re-interpreted; SR-03 is resolved by preserving the already-approved INT-009
fallback explanation, not by deleting it.

| Finding | Severity | Disposition in draft 2 |
|---|---|---|
| SR-01 | SPEC_BLOCKER | `R-001` rewritten as the observable contract (on an explicit Grant action, one request-access attempt that can register a never-asked Echo, then re-read; the Boolean return is **not** the user's decision; no blocking on the prompt). The API choice and single-call wording move to `SD-001`; the trace no longer claims DEC-076/077 authorize `IOHIDRequestAccess`. §2/§5.3/§7 updated. |
| SR-02 | SPEC_BLOCKER | Preserve route. `R-008` now requires INT-009's Accessibility request/wait/`paneToOpen` ordering/recovery to stay unchanged; the false "Accessibility action can open an empty Input Monitoring pane" premise is removed from §0 and §1. `SD-005` retired; `SD-009` (preserve Accessibility behavior) and non-normative, reversible `SD-010` (drop only the stray `CGRequestListenEventAccess()` call in the Accessibility request path) added. `C-002`, `C-006`, `C-007`, `C-012`, `F-006`, `T-003`, `MV-008b`, `G8` updated. |
| SR-03 | SPEC_BLOCKER | Preserve route. `R-009` restores INT-009's approved fallback explanation as a preservation requirement; `R-006`, `R-010` and `G4` now ban only the "optional" framing and claims that Input Monitoring is what makes the hotkey work. G4's blanket bans on `polling fallback`, `event-driven hotkey` and `release latency` are removed; `T-006`/`T-007` keep the existing polling-fallback assertions. |
| SR-04 | SPEC_BLOCKER | §0 states the evidence limitation explicitly: the shipped diagnostics log records `listen-event access=false`, the backend list and aggregate down/up counts but does **not** attribute events to a backend, and no new Accessibility-only hotkey experiment was run. `ASM-010` stays soft/unverified; `R-006`/`R-010` build no copy on hotkey independence; §9 records the limitation as non-blocking. |
| SR-05 | SPEC_BLOCKER | `R-004`, `F-004`, `UC-004`, `MV-004` (and `T-002`/`T-007`) now require an explicit "System Settings → Privacy & Security → Input Monitoring" navigation route in the `unknown` (and `denied`) copy, so the user is never told to use a pane with no way to open it. `SD-013` records the no-new-control choice. |
| SR-06 | SPEC_BLOCKER | §5.1/§5.4/§7 replace the defaulted `listenEvents` pair with a validating `MainPagePermissions` initializer that derives the tri-state from the observed preflight + IOHID value and exposes `listenEvents` as a computed property, so `listenEvents == true` can never coexist with `.unknown`/`.denied`. `SD-011` added; `T-001` gains a direct invariant matrix test; §14 and §11 list every fixture call site that must be updated (they no longer compile an inconsistent pair). |
| SR-07 | SPEC_BLOCKER | `R-006` now covers `AppBehavior.runtimeText` and the `EchoWindowController` hotkey detail; `T-006`/`T-008` assert those strings carry no Input-Monitoring-gates-hotkey claim; `G4` bans the current wording in `Sources`. The preserved fallback sentence in `input-monitoring-detail` stays and is still asserted. |
| SR-08 | SPEC_BLOCKER | `MV-008` split: `MV-008a` checks banner/row/diagnostics copy with only Input Monitoring missing; `MV-008b` uses a state where Accessibility/PostEvent are also missing so the Accessibility Grant is visible, and checks only the Accessibility pane opens with no Input Monitoring request/pane. `UC-008`, `R-008`, `T-003`/`T-004` align. |
| SR-09 | WARN | `G4` gains positive content assertions: per-file required-step framing, plus positive coverage for Grant, toggle, remove/re-add, quit/reopen and the System Settings navigation; `MV-009` stays as human confirmation. |
| SR-10 | SPEC_BLOCKER | `G2`/`G3` derive the expected executed count from `swift test list`, assert the exact `Executed N tests?, with 0 failures` summary for the full suite and each named suite, and fail on any `skipped` output. Baseline verified on this tree (2026-11-04): 336 executed; the eight suites execute 6/20/20/20/21/6/25/11. `T-011` restates this. |
| SR-11 | WARN | `G4`'s `absent_ci 'input monitoring.*automatic'` replaced by claim-level regexes (`lists itself`, `automatically lists/adds/registers Echo`, `Echo is automatically listed`), so an honest "automatic listing at launch is deferred" statement passes the gate. |
| SR-12 | SPEC_BLOCKER | `R-006`/`R-010` keep user-facing copy and docs at "required to complete setup"; no hotkey-independence claim is added anywhere in product text. The preserved fallback sentence is described as INT-009's runtime-fallback explanation, not as a claim that Accessibility alone keeps the hotkey working. §0/§9 state the cross-build evidence boundary. |
| SR-13 | NIT | §0/Authority corrected: base `ce27890` already contains `INT-021`/`DEC-076..078`; the working-tree delta adds only `OBS-011..OBS-014` (37 insertions). |
| SR-14 | WARN | §1 and MV-001 split "no product/code/automated TCC reset" from "an explicitly human-authorized manual `tccutil reset` used only as manual test setup", which §12 permits and no gate runs. |
| SR-15 | WARN | `G5` now audits `Tests` for real pane-opening sites (`NSWorkspace.shared.open`) in addition to real TCC symbols; `T-004` asserts the injected `requestPermission` boundary is the only request path a test can reach. |
| SR-16 | WARN | Decided and stated: `SD-012` adds an in-flight guard so a second Grant tap while a request attempt is running is ignored; `T-004` adds the double-tap assertion and `UC-011` is added. `R-001` states one attempt per explicit activation. |
| SR-17 | NIT | `T-005` specifies adding a read counter to the `MainPageRuntimeTests` fixture's injected `permissions` closure (which has no counter today) and asserting it increments on launch/refresh/activation. |
| SR-18 | SPEC_BLOCKER | §0 cites recon R5 (`iohid2-poll.log`: request returns in ~3 ms, prompt owner at 0.25 s, IOHID unknown→denied at ~1 s, preflight false until allowed; prompt-dismissal time not logged). `R-005`, `SD-003` and `MV-005` define and verify one deterministic rule: the Input Monitoring Grant action **never** opens a pane; the copy (or the prompt's own button) is the only route, so no System Settings window can ever appear over the prompt. |

### Revision 3 disposition

Round-2 reviews as linked in the header. Every `SR2-*`, `SR2A-*` and `SR2B-*` finding is dispositioned below.
Stable IDs keep their meaning; **SD-010 is retired** (the Accessibility request sequence is preserved unchanged,
so nothing is enforced that the normative text does not require). No new human decision is requested.

| Finding | Disposition in draft 3 |
|---|---|
| SR2-01 / SR2B-01 / SR2B-03 / SR2B-04 | **G4 rebuilt.** Docs are flattened (backticks/markup stripped, newlines → spaces) into run-scoped files, so required statements are found across hard line wraps and live claims are caught through backticks. Negatives are claim-level and negation-aware (`Input Monitoring is not required for the hotkey` passes); the current-tree claims now fail: `` `listen-event access` is optional ``, "only affects hotkey release latency", "requests every permission", the `CGRequestListenEventAccess()`/opens-pane sentence, `faster hotkey`, IM-gates-hotkey and auto-listing. Positives add the `+`/Applications route and the Keystroke-Receiving prompt sentence. R-010 extended to require the troubleshooting rewrite. Verified red on the current tree (see §13 prose). |
| SR2-02 | **G2/G3 pin required tests and minimums** in addition to the derived full-suite count: four named new test methods (§11) must appear in `swift test list`; the full suite must execute ≥340; per-suite minima rise to 8/22 for `PermissionGuidanceTests`/`MainPageRuntimeTests` and keep the other six baselines. |
| SR2-03 / SR2A-03 / SR2B-02 | **Minimal preservation; SD-010 retired.** R-008 now preserves INT-009's Accessibility request sequence *including* its pre-existing listen-event request call; G8 no longer bans `CGRequestListenEventAccess` globally and audits only the Input Monitoring grant branch (exact `IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)` call, re-read, no pane/sleep/CG). §0/§1/§5.3/§7/F-006/MV-008b/UC-008 updated. |
| SR2-04 / SR2B-07 | **§5.1 inventory corrected and split** into `MainPagePermissions` constructors (15), `refreshEnvironment`/`AppRefreshSnapshot` boolean-argument sites, and direct `AppState.listenEventAccess` write sites, with refreshed line numbers and `MainPageViewTests:384` added; §14 references the split. |
| SR2-05 / SR2B-08 | **G5 widened**: bans `NSWorkspace.shared` (all pane-opening APIs, not only `.open`), a `settingsURL`+`open` combination, and `XCTExpectFailure` (an assertion-softening vector); no other weakening route is known on this tree. |
| SR2-06 | **F-001 timing corrected**: the immediate read after the ~3 ms request return normally sees `unknown`; `denied` is observed by the later activation/Refresh read (F-003). §0 says the same. |
| SR2-07 | **T-001 compile claim removed.** The executable assertion is the derivation matrix; "no boolean constructor parameter" is a fixture-migration/code-review check recorded in §5.4/§14, not an XCTest assertion. |
| SR2-08 | **R-005 read wording reconciled**: one immediate read by the request action for the status message, then the existing single `refresh()` read for the rendered row; no additional, timed or repeated read. |
| SR2A-01 | **Untraced independence ban dropped.** §0 no longer prohibits independence copy (DEC-078/ASM-010 support only "required step" and the evidence limitation); ASM-010 wording softened; the §7 examples restore the exact INT-009 sentence "The polling fallback may still work, with slower release detection." |
| SR2A-02 | **Citations fixed**: R-009/R-010 and §2 cite `spec.md:106`/`spec.md:111` (setup-vs-runtime fallback) and `UC-009` (`spec.md:322`, existing fallback not banned); R-012 is cited only for in-window requestability/Accessibility recovery. |
| SR2A-04 | **R-010 forbids the stale troubleshooting claims** ("requests every permission", "only affects hotkey release latency", `CGRequestListenEventAccess()`, "opens the Input Monitoring pane"); G4 machine-checks them; MV-009 extended; INT-009 fallback wording may stay. |
| SR2A-05 | **§7 effect-runner sketch fixed**: a nil/cancelled Input Monitoring result makes no status claim and skips the refresh; other grant actions keep their existing post-prompt refresh. |
| SR2A-06 | **§2 mapping made reciprocal**: R-004 no longer lists T-008 (T-008 maps to R-006/R-010). |
| SR2A-07 | **§0 attribution fixed**: `iohid-run1.log` covers the PRE/request/POST transitions only; the "Keystroke Receiving" alert is cited from the live AX dump in `recon-report.md` R1. |
| SR2B-05 | **G8 now audits the branch**: extracts the `case .inputMonitoring:` block, requires the exact `IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)` call plus the re-read, and forbids `NSWorkspace`/`settingsURL`/`Task.sleep`/`CGRequestListenEventAccess` in it; `CGRequestListenEventAccess` stays exactly once (the preserved Accessibility path). T-004 gains a matching suite source-audit assertion. |
| SR2B-06 | **Gate outputs are run-scoped**: `$TR/gate-run-<UTC>/`; the packet's baseline files (`$TR/test.log`, `$TR/test-list.log`, `$TR/<Suite>.log`) are never written by a gate. |
| SR2B-09 | **Determinism claim scoped honestly**: offline/deterministic except the pre-existing `NSScreen`-dependent `XCTSkip`; a display is a §13 prerequisite, and a headless run fails G2/G3 transparently (disclosed, never reported as PASS). |

### Revision 4 disposition

Round-3 reviews as linked in the header. These are gate-consistency and trace-hygiene fixes only; no requirement,
test force, gate count or preservation item is weakened, and `R-*`/`C-*`/`F-*`/`T-*`/`UC-*`/`SD-*`/`G*`/`MV-*`
meanings are unchanged except where noted.

| Finding | Disposition in draft 4 |
|---|---|
| SR3A-01 | §7 sketch moved the cancellation/shutdown guard **above** `send(.runtimeOverrideUpdated(...))`, so a cancelled/shutting-down run makes no state claim (matches R-005); comment updated. |
| SR3A-02 | §5.1 inventory label corrected: "construction sites (16)" (15 test sites + production `MainPageRuntime.swift:541`). |
| SR3A-03 | §2's R-007 row no longer lists T-011 (T-011 maps only to R-009); mapping is reciprocal again. |
| SR3B-01 | G5 ↔ T-004 made provably compatible without weakening G5: T-004's source audit reads `Sources/` bytes and builds every forbidden needle from fragments (`"IOHID" + "RequestAccess("`, `"NSWorkspace" + ".shared"`, `"Task" + ".sleep"`, `"CG" + "RequestListenEventAccess"`), so no forbidden literal appears in `Tests/`. §11 T-004 states the mechanism; §13 G5 documents that it stays green on a spec-following implementation, and the gate's G5 note is normative. |
| SR3B-02 | G4 framing now requires the phrase `required to (complete|finish) setup` per file (table-cell adjacency can no longer pass it); adds bans for the live `SETUP:195` "Input Monitoring … event-driven hotkey access" claim and the live `troubleshooting:15` "Only Microphone and PostEvent are required" claim; `faster hotkey`/`only affects` are claim-form patterns so truthful negations are not matched. Docs remain flattened (markup stripped, whitespace collapsed — equivalent to multiline `\s+` matching), so real wrapping/markup is tolerated. Verified on live docs: every intended claim fires. |
| SR3B-03 | G2/G3 now pin **eight** required methods (T-001/T-002/T-004/T-005 plus T-006/T-008/T-009/T-010) and raise minima: `PermissionGuidanceTests` 8, `MainPageRuntimeTests` 22, `MainPageViewTests` 21, `AppBehaviorTests` 7, `AppStoreFlowTests` 26, with `MainPageStateTests` 20, `MainPageIntegrationTests` 21 and `WindowLifecycleTests` 11 (T-010 pins the existing regression test). Floor arithmetic: 336 + 7 new methods = 343. §11 lists the names and T-mapping; §13 G2/G3 use the same numbers. |
| SR3B-04 | G8 extraction replaced by an indentation-agnostic `python3` scan: it finds `case .inputMonitoring:` at any indentation and ends at the first line at or left of that indentation starting with `case`/`default:`/`}`. Nesting the switch deeper or adding blocks inside the case still passes; only a behaviorally wrong branch (pane/sleep/CG/no IOHID/no re-read) fails. `python3` is now a §13 prerequisite. |
| SR3B-05 | Silent failures fixed: G2/G3/G8 summary, count and equality checks now print an explicit `FAIL: …` before exiting (including G3's renamed/absent-suite path via `grep -c … || true`). |

### Revision 5 disposition

Round-4 review (`PASS`): [spec-review-r4.md](<../logs/hai-build-loop/INT-021/spec-review-r4.md>). These are gate
robustness and trace-hygiene fixes only; no requirement, test plan, floor, minimum or preservation item changes.
The contract is frozen after this revision.

| Finding | Disposition in draft 5 |
|---|---|
| SR4-01 | G4's three claim patterns are now claim-aware through a new `claim_absent_affirmative` helper (`python3`): any match whose 60-character window contains `not`/`never`/`no longer`/`n't` is treated as a truthful negation and skipped. The `event-driven hotkey` alternative is scoped to the stale positive forms (`(complete|finish) setup and event-driven hotkey`, `event-driven hotkey … (needed|required) for complete setup`), `only affects` now includes the claimed latency object, and the auto-listing alternative is scoped to explicitly automatic forms so a truthful `Echo is listed` sentence passes. Live stale claims still fail; the reviewer's four truthful negations now pass (verified). §13 G4 prose updated. |
| SR4-02 | Per-file framing now requires the bound sentence pattern `input monitoring (is|are|remains?|stays?) required to (complete|finish) setup` — no `[^.]` subject bridge, so flattened table-cell adjacency cannot satisfy it. Reproduced: the reviewer's vacuous counterexample now fails at the framing check; corrected docs still pass. §13 G4 verification note updated. |
| SR4-03 | §2's R-009 row no longer lists T-008 (T-008 maps R-006/R-010 only); mapping is reciprocal again. |
| SR4-04 | Remaining silent `set -e` aborts fixed: G2 `swift test list`/`swift test`, G3's `swift test --filter`, G6's bare `test`s and G7's `test -z` now print a named `FAIL: …` cause (G7 includes `$unexpected`) before exiting. |

## 0. Recon basis for DEC-076 (factual context, not requirements)

DEC-076 required a real test before choosing the fix. The test was executed on macOS 26.7.1 (arm64, Swift
6.2.3) on 2026-11-04 and is recorded in [recon-report.md](<../logs/hai-recon/INT-021/recon-report.md>) with its
raw artifacts. The findings that drive this contract:

- **Never-asked app registers.** `iohid-run1.log` (bundle `com.echo.recon.iohid-int021`, no TCC decision)
  records only the state transitions: `PRE ... iohid_listen=unknown(2)`, then
  `IOHIDRequestAccess returned granted=false`, then `POST ... iohid_listen=denied(1)`. The system
  "Keystroke Receiving" alert was captured live as an AX dump in `recon-report.md` R1 (it names the app and
  exposes Open System Settings/Deny), not by that log; `pane-rows.txt` shows
  `ROW text="ProbeIOHID.app" checkbox value=0 enabled=1`. `cg-run1.log` shows the same for
  `CGRequestListenEventAccess()` on a second fresh bundle. Both request APIs register a never-asked app in the
  Input Monitoring pane.
- **A decided record does not re-prompt.** `iohid-run3-denied.log` and `cg-run2-denied.log` start from a listed
  row with the toggle off (`denied(1)`); both request APIs return `false` immediately, change nothing and show
  no alert. Only the user toggling the pane row (or removing and re-adding it) changes the decision.
- **Request timing (recon R5 addendum, `iohid2-poll.log`).** `IOHIDRequestAccess returned granted=false
  after=0.003s`; the prompt owner `universalAccessAuthWarn` appears at `t=0.25s`; `IOHIDCheckAccess` flips
  `unknown(2)` → `denied(1)` at `t=1.00s` while the prompt is still unanswered; `CGPreflightListenEventAccess()`
  stays `false` until the user allows; the log does not record when the prompt was dismissed. The request's
  Boolean return is therefore not the user's answer and must not gate any decision; re-reading is mandatory.
  Because the immediate post-return read (~3 ms) precedes both the prompt (0.25 s) and the IOHID flip (~1 s),
  it normally sees `unknown`; a `denied` observation belongs to a later activation/Refresh read (F-003).
- **Tri-state vs boolean.** `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)` reports
  `granted(0)/denied(1)/unknown(2)` and distinguishes "never asked" from "listed but off";
  `CGPreflightListenEventAccess()` is boolean only (`OBS-014`). `pane-dump.txt` shows the pane exposes
  `AXButton Add` / `AXButton Remove`.
- **No Info.plist mechanism.** macOS 26 ships no Input Monitoring purpose string; registration is a TCC access
  attempt, not an Info.plist declaration (`OBS-014`).
- **This machine is not the dead end.** Echo is listed with the toggle on and the installed 0.4.0.rc.2 setup
  page reads `Granted` for Input Monitoring (`pane-rows.txt`, `echo-ui-dump.txt`, `OBS-013`). The H46
  empty-pane state is therefore not reproducible locally today; the reachable states are the never-asked
  machine and the stale/denied row. The hotkey independence observation is exactly that — no record makes it a
  product claim.
- **Hotkey half of DEC-076 — evidence limitation.** The shipped diagnostics records at
  `~/logs/echo_diagnostics.log:11621` and `:11723` show `listen-event access=false`, the backend list
  `eventTap,globalMonitor,poll` and aggregate hotkey down/up counts. They do **not** attribute those events to
  a specific backend, and no new Accessibility-only hotkey experiment was run on 2026-11-04; recon R3 is a log
  reread, not a new experiment. DEC-076 is fully answered for the request/registration half and only partially
  answered for the hotkey half. The observation is consistent with `ASM-010`'s premise but does not verify it
  across builds, so `ASM-010` stays soft/unverified; no requirement or product copy is built on it (evidence
  limitation only), and the step stays required per DEC-078.
- **The Accessibility path's real behavior.** `EchoWindowController` hides the Accessibility Grant button
  whenever keyboard output is granted, and `PermissionGuidance.paneToOpen` returns `.accessibility` before
  `.inputMonitoring`, so the current production Accessibility action cannot route to the Input Monitoring pane
  from a visible button. The pre-existing `CGRequestListenEventAccess()` call inside the Accessibility request
  path (`MainPageRuntime.swift:556`) is part of INT-009's approved request sequence and is therefore **preserved
  unchanged**; this intent changes nothing in that path (draft-1's "empty pane from the Accessibility action"
  premise was unsupported, and draft-2's optional SD-010 cleanup is retired). The Input Monitoring Grant action
  is the only listen-event registration site this contract adds.

These statements are the DEC-076 answer. They constrain the design but authorize nothing on their own; the
requirements below come from the human records.

## 1. Purpose and non-goals

Make the Input Monitoring setup step completable from the setup page. On an explicit **Grant** action Echo
performs one TCC request-access attempt that can register a never-asked Echo, then re-reads the actual state. If
the prompt is denied or no prompt appears, Echo states the exact remaining action and the System Settings route
for the observed state instead of opening an empty pane and leaving the user guessing. The step stays a required
setup step. Everything else about permissions, setup, dictation and the main window is preserved, including
INT-009's approved polling-fallback explanation.

In scope:

- The Input Monitoring request action, its tri-state observation, and the rule that the action never opens a
  pane and never fights the system prompt.
- The Input Monitoring row/status copy in the existing Keyboard access card, including the exact remaining
  action, the explicit System Settings navigation and the required-not-optional framing.
- The transient permission snapshot/state plumbing needed to render that copy and re-check it on app
  activation and after the request, with the tri-state structurally derived from the observed readings.
- README / `docs/SETUP.md` / `docs/troubleshooting-permissions.md` consistency for this behavior.
- Preserving INT-009's Accessibility/PostEvent request sequence (including its pre-existing listen-event
  request call), timing, pane ordering and recovery guidance unchanged (R-008), and preserving its
  polling-fallback explanation (R-009).

Non-goals and authority limits:

- No automatic listing of Echo in the Input Monitoring pane at launch. DEC-078 defers it explicitly; this
  contract must not implement launch-time registration or a launch-time permission prompt.
- No product, code, test or automated-gate TCC reset/grant manipulation, no `tccutil` invocation by the product
  or any gate, no profile/signed-configuration trick and no Info.plist purpose-string invention. The only
  registration mechanism is the user-triggered request API. An **explicitly human-authorized manual**
  `tccutil reset` is permitted only as manual test setup inside §12 (MV-001) and is never run by this spec's
  automation.
- No release/version bump, DMG, install/reinstall, release notes or publication. No network/provider calls. No
  new third-party dependency or target.
- No changes to hotkey matching or user-selectable shortcuts (INT-020), the recording HUD palette (INT-022),
  provider/config behavior, History behavior/copy, clipboard convention, login policy or the Speech Service.
- No redesign of the Accessibility/PostEvent request sequence, its 750 ms wait, its pane ordering or its
  recovery guidance. This intent does not add, remove or reorder calls in that path, does not restructure
  `PermissionGuidance.paneToOpen`, and does not require a different pane from the Accessibility action.
- No new page, card, row or settings control. The existing Grant button and row text carry the contract; the
  `unknown` state's route is explicit navigation copy, not a new button (SD-013).
- No changes to `README` permission content beyond this feature's claims, no change to `.hai/state.yaml`,
  `spec.md` or any other `docs/*-spec.md`, and no commit/push from this writer.

## 2. Traceability summary

| R | Source intent | Human decisions / preservation basis | Flows / use cases / tests |
|---|---|---|---|
| R-001 | INT-021 | DEC-076 (request half, tested), DEC-077 | F-001/002/004; UC-001/002/003/011; T-004; MV-001/005 |
| R-002 | INT-021 | DEC-078, DEC-077 | F-008; UC-007; T-005; MV-006 |
| R-003 | INT-021 | DEC-077, DEC-078 (precedence is SD-002/SD-011) | F-003; UC-005/006; T-001/T-006; MV-004/007 |
| R-004 | INT-021 | DEC-077 (H46: the `+`/Applications dead end must end) | F-001/002/004; UC-002/003/004; T-002/T-007; MV-001..004 |
| R-005 | INT-021 | DEC-077 (exact action replaces the empty pane); timing basis recon R5 | F-001/002/004; UC-001/002/004; T-002/T-004; MV-001/002/004/005 |
| R-006 | INT-021 | DEC-078; INT-009 R-012 compatibility (fallback explanation preserved) | F-005; UC-009; T-006/T-008; MV-008a |
| R-007 | INT-021 | DEC-077, DEC-078 | F-003/007; UC-006; T-006/T-010; MV-007 |
| R-008 | INT-021 (scope boundary) | INT-009 R-012 compatibility (Accessibility behavior preserved) | F-006; UC-008; T-003/T-004; MV-008b |
| R-009 | INT-021 (scope boundary) | INT-009 `spec.md:106`/`:111` and `UC-009` (`spec.md:322`) (fallback explanation preserved) | F-007; UC-010; T-011 + full suite; MV-009 |
| R-010 | INT-021 | DEC-077, DEC-078; INT-009 `spec.md:111`/`UC-009` preservation | G4; MV-009 |

Coverage disposition:

- **INT-021** is the intent: the Input Monitoring step must stop being a dead end and become completable from
  the setup page with at most the toggle action. R-001..R-010 implement it without adding scope.
- **DEC-076** ordered the empirical test. The request/registration half is answered (§0, `OBS-011`/`OBS-012`/
  `OBS-014`) and R-001/R-003/R-005 use it; the hotkey half is only a log observation, never a controlled
  experiment, so it is recorded as an evidence limitation and no requirement is built on it.
- **DEC-077** supplies the target and the fallback: populated pane with only a toggle when possible, and the
  exact remaining action when it is not. R-003/R-004/R-005 implement the fallback honestly; R-010 keeps
  documentation from contradicting it.
- **DEC-078** keeps Input Monitoring a required step and explicitly defers automatic listing at launch.
  R-002 (no launch-time registration), R-003 (preflight remains the readiness gate), R-006 (blocker and copy)
  and R-010 (docs) implement the deferral without weakening the requirement.
- **INT-009 R-012, `spec.md:106`/`:111` and `UC-009` (`spec.md:322`)** are the approved preservation basis:
  R-012 for the in-window requestability and Accessibility recovery behavior; `spec.md:106`/`:111` (setup
  checklist distinct from runtime fallback; "UI says setup is incomplete while separately explaining any
  available fallback") and UC-009's "existing fallback not banned" for the polling-fallback explanation that
  R-006/R-009/R-010 preserve. `spec.md` §2.4 (save/Test/freshness rules) is unrelated and is not cited.
- **H46** (point 1 of the Harrison feedback), **H57** ("lets create an intent to test this out…") and **H58**
  ("for 2: stay a required step. we will try to figure it out later.") are the provenance of
  INT-021/DEC-076..078. They support the records but are not used as independent requirement sources.
- `ASM-010` is cited in §8 and stays soft. `OBS-011..OBS-014` and `RES-004` are factual context only. The
  §0 hotkey evidence limitation is not a new requirement and not a human decision.

## 3. Normative requirements

### R-001 — Register on the explicit Grant action, then re-read

On an explicit Input Monitoring **Grant** activation, Echo **MUST** perform one request-access attempt that can
register a never-asked Echo with the OS listen-event service, and **MUST** then re-read the permission state
per R-003. The request's Boolean return value is **not** the user's decision and **MUST NOT** be used as the
observed state: `false` does not mean the user denied, and Echo **MUST NOT** block waiting for the prompt's
answer. Echo **MUST NOT** treat the request attempt as the registration UI's owner: the macOS prompt, when it
appears, is left alone. Registration **MUST** be the TCC access attempt only: no Info.plist purpose string, TCC
reset, `tccutil`, profile or other grant automation. The specific request API and the single-call implementation
are `SD-001`, not a human requirement.

`Trace: INT-021 (the step must become completable from the setup page); DEC-077 (populated-pane target). Response: DEC-076 ordered the empirical test this contract relies on, but DEC-076 is not itself the authority for a requirement — the tested answer is §0 context.`

### R-002 — No launch-time or background registration

Echo **MUST NOT** call an Input Monitoring request API during launch, startup, `applicationDidBecomeActive`,
refresh, reconcile, diagnostics, tests or any other automatic/background path. No launch-time prompt or row may
be created for Echo. Automatic listing of Echo at launch remains deferred exactly as DEC-078 states: this
contract neither implements it nor promises it in UI or documentation. The Accessibility Grant action's own
request sequence is governed by R-008, not by this section.

`Trace: INT-021; DEC-078 (automatic listing deferred); DEC-077 (the user action, not launch, completes the step).`

### R-003 — Honest tri-state, structurally derived from the observed readings

Echo **MUST** represent Input Monitoring in its transient permission snapshot and rendered state as exactly one
of `unknown`, `denied`, `granted`, derived as follows:

1. `granted` **MUST** be reported only when the boolean `CGPreflightListenEventAccess()` preflight used by the
   setup gate is `true` (the IOHID result cannot override a false preflight).
2. When the preflight is `false` and `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)` equals
   `kIOHIDAccessTypeDenied`, the state **MUST** be `denied`.
3. Every other non-granted combination — IOHID `unknown`, an unrecognized raw value, or IOHID `granted` with a
   false preflight — **MUST** be `unknown`.

The tri-state **MUST** be the single stored permission value on the snapshot type and the boolean **MUST** be
derived from it (or vice versa in one validating initializer), so a `granted` boolean can never coexist with a
different tri-state (`SD-011`); the precedence above is `SD-002`. The existing boolean preflight **MUST** remain
the readiness gate (R-006). In the `unknown` state the UI and status text **MUST NOT** assert that Echo is
listed in the pane; the present-tense "listed with its switch off" claim is reserved for `denied`, where the
observed decision proves a row exists. In `granted`, the row reports granted.

`Trace: INT-021; DEC-077 (observed-state-specific guidance); DEC-078 (the required step uses the preflight). Normalization precedence and structural derivation are engineering choices, not human rules.`

### R-004 — State the exact remaining action and the route for the observed state

For every Input Monitoring state the row detail **MUST** state the exact remaining action, not a generic
"enable Echo":

- `granted`: access is granted; no action.
- `denied`: Echo appears in the Input Monitoring list with its switch off; if a macOS prompt is still showing,
  choose Open System Settings (or Deny) and turn Echo on in System Settings → Privacy & Security → Input
  Monitoring; if that does not take effect, toggle Echo off and on, or remove Echo with `−` and re-add
  `~/Applications/Echo.app` with `+`.
- `unknown`: Input Monitoring is required to finish setup; click **Grant** so macOS asks for access; if macOS
  shows the Keystroke Receiving prompt, choose Open System Settings; in System Settings → Privacy & Security →
  Input Monitoring turn Echo on if it is listed, otherwise click `+` and choose Echo from the Applications
  folder.

Both non-granted states **MUST** name the explicit System Settings → Privacy & Security → Input Monitoring
navigation so the user can reach the pane without Echo opening it (R-005). Every non-granted state's copy
**MUST** also say to quit and reopen Echo if the row still reads **Needs action** after returning. The copy
**MUST NOT** call Input Monitoring optional, **MUST NOT** claim Echo is already listed in `unknown`, and
**MUST NOT** stop at "enable Echo in Input Monitoring" without the state-specific recovery and navigation.

`Trace: INT-021; DEC-077 (exact remaining action instead of an empty pane; H46 point 1 names the `+`/Applications dead end).`

### R-005 — Never open a pane from the Grant action; the copy is the route

The Input Monitoring Grant action **MUST NOT** open System Settings or any permission pane — not before the
request, not while the request is in flight, and not after it returns, whether or not a system prompt is
visible. It **MUST NOT** use a fixed elapsed delay as a trigger, **MUST NOT** block on the prompt, and
**MUST NOT** dismiss or manipulate the system prompt. After the request returns the request action **MUST** read the snapshot once per R-003 to build the status
message; the effect runner's existing single `refresh()` then re-reads the snapshot to render R-004's row. There
is no additional, timed or repeated read. The copy's explicit navigation and the prompt's own **Open System
Settings** button are the only routes to the pane. A later app-activation refresh or the existing **Refresh Status** action
re-reads the state; no timed follow-up read or open is part of the action. If the task is cancelled or the app
is shutting down after the request returns, no state claim and no UI action may follow.

`Trace: INT-021; DEC-077 (the exact remaining action replaces the empty-pane dead end; the user, not an automatic window, reaches the pane). Timing basis: recon R5 (§0) — non-authority evidence for why no automatic open can be made safe.`

### R-006 — Keep Input Monitoring a required setup step and the copy honest

Input Monitoring **MUST** remain a required setup step. `SetupBlocker.inputMonitoring` **MUST** still be
appended whenever the boolean preflight is `false`, setup **MUST NOT** report complete while it is missing, and
the row **MUST** remain in the Keyboard access card with its Grant action. Row/detail/status/diagnostic copy —
including `AppBehavior.runtimeText` and the `EchoWindowController` hotkey detail — **MUST NOT** describe the
permission as optional and **MUST NOT** claim Input Monitoring is what makes the hotkey work or is required for
the hotkey. It **MAY** say the permission is required to complete setup, and it **MAY** preserve INT-009's
existing separate explanation that the polling fallback may still work with slower release detection (R-009).
`SetupReadiness` blocker order, the remaining-step count, the ready guidance and the other blocker semantics
**MUST** stay unchanged.

`Trace: INT-021; DEC-078 (stays a required step even if Accessibility alone keeps the hotkey working); INT-009 R-012 compatibility (the approved fallback explanation is preserved, not deleted).`

### R-007 — Re-check honestly; permission state is transient

Echo **MUST** re-read the permission snapshot when the app becomes active and after the Grant action's request
boundary returns, and **MUST** render the newly observed state without requiring a relaunch when the OS reports
the new value. No permission state, tri-state, or guidance result may be persisted to `config.json`,
`connection-receipt.json`, `transcription-history.json`, `UserDefaults`, or any new file; all of it is transient
and reconstructed by reading the OS. When a fresh grant is not yet visible in the current process, the copy
**MUST** direct the user to quit and reopen Echo (R-004).

`Trace: INT-021; DEC-077 (honest observed state); DEC-078 (the required step is re-evaluated, not cached).`

### R-008 — Preserve INT-009's Accessibility/PostEvent behavior

The Accessibility Grant action's existing request sequence — including its pre-existing listen-event request
call — its 750 ms settle, its re-read and its Accessibility-first pane recovery **MUST** remain unchanged. This
intent **MUST NOT** add, remove or reorder calls in that path, restructure `PermissionGuidance.paneToOpen`, or
require a different pane from that action. `PermissionGuidance.paneToOpen` keeps its existing ordering and
signature, and Accessibility recovery guidance (request → pane → relaunch when stale) is preserved. The Input
Monitoring Grant action does not request Accessibility or PostEvent. Microphone, Accessibility and Input
Monitoring remain requestable in-window.

`Trace: INT-021 (scope boundary); INT-009 R-012 compatibility (approved Accessibility recovery and in-window requestability are preserved). DEC-077/DEC-078 do not authorize an Accessibility redesign and are not cited for one.`

### R-009 — Preserve everything else, including the approved fallback explanation

Except for R-006's copy, all other behavior **MUST** remain unchanged. Specifically, the Microphone and Accessibility rows and copy,
the setup page, the ready/non-actionable hint, the separate runtime-fallback explanation INT-009 approved (the
UI may say setup is incomplete while the existing polling fallback may still work; a poll backend is never
called an event-driven backend), the `HotkeyMonitor` event-tap/global-monitor/poll backends and their start
policy, hotkey matching and shortcut selection (INT-020), the recording HUD palette/layout (INT-022),
provider/config behavior, History persistence and its Copy write, the no-clipboard dictation convention, and
login policy **MUST NOT** change. No third-party dependency, network call, release/version/DMG/install action,
or new UI surface is added.

`Trace: INT-021 (scope boundary). Compatibility: INT-009 R-012 (in-window requestability and Accessibility recovery), spec.md:106/:111 (setup checklist distinct from the runtime fallback; separate fallback explanation) and UC-009 (spec.md:322, existing fallback not banned) require the fallback explanation preserved.`

### R-010 — Documentation matches the behavior

`README.md`, `docs/SETUP.md` and `docs/troubleshooting-permissions.md` **MUST** state that Input Monitoring is
required to complete setup; **MUST** describe the Grant request action and the exact remaining actions for the
non-granted states (turn on; toggle off/on or remove and re-add; `+` and Applications; quit and reopen; the
System Settings → Privacy & Security → Input Monitoring route); and **MAY** preserve the existing
polling-fallback explanation. They **MUST** replace `docs/troubleshooting-permissions.md`'s current
statements that `Request Input Monitoring` "requests every permission", calls `CGRequestListenEventAccess()`, or
"opens the Input Monitoring pane", and that Input Monitoring "only affects hotkey release latency". They
**MUST NOT** call the permission optional, **MUST NOT** claim the hotkey requires it or that it is what makes the
hotkey work, and **MUST NOT** claim Echo lists itself at launch. An explicit statement that automatic listing at
launch is deferred is allowed and honest (DEC-078). INT-009's fallback explanation may stay.

`Trace: INT-021; DEC-077 (the documented user path must not dead-end); DEC-078 (required step, launch listing deferred); INT-009 R-012 compatibility (fallback explanation may stay).`

## 4. Architecture and component boundaries

| C | Component | Responsibility | Must not |
|---|---|---|---|
| C-001 | `MainPageRuntime.livePermissions()` (production) | Read the preflight + IOHID value, normalize once into `InputMonitoringAccess` through the validating `MainPagePermissions` initializer, supply the snapshot on every refresh | Cache, persist or synthesize a listing claim; read TCC in tests |
| C-002 | `MainPageRuntime.liveRequestPermission(.inputMonitoring)` (production) | Perform the one request attempt (`SD-001`), re-read the snapshot, return the pure step status message carrying R-004's copy | Sleep then open a pane; open any pane; block on the prompt; treat the Boolean return as the state; request on launch |
| C-003 | `MainPageRuntime.requestPermission(_:)` (effect runner) | Ignore a duplicate tap for the same permission while a request is in flight (`SD-012`), invoke the injected boundary, store the transient status message, then `refresh()` | Own TCC or pane policy; write state to disk |
| C-004 | `MainPageDependencies.requestPermission` | The injected async boundary (existing pattern) | Change signature in this intent |
| C-005 | `InputMonitoringAccess` + `IOHIDListenAccess` (model) | Tri-state plus the normalized IOHID reading | Persist; be derived in the view |
| C-006 | `MainPagePermissions` (model) | Validating initializer derives the tri-state and exposes `listenEvents` as a computed boolean (`SD-011`) | Expose an initializer that takes the boolean and the tri-state independently; default either field |
| C-007 | `PermissionGuidance.inputMonitoringDetail` / `inputMonitoringStep` | Pure state → (no pane, row copy, step status message) policy | Perform I/O or read TCC |
| C-008 | `PermissionGuidance.paneToOpen` | Existing Accessibility-first pane resolution for the Accessibility path (R-008) | Change ordering, signature or add the Input Monitoring action as a caller |
| C-009 | `AppState` / `AppRefreshSnapshot` / `AppStore` reducer | Carry the tri-state transiently into rendered state with a computed boolean | Store an independent boolean, open panes, call TCC, or write files |
| C-010 | `EchoWindowController` | Render status/detail for the existing row from the tri-state; keep identifiers and target wiring; fix the hotkey detail wording (R-006) | Decide the pane policy or perform I/O during render |
| C-011 | `AppBehavior.permissionText` / `runtimeText` | Honest diagnostics and status text; no Input-Monitoring-gates-hotkey claim | Claim IM gates the hotkey or is optional |
| C-012 | `SetupState`, `AppDelegate`, `HotkeyMonitor` | Unchanged readiness blocker (boolean preflight), unchanged activation refresh, unchanged backends | Change signature/order/start policy |

The pure policy exists so the DEC-077 copy/status rule is unit-testable without TCC. The production boundary is
the only place that calls `IOHIDRequestAccess`/`IOHIDCheckAccess`; this intent's Input Monitoring action contains
no pane-opening site at all.

## 5. Data model, I/O contracts, validation and state ownership

### 5.1 Types

| Type / field | Shape | Owner | Persisted |
|---|---|---|---|
| `InputMonitoringAccess` | enum `unknown \| denied \| granted`; `init(preflightGranted: Bool, iohidListenAccess: IOHIDListenAccess)` | model (`AppState.swift`) | No |
| `IOHIDListenAccess` | enum `unknown \| denied \| granted`, normalized from `IOHIDCheckAccess`'s numeric raw value (0 granted / 1 denied / 2 unknown; unrecognized → `.unknown`) | model (`AppState.swift`) | No |
| `MainPagePermissions.inputMonitoring` | `InputMonitoringAccess` — the only stored permission value | validating model (`MainPageRuntime.swift`) | No |
| `MainPagePermissions.listenEvents` | computed `Bool` (`inputMonitoring == .granted`) | same type | No |
| `MainPagePermissions` initializer | `init(microphone:accessibility:postEvents:preflightListenEventAccess: Bool, iohidListenAccess: IOHIDListenAccess)`; no defaulted parameter, no `listenEvents:` parameter | same type | No |
| `AppState.inputMonitoringAccess` | `InputMonitoringAccess = .unknown`; `listenEventAccess` is a computed `Bool` | reducer state | No |
| `AppRefreshSnapshot.inputMonitoringAccess` | `InputMonitoringAccess`; `listenEventAccess` computed | derived-text input | No |
| `AppEvent.refreshEnvironment(...)` | carries `inputMonitoring: InputMonitoringAccess` (replaces the independent `listenEventAccess` boolean) | reducer event | No |
| `InputMonitoringStep` | `{ pane: PermissionPane?, statusMessage: String }`; `pane` is always `nil` for the Input Monitoring action | pure guidance | No |
| `AppState.runtimeOverride` | transient status string | reducer state | No |

No new persisted file, key, schema or migration. `config.json`, `connection-receipt.json`,
`transcription-history.json` and login preference are untouched.

**Fixture and call-site migration (SR-06; inventory corrected in revision 3).** The validating initializer
replaces every direct boolean construction. `MainPagePermissions` construction sites (16): production
`MainPageRuntime.swift:541`; `MainPageRuntimeTests.swift:208` (`.init`), `:370`, `:383`, `:675` (fixture default);
`MainPageIntegrationTests.swift:13`, `:360`, `:411`, `:444`, `:447`, `:562`, `:1329` (fixture default);
`WindowLifecycleTests.swift:162`, `:184`, `:369`, `:379`. They pass the observed preflight + IOHID pair instead;
a fixture can no longer compile a `listenEvents: true` + `.unknown`/`.denied` pair. Boolean-argument sites for
`AppRefreshSnapshot`/`.refreshEnvironment(...)` pass `inputMonitoring:` instead of `listenEventAccess:`:
`AppBehaviorTests.swift:84`/`:90`/`:95` (snapshot helper), `AppStoreFlowTests.swift:17`, `:36`, `:55`, `:77`,
`:96`, `:118`, `:457`, and `MainPageStateTests.swift:46`; the event field and reducer read them at
`AppStore.swift:30`/`:180`/`:186`/`:192` and `MainPageRuntime.swift:170`. Direct `AppState.listenEventAccess`
writes (5) become `state.inputMonitoringAccess` (`.granted`/`.denied`/`.unknown`): `MainPageViewTests.swift:190`,
`:197`, `:384`, `:805` and `MainPageStateTests.swift:224`. The stored boolean declaration and computed readiness
input are `AppState.swift:101`/`:139`/`:149`; `SetupState.swift:161`/`:166` keeps taking the computed boolean and
does not change.
### 5.2 State derivation

| Preflight (`CGPreflightListenEventAccess`) | IOHID (`IOHIDCheckAccess`) | State | Grant opens pane? | Row detail contract |
|---|---|---|---|---|
| `true` | any | `granted` | No | access granted |
| `false` | `denied(1)` | `denied` | No | listed with switch off; prompt sentence; navigation; toggle; toggle off/on or remove/re-add; quit/reopen |
| `false` | `unknown(2)` or other | `unknown` | No | required; Grant; prompt sentence; navigation; turn on if listed; `+` → Applications; quit/reopen |
| `false` | `granted(0)` | `unknown` | No | same as unknown (do not claim granted; reopen resolves the cached preflight) |

Derivation is pure and happens once, in the validating initializer:
`preflightGranted ? .granted : (iohidDenied ? .denied : .unknown)`, with `listenEvents` computed as
`inputMonitoring == .granted`. The last row is deliberate: the setup gate and the rendered state must not
disagree, and an IOHID denial is the only state allowed to assert a listed row.

### 5.3 I/O contracts

| Boundary | Contract | Failure / edge behavior |
|---|---|---|
| Request | Production calls `IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)` once per attempt (`SD-001`); side-effecting TCC prompt; never on launch/refresh/background | Return value is not truth; read state after it returns. If the task is cancelled/shutting down, no pane and no state claim. |
| Read | `CGPreflightListenEventAccess() -> Bool`; `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) -> IOHIDAccessType` | Unrecognized raw values normalize to `unknown`; a false preflight never renders `granted`. |
| Pane from IM action | None. The Input Monitoring action has no `NSWorkspace`/pane call. | Any pane open from that action is a defect. |
| Pane from Accessibility action | Unchanged existing `paneToOpen` + `NSWorkspace.shared.open` behavior (`R-008`); the path's pre-existing listen-event request call is preserved | Accessibility recovery text and order unchanged. |
| Status | The request boundary returns a non-empty `String?` for every non-granted result; the runtime stores it in `runtimeOverride` | Empty/nil for a non-granted request is a defect. |
| No I/O | No file, network, Info.plist, `tccutil` or profile operation | Tests must never execute a real TCC or pane-open API. |

### 5.4 Validation

- Structural invariant: `listenEvents == true` iff `inputMonitoring == .granted`. It is enforced by the single
  validating initializer and the computed boolean (`SD-011`); no initializer may accept the pair independently,
  and no fixture may use a defaulted pair. The absence of a boolean constructor parameter is a code-review /
  fixture-migration check (§14), not an executable assertion; T-001's matrix is the executable invariant.
- Invariant: `denied` only when the preflight is false and IOHID reports denied; a false preflight is never
  rendered as `granted`; an unrecognized IOHID raw value is `unknown`.
- Invariant: `denied` copy contains the listing claim, the prompt sentence, the navigation, the toggle and the
  remove/re-add actions; `unknown` copy contains the required framing, Grant, the prompt sentence, the
  navigation and the `+`/Applications route and no present-tense listing claim; both non-granted copies contain
  the navigation and quit/reopen.
- Invariant: the request status message is non-empty for every non-granted state and never says granted unless
  the state is `granted`.
- Invariant: the Input Monitoring action's pure policy returns `pane == nil` for all three states.
- No permission value is read from or written to disk.

### 5.5 Persisted vs transient ownership

Transient: the whole permission snapshot, `AppState.inputMonitoringAccess`, `runtimeOverride`, and the setup
readiness derived from the computed boolean. Persisted: nothing added by this intent. A relaunch re-reads the
OS; the UI never restores a previous grant claim from storage.

## 6. Flows

- **F-001 — Grant from `unknown` (never asked).** Row visible because preflight is false → user clicks Grant →
  event `.inputMonitoringPermissionRequestTapped` → effect `.requestInputMonitoringPermission` → the runtime
  ignores a duplicate in-flight tap (`SD-012`) → injected boundary → production performs one
  `IOHIDRequestAccess` attempt (`SD-001`) → request returns in ~3 ms (recon R5) → production re-reads preflight
  + IOHID immediately. That read precedes the prompt (0.25 s) and the IOHID flip (~1 s), so it normally yields
  `unknown`: required/Grant/navigation/`+`/quit copy (a `granted` read is possible only when the preflight
  already reads true). A later activation/Refresh read (F-003) may then observe `denied` while the prompt is
  still unanswered: the listed/toggle/navigation copy with the still-open-prompt sentence. In every branch: no
  pane is opened, the system prompt is left alone (R-005), and the runtime stores the status message for the
  existing refresh to render.
- **F-002 — Grant from `denied` (stale or switched-off row).** User clicks Grant → request API no-ops per §0
  (no new prompt) → state read `denied` → row detail states the navigation, the toggle and stale-row recovery.
  No pane opens and no fixed sleep exists.
- **F-003 — Return from Settings / activation.** `applicationDidBecomeActive` → `runtime.requestRefresh()` →
  permissions re-read (preflight + IOHID) → `refreshEnvironment` carries the tri-state → reducer updates state
  and derived texts → row becomes `granted` (blocker clears) or stays `Needs action` with the reopen
  instruction. No relaunch is required when the OS reports the new value. This later read is also where a
  `denied` observation appears after the request path's immediate read saw `unknown` (F-001).
- **F-004 — `unknown` after the request.** No prompt appeared or no decision exists. No pane is opened. The row
  detail carries the required framing, Grant retry, the explicit System Settings → Privacy & Security → Input
  Monitoring navigation, the `+`/Applications fallback and quit/reopen. A later Grant (after the previous
  attempt finished) repeats the same request path.
- **F-005 — Required step.** While preflight is false, `.inputMonitoring` is a blocker, the banner counts it,
  and setup is not complete. Once granted, the blocker clears and the existing ready guidance appears only when
  every other blocker is clear.
- **F-006 — Accessibility Grant action (preserved).** Keeps its existing request sequence unchanged (including
  its pre-existing listen-event request call), waits the existing 750 ms, re-reads, and routes through the
  unchanged Accessibility-first pane resolution. It never opens the Input Monitoring pane from a visible
  state.
- **F-007 — Regression path.** All other rows, the ready hint, the polling-fallback explanation, hotkey
  start/release, HUD, History, provider and login flows behave exactly as before; the full suite remains green.
- **F-008 — Launch/refresh performs no registration.** Launch, `start()`, `refresh()` and activation re-read
  the snapshot and may render Needs action, but invoke no request API and create no prompt or row. The injected
  permission-read counter increases and the request boundary is never called.

## 7. Interface sketch (non-normative)

```swift
// Model — names may change locally; the state set, derivation and ownership are normative.
enum IOHIDListenAccess: Equatable {
    case unknown, denied, granted
    // The production read maps IOHIDCheckAccess(kIOHIDRequestTypeListenEvent).rawValue.
    init(rawValue: Int) {
        switch rawValue {
        case 0: self = .granted
        case 1: self = .denied
        default: self = .unknown          // kIOHIDAccessTypeUnknown or unrecognized
        }
    }
}

enum InputMonitoringAccess: Equatable {
    case unknown, denied, granted
    init(preflightGranted: Bool, iohidListenAccess: IOHIDListenAccess) {
        if preflightGranted { self = .granted }
        else if iohidListenAccess == .denied { self = .denied }
        else { self = .unknown }
    }
}

struct MainPagePermissions {
    let microphone: MicrophonePermission
    let accessibility: Bool
    let postEvents: Bool
    let inputMonitoring: InputMonitoringAccess         // single stored permission value
    var listenEvents: Bool { inputMonitoring == .granted }

    init(microphone: MicrophonePermission, accessibility: Bool, postEvents: Bool,
         preflightListenEventAccess: Bool, iohidListenAccess: IOHIDListenAccess) {
        self.microphone = microphone
        self.accessibility = accessibility
        self.postEvents = postEvents
        self.inputMonitoring = InputMonitoringAccess(preflightGranted: preflightListenEventAccess,
                                                     iohidListenAccess: iohidListenAccess)
    }
}

struct InputMonitoringStep: Equatable {
    let pane: PermissionPane?                          // always nil for the Input Monitoring action
    let statusMessage: String
}

enum PermissionGuidance {
    static func inputMonitoringStep(access: InputMonitoringAccess) -> InputMonitoringStep
    static func inputMonitoringDetail(access: InputMonitoringAccess) -> String
    // Existing Accessibility-path routing; unchanged by this intent (R-008).
    static func paneToOpen(accessibilityTrusted: Bool, postEventAccess: Bool, listenEventAccess: Bool) -> PermissionPane?
}

// Input Monitoring production request (the only Input Monitoring TCC request site):
case .inputMonitoring:
    _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)   // one attempt, SD-001
    guard !Task.isCancelled else { return nil }
    let access = livePermissions().inputMonitoring
    return PermissionGuidance.inputMonitoringStep(access: access).statusMessage   // no sleep, no pane

// Effect runner — duplicate in-flight taps are ignored (SD-012). A nil/cancelled Input Monitoring result
// makes no state claim and skips the refresh (R-005); the other grant actions keep their existing refresh.
private var inFlightPermissionRequests: Set<MainPagePermissionRequest> = []
private func requestPermission(_ request: MainPagePermissionRequest) {
    guard !inFlightPermissionRequests.contains(request) else { return }
    inFlightPermissionRequests.insert(request)
    schedule { [weak self] in
        guard let self else { return }
        defer { inFlightPermissionRequests.remove(request) }
        let message = await self.dependencies.requestPermission(request)
        guard !Task.isCancelled, !self.isShutdown else { return }
        if let message { self.send(.runtimeOverrideUpdated(message)) }
        guard message != nil || request == .microphone else { return }
        await self.refresh()
    }
}
```

Non-normative copy examples (tests assert required substrings, not this exact wording):

- `denied`: "Echo appears in the Input Monitoring list with its switch off. If macOS is still asking, choose
  Open System Settings (or Deny). Open System Settings → Privacy & Security → Input Monitoring and turn Echo
  on. If that does not take effect, toggle Echo off and on, or remove Echo with − and re-add
  ~/Applications/Echo.app with +. Echo re-checks when you return; if the row still shows Needs action, quit and
  reopen Echo. The polling fallback may still work, with slower release detection."
- `unknown`: "Input Monitoring is required to complete setup. Click Grant so macOS asks for access; if the
  Keystroke Receiving prompt appears, choose Open System Settings. Open System Settings → Privacy & Security →
  Input Monitoring and turn Echo on if it is listed; if it is not listed, click + and choose Echo from the
  Applications folder. Echo re-checks when you return; if the row still shows Needs action, quit and reopen
  Echo. The polling fallback may still work, with slower release detection."
- `granted`: "Input Monitoring access is granted."

## 8. Assumptions and agent decision log

### Assumptions

- **ASM-010 (soft, unverified).** "Accessibility may already be sufficient for the hotkey backends, which
  would let Input Monitoring become an optional 'faster release latency' row rather than a setup blocker."
  The §0 log reread (an `eventTap,globalMonitor,poll` backend list while `listen-event access=false`, with
  aggregate down/up counts) is consistent with the premise on this one machine, but it attributes no event to a
  backend and no new Accessibility-only hotkey experiment was run; the cross-build necessity remains unproven.
  The human decision DEC-078 keeps the step required regardless, so ASM-010 must not harden into an optional
  row or a weaker blocker; it stays soft and no requirement or product copy is built on it. If it were false on some build
  (the hotkey genuinely needed Input Monitoring), R-006 would still keep the blocker and R-001/R-004/R-005 would
  still produce a real grant and exact recovery; only the manual verification scope would grow, not the
  contract.

### Agent decisions (reversible; not human requirements)

| SD | Choice | Rationale | Affects |
|---|---|---|---|
| SD-001 | Call `IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)` exactly once per attempt and do not also call `CGRequestListenEventAccess()` for the Input Monitoring action. | §0 shows both target the same TCC service and IOHID alone registers a never-asked app and raises the prompt. A second call adds no registration and risks a duplicate prompt for a still-undecided app. Reversible: add the CG call if MV-001 shows IOHID alone fails; a later revision would adjust G8/T-002 accordingly. | R-001, R-005, F-001, G8 |
| SD-002 | Normalize with preflight precedence: granted iff preflight true; else IOHID denied → denied; else unknown (including IOHID granted with a false preflight). | Keeps the setup gate and the rendered state from contradicting each other; only a `denied` observation asserts a listed row. | R-003, R-006, T-001 |
| SD-003 | The Input Monitoring Grant action never opens a pane, has no fixed delay and does no timed follow-up read; the copy (or the prompt's own button) is the only route; activation/Refresh re-read state later. | Recon R5 shows the prompt appears at 0.25 s and the TCC row can exist at ~1 s while the prompt is still unanswered, so any automatic open — immediate or timed — can land over the live prompt; H46's complaint is the empty pane, and DEC-077 only requires the exact remaining action, which copy provides. Reversible: a separate explicit user-triggered open action could be added later without weakening the no-open-while-prompt-may-be-visible rule. | R-005, F-001/002/004, T-002/T-004, MV-005 |
| SD-004 | Keep `MainPageDependencies.requestPermission` as-is and keep the copy/step policy in pure `PermissionGuidance` helpers rather than moving request logic into the runtime or UI. | Smallest diff, preserves the INT-009 runtime wiring, and makes the DEC-077 decision unit-testable without TCC. The boundary stays `async`; whether the TCC call blocks its calling thread is existing OS behavior and is not changed or claimed here. | R-001/R-004/R-005, T-002/T-004 |
| SD-007 | Verify offline through the injected boundary; forbid real TCC symbols and real pane-opening sites in `Tests/`; docs checked by text gates plus human review. | Matches the repo's offline-test rule and INT-009's injected-boundary pattern. | T-001..T-011, G5 |
| SD-008 | Replace "faster hotkey"/"required for hotkey"/"enable Input Monitoring, then return" with "required to complete setup" (or equivalent) in UI, diagnostics and status text; keep the existing polling-fallback sentence. | DEC-078 keeps the step required while the optional framing is wrong; INT-009 requires the separate fallback explanation to survive. | R-006, R-009/R-010, T-006/T-007/T-008 |
| SD-009 | Preserve the Accessibility/PostEvent request, 750 ms settle, re-read, `paneToOpen` ordering and recovery exactly; do not restructure pane routing. | DEC-077/078 do not authorize changing the Accessibility behavior, and the draft-1 "empty Input Monitoring pane from the Accessibility action" premise is false in the current code (button hidden when keyboard output is granted; Accessibility resolved first). | R-008, F-006, T-003, MV-008b |
| SD-011 | Enforce the tri-state/boolean invariant structurally: one validating `MainPagePermissions` initializer derives the tri-state from preflight + IOHID and exposes `listenEvents` as a computed boolean; no defaulted pair remains. | A defaulted field plus a derived initializer still let a caller or fixture construct a granted boolean with `.unknown` (draft-1 defect); making the pair impossible to disagree is cheaper than a runtime assertion and keeps the setup gate and row honest by construction. | R-003, §5.1/§5.4, T-001, §14 |
| SD-012 | Ignore a second Grant tap for the same permission while a request attempt is in flight; clear the guard when the attempt completes. | One tap is one request attempt; a double tap must not fan out two TCC attempts while the first is unanswered. Deterministic to test with a suspended injected boundary. | R-001, T-004, UC-011 |
| SD-013 | The `unknown` state's route is explicit "System Settings → Privacy & Security → Input Monitoring" navigation copy inside the existing row detail; no new button, link or control is added. | Removes the SR-05 dead end with the smallest surface, respects the "no new settings control" non-goal, and stays deterministic (no new pane-opening code path). Reversible: a future approved intent could add an explicit open-settings action. | R-004, F-004, T-002/T-007, MV-004 |

Retired decisions: **SD-005** (remove Input Monitoring from the Accessibility path / make `paneToOpen`
Accessibility-only) and **SD-006** (give the new snapshot/event fields a backward-compatible `.unknown`
default), both rejected in round 1; plus **SD-010** (drop the Accessibility-side listen-event request call),
retired in revision 3 because INT-009's Accessibility request sequence is preserved unchanged and nothing may
be enforced that the normative text marks optional. SD-009 and SD-011 replace SD-005/SD-006.

## 9. Escalations

**None.** No human-owned conflict remains, and no new human decision is needed:

- **SR-03 was resolved by taking the preserve route, not by a new decision.** DEC-078 keeps the step required;
  INT-009 already approved the separate polling-fallback explanation. Removing that explanation would have been
  a human-owned change that no record authorizes, so revision 2 restores it (R-009/R-010) and narrows the copy
  bans to the "optional"/"IM-gates-the-hotkey" claims.
- DEC-077's ideal (Echo pre-listed, only a toggle) and the recon limitation (a request registers only the
  never-asked case) are resolved by DEC-077 itself, which orders the exact-remaining-action fallback; the
  request action plus the prompt's own Open System Settings button deliver the populated pane when macOS
  allows it.
- The Accessibility request sequence is preserved unchanged (R-008): revision 2's optional SD-010 cleanup is
  retired rather than turned into a mandatory gate, so pass/fail no longer depends on a clause the normative
  text marked optional.
- DEC-078 explicitly defers launch-time automatic listing; R-002 implements the deferral rather than asking
  for it early.
- ASM-010's optional-row implication conflicts with DEC-078; DEC-078 is the human decision and wins. The §0
  hotkey evidence limitation is a disclosure, not an unresolved requirement: no requirement depends on hotkey
  independence.
- The empty-pane state is not reproducible on this machine, the prompt-dismissal instant was not logged, and
  the hotkey half of DEC-076 was not a controlled experiment. These are evidence limitations disclosed in §0,
  covered by manual checks; they do not create a human choice for this spec.

## 10. Use cases

| UC | Scenario | Expected observable outcome | Mapping |
|---|---|---|---|
| UC-001 | Never-asked Echo; click Grant; choose Open System Settings on the prompt | Echo is listed in the pane; only the toggle is needed; after turning it on and returning/reopening, the row reads Granted and the step clears. Echo never opens a pane itself | R-001/004/005; F-001; T-002/T-004; MV-001 |
| UC-002 | Never-asked Echo; click Grant; choose Deny | No second prompt; no pane auto-opens; Echo is listed with the switch off; the row states the navigation, toggle, stale-row recovery and quit/reopen; following it and reopening yields Granted | R-001/003/004/005; F-001/002; T-002; MV-002 |
| UC-003 | Existing denied row with the switch off; click Grant | Request no-ops; no prompt and no pane; copy names the navigation, toggle off/on or remove and re-add `~/Applications/Echo.app`, then quit and reopen if still Needs action | R-001/003/004/005; F-002; T-002/T-007; MV-002/003 |
| UC-004 | Request returns with no decision observable (`unknown`) | No pane opens; copy says required, Grant, the System Settings navigation, turn on if listed, else `+` → Applications, then quit and reopen; no "already listed" claim | R-003/004/005; F-004; T-002/T-007; MV-004 |
| UC-005 | Already granted | Row Granted, Grant hidden, no pane, no extra prompt, no status churn | R-003/005; F-003; T-006; MV-007 |
| UC-006 | Grant in Settings while Echo runs; return to Echo | Activation re-read updates the row without relaunch when the OS reports it; otherwise the copy says quit and reopen | R-003/007; F-003; T-006/T-010/T-011; MV-007 |
| UC-007 | Launch or refresh Echo with a never-asked identity | No "Keystroke Receiving" prompt, no Echo row created, no request boundary call, permission-read counter increases | R-002; F-008; T-005; MV-006 |
| UC-008 | Click Accessibility Grant while Input Monitoring is also missing and Accessibility/PostEvent are missing too | The Accessibility action keeps its existing request sequence (including its pre-existing listen-event request call) unchanged; only the Accessibility pane can open; the Input Monitoring row still offers its own Grant | R-008; F-006; T-003/T-004; MV-008b |
| UC-009 | IM missing while everything else is ready | Setup remains incomplete with the IM step; copy says required, not optional; the fallback sentence remains; granting IM produces the ready guidance | R-003/006; F-005; T-006; MV-008a |
| UC-010 | Regression sweep of the setup page, ready hint, hotkey, History, providers, login | Unchanged behavior, including the polling-fallback explanation; full suite green; docs consistent | R-009/010; F-007; T-008/T-011; G2/G4; MV-009 |
| UC-011 | Rapid double click on Input Monitoring Grant while the first request attempt is unanswered | Exactly one request attempt reaches the injected boundary; no second prompt attempt; one status/copy render; after it completes, a later tap is a fresh attempt | R-001; SD-012; T-004; MV-001 |

## 11. Automated test plan

All tests are offline and deterministic except the pre-existing display-dependent window-placement guard
(`MainPageViewTests.testDefaultWindowFitsTheVisibleFrameAndIsCentered` throws `XCTSkip` when `NSScreen.main` is
nil; it does not fire on this Mac). The request behavior is exercised through
`MainPageDependencies.requestPermission` and pure guidance helpers; **no test may call
`IOHIDRequestAccess`, `IOHIDCheckAccess`, `CGPreflightListenEventAccess`, `CGRequestListenEventAccess`,
`CGPreflightPostEventAccess`, `AXIsProcessTrusted`, `AXIsProcessTrustedWithOptions`, `AVCaptureDevice.requestAccess`
or `NSWorkspace.shared`, and no test may use `XCTExpectFailure`.** Test artifacts stay under the run-owned
`TestPaths` root. Suggested suite names are existing XCTest suites; local helper/type names remain
non-normative, except the eight required test methods pinned below so G2 can reject a weakened plan. The
baseline on this tree (2026-11-04, `swift test list` + `swift test`) is 336 executed tests, with the eight named
suites executing 6/20/20/20/21/6/25/11; the gates require those methods, a 343-test floor (336 + 7 new methods)
and per-suite minima (§13) in addition to exact discovered counts.

Required test methods (names are pinned by G2; their assertions remain the contract):

- `EchoTests.PermissionGuidanceTests/testInputMonitoringTriStateDerivationIsStructurallyConsistent` (T-001)
- `EchoTests.PermissionGuidanceTests/testInputMonitoringStepCopyIsStateSpecific` (T-002)
- `EchoTests.MainPageRuntimeTests/testInputMonitoringGrantTapIsSingleAttemptAndRefreshes` (T-004)
- `EchoTests.MainPageRuntimeTests/testLaunchAndRefreshNeverRequestInputMonitoring` (T-005)
- `EchoTests.MainPageViewTests/testInputMonitoringRowRendersTriStateCopyWithoutHotkeyClaim` (T-006)
- `EchoTests.AppBehaviorTests/testPermissionTextStatesInputMonitoringRequiredToCompleteSetup` (T-008)
- `EchoTests.AppStoreFlowTests/testInputMonitoringRefreshStoresTriStateAndEmitsNoNewEffect` (T-009)
- `EchoTests.WindowLifecycleTests/testReturningToTheAppRechecksPermissionsWithoutRelaunch` (T-010, existing regression test pinned)

| T | Suite / focus | Required assertions | Maps to |
|---|---|---|---|
| T-001 | `PermissionGuidanceTests` — derivation and structural invariant (`testInputMonitoringTriStateDerivationIsStructurallyConsistent`) | `(preflight true, any IOHID) → .granted` and `listenEvents == true`; `(false, .denied) → .denied`; `(false, .unknown) → .unknown`; `(false, .granted) → .unknown`; a direct matrix over every `(preflight, iohid)` pair asserts `permissions.listenEvents == (permissions.inputMonitoring == .granted)`; a default `AppState()` reads `.unknown`/`false`. The executable contract is this matrix; "the type has no boolean constructor parameter" is a compile/fixture-migration check (§5.4/§14), not an XCTest assertion | R-003; SD-011; UC-005; F-003 |
| T-002 | `PermissionGuidanceTests` — step policy and copy (`testInputMonitoringStepCopyIsStateSpecific`) | `granted → pane nil` + granted copy; `denied → pane nil` + copy contains the listing claim, the still-open-prompt sentence, "System Settings"/"Privacy & Security"/"Input Monitoring", turn-on, remove/re-add `Echo.app`, quit/reopen, and the preserved fallback sentence; `unknown → pane nil` + copy contains required/complete setup, Grant, the prompt sentence, the navigation, `+`/Applications, quit/reopen, the fallback sentence, and contains no present-tense "appears in the Input Monitoring list" claim; all states have no "optional"/"faster hotkey"/"required for hotkey" text; status message non-empty when not granted | R-003/004/005; SD-003/SD-013; UC-002/003/004; F-001/002/004 |
| T-003 | `PermissionGuidanceTests` — preserved Accessibility routing | Existing three-argument `paneToOpen` behavior stays green: AX missing → `.accessibility`; only PostEvent missing → `.accessibility`; only listen-event missing → `.inputMonitoring`; all granted → `nil`; settings URLs unchanged; the `.inputMonitoring` status message contains no "faster hotkey" claim | R-008; SD-009; UC-008; F-006 |
| T-004 | `MainPageRuntimeTests` — request routing, guard, boundary (`testInputMonitoringGrantTapIsSingleAttemptAndRefreshes`) | One IM tap invokes the injected boundary exactly once with `.inputMonitoring`, stores the returned message in `runtimeOverride`, then refreshes (read counter increases); with the boundary suspended, two rapid IM taps invoke it exactly once and after release the total is one (`SD-012`); an Accessibility tap invokes the boundary with `.accessibility` and never `.inputMonitoring`; a Microphone tap with `.microphone`; a source-audit assertion using the file's existing `TestPaths.worktreeRoot` audit pattern reads `Sources/superwhisper/MainPageRuntime.swift` and asserts it contains the registration call **built from fragments** (`"IOHID" + "RequestAccess("` followed by `"kIOHIDRequestTypeListenEvent)"`) and that the `case .inputMonitoring:` block contains none of the pane/sleep/CG tokens, also built from fragments (`"NSWorkspace" + ".shared"`, `"Task" + ".sleep"`, `"CG" + "RequestListenEventAccess"`). Fragments are mandatory: G5 bans those literals in `Tests/`, so the audit must not spell them; it still reads the `Sources/` bytes and matches the rendered call text. | R-001/005/008; SD-012; UC-001/008/011; F-001/006; G8 |
| T-005 | `MainPageRuntimeTests` — no launch/refresh registration, read counter (`testLaunchAndRefreshNeverRequestInputMonitoring`) | Add a call counter to the fixture's injected `permissions` closure (it has none today; only `requestPermission` appends to `actions`); after `start()`, `refresh()` and an activation-equivalent refresh the request boundary action list is empty and the counter strictly increases | R-002; UC-007; F-008 |
| T-006 | `MainPageViewTests` / `MainPageStateTests` — state and row (`testInputMonitoringRowRendersTriStateCopyWithoutHotkeyClaim`) | `refreshEnvironment` stores `.denied`/`.unknown`/`.granted` and the computed boolean; blocker present iff not granted; row status `Granted`/`Needs action`, Grant button hidden iff granted, identifiers unchanged; the three rendered details match T-002's contracts; `input-monitoring-detail` still contains "polling fallback"; the hotkey detail contains no "Input Monitoring" claim when the `.hotkey` blocker is present and keeps the fallback-separation sentence when active | R-003/004/006/007; SD-008; UC-005/009; F-003/005 |
| T-007 | `MainPageIntegrationTests` — end-to-end guidance | With fixture permissions `.denied`, the rendered `input-monitoring-detail` carries the navigation and exact actions; with `.unknown` it does not claim listing; with granted it reads granted; tapping Grant renders the returned message with no pane open; the existing "polling fallback" assertions stay in place (not replaced); no real TCC/pane | R-004/005/009; UC-002/003/004/010; F-001/002/007 |
| T-008 | `AppBehaviorTests` — diagnostics/status copy (`testPermissionTextStatesInputMonitoringRequiredToCompleteSetup`) | `permissionText` says input monitoring `granted` when true and `required to complete setup` when false, never "required for hotkey"; counters/backend values unchanged; `runtimeText` in the hotkey-unavailable branches contains no Input Monitoring claim and still reflects config/mic/monitoring state | R-006/010; SD-008; UC-009; MV-008a |
| T-009 | `AppStoreFlowTests` — effects and event (`testInputMonitoringRefreshStoresTriStateAndEmitsNoNewEffect`) | `.inputMonitoringPermissionRequestTapped` still yields `.requestInputMonitoringPermission`; `.refreshEnvironment` stores the tri-state, stays pure and produces no new effect or persisted write; readiness blocker follows the computed boolean | R-007/008; UC-008; F-006 |
| T-010 | `WindowLifecycleTests` — activation re-read (`testReturningToTheAppRechecksPermissionsWithoutRelaunch`, existing method pinned) | The existing "returning to the app rechecks permissions without relaunch" test stays green with the validating initializer; a tri-state change in the fixture is rendered after activation | R-007; UC-006; F-003 |
| T-011 | Full suite regression | In a screen-attached run, `swift test` executes the complete suite with zero failures and zero skipped tests; a headless run fails G2/G3 honestly and is disclosed, never reported as PASS. `PasteboardInvariantTests` and permission-adjacent suites stay green; counts match `swift test list` plus the named/minimum checks (G2/G3) | R-009; UC-010; F-007 |

## 12. Manual verification checklist (human/manual on macOS)

These steps mutate real TCC state and must be run by a human on macOS with explicit authorization; they are
**not** part of automated CI. Use an installed Echo bundle with a stable signing identity. An explicitly
authorized `tccutil reset ListenEvent com.echo.app` is manual test setup only (MV-001); the product and no gate
ever run it. Each step says what "pass" looks like.

| MV | Manual action | Pass criteria |
|---|---|---|
| MV-001 | On a machine/identity where Echo has no ListenEvent decision (or after a human-authorized manual `tccutil reset ListenEvent com.echo.app` + relaunch), click **Grant** beside Input Monitoring and choose **Open System Settings** on the "Keystroke Receiving" prompt | Echo is listed in the Input Monitoring pane; only the toggle remains; after switching on and returning/reopening, the row reads Granted and the setup step clears; Echo itself never opened System Settings |
| MV-002 | Repeat MV-001 and choose **Deny** on the prompt | No second prompt; no pane auto-opens; Echo is listed with the switch off; the row copy contains the navigation, toggle, remove/re-add and quit/reopen guidance; following the copy, turning it on and reopening yields Granted |
| MV-003 | With a denied/stale row, click **Grant** again | No prompt and no auto-open; the copy states the System Settings route, toggle off/on or remove with `−` and re-add `~/Applications/Echo.app` with `+`; the recovery works and the row clears after the required reopen |
| MV-004 | Inspect the copy in the `unknown` state (no decision observable) and, if Echo is absent from the pane, use `+` → Applications → `Echo.app` | No automatic pane open; the copy says required + Grant + the System Settings navigation + turn on if listed + `+`/Applications + quit/reopen; it does not say Echo is already listed; following the navigation and the Add route works |
| MV-005 | Click **Grant** on a never-asked identity and watch the screen while the system prompt is visible | Echo never opens System Settings by itself, before/during/after the prompt; only the user's action (the prompt's own Open System Settings button or following the row copy) opens the pane; no pane opens for `unknown` or `granted` |
| MV-006 | Launch Echo from a clean identity and do not touch the Grant button | No "Keystroke Receiving" prompt; no Echo row appears; no permission request is logged; the Input Monitoring step shows Needs action |
| MV-007 | Grant Input Monitoring in Settings while Echo is running, then return to Echo; try both a normal grant and a stale-preflight case | Returning re-reads and updates the row without relaunch when the OS allows; otherwise the row says quit and reopen, and reopening reports Granted |
| MV-008a | With only Input Monitoring missing (Accessibility/PostEvent granted), read the setup banner, the IM row, the hotkey detail and the diagnostics text | Banner still counts the IM step; copy says required, not optional, and still explains the polling fallback; diagnostics says IM is required to complete setup (not for the hotkey); no auto-open and no IM prompt on launch/render |
| MV-008b | Make Accessibility or PostEvent also missing so the Accessibility Grant button is visible; click **Accessibility Grant** | The Accessibility action keeps its existing request sequence unchanged (including its pre-existing listen-event request call; nothing in this intent removes it); only the Accessibility pane can open; the Input Monitoring pane is never opened by that action; the IM row still offers its own Grant |
| MV-009 | Read `README.md`, `docs/SETUP.md` and `docs/troubleshooting-permissions.md` permissions sections | Input Monitoring is described as required to complete setup; the Grant/toggle route, the System Settings navigation, `+`/remove/re-add, the Keystroke Receiving prompt and quit/reopen are described; no optional/auto-list/IM-gates-hotkey claim; the troubleshooting optional claim, the "requests every permission" sentence, the `CGRequestListenEventAccess()`/opens-the-pane sentence and "only affects hotkey release latency" are gone while the polling-fallback explanation remains |

## 13. Done gates

Every command runs with cwd `<worktree_root>`; the source checkout is never written. Run each block with
`set -euo pipefail`; a gate is green only when its block exits 0. **Prerequisites:** a macOS GUI session with a
display attached (the pre-existing `MainPageViewTests` window-placement test throws `XCTSkip` when
`NSScreen.main` is nil), Swift 6.2, `python3` (Xcode CLT; G8's indentation-agnostic branch scan), and `rg`,
`shasum`, `grep`, `awk`, `sed`, `date`. A headless run fails
G2/G3 transparently (see the G2 note) and must be disclosed as an environment limitation — never reported as
PASS, never retried into a green.

Gate outputs are **run-scoped** under `$TR/gate-run-<UTC>/`; a gate must never write `$TR/test.log`,
`$TR/test-list.log` or `$TR/<Suite>.log`, which are the packet's baseline evidence (336 tests; suites execute
6/20/20/20/21/6/25/11 on this tree) and stay untouched. Run the setup block once per shell session: G2/G3/G4/G8
reuse its `$RUN` (G2 writes `$RUN/test-list.log`, which G3 reads), so execute the blocks in order in that
session.

```bash
set -euo pipefail
WT=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-021-input-monitoring
cd "$WT"
BASE=ce27890a33b7802e8e2333fd5f1c129eb9e6601c
TR="$WT/logs/hai-build-loop/INT-021"
RUN="$TR/gate-run-$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$RUN"
export ECHO_TEST_ROOT="$RUN/test-root"
mkdir -p "$ECHO_TEST_ROOT"

absent_re() { local p=$1; shift; if rg -q "$p" "$@"; then echo "FAIL: forbidden match /$p/"; return 1; fi; }
present_ci() { local p=$1; shift; if ! rg -qi -- "$p" "$@"; then echo "FAIL: missing (ci) /$p/"; return 1; fi; }
flatten() { sed -e 's/[*`>#|]/ /g' -e 's/[─−–—]/-/g' "$@" | tr '\n' ' ' | sed -e 's/  */ /g'; }
claim_absent() { local p=$1; if rg -qi "$p" "$RUN/g4/docs-flat.txt"; then echo "FAIL: forbidden docs claim /$p/"; return 1; fi; }
claim_present() { local p=$1; if ! rg -qi "$p" "$RUN/g4/docs-flat.txt"; then echo "FAIL: missing docs content /$p/"; return 1; fi; }
claim_absent_affirmative() {  # claim-aware: a negated match is a truthful correction, not a stale claim
  local p=$1
  python3 - "$p" "$RUN/g4/docs-flat.txt" <<'PY'
import re, sys
pattern, path = sys.argv[1], sys.argv[2]
text = open(path, encoding="utf-8").read()
negation = re.compile(r"(?i)\b(?:not|never|no longer)\b|n't\b")
for match in re.finditer(pattern, text, re.I):
    window = text[max(0, match.start() - 40):match.end() + 20]
    if negation.search(window):
        continue
    print(f"FAIL: forbidden docs claim /{pattern}/ -> {match.group(0)!r}")
    sys.exit(1)
sys.exit(0)
PY
}
required_tests=(
  'EchoTests.PermissionGuidanceTests/testInputMonitoringTriStateDerivationIsStructurallyConsistent'
  'EchoTests.PermissionGuidanceTests/testInputMonitoringStepCopyIsStateSpecific'
  'EchoTests.MainPageRuntimeTests/testInputMonitoringGrantTapIsSingleAttemptAndRefreshes'
  'EchoTests.MainPageRuntimeTests/testLaunchAndRefreshNeverRequestInputMonitoring'
  'EchoTests.MainPageViewTests/testInputMonitoringRowRendersTriStateCopyWithoutHotkeyClaim'
  'EchoTests.AppBehaviorTests/testPermissionTextStatesInputMonitoringRequiredToCompleteSetup'
  'EchoTests.AppStoreFlowTests/testInputMonitoringRefreshStoresTriStateAndEmitsNoNewEffect'
  'EchoTests.WindowLifecycleTests/testReturningToTheAppRechecksPermissionsWithoutRelaunch'
)
```

**G1 — Build.** `swift build` exits 0.

**G2 — Full suite: named required tests, 343-test floor, exact count, no skips.**
`swift test list` is the discovery source, but eight methods (T-001/T-002/T-004/T-005/T-006/T-008/T-009/T-010)
are pinned by name and at least `336 + 7 = 343` tests must execute, so deleting required tests and adding trivial
ones in the same suite cannot pass. The `Executed` summary must match the discovered count exactly and any `skipped` report is
rejected. The only skip guard in the suite is the pre-existing `NSScreen` one; on a headless session it skips
one test, so this gate fails honestly — that is an environment limitation and must be disclosed, not worked
around by weakening the test or the gate. `XCTExpectFailure` is banned in G5 because it can convert failing
assertions into passes.

```bash
swift test list >"$RUN/test-list.log" 2>&1 || { echo "FAIL: swift test list failed (see $RUN/test-list.log)"; exit 1; }
count=$(grep -c '^EchoTests\.' "$RUN/test-list.log" 2>/dev/null || true)
count=${count:-0}
if [ "$count" -lt 343 ]; then echo "FAIL: discovered $count tests, needs >= 343"; exit 1; fi
for t in "${required_tests[@]}"; do
  if ! grep -qxF "$t" "$RUN/test-list.log"; then echo "FAIL: required test missing: $t"; exit 1; fi
done
swift test >"$RUN/test.log" 2>&1 || { echo "FAIL: swift test failed (see $RUN/test.log)"; exit 1; }
if ! rg -q "Executed ${count} tests?, with 0 failures" "$RUN/test.log"; then
  echo "FAIL: full-suite summary does not match discovered count ${count} or reports failures"; exit 1
fi
if rg -qi '\bskipped\b' "$RUN/test.log"; then echo "FAIL: full suite contains a skipped test"; exit 1; fi
```

**G3 — Targeted suites: per-suite minima, exact discovered counts, no skips.**
Baseline counts are 6/20/20/20/21/6/25/11. The pinned methods raise `PermissionGuidanceTests` to 8 (+2),
`MainPageRuntimeTests` to 22 (+2), `MainPageViewTests` to 21 (+1), `AppBehaviorTests` to 7 (+1) and
`AppStoreFlowTests` to 26 (+1); `MainPageStateTests` (20), `MainPageIntegrationTests` (21) and
`WindowLifecycleTests` (11, T-010 pins the existing regression test) keep their baseline as a floor. The eight
pinned names are listed in §11 and checked by G2; the minima make an unexecuted/renamed suite fail.

```bash
for pair in PermissionGuidanceTests:8 MainPageRuntimeTests:22 MainPageStateTests:20 MainPageViewTests:21 \
            MainPageIntegrationTests:21 AppBehaviorTests:7 AppStoreFlowTests:26 WindowLifecycleTests:11; do
  suite=${pair%%:*}
  minimum=${pair##*:}
  n=$(grep -c "^EchoTests\.${suite}/" "$RUN/test-list.log" 2>/dev/null || true)
  n=${n:-0}
  if [ "$n" -lt "$minimum" ]; then echo "FAIL: $suite has $n tests, needs >= $minimum"; exit 1; fi
  swift test --filter "EchoTests.${suite}" >"$RUN/${suite}.log" 2>&1 || { echo "FAIL: $suite test run failed (see $RUN/${suite}.log)"; exit 1; }
  if ! rg -q "Executed ${n} tests?, with 0 failures" "$RUN/${suite}.log"; then
    echo "FAIL: $suite summary does not match discovered count $n or reports failures"; exit 1
  fi
  if rg -qi '\bskipped\b' "$RUN/${suite}.log"; then echo "FAIL: $suite contains a skipped test"; exit 1; fi
done
```

**G4 — Docs updated, required content present, stale/optional claims gone.** Docs are flattened once (markup
stripped, whitespace collapsed, newlines → spaces — equivalent to multiline `rg -U` + `\s+` matching) before
matching, so real hard-wrapping and back-ticked words still match. The per-file framing check now requires the
phrase `required to (complete|finish) setup`, so table-cell adjacency (e.g. a trailing "Input Monitoring" cell
meeting an unrelated "Only Microphone and PostEvent are required" sentence) cannot satisfy it vacuously.
Negatives are claim-level and negation-aware. The four hotkey-gating claims go through
`claim_absent_affirmative`, which skips a match when a `not`/`never`/`no longer`/`n't` appears in its 60-character
window; the others are structurally safe (`… is not required for the hotkey` cannot match
`(is|are|be|…) (required|needed) for the hotkey`). The `event-driven hotkey` alternative is scoped to the stale
positive forms only, `only affects … (hotkey|release latency)` includes the claimed object so a negation inside
the match is visible, and the auto-listing ban matches only explicitly automatic forms (`lists itself
automatically`, `automatically lists/adds/registers Echo`, `Echo is/will be automatically listed`) so a truthful
`Echo is listed` sentence passes. Verified matrices: the live stale claims below all fail; four truthful negations
pass — `Input Monitoring is not required for event-driven hotkey access.`, `Input Monitoring does not provide
event-driven hotkey access.`, `Input Monitoring is not for a faster hotkey.` and `Input Monitoring only affects
whether Echo is listed, not hotkey release latency.` The per-file framing check requires the bound sentence
`input monitoring (is|are|remains?|stays?) required to (complete|finish) setup` (no `[^.]` bridge), so the
table-cell-adjacency counterexample — removing troubleshooting's IM framing while keeping
"Microphone and Accessibility are required to complete setup" after the table — now fails the framing check.
Verified on the current tree: the negative block fires on `` `listen-event access` is optional ``
(`troubleshooting:17`), "Only Microphone and PostEvent are required" (`troubleshooting:15`), "complete setup and
event-driven hotkey access" (`SETUP:195`), "only affects hotkey release latency", "requests every permission",
the `CGRequestListenEventAccess()`/opens-the-pane sentence, and every current `Sources` claim below. A writer who
edits the docs but leaves any of them still fails the gate.

```bash
DOCS=(README.md docs/SETUP.md docs/troubleshooting-permissions.md)
mkdir -p "$RUN/g4"
for f in "${DOCS[@]}"; do
  if git diff --quiet "$BASE" -- "$f"; then echo "FAIL: $f not updated"; exit 1; fi
  flatten "$f" >"$RUN/g4/flat-$(basename "$f")"
  if ! rg -qi 'input monitoring (is|are|remains?|stays?) (a )?required to (complete|finish) setup' "$RUN/g4/flat-$(basename "$f")"; then
    echo "FAIL: $f lacks the bound 'Input Monitoring is required to complete setup' framing"; exit 1
  fi
done
flatten "${DOCS[@]}" >"$RUN/g4/docs-flat.txt"
# positive coverage of every R-010/R-004 statement (one canonical procedure may live in one file)
claim_present 'grant'
claim_present '(toggle|switch|turn)[^.]{0,60}echo|enable echo|echo on'
claim_present 'remove[^.]{0,120}re-?add|re-?add[^.]{0,120}(echo|applications)'
claim_present 'quit[^.]{0,60}(reopen|relaunch)|(reopen|relaunch)'
claim_present 'privacy & security[^.]{0,120}input monitoring|input monitoring[^.]{0,120}privacy & security'
claim_present 'system settings'
claim_present 'click \+|with \+|\+ (button|icon)|applications folder|/applications'
claim_present 'keystroke receiving|open system settings|macos (asks|may ask)'
# optional / hotkey-gating / stale troubleshooting claims (negation-aware, backtick- and wrap-tolerant)
claim_absent 'listen-event (access )?[^.]{0,24}(is|remains?|stays?) optional'
claim_absent 'input monitoring[^.]{0,80}(is|are|be|remains?|stays?)( an?)? optional'
claim_absent_affirmative 'for a faster hotkey|provides? (a )?faster hotkey|faster hotkey (backend|access)'
claim_absent 'input monitoring[^.]{0,120}(is|are|be|remains?|stays?)( an?)? (required|needed) for (the )?hotkey'
claim_absent 'hotkey (still )?(requires|needs) input monitoring'
claim_absent_affirmative '(input monitoring|listen-event)[^.]{0,80}only affects[^.]{0,60}(hotkey|release latency)'
claim_absent_affirmative '(complete|finish) setup and event-driven hotkey|event-driven hotkey (access )?[^.]{0,40}(is )?(needed|required) (for|to) (complete|finish) setup'
claim_absent 'only (microphone|mic)[^.]{0,80}postevent[^.]{0,80}required|only[^.]{0,120}required for the core'
claim_absent 'requests? (every|all) permissions?'
claim_absent 'CGRequestListenEventAccess'
claim_absent '(request|grant) input monitoring[^.]{0,160}(opens?|jumps?|takes you)[^.]{0,60}pane'
claim_absent 'lists (itself|echo) automatically|automatically (lists|adds|registers) echo|echo (is|will be|gets) automatically (listed|added|registered)|echo (is|will be|gets) (listed|added|registered) automatically'
# the same claim bans in product copy (iterated text; no fallback wording is banned)
absent_re '(?i)(is|are|be|remains?|stays?)( an?)? (required|needed) for (the )?hotkey|hotkey (still )?(requires|needs) input monitoring|for a faster hotkey|input monitoring required for hotkey|enable input monitoring, then return|check input monitoring and reopen|global hotkey unavailable; enable input monitoring' Sources
```

**G5 — No real TCC, no real pane open, no assertion softening in tests.** `NSWorkspace.shared` covers every
pane-opening API (`open`, `openURL`, `openApplication`, `openFile`); `settingsURL` may be compared as a value but
not combined with an `open` call; `XCTExpectFailure` would let a failing assertion pass and is forbidden (no test
needs it in this intent — an intentional expected-failure test would require a reviewer-approved exception).

```bash
absent_re 'IOHIDRequestAccess|IOHIDCheckAccess|CGRequestListenEventAccess|CGPreflightListenEventAccess|CGPreflightPostEventAccess|AXIsProcessTrustedWithOptions|AXIsProcessTrusted\(|AVCaptureDevice\.requestAccess' Tests
absent_re 'NSWorkspace\.shared' Tests
absent_re '\.settingsURL[^.\n]{0,80}\bopen\b|\bopen\b[^.\n]{0,80}\.settingsURL' Tests
absent_re 'XCTExpectFailure' Tests
```

G5 and T-004 are compatible by construction: T-004's source audit builds its needles from concatenated
fragments (`"IOHID" + "RequestAccess("`, `"CG" + "RequestListenEventAccess"`, `"NSWorkspace" + ".shared"`,
`"Task" + ".sleep"`), so the rendered call text is matched while no forbidden literal is ever spelled in
`Tests/`; the audit reads `Sources/` bytes, not real TCC. Verified: a fragment-based audit test file keeps G5
green (the same file with a literal `IOHIDRequestAccess` would turn it red). No exemption is added to G5 and its
absolute no-real-TCC-in-tests rule is unchanged.

**G6 — Scope and authority unchanged.** The state hash gate pins the content reviewed here. If the orchestrator
legitimately checkpoints a newer authority hash, the refreshed handoff supersedes this one gate; never edit
`.hai/state.yaml` to make the gate pass.

```bash
test "$(shasum -a 256 .hai/state.yaml | awk '{print $1}')" = "feb7087bd790f59ba5f3d8bd450fb109498da9e33ac2f46ccb7cbd5627531e0f" || { echo "FAIL: .hai/state.yaml hash does not match the reviewed authority pin"; exit 1; }
git diff --quiet "$BASE" -- spec.md docs/clipboard-free-dictation-spec.md docs/speak-with-echo-spec.md docs/transcription-history-spec.md || { echo "FAIL: a preserved INT-009/INT-006/INT-014/INT-018 spec changed"; exit 1; }
test "$(git status --porcelain -- spec.md docs/clipboard-free-dictation-spec.md docs/speak-with-echo-spec.md docs/transcription-history-spec.md | wc -l | tr -d ' ')" = 0 || { echo "FAIL: a preserved other-intent spec has working-tree changes"; exit 1; }
git diff --quiet "$BASE" -- Package.swift || { echo "FAIL: Package.swift changed"; exit 1; }
absent_re 'NSInputMonitoringUsageDescription' Sources Package.swift
test "$(git status --porcelain -- Sources/superwhisper/SetupState.swift Sources/superwhisper/AppDelegate.swift Sources/superwhisper/HotkeyMonitor.swift Tests/EchoTests/PasteboardInvariantTests.swift | wc -l | tr -d ' ')" = 0 || { echo "FAIL: a must-not-change source/test file changed"; exit 1; }
```

**G7 — Change surface allowlist.** Every working-tree change must be one of the expected paths (the
pre-existing `.hai/state.yaml` checkpoint delta, this spec, an optional `devlogs.md` history entry, the four
product files, the eight listed test suites, and the three permission docs).

```bash
allowed='^(\.hai/state\.yaml|docs/input-monitoring-spec\.md|devlogs\.md|Sources/superwhisper/(MainPageRuntime|AppState|AppStore)\.swift|Sources/superwhisper/UI/EchoWindowController\.swift|Tests/EchoTests/(PermissionGuidanceTests|MainPageRuntimeTests|MainPageStateTests|MainPageViewTests|MainPageIntegrationTests|AppBehaviorTests|AppStoreFlowTests|WindowLifecycleTests)\.swift|README\.md|docs/(SETUP|troubleshooting-permissions)\.md)$'
unexpected=$(git status --porcelain | sed 's/^...//; s/ -> .*//' | grep -Ev "$allowed" || true)
test -z "$unexpected" || { echo "FAIL: unexpected working-tree change(s): $unexpected"; exit 1; }
```

**G8 — Production Grant branch: registration call, immediate read, no pane/sleep, preserved Accessibility
request.** Extracts the `case .inputMonitoring:` block from `MainPageRuntime.swift` with an
**indentation-agnostic** `python3` scan (the case may be nested deeper; the block ends at the first line at or
left of the case's indentation starting with `case`/`default:`/`}`). It requires the exact
`IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)` call plus the `livePermissions()` re-read, and forbids a pane
open, a sleep or a CG listen-event request inside the branch. The file must contain exactly one
`CGRequestListenEventAccess` call (INT-009's preserved Accessibility path) and no other source file may use
`IOHIDRequestAccess`. T-004 adds the same branch audit as an executed XCTest assertion (fragment-built needles,
so G5 stays green). `python3` is a prerequisite.

```bash
im_block=$(python3 - <<'PY'
import re, sys
lines = open("Sources/superwhisper/MainPageRuntime.swift", encoding="utf-8").read().splitlines()
start = indent = None
for i, line in enumerate(lines):
    m = re.match(r"^(\s*)case \.inputMonitoring:\s*$", line)
    if m:
        start, indent = i, len(m.group(1))
        break
if start is None:
    sys.exit(1)
block = []
for line in lines[start + 1:]:
    stripped = line.lstrip()
    if stripped and (len(line) - len(stripped)) <= indent and (
            stripped.startswith("case ") or stripped.startswith("default:") or stripped.startswith("}")):
        break
    block.append(line)
print("\n".join(block))
PY
) || im_block=""
if [ -z "$im_block" ]; then echo "FAIL: case .inputMonitoring branch not found"; exit 1; fi
if ! printf '%s\n' "$im_block" | rg -q 'IOHIDRequestAccess\(kIOHIDRequestTypeListenEvent\)'; then
  echo "FAIL: Input Monitoring branch does not call IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)"; exit 1
fi
if ! printf '%s\n' "$im_block" | rg -q 'livePermissions\(\)'; then
  echo "FAIL: Input Monitoring branch does not re-read the permission snapshot"; exit 1
fi
if printf '%s\n' "$im_block" | rg -q 'CGRequestListenEventAccess|NSWorkspace|settingsURL|Task\.sleep'; then
  echo "FAIL: Input Monitoring grant branch opens a pane, sleeps or calls the CG request"; exit 1
fi
if ! test "$(rg -c 'CGRequestListenEventAccess' Sources/superwhisper/MainPageRuntime.swift || true)" = 1; then
  echo "FAIL: expected exactly one CGRequestListenEventAccess call (the preserved Accessibility path)"; exit 1
fi
if ! test "$(rg -l 'IOHIDRequestAccess' Sources | wc -l | tr -d ' ')" = 1; then
  echo "FAIL: IOHIDRequestAccess must appear in exactly one source file"; exit 1
fi
```

## 14. Expected change surface

| Area | Files |
|---|---|
| Product (4) | `Sources/superwhisper/MainPageRuntime.swift` (live read/request, validating permissions, in-flight guard), `Sources/superwhisper/AppState.swift` (tri-state model, computed boolean, guidance, diagnostics/status copy), `Sources/superwhisper/AppStore.swift` (refresh event/derived texts), `Sources/superwhisper/UI/EchoWindowController.swift` (tri-state row, hotkey detail wording) |
| Tests (existing suites to update/extend) | `Tests/EchoTests/PermissionGuidanceTests.swift`, `MainPageRuntimeTests.swift`, `MainPageStateTests.swift`, `MainPageViewTests.swift`, `MainPageIntegrationTests.swift`, `AppBehaviorTests.swift`, `AppStoreFlowTests.swift`, `WindowLifecycleTests.swift` (last two only if the fixtures need it). Fixture `MainPagePermissions` call sites listed in §5.1 must move to the validating initializer |
| Docs (3) | `README.md`, `docs/SETUP.md`, and `docs/troubleshooting-permissions.md` — including rewriting the current troubleshooting sentences "requests every permission", "calls `CGRequestListenEventAccess()`", "opens the Input Monitoring pane" and "only affects hotkey release latency" while keeping INT-009's fallback explanation |
| Repo history (optional) | `devlogs.md` when the repo convention is followed; not required by this contract |
| Compile-review evidence | The validating-initializer migration is verified by compilation and code review: `MainPagePermissions` has no boolean constructor parameter, so the old inconsistent call shape does not compile. No XCTest can assert a compile failure; §5.1's inventory is the code-review checklist, G8 is the production-branch audit, and T-001's matrix is the executable invariant. |
| Must not change | the Accessibility request sequence in `Sources/superwhisper/MainPageRuntime.swift` (~`:556`: its listen-event call, 750 ms settle and pane ordering), `Sources/superwhisper/SetupState.swift` (blocker stays keyed on the boolean), `Sources/superwhisper/AppDelegate.swift` (activation re-read already exists), `Sources/superwhisper/HotkeyMonitor.swift` (event tap/global monitor/poll backends and start policy), `Package.swift`, `spec.md`, `.hai/state.yaml`, all other `docs/*-spec.md`, `docs/RESEARCH_superwhisper_echo.md`, `Tests/EchoTests/PasteboardInvariantTests.swift`, `UI/RecordingHudController.swift`, providers, History, login |
