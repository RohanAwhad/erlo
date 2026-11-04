# BUILD_REVIEW — INT-014 clipboard-free dictation, milestone M2 (final milestone), round 1

- Reviewer role: independent `BUILD_REVIEWER` (did not write the code, the evidence document or the builder report).
- Run: HAI `hai-build-loop`, `session-c11badf8-8348-41a2-9581-a3e6c5c96d42`.
- Workspace verified before review (and re-verified at close):
  - source_root `/Users/rawhad/1_Projects/personal_projects/superwhisper`,
  - worktree_root `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-014-clipboard-free-dictation`,
  - branch `hai/INT-014-clipboard-free-dictation`, base `8bad157739290616465261d392de7fe1f9598d83`,
  - spec commit `26ba81c`, M1 commit `bd47af8`, M2 changes uncommitted on top.
  - `worktree.py verify` → matching identity, `source_changes: []` (`logs/hai-build-loop/INT-014/review-m2/raw/g0.log`).
- Reviewed tree at start: HEAD `bd47af8da8b8c0b13d09a5a34168b99089e3711f`; working tree `M Tests/EchoTests/PasteboardInvariantTests.swift`,
  `M devlogs.md`, `?? docs/evidence/INT-014/clipboard-audit.md`; `.hai/state.yaml` sha256
  `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`; spec sha256
  `777a9ae4667e6b83e4e090f03c8fe28e38e24671a483ad5bd4f07501bc9f0a8c` (1190 lines, draft 3).
- Inputs read directly: accepted spec (all sections, §2.3, §4.2–§4.5, §5, §9/§9.1, §10, §11, §12 preamble + G0–G9),
  `docs/evidence/INT-014/spec-approved.json`, `docs/evidence/INT-014/README.md`, preserved spec reviews r1/r2/r3,
  M1 review `logs/hai-build-loop/INT-014/m1-review-r1.md`, the guard suite (983 lines), product sources,
  `Tests/EchoTests/TestPaths.swift`, the evidence document, `devlogs.md` diff, `AGENTS.md` diff, `.hai/state.yaml`,
  repo `AGENTS.md`, and the builder's M2 notes (treated as claims only).

## 0. Verdict

# **PASS**

No `CODE_BLOCKER`, no `SPEC_CHANGE_REQUESTED`, no `HAI_CHANGE_REQUESTED`. All ten done gates G0–G9 are green
**after** the two reviewer-owned evidence cells were completed, including the reviewer-owned G5 audit (rc 0) and the
re-run G8 (rc 0). The cumulative run diff contains only the allowed files; the product source, `Package.swift`, `ios/`,
`scripts/`, `.hai/` and the other intents' artifacts are untouched; all 328 baseline test methods are byte-identical in
name and the full suite is 336/336; independent negative controls turn both the guard and G5 red on every documented
violation kind; the M1 `WARN-1` repair is load-bearing (green in the worktree and in a symlink-canonicalised `/tmp`
copy, red when the fix is reverted, still narrow against a hardcoded *different* file name).
Four `NIT`s are recorded, plus the pre-approved residual bounds (SR3-005/SR3-006/SR3-007 and ASM-L2/L3/L4), which this
review verified by mutation and records with disposition.

| Category | Count | IDs |
|---|---|---|
| `CODE_BLOCKER` | 0 | — |
| `SPEC_CHANGE_REQUESTED` | 0 | — |
| `HAI_CHANGE_REQUESTED` | 0 | — |
| `WARN` (new) | 0 | — |
| `NIT` | 4 | NIT-1 evidence doc §1 says "27 Swift files" for a 28-file scope; NIT-2 §3 "Gate-row completion" paragraph is stale after completion; NIT-3 `devlogs.md` says r1 had 11 `WARN` (actual 10); NIT-4 pre-existing baseline test *names* contradict R-001/R-006 (out of scope, §10.2 forbids renaming) |
| Recorded residuals (pre-approved, not new findings) | 5 | SR3-005, SR3-006, SR3-007, ASM-L2/L3/L4, RX-1/RX-2/RX-3 (§12) |

## 1. Cumulative diff / scope integrity (base `8bad157`)

Commands and raw output: `raw/g0.log`, `raw/g7.log`; independent re-derivation below.

| Check | Result | Evidence |
|---|---|---|
| `git diff 8bad157 --stat` (committed + working tree) | `AGENTS.md +1`, `PasteboardInvariantTests.swift +983 (new)`, `devlogs.md +9`, `docs/clipboard-free-dictation-spec.md +1190 (new)`, `docs/evidence/INT-014/README.md +50`, `spec-approved.json +557`, `spec-reviews/spec-review-r{1,2,3}.md +437/+394/+562`, plus untracked `docs/evidence/INT-014/clipboard-audit.md` — nothing else | `git diff 8bad157 --stat` (reviewer) |
| No `Sources/**`, `Package.swift`, `ios/`, `scripts/`, `.hai/`, other-intent-spec change | empty output for `git diff 8bad157 --name-only -- ios docs/RESEARCH_superwhisper_echo.md scripts Sources Package.swift .hai docs/transcription-history-spec.md spec.md docs/speak-with-echo-spec.md` | reviewer run |
| Commit contents | `26ba81c` = spec + orchestrator approval evidence (README, spec-approved.json, 3 preserved reviews); `bd47af8` = guard suite (958 lines) + `AGENTS.md` `1 0` | `git show --stat 26ba81c bd47af8` |
| Baseline test methods renamed/deleted/weakened | **none**: `git grep -hoE 'func test[A-Za-z0-9_]+' 8bad157 -- 'Tests/EchoTests/*.swift'` = **328**; current tree = **336**; `comm -23` (baseline − now) is **empty**, `comm -13` is exactly the 8 new guard methods; `git diff --name-status 8bad157 -- Tests/EchoTests` = `A Tests/EchoTests/PasteboardInvariantTests.swift` only | `raw/methods-base.txt`, `raw/methods-now.txt` |
| Test-file count | 27 baseline Swift files at `8bad157` → 28 now (one added guard file) | `git ls-tree -r --name-only 8bad157 -- Tests/EchoTests \| grep -c '\.swift$'` = 27; `ls Tests/EchoTests/*.swift \| wc -l` = 28 |
| `catch` count | still **7**; no added `catch` in tracked or untracked Sources/Tests | `raw/g7.log` (prints `7`), G7 `test -z` assertions rc 0 |
| New dependency / target | none: `Package.swift` untouched; `swift build` needs no resolve | `raw/g1.log` (`Build complete! (0.17s)`), `raw/g7.log` |
| One AGENTS.md line | `git diff 8bad157 --numstat -- AGENTS.md` = `1 0`; the added line names `PasteboardInvariantTests` and the `swift test` agreement inside the retained clipboard-convention bullet | reviewer run |

## 2. Gate-by-gate results (all run by the reviewer from the §12 preamble, exact §12 blocks)

Preamble (identical to §12, `raw/preamble.sh`): `WT`, `TR="$WT/logs/hai-build-loop/INT-014/build"`, `set -e`, `absent()`,
`PAT_A`/`PAT_B`/`PAT_C`, `EXEMPT`, `PERL_STRIP`. Every gate ran in its own `bash -c` after sourcing the preamble, so the
gate's own exit status is the recorded `rc` (`raw/gates.sh`, `raw/rcs.txt`).

| Gate | Command (as written in §12) | Expected | Actual (reviewer) | rc | Raw log |
|---|---|---|---|---|---|
| G0 | `worktree.py verify --worktree-root "$WT"; git rev-parse HEAD; git log --oneline -1; git status --short; shasum -a 256 "$WT/.hai/state.yaml"; npx tsx scripts/validate-state.ts "$WT/.hai/state.yaml"` | identity + `source_changes: []`; accepted HEAD recorded; state sha `02aacad0…`; validator exit 0 with the 15/64/7/17/7/8/4/53/1 line | identity match, `source_changes: []`; HEAD `bd47af8`; `M` guard + `M devlogs.md` + `??` evidence doc (the reviewed M2 diff); state sha `02aacad0…1581`; validator `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions` | **0** | `raw/g0.log` |
| G1 | `cd "$WT" && swift build` | exit 0; final line recorded | `Build complete! (0.17s)` | **0** | `raw/g1.log` |
| G2 | `if ECHO_TEST_ROOT="$TR/guard" swift test --filter 'EchoTests.PasteboardInvariantTests' > "$TR/guard.log" 2>&1; then rc=0; else rc=$?; fi; tail -25 …; test "$rc" = 0; parsed count = 8` | `swift test`'s own rc = 0; `Executed 8 tests, with 0 failures`; parsed count 8 | rc captured = 0; `Test Suite 'PasteboardInvariantTests' passed`; `Executed 8 tests, with 0 failures (0 unexpected) in 1.611`; parsed count 8 | **0** | `raw/g2.log`, `build/guard.log` |
| G3 | `test "$(grep -c 'func test' "$G")" = 8; absent grep -nE 'XCTSkip\|XCTExpectFailure'; grep -n '#filePath'; absent grep -n 'import AppKit'; literal presence; perl -0pe "$PERL_STRIP" > $TR/guard-code.txt; absent grep PAT_A/PAT_B/PAT_C on stripped stream; floors/contexts grep` | 8 methods, absence checks pass, `#filePath` shown, literals present, no family token after strip, floors + both contexts in code | 8 `func test`; no skip patterns; `#filePath` at guard `:227, :573, :969, :970`; raw `import AppKit` absent; `NSPasteboard`/`maskCommand` literals present; the perl-stripped stream has no family-A/B/C token; floors `:154-155`, `speakSelection(` and `copyTextToPasteboard: { text in` matched in code | **0** | `raw/g3.log` |
| G4 | `if ECHO_TEST_ROOT="$TR/full" swift test > "$TR/full.log" 2>&1; then rc=0; else rc=$?; fi; tail -25 …; test "$rc" = 0; EXEC ≥ 336; swift test list count == EXEC` | rc 0; executed ≥ 336 (328 + 8); discovered == executed | rc captured = 0; `Executed 336 tests, with 0 failures (0 unexpected) in 8.694`; `swift test list \| grep -c '/test'` = 336 (assertion passed) | **0** | `raw/g4.log`, `build/full.log` |
| G5 | §12 G5 reviewer audit block, commands 1–6 | every `test`/`absent` exits 0; family A = 5 occurrences in the two allowed files with exact per-file maps; family B zero product / only exempt in tests; family C only the 2 menu allowances; test-target family A only the exempt file; disclosure: `scripts: none` + exactly one `ios/Echo/ContentView.swift:69` line | all assertions rc 0; `scripts: none`; exactly one line `ios/Echo/ContentView.swift:69: Button("Copy") { UIPasteboard.general.string = recorder.transcript }` | **0** | `raw/g5.log` |
| G6 | `absent grep -rniE 'copied to clipboard\|clipboard-only\|clipboard_only\|cmdv_fallback\|restored after insertion\|previous clipboard' README.md AGENTS.md docs/SETUP.md docs/troubleshooting-permissions.md; test "$(grep -c 'PasteboardInvariantTests' AGENTS.md)" = 1; test "$(grep -c 'Clipboard convention' AGENTS.md)" = 1; grep -n 'Clipboard convention' AGENTS.md; test -f docs/evidence/INT-014/clipboard-audit.md` | tripwire absent; suite named exactly once; convention bullet once; evidence doc exists | tripwire rc 0; `PasteboardInvariantTests` ×1; `Clipboard convention` ×1 at `AGENTS.md:154`; evidence document exists | **0** | `raw/g6.log` |
| G7 | `git status --short; git diff HEAD --stat; git diff --cached --stat; git ls-files --others --exclude-standard; protected-path test -z; test -f docs/clipboard-free-dictation-spec.md; no added catch (tracked + untracked); catch-count sum` | only the §3.1 allowed files; catch count 7 | status/diff as in §1; `git diff --cached --stat` empty; untracked = evidence doc only; protected `test -z` rc 0; no added `catch`; count **7** | **0** | `raw/g7.log` |
| G8 | `EV=…; test -f "$EV"; gate rows = 10; rows ending "\| 0 \|" = 10; AS rows = 2; family-A grep; RX-1/RX-2/RX-3; E-001; MV-003; NOT RUN; absent placeholder` | exit 0 — 10 gate rows all rc 0, 2 allowed-site rows, family-A accounting, RX-1…RX-3, `E-001`, `MV-003` `NOT RUN`, no placeholder | **pre-completion**: rc **1** — 11 of 12 individual checks green, only "rows ending in rc 0" was 8/10 (the two reviewer-owned cells), reproducing the builder's diagnostic exactly. **post-completion** (after this reviewer filled G5 and G8, §6): all checks green | **1 → 0** | `raw/g8.log`, `raw/g8-final.log` |
| G9 | `shasum -a 256 .hai/state.yaml; git diff HEAD --name-only -- .hai \| wc -l; git log --oneline -3` | state sha unchanged; 0 `.hai` diffs; no unauthorized commit/push/tag | sha `02aacad0…1581`; `.hai` diff count **0**; log = `bd47af8` (M1), `26ba81c` (spec), `8bad157` (base); no push/tag | **0** | `raw/g9.log` |

**Gate exit semantics honoured.** G2/G4 captured `swift test`'s own status inside an `if` before any pipeline (rc
available in the log), G3/G5/G6 absence checks used the `absent` helper (pass only on grep exit 1), stripped-stream greps
ran on a temporary file, and every block ran with `set -e` so an intermediate failing `test` aborts the gate. No gate
was piped through `tail` in a status-hiding way. `swift test list` was run unpiped and its count compared to the parsed
executed count.

## 3. M1 `WARN-1` fix verification (path canonicalisation) and NIT repairs

The M2 change is
`Tests/EchoTests/PasteboardInvariantTests.swift:238-246` (comment `:238-239`, function `:240-246`):
`repoRelativePath(of:under:)` now standardises **both** the checkout root (`:241`) and the candidate path (`:242`)
before the prefix comparison (`:244-245`), with `guardSourcePath` already standardised at `:227`. This is exactly the
WARN-1 repair requested by the M1 review (`m1-review-r1.md` §8) and by task M2 item (1).

| Check | Result | Evidence |
|---|---|---|
| Green in the reviewed worktree | guard `Executed 8 tests, with 0 failures`; G2 rc 0; G4 336/336 rc 0 | `raw/g2.log`, `raw/g4.log` |
| Green in a **fresh `/tmp` copy** (copy created by `rsync`, guard sha identical `3be0d7dd…`, copy realpath `/private/tmp/int014-m2-review/tree` — i.e. the canonicalisation case) | `Executed 8 tests, with 0 failures`, rc 0 | `controls/guard-baseline-copy.log`, `controls/C0-baseline-guard.log` |
| The copy genuinely exercises canonicalisation, and the fix is load-bearing | reverting the two-line fix in the same copy (pre-M2 function: candidate not standardised) turns the **unmutated** copy **red** at the T-008 identity assertion: `…/PasteboardInvariantTests.swift:969: error: … XCTAssertEqual failed: ("nil") is not equal to ("Optional("Tests/EchoTests/PasteboardInvariantTests.swift")") - the guard audits the checkout it was compiled from`, `Executed 8 tests, with 1 failure` — the exact M1 WARN-1 signature | `controls/C1-warn1-revert-guard.log` |
| Exemption still **narrow** (hardcoding a *different* test file's name must go red) | hardcoding `Tests/EchoTests/MainPageViewTests.swift` as the exempt file → **red**: T-005 `:807` identity assertion fails and the guard file's own literals are no longer exempt, so family-A/B violations flood in (`Executed 8 tests, with 42 failures`) | `controls/C3-hardcoded-other-name-guard.log` |
| Disclosed **SR3-006** residual ("own name hardcoded" survives) | hardcoding the guard's **own** name instead of deriving it from `#filePath` stays **green** (`Executed 8 tests, with 0 failures`): `#filePath` is used by construction but "never by a hardcoded name" is not itself machine-enforced. **Verified, recorded here and in `devlogs.md`; pre-approved by the handoff (`spec-approved.json` `residual_warn_nits` SR3-006, disposition "reviewer verifies by mutation and records the corrected control")** | `controls/C2-hardcoded-own-name-guard.log` |
| NIT-1 (dead `missingRequiredSite` case) fixed without weakening | `missingAllowedSites(in:allowedSites:)` at guard `:435-441` constructs the case; T-001 asserts no absent allowed site (`:634-635`); T-006 asserts an absent AS-1 yields exactly one `missingRequiredSite` with message `Sources/superwhisper/AppDelegate.swift:0 token=AS-1 kind=missingRequiredSite` (`:821-827`); T-001 also keeps the direct `productPaths.contains(site.path)` assertion (`:588`) | guard source lines cited; G2 green |
| NIT-4 (floors not literal-pinned) fixed | `XCTAssertEqual(PasteboardAudit.minimumProductSourceFiles, 22…)`, `(minimumTestSourceFiles, 27…)`, and both `Scope.*.minimumFileCount` pins at guard `:757-760`; G3 shows the constants at `:154-155` | `raw/g3.log` |
| NIT-2/NIT-3 did not weaken anything | the entire M2 guard diff is the 4 hunks above (`git diff HEAD -- Tests/EchoTests/PasteboardInvariantTests.swift`: +29/−2 lines); **no assertion was removed, relaxed or skipped**; no `XCTSkip`/`XCTExpectFailure`; imports still only `Foundation`+`XCTest`; no `catch` | `git diff HEAD` (reviewer), `raw/g3.log` |

## 4. Reviewer-owned G5 audit (run by the reviewer, over the M2 tree)

Block executed verbatim from §12 G5 with the preamble (`raw/g5.log`); whole block rc **0**.

- Command 1 — family-A product files: **exactly 2**, `Sources/superwhisper/AppDelegate.swift Sources/superwhisper/MainPageRuntime.swift`; total occurrences **5**.
- Command 2 — complete per-file maps: `AppDelegate.swift` → `NSPasteboard=1 string(forType:=1 `; `MainPageRuntime.swift` → `NSPasteboard=1 clearContents(=1 setString(=1 ` (every other family-A token 0 in both files).
- Command 3 — family B: zero in `Sources/superwhisper`; in `Tests/EchoTests` the only matching file is the exempt guard suite (`grep -rlE "$PAT_B" Tests/EchoTests` == `$EXEMPT`), and filtering the exempt file leaves nothing.
- Command 4 — family C: no `sendAction(`/`NSApp.sendAction`/`perform(#selector(NSText.` in the product; no `NSSelectorFromString("paste:|copy:|cut:|selectAll:`; `NSText.` appears only in `UI/EchoMainMenu.swift` (**4**) and `NSSelectorFromString(` only there (**2**).
- Command 5 — family A in the test target: only the exempt guard file; filtered stream empty.
- Command 6 — disclosure measurement: `scripts: none`; exactly one `ios/` line `ios/Echo/ContentView.swift:69` (the disclosed out-of-scope legacy prototype, RX-2).

This is independent of the XCTest guard (different code and different constants), so L1/L2 in the spec's defence-in-depth
table are both green. The G5 evidence cell in the evidence document was then completed from these results (§6).

## 5. Independent negative controls (non-vacuity) — all in a `/tmp` COPY, never the reviewed worktree

Tree: `/tmp/int014-m2-review/tree` (realpath `/private/tmp/int014-m2-review/tree`), an `rsync` copy of the reviewed
worktree minus `.git`/`logs`; guard sha `3be0d7dd…` identical to the worktree's. Each control: mutate → run
`swift test --filter EchoTests.PasteboardInvariantTests` → run the §12 G5 grep block in the copy → restore → verify the
file hash. Harness: `review-m2/controls/controls.py`, `controls2.py`; logs: `review-m2/controls/*.log`.

| # | Mutation in the copy | Guard | G5 (independent) | Expected | Evidence |
|---|---|---|---|---|---|
| C0 | none (positive control) | **green** 8/8 | green | green/green | `C0-baseline-*.log` |
| C1 | revert the M2 canonicalisation fix | **red** — T-008 `:969` identity (`nil` ≠ expected), 1 failure | green | red/green | `C1-warn1-revert-*.log` |
| C2 | hardcode the guard's own name (SR3-006) | **green** 8/8 | green | green/green | `C2-hardcoded-own-name-*.log` |
| C3 | hardcode a *different* test file's name | **red** — T-005 `:807` identity, 42 failures | green | red/green | `C3-hardcoded-other-name-*.log` |
| C4 | `NSPasteboard.general` in a non-allowed product file (`UI/HistoryPageView.swift`, compilable form) | **red** — T-002 forbidden token + T-001 matcher, 3 failures | **red** (`grep -rlE` count 3 files) | red/red | `C4b-product-site-compilable-*.log` |
| C5 | family-B token (`maskCommand`) in a non-exempt test file (`AppConfigTests.swift`, compilable form) | **red** — T-003 `:703`/`:709` + T-008 `:956/:963`, 5 failures | **red** | red/red | `C5b-family-b-test-compilable-*.log` |
| C6 | Services read removed/neutered in `AppDelegate.swift` | **red** — AS-1 accounting/count mismatch + containment, 2 failures | **red** (AS-1 map no longer `NSPasteboard=1 string(forType:=1`) | red/red | `C6-services-read-removed-*.log` |
| C7 | real call hidden **inside the guard file** (`import AppKit` + `NSPasteboard.general.changeCount` as code, never invoked) | **red** — T-008 `:977` imports, `:979` AppKit named as code, `:984` family token at line 580, 4 failures | green (G5 does not audit guard internals; T-008/G3 do) | red/green | `C7-guard-real-call-*.log` |
| C8 | genuine regression of the original defect: `clearContents(` re-added to the **dictation module** as a never-called clipboard fallback (`DictationController.swift`) | **red** — T-001 accounting + T-002 forbidden token, 3 failures | **red** (`grep -rlE` count 3 files, total family-A 7) | red/red | `C8-dictation-clipboard-regression-*.log` |
| C9 | delete the guard suite file | **red** via G3 (`grep: … No such file or directory`) and **red** via G5 exact-file equality (`""` ≠ `$EXEMPT`) | red | red/red | `C9-guard-deleted-g{3,5}.log` |
| P1 | drop one token (`changeCount`) from family A (SR3-003 probe) | **red** — T-001 `:582/:583` `23 != 24`, 2 failures | (n/a) | red | `P1-token-table-dropped.log` |
| P2 | quote-pair masking in a guard comment spanning a real-call-shaped line (SR3-005 probe) | **green** 8/8 | **green** | *(bound probe — expected green)* | `P2-quote-masking*.log` |

Every documented violation kind was exercised end-to-end: new product site (`forbiddenToken`), removed preserved site
(`countMismatch`/`missingRequiredContext`), family-B vector in a non-exempt test file, real call inside the guard (no-call
rule), and a genuine regression of the original clipboard-defect path. **The reviewed worktree was never mutated**; all
copies were restored to the recorded sha and the copy was deleted at close (§12).

**P2 finding (bound, pre-disclosed).** A comment-borne double-quote pair can mask following code from both T-008's
`codeWithoutStringLiterals` and G3's `perl` strip, so the absolute claim "a real pasteboard call … therefore fails
T-008/G3" in spec §2.3(N) is **not** absolute against deliberate self-tampering. This is exactly SR3-005 (carried
`WARN`, disposition: "the claim is too strong; reviewer must not accept an absolute claim"). The implemented guard
contains **no** comment quoting a double quote today (`grep -nE '^[[:space:]]*//.*"'` on the guard = 0 matches), so the
bound is adversarial-tamper-only; ASM-L3/ASM-L4 in the evidence document disclose the textual-analysis limit. Recorded,
not a build defect and not fixable within the approved contract without a spec change.

## 6. Evidence document verification and reviewer-owned cells

File `docs/evidence/INT-014/clipboard-audit.md`. Pristine (builder) sha `1ee8c6c1…` = the sha in the task brief; the
pristine bytes were preserved in the `/tmp` copy taken before any edit, so the change set is provable.

| Check | Result |
|---|---|
| Shape before completion | 159 lines; **10** `\| G<n>` rows; **10** rows exist; rows ending `\| 0 \|` = **8** (G5 and G8 were `reviewer-owned`); **2** `\| AS-` rows; family-A accounting present; RX-1/2/3 present; `E-001` present; `MV-003` and `NOT RUN` present; **0** placeholder rows — i.e. the builder's "11 of 12 checks green, 8/10 rc rows" diagnostic reproduced exactly (`raw/g8.log` pre-run rc 1) |
| Cells the reviewer filled | **only** the G5 row's `observed` + `rc` (rc `0`, with the run's per-command results and the `scripts: none` + one `ios/` line recorded) and the G8 row's `observed` + `rc` (rc `0`, after re-running G8) |
| Only those cells changed | `diff -u` pristine-vs-current = exactly **2 changed lines** (G5 row, G8 row); 4 +/- lines total; file still **159 lines**; every other row, disclosure and claim untouched |
| G8 re-run after completion | `raw/g8-final.log`: rc **0**; 10 gate rows, 10 ending `\| 0 \|`, 2 AS rows, family-A accounting, RX-1/2/3, `E-001`, `MV-003`, `NOT RUN`, no placeholder |
| Canonical `AS-1`/`AS-2` accounting rows | each row lists all **24** family-A tokens with explicit zeros (counted programmatically); AS-1 `NSPasteboard=1 string(forType:=1`, AS-2 `NSPasteboard=1 clearContents(=1 setString(=1` — matches G5 and the product source |
| Site line numbers | AS-1 span 119–124 with `NSPasteboard` on the declaration line `AppDelegate.swift:119` and the read at `:121`; AS-2 `copyTextToPasteboard` declaration `MainPageRuntime.swift:63`, call `:364`, closure label `:522`, tokens `:523/:524/:525`, span 522–526 — **all verified in the source** |
| Family-C allowances | `EchoMainMenu.swift:81,86` (`undo:`/`redo:`) and `:92,97,102,107` (cut/copy/paste/selectAll) — verified |
| Falsifiable claims checked against raw results | G0/G1/G2/G3/G4/G6/G7/G9 rows reproduce (timings differ only by run variance: G1 0.14s→0.17s, G2 1.758s→1.611s, G4 10.260s→8.694s); §4 T-009 counts reproduce exactly (5/20/21/17/4/20/11); §5 MV-006 table = the 11 real mentions in the four docs, all current-state-consistent (0 violations); §6 residuals and §7 escalations match the spec §8/§12; §8 `MV-003/004/005` **NOT RUN** disclosure present and accurate |
| Claims that could **not** be reproduced | none of consequence; see NIT-1/NIT-2 for two wording imprecisions |

## 7. Preservation results

- **Full suite (G4):** `Executed 336 tests, with 0 failures`; `swift test list` = **336**; rc 0 (`raw/g4.log`).
- **Baseline method names:** 328 at `8bad157`, all still present and unchanged; the only new methods are the 8 guard
  methods; the only test-tree change is the added guard file (`git diff --name-status 8bad157 -- Tests/EchoTests`).
- **T-009 preservation re-runs** (spec §10.1 commands, `ECHO_TEST_ROOT="$TR/preserve"`, `raw/t009-summary.log`,
  `build/t009-<suite>.log`), every run rc **0** with a nonzero executed count and 0 failures:

| Suite | Executed | rc |
|---|---|---|
| `EchoTests.TextPasterTests` | **5** | 0 |
| `EchoTests.MainPageRuntimeTests` | **20** | 0 |
| `EchoTests.MainPageIntegrationTests` | **21** | 0 |
| `EchoTests.TranscriptionHistoryStoreTests` | **17** | 0 |
| `EchoTests.EchoMainMenuTests` | **4** | 0 |
| `EchoTests.MainPageViewTests` | **20** | 0 |
| `EchoTests.WindowLifecycleTests` | **11** | 0 |

- **No existing test file edited:** confirmed above; `catch` count still 7; no product-source edit.

## 8. Offline manual-verification checks (MV)

| MV | Result | Evidence |
|---|---|---|
| **MV-001** guard green **and** non-vacuous with a narrow exemption | **PASS (offline)**: G2 rc 0 with 8/8; G3 rc 0 — 8 `func test`, no `XCTSkip`/`XCTExpectFailure`, `#filePath` self-exemption shown, raw `import AppKit` absent, token literals present, literal-stripped stream free of family tokens, floors and both allowed-site contexts in code; T-006/T-007 matcher fixtures executed in the 8 (visible in `raw/g2.log`); C7 shows a real call in the guard turns it red | `raw/g2.log`, `raw/g3.log` |
| **MV-002** baseline suite green | **PASS (offline)**: G4 rc 0, 336/336, ≥ 328+8, discovered == executed | `raw/g4.log` |
| **MV-006** documentation review | **PASS (offline)**: G6 rc 0 plus a full read-through of **all 11** `clipboard`/`pasteboard` mentions — `README.md:15,24,34`, `AGENTS.md:154,155,162,165`, `docs/SETUP.md:25,41,447`, `docs/troubleshooting-permissions.md:37` — each read in context; **0 `VIOLATION`**; `docs/troubleshooting-permissions.md:37` is a correct negated sentence | reviewer read of the four docs; evidence doc §5 |
| **MV-007** disclosed boundaries re-checked | **PASS (offline)**: `ios/**` unchanged vs base and not a SwiftPM target (G5's one-line disclosure); `docs/RESEARCH_superwhisper_echo.md` unchanged and disclosed as historical (RX-1; its lines 12/39/88 do describe the pre-INT-018 clipboard-first cascade); `scripts/**` unchanged and `scripts: none` | `git diff 8bad157 --name-only -- ios scripts docs/RESEARCH_superwhisper_echo.md` = empty; `raw/g5.log` |
| **MV-003 / MV-004 / MV-005** | **NOT RUN** — require running/installing the app, TCC grants and a live provider; **not authorized** for this run. No offline claim is made for OS/live behaviour | evidence doc §8; this review does not claim them |

## 9. Use-case mapping (UC-001 … UC-012) — offline coverage only, no manual claim

| UC | Offline evidence the spec claims | Verified? | Manual-only residual |
|---|---|---|---|
| UC-001 | T-002 (product family-A zero outside allowed sites) + existing dictation no-pasteboard assertions (`MainPageRuntimeTests:364`, `MainPageIntegrationTests:607,664,683`) | **yes** — tests exist and pass; T-002 passes | MV-003 |
| UC-002 | existing insertion-unavailable tests (`DictationControllerBehaviorTests`, `MainPageIntegrationTests:567-568`, `MainPageRuntimeTests:385`, `DictationFeedbackTests`) | **yes** — present and green in the 336 | MV-003 |
| UC-003 | T-001 (AS-2 is the single write seam, containment) + injected sink test `MainPageRuntimeTests:753` + copy tests | **yes** — source line confirmed; tests green | MV-003 |
| UC-004 | copy tests: one write per request, exact text, id resolution (`MainPageIntegrationTests:756,764`, `MainPageRuntimeTests:395-441`) | **yes** | MV-003 |
| UC-005 | T-004 (`NSText.` ×4 / `NSSelectorFromString(` ×2 only in the menu) + `EchoMainMenuTests` (4 tests) | **yes** — G5 command 4 and T-004 pass | MV-004 (physical AppKit behaviour is not claimed offline, as §9.1 states) |
| UC-006 | T-001 (AS-1 accounting + containment) | **yes** | MV-005 |
| UC-007 | T-002/T-003 + T-006 (planted site incl. split syntax and `setData(`) | **yes** — code read; C4/C4b/C5b red | — |
| UC-008 | T-001 + T-006 (count mismatch, missing context, comment-beside-no-op) | **yes** — C6/C8 red | — |
| UC-009 | T-005 (fail-closed discovery both scopes, floor, unreadable UTF-8) | **yes** — tests present and green | — |
| UC-010 | existing copy-failure and vanished-entry tests (`MainPageRuntimeTests:414-441` sends a `.historyCopyRequested` for an entry no longer projected → `copyFailed`; `MainPageIntegrationTests:768-772`) | **yes** | — |
| UC-011 | G7 (diff scope), G6 (docs), G9 (authority) | **yes** — §1/§2 | MV-006 |
| UC-012 | T-008 (exemption narrowness, no AppKit, no family token as code) + G3 | **yes** — C7 red; P2 records the adversarial bound | — |

No `T-*` row claims a use case its method does not execute, and the manual-only checks (MV-003/004/005) are not claimed
offline — §9.1's honesty note is accurate.

## 10. Residual disposition (pre-approved; verified here, recorded with impact/owner)

| Residual | Verified in this review | Impact | Owner / disposition |
|---|---|---|---|
| **SR3-001** G3 raw `import AppKit` grep vs T-008's natural implementation | no conflict in the build: the guard has no raw `import AppKit` (G3 green) and T-008 strips literals before checking imports (C7 red both for imports and AppKit-as-code) | none | resolved |
| **SR3-002** G5 needs `$TR` to exist | reviewer ran G5 after the preamble/G2 created `$TR`; block rc 0 | procedural only | resolved for this run |
| **SR3-003** token tables silently weakenable | P1: dropping one token from `familyA` turns T-001 red (`23 != 24`); complete 24-token map asserted per site | none | resolved (T-001 is the control) |
| **SR3-004** G7 protected list omits `Tests/` | reviewer additionally verified `git diff 8bad157 -- Tests/EchoTests` = only the added guard file, 328 method names identical, T-009 7/7 green | none | resolved |
| **SR3-005** unmatched-quote masking bound | P2: a comment-borne quote **pair** masks a code line from both T-008 and G3 → the §2.3(N) absolute claim is too strong; the shipped guard has no comment-borne quote today | adversarial self-tampering only; no false pass on the current tree | disclosed bound (ASM-L3/ASM-L4); accepted with the approved spec — a hardening (comment-first tokenisation) would be a new spec/SD revision, not an M2 fix |
| **SR3-006** "never a hardcoded name" not machine-enforced | C2: hardcoding the own name stays green; C3: hardcoding a different name goes red | only a guard-author tampering path; any such edit is a visible tracked diff | recorded (devlogs + this review); pre-approved disposition |
| **SR3-007** symlinked in-scope dirs | `find Sources/superwhisper Tests/EchoTests -type l` = **0**; `enumerate` uses the Foundation enumerator, documented in ASM-L2 | none today | disclosed |
| **RX-1** historical research doc | `docs/RESEARCH_superwhisper_echo.md` unchanged; lines 12/39/88 do describe the old clipboard-first cascade; disclosed in evidence doc §6 and devlogs | documentation staleness only | disclosed, not fixed (SD-009) |
| **RX-2** `ios/` out of scope | unchanged vs base; its single `UIPasteboard` write is an explicit user Copy at `ios/Echo/ContentView.swift:69`; one-line G5 disclosure | none (no iOS change authorized) | disclosed (SD-008) |
| **RX-3** `.hai/project.json` observed-IR staleness | unchanged by this run; evidence doc §6 records it | stale metadata only | disclosed |
| **ASM-L2/L3/L4** | `#filePath`-derived tree resolution now canonicalisation-safe (§3); textual analysis is not an anti-obfuscation defence (P2); only enumerated token families are matched | disclosed analytical limits | disclosed in evidence doc §6 |
| **E-001/E-002/E-003** | still unresolved, human-owned; no `.hai` write, no GitHub mutation, no release/install/TCC/live action in this run | none on the build | escalations preserved (§8 of the evidence doc, spec §8) |

`SR3-008`…`SR3-011` (NITs) were verified in the M1 review as implemented/resolved and are unaffected by M2: the T-005
allowed-site wording follows §4.2/§4.5(1); family C is product-only (`exemptFamilyScans = ["A","B"]`); full
repo-relative paths are used; and the "one added AGENTS.md line" is `1 0` in the cumulative diff plus G6's exactly-one
name count.

## 11. `devlogs.md` verification (entry "Phase: INT-014 clipboard-free dictation — spec loop, M1/M2 build loop and evidence package")

- Spec rounds/verdicts: r1 **FAIL**, r2 **FAIL**, r3 **PASS** — correct (preserved reviews' headers `# VERDICT: FAIL/FAIL/PASS`);
  r2's "1 SPEC_BLOCKER + 5 WARN + 3 NIT" and r3's "0 blocker, 7 WARN, 4 NIT" match the finding headers
  (SR2-001 + SR2-002…006 + SR2-007…009; SR3-001…007 + SR3-008…011). **NIT-3:** r1's "11 WARN" is one too many — the
  preserved r1 review has **16** findings (SR1-001…SR1-016) = 1 `SPEC_BLOCKER` + **10** `WARN` + 5 `NIT`; the entry
  repeats the orchestrator handoff's number.
- M1/M2 scope: guard suite 8 methods, 22/27 floors, AGENTS.md one line, M2 repairs (the WARN-1 path fix and NIT-1/NIT-4) — accurate (verified in code
  and diff).
- Gate results: the M2 entry's G0–G4/G6/G7/G9 rc 0, 336/336 and the T-009 per-suite counts **reproduce exactly**
  (5/20/21/17/4/20/11); "G5 is reviewer-run … no builder rc is claimed for them" was accurate at builder time and the
  evidence document's G5/G8 rows now carry this reviewer's rc 0.
- WARN-1 fix and evidence locations: accurate (verified by mutation, §3).
- Residuals: SR3-006 own-name green / different-name red is stated and accurate; ASM-L3/L4, RX-1/2/3, E-001…E-003 all
  stated as unresolved/disclosed.
- No release/install/TCC/live claim, no shipped-build claim, no INT-014 lifecycle-closure claim, no GitHub mutation claim:
  the entry states the opposite ("no `.hai` edit, no GitHub mutation and no release/install/TCC/live-provider action was
  performed"; "remain **unresolved human escalations**"). **No overstatement found.**
- The entry also correctly says the M2 reviewer completes the G5/G8 rows; the cells were completed exactly so.

## 12. Findings

**NIT-1 — evidence doc §1 imprecise file count.** `docs/evidence/INT-014/clipboard-audit.md:21` says the test-target
scan is "27 Swift files"; the audited scope now contains **28** `.swift` files (27 baseline + the guard), of which 27 are
non-exempt. The number matches the base count and the discovery floor, but the sentence reads as the scope size. Cosmetic;
suggest "28 Swift files (27 outside the exempt guard)" at the next edit. Not a gate or claim error (the guard's floor is
`≥27` and G5/T-008 scan the real 28).

**NIT-2 — §3 "Gate-row completion" paragraph is now stale.** `docs/evidence/INT-014/clipboard-audit.md:77-80` states that
G5's `rc` and G8's `rc`/observed "are completed by the independent reviewer"; after this review completed them the
paragraph remains true in the past tense but reads as if they were still pending. It is **not** altered here (reviewer
instruction: only the two cells), so it is recorded for the builder/orchestrator to tidy if the document is touched again.

**NIT-3 — devlogs r1 finding count.** See §11: "r1 FAIL: 1 SPEC_BLOCKER + 11 WARN + 5 NIT" should be **10 WARN**
(16 findings total); the error is inherited from `spec-approved.json`'s `reviewer_pass_evidence`. Verdicts and all other
numbers are correct.

**NIT-4 — pre-existing baseline test names contradict R-001/R-006.** `Tests/EchoTests/TextPasterTests.swift:6` and `:33`
are named `testGivenNoPostEventAccessWhenPastingThenReportsClipboardOnly` and
`testFailedUnicodeUsesCommandVAfterCopying`, while their bodies assert the clipboard-free behaviour (`.notInserted(...)`,
"the copy/Cmd+V clipboard dependencies no longer exist"). These names are misleading to a future reader, but they are
**baseline tests from the merged INT-018 run**: renaming them is forbidden by this spec (§10.2 preservation ledger), and
this run correctly did not touch the file. Recorded for a future cleanup, out of scope here.

No `CODE_BLOCKER`, no `SPEC_CHANGE_REQUESTED`, no `HAI_CHANGE_REQUESTED`, no new `WARN`.

## 13. Cleanup and state preservation

- **Reviewed worktree never used for mutation.** Every negative control/mutation ran in `/tmp/int014-m2-review/tree`;
  each mutation was reverted and the guard file's sha re-verified (`3be0d7dd…`).
- **Temporary copies removed at close:** `/tmp/int014-m2-review` (and its `/private/tmp` view), `/tmp/int014-rev-m2`
  (Foundation canonicalisation probe). Not mine and left untouched: `/private/tmp/int014-gate-check`,
  `/private/tmp/int014-r3-check*` (earlier spec-writer/spec-reviewer harness trees; they are pre-existing residues of
  this run's earlier phases, reported for the orchestrator).
- **Raw evidence kept (git-ignored)** under `logs/hai-build-loop/INT-014/review-m2/`: `raw/` (preamble, gate scripts,
  g0–g9 logs, g8 pre/post, T-009 summary, method-name lists), `controls/` (control harness + every control log +
  summaries), `builder-claims/` (snapshot of the builder's `build/` and `build-m2/` logs, taken before my runs reused
  the same `$TR` paths).
- **Files changed by this reviewer:** only `docs/evidence/INT-014/clipboard-audit.md`'s G5 and G8 `observed`/`rc` cells
  (2 lines; pristine sha `1ee8c6c1…` → reviewed sha `6d4b9476…`). No other tracked or untracked file was created or
  modified in the worktree. No commit, no push, no tag, no `.hai`/GitHub/release/install/TCC/live action.
- **Final worktree state:** `git status --short` = `M Tests/EchoTests/PasteboardInvariantTests.swift`, `M devlogs.md`,
  `?? docs/evidence/INT-014/clipboard-audit.md`; HEAD `bd47af8` (unchanged); `.hai/state.yaml` sha `02aacad0…1581`
  (unchanged); spec sha `777a9ae4…` and `docs/evidence/INT-014/spec-approved.json` sha `2eed5fcb…` (unchanged);
  `AGENTS.md` sha `29e5c451…` (unchanged); guard sha `3be0d7dd…`; `devlogs.md` sha `9c344da6…`; evidence doc sha
  `6d4b9476…`.
- The M1 review's `WARN-1` is **closed** by this review (green in worktree and canonicalised copy, red when reverted,
  exemption still narrow); nothing from M1 remains open except the recorded SR3-005/SR3-006 bounds.

## 14. Raw evidence index (reviewer-owned, git-ignored)

`logs/hai-build-loop/INT-014/review-m2/raw/`: `preamble.sh`, `gates.sh`, `rcs.txt`, `g0.log`…`g9.log`, `g8-final.log`,
`t009.sh`, `t009-summary.log`, `methods-base.txt`, `methods-now.txt`, `run-g1g2.sh`.
`logs/hai-build-loop/INT-014/review-m2/controls/`: `controls.py`, `controls2.py`, `summary.txt`,
`summary-corrected.txt`, `guard-baseline-copy.log`, `C0…C9`/`P1`/`P2` logs.
`logs/hai-build-loop/INT-014/review-m2/builder-claims/`: snapshot of the builder's `build/` and `build-m2/` logs.
Wild logs from the verified gates themselves: `logs/hai-build-loop/INT-014/build/{guard,full}.log`,
`logs/hai-build-loop/INT-014/build/t009-<suite>.log`, `logs/hai-build-loop/INT-014/build/{familyA,familyB}-tests.txt`,
`guard-code.txt`.
