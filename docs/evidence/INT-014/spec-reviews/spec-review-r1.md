# INT-014 canonical spec — independent SPEC_REVIEW, round 1

Role: **SPEC_REVIEWER** (fresh context; did not write this spec).
Skill contract: `hai-spec-loop` SPEC_REVIEWER. Authority: `<worktree>/.hai/state.yaml`, read directly.
This review was produced only from files I read and commands I ran in the worktree below. No writer summary,
trace table or claimed command output was accepted without independent reproduction.

## Workspace and artifacts audited

```yaml
source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-014-clipboard-free-dictation
branch: hai/INT-014-clipboard-free-dictation
base_commit: 8bad157739290616465261d392de7fe1f9598d83
session_id: session-c11badf8-8348-41a2-9581-a3e6c5c96d42
prior_provenance: session-645abfef-68cf-4f65-add9-94e8bf865b27
```

- Spec: `docs/clipboard-free-dictation-spec.md` — recomputed sha256
  `96bdfee9ca8487c2de29d06fa6b8fd689907554a66a0ad9f14037546611fcd00` (matches the claimed hash), 868 lines.
- State: `.hai/state.yaml` — recomputed sha256
  `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581` (matches), `captured_through: seq-1482` (matches).
  Validator (read-only, run from the source `.hai`): exit 0,
  `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions`.
- Worktree verifier: matching identity, `source_changes: []`.
- `git rev-parse HEAD` = `8bad157739290616465261d392de7fe1f9598d83`; `git log --oneline -1` =
  `8bad157 Merge pull request #10 from RohanAwhad/hai/INT-018-transcription-history`; `git status --porcelain` =
  only `?? docs/clipboard-free-dictation-spec.md`. I changed no tracked file and created no commit.

---

# VERDICT: FAIL

One `SPEC_BLOCKER` (SR1-001) is decisive: the spec's own acceptance gates are mutually unsatisfiable as written, so
the build loop cannot produce a green G5 with a faithful guard. The remaining findings are `WARN`/`NIT`; the trace
coverage itself is almost entirely sound and I independently verified it (see §"Verified trace coverage").

---

## Findings

### SR1-001 — `SPEC_BLOCKER` — Self-referential test-target purity makes T-008 / §4.5(5) / §2.3 / SD-005 / §2.4 / G5#6 unsatisfiable

**Spec locations:** §2.3 line 169 ("`Tests/EchoTests/**` must contain **zero** pasteboard API identifiers",
SD-005), §2.4 lines 222–223 ("The test target contains **zero** pasteboard API identifiers"), §4.5 item 5 line 371
("Test-target purity — zero family-A tokens under `Tests/EchoTests`"), T-008 line 619 ("every file under
`Tests/EchoTests` has zero family-A tokens"), SD-005 line 495, G5 command 6 line 780
(`! grep -rn 'NSPasteboard\|…\|string(forType:' Tests/EchoTests`), G5 expected line 786 ("every `test …` and
`!`-prefixed command exits **0**").

**What I verified:** the guard the spec requires (§4.3/§4.4/§6/T-001–T-008) must *match* the family-A identifiers, so
the token table in `Tests/EchoTests/PasteboardInvariantTests.swift` must contain them. I built the minimal natural guard
file (token list + exact-count table, as §6 sketches) in `/tmp/guard-sim/` and ran G5's command-6 pattern verbatim against
it:

```
$ grep -rn 'NSPasteboard\|UIPasteboard\|NSGeneralPboard\|PboardType\|clearContents(\|setString(\|string(forType:' guard-sim
guard-sim/PasteboardInvariantTests.swift:6:        "NSPasteboard", "UIPasteboard", "NSGeneralPboard", "PboardType",
guard-sim/PasteboardInvariantTests.swift:7:        "clearContents(", "addTypes(", "declareTypes(", "setString(",
guard-sim/PasteboardInvariantTests.swift:8:        "writeObjects(", "string(forType:", "data(forType:", "readObjects(",
guard-sim/PasteboardInvariantTests.swift:12:        "NSPasteboard": 1, "string(forType:": 1, "clearContents(": 1, "setString(": 1,
grep exit=0
```

So `! grep … Tests/EchoTests` (G5#6) becomes exit 1 → G5 fails **no matter what the builder writes**, and T-008 scanning
"every file under `Tests/EchoTests`" includes its own file. The only ways out are (a) an unstated self-exclusion,
(b) obfuscated token spellings in the guard (e.g. `"NS" + "Pasteboard"`), which the spec neither authorizes nor wants,
or (c) deleting the guard's token table — which destroys the guard. I re-read the spec for any exemption (§2.3 line
169, §2.4 line 223, §4.5 line 371, T-008, G5#6, SD-005) and there is none; §4.4 line 343's "Spellings are agent-owned"
concerns the scanned source's token set, not the guard's own file.

**Impact:** the build loop cannot reach G5 green; T-008 fails on itself; §2.4's statement "the test target contains zero
pasteboard API identifiers" becomes false the moment the deliverable exists; builder and build reviewer are forced to
improvise conflicting acceptance rules on a gate the spec calls normative.

**Concrete correction:** state the exemption explicitly and uniformly — e.g. "T-008 scans every `.swift` file under
`Tests/EchoTests` **except `PasteboardInvariantTests.swift` itself**, because the guard must name the tokens it forbids";
change G5#6 to `! grep -rn '…' Tests/EchoTests | grep -v 'PasteboardInvariantTests.swift'`; restate §2.3/SD-005/§2.4's
purity claim as "no pasteboard API *usage* in the test target; the guard's own token tables are the only textual
occurrences"; and add the self-exclusion to MV-001/G3's non-vacuity check so the exemption cannot hide a real violation.

### SR1-002 — `WARN` — R-007's preservation summary drops two conditions that INT-018's approved contract states

**Spec location:** R-007 line 108; §2.2 INT-018 bullet lines 134–137.
**Authority I read:** `.hai` INT-018 `DEC-060`, `DEC-068` (human records; unconditional), and the merged approved
contract `docs/transcription-history-spec.md` §2.1: **R-003** ("For every dictation from a **live** session — not
cancelled and not retired before the output stage …; the transcript is stored only if the store accepts it (R-010). A
transcript that returns after shutdown, cancellation or retirement … shall not be saved"), **R-007** ("when insertion is
unavailable and the store accepted it, the user shall be told it was saved … When the store does not accept it, R-010
governs and no saved claim is made"), **R-010** ("If the store cannot accept it, Echo shall not claim it was saved").
**Finding:** R-007 states flatly "every successful non-empty trimmed transcript is saved …" and "insertion-unavailable is
reported as saved to history with no clipboard fallback", omitting the live-session scope and the store-acceptance
condition. The general clauses in R-007 ("shall remain unchanged", "no observable behavior … may change") keep the
requirement's authority correct, but the enumerated list a builder/reviewer will execute against now reads stricter than
the merged contract and would require claiming "saved" in the store-failure case that INT-018 forbids.
**Impact:** build-review dispute risk against merged tests (T-009/G4); an over-strict R-007 could be "satisfied" only by
falsely reporting saves.
**Correction:** mirror the approved contract in the summary: "for a live session that is neither cancelled nor retired
before the output stage, the transcript is saved … **when the store accepted it**; on store failure no saved claim is
made", and reference INT-018 R-003/R-007/R-010 by ID.

### SR1-003 — `WARN` — `DEC-061` is mapped to R-007 but the tab requirement is absent from R-007

**Spec locations:** §2.2 line 135 (INT-018 `DEC-059…DEC-062` → R-007) vs R-007 line 108.
**Authority I read:** `.hai` `DEC-061` = "Show the history as a tab inside the main window." R-007's enumerated list
("types through PostEvent …; saved newest-first …; insertion-unavailable reported …; each tile has a Copy button; Clear
removes everything; store persisted …; no transcript text is logged") never states that History is a tab inside the
existing main window, and no other R-* restates it (R-008 preserves INT-009's page/HUD/lifecycle, not the tab).
**Impact:** a claimed coverage mapping is not realized in the requirement text; the build loop's preservation evidence
for `DEC-061` is implicit.
**Correction:** add "History is presented as a tab inside the existing main window (`DEC-061`)" to R-007 (or to R-008).

### SR1-004 — `WARN` — §4.3's "everything else under the audit scope" contradicts §4.4's per-family applicability

**Spec locations:** §4.3 lines 332–334 vs §4.4 lines 346–350 and §2.3 lines 169–172.
**What I verified:** the audit scope per §2.3 contains product source **and** the test target (family A only, for the
SD-005 extension). §4.3's closing sentence says "Everything else under the audit scope: **zero** occurrences of every
token in §4.4, with the single further exception that `NSText.` is permitted in `Sources/superwhisper/UI/EchoMainMenu.swift`".
A literal implementation over the whole audit scope would therefore flag the existing tests: `grep -rn 'NSText\.'
Tests/EchoTests | wc -l` = **5**, all in `EchoMainMenuTests.swift` (menu-binding assertions). §4.4's table correctly
scopes family C to `Sources/superwhisper/**` only, so the two sections disagree.
**Impact:** a builder implementing §4.3 literally fails its own guard on unmodified baseline tests; or it silently
narrows §4.3 and the spec's acceptance text and implementation diverge.
**Correction:** restate §4.3's sentence as "Everything else **in the product source** … family C is not scanned in the
test target; the test target is governed only by family A purity (§2.3/SD-005)", i.e. defer applicability to §4.4's
"Applies to" column explicitly.

### SR1-005 — `WARN` — Enforcement residual gaps are neither normalized nor disclosed

**Spec locations:** §4.3 lines 327–330, §4.4 lines 348–350, §4.5 item 3 line 369, SD-006 line 496, ASM-L3 line 476.
**What I verified — three concrete gaps inside the stated acceptance semantics:**
1. **Allowed-file token gap.** AS-1 forbids only `setString(`, `clearContents(`, `writeObjects(`, `data(forType:`,
   `readObjects(`; AS-2 forbids only `string(forType:`, `data(forType:`, `readObjects(`, `writeObjects(`. The other
   family-A tokens (`addTypes(`, `declareTypes(`, `PboardType`, `NSGeneralPboard`, `UIPasteboard`, `pbcopy`, `pbpaste`)
   are neither counted nor forbidden *inside the two allowed files*, and §4.5(3) "no family-A token outside §4.3" is
   ambiguous for them (they are arguably "outside §4.3" but T-001/T-002 don't test them). `T-002` explicitly exempts
   AS-1/AS-2 files.
2. **Unlisted write APIs.** A write added inside AS-2's existing closure using `pasteboard.setData(_:forType:)` or
   `pasteboard.setPropertyList(_:forType:)` changes no counted token, is not a forbidden token, and is not a read
   token — so UC-008 ("Copy sink made a no-op"/"a second `setString(` added") can pass while the seam gains a second,
   different write. Same for `pasteboard.setData(` inside AS-1's handler (no `clearContents(`/`setString(` involved).
3. **Split call syntax.** Token matching is literal, so `pasteboard.string(\n    forType: .string)` (valid Swift, and
   what a formatter may produce) never matches `string(forType:`. For a new site the `NSPasteboard` token still trips it,
   but inside AS-1/AS-2 the pasteboard variable already exists, so a split read/write there evades the guard.
   ASM-L3 discloses dynamic indirection (`dlsym`, `NSClassFromString`), **not** these textual gaps, and §4.5(6)'s
   non-vacuity fixtures do not cover them.
**Impact:** "the guard is green" does not establish R-005/R-002 for the cases above, and the residual is presented as
covered rather than disclosed — exactly the honesty the spec demands elsewhere.
**Correction:** (a) state that inside AS-1/AS-2 **every** family-A occurrence must be accounted for — per-file counts over
the full family-A list with explicit zero entries for the remainder; (b) add the remaining pasteboard write methods
(`setData(`, `setPropertyList(`) to family A/forbidden lists, or disclose them as an explicit residual `ASM`/`RX`;
(c) normalize whitespace/newlines before matching (or add regexes tolerant of split), or disclose split-formatting as a
residual with the L2 shell audit as the compensating control.

### SR1-006 — `WARN` — §4.3's AS-2 "required context" asserts containment, but T-001 only checks substring presence

**Spec locations:** §4.3 AS-2 line 330 ("all three occurrences are inside the single closure literal passed as
`copyTextToPasteboard: { text in … }` … and that member is declared once on `MainPageDependencies`") vs T-001 line 612
("`copyTextToPasteboard: { text in` context present"), §4.5 item 2 line 368 ("required-context substrings present").
**What I verified:** the assertions realizable from the §6 sketch are substring counts; nothing in T-001 checks line-span
containment or the single-declaration claim. A no-op sink with the three tokens retained in a comment beside
`copyTextToPasteboard: { _ in false }` satisfies counts + context while `R-002`'s preservation is violated; existing
`MainPageRuntime.swift:63` (declaration)/`:522-525` (closure) make a line-span assertion easy.
**Impact:** UC-008's "Copy sink made a no-op → guard fails" is not actually achieved by T-001 as specified.
**Correction:** require a containment assertion (the three token line numbers strictly inside the closure's line span,
e.g. between the `copyTextToPasteboard: { text in` line and its closing brace) and add the "declared exactly once on
`MainPageDependencies`" check to T-001; or weaken §4.3's wording to what is actually asserted and disclose the residual.

### SR1-007 — `WARN` — Trace hygiene: several cited records exist but do not state the claimed behavior

All IDs exist (no fabricated ID, and every R still has at least one genuinely supporting record), but §2.2 line 37's
claim that §2.2 "names every record it relies on and every record it deliberately does not use" is contradicted by the
R→authority column's over-inclusion, and the reviewer's rule "every trace is real for the exact claimed behavior" fails
in these places:
- **R-003 (line 104)** cites INT-009 `DEC-029`, `DEC-030`. I read them: DEC-029 = "Treat the window as the app's main
  page, not a settings page…"; DEC-030 = "The main page has two views: setup and recording". Neither mentions text
  fields, responder actions or an Edit menu. The genuine support is INT-003 `DEC-010` (evidence H1) + non-regression
  (and the prior approved INT-018 contract R-009, which preserves the same menu).
- **R-008 (line 109)** cites `DEC-031` (generate UI renders with Gemini), `DEC-032` (renders approved as visual
  direction), `DEC-042` (commit `docs/ui-drafts/` references). R-008's claim is that main page/HUD/lifecycle/no-Speak-UI
  behaviour is unchanged; those records are design-process records, not behaviour.
- **R-007 (line 108)** cites INT-018 `DEC-070`/`INS-009` (file the history issue into `v1.0.0`); R-007's claims are
  behavioural. §2.2 correctly disposes of them (satisfied by issue #8 — I verified `gh issue view 8`: OPEN,
  milestone `v1.0.0`), so they should be covered by the disposition, not by R-007.
- **R-002 (line 103)** includes "shall be reported as failed when it fails", which neither `DEC-067` nor `DEC-069` states
  (it is preserved merged behaviour verified by existing tests).
**Correction:** retrace R-003 to `DEC-010`/`H1` (+ "INT-018 preservation"); drop `DEC-031/032/042` from R-008 or replace
with the behavioural DECs; move `DEC-070`/`INS-009` to the §2.2 disposition; trace R-002's failure-reporting clause to the
preserved INT-018 contract rather than a `.hai` DEC. Keep the other citations (they are accurate).

### SR1-008 — `WARN` — R-005's `DEC-066` quotation over-reads a dictation-scoped decision as whole-product

**Spec locations:** R-005 line 106 and §2.2 lines 125–127 ("DEC-066 ("Remove **every** automatic clipboard interaction")
… "every" is why the audit is whole-product, not per-path").
**Authority I read:** `DEC-066` = "Remove **every automatic clipboard interaction from dictation**: Echo does not write
the pasteboard when inserting text and does not fall back to the clipboard when insertion is unavailable." The "every"
is scoped to dictation. The whole-product **write** claim is genuinely supported by INT-014's project-scoped statement
("the only clipboard write is the user's explicit Copy action on a history tile"), but the project-wide **read** ban in
R-001 is an agent generalization (INT-014's read clause is "Dictation does not interact with the clipboard at all"; the
universal phrasing "We will not interact with the clipboard" is `H51`, i.e. evidence, not a normative record).
**Impact:** low — the requirement is stricter, not weaker, and the product has exactly one read (AS-1, preserved). But
the parenthetical is an inaccurate quotation-based justification, and a whole-product read rule is agent scope being
presented as human-traced.
**Correction:** include "from dictation" in the quotation; state that whole-product scope rests on INT-014's
project-scoped write statement (and H51 as supporting evidence), and label the project-wide *read* rule as an explicit
agent scope decision (SD) consistent with the intent, with `AS-1` as the single preserved exception.

### SR1-009 — `WARN` — R-010's gate is narrower than its normative wording

**Spec locations:** R-010 line 111 ("shall not state or imply an automatic clipboard write or a clipboard fallback"), G6
line 795 (`! grep -rniE 'copied to clipboard|clipboard-only|clipboard_only|cmdv_fallback|clipboard-only fallback'`),
T-010 line 638, MV-006 line 685.
**What I verified:** at the base commit the four documents are clean (G6's grep exits 1 → `!` exits 0; I read every
`clipboard` mention: `README.md:15/24/34`, `AGENTS.md:154/161/164`, `docs/SETUP.md:25/41/447`,
`docs/troubleshooting-permissions.md:37` — all current-state statements are negated/consistent). But the objective gate
matches only five phrases, two of which (`clipboard_only`, `cmdv_fallback`) are source identifiers that cannot appear in
prose, so "state or imply" is in practice judged by reviewer reading (T-010/MV-006). A doc sentence such as "the previous
clipboard contents are restored after insertion" (the issue #4 wording this intent removed) would **not** be caught.
**Impact:** R-010 regression protection is weaker than the requirement; acceptance is partly subjective (disclosed, but
not bounded).
**Correction:** either add the actual historical promise phrasings to G6 (e.g. `restored after insertion`,
`clipboard-only path`/`fallback`, `copies .* to the clipboard`, `previous clipboard`), or state explicitly that G6 is a
tripwire and MV-006's documented reading is R-010's acceptance mechanism, with the four files enumerated and the verdict
format fixed.

### SR1-010 — `WARN` — SD-010 / §3.1(#2) / G6 disagree about how many AGENTS.md edits are allowed

**Spec locations:** §3.1 row 2 line 253 ("one pointer line added to the existing clipboard-convention bullet", "1 line"),
SD-010 line 500 ("**One pointer line** … plus the `AGENTS.md` "Agent Done Checklist"/Testing-Guidelines agreement that
`swift test` covers the invariant"), G6 line 797 (`grep -c 'PasteboardInvariantTests' AGENTS.md  # expected: 1`),
G7 expected line 826 ("`AGENTS.md` (one added line)").
**What I verified at base:** `AGENTS.md:154` is the clipboard-convention bullet (exists, exactly one line);
`grep -c 'PasteboardInvariantTests' AGENTS.md` = 0 at base, so the pointer will make it 1 if it is one line/one mention.
**Impact:** SD-010's "plus the … agreement" reads as a second AGENTS edit (e.g. a Done-Checklist line), which would make
the grep count 2 (G6 fails) and the added-line count 2 (G7's one-line expectation fails). The builder must guess.
**Correction:** say explicitly that the single added line carries the suite name and the `swift test` agreement, and that
no other AGENTS.md line may mention `PasteboardInvariantTests` (or relax G6/G7 with the exact permitted count).

### SR1-011 — `WARN` — `ios/` boundary is an agent scope decision applied to a project-scoped statement

**Spec locations:** §2.3 lines 174–185, SD-008 line 498, RX-2 lines 847–848, MV-007 line 686.
**What I verified:** `ios/` is not a `Package.swift` target (Package.swift has exactly `.executableTarget(name:"Echo",
path:"Sources/superwhisper")` + `.testTarget`), is driven by `ios/project.yml` (XcodeGen), and its only pasteboard site
is `ios/Echo/ContentView.swift:69`
`Button("Copy") { UIPasteboard.general.string = recorder.transcript }` — an explicit user Copy, consistent with
`DEC-067`'s principle. The exclusion is disclosed (SD-008, RX-2, MV-007) and no iOS change is authorized, so it is not a
silent resolution. Residual issue only: INT-014's statement is `scope: project`, and R-001/R-005 narrow the claim to the
macOS product without cross-referencing the boundary from §2.1.
**Correction (bounded):** add a one-line cross-reference in R-001/§2.3 that the macOS-product boundary is an agent scope
decision (`SD-008`) applied to a project-scoped human statement, with RX-2 as the disclosed residual. No human
escalation is required unless the human intends the invariant to bind the iOS prototype (ask only if that is genuinely
in doubt).

### SR1-012 — `NIT` — G7's catch-site detail is factually wrong

**Spec location:** G7 expected, line 828 ("two of the seven are in `SpeechService.swift` and are pre-existing, not
targets").
**What I verified:** `grep -rnE '\bcatch\b' Sources/superwhisper` → 7 sites, **four** in `SpeechService.swift`
(:123, :138, :239, :254), one in `Transcriber.swift:376`, two in `GeminiTranscriber.swift:73/88`. The gate's numeric
expectation (`7`) is correct.
**Correction:** "four of the seven are in `SpeechService.swift` …".

### SR1-013 — `NIT` — F-003 names an event ID that does not exist

**Spec location:** F-003 line 399 ("reducer emits `.copyHistoryRequested`").
**What I verified:** the event is `historyCopyRequested` (`AppStore.swift:76`, reducer at `:102`); the effect is
`.copyHistoryText` (`AppStore.swift:21`, emitted at `:103`; consumed `MainPageRuntime.swift:357`). §3.2 states this
correctly, so F-003 is internally inconsistent with its own architecture section.
**Correction:** "reducer emits `.historyCopyRequested` → effect `.copyHistoryText(entry)`".

### SR1-014 — `NIT` — §10.3 says fixtures are in-memory only, but T-005 needs filesystem fixtures

**Spec locations:** §10.3 line 665 ("the guard reads source text and, for fixtures, in-memory strings only") vs T-005
line 616 (missing scope root, fewer than 22 files, unreadable file) and §4.2 line 313 (`enumerate(scopeRoot: URL)`).
**Correction:** state that the guard itself writes nothing, while T-005 may create fixture directories/files only under
the run-owned `TestPaths.root` (existing `OfflineTestCase`/`TestPaths` convention).

### SR1-015 — `NIT` — §2.2's completeness claim is overbroad

**Spec location:** §2.2 line 37 ("names every record it relies on and every record it deliberately does not use").
**What I verified:** §2.2 never names `INT-001`, `INT-002`, `INT-004`, `INT-007` (`INS-001/002`), `INT-008`
(`INS-003…INS-006`), `INT-011` (`DEC-044…046`), `INT-012` (`DEC-047/048`), nor `DEC-001…009`, `DEC-011…019`,
`DEC-024…028`. I independently read them and confirmed none is clipboard-normative (providers, releases, permissions,
session workflow, docs, Speak); INT-002 `DEC-008` ("ship each accepted change as a version bump plus freshly built
artifact") is the only adjacent one, and E-003 governs the release question. So coverage is fine; the meta-claim is not.
**Correction:** either enumerate those intents under a "not applicable / not relied on" sentence or soften to "names
every record it uses and every `agent_context` record it excludes".

### SR1-016 — `NIT` — §2.2's INT-009 decision range spans another intent's decisions

**Spec location:** §2.2 line 143 ("INT-009 (`DEC-029`–`DEC-043`, …)").
**What I verified:** `INT-009` owns `DEC-029…DEC-032` and `DEC-035…DEC-043`; `DEC-033`/`DEC-034` belong to `INT-010`
(the spec cites them correctly under INT-010 elsewhere). The range notation is imprecise.
**Correction:** "INT-009 (`DEC-029`–`DEC-032`, `DEC-035`–`DEC-043`, `lifecycle: active`)".

---

## Independently verified trace coverage (R → authority)

I read every cited record in `.hai/state.yaml` and compared its text to the requirement it is attached to.
Every ID cited exists; every `R-*` has at least one genuinely supporting record.

| R | Claimed authority (spec) | Verdict after reading the records |
|---|---|---|
| R-001 | INT-014 statement (`scope: project`), DEC-055, DEC-066 | **Covered** for writes and for dictation reads; project-wide *read* ban is an agent generalization (SR1-008) |
| R-002 | INT-014 DEC-067, INT-018 DEC-069 | **Covered**; "reported as failed" is preserved behaviour, not DEC text (SR1-007) |
| R-003 | INT-003 DEC-010 + H1; INT-009 DEC-029/030 | DEC-010/H1 genuinely support the Paste requirement; DEC-029/030 do not mention the menu (SR1-007) |
| R-004 | INT-006 DEC-023, INT-010 DEC-033 | **Covered**; and INT-018's approved spec §1 explicitly preserves the `speakSelection` read |
| R-005 | INT-014 statement, DEC-066 | **Covered** for the write invariant; DEC-066's "every" is dictation-scoped (SR1-008) |
| R-006 | DEC-055, DEC-066 | **Covered** |
| R-007 | INT-018 DEC-059/060/061/062/068/069/070 + INS-009; INT-014 DEC-066/067 | **Covered** except DEC-061's tab not realized in the enumeration (SR1-003), DEC-070/INS-009 unrelated to behaviour (SR1-007), and two conditions dropped vs the approved contract (SR1-002) |
| R-008 | INT-009 DEC-029…DEC-043 (+INT-010 DEC-034) | **Covered**; over-cites render records DEC-031/032/042 (SR1-007) |
| R-009 | INT-013 DEC-049/050/051 | **Covered** (faithful paraphrase) |
| R-010 | INT-005 DEC-020/021/022 | **Covered** (DEC-022 is the operative currency rule); gate narrower than wording (SR1-009) |

Non-authority handling, verified against the state file:

- `ASM-009` (`agent_derived`, INT-014/INT-018) appears only in §7.1/§2.2 as soft, with consequences, and no `R-*`
  traces to it. ✔ not upgraded.
- `ASM-L1/L2/L3` are labelled spec-local and not `.hai` records, each with consequences. ✔ (L3 honestly disclaims
  deliberate obfuscation; SR1-005 asks for the textual-gap disclosure it omits.)
- `RES-014` (pre-INT-018 unconditional copy-before-insert) and `RES-015` (snapshot/restore not implementable, removal
  preferred) appear as factual context only; `R-001` correctly does **not** trace to `RES-015`. ✔
- `RES-018`/`RES-019` are correctly identified as other intents' context; `OBS-*` (incl. `OBS-007` rc.2) and `ACT-*`
  are never used as authority; the single `open_questions` entry (short Speak selections) is untouched. ✔
- No `H*` evidence record is presented as a requirement (H46/H51/H1 are used as evidence for decisions, as `.hai`
  itself does). ✔
- No fabricated `DEC-*`/`INT-*`/`INS-*` ID anywhere in the spec (I checked each ID against the state). ✔

## Escalation audit (E-001, E-002, E-003)

- **E-001 (INT-014 lifecycle closure)** — genuinely human-owned: lifecycle lives in `human_approved` (INT-014
  `lifecycle: active`), the spec does not edit `.hai`, and three options with consequences are given. No silent
  resolution. ✔
- **E-002 (GitHub issue #4)** — facts verified read-only against GitHub (no mutation performed):
  `gh issue view 4` → `number: 4`, `title: "fix: dictation must not overwrite the user's clipboard"`, `state: "OPEN"`,
  labels `bug`, `priority: 1`, milestone `v1.0.0`; body literally contains "The clipboard-only fallback stays
  available" and "the previous clipboard contents are restored after insertion where possible" — exactly the stale text
  the spec quotes. `gh issue view 8` → OPEN, `v1.0.0` (supports the INS-009/DEC-070 disposition). Options (a)/(b)/(c) are
  bounded, all require mutation, and the spec refuses to mutate. ✔
- **E-003 (release verification)** — genuinely human-owned (install/TCC/live-provider authorization). Option (c)'s
  claim that INT-018's live evidence came from a developer/preview bundle, not a distributed artifact, matches
  `devlogs.md` (isolated preview bundle `com.echo.int018test`, 2026-10-31). No release claim is made. ✔
- **Nothing else is silently resolved at human level.** `ios/` (SD-008/RX-2) and `.hai/project.json` staleness
  (RX-3) are disclosed agent decisions/residuals, not silent; I verified `project.json` is revision 7 with clipboard-first
  descriptions at the claimed lines (`cap.insert` description at line 124, `sys.text_paster` at 315,
  `constraint.post_event` at 504) and that `.hai/scripts` + `.hai/package.json` contain **no** observed-IR delta tool
  (only `fetch-session`, `fetch-dsh-session`, `validate-state`, `render-state`), so "no supported delta tooling" is
  accurate. SR1-011 asks only for a cross-reference.

## Scope / other-spec audit

- Exactly one canonical spec for this run; `spec.md` (INT-009) and `docs/transcription-history-spec.md` (INT-018) are
  unmodified — `git status` shows only the new spec as untracked; no tracked file changed. ✔
- No duplicate canonical contract: the spec references INT-018's contract (§2.4) and defines only what INT-014 still
  owes. ✔
- No unrelated scope creep: the deliverables are the audit/enforcement suite, one AGENTS.md pointer line, one evidence
  document, and a devlogs entry; `Sources/superwhisper/**` is explicitly frozen. ✔
- R-007–R-010 are genuine preservation obligations of human-approved intents (`INT-018`/`INT-009` active; `INT-013`/
  `INT-005` completed) and of `INT-003 DEC-010`; they are not scope creep. Their trace precision, not their necessity,
  is what SR1-002/SR1-003/SR1-007 target.
- **Borderline (a) — DEC-067's "only clipboard write is the tile Copy" vs the preserved Edit menu (R-003) and the
  Services read (R-004):** I judge the spec's reconciliation **faithful scoping, not a contradiction**, on prior
  approved authority: INT-018's independently PASSed contract (§1) states "The pre-existing Services `speakSelection`
  pasteboard *read* … is preserved and is not a write" and "The pre-existing standard AppKit Edit-menu responder actions
  … are preserved, are user-initiated platform text editing, and shall never be invoked programmatically"; INT-018 R-009
  says the same; its SR2-002 disposition records exactly that scope resolution against the same `.hai` records. The
  repo's own `AGENTS.md:154` policy encodes the same rule. The spec's reading rule (§2.1 lines 113–116) therefore matches
  how the human-approved records have already been interpreted by an independent review. ✔
- **Borderline (b) — DEC-066 "every automatic clipboard interaction" vs the exact-two-sites rule (R-005):** supported
  for writes by INT-014's project-scoped statement; the audit is whole-product, which is what R-005 asserts. Only the
  DEC-066 quotation/scope rationale needs tightening (SR1-008). ✔ (with SR1-008)
- **Borderline (c) — are R-007–R-010 scope creep?** No (see above).

## Commands I ran (independent measurements at base `8bad157`)

All from `cd <worktree_root>` unless noted. Representative output:

| Check | Command | Result |
|---|---|---|
| identity | `python3 …/worktree.py verify --worktree-root "$PWD"` | matching identity, `source_changes: []` |
| state | `shasum -a 256 .hai/state.yaml` | `02aacad0…1581` (matches) |
| validator | `cd <source>/.hai && npx tsx scripts/validate-state.ts <worktree>/.hai/state.yaml` | exit 0, counts as quoted above |
| spec hash/lines | `shasum -a 256 docs/clipboard-free-dictation-spec.md; wc -l` | `96bdfee9…cd00`, 868 |
| HEAD | `git log --oneline -1` | `8bad157 Merge pull request #10 from RohanAwhad/hai/INT-018-transcription-history` |
| dirty tree | `git status --porcelain` | only `?? docs/clipboard-free-dictation-spec.md` |
| source files | `find Sources/superwhisper -name '*.swift' \| wc -l` | **22** |
| targets/deps | `cat Package.swift` | one `.executableTarget` + one `.testTarget`; no external deps |
| test files/suites | `ls Tests/EchoTests/*.swift \| wc -l` | **27** files, **26** suites (TestPaths.swift helper) |
| test methods | `grep -rhoE 'func test[A-Za-z0-9_]+' Tests/EchoTests/*.swift \| wc -l` | **328** |
| swift version | `swift --version` | Swift **6.2.3** |
| `swift test list` | `swift test list \| grep -c '/test'` | **328** (so G4's list==executed claim is sound; 336 expected after +8) |
| baseline suite | `ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-014/spec-review-baseline" swift test` | exit 0, **`Executed 328 tests, with 0 failures`** |
| family A product | `grep -rnE 'NSPasteboard\|UIPasteboard\|NSGeneralPboard\|PboardType\|clearContents(\|addTypes(\|declareTypes(\|setString(\|writeObjects(\|string(forType:\|data(forType:\|readObjects(\|pbcopy\|pbpaste' Sources/superwhisper` | `AppDelegate.swift:119 NSPasteboard`, `:121 string(forType:`; `MainPageRuntime.swift:523 NSPasteboard`, `:524 clearContents(`, `:525 setString(`; nothing else |
| family A tests | same pattern over `Tests/EchoTests` | **zero matches** |
| family B | `grep -rnE 'maskCommand\|kVK_ANSI_V\|osascript\|NSAppleScript' Sources/superwhisper` | zero (`kVK_` any → zero) |
| family C | `grep -rn 'NSText\.' Sources/superwhisper` | exactly 4: `EchoMainMenu.swift:92/97/102/107` |
| dispatch tokens | `grep -rn 'sendAction(\|NSApp\.sendAction\|perform(#selector(NSText\.' Sources` | zero in product; `sendAction(` = **7** in tests (as spec says) |
| prose word | `grep -rni 'pasteboard' Sources/superwhisper` | only the 4 doc comments the spec lists (`DictationController:103`, `AppStore:77`, `HistoryPageView:4`, `MainPageRuntime:579`) |
| catch sites | `grep -rnE '\bcatch\b' Sources/superwhisper` | **7** (SpeechService ×4, Transcriber ×1, GeminiTranscriber ×2) |
| G5 at base | the 6 documented `test`/`!` commands + measurement | **all exit 0**; `scripts: none`; `ios` prints exactly one line `ios/Echo/ContentView.swift:69` |
| G6 at base | `! grep -rniE 'copied to clipboard\|clipboard-only\|clipboard_only\|cmdv_fallback\|clipboard-only fallback' README.md AGENTS.md docs/SETUP.md docs/troubleshooting-permissions.md` | exit 1 → `!` green; `grep -c PasteboardInvariantTests AGENTS.md` = 0 (expected 1 post-build); `grep -n 'Clipboard convention'` → line **154** |
| CI/lint | `ls .github` / `.swiftlint.yml` / `.swift-format` | none (spec's "no CI, no linter config" accurate) |
| `NSText.` in tests | `grep -rn 'NSText\.' Tests/EchoTests \| wc -l` | **5**, all `EchoMainMenuTests.swift` (SR1-004) |
| ios boundary | `grep -rn 'UIPasteboard' ios`; `head ios/project.yml` | 1 site at `ios/Echo/ContentView.swift:69`; XcodeGen spec; not a Package.swift target |
| scripts | `grep -rni 'pasteboard\|pbcopy\|pbpaste' scripts` | none |
| project.json | `sed -n '120,128p;312,318p;500,508p'` + python revision | revision **7**; clipboard-first descriptions at 124/315/504; no delta tool in `.hai/scripts`/`package.json` |
| docs currency | read all `clipboard` mentions in the 4 current-state docs | all negated/historical-correct |
| devlogs | `grep -n '328\|live validation'` | INT-018 final: "**328/328** tests, release build green"; manual validation on isolated preview bundle |
| research doc | `sed -n '1,15p'` + lines 12/39/88 | `Generated: 2026-08-12`; clipboard-first cascade exactly at those lines |
| evidence convention | `ls docs/evidence/INT-018/` | exists (`README.md`, `spec-approved.json`, review dirs) |
| INT-018 approval | `docs/evidence/INT-018/spec-approved.json` | `SPEC_APPROVED`, session `session-8b477f33…`, base `c1053c5` |
| issue facts | `gh issue view 4 --json …`; `gh issue view 8 --json …` | exactly as E-002 claims (read-only, no mutation) |
| guard self-match test | wrote `/tmp/guard-sim/PasteboardInvariantTests.swift`, ran G5#6 pattern | 4 matching lines, grep exit 0 → `!` gate would fail (SR1-001) |

I did **not** run post-build G2/G3/G4/G5 (the guard does not exist yet; running them is the build loop's job). G5's
command 6 passes at base only because the guard is absent — which is exactly why SR1-001 is a blocker.

## What is solid (evidence a PASS could rest on after the SR1-001 fix)

- All 12 required sections exist (§1–§12), with explicit inputs/outputs, persisted and transient state, validation
  boundaries, side effects and failure behaviour (§4.1/§4.2/§4.6, §7).
- F-001…F-006 and UC-001…UC-011 cover happy paths, boundaries (discovery failure, removed site, no-op sink) and failures
  (insertion unavailable, copy failure, vanished entry, new site); §9.1's offline/manual split is honest and matches the
  existing suites (`TextPasterTests`, `MainPageRuntimeTests`, `MainPageIntegrationTests`, `EchoMainMenuTests`,
  `WindowLifecycleTests`, `MainPageViewTests`, `TranscriptionHistoryStoreTests` all exist and pass).
- Done gates G0–G9 are concrete commands with expected states; G0/G1/G5(base)/G6(base)/G7/G9 semantics reproduce
  cleanly (verified above), and G4's `swift test list` equality assumption holds (328 = 328).
- Manual checklist marks MV-003/MV-004/MV-005 as requiring authorization and NOT RUN, and §11 states none was executed.
- Authority integrity is good: real hashes, real validator output, `captured_through: seq-1482`, no `.hai` write, no
  GitHub mutation, no commit; escalations are genuinely human-owned and unresolved.

## Round-2 condition

Fix SR1-001 (required) plus the WARN/NIT items the writer accepts; then a fresh independent reviewer re-audits draft 2
against the same state hash (`02aacad0…`, `captured_through: seq-1482`). Do not widen scope and do not edit `.hai` to
resolve E-001/E-002/E-003.
