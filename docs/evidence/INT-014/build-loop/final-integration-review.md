# INT-014 — final integrated independent BUILD_REVIEW

- **Role:** final integrated independent `BUILD_REVIEWER` for the whole HAI run. I did not write the spec, the code,
  the evidence documents or the earlier reviews. Every accepted claim below was produced by me reading a file or
  running a command; builder/reviewer reports were read only as *claims* and then re-derived.
- **Skill contract:** `hai-build-loop` (BUILD_REVIEWER + reviewer-owned integration runner) and `hai-spec-loop`
  (authority model). Repository rules read from the worktree `AGENTS.md` before any command.
- **Workspace (verified before and after, `worktree.py verify`):**
  `source_root=/Users/rawhad/1_Projects/personal_projects/superwhisper`,
  `worktree_root=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-014-clipboard-free-dictation`,
  `branch=hai/INT-014-clipboard-free-dictation`, `base_commit=8bad157739290616465261d392de7fe1f9598d83`;
  `source_changes: []` both times (raw: `final-review/raw/out_G0.log`, re-verify at close).
- **Session:** `session-c11badf8-8348-41a2-9581-a3e6c5c96d42`; prior provenance `session-645abfef-68cf-4f65-add9-94e8bf865b27`.
- **Commits:** base `8bad157` (merge INT-018), accepted spec `26ba81c`, M1 `bd47af8`; M2 deltas
  uncommitted on top (`M` guard, `M` devlogs, `M` spec-approved.json, `??` clipboard-audit.md).
- **Artifacts under review (hashes recomputed by me):** spec draft 3
  `777a9ae4667e6b83e4e090f03c8fe28e38e24671a483ad5bd4f07501bc9f0a8c` / 1190 lines;
  guard `3be0d7ddd38673f5a284c8e8ba0be6f18a39bad99ae8afdd78619b60be95248a` / 983 lines / 8 methods;
  `AGENTS.md` `29e5c45114e9d3663951c4c31b574301d8455a519340a165be23205e1af70c4d` (`+1/−0` line);
  evidence doc `eac73ac3062a9f8db63b36c2d73e55659789fb8f71614a5e7f8b15ceafdf57c2` / 160 lines;
  `devlogs.md` `f1088ea2a96b86be8eeee26d18f5e9ff5cabf97a17e29acc6bc95646dfe19221`;
  `.hai/state.yaml` `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581` / `captured_through: seq-1482`.
- **My raw evidence:** `logs/hai-build-loop/INT-014/final-review/raw/` (extracted §12 scripts, per-gate outputs and
  rcs, T-009 logs and summary, method-name lists, diff/scope lists, six independent mutation-control transcripts,
  pre-run snapshots of the builder/M2-reviewer logs, cleanup record). All under the git-ignored `logs/`.

---

# VERDICT: **PASS**

No `CODE_BLOCKER`, no `SPEC_CHANGE_REQUESTED`, no `HAI_CHANGE_REQUESTED`, no `WARN`. The integrated deliverable is
sound: the guard is a genuine, non-vacuous enforcement of the approved invariant; all ten done gates G0–G9 pass when I
re-executed the §12 blocks verbatim from the spec's own text with its preamble; the 328 baseline test methods are
untouched and 336/336 run green; the authority snapshot is unchanged; the run stayed out of `.hai`, GitHub,
release/install/TCC and live services; and the evidence documents agree with my runs except for five documentation
fidelity `NIT`s (no code, gate, authority or claim impact) listed in §12.

| Category | Count | IDs |
|---|---|---|
| `CODE_BLOCKER` | 0 | — |
| `SPEC_CHANGE_REQUESTED` | 0 | — |
| `HAI_CHANGE_REQUESTED` | 0 | — |
| `WARN` | 0 | — |
| `NIT` (new, documentation/evidence fidelity only) | 5 | NIT-1 README r1 count 11 vs 10; NIT-2 README r2 "12 fixed" vs 13; NIT-3 `spec-approved.json` MV-003/MV-006 fields mis-split; NIT-4 evidence-doc G7 working-tree list omits the later orchestrator `spec-approved.json` edit; NIT-5 devlogs "27 files" test-scope count |
| Earlier findings re-verified | — | M1 WARN-1 **closed**; M1 NIT-1/NIT-4 fixed, NIT-2/NIT-3 accepted; M2 NIT-1/NIT-2/NIT-3 fixed, NIT-4 disclosed-not-fixed |

---

## 1. Authority and workspace verification

| Check | Command | rc | Result |
|---|---|---|---|
| Worktree identity | `python3 …/worktree.py verify --worktree-root "$WT"` | 0 | matching four-field identity, `source_changes: []` (run at start and again at close) |
| State hash | `shasum -a 256 .hai/state.yaml` | 0 | `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581` — equals the approved hash |
| State validity | `cd <source>/.hai && npx tsx scripts/validate-state.ts <WT>/.hai/state.yaml` | 0 | `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions` |
| `.hai` untouched | `git diff 8bad157..HEAD -- .hai` and `git diff HEAD --name-only -- .hai` | 0 | 0 paths each; the worktree `.hai` is byte-identical to base (also `.hai/project.json` unchanged) |
| Source checkout untouched | `git -C <source> status --porcelain` | 0 | empty — the source checkout was never the implementation root |
| INT-014 lifecycle | `.hai/state.yaml:854-875` read directly | — | `lifecycle: active`; statement + `DEC-055`/`DEC-066`/`DEC-067`; evidence `H46`/`H51`; records match `docs/evidence/INT-014/spec-approved.json:11-23` |
| E-001/E-002/E-003 unresolved | `.hai/state.yaml` + evidence doc §7 + `gh` | 0 | INT-014 still `active`; no `.hai`/GitHub mutation; escalation text matches spec §8 |

No human-approved record was added, removed or edited: same SHA, same validator counts, zero `.hai` diff. The run made
no `.hai` write at all.

## 2. Spec and approval verification

- The canonical spec is **unmodified after approval**: recomputed SHA
  `777a9ae4…0a8c`, 1190 lines, equal to `spec-approved.json:27`, `README.md:30-31` and the r3 report's reviewed
  artifact; `git diff HEAD -- docs/clipboard-free-dictation-spec.md` is empty; the file entered history in `26ba81c`
  with that content. Its header still reads "AWAITING_INDEPENDENT_REVIEW" — correct, because approval is recorded
  externally by the r3 `PASS` + `spec-approved.json` (`README.md:28-34`), and editing the spec after the approving
  review would violate the freeze; the writer did not self-approve.
- Spec approval is real: `docs/evidence/INT-014/spec-reviews/spec-review-r3.md:35` `# VERDICT: PASS`;
  r1/r2 are preserved `FAIL` reports; the raw `logs/…/spec-review-r{1,2,3}.md` copies are byte-identical to the
  curated ones (SHA-256 `2378ea56…`, `dc691216…`, `7306da71…`; the r3 hash equals `spec-approved.json:440,454`).
- `spec-approved.json` is valid JSON and carries: 10 trace rows, 6 flows, 2 allowed sites, 8 automated tests,
  12 use cases, 7 manual checks (2 fields corrupted — NIT-3), 10 done gates, M1/M2 chunking, 4 soft assumptions,
  11 carried WARN/NITs (7 WARN + 4 NIT, matching r3's findings), 3 escalations, and the correct spec/state hashes,
  `captured_through` and validator line. `README.md` accurately records identity, hashes and the gate/MV counts except
  for two review-round count errors (NIT-1/NIT-2).
- **Trace reality (independently read in `.hai/state.yaml`, not from the spec's table):**

| R | Claimed authority | Verified record |
|---|---|---|
| R-001 | INT-014 statement, `DEC-055`; `DEC-066` (dictation read); SD-012 read scope; SD-008 product boundary | INT-014 block `:854-875`; `DEC-055` = "Transcript output must never silently overwrite the user's clipboard contents" (`:862-865`); `DEC-066` dictation-scoped "Remove every automatic clipboard interaction from dictation…" (`:866-871`); the read ban is honestly labelled an agent SD, not `.hai` authority |
| R-002 | `DEC-067`; INT-018 `DEC-069` | `:872-874`; `:912-916` ("only clipboard write") |
| R-003 | INT-003 `DEC-010` (`H1`) | `:550-552` "The OpenAI API key field accepts a pasted key"; `H1` `:1-6` exact quote |
| R-004 | INT-006 `DEC-023`; INT-010 `DEC-033` | `:625-628` Services menu item; `:762-766` gated Speak |
| R-005 | INT-014 project-scoped statement; `DEC-066` quoted as dictation-scoped | `:854-875`; scope honesty noted in §2.2 |
| R-006 | `DEC-055`, `DEC-066` | as above |
| R-007 | INT-018 `DEC-059/060/061/062/068/069`; `DEC-066/067`; contract SD-005/SD-014 for (v)/(vi) | `:887-916`; (v)/(vi) explicitly labelled agent-owned contract constraints, **not** human instructions — no fake trace |
| R-008 | INT-009 `DEC-029/030/035-041/043`; INT-010 `DEC-034` | `:690-749`; `:767-770` (design-process records `DEC-031/032/042` correctly excluded as non-behavioural) |
| R-009 | INT-013 `DEC-049/050/051` | `:822-834` |
| R-010 | INT-005 `DEC-020/021/022`; INT-014 `DEC-055/066` | `:604-616` |

All ten normative `R-*` trace to real human-approved records; the three clauses that are not `.hai` decisions are
labelled as preserved contract/agent decisions rather than borrowed authority. INT-014's `DEC-055`, `DEC-066`, `DEC-067`
are fully covered (`R-001`/`R-006`, `R-001`/`R-006`/`R-007`, `R-002`) with no contradiction to their wording or scope.
`ASM-*` remain soft (§7.1), `RES-*`/`OBS-*`/`ACT-*` are explicitly not authority, and §8's three escalations are
genuinely human-owned and unresolved.

## 3. Done gates G0–G9 — fresh, §12 blocks verbatim

Method: I extracted the §12 preamble and each gate's `bash` block **programmatically from the spec's own text**
(scripts kept at `final-review/raw/preamble.sh`, `G0.sh`…`G9.sh`) and ran each as `preamble + block` with `set -e`, so
the recorded `rc` is the block's own status. Raw outputs: `final-review/raw/out_G0.log`…`out_G9.log`,
`rcs.txt`. All pre-existing builder/reviewer logs in `$TR` were snapshotted first
(`final-review/raw/builder-build-before-final/`, `builder-build-m2-before-final/`).

| Gate | Command (as written in §12) | rc | Expected | Actual (my run) |
|---|---|---|---|---|
| G0 | `worktree.py verify`; `git rev-parse HEAD`; `git log -1`; `git status --short`; `shasum -a 256 .hai/state.yaml`; `npx tsx validate-state.ts` | **0** | identity + `source_changes: []`; accepted HEAD; sha `02aacad0…`; validator 15/64/7/17/7/8/4/53/1 | identity + `source_changes: []`; HEAD `bd47af8da8b8…`; status = 4 expected M2 lines (guard, devlogs, spec-approved correction, untracked audit doc); SHA `02aacad0…1581`; validator line identical |
| G1 | `cd "$WT" && swift build` | **0** | exit 0, final line recorded | `Build complete! (0.19s)` |
| G2 | `if ECHO_TEST_ROOT="$TR/guard" swift test --filter 'EchoTests.PasteboardInvariantTests' > "$TR/guard.log" …; test "$rc" = 0; parsed count = 8` | **0** | `swift test` own rc 0; `Executed 8 tests, with 0 failures`; parsed 8 | rc captured 0; `Test Suite 'PasteboardInvariantTests' passed`; `Executed 8 tests, with 0 failures (0 unexpected) in 1.602`; parsed count 8 (`build/guard.log`) |
| G3 | 8-method count; `absent` skip/failure markers; `#filePath`; `absent 'import AppKit'`; literal presence; `perl` literal strip then `absent` family A/B/C; floors/context grep | **0** | 8; absences pass; self-exemption shown; literals present; no family token after strip; floors + both contexts in code | 8 `func test`; 0 `XCTSkip`/`XCTExpectFailure`; `#filePath` at guard `:227,:573,:969,:970`; no raw `import AppKit`; `NSPasteboard`/`maskCommand` literals present; stripped stream clean; floors `:154-155` and both allowed-site contexts matched |
| G4 | full `swift test` with `if`-captured rc; `EXEC ≥ 336`; `swift test list` count == `EXEC` | **0** | rc 0; executed ≥ 336; discovered == executed | `Executed 336 tests, with 0 failures (0 unexpected) in 8.247`; `swift test list \| grep -c '/test'` = **336** |
| G5 | reviewer audit block, commands 1–6 | **0** | every `test`/`absent` 0; 5 family-A hits in exactly 2 files with exact maps; family B zero product / only exempt test file; family C only menu allowances; test-target family A only exempt; `scripts: none` + one `ios/` line | all assertions 0 (output is empty except disclosure lines); disclosure: `scripts: none` and exactly one line `ios/Echo/ContentView.swift:69: … UIPasteboard.general …` (`out_G5.log`) |
| G6 | six-phrase tripwire; suite-name count 1; "Clipboard convention" count 1 + line; evidence file exists | **0** | tripwire absent; suite named once; convention bullet once; evidence exists | tripwire `absent` green; suite ×1; convention ×1 at `AGENTS.md:154`; evidence file exists (`out_G6.log`) |
| G7 | status/diff/cached/untracked; protected-path `test -z`; new-spec existence; no added `catch`; catch-count sum | **0** | only allowed files; catch 7 | protected-path diff empty; no added `catch` (tracked or untracked); catch sum **7**; status/diff exactly the M2 deliverables + orchestrator correction (`out_G7.log`) |
| G8 | evidence-document shape checks (10 rows all `\| 0 \|`; 2 AS rows; family-A accounting; RX-1/2/3; E-001; MV-003 + NOT RUN; no placeholder) | **0** | exit 0 | silent success — every one of the seven checks passed (also re-read by me at `docs/evidence/INT-014/clipboard-audit.md:66-75,142-160`) |
| G9 | state sha; `.hai` diff count; `git log -3` | **0** | sha unchanged; 0 `.hai` diffs; no unauthorized commit | `02aacad0…1581`; `.hai` diffs 0; log `bd47af8` (M1), `26ba81c` (spec), `8bad157` (base); no push/tag |

Exit-code honesty was re-checked: G2/G4 capture `swift test`'s own status inside `if`; absence assertions use
`absent()` (pass only on grep rc 1); stripped greps run on temp files; every block runs under `set -e`.

## 4. Preservation (T-009 and the 328-method ledger)

- Baseline method names at `8bad157`: **328**; current tree: **336**; `comm -23` (baseline − now) = **empty** — no
  baseline method was renamed, deleted or dropped; `comm -13` = exactly the 8 guard methods
  (`final-review/raw/methods-base.txt`, `methods-now.txt`, `methods-removed.txt`, `methods-new.txt`).
- `git diff 8bad157 --name-status -- Tests/EchoTests` = only `A Tests/EchoTests/PasteboardInvariantTests.swift`.
  Per-file method counts for every baseline test file are identical to base (loop over `git show 8bad157:<file>`).
  Test files: 27 at base → 28 now (one added guard). `catch` count still 7; guard has 0 `do`/`catch`.
- T-009 re-runs, exact §10.1 commands with `ECHO_TEST_ROOT="$TR/preserve"` (all rc 0, 0 failures):

| Suite | Executed | rc |
|---|---|---|
| `TextPasterTests` | 5 | 0 |
| `MainPageRuntimeTests` | 20 | 0 |
| `MainPageIntegrationTests` | 21 | 0 |
| `TranscriptionHistoryStoreTests` | 17 | 0 |
| `EchoMainMenuTests` | 4 | 0 |
| `MainPageViewTests` | 20 | 0 |
| `WindowLifecycleTests` | 11 | 0 |

These reproduce `clipboard-audit.md:90-96` and `m2-review-r1.md:177-185` exactly.

## 5. Guard enforcement and non-vacuity (independent analysis + mutation)

**What the guard enforces.** `Tests/EchoTests/PasteboardInvariantTests.swift` is a source-text audit run by the
ordinary `swift test` (it is one of the 336 executed tests). It reads the tree the test binary was compiled from via
`TestPaths.worktreeRoot` (`#filePath`-derived) and:
- enumerates both scopes fail-closed (`enumerate`, `:448-478`): root/scope must exist, every `.swift` must be valid
  UTF-8, and each scope must meet its floor (22 product / 27 test, `:154-155`); a miss/短fall returns
  `.discoveryFailure`, never an empty pass;
- normalises whitespace (`normalize`, `:251-265`) so formatter-split calls cannot evade matching (`SD-013`);
- for the product: AS-1 (`AppDelegate.swift`) and AS-2 (`MainPageRuntime.swift`) each carry a **complete 24-token
  family-A map with explicit zeros** plus exact required occurrences, brace-matched containment and the opposite
  direction's forbidden tokens (`allowedSites` `:192-216`, engine `:372-409`); every other product file must be zero for
  all 24 tokens and all 6 family-B tokens (`:411-420`); family C is allowed only as the exact 4 `NSText.` + 2
  `NSSelectorFromString("undo:"/"redo:")` menu allowances (`dispatchViolations` `:422-433`);
- for the test target: families A and B must be zero in every file **except the one guard file**, identified from its
  own `#filePath` (`:227-236`), whose literal permission is bounded by the no-call rule: no `import AppKit` and no
  family-A/B/C token after string literals are removed (comments count as code) (`:485-516`, asserted `:940-981`);
- the eight methods are real assertions (not dead code): T-001 `:580`, T-002 `:642`, T-003 `:672`, T-004 `:719`,
  T-005 `:756`, T-006 `:818`, T-007 `:916`, T-008 `:940`. T-006 feeds the pure matcher positive/negative fixtures
  (planted literal, second `setString(`, `setData(`, formatter-split write and read, comment-beside-no-op,
  removed declaration, clean input); T-007 proves prose tolerance; T-005 proves fail-closed discovery; T-008 proves
  exemption narrowness and the no-call rule.
- I independently compared the guard's token tables with the spec's own §12 `PAT_A/PAT_B/PAT_C`: **24/24, 6/6, 5/5
  equal**, no missing/extra token. The guard uses only `Foundation`+`XCTest`; the only filesystem writes are T-005
  fixtures under `TestPaths.makeDirectory()` (run-owned root, `:544-550`, `:776`, `:797-800`); no `URLSession`,
  `ProcessInfo`, `Date()`, clock, sleep or user directory. `grep` confirms no comment-borne double quotes in the file, so
  the disclosed SR3-005 quote-masking bound is not active.

**Independent negative controls (all in a `/tmp` copy, `rsync` of the worktree, realpath `/private/tmp/…`; the reviewed
worktree was never mutated — every mutation was reverted and file hashes re-verified; each run recorded under
`final-review/raw/controls/`):**

| # | Mutation in the copy | Guard result | Independent G5 result | Outcome |
|---|---|---|---|---|
| C1 | re-add a `clearContents(`/`setString(` clipboard fallback to the **dictation module** (`DictationController.swift`) — the original defect class | **rc 1**, 4 failures; `DictationController.swift:532/533/534 token=NSPasteboard/clearContents(/setString( kind=forbiddenToken` | **rc 1** at command 1: `test 3 = 2` (3 files with family A vs 2) | red/red as required |
| C2 | new product `NSPasteboard.general.changeCount` site in `Sources/superwhisper/ClipboardProbe.swift` | **rc 1**, 3 failures; `ClipboardProbe.swift:5 token=NSPasteboard/changeCount kind=forbiddenToken` | **rc 1** at command 1: `test 3 = 2` | red/red |
| C3 | remove/neuter the preserved Services read in `AppDelegate.swift:121` | **rc 1**, 2 failures; AS-1 map mismatch + `AppDelegate.swift:0 token=string(forType: kind=countMismatch expected=1 observed=0` | **rc 1** at command 1: `test 4 = 5` (family-A occurrences) | red/red |
| C4 | family-B token (`// maskCommand`) in a non-exempt test file (`AppConfigTests.swift`) | **rc 1**, 5 failures incl. `AppConfigTests.swift:191 token=maskCommand kind=forbiddenToken` and "no test file other than the guard suite needs the exemption" | **rc 1**: the exempt-file filter exposes `Tests/EchoTests/AppConfigTests.swift:191` | red/red |
| C5 | revert the M2 path-canonicalisation fix (pre-M2 `repoRelativePath`) in the `/tmp` copy | **rc 1**, 1 failure at `:970`: `("nil") is not equal to ("Optional("Tests/EchoTests/PasteboardInvariantTests.swift")")` | rc 0 (G5 does not audit guard internals) | proves the WARN-1 fix is load-bearing; baseline copy (unmutated) was green 8/8 |
| C6 | hardcode a **different** test file as the exempt file (`MainPageViewTests.swift`) | **rc 1**, 42 failures (`T-005:807` identity + guard literals no longer exempt) | rc 0 | proves the exemption is narrow |
| C7 | hardcode the guard's **own** name (disclosed SR3-006 residual) | rc **0**, 8/8 green | rc 0 | confirms the disclosed residual honestly; guard restored to `3be0d7dd…` |

Baseline in the canonicalised `/tmp` copy: guard **green 8/8**, G5 **rc 0** with `scripts: none` + the one `ios/` line;
after all controls were reverted the baseline was green again. The mutation controls cover every documented violation
kind: new product site, removed preserved site, family-B vector in the test target, real call hidden in the guard, and
a genuine regression of the original clipboard-fallback defect.

## 6. Cumulative diff and hygiene

`git diff 8bad157 --numstat` (tracked + working tree) plus the one untracked evidence file:

| File | Δ | Verdict |
|---|---|---|
| `AGENTS.md` | `1 0` | allowed; exactly one nested line inside the retained "Clipboard convention" bullet naming the suite (sha `29e5c451…`) |
| `Tests/EchoTests/PasteboardInvariantTests.swift` | `983 0` | allowed; new guard (M1 `958` + M2 repair `+29/−2`) |
| `devlogs.md` | `9 0` | allowed; single phase entry |
| `docs/clipboard-free-dictation-spec.md` | `1190 0` | allowed; approved contract |
| `docs/evidence/INT-014/{README.md,spec-approved.json,spec-reviews/spec-review-r{1,2,3}.md}` | `50/557/437/394/562 0` | allowed; orchestrator approval evidence |
| `docs/evidence/INT-014/clipboard-audit.md` | untracked, 160 lines | allowed; audit evidence (builder/reviewer writes) |

- No `Sources/**`, `Package.swift`/`Package.resolved`, `ios/`, `scripts/`, `.hai/`, other-intent spec
  (`spec.md`, `docs/transcription-history-spec.md`, `docs/speak-with-echo-spec.md`) or `docs/RESEARCH…` change:
  protected-path `test -z` exits 0; the diff name list is exactly the table above.
- No baseline test edit: only the guard is added under `Tests/EchoTests`; 328 methods unchanged by name.
- No new dependency/target; `catch` count 7 and no added `do`/`catch` (G7 + my own grep); guard is catch-free.
- No secret material: pattern scan over every changed/new byte (`sk-…`, `AIza…`, private keys, api-key/password
  literals) = 0 matches. No stray build/DMG/app/fixture artifact in the tree (`git status -uall` = the four expected
  lines; `.build` and `logs/` are git-ignored).
- The only post-review tracked edit is `docs/evidence/INT-014/spec-approved.json` (`+1/−1`: r1 "11 WARN" → "**10
  WARN**"), which is the orchestrator-owned correction the brief allows; its content is now accurate against the
  preserved r1 review (see NIT-1 for the README counterpart).

## 7. Evidence-document reconciliation (`docs/evidence/INT-014/clipboard-audit.md`)

Every row was checked against my own runs and the source; a claim I could not reproduce is a finding.

| Evidence claim | My verification | Status |
|---|---|---|
| §1 scope: 22 product files; 28 test-target files (27 outside the exempt guard); floors ≥22/≥27; families A 24 / B 6 / C 5; 8-method suite; offline/read-only | `find` = 22 / 28; token tables 24/6/5 = spec; guard writes only under `TestPaths.root`; no clipboard/OS/network in guard | reproduced |
| §2 AS-1 row: `NSPasteboard=1`, `string(forType:=1`, zeros, span 119–124, no write token, authority R-004/DEC-023/DEC-033 | source `AppDelegate.swift:119-124`; 24-token map zeros verified by the guard/T-001 and my G5; authority IDs exist | reproduced |
| §2 AS-2 row: `NSPasteboard=1 clearContents(=1 setString(=1`, `copyTextToPasteboard` 3× at `:63,:364,:522`, strict span 522–526, no read token, authority R-002/DEC-067/DEC-069 | source `MainPageRuntime.swift:63,357-369,522-526`; all three forms counted; tokens only at 523–525 | reproduced |
| §2 family-C allowances `EchoMainMenu.swift:81,86,92,97,102,107`; test target zero outside exempt; `scripts: none`; one `ios/` line | source lines exact; G5 commands 4/5/6 green; disclosure output exactly as recorded | reproduced |
| §3 G0–G9 rows with commands/expected/observed/rc; G5/G8 completed by the M2 reviewer | I re-ran all ten blocks; rc 0 each; G5 output and G8 shape match; reviewer raw logs exist (`review-m2/raw/g5.log` content = `scripts: none` + the one `ios/` line; `g8-final.log` empty because G8 is silent on success) | reproduced (working-tree enumerations now slightly stale — NIT-4) |
| §3/§4 executed counts: guard 8/0, full 336/0, `swift test list` 336; T-009 5/20/21/17/4/20/11 | my runs: 8/0, 336/0, list 336, T-009 counts identical | reproduced (timings differ by run variance; the doc's quoted 1.758/10.260 are the builder's M2-run timings recorded in `m2-build.md:84-86`; substantive values match) |
| §4 328 baseline methods unchanged; independent M1 re-derivation | my own 328/336 name comparison: no dropped/renamed name, only 8 new | reproduced |
| §5 MV-006 read-through: 11 mentions at exact locations, 0 violations | my `grep -niE 'clipboard|pasteboard'` over the four docs returns exactly those 11 lines; all negated/historical/current-state; G6 tripwire green | reproduced |
| §6 RX-1 (research doc lines 12/39/88, unchanged), RX-2 (`ios/` unchanged, one explicit Copy), RX-3 (`project.json` lines 124/315/504, unchanged), ASM-L2/L3/L4, accepted NITs | all lines read; `git diff 8bad157` for research/ios/scripts/project.json = 0; ASM-L2 canonicalisation proven by C5/C7; L3/L4 disclosed limits | reproduced |
| §7 E-001/E-002/E-003 unresolved, no `.hai`/GitHub/release claim | `.hai` unchanged; issues #4/#8 untouched (see §11); no release/tag; text accurate | reproduced |
| §8 MV-003/MV-004/MV-005 **NOT RUN**, no offline claim | text says NOT RUN and why; no offline success is claimed for them anywhere; my review makes none | reproduced |

The only discrepancies are documentary: the G0/G7 rows' `git status --short` enumeration predates the later
orchestrator `spec-approved.json` correction (NIT-4), and the approval JSON's two MV fields are corrupted (NIT-3).

## 8. The three doc-NITs from the M2 PASS — present and accurate

1. **Test-target scope = 28 files:** `clipboard-audit.md:21-22` — "**28 Swift files** (27 outside the exempt guard
   suite, plus the guard itself); the discovery floor is ≥27 test files." Accurate: `find Tests/EchoTests -name
   '*.swift'` = 28; the guard floor is 27; G5/T-008 scan all 28.
2. **§3 "Gate-row completion" past tense:** `clipboard-audit.md:77-81` — "Both reviewer-owned cells above **were
   completed** by the independent M2 build review r1 … the reviewer ran the G5 audit … (rc 0 …) and filled the G5
   row, then re-ran G8 green (rc 0) after the G5/G8 cells were filled. Every row above now records a real executed
   run …". Accurate against the doc rows (all ten end `| 0 |`) and the M2 review's §4/§6.
3. **`devlogs.md` r1 count = 10 WARN:** `devlogs.md:449` — "r1 FAIL: 1 SPEC_BLOCKER + **10 WARN** + 5 NIT"; correct
   (preserved r1 review = `SR1-002…SR1-011` = 10 WARN + `SR1-012…SR1-016` = 5 NIT + `SR1-001` blocker).
4. **Pre-existing out-of-scope NIT-4 (baseline test names):** *not* "fixed" by renaming. `TextPasterTests.swift:6`
   (`…ThenReportsClipboardOnly`) and `:33` (`…UsesCommandVAfterCopying`) still carry the misleading baseline names while
   their bodies assert clipboard-free behavior; `git diff 8bad157 -- Tests` contains no edit to that file. It is
   disclosed in `logs/hai-build-loop/INT-014/m2-review-r1.md:278-283` (NIT-4) as a future-cleanup item. (It is not
   restated in the committed devlogs/evidence — acceptable review-level disclosure, no claim impact.)

## 9. `devlogs.md` verification

Entry `Phase: INT-014 clipboard-free dictation — spec loop, M1/M2 build loop and evidence package` (`:447-454`):
spec rounds/verdicts (r1 FAIL 1 blocker + 10 WARN + 5 NIT; r2 FAIL 1 blocker + 5 WARN + 3 NIT; r3 PASS 0 blocker,
7 WARN, 4 NIT) are all accurate against the preserved reviews; M1/M2 scope, the guard's 8 methods, the 22/28-file
audit, the one AGENTS line, the WARN-1 repair, NIT-1/NIT-4 fixes and NIT-2/NIT-3 acceptance are accurate against the
code; the M2 gate results and T-009 counts reproduce exactly; evidence locations are correct; residuals (SR3-006,
ASM-L3/L4, RX-1/2/3) and the three unresolved escalations are stated; it explicitly says no `.hai` edit, no GitHub
mutation and no release/install/TCC/live-provider action was performed; and it makes **no** INT-014-closure or
shipped-build claim. One imprecision: the M1 bullet says the guard audits `Tests/EchoTests/**` "(27 files)" while the
audited test scope already contained 28 files at M1 (27 baseline + the guard); the floor is correctly ≥27 (NIT-5).

## 10. Earlier reviews — re-verified, not trusted

- **M1 (PASS_WITH_WARN, `m1-review-r1.md`)** — WARN-1 (path canonicalisation) is real and now fixed: code
  `:238-246` standardises both the root and the candidate; my C5 in the `/tmp` copy reproduces the exact pre-fix
  red (`:970 nil ≠ expected`) and the unmutated canonicalised copy is green. NIT-1 fixed by construction
  (`missingAllowedSites` `:436-441`, asserted `:631-635`, `:821-827`); NIT-4 fixed with literal floor pins
  (`:757-760`); NIT-2/NIT-3 accepted without weakening (only the aggregate assertion shape; every violation is
  reported). The M2 guard diff is exactly `+29/−2` — no assertion was removed or relaxed.
- **M2 (PASS, `m2-review-r1.md`)** — its four NITs are correctly dispositioned: NIT-1/2/3 fixed doc-only (verified in
  §8 above), NIT-4 disclosed and left unfixed (verified). Its reviewer-owned G5/G8 cells are consistent with the
  evidence doc and my own runs; its negative controls C0–C9/P1/P2 were re-derived by my independent C1–C7 set rather
  than accepted. The disclosed SR3-005 quote-masking bound (a comment-borne quote pair could mask a call from both
  literal-strippers) is a pre-approved `WARN` carried in `spec-approved.json:483`; the shipped guard contains no
  comment-borne quotes (verified), and no absolute claim is relied on by any gate.
- Carried handoff residuals SR3-001…SR3-011 were each checked against the built artifact: SR3-001 resolved (G3
  green; T-008 strips literals before the import check), SR3-002 procedural (G5 run after `$TR` exists), SR3-003
  resolved (tables equal the spec; T-001 pins 24/uniqueness), SR3-004 resolved (no baseline test edit; T-009 green),
  SR3-005 disclosed/verified, SR3-006 verified by C7 (own name green) and C6 (different name red), SR3-007 no
  symlinks exist in either scope (`find … -type l` = 0), SR3-008…SR3-011 implemented as recorded in the M1 review.

## 11. Run-closure audit

- **No GitHub mutation (read-only `gh`):** issue **#4** is `OPEN`, labels `bug`/`priority: 1`, milestone `v1.0.0`,
  `updatedAt 2026-10-30T21:28:47Z` (before this run); its body still carries the stale promises ("the clipboard-only
  fallback stays available", "previous clipboard contents are restored after insertion where possible" — body lines 8-9),
  matching E-002's description. Issue **#8** is `OPEN` in `v1.0.0` (`updatedAt 2026-10-30T23:48:38Z`). No issue was
  created, edited, commented or closed; **no PR exists for this branch** (`gh pr list --head …` empty).
- **No release/tag/DMG/install/TCC/`launchctl`/push:** releases list ends at `v0.4.0.rc.2` (2026-10-30) and all tags
  were created 2026-10-01…2026-10-30, i.e. before this run; no new tag/commit was created beyond the authorized
  `26ba81c`/`bd47af8`; the branch has no upstream and was never pushed. The installed `/Users/rawhad/Applications/Echo.app`
  has mtime 2026-10-30 14:25 and its running process (PID 30309) started 2026-10-31 09:45 — both predate this run and
  were not started or modified by it. No DMG/app artifact exists in the worktree.
- **No live external/AI call:** all gates and tests run offline through injected transports. The three
  `OpenAI API error (503/401/429)` lines in `build/full.log:765,784,786` come from the product's logging path
  (`Sources/superwhisper/Transcriber.swift:391`) fed by test fixtures (`OpenAITranscriberTests.swift:64`,
  `MainPageIntegrationTests.swift:571`); the count (3) is identical to the pre-run baseline log, so they are offline
  fixtures, not live calls. The only test file naming `URLSession` uses injected transports; no provider credential,
  ADC, network or user directory was touched.
- **No leftover servers/processes/fixtures:** no `swift test`/`xctest` process remains, no listening sockets
  attributable to the run; the reviewed worktree contains no stray fixtures (test fixtures live under the run-owned
  `logs/` roots and are git-ignored). At review start two spec-phase harness trees from this run existed under
  `/private/tmp/int014-gate-check` (29 MB) and `/private/tmp/int014-r3-check` (58 MB) plus
  `/private/tmp/int014-r3-check-pata.txt`; the M2 review had reported them and they were **not** part of the
  deliverable. I deleted them as final cleanup together with my own `/tmp/int014-final-review` copy, after verifying
  each absolute target; `ls -d /tmp/int014* /private/tmp/int014*` is now empty.
- **Workspace identity retained:** final `worktree.py verify` → matching identity, `source_changes: []`; source
  checkout clean; branch/base unchanged.

## 12. Findings (all NIT; none affects code, gates, authority or any product claim)

**NIT-1 — README r1 WARN count.** `docs/evidence/INT-014/README.md:19-20` says r1 was "`FAIL` (1 `SPEC_BLOCKER`,
**11 `WARN`**, 5 `NIT`)". The preserved r1 review has 16 findings: `SR1-001` blocker, `SR1-002`…`SR1-011` = **10**
`WARN`, `SR1-012`…`SR1-016` = 5 `NIT` (`docs/evidence/INT-014/spec-reviews/spec-review-r1.md:42,82-296`). The same
error was already corrected in `spec-approved.json:442` and `devlogs.md:449` to 10; the README was missed.
Impact: evidence-index count only. Owner/disposition: orchestrator/documentation; fix the number at
archival.

**NIT-2 — README r2 disposition count.** `docs/evidence/INT-014/README.md:21-22` says r2 recorded "**12** r1 items
verified fixed, 3 partial". r2's own per-finding table has 16 rows: **13** `Genuinely fixed` + **3** `Partial`
(`SR1-001`, `SR1-002`, `SR1-007`) — `spec-review-r2.md` §1. Impact: evidence-index count only. Owner: orchestrator;
correct to 13.

**NIT-3 — `spec-approved.json` MV-003/MV-006 fields mis-split.** In `docs/evidence/INT-014/spec-approved.json:279-283`
(MV-003) and `:297-301` (MV-006) the `steps` field is truncated at the escaped `|` of the markdown table and the
remainder is stored as `expected`, so both checks' actual expected outcomes are absent
(e.g. MV-003 `steps: "take a clipboard fingerprint \`pbpaste \\"`, `expected: "shasum -a 256\`; dictate 3 short
phrases; …"`). The canonical spec text is intact (`docs/clipboard-free-dictation-spec.md:921,924`), the other five MV
entries are correct, and no gate/build decision used the corrupted fields. Impact: the archival handoff's manual-check
definitions for those two checks are garbled. Owner: orchestrator; regenerate the two entries from spec §11 before
archival (do not edit the builder's evidence).

**NIT-4 — evidence-doc G7 working-tree enumeration is stale.** `docs/evidence/INT-014/clipboard-audit.md:73` lists the
working tree as `M Tests/EchoTests/PasteboardInvariantTests.swift`, `M devlogs.md`, `?? docs/evidence/INT-014/clipboard-audit.md`.
My `git status --short` (and G0's) additionally shows `M docs/evidence/INT-014/spec-approved.json` — the
orchestrator's post-M2-review `11→10 WARN` correction, which the brief permits. The row's *cumulative-set* sentence
still names `spec-approved.json` inside the approval artifacts, and the `test -z` protected-path assertion is
unaffected; only the enumerated working-tree list is incomplete. Impact: documentary. Owner: orchestrator; note the
correction in the G7 cell if the doc is touched again.

**NIT-5 — devlogs M1 file-count wording.** `devlogs.md:450` says the guard audits `Tests/EchoTests/**` "(27 files)".
At M1 the test scope contained 28 `.swift` files (27 baseline + the new guard; 27 are non-exempt), and the guard in
fact discovers 28; the discovery floor quoted in the same sentence (22/27) is correct. This is the same imprecision
that M2 NIT-1 fixed in the evidence doc. Impact: documentary only. Owner: builder/devlogs; say "28 files (27
non-exempt)" if the entry is revised.

No other finding: in particular, no gate output contradicts the evidence document, no test was weakened, no
preserved site was removed, and no offline claim is made for MV-003/004/005.

## 13. Residual list and dispositions

| Residual | Status |
|---|---|
| M1 WARN-1 (canonicalisation) | **Closed** — fix at guard `:238-246`; C5 red on revert, canonicalised copy green |
| M1 NIT-1 (dead `missingRequiredSite`) | Fixed — constructed at `:436-441`, asserted T-001/T-006 |
| M1 NIT-2 (aggregate assertion shape) | Accepted, documented (`clipboard-audit.md:138-140`, `m2-review-r1.md:282-288`); no information lost |
| M1 NIT-3 (contract-pin assertions) | Accepted; harmless, detection unaffected |
| M1 NIT-4 (floors via constants) | Fixed — literal pins at `:757-760` |
| M2 NIT-1/2/3 (doc NITs) | Fixed and verified (§8) |
| M2 NIT-4 (baseline test names) | **Disclosed, not fixed** (renaming forbidden by §10.2); verified not renamed |
| SR3-005 (quote-masking bound) | Disclosed pre-approved bound (`spec-approved.json:483`); guard has no comment quotes; no absolute claim relied on |
| SR3-006 (own-name hardcoding) | Disclosed (`spec-approved.json:486-489`, `devlogs.md:451`); C7 green / C6 red confirms the bound and the narrowness |
| SR3-007 (symlinked in-scope dirs) | Disclosed; `find … -type l` = 0 today |
| ASM-L2/L3/L4 | Disclosed limits (`clipboard-audit.md:131-137`); L2 canonicalisation proven, L3/L4 are textual-analysis bounds |
| RX-1/RX-2/RX-3 | Disclosed and reproduced (research doc, `ios/`, `.hai/project.json` unchanged and correctly characterised) |
| E-001/E-002/E-003 | **Unresolved human-owned** — no `.hai`/GitHub/release/TCC/live action; consistent across spec, evidence doc, devlogs, handoff |
| MV-003/MV-004/MV-005 | **NOT RUN** — no offline claim made by anyone; requires run/install/TCC/live-provider authorization |

## 14. Cleanup and state preservation

- I edited **no tracked file** and created **no commit/push/tag**. The only worktree writes are this review and my raw
  evidence under the git-ignored `logs/hai-build-loop/INT-014/final-review/` (plus the §12 gate artifacts in the
  git-ignored `$TR`, whose pre-existing contents I snapshotted first).
- The reviewed tree was never mutated: all six controls ran in `/tmp/int014-final-review/tree` (realpath
  `/private/tmp/…`), each mutation was reverted and file hashes re-verified; the guard file's final SHA is
  `3be0d7dd…`. Final `git status --porcelain` is exactly the expected M2 state:
  `M Tests/EchoTests/PasteboardInvariantTests.swift`, `M devlogs.md`, `M docs/evidence/INT-014/spec-approved.json`,
  `?? docs/evidence/INT-014/clipboard-audit.md`; HEAD `bd47af8`; `.hai` SHA unchanged; worktree verifier
  `source_changes: []`.
- Run residues removed after verifying their absolute paths: `/private/tmp/int014-gate-check`,
  `/private/tmp/int014-r3-check`, `/private/tmp/int014-r3-check-pata.txt` (spec-phase harness residues reported by the
  M2 review) and `/tmp/int014-final-review` (my motion-control copy). No `swift test`/`xctest` process and no listening
  service remains. The installed Echo.app and its pre-existing process were left untouched.

## 15. Raw evidence index (git-ignored, `logs/hai-build-loop/INT-014/final-review/raw/`)

| Artifact | Contents |
|---|---|
| `preamble.sh`, `G0.sh`…`G9.sh`, `run_G0.sh`…`run_G9.sh` | §12 preamble + gate blocks extracted programmatically from the spec, plus the composed runnable forms |
| `out_G0.log`…`out_G9.log`, `rcs.txt` | my per-gate output and exit codes (all 0) |
| `t009.sh`, `t009-summary.txt`, `t009-<suite>.log` | T-009 re-runs (7 suites, rc 0, 0 failures) |
| `methods-base.txt`, `methods-now.txt`, `methods-removed.txt`, `methods-new.txt` | 328 → 336 method-name comparison (no baseline loss) |
| `diff-name-status.txt`, `untracked.txt`, `protected-diff.txt` | cumulative diff/scope proof |
| `controls/` | control harnesses (`controls.py`, `g5_controls3.py`, `g5_trace.py`), mutation transcripts, per-control guard/G5 logs, C7 transcripts |
| `builder-build-before-final/`, `builder-build-m2-before-final/` | snapshots of the pre-existing `$TR` logs taken before my re-runs |

**Independence statement.** I did not reuse builder or prior-reviewer code/results: the gates came from the spec text,
the tests were executed by me, the preservation lists were derived from `git`, and the negative controls were written
and executed by me in a reviewer-owned `/tmp` copy. I performed no live/manual OS, clipboard, TCC, provider, install or
release check; MV-003/MV-004/MV-005 remain NOT RUN and no shipped-build or INT-014-closure claim is made.

**Final verdict: PASS** (five documentation-fidelity NITs; zero blockers, zero spec/authority requests, zero warnings).

---

## Post-PASS addendum — documentation-fidelity NIT fixes

After the PASS above, the Lead applied the five documentation-fidelity NIT fixes to the working tree (no code, gate,
assertion, spec or `.hai` change). This addendum re-verifies the **exact final tree** independently; nothing in the
original review is superseded except the five NIT dispositions, which are now closed (plus one new documentation-only
NIT-6 below).

**Final-tree identity.** `worktree.py verify` → matching four-field identity, `source_changes: []`; HEAD `bd47af8`;
base `8bad157`; session unchanged. `git status --porcelain` is now five expected lines:
`M Tests/EchoTests/PasteboardInvariantTests.swift`, `M devlogs.md`, `M docs/evidence/INT-014/README.md`,
`M docs/evidence/INT-014/spec-approved.json`, `?? docs/evidence/INT-014/clipboard-audit.md`. Unchanged hashes:
guard `3be0d7dd…`, spec `777a9ae4…`, `.hai/state.yaml` `02aacad0…`, `AGENTS.md` `29e5c451…` — so no code, test
assertion, spec or authority change was introduced. Only the four doc files changed:
README `91ba637e…` (was `b606a8be…`), spec-approved `ca44ddf4…` (was `585a1748…`),
audit `825a26e0…` (was `eac73ac3…`), devlogs `4f6d9422…` (was `f1088ea2…`).

| Fix | Before → after | Independent check | Result |
|---|---|---|---|
| 1. README r1 count | `README.md:20` `11 WARN` → `10 WARN` | preserved r1 review has 16 findings = 1 `SPEC_BLOCKER` + **10** `WARN` (`SR1-002…SR1-011`) + 5 `NIT`; `grep -cE '^### SR1-.*WARN'` = 10; `git diff HEAD -- README.md` = exactly the two count lines | **accurate** |
| 2. README r2 disposition | `README.md:22` `12 r1 items verified fixed` → `13 …` | r2's own per-finding table (16 rows) = **13** `Genuinely fixed` + **3** `Partial` (`SR1-001`, `SR1-002`, `SR1-007`) | **accurate** |
| 3. `spec-approved.json` MV repair | `MV-003`/`MV-006` step/expected fields were split at the spec table's escaped pipe; now full text | extracted the §11 MV table from the spec with escaped-pipe-aware splitting and compared **all 7 rows** (`id`/`check`/`steps`/`expected`): **7/7 exact match**; JSON valid; current file vs reconstructed reviewed state = diff limited to exactly the two MV blocks (4 changed lines), no other handoff field changed; counts unchanged (10 traces / 6 flows / 2 sites / 8 tests / 12 UC / 7 MV / 10 gates / M1–M2 / 11 residuals / E-001–E-003); `reviewers` still r1 **10 WARN** | **accurate** |
| 4. audit doc G7 row | `clipboard-audit.md:73` working-tree list now includes `M docs/evidence/INT-014/spec-approved.json` (orchestrator's factual r1-count correction) | line read; doc still 160 lines, 10 gate rows with 10 ending in a recorded `rc` 0, 2 AS rows, G5/G8 reviewer cells and §4 counts intact; G8 rc 0 (below) | **present/accurate**; see NIT-6 |
| 5. devlogs test-scope count | `devlogs.md:450` `(27 files)` → `27 baseline test files plus the new guard suite = 28` | `git ls-tree -r --name-only 8bad157 -- Tests/EchoTests \| grep -c '\.swift$'` = 27; current = 28; the guard's own discovery floor stays ≥27 | **accurate** |

**Gate re-runs on the final tree (extracted §12 blocks from the spec, §12 preamble, `set -e`; logs in
`final-review/raw/out_G{6,7,8}_postpass.log`, `rcs-postpass.txt`):**

| Gate | rc | Key output |
|---|---|---|
| G6 | **0** | tripwire `absent` green; `PasteboardInvariantTests` ×1; `Clipboard convention` ×1 at `AGENTS.md:154`; evidence doc exists |
| G7 | **0** | status/diff as recorded; protected-path `test -z` passed; no added `catch`; catch count **7** (independently re-checked: 7, new `catch` additions 0) |
| G8 | **0** | silent success — 10 gate rows all ending in a recorded `rc` 0, 2 AS rows, family-A accounting, RX-1/2/3, E-001, MV-003 + `NOT RUN`, no placeholder (all seven checks) |

G1–G5/G9 were not re-run: the guard, spec, `.hai`, `AGENTS.md` and baseline tests are byte-identical to the reviewed
tree (hashes above), so their PASS evidence stands; the doc edits cannot affect compile/test/audit outcomes.

**Diff/hygiene on the final tree.** Cumulative `git diff 8bad157 --name-status` still contains only the allowed set:
`AGENTS.md` M, guard A, `devlogs.md` M, spec A, `README.md` A, `spec-approved.json` A, three preserved spec reviews A
(+ untracked `clipboard-audit.md`). Protected-path diff (`Sources/**`, `Package.swift`, `ios/`, `scripts/`, `.hai/`,
other specs, `docs/RESEARCH…`) = **0 paths**; `Tests/EchoTests` diff = only `A PasteboardInvariantTests.swift`;
test count 27 baseline files → 28, 336 methods, guard hash unchanged; source checkout clean.

**New finding — NIT-6 (documentation only).** The G7 row's enumerated working-tree list at
`docs/evidence/INT-014/clipboard-audit.md:73` names `M …/spec-approved.json` but still omits the sibling post-PASS edit
`M docs/evidence/INT-014/README.md`, which my fresh G7 run shows in `git status --short`. The row's cumulative-set
sentence does include `README.md` among the orchestrator-owned approval records, the G7 assertions themselves pass
(rc 0), and no gate/claim depends on the enumeration; the row is a historical M2-run record plus the named factual
correction, not a live status snapshot. Owner: orchestrator; if the row is touched again, say "plus post-review
evidence-index corrections (`README.md`, `spec-approved.json`)" to make the list exhaustive.

**Addendum verdict: PASS** — all five fixes are present and accurate against their sources; G6/G7/G8 green on the final
tree; identity, allowed-file scope, 328-baseline and authority integrity preserved. One new documentation-only NIT-6;
no `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED`, `HAI_CHANGE_REQUESTED` or `WARN`. The overall run verdict remains **PASS**.

This addendum is the only write of this turn; no tracked file was edited and nothing was committed or pushed.
