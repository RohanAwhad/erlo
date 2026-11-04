# INT-014 — clipboard-free dictation: executable audit evidence

- Intent: **INT-014** — Echo's clipboard boundary is exactly the two preserved sites; the macOS product never
  reads or writes a system pasteboard on its own initiative.
- Run: HAI `hai-build-loop`, session `session-c11badf8-8348-41a2-9581-a3e6c5c96d42`.
- Workspace: branch `hai/INT-014-clipboard-free-dictation`, worktree
  `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-014-clipboard-free-dictation`,
  source checkout never used as the implementation root. Base commit `8bad157739290616465261d392de7fe1f9598d83`,
  accepted spec commit `26ba81c`, M1 build commit `bd47af8`.
- Contract: [docs/clipboard-free-dictation-spec.md](<../../clipboard-free-dictation-spec.md>) draft 3,
  sha256 `777a9ae4667e6b83e4e090f03c8fe28e38e24671a483ad5bd4f07501bc9f0a8c`, 1190 lines. Not edited after approval.
- Authority: `.hai/state.yaml` sha256 `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`,
  `captured_through: seq-1482`; validator green; unchanged by this run.
- This document is **evidence, not a second contract** (SD-011). It makes no normative statement and no reviewer
  verdict; the independent build reviewer owns the G5 audit and the final G8 pass.

## 1. Audit scope and method

- **In scope (normative):** `Sources/superwhisper/**` — the 22 Swift files of the single SwiftPM executable target
  `Echo` (`.executableTarget(name: "Echo", path: "Sources/superwhisper")`).
- **Test-target scan:** `Tests/EchoTests/**` — 28 Swift files (27 outside the exempt guard suite, plus the guard
  itself); the discovery floor is ≥27 test files. Families A and B are zero outside the one exempt guard file; the
  exemption is identified from the guard file's own `#filePath`, grants literal naming only, and is bounded by the
  no-call rule (no UI-framework import; no family token after string literals are removed; comments count as code).
- **Out of scope with reasons:** `ios/**` (legacy prototype, not a SwiftPM target; its one pasteboard site is an
  explicit user Copy at `ios/Echo/ContentView.swift:69` — RX-2), `scripts/**` (measured zero pasteboard tokens),
  `docs/**` (governed by R-010, not by the code audit).
- **Token families (§4.4):** family A = 24 pasteboard API identifiers; family B = 6 clipboard-mediated paste /
  dynamic-dispatch vectors; family C = 5 programmatic text-editing dispatch tokens (product only).
- **Enforcement:** [Tests/EchoTests/PasteboardInvariantTests.swift](<../../Tests/EchoTests/PasteboardInvariantTests.swift>)
  — one suite, 8 XCTest methods (T-001…T-008), executed by every `swift test`. Offline and read-only: it reads
  git-tracked source text only and writes nothing except T-005 discovery fixtures under the run-owned
  `TestPaths.root`.
- **Matching:** whitespace-insensitive projection with original-line reporting (SD-013); complete per-token
  accounting with explicit zeros for the allowed files, exact required occurrences and brace-matched containment
  (SD-003); discovery fail closed on missing scope, unreadable UTF-8 or a scope below its floor (≥22 product /
  ≥27 test files).

## 2. Enumerated product pasteboard sites (complete)

The product contains exactly **five** family-A occurrences in **two** files; every other family-A and family-B
token is zero in all other 20 product files.

| Site | Scope-relative file | Complete family-A accounting (all 24 tokens, zeros explicit) | Required context | Authority |
| --- | --- | --- | --- | --- |
| AS-1 | `Sources/superwhisper/AppDelegate.swift` | `NSPasteboard`=1; `string(forType:`=1; `UIPasteboard`=0; `NSGeneralPboard`=0; `PboardType`=0; `pasteboardItems`=0; `changeCount`=0; `clearContents(`=0; `prepareForNewContents(`=0; `releaseGlobally(`=0; `addTypes(`=0; `declareTypes(`=0; `setString(`=0; `setData(`=0; `setPropertyList(`=0; `writeObjects(`=0; `data(forType:`=0; `propertyList(forType:`=0; `availableType(from:`=0; `canReadObject(`=0; `canReadItem(`=0; `readObjects(`=0; `pbcopy`=0; `pbpaste`=0 | exactly one `@objc func speakSelection(` declaration (`AppDelegate.swift:119`); its single `NSPasteboard` is on that parameter line; both occurrences inside the brace-matched span 119–124; no write token | R-004; INT-006 DEC-023; INT-010 DEC-033 |
| AS-2 | `Sources/superwhisper/MainPageRuntime.swift` | `NSPasteboard`=1; `clearContents(`=1; `setString(`=1; `UIPasteboard`=0; `NSGeneralPboard`=0; `PboardType`=0; `pasteboardItems`=0; `changeCount`=0; `prepareForNewContents(`=0; `releaseGlobally(`=0; `addTypes(`=0; `declareTypes(`=0; `setData(`=0; `setPropertyList(`=0; `writeObjects(`=0; `string(forType:`=0; `data(forType:`=0; `propertyList(forType:`=0; `availableType(from:`=0; `canReadObject(`=0; `canReadItem(`=0; `readObjects(`=0; `pbcopy`=0; `pbpaste`=0 | `copyTextToPasteboard` exactly 3× — declaration `MainPageRuntime.swift:63`, call `:364`, closure label `:522`; all three occurrences strictly inside the closure span 522–526; no read token | R-002; INT-014 DEC-067; INT-018 DEC-069 |

- **Family C allowances (product only):** `NSText.` ×4 at `Sources/superwhisper/UI/EchoMainMenu.swift:92,97,102,107`
  (Cut / Copy / Paste / Select All) and `NSSelectorFromString(` ×2 at `UI/EchoMainMenu.swift:81,86` (`undo:` /
  `redo:`); every other family-C token is ×0 in the product and no `paste:`/`copy:`/`cut:`/`selectAll:` selector
  string occurs anywhere in the product source.
- **Test target:** zero family-A and zero family-B tokens outside the exempt guard suite; the guard file names
  tokens only inside string literals and its literal-stripped code contains none.
- **Disclosure measurements:** `scripts/**` — `scripts: none` (zero `pbcopy`/`pbpaste`/pasteboard tokens);
  `ios/**` — exactly one line, `ios/Echo/ContentView.swift:69`, the disclosed out-of-scope legacy prototype (RX-2).

## 3. Done gates G0–G9

Each row records one gate of spec §12. Commands were run with the §12 preamble (`WT`, `TR`, `set -e`, `absent()`,
`PAT_A`/`PAT_B`/`PAT_C`, `EXEMPT`, `PERL_STRIP`) and the gate blocks verbatim; the last cell is the recorded `rc`.
Raw logs are under `logs/hai-build-loop/INT-014/build-m2/` and `logs/hai-build-loop/INT-014/build/` (git-ignored).

| Gate | Command | Expected | Observed | rc |
| --- | --- | --- | --- | --- |
| G0 | `worktree.py verify --worktree-root "$WT"; git rev-parse HEAD; git log --oneline -1; git status --short; shasum -a 256 .hai/state.yaml; npx tsx scripts/validate-state.ts .hai/state.yaml` | matching identity + `source_changes: []`; accepted HEAD recorded; state sha `02aacad0…`; validator exit 0 with the 15/64/7/17/7/8/4/53/1 line | identity match and `source_changes: []`; HEAD `bd47af8` (M1 commit; base `8bad157`, spec `26ba81c`); state sha `02aacad05d4c…1581` unchanged; validator `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions`; `git status --short` shows only this phase's working-tree deliverables | 0 |
| G1 | `cd "$WT" && swift build` | exit 0; final line recorded | `Build complete! (0.14s)` | 0 |
| G2 | `if ECHO_TEST_ROOT="$TR/guard" swift test --filter 'EchoTests.PasteboardInvariantTests' > "$TR/guard.log" 2>&1; then rc=0; else rc=$?; fi; tail -25 "$TR/guard.log"; test "$rc" = 0; executed-count parse must equal 8` | `swift test`'s own rc = 0; `Executed 8 tests, with 0 failures`; parsed count 8 | `Test Suite 'PasteboardInvariantTests' passed`; `Executed 8 tests, with 0 failures (0 unexpected) in 1.758`; parsed count 8 | 0 |
| G3 | `test "$(grep -c 'func test' "$G")" = 8; absent grep -nE 'XCTSkip\|XCTExpectFailure' "$G"; grep -n '#filePath' "$G"; absent grep -n 'import AppKit' "$G"; grep -cF 'NSPasteboard' ≥ 1; grep -cF 'maskCommand' ≥ 1; perl -0pe "$PERL_STRIP" "$G" > "$TR/guard-code.txt"; absent grep -nE "$PAT_A" / "$PAT_B" / "$PAT_C" on the stripped stream; floors and allowed-site-context grep` | 8 methods; every absence check passes; `#filePath` shown; literals present; no family-A/B/C token after the literal strip; floors and both allowed-site contexts present in code | 8 `func test`; no skip patterns; `#filePath` at guard `:227`, `:573`, `:969`, `:970`; raw `import AppKit` absent; literals present; the perl-stripped stream contains no family-A/B/C token; floors at `:154-155` and the `speakSelection(` / `copyTextToPasteboard: { text in` contexts are matched in code | 0 |
| G4 | `if ECHO_TEST_ROOT="$TR/full" swift test > "$TR/full.log" 2>&1; then rc=0; else rc=$?; fi; tail -25 "$TR/full.log"; test "$rc" = 0; parsed executed count ≥ 336; `swift test list` count equals the executed count` | rc 0; executed count ≥ 336 (328 baseline + 8 new); discovered == executed | `Executed 336 tests, with 0 failures (0 unexpected) in 10.260`; `swift test list` count 336 | 0 |
| G5 | §12 G5 reviewer audit block, commands 1–6 (read-only family-A/B/C, menu-allowance, exemption-aware test-target and disclosure greps) | every `test`/`absent` command exits 0; `scripts: none`; exactly one `ios/Echo/ContentView.swift:69` line | **Reviewer-run (M2 independent build review r1), raw log `logs/hai-build-loop/INT-014/review-m2/raw/g5.log`.** Every `test`/`absent` command exited 0: family A is 5 occurrences in exactly 2 files (`AppDelegate.swift` `NSPasteboard=1 string(forType:=1`; `MainPageRuntime.swift` `NSPasteboard=1 clearContents(=1 setString(=1`); family B is zero in the product and present only in the one exempt guard file; family C appears only as the preserved menu allowances (`NSText.` 4 and `NSSelectorFromString(` 2 in `UI/EchoMainMenu.swift`), with no dispatch token and no editing-selector string in the product; test-target family A appears only in the exempt guard file; disclosure output is `scripts: none` plus exactly one line, `ios/Echo/ContentView.swift:69` | 0 |
| G6 | `absent grep -rniE 'copied to clipboard\|clipboard-only\|clipboard_only\|cmdv_fallback\|restored after insertion\|previous clipboard' README.md AGENTS.md docs/SETUP.md docs/troubleshooting-permissions.md; test "$(grep -c 'PasteboardInvariantTests' AGENTS.md)" = 1; test "$(grep -c 'Clipboard convention' AGENTS.md)" = 1; grep -n 'Clipboard convention' AGENTS.md; test -f docs/evidence/INT-014/clipboard-audit.md` | tripwire absent; suite named exactly once inside the retained convention bullet; evidence document exists | `absent` tripwire rc 0; `PasteboardInvariantTests` ×1; `Clipboard convention` ×1 at `AGENTS.md:154`; the evidence document exists. The MV-006 read-through of all 11 current-state mentions found 0 `VIOLATION` rows (see §5) | 0 |
| G7 | `git status --short; git diff HEAD --stat; git diff --cached --stat; git ls-files --others --exclude-standard; protected-path `test -z`; `test -f docs/clipboard-free-dictation-spec.md`; no added catch (tracked and untracked); `grep -rcE '\bcatch\b' Sources/superwhisper` summed` | only the §3.1 allowed files in the cumulative diff; catch count 7 | working tree: `M Tests/EchoTests/PasteboardInvariantTests.swift` (M2 review repairs), `M devlogs.md`, `M docs/evidence/INT-014/spec-approved.json` (orchestrator's factual r1-count correction), `?? docs/evidence/INT-014/clipboard-audit.md`; committed M1 `bd47af8` = the guard suite + one AGENTS.md line; the spec and its approval artifacts are in `26ba81c`. Cumulative `8bad157..HEAD` plus the working tree contains only: the guard suite, `AGENTS.md`, this evidence document, `devlogs.md`, `docs/clipboard-free-dictation-spec.md`, and the orchestrator-owned `docs/evidence/INT-014/` approval records (`README.md`, `spec-approved.json`, `spec-reviews/`). Protected-path `test -z` passed; no added `catch`; catch count 7 | 0 |
| G8 | `EV=docs/evidence/INT-014/clipboard-audit.md; test -f "$EV"; test "$(grep -cE '^\| G[0-9]' "$EV")" = 10; test "$(grep -cE '^\| G[0-9].*\| 0 \|$' "$EV")" = 10; test "$(grep -cE '^\| AS-(1\|2) ' "$EV")" = 2; family-A accounting grep; RX-1/RX-2/RX-3; E-001; MV-003; NOT RUN; absent placeholder` | exit 0 — ten gate rows all with a recorded rc of 0, two allowed-site rows, family-A accounting, RX-1…RX-3, `E-001`, `MV-003` `NOT RUN`, no placeholder row | **Re-run by the M2 independent build reviewer after the G5 and G8 cells were completed** (raw log `logs/hai-build-loop/INT-014/review-m2/raw/g8-final.log`): all seven checks pass — the document exists, exactly 10 `G` gate rows all ending in a recorded rc of 0, exactly 2 allowed-site rows, family-A accounting present, RX-1/RX-2/RX-3 present, `E-001` present, `MV-003` and `NOT RUN` present, and no `TBD`/`PENDING`/`?` placeholder row | 0 |
| G9 | `shasum -a 256 .hai/state.yaml; git diff HEAD --name-only -- .hai` count; `git log --oneline -3` | state sha unchanged; 0 `.hai` diffs; no unauthorized commit/push/tag | state sha `02aacad05d4c…1581` unchanged; `.hai` diff count 0; `git log --oneline -3` = `bd47af8` (M1, orchestrator-committed), `26ba81c` (accepted spec), `8bad157` (base); no push or tag performed | 0 |

**Gate-row completion (explicit).** Both reviewer-owned cells above were completed by the independent M2 build
review r1 (`logs/hai-build-loop/INT-014/m2-review-r1.md`): the reviewer ran the G5 audit over the M2 tree (rc 0,
recording the per-command results plus `scripts: none` and the one `ios/` line) and filled the G5 row, then re-ran
G8 green (rc 0) after the G5/G8 cells were filled. Every row above now records a real executed run — the builder's
G0–G4/G6/G7/G9 rows and the reviewer's G5/G8 rows — and no placeholder cell exists in the table.

## 4. Executed test evidence

| Check | Result |
| --- | --- |
| Guard suite (G2) | rc 0; `Executed 8 tests, with 0 failures`; parsed count 8 |
| Full suite (G4) | rc 0; `Executed 336 tests, with 0 failures`; `swift test list` count 336 (328 baseline + 8 new) |
| Baseline preservation | all 328 baseline test methods unchanged: no existing test file edited, renamed, deleted or skipped; the independent M1 review r1 re-derived the identical sorted method list |
| T-009 `TextPasterTests` | rc 0; executed 5, 0 failures |
| T-009 `MainPageRuntimeTests` | rc 0; executed 20, 0 failures |
| T-009 `MainPageIntegrationTests` | rc 0; executed 21, 0 failures |
| T-009 `TranscriptionHistoryStoreTests` | rc 0; executed 17, 0 failures |
| T-009 `EchoMainMenuTests` | rc 0; executed 4, 0 failures |
| T-009 `MainPageViewTests` | rc 0; executed 20, 0 failures |
| T-009 `WindowLifecycleTests` | rc 0; executed 11, 0 failures |
| Separate evidence (not re-derived here) | the independent M1 review r1 independently ran G4 (336/336), G5 (green on the M1 tree) and the T-009 suites, and turned every negative control red |

## 5. R-010 documentation read-through (MV-006)

Every `clipboard`/`pasteboard` mention in the four current-state documents, read in context on the final tree.
Format: `<file>:<line> "<phrase>" → verdict`. **Zero `VIOLATION` rows.**

| Location | Mention (read in context) | Verdict |
| --- | --- | --- |
| `README.md:15` | "no clipboard write and no `Cmd+V` fallback" | current-state-consistent (negated) |
| `README.md:24` | "the INT-018 History and clipboard-free output changes" | current-state-consistent (historical) |
| `README.md:34` | "Dictation never writes the clipboard, so when cursor insertion is unavailable the transcript is still kept here" | current-state-consistent (negated) |
| `AGENTS.md:154` | "Clipboard convention: dictation never reads or writes the pasteboard … the only Echo-initiated pasteboard write … is the explicit per-tile History Copy action" | current-state-consistent (negated + single allowed write) |
| `AGENTS.md:155` | "`PasteboardInvariantTests` enforces this convention … on every `swift test`; it must pass" | current-state-consistent (current enforcement) |
| `AGENTS.md:162` | "Never call real login/TCC/microphone/clipboard/provider operations from tests" | current-state-consistent (negated instruction) |
| `AGENTS.md:165` | "insertion-unavailable output (saved to History, no clipboard)" | current-state-consistent (negated) |
| `docs/SETUP.md:25` | "no clipboard write and no `Cmd+V` fallback" | current-state-consistent (negated) |
| `docs/SETUP.md:41` | "Dictation never writes the clipboard: when cursor insertion is unavailable the transcript is still saved to History" | current-state-consistent (negated) |
| `docs/SETUP.md:447` | "does not … write your clipboard or record microphone audio" | current-state-consistent (negated) |
| `docs/troubleshooting-permissions.md:37` | "No clipboard fallback is involved." | current-state-consistent (negated) |

## 6. Residual disclosures (recorded, not fixed here)

- **RX-1** — `docs/RESEARCH_superwhisper_echo.md` is dated historical research (`Generated: 2026-08-12`) describing
  the pre-INT-018 clipboard-first cascade (its lines 12/39/88). It is not a current-state contract and is unchanged
  in this run (SD-009); the current-state docs are correct.
- **RX-2** — `ios/**` is outside the audited macOS product boundary (SD-008); its explicit user Copy button
  (`ios/Echo/ContentView.swift:69`) is consistent with DEC-067's principle but is not covered by the audit, and no
  iOS change is authorized. `ios/**` is unchanged versus the base commit and is not a SwiftPM target.
- **RX-3** — `.hai/project.json` is an observed-IR snapshot (revision 7) whose `cap.insert` (line 124),
  `sys.text_paster` (line 315) and `constraint.post_event` (line 504) descriptions still assert clipboard-first
  insertion. No supported observed-IR delta tooling is installed here; it is stale metadata, not product behavior,
  and it is not edited.
- **ASM-L2** — the guard resolves the tree from the test binary's `#filePath`, so it audits the checkout that
  compiled it; the M2 WARN-1 repair standardises both the root and the candidate path, so a checkout reached through
  a canonicalised `/tmp` or `/private/tmp` prefix resolves correctly (verified in the worktree and in a fresh
  canonicalised copy; a hardcoded *different* file name still turns the suite red).
- **ASM-L3** — textual source analysis is not a defence against deliberate token obfuscation; the guard's own
  literal permission is bounded by the no-call rule and by the reviewer's independent G5 greps.
- **ASM-L4** — only the enumerated token families and pasteboard methods are matched; comments count as code for
  the guard file's no-call rule. These are disclosed limits, not claims.
- **Accepted review NITs** — the aggregate audit assertion carries every violation's `path:line token=… kind=…`
  plus the total count rather than one assertion per violation (information-equivalent; the run still fails), and a
  few deliberate contract pins re-assert discovery/table guarantees (harmless, no detection weakening).

## 7. Unresolved human escalations (not resolved here)

- **E-001** — whether INT-014's lifecycle should be closed in `.hai/state.yaml` now, stay active, or wait for a
  release: **unresolved, human-owned**. This run does not edit `.hai`.
- **E-002** — how GitHub issue #4 (stale body promising a clipboard-only fallback) should be disposed of:
  **unresolved, human-owned**. This run performs no GitHub mutation.
- **E-003** — whether a shipped/installed-build verification is required before any external claim:
  **unresolved, human-owned**. This run makes no release, install, TCC, live-provider or shipped-build claim.

No `.hai` write, GitHub mutation, release/tag/DMG/install/TCC/`launchctl`/PR/push action, dependency or target
change, or product-source edit was performed by this run.

## 8. Manual verification NOT RUN

The physical/live checks **MV-003** (live clipboard untouched by dictation; tile Copy writes exactly that tile),
**MV-004** (standard text editing in the running app) and **MV-005** (Services read in the running app) are
**NOT RUN**: they require running or installing the app, granting TCC permissions and a live provider, which were
not authorized for this run and were not performed. Offline evidence (G2/G4 and the T-001/T-004/T-009 suites) does
not establish OS/live behavior, and no claim here depends on it.
