# INT-014 — Echo clipboard-free dictation: global invariant, executable audit, preservation contract

Version: **draft 3**. Status: **AWAITING_INDEPENDENT_REVIEW; not spec-approved.** This writer does not claim an
independent review of this revision and does not claim `PASS`.

Revision 3 revises draft 2 in place after independent review r2 (`logs/hai-build-loop/INT-014/spec-review-r2.md`,
worktree-local and git-ignored; verdict **FAIL**, no `HUMAN_ESCALATION`). It fixes the decisive `SPEC_BLOCKER`
`SR2-001` — the same defect class as r1's `SR1-001`, left unfixed for **family B**: the guard must name the family-B
literals while a gate grepped the test target without exemption. Instead of patching that one gate, this revision states
**one** exemption rule and one scan matrix (§2.3) and makes every family, scan, test assertion and gate derive from it
(§4.4, §4.5, SD-005, T-003, T-008, G3, G5); the draft-2 blanket claim that "no gate contradicts another" is withdrawn
where it was inaccurate. It also fixes the fixture-vs-qualified-access collision (`SR2-002`), completes the r1 R-007
acceptance conditions and trace attribution (`SR2-003`/`SR2-004`), makes the `swift test` gates exit-code-honest
(`SR2-005`), corrects the `enumerate` scope contract (`SR2-006`), and fixes the NITs (`SR2-007`…`SR2-009`). Before
returning, a **gate-simulation harness** (§"Self-consistency harness") executed every §12 command against a simulated
post-build tree; its table records command, expected, actual and rc for each. No new normative ID is added; the only
additions are the harness section and the corrected claims below. Canonical contract for this run: **this file**. It does not modify, replace or
re-review the two other intents' contracts — [spec.md](<spec.md>) (INT-009) and
[transcription-history-spec.md](<docs/transcription-history-spec.md>) (INT-018) — and it does not duplicate the merged
INT-018 implementation contract; it references it (§2.4) and defines only what INT-014 still owes.

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-014-clipboard-free-dictation
  branch: hai/INT-014-clipboard-free-dictation
  base_commit: 8bad157739290616465261d392de7fe1f9598d83
session_id: session-c11badf8-8348-41a2-9581-a3e6c5c96d42
prior_provenance_session: session-645abfef-68cf-4f65-add9-94e8bf865b27
```

**Execution identity.** Base commit `8bad157739290616465261d392de7fe1f9598d83`, branch
`hai/INT-014-clipboard-free-dictation`, HEAD `8bad157` ("Merge pull request #10 from
RohanAwhad/hai/INT-018-transcription-history"); at drafting of this revision `git status --porcelain` showed only the
untracked canonical spec. The workspace verifier was run before this revision and reported matching identity with
`source_changes: []`. Every command in this document runs with the absolute `worktree_root` above as cwd; **the source
checkout is never the implementation root** and this run never writes there. The active human conversation is
`session-c11badf8-8348-41a2-9581-a3e6c5c96d42`; the state snapshot's prior provenance session
`session-645abfef-68cf-4f65-add9-94e8bf865b27` is retained, not overwritten.

**Authority.** `<worktree>/.hai/state.yaml`, SHA-256
`02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`, `captured_through: seq-1482`. The repository
validator was run against that exact file before drafting and again before this revision; both runs exited 0 with
`valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions,
53 evidence, 1 open questions`. Human-approved `INT-*`/`DEC-*`/`INS-*` records and their `H*` evidence are normative.
`agent_context.assumptions` (`ASM-*`) are soft, `research` (`RES-*`) is factual context, `observations` (`OBS-*`) are
outcomes, and `unapproved_actions` (`ACT-*`) are neither instructions nor precedent. **Nothing in this document upgrades
an `ASM-*`, a `RES-*`, an `OBS-*` or an `ACT-*` into a requirement.**

## Revision 3 — reviewer-finding disposition (independent review r2)

| SR2 | Severity | Disposition in this revision |
|---|---|---|
| **SR2-001** | `SPEC_BLOCKER` | **Fixed as a class.** §2.3 now defines **one** normative exemption rule — (L) literal permission + (N) no-call rule — plus a **scan matrix** for product / test target / guard file / fixtures. §4.4's family-A and family-B "Applies to" cells, §4.5(4)/(5), §6, SD-005, T-003, T-008, G3 and G5 all derive from that one definition; family B is now exemption-aware exactly like family A; G5#3 filters the exempt file and adds an exact-file assertion, mirroring G5#5. The harness below proves G5#3 green on the simulated post-build tree and red when a family-B token is added to another test file, so no gate is satisfiable by deleting the guard. |
| **SR2-002** | `WARN` | **Fixed.** The exemption is stated in terms of *call syntax*, not any occurrence: §2.3(L) permits the tokens **inside string literals** (token tables, fixture texts), and §2.3(N) forbids them in code — operationalized as no `import AppKit` **and** no family token **after removing string literals** (comments count as code). T-008 implements the strip in Swift; G3 mirrors it with `perl -0pe 's/"(?:[^"\\]|\\.)*"//g'`; T-006's planted site is explicitly a string literal (`let planted = "let pb = NSPasteboard.general"`). Harness: G3 green with the fixture present, red when the same text appears as code. |
| **SR2-003** | `WARN` | **Fixed.** R-007(iii) now carries the store-acceptance qualifier and the combined-failure rule: insertion-unavailable is reported saved **only when the store accepted it**; on store failure (ii)'s no-saved-claim rule governs and the failure is surfaced. Authority cites the approved INT-018 contract R-003/R-007/R-010 and its UC-013. |
| **SR2-004** | `WARN` | **Fixed.** R-007(v) is attributed to the approved contract's **disclosed SD-005 no-overwrite safety constraint**, and (vi) to the approved contract's SD-014 privacy rule (agent-owned, not a `.hai` record) — both explicitly "preserved contract behaviour, not a `.hai` DEC"; the `.hai` DEC column keeps only the behavioural clauses. §2.2's trace-hygiene note is extended to say so. |
| **SR2-005** | `WARN` | **Fixed, and the same class extended.** G2/G4 no longer pipe `swift test` through `tail`: both redirect the run to `"$TR/{guard,full}.log"` and capture `swift test`'s own status through an `if` (so `set -e` cannot skip the check), `test "$rc" = 0`, and parse the executed count from the log. The harness then exposed the **same vacuity class one level up** — a sequential block returns only its *last* command's status, so an intermediate failing `test` was masked by a later passing `grep` (controls C1/C2/C4/C5/C10 initially stayed green). The §12 preamble now runs with `set -e` and the gate-semantics paragraph states that a gate is green only when the whole block exits 0. A second harness pass then exposed the remaining half of the same class: **bash's `set -e` ignores failures inverted with `!`**, so absence assertions written as `! grep …` were still vacuous (controls C6/C9 stayed green). The preamble now defines an `absent` helper that passes only on exit 1 and fails on 0 or 2, `!`-grep assertions were replaced, and stripped-stream greps run against a temporary file instead of a pipeline. All 17 negative controls now turn red. C14 additionally proves a failing `swift test` makes G2's form exit nonzero. |
| **SR2-006** | `WARN` | **Fixed.** §4.2's `enumerate` row now validates only root/scope existence, readability and that scope's own floor; "both allowed-site files present" moved to the product allowed-site assertion (T-001/§4.5(3)), where those files can actually exist. §4.5(1) and T-005 updated; the harness enumerates both scopes in the simulated tree. |
| **SR2-007** | `NIT` | **Fixed.** AS-1's span is now **119–124** (verified: `}` at 124, `runSpeak` at 126). The `outputText` seam citation is now **274–276** (verified: opener 274, typing call 275, close 276; r2's suggested 273–275 is itself one early and is not used). Both were re-measured before writing. |
| **SR2-008** | `NIT` | **Fixed.** Family-C "anywhere/everywhere" wording is now "**anywhere in the product source**" in §4.4 and §4.5(4), matching the product-only applicability. |
| **SR2-009** | `NIT` | **Fixed.** G8 is now an executable gate: the evidence document has a fixed shape (one `\| G<n> \|` row per gate ending with the recorded `rc`, plus the AS-1/AS-2 accounting and the RX/E disclosures), and G8 runs seven checks on it (file exists, exactly 10 gate rows all with rc 0, exactly 2 allowed-site rows, AS-1/AS-2 accounting present, RX-1/2/3 present, MV-003/NOT RUN disclosure present, no TBD/PENDING row). |
| **SR1-001** (r2: Partial) | `SPEC_BLOCKER` carried from r1 | **Completed.** Family A was fixed in draft 2; family B is fixed in this revision by the same §2.3 single rule and scan matrix, so the exemption is no longer family-specific. The draft-2 claim "no gate contradicts another" is withdrawn where inaccurate (see the Revision 2 row). |
| **SR1-002** (r2: Partial) | `WARN` carried from r1 | **Completed.** R-007(ii) already had the live-session and store-acceptance conditions; R-007(iii) now has them too (SR2-003), so the requirement mirrors the approved contract's R-003/R-007/R-010 across all clauses. |
| **SR1-007** (r2: Partial) | `WARN` carried from r1 | **Completed.** The remaining over-citations in R-007(v)/(vi) are corrected (SR2-004). r2 also noted R-010 does not cite INT-014's clipboard decisions; this revision adds INT-014 `DEC-055`/`DEC-066` to R-010's authority cell as the behaviour the current-state docs must describe. |

### Self-consistency harness — every §12 gate executed against a simulated post-build tree

Before returning this draft, all ten gate blocks were **extracted from this document's own §12 text and executed**
against a simulated post-build tree, so the commands and expected states below are reproduced, not asserted.

- **Simulated tree:** `/tmp/int014-gate-check/tree` — `git archive HEAD` of the run worktree at `8bad157` (real
  sources, real tests, real `.hai/state.yaml`), plus this spec file, plus the intended post-build diff materialised:
  the guard suite as a structural replica of the §6 sketch (8 test methods, the family-A/B/C token tables and the T-006
  fixture as **string literals**, `#filePath` self-exemption, `minimumProductSourceFiles`/`minimumTestSourceFiles`,
  both allowed-site contexts), the single added `AGENTS.md` line, `docs/evidence/INT-014/clipboard-audit.md` in the
  G8 shape, and a `devlogs.md` entry. The tree was `git init`-ed with a base commit so G7/G9's diff commands are real.
- **Runner:** each gate block was prefixed with the §12 preamble (`set -e`, `absent`, `PAT_A/B/C`, `EXEMPT`,
  `PERL_STRIP`, `WT` re-pointed at the simulated tree) and run with `bash -c`; the block's own exit status is the
  recorded `rc`.
- **What is simulated rather than real:** G0's `worktree.py verify` line (needs a registered worktree — the line was
  replaced by an echo and the rest of G0 ran for real: git, state sha, validator); G1/G2/G4's `swift` invocations
  (compile/execute were replaced by a stub that emits the expected summary and exit status, since simulating a real
  build would mean implementing the build). Everything else — G3, G5, G6, G7, G8, G9 — ran **verbatim**.
  Consequently the executed test counts in G2/G4 remain **post-build** verification obligations; what the harness
  proves is that the commands, their expected outputs and their exit-code semantics are mutually satisfiable and
  non-vacuous.

| Gate | What ran | Expected | Actual | rc |
|---|---|---|---|---|
| G0 | verifier line replaced by echo; git/sha/validator verbatim | identity + sha `02aacad0…` + validator exit 0 | sha unchanged, validator exit 0 | 0 |
| G1 | `swift build` via stub | exit 0 | `Build complete!` | 0 |
| G2 | `swift test --filter` via stub, `if`-captured rc, count parsed | rc 0 and parsed count 8 | `Executed 8 tests, with 0 failures`, count 8 | 0 |
| G3 | verbatim (perl strip, literal presence, no-call rule, floors/contexts) | all checks pass | 8 methods, literals present, no code tokens, contexts present | 0 |
| G4 | `swift test` via stub + `swift test list` via stub | rc 0, count ≥ 336, list == executed | 336 executed, list 336 | 0 |
| G5 | verbatim (families A/B/C, exemption-aware, 5 product hits in 2 files) | every assertion passes | all pass; `scripts: none`; one `ios/` line | 0 |
| G6 | verbatim (six-phrase tripwire, AGENTS counts, evidence file) | every assertion passes | tripwire absent; suite name ×1; convention ×1 | 0 |
| G7 | verbatim (diff scope, allowed files, catch floor 7, no product change) | only allowed files changed; catch 7 | `AGENTS.md`+1, `devlogs.md`+5, guard new, evidence new; catch 7 | 0 |
| G8 | verbatim (10 gate rows all rc 0, 2 site rows, RX/E/MV presence, no placeholder) | all seven checks pass | all pass | 0 |
| G9 | verbatim (state sha, no `.hai` diff) | sha unchanged, 0 `.hai` diffs | unchanged, 0 | 0 |

**Negative controls (non-vacuity of every purity gate).** Each mutation was applied to the simulated tree, the listed
gate re-run, and the tree restored; every control is expected **red**:

| # | Mutation in the simulated tree | Gate | rc | Verdict |
|---|---|---|---|---|
| C1 | delete `Tests/EchoTests/PasteboardInvariantTests.swift` | G3, G5 | 1, 1 | red |
| C2 | add `pasteboard.changeCount` to `DictationController.swift` | G5 | 1 | red |
| C3 | add `event.maskCommand` to `MainPageViewTests.swift` | G5 | 1 | red |
| C4 | add a second write (`setData(`) inside the AS-2 closure | G5 | 1 | red |
| C5 | delete the Services `string(forType: .string)` read | G5 | 1 | red |
| C6 | add `NSPasteboard.general` **as code** inside the guard file | G3 | 1 | red |
| C7 | add `import AppKit` to the guard file | G3 | 1 | red |
| C8 | delete the `maskCommand` literal from the guard's token table | G3 | 1 | red |
| C9 | add "copied to clipboard" to `README.md` | G6 | 1 | red |
| C10 | add a new test file containing a `catch` | G7 | 1 | red |
| C11 | add `UIPasteboard.general` to `MainPageIntegrationTests.swift` | G5 | 1 | red |
| C12 | delete the evidence document | G8 | 1 | red |
| C13 | add a `PENDING` gate row to the evidence document | G8 | 1 | red |
| C14 | make `swift test` fail under G2's `if`-capture form | G2 | 1 | red |
| C15 | put a family-A token in a **comment** of the guard file | G3 | 1 | red |
| C16 | remove the guard's `#filePath` self-exemption | G3 | 1 | red |
| C17 | delete one gate row from the evidence document | G8 | 1 | red |

**What the harness changed in this draft (honesty note).** The harness found two real defects in the gate design that
inline review had missed, and both are fixed above rather than papered over: (i) a sequential gate block returns only
its last command's status, so an intermediate failing `test` was masked by a later passing `grep` (controls C1, C2, C4,
C5, C10 initially stayed green) — fixed with `set -e` and the gate-semantics paragraph; (ii) under `set -e`, bash
**ignores** failures inverted with `!`, so `! grep …` absence assertions were still vacuous (C6 and C9 initially stayed
green) — fixed with the `absent` helper and temporary-file greps. After both fixes, all ten gates are green on the
simulated tree and all seventeen controls are red.

## Revision 2 — reviewer-finding disposition (independent review r1; partially superseded by Revision 3 for families B/C and the R-007 traces)

| SR1 | Severity | Disposition in this revision |
|---|---|---|
| **SR1-001** | `SPEC_BLOCKER` | **Fixed.** The purity claim is now stated as *no pasteboard API usage in the test target*, and exactly one file — `Tests/EchoTests/PasteboardInvariantTests.swift` — is exempt from the test-target scan because it must contain the family-A literals it matches. The exemption is identified by the guard's own `#filePath` (not by a name string), is asserted to be the **only** exempt file, is never applied to the product, and is bounded by two further assertions that stop it hosting a real call: the exempt file contains no `import AppKit` and no qualified pasteboard access (`NSPasteboard.`/`UIPasteboard.`/`pasteboard.`). §2.3, §2.4, §4.4, §4.5(5), SD-005, T-008, MV-001, G3 and G5#5 now state the identical rule; §3.1 row 1 names the guard file as the single exempt file. G5 became exemption-aware (two commands plus an exact-file assertion) and is marked a **post-build** gate, so no gate contradicted another **for family A** and none could be satisfied by deleting the guard. **Superseded in part (r2 `SR2-001`):** the family-B test-target scan and G5#3 still contradicted each other; Revision 3 fixes that and withdraws the blanket wording. |
| **SR1-002** | `WARN` | **Fixed.** R-007 now mirrors the approved INT-018 contract: the save applies to a **live** session that is neither cancelled nor retired before the output stage, the transcript is reported saved **only when the store accepted it**, and on store failure no saved claim is made and the failure is surfaced (INT-018 contract R-003/R-007/R-010, cited by ID). |
| **SR1-003** | `WARN` | **Fixed.** R-007 now states the `DEC-061` requirement explicitly: History is presented as a tab inside the existing main window. |
| **SR1-004** | `WARN` | **Fixed.** §4.3's closing rule is scoped to **product source** and defers applicability to §4.4's "Applies to" column; family C is explicitly not scanned in the test target (where `NSText.` appears 5× in `EchoMainMenuTests.swift` and `sendAction(` 7×), matching §2.3. |
| **SR1-005** | `WARN` | **Fixed rather than merely disclosed.** (a) §4.3/§4.5 require **complete family-A accounting per allowed file with explicit zeros** (SD-003), so `addTypes(`, `declareTypes(`, `PboardType`, `NSGeneralPboard`, `UIPasteboard`, `pbcopy`, `pbpaste` inside an allowed file are counted, not ignored. (b) Family A gained `setData(`, `setPropertyList(`, `propertyList(forType:`, `availableType(from:`, `canReadObject(`, `canReadItem(`, `pasteboardItems`, `changeCount`, `prepareForNewContents(`, `releaseGlobally(` — all measured ×0 at base — so a second, different write inside the AS-2 closure fails the declared-zeros map. (c) Matching is now **whitespace-insensitive** over a stripped projection with an original-line map (SD-013), so `pasteboard.setData(` or `pasteboard.string(` / `forType:` split across lines is still matched; T-006 carries fixtures for each. The remaining textual limits (deliberate obfuscation, methods outside the family that cannot move clipboard content, comment-borne tokens inside allowed files counting toward their exact counts) are restated honestly in ASM-L4. |
| **SR1-006** | `WARN` | **Fixed.** §4.3 AS-1/AS-2 "required context" are now containment assertions with exact spans and exact occurrence counts: AS-1's two family-A occurrences must lie inside the brace-matched span of the single `@objc func speakSelection(` declaration; AS-2's three must lie strictly inside the `copyTextToPasteboard: { text in` closure span, and the identifier `copyTextToPasteboard` must occur exactly 3× (declaration, call, closure label). T-001 and §4.5(3) assert them; T-006 adds the reviewer's "tokens retained in a comment beside a no-op closure" fixture, which now fails on both the context and the containment assertion. |
| **SR1-007** | `WARN` | **Fixed (trace hygiene).** R-003 is retraced to INT-003 `DEC-010`/`H1` only; the prior approved INT-018 contract R-009 is cited as *realization*, not `.hai` authority. R-008 drops the render/design records `DEC-031`/`DEC-032`/`DEC-042` (now listed in §2.2 as design-process records not relied on). R-007 drops `DEC-070`/`INS-009` (moved to the §2.2 disposition, satisfied by issue #8). R-002's failure-reporting clause is labelled preserved merged behavior of the approved INT-018 contract, not a `.hai` decision. |
| **SR1-008** | `WARN` | **Fixed.** `DEC-066` is quoted with its scope ("**from dictation**"); the whole-product *write* claim rests on INT-014's project-scoped statement (supported by `H51` as evidence); the project-wide *read* ban is now labelled an **agent scope decision, SD-012**, stricter than the human records and consistent with them, with AS-1 as its single preserved exception. |
| **SR1-009** | `WARN` | **Fixed.** G6 now separates a hard tripwire (six stale-promise phrasings, expected **0**; measured 0 at base) from the acceptance mechanism: T-010/MV-006's read-through with a fixed per-document verdict format that adjudicates the "imply" half, including phrases such as "the previous clipboard contents are restored after insertion" that the tripwire would not catch. `docs/troubleshooting-permissions.md:37` ("No clipboard fallback is involved.") is a correct negated sentence and is explicitly permitted. |
| **SR1-010** | `WARN` | **Fixed.** §3.1 row 2, SD-010, G6 and G7 now agree: exactly **one** AGENTS.md line is added; it carries both the suite name and the `swift test` agreement; no other AGENTS.md line may mention `PasteboardInvariantTests`; G6 asserts a count of 1 and G7 expects a one-line AGENTS.md diff. |
| **SR1-011** | `WARN` | **Fixed.** R-001 and §2.3 cross-reference the macOS-product boundary as an agent scope decision (`SD-008`) applied to a project-scoped human statement, with RX-2 as the disclosed residual. No escalation was invented. |
| **SR1-012** | `NIT` | **Fixed.** G7 now says **four** of the seven pre-existing `catch` sites are in `SpeechService.swift` (:123, :138, :239, :254), the other three being `Transcriber.swift:376` and `GeminiTranscriber.swift:73/88`; the numeric expectation stays 7. |
| **SR1-013** | `NIT` | **Fixed.** F-003 now names the real event/effect pair: reducer emits `.historyCopyRequested` (`AppStore.swift:76`, reduced at `:102`) producing effect `.copyHistoryText(entry)` (`:21`, emitted at `:103`, consumed at `MainPageRuntime.swift:357`). |
| **SR1-014** | `NIT` | **Fixed.** §10.3 now says the guard itself writes nothing, while T-005 may create fixture directories/files **only under the run-owned `TestPaths.root`**, per the existing `OfflineTestCase`/`TestPaths` convention. |
| **SR1-015** | `NIT` | **Fixed.** §2.2's meta-claim is softened to "every record this spec uses, and every record it excludes", and the remaining intents/decision ranges are enumerated in a "read and confirmed not relied on" sentence. |
| **SR1-016** | `NIT` | **Fixed.** The INT-009 citation is now `DEC-029`–`DEC-032` and `DEC-035`–`DEC-043` (its own records); `DEC-033`/`DEC-034` remain under INT-010. |

No r1 finding required a human decision, so **no escalation was added, answered or resolved**: §8 stays at three
unresolved human questions (E-001, E-002, E-003). Review r1 independently confirmed the audit evidence, allowed-site
semantics, escalation ownership and scope discipline elsewhere; this revision does not widen scope.

## 1. Purpose and non-goals

INT-014's rule is already implemented and merged in INT-018 (`DEC-055`, `DEC-066`, `DEC-067` → the merged history
feature). What INT-014 still owes is the part INT-018 explicitly deferred
([transcription-history-spec.md](<docs/transcription-history-spec.md>) §1, §2.2): an **INT-014-wide audit claim**, a
durable **enforcement** of the clipboard invariant over the whole macOS product rather than only over dictation output
and the history Copy action, documentation consistency for that claim, and an honest disposition of the records that
remain human-owned (INT-014 lifecycle, GitHub issue #4, release verification — §8, **not resolved here**).

In scope (this run's deliverable):
1. The global clipboard invariant for Echo's macOS product, stated once with its two preserved, human-authorized
   exceptions and their authority (§2.1 `R-001`–`R-004`, §2.3).
2. A **complete, objective audit** of every pasteboard API site in `Sources/superwhisper/**`: enumerated, classified
   allowed/forbidden, evidenced by an allowed-site table with complete token accounting, containment assertions and
   required contexts (§4.3, §4.4).
3. A **durable, offline, deterministic enforcement** of that audit inside the repository's existing XCTest invocation,
   with an explicit allow-list, one narrowly exempted guard file, fail-closed and non-vacuous acceptance semantics a
   reviewer can prove (§4.5, §7.2, T-001–T-008, G2/G3/G5).
4. Preservation of the merged INT-018 behavior, the standard Edit menu, the Services read, and the INT-009/INT-013
   contracts (§2.4, `R-003`/`R-004`/`R-007`–`R-009`).
5. Documentation consistency for the current-state docs a coding agent or user reads (§2.1 `R-010`, G6, T-010).
6. A bounded escalation record for the three human-owned questions this contract cannot decide (§8).

Smallest expected patch surface (§3.1): **one new test suite** (the single exempt file of §2.3), **one added AGENTS.md
pointer line**, **one committed audit-evidence document**, and the build-loop's `devlogs.md` entry. **Zero changes to
`Sources/superwhisper/**`** — the product already satisfies the invariant at this base commit, and this intent must not
"fix" what is already correct.

Non-goals and hard boundaries for the build loop:

- **No behavior change** to the already-approved-and-merged dictation/history feature: no change to `TextPaster`, the
  history store, the History tab, tile Copy, Clear, status text, or the output diagnostic (`R-007`). Those are INT-018's
  approved contract; this run verifies them, it does not redesign them.
- **No removal, rewiring or programmatic invocation** of the standard AppKit Edit-menu responder actions
  ([EchoMainMenu.swift](<Sources/superwhisper/UI/EchoMainMenu.swift#L74-L111>)) or of the Services `speakSelection`
  pasteboard **read** ([AppDelegate.swift](<Sources/superwhisper/AppDelegate.swift#L119-L123>)). See `R-003`/`R-004`.
- **No `.hai` human_approved edit, no `.hai` write at all** in this run: INT-014 lifecycle closure and any new human
  evidence record are §8 item E-001, owned by the human.
- **No GitHub mutation**: no issue create/edit/close/comment, no milestone change, no release, no PR. Issue #4's stale
  body is §8 item E-002, a human decision.
- **No `.hai/project.json` edit.** No supported observed-IR delta tooling is installed in this workspace; its
  `cap.insert`/`sys.text_paster`/`constraint.post_event` nodes still describe clipboard-first insertion (residual
  RX-3 in §12 G8). That staleness is **disclosed, not fixed here**, and is not a requirement.
- **No version bump, release, tag, DMG, install, re-sign, TCC reset, `launchctl`, login-item or PR/push action.** No
  claim about any shipped build (§8 item E-003).
- **No new dependency, target or product module; no `Package.swift` change; no iOS change** (the `ios/` legacy
  prototype is outside the audited product — §2.3, SD-008, RX-2).
- **No unrelated refactor, rename or reformat. No new `do/catch`** anywhere; the repository error-handling pattern
  (`try?` + typed results + surfaced status/log) is unchanged, and the seven pre-existing `catch` sites are a floor,
  not a target (§12 G7 names them).
- **No real clipboard, microphone, TCC, login, provider or user-directory operation** in tests or in this run's gates;
  the audit reads source text only and writes nothing (§10.3).
- This writer edits only this one spec file. Code, tests, `AGENTS.md`, the evidence document and `devlogs.md` are the
  build loop's responsibility; commit/push remain orchestrator-owned and are **not** authorized by this spec.

## 2. Traceability summary and normative requirements

Only the `R-*` statements in §2.1 are normative product requirements. Their engineering realization is identified
separately by `SD-*`; `F-*`, `UC-*`, `T-*`, `MV-*` and `G*` are verification/design artifacts and add no authority;
example type names, token spellings and command layouts are non-normative unless an `R-*` says otherwise.

### 2.1 Normative requirements

| ID | Normative requirement | Human authority | Realization / verification |
|---|---|---|---|
| R-001 | Echo's macOS product **shall not** read from or write to any system pasteboard on its own initiative. The only Echo-initiated clipboard write is the explicit per-tile History Copy (`R-002`); the only pasteboard read is the Services selection argument macOS supplies to Echo's Service handler (`R-004`). In particular, dictation output shall be produced by typing at the cursor and by nothing else: no clipboard write, no clipboard read and no clipboard-based fallback on the output path. The **write** rule is human-traced; the product-wide **read** rule is the agent scope decision `SD-012` (stricter, consistent, single exception AS-1), and the macOS-product boundary of this requirement is the agent scope decision `SD-008` (residual RX-2). | write rule: INT-014 statement (`scope: project`), `DEC-055`; dictation read rule: `DEC-066`; read scope: `SD-012`; product boundary: `SD-008` | F-001/002; UC-001/002; T-002/009; MV-003 |
| R-002 | The **only** Echo-initiated programmatic clipboard write in the macOS product shall be the explicit per-tile History **Copy** action, invoked by the user on a specific tile, writing exactly that tile's stored text and nothing else; it shall never occur without that invocation. The failure-reporting behavior of that write (a refused write or a vanished entry is surfaced, never silently reported as success) is **preserved merged behavior** of the approved INT-018 contract, not a new `.hai` instruction (§2.2). | INT-014 `DEC-067`; INT-018 `DEC-069`; failure reporting: approved INT-018 contract R-009 (preservation) | F-003; UC-003/004/010; T-001/009; MV-003 |
| R-003 | Echo **shall preserve** the standard AppKit Edit-menu responder actions (Undo, Redo, Cut, Copy, Paste, Select All) in its own editable text fields, including the credential field whose Paste capability is required by `DEC-010`. Those actions are **user-initiated only**: no dictation, history, output, diagnostic, setup or permission code path shall invoke them programmatically, synthesize their keystrokes, or use them as an insertion fallback. | INT-003 `DEC-010` (evidence `H1`); realization of the preservation is the prior approved INT-018 contract R-009 | F-004; UC-005; T-003/004/009; MV-004 |
| R-004 | Echo **shall preserve** the pre-existing Services `speakSelection` handler and its read of the pasteboard argument macOS supplies with the Service invocation. That read is an Echo-**reactive** read of a Service-provided selection, not an Echo-initiated clipboard interaction, and shall not be removed, rewired or reimplemented by this run. | INT-006 `DEC-023`; INT-010 `DEC-033` | F-005; UC-006; T-001/009; MV-005 |
| R-005 | The macOS product source (`Sources/superwhisper/**`) **shall contain no pasteboard API site other than the two enumerated allowed sites** of §4.3. Every pasteboard-relevant site in the product shall be enumerated from the source tree, classified allowed or forbidden, and evidenced; a newly introduced site shall be a contract violation even though no human record names that future site. (The whole-product *write* rule is human-traced; the whole-product *read* rule is `SD-012`; `DEC-066`'s "every" is dictation-scoped and is quoted as such in §2.2.) | INT-014 statement (project-scoped "the only clipboard write is the user's explicit Copy action on a history tile"); `DEC-066` (dictation-scoped: "Remove **every automatic clipboard interaction from dictation**") | F-006; UC-007; T-001/002/005/006; §4.3/§4.4; G5 |
| R-006 | Echo **shall not** contain any clipboard-mediated insertion or paste path: no synthetic `Command`-modified key event, no `Cmd+V`/virtual-`V` key posting, no shell or AppleScript pasteboard access, and no programmatic dispatch of the Edit-menu editing selectors. Typing at the cursor is the only insertion mechanism besides the user acting directly on Echo's own text fields. | INT-014 `DEC-055`, `DEC-066` | F-001/002/004; UC-001/002/005; T-003/004; G5 |
| R-007 | The merged INT-018 behavior **shall remain unchanged**: (i) dictation types through PostEvent only and returns typed `.inserted`/`.notInserted(reason)`; (ii) for every dictation from a **live** session that is neither cancelled nor retired before the output stage, the successful, non-empty, trimmed transcription is offered to the always-on history before insertion is attempted, ordered newest-first under the 1000-entry FIFO cap, and is reported as saved **only when the store accepted it** — on store failure no saved claim is made and the failure is surfaced; (iii) when insertion is unavailable, the transcript is reported as saved to history **only when the store accepted it** (never as copied, with no clipboard fallback); when the store did not accept it, (ii)'s no-saved-claim rule governs and the failure is surfaced — the combined case names both the insertion failure and the save failure and never claims a save (approved INT-018 contract UC-013); (iv) History is presented as a **tab inside the existing main window**, each tile has a Copy button, and Clear removes everything; (v) the store is persisted and versioned and an unreadable file is never overwritten, truncated, replaced or deleted — this is the approved contract's **disclosed SD-005 safety constraint**, not a human instruction; (vi) no transcript text is logged — the approved contract's **SD-014 privacy rule**, not a human instruction. This is a **preservation** requirement, not a redesign mandate: no observable behavior of that feature may change in this run. | INT-018 `DEC-059`, `DEC-060`, `DEC-061`, `DEC-062`, `DEC-068`, `DEC-069`; INT-014 `DEC-066`, `DEC-067`; (ii)/(iii) mirror the approved INT-018 contract R-003/R-007/R-010 (and UC-013); (v) is that contract's disclosed SD-005 constraint and (vi) its SD-014 rule, both agent-owned and explicitly not human instructions | §2.4; T-009; MV-003 |
| R-008 | The INT-009 main page, recording HUD, retained-window/lifecycle behavior and the no-Speak-UI rule **shall remain unchanged**: setup stays the default page inside the one retained window, recording feedback stays in the nonactivating HUD, closing the window keeps Echo running, and no surface exposes Speak with Echo UI. | INT-009 `DEC-029`, `DEC-030`, `DEC-035`, `DEC-036`, `DEC-037`, `DEC-038`, `DEC-039`, `DEC-040`, `DEC-041`, `DEC-043`; INT-010 `DEC-034` | T-009; MV-004 |
| R-009 | The INT-013 behaviors **shall remain unchanged**: the provider Test is advisory and never blocks setup, the last successful connection receipt persists across launches, and permission state is re-read when the user returns to Echo. | INT-013 `DEC-049`, `DEC-050`, `DEC-051` | T-009; MV-004 |
| R-010 | Repository documentation that describes Echo's **current** output behavior shall not state or imply an automatic clipboard write or a clipboard fallback. `README.md`, `AGENTS.md`, `docs/SETUP.md` and `docs/troubleshooting-permissions.md` shall remain consistent with `R-001`/`R-002`/`R-003`. Mentions of the removed fallbacks are permitted **only** in explicitly negated or historical form. | INT-005 `DEC-020`, `DEC-021`, `DEC-022` (documentation currency); INT-014 `DEC-055`, `DEC-066` (the clipboard behaviour the docs must describe) | F-006; T-010; MV-006; G6 |

**Reading rule for `R-001`.** "On its own initiative" means without a fresh, specific user action addressed to the
clipboard. `R-002`'s tile Copy is such an action. The Edit-menu command in `R-003` is such an action (the platform
performs it; Echo does not). The Service invocation in `R-004` is an action of another app, and the pasteboard it
supplies is read by macOS on Echo's behalf as a Service argument.

### 2.2 Coverage disposition — every record this spec uses, and every record it excludes

- **INT-014** (`lifecycle: active`, evidence `H46`, `H51`) — normative and **fully covered**:
  - the intent statement ("Dictation does not interact with the clipboard at all; the only clipboard write is the
    user's explicit Copy action on a history tile", `scope: project`) → `R-001` + `R-002`; its **write** clause ("the
    only clipboard write is …") is the whole-product write authority for `R-005`;
  - `DEC-055` ("Transcript output must never silently overwrite the user's clipboard contents") → `R-001`, `R-006`;
  - `DEC-066` ("Remove **every automatic clipboard interaction from dictation**: Echo does not write the pasteboard when
    inserting text and does not fall back to the clipboard when insertion is unavailable") → `R-001` (dictation read
    ban), `R-006`, `R-007`; note the "every" is **dictation-scoped** — the whole-product audit of `R-005` rests on the
    project-scoped statement above, not on this decision;
  - `DEC-067` ("The only clipboard write is an explicit user action: a Copy button on a transcription history tile")
    → `R-002`.
  `H46` and `H51` were read directly as the human evidence for those decisions; they are not separate requirements.
  `H51`'s "We will not interact with the clipboard" supports the strict reading but is **evidence**, not a normative
  record: the product-wide *read* ban is disclosed as the agent scope decision `SD-012`. The INT-014 decisions are
  implemented at this base commit; `R-005` closes the remaining, explicitly deferred part ("an INT-014-wide audit
  claim", transcription-history spec §1/§2.2). **The INT-014 lifecycle record itself is not touched here**; see §8
  E-001.
- **INT-018** (evidence `H49`, `H50`, `H51`) — preserved, not re-specified: `DEC-059` → `R-007`(ii)/(v);
  `DEC-060` → `R-007`(ii)/(iv); `DEC-061` → `R-007`(iv); `DEC-062` → `R-007`(ii); `DEC-068` → `R-007`(iii);
  `DEC-069` → `R-002` and `R-007`(iv); `DEC-070`/`INS-009` are **not behavioural and not traced to any `R-*`** — they
  required filing the history issue in the `v1.0.0` milestone, which issue #8 already satisfies (verified `OPEN`,
  milestone `v1.0.0`, before this run; transcription-history spec §2.4). This run creates nothing and mutates nothing.
  The approved contract's own R-003/R-007/R-010 are cited by ID as the precise wording `R-007` preserves.
- **INT-003** `DEC-010` (evidence `H1`: "i can type in the openai api key box, but i cannot paste") → `R-003`. This is
  the reason the standard Edit menu and its `Paste` selector must not be removed: without them `Cmd+V` in Echo's own
  credential field silently does nothing
  ([EchoMainMenu.swift](<Sources/superwhisper/UI/EchoMainMenu.swift#L3-L8>) documents exactly that). `DEC-011`–`DEC-017`
  (config seeding, provider fields, key-field width) are untouched context; `H1` is evidence, not a requirement.
- **INT-009** (`DEC-029`–`DEC-032`, `DEC-035`–`DEC-043`, `lifecycle: active`) → `R-008`, and its setup page (which hosts
  the editable fields) is part of the `R-003` preservation surface. `DEC-031`/`DEC-032`/`DEC-042` are **design-process
  records** (generate UI renders; approve the visual direction; commit `docs/ui-drafts/`) — they are not behavioural
  records, are not relied on by any `R-*`, and no render is produced here.
- **INT-010** `DEC-033` (`Speak with Echo` remains gated and its packaging is that intent's contract) and `DEC-034` (no
  Speak UI) → `R-004`, `R-008`. The `speakSelection` pasteboard **read** stays exactly as it is: it reads a
  Service-provided selection rather than performing an Echo-initiated interaction, and `R-001` names it as the single
  enumerated read instead of leaving it as an undeclared exception.
- **INT-013** `DEC-049`, `DEC-050`, `DEC-051` → `R-009`. `DEC-052`, `DEC-053`, `DEC-054` (install runbook, printed
  verification steps, release-candidate fold-in) are untouched records for later workflow runs and are outside this
  run's scope.
- **INT-005** `DEC-020` (`docs/SETUP.md` is the single doc to hand a coding agent), `DEC-021` (permission
  troubleshooting in-repo), `DEC-022` (keep `AGENTS.md` and `README` in sync) → `R-010`.
- **INT-006** `DEC-023` (other apps reach Speak through a macOS Services item on the selection) → `R-004`.
- **Read and confirmed not relied on:** INT-001 (`DEC-001`–`DEC-004`: providers), INT-002 (`DEC-005`–`DEC-009`:
  distribution/release, including `DEC-008`'s version-bump rule — the release question is E-003, not this spec),
  INT-004 (`DEC-018`/`DEC-019`: permissions), INT-007 (`INS-001`/`INS-002`), INT-008 (`INS-003`–`INS-006`), INT-011
  (`DEC-044`–`DEC-046`), INT-012 (`DEC-047`/`DEC-048`), INT-006 `DEC-024`–`DEC-028` (summary/audio behaviour). None of
  these mentions a pasteboard, and none is cited as authority anywhere in this document.
- **Explicitly NOT authority, never upgraded here:** `RES-014` (describes the pre-INT-018 unconditional copy-before-
  insert behavior; factual context for what was removed), `RES-015` (snapshot/restore is not reliably implementable, so
  removal was preferred; context only — it is **not** the source of `R-001`), `ASM-009` (soft: removing automatic
  writes is safe because history retains text; `R-007` traces to `DEC-060`/`DEC-068`, not to this assumption — see
  §7.1), every `OBS-*` (outcomes, including the `v0.4.0.rc.2` release observations — **not** evidence for a
  shipped-build claim in this run, §8 E-003), and every `ACT-*` (not instructions, not precedent). `RES-018`/`RES-019`
  are other intents' context. The one `open_questions` entry (short Speak selections) is unrelated and untouched.
- **Trace hygiene note (r1 SR1-007, completed for r2 SR2-004).** Where a clause of an `R-*` is preserved merged
  behaviour or an agent-owned constraint rather than a `.hai` decision, this document says so in the authority column
  instead of borrowing a decision ID: `R-002`'s failure reporting and `R-003`'s menu preservation are the approved
  INT-018 contract's R-009 behaviour; `R-007`'s store conditions (ii)/(iii) are that contract's R-003/R-007/R-010 and
  its UC-013; `R-007`(v)'s no-overwrite guarantee is that contract's **disclosed SD-005 safety constraint** and (vi)'s
  no-transcript-logging rule is that contract's SD-014 (agent-owned) — the approved contract itself states the no-overwrite guarantee is "not
  a new human instruction", so neither is traced to a `.hai` DEC here either.

### 2.3 Audit scope and product boundary

**In audit scope (normative, `R-005`):** `Sources/superwhisper/**` — the 22 Swift files of the single
`Package.swift` executable target `Echo` (verified: `.executableTarget(name: "Echo", path: "Sources/superwhisper")`).

**The single exemption rule (normative for this run; defined here once, referenced everywhere else).** The audit has
exactly **one** exempt file in the repository — the guard suite itself, identified at runtime by its own `#filePath`,
never by a hardcoded name. The exemption grants exactly two things and nothing else:

- **(L) Literal permission.** The guard file may *name* the family-A, family-B and family-C tokens **inside string
  literals** — its token tables and its fixture texts. That is why every test-target purity scan (families A and B)
  excludes that one file: a guard that cannot name a token cannot match it, and obfuscating the names
  (`"mask" + "Command"`) is explicitly not the design (ASM-L3).
- **(N) No-call rule.** The guard file must not *use* any of them: it contains **no `import AppKit`**, and **after its
  string literals are removed** it contains **none** of the family-A, family-B or family-C tokens. Comments are **not**
  string literals — a token in a comment is treated as code and fails this rule. A real pasteboard call, an AppKit
  import, or a dynamic-dispatch use in the guard file therefore fails T-008/G3; fixture text such as
  `let planted = "let pb = NSPasteboard.general"` is permitted because it is a literal, not code.

The exemption **never** applies to the product source (no product file may be exempted for any family) and **never**
applies to family C in the test target (family C is product-only). The consequence is one scan matrix, from which every
later section, test assertion and gate derives:

| Scope | Family A | Family B | Family C |
|---|---|---|---|
| `Sources/superwhisper/**` (product) | complete per-file accounting per §4.3 (exactly AS-1/AS-2, zero elsewhere) — **no exemption** | zero product-wide — **no exemption** | exact menu allowances only, anywhere **in the product source** |
| `Tests/EchoTests/**` (test target) | zero **outside the one exempt guard file** | zero **outside the one exempt guard file** | **not scanned** (`NSText.` ×5 and `sendAction(` ×7 legitimately exist there) |
| the guard suite file | literal permission (L), enforced no-call rule (N) | literal permission (L), enforced no-call rule (N) | literal permission (L), enforced no-call rule (N) |
| fixture files | none are `.swift` files inside the two scopes; matcher fixtures are in-memory strings and discovery fixtures live under `TestPaths.root` | same | same |

This is a disclosed agent extension of the product invariant (SD-005); dropping the test-target scans changes no
`R-001`/`R-002` claim, and widening the exemption beyond the guard file is not an SD revision.

**Out of audit scope, with reasons:**

- `ios/**` — the legacy iOS/SwiftUI prototype. It is **not** a `Package.swift` target, is not built by `swift build` /
  `swift test`, and is not the macOS product this intent governs (`Package.swift` lists exactly one executable target
  and one test target; `ios/` is driven by its own `ios/project.yml`, an XcodeGen spec). Its one pasteboard site is an
  **explicit user `Copy` button** ([ios/Echo/ContentView.swift:69](<ios/Echo/ContentView.swift#L69>),
  `Button("Copy") { UIPasteboard.general.string = recorder.transcript }`): a user-invoked write, consistent with the
  principle behind `DEC-067` and **not** an automatic dictation write. INT-014's statement is `scope: project`; the
  narrowing to the macOS product is the **agent scope decision SD-008**, disclosed as residual RX-2, with no iOS change
  authorized in this run. No human escalation is raised because no iOS work is authorized; if the human intends the
  invariant to bind the iOS prototype, that is a new decision (E-003's release question is separate).
- `scripts/**` — installer/packaging scripts; not an Echo-initiated programmatic path at runtime. Measured for
  disclosure only: zero `pbcopy`/`pbpaste`/pasteboard occurrences at the base commit (G5 records the measurement).
- `docs/**` — documentation is governed by `R-010`, not by the code audit. `docs/RESEARCH_superwhisper_echo.md` is
  handled in §7.2 `SD-009` and §12 residual RX-1.

**What the `R-001` claim does and does not cover.** It is a claim about **Echo's own programmatic behavior**. It does
not claim that the system clipboard is never changed while Echo runs: the user, other apps, clipboard managers and
macOS itself can change it. It does not claim that Echo's own text fields cannot be pasted into (that is `R-003`, a user
action). It makes no claim about a shipped build (§8 E-003) and no claim about `ios/` (SD-008/RX-2).

### 2.4 Preservation boundary with the merged INT-018 behavior

At the base commit INT-018 is merged (`8bad157`). The following are **already true and must stay true**; the build loop
verifies them, and any diff that changes them is a defect, not a fix:

- `TextPaster.insertAtCursor` types through PostEvent only and returns typed
  `.inserted`/`.notInserted(.postEventAccessMissing|.typingFailed)`; it has no clipboard dependency to call
  ([DictationController.swift](<Sources/superwhisper/DictationController.swift#L103-L116>)).
- For a live session that reaches the output stage, the trimmed transcript is appended to history **before** insertion
  is attempted, and the user is told it was saved only when the store accepted it; insertion-unavailable is reported as
  saved to history (never "copied"); a store failure never yields a saved claim.
- History is the History **tab inside the existing main window**, newest-first, capped at 1000 entries FIFO, with
  per-tile Copy and a Clear control.
- The only production pasteboard write is the injected `copyTextToPasteboard` seam
  ([MainPageRuntime.swift](<Sources/superwhisper/MainPageRuntime.swift#L522-L526>)) declared as a
  `MainPageDependencies` member ([MainPageRuntime.swift:63](<Sources/superwhisper/MainPageRuntime.swift#L63>)) and
  reached **only** from the `.copyHistoryText` effect, which resolves the tile by id
  ([MainPageRuntime.swift:357-369](<Sources/superwhisper/MainPageRuntime.swift#L357-L369>)); the effect is produced by
  the reducer from `.historyCopyRequested`
  ([AppStore.swift:76,102-103](<Sources/superwhisper/AppStore.swift#L76>)) which is dispatched by the History page's
  per-tile Copy button ([HistoryPageView.swift:154-157, 199-201](<Sources/superwhisper/UI/HistoryPageView.swift#L154-L157>),
  wired at [EchoWindowController.swift:313](<Sources/superwhisper/UI/EchoWindowController.swift#L313>)).
- The Services handler reads the macOS-provided Service pasteboard
  ([AppDelegate.swift:119-123](<Sources/superwhisper/AppDelegate.swift#L119-L123>)).
- The standard Edit menu keeps `undo:`/`redo:`/`cut:`/`copy:`/`paste:`/`selectAll:` responder selectors
  ([EchoMainMenu.swift:74-111](<Sources/superwhisper/UI/EchoMainMenu.swift#L74-L111>)).
- Tests inject a pasteboard sink instead of touching a real pasteboard
  (e.g. `copyTextToPasteboard: { [self] text in pasteboardWrites.append(text); return copySucceeds }`,
  [MainPageRuntimeTests.swift:753](<Tests/EchoTests/MainPageRuntimeTests.swift#L753>); same pattern at
  [MainPageIntegrationTests.swift:976](<Tests/EchoTests/MainPageIntegrationTests.swift#L976>, :1433). No test file uses
  a pasteboard API; the only test file that *names* family-A or family-B tokens is the guard suite, which does so only
  inside string literals and under the single exemption rule and no-call rule of §2.3.

`R-007` restates the *preservation* obligation; it deliberately does **not** re-open INT-018's design questions (store
format, status wording, cap semantics, tab structure). If the build loop believes one of those must change, that is a
`SPEC_CHANGE_REQUESTED` to INT-018, not something this spec authorizes.

## 3. Architecture and component boundaries

### 3.1 Baseline and smallest patch surface

Baseline measured by reading the worktree at `8bad157` (not from summaries), and independently re-measured by review r1:

- 22 Swift files under `Sources/superwhisper/`; `swift --version` = 6.2.3; SwiftPM has no external dependencies.
- 328 test methods exist (`grep -rhoE 'func test[A-Za-z0-9_]+' Tests/EchoTests/*.swift | wc -l` = 328) across the
  27 files in `Tests/EchoTests/` (26 suites plus the `TestPaths.swift` helper); `swift test list | grep -c '/test'` =
  328 (review r1); the merged INT-018 run recorded 328/328 passing and a green release build (`devlogs.md`).
- Pasteboard API surface: **exactly five** family-A occurrences in the product — `NSPasteboard` ×2
  (`AppDelegate.swift:119` parameter type, `MainPageRuntime.swift:523` `NSPasteboard.general`), `string(forType:` ×1
  (`AppDelegate.swift:121`, the Service read), `clearContents(` ×1 and `setString(` ×1 (`MainPageRuntime.swift:524-525`,
  the Copy write). Every other family-A token in §4.4 is ×0 in the product and ×0 in the test target. Family B is ×0 in
  both. Family C: `NSText.` ×4 all in `UI/EchoMainMenu.swift` (92/97/102/107) and `NSSelectorFromString(` ×2 in the same
  file (81/86, `undo:`/`redo:`); `sendAction(`/`NSApp.sendAction`/`perform(#selector(NSText.` ×0 in the product, while
  the test target legitimately has `NSText.` ×5 (`EchoMainMenuTests.swift:16,23,24,25,26`) and `sendAction(` ×7 — which
  is why family C is product-only (§4.4). The lower-case prose word "pasteboard" also appears in doc comments that
  *record the invariant* (`DictationController.swift:103`, `AppStore.swift:77`, `HistoryPageView.swift:4`,
  `MainPageRuntime.swift:579`) — the guard must tolerate those (§7.2 `SD-002`).
- Pre-existing `catch` sites: 7 total — `SpeechService.swift` ×4 (:123, :138, :239, :254), `Transcriber.swift:376`,
  `GeminiTranscriber.swift:73` and `:88`.

Smallest patch surface that satisfies this spec:

| # | Deliverable | Kind | Why it is the minimum |
|---|---|---|---|
| 1 | `Tests/EchoTests/PasteboardInvariantTests.swift` | new test suite, 8 methods (T-001–T-008); it necessarily contains the family-A and family-B token literals **inside string literals** and is therefore the **single exempt file** of §2.3 | The repository has no CI and no linter config; `swift test` is its only repo-wide automated gate. A guard there runs on every future `swift test` and fails on a new site. |
| 2 | `AGENTS.md` — **one** added line inside the existing clipboard-convention bullet (`AGENTS.md:154`) naming the enforcing suite and the fact that `swift test` asserts the invariant | 1 line | Discoverability: the next agent must not delete a suite it does not understand; `INT-005 DEC-022` keeps `AGENTS.md` in sync. No other AGENTS.md line may mention the suite (`SD-010`). |
| 3 | `docs/evidence/INT-014/clipboard-audit.md` | new evidence document | The deliverable of this intent *is* the audit; its enumerated site list, gate exits and executed counts must be reviewable after the git-ignored build logs are gone (`SD-011`). Mirrors the existing `docs/evidence/INT-018/**` convention. |
| 4 | `devlogs.md` entry | 1 short section at build-loop close | Repo convention (`AGENTS.md` "Agent Done Checklist"); owned by the build/orchestrator role, not by this writer. |
| 5 | **Nothing else** | — | **`Sources/superwhisper/**` must not change at all.** If the guard fails against an unchanged product, the guard is wrong, not the product. |

That last row is the scope discipline of this intent: INT-014's remaining scope is *proof*, *preservation* and
*disposition*, not new product behavior.

### 3.2 Component boundaries (the five clipboard-relevant boundaries)

1. **Dictation output boundary** — the injected `outputText` seam (production implementation: `TextPaster.insertAtCursor`,
   [DictationController.swift:274-276](<Sources/superwhisper/DictationController.swift#L274-L276>)). Consumer of a
   transcript; its only output mechanism is PostEvent typing. Clipboard-free by construction (no clipboard dependency
   exists in `TextPaster.Dependencies`). Governed by `R-001`/`R-006`; must not be edited.
2. **History Copy boundary** — reducer event `.historyCopyRequested` → effect `.copyHistoryText(entry)` → runtime
   resolves entry by id → injected `copyTextToPasteboard(text) -> Bool` → terminal `.historyCopyCompleted`. This is the
   *only* Echo-initiated write; the sink is the single seam (`R-002` / `SD-003` allowed site AS-2). The window and the
   page never touch a pasteboard; render performs no I/O (`HistoryPageView.swift:4`).
3. **Platform text-editing boundary** — AppKit responder actions in Echo's own `NSTextField`s, dispatched by the
   platform when the user presses `Cmd+C`/`Cmd+V`/etc. or uses the Edit menu. Preserved (`R-003`); Echo code must never
   dispatch these selectors itself (`SD-004` family C).
4. **Services boundary** — macOS invokes `speakSelection(_ pasteboard: NSPasteboard, …)` with the selection already on a
   pasteboard argument. Echo reads that argument (`R-004`). It is reactive, not initiated by Echo.
5. **Audit boundary** — the new guard suite reads **source text** under `Sources/superwhisper/` and
   `Tests/EchoTests/`, classifies every pasteboard-relevant token against an explicit allow-list, and fails on anything
   unclassified (§4). It touches no product runtime, no clipboard, no network, no user directory; it writes nothing. It
   is the single file exempt from the family-A and family-B test-target scans (§2.3), and that exemption — including the
   no-call rule — is itself asserted.

Nothing else in the product is clipboard-relevant: verified by enumerating the token families in §4.4 over all 22
source files (and re-verified by review r1 with its own commands).

### 3.3 Three independent layers of proof (defence in depth)

| Layer | Artifact | Independent? | Fails how |
|---|---|---|---|
| L1 durable guard | `PasteboardInvariantTests` executed by `swift test` | machine, permanent, runs on every future test invocation | test failure with file:line:token; nonzero exit |
| L2 reviewer command | the shell audit in G5, run by the independent reviewer from the worktree | independent of L1 (no shared code, no shared constants) | any unexpected grep result is a nonzero exit |
| L3 documented truth | `docs/evidence/INT-014/clipboard-audit.md` + `AGENTS.md` pointer + this spec §4.3 | human-readable; survives tooling changes | review finds a discrepancy with L1/L2 |

A proof resting on a single test file would be deletable; L2 and L3 make silent removal visible, and G3 requires the
suite to be non-vacuous and its exemption narrow while G7 pins the diff scope.

## 4. Data model, I/O contracts, validation and state ownership

### 4.1 Audit data model (non-normative names)

```text
AuditedFile       { path: String (scope-relative), text: String }
NormalizedFile    { stripped: String, lineOfStrippedIndex: [Int] }   // SD-013 whitespace-insensitive projection
AllowedSite       { siteID, path, tokenCounts: [token: Int] (complete family-A map, zeros explicit),
                    requiredOccurrences: [(substring, count)], containment: .functionSpan(decl) | .closureSpan(opener),
                    forbiddenTokens: [token], authority }
AuditViolation    { path, line: Int, token, kind: .forbiddenToken | .countMismatch(expected:observed:)
                    | .missingRequiredSite | .missingRequiredContext | .discoveryFailure }
AuditResult       { discoveredFileCount, violations: [AuditViolation], allowedSiteMatches: [siteID: Bool] }
```

`AuditViolation.kind` is the message vocabulary: every failure names the scope-relative path, a 1-based line number and
the exact token (or the count mismatch / missing required site/context). A failure with no path is only legal for
`.discoveryFailure`. Violations report the **original** line number even though matching happens on the normalized
projection (SD-013).

### 4.2 I/O contracts

| Operation | Input | Output | Validation | Failure behavior |
|---|---|---|---|---|
| enumerate | worktree root from `TestPaths.worktreeRoot` (existing `#filePath`-derived constant, `TestPaths.swift:10-11`) + a scope (`product` → `Sources/superwhisper`; `testTarget` → `Tests/EchoTests`) | sorted `[AuditedFile]` for `.swift` files, recursive | **scope-local validation only:** the root is a directory, the scope directory exists, every file in that scope is readable as UTF-8, and that scope's own floor is met (**≥ 22** product files / **≥ 27** test files); the guard's own file is identified by `#filePath` | `.discoveryFailure` violation — the guard fails; it never skips or returns an empty "pass". **The allowed-site files are deliberately not an `enumerate` condition** — they exist only in the product scope; their presence is asserted by the product allowed-site check (T-001/§4.5(3)) |
| normalize | `AuditedFile.text` | `NormalizedFile` | whitespace removed; index→original-line map retained (SD-013) | pure; no failure mode |
| classify | `[AuditedFile]` + the §4.3 allow-list + the §4.4 token families + the exempt-file set | `[AuditViolation]` | pure function; no I/O, no clock, no environment reads | pure: no failure mode beyond returning violations |
| guard assert | whole repo source tree | XCTest pass/fail | the three families are evaluated under the §2.3 scan matrix: product files are never exempted; in the test target only the guard file is excluded, and only from literal matching — its no-call rule is asserted separately (T-008) | `XCTFail` message contains every violation; the test method fails; `swift test` exits nonzero |
| evidence record | guard output + G5 grep output | `docs/evidence/INT-014/clipboard-audit.md` | enumerated site list, per-gate exit status, executed test counts, and the commands verbatim | missing/partial evidence fails G8 |

The audit is **stateless and read-only**: the guard persists nothing, creates no golden files (a stale golden would be
worse than none), reads no environment variable that could redirect source discovery (`ECHO_TEST_ROOT` affects only
artifact paths), and calls nothing outside Foundation file reading. T-005 may create fixture directories/files only
under the run-owned `TestPaths.root` (§10.3).

### 4.3 Allowed-site table (normative acceptance semantics)

There are **exactly two** allowed pasteboard sites in the product. Each must be fully accounted for: the complete
family-A token map (with explicit zeros), the required occurrence counts, and a **containment** assertion. The rules are
bidirectional — a new site fails **and** removing a preserved site fails.

| Site | Scope-relative file | Complete family-A accounting (must equal; every other family-A token = 0) | Required context (exact occurrences + containment) | Authority |
|---|---|---|---|---|
| **AS-1** Services selection **read** | `Sources/superwhisper/AppDelegate.swift` | `NSPasteboard` = 1; `string(forType:` = 1; **0** for every other §4.4 family-A token (24-entry map, zeros asserted) | exactly one `@objc func speakSelection(` declaration; its single `NSPasteboard` occurrence is on that declaration's parameter line; both family-A occurrences lie within that declaration's brace-matched line span (119–124 at base); the file contains **no** write token (`setString(`, `setData(`, `setPropertyList(`, `clearContents(`, `prepareForNewContents(`, `writeObjects(`, `addTypes(`, `declareTypes(`) | `R-004`; INT-006 `DEC-023`, INT-010 `DEC-033` |
| **AS-2** History tile **Copy** write | `Sources/superwhisper/MainPageRuntime.swift` | `NSPasteboard` = 1; `clearContents(` = 1; `setString(` = 1; **0** for every other §4.4 family-A token (24-entry map, zeros asserted) | the identifier `copyTextToPasteboard` occurs exactly **3×** — the declaration `let copyTextToPasteboard: (String) -> Bool`, the call `dependencies.copyTextToPasteboard(`, and the closure label `copyTextToPasteboard: { text in`; all three family-A occurrences lie **strictly inside** that closure's brace-matched line span (522–526 at base); the file contains **no** read token (`string(forType:`, `data(forType:`, `propertyList(forType:`, `availableType(from:`, `canReadObject(`, `canReadItem(`, `readObjects(`, `pasteboardItems`) | `R-002`; INT-014 `DEC-067`, INT-018 `DEC-069` |

**Everything else in the product source:** zero occurrences of every family-A and family-B token, and family-C tokens
only as §4.4 permits (`NSText.` exactly 4× and `NSSelectorFromString(` exactly 2× in `UI/EchoMainMenu.swift`, the two
selector strings being exactly `"undo:"` and `"redo:"`). Where each family is scanned is fixed once by the §2.3 scan matrix and is not restated per
section: family C is **not scanned in the test target**, and the test target's family-A/family-B purity applies outside
the one exempt guard file (literal permission + no-call rule).

**Why "exactly" and not "at most".** "At most" would pass if someone deleted the Services read or neutered the Copy
sink — both are human-approved behavior (`R-004`, `R-002`). "Exactly" makes the guard protect preservation and the
invariant with the same assertion, and the explicit zeros close the r1 gap where a second, different write method
(`setData(`, `setPropertyList(`) inside an allowed file would change no counted token. Consequences of a legitimate
relocation (e.g. moving the sink to a new file) are stated in `SD-003`: it requires an explicit spec/SD revision, which
is the intended friction.

### 4.4 Forbidden surface and measured baseline

Three token families. The token spellings are agent-owned (`SD-002`, `SD-004`); the *effect* is normative. Matching is
whitespace-insensitive (SD-013): a token is matched against a projection of the file with all whitespace removed, and
violations are reported at the original 1-based line, so formatter-split calls such as `pasteboard.setData(` followed by
arguments on the next line, or `pasteboard.string(` / `forType: .string)` split across lines, cannot evade the guard.

| Family | Tokens | Applies to | Baseline at `8bad157` |
|---|---|---|---|
| **A — pasteboard API identifiers** | `NSPasteboard`, `UIPasteboard`, `NSGeneralPboard`, `PboardType`, `pasteboardItems`, `changeCount`, `clearContents(`, `prepareForNewContents(`, `releaseGlobally(`, `addTypes(`, `declareTypes(`, `setString(`, `setData(`, `setPropertyList(`, `writeObjects(`, `string(forType:`, `data(forType:`, `propertyList(forType:`, `availableType(from:`, `canReadObject(`, `canReadItem(`, `readObjects(`, `pbcopy`, `pbpaste` (24 tokens) | product: complete per-file accounting per §4.3, zero anywhere else; test target: **zero usage outside the one exempt guard file**, whose token tables are string literals (literal permission + no-call rule, §2.3) | product: `NSPasteboard` ×2, `string(forType:` ×1, `clearContents(` ×1, `setString(` ×1 (5 hits in 2 files); every other token ×0. Test target: ×0 before the guard exists; the guard suite is the only exempt file. |
| **B — clipboard-mediated paste and dynamic-dispatch vectors** | `maskCommand`, `kVK_ANSI_V`, `osascript`, `NSAppleScript`, `dlsym`, `NSClassFromString` | product: zero — **no exemption**; test target: zero **outside the one exempt guard file** (its token table is string literals; no-call rule, §2.3) | ×0 in the product; ×0 in the test target before the guard exists, and the guard suite is the only exempt file |
| **C — programmatic dispatch of platform text-editing** | `NSText.` (menu only, exactly 4), `NSSelectorFromString(` (menu only, exactly 2, selectors `"undo:"`/`"redo:"`), `sendAction(`, `NSApp.sendAction`, `perform(#selector(NSText.`; additionally any `NSSelectorFromString("paste:` / `("copy:` / `("cut:` / `("selectAll:` is forbidden anywhere **in the product source** | product only (never scanned in the test target) | product: `NSText.` ×4 all in `EchoMainMenu.swift` (92/97/102/107), `NSSelectorFromString(` ×2 (81/86), all other family-C tokens ×0. Test target **not scanned** for family C: `NSText.` ×5 and `sendAction(` ×7 legitimately exist there (r1 SR1-004). |

**Literal naming and the no-call rule.** The guard's token tables and fixtures name the tokens only inside string
literals; the §2.3 no-call rule (no `import AppKit`; no family token after string-literal removal) is what keeps that
literal permission from becoming a loophole. T-008 implements the strip in Swift and G3 mirrors it with `perl`.

**Prose is not an API site.** The lower-case English word "pasteboard" (and "clipboard") in comments is **not** matched
by any family. The product deliberately contains comments that *state* the invariant
(`DictationController.swift:103`, `AppStore.swift:77`, `HistoryPageView.swift:4`, `MainPageRuntime.swift:579`); a guard
that forbade the word would force deleting the documentation of the rule it enforces. `T-007` proves the tolerance with
a fixture. Conversely a *fake* comfort is rejected: the guard matches identifiers and call syntax, not English. Inside
the two allowed files, a comment that mentions a family-A token **counts** toward that file's exact accounting (there are
none at base), which is intentional friction rather than a hole.

**Why families B and C are in contract.** `R-006` is not decoration: writing no pasteboard is insufficient if code can
still synthesize `Cmd+V` over a *user's* stale clipboard (the exact failure `DEC-055`/`DEC-066` forbid), or dispatch
`paste:` into a field. These tokens are the mechanical signature of those paths; the dynamic-dispatch spellings are
included because they are the only realistic way to reach the same selectors without naming `NSText.`.

### 4.5 Validation and failure semantics (what "passing" means)

The guard passes **only** when all of the following hold; each is separately asserted so a failure message says which:

1. **Discovery (scope-local)** — for the product scope ≥ 22 `.swift` files under `Sources/superwhisper`, for the
   test-target scope ≥ 27 under `Tests/EchoTests`; the scope directory exists and every file in it is readable as
   UTF-8; the guard's own file identified by `#filePath`. The presence of both allowed-site files is asserted by the
   product allowed-site check (T-001/§4.5(3)), not by `enumerate`. Otherwise `.discoveryFailure` (fail closed; never a
   vacuous green).
2. **Complete accounting** — for each allowed file, the observed count of **every** family-A token equals the §4.3 map
   (zeros included); every other product file has zero family-A tokens.
3. **Containment and required occurrences** — AS-1's family-A occurrences lie inside the single `speakSelection`
   declaration span and AS-1 has no write token; AS-2's three occurrences lie strictly inside the
   `copyTextToPasteboard: { text in` closure span, the identifier occurs exactly 3×, and AS-2 has no read token.
4. **No growth** — under the §2.3 scan matrix: family B is zero in the product and zero in the test target outside the
   one exempt guard file; family C appears in the product only as the two exact menu allowances, and no
   `paste:`/`copy:`/`cut:`/`selectAll:` selector string appears anywhere in the product source.
5. **Test-target purity with exactly one narrow exemption** — families A and B are zero in every test file except the
   guard suite; the exempt set is exactly the guard file (by `#filePath`); the guard file satisfies the §2.3 no-call
   rule (no `import AppKit`; no family-A/B/C token after its string literals are removed), so the literal permission
   cannot host a real call.
6. **Non-vacuity** — the matcher, exercised as a pure function over synthetic fixtures, reports a planted violation
   (including a formatter-split one and a `setData(` variant), reports count mismatches and missing context, does not
   report prose, and returns nothing for clean input (T-006/T-007). A matcher bug that silently matched nothing fails
   these rather than passing everything.
7. **Determinism and read-only** — no clock, no environment-dependent source discovery, no writes (fixtures for T-005
   live only under `TestPaths.root`).

Failure reporting: one `XCTFail` per violation with `path:line token=<token> kind=<kind>` plus, for count mismatches,
`expected=<n> observed=<m>`; the total violation count is included. No `XCTSkip`, no `XCTExpectFailure`, no early
`return` that could short-circuit the assertions. Exit semantics: `swift test` exits nonzero; a filtered run must still
report `Executed ≥ 8 tests, with 0 failures` when green (zero executed tests is **not** a pass).

### 4.6 State ownership

This intent adds **no runtime state, no persisted state, no new file format and no new user-visible surface**:

| State | Owner | This run's obligation |
|---|---|---|
| System clipboard contents | macOS / the user / other apps — **never Echo** | Echo never reads or writes it except AS-1 (read of a Service argument) and AS-2 (user-invoked write). Echo owns no clipboard state, keeps no snapshot, performs no restore (`RES-015` context). |
| Transcription history | `TranscriptionHistoryStore` actor (INT-018) | unchanged (`R-007`) |
| Dictation/output results | `DictationOutcome` / `AppState` (INT-018) | unchanged (`R-007`) |
| Audit inputs | git-tracked source text | read only; no cache, no golden, no write |
| Guard exemption set | the guard suite's own `#filePath` (transient, in-process) | asserted to be exactly one file; never persisted, never applies to the product |
| Audit evidence | `docs/evidence/INT-014/clipboard-audit.md` (committed) | written by the build loop, reviewed at G8 |

## 5. User/system flows

| ID | Flow (actor → steps → outcome) |
|---|---|
| **F-001** | **Dictation, insertion available.** User holds right Option → audio recorded → transcript returns → transcript saved to history (live session, store accepted) → `TextPaster.insertAtCursor` types via PostEvent → HUD/status reports insertion. **Clipboard interaction: none.** Allowed sites touched: none. |
| **F-002** | **Dictation, insertion unavailable.** PostEvent access missing or typing fails → no clipboard fallback, no `Cmd+V`, no clipboard-only path → transcript remains in history → status states the insertion failure **and** that it was saved to history. **Clipboard interaction: none.** |
| **F-003** | **History tile Copy (the one allowed write).** User clicks the Copy button on a specific tile → typed callback → reducer emits `.historyCopyRequested` (`AppStore.swift:76`, reduced at `:102`) producing effect `.copyHistoryText(entry)` (`:21`, emitted `:103`, consumed `MainPageRuntime.swift:357`) → the runtime resolves the entry **by id** against current state → `copyTextToPasteboard(entry.text)` (AS-2) → `.historyCopyCompleted` → status reflects success/failure. Exactly one write, exactly that tile's text, only after the click; a request for an entry no longer projected writes nothing and still completes with a failure status. |
| **F-004** | **Platform text editing (preserved, user-initiated).** User focuses one of Echo's own text fields and presses `Cmd+C`/`Cmd+V`/`Cmd+X`/`Cmd+Z`/`Cmd+A` or uses the Edit menu → AppKit responder chain performs the action → the field's text changes. Echo code is not on this path. No Echo code dispatches these selectors (family C). |
| **F-005** | **Services invocation (preserved reactive read).** In another app the user selects text and invokes *Speak with Echo* → macOS calls `speakSelection(_ pasteboard: NSPasteboard, …)` → Echo reads the supplied selection and enters the existing Speak flow (gated per INT-010 `DEC-033`). **Echo does not write a pasteboard** and does not read the general pasteboard on its own initiative. |
| **F-006** | **Audit/enforcement (post-build).** Developer or agent runs `swift build` / `swift test` (or the reviewer runs G5 after the guard exists) → the guard enumerates both scopes, classifies against §4.3/§4.4 under the §2.3 exemption, and either passes silently or fails naming every offending path/line/token. At the pristine base commit the guard file does not exist, so G5's test-target commands are meaningless until the build diff exists; G5 is therefore a post-build gate (§12). |

## 6. Interface sketch

Non-normative names; they pin the compatibility boundary the implementation and the tests share. Confidence in the
observable behavior comes from `R-005`/§4.5, not from these spellings.

```swift
// Tests/EchoTests/PasteboardInvariantTests.swift   (new; agent-owned shape, see SD-001)

struct AuditedFile: Equatable {
    let path: String          // scope-relative, e.g. "Sources/superwhisper/AppDelegate.swift"
    let text: String
}

struct NormalizedFile: Equatable {
    let stripped: String            // text with all whitespace removed (SD-013)
    let lineOfStrippedIndex: [Int]  // 1-based original line for each stripped character
}

struct AllowedSite: Equatable {
    let siteID: String                       // "AS-1" / "AS-2"
    let path: String
    let tokenCounts: [String: Int]           // COMPLETE family-A map, zeros explicit
    let requiredOccurrences: [RequiredOccurrence]   // (substring, exact count)
    let containment: Containment             // .functionSpan(declaration:) / .closureSpan(opener:)
    let forbiddenTokens: [String]
}

enum AuditViolationKind: Equatable {
    case forbiddenToken
    case countMismatch(expected: Int, observed: Int)
    case missingRequiredSite
    case missingRequiredContext(String)
    case discoveryFailure
}

struct AuditViolation: Equatable {
    let path: String        // "" only for .discoveryFailure
    let line: Int           // 1-based original line; 0 only for file-level failures
    let token: String
    let kind: AuditViolationKind
}

enum PasteboardAudit {
    static let familyA: [String]                    // 24 tokens, §4.4
    static let familyB: [String]
    static let familyC: [String]
    static let allowedSites: [AllowedSite]          // exactly AS-1, AS-2, with complete maps
    static let minimumProductSourceFiles = 22
    static let minimumTestSourceFiles = 27
    static let editMenuPath = "Sources/superwhisper/UI/EchoMainMenu.swift"
    static let editMenuSelectorCount = 4
    static let editMenuSelectorFactoryCount = 2     // NSSelectorFromString("undo:"/"redo:")
    static let exemptTestFile: String = URL(fileURLWithPath: #filePath).lastPathComponent   // §2.3 single exemption
    static let exemptFamilyScans: [String] = ["A", "B"]     // family C is product-only (§2.3 matrix)
    /// The §2.3 no-call rule: strip string literals, then assert no family token remains (T-008).
    static func codeWithoutStringLiterals(_ text: String) -> String

    /// Pure: no I/O, no clock, no environment. Verified by fixture tests (T-006/T-007).
    static func violations(in files: [AuditedFile], scope: Scope, allowedSites: [AllowedSite],
                           exempt: Set<String>) -> [AuditViolation]

    /// Only file reading; fails closed (a Result, not a thrown error) when a scope is missing or short (T-005).
    /// Result-shaped so the suite needs no new `do/catch`.
    static func enumerate(scopeRoot: URL, scope: Scope) -> Result<[AuditedFile], AuditViolation>
}

enum Scope { case product, testTarget }

final class PasteboardInvariantTests: OfflineTestCase {
    // T-001 … T-008, see §10.1
}
```

Every token table and fixture text in this file is a **single string literal**; the §2.3 no-call rule (no
`import AppKit`; no family token after removing string literals, comments included) is asserted by T-008 in Swift and
mirrored by G3's `perl` strip. `exemptFamilyScans` encodes the matrix so a future family cannot silently become
exempt-aware without an SD revision.

The guard resolves the tree exactly like the existing source-reading test does
([MainPageRuntimeTests.swift:623-637](<Tests/EchoTests/MainPageRuntimeTests.swift#L623-L637>)):
`TestPaths.worktreeRoot.appendingPathComponent("Sources/superwhisper")`, where `worktreeRoot` is derived from
`#filePath` ([TestPaths.swift:10-11](<Tests/EchoTests/TestPaths.swift#L10-L11>)). No new path constant, no env var, no
new dependency. The guard imports only `Foundation` and `XCTest` (no `AppKit`), which G3 asserts.

## 7. Assumptions and agent decision log

### 7.1 Assumptions (soft; consequences stated)

| ID / source | Soft dependency and consequence if false |
|---|---|
| `ASM-009` (state, `agent_derived`, `INT-014`/`INT-018`) | Removing all automatic clipboard writes is safe because history retains the text for manual recovery, including when insertion is unavailable. This run does not depend on it for any `R-*`: `R-001`/`R-002` trace to `DEC-055`/`DEC-066`/`DEC-067`, and `R-007`'s save-and-report behavior traces to `DEC-060`/`DEC-068`. If the assumption is false (history persistence fails), the consequence already recorded in `.hai` applies: the transcript is not recoverable through the app and the status/log must surface the failure — which is INT-018's behavior, preserved by `R-007`. |
| `ASM-L1` (spec-local, **not** a `.hai` record; agent-owned, disclosed) | The base commit's product code already satisfies the invariant, so this run needs no product-source change. Verified by direct enumeration (§3.1, G5). If a later commit introduces a legitimate new clipboard site, this spec's allowed list is wrong for that commit and must be revised explicitly — the guard failing is the correct behavior, not a bug. |
| `ASM-L2` (spec-local, **not** a `.hai` record; agent-owned, disclosed) | The `#filePath`-derived worktree root resolves to the checkout that compiled the tests, so the guard audits the tree it was built from. This holds for `swift test` in this worktree and for a clean CI checkout; it could mislead if a prebuilt test bundle were run from a *different* checkout (not a workflow this repo has). The guard's discovery floor plus the reviewer's independent G5 command bound the consequence. |
| `ASM-L3` (spec-local, **not** a `.hai` record; agent-owned, disclosed) | Textual source analysis is an adequate proof of "no clipboard interaction" for this repository: every realistic AppKit pasteboard entry point is a named symbol, and the common dynamic spellings (`dlsym`, `NSClassFromString`, `NSSelectorFromString` for editing selectors) are covered by families B/C. The guard's own token tables are **string literals** (§2.3 literal permission) and the no-call rule scans the code after stripping them, so naming tokens does not require obfuscation. It does **not** defend against deliberate obfuscation elsewhere (building a token by concatenation in product code), and it does not attempt to. |
| `ASM-L4` (spec-local, **not** a `.hai` record; agent-owned, disclosed; added in revision 2 for r1 SR1-005, extended in revision 3) | Family A is an enumerated content/ownership API list, not a proof over all of AppKit. A pasteboard method outside that list which cannot read or write clipboard content is not detected by name; and matching is textual after whitespace normalisation, so it cannot see through computed strings. Two further conventions are deliberate: (a) inside the two allowed files a family-A token mentioned in a **comment** counts toward that file's exact accounting (intentional friction); (b) in the guard file only **string literals** are exempt — a token in a comment there is treated as code and fails the no-call rule. These are disclosed limits, not claims. Extending the list is a `SD-002` revision, not a spec change. |

`RES-014`, `RES-015`, `RES-018`, `RES-019` are factual context only. `OBS-*` are outcomes and are **not** evidence for
any shipped-build claim here (§8 E-003). `ACT-*` are neither instructions nor precedent. No `ASM-*` is upgraded to a
requirement anywhere in this document.

### 7.2 Reversible engineering decisions (agent-owned)

These are implementation/proof choices, not human preferences. A cheap local change may revise an SD with evidence
while keeping its ID and traces. Changing `R-*` behavior, removing the standard Edit menu or the Services read,
reintroducing an automatic clipboard write, changing the merged INT-018 behavior, or claiming INT-014 closure is
**not** an SD.

| ID | Choice, rationale, consequence if revised, affected IDs |
|---|---|
| **SD-001** | **Enforcement lives in the existing XCTest target** as one new suite `Tests/EchoTests/PasteboardInvariantTests.swift`, executed by the ordinary `swift test` invocation. Rationale: the repo has **no** CI workflows and **no** linter/formatter config (`AGENTS.md`), so a shell script or a lint config would not run for anyone; `swift test` is the only repo-wide automated gate, and reading source text from tests is an established convention here (`MainPageRuntimeTests:623-640`). Revised: a script + CI job could replace it without changing `R-005`; the gates in §12 would then target that command. Affects `R-005`, T-001–T-008, G2/G3/G5. |
| **SD-002** | **Match API/identifier tokens, never the prose word**, over the 24-token family-A list plus families B and C (§4.4). Rationale: the product's own doc comments state the invariant (`DictationController.swift:103`, `AppStore.swift:77`, `HistoryPageView.swift:4`, `MainPageRuntime.swift:579`) and must not have to be deleted to satisfy a guard; the token list is a single constant. Revised: broadening to prose would force deleting that documentation and produce false failures; extending family A is a normal SD revision evidenced by measurement. Affects `R-005`, T-002/T-003/T-007. |
| **SD-003** | **Complete per-file family-A accounting plus containment**, not "at most" counts: each allowed file declares all 24 family-A counts (zeros explicit), exact required-occurrence counts, and a containment span (§4.3). Rationale: r1 showed that "forbidden token" lists let a *different* write method appear inside an allowed file and that substring presence alone permits a no-op sink with tokens in a comment beside it. Consequence: relocating the sink, adding a second clipboard seam, or commenting a family-A token inside an allowed file all fail and require an explicit revision of this table. Affects `R-002`/`R-004`/`R-005`, T-001, UC-008. |
| **SD-004** | **Clipboard-mediated paste and dispatch vectors are forbidden** (families B and C, §4.4): `maskCommand`, `kVK_ANSI_V`, `osascript`, `NSAppleScript`, `dlsym`, `NSClassFromString`; and in the product `sendAction(`, `NSApp.sendAction`, `perform(#selector(NSText.`, `NSText.` outside the menu, `NSSelectorFromString(` outside the menu or for an editing selector. The menu allowances are exact: `NSText.` ×4 (cut/copy/paste/selectAll) and `NSSelectorFromString(` ×2 (`"undo:"`/`"redo:"`). Rationale: `DEC-066` forbids the `Cmd+V` fallback; a pasteboard-free insert plus a synthetic Command-V, or a programmatic `paste:` dispatch, is the same forbidden user harm by another route. Test-target usage of `sendAction(`/`NSText.` is legitimate view-test plumbing, which is why family C is product-scoped (r1 SR1-004). Affects `R-001`/`R-003`/`R-006`, T-003/T-004. |
| **SD-005** | **The single exemption rule** (§2.3) governs the whole audit: exactly one exempt file (the guard suite, by `#filePath`), with (L) literal permission — the tokens may be *named* inside string literals — and (N) no-call rule — no `import AppKit`, and no family-A/B/C token after string-literal removal. Test-target purity therefore means **families A and B are zero outside that one file**; the product never has an exemption; family C is product-only. Rationale: `AGENTS.md` Testing Guidelines forbid real clipboard operations from tests; a guard must name the tokens it matches; the no-call rule keeps the literal permission from hiding a real call; and defining the rule **once**, with a scan matrix, is what prevents the per-family self-contradiction that r1/r2 found. Revised: dropping the test-target scans changes no `R-001`/`R-002` claim; widening the exemption beyond the guard file, or exempting a family from the product, is **not** an SD revision. Affects `R-005`, T-003/T-008, G3, G5#3/#5. |
| **SD-006** | **Fail-closed, non-vacuous guard design**: discovery floors (≥ 22 product, ≥ 27 test files), both allowed-site files must be discovered, unreadable/missing scope is a failure, no `XCTSkip`/`XCTExpectFailure`/early-return short-circuit, and the matcher is a pure function proven by positive **and** negative fixtures — including a formatter-split token, a `setData(`-in-AS-2 case, a comment-beside-no-op-closure case, a family-B token, and prose-only input. All fixtures are **in-memory strings** whose token occurrences are spelled inside string literals (the §2.3 literal convention), so they satisfy the guard file's no-call rule; discovery fixtures for T-005 are created only under `TestPaths.root` and are never `.swift` files inside the two scopes. Rationale: the dominant risk of a source-scanning guard is a silent empty pass; the second risk (r1) is a self-exemption that hides a violation. Affects `R-005`, T-005/T-006/T-007/T-008, G3. |
| **SD-007** | **A reviewer-executed shell audit (G5) stays as an independent second check**, deliberately not sharing code with the guard, and is documented as a **post-build** gate (at the pristine base commit the guard file does not exist, so its test-target commands cannot run). Rationale: a single deletable test file cannot carry a whole-product claim; the reviewer command reproduces the enumeration from `grep` and pins exact expected counts (5 product hits across exactly 2 files with exact per-file token counts), so deleting or weakening the suite is visible at review. Affects `R-005`, G5/G7. |
| **SD-008** | **`ios/` is excluded from the audit as a product-boundary decision**, because it is not a `Package.swift` target and not the macOS `Echo` product; its single `UIPasteboard` write is an explicit user Copy ([ContentView.swift:69](<ios/Echo/ContentView.swift#L69>)), consistent with `DEC-067`'s principle and not an automatic dictation write. No iOS change is authorized. Consequence: `R-001`/`R-005` are scoped to the macOS product although INT-014's statement is `scope: project`; this is an agent scope decision, disclosed as RX-2, and a revived iOS surface needs its own intent and audit extension (r1 SR1-011). Affects `R-001`/`R-005` scope, §2.3. |
| **SD-009** | **Dated historical research is disclosed, not rewritten.** `docs/RESEARCH_superwhisper_echo.md` is dated "Generated: 2026-08-12" and describes the pre-INT-018 clipboard-first cascade (its lines 12/39/88). It is a historical artifact, not a current-state contract; `INT-005 DEC-020` designates `docs/SETUP.md` as the document handed to a coding agent, and `R-010` governs the current-state docs. Consequence: the residual staleness is disclosed as RX-1 (§12 G8) rather than fixed. Affects `R-010`, G6. |
| **SD-010** | **Exactly one added line in `AGENTS.md`**, inside the existing clipboard-convention bullet (`AGENTS.md:154`), carrying both the enforcing suite's name and the statement that `swift test` asserts the invariant. No other AGENTS.md line may mention `PasteboardInvariantTests` (G6 asserts a count of 1; G7 expects a one-line AGENTS.md diff). Rationale: discoverability with the minimum diff; `INT-005 DEC-022` keeps `AGENTS.md` in sync (r1 SR1-010). Affects `R-010`, G6/G7/G8. |
| **SD-011** | **The audit evidence is a committed document** `docs/evidence/INT-014/clipboard-audit.md` (enumerated site list with file:line:token, the two allowed sites with their complete accounting and authority, every gate command with exit status, and the executed test counts), following the existing `docs/evidence/INT-018/**` convention. Rationale: the deliverable of this intent is the audit itself, and build logs live under the git-ignored `logs/`; without a committed record the claim is unverifiable later. It is evidence, not a second spec, and it makes no normative statement. Affects `R-005`, G8. |
| **SD-012** | **The product-wide *read* ban is an agent scope decision.** The human records require: no automatic dictation clipboard interaction (`DEC-066`), no silent overwrite (`DEC-055`), and only the explicit tile Copy as a write (INT-014 statement/`DEC-067`). They do not decide whether some *other*, future Echo path could read a pasteboard. This spec forbids all such reads because the audit's value is the whole-product claim and the product has exactly one read (AS-1). `H51`'s "We will not interact with the clipboard" is evidence supporting this choice, not a normative record. Consequence: enabling any new read anywhere requires an explicit SD revision (and a new allowed site); the requirement is stricter than, and consistent with, the human records, and is never presented as human-traced. Affects `R-001`/`R-005`, §2.2. |
| **SD-013** | **Matching is whitespace-insensitive.** Each file is scanned through a projection with all whitespace removed, keeping a character→original-line map so violations report real line numbers. Rationale: r1 showed that a formatter-split call (`pasteboard.string(` / `forType: .string)` on separate lines, `pasteboard.setData(` followed by arguments) escapes literal token matching inside the allowed files, where the `NSPasteboard` token already exists and so cannot be the tripwire. Revised: a stricter normalisation would also strip comments; a looser one would reopen the gap. Residual limits are in ASM-L4. Affects `R-005`, §4.4/§4.5(6), T-006. |

**Deliberately not an SD.** Excluding a *real* pasteboard read/write from the audit, widening the test-target exemption
to any file other than the guard suite, weakening §4.3 to "at most", removing the Edit menu or the Services handler,
editing `.hai`, closing issue #4, or claiming a shipped build are all outside agent authority (§8).

## 8. Escalations

**Unresolved human escalations: three (E-001, E-002, E-003).** This contract does **not** resolve them, does not
assume an answer, and the build loop must not act on them. Each is a one-way (human-owned) decision: lifecycle truth,
public issue state, and release claims are not reversible engineering choices. None of them blocks the build work in
§12 — the deliverables are complete without them; only the *disposition narrative* after the gates is affected. No r1
finding added or required a human question.

**E-001 — INT-014 lifecycle closure.**
Question: *Should INT-014 be marked `completed` in `.hai/state.yaml` human_approved content now that its three
decisions are implemented and this run's whole-product audit proves the invariant, or should it stay `active`?*
Options and consequences:
- **(a) Close now** after this run's gates pass, by recording new human evidence and setting `lifecycle: completed`
  (a human/checkpoint action; this spec does not edit `.hai`). Consequence: the intent graph stops showing an open
  clipboard intent, but the closure rests on **offline audit evidence only**, with no shipped-build verification (see
  E-003).
- **(b) Leave `active`** until a human-authorized live/release verification exists. Consequence: `.hai` keeps showing
  INT-014 as unfinished even though `DEC-055`/`DEC-066`/`DEC-067` are implemented and audited; future runs may re-open
  questions this run already answered.
- **(c) Close only after a release** that ships the clipboard-free behavior (couples to E-003). Consequence: closure
  waits on the release workflow; the audit becomes pre-release evidence rather than closure evidence.

**E-002 — GitHub issue #4 disposition.**
Question: *How should issue #4 `fix: dictation must not overwrite the user's clipboard` (OPEN, label `bug`/`priority: 1`,
milestone `v1.0.0`) be disposed of, given that its body is stale — it still promises "the clipboard-only fallback stays
available" and "previous clipboard contents are restored after insertion where possible", both of which `H51` +
`DEC-066`/`DEC-067` replaced with removal?*
Options and consequences:
- **(a) Close as superseded**, with a comment citing the merged change and the decisions. Consequence: the tracker
  matches the implemented behavior of the merged branch; the closure should not assert a release verification unless
  E-003 authorizes one, so the comment must say "implemented and audited offline".
- **(b) Comment only, leave OPEN**, correcting the stale desired-behavior text in the comment. Consequence: the issue
  body remains the primary description and keeps promising a fallback that no longer exists; a comment is not a
  contract.
- **(c) Leave untouched.** Consequence: an open priority-1 bug whose stated desired behavior contradicts the shipped
  product remains the record future agents and users read — the precise confusion this intent exists to end.
Any option requires mutation (`gh issue close`/`comment`/`edit`), which this run is **not** authorized to perform.

**E-003 — release verification claim.**
Question: *Should the clipboard-free behavior be verified in a shipped/installed build (install a new build, re-grant
TCC as needed, dictate live while observing pasteboard change counts/hashes, then exercise the tile Copy) before any
external claim, or does offline evidence suffice for this run?*
Options and consequences:
- **(a) Offline only (this run's contract).** No release, install, TCC or live-provider action is authorized here, so
  no shipped-build claim is made. Consequence: the claim is "the repository at this commit contains no automatic
  clipboard interaction and a guard enforces it"; already-installed older builds keep the old clipboard-first
  behavior until a new release ships.
- **(b) Authorize a separate follow-on run** to build/install and verify with live clipboard observations
  (`MV-003`/`MV-004`/`MV-005` executed for real). Consequence: needs explicit human authorization for
  install/TCC/live calls, and produces the only evidence that supports a user-facing "fixed" statement.
- **(c) Treat the merged INT-018 live validation as sufficient.** Consequence: that evidence was gathered on a
  developer build during the INT-018 run (`devlogs.md`), not on a distributed artifact; using it for a release claim
  would overstate what it shows.

No escalation ID is invented beyond these three, and §8 makes no `.hai` or GitHub mutation.

## 9. Use cases

| ID | Scenario / steps | Expected observable result | Coverage |
|---|---|---|---|
| **UC-001** | Permissions granted; dictate with a fake provider transcript | Text typed at the cursor via PostEvent; `method=inserted` log; transcript saved to history; **zero** clipboard writes or reads on any Echo path (no AS-2 invocation, no AS-1 invocation); status reports insertion | `R-001`/`R-006`/`R-007`; F-001; T-002/T-009; MV-003 |
| **UC-002** | PostEvent access missing, or typing fails; dictate | `.notInserted(post_event_access_missing)` / `.notInserted(typing_failed)`; transcript kept in history; status names the failure **and** "saved to history", never "copied"; no clipboard write, no `Cmd+V`, no clipboard-only path | `R-001`/`R-006`/`R-007`; F-002; T-009 (existing insertion-unavailable tests); MV-003 |
| **UC-003** | Click the Copy button on one history tile | Exactly one write, containing exactly that tile's full text, on the AS-2 seam; status reflects the result; nothing else in the product writes | `R-002`/`R-007`; F-003; T-001/T-009; MV-003 |
| **UC-004** | Dictate three times, then Copy one tile | Write ledger contains exactly **one** entry, equal to the copied tile's text; the three dictations produced none; duplicates by text are still distinguished by tile id | `R-001`/`R-002`; F-001/F-003; T-009; MV-003 |
| **UC-005** | Focus Echo's credential field; paste a key with `Cmd+V`; also try Edit-menu Copy/Cut/Select All/Undo | The field accepts the pasted key (`DEC-010`); all standard commands behave as before; the app does not dispatch any of these selectors itself; nothing is typed into the *target* app through this path | `R-003`/`R-006`; F-004; T-004/T-009 (`EchoMainMenuTests`); MV-004 |
| **UC-006** | In another app, select text and invoke *Speak with Echo* | macOS calls `speakSelection` with the selection pasteboard; Echo reads it; the existing gated Speak flow runs unchanged; Echo writes no pasteboard | `R-004`/`R-008`; F-005; T-001/T-009; MV-005 |
| **UC-007** | A new pasteboard site is introduced into the product — a new `NSPasteboard.general` in any other file, a `setData(`/`setPropertyList(`/`pasteboardItems` use, or a formatter-split `pasteboard.string(` / `forType:` call | The guard fails: message names `path:line token=<token> kind=forbiddenToken` (or `countMismatch` for an allowed file); `swift test --filter 'EchoTests.PasteboardInvariantTests'` exits nonzero with ≥1 failure; G5's independent grep also turns red | `R-005`/`R-006`; F-006; T-002/T-003/T-006; G2/G5 |
| **UC-008** | A preserved allowed site is removed or altered — Services read deleted; Copy sink made a no-op with the tokens retained only in a comment; a second `setString(`/`setData(` added inside the closure | The guard fails with `countMismatch`, `missingRequiredContext` or `forbiddenToken` naming AS-1/AS-2 with expected/observed values; the run is not green | `R-002`/`R-004`/`R-005`; F-006; T-001/T-006; G3 |
| **UC-009** | The audit cannot enumerate a scope (path missing/unreadable, or the checkout is wrong) | The guard fails with `kind=discoveryFailure`; it never reports success with zero files | `R-005`; F-006; T-005; G3 |
| **UC-010** | Copy fails (pasteboard refuses the write) or the requested tile is no longer projected | Status reports the failure; no silent success claim; at most one attempted write; for a vanished entry, **zero** writes and a failure completion | `R-002`/`R-007`; F-003; T-009 (existing copy tests) |
| **UC-011** | Inspect the run's diff after the gates | Only the files in §3.1 changed: the new guard suite, one AGENTS.md line, the evidence document, `devlogs.md`. No `Sources/**`, `Package.swift`, `ios/**`, `scripts/**`, `.hai/**`, other spec, no new dependency, no added `catch` | §1 non-goals, `R-007`–`R-010`; G7; MV-006 |
| **UC-012** | Someone tries to hide a real pasteboard call inside the guard suite file — adds `NSPasteboard.general` **as code** (outside a string literal), adds `import AppKit`, or spells a family-B token in a comment | The guard fails: T-008's no-call rule (no AppKit; no family token after string-literal removal; comments are code) rejects it, so the literal permission cannot host a call; the run is not green | `R-005`; F-006; T-008; G3; SD-005 |

### 9.1 Use-case → verification mapping (honest)

| UC | Offline automated coverage | Manual / physical |
|---|---|---|
| UC-001 | T-002 (no forbidden site), T-009 (`TextPasterTests`, `MainPageRuntimeTests`, `MainPageIntegrationTests` existing no-pasteboard dictation assertions) | MV-003 |
| UC-002 | T-009 (existing insertion-unavailable tests, unchanged) | MV-003 |
| UC-003 | T-001 (AS-2 is the single write seam, with containment), T-009 (`MainPageRuntimeTests:753` sink test, `MainPageIntegrationTests` copy tests) | MV-003 |
| UC-004 | T-009 (copy tests: one write per request, exact text, id resolution) | MV-003 |
| UC-005 | T-004 (`NSText.`/`NSSelectorFromString(` only in the menu, exact counts), T-009 (`EchoMainMenuTests`) | MV-004 |
| UC-006 | T-001 (AS-1 accounting + containment) | MV-005 |
| UC-007 | T-002/T-003 (forbidden-token detection) + T-006 (positive controls incl. split syntax and `setData(`) | — |
| UC-008 | T-001 (complete accounting + containment) + T-006 (count-mismatch, missing-context and comment-beside-no-op fixtures) | — |
| UC-009 | T-005 (fail-closed discovery for both scopes) | — |
| UC-010 | T-009 (existing copy-failure and vanished-entry tests) | — |
| UC-011 | G7 (diff scope), G6 (docs), G9 (authority unchanged) | MV-006 |
| UC-012 | T-008 (exemption narrowness: only exempt file, no AppKit, no qualified access) + G3 | — |

No `T-*` row claims a UC its method does not execute. UC-005's "the app cannot paste into the target app through the
Edit menu" is covered only in the **product-source** sense (no programmatic dispatch exists); a physical check of AppKit
behavior is MV-004 and is **not** claimed offline.

## 10. Automated test plan

All automated verification is **offline and deterministic**, runs under `Tests/EchoTests` via `swift test`, and touches
no clipboard, microphone, TCC state, login item, provider, network or user directory. The guard reads git-tracked
source text only; existing suites use `OfflineTestCase`/`TestPaths` isolation. Any filtered command must report at
least one executed test and zero failures — **exit 0 with zero tests executed is not a pass**.

### 10.1 New test cases (one new suite; 8 methods)

All in `Tests/EchoTests/PasteboardInvariantTests.swift`, names agent-owned but stable once accepted (§9.1 references
them). The suite is the single exempt file of §2.3: its token tables and fixtures are string literals, and its no-call
rule is asserted by T-008.

| ID | Method | Asserts | Maps to |
|---|---|---|---|
| **T-001** | `testAllowedSitesAreExactlyTheTwoEnumeratedSites` | AS-1: complete 24-token map (only `NSPasteboard`=1 and `string(forType:`=1; all others 0), exactly one `@objc func speakSelection(` declaration, both occurrences inside its brace span, no write token. AS-2: complete 24-token map (only `NSPasteboard`=1, `clearContents(`=1, `setString(`=1), `copyTextToPasteboard` exactly 3× (declaration/call/closure label), all three occurrences strictly inside the closure span, no read token. Both files discovered. | `R-002`/`R-004`/`R-005`; UC-003/006/008 |
| **T-002** | `testNoUnallowedPasteboardAPISiteExistsInProductSources` | every discovered product file other than AS-1/AS-2 has zero family-A tokens (all 24); violation message carries path/line/token | `R-001`/`R-005`; UC-001/007 |
| **T-003** | `testNoClipboardMediatedPasteOrDynamicDispatchVectorExists` | family B zero in the product, and zero in the test target **outside this guard suite's own file** (§2.3 matrix); family C in the product only as the two exact menu allowances; no `paste:`/`copy:`/`cut:`/`selectAll:` selector string anywhere in the product source | `R-001`/`R-003`/`R-006`; UC-007 |
| **T-004** | `testEditMenuSelectorsExistOnlyInThePreservedMenuConstruction` | `NSText.` exactly 4× and `NSSelectorFromString(` exactly 2×, all in `UI/EchoMainMenu.swift`; the two selector strings are exactly `"undo:"` and `"redo:"`; the four `NSText.` selectors are cut/copy/paste/selectAll; no `sendAction(`/`NSApp.sendAction`/`perform(#selector(NSText.` in the product | `R-003`/`R-006`; UC-005 |
| **T-005** | `testDiscoveryIsFailClosedAndMeetsTheSourceFloor` | missing scope root → `discoveryFailure`; fewer than 22 product or 27 test files → failure; unreadable file → failure; a valid enumeration returns the floor counts including both allowed sites; the guard's own file is identified by `#filePath` | `R-005`; UC-009 |
| **T-006** | `testMatcherReportsViolationsAndHonorsCompleteAccounting` | pure matcher over synthetic in-memory files: a planted site **written as a string literal** (`let planted = "let pb = NSPasteboard.general"`) in a non-allowed file → `forbiddenToken` at the right line; extra `setString(` in AS-2 → `countMismatch(expected:1, observed:2)`; **extra `setData(`, a formatter-split `setData(`, and a formatter-split `string(` + `forType:` in AS-1** → `countMismatch`/`forbiddenToken` as applicable; tokens retained only in a comment beside `copyTextToPasteboard: { _ in false }` → `missingRequiredContext` and containment failure; missing AS-1 occurrence → `countMismatch`; clean input → no violations | `R-005`; UC-007/008 (non-vacuity) |
| **T-007** | `testProseReferencesAndRealVectorsAreClassifiedCorrectly` | a synthetic file whose comment says "never reads or writes the pasteboard" produces **zero** violations; a synthetic file with a family-B token produces exactly one; a synthetic test file with a family-A token at a path other than the guard's produces exactly one | `R-005`; SD-002/SD-013 tolerance |
| **T-008** | `testTestTargetIsPureExceptThisGuardSuite` | every `.swift` file under `Tests/EchoTests` **except this suite's own file** has zero family-A **and family-B** tokens; the exempt set is exactly this file (identified by `#filePath`), so no other file can be exempted; the file contains no `import AppKit`; and after removing its string literals it contains none of the family-A/B/C tokens (§2.3 no-call rule; comments are not stripped), so a real call cannot hide in it; at least 27 test files were scanned | `R-005`; SD-005; UC-001/012 |

**T-009 — preservation re-run (no new test method is added for it).** The obligation is that the existing suites
listed in §10.2 stay green **unmodified**; the evidence is G4's full-suite run plus these focused re-runs, each of which
must report a nonzero executed count and zero failures (`WT` and `TR` are the gate variables defined at the top of §12):

```bash
cd "$WT"
ECHO_TEST_ROOT="$TR/preserve" swift test --filter 'EchoTests.TextPasterTests'
ECHO_TEST_ROOT="$TR/preserve" swift test --filter 'EchoTests.MainPageRuntimeTests'
ECHO_TEST_ROOT="$TR/preserve" swift test --filter 'EchoTests.MainPageIntegrationTests'
ECHO_TEST_ROOT="$TR/preserve" swift test --filter 'EchoTests.TranscriptionHistoryStoreTests'
ECHO_TEST_ROOT="$TR/preserve" swift test --filter 'EchoTests.EchoMainMenuTests'
ECHO_TEST_ROOT="$TR/preserve" swift test --filter 'EchoTests.MainPageViewTests'
ECHO_TEST_ROOT="$TR/preserve" swift test --filter 'EchoTests.WindowLifecycleTests'
```
Maps to `R-003`/`R-004`/`R-007`/`R-008`/`R-009`. T-009 adds no assertion of its own: if it were made a new test, it
would duplicate the suites and could be weakened independently of them.

**T-010 — documentation consistency audit (reviewer-executed; deliberately not a grep-only XCTest method).**
`R-010` cannot be reduced to a token check: the corrected docs legitimately mention the removed fallbacks in negated
form ("no clipboard write and no `Cmd+V` fallback"), so a naive matcher would either fail on correct text or be tuned
until it passed anything. T-010 is therefore the reviewer reading the four current-state documents against
`R-001`/`R-002`/`R-003` (MV-006) with the fixed verdict format there, supported by G6's narrow tripwire for the
specific stale phrasings. Maps to `R-010`, G6, MV-006.

### 10.2 Preservation ledger — no existing test is changed

This run adds one suite and **must not** rename, delete, skip, disable or weaken any of the 328 baseline test methods.
The following existing suites are the preservation evidence and must stay green **unmodified**:

- `TextPasterTests` — typing-only insertion, no clipboard dependency.
- `MainPageRuntimeTests` — injected sink (`:753`), production composition source assertions (`:623-640`).
- `MainPageIntegrationTests` — injected sink (`:976`, `:1433`), copy/clear/failure behavior.
- `TranscriptionHistoryStoreTests` — store, cap, order, corrupt-file preservation.
- `EchoMainMenuTests` — standard Edit-menu responder actions present (`DEC-010` preservation, `R-003`); its `NSText.`
  occurrences are test-target family-C plumbing, which §4.4 deliberately does not scan.
- `MainPageViewTests`, `WindowLifecycleTests` — INT-009 main page/lifecycle preservation (`R-008`).
- `AppConfigTests`, `PermissionGuidanceTests`-family suites — INT-013/INT-003 preservation (`R-009`, `R-003`).

If any of those fails after this run's diff, the run is red and the diff is the cause — the tests are not to be
adjusted to accommodate unrelated edits. There is **no** supersession: nothing in this intent invalidates a prior
test's premise.

### 10.3 Test safety

- No real pasteboard, microphone, TCC, login, provider, filesystem-user or network operation. The guard itself **writes
  nothing**: it reads tracked source text and, for matcher fixtures, in-memory strings only. T-005 may create fixture
  directories/files **only under the run-owned `TestPaths.root`** (the existing `OfflineTestCase`/`TestPaths`
  convention, which rejects paths outside the worktree's `logs/`), never under `Sources/`, `Tests/` or a user
  directory.
- No sleeps, no timers, no clock reads; discovery sorting is deterministic (path order).
- Logging, if any, goes to the run-owned `ECHO_TEST_ROOT` log (the suite subclasses `OfflineTestCase`), never the
  user's `~/logs`.
- Failure messages contain only paths, tokens, line numbers and counts — **no transcript text**, consistent with the
  INT-018 privacy rule.

## 11. Manual verification checklist

Offline acceptance does not imply OS/live acceptance, and neither implies the other. Every manual item below requires
explicit human authorization for the actions it needs (run the app, install, grant TCC, dictate live, invoke a
Service, call a provider). **In this spec-writing run none of them was executed.**

| ID | Check | Steps | Expected |
|---|---|---|---|
| **MV-001** | Guard is green **and non-vacuous**, with a **narrow** exemption | run G2 and G3; inspect the suite: 8 `func test`, no `XCTSkip`, matcher fixture tests present, discovery floors asserted, self-exemption via `#filePath`, no `import AppKit`, and after string-literal removal no family token in the exempt file | `Executed 8 tests, with 0 failures`; grep shows 8 methods and no skip; the exemption and no-call checks in G3 pass |
| **MV-002** | Baseline suite is green | run G4 | 0 failures; executed count recorded and `≥ 328 + 8` |
| **MV-003** | Live clipboard is untouched by dictation and touched only by tile Copy (**requires authorization: run the app, permissions, provider**) | take a clipboard fingerprint `pbpaste \| shasum -a 256`; dictate 3 short phrases; re-fingerprint; then click Copy on one tile; re-fingerprint | fingerprint **unchanged** across the three dictations; after Copy it equals the sha256 of that tile's text; logs show `method=inserted` and no clipboard vocabulary. Note: the fingerprint commands are the *observer's* actions, never Echo's |
| **MV-004** | Standard text editing preserved (**requires running the app**) | focus the credential field; `Cmd+V` a key; use Edit-menu Copy/Cut/Select All/Undo/Redo; confirm the field behaves normally; then dictate and confirm nothing is written to the target app via a menu path | paste works (`DEC-010`); menu actions work; dictation still uses typing only |
| **MV-005** | Services read preserved (**requires running the app, a provider credential, and another app with a text selection**) | select text in another app; invoke *Speak with Echo*; observe the gated Speak flow | the Service is invoked, the selection is read, the flow behaves exactly as before; no pasteboard write occurs |
| **MV-006** | Documentation review (R-010's acceptance mechanism) | run G6; then **read every** `clipboard`/`pasteboard` mention in `README.md`, `AGENTS.md`, `docs/SETUP.md`, `docs/troubleshooting-permissions.md` and record a verdict per mention in this exact format: `<file>:<line> "<phrase>" → current-state-consistent (negated/historical) \| VIOLATION`; also read the changed files and `docs/evidence/INT-014/clipboard-audit.md` against the gates | zero `VIOLATION` rows; G6's tripwire exits 0; the evidence document matches the gates; diff contains only §3.1 items |
| **MV-007** | Disclosed boundaries re-checked | confirm `ios/` is unchanged and not built by `swift build`/`swift test`; confirm `docs/RESEARCH_superwhisper_echo.md` is unchanged and that this spec discloses it as historical | no iOS/scripts change; residual RX-1/RX-2 stated in the acceptance package |

## 12. Done gates (exact commands)

Every command runs with the worktree as cwd. `WT` and a run-owned test root are fixed at the top; the build loop may use
its own run-owned descendant of `logs/` for `ECHO_TEST_ROOT` but must record the exact value used. Each gate states its
**expected state**; a gate is green only when the observed state equals it and the command's exit status is recorded.

**Gate phases.** G0–G1 are pre-build. **G2–G9 are post-build** and must be run after the build loop's diff (including
the guard suite) exists; running them against the pristine base commit is meaningless, because their commands reference
files the build creates (the guard suite, the evidence document, the AGENTS.md line).

**Gate exit semantics (why the preamble starts with `set -e`).** A gate is green only when **the whole block exits 0**
with `set -e` in force, so an intermediate failing `test`/`grep` aborts the block instead of being masked by a later
passing command. Because bash's `set -e` **ignores failures whose status is inverted with `!`**, absence assertions use the
`absent` helper defined in the preamble (pass only on exit 1 = absent; fail on 0 = present or 2 = command error), and
stripped-stream greps are run against a temporary file rather than a pipeline. Commands expected to be nonzero in a
controlled way use `… || echo`; the two `swift test` gates capture the test process's own status inside an `if` (which
is exempt from `set -e`) and then assert it. The harness table in the Revision 3 section records each block's rc under exactly this
form, and its negative controls show that an intermediate assertion really does turn the gate red.

```bash
WT=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-014-clipboard-free-dictation
TR="$WT/logs/hai-build-loop/INT-014/build"
cd "$WT"
set -e
# bash's `set -e` ignores failures whose status is inverted with `!`, so absence
# assertions use this helper: it passes only when the command exits 1 (pattern absent)
# and fails when the command exits 0 (pattern present) or 2 (command error).
absent() { local rc=0; "$@" || rc=$?; test "$rc" = 1; }
# Token families (§4.4) and the §2.3 exemption rule, defined once and reused by G3/G5/G8.
PAT_A='NSPasteboard|UIPasteboard|NSGeneralPboard|PboardType|pasteboardItems|changeCount|clearContents\(|prepareForNewContents\(|releaseGlobally\(|addTypes\(|declareTypes\(|setString\(|setData\(|setPropertyList\(|writeObjects\(|string\(forType:|data\(forType:|propertyList\(forType:|availableType\(from:|canReadObject\(|canReadItem\(|readObjects\(|pbcopy|pbpaste'
PAT_B='maskCommand|kVK_ANSI_V|osascript|NSAppleScript|dlsym|NSClassFromString'
PAT_C='NSText\.|NSSelectorFromString\(|sendAction\(|NSApp\.sendAction|perform\(#selector\(NSText\.'
EXEMPT='Tests/EchoTests/PasteboardInvariantTests.swift'
PERL_STRIP='s/"(?:[^"\\]|\\.)*"//g'
```

### G0 — Authority, workspace and scope preconditions

```bash
python3 /Users/rawhad/.ai-dotfiles/claude/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$WT"
git -C "$WT" rev-parse HEAD
git -C "$WT" log --oneline -1
git -C "$WT" status --short
shasum -a 256 "$WT/.hai/state.yaml"
cd /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai
npx tsx scripts/validate-state.ts "$WT/.hai/state.yaml"
cd "$WT"
```
**Expected:** verifier reports matching identity and `source_changes: []`; HEAD is `8bad157…` (or a later commit the
orchestrator accepted for this run, recorded); the state SHA-256 is
`02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`; the validator exits 0 with
`valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions,
53 evidence, 1 open questions`. No `.hai` file changed by this run.

### G1 — Compile

```bash
cd "$WT" && swift build
```
**Expected:** exit 0. Record the final line.

### G2 — Guard suite green (exit-code-honest)

```bash
cd "$WT"
mkdir -p "$TR"
if ECHO_TEST_ROOT="$TR/guard" swift test --filter 'EchoTests.PasteboardInvariantTests' > "$TR/guard.log" 2>&1
then rc=0; else rc=$?; fi
tail -25 "$TR/guard.log"
test "$rc" = 0
test "$(sed -nE 's/.*Executed ([0-9]+) tests?, with 0 failures.*/\1/p' "$TR/guard.log" | tail -1)" = 8
```
**Expected:** `rc` is **`swift test`'s own exit status** (captured before any pipeline, so a failing run cannot report
0 through `tail`) and must be `0`; the tail shows the summary; the executed count parsed from the log is exactly `8`
(T-001…T-008). Zero executed tests or any failure makes the last command fail, which is the gate result.

### G3 — Guard non-vacuity, exemption and no-call rule

```bash
cd "$WT"
mkdir -p "$TR"
G="$EXEMPT"
command -v perl >/dev/null
test "$(grep -c 'func test' "$G")" = 8
absent grep -nE 'XCTSkip|XCTExpectFailure' "$G"
grep -n '#filePath' "$G"
absent grep -n 'import AppKit' "$G"
# The token tables are present as literals (non-vacuous exemption) ...
test "$(grep -cF 'NSPasteboard' "$G")" -ge 1
test "$(grep -cF 'maskCommand' "$G")" -ge 1
# ... but the exemption is literal-only: after string literals are removed, no family token remains in code (§2.3 N).
perl -0pe "$PERL_STRIP" "$G" > "$TR/guard-code.txt"
absent grep -nE "$PAT_A" "$TR/guard-code.txt"
absent grep -nE "$PAT_B" "$TR/guard-code.txt"
absent grep -nE "$PAT_C" "$TR/guard-code.txt"
grep -nE 'minimumProductSourceFiles|minimumTestSourceFiles|copyTextToPasteboard: \{ text in|speakSelection\(' "$G"
```
**Expected:** the count is `8`; the `!`-prefixed checks exit 0; the `#filePath` line shows the self-exemption is by
identity; `perl` is available (`command -v` exits 0; if a host lacks it, T-008 is the authoritative no-call check); the
literal-presence checks prove the exemption is actually used (a guard whose token tables were deleted fails here); the
three stripped-stream greps prove **no** family token is used as code; the final grep shows the discovery floors and both
allowed-site contexts asserted in code. Additionally read the suite and confirm the matcher fixture tests (T-006/T-007)
are exercised by real assertions, not dead code.

### G4 — Full baseline + new suite (exit-code-honest)

```bash
cd "$WT"
mkdir -p "$TR"
if ECHO_TEST_ROOT="$TR/full" swift test > "$TR/full.log" 2>&1
then rc=0; else rc=$?; fi
tail -25 "$TR/full.log"
test "$rc" = 0
EXEC=$(sed -nE 's/.*Executed ([0-9]+) tests?, with 0 failures.*/\1/p' "$TR/full.log" | tail -1)
test "${EXEC:-0}" -ge 336
test "$(swift test list 2>/dev/null | grep -c '/test')" -eq "$EXEC"
```
**Expected:** `rc` is `swift test`'s own status and must be `0`; the parsed executed count is `≥ 336` (328 baseline + 8
new; record the exact number); the discovered count equals the executed count. Any baseline failure is a regression from
this run's diff.

### G5 — Independent reviewer audit command (**post-build**; must be run by the reviewer, not the builder)

```bash
cd "$WT"
# 1. Exactly two product files contain any family-A token, and they are the two allowed files.
test "$(grep -rlE "$PAT_A" Sources/superwhisper | wc -l | tr -d ' ')" = 2
test "$(grep -rlE "$PAT_A" Sources/superwhisper | sort | tr '\n' ' ')" = "Sources/superwhisper/AppDelegate.swift Sources/superwhisper/MainPageRuntime.swift "
test "$(grep -roE "$PAT_A" Sources/superwhisper | wc -l | tr -d ' ')" = 5
# 2. Complete per-file family-A accounting (all 24 tokens; the five known ones are the only non-zeros).
test "$(grep -oE "$PAT_A" Sources/superwhisper/AppDelegate.swift | sort | uniq -c | awk '{print $2"="$1}' | tr '\n' ' ')" = "NSPasteboard=1 string(forType:=1 "
test "$(grep -oE "$PAT_A" Sources/superwhisper/MainPageRuntime.swift | sort | uniq -c | awk '{print $2"="$1}' | tr '\n' ' ')" = "NSPasteboard=1 clearContents(=1 setString(=1 "
# 3. Family B: zero in the product; zero in the test target outside the one exempt guard suite (§2.3).
absent grep -rnE "$PAT_B" Sources/superwhisper
grep -rnE "$PAT_B" Tests/EchoTests > "$TR/familyB-tests.txt" || true
absent grep -v "^$EXEMPT:" "$TR/familyB-tests.txt"
test "$(grep -rlE "$PAT_B" Tests/EchoTests)" = "$EXEMPT"
# 4. Family C: only the two exact menu allowances; no programmatic editing dispatch; no editing selector strings.
absent grep -rnE 'sendAction\(|NSApp\.sendAction|perform\(#selector\(NSText\.' Sources/superwhisper
absent grep -rnE 'NSSelectorFromString\("(paste|copy|cut|selectAll):' Sources/superwhisper
test -z "$(grep -rn 'NSText\.' Sources/superwhisper | grep -vE '^Sources/superwhisper/UI/EchoMainMenu\.swift:')"
test "$(grep -c 'NSText\.' Sources/superwhisper/UI/EchoMainMenu.swift)" = 4
test "$(grep -c 'NSSelectorFromString(' Sources/superwhisper/UI/EchoMainMenu.swift)" = 2
test -z "$(grep -rn 'NSSelectorFromString(' Sources/superwhisper | grep -vE '^Sources/superwhisper/UI/EchoMainMenu\.swift:')"
# 5. Family A in the test target: zero outside the single exempt guard suite (§2.3).
grep -rnE "$PAT_A" Tests/EchoTests > "$TR/familyA-tests.txt" || true
absent grep -v "^$EXEMPT:" "$TR/familyA-tests.txt"
test "$(grep -rlE "$PAT_A" Tests/EchoTests)" = "$EXEMPT"
# 6. Disclosure measurement (informational, not a gate condition): scripts are clean; the legacy iOS prototype has one
#    explicit user Copy. Record the output verbatim in the evidence document.
grep -rn 'pbcopy\|pbpaste\|NSPasteboard' scripts || echo "scripts: none"
grep -rn 'UIPasteboard' ios
```
**Expected:** every `test …` and `!`-prefixed command exits **0**; commands 1–5 print nothing on success except the
`grep -c` values captured by `test`; command 6 prints `scripts: none` plus exactly one line —
`ios/Echo/ContentView.swift:69` — the disclosed, out-of-scope legacy prototype. Record each exit status. A nonzero exit
is a failed gate; do **not** record an empty grep's exit 1 as the expected state. Commands 1–4 reproduce the product
audit independently of the guard. Commands 3 and 5 are the **family-B and family-A** halves of the §2.3 exemption: each
filters the one exempt file and then asserts, by exact filename equality, that no *other* test file contains the
tokens — so deleting the guard, widening the exemption, or adding a token elsewhere all turn the gate red. The guard's
own literal-only status is checked at G3.

### G6 — Documentation consistency

```bash
cd "$WT"
# Hard tripwire: stale affirmative fallback promises (measured 0 at base; negated correct sentences do not match).
absent grep -rniE 'copied to clipboard|clipboard-only|clipboard_only|cmdv_fallback|restored after insertion|previous clipboard' \
  README.md AGENTS.md docs/SETUP.md docs/troubleshooting-permissions.md
# One added AGENTS.md line naming the suite + the swift test agreement; exactly one mention.
test "$(grep -c 'PasteboardInvariantTests' AGENTS.md)" = 1
test "$(grep -c 'Clipboard convention' AGENTS.md)" = 1
grep -n 'Clipboard convention' AGENTS.md
test -f docs/evidence/INT-014/clipboard-audit.md
```
**Expected:** the `!` grep exits 0 (no stale affirmative promise; `docs/troubleshooting-permissions.md:37`'s "No
clipboard fallback is involved." is a correct negated sentence and does not match these patterns); `AGENTS.md` names the
enforcing suite exactly once, inside the retained clipboard-convention bullet; the evidence document exists. This gate is
a **tripwire, not the whole of `R-010`**: the "state or imply" half is adjudicated by T-010/MV-006's documented
read-through and fixed verdict format, because a correct sentence may mention the removed fallback in negated form and a
stale sentence may avoid every tripwire phrase.

### G7 — Diff scope and hygiene

```bash
cd "$WT"
git status --short
git diff HEAD --stat
git diff --cached --stat
git ls-files --others --exclude-standard
# Product and other intents must be untouched:
test -z "$(git diff HEAD --name-only -- Sources/superwhisper Package.swift ios scripts .hai spec.md docs/transcription-history-spec.md docs/speak-with-echo-spec.md)"
# Exactly one new spec exists for this run:
test -f docs/clipboard-free-dictation-spec.md
# No added catch (staged + unstaged tracked changes; staging cannot hide it):
test -z "$(git diff HEAD -U0 -- Sources Tests | grep -E '^\+[^+].*\bcatch\b')"
# No catch in new untracked source/test files:
test -z "$(git ls-files --others --exclude-standard -- Sources Tests | while IFS= read -r f; do grep -nE '\bcatch\b' "$f"; done)"
# Baseline catch count must not grow (7 at base):
grep -rcE '\bcatch\b' Sources/superwhisper | awk -F: '{s+=$2} END {print s}'
```
**Expected:** the diff contains **only** `Tests/EchoTests/PasteboardInvariantTests.swift` (new),
`AGENTS.md` (exactly one added line), `docs/evidence/INT-014/clipboard-audit.md` (new), `devlogs.md`, and this spec file
(new, unmodified after acceptance). The first `test -z` exits 0; the catch count prints `7`; of those seven,
**four** are in `SpeechService.swift` (:123, :138, :239, :254) and the other three are `Transcriber.swift:376` and
`GeminiTranscriber.swift:73/88` — all pre-existing, none a target. No `.hai`, `Package.swift`, iOS, scripts, other-spec
or `Sources/**` change.

### G8 — Evidence document (executable checks) and acceptance package

The evidence document `docs/evidence/INT-014/clipboard-audit.md` has a fixed minimum shape: one row per done gate in the
form `| G<n> | <command> | <expected> | <observed> | 0 |` (the last cell is the recorded `rc`), one row each for
`AS-1`/`AS-2` with their complete accounting and authority, and the RX-1/RX-2/RX-3, ASM-L3/L4 and E-001/E-002/E-003
disclosures with the MV-003/MV-004/MV-005 **NOT RUN** note.

```bash
cd "$WT"
EV=docs/evidence/INT-014/clipboard-audit.md
test -f "$EV"
test "$(grep -cE '^\| G[0-9]' "$EV")" = 10
test "$(grep -cE '^\| G[0-9].*\| 0 \|$' "$EV")" = 10
test "$(grep -cE '^\| AS-(1|2) ' "$EV")" = 2
grep -qE "$PAT_A" "$EV"
grep -q 'RX-1' "$EV"; grep -q 'RX-2' "$EV"; grep -q 'RX-3' "$EV"
grep -q 'E-001' "$EV"
grep -q 'MV-003' "$EV"; grep -q 'NOT RUN' "$EV"
absent grep -qE '^\| G[0-9].*\| (TBD|PENDING|\?) \|$' "$EV"
```
**Expected:** exit 0 — the document exists, records exactly 10 gate rows all with a recorded `rc` of `0`, records the two
allowed sites by ID, contains the family-A accounting, records RX-1…RX-3, mentions the unresolved E-001 (and by
implication E-002/E-003 in the same section), discloses `MV-003` as `NOT RUN`, and contains no placeholder gate row.
Then the acceptance package (build-loop log) records, in addition to what this gate checks: the exact commands, the G4
executed count, the MV verdicts, and the confirmation that **no** `.hai` write, GitHub mutation,
release/tag/DMG/install/TCC/`launchctl`/PR/push action, dependency/target change, or product-source edit occurred.

**Residual disclosures (recorded by G8; not requirements, not escalations, not fixed by this run).**

- **RX-1** — `docs/RESEARCH_superwhisper_echo.md` is dated historical research (`Generated: 2026-08-12`) that describes
  the pre-INT-018 clipboard-first cascade (its lines 12/39/88). It is not a current-state contract, and this run neither
  rewrites nor annotates it (`SD-009`); the current-state docs (`AGENTS.md`, `README.md`, `docs/SETUP.md`) are correct.
- **RX-2** — `ios/` is outside the audited macOS product boundary (`SD-008`); its explicit user Copy button is
  consistent with `DEC-067`'s principle but is not covered by this audit, and no iOS change is authorized.
- **RX-3** — `.hai/project.json` is an observed-IR snapshot (revision 7) whose `cap.insert` (line 124),
  `sys.text_paster` (line 315) and `constraint.post_event` (line 504) descriptions still assert clipboard-first
  insertion. No supported observed-IR delta tooling is installed in this workspace, so it is not edited here; it is
  stale metadata, not product behavior, and it is not evidence for or against any `R-*`.
- **ASM-L2/L3/L4** — the audit's disclosed limits: `#filePath`-derived tree resolution, deliberate token obfuscation,
  unlisted non-content pasteboard methods, and comments counting as code for the guard-file no-call rule.
- **E-001/E-002/E-003** — the three unresolved human decisions (§8); this run makes no `.hai` or GitHub mutation and no
  shipped-build claim.

### G9 — Authority unchanged and handoff correctness

```bash
cd "$WT"
shasum -a 256 .hai/state.yaml                       # expected: 02aacad0… (unchanged)
git diff HEAD --name-only -- .hai | wc -l           # expected: 0
git log --oneline -3                                # no new commit created by the build loop without orchestrator authority
```
**Expected:** the state SHA-256 is unchanged from G0; no `.hai` path appears in the diff; no commit/push/tag exists
beyond what the orchestrator explicitly authorized. The handoff reports the spec path, version and SHA-256, the state
SHA-256 and `captured_through`, full trace coverage (`R-001`–`R-010` → INT/DEC/INS), every gate's exact command and
exit status, the T-*/MV-* results, the three unresolved escalations (E-001/E-002/E-003) with the note that they are
**not** resolved here, and the residual disclosures. **No claim of reviewer `PASS` and no claim of INT-014 closure.**
