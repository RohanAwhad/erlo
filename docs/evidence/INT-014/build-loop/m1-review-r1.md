# INT-014 — M1 independent build review (round 1)

- **Role:** `BUILD_REVIEWER` (independent; did not write this code)
- **Workspace:** source_root `/Users/rawhad/1_Projects/personal_projects/superwhisper`; worktree_root
  `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-014-clipboard-free-dictation`;
  branch `hai/INT-014-clipboard-free-dictation`; base `8bad157739290616465261d392de7fe1f9598d83`; HEAD `26ba81c`
  (accepted spec commit); M1 changes uncommitted on top.
- **Session:** `session-c11badf8-8348-41a2-9581-a3e6c5c96d42`
- **Method:** every claim below was produced by the reviewer running the command or probe itself. The builder report
  (`logs/hai-build-loop/INT-014/m1-build.md`) and its logs were read only as *claims*, then re-derived. The §12 gate
  blocks were extracted programmatically from the accepted spec's own text (the spec's own "self-consistency harness"
  method) and executed with the §12 preamble **verbatim**; the extracted scripts and the reviewer's raw outputs are
  preserved under `logs/hai-build-loop/INT-014/review-r1/raw/`.

---

## 0. Verdict

# **PASS_WITH_WARN**

One `WARN` (**WARN-1**: the guard's own T-008 identity assertion is red for checkouts whose path Foundation
canonicalises differently — reproduced under `/tmp`; fail-closed, not exercised by this repository's real path), and
four `NIT`s. **No `CODE_BLOCKER`, no `SPEC_CHANGE_REQUESTED`, no `HAI_CHANGE_REQUESTED`.** Every M1 done-gate
(G1/G2/G3) and the reviewer-owned consumer gate G5 is green with the spec's expected output, the full suite is
336/336, all negative controls turn the guard red, and all 328 baseline test methods are untouched.

| Finding | Category | Short title |
|---|---|---|
| WARN-1 | `WARN` | T-008 `#filePath` cross-check fails (red, fail-closed) for symlink-canonicalised checkout paths |
| NIT-1 | `NIT` | `AuditViolationKind.missingRequiredSite` is never constructed (dead enum case from the §6 sketch) |
| NIT-2 | `NIT` | §4.5 "one `XCTFail` per violation" implemented as one aggregate assertion + per-token assertions |
| NIT-3 | `NIT` | A few assertions re-assert guarantees already enforced inside `enumerate`/table construction |
| NIT-4 | `NIT` | Discovery-floor values 22/27 are exercised through constants, not pinned by literal assertions |

---

## 1. Workspace identity and artifacts under review

### 1.1 Workspace verification (G0, reviewer-run)

```
$ python3 /Users/rawhad/.ai-dotfiles/claude/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$WT"
{ "source_root": ".../superwhisper", "worktree_root": ".../.hai-worktrees/INT-014-clipboard-free-dictation",
  "branch": "hai/INT-014-clipboard-free-dictation", "base_commit": "8bad157739290616465261d392de7fe1f9598d83",
  "source_inputs": { ".hai/state.yaml": { "sha256": "02aacad0…1581", "mode": 420 }, "docs/clipboard-free-dictation-spec.md": null },
  "current_source_inputs": { … identical … }, "source_changes": [] }
rc=0
```

### 1.2 Exact artifacts reviewed (reviewer-recomputed hashes)

| Artifact | Expected by handoff | Reviewer measured | Match |
|---|---|---|---|
| HEAD | `26ba81c` | `26ba81c1cb496302ed35023ab2275431d1809bce` | ✔ |
| accepted spec | draft 3, sha256 `777a9ae4…`, 1190 lines | `777a9ae4667e6b83e4e090f03c8fe28e38e24671a483ad5bd4f07501bc9f0a8c`, 1190 | ✔ |
| `.hai/state.yaml` | sha256 `02aacad05d4c…1581` (handoff `spec-approved.json`) | `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581` | ✔ |
| new guard file | sha `6d85f1ba…`, one class, 8 `func test` | `6d85f1badb63cf374caf4b43dbd3d0dcd8cd3fe8082e64b311ccf9129cd06661`, 958 lines, 1 class, 8 tests | ✔ |
| `AGENTS.md` | sha `29e5c451…`, exactly +1 line | `29e5c45114e9d3663951c4c31b574301d8455a519340a165be23205e1af70c4d`, `git diff --numstat` = `1 0` | ✔ |

Evidence: `raw/out_G0.log`, `raw/scope-checks.txt`, `raw/out_G7.log`.

### 1.3 Diff scope (criterion 1 of the task)

```
$ git status --porcelain --untracked-files=all
 M AGENTS.md
?? Tests/EchoTests/PasteboardInvariantTests.swift
$ git diff HEAD --stat
 AGENTS.md | 1 +
 1 file changed, 1 insertion(+)
$ git diff HEAD -- Tests          # 0 lines — no tracked test file changed
$ git diff HEAD --name-only       # AGENTS.md only
$ git ls-files --others --exclude-standard -- Tests   # the new guard only
```

- **No** `Sources/**`, `Package.swift`, `ios/`, `scripts/`, `.hai/`, other-spec or existing-test change
  (`raw/out_G7.log`: protected-path `test -z` passed; `.hai` diff count 0).
- The two allowed M1 files only: the new guard and the single AGENTS line. The M2 deliverables
  (`docs/evidence/INT-014/clipboard-audit.md`, `devlogs.md`) are correctly absent (`raw/scope-checks.txt`,
  `raw/g6-subset.txt`).
- **328 baseline methods untouched**: `git grep -h -oE 'func test[A-Za-z0-9_]+' HEAD -- 'Tests/EchoTests/*.swift'`
  and the working tree minus the guard produce **identical sorted method lists (328, 0 changed)**
  (`raw/preservation-and-tokens.txt`); working-tree total is 336 = 328 + 8.

The AGENTS line is a nested sub-bullet inside the retained "Clipboard convention" bullet, adds no trailing whitespace,
`grep -c 'PasteboardInvariantTests' AGENTS.md` = 1, `grep -c 'Clipboard convention' AGENTS.md` = 1
(`AGENTS.md:154-155`; `raw/out_G7.log`, `raw/g6-subset.txt`). Its claims are accurate: the suite does audit
`Sources/superwhisper` and `Tests/EchoTests` source text on every `swift test` (evidence: it ran in G2/G4), and a new
site / a removed preserved site does fail it (controls A/C below). It does not overstate.

---

## 2. Gate-by-gate results (reviewer-run, §12 commands verbatim)

Gate blocks were extracted from `docs/clipboard-free-dictation-spec.md` §12 (scripts preserved as
`raw/preamble.sh`, `raw/G0_0.sh` … `raw/G9_0.sh`) and run with the §12 preamble unmodified, including the spec's
`WT` and `TR="$WT/logs/hai-build-loop/INT-014/build"`. The builder's pre-existing raw logs in `TR` were copied to
`raw/builder-evidence-snapshot/` **before** the reviewer's re-runs overwrote `guard.log`/`guard-code.txt` (nothing was
lost; the reviewer's `guard.log` differs from the builder's only in test timings — compared in §6).

| Gate | Command (as written in §12) | rc | Expected | Actual (reviewer) | Evidence |
|---|---|---|---|---|---|
| **G0** | `worktree.py verify`; `git rev-parse HEAD`; `git log -1`; `git status --short`; `shasum -a 256 .hai/state.yaml`; `npx tsx scripts/validate-state.ts` | **0** | identity match, `source_changes: []`, accepted HEAD, state sha `02aacad0…`, validator line | all match; validator printed `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions`; `git status` shows the expected uncommitted M1 diff (pre-build it was clean — see builder snapshot) | `raw/out_G0.log` |
| **G1** | `swift build` | **0** | exit 0, final line recorded | `Build complete! (0.14s)` | `raw/out_G1.log` |
| **G2** | `if ECHO_TEST_ROOT="$TR/guard" swift test --filter 'EchoTests.PasteboardInvariantTests' > "$TR/guard.log" 2>&1; then rc=0; else rc=$?; fi`; `test "$rc" = 0`; parse executed count | **0** | `swift test`'s own rc = 0; `Executed 8 tests, with 0 failures`; parsed count = 8 | rc captured inside `if` = 0 (no pipeline hides it); `Test Suite 'PasteboardInvariantTests' passed`; `Executed 8 tests, with 0 failures (0 unexpected) in 1.641`; parsed count `8` | `raw/out_G2.log:17-21`; `TR/guard.log` |
| **G3** | 8-`func test` count; `absent` XCTSkip/XCTExpectFailure; `#filePath`; `absent 'import AppKit'`; literal presence (`NSPasteboard`, `maskCommand`); `perl -0pe` literal strip then `absent` family A/B/C greps; floors/context grep | **0** | count 8; all absence checks pass; `#filePath` shown; literals present; **no** family token after stripping; floors + both allowed-site contexts present in code | identical to expected: 8; no skip; `#filePath` at guard `:227`, `:562`, `:944`, `:945`; raw `import AppKit` absent; literals present; after `perl` strip (49808 → 41153 bytes) no family-A/B/C token remains; floors `:154-155` and `copyTextToPasteboard: { text in` / `speakSelection(` shown at `:198,:200,:210,:213` etc. | `raw/out_G3.log` |
| **G4** | `if … swift test > "$TR/full.log" …`; `test "$rc" = 0`; `EXEC ≥ 336`; `swift test list \| grep -c '/test'` = `EXEC` | **0** | rc 0; executed count ≥ 336; list == executed | `Executed 336 tests, with 0 failures (0 unexpected) in 10.412`; `swift test list` = **336** | `TR/full.log:761,763`; `raw/g4-count.txt`; `raw/out_G4.log` |
| **G5** | reviewer audit block, commands 1–6 (`test`/`absent` on family A/B/C, menu allowances, exemption-aware test-target scans, disclosure greps) | **0** | every check 0; command 6 prints `scripts: none` + exactly `ios/Echo/ContentView.swift:69` | every one of the 21 executable commands rc 0 (`BLOCK_MAX_RC=0`); `scripts: none`; exactly one line `ios/Echo/ContentView.swift:69: Button("Copy") { UIPasteboard.general.string = recorder.transcript }` | `raw/out_G5.log:1-2`; `raw/g5-per-command.txt` |
| **G6** | documentation tripwire + AGENTS counts + evidence-file existence | **1** | (M2 gate) | rc 1 **solely** at `test -f docs/evidence/INT-014/clipboard-audit.md` (the M2 deliverable, explicitly out of M1 scope). M1-relevant subset: tripwire absent rc 0; suite mentions 1; "Clipboard convention" mentions 1 | `raw/out_G6.log`; `raw/g6-subset.txt` |
| **G7** | diff scope/hygiene, protected paths, new-spec check, no added `catch`, catch count | **0** | only allowed files; catch 7 | `git status` = AGENTS + guard; `git diff HEAD --stat` = `AGENTS.md \| 1 +`; protected-path `test -z` passes; no added `catch`; catch count `7`; open-review notes: evidence doc/devlogs are M2, as the handoff records | `raw/out_G7.log` |
| **G9** | state sha, `.hai` diff count, `git log -3` | **0** | sha unchanged, 0 `.hai` diff, no new commit | sha `02aacad0…`; `.hai` diff `0`; log top `26ba81c` (accepted spec commit) | `raw/out_G9.log` |
| **G8** | evidence-document gate | not run | (M2 deliverable) | `docs/evidence/INT-014/clipboard-audit.md` correctly absent at M1 | `raw/scope-checks.txt` |

**Gate-phase correctness.** The M1 handoff (`docs/evidence/INT-014/spec-approved.json`, `milestone_chunking[0]`) assigns
M1 = G1/G2/G3 with **G5 as the reviewer-run consumer gate**, and puts G4/G6–G9 in M2. The reviewer nevertheless also
ran G4 (full-suite proof required by this review), G7 (diff scope is an M1 acceptance criterion), G9 (authority
unchanged) and the M1-relevant half of G6. G6's rc 1 and the absent G8 are the recorded M2 non-goals, not M1 failures.

---

## 3. T-001 … T-008 mapping and non-vacuity

All eight methods are in the single class `PasteboardInvariantTests: OfflineTestCase`
(`Tests/EchoTests/PasteboardInvariantTests.swift:522`); exactly 8 `func test` (G3) and xctest executed exactly those
8 (G2). The audit engine is the pure-by-construction `PasteboardAudit` namespace (`:103-506`).

| ID / method (guard lines) | Contract (spec §10.1) | Reviewer verdict and evidence |
|---|---|---|
| **T-001** `testAllowedSitesAreExactlyTheTwoEnumeratedSites` (`:569-625`) | family A = complete unique 24-token set; exactly AS-1/AS-2; per-file **complete 24-entry map with explicit zeros** observed == expected; required occurrences; opposite-direction forbidden tokens; **containment**; AS-1 single declaration + `NSPasteboard` on its parameter line; AS-2 `copyTextToPasteboard` exactly 3× in declaration/call/closure-label forms | **IMPLEMENTED, non-vacuous.** family-A count 24 and uniqueness (`:572-573`); allowedSites exactly AS-1/AS-2 (`:574-575`); maps built complete with zeros (`:192-225`) and observed == expected (`:578-586`); required occurrences and forbidden tokens (`:587-594`); brace-matched containment (`:595-600`); declaration/parameter-line checks (`:603-610`); 3× forms (`:612-621`); aggregate matcher agreement (`:623`). **Control C** (AS-1 read deleted) turns it red with `countMismatch expected=1 observed=0`; **control A** shows the aggregate `path:line token=… kind=forbiddenToken` message. |
| **T-002** `testNoUnallowedPasteboardAPISiteExistsInProductSources` (`:629-655`) | every product file other than AS-1/AS-2 has zero of all 24 family-A tokens; violation message carries path/line/token | **IMPLEMENTED, non-vacuous.** Per-file zero loop over the 20 non-allowed product files (`:633-640`); exactly one planted literal-site violation at line 2 with token `NSPasteboard` and the exact formatted message `PlantedSite.swift:2 token=NSPasteboard kind=forbiddenToken` (`:644-654`). **Control A** (new product site as code) red: `Sources/superwhisper/ForbiddenPasteboardProbe.swift:4 token=NSPasteboard kind=forbiddenToken` (`raw/neg-a.log:187,198`). |
| **T-003** `testNoClipboardMediatedPasteOrDynamicDispatchVectorExists` (`:659-702`) | family B zero product-wide; family B zero in test target **outside the one exempt guard file**; family C product-only: no `sendAction(`/`NSApp.sendAction`/`perform(#selector(NSText.`; `NSText.`/`NSSelectorFromString(` only menu; no `NSSelectorFromString("paste:\|copy:\|cut:\|selectAll:` | **IMPLEMENTED, non-vacuous.** family-B zero per product file (`:664-669`); dispatch tokens zero (`:670-673`); editing-selector strings zero (`:674-678`); non-menu `NSText.`/`NSSelectorFromString(` zero (`:680-686`); non-exempt test files family-B zero (`:687-693`); matcher agreement including the exemption-aware scan (`:694-701`). **Control B** (family-B token added to `AppConfigTests.swift`) red: `Tests/EchoTests/AppConfigTests.swift carries family-B vector maskCommand` and `…:192 token=maskCommand kind=forbiddenToken` (`raw/neg-b.log:216-217`). |
| **T-004** `testEditMenuSelectorsExistOnlyInThePreservedMenuConstruction` (`:706-739`) | `NSText.` exactly 4× and `NSSelectorFromString(` exactly 2×, all in `UI/EchoMainMenu.swift`; selectors exactly `"undo:"`/`"redo:"`; four selectors cut/copy/paste/selectAll; no dispatch token product-wide | **IMPLEMENTED.** Menu discovered and exact counts (`:708-714`); full `NSSelectorFromString("undo:")`/`("redo:")` needles (`:715-719`); `#selector(NSText.cut/copy/paste/selectAll(_:))` exactly once each (`:720-724`); zero elsewhere (`:725-738`). Corroborated independently by G5 command 4 (all rc 0) against `EchoMainMenu.swift:81,86,92,97,102,107`. |
| **T-005** `testDiscoveryIsFailClosedAndMeetsTheSourceFloor` (`:743-797`) | missing scope root → `discoveryFailure`; fewer than 22/27 files → failure; unreadable file → failure; valid enumeration meets floors, deterministic, scope-relative; guard file identified by `#filePath` | **IMPLEMENTED, non-vacuous.** Real discovery for both scopes: floor, path sort, scope-relative (`:744-757`); missing scope dir for both scopes → `discoveryFailure` (`:759-764`); missing checkout root (`:765-767`); one-below-floor 21/26 → failure, at-floor 22/27 → success (`:769-778`); non-UTF-8 file → failure naming it (`:780-788`); `exemptFilePath` equals the guard path and the exempt set is exactly it (`:790-793`); guard discovered in the audited tree (`:794-796`). Fixture writes only under `TestPaths.root` (`:532-541`, `:783`), matching §10.3. Note NIT-4 (floor values via constants). |
| **T-006** `testMatcherReportsViolationsAndHonorsCompleteAccounting` (`:801-887`) | planted literal site → `forbiddenToken` at right line; extra `setString(` → `countMismatch(1,2)`; extra/formatter-split `setData(`; formatter-split `string(`+`forType:`; comment-beside-no-op → `missingRequiredContext`; missing AS-1 occurrence → `countMismatch`; clean input → none | **IMPLEMENTED — strongest non-vacuity evidence.** Clean fixture no violations (`:802`); planted forbiddenToken line 1 (`:804-810`); second `setString(` → `countMismatch(1,2)` (`:812-818`); extra `setData(` → `countMismatch(0,1)` (`:820-826`); **formatter-split** `setData(` → `countMismatch(0,1)` reported at the **original line 7** (`:828-838`); formatter-split `string(`/`forType:` → `countMismatch(1,2)` (`:840-852`); comment-beside-no-op closure → `missingRequiredContext` + missing opener/label counts + missing `NSPasteboard` (`:854-872`); removed AS-1 declaration → `countMismatch` + unverifiable containment (`:874-886`). |
| **T-007** `testProseReferencesAndRealVectorsAreClassifiedCorrectly` (`:891-911`) | prose comment → zero violations; family-B token → exactly one; family-A in a non-exempt test path → exactly one | **IMPLEMENTED.** Prose tolerance (`:892-896`); family-B exactly one with token/line/kind (`:897-903`); stray test-target family-A exactly one (`:904-910`). |
| **T-008** `testTestTargetIsPureExceptThisGuardSuite` (`:915-957`) | every `.swift` under `Tests/EchoTests` except this file has zero family-A **and** family-B; exempt set is exactly this file via `#filePath`; no `import AppKit`; after string-literal removal no A/B/C token (comments count as code); ≥27 test files scanned | **IMPLEMENTED, non-vacuous.** Floor (`:917`); exempt identity + discovered exactly once (`:919-923`); per-file A+B zero outside the exemption (`:924-934`); scanning with an **empty** exempt set flags only the guard path, so no other file can be exempted and deleting the guard does not satisfy a scan (`:935-942`); own-source identity (`:944-946`), imports exactly `["Foundation","XCTest"]` (`:947-949`), no AppKit as code (`:950-951`), no family-A/B/C token after literal stripping (`:952-956`). **Control D** (real `import AppKit` + `NSPasteboard.general` as code in the guard) red with all three expected messages (`raw/neg-d.log:125-127`). WARN-1 concerns the `:945` extra cross-check only. |

### 3.1 The task's explicit implementation checks

| Required check | Reviewer result |
|---|---|
| Complete 24-token family-A accounting, **explicit zeros in both allowed files** | **✔** Table `:105-130` (24 tokens); derived complete maps `:192-216`, `:219-225`; observed-vs-expected equality asserted `:578-586`; T-001 also iterates every token (`:580-582`). Programmatic comparison of the guard's tables against the spec's own `PAT_A/PAT_B/PAT_C` from §12: A 24/24 equal, B 6/6 equal, C 5/5 equal, no missing/extra (`raw/preservation-and-tokens.txt`). |
| Brace/closure containment spans | **✔** `Containment` (`:22-40`), brace matcher `:312-334`, strict-inside rule for closures `:336-341`; AS-1 inclusive function span → base `AppDelegate.swift:119-124`; AS-2 strict closure span → base `MainPageRuntime.swift:522-526` with tokens on 523–525 only. Negative control C also proves containment/accounting fail-close. |
| `copyTextToPasteboard` exactly 3× and AS-2 write-only | **✔** 3× + three exact forms (`:614-621`), matching `MainPageRuntime.swift:63` (declaration), `:364` (call), `:522` (closure label); AS-2 `forbiddenTokens: readTokens` (`:176-185`, `:214`) asserted zero (`:591-594`). |
| AS-1 read-only | **✔** AS-1 `forbiddenTokens: writeTokens` (`:165-174`, `:201`) asserted zero (`:591-594`) plus containment. |
| Family-B zero outside the one exempt file | **✔** product `:664-669`; test target non-exempt `:687-693`; aggregate exemption-aware scan `:694-701`; G5 command 3 + exact-file assertion rc 0. Control B red. |
| Family-C only the 4 `NSText.` + 2 `NSSelectorFromString(` menu allowances | **✔** T-004 exact counts/needles (`:711-724`); non-menu zero (`:725-731`); dispatch tokens zero product-wide (`:732-738`); G5 command 4 rc 0. |
| Test-target purity with the single `#filePath` self-exemption | **✔** `guardSourcePath` from `#filePath` (`:227`), `exemptFilePath` derived (`:230-232`), asserted at `:790-793` and `:919-923`; no hardcoded name determines the exemption (see SR3-006 in §7). |
| No `import AppKit` and no family token after string-literal stripping | **✔** imports `:1-2`; T-008 `:947-951`; Swift stripper `:474-496`; G3 mirrors it with `perl` and both agree (G3 rc 0); control D red on both layers. No double-quote characters occur in comments (checked), and the stripper returns the input unchanged on an unterminated literal (fail-closed). |
| Fail-closed discovery (missing root/scope, unreadable file, floors 22/27) | **✔** T-005 branches above; `enumerate` returns `Result` failures, never an empty success (`:437-467`). |
| Matcher fixtures (split `setData(`, `string(`+`forType:`, comment-beside-no-op, prose tolerance) | **✔** T-006/T-007 as tabled; all fixtures are in-memory strings, so no fixture is a `.swift` file in either audited scope (§2.3 matrix). |
| Assertions that cannot fail / are tautological / treat an error as a pass | **No pass-swallowing defects found.** Every `try?`/`Result` path is turned into a failure (`:437-467`, `:508-518`, `:525-529`); `XCTUnwrap` used for discovery; no `XCTSkip`/`XCTExpectFailure` (G3); `nil` exempt path fails closed (empty set → guard's literals reported). The only non-falsifiable-by-construction assertions are contract pins noted in NIT-3, which do not weaken detection. |

---

## 4. Independent negative controls (non-vacuity)

Run in a **copy outside the worktree**, never in the reviewed tree. Copy root for the main controls:
`/Users/rawhad/.int014-m1-review/tree` (rsync of the worktree excluding `.build/.git/logs`; guard sha verified
`6d85f1ba…`). The unmutated copy was green: `Executed 8 tests, with 0 failures`, rc 0 (reviewer console output — its
log lived in the deleted copy; the `/tmp` copy's *failing* baseline is preserved separately as the WARN-1 evidence,
`raw/neg-baseline.log:229`). After reverting every control, the restored-copy baseline was green again: rc 0, 8/8
(`raw/neg-final.log:33`). Each mutation was reverted from a pristine snapshot and the file hash re-verified.

| # | Mutation in the copy | Expected | Observed (reviewer) | Restored |
|---|---|---|---|---|
| **A** | New product site as **code**: `Sources/superwhisper/ForbiddenPasteboardProbe.swift` with `import AppKit` + `NSPasteboard.general` | suite red with `forbiddenToken` | rc **1**, 8 executed, 2 failures. T-001 aggregate: `Sources/superwhisper/ForbiddenPasteboardProbe.swift:4 token=NSPasteboard kind=forbiddenToken`; T-002: `Sources/superwhisper/ForbiddenPasteboardProbe.swift carries family-A token NSPasteboard` (`raw/neg-a.log:187,198`) | file removed (22 product files) |
| **B** | Family-B token appended to a **non-exempt** test file: `// maskCommand` in `Tests/EchoTests/AppConfigTests.swift` | suite red, family-B / exemption-narrowness | rc **1**, 5 failures. T-003: `Tests/EchoTests/AppConfigTests.swift carries family-B vector maskCommand`; aggregate `Tests/EchoTests/AppConfigTests.swift:192 token=maskCommand kind=forbiddenToken`; T-008 also fails the exact-exempt-set assertion (`raw/neg-b.log:216-217`) | sha `1445d6c2…` restored |
| **C** | Delete/neuter the preserved **AS-1 read**: `let text = pasteboard.string(forType: .string)` → `let text = ""` | suite red with `countMismatch` | rc **1**, 2 failures. `AS-1 observed family-A accounting equals the allowed map`; aggregate `Sources/superwhisper/AppDelegate.swift:0 token=string(forType: kind=countMismatch expected=1 observed=0` (`raw/neg-c.log:19`) | sha `57b30825…` restored |
| **D** | Real pasteboard call **inside the guard file as code** (`import AppKit` + `_ = NSPasteboard.general` in a test body) | T-008 no-call rule red | rc **1**. `("[Foundation","XCTest","AppKit"]) is not equal to ("["Foundation","XCTest"]")`; `no UI framework may be named as code in this file`; `the guard uses NSPasteboard as code at lines [571]` (`raw/neg-d.log:125-127`). G3's raw `import AppKit` grep also turns red (pattern present) | guard sha `6d85f1ba…` restored |
| **E** | SR3-006 corrected control: hardcode `guardSourcePath` in place of `#filePath` | green — the gate cannot distinguish a hardcoded path | rc **0**, 8/8 green (`raw/neg-e.log:145`) — confirms the handoff's SR3-006 residual (a faithful `#filePath` guard survives this mutation; the spec's C16 claim was inaccurate) | guard sha restored |
| **F** | Delete the guard file, then run G3 and G5 against the copy | red | G3 rc **1** (`grep: Tests/EchoTests/PasteboardInvariantTests.swift: No such file or directory`); G5 rc **1** (exact-file equality `"" = "$EXEMPT"` fails) — deleting the guard is not a way to satisfy the gates (`raw/neg-f-G3.log`, `raw/neg-f-G5.log`) | guard sha restored |

**Copy hygiene:** controls A–F applied only to the copy; the reviewed worktree was never mutated (final `git status`
in §9). The `/Users/rawhad/.int014-m1-review` and `/tmp/int014-m1-review` copies were deleted after evidence capture.

**Related discovery (feeds WARN-1).** A first copy under `/tmp/int014-m1-review/tree` (i.e. `/private/tmp/...`) was
**red at baseline** before any mutation, at the guard's own T-008 identity assertion — see WARN-1 (§8). The main
controls were therefore re-run from a non-canonicalised path (`/Users/...`), where the baseline is green.

---

## 5. Preservation verification (T-009 and full suite)

| Check | Result | Evidence |
|---|---|---|
| 328 baseline test methods unchanged | **identical sorted method-name lists; 0 changed** | `raw/preservation-and-tokens.txt`; `git diff HEAD -- Tests` = 0 lines |
| Full suite | **`Executed 336 tests, with 0 failures`** (328 + 8); rc 0 | `TR/full.log:761,763`; `raw/g4-count.txt` |
| `swift test list` agreement | **336** discovered == 336 executed | `raw/g4-count.txt` |
| `TextPasterTests` | rc 0, `Executed 5 tests, with 0 failures` | `raw/preserve-TextPasterTests.log` |
| `MainPageRuntimeTests` | rc 0, `Executed 20 tests, with 0 failures` | `raw/preserve-MainPageRuntimeTests.log` |
| `MainPageIntegrationTests` | rc 0, `Executed 21 tests, with 0 failures` | `raw/preserve-MainPageIntegrationTests.log` |
| `TranscriptionHistoryStoreTests` | rc 0, `Executed 17 tests, with 0 failures` | `raw/preserve-TranscriptionHistoryStoreTests.log` |
| `EchoMainMenuTests` | rc 0, `Executed 4 tests, with 0 failures` | `raw/preserve-EchoMainMenuTests.log` |
| `MainPageViewTests` | rc 0, `Executed 20 tests, with 0 failures` | `raw/preserve-MainPageViewTests.log` |
| `WindowLifecycleTests` | rc 0, `Executed 11 tests, with 0 failures` | `raw/preserve-WindowLifecycleTests.log` |

T-009 command forms used `ECHO_TEST_ROOT="$TR/preserve"` exactly as written; every run reported a nonzero executed
count. The suites were unmodified (`git diff HEAD -- Tests` empty). No product behavior changed, so the merged
INT-018 preservation contract (§2.4) is not re-opened.

Note on apparent "OpenAI API error" lines in the full-suite log: they are fixture strings returned by injected
closures in `Tests/EchoTests/OpenAITranscriberTests.swift:64` (the injected transport returns an
`HTTPURLResponse`), appear identically 3× in the pre-build baseline log, and are not live network calls.

---

## 6. Quality, discipline and builder-report honesty

- **No new `do/catch`:** guard has 0 `do {`/`catch` occurrences; repo catch count is 7, unchanged (G7 rc 0).
- **No real clipboard/OS/network/provider in the guard:** imports are exactly `Foundation`, `XCTest`
  (`:1-2`; T-008 `:947-949`); no `AppKit`; the only file-system writes are T-005 fixtures under
  `TestPaths.root` (`:532-541`, `:783`); no `URLSession`/`ProcessInfo`/`Date()`/`sleep`/`Thread`/`DispatchQueue`
  anywhere in the file (grep: none). Discovery and matching are pure/sorted (`:248-341`, `:437-467`), no clock.
- **Deterministic/offline:** repeated reviewer runs (G2, G4, copy baseline, restored copy) all green with 8/8 and
  336/336; no external dependency.
- **Style:** one `final class`, structs/enums with explicit types, `guard let`/`guard` early exits, 4-space
  indentation, no emoji, names match the §6 sketch; consistent with existing `TestPaths`/`OfflineTestCase` patterns.
- **No weakened/deleted assertions:** no `XCTSkip`/`XCTExpectFailure`/early return short-circuit (G3); all negative
  controls red; failure messages carry path/line/token/kind (+ expected/observed for counts) and the total.
- **Builder-report honesty:** the builder's file list, hashes, 328→336 counts, G0–G3 rc values and key outputs were
  re-derived and match; the builder's G3 log is **byte-identical** to the reviewer's and G2 differs only in test
  timings (`raw/builder-evidence-snapshot/` vs `raw/out_G2.log`/`raw/out_G3.log`). The builder's "no compiler
  warnings for the guard" is confirmed (`TR/full.log` has none). **One overstatement:** the builder asserts the
  guard "audits the checkout it was compiled from" without the path-canonicalisation bound — see WARN-1.

---

## 7. Residual WARN/NIT dispositions carried by the handoff (SR3-001 … SR3-011)

| ID | Builder disposition (claim) | Reviewer verification | Status |
|---|---|---|---|
| **SR3-001** | T-008's no-AppKit assertion implemented over the literal-stripped stream so G3's raw grep stays green | `#filePath`/strip form at `:944-956`; imports asserted exactly; raw `import AppKit` grep rc 0 (G3); control D red on the test layer while G3's raw grep is clean on the unmutated file. Honest. | **Verified / resolved** |
| **SR3-002** | G5 needs `$TR` to exist; run after the preamble/G2 | Reviewer ran G2 (creates `$TR`) before G5; G5 block rc 0, per-command rc 0. Procedural dependency, no defect. | **Verified / resolved for this run** |
| **SR3-003** | Complete 24-token table; T-001 pins completeness/uniqueness | Guard table equals the spec's `PAT_A` exactly (24 unique, no missing/extra) and T-001 asserts count/uniqueness/derived maps. | **Verified / resolved** |
| **SR3-004** | G7's protected list omits `Tests/`; reviewer must verify `git diff HEAD -- Tests` and T-009 | `git diff HEAD -- Tests` = 0 lines; 328 method-name list identical; T-009 7/7 suites green. | **Verified / resolved** |
| **SR3-005** | No unbalanced-quote masking; stripper fails closed; no absolute claim | No double-quote characters in comments (checked); `codeWithoutStringLiterals` returns input unchanged on an unterminated literal (`:471-496`); perl strip removed 8655 bytes, no token remains; Swift and perl agree on the required properties. ASM-L4 bound accepted. | **Accepted residual (honest bound)** |
| **SR3-006** | `#filePath` identification, resolved value asserted; hardcoded-name mutation survives (corrected control) | Code derives from `#filePath` (`:227`) and asserts the resolved path (`:790`, `:920`); **control E** shows a hardcoded path keeps the suite green → gate cannot mechanically distinguish; corrected control recorded. | **Accepted residual (verified)** |
| **SR3-007** | No symlinks today; Foundation enumerator does not follow symlinked dirs | `find Sources/superwhisper Tests/EchoTests -type l` = 0 (`raw/scope-checks.txt`). Related path-canonicalisation risk recorded as WARN-1. | **Accepted residual (+ WARN-1)** |
| **SR3-008** | Stale T-005 wording resolved by §4.2/§4.5(1) — allowed-site presence not an `enumerate` condition | `enumerate` checks only root/scope/readability/floor (`:437-467`); allowed-site presence asserted by T-001 and the guard discovery at `:794-796`. | **Accepted NIT (implemented per clarified rule)** |
| **SR3-009** | Family C is product-only per §4.4 | `exemptFamilyScans = ["A","B"]` (`:152`), family-C only in `scope == .product` (`:362-364`), test-target scan families A/B only (`:687-693`). | **Accepted NIT (implemented)** |
| **SR3-010** | Full repo-relative paths, not bare filenames | `Sources/superwhisper/…` in allowed sites (`:195`, `:205`) and `editMenuPath` (`:157`); expected exempt path full (`:790`, `:920`). | **Verified / resolved** |
| **SR3-011** | "One added AGENTS.md line" checked by G7 diff scope + G6 count | `git diff --numstat` = `1 0`; suite mentions 1; convention mentions 1; G7 rc 0. | **Verified / resolved for M1** |

---

## 8. Findings (categorized)

### WARN-1 — `WARN` — T-008 self-exemption cross-check is red for symlink-canonicalised checkout paths

- **Where:** `Tests/EchoTests/PasteboardInvariantTests.swift:945` (`repoRelativePath(of: #filePath, under: TestPaths.worktreeRoot)`
  compared to `exempt`), interacting with `repoRelativePath` at `:238-243`, which standardises the **root** URL
  (`root.standardizedFileURL.path`) but leaves the caller-supplied `absolutePath` unstandardised.
- **Reproduction (reviewer, in a copy):** an **unmutated** copy of the tree at `/tmp/int014-m1-review/tree` was
  **red at baseline**: `…/PasteboardInvariantTests.swift:945: error: … XCTAssertEqual failed: ("nil") is not equal to
  ("Optional("Tests/EchoTests/PasteboardInvariantTests.swift")") - the guard audits the checkout it was compiled from`,
  `Executed 8 tests, with 1 failure` (`raw/neg-baseline.log:229,232`). A debug-patched run of the same copy printed
  `RAW=/private/tmp/…/PasteboardInvariantTests.swift`, `ROOT=/private/tmp/…/tree`,
  `STD=/tmp/…/PasteboardInvariantTests.swift`, `EXEMPT=Tests/EchoTests/PasteboardInvariantTests.swift`
  (`raw/symlink-control.log:2-5`; the patched run failed at its shifted line 949,
  `raw/symlink-control.log:1`). Foundation on macOS rewrites an existing `/private/tmp/...` path to `/tmp/...` under
  `standardizedFileURL` (verified independently with a Swift snippet), so the raw `#filePath` and the standardised
  root disagree and `repoRelativePath` returns `nil`.
- **Impact:** in any checkout whose path Foundation canonicalises differently (e.g. a CI-style `/tmp` checkout), the
  guard suite is **red** — a false failure. It is **fail-closed** (the guard never audits the wrong tree silently —
  `exemptFilePath` is derived from the already-standardised `guardSourcePath`, so a genuine identity break reports the
  guard's own literals and also goes red). The repository's real path (`/Users/rawhad/...`, no symlink) is unaffected:
  G2/G4 are green. No approved done-gate covers this, and no product behavior or invariant claim depends on it.
- **Cheap fix (for M2 or a follow-up):** standardise at the call site, e.g.
  `URL(fileURLWithPath: #filePath).standardizedFileURL.path`, or compare against
  `PasteboardAudit.guardSourcePath`.
- **Owner / disposition:** builder (M2); accepted residual for M1 with the impact recorded above. It does not restore
  any automatic clipboard behavior and does not weaken the invariant proof.

### NIT-1 — `NIT` — dead enum case

`AuditViolationKind.missingRequiredSite` is declared (`:54`) and formatted (`:71-72`) but never constructed anywhere in
the guard (grep: only those two lines). The spec's §4.1/§6 sketch includes the case, so this is contract vocabulary
rather than a defect; "missing allowed site" is currently covered by T-001's discovery/unwrap assertions and count
mismatches. Optional cleanup: remove the case, or emit it when an allowed-site file is absent.

### NIT-2 — `NIT` — failure-reporting shape vs §4.5's literal wording

§4.5 says "one `XCTFail` per violation … plus … the total violation count is included". The guard emits, per audit
call, one aggregate assertion whose failure message concatenates every violation's `path:line token=<token> kind=<kind>
[expected/observed]` and the total (`assertNoViolations`, `:561-565`; used at `:623`, `:696`, `:701`, `:895`, `:940`),
plus per-token assertions in the loops. Every violation is therefore fully reported and the run fails, but the literal
"one XCTFail per violation" shape is not followed. Cosmetic; no information is lost.

### NIT-3 — `NIT` — construction-tautological contract pins

Several assertions re-assert guarantees already enforced by `enumerate`/table construction, so they can only fail if
the engine's contract changes: T-002 `:641-642` (inspected count equals `product.count - allowedPaths.count`),
T-005 `:749-755` (floor, sortedness, scope-relative prefix — `enumerate` already enforces these), T-008 `:917`
(floor). They are harmless contract pins; the substantive detection is in T-001/T-005's failure branches.

### NIT-4 — `NIT` — floor values not literal-pinned

`minimumProductSourceFiles = 22` / `minimumTestSourceFiles = 27` (`:154-155`) are exercised through
`scope.minimumFileCount` (`:770-777`) and G3 only greps for the constant *names*. Changing 22/27 together with the
fixtures would keep the suite green even though §4.5(1) fixes the numbers. T-001 pins `familyA.count == 24`
(`:572-573`) — the same hardening could pin 22/27.

---

## 9. Cleanup and state preservation

- **No tracked file was edited, staged, committed or pushed by the reviewer.** Worktree final state is exactly the
  reviewed M1 diff:
  ```
  $ git status --porcelain --untracked-files=all
   M AGENTS.md
  ?? Tests/EchoTests/PasteboardInvariantTests.swift
  $ git rev-parse HEAD            → 26ba81c1cb496302ed35023ab2275431d1809bce
  $ shasum -a 256 .hai/state.yaml → 02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581
  $ shasum -a 256 docs/clipboard-free-dictation-spec.md → 777a9ae4667e6b83e4e090f03c8fe28e38e24671a483ad5bd4f07501bc9f0a8c
  $ shasum -a 256 Tests/EchoTests/PasteboardInvariantTests.swift → 6d85f1badb63cf374caf4b43dbd3d0dcd8cd3fe8082e64b311ccf9129cd06661
  $ shasum -a 256 AGENTS.md → 29e5c45114e9d3663951c4c31b574301d8455a519340a165be23205e1af70c4d
  ```
- **Temporary copies removed:** `/tmp/int014-m1-review` (gate scripts + `/tmp` control tree), `/private/tmp/stdtest`
  (Foundation standardisation probe), and `/Users/rawhad/.int014-m1-review` (main negative-control tree, 338 MB) are
  deleted (verified absent).
- **No servers/processes started**; no `swift test` process remains; no fixtures left outside `logs/`.
- **Builder evidence preserved:** the reviewer's gate re-runs rewrote `TR/guard.log` and `TR/guard-code.txt`; the
  builder's originals (and its `build/` tree) are snapshotted at
  `logs/hai-build-loop/INT-014/review-r1/builder-evidence-snapshot/`.
- The only writes in the worktree are this review and its raw evidence under the git-ignored
  `logs/hai-build-loop/INT-014/review-r1/` (plus the spec-mandated gate artifacts in the git-ignored `TR`).

---

## 10. Evidence index (reviewer-owned, under `logs/hai-build-loop/INT-014/review-r1/`)

| Artifact | Contents |
|---|---|
| `raw/preamble.sh`, `raw/G0_0.sh` … `raw/G9_0.sh` | §12 preamble + gate blocks extracted verbatim from the accepted spec |
| `raw/out_G0.log` … `raw/out_G9.log` | reviewer's raw gate outputs (G6 rc 1 = M2 evidence doc absent; G8 not run = M2) |
| `raw/g5-per-command.txt` | per-command exit statuses of the G5 block (all 0) |
| `raw/g6-subset.txt` | M1-relevant G6 checks (tripwire absent, counts 1/1) |
| `raw/g4-count.txt` | `Executed 336` line and `swift test list` count 336 |
| `raw/preserve-*.log` | T-009 preservation suite runs (7 suites, all green with nonzero counts) |
| `raw/neg-a.log`, `neg-b.log`, `neg-c.log`, `neg-d.log`, `neg-e.log` | negative-control suite runs with the expected failure messages |
| `raw/neg-f-G3.log`, `raw/neg-f-G5.log` | guard-deleted G3/G5 red controls |
| `raw/neg-baseline.log`, `raw/neg-final.log` | copy baseline green before/after the controls |
| `raw/symlink-control.log` | WARN-1 reproduction (red baseline at T-008:945 + debug path values) |
| `raw/preservation-and-tokens.txt`, `raw/scope-checks.txt` | token-table fidelity, 328-identical methods, scope/count/symlink/hash checks |
| `builder-evidence-snapshot/` | the builder's pre-review raw gate artifacts, preserved before re-runs |

**Independence statement.** This review did not reuse builder code or results: the gate blocks came from the spec,
the tests were executed by the reviewer, the negative controls were executed in reviewer-owned copies, and no builder
summary was accepted without independent reproduction. The reviewer performed no live/manual OS, clipboard, TCC,
provider, install or release checks — MV-003/MV-004/MV-005 remain **NOT RUN** and are M2/human-authorized work; no
shipped-build or INT-014-closure claim is made.
