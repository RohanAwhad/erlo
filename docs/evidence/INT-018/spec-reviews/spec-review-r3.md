# SPEC_REVIEW r3 — INT-018 transcription history (draft 3)

Role: **SPEC_REVIEWER (independent, review round 3)**. I did not write this draft and did not
use the writer's revision tables, the prior reviews' summaries, or this task statement as
evidence. Every claim below was re-read from the worktree, `.hai/state.yaml`, the prior-session
transcript, source, tests, docs, and GitHub.

- **Verdict: `PASS`**
  - No `HUMAN_ESCALATION`.
  - No `SPEC_BLOCKER`.
  - 3 × `WARN` (SR3-001, SR3-002, SR3-003) and 9 × `NIT` (SR3-004…SR3-012).
- All fourteen r1 findings (SR-001…SR-014) and all fifteen r2 findings (SR2-001…SR2-015) are
  genuinely resolved at the point raised; none is only cosmetically addressed. The two r2
  blockers are resolved: R-003 is now scoped to a live/non-cancelled/non-retired session that
  reaches the output stage, and R-009 is a faithful dictation/history scope resolution that
  preserves the pre-existing user-initiated Edit-menu responder actions. The remaining defects
  are documentation/verification-mapping precision issues that do not change the build contract.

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

`python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root <worktree>`
(matching identity, `source_changes: []`, `.hai/state.yaml` sha256 `02aacad…`, spec input null):

```json
{"source_root": ".../superwhisper", "worktree_root": ".../.hai-worktrees/INT-018-transcription-history",
 "branch": "hai/INT-018-transcription-history",
 "base_commit": "c1053c5b030ab2374b9b00d678b77e3730c2dbe3",
 "source_inputs": {".hai/state.yaml": {"sha256": "02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581", "mode": 420},
                   "docs/transcription-history-spec.md": null},
 "source_changes": []}
```

Authority validation, both forms, exit 0:

```
valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions
```

Recomputed hashes (all match the claimed values; none accepted from the prompt):

```
02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581  .hai/state.yaml
67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408  docs/transcription-history-spec.md  (1104 lines)
3b5e125a9592df2126278401008970aca1e6a70d56454b6f5be74b209495baa1  logs/hai-build-loop/INT-018/spec-review-r1.md
970cac92bec593b4f86fa1a7ac80b1d65e4bc8497c9f9388eef2c5b3d7d6c2de  logs/hai-build-loop/INT-018/spec-review-r2.md
3cf26a7b7251a5a3c28cad3792aef67340b99b54fcd27c8ce1ecc692e3f5f28c  docs/evidence/INT-018/spec/prior-session-h51-resolution.md  (135 lines)
```

`captured_through: seq-1482` is at `.hai/state.yaml:9`. `git status --short` at audit time:

```
?? docs/evidence/INT-018/
?? docs/transcription-history-spec.md
```

`git diff --stat`, `git diff --cached --stat`, and `git diff HEAD --stat` are empty. `HEAD` is
`c1053c5…`; branch is `hai/INT-018-transcription-history`. `logs/` is ignored by
`.gitignore:9` (`/logs/`). The evidence directory contains only
`spec/prior-session-h51-resolution.md` (hash above). No code, test, `.hai`, `spec.md`,
`docs/speak-with-echo-spec.md`, README/SETUP/AGENTS/devlogs file is modified.

## Human-authority audit (read directly, not from summaries)

- `.hai/state.yaml` contains exactly `INT-001…INT-014` and `INT-018` (15 intents). `INT-015`,
  `INT-016`, `INT-017`, `INT-019` are absent (grep count 0 each). `INT-009` is still
  `lifecycle: active` at `state.yaml:682-753` (`lifecycle` at `:684`; the block ends with
  `DEC-043` at `:749-753`); `INT-014` and `INT-018` are `lifecycle: active`. The Lead evidence
  artifact's shorthand `682-747` stops at `DEC-042`; it is a line-range shorthand only and does
  not affect the active-status fact, but it is slightly imprecise.
- `H51` is at `state.yaml:476-486`; the exact quote includes “get rid of int 15, 16,17, 9” and
  “create an issue for int 018 on github and also add it to milestone”.
- The prior-session transcript reproduces the resolution exactly. The artifact's path/sha256 are
  `/Users/rawhad/.dsh/sessions/--Users-rawhad-1_Projects-personal_projects-superwhisper--/session-645abfef-68cf-4f65-add9-94e8bf865b27/session.v4.jsonl.zstd`
  / `8319711c722893ad469f69da8070306e74779fd54bf57d06b06ac7b2b5b06e77` (1557 decompressed
  lines). Re-ran the artifact's exact command:

  ```
  zstd -dc "<session>.zstd" | sed -n '1481p' | python3 -c 'import json,sys; r=json.load(sys.stdin); print(r["data"]["message"]["content"][0]["text"])'
  {"answers":[{"id":"which_9","selected":["INT-019 — feedback triage workflow (Recommended)"]}]}
  ```

  Row check: line 1478 = `seq 1476` `user/message` id `c057697b…` (H51 text); line 1479 =
  `seq 1477` assistant text; line 1480 = `seq 1478` `tool/call` `ask_user_question` id `which_9`
  offering `INT-019`, `INT-009`, `Both`; line 1481 = `seq 1479` `tool/result` with the exact
  selection above; line 1482 = `seq 1480` `step/end`; line 1484 = `seq 1482` assistant text
  “Got it — INT-019 it is. Executing: history issue + milestone, then pruning/updating the
  checkpoint.” The current artifact table records `1478/1476`, correcting the earlier `1477`
  row r2 flagged; the prior session's last record is 19:55:30 local.
- GitHub (independent `gh -R RohanAwhad/superwhisper-clone`):
  - #8 `OPEN`, title `feat: transcription history with per-tile copy buttons`, milestone
    `v1.0.0` (#1), label `enhancement`, createdAt `2026-10-30T23:48:38Z`; body states
    1000-entry FIFO, newest-first tab, always-on saving, Clear, per-tile Copy as the only time
    Echo writes the clipboard, and no other clipboard interaction.
  - #9 `OPEN`, title `feat: amber-ember palette for the recording HUD`, createdAt
    `2026-10-31T00:13:59Z` (after the 19:55 checkpoint; the prior session ended 19:55:30).
  - #4 `OPEN`, title `fix: dictation must not overwrite the user's clipboard` (INT-014 not
    closed by this run). #15/#16/#17 do not exist.

## r1 finding resolution (SR-001…SR-014)

| r1 | Severity | Status | Independent evidence |
|---|---|---|---|
| SR-001 | HUMAN_ESCALATION | **Resolved** | The exact human selection `INT-019 — feedback triage workflow (Recommended)` was re-derived from the transcript (above). `.hai` has no INT-015/016/017/019 and keeps INT-009 active. Issue #9 is the later amber-ember issue, not “9”. §2.2/§8 item 6 cite the artifact instead of the unsupported “already reflected” claim. No `.hai` or issue mutation. |
| SR-002 | SPEC_BLOCKER | **Resolved** | R-003 line 156 now “attempt to save … stored only if the store accepts it (R-010)”; R-007 line 160 conditions “kept … told saved” on store acceptance; F-008 lines 493-499, UC-013 line 725, SD-008 line 646, T-003 line 766/T-004 line 767/T-007 line 770 cover the combined failure. The cancelled/retired residual was r2 SR2-001, now also fixed. |
| SR-003 | SPEC_BLOCKER | **Resolved as rescoped** | R-009 line 162 now scopes to Echo's dictation/history paths and the explicit tile Copy, preserves the standard Edit-menu responder actions, and states they are never invoked programmatically. §1 lines 104-111, §2.2 lines 175-186, §2.3 lines 245-248, §4.2 line 408, F-004 lines 477-480, UC-007 line 719, UC-014 line 726, T-009 line 772, T-010 line 773, G9 lines 1026-1030 and §8 item 7 lines 689-703 align. This is the r2 SR2-002 scope/specificity resolution, not a cosmetic re-report; §8 item 7 cites H46/H51 and DEC-055/066/067/069 plus INT-018's statement. Judged a genuine scope resolution, not a hidden human conflict (see §8 item 7). |
| SR-004 | SPEC_BLOCKER | **Resolved** | `fileURL: URL` is in `TranscriptionHistorySnapshot` and `HistoryProjection` (§6 lines 521-532), set on every path including `.unreadable` (§4.1 line 393, §4.2 line 402), used by F-006/UC-008/MV-006, and asserted by T-005 line 768. The run-owned path, not `defaultFileURL`, is rendered. |
| SR-005 | SPEC_BLOCKER | **Resolved** | G9 lines 1031-1037 now use a diff-scoped added-`catch` check, a new-untracked-source check, and the seven baseline locations. Recomputed baseline: `Transcriber.swift:376`, `SpeechService.swift:123,138,239,254`, `GeminiTranscriber.swift:73,88` (7 lines). `test -z` checks exit 0 on the clean tree. |
| SR-006 | SPEC_BLOCKER | **Resolved** | The nonexistent `testTerminalEmptyFailureAndInsertionOutcomesSurviveIdle` is gone; the real `DictationFeedbackTests.testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle` is at `Tests/EchoTests/DictationFeedbackTests.swift:86` and is retained. `DictationControllerBehaviorTests.testGivenValidHoldWhenKeyUpThenTranscribeOutputAndReady` (`:37`) is in the third status-vocabulary class with the exact baseline string at `:66`. SD-015 line 653 states the retain-name policy; all five `TextPasterTests` names exist; suggested replacement names are withdrawn. |
| SR-007 | WARN | **Resolved** | R-011 line 164 no longer claims the advisory Test as INT-009 behavior; R-012 line 165 cites DEC-049/050/051. The DEC-037 split is explicit in R-011 and §2.2 lines 187-189. |
| SR-008 | WARN | **Resolved** | R-013 line 166 cites `INT-005 DEC-020, DEC-021, DEC-022`; §2.2 line 204 names the same three. `.hai` contains all three at `state.yaml:604-615`. |
| SR-009 | WARN | **Resolved** | §3.1 lines 276-283 and SD-001 line 639 describe the actual pattern: `PersistedConnectionReceipt`/`PersistedConfig` have no version; `ConnectionReceiptStore.load` returns optional (`ProviderConnection.swift:266-275`); `Transcriber.swift:249-260` uses `Data.write(options: .atomic)`; `version: 1` and `.unreadableExistingFile` are explicitly new SD-001 choices. |
| SR-010 | WARN | **Resolved** | Header lines 13-16 and §2.3 lines 238-240 call `spec.md` the prior INT-009 contract, cite commit `474f48d` (2026-10-30 00:02), and disclose its header `AWAITING_INDEPENDENT_REVIEW; not spec-approved` (`spec.md:3`). |
| SR-011 | WARN | **Resolved** | MV-006a is the offline basis; MV-006b lines 890-901 uses `CFFIXED_USER_HOME` with a `NOT RUN` fallback. Independently probed Foundation: `CFFIXED_USER_HOME=/tmp/…` gives `HOME=/tmp/…` and `APP=/tmp/…/Library/Application Support`; plain `HOME=` gives `/Users/rawhad`. |
| SR-012 | WARN | **Resolved** | §7.1 line 625 traces R-010 to DEC-060/DEC-068, calls ASM-009 a disclosed soft dependency whose consequence motivates but does not source the failure rule, and marks the no-overwrite half as the SD-005/§4.1 constraint. ASM-009 is still `status: agent_derived` at `state.yaml:1137-1145`. |
| SR-013 | NIT | **Resolved** | R-006 line 159 forbids a “third state-driven page” and says a user-navigated History tab is exactly what DEC-061 adds; §2.3 lines 229-235 explains the later/specific resolution. |
| SR-014 | NIT | **Resolved** | T-009 line 772 names `TextPasterTests` and its five retained methods; no “TextPaster's replacements” remains. |

## r2 finding resolution (SR2-001…SR2-015)

| r2 | Severity | Status | Independent evidence |
|---|---|---|---|
| SR2-001 | SPEC_BLOCKER | **Resolved** | R-003 line 156 is scoped to a **live** session “not cancelled and not retired before the output stage”, saves only when the pipeline reaches the output stage and the store accepts it, and states that a post-shutdown/cancellation/retirement transcript “never reaches the output stage, is not user-visible, and shall not be saved”. §4.4 lines 434-448, SD-006 line 644, T-003 line 766, F-001 line 466 and UC-001 line 713 use the same scope; §8 item 3 lines 675-678 records the same interpretation. “Always on” is retained (no toggle/opt-in/setup/permission dependency). The existing retirement guard at `DictationController.swift:429` returns before the output stage, so the interpretation is grounded in current code. **No absolute “every transcription” contradiction remains.** |
| SR2-002 | SPEC_BLOCKER | **Resolved** | R-009 line 162 is the dictation/history rule: no automatic pasteboard write; the explicit per-tile Copy is the only Echo-initiated write in the feature; the pre-existing standard AppKit Edit-menu responder actions (Copy/Cut/Paste/Select All/Undo/Redo) in Echo's own editable text fields are preserved, user-initiated only, and never invoked programmatically by dictation/history/output/diagnostic code. §1 lines 104-111 (Paste required by INT-003 DEC-010/H1; `EchoMainMenu.swift:95-104`; `EchoMainMenuTests.swift:20-34`), §2.2 lines 175-186, §2.3 lines 245-248, §4.2 line 408, F-004 lines 477-480, UC-007 line 719, UC-014 line 726, T-009 line 772, T-010 line 773 and G9 lines 1026-1030 all align. §8 item 7 lines 689-703 records the scope/specificity resolution and cites H46, H51, DEC-055/DEC-066/DEC-067/DEC-069 and the INT-018 statement. Independently judged a genuine scope resolution, not a hidden human conflict: H1/DEC-010 require Paste in Echo's own field; no human record forbids standard text-field Copy; the standard menu is pre-existing and user-initiated. No escalation. |
| SR2-003 | WARN | **Resolved** | G9 lines 1045-1059 uses `! grep`, `test -z "$(…)"` with expected exit 0, `git diff HEAD -U0` (staged+unstaged), `git diff --cached --stat`, and `git ls-files --others --exclude-standard` for new source. On the clean tree, checks 4/5 and the filtered `NSText.` check exit 0; check 2 exits 1 only because the baseline still has 45 old-vocabulary hits and will be empty after the change. The seven baseline catches are exact. WARN SR3-003 is a coverage note (tests are not in the catch check), not a failure of the rewrite. |
| SR2-004 | WARN | **Resolved** | T-007 line 770 narrows coverage to exactly UC-001/002/003/006/007/008/011/013 and excludes UC-004/009/010/012; T-003 line 766 no longer claims UC-004; §9.1 lines 734-749 maps every UC. The table is largely honest; WARN SR3-001 records the remaining ownership-summary inconsistency (UC-009/UC-005). |
| SR2-005 | WARN | **Resolved** | §10.2 lines 844-849 names the four test `DictationDependencies` literals (`DictationControllerBehaviorTests.swift:231`, `DictationFeedbackTests.swift:398`, `MainPageIntegrationTests.swift:700`, `MainPageViewTests.swift:500`) plus production `DictationController.swift:270`, and names `MainPageViewTests.testReadyHintIsNonActionable` (`:460`) as fixture-only. Recomputed: exactly four test literals + one production `.live` literal. |
| SR2-006 | WARN | **Resolved** | §3.2 lines 331-345, §4.2 line 405, §6 lines 567-582 and SD-016 line 654 fix production composition: `DictationDependencies.recordSeam(historyStore:)` is the single save closure; `.live(transcribe:historyStore:)` and `DictationController(transcribe:historyStore:…)` require the store with no default/no-op; `.live()`'s `makeController` passes the same store; T-006 line 769 asserts the seam commits to a real store. The pre-change store-less call at `DictationController.swift:331` and `MainPageRuntime.swift:448-452` are explicitly replaced. |
| SR2-007 | WARN | **Resolved** | R-010 line 163 says “never overwritten, truncated, replaced or deleted” and explicitly calls this the disclosed SD-005/§4.1 safety constraint, “not a new human instruction”; §7.1 line 625 and SD-005 line 643 repeat the disclosure. The normative no-overwrite clause remains, but it is disclosed as an SD constraint exactly as r2 requested. |
| SR2-008 | NIT | **Resolved** | §2.3 line 231 says DEC-030's two **state-driven** dictation views (setup + recording/HUD) are unchanged; the History tab is user-navigated content, not a third state-driven view; DEC-035 keeps recording in the HUD. |
| SR2-009 | NIT | **Resolved** | §3.1 item 1 lines 290-292 puts `HistoryProjection` in `TranscriptionHistory.swift`; item 4 lines 301-304 says `AppState` owns `history: HistoryProjection` and the reducer owns transitions. |
| SR2-010 | NIT | **Resolved** | §10.2 line 842 names `MainPageIntegrationTests.testUC008UC009FailureAndOutputFallbackRemainVisibleWithoutFullSetup` (`Tests/EchoTests/MainPageIntegrationTests.swift:558`), the same eight-row loop, the retained `start`/`short`/`missing`/`empty`/`api` rows, and the three replaced clipboard rows. Recomputed baseline array at `:559` is exactly those eight cases. |
| SR2-011 | NIT | **Resolved** | §2.2 lines 215-221 and the current artifact table record line 1478 = `seq 1476`, line 1481 = `seq 1479`, line 1484 = `seq 1482`; the exact reproduce command prints the `INT-019` selection. r2's reported `1477` for the H51 row is not used. |
| SR2-012 | NIT | **Resolved** | G7 line 997 uses the supported `swift test list` (not deprecated `--list-tests`) and keeps the strict `> 269` check. Independently ran `swift test list`: exit 0, 269 discovered `EchoTests.` methods. |
| SR2-013 | NIT | **Resolved** | §2.2 lines 196-198 preserves DEC-049/050/051 via R-012 and states DEC-052/053/054 are install-runbook/verification/release records untouched by this run. |
| SR2-014 | NIT | **Resolved** | R-011 line 164 splits DEC-037: it preserves the setup Test control/placement; the advisory non-blocking behavior is R-012/DEC-049; §2.2 lines 187-189 states the same split. |
| SR2-015 | NIT | **Resolved** | G10 lines 1074-1081 and T-010 line 773 enumerate README 15/45/185, SETUP 25/205/455-456/459/474, troubleshooting 33, and `EchoWindowController.swift:184`. All locations verified; only the README:185 line split is a NIT (SR3-006). |

## New findings

### SR3-001 — WARN — §9.1's coverage-ownership summary is internally inconsistent

**Location:** `docs/transcription-history-spec.md` §9.1 lines 730-732, 744, 770.

**Evidence:** The header says T-007 does not cover `UC-004/UC-009/UC-010/UC-012`, “which are
owned by T-001/T-005/T-009/T-010 respectively”. That mapping is wrong: UC-009 is the read-only
directory/store-failure scenario covered by T-001 (`testAppendFailsClosedWhenDirectoryIsNotWritable`),
T-003 (`.failed`), T-004 (failure status), not by T-005 (a view suite); UC-010 is covered by
T-005 and T-009; UC-012 by T-001 and T-010. The UC-009 row at line 744 also adds “T-007
store-failure status assertion (claim half only)” while the T-007 row at line 770 says it does
**not** cover UC-009. The T-007 exclusion list omits UC-005, which T-007 also does not execute
(long-text round-trip is T-001, full-text tile/copy is T-005).

**Impact:** A reader/reviewer relying on the summary could misattribute UC-009 to T-005 and
miss that T-007's UC-009 note is supplemental, not ownership. The actual coverage is adequate
(T-001/T-003/T-004 for UC-009; T-001/T-005 for UC-005), so this is not a coverage gap.

**Correction:** Rewrite the header to: T-007 does not cover UC-004 (T-001), UC-005 (T-001/T-005),
UC-009 (T-001/T-003/T-004, with T-007 supplying only the no-saved-claim status half), UC-010
(T-005/T-009), or UC-012 (T-001/T-010); add UC-005 to T-007's exclusion list; label the UC-009
T-007 reference “supplemental, not ownership”.

### SR3-002 — WARN — F-005's “second click” contradicts SD-009/T-005's disabled-when-empty Clear

**Location:** F-005 lines 481-483; SD-009 line 647; UC-006 line 718; T-005 line 768;
T-001 line 764; T-006 line 769.

**Evidence:** F-005 says Clear is “enabled only for a readable, non-empty history” and then
“a second click is an idempotent no-op/failure-free path”. SD-009 says the control is “disabled
when empty/unreadable”; the new T-005 method is `testHistoryTabEmptyAndUnreadableStatesDisableClear`
and T-005's description asserts Clear disabled for unreadable, not empty. UC-006 says “clear
again; clear while empty”. If the control is disabled when empty (SD-009/T-005), a second UI
click is impossible; if it is enabled when empty (F-005/UC-006), T-005's empty-state assertion
would fail.

**Impact:** The UI contract is ambiguous at the empty-history boundary. The store/effect
idempotence is clear (T-001 `testClearAllWritesEmptyDocumentAndIsIdempotent`, T-006 clear effect),
so this is a flow-wording defect, not a store defect, but a builder could implement either
enablement and be “right” against one paragraph and wrong against another.

**Correction:** Keep the SD-009/T-005 behavior: Clear disabled when empty/unreadable. Remove the
“second click” sentence from F-005 (or say “a repeated `clearAll`/effect invocation is an
idempotent no-op, tested directly by T-001/T-006”), and change UC-006's “clear while empty” step
to “clear while empty is disabled in the UI; direct `clearAll` on an empty store is idempotent”.

### SR3-003 — WARN — G9's added-`catch` check does not cover tests, although §1 forbids new test catches

**Location:** §1 lines 139-140; G9 lines 1031-1035; T-010 line 773.

**Evidence:** §1 says “No new `do/catch` block in production or tests”. G9 checks 4 and 5 only
`Sources/superwhisper`; T-010 says “no added `\bcatch\b` in modified or new source”. The baseline
test target already has two catches (`Tests/EchoTests/VertexAuthTests.swift:236,238`), so a new
test catch would not be detected by G9.

**Impact:** A stated non-goal is unverified for the test target. The risk is low (no test needs a
new catch), but the gate does not prove the claim it is paired with.

**Correction:** Add `Tests/EchoTests` to the diff-scoped and new-untracked catch checks (and
record the two baseline test catches), or narrow the §1 non-goal to production code and state
that test catch changes are reviewed under T-009's no-weakening rule.

### SR3-004 — NIT — Header claims “changes no existing ID's meaning”, but R-003/R-009 were rescoped

**Location:** Header line 10.

**Evidence:** Revision 3 is precisely a rescoping of R-003 (line 156) and R-009 (line 162) plus
R-010/R-011/R-013 wording changes; those are meaning changes to existing IDs, even though no ID is
renamed or reused. The disposition table itself documents `SR2-001` and `SR2-002` as rescopings.

**Impact:** Misdescribes the revision to a reader who skims the header. No behavioral impact.

**Correction:** Say “adds `UC-014` and rescopes `R-003`/`R-009` per `SR2-001`/`SR2-002`; no ID is
renamed or reused.”

### SR3-005 — NIT — §8 item 7 attributes menu preservation to R-011, but R-011 attributes it to R-009

**Location:** §8 item 7 line 696; R-011 line 164; §2.2 lines 187-195; §2.3 lines 245-248.

**Evidence:** §8 item 7 says “the standard menu is preserved by R-011”. R-011 itself says “The
pre-existing standard Edit-menu responder actions are preserved by R-009.” INT-009's decisions do
not mention the Edit menu; the actual authority is INT-003 `DEC-010`/`H1` (Paste) plus R-009's
preservation scope. §2.3 correctly says INT-003 `DEC-010`/`H1`.

**Impact:** Trace-attribution inconsistency; a builder could think the menu is an INT-009
requirement. No behavioral impact.

**Correction:** In §8 item 7, say “the standard menu is preserved by R-009 (INT-003
DEC-010/H1); R-011 cross-references that preservation.” Keep the rest of the item as is.

### SR3-006 — NIT — G10/T-010 cite `README.md:185` for a phrase that spans 184-185

**Location:** G10 line 1076; T-010 line 773.

**Evidence:** `README.md:184` ends with “…which shows up as dictation copying to”; `:185` is “the
clipboard instead of typing at the cursor. See”. The quoted phrase “copying to the clipboard
instead of typing” spans both lines; line 185 alone does not contain it.

**Impact:** A doc editor following the audit line could search the wrong line. The promise is
still in the immediate vicinity and T-010's “no doc promises a fallback” check covers it.

**Correction:** Cite `README.md:184-185`.

### SR3-007 — NIT — “by a different session” for issue #9 is not evidenced by the issue metadata

**Location:** §2.2 line 211.

**Evidence:** `gh issue view 9` gives author `RohanAwhad`, title `feat: amber-ember palette for
the recording HUD`, createdAt `2026-10-31T00:13:59Z`; it does not identify a session. The prior
session's transcript ends at 19:55:30 local, and issue #9 was created at 20:13:59 local, so
“different session” is plausible, but it is an inference, not an issue-recorded fact. The
unrelatedness is independently established by the title/createdAt and the fact that the human's
`which_9` selection was `INT-019`; the H51 provenance itself is exact.

**Impact:** A small provenance overclaim in an otherwise verified bullet.

**Correction:** Say “created 2026-10-31T00:13:59Z, after the 2026-10-30 19:55 checkpoint and after
the prior session ended (19:55:30 local)”, or add the session evidence; do not assert a session
identity from `gh` alone.

### SR3-008 — NIT — T-007 maps `R-001..R-010` although its scenario does not exercise R-001's cap or R-006's setup-preservation

**Location:** T-007 line 770.

**Evidence:** T-007's scenario exercises transcription/insertion/no-PostEvent/typing failure/store
failure, rendered History, Copy, Clear, relaunch, corrupt store, and post-Clear append. It does
not seed a 1000-entry cap (R-001's cap half) or assert the setup page remains while History is
selected (R-006's no-replacement half). T-001 covers the cap; T-005/T-009 cover setup
preservation. T-007 does assert full text/order (R-001's full-text half, R-002).

**Impact:** The trace row overstates the integration gate's R coverage; a reader could accept
R-001's cap on T-007's word. The actual coverage is adequate elsewhere.

**Correction:** Narrow T-007's R mapping to the requirements it executes (at least R-002…R-005,
R-007…R-010) and note R-001/R-006 are covered by T-001/T-005/T-009.

### SR3-009 — NIT — §2.2's coverage disposition omits INT-001/003/004/006/011/012

**Location:** §2.2 lines 203-204.

**Evidence:** The bullet names INT-002/INT-005/INT-007/INT-008 as historical context. INT-003 is
covered only through R-009's `DEC-010`; INT-006 (Speak) only through the no-Speak-UI non-goal and
the `speakSelection` read; INT-011/INT-012 only through the release/install non-goals; INT-001
and INT-004 are not named at all. Their behavior is not changed, and R-011/R-013 plus the
non-goals preserve it, but the “coverage disposition” does not visibly account for them.

**Impact:** A reader cannot tell from §2.2 whether those intents were considered or overlooked.
No changed behavior is untraced.

**Correction:** Add one sentence: INT-001 (providers), INT-003 (config/paste), INT-004 (permission
UI), INT-006 (Speak), INT-011 (release), and INT-012 (install runbooks) are unchanged historical
context; INT-003 `DEC-010` is cited by R-009 and INT-006's Service read is preserved by §2.2.

### SR3-010 — NIT — The empty-text append failure result is unspecified

**Location:** §4.5 line 452; §4.2 line 403; §6 line 519.

**Evidence:** §4.5 says “refuse empty text at the seam (a defensive `guard` in the store, not a
thrown error)”, but `HistoryStoreFailure` has only `.unreadableExistingFile` and `.writeFailed`,
and `append` returns `Result<TranscriptionHistoryEntry, HistoryStoreFailure>`. The spec does not
say what the defensive guard returns. The seam never sends empty text, so this is a programmer-
error path, but the contract is incomplete.

**Impact:** A builder could return `.writeFailed` (semantically wrong) or crash via `precondition`
(contradicting the store's non-throwing posture), or add a third enum case not in the sketch.

**Correction:** State the exact result (for example `.writeFailed` with a defensive log, or a
`precondition`/`assertionFailure` in debug with no production path), or move the emptiness guard
to the seam and make the store's input contract non-empty by construction.

### SR3-011 — NIT — T-010's “`NSText.` appears only in `EchoMainMenu.swift`” is true only for `Sources/superwhisper`

**Location:** T-010 line 773; G9 line 1050.

**Evidence:** `grep -rn 'NSText\.' Sources/superwhisper` returns only the four selectors at
`EchoMainMenu.swift:92,97,102,107`, matching the claim for Sources. `Tests/EchoTests/EchoMainMenuTests.swift:16,23-26`
also contains `NSText.paste/cut/copy/selectAll` selectors; that is legitimate test inspection and
is not a programmatic invocation. G9 grep is source-only, so the claim is scoped in practice but
not in wording.

**Impact:** A reader could think no test contains `NSText.` selectors; tests do, but only inspect
the menu.

**Correction:** Say “in `Sources/superwhisper`, `NSText.` appears only …; `EchoMainMenuTests`
references the selectors for inspection only and does not invoke them.”

### SR3-012 — NIT — R-014's “shall not create a second issue or mutate” is a scope boundary not directly in INS-009/DEC-070

**Location:** R-014 line 167; §2.4 lines 250-257.

**Evidence:** INS-009 says “File the transcription history as a GitHub issue and add it to the
v1.0.0 milestone”; DEC-070 says “Track the transcription history issue in the v1.0.0 milestone.”
Neither says “do not create a second issue” or “do not mutate the existing one”. The spec treats
this as the disposition of an already-existing #8; the no-mutation clause is a protective
scope decision.

**Impact:** A normative SHALL is sourced to a scope decision rather than a human record. It is
aligned with the human's instruction and the issue already exists, so the risk is low.

**Correction:** Label the no-mutation clause explicitly as the issue-disposition boundary (the
same way R-010 discloses its SD-005 no-overwrite clause), or cite the `§2.4` disposition instead
of presenting it as an INS-009/DEC-070 sentence.

## Verified trace coverage (R → INT/DEC/INS)

| R | Human authority (`.hai`) | Independent judgment |
|---|---|---|
| R-001 | INT-018, DEC-059 (`state.yaml:887-891`) | Supported: 1000 entries, full text, no per-entry truncation. H50. |
| R-002 | DEC-062 (`:901-905`) | Supported: newest-first by descending recorded time, FIFO drop at cap. H49. |
| R-003 | DEC-060 (`:892-896`) | Supported after the live-session scope: attempt, store-accepts condition, R-010 failure, always-on. No absolute contradiction remains. Existing retirement guard at `DictationController.swift:429`. |
| R-004 | DEC-060 (`:892-896`) | Supported: Clear removes the entire history. |
| R-005 | INT-018, DEC-059 (`:878-891`) | Supported: persisted history read at launch and survives relaunch; persistence is the engineering realization of “keeps a history / never lost” (H49/H50). |
| R-006 | DEC-061 (`:897-900`), DEC-036 (`:715-719`), DEC-035 (`:710-714`), DEC-030 (`:695-699`) | Supported after §2.3's date/specificity resolution: user-navigated tab, no third state-driven page, recording stays in the HUD. |
| R-007 | DEC-068 (`:906-911`) | Supported: insertion-unavailable → offered to history, kept only when accepted, told saved, no clipboard; failure defers to R-010. |
| R-008 | INT-014 DEC-055 (`:862-865`), DEC-066 (`:866-871`) | Supported: no automatic pasteboard interaction, no clipboard fallback, no `Cmd+V`. |
| R-009 | DEC-069 (`:912-916`), INT-014 DEC-067 (`:872-876`), INT-003 DEC-010 (`:550-553`)/H1 | Supported as a scope/specificity resolution: dictation/history no automatic write; explicit tile Copy is the only feature write; standard Edit-menu responder actions preserved, user-initiated, never programmatically invoked. No human record forbids standard text-field Copy; H1/DEC-010 require Paste. |
| R-010 | INT-018, DEC-060, DEC-068 (`:892-911`); SD-005 constraint | Supported for save-before-claim and failure surfacing. The no-overwrite clause is explicitly disclosed as the SD-005/§4.1 safety constraint, not a human-record instruction; R-010 itself says so. |
| R-011 | INT-009 DEC-029..DEC-032, DEC-035..DEC-037, DEC-038..DEC-043 (`:682-754`); INT-010 DEC-034 (`:762-771`) | Supported: setup/HUD/lifecycle/no-Speak preservation; DEC-037 split (control vs advisory behavior) is explicit. |
| R-012 | DEC-049/DEC-050/DEC-051 (`:822-836`) | Supported exactly: advisory Test, persisted receipt, activation permission re-read. |
| R-013 | INT-005 DEC-020/DEC-021/DEC-022 (`:604-615`) | Supported: README/SETUP/AGENTS/permission-troubleshooting docs. |
| R-014 | INS-009 (`:922-925`), DEC-070 (`:917-920`) | Supported: issue #8 exists OPEN in v1.0.0 with label enhancement and matching body; no issue mutation by this run. |

No normative `R-*` is entirely untraced. The only SD-sourced normative clause (R-010's
no-overwrite) is explicitly disclosed; the R-014 no-mutation boundary is disclosed as a
disposition (NIT SR3-012). No `ASM-*`/`RES-*`/`OBS-*`/`ACT-*` is upgraded to a requirement.

## Gate executability checks

### G0 — authority/workspace/issue

- `python3 …/worktree.py verify …` → `source_changes: []`, state sha `02aacad…`.
- `cd .hai && npm run validate-state -- state.yaml` → valid counts, exit 0. The
  `npm --prefix <worktree>/.hai run validate-state -- <worktree>/.hai/state.yaml` form also
  exits 0 with the same output.
- `gh -R RohanAwhad/superwhisper-clone issue view 8 --json number,title,state,milestone,labels`
  → #8 OPEN, `v1.0.0` (#1), `enhancement`; title/body match §2.4.
- `git status --short` → only the new spec and the Lead evidence artifact before implementation.
- `.hai` sha256 `02aacad…` and `captured_through: seq-1482` are unchanged.

### G1/G8 — compile/release

Not run by this read-only review; `swift build` and `swift build -c release` are objective,
supported commands. No full-suite PASS is claimed here.

### G2–G6 — filtered suites

All named suites exist: `TranscriptionHistoryStoreTests` is the new suite (not present at
baseline), and `MainPageStateTests`, `AppStoreFlowTests`, `TextPasterTests`,
`DictationControllerBehaviorTests`, `DictationFeedbackTests`, `MainPageViewTests`,
`MainPageRuntimeTests`, `MainPageIntegrationTests`, `WindowLifecycleTests`, `AppConfigTests`,
`ProviderConnectionTests`, `VertexAuthTests`, `LaunchAtLoginTests`, `EchoMainMenuTests`,
`SpeechServiceTests`, `SpeechPlaybackTests`, `AppBehaviorTests`, `PermissionGuidanceTests`, and
`RecordingMeterTests` all exist. The general rule (“any filtered command must report at least one
executed test and zero failures”) is stated at §10 lines 753-758.

### G7 — discovery baseline

`swift test list` exits 0 and discovers **269** `EchoTests.` methods; `grep -c` on the captured
list gives 269. `devlogs.md:426`/OBS-007 record 269/269 at `v0.4.0.rc.2`. The spec's strict
`> 269` check is satisfiable through the new T-001 suite and additive T-005/T-006/T-007 methods.
`swift test --list-tests` is deprecated; G7 uses the supported form.

### G9 — actual shell semantics against the real tree

Baseline results (the gate is written for the post-change tree; these establish that the
commands themselves work):

```
grep -rl 'NSPasteboard' Sources/superwhisper | sort
Sources/superwhisper/AppDelegate.swift
Sources/superwhisper/DictationController.swift      # removed by the change
Sources/superwhisper/MainPageRuntime.swift          # becomes the Copy sink

grep -rn 'NSPasteboard' Tests/EchoTests             # no matches
grep -rn 'NSText\.' Sources/superwhisper            # four EchoMainMenu.swift selectors only
! grep -rn 'NSText\.' Sources/superwhisper | grep -v '^Sources/superwhisper/UI/EchoMainMenu.swift:'  # exit 0
! grep -rnE 'perform\(#selector\(NSText\.|NSApp\.sendAction|sendAction\(|performActionForItem' Sources/superwhisper  # exit 0 (no matches)
grep -rnE '\bcatch\b' Sources/superwhisper           # exactly 7 lines, locations below
test -z "$(git diff HEAD -U0 -- Sources/superwhisper | grep -E '^\+[^+].*\bcatch\b')"  # exit 0
test -z "$(git ls-files --others --exclude-standard -- Sources/superwhisper | while … grep -nE '\bcatch\b' …)"  # exit 0
! grep -rn 'copiedToClipboard\|clipboard_only\|cmdv_fallback\|copyToClipboard\|pasteWithCommandV' Sources Tests  # exit 1 at baseline (45 hits); expected exit 0 after the change
```

Seven baseline catches:

```
Sources/superwhisper/Transcriber.swift:376
Sources/superwhisper/SpeechService.swift:123,138,239,254
Sources/superwhisper/GeminiTranscriber.swift:73,88
```

`G9`'s `!` and `test -z "$(…)"` expected state is exit 0; the check definitions are
failure-detecting (a nonzero exit means the forbidden pattern was found). `git diff HEAD` covers
staged + unstaged tracked changes; `git diff --cached --stat` records staging; `git ls-files
--others --exclude-standard` lists new source. The two `test -z` checks pass on the clean tree.
The unconditional catch grep is informational and shows only the seven baseline catches. The
only gaps are the test-target catch coverage (SR3-003) and the tests/`NSText.` wording
(SR3-011), both WARN/NIT.

### G10/T-010 — documentation locations

Exact fallback promises verified:

| Location | Current text |
|---|---|
| `README.md:15` | “Transcribed text is inserted at the active cursor (Unicode key events, with `Cmd+V` fallback).” |
| `README.md:45` | “Existing polling/clipboard-only dictation may remain available…” |
| `README.md:184-185` | “which shows up as dictation copying to / the clipboard instead of typing at the cursor.” (phrase spans both lines; SR3-006) |
| `docs/SETUP.md:25` | “(synthetic Unicode keystrokes, with `Cmd+V` and clipboard-only fallbacks).” |
| `docs/SETUP.md:205` | “access can still permit polling/clipboard-only dictation.” |
| `docs/SETUP.md:455-456` | `text_output method=unicode` / `Status: transcription copied; output via unicode` |
| `docs/SETUP.md:459` | “If `method=clipboard_only` appears…” |
| `docs/SETUP.md:474` | “Text copies but doesn't type (`method=clipboard_only`)…” |
| `docs/troubleshooting-permissions.md:33` | “Status: copied to clipboard - grant Accessibility to type automatically” |
| `EchoWindowController.swift:184` | “…Clipboard-only output may still be available.” |

G10's content requirements (History tab/tiles/Copy/Clear, store path/version/1000 FIFO/full text,
no automatic clipboard, unreadable recovery, output-diagnostic limitation, removal of fallbacks,
AGENTS map/convention) are stated and T-010 is the enforcement; `devlogs.md` is explicitly a
build-loop-close responsibility. All locations exist. The README:185 line is the only NIT.

### G11 — authority unchanged

Recomputed `.hai/state.yaml` sha256 is `02aacad…`; `captured_through: seq-1482`; validator exit 0;
no `.hai` edit, no human-record rewrite, no spec-authority change.

### G12 — disclosure/acceptance package

The spec records the r1/r2 disposition tables, the `.hai` hash/`captured_through`, the gate
expectations, the T-001…T-010 matrix, the §9.1 UC mapping, the supersession ledger, MV-001…MV-009,
and the no-commit/push/release/install/TCC/PR/issue-mutation confirmation. The §9.1 mapping has
the SR3-001 summary inconsistency; the underlying rows and gates are adequate.

## Internal consistency, scope, and test-integrity checks

- **No parallel spec / no code change:** `git status --short` shows only the new
  `docs/transcription-history-spec.md` and `docs/evidence/INT-018/`; `git diff --stat`,
  `git diff --cached --stat`, and `git diff HEAD --stat` are empty. `spec.md` (prior INT-009
  contract), `docs/speak-with-echo-spec.md` (prior INT-006, reviewer-PASSed), `.hai/state.yaml`,
  source, tests, README/SETUP/AGENTS/devlogs are untouched. `EchoMainMenu.swift` is unchanged.
- **No scope creep:** no GitHub issue creation/closure/comment/milestone mutation, no release,
  tag, DMG, install, re-sign, TCC reset, `launchctl`, login-item, PR, or push was performed by
  the writer or this reviewer. The spec's non-goals forbid them; verified with `gh` reads and
  `git log`/`git status`.
- **Test integrity:** baseline 269 discovered; the supersession ledger's names exist
  (`TextPasterTests` five names, the real `DictationFeedbackTests` method, `MainPageViewTests`
  method, `MainPageIntegrationTests` method at `:558`); four test `DictationDependencies` literals
  + production `.live`; status string at `DictationControllerBehaviorTests.swift:66`; 640×560
  assertions at `MainPageViewTests.swift:330,369,374,414`; no baseline method is renamed,
  deleted, skipped, disabled or moved by the plan. T-001 is genuinely new; T-005/T-006/T-007 add
  methods. The §10.2 ledger's three allowed change classes are coherent; the only residual ledger
  precision issues are SR3-001/SR3-008 (trace/coverage, not names).
- **ASM/SD discipline:** ASM-009 is `agent_derived` and explicitly not upgraded; ASM-L1/L2 are
  spec-local disclosures; SD-001…SD-016 are scoped/reversible and name their affected R/UC;
  SD-005's no-overwrite constraint is disclosed in R-010; SD-016 fixes production composition.
- **I/O/data/state/validation/failure:** §4.1 defines the version-1 document, keys, order, cap,
  atomic write, fail-closed corruption behavior, and validation; §4.2 defines every operation's
  input/output/failure/side effects; §4.3 defines persisted vs transient state and ownership;
  §4.4 defines exactly when a record happens; §4.5 defines trim/empty/duplicate/privacy rules;
  §6 gives the concrete interface boundary. The defensive empty-append result is the only
  unspecified edge (SR3-010).
- **F/UC/T/MV coverage:** §5 has F-001…F-010; §9 has UC-001…UC-014; §10 has T-001…T-010 and the
  supersession ledger; §11 has MV-001…MV-009. Every UC has an offline test; the §9.1 summary
  mis-maps ownership (SR3-001), and the T-007 R row is overbroad (SR3-008), but the table rows and
  suites cover the behaviors.
- **Gates:** G0/G7/G9/G10/G11 commands are executable on this tree; G2–G6 suite names exist;
  G1/G8 are compile/release commands; G9's expected exit statuses are correctly described as 0
  for the failure-detecting checks. G7's 269 baseline is real. The only gate coverage note is
  the test-target catch check (SR3-003).

## Verdict and routing

**`PASS`.**

- No `HUMAN_ESCALATION`: the H51 “9” ambiguity is answered by the exact prior human selection
  `INT-019 — feedback triage workflow (Recommended)`; INT-009 remains active; issue #9 is the
  later amber-ember issue; the tab/no-third-view and clipboard/Edit-menu issues are genuine
  scope/specificity resolutions, not hidden human conflicts.
- No `SPEC_BLOCKER`: R-003's scope and R-009's Edit-menu boundary are internally consistent with
  §1/§4.4/SD-006/T-003/F-001/UC-001/§8 and §1/§2.2/§2.3/§4.2/F-004/UC-007/UC-014/T-009/T-010/G9;
  the data model, I/O, validation, failure, state ownership and gates are concrete; all 269
  baseline test names are retained; the production seam is required and tested.
- The WARNs (SR3-001 coverage-summary ownership, SR3-002 Clear-empty wording, SR3-003
  test-catch gate gap) should be fixed in the next editorial pass; the NITs are precision/
  provenance issues. None changes the required behavior or blocks the build loop.

Residual physical checks (MV-001/MV-002/MV-003/MV-004/MV-005/MV-006b/MV-007/MV-008/MV-009) are
properly disclosed as manual/NOT RUN-capable; offline gates do not claim them. This review did not
run the full `swift test`/`swift build`; it ran `swift test list` (269) and the read-only source/
test/doc/GitHub/transcript checks above. No offline PASS is claimed for OS/TCC/clipboard/provider
behavior.

## Commands actually run (cwd = worktree unless noted)

1. `python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root <worktree>`
   → matching identity, state sha `02aacad…`, `source_changes: []` (run at start and after audit).
2. `cd .hai && npm run validate-state -- state.yaml` → valid counts, exit 0.
3. `npm --prefix <worktree>/.hai run validate-state -- <worktree>/.hai/state.yaml` → same, exit 0.
4. `shasum -a 256 .hai/state.yaml docs/transcription-history-spec.md logs/.../spec-review-r1.md
   logs/.../spec-review-r2.md docs/evidence/.../prior-session-h51-resolution.md` → hashes above.
5. `git status --short`, `git diff --stat`, `git diff --cached --stat`, `git diff HEAD --stat`,
   `git rev-parse --abbrev-ref HEAD`, `git rev-parse HEAD` → only the two untracked paths; empty
   diffs; `hai/INT-018-transcription-history`; `c1053c5…`.
6. `grep -c 'id: INT-…'`/intent listing → INT-015/016/017/019 count 0; INT-009/014/018 active;
   15 intents total.
7. `grep -n 'captured_through' .hai/state.yaml` → `seq-1482` at line 9.
8. `shasum -a 256 <prior-session>/session.v4.jsonl.zstd` → `8319711c…`; `zstd -dc … | wc -l` → 1557.
9. `zstd -dc … | sed -n '1476..1485p' | python3 …` → seq/type/record rows as listed; line 1478
   seq 1476 H51, line 1481 seq 1479 selection, line 1484 seq 1482 acknowledgement.
10. The artifact's exact reproduce command → `{"answers":[{"id":"which_9","selected":["INT-019 — feedback triage workflow (Recommended)"]}]}`.
11. `gh -R RohanAwhad/superwhisper-clone issue view 8 --json …` → #8 OPEN, v1.0.0, enhancement,
    title/body; `issue view 9` → amber-ember, createdAt `2026-10-31T00:13:59Z`; `issue view 4` →
    OPEN clipboard bug.
12. `swift test list > /tmp/int018-r3-testlist.txt`; `grep -c 'EchoTests\.'` → 269; exit 0.
13. `grep -rn 'NSPasteboard' Sources/superwhisper` → 3 baseline files (AppDelegate:116,
    DictationController:127, MainPageRuntime:519); `grep -rn 'NSPasteboard' Tests/EchoTests` →
    none.
14. `grep -rn 'NSText\.' Sources/superwhisper` → 4 lines, EchoMainMenu.swift:92,97,102,107;
    `grep -rnE 'perform\(#selector\(NSText\.|NSApp\.sendAction|sendAction\(|performActionForItem'`
    → none; tests contain 5 `NSText.` selector references in `EchoMainMenuTests`.
15. `grep -rnE '\bcatch\b' Sources/superwhisper` → exactly 7 lines at the stated locations;
    `grep -rnE '\bcatch\b' Tests/EchoTests` → 2 pre-existing in `VertexAuthTests.swift:236,238`.
16. `test -z "$(git diff HEAD -U0 -- Sources/superwhisper | grep -E '^\+[^+].*\bcatch\b')"` → exit 0;
    the new-untracked-source `test -z` → exit 0; filtered `NSText.` `! grep` → exit 0; baseline
    `! grep` of the 45 old-vocabulary hits → exit 1 (expected pre-change failure).
17. `grep -rn 'DictationDependencies(' Sources Tests` → production `DictationController.swift:270`
    and four test literals at `DictationControllerBehaviorTests.swift:231`,
    `DictationFeedbackTests.swift:398`, `MainPageIntegrationTests.swift:700`,
    `MainPageViewTests.swift:500`; `testReadyHintIsNonActionable` at `:460`.
18. Test-name existence loop over `TextPasterTests` five names, the real
    `DictationFeedbackTests.testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle` (`:86`),
    `DictationControllerBehaviorTests.testGivenClipboardOnly…` (`:135`),
    `…testGivenValidHold…` (`:37`), `MainPageViewTests.testTypedRuntimeOutcome…` (`:431`),
    `DictationFeedbackTests.testSuccessfulSession…` (`:8`), `…testActualTwoSession…` (`:209`),
    `MainPageIntegrationTests.testUC008UC009…` (`:558`); the nonexistent
    `testTerminalEmptyFailureAndInsertionOutcomesSurviveIdle` is absent.
19. `nl -ba Tests/EchoTests/DictationControllerBehaviorTests.swift | sed -n '55,75p'` → exact
    status string at line 66; `nl -ba Tests/EchoTests/MainPageIntegrationTests.swift | sed -n
    '550,610p'` → eight case rows; `grep -n '640\|560' Tests/EchoTests/MainPageViewTests.swift`
    → lines 330/369/374/414.
20. `nl -ba Sources/superwhisper/DictationController.swift | sed -n '90,140p;240,290p;320,345p'`
    → copy/`NSPasteboard` at 104/126-130; `.live` literal at 270; store-less convenience init at
    331; `nl -ba Sources/superwhisper/DictationController.swift | sed -n '395,460p'` → retirement
    guard at 429 before `outputText`.
21. `nl -ba Sources/superwhisper/UI/EchoMainMenu.swift | sed -n '85,115p'` → Cut:92, Copy:97,
    Paste:102, Select All:107; `nl -ba Tests/EchoTests/EchoMainMenuTests.swift | sed -n '1,45p'`
    → tests at 9-35.
22. `nl -ba Sources/superwhisper/AppDelegate.swift | sed -n '110,125p'` → `speakSelection` read at
    116-121; `nl -ba Sources/superwhisper/MainPageRuntime.swift | sed -n '440,460p;505,535p'`
    → makeController at 448-452, output-test pasteboard read at 514-525; `nl -ba
    Sources/superwhisper/UI/EchoWindowController.swift | sed -n '178,190p'` → string at 184.
23. `nl -ba Sources/superwhisper/ProviderConnection.swift | sed -n '245,312p'` and
    `nl -ba Sources/superwhisper/Transcriber.swift | sed -n '240,270p'` → no version;
    optional receipt load; atomic write.
24. `for f in README.md docs/SETUP.md docs/troubleshooting-permissions.md; do nl -ba …; done`
    → doc locations above; `nl -ba devlogs.md | sed -n '418,432p'` → 269/269 at rc.2;
    `nl -ba spec.md | sed -n '1,8p;138,150p'` → not-approved header, R-002 no-third-view.
25. `nl -ba docs/evidence/.../prior-session-h51-resolution.md` → current table 1478/1476,
    1481/1479, 1484/1482; hash `3cf26a7b…`.
26. `env CFFIXED_USER_HOME=/tmp/… swift -e 'import Foundation; …'` → HOME/APP under `/tmp/…`;
    `env HOME=/tmp/…` → `/Users/rawhad/…`.
27. Final `git status --short` / diffs / `shasum` / validator / worktree verify → unchanged; only
    the spec and evidence artifact are untracked before this report. This report is under ignored
    `logs/`.

I did **not** run `swift build`, `swift build -c release`, or the full `swift test` suite; the
review is read-only and the spec's G1/G7/G8 are the build-loop gates. `swift test list` built the
test target (git-ignored `.build`) and independently established 269. No full-suite PASS is
claimed from this review.

## Statement of non-edits

I created only this report under `logs/hai-build-loop/INT-018/` (ignored by `/logs/`). I did not
edit the spec, source, tests, `.hai/state.yaml`, `README.md`, `docs/SETUP.md`, `AGENTS.md`,
`devlogs.md`, `spec.md`, or `docs/speak-with-echo-spec.md`; I did not commit, push, tag, release,
install, re-sign, reset TCC, mutate login items, open a PR, or create/edit/close a GitHub issue or
milestone. The only commands that wrote outside the report were `swift test list` (git-ignored
`.build`/test build artifacts) and `/tmp` scratch files from the CFFIXED probe and test list.

— Reviewer, SPEC_REVIEWER independent pass, session `session-8b477f33-0abf-4948-8d48-b06deba89da4`
