# INT-014 canonical spec — independent SPEC_REVIEW, round 3

Role: **SPEC_REVIEWER** (fresh context; did not write this spec and did not write the r1/r2 reviews).
Skill contract: `hai-spec-loop` SPEC_REVIEWER. Authority: `<worktree>/.hai/state.yaml`, read directly.
Everything accepted below comes from files I read and commands I ran myself in the worktree or in a simulated
post-build tree I built outside it (`/tmp/int014-r3-check/`). I did not use the writer's revision summary,
disposition table or claimed harness results as evidence; I re-read the spec text and reproduced the measurements.

## Workspace and artifacts audited

```yaml
source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-014-clipboard-free-dictation
branch: hai/INT-014-clipboard-free-dictation
base_commit: 8bad157739290616465261d392de7fe1f9598d83
session_id: session-c11badf8-8348-41a2-9581-a3e6c5c96d42   # prior provenance session-645abfef-… retained in state
```

- Worktree verifier (`python3 …/worktree.py verify --worktree-root "$PWD"`): matching identity, **`source_changes: []`**
  (run at the start and again at the end of this review).
- Spec: `docs/clipboard-free-dictation-spec.md` — recomputed sha256
  **`777a9ae4667e6b83e4e090f03c8fe28e38e24671a483ad5bd4f07501bc9f0a8c`**, **1190 lines** — both match the claimed values.
- State: `.hai/state.yaml` — recomputed sha256
  `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581` (matches); `captured_through: seq-1482`.
  Validator (`cd <source>/.hai && npx tsx scripts/validate-state.ts <worktree>/.hai/state.yaml`): exit 0,
  `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions,
  53 evidence, 1 open questions`.
- `git rev-parse HEAD` = `8bad157739290616465261d392de7fe1f9598d83`; `git status --porcelain` = only
  `?? docs/clipboard-free-dictation-spec.md`. I changed no tracked file, created no commit, pushed nothing.
- r1 review (`logs/…/spec-review-r1.md`, 437 lines) and r2 review (`logs/…/spec-review-r2.md`, 394 lines) read as a
  list of things to re-verify, never as evidence.

---

# VERDICT: PASS

The decisive r2 blocker is genuinely fixed, not cosmetically patched: the single §2.3 exemption rule is now applied to
**both** family A and family B in §2.3/§4.4/§4.5(4)/§4.5(5)/T-003/T-008/SD-005, and **G5 commands 3 and 5 are
exemption-aware** (filter the one exempt file, then exact-filename equality) — I reproduced G5 green with a faithful
guard and red when a family-B token is added to another test file. I extracted the §12 gate blocks **from the spec's own
text**, materialised a faithful post-build tree and ran all ten gates: **10/10 rc = 0**, with the documented expected
outputs achievable, and **16 of the 17 documented negative controls rc = 1** (the 17th, C16, is not reproducible as
described; see SR3-006). No `HUMAN_ESCALATION` exists: E-001/E-002/E-003 are genuinely human-owned and unresolved, and
no human-approved record is contradicted, weakened, omitted or hardened. The findings below are all `WARN`/`NIT`
(builder-friction and enforcement-hardening items); none requires a human decision and none makes the documented gates
unsatisfiable.

---

## 1. Per-r2-finding verification (independent)

| r2 finding | Writer disposition | How I verified it | Verdict |
|---|---|---|---|
| **SR2-001** `SPEC_BLOCKER` — family-B purity vs G5#3 | Fixed as a class via one exemption rule | Re-read §2.3 :308–334, §4.4 family-B row :534, §4.5(4) :568, §4.5(5) :571–574, T-003 :849, SD-005 :724; all now say "zero **outside the one exempt guard file**". Built the faithful guard (token tables as string literals) in a post-build tree: **G5 rc = 0** (:1053–1074); then added `event.maskCommand` to `MainPageViewTests.swift` → **G5 rc = 1** (control C3); added `UIPasteboard.general` to `MainPageIntegrationTests.swift` → **G5 rc = 1** (C11). G5 no longer contradicts a faithful guard. | **Genuinely fixed** |
| **SR2-002** `WARN` — qualified-access ban vs T-006 fixture | Exemption stated by call syntax; literals stripped before token checks | The draft-2 `NSPasteboard\.\|UIPasteboard\.\|pasteboard\.` ban is gone; G3 now strips with `perl -0pe "$PERL_STRIP"` (:1018) and T-006's fixture is the string literal `let planted = "let pb = NSPasteboard.general"`. With that literal present in my guard, **G3 rc = 0**; with the same text as code (`let hidden = NSPasteboard.general` appended) **G3 rc = 1** (C6). | **Fixed for family tokens** — the same defect class survives for the `import AppKit` assertion itself → **SR3-001** |
| **SR2-003** `WARN` — R-007(iii) unqualified saved claim | Store-acceptance qualifier added | Read R-007(iii) :229: "reported as saved to history **only when the store accepted it** … when the store did not accept it, (ii)'s no-saved-claim rule governs and the failure is surfaced … the combined case names both the insertion failure and the save failure and never claims a save (approved INT-018 contract UC-013)". Checked the approved contract: R-007 :160, R-010 :163, UC-013 :725 say exactly that. | **Genuinely fixed** |
| **SR2-004** `WARN` — R-007(v)/(vi) over-cite `.hai` DECs | Re-attributed to contract SD-005 / SD-014 | R-007 authority column :229 now says "(v) is that contract's disclosed SD-005 constraint and (vi) its SD-014 rule, both agent-owned and explicitly not human instructions"; §2.2 :295–301 states the same. Verified in `docs/transcription-history-spec.md`: R-010 :163 explicitly says the no-overwrite guarantee "is the disclosed SD-005/§4.1 safety constraint … **not a new human instruction**"; SD-014 :652 is the no-transcript-logging rule. No `.hai` DEC states either clause. | **Genuinely fixed** |
| **SR2-005** `WARN` — vacuous `swift test` exit status | `if`-capture + `set -e` + `absent` helper | G2 :990–998 and G4 :1033–1042 redirect to `"$TR/guard.log"`/`"$TR/full.log"`, capture `swift test`'s own rc inside `if`, then `test "$rc" = 0`; preamble :950 sets `set -e`; `absent()` :954 passes only on rc 1. Reproduced the whole class: **C14** (stub `swift test` fails) → **G2 rc = 1**; all the previously-masked intermediate-failure controls C1/C2/C4/C5/C10 → rc 1; the `!`-inversion controls C6/C9 → rc 1; stripped greps run on a temp file. | **Genuinely fixed and extended** |
| **SR2-006** `WARN` — `enumerate` required both allowed-site files | Scope-local validation only | §4.2 `enumerate` row :489 now validates root/scope existence, readability and "that scope's own floor"; explicitly says "**The allowed-site files are deliberately not an `enumerate` condition** … asserted by the product allowed-site check (T-001/§4.5(3))". §4.5(1) :558–562 says the same. T-005 :851 still carries the ambiguous phrase "including both allowed sites" → **SR3-008 (NIT)**. | **Genuinely fixed**; one stale phrase |
| **SR2-007** `NIT` — off-by-one spans | 119–124 and 274–276 | `AppDelegate.swift` 119 (`@objc func speakSelection(`) … 124 (`}`), `runSpeak` at 126 — span **119–124** correct. `DictationController.swift` 274 (`outputText: { text in`), 275 (`TextPaster.insertAtCursor(text)`), 276 (`},`) — **274–276** correct. Both re-measured by line-numbered `sed`. | **Fixed (verified)** |
| **SR2-008** `NIT` — family-C "anywhere/everywhere" | "anywhere in the product source" | §4.4 family-C row :535 and §4.5(4) :569–570 now scope the selector-string ban to "**in the product source**"; G5#4 and T-003 scan the product only. | **Fixed (verified)** |
| **SR2-009** `NIT` — G8 not executable | Executable G8 | G8 :1142–1153 now runs seven checks on the evidence document. On my materialised evidence document in the required shape: **G8 rc = 0**; deleting the document → rc 1 (C12); deleting one gate row → rc 1 (C17); replacing a row's rc with `PENDING` → rc 1 (C13). | **Fixed (verified)** |
| **SR1-001** (r2: Partial) | Completed in r3 | Family-B half is fixed by the same single rule; the family-A half was already fixed in draft 2 and still holds (G5#5 exemption-aware, G3 no-call rule). The draft-2 "no gate contradicts another" claim is explicitly withdrawn at :11–12 and :63. | **Completed** |
| **SR1-002** (r2: Partial) | Completed via SR2-003 | R-007(ii) live-session/store conditions still present; (iii) now qualifier-complete (see SR2-003 row). | **Completed** |
| **SR1-007** (r2: Partial) | Completed via SR2-004 | R-003 traced to `DEC-010`/`H1` only (+ contract R-009 as realization); R-008 lists behavioural DECs only and disposes of `DEC-031/032/042` as design-process; R-007(v)/(vi) re-attributed (SR2-004); R-002 failure reporting labelled preserved merged behaviour. No remaining over-citation found. | **Completed** |

No r1/r2 finding was a reasoned rejection, so there is no rejection to accept or reject.

---

## 2. Independent reproduction of the claimed self-consistency harness

### 2.1 Method

I did **not** reuse the writer's tree or harness. Outside the worktree:

1. `git archive HEAD` of the run worktree at `8bad157` → `/tmp/int014-r3-check/tree` (real 22 product sources,
   27 test sources, real `.hai/state.yaml`, real docs), plus the canonical spec file; `git init` + one base commit so
   G7/G9 diff commands are real.
2. Materialised the **intended post-build diff**: `Tests/EchoTests/PasteboardInvariantTests.swift` as a structural
   replica of the §6 sketch — 8 `func test` methods, the 24-token family-A table, 6-token family-B table, family-C
   literals, `#filePath` self-exemption, `minimumProductSourceFiles`/`minimumTestSourceFiles`, both allowed-site contexts
   as literals, the T-006 planted-site literal (`"let pb = NSPasteboard.general"`), no `import AppKit`, no
   `XCTSkip`/`XCTExpectFailure`; plus **one** added `AGENTS.md` line inside the existing clipboard-convention bullet,
   `docs/evidence/INT-014/clipboard-audit.md` in the G8 shape (10 gate rows, 2 AS rows, RX-1/2/3, E-001,
   MV-003/`NOT RUN`), and a `devlogs.md` entry.
3. Extracted the §12 **preamble and all ten gate blocks from the spec text itself** (fence-aware extraction; only the
   `WT` line was re-pointed at the simulated tree, exactly as the spec's own harness contract says). The G0 verifier
   line was replaced by an echo (the simulated tree is not a registered worktree) — the rest of G0 ran verbatim.
   G1/G2/G4 used a `swift` stub (compile/execute cannot be simulated honestly without writing the build), exactly the
   limitation the spec discloses at :81–87; my stub emits `Build complete!`, `Executed 8 tests, with 0 failures`, and a
   `swift test list` of 336 lines. G3, G5, G6, G7, G8, G9 ran **verbatim**.
4. Ran every block as its own `bash` process with the preamble (`set -e`, `absent`, `PAT_A/B/C`, `EXEMPT`,
   `PERL_STRIP`); the block's own exit status is the recorded rc.
5. Ran all 17 documented negative controls by mutating the tree, re-running the named gate and restoring the tree.

Independently of the simulation, I measured on the real worktree: `swift test list | grep -c '/test'` = **328**
(so G4's `≥ 336` post-build target is achievable), 22/27 file counts, 328 test methods, 5 family-A hits in 2 product
files, 0 family-A/B in the test target, family-C counts 4/2 in `EchoMainMenu.swift` and 5/7 in the test target, and the
7 pre-existing `catch` sites.

### 2.2 The ten gate blocks

| Gate | What ran | Expected (spec) | Actual (mine) | rc |
|---|---|---|---|---|
| G0 | verifier line → echo (tree not registered); git/state/validator verbatim | identity + sha `02aacad0…` + validator exit 0 | sha `02aacad0…1581`; validator output byte-identical to the spec's quoted line; HEAD is my local base commit (expected: `8bad157…` or orchestrator-accepted later commit — not exercised) | **0** |
| G1 | `swift build` (stub) | exit 0 | `Build complete!` | **0** |
| G2 | `swift test --filter` (stub), `if`-captured rc, count parsed | rc 0 and parsed count 8 | `Executed 8 tests, with 0 failures`, parsed 8 | **0** |
| G3 | verbatim (perl strip, literal presence, no-call rule, floors/contexts) | all checks pass | 8 methods, literals present, no code tokens, contexts present | **0** |
| G4 | `swift test` + `swift test list` (stubs) | rc 0, count ≥ 336, list == executed | 336 executed, list 336 | **0** |
| G5 | verbatim (families A/B/C, exemption-aware, 5 product hits in 2 files) | every assertion passes | all pass; `scripts: none`; exactly one `ios/` line | **0** |
| G6 | verbatim (six-phrase tripwire, AGENTS counts, evidence file) | every assertion passes | tripwire absent; suite name ×1; convention ×1 | **0** |
| G7 | verbatim (diff scope, protected paths, catch floor 7, no product change) | only allowed files changed; catch 7 | only AGENTS.md/devlogs.md/guard/evidence; catch 7 | **0** |
| G8 | verbatim (10 gate rows all rc 0, 2 site rows, RX/E/MV presence, no placeholder) | all seven checks pass | all pass | **0** |
| G9 | verbatim (state sha, no `.hai` diff) | sha unchanged, 0 `.hai` diffs | unchanged, 0 | **0** |

**Conclusion:** the writer's core claim — "all ten gate blocks green against a simulated post-build tree" — is
**reproducible**. The commands are executable as written, their variables are defined in the preamble, the expected
outputs are achievable post-build, and the exit codes are not vacuous (see the controls). Two caveats are findings
below: G5 is not standalone-executable (SR3-002), and one gate's acceptance depends on an unstated formatting
constraint on the guard file (SR3-001).

### 2.3 The seventeen negative controls

| # | Mutation (mine) | Gate | claimed | mine | Verdict |
|---|---|---|---|---|---|
| C1 | delete `PasteboardInvariantTests.swift` | G3, G5 | 1,1 | **1,1** | red as claimed |
| C2 | `pasteboard.changeCount` in `DictationController.swift` | G5 | 1 | **1** | red |
| C3 | `event.maskCommand` in `MainPageViewTests.swift` | G5 | 1 | **1** | red |
| C4 | second write `setData(` inside the AS-2 closure | G5 | 1 | **1** | red |
| C5 | delete the Services `string(forType:)` read | G5 | 1 | **1** | red |
| C6 | `NSPasteboard.general` as code inside the guard file | G3 | 1 | **1** | red |
| C7 | `import AppKit` in the guard file | G3 | 1 | **1** | red |
| C8 | delete the `maskCommand` literal from the token table | G3 | 1 | **1** | red |
| C9 | "copied to clipboard" in `README.md` | G6 | 1 | **1** | red |
| C10 | new test file containing a `catch` | G7 | 1 | **1** | red |
| C11 | `UIPasteboard.general` in `MainPageIntegrationTests.swift` | G5 | 1 | **1** | red |
| C12 | delete the evidence document | G8 | 1 | **1** | red |
| C13 | `PENDING` gate row in the evidence document | G8 | 1 | **1** | red |
| C14 | make `swift test` fail under G2's `if`-capture | G2 | 1 | **1** | red |
| C15 | family-A token in a comment of the guard file | G3 | 1 | **1** | red |
| C16 | "remove the guard's `#filePath` self-exemption" | G3 | 1 | **0** | **not reproducible as described** → SR3-006 |
| C17 | delete one gate row from the evidence document | G8 | 1 | **1** | red |

C16 detail: with a guard whose `#filePath` is also used to read its own file for T-008 (the natural way to implement
"after removing its string literals it contains none of the family tokens"), replacing the `exemptTestFile` derivation
with a hardcoded filename leaves `grep -n '#filePath' "$G"` (:1012) satisfied → **G3 rc = 0**. Only when *every*
`#filePath` occurrence is removed does G3 go red. So the claimed control does not prove what it says it proves, and
§2.3's "identified at runtime by its own `#filePath`, never by a hardcoded name" is not gate-enforced. Correcting G3 to
grep for the derivation (`URL(fileURLWithPath: #filePath)`) would fix it.

### 2.4 Additional probes (beyond the writer's harness)

| Probe | Command/form | Result |
|---|---|---|
| P1 guard with T-008's natural AppKit assertion | guard containing `XCTAssertFalse(code.contains("import AppKit"))`, G3 verbatim | **G3 rc = 1** (raw grep at :1013 matches the assertion's own literal) → SR3-001 |
| P1b same guard, repaired G3 (AppKit check moved to the stripped stream, after the perl line) | literal variant | **rc = 0**; a real `import AppKit` still gives **rc = 1** — repair is sound |
| P2 G5 run standalone (as the spec says the reviewer may) in a shell where `$TR` does not exist | G5 block only | **rc = 1**, `…/build/familyB-tests.txt: No such file or directory`; adding `mkdir -p "$TR"` → **rc = 0** → SR3-002 |
| P3 weaken the guard's own family-A table (drop `changeCount`, `setData(`) | G3, G5 | **rc = 0, rc = 0** — silent coverage loss → SR3-003 |
| P4 mask a real call with an unmatched quote in a guard comment (`// note: the "invariant …` / `let hiddenRealCall = NSPasteboard.general` / `// and restored"`) | G3 verbatim | **rc = 0** — perl strip swallows the code line → SR3-005 |
| P5 delete a baseline test method (`MainPageViewTests.testConstructorBuildsRetainedSetupWithoutPresentingAWindow`) | G7 verbatim | **rc = 0** — G7's protected-path list does not include `Tests/` → SR3-004 |
| P6 re-add `clearContents(`+`setString(` to the dictation path (`DictationController.swift`) | G5 verbatim | **rc = 1** — a genuine regression of exactly the kind DEC-055/DEC-066 forbid is caught |
| P7 symlinked directory inside a SwiftPM target | `swift build` on a probe package; `FileManager` enumerator; `grep -r`/`grep -R`; `find` | SwiftPM 6.2.3 **compiles** the sources (`Compiling app hidden.swift`, rc 0); Foundation enumerator, `grep -r/-R` and `find` (no `-L`) all **skip** the symlinked directory → SR3-007 |

---

## 3. Findings

### SR3-001 — `WARN` — G3's raw `import AppKit` occurrence check rejects the natural implementation of T-008's own no-AppKit assertion

**Location:** §12 G3 line 1013 (`absent grep -n 'import AppKit' "$G"`, raw file), §2.3(N) :316–320, T-008 :854,
§4.5(5) :571–574.

**Evidence (reproduced twice).** A faithful guard that implements T-008's required assertion in the obvious way:

```swift
XCTAssertFalse(code.contains("import AppKit"), "no AppKit import")
```

makes G3 red, because the assertion's own string literal is a raw-file match:

```
$ grep -n 'import AppKit' /tmp/int014-r3-check/tree/Tests/EchoTests/PasteboardInvariantTests.swift
339:        XCTAssertFalse(code.contains("import AppKit"), "no AppKit import")
$ absent grep -n 'import AppKit' "$G"   →  absent rc=1   →  G3 rc=1
```

The same guard passes G3 when the AppKit check is written as an import allow-list (I reproduced **G3 rc = 0**), and a
real `import AppKit` still fails either way (C7). So the gate is satisfiable, but only by a formulation the spec never
states; T-008 says the file "contains no `import AppKit`", which invites exactly the self-defeating literal. This is
the same defect class r2 raised in SR2-002 (a purity check whose required fixture/message collides with the check),
left unfixed for the AppKit half.

**Impact:** builder-fidelity friction: a correct guard can be rejected by G3, and a reviewer cannot distinguish "hidden
real import" from "the required assertion's own text". A competent builder will hit a red G3 on correct code and must
guess that the phrase may not appear even inside a literal/comment.

**Correction (one line, verified):** run the AppKit check on the stripped stream, next to the other stripped checks
(`absent grep -n 'import AppKit' "$TR/guard-code.txt"`, after the `perl` line). I verified this keeps C7 red (real
import survives stripping) and makes the natural assertion green. Alternatively state explicitly in §2.3(L)/T-008 that
the no-AppKit check must be implemented without the contiguous phrase (import allow-list).

### SR3-002 — `WARN` — G5 is not standalone-executable: it assumes `$TR` already exists, contradicting its "reviewer runs this" role

**Location:** §12 G5 :1050–1078 (no `mkdir -p "$TR"`, unlike G2 :992, G3 :1007, G4 :1035), G5 header :1048.

**Evidence.** With the post-build tree restored and `logs/` absent, running the G5 block alone (as the reviewer is told
to, and as a fresh shell would): **rc = 1** —

```
gates/G5.sh: line 25: …/build/familyB-tests.txt: No such file or directory
grep: …/build/familyB-tests.txt: No such file or directory
```

Adding only `mkdir -p "$TR"` at the top of the block (no other change) gives **rc = 0**. The writer's harness did not
expose this because its runner happened to run G2/G3 first, which create `$TR`.

**Impact:** a reviewer running exactly the documented gate on a clean shell records a false red (or a confusing
failure) although the product is clean; the gate's exit status depends on undocumented gate ordering, which §12's gate
contract does not state.

**Correction:** add `mkdir -p "$TR"` to the G5 block (one line), matching G2/G3/G4.

### SR3-003 — `WARN` — the guard's own token tables can be silently weakened without turning any gate red ("self-modifying allow-list" path)

**Location:** §12 G3 :1015–1016 (only two literal-presence checks), T-001 :847 ("complete 24-token map"),
§3.3 :454–463 (L1/L2 claim), SD-006 :725.

**Evidence.** I removed `"changeCount"` and `"setData(",` from the guard's `familyA` array (leaving 22 tokens) and ran
the documented gates: **G3 rc = 0, G5 rc = 0**. G3 only asserts that `NSPasteboard` and `maskCommand` appear; G5 uses
its own `PAT_A` and never inspects the guard. A future agent could therefore shrink the durable guard's coverage
(e.g. drop the `setData(`/`changeCount`/`pboardItems` detection that SR1-005 added) while every done gate stays green;
only a human reading the suite would notice. The writer's claim is limited to "no gate is satisfiable by deleting the
guard" (:54) — true (C1 red) — but §3.3's "L2 and L3 make silent removal visible" does not hold for silent
*weakening*, which is the more realistic regression for a durable guard.

**Impact:** the L1 durable guarantee (the intent's core deliverable) is weaker than the gates make it appear; the
independent L2 shell audit checks the product, not the guard's coverage.

**Correction:** have G3 assert the guard's coverage, e.g. loop over the 24 family-A tokens (and the 6 family-B tokens)
asserting each appears as a literal in the guard file — one additional loop in the gate block; or assert token-table
counts. That turns silent weakening red without weakening any existing control.

### SR3-004 — `WARN` — G7's automated protected-path list omits `Tests/`, so changes to baseline tests are not gate-enforced (preservation ledger)

**Location:** §12 G7 :1118 (`git diff HEAD --name-only -- Sources/superwhisper Package.swift ios scripts .hai spec.md
docs/transcription-history-spec.md docs/speak-with-echo-spec.md`), expected state :1128–1133, §10.2 :880–896,
`R-007`/`R-008`/`R-009`.

**Evidence.** I deleted one baseline test method
(`MainPageViewTests.testConstructorBuildsRetainedSetupWithoutPresentingAWindow`) and ran G7 verbatim: **rc = 0**. The
printed `git diff HEAD --stat` shows the modified test, but no assertion fails, and `git diff HEAD --name-only -- Tests`
is never checked. T-009's re-runs would still pass (a suite with one fewer test is still green), and G4's `≥ 336` can
be satisfied by compensating additions, so §10.2's "must not rename, delete, skip, disable or weaken any of the 328
baseline test methods" is only human-verified.

**Impact:** a preservation regression hidden in an existing test suite would not fail any gate; the "diff contains
only …" expected state is not fully automated even though §12 defines a gate as green only when the observed state
equals the expected state.

**Correction:** add to G7: `test -z "$(git diff HEAD --name-only -- Tests)"` (the new guard is untracked, so a correct
run stays green), or add `Tests` to the existing protected-path argument list.

### SR3-005 — `WARN` — an unmatched double quote in a guard-file comment masks code from the §2.3 no-call rule; the claim "a real call cannot hide in it" is too strong

**Location:** §2.3(N) :316–320 ("A real pasteboard call … in the guard file therefore fails T-008/G3"), §12 G3
:1018–1021 (`perl -0pe`), T-008 :854, ASM-L4 :705.

**Evidence.** Appended to the guard file:

```swift
// note: the "invariant is enforced below
let hiddenRealCall = NSPasteboard.general
// and restored"
```

The perl strip pairs the comment's quote with the closing comment quote and deletes the code line between them;
**G3 rc = 0** with a real pasteboard call as code in the exempt file. A comment-aware lexer (T-008's Swift
implementation) could avoid this, but the spec's own strip is a regex and §6's `codeWithoutStringLiterals` sketch is
the same naive scan. ASM-L3/L4 disclose deliberate obfuscation *elsewhere*, not this construction inside the guard.

**Impact:** the exemption's no-call rule (the thing that keeps literal permission from being a loophole) is claimably
absolute in §2.3 but demonstrably bypassable; a test-target clipboard operation hidden this way would also violate the
repository's test-safety convention (§10.3).

**Correction:** either implement the strip comment-aware (preserve comments, remove only literals) in T-008 and mirror
it in G3, or add the residual to ASM-L4: "the textual strip cannot distinguish a quote inside a comment; a
deliberately malformed comment can mask following code, which is deliberate obfuscation and out of contract."

### SR3-006 — `WARN` — the claimed harness result C16 is not reproducible as described; G3 does not enforce "exemption by `#filePath`, never a hardcoded name"

**Location:** Revision 3 harness table :122 (C16 → rc 1), §12 G3 :1012 (`grep -n '#filePath' "$G"`), §2.3 :308–310,
T-008 :854.

**Evidence.** With `exemptTestFile` changed to a hardcoded name string but `#filePath` still used by T-008's self-read,
**G3 rc = 0**; only removing every `#filePath` use gives **rc = 1**. So the documented control does not prove the
documented property, and a hardcoded exemption name (explicitly excluded by §2.3) passes G3.

**Impact:** one inaccurate claim in the revision's disposition (the spec's own "harness found/fixed" narrative), and a
small enforcement gap: the normative "identified by `#filePath`" is not gate-checked.

**Correction:** grep for the derivation rather than the string (`grep -n 'URL(fileURLWithPath: #filePath)' "$G"`), and
reword C16 so it describes removing that derivation; or drop the C16 claim from the harness table.

### SR3-007 — `WARN` — symlinked-directory discovery is unspecified and evadable: SwiftPM compiles it, the audit cannot see it

**Location:** §4.2 `enumerate` :487–489 ("recursive"), §6 :689–693 (tree resolution), R-005 :227 ("Every
pasteboard-relevant site in the product shall be enumerated from the source tree"), ASM-L2/L3/L4 :703–705, G5
:1050–1078 (`grep -r`).

**Evidence (reproduced).** A minimal SwiftPM 6.2.3 package with `Sources/app/linked -> …/outside` and
`outside/hidden.swift` builds successfully: `Compiling app hidden.swift`, build rc 0. In the same tree layout:

- `FileManager.default.enumerator(at:)` (the §6-shaped discovery) lists `root/sub/a.swift` and the symlinked *file*
  `root/linkfile.swift`, but **not** `root/link/b.swift`;
- `grep -rn` and `grep -Rn` over the root: **rc = 1** (no traversal of the symlinked directory);
- `find` without `-L`: same; `find -L`: lists it.

The real worktree currently has **no** symlinks under `Sources` (`find Sources -type l` = 0), so no R-005 violation
exists today, but a future symlinked directory (or a symlinked file inside the scope is fine — files *are* followed by
both the enumerator and grep) would be compiled product code that neither the guard nor G5 audits.

**Impact:** the "complete, objective audit of every pasteboard API site" and the durable enforcement can be evaded by a
tree topology the spec never addresses; the residual is not disclosed (and is not covered by ASM-L2's "wrong checkout"
or ASM-L3's "token obfuscation").

**Correction:** add a discovery rule — fail closed if any entry under an audited scope is a symlink to a directory, or
scan with a symlink-following enumerator plus cycle detection — or disclose it in ASM-L2/RX as an accepted residual
("symlinked directories are not audited; SwiftPM would compile them").

### SR3-008 — `NIT` — T-005 keeps a stale phrase from the SR2-006 defect ("including both allowed sites")

**Location:** §10.1 T-005 :851; §4.2 :489; §4.5(1) :558–562.

**Evidence.** T-005 says "a valid enumeration returns the floor counts **including both allowed sites**", while the
enumeration contract now (correctly) validates only each scope's own floor and never requires the product's allowed
files in the test-target scope. A literal implementation of T-005 for both scopes would fail closed.

**Correction:** "the product enumeration returns ≥ 22 files and includes both allowed-site files."

### SR3-009 — `NIT` — §2.3 wording tension: "the exemption never applies to family C in the test target" vs the guard-file row granting family-C literal permission

**Location:** §2.3 :322–324 vs §2.3 matrix :330, §4.4 family-C row :535, §4.5(5).

**Evidence.** The prose says the exemption "**never** applies to family C in the test target (family C is product-only)",
while the matrix row for "the guard suite file" grants family-C literal permission (L) and the enforced no-call rule
(N). The intended meaning is clear (family C is not *scanned* in the test target; the guard's no-call rule still covers
all three families), but the two sentences read as a contradiction.

**Correction:** say "family C is not scanned in the test target; the guard file's no-call rule nevertheless covers
family C, so a family-C token there must be a literal."

### SR3-010 — `NIT` — §6's sketch compares a filename with a scope-relative path, so a literal implementation would not exempt the guard

**Location:** §6 :663 (`static let exemptTestFile: String = URL(fileURLWithPath: #filePath).lastPathComponent`) vs
§6 :669–670 (`violations(in:…, exempt: Set<String>)` fed `[PasteboardAudit.exemptTestFile]`) and `AuditedFile.path`
"scope-relative".

**Evidence.** `lastPathComponent` yields `"PasteboardInvariantTests.swift"`; `file.path` is e.g.
`"Tests/EchoTests/PasteboardInvariantTests.swift"`; the two never compare equal, so the sketched code would flag the
guard's own literals. §6 is explicitly non-normative, but the sketch "pins the compatibility boundary", and a builder
following it literally gets a T-008 failure for the wrong reason.

**Correction:** sketch the exemption as the resolved `#filePath` URL compared to a resolved file URL (or use
`lastPathComponent` on both sides).

### SR3-011 — `NIT` — "exactly one added AGENTS.md line" is not machine-checked by any gate

**Location:** §3.1 row 2 :422, SD-010 :729, G6 :1097–1098, G7 expected :1129.

**Evidence.** G6 checks `grep -c 'PasteboardInvariantTests' AGENTS.md = 1` and `grep -c 'Clipboard convention' = 1`;
G7 prints the diff but never asserts the AGENTS.md hunk is one added line. A two-line addition (one naming the suite,
one other text) passes both gates.

**Correction:** `test "$(git diff HEAD --numstat -- AGENTS.md | awk '{print $1}')" = 1` (or equivalent) in G7.

---

## 4. Independently verified trace coverage

I read every cited `.hai` record in full. A script cross-checked **every `INT-*`/`DEC-*`/`INS-*`/`H*`/`ASM-*`/`RES-*`/
`OBS-*`/`ACT-*` ID mentioned in the spec** against `.hai/state.yaml`: **no unknown or fabricated ID** (result: "spec-
mentioned IDs not found in state: NONE"). All 15 intents / 64 decisions are either traced or explicitly disposed.

| R | Claimed authority | Verdict after reading the records |
|---|---|---|
| R-001 | INT-014 statement (`scope: project`), `DEC-055`; dictation read rule `DEC-066`; read scope `SD-012`; boundary `SD-008` | **Covered.** Statement :857–859, `DEC-055` :862–865, `DEC-066` :866–871 real; product-wide *read* ban honestly labelled `SD-012` (agent, stricter, consistent); `H51` used only as evidence |
| R-002 | `DEC-067`, INT-018 `DEC-069`; failure reporting = preserved contract R-009 | **Covered.** `DEC-067` :872–876, `DEC-069` :912–916 exactly the explicit tile Copy; failure-reporting clause correctly not claimed as a `.hai` DEC |
| R-003 | INT-003 `DEC-010` + `H1`; preservation realization = contract R-009 | **Covered.** `DEC-010` :550–552, `H1` :15–20 ("i can type in the openai api key box, but i cannot paste"); `EchoMainMenu.swift:3–8` documents the Cmd+V dependency |
| R-004 | INT-006 `DEC-023`, INT-010 `DEC-033` | **Covered.** Services mechanism :625–629; gating context :762–766; read itself is preserved merged behaviour (disclosed) |
| R-005 | INT-014 statement write clause; `DEC-066` (dictation-scoped) | **Covered** for writes; the product-wide read ban is correctly `SD-012`; `DEC-066` quoted with its "from dictation" scope |
| R-006 | `DEC-055`, `DEC-066` | **Covered** (:862–871); family-B/C enforcement is realization, disclosed as `SD-004` |
| R-007 | INT-018 `DEC-059/060/061/062/068/069`; INT-014 `DEC-066/067`; (ii)/(iii) mirror contract R-003/R-007/R-010 + UC-013; (v) contract SD-005; (vi) contract SD-014 | **Covered.** All cited DECs real (:887–916); contract R-003 :156, R-007 :160, R-010 :163, UC-013 :725, SD-005 :643, SD-014 :652 verified verbatim; contract spec sha `67b28711…` matches `docs/evidence/INT-018/spec-approved.json` |
| R-008 | INT-009 `DEC-029/030/035/036/037/038/039/040/041/043`; INT-010 `DEC-034` | **Covered** (:690–753, :767–771); `DEC-031/032/042` correctly excluded as design-process and listed in §2.2 |
| R-009 | INT-013 `DEC-049/050/051` | **Covered** (:822–837): non-blocking Test, persisted receipt, permission re-read |
| R-010 | INT-005 `DEC-020/021/022`; INT-014 `DEC-055/066` | **Covered** (:604–616): documentation currency + the clipboard behaviour the docs must describe |

**Human-approved record coverage (read directly):** INT-014 (statement, `DEC-055`, `DEC-066`, `DEC-067`, evidence
`H46`/`H51`, `lifecycle: active`) → R-001/R-002/R-005; INT-018 (`DEC-059`…`DEC-070`, `INS-009`, evidence
`H49`/`H50`/`H51`) → R-002/R-007 + §2.2 disposition — `DEC-070`/`INS-009` are non-behavioural and satisfied by issue #8
(verified read-only: **#8 OPEN, milestone v1.0.0**); INT-003 `DEC-010`/`H1` → R-003; INT-009 → R-008; INT-010
`DEC-033`/`DEC-034` → R-004/R-008; INT-013 `DEC-049`–`051` → R-009; INT-005 `DEC-020`–`022` → R-010; INT-006 `DEC-023` →
R-004. INT-001/002/004/007/008/011/012 and INT-003 `DEC-011`–`017`, INT-006 `DEC-024`–`028`, INT-013 `DEC-052`–`054`
are enumerated as read-and-not-relied-on; I read them and confirmed none is clipboard-normative. Design-process
INT-009 `DEC-031`/`DEC-032`/`DEC-042` are explicitly excluded and explained (no render is produced). No
human-approved requirement is contradicted, weakened or silently omitted.

**Softness of non-authority records:** `ASM-009` (:1137–1145) stays soft, its consequence quoted, and R-007 is traced to
`DEC-060`/`DEC-068` not to the assumption; `RES-014`/`RES-015` are context only (not the source of R-001); `RES-018`/
`RES-019` are other intents' context; every `OBS-*` (including the `v0.4.0.rc.2` observations) is not evidence for a
shipped-build claim (E-003); `ACT-*` are neither instructions nor precedent; the single `open_questions` entry is
untouched; ASM-L1…L4 are labelled spec-local/not-`.hai` with consequences. **No `ASM-*`/`RES-*`/`OBS-*`/`ACT-*` is
hardened into a requirement anywhere I could find.**

---

## 5. Fresh-audit results (not limited to prior findings)

- **Authority integrity / workspace:** state hash and `captured_through` match; validator reproduces the quoted counts;
  no `.hai` write; `git status` shows only the untracked spec; other intents' contracts (`spec.md`,
  `docs/transcription-history-spec.md`, `docs/speak-with-echo-spec.md`) are unmodified and not duplicated. The INT-018
  contract itself defers the INT-014-wide audit claim (`docs/transcription-history-spec.md:131–133`), so this spec's
  scope is the deferred remainder, not a re-specification.
- **Contract shape:** all twelve required sections exist (§1…§12). I/O, persisted state, transient state, validation
  boundaries, side effects and failure behaviour are explicit in §4.1/§4.2/§4.5/§4.6; the one exemption rule, the scan
  matrix, the two allowed sites, the token families and the exemption's no-call rule are stated once and cross-referenced.
- **Flows / use cases:** F-001…F-006 and UC-001…UC-012 cover happy paths (F-001, UC-001/003), boundaries (UC-007 new
  site, UC-008 removed/altered site, UC-009 discovery failure) and failures (UC-002 insertion-unavailable, UC-010 copy
  failure/vanished entry, UC-012 exemption abuse). §9.1's mapping is honest: UC-005's physical half is MV-004 and not
  claimed offline; no T-* row claims a UC it does not execute.
- **Tests:** T-001…T-008 are offline XCTest methods in one suite; T-005's fixtures live under `TestPaths.root`
  (run-owned, git-ignored); T-009 re-runs seven named existing suites (all seven exist — verified); T-010 is an explicit
  reviewer read-through because `R-010` cannot be reduced to a token check. No test touches a real clipboard, microphone,
  TCC, login, provider or user directory. The guard's token tables/fixtures are in-memory strings; discovery fixtures are
  confined to the run-owned root. All automated verification is executable offline with the repository's own
  `swift test`.
- **Manual checks:** MV-003/MV-004/MV-005 are marked NOT RUN and require authorization; MV-001/002/006/007 are
  offline/reviewable; §11 states that offline acceptance does not imply OS/live acceptance and that this writing run ran
  none of them.
- **Gates:** objective and executable; G0–G9 green in my independent reproduction; exit codes honest (C14); controls
  non-vacuous (16/17 as claimed); G2's count, G4's count/list equality and G5's exact counts are achievable (real
  `swift test list` = 328, +8 = 336). Remaining gate defects are SR3-001…SR3-007 above; none makes two documented gates
  mutually unsatisfiable.
- **Escalations:** E-001 (INT-014 lifecycle) is genuinely human-owned — `lifecycle: active` sits in `human_approved`
  and the spec makes no `.hai` edit; E-002 (issue #4) verified read-only: **OPEN**, labels `bug`/`priority: 1`,
  milestone `v1.0.0`, and the body literally contains "The clipboard-only fallback stays available" and "the previous
  clipboard contents are restored after insertion where possible" — exactly the stale promise quoted; E-003 (release
  verification) is a human authorization (install/TCC/live clipboard observation). All three are unbounded from agent
  authority, unresolved, and correctly left open. No new escalation is needed; no agent decision is smuggled into §8.
- **Scope:** deliverables are bounded to one guard suite, one AGENTS.md line, one evidence document and one devlogs
  entry, with **zero** `Sources/superwhisper/**` changes; no dependency/target/Package.swift/ios/scripts change; no
  GitHub mutation; no release/install/TCC action; no commit/push authorized. Residuals RX-1 (dated research),
  RX-2 (`ios/` boundary), RX-3 (`.hai/project.json` staleness) are disclosed rather than silently fixed.
- **Factual accuracy (spot-checked measurements, all reproduced):** 22 product files / 27 test files / 26 suites +
  `TestPaths.swift` / 328 test methods; `swift test list | grep -c '/test'` = 328; `swift --version` 6.2.3; one
  executable + one test target, no dependencies; family A = 5 hits in 2 files at :119/:121 and :523/:524/:525; family B
  = 0; family C = `NSText.` ×4 at 92/97/102/107 and `NSSelectorFromString(` ×2 at 81/86 (undo:/redo:), test target
  `NSText.` ×5 at 16/23/24/25/26 and `sendAction(` ×7; catch sites = 7 (SpeechService 123/138/239/254, Transcriber 376,
  GeminiTranscriber 73/88); `AGENTS.md:154` is the clipboard bullet; `docs/troubleshooting-permissions.md:37` is the
  negated sentence; `scripts/` is clean; `ios/Echo/ContentView.swift:69` is the single `UIPasteboard` site;
  `docs/RESEARCH_superwhisper_echo.md` header `Generated: 2026-08-12` with the clipboard-first text at lines 12/39/88;
  `.hai/project.json` revision 7 with the stale clipboard-first descriptions at 124/315/504; no CI workflows and no
  linter/formatter config; `devlogs.md:436` records 328/328 and :440–442 the isolated INT-018 live validation. Line
  citations for AS-1 (119–124), AS-2 (522–526), the `outputText` seam (274–276), `copyTextToPasteboard` ×3
  (63/364/522), the Copy effect chain (AppStore 21/76/102–103 → MainPageRuntime 357–369), the History page Copy
  (154–157/199–201) and `EchoWindowController.swift:313` all check out.

---

## 6. Enforcement soundness

**The exemption rule is narrow and fail-closed.** Exactly one file, identified by its own `#filePath` (§2.3, T-008),
literal-only permission for the three token families, no `import AppKit`, no token in code after literal removal
(comments count as code), product never exempt, family C product-only; T-008 asserts the exempt set is exactly the
guard; G3 asserts 8 methods, no `XCTSkip`/`XCTExpectFailure`, literal presence (non-vacuous exemption), the stripped
no-call rule, the floors and both allowed-site contexts; G5#3/#5 independently re-derive the test-target purity with an
exact-filename assertion. Deleting the guard, adding a token elsewhere, adding a real call, importing AppKit, or
removing a token literal all turn the documented gates red (C1, C3, C6, C7, C8, C11, C15 — reproduced). The discovery
floors and `.discoveryFailure` make an empty or missing scope fail closed, never a vacuous green.

**A genuine regression is caught.** Re-adding the forbidden clipboard write to the dictation path
(`DictationController.swift`: `NSPasteboard.general` + `clearContents()` + `setString(`) turned G5 red in my test
(rc 1, product file/hit counts exceed 2/5), and the guard's T-002/AS-2 complete accounting would fail in the same
way; a `Cmd+V`/`maskCommand`/dynamic-dispatch fallback is caught by family B (C3, C6); a second write inside the
allowed Copy closure is caught by the complete family-A accounting (C4); deletion or neutering of the Services read is
caught by the AS-1 accounting/containment (C5, UC-008). This is exactly the harm DEC-055/DEC-066 forbid.

**Evasion-path assessment (all reproduced or reasoned where noted).**

| Path | Caught? |
|---|---|
| New named pasteboard API site anywhere in the product | **yes** (G5#1/#2, T-002; P6) |
| Second/different write inside an allowed file | **yes** (complete 24-token map with explicit zeros; C4) |
| Formatter-split calls | **yes** (whitespace-insensitive projection, SD-013/T-006) |
| Synthetic Cmd+V / dynamic dispatch | **yes** (family B; C3/C6) |
| Token in a guard comment | **yes** (treated as code; C15) |
| Unlisted non-content pasteboard methods | not detected, **disclosed** (ASM-L4) |
| Token built by string concatenation in product code | not detected, **disclosed** (ASM-L3) |
| Weakening the guard's own token table | **not caught** — SR3-003 |
| Unmatched quote in a guard-comment masking code | **not caught** — SR3-005 |
| Symlinked directory in the audited scope | **not caught / undisclosed** — SR3-007 |
| Wrong scan root / prebuilt bundle from another checkout | bounded by `#filePath` + discovery floors + G5, **disclosed** (ASM-L2) |
| Aliasing the pasteboard type | caught (the type name is the token) |
| Generated `.swift` files under the scope | scanned (no goldens, no cache; discovery floor) |

Residual limits are largely disclosed as soft assumptions/residuals rather than claimed away; the three gaps above
(SR3-003/005/007) are the exceptions and are the concrete corrections this review recommends.

---

## 7. Evidence for PASS and residual risks

**PASS rests on:** (a) the r2 decisive blocker is fixed as a class and independently reproduced green-red; (b) all ten
§12 gate blocks are executable exactly as written against a faithful post-build tree and are green with achievable
expected outputs, with honest, non-vacuous exit codes (C14) and 16/17 documented controls red; (c) complete, real
authority coverage with no fabricated IDs, no hardened assumptions and no weakened human requirement; (d) genuine,
unresolved human escalations only; (e) bounded scope, no other-spec edits, no tracked-file edits by this reviewer, no
commit; (f) all spot-checked factual claims reproduce. The eleven findings are `WARN`/`NIT` and can all be resolved by
the writer or absorbed by the build loop without a human decision; none blocks the build under the skill's finding
definitions.

**Residual risks the build loop should watch (not blocking):** SR3-001 will likely surface as a red G3 on the first
guard draft; SR3-002 will surface if the reviewer runs G5 on a clean shell; SR3-003/005/007 weaken the *durable*
part of the enforcement and should be fixed or disclosed; SR3-004 leaves baseline-test preservation human-verified.
The spec's own residual disclosures (RX-1/RX-2/RX-3, ASM-L2/L3/L4) remain honest and un-upgraded.

---

## 8. Commands run (independent measurements; all from the worktree unless noted)

| Check | Command | Result |
|---|---|---|
| identity | `worktree.py verify --worktree-root "$PWD"` | matching identity, `source_changes: []` |
| spec hash/lines | `shasum -a 256 docs/clipboard-free-dictation-spec.md; wc -l` | `777a9ae4…0a8c`, **1190** (match claimed) |
| state hash | `shasum -a 256 .hai/state.yaml` | `02aacad0…1581` (match) |
| validator | `cd <source>/.hai && npx tsx scripts/validate-state.ts <worktree>/.hai/state.yaml` | exit 0, quoted counts reproduced |
| HEAD / dirty | `git rev-parse HEAD; git status --porcelain` | `8bad157…`; only `?? docs/clipboard-free-dictation-spec.md` |
| source/test counts | `find Sources/superwhisper -name '*.swift' \| wc -l`; `ls Tests/EchoTests/*.swift \| wc -l` | 22; 27 |
| test methods / list | `grep -rhoE 'func test[A-Za-z0-9_]+' Tests/EchoTests/*.swift \| wc -l`; `swift test list \| grep -c '/test'` | 328; **328** |
| family A product/test | 24-token `PAT_A` grep | 5 hits in `AppDelegate.swift:119,121` + `MainPageRuntime.swift:523,524,525`; 0 in test target |
| family B | 6-token grep over product+tests | 0 |
| family C | `grep -n 'NSText\.\|NSSelectorFromString(' Sources/superwhisper`; test target counts | 4 + 2 in `EchoMainMenu.swift`; `NSText.` 5, `sendAction(` 7 in tests |
| catch sites | `grep -rcE '\bcatch\b' Sources/superwhisper \| awk …` | 7 |
| AGENTS/G6 base | `grep -c 'PasteboardInvariantTests' AGENTS.md`; `grep -c 'Clipboard convention' AGENTS.md` | 0; 1 (`:154`) |
| citation spot checks | `sed -n` on AppDelegate/DictationController/MainPageRuntime/AppStore/HistoryPageView/EchoWindowController/EchoMainMenu/TestPaths/MainPageRuntimeTests/MainPageIntegrationTests | all cited line spans match |
| INT-018 contract | `sed -n '150,170p;640,660p;720,730p' docs/transcription-history-spec.md`; `shasum -a 256` | R-003/R-007/R-010, SD-005/SD-014, UC-013 as claimed; sha `67b28711…` = SPEC_APPROVED |
| issues (read-only) | `gh issue view 4 --json …`; `gh issue view 8 --json …` | #4 OPEN, bug/priority:1, v1.0.0, stale-body quotes exact; #8 OPEN, v1.0.0 |
| ID integrity | cross-check of every ID in the spec against state (script) | none unknown |
| **harness: gates** | spec-extracted preamble + G0…G9 run against `/tmp/int014-r3-check/tree` | **G0–G9 rc = 0** |
| **harness: controls** | 17 documented mutations, gate re-run, restore | **16 red; C16 green** (SR3-006) |
| P1 AppKit literal | natural `contains("import AppKit")` guard → G3; allow-list guard → G3; repaired G3 both ways | G3 **1** / **0**; repaired **0** with real import still **1** |
| P2 G5 standalone | G5 block with `logs/` absent; then with `mkdir -p "$TR"` | **1** / **0** |
| P3 weakened table | drop `changeCount`, `setData(` from guard `familyA` → G3, G5 | **0, 0** |
| P4 comment-quote mask | guard comment with unmatched quote around a real `NSPasteboard.general` code line → G3 | **0** |
| P5 baseline-test edit | delete `MainPageViewTests.testConstructorBuildsRetainedSetupWithoutPresentingAWindow` → G7 | **0** |
| P6 genuine regression | add `clearContents(`+`setString(` to `DictationController.swift` → G5 | **1** |
| P7 symlink topology | throwaway SwiftPM package with symlinked source dir: `swift build`; `FileManager` enumerator; `grep -r/-R`; `find`/`find -L` | build rc 0 (compiles); enumerator/grep/find skip; `find -L` sees it |
| no symlinks today | `find Sources -type l \| wc -l` | 0 |

**Reviewer attestation:** I edited no tracked file, wrote no `.hai` content, created no commit, pushed nothing, mutated
no GitHub state, and ran no real clipboard/microphone/TCC/provider action. The only artifact I created in the run
worktree is this review under the git-ignored `logs/`.
