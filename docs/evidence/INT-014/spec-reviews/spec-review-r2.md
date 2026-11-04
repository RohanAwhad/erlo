# INT-014 canonical spec — independent SPEC_REVIEW, round 2

Role: **SPEC_REVIEWER** (fresh context; did not write this spec and did not write the r1 review).
Skill contract: `hai-spec-loop` SPEC_REVIEWER. Authority: `<worktree>/.hai/state.yaml`, read directly in full.
Everything accepted below comes from files I read and commands I ran myself in the worktree. I did not use the writer's
revision summary or its disposition table as evidence; I re-read the current spec text and reproduced the counts.

## Workspace and artifacts audited

```yaml
source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-014-clipboard-free-dictation
branch: hai/INT-014-clipboard-free-dictation
base_commit: 8bad157739290616465261d392de7fe1f9598d83
session_id: session-c11badf8-8348-41a2-9581-a3e6c5c96d42   # prior provenance session-645abfef-… retained in state
```

- Worktree verifier (`worktree.py verify --worktree-root "$PWD"`): matching identity, **`source_changes: []`**.
- Spec: `docs/clipboard-free-dictation-spec.md` — recomputed sha256
  `6a477884d5db16d2297cde7aa9e997b90a0c484d7398eafb1223e3ecd4242caf`, **998 lines** (both match the claimed values).
- State: `.hai/state.yaml` — recomputed sha256
  `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581` (matches); `captured_through: seq-1482`.
  Validator (`cd <source>/.hai && npx tsx scripts/validate-state.ts <worktree>/.hai/state.yaml`): exit 0,
  `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions`.
- `git rev-parse HEAD` = `8bad157739290616465261d392de7fe1f9598d83`; `git status --porcelain` = only
  `?? docs/clipboard-free-dictation-spec.md`. I changed no tracked file and created no commit.
- Round-1 review read at `logs/hai-build-loop/INT-014/spec-review-r1.md` (437 lines) — used only as a list of things to
  re-verify, never as evidence.

---

# VERDICT: FAIL

One reproducible `SPEC_BLOCKER` (**SR2-001**) is decisive: the documented post-build gate **G5 command 3** and the guard's
own required token table make the spec's acceptance gates **mutually unsatisfiable** for the *family-B* tokens — the same
defect class as r1 `SR1-001`, left unfixed for family B. A faithful guard must contain the family-B literals
(`maskCommand`, `kVK_ANSI_V`, `osascript`, `NSAppleScript`, `dlsym`, `NSClassFromString`), but G5#3 greps
`Sources/superwhisper Tests/EchoTests` for exactly those literals with no guard-file exemption, and `T-003`/`§4.5(4)`/
`§4.4` simultaneously claim family B is zero in the test target. The build loop cannot produce a green G5.

No `HUMAN_ESCALATION` was found: E-001/E-002/E-003 are genuinely human-owned and unresolved, and no human-record
conflict requires a new question. The remaining findings are `WARN`/`NIT`.

---

## Findings

### SR2-001 — `SPEC_BLOCKER` — Family-B test-target purity + G5#3 self-reference: documented gates cannot all be green with a faithful guard

**Spec locations:** §4.4 family-B row line 423 ("product **and** test target: zero"); §4.5(4) line 451–452 ("family B is
zero in the product and the test target"); T-003 line 722 ("family B zero over product **and** test target"); G5 command 3
line 890 (`! grep -rnE 'maskCommand|kVK_ANSI_V|osascript|NSAppleScript|dlsym|NSClassFromString' Sources/superwhisper Tests/EchoTests`);
§4.2 guard-assert row line 381 (test-file exemption described only for the guard's `#filePath` identity); §6 sketch lines
536–538 (`static let familyB: [String]`); SD-006 line 599 (fixtures "including … a family-B token"); T-007 line 726
("a synthetic file with a family-B token produces exactly one").

**Why this is unsatisfiable, reproduced.** The guard must name the family-B tokens to match them (the same reason the
writer invoked for the family-A exemption at §2.3 line 219: "The guard suite must *name* the family-A tokens to match
them"). I built the minimal faithful guard shape required by §6 (token tables + exemption constant + 8 test methods) and
ran the documented commands:

```
$ cat /tmp/r2sim/Tests/EchoTests/PasteboardInvariantTests.swift
    static let familyB: [String] = ["maskCommand", "kVK_ANSI_V", "osascript", "NSAppleScript",
        "dlsym", "NSClassFromString"]

$ ! grep -rnE 'maskCommand|kVK_ANSI_V|osascript|NSAppleScript|dlsym|NSClassFromString' /tmp/r2sim/Tests/EchoTests
/tmp/r2sim/Tests/EchoTests/PasteboardInvariantTests.swift:6:    static let familyB: [String] = ["maskCommand", "kVK_ANSI_V", "osascript", "NSAppleScript",
/tmp/r2sim/Tests/EchoTests/PasteboardInvariantTests.swift:7:        "dlsym", "NSClassFromString"]
G5#3 rc=1                    # the `!`-prefixed gate is RED
```

The only escape is to obfuscate the guard's own token table (`"mask" + "Command"`), which the spec neither authorizes nor
wants: §2.3's rationale is that the guard must *name* the tokens, and ASM-L3 (line 578) explicitly says textual analysis
"does not defend against deliberate obfuscation". There is also no honest way to claim T-003's "family B zero over
… test target" once the guard exists: either the guard scans its own file and fails, or it silently self-exempts while the
spec text claims an absolute zero.

**Impact:** the build loop cannot reach a green G5 (post-build gate, §12 line 806–808 and expected state line 906: "every
`test …` and `!`-prefixed command exits **0**"), and T-003 cannot honestly pass. This is exactly the class of defect r1
raised in SR1-001 for family A: the writer fixed the family-A self-reference (§2.3/SD-005/T-008/G5#5/G3) but did not
extend the exemption/accounting to family B, and the disposition table's claim at line 48 ("no gate contradicts another")
is therefore **inaccurate**.

**Concrete correction (no human decision needed):** make family B exemption-aware consistently, e.g.:
1. §4.4 family-B row and §4.5(4): "family B is zero in the product; in the test target it is zero *outside the single
   exempt guard suite*, whose token table necessarily contains the six literals" (and keep the exemption narrow: the guard
   file contains no `import AppKit`, no qualified pasteboard access, and is the only exempt file — same assertions as
   family A).
2. G5#3: filter the exempt file exactly like G5#5, e.g.
   `! grep -rnE '…' Sources/superwhisper Tests/EchoTests | grep -v '^Tests/EchoTests/PasteboardInvariantTests\.swift:'`
   plus an exact-file check that the guard is the only test file containing those literals.
3. T-003: state the exemption in the assertion, so the test and the gate agree.
4. Update the disposition claim so it no longer says "no gate contradicts another" while this remains.

---

### SR2-002 — `WARN` — G3/T-008/§4.5(5)'s ban on `NSPasteboard.` / `pasteboard.` in the exempt guard file collides with T-006's named fixture `NSPasteboard.general`

**Spec locations:** G3 line 857–858 (`! grep -nE 'NSPasteboard\.|UIPasteboard\.|pasteboard\.' Tests/EchoTests/PasteboardInvariantTests.swift`);
§4.5(5) line 455; T-008 line 727; §2.3 line 221–222; T-006 line 725 ("planted `NSPasteboard.general` in a non-allowed file
→ `forbiddenToken`").

**What I verified.** T-006 is the spec's own positive-control fixture and its example spelling is a qualified access.
A builder writing that literal in the guard file fails G3:

```
$ ! grep -nE 'NSPasteboard\.|UIPasteboard\.|pasteboard\.' /tmp/r2sim/.../PasteboardInvariantTests.swift
10:    static let plantedSite = "let pb = NSPasteboard.general"
G3 no-qualified rc=1         # G3 RED although the file does not perform any real pasteboard access
```

The two texts are satisfiable only by inventing an unstated fixture convention (plant `"NSPasteboard"` without
`.general`, or build the fixture from the token constants), or by obfuscating; neither is specified. A literal builder
will hit a red gate on a spec-mandated test fixture.

**Impact:** build-loop ambiguity on the exact gate SR1-001 introduced to keep the exemption narrow; a reviewer cannot tell
whether a red G3 is a real hidden call or the required fixture.

**Concrete correction:** state the exemption rule in terms of *call syntax* rather than any occurrence in the file, e.g.
"the exempt file must contain no `import AppKit` and no qualified pasteboard access outside string-literal fixtures; the
token/fixture constants may spell them, and T-006's planted site is a string constant", and change T-006's example to a
non-qualified planted site (`NSPasteboard`) if the absolute grep is kept.

---

### SR2-003 — `WARN` — R-007(iii) keeps an unqualified "reported as saved" claim and drops the store-acceptance condition that r1 SR1-002 required

**Spec location:** R-007 line 140, clause (iii): "insertion-unavailable is reported as saved to history, never as copied,
with no clipboard fallback".
**Authority read:** approved INT-018 contract `docs/transcription-history-spec.md` (sha `67b28711…`, recorded as
`SPEC_APPROVED` in `docs/evidence/INT-018/spec-approved.json`): **R-007** line 160 ("kept there when the store accepts it
… When the store does not accept it, R-010 governs and no saved claim is made"), **R-010** line 163, and **UC-013**
line 725 (insertion-unavailable **and** store failure → "no 'saved to history' and no 'copied' wording").

**What I verified.** Clause (ii) was genuinely rewritten with the live-session scope and store-acceptance condition, but
clause (iii) remains absolute. For the combined case (insertion unavailable *and* store append fails) the literal reading
of (iii) requires a saved claim that the approved contract forbids; the umbrella clause "no observable behavior … may
change" and T-009's re-runs keep the overall requirement correct, but the enumerated list a builder/reviewer executes
against still contains the contradiction r1 asked to remove.

**Impact:** build-review dispute risk against the merged combined-failure tests; the requirement could only be
" satisfied" by falsely reporting a save.

**Correction:** append to (iii): "… reported as saved to history **when the store accepted it** — on store failure (ii)'s
no-saved-claim rule governs and the failure is surfaced".

---

### SR2-004 — `WARN` — R-007(v)/(vi) over-cite the approved contract's disclosed agent constraints as `.hai` human decisions

**Spec location:** R-007 line 140 clauses (v) "unreadable file is never overwritten, truncated, replaced or deleted" and
(vi) "no transcript text is logged"; authority column lists only INT-018 `DEC-059`…`DEC-069`.
**Authority read:** the approved contract's **R-010** (`docs/transcription-history-spec.md:163`) says explicitly that the
no-overwrite guarantee "is the disclosed SD-005/§4.1 safety constraint … **not a new human instruction**"; the
no-transcript-logging rule is **SD-014** (`docs/transcription-history-spec.md:652`, agent decision). No `.hai`
`DEC-059`/`DEC-060`/`DEC-061`/`DEC-062`/`DEC-068`/`DEC-069` states either clause.

**Impact:** trace inaccuracy of the same class r1 raised in SR1-007 (over-inclusive authority for a preservation
requirement); low severity because R-007 is explicitly a preservation obligation, but the authority column is presented
as human authority.

**Correction:** attribute (v) to the approved contract's disclosed SD-005/no-overwrite constraint and (vi) to its SD-014
privacy rule, as the contract itself does; keep the `.hai` DECs for the behavioural clauses.

---

### SR2-005 — `WARN` — G2/G4 pipe `swift test` through `tail`, so the "exit 0" expected state is vacuous

**Spec locations:** G2 line 845 and expected line 847–848; G4 line 871 and expected line 874–875 ("`Executed ≥ 336 tests,
with 0 failures`, exit 0").
**What I verified:** `swift test … 2>&1 | tail -25` reports the exit status of `tail` (0), not of `swift test`. A failing
suite would still "exit 0"; the gate depends entirely on a human reading the tail text. The spec's own §4.5 line 466
states "Exit semantics: `swift test` exits nonzero" — the gate as written cannot observe that.
**Impact:** a recorded "exit 0" for G2/G4 does not evidence a green test run; the gate is not fail-closed on exit status.
**Correction:** capture the status before the pipe (`set -o pipefail`, or `… > "$TR/log" 2>&1; rc=$?; tail -25 "$TR/log"; test "$rc" = 0`),
and make "exit 0" refer to `swift test`'s status.

---

### SR2-006 — `WARN` — §4.2's enumerate row requires "both allowed-site files present" per enumeration scope, which is impossible for the test-target scope

**Spec location:** §4.2 I/O table, `enumerate` row, line 378; §4.5(1) line 443–445; T-005 line 724.
**What I verified:** `enumerate(scopeRoot:scope:)` is called for `testTarget → Tests/EchoTests`; the row's validation list
("both allowed-site files present") is not scoped to `product`. Implemented literally, enumerating the test target fails
closed always, which would make T-005/T-008 red for a correct guard. The allowed-site files
(`Sources/superwhisper/AppDelegate.swift`, `Sources/superwhisper/MainPageRuntime.swift`) can only exist in the product
scope. T-005's fixture roots ("missing scope root", "fewer than 22 product or 27 test files") show enumerations are
scope-local.
**Impact:** a fail-closed guard can fail for the wrong structural reason; the I/O contract is ambiguous at exactly the
place the spec demands explicitness.
**Correction:** split the condition: enumerate validates only root/scope existence, readability and the scope's own floor;
"both allowed-site files present" belongs to the product allowed-site assertion (T-001/§4.5(3)), not to `enumerate` for
every scope.

---

### SR2-007 — `NIT` — Two off-by-one line citations

- §4.3 AS-1 line 397 says the two family-A occurrences "lie within that declaration's brace-matched line span (**119–123**
  at base)". `Sources/superwhisper/AppDelegate.swift` opens the brace on line 120 and closes it on line **124**
  (`runSpeak` starts at 126); the occurrences at :119 and :121 are inside either reading, so this is descriptive only.
- §3.2 line 323 cites `Sources/superwhisper/DictationController.swift:273-276` for the `outputText` seam; the seam is
  :273–:275 (`276` is `recordTranscript:`).
**Correction:** cite `119–124` and `273–275`, or drop the parenthetical line spans.

### SR2-008 — `NIT` — Family-C applicability wording says "anywhere/everywhere" while the family is product-only

§4.4 line 424 column "Applies to: product only" versus "additionally any `NSSelectorFromString("paste:` … is forbidden
**everywhere**"; §4.5(4) line 451–452 says "never as a … selector string **anywhere**". G5#4 and T-003 scan the product
only (test target intentionally excluded, r1 SR1-004).
**Correction:** say "anywhere in the product source".

### SR2-009 — `NIT` — G8 is a recording obligation, not an executable gate

§12 G8 (lines 959–984) gives no command and no observed expected state; it lists documents to record. The spec's own
gate definition (line 804) says "a gate is green only when the observed state equals it and the command's exit status is
recorded". G6 only checks that the evidence file exists (`test -f`).
**Correction:** give G8 a minimal executable check (file exists, contains one row per gate with exit status, contains the
AS-1/AS-2 accounting) or label G8 a reviewer checklist rather than a done gate.

---

## Per-r1-finding verification (independent)

Legend: **Genuinely fixed** = the current text resolves the defect; **Partial** = part of the defect remains;
**Not fixed** = defect remains as described; a rejection would be listed as accepted/rejected.

| SR1 | Writer disposition | My verification (spec lines read; commands/sources reproduced) | Status |
|---|---|---|---|
| **SR1-001** | Fixed | Family-A exemption is genuinely implemented and consistently stated: §2.3 :216–224, §2.4 :273–278, §4.4 :422, §4.5(5) :453–456, SD-005 :598, T-008 :727, MV-001 :792, G3 :854–865, G5#5 :898–900, §3.1 :311, SD-006 :599. G5#5 is exemption-aware and its exact-file assertion makes deletion fail (base run: line1 rc=0, line2 rc=1 because guard absent — correct post-build semantics). **However the same defect class remains for family B** (T-003 :722, §4.5(4) :451–452, §4.4 :423, G5#3 :890 → SR2-001); the claim "no gate contradicts another" is false. | **Partial** (family A fixed; family B blocks) |
| **SR1-002** | Fixed | R-007 :140 now has the live-session scope + store-acceptance + failure-surfaced wording in (ii), matching approved contract R-003/R-007/R-010 (`docs/transcription-history-spec.md:156,160,163`). Clause (iii) still lacks the qualifier → SR2-003. | **Partial** |
| **SR1-003** | Fixed | R-007 :140 (iv) now states "History is presented as a **tab inside the existing main window**"; `DEC-061` at `.hai/state.yaml:897–900` is exactly that. | **Genuinely fixed** |
| **SR1-004** | Fixed | §4.3 closing rule :400–404 is scoped to "**product source**" and defers to §4.4's Applies-to column; family C explicitly not scanned in the test target (:404, :424). Reproduced `grep -rn 'NSText\.' Tests/EchoTests` = 5 (all `EchoMainMenuTests.swift:16,23,24,25,26`), `sendAction(` = 7. | **Genuinely fixed** |
| **SR1-005** | Fixed | Complete 24-token family-A map per allowed file with explicit zeros (§4.3 :395–398; §4.5(2) :446–447; SD-003 :596). Family A gained `setData(`, `setPropertyList(`, `propertyList(forType:`, `availableType(from:`, `canReadObject(`, `canReadItem(`, `pasteboardItems`, `changeCount`, `prepareForNewContents(`, `releaseGlobally(` (:422); reproduced full-24-token grep = exactly 5 hits, so all ten are ×0 at base. Whitespace-insensitive matching + original-line map: §4.4 :415–418, SD-013 :606, ASM-L4 :579, T-006 :725. | **Genuinely fixed** |
| **SR1-006** | Fixed | §4.3 AS-1/AS-2 now require brace-matched span containment and exact occurrence counts (:397–398); §4.5(3) :448–450, T-001 :720, T-006 comment-beside-no-op fixture :725, SD-003 :596. Reproduced `copyTextToPasteboard` occurrences in `MainPageRuntime.swift` = 3 (decl :63, call :364, closure label :522); AS-2 span 522–526 contains :523–525. | **Genuinely fixed** |
| **SR1-007** | Fixed | R-003 traced to `DEC-010`/`H1` only + INT-018 contract R-009 as realization (:136); R-008 drops `DEC-031/032/042`, listed as design-process in §2.2 :180–183 (:141 cites behavioural DECs only); R-007 drops `DEC-070`/`INS-009`, disposed at §2.2 :169–174; R-002 failure clause labelled preserved merged behaviour (:135, :206–209). New over-citation instances remain in (v)/(vi) → SR2-004. | **Partial** |
| **SR1-008** | Fixed | R-005 :138 quotes `DEC-066` with "**from dictation**" and rests the whole-product *write* claim on INT-014's project-scoped statement; §2.2 :154–168 says the same and labels the product-wide *read* ban as SD-012 (read scope) with H51 as evidence; SD-012 :605. Reproduced the records at `.hai/state.yaml:854–876` and H46/H51 at :442–486. | **Genuinely fixed** |
| **SR1-009** | Fixed | G6 :918 now uses six stale-promise phrasings (incl. "restored after insertion", "previous clipboard"); reproduced exit 1 at base → `!` green. T-010 :746–751 and MV-006 :797 make the "state or imply" half a fixed-format reviewer read; `docs/troubleshooting-permissions.md:37` is explicitly permitted (:926–931) and is a correct negated sentence. | **Genuinely fixed** |
| **SR1-010** | Fixed | SD-010 :603 says exactly one added line inside the existing bullet, carrying both the suite name and the `swift test` agreement, and "no other AGENTS.md line may mention `PasteboardInvariantTests`"; §3.1 row 2 :312 same; G6 :921 asserts count 1; G7 expected :952–953 expects a one-line AGENTS.md diff. Reproduced base: `grep -c 'PasteboardInvariantTests' AGENTS.md` = 0, `grep -c 'Clipboard convention'` = 1 at line 154. | **Genuinely fixed** |
| **SR1-011** | Fixed | R-001 authority column :134 names `SD-008` for the macOS-product boundary and RX-2; §2.3 :228–236 states the boundary decision; SD-008 :601; RX-2 :975–976. Reproduced `Package.swift` has exactly one executable target + one test target; `ios/` XcodeGen; one `UIPasteboard` at `ios/Echo/ContentView.swift:69`. | **Genuinely fixed** |
| **SR1-012** | Fixed | G7 expected :954–956 now says four in `SpeechService.swift` (:123, :138, :239, :254), the other three `Transcriber.swift:376`, `GeminiTranscriber.swift:73/88`; numeric expectation 7. Reproduced exactly those seven, total 7. | **Genuinely fixed** |
| **SR1-013** | Fixed | F-003 :488 now names `.historyCopyRequested` (`AppStore.swift:76`, reduced :102) → `.copyHistoryText(entry)` (:21, emitted :103) consumed at `MainPageRuntime.swift:357`. Reproduced all five locations. | **Genuinely fixed** |
| **SR1-014** | Fixed | §10.3 :773–777: guard writes nothing; T-005 fixtures only under run-owned `TestPaths.root`; matches §4.2 :386. | **Genuinely fixed** |
| **SR1-015** | Fixed | §2.2 meta-claim softened to "every record this spec uses, and every record it excludes" (:150) and the remaining intents/decision ranges enumerated at :194–198 (INT-001, INT-002, INT-004, INT-007, INT-008, INT-011, INT-012, INT-006 `DEC-024…028`). I verified all 15 intents / 64 decisions are either traced or explicitly disposed. | **Genuinely fixed** |
| **SR1-016** | Fixed | §2.2 :180 now says INT-009 "(`DEC-029`–`DEC-032`, `DEC-035`–`DEC-043`, `lifecycle: active`)"; `DEC-033`/`DEC-034` remain under INT-010 (:184–187). Verified against `.hai/state.yaml:682–771`. | **Genuinely fixed** |

No r1 finding was a reasoned rejection, so there is no rejection to accept or reject.

---

## Independently verified trace coverage (R → authority)

I read every cited `.hai` record in full (state is 1238 lines; all `human_approved` and `agent_context` records read).
Every ID cited exists; no fabricated `INT-*`/`DEC-*`/`INS-*` ID found.

| R | Claimed authority | Verdict after reading the records |
|---|---|---|
| R-001 | INT-014 statement (project scope), DEC-055; dictation read rule DEC-066; read scope SD-012; boundary SD-008 | **Covered.** Statement/DEC-055/DEC-066 real; whole-product *read* ban and macOS boundary are honestly labelled SD-012/SD-008 (stricter, disclosed). |
| R-002 | DEC-067, INT-018 DEC-069; failure reporting = preserved INT-018 contract R-009 | **Covered.** `DEC-067` (`.hai:872–876`) and `DEC-069` (:912–916) support the explicit tile Copy; failure reporting correctly not claimed as a `.hai` DEC. |
| R-003 | INT-003 DEC-010 + H1; preservation realisation = approved INT-018 contract R-009 | **Covered.** `DEC-010` (`.hai:550–552`) + `H1` (".hai:15–20") support the credential-field Paste requirement; render records dropped. |
| R-004 | INT-006 DEC-023, INT-010 DEC-033 | **Covered.** `DEC-023` (`.hai:625–629`) is the Services mechanism; `DEC-033` (:762–766) is the gating context; the read itself is preserved merged behaviour. |
| R-005 | INT-014 statement write clause, DEC-066 (dictation-scoped) | **Covered** for the write invariant; read part correctly SD-012. `DEC-066`'s "every" is quoted with its dictation scope. |
| R-006 | DEC-055, DEC-066 | **Covered** (`DEC-055` `.hai:862–865`, `DEC-066` :866–871). |
| R-007 | INT-018 DEC-059/060/061/062/068/069; INT-014 DEC-066/067; (ii)/(iii) mirror contract R-003/R-007/R-010 | **Covered** for the behavioural clauses (all cited DECs real: `.hai:887–916`). (v) no-overwrite and (vi) no-transcript-logging trace to the contract's disclosed agent constraints (SD-005/SD-014), not to human DECs → SR2-004. |
| R-008 | INT-009 DEC-029/030/035/036/037/038/039/040/041/043; INT-010 DEC-034 | **Covered** (`.hai:682–753`, :767–771); design-process DEC-031/032/042 correctly excluded and disposed. |
| R-009 | INT-013 DEC-049/050/051 | **Covered** (`.hai:822–837`): non-blocking Test, persisted receipt, permission re-read. |
| R-010 | INT-005 DEC-020/021/022 | **Covered** as a documentation-currency rule (`.hai:604–616`); the clipboard-specific wording is supplied by INT-014's DECs, which are not cited here — minor under-citation only, no untraced requirement. |

**Authority-record coverage of every applicable human-approved record** (read directly in `.hai/state.yaml`):

- INT-014 (statement :857–859, `H46`/`H51` :442–486, DEC-055/066/067 :862–876) → R-001/R-002/R-005; fully covered.
- INT-018 (DEC-059…062 :887–905, DEC-068/069 :906–916, DEC-070/INS-009 :917–925, evidence H49/H50/H51 :458–486) →
  R-002/R-007 and §2.2 disposition (issue #8 satisfies DEC-070/INS-009 — verified read-only).
- INT-003 DEC-010 (:550–552) + H1 (:15–20) → R-003; DEC-011–017 (:553–580) explicitly untouched context.
- INT-009 DEC-029–032, 035–043 (:690–753) → R-008; :180 correct range.
- INT-010 DEC-033/034 (:762–771) → R-004/R-008.
- INT-013 DEC-049–051 (:822–837) → R-009; DEC-052–054 (:838–852) explicitly out of scope.
- INT-005 DEC-020–022 (:604–616) → R-010.
- INT-006 DEC-023 (:625–629) → R-004; DEC-024–028 (:630–648) disposed.
- INT-001 DEC-001–004, INT-002 DEC-005–009 (incl. DEC-008), INT-004 DEC-018/019, INT-007 INS-001/002,
  INT-008 INS-003–006, INT-011 DEC-044–046, INT-012 DEC-047/048 — enumerated in §2.2 :194–198 as read/not relied on;
  I read them and confirmed none is clipboard-normative (INT-002 DEC-008 is the release-rule neighbour; E-003 owns it).
- Non-authority handling verified: `ASM-009` (`.hai:1137–1145`) used only as soft with consequences and no `R-*` trace;
  `RES-014`/`RES-015` (`.hai:1041–1062`) context only; `RES-018`/`RES-019` other intents; `OBS-*` incl. OBS-007 (rc.2)
  never authority; `ACT-*` not instructions; the single `open_questions` entry (:1233–1237) untouched.
- Spec-local assumptions `ASM-L1`…`ASM-L4` (:576–579) are labelled not-`.hai`, soft, with consequences. No `ASM-*`
  upgraded anywhere.

## Escalation audit (E-001, E-002, E-003)

- **E-001 (INT-014 lifecycle closure)** — genuinely human-owned: `lifecycle: active` lives in `human_approved`
  (`.hai:854–856`), the spec does not edit `.hai`, and the three options have consequences. No silent resolution. ✔
- **E-002 (GitHub issue #4)** — verified read-only myself (no mutation):
  `gh issue view 4` → number 4, title "fix: dictation must not overwrite the user's clipboard", state **OPEN**, labels
  `bug`, `priority: 1`, milestone `v1.0.0`; body literally contains "The clipboard-only fallback stays available" and
  "the previous clipboard contents are restored after insertion where possible", exactly as the spec quotes.
  `gh issue view 8` → OPEN, milestone `v1.0.0` (supports the DEC-070/INS-009 disposition). Options require mutation, which
  the run is not authorized to perform. ✔
- **E-003 (release verification)** — genuinely human-owned (install/TCC/live-provider authorization). Option (c)'s claim
  that INT-018's live evidence came from an isolated preview bundle matches `devlogs.md:440–442` (`com.echo.int018test`,
  `CFFIXED_USER_HOME=/tmp/int018-live/home`, 2026-10-31). No shipped-build claim is made. ✔
- Nothing else is silently resolved at human level; `ios/` (SD-008/RX-2), RESEARCH staleness (SD-009/RX-1) and
  `.hai/project.json` staleness (RX-3) are disclosed agent decisions/residuals, not escalations.

## Scope / other-spec / diff audit

- Exactly one canonical spec for this run; `spec.md` (INT-009), `docs/transcription-history-spec.md` (INT-018, sha
  `67b28711…` matching its `SPEC_APPROVED` evidence) and `docs/speak-with-echo-spec.md` are unmodified. `git status`
  shows only the new untracked spec. ✔
- No duplicate canonical contract: §2.4 references the merged INT-018 contract and defines only what INT-014 still owes;
  the transcript-history spec itself defers the "INT-014-wide audit claim" (`docs/transcription-history-spec.md` §1 and
  §2.2, verified), which is what this spec supplies. ✔
- Deliverables are bounded (§3.1): one guard suite, one AGENTS.md line, one evidence document, one devlogs entry, zero
  `Sources/**` changes. No unrelated refactor, no dependency/target/iOS change, no `.hai` write, no GitHub mutation, no
  release. ✔
- All 12 required spec sections exist: §1 purpose/non-goals, §2 traceability+requirements, §3 architecture, §4 data
  model/I/O/validation/state, §5 flows, §6 interface sketch, §7 assumptions+SD log, §8 escalations, §9 use cases, §10
  automated tests, §11 manual checklist, §12 done gates. ✔

---

## Commands I ran (independent measurements at base `8bad157`)

All from `cd <worktree_root>` unless noted. (The harness intermittently lost the worktree path for a spawn; retried
until the `cd` succeeded, and where noted used `--package-path "$PWD"`.)

| Check | Command | Result |
|---|---|---|
| identity | `python3 …/worktree.py verify --worktree-root "$PWD"` | matching identity, `source_changes: []` |
| spec hash/lines | `shasum -a 256 docs/clipboard-free-dictation-spec.md; wc -l` | `6a477884…42caf`, **998** (both claimed values match) |
| state hash | `shasum -a 256 .hai/state.yaml` | `02aacad0…1581` (matches) |
| validator | `cd <source>/.hai && npx tsx scripts/validate-state.ts <worktree>/.hai/state.yaml` | exit 0, counts as quoted in the header |
| HEAD / dirty | `git rev-parse HEAD; git status --porcelain` | `8bad157…`; only `?? docs/clipboard-free-dictation-spec.md` |
| source files | `find Sources/superwhisper -name '*.swift' \| wc -l` | **22** |
| test files | `ls Tests/EchoTests/*.swift \| wc -l` | **27** |
| files containing `func test` | `grep -l 'func test' Tests/EchoTests/*.swift \| wc -l` | **26** (27 files = 26 suites + `TestPaths.swift` helper) |
| test methods | `grep -rhoE 'func test[A-Za-z0-9_]+' Tests/EchoTests/*.swift \| wc -l` | **328** |
| XCTest list | `swift test list --package-path "$PWD" \| grep -c '/test'` | **328** (G4's list==executed baseline holds) |
| family A product | 24-token `grep -rnE …` from G5's `PAT_A` | **5 hits / 2 files**: `AppDelegate.swift:119 NSPasteboard`, `:121 string(forType:`; `MainPageRuntime.swift:523 NSPasteboard`, `:524 clearContents(`, `:525 setString(`; all other 20 tokens ×0 |
| family A tests | same 24-token pattern over `Tests/EchoTests` | **0** |
| family B | `grep -rnE 'maskCommand\|kVK_ANSI_V\|osascript\|NSAppleScript\|dlsym\|NSClassFromString' Sources/superwhisper Tests/EchoTests` | **0** (exit 1) |
| family C product | `grep -rn 'NSText\.' Sources/superwhisper`; `grep -rn 'NSSelectorFromString'` | `NSText.` ×4 (`EchoMainMenu.swift:92,97,102,107`); `NSSelectorFromString(` ×2 (:81 undo:, :86 redo:) |
| family C tests | `grep -rn 'NSText\.' Tests/EchoTests \| wc -l`; `grep -rn 'sendAction(' … \| wc -l` | **5** (all `EchoMainMenuTests.swift:16,23,24,25,26`); **7** |
| dispatch tokens product | `grep -rn 'sendAction(\|NSApp\.sendAction\|perform(#selector(NSText\.' Sources/superwhisper` | **0** |
| catch sites | `grep -rnE '\bcatch\b' Sources/superwhisper`; sum via `grep -rc` | **7**: SpeechService :123,:138,:239,:254; Transcriber :376; GeminiTranscriber :73,:88 |
| G5#1–#4 | the documented `test`/`!` commands verbatim | **all exit 0** |
| G5#5 | `test -z "$(grep -rnE "$PAT_A" Tests/EchoTests …)"`; exact-file `test` | line1 **rc=0**; line2 **rc=1** at base (guard absent) — consistent with the gate being post-build |
| G5#6 | `grep -rn 'pbcopy\|pbpaste\|NSPasteboard' scripts \|\| echo "scripts: none"; grep -rn 'UIPasteboard' ios` | `scripts: none`; exactly `ios/Echo/ContentView.swift:69` |
| G6 base | six-phrase tripwire `! grep -rniE …`; `grep -c` counts; `test -f docs/evidence/INT-014/clipboard-audit.md` | tripwire **rc=0** (grep exit 1 → `!` green); suite mentions **0**; `Clipboard convention` **1** at `AGENTS.md:154`; evidence file absent (post-build) |
| G7 catch | `grep -rcE '\bcatch\b' Sources/superwhisper \| awk …` | **7** |
| `Package.swift` | read | one `.executableTarget(name:"Echo", path:"Sources/superwhisper")` + one `.testTarget`; no external deps |
| `swift --version` | | **6.2.3** |
| CI/lint | `ls .github .swiftlint.yml .swift-format` | none (spec's claim accurate) |
| `ios/` boundary | `head ios/project.yml`; `grep -rn 'UIPasteboard' ios` | XcodeGen spec; one site `ios/Echo/ContentView.swift:69` |
| `scripts/**` | `grep -rni 'pasteboard\|pbcopy\|pbpaste' scripts` | none (exit 1) |
| `project.json` | `grep -n revision`; `grep -n '"id": "cap.insert"\|sys.text_paster\|constraint.post_event"'` | `"revision": 7` (line 8); node ids at :121/:312/:501 with clipboard-first descriptions at **:124/:315/:504** (as cited) |
| delta tooling | `ls .hai/scripts`; `cat .hai/package.json` | no observed-IR delta/apply tool (fetch-session, fetch-dsh-session, render-state, validate-state, verify-quotes, state-file) |
| RESEARCH staleness | `awk 'NR==12\|\|NR==39\|\|NR==88' docs/RESEARCH_superwhisper_echo.md` | exactly the clipboard-first text cited by SD-009/RX-1; header `Generated: 2026-08-12` |
| devlogs | `grep -n '328' devlogs.md`; `grep -n 'int018test\|isolated preview' devlogs.md` | `328/328` at :436; manual/live validation on isolated preview bundle at :440–442 |
| issue facts (read-only) | `gh issue view 4 --json …`; `gh issue view 8 --json …` | exactly as E-002 claims (OPEN, bug/priority:1, v1.0.0; QUOTED body); #8 OPEN, v1.0.0 |
| INT-018 approval | `shasum -a 256 docs/transcription-history-spec.md`; `cat docs/evidence/INT-018/spec-approved.json` | spec sha `67b28711…` = approved hash; `SPEC_APPROVED`, draft 3 |
| **G5#3 simulation** | faithful guard shape in `/tmp/r2sim/Tests/EchoTests/`; `! grep -rnE 'maskCommand\|…' …` | **rc=1** (gate RED; matches at guard lines 6–7) → **SR2-001** |
| **G3 simulation** | guard with T-006's named `NSPasteboard.general` fixture; `! grep -nE 'NSPasteboard\.\|…'` | **rc=1** (G3 RED; match at fixture line) → **SR2-002** |
| guard pre-existence | `ls Tests/EchoTests/PasteboardInvariantTests.swift` | absent (correct: post-build deliverable) |

I did **not** run post-build G2/G3/G4/G5 as green gates (the guard suite and evidence document do not exist yet); the
base-commit reproductions above are what the spec can be held to before the build.

---

## What is solid (the parts a PASS could rest on after SR2-001 is fixed)

- Authority integrity: real state hash, `captured_through: seq-1482`, validator output reproduced, no `.hai` write, no
  GitHub mutation, no commit; one canonical spec; other intents' specs unmodified.
- All applicable human records covered or explicitly disposed without weakening; `ASM-*`/`RES-*`/`OBS-*`/`ACT-*` never
  hardened; the E-001/E-002/E-003 questions are genuine, bounded and unresolved.
- The family-A enforcement design is now a real, non-vacuous, fail-closed guard shape: 24-token accounting with explicit
  zeros, containment spans, whitespace-insensitive matching, discovery floors, one-file exemption identified by
  `#filePath`, no-AppKit/no-qualified-access narrowing, G3/G5#5 exemption-aware, and the base measurements reproduce.
- Contract completeness: explicit I/O/state/validation/failure tables (§4.1/§4.2/§4.5/§4.6), F-001…F-006,
  UC-001…UC-012 (including discovery failure, new/removed site, no-op sink, copy failure, exemption abuse), T-001…T-010
  mapped to R/UC and executable offline, honest manual split (MV-003/004/005 NOT RUN), and G0–G9 with base-verifiable
  measurements.
- The scope discipline is correct: product source frozen, deliverables minimal, residual disclosures (RX-1/RX-2/RX-3)
  honest.

## Round-3 condition

Fix **SR2-001** (required) by making family-B test-target purity and G5#3 exemption-aware exactly as family A now is, and
update the T-003/§4.5(4)/§4.4 wording and the disposition claim so no gate contradicts another. Address the SR2-002..006
WARNs (R-007(iii), R-007(v)/(vi) trace attribution, G2/G4 exit-status capture, enumerate scope) and the NITs as the
writer sees fit. Then a fresh independent reviewer re-audits draft 3 against the same state hash
(`02aacad0…`, `captured_through: seq-1482`). Do not widen scope, do not edit `.hai`, do not resolve E-001/E-002/E-003.
