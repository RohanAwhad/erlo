# SPEC_REVIEW r1 — INT-018 transcription history

Role: **SPEC_REVIEWER (independent)**. This reviewer did not write the draft and did not
use the writer's summary as evidence. Every claim below was checked against the worktree,
`.hai/state.yaml`, the spec text, source, tests, and GitHub.

- **Verdict: `FAIL`**
  - 1 × `HUMAN_ESCALATION` (SR-001)
  - 5 × `SPEC_BLOCKER` (SR-002…SR-006)
  - 6 × `WARN` (SR-007…SR-012)
  - 2 × `NIT` (SR-013, SR-014)

## Identity, authority, and artifact hashes (recomputed)

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history
  branch: hai/INT-018-transcription-history
  base_commit: c1053c5b030ab2374b9b00d678b77e3730c2dbe3
session_id: session-8b477f33-0abf-4948-8d48-b06deba89da4
prior_provenance_session: session-645abfef-68cf-4f65-add9-94e8bf865b27
```

Verified with the worktree verifier before and after reading (both runs identical):

- `source_changes: []`
- `.hai/state.yaml` sha256 `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`
- branch `hai/INT-018-transcription-history`
- base commit `c1053c5b030ab2374b9b00d678b77e3730c2dbe3`

Authority validation (`cd <worktree>/.hai && npm run validate-state -- state.yaml`, and the
`npm --prefix …` form used by the spec's G0):

```
valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions,
       8 observations, 4 unapproved actions, 53 evidence, 1 open questions
```

Exit 0. Recomputed hashes:

```
02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581  .hai/state.yaml
256b0fa3231b07615cd02e11816a87296c735b5fdf682136e2c9bb621c2e65c2  docs/transcription-history-spec.md
```

`captured_through: seq-1482` is present in `state.yaml:9`. Both hashes match the claimed
values. `git status --short` at review time:

```
?? docs/transcription-history-spec.md
```

`git diff --stat` is empty; `spec.md`, `docs/speak-with-echo-spec.md`, `.hai/`, source and
tests are untouched. The spec is the only untracked deliverable, and `logs/` is ignored by
`.gitignore:9`.

GitHub issue state (independent `gh` read):

```json
{"number":8,"state":"OPEN","title":"feat: transcription history with per-tile copy buttons",
 "milestone":{"number":1,"title":"v1.0.0", ...},"labels":[{"name":"enhancement"}]}
```

Issue #8's body states the same contract: 1000-entry FIFO, newest-first tiles in a tab,
always-on saving, Clear, per-tile Copy as the only clipboard write. Issue #4 is `OPEN`
("fix: dictation must not overwrite the user's clipboard"), consistent with the spec not
closing INT-014. Issue #9 is `OPEN` ("feat: amber-ember palette for the recording HUD");
issues #15/#16/#17 do not exist. This matters for SR-001.

## What the draft gets right (independently checked)

- The seven INT-018 decisions (DEC-059/060/061/062/068/069/070) and INS-009 are represented in R-001…R-014 at the mapping level
  (§2.2); H49/H50/H51 were read directly and are correctly treated as evidence, not separate
  requirements.
- INT-014's three clipboard decisions are not over-claimed: the draft says it implements
  `DEC-055`/`DEC-066`/`DEC-067` for dictation output and the tile Copy action, does not claim
  INT-014 complete, and leaves issue #4 untouched. This is conservative and faithful.
- The history store design is concrete on path, version, keys, order, cap, load validation,
  atomic whole-document writes, fail-closed corruption handling, Clear, and log privacy.
- The output contract removes `TextPaster`'s copy, `Cmd+V` and clipboard-only paths; the
  output diagnostic becomes a pure report builder; tests are required to use injected
  pasteboard/store boundaries. This matches repo rules (no real TCC/clipboard/provider in
  tests, render performs no I/O, no status-string parsing, no new `do/catch`).
- The 269-method baseline is real (`swift test list` count = 269), and `devlogs.md:426`
  records 269/269 at `v0.4.0.rc.2`.
- The prior INT-009 contract (`spec.md`) was committed at `474f48d` on 2026-10-30 00:02,
  before the current state checkpoint `c1053c5` at 19:55; the later H49/H50/H51 records are
  therefore genuinely later. The narrow tab-vs-state-driven-view reconciliation in §2.3 is
  defensible: DEC-061 is later and specific, DEC-036 forbids an idle/ready view rather than a
  user-navigated history tab, and DEC-035 keeps recording in the HUD. **I do not escalate
  the tab wording/date issue itself.** The escalation below is a different H51 conflict.

## Trace coverage table (R → authority → judgment)

| R | Claimed authority | Independent judgment |
|---|---|---|
| R-001 | INT-018, DEC-059 | Supported: cap 1000 + full text. |
| R-002 | DEC-062 | Supported verbatim: time-descending, FIFO drop. |
| R-003 | DEC-060 | Supported in the happy path, but absolute “shall be saved” conflicts with R-010/F-008 on store failure (SR-002). |
| R-004 | DEC-060 | Supported: Clear removes entire history. |
| R-005 | INT-018, DEC-059 | Supported via INT-018's “keeps a history / never lost”; persistence detail is an engineering realization, not a literal DEC-059 sentence. |
| R-006 | DEC-061, DEC-036, DEC-035, DEC-030 | Supported after §2.3's narrow reading (tab ≠ state-driven page; recording stays in HUD). The “page or view type” wording is ambiguous (SR-013), but the reconciliation is date- and specificity-grounded. |
| R-007 | DEC-068 | Supported for the normal insertion-unavailable path; absolute “kept … told saved” conflicts with R-010/F-008 when the store fails (SR-002). |
| R-008 | INT-014 DEC-055, DEC-066 | Supported: no automatic pasteboard write, no clipboard fallback, no `Cmd+V`. |
| R-009 | DEC-069, INT-014 DEC-067 | The tile Copy behavior is supported, but the normative “only … for this feature” qualifier weakens the human “only clipboard write” (SR-003). |
| R-010 | INT-018, DEC-060, DEC-068, ASM-009 | Partly supported: “never lost” + “told” justify no-claim-on-failure and fail-closed, but “never silently overwritten” is a design constraint and ASM-009 is soft; the draft's own “turns that consequence into R-010” is in tension with “does not upgrade ASM-009” (SR-012). |
| R-011 | INT-009 DEC-029..032/035..043; INT-010 DEC-034 | Mostly supported, but “provider Test stays advisory” is not an INT-009 record; it is INT-013 DEC-049 (also R-012) (SR-007). |
| R-012 | DEC-049, DEC-050, DEC-051 | Supported exactly. |
| R-013 | INT-005 DEC-020, DEC-022 | Supported for README/SETUP/AGENTS; the troubleshooting doc also needs INT-005 DEC-021 (SR-008). |
| R-014 | INS-009, DEC-070 | Supported after independent issue #8 verification: existing, OPEN, milestone v1.0.0, label enhancement; no create/mutate. |

No normative `R-*` is entirely untraced. The defects are over-broad, weakened, or
contradictory traces, plus one human-instruction conflict.

## Findings

### SR-001 — HUMAN_ESCALATION — H51 “get rid of int 15, 16, 17, 9” is not reconciled; the draft's “already reflected” claim is false

**Spec location:** §2.2, lines 136–139; §8 line 516–535; R-011 line 105 (INT-009 preservation).

**Authority/evidence:** `.hai/state.yaml:476-486` (`H51` quote includes “get rid of int 15, 16,17, 9”);
`:682-747` (INT-009 still `lifecycle: active` with DEC-029…DEC-043); `:897-899` (DEC-061).
Independent `gh` reads: issue #9 is still `OPEN` (amber-ember palette), and #15/#16/#17 do
not exist. The draft says the H51 removal instruction “was a state-maintenance instruction
already reflected in `.hai`”. It is not: INT-009 is still active in the snapshot, and issue #9
is still open. “9” is ambiguous between INT-009 and GitHub issue #9 (or a different list).

**Impact:** R-006/R-011 and the whole “preserve INT-009” boundary depend on INT-009 remaining
authoritative. If H51 retired INT-009, R-011 is contrary to the human instruction and the
history-tab boundary must be re-derived. If H51 meant issue #9, the spec's “no issue mutation”
and “already reflected” claims are both wrong. An independent reviewer cannot choose between
these readings without the human.

**Correction / bounded question:** Ask the human exactly one question:

> H51 says “get rid of int 15, 16, 17, 9”. Does “9” mean retire INT-009, close/remove GitHub
> issue #9, or something else? `.hai` still has INT-009 active and issue #9 open.

If INT-009 is retired, checkpoint `.hai` and rebase R-006/R-011; if issue #9 is to be
removed, say whether this run may mutate it (the draft currently forbids all issue mutation);
if neither, delete the unsupported “already reflected” sentence and state that the current
snapshot retains INT-009. Do not guess.

### SR-002 — SPEC_BLOCKER — R-003 and R-007 are absolute “saved/kept” promises that contradict R-010/F-008 on store failure

**Spec location:** R-003 line 97; R-007 line 101; R-010 line 104; F-002 lines 341–345;
F-008 lines 364–367; §4.4 lines 311–323; UC-002 line 542.

**Authority/evidence:** `.hai/state.yaml:892-896` (DEC-060 “Save every transcription to history
always”), `:906-910` (DEC-068 “transcript is kept in history and the user is told”), and the
draft's own R-010/F-008 (store failure → do not claim saved). The draft never says R-003/R-007
are subject to R-010; the normative sentences are unconditional.

**Impact:** On an unreadable store, a read-only directory, or a write failure, R-003 (“shall be
saved”) and R-007 (“shall be kept … told it was saved”) are unsatisfiable, while R-010/F-008
require the opposite. The builder cannot satisfy both. F-008 is the intended behavior, so the
requirements are contradictory, not merely aspirational.

**Correction:** Reword R-003 to “Echo shall automatically attempt to save every successful,
non-empty transcription; R-010 governs failures.” Reword R-007 to “When insertion is
unavailable and the store accepts the entry, the transcript shall be kept in history and the
user told it was saved there; if the store fails, R-010 applies.” Add the combined
insertion-unavailable + store-failure case to UC-002/UC-009/T-003/T-004 and state the status
content.

### SR-003 — SPEC_BLOCKER — R-009 narrows the human “only clipboard write” to “for this feature”

**Spec location:** R-009 line 103; §2.2 lines 116–121; §1 line 71 (non-normative but global).

**Authority/evidence:** `.hai/state.yaml:912-915` (`DEC-069`: “which is the only clipboard
write”), `:872-876` (`DEC-067`: “The only clipboard write is an explicit user action…”),
`:882-884` (INT-018 statement: “per-tile Copy button as the only clipboard write”). The draft
says “that explicit user action is the only pasteboard write Echo performs **for this
feature**”. The issue #8 body says the click “is the only time Echo writes the clipboard.”

**Impact:** The scoped wording permits another feature (or a later refactor) to write the
pasteboard without violating R-009, so it does not encode the human decision. It is a
weakening of a normative trace, even though the current planned implementation happens to
write only in the Copy sink.

**Correction:** Change R-009 to “that explicit user action is the only pasteboard write Echo
performs” (or “the only pasteboard write in the app”), and make §2.2's “same behavior” claim
match. If some other feature genuinely needs a pasteboard write, disclose it and escalate
rather than narrowing the requirement.

### SR-004 — SPEC_BLOCKER — The unreadable-store UI must name the history file path, but the snapshot/projection/view contract carries no path

**Spec location:** §4.1 lines 268–279 (“UI … shows the file path”); §4.2 line 285 (snapshot
fields); §4.3 lines 307–309; interface sketch `TranscriptionHistorySnapshot` lines 389–399 and
`HistoryProjection` lines 394–399; `HistoryPageView` line 197–199/503; UC-008 line 548;
T-005 line 571; MV-006 line 663.

**Authority/evidence:** R-010 (`INT-018`, DEC-060/DEC-068) and SD-005 require the recovery
path; UC-008 and MV-006 say the banner “names the path”. The specified snapshot has only
`entries`, `cap`, `condition`; the projection adds only `statusText`; `HistoryPageView` “must
not own … direct store access”. `MainPageDependencies` holds the store, not the resolved URL.
The tests use run-owned store URLs, so a hard-coded `defaultFileURL` would print the wrong
path.

**Impact:** The builder must invent a new state field or a view initializer to satisfy
UC-008/MV-006, and T-005/T-001 cannot assert the displayed path. This is an incomplete data
model/I/O contract, not a cosmetic detail: it is the difference between an actionable recovery
message and a dead end.

**Correction:** Add `fileURL: URL` (or `filePath: String`) to `TranscriptionHistorySnapshot`
and `HistoryProjection` (or pass the store URL into `HistoryPageView` via `EchoAppDelegate`),
populate it from the injected store so run-owned paths show correctly, and add a T-005
assertion that the unreadable label contains that URL. Define the MV-006 run-owned mechanism
(see SR-011).

### SR-005 — SPEC_BLOCKER — G9's “only the pre-existing OpenAI transport catch” is factually false (7 pre-existing catches)

**Spec location:** §12 G9 lines 770–786, especially line 775 (`grep -rn 'catch'
Sources/superwhisper # only the pre-existing OpenAI transport catch; no new catch blocks`) and
lines 780–782 (expected “exactly” that one).

**Evidence (recomputed):**

```
Sources/superwhisper/Transcriber.swift:376
Sources/superwhisper/SpeechService.swift:123, :138, :239, :254
Sources/superwhisper/GeminiTranscriber.swift:73, :88
```

That is 7 existing catch blocks. The only OpenAI `transcribe` catch is
`Transcriber.swift:376`; the other six are pre-existing speech/Gemini catches. The command's
stated expected output cannot pass, and it is not a “new catch” check.

**Impact:** G9 is non-executable as written. A builder trying to satisfy the literal gate could
delete or rewrite unrelated pre-existing catches, violating the minimal-diff/scope rules and
the “no unrelated refactor” non-goal. Acceptance evidence would be misleading.

**Correction:** Replace the expectation with a diff-scoped check, e.g.
`git diff -U0 -- Sources/superwhisper | grep -E '^\+.*catch'` must be empty, or record the
7 baseline locations and assert no additions. Update T-010's “no new catch blocks” wording to
the same check. The gate must not claim only one catch exists.

### SR-006 — SPEC_BLOCKER — The supersession ledger is inaccurate: one listed method does not exist, and one “mechanical re-spelling” changes behavior assertions

**Spec location:** §10.2 lines 598–633; SD-015 line 507; T-002 line 568; T-003 line 569.

**Evidence (independently inspected):**

1. `testTerminalEmptyFailureAndInsertionOutcomesSurviveIdle` does **not** exist anywhere under
   `Tests/EchoTests` (grep returned no file). The real method is
   `DictationFeedbackTests.testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle` at
   `Tests/EchoTests/DictationFeedbackTests.swift:86`. That real method is already in the
   supersession table at spec line 626. The mechanical-re-spelling list at spec line 613
   references a nonexistent name, so the same test is simultaneously “superseded” and
   “retained/mechanically re-spelled.”
2. `DictationControllerBehaviorTests.testGivenValidHoldWhenKeyUpThenTranscribeOutputAndReady`
   (`Tests/EchoTests/DictationControllerBehaviorTests.swift:37`) asserts the status strings
   “Status: transcription copied; output via unicode” and “Status: ready - hold right option”
   at lines 61–69. R-007/SD-008 changes that status to the typed insertion/history message.
   The spec line 611 says mechanical re-spelling leaves “Behavior assertions … unchanged or
   stronger; only the value's spelling moves.” This is a behavior/status assertion change, not
   just a `DictationOutcome` spelling change.
3. The replacement names suggested in §10.1 (e.g. `…WhenInserting…`) differ from the baseline
   names, while SD-015 line 507 says “the baseline 269 discovered methods remain present” and
   §10.2 line 603 says “No method is deleted, renamed away…”. The suggested names are labelled
   non-normative (line 578), but the ledger does not say whether the baseline names are kept
   (then the suggested names are misleading) or renamed (then SD-015's claim is false).

**Impact:** The ledger is the control that is supposed to prove no test was weakened or
deleted. It does not match the actual baseline, and its “only value spelling” permission is
insufficient for the status assertions the builder must change. A builder cannot both follow
the ledger and pass the suite. This is precisely the kind of test-integrity ambiguity the
review must block.

**Correction:** Correct the method name; decide explicitly whether baseline method names are
retained (keep the names, change bodies) or renamed (update SD-015/G7 and explain the count).
Move `testGivenValidHoldWhenKeyUpThenTranscribeOutputAndReady` out of the “mechanical”
category and add a third ledgered class for status-vocabulary changes, listing each exact
before/after assertion and keeping equal-or-stronger coverage. Add the exact `XCTAssert`
counts and zero-pasteboard ledgers. Do not delete or skip any baseline method.

### SR-007 — WARN — R-011's “provider Test stays advisory” is traced to INT-009, but the source is INT-013 DEC-049/R-012

**Spec location:** R-011 line 105 (authority “INT-009 DEC-029..DEC-032, DEC-035..DEC-043;
INT-010 DEC-034”), R-012 line 106.

**Authority:** `.hai/state.yaml:822-826` (`DEC-049`, INT-013). INT-009's DEC-029…043 do not
mention the provider Test. The draft's own R-012 cites DEC-049 correctly.

**Impact:** R-011's trace is over-broad and duplicates R-012; a builder could think the
advisory Test is part of INT-009 preservation rather than INT-013.

**Correction:** Remove “the provider Test stays advisory” from R-011 (leave it in R-012), or
add DEC-049 to R-011 and state the duplication is intentional preservation.

### SR-008 — WARN — R-013 updates `docs/troubleshooting-permissions.md` without citing DEC-021

**Spec location:** R-013 line 107; §2.2 line 135.

**Authority:** `.hai/state.yaml:609-612` (`DEC-021`, INT-005: “Record macOS permission
troubleshooting in the repository”). R-013 cites DEC-020/DEC-022 only.

**Impact:** The doc-update requirement is supported by INT-005 broadly, but the exact specific
record for that doc is omitted. This is a trace completeness issue, not a behavior conflict.

**Correction:** Add `DEC-021` to R-013's trace and §2.2's INT-005 sentence.

### SR-009 — WARN — The “existing versioned JSON” claim about `ProviderConnection.swift` is false

**Spec location:** §3.1 lines 185–187; SD-001 line 493.

**Evidence:** `Sources/superwhisper/ProviderConnection.swift:251-306` defines
`PersistedConnectionReceipt` with `provider`, `model`, `testedAt`, `settingsFingerprint`,
`adcFingerprint` — no version field — and `ConnectionReceiptStore.load` returns an optional,
not a typed load failure. `PersistedConfig`/`AppConfig` also has no version. The repository
does have atomic JSON + typed `ConfigPersistenceFailure` in the config path, but not a
“versioned JSON” pattern.

**Impact:** The draft's baseline description is inaccurate; a builder might infer a versioning
convention that does not exist. The new store's versioning is an SD choice, not a reuse.

**Correction:** Describe the actual reused pattern (“JSON next to config.json, atomic write,
optional/typed failure as used by config/receipt”) and state that version 1 is a new
`SD-001` choice. Do not call the existing receipt store versioned.

### SR-010 — WARN — `spec.md` is called “accepted” although its own header says not spec-approved; cite the commit/date evidence instead

**Spec location:** lines 5–8, 152; §2.3 line 152.

**Evidence:** `spec.md:3` says “Version: draft 2. Status: **AWAITING_INDEPENDENT_REVIEW; not
spec-approved**.” Commit `474f48d` says “docs: approve INT-009 implementation contract”
(2026-10-30 00:02), and the current state commit `c1053c5` is 2026-10-30 19:55, which supports
the later H49/H50/H51 claim. The spec's “accepted” label is not supported by the file itself.

**Impact:** The prior contract's authority status is ambiguous; the date-based reconciliation
is still defensible, but the wording should be evidence-backed.

**Correction:** Call it “the prior INT-009 contract (`spec.md`, commit 474f48d; the file header
is stale)” and cite the commit date for the later H49–H51/DEC-061 hierarchy. Do not claim
spec-approval the file does not record.

### SR-011 — WARN — MV-006's “run-owned copy only” is not executable against the production default path

**Spec location:** MV-006 line 663; §4.1 line 241–243 (`defaultFileURL`).

**Evidence:** `TranscriptionHistoryStore.defaultFileURL` is the fixed
`~/Library/Application Support/Echo/transcription-history.json`; `TestPaths` isolation
(`Tests/EchoTests/TestPaths.swift:48-59`) applies to tests, not a launched app. The spec does
not define a launch argument, environment override, or private-home profile for MV-006.

**Impact:** To execute MV-006 as written, the tester would have to corrupt the real user's
history or use an unspecified profile. That conflicts with “never point this at a real user's
history outside the run.”

**Correction:** Define a run-owned manual mechanism (e.g. a private `HOME`/`CFFIXED_USER_HOME`
profile as used by the INT-009 live validation, or a documented `ECHO_HISTORY_PATH` test hook),
or reword MV-006 to a backup/restore procedure with explicit authorization. If neither is
available, mark it NOT RUN with the reason.

### SR-012 — WARN — ASM-009 is described as “turned into R-010” while the draft says it does not upgrade ASM-009

**Spec location:** R-010 line 104; §7.1 lines 479–480.

**Authority:** `.hai/state.yaml:1137-1145` (`ASM-009`, `agent_derived`). ASM-009's consequence
includes “the user-facing status must still surface the failure.” R-010 makes failure
surfacing a normative MUST. The draft says “This draft turns that consequence into R-010 and
does **not** upgrade ASM-009 to a requirement.” That is internally inconsistent: the
consequence is being made normative. R-010 also has legitimate human support via DEC-060 and
DEC-068, especially “the user is told,” but the text should not attribute the requirement to
the soft assumption.

**Impact:** The soft/hard boundary is blurred; a reader could think ASM-009 is the source of a
human requirement, or that R-010 is only agent-derived.

**Correction:** State that R-010 is traced to INT-018/DEC-060/DEC-068; ASM-009 is only a
disclosed dependency whose consequence (irrecoverability on persistence failure) motivates
the logging/status rule. Remove “turns that consequence into R-010” or explicitly mark the
no-overwrite part as an SD-005 design constraint, not a human decision.

### SR-013 — NIT — R-006's “third state-driven page or view type” could be read to forbid the history tab

**Spec location:** R-006 line 100; §2.3 lines 143–155.

The §2.3 explanation is clear (“user-navigated tab is not a state-driven page”), but the
normative phrase “or view type” is ambiguous: a history page is a new view type even if not
state-driven. Clarify to “third state-driven page; a user-navigated history tab is allowed”
or “third state-driven page or recording view type.”

### SR-014 — NIT — T-009 lists “TextPaster's replacements” as if it were a suite

**Spec location:** T-009 line 575.

There is no `TextPaster's replacements` suite; use the real `TextPasterTests` (rewritten) or
name the replacement methods. This is editorial only.

## Scope/authority integrity checks

- `git status --short` contains only `?? docs/transcription-history-spec.md`; no code, test,
  `.hai`, `spec.md`, `docs/speak-with-echo-spec.md`, README/SETUP/AGENTS edit.
- `git diff --stat` is empty.
- The worktree verifier reports matching identity and `source_changes: []` before and after
  the audit.
- `state.yaml` sha256 and `captured_through` are unchanged.
- No GitHub issue was created, edited, closed, or milestone-mutated. Issue #8 is still OPEN in
  v1.0.0; issue #4 is still OPEN; issue #9 is still OPEN.
- No release/install/TCC/login/PR/push action was taken.

## Verdict and routing

**FAIL.**

- `HUMAN_ESCALATION` (SR-001) must be resolved first. The tab-vs-no-third-view part of §2.3 is
  accepted as a genuine later/specific resolution; the H51 “get rid of … 9” instruction is not
  resolved and blocks reliance on INT-009's preservation boundary.
- The `SPEC_BLOCKER`s (SR-002…SR-006) are writer-fixable without a human decision, but they
  must be fixed and re-reviewed after SR-001's authority question is answered.
- The WARN/NIT items should be folded into the next draft; none alone controls the verdict.

## Commands actually run (with results)

All cwd = `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history`
unless noted.

1. `python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root <worktree>`
   - matching source_root/worktree/branch/base; state sha256 `02aacad…`; `source_changes: []`.
2. `cd .hai && npm run validate-state -- state.yaml`
   - `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions`; exit 0.
3. `npm --prefix <worktree>/.hai run validate-state -- <state.yaml>`
   - same valid output; exit 0.
4. `shasum -a 256 .hai/state.yaml docs/transcription-history-spec.md`
   - `02aacad…` and `256b0fa…` as above.
5. `git status --porcelain=v1`, `git rev-parse --abbrev-ref HEAD`, `git rev-parse HEAD`, `git diff --stat`
   - only `?? docs/transcription-history-spec.md`; branch/base as above; empty diff.
6. `swift test list | tee /tmp/int018-testlist.txt | tail -5; grep -c 'EchoTests\.' /tmp/int018-testlist.txt`
   - 269 discovered methods; exit 0.
7. `gh -R RohanAwhad/superwhisper-clone issue view 8 --json number,title,state,milestone,labels`
   - #8 OPEN, title, milestone v1.0.0 (#1), label enhancement.
8. `gh … issue view 8 --json body,comments`
   - body states 1000 FIFO/newest-first tab/always-on/Clear/per-tile Copy/only clipboard write; no comments.
9. `gh … issue view 4/9/15/16/17 --json …`
   - #4 OPEN clipboard bug; #9 OPEN amber-ember; #15/#16/#17 “Could not resolve”.
10. `grep -rn 'NSPasteboard' Sources Tests`
    - baseline: `DictationController.swift:127`, `MainPageRuntime.swift:519`, `AppDelegate.swift:116`.
11. `grep -rn 'catch' Sources/superwhisper`
    - 7 lines: `Transcriber.swift:376`; `SpeechService.swift:123,138,239,254`; `GeminiTranscriber.swift:73,88`.
12. `grep -rn 'copiedToClipboard|clipboard_only|cmdv_fallback|copyToClipboard|pasteWithCommandV' Sources Tests`
    - many baseline hits in the 5 test files and `DictationController.swift`; the spec's removal claims are consistent with this baseline.
13. Test-name existence loop over the ledger names
    - all five `TextPasterTests` names, `DictationControllerBehaviorTests.testGivenClipboardOnly…`,
      `DictationFeedbackTests.testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle`,
      `MainPageViewTests.testTypedRuntimeOutcome…`, `…testSuccessfulSession…`,
      `…testActualTwoSession…`, `DictationControllerBehaviorTests.testGivenValidHold…` exist.
    - `testTerminalEmptyFailureAndInsertionOutcomesSurviveIdle` does **not** exist.
14. `nl -ba Tests/EchoTests/DictationControllerBehaviorTests.swift | sed -n '37,72p'`
    - statuses at lines 61–69 include “Status: transcription copied; output via unicode”.
15. `nl -ba Tests/EchoTests/DictationFeedbackTests.swift | sed -n '86,100p'`
    - actual real method is `testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle`.
16. `nl -ba docs/transcription-history-spec.md | sed -n '598,633p'`
    - ledger text as quoted above.
17. `sed -n '240,315p' Sources/superwhisper/ProviderConnection.swift`
    - `PersistedConnectionReceipt` has no version; `ConnectionReceiptStore.load` returns optional.
18. `sed -n '240,270p' Sources/superwhisper/Transcriber.swift`
    - atomic `write` helper; typed `ConfigPersistenceFailure`; no version.
19. `nl -ba Sources/superwhisper/AppState.swift | sed -n '80,96p'`
    - current `.output(method:copied)` status text at lines 84–86.
20. `nl -ba Sources/superwhisper/DictationController.swift | sed -n '100,130p'`
    - copy-before-insert at 104; `NSPasteboard` copy at 126–130.
21. `nl -ba README.md | sed -n '13,17p'`, `nl -ba docs/SETUP.md | sed -n '23,27p'`,
    `nl -ba docs/troubleshooting-permissions.md | sed -n '31,35p'`
    - README:15, SETUP:25, troubleshooting:33 exactly the fallback/status text the spec removes.
22. `sed -n '1,30p' spec.md`; `git log --format='%h %ad %s' --date=iso -- spec.md`;
    `git log --format='%h %ad %s' --date=iso -- .hai/state.yaml`
    - spec.md committed at `474f48d` 2026-10-30 00:02; state checkpoint `c1053c5` 19:55.
23. `grep -rn -i 'corrupt|config.json' docs README.md` and `docs/SETUP.md:479-489`
    - the existing corrupt-`config.json` recovery that §4.1 refers to exists at SETUP §12.1.
24. `git check-ignore -v logs/hai-build-loop/INT-018/x.md`
    - `.gitignore:9:/logs/` (review report is ignored, as the spec assumes).
25. `nl -ba Tests/EchoTests/TestPaths.swift | sed -n '45,70p'`
    - `OfflineTestCase`/`TestPaths.configureLogging` isolation confirmed.
26. `sed -n '1,80p' Sources/superwhisper/Logging.swift`
    - `EchoLogger.setDestination` supports test log isolation; no transcript logging built in.
27. `sed -n '1,120p' Sources/superwhisper/MainPageRuntime.swift` and
    `sed -n '120,230p' Sources/superwhisper/MainPageRuntime.swift`
    - current `start()` order (`send(.setupDraftEdited)` then `refresh()`); the spec's F-006 load-before-render change is feasible but must be inserted before the first `send`.

I did **not** run `swift test` or `swift build` in full. The audit is read-only and the
spec's baseline-green claim is recorded by `OBS-007`/`devlogs.md:426`; `swift test list`
independently confirms 269 discoveries. A full suite run would create build/log artifacts and
is not necessary to establish the findings above; the build loop's G7 remains the execution
gate.

## Statement of non-edits

I created only this report (and its parent directory under ignored `logs/`). I did not edit the
spec, source, tests, `.hai`, `README.md`, `docs/SETUP.md`, `AGENTS.md`, `devlogs.md`, `spec.md`
or `docs/speak-with-echo-spec.md`; I did not commit, push, tag, release, install, mutate TCC or
login items, or create/mutate a GitHub issue or milestone.

— Reviewer, SPEC_REVIEWER independent pass, session `session-8b477f33-0abf-4948-8d48-b06deba89da4`
