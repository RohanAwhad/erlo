# INT-018 — Echo transcription history, per-tile copy, and clipboard-free dictation output

Version: **draft 3**. Status: **AWAITING_INDEPENDENT_REVIEW; not spec-approved.**

Revision 3 revises draft 2 in place after independent review r2
([spec-review-r2.md](<logs/hai-build-loop/INT-018/spec-review-r2.md>), worktree-local and git-ignored); the Revision 3
disposition table below records how every r2 finding (`SR2-001`…`SR2-015`) was addressed. Revision 2 had revised draft 1
in place after independent review r1
([spec-review-r1.md](<logs/hai-build-loop/INT-018/spec-review-r1.md>)); its disposition table is retained below with two
supersession notes. This revision adds one stable ID, `UC-014`, and changes no existing ID's meaning. Canonical contract
for this run:
[docs/transcription-history-spec.md](<docs/transcription-history-spec.md>). No independent review of this draft has
occurred; this writer does not claim PASS. The prior INT-009 contract [spec.md](<spec.md>) — commit `474f48d`,
2026-10-30 00:02, whose file header still reads `AWAITING_INDEPENDENT_REVIEW; not spec-approved` — and the prior INT-006
contract [docs/speak-with-echo-spec.md](<docs/speak-with-echo-spec.md>) are other intents' records and are not modified,
replaced or re-reviewed here.

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history
  branch: hai/INT-018-transcription-history
  base_commit: c1053c5b030ab2374b9b00d678b77e3730c2dbe3
session_id: session-8b477f33-0abf-4948-8d48-b06deba89da4
```

Execution identity: base commit `c1053c5b030ab2374b9b00d678b77e3730c2dbe3`, branch `hai/INT-018-transcription-history`.
Every command in this document runs with the absolute `worktree_root` above as cwd; the source checkout is never the
implementation root. The worktree verifier reported matching identity and no source changes before this revision. The active
human conversation was rebound to `session-8b477f33-0abf-4948-8d48-b06deba89da4`; the state snapshot's prior provenance
session `session-645abfef-68cf-4f65-add9-94e8bf865b27` is retained, not overwritten.

Authority is `<worktree>/.hai/state.yaml`: SHA-256 `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`,
`captured_through: seq-1482`. The repository validator was run against that exact file before drafting and reported
`valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions,
53 evidence, 1 open questions`. Human-approved `INT-*`/`DEC-*`/`INS-*` records and their `H*` evidence are normative.
`agent_context.assumptions` (`ASM-*`) are soft, `research` (`RES-*`) is factual context, `observations` (`OBS-*`) are
outcomes, and `unapproved_actions` (`ACT-*`) are neither instructions nor precedent. This draft treats only the
records named in §2 as authority; nothing in this document upgrades an `ASM-*`, a `RES-*`, an `OBS-*` or an
`ACT-*` into a requirement.

Baseline facts established by reading the worktree (not from summaries): 269 test methods are discovered by
`swift test list`; the repository history records 269/269 passing at the shipped `v0.4.0.rc.2` (`OBS-007`, [devlogs.md](<devlogs.md>)).
Existing behavior relevant to this intent: [DictationController.swift](<Sources/superwhisper/DictationController.swift#L100-L130>)
copies every transcript to the general pasteboard before insertion and keeps Unicode / `Cmd+V` / clipboard-only
outcomes; [AppState.swift](<Sources/superwhisper/AppState.swift#L84-L86>) renders clipboard-derived status text;
[MainPageRuntime.swift](<Sources/superwhisper/MainPageRuntime.swift#L514-L525>) verifies the output diagnostic by
reading the pasteboard; [EchoWindowController.swift](<Sources/superwhisper/UI/EchoWindowController.swift#L184>)
promises "Clipboard-only output may still be available"; [README.md](<README.md#L15>), [docs/SETUP.md](<docs/SETUP.md#L25>)
and [docs/troubleshooting-permissions.md](<docs/troubleshooting-permissions.md#L33>) document the fallbacks this intent
removes. No transcript persistence exists today (`RES-018`).

## Revision 3 — reviewer-finding disposition (independent review r2)

| SR2 | Severity | Disposition in this draft |
|---|---|---|
| SR2-001 | SPEC_BLOCKER | R-003 scoped to a **live** session that is neither cancelled nor retired and reaches the output stage; a transcript returning after shutdown/cancellation/retirement records nothing. §4.4, SD-006, T-003, F-001/UC-001 wording and §8 item 3 use the same scope. "Always on" is retained: no toggle, no per-session opt-in, no setup/permission dependency. |
| SR2-002 | SPEC_BLOCKER | R-009 reworded to the dictation/history rule: no automatic pasteboard write; the explicit per-tile Copy is the only Echo-initiated write in the feature; the pre-existing standard AppKit Edit-menu responder actions in Echo's own text fields are preserved, user-initiated only, and never invoked programmatically by dictation/history/output/diagnostic code. §1, §2.2 (INT-014, INT-009, INT-003 `DEC-010`/`H1`), §2.3, §3.1/§3.2, §4.2 (new responder-action row), F-004, UC-007, T-010, G9 aligned; §8 item 7 records the scope resolution and evidence. |
| SR2-003 | WARN | G9 rewritten with failure-detecting checks whose expected state is exit 0 (`! grep`, `test -z "$(…)"`), `git diff HEAD` covering staged+unstaged tracked changes, `git diff --cached`, and `git ls-files --others --exclude-standard` for new source; each expected result is recorded. |
| SR2-004 | WARN | T-007's mapping narrowed to the UCs its scenarios execute; UC-004 removed from T-003; new §9.1 maps every UC to the T-* method/assertion that covers it and marks physical/diagnostic-only coverage. |
| SR2-005 | WARN | §10.2 "two dependency-struct literals" replaced by the four test literals (`DictationControllerBehaviorTests:231`, `DictationFeedbackTests:398`, `MainPageIntegrationTests:700`, `MainPageViewTests:500`) plus the production `.live` literal, with `MainPageViewTests.testReadyHintIsNonActionable` named as fixture-only. |
| SR2-006 | WARN | §3.2, §4.2, §6 and SD-016 now fix production composition: `DictationDependencies.recordSeam(historyStore:)` is the single save-closure implementation; `.live(transcribe:historyStore:)` and `DictationController(transcribe:historyStore:…)` **require** the store (no default, no no-op), and `.live()`'s `makeController` passes the same store. T-006 asserts the seam persists to a real store; T-007 exercises the store-backed launch path. |
| SR2-007 | WARN | R-010 reworded: commit-before-claim and failure surfacing trace to INT-018/`DEC-060`/`DEC-068`; the no-overwrite clause is disclosed as the SD-005/§4.1 safety constraint, strengthened from "never silently" to "never overwritten, truncated, replaced or deleted". §7.1/SD-005 updated. |
| SR2-008 | NIT | §2.3 now says `DEC-030`'s two **state-driven** dictation views (setup + recording/HUD) are unchanged; the History tab is user-navigated content, not a third state-driven view. |
| SR2-009 | NIT | §3.1 item 4 no longer places `HistoryProjection`; the type lives in `TranscriptionHistory.swift` and `AppState` owns the `history: HistoryProjection` property and reducer transitions. |
| SR2-010 | NIT | §10.2 names `MainPageIntegrationTests.testUC008UC009FailureAndOutputFallbackRemainVisibleWithoutFullSetup` (`MainPageIntegrationTests.swift:558`) and states which case rows are retained and which three clipboard rows are replaced. |
| SR2-011 | NIT | §2.2 cites the evidence artifact correctly: decompressed line 1478 = record `seq 1476` (H51), line 1481 = record `seq 1479` (the `which_9` selection result), line 1484 = `seq 1482` (captured_through boundary), re-derived at drafting; the r2 report's `seq 1477` reading is not used and the transcript/artifact record 1476. No evidence file is edited by this draft. |
| SR2-012 | NIT | G7 uses the supported `swift test list` (not deprecated `--list-tests`) and keeps the strict `> 269` count check. |
| SR2-013 | NIT | §2.2 now states R-012 preserves `DEC-049`/`DEC-050`/`DEC-051`; `DEC-052`/`DEC-053`/`DEC-054` are untouched install-runbook/verification/release records outside this run's scope. |
| SR2-014 | NIT | R-011 now splits `DEC-037` explicitly: it preserves the setup Test control's presence/placement as page UI (`DEC-037`), while the advisory, non-blocking Test behavior is R-012/`DEC-049`; §2.2 states the same split. |
| SR2-015 | NIT | G10 and T-010 enumerate the current fallback-promise locations: `README.md:15/45/185`, `docs/SETUP.md:25/205/455-456/459/474`, `docs/troubleshooting-permissions.md:33`, and `EchoWindowController.swift:184`. |

## Revision 2 — reviewer-finding disposition (independent review r1)

| SR | Severity | Disposition in this draft |
|---|---|---|
| SR-001 | HUMAN_ESCALATION | Resolved by recorded prior human selection; not re-escalated. §2.2 cites [prior-session-h51-resolution.md](<docs/evidence/INT-018/spec/prior-session-h51-resolution.md>): question `which_9`, exact selection `INT-019 — feedback triage workflow (Recommended)`, INT-015/016/017/019 absent, INT-009 retained as authority, issue #9 created later and unrelated. No `.hai` mutation is claimed; §8 records no open escalation. |
| SR-002 | SPEC_BLOCKER | R-003/R-007 reworded to attempted save / "kept when the store accepts it", with R-010 governing failure; F-008 extended and new UC-013; T-003/T-004/T-007 assertions added; exact four-combination status content fixed in SD-008. **Draft 3 note:** R-003's remaining absolute scope is fixed by SR2-001. |
| SR-003 | SPEC_BLOCKER | R-009 became the global rule ("the only pasteboard write Echo performs"); §1/§2.2 state there is no other app-code write and preserve the Services `speakSelection` pasteboard read (a read, not a write). **Draft 3 note:** the global wording was superseded by SR2-002 because the preserved standard Edit-menu responder actions are a second, user-initiated AppKit write path; R-009 now scopes to the dictation/history rule and the Edit-menu boundary. |
| SR-004 | SPEC_BLOCKER | `fileURL: URL` added to `TranscriptionHistorySnapshot` and `HistoryProjection` on every path including `.unreadable`, to the interface sketch and §4.1/§4.2/§4.3; UC-008/MV-006 use it and T-005 asserts the rendered banner contains the injected run-owned path. |
| SR-005 | SPEC_BLOCKER | G9 replaced with a diff-scoped added-`catch` check over modified and new source plus the seven baseline locations; T-010 aligned. |
| SR-006 | SPEC_BLOCKER | §10.2 corrected: nonexistent method removed, real `…AndClipboardOutcomesSurviveIdle` name kept, status-vocabulary class added for `testGivenValidHoldWhenKeyUpThenTranscribeOutputAndReady`, retain-name policy stated in SD-015, renaming suggestions withdrawn. |
| SR-007 | WARN | "provider Test stays advisory" removed from R-011 and remains only in R-012 (DEC-049). |
| SR-008 | WARN | DEC-021 added to R-013 and §2.2. |
| SR-009 | WARN | §3.1 and SD-001 now describe the actual optional-load / atomic-write / no-version pattern; `version: 1` is declared an SD-001 choice. |
| SR-010 | WARN | Header and §2.3 call `spec.md` the prior INT-009 contract and cite commit `474f48d` (2026-10-30 00:02) and checkpoint `c1053c5` (19:55). |
| SR-011 | WARN | MV-006 split into an offline-executable variant (T-001/T-005/T-007) and a run-owned `CFFIXED_USER_HOME` physical variant with an explicit NOT RUN fallback. |
| SR-012 | WARN | R-010 traced to DEC-060/DEC-068; ASM-009 recast as a disclosed soft dependency that motivates the failure rule but is not its source. |
| SR-013 | NIT | R-006 now forbids a "third state-driven page" and states that a user-navigated History tab inside the one window is exactly what DEC-061 adds. |
| SR-014 | NIT | T-009 names `TextPasterTests` and its retained methods instead of "TextPaster's replacements". |

## 1. Purpose and non-goals

Implement INT-018: Echo keeps a transcription history so dictated text is never lost — newest-first tiles in a tab
inside the existing main window, capped at 1000 entries with full text preserved, a Clear control, and a per-tile
Copy button as the only Echo-initiated clipboard write in the dictation/history feature. Implement only the INT-014
clipboard behavior that this intent's own records require (`DEC-068`, `DEC-069`, and INT-014's
`DEC-055`/`DEC-066`/`DEC-067`): dictation no longer interacts with the pasteboard at all, and insertion-unavailable
dictation is preserved in history and reported as saved there.

In scope: the versioned history store and its load/append/clear contracts; typed dictation output results without any
automatic pasteboard write or `Cmd+V` clipboard fallback; typed history save results carried in the terminal dictation
update; the two-tab main window (Setup + History) with newest-first tiles, per-tile Copy, Clear, count, empty and
readable/unreadable states; the no-clipboard output diagnostic; documentation for all of it. After this change Echo's
dictation and history paths perform no automatic pasteboard write; the only Echo-initiated pasteboard write in this
feature is the explicit tile Copy (R-009). The pre-existing standard AppKit Edit-menu responder actions in Echo's own
editable text fields ([EchoMainMenu.swift](<Sources/superwhisper/UI/EchoMainMenu.swift#L95-L104>); INT-003 `DEC-010`/`H1`;
asserted by [EchoMainMenuTests.swift](<Tests/EchoTests/EchoMainMenuTests.swift#L20-L34>)) are preserved, are
user-initiated platform text editing, and shall never be invoked programmatically by dictation, history, output or
diagnostic code. The pre-existing Services `speakSelection` pasteboard *read*
([AppDelegate.swift](<Sources/superwhisper/AppDelegate.swift#L116-L121>)) is preserved and is not a write.

Non-goals and authority limits (each is a hard boundary for the build loop):

- No GitHub issue creation, closure, comment or milestone mutation. `INS-009`/`DEC-070` are already satisfied by
  [issue #8](https://github.com/RohanAwhad/superwhisper-clone/issues/8) in milestone `v1.0.0` (verified by reading
  `gh issue view 8`); this run records the disposition and does not duplicate or mutate it (§2.1).
- No version bump, release, tag, DMG, install, re-sign, TCC reset, `launchctl` or login-item mutation, PR or push.
  INT-002/INT-007/INT-008 records are preservation context only; they do not authorize releasing, installing or
  messaging anyone in this run.
- No Speak with Echo UI, controls, Services-settings affordance or packaging gate (INT-010 `DEC-033`/`DEC-034`; the
  existing Service registration and its pasteboard *read* stay untouched — that is INT-010's separate contract).
- No provider/model/endpoint/credential changes, no config schema migration, no new third-party dependency, no new
  target, no iOS change, no image generation.
- No clipboard write in any test or build step, and no real clipboard read. Tests inject a pasteboard sink; the only
  Echo-initiated pasteboard write in the dictation/history feature is the explicit tile Copy action. The preserved
  standard Edit-menu responder actions and the Services `speakSelection` pasteboard read are unchanged.
- No removal, rewiring or programmatic invocation of the standard Edit menu (`EchoMainMenu.swift`) or its
  responder-chain Copy/Paste/Undo actions: they are INT-003 `DEC-010`/`H1` and INT-009-preserved user-initiated text
  editing, and T-009 requires `EchoMainMenuTests` to keep passing (R-009, §8 item 7).
- No INT-014-wide audit claim and no INT-014 lifecycle closure: this run implements INT-014's three clipboard
  decisions for dictation output, but does not claim INT-014 complete, does not close issue #4, and does not audit
  clipboard behavior outside dictation output and the history Copy action (§2.2).
- No changes to recording/HUD behavior, setup readiness, advisory Test, persisted connection receipt, live permission
  refresh, login policy, window-close/Dock/Quit lifecycle or the prior INT-009 contract's layout beyond adding the tab strip
  and the History page (§2.3).
- No history search, filtering, export, per-entry delete, pinning, sync, encryption, migration/import of any prior
  transient output, byte cap, or automatic retention policy beyond the 1000-entry FIFO.
- No unrelated refactor, rename or reformat. No new `do/catch` block in production or tests; existing `try?` + typed
  `Result` + surfaced status/log is the repository error-handling pattern.
- This writer edits only this one spec file. Code, tests, `.hai`, README/SETUP/AGENTS, `devlogs.md` and all git state
  are the build loop's responsibility; commit/push remain orchestrator-owned.

## 2. Traceability summary and normative requirements

Only the `R-*` statements in §2.1 are normative product requirements. Their engineering realization is identified
separately by `SD-*`; `UC-*`/`T-*`/`MV-*` are verification designs, and example strings/type names are non-normative
unless an `R-*` says otherwise. `F-*` and `SD-*` never add authority.

### 2.1 Normative requirements

| ID | Normative requirement | Human authority | Realization / verification |
|---|---|---|---|
| R-001 | Echo shall store at most 1000 transcription-history entries and shall preserve each stored entry's full text with no per-entry truncation. | INT-018, DEC-059 | F-007; UC-004/005; T-001 |
| R-002 | History shall be ordered newest-first by recorded time; when the cap is reached the oldest entries shall be dropped FIFO. | DEC-062 | F-007; UC-004/011; T-001 |
| R-003 | For every dictation from a **live** session — not cancelled and not retired before the output stage — Echo shall attempt to save the successful, non-empty, trimmed transcription to history automatically when the pipeline reaches the output stage; the transcript is stored only if the store accepts it (R-010). A transcript that returns after shutdown, cancellation or retirement never reaches the output stage, is not user-visible, and shall not be saved (§4.4). History saving is always on: no user toggle, no per-session opt-in, and no dependency on setup completeness or permission state. | DEC-060 | F-001/002/008; UC-001/002/013; T-001/003/007 |
| R-004 | History shall offer a Clear control that removes the entire history. | DEC-060 | F-005; UC-006; T-001/004/005 |
| R-005 | History shall be persisted across app launches; the stored history shall be read at launch and shall survive relaunch unchanged in content and order. | INT-018, DEC-059 | F-006; UC-011; T-001/006 |
| R-006 | History shall be presented as a tab inside the existing main window. Selecting that tab shall not replace, remove or reset the setup page, shall not introduce a third state-driven page — a user-navigated History tab inside the one window is exactly what DEC-061 adds — and shall not put recording content into the main window; recording feedback remains the existing nonactivating HUD. | DEC-061, DEC-036, DEC-035, DEC-030 | F-003; UC-010; T-005/009; MV-007 |
| R-007 | When insertion is unavailable, the transcript shall be offered to history and kept there when the store accepts it; when insertion is unavailable and the store accepted it, the user shall be told it was saved to history — not that it was copied — and Echo shall not fall back to the clipboard. When the store does not accept it, R-010 governs and no saved claim is made. | DEC-068 | F-002; UC-002/003/013; T-002/003/004/007; MV-002 |
| R-008 | Dictation shall perform no automatic pasteboard interaction: it shall not write the pasteboard when inserting text, shall not fall back to the clipboard when insertion is unavailable, and shall not use a `Cmd+V` paste of stale clipboard contents as an insertion fallback. | INT-014 DEC-055, DEC-066 | F-001/002; UC-001/002/007; T-002/003/007/008; MV-001/002 |
| R-009 | Echo's dictation and history paths shall perform no automatic pasteboard write of any kind. The only Echo-initiated pasteboard write in the dictation/history feature is the explicit per-tile Copy action, which copies exactly that tile's stored text. The pre-existing standard AppKit Edit-menu responder actions (Copy, Cut, Paste, Select All, Undo, Redo) in Echo's own editable text fields are preserved (Paste: INT-003 `DEC-010`/`H1`; menu: R-011/INT-009 preservation; asserted by `EchoMainMenuTests`), are user-initiated only, and shall never be invoked programmatically by dictation, history, output or diagnostic code. | DEC-069, INT-014 DEC-067; INT-003 DEC-010 (Paste); INT-009 preservation (menu) | F-004; UC-007/014; T-005/006/007/009/010; MV-003 |
| R-010 | A transcript may only be reported to the user as saved to history after the store has committed it. If the store cannot accept it, Echo shall not claim it was saved and shall surface the failure in status and log. An existing unreadable history file shall never be overwritten, truncated, replaced or deleted; this no-overwrite guarantee is the disclosed SD-005/§4.1 safety constraint protecting the user's only copy of past text, not a new human instruction. | INT-018, DEC-060, DEC-068 (save/claim/failure); SD-005 constraint (no-overwrite) | F-008; UC-008/009/013; T-001/003/004/007; MV-006 |
| R-011 | The existing INT-009 main page, recording HUD and lifecycle shall be preserved: setup remains the default main-window page, recording stays in the nonactivating HUD, closing the window keeps Echo running, and neither tab exposes any Speak with Echo UI. The setup page keeps its existing Test control and placement (`DEC-037`); the Test's advisory, non-blocking behavior is R-012/`DEC-049`, so the two rows do not duplicate. The pre-existing standard Edit-menu responder actions are preserved by R-009. | INT-009 DEC-029..DEC-032, DEC-035..DEC-037, DEC-038..DEC-043; INT-010 DEC-034 | F-009; UC-010; T-009/010; MV-007 |
| R-012 | The INT-013 behaviors shall be preserved: advisory (non-blocking) Test, persisted last-successful connection receipt, and permission re-read on app activation. | DEC-049, DEC-050, DEC-051 | T-009; MV-007 |
| R-013 | Repository documentation shall describe the new history behavior and the removed clipboard fallbacks consistently in `README.md`, `docs/SETUP.md`, `AGENTS.md`, and the permission-troubleshooting doc where it prints removed status text. | INT-005 DEC-020, DEC-021, DEC-022 | T-010; §12 G9; MV-008 |
| R-014 | The transcription-history work shall be tracked by the existing GitHub issue #8 in the `v1.0.0` milestone; this run verifies and records that disposition and shall not create a second issue or mutate the existing one. | INS-009, DEC-070 | §2.4; §12 G0 |

### 2.2 Coverage disposition — INT-018 and overlapping INT-014

- INT-018: `DEC-059` → R-001/R-005; `DEC-060` → R-003/R-004; `DEC-061` → R-006; `DEC-062` → R-002; `DEC-068` →
  R-007/R-010; `DEC-069` → R-009; `DEC-070`/`INS-009` → R-014. The INT-018 statement ("so dictated text is never
  lost … only clipboard write") is realized by R-005/R-010/R-009. `H49`, `H50`, `H51` were read directly as evidence
  for those decisions; they are not separate requirements.
- INT-014 (`lifecycle: active`): this run implements its three decisions for dictation output and the history Copy
  action — `DEC-055` ("never silently overwrite") and `DEC-066` ("remove every automatic clipboard interaction") →
  R-008, `DEC-067` ("only clipboard write is an explicit Copy on a tile") → R-009. R-009 states that rule for Echo's
  dictation and history paths: no automatic pasteboard write, and the only Echo-initiated write in this feature is the
  explicit tile Copy. The pre-existing Services `speakSelection` pasteboard *read* is preserved and is not a write, so
  it is not an exception to R-009. The pre-existing standard Edit-menu responder actions are preserved user-initiated
  text editing (INT-003 `DEC-010`/`H1`, asserted by `EchoMainMenuTests`); they are not an Echo dictation/history write
  and are never invoked programmatically by this feature's code (§8 item 7). R-008/R-009 do not weaken INT-014; they are
  the same behavior. **INT-014 as a whole is not claimed complete by this
  run**: its lifecycle state, issue #4 disposition, release verification and any clipboard behavior outside dictation
  output are out of scope and remain untouched. No INT-014 record is left uncovered but unimplemented; the INT-014
  closure itself is preserved context, not this run's deliverable.
- INT-009 (`DEC-029..DEC-032`, `DEC-035..DEC-043`; `DEC-033`/`DEC-034` are INT-010's records): preserved via R-011.
  `DEC-037` is split explicitly: R-011 preserves the setup Test control's presence/placement as page UI, while the
  advisory, non-blocking Test behavior is preserved by R-012/`DEC-049`; the two traces do not duplicate.
  `DEC-061`'s later, specific "tab inside the main window" decision is reconciled with `DEC-029`/`DEC-030` (main page,
  two state-driven dictation views) and `DEC-036` (no third state-driven view) in §2.3.
  `DEC-031`/`DEC-032`/`DEC-042` (renders) are untouched historical direction; no new render is produced.
  `DEC-034` (no Speak UI) is enforced on both tabs. The standard Edit-menu responder actions in Echo's own setup text
  fields (`EchoMainMenu.swift:95-104`; `EchoMainMenuTests`) are part of that preserved behavior and are neither removed
  nor invoked programmatically (R-009/R-011).
- INT-013 (`DEC-049`/`DEC-050`/`DEC-051` preserved via R-012; `DEC-052`/`DEC-053`/`DEC-054` are the install-runbook,
  verification and release-candidate records untouched by this run and outside its scope): nothing in this intent
  changes the advisory Test, the receipt store or activation refresh.
- INT-010 `DEC-033`: the full release gating of Speak remains that intent's contract; only `DEC-034` (no UI) constrains
  this spec. The existing `speakSelection` Service handler's pasteboard *read* (the macOS-provided selection
  pasteboard, [AppDelegate.swift](<Sources/superwhisper/AppDelegate.swift#L116-L121>)) is a read of a Service argument,
  not an Echo-initiated clipboard write, and is preserved.
- INT-002/INT-005/INT-007/INT-008: INT-002 (distribution), INT-007/INT-008 (commit/install/message workflows) are
  historical preservation context only. INT-005's documentation decisions (`DEC-020`, `DEC-021`, `DEC-022`) do apply via R-013.
- **`H51`'s "get rid of int 15, 16,17, 9" — resolved before this draft; not re-escalated.** In the prior human session
  (before checkpoint `c1053c5`, `captured_through: seq-1482`) the ambiguity was put to the human as `ask_user_question`
  id `which_9`, "Which intent is `9`?", with options `INT-019`, `INT-009`, or both; the human selected exactly
  **`INT-019 — feedback triage workflow (Recommended)`**. That checkpoint deleted the INT-015/INT-016/INT-017/INT-019
  records; those four are absent from the current snapshot, while **INT-009 was retained** — it is still
  `lifecycle: active` and remains the authority for R-011 and §2.3. GitHub issue #9 is unrelated: it is the amber-ember
  palette issue, created 2026-10-31T00:13:59Z *after* the 2026-10-30 19:55 checkpoint by a different session, and was
  never the "9" in H51. Full provenance — question and selection, transcript path/sha256, record positions and a
  reproduce command — is in
  [prior-session-h51-resolution.md](<docs/evidence/INT-018/spec/prior-session-h51-resolution.md>); this draft relies on
  that evidence, makes no `.hai` mutation and no issue mutation. The artifact's (`seq`-column) positions are decompressed
  line 1478 = record `seq 1476` (the H51 user message), line 1481 = record `seq 1479` (the `ask_user_question` result
  carrying the `INT-019` selection), and line 1484 = record `seq 1482` (the assistant acknowledgement that bounds
  `captured_through`); re-deriving those rows at drafting from the cited transcript reproduced 1476/1479/1482 exactly,
  and the reproduce command's `sed -n '1481p'` prints the exact selection. r2's SR2-011 reported the H51 row as
  `seq 1477`; the artifact's table records `1476`, which the transcript confirms, so this draft cites 1476/1479 and
  does not rely on the reported 1477. No evidence file is edited by this draft. The decision numbers omitted between
  `DEC-062` and `DEC-066` likewise do not exist in the snapshot; this bullet names the absent records only to say they
  are **not traces**, and the build loop must not recreate or invent them.

### 2.3 Reconciliation of the history tab with INT-009's main-page records

This is a wording/date hierarchy resolution, not a human-authority conflict, and therefore not an escalation:

- `DEC-061` (later, specific: "Show the history as a tab inside the main window") adds a **user-navigated tab** to the
  existing window. It does not add a **state-driven page**: `DEC-029` (state drives what the page shows) still holds,
  and `DEC-030`'s two state-driven dictation views — setup, and the recording view that appears while audio is recorded
  — are unchanged; the History tab is user-navigated content inside the one window, not a third state-driven view.
  `DEC-035` still puts recording in the HUD, so the main window keeps exactly the setup surface plus this tab strip.
  There is no recording tab, no idle tab, no third app view, and the window's content is never swapped by a dictation
  phase.
- `DEC-036` ("main page stays the setup view; no separate idle/ready view") is honored: Setup is the default tab on
  every launch, remains fully present while History is selected, and a completed setup never auto-switches tabs.
- The prior INT-009 contract's (`spec.md`, commit `474f48d`, 2026-10-30 00:02; its file header still reads
  `AWAITING_INDEPENDENT_REVIEW; not spec-approved`) R-002 wording ("no third idle/ready/history view") predates
  `H49`–`H51` and the checkpoint `c1053c5` that recorded them (2026-10-30 19:55). By date and specificity `DEC-061`
  governs the tab, while the no-third-state-view rule it was written to protect remains in force (R-006). The build
  loop must not use this resolution to add any other tab, page or main-window recording surface.
- `DEC-034` still binds the new surface: the History page and the tab strip expose no Speak with Echo control, no
  Services-settings affordance and no speech callback (R-011, T-005).
- The pre-existing standard Edit-menu responder actions in Echo's setup text fields (`EchoMainMenu.swift:95-104`, asserted
  by `EchoMainMenuTests`) are INT-003 `DEC-010`/`H1` behavior ("the OpenAI API key field accepts a pasted key") and are
  preserved unchanged. They are user-initiated only; no dictation, history, output or diagnostic code path invokes them
  (R-009, §8 item 7, G9).

### 2.4 Issue disposition for R-014

`gh issue list` and `gh issue view 8` were read: issue **#8** `OPEN` — "feat: transcription history with per-tile copy
buttons", label `enhancement`, milestone `v1.0.0` (milestone number 1, description "First public release under a new,
trademark-safe product and repository name…"). Its body already states the desired behavior (1000-entry FIFO,
newest-first tiles in a tab, always-on saving, Clear, per-tile Copy as the only clipboard write, no other clipboard
interaction). That satisfies INS-009 and DEC-070; this run verifies and cites it in build evidence, creates no new
issue, changes no issue state, and does not close it.

## 3. Architecture and component boundaries

### 3.1 Baseline and smallest patch surface

Observed baseline (read from the worktree, not a claim that the feature exists):

- [DictationController.swift](<Sources/superwhisper/DictationController.swift>): `TextPaster` owns the pasteboard copy,
  Unicode typing, `Cmd+V` and clipboard-only fallbacks and reports `OutputMethod` + `copiedToClipboard`; the
  `DictationController` actor owns the record → transcribe → output pipeline and publishes `DictationUpdate` with a
  typed `DictationOutcome`.
- [AppState.swift](<Sources/superwhisper/AppState.swift>)/[AppStore.swift](<Sources/superwhisper/AppStore.swift>):
  typed events/effects, pure reducer, derived display strings; `advancedIsExpanded` is the precedent for transient
  UI selection living in `AppState`.
- [MainPageRuntime.swift](<Sources/superwhisper/MainPageRuntime.swift>): production effect runner and the single
  composition point for injected I/O (`MainPageDependencies`), including the output diagnostic.
- [EchoWindowController.swift](<Sources/superwhisper/UI/EchoWindowController.swift>): one scrollable setup document,
  stable `identifier` + accessibility-label conventions, selector-based callbacks, render never performs I/O.
- [ProviderConnection.swift](<Sources/superwhisper/ProviderConnection.swift#L251-L306>) and
  [Transcriber.swift](<Sources/superwhisper/Transcriber.swift#L249-L260>) show the repository's *actual* persistence
  pattern, which the history store reuses only in part: JSON next to `config.json`, `JSONEncoder`/`JSONDecoder`
  (`iso8601` dates in the receipt, default strategy in config), `encoded.write(to:options: .atomic)`, and no schema
  version field (`PersistedConnectionReceipt` and `PersistedConfig` have none). `ConnectionReceiptStore.load` returns
  an optional — `nil` for missing, mismatched, undecodable or unreadable content — not a typed load failure, and
  `save` returns `Bool`. The history store adds a `version: 1` document and a typed `.unreadableExistingFile` failure;
  **both are new `SD-001` choices, not an existing convention.**
- Tests: [TestPaths.swift](<Tests/EchoTests/TestPaths.swift>) run-owned roots, [OfflineTestCase](<Tests/EchoTests/TestPaths.swift#L54-L59>),
  `FeedbackRuntime`, `MainPageFixture`, `ReviewNativeFixture` for injected boundaries; no test may touch real
  microphone/TCC/clipboard/login/provider state.

Intended patch surface (six existing files, two new files, tests, docs):

1. New `Sources/superwhisper/TranscriptionHistory.swift` — entry/document model, `HistoryStoreFailure`,
   `HistoryStoreCondition`, `TranscriptionHistorySnapshot`, `HistoryProjection`, `TranscriptionHistoryStore` actor,
   default/alongside URLs, and the history status-text helpers.
2. New `Sources/superwhisper/UI/HistoryPageView.swift` — the history tab content as a plain `NSView`/`NSScrollView`
   with a pure `render(_ projection:)`, tile rebuild-on-change, empty/unreadable states, Clear and count controls.
   Reuses the tree's existing `inset`/label/stack conventions rather than a view framework.
3. `Sources/superwhisper/DictationController.swift` — replace `TextPaster`'s clipboard contract with the typed
   inserted/not-inserted result, delete the copy and `Cmd+V` dependencies, add `DictationDependencies.recordSeam(historyStore:)`
   plus a **required** `historyStore` parameter on `.live(transcribe:historyStore:)` and on the
   `DictationController(transcribe:historyStore:…)` convenience init (no default/no-op), and carry the typed history
   outcome in `DictationOutcome.output`.
4. `Sources/superwhisper/AppState.swift` + `AppStore.swift` — add `MainTab`, history events and effects, the typed
   insertion/history status derivation, and the reducer's append/dedupe/clear/copy transitions. `HistoryProjection`
   itself lives in `TranscriptionHistory.swift`; `AppState` owns the `history: HistoryProjection` property and the
   reducer owns its transitions (SR2-009).
5. `Sources/superwhisper/MainPageRuntime.swift` — compose the single store and the pasteboard sink, load history at
   start, apply the clear/copy effects, construct the production controller through the store-backed seam
   (`makeController` → `DictationController(transcribe:historyStore:…)`), and replace the clipboard-verifying output
   diagnostic with a pure report builder.
6. `Sources/superwhisper/UI/EchoWindowController.swift` + `AppDelegate.swift` — add the two-segment tab selector and
   the History page, wire typed callbacks (`onMainTabChanged`, `onHistoryCopy`, `onHistoryClear`) through
   `EchoAppDelegate` to the runtime, and keep render I/O-free and the existing setup identifiers intact.
   `Sources/superwhisper/UI/EchoMainMenu.swift` is **not** edited; its standard responder actions are preserved (R-009).
7. Tests under `Tests/EchoTests` and narrow documentation edits (`README.md`, `docs/SETUP.md`, `AGENTS.md`,
   `docs/troubleshooting-permissions.md`; `devlogs.md` at build-loop close).

No generalized persistence framework, repository protocol, view model, generic list controller or new dependency.
`TranscriptionHistoryStore` is one actor with three async methods; `HistoryPageView` is one view type.

### 3.2 Component boundaries

| Component | Owns | Must not own / must not do |
|---|---|---|
| `TranscriptionHistoryStore` (actor) | The document file, schema version, in-memory ordered entries, cap enforcement, load validation, atomic writes, clear | UI, clipboard, status text, logging of transcript text, pasteboard access |
| `DictationController` actor | Record/transcribe pipeline, trimmed text, calling the record seam **before** insertion, typed output outcome | Rendering, tab state, direct file access, clipboard access |
| `TextPaster` (same file) | PostEvent preflight, Unicode typing attempt, typed result | Pasteboard copy, `Cmd+V`, clipboard fallback, status strings |
| `AppStore`/`AppReducer` | Tab selection, history projection, typed status derivation, effect emission | File I/O, pasteboard I/O, sleeping, string parsing |
| `MainPageRuntime` | Effect execution, store/sink composition, controller composition through the store-backed seam, load at start, output-diagnostic report construction | Business rules already in the reducer, render-time I/O |
| `EchoWindowController` + `HistoryPageView` | Tab strip, tiles, count, Clear, empty/unreadable banners, callback dispatch, accessibility identifiers/labels | Any I/O during `render`, clipboard writes, direct store access, Speak UI |
| `EchoAppDelegate` | Wiring typed window callbacks to runtime events/effects | Duplicated state, clipboard writes |

Composition: `MainPageDependencies` gains `historyStore: TranscriptionHistoryStore` and
`copyTextToPasteboard: (String) -> Bool`. `.live()` constructs exactly one store at
`TranscriptionHistoryStore.defaultFileURL` and the sink over `NSPasteboard.general`; that same store instance is stored in
`MainPageDependencies.historyStore` and captured by the `.live()`-constructed `makeController` closure, which calls
`DictationController(transcribe:historyStore: store, …)`. Production controller composition is fixed (SR2-006):
`DictationDependencies.recordSeam(historyStore:)`
is the single implementation of the save closure —
`{ text, date in await historyStore.append(text: text, recordedAt: date) }` — and both
`DictationDependencies.live(transcribe:historyStore:)` and the `DictationController(transcribe:historyStore:…)`
convenience init **require** the store; `recordTranscript` is non-optional with no default and no no-op. `.live()`'s
`makeController` closure therefore calls the store-backed convenience init, not the pre-change store-less
`DictationController(transcribe:…)` path (`DictationController.swift:331`), so a builder cannot compose a production
controller that silently skips history saving without a compile error. Tests construct the same types with run-owned URLs
and spy sinks; no production code path falls back to a live dependency or a no-op seam when one was injected, and T-006
asserts that `recordSeam` persists through a real store.

The pre-existing `EchoMainMenu` standard Edit-menu responder actions are outside this feature's composition and are
preserved unchanged (R-009, T-009).

## 4. Data model, I/O contracts, validation and state ownership

All shapes below are engineering choices (`SD-001`..`SD-016`), written so implementation is literal. Names may change
locally only if the observable contracts, identifiers and traces stay true.

### 4.1 Persisted store

- File: `~/Library/Application Support/Echo/transcription-history.json`
  (`TranscriptionHistoryStore.defaultFileURL`), i.e. next to `config.json` and the existing `connection-receipt.json`.
  Derived/test paths use `TranscriptionHistoryStore.url(alongside: configURL)`, mirroring
  `ConnectionReceiptStore.url(alongside:)`. Nothing else is persisted for this feature, and no existing file is
  migrated.
- Version 1 document, newest-first:

```json
{
  "version": 1,
  "entries": [
    { "id": "0F2A6C1E-…-UUID", "recorded_at": 782345678.123456, "text": "full trimmed transcript" }
  ]
}
```

- Coding keys: `id` (`UUID`), `recorded_at` (`Date` as a JSON number using the default `JSONEncoder` date strategy, so
  sub-second order survives round-trip), `text` (`String`). `Codable` ignores unknown additive keys; an unknown
  `version` is a load failure, not a migration. No encryption, no per-entry metadata beyond id/time/text, no byte cap.
- Entry text is exactly the trimmed transcript that Echo inserted or reported; no truncation, no case/whitespace
  rewriting, no markdown, no newline stripping inside the text.
- A newly appended entry is placed first. `append` keeps at most the store's cap (production 1000, `DEC-059`), dropping
  the oldest entry by recorded time (FIFO, `DEC-062`) and logging the dropped id.
- `load` re-sorts defensively by `(recorded_at descending, original document index ascending)` so equal timestamps keep
  document order and a hand-edited file cannot present an inverted list; it then caps to the newest `cap` entries
  **in memory only** (load never writes).
- Validation at the boundary: version `1`; valid JSON of the declared shape; non-empty `text` after trimming
  (whitespace-only entries are dropped and counted in the load log); duplicate ids keep the first occurrence and are
  counted; `recorded_at` must be finite. Any decode/read failure, non-file path, permission denial or unknown version
  yields `.unreadableExistingFile`.
- Atomicity/durability: each `append`/`clearAll` writes the whole document via `Data.write(options: .atomic)`
  (temporary file + rename) after creating the parent directory; no partial documents are observable. There is no
  batching, debounce, journal, backup file or explicit `fsync`. "Durable" here means the rename completed before the
  call returned; it is not a power-loss guarantee, and the writer must not describe it as one.
- Corruption policy (fail closed): an existing unreadable/unknown-version file is never rewritten, truncated,
  replaced or deleted. `load` reports `.unreadable` with no entries; `append`/`clearAll` fail with
  `.unreadableExistingFile`; the UI disables Clear, shows the resolved store path from `snapshot.fileURL.path` (never a
  hard-coded default, so a run-owned test profile shows its own path) and says to move it aside; recovery is a manual
  rename, documented next to the existing corrupt-`config.json` recovery. A failed directory create or rename yields
  `.writeFailed`; in-memory entries are unchanged and the failure is surfaced (`R-010`).

### 4.2 I/O contracts

| Operation | Input | Output | Failure / side effects |
|---|---|---|---|
| `store.load()` | — | `TranscriptionHistorySnapshot { entries: [Entry], cap: Int, condition: .readable/.unreadable, fileURL: URL }` | Never throws or crashes. `fileURL` is the injected store's configured URL, set on every path including `.unreadable`, so the UI can show the real (run-owned in tests) path without store access. First access to a never-touched store performs the same validation, so no append/clear can bypass it. Read-only: no file creation, no rewrite. Logs `history_load condition=… count=… cap=… dropped=… duplicates=…` |
| `store.append(text:recordedAt:)` | Non-empty trimmed text, timestamp from `DictationDependencies.now` | `Result<TranscriptionHistoryEntry, HistoryStoreFailure>` (the stored entry, id assigned by the store) | Fails `.unreadableExistingFile` (preserve file) or `.writeFailed`; in-memory list unchanged on failure. On success: new entry first, cap enforced, whole document atomically rewritten, log `history_saved id=… chars=… total=…` |
| `store.clearAll()` | — | `Result<Void, HistoryStoreFailure>` | On a readable/absent store writes `{version:1,entries:[]}` atomically (creating the file when absent) and empties memory; on empty history it is a successful no-op that still leaves the empty document; on unreadable store fails without writing. Logs `history_cleared removed=…` |
| `recordTranscript(text, date)` (dictation seam, implemented by `DictationDependencies.recordSeam(historyStore:)`) | The trimmed transcript + clock date | Same result as `store.append` | Awaited by the controller **before** insertion is attempted, only for a live, non-cancelled, non-retired session that reaches the output stage (R-003); its result is carried in the terminal update (`R-010`) |
| `insertAtCursor(text, dependencies:)` | Text, `canPostEvents`, `type`, `context` | `TextPaster.OutputResult` (`.inserted` / `.notInserted(reason)` with reason `post_event_access_missing` or `typing_failed`) | Never reads or writes the pasteboard; never sends `Cmd+V`; logs `text_output method=… reason=… post=…` |
| `copyTextToPasteboard(text)` (history Copy sink) | The selected tile's `entry.text` | `Bool` write result | The only Echo-initiated pasteboard write in the dictation/history feature. Called only from the explicit Copy effect; completion event carries success/failure for status. R-009 |
| AppKit Edit-menu responder actions (`EchoMainMenu`: Copy/Cut/Paste/Select All/Undo/Redo) | The user invoking a standard menu command while one of Echo's own text fields is first responder | Normal responder-chain text editing (the system writes the pasteboard for Copy/Cut when invoked) | Pre-existing behavior preserved unchanged. User-initiated only; never invoked programmatically by dictation, history, output or diagnostic code (R-009, G9). Not part of Echo's dictation/history clipboard rule; outside this feature's I/O composition |
| Output diagnostic | Token, frontmost bundle id, permission snapshot, an injected `TextPaster.OutputResult` | `OutputTestReport` (existing shape: diagnostics text + method string) | Pure builder for tests; live composition types the token through `insertAtCursor` and reads **no** pasteboard. No automatic run; explicit user action only |

### 4.3 State ownership — persisted vs transient

- Persisted: only the version-1 document in §4.1. No selected tab, no copy/clear status, no in-flight state.
- `AppState` (transient, reducer-owned): `selectedMainTab: MainTab` (`.setup` default, reset on every launch, never
  changed by dictation); `history: HistoryProjection { entries, cap, condition, fileURL, statusText }`; the existing
  `dictation` projection, whose terminal outcome now carries the typed insertion + history result. The reducer copies
  `fileURL` from the `.historyLoaded` snapshot, which F-006 guarantees precedes the first render, so the unreadable
  banner always names the store that produced the snapshot; the pre-load default is never rendered in an unreadable
  state.
- `DictationController`/actor: existing phase/session/sequence/elapsed/level state plus the in-flight trimmed text and
  the entry returned by the store; no second history copy, no retry queue.
- `TranscriptionHistoryStore` actor: authoritative ordered entries, cap and condition after first access; serializes
  append/clear. Each mutation is one actor method with no suspension point between read, mutate and write, so append
  and Clear cannot interleave and commit order equals completion order. No `flock`/cross-process coordination
  (`ASM-L1`).
- Rendering state: `EchoWindowController` keeps only presentation bookkeeping (`isRendering`, last rendered tab and the
  history entry-id signature used to avoid rebuilding tiles) — no domain state, no I/O.
- History status text (`statusText`) persists until the next history action (load, copy, clear) or launch; switching
  tabs does not clear it. There are no timers and no auto-clear. When `condition == .unreadable`, the count is hidden
  and Clear is disabled.

### 4.4 What is recorded, and when

Recorded exactly once per **live** dictation that reaches the output stage, before insertion is attempted (R-003). A
session that was cancelled, or a controller that was retired, before the output stage never records:

1. transcription succeeds; the transcript is trimmed (existing behavior);
2. if the trimmed text is empty → no entry (`emptyTranscript` path unchanged);
3. otherwise call `recordTranscript(trimmed, dependencies.now())` and await it; a failed store result does not abort
   the pipeline (`R-010`);
4. then attempt insertion and publish one terminal `DictationUpdate` carrying insertion result + history result; the
   status derives from both values (SD-008), including the combined failure case in UC-013.

Never recorded: recorder-start failure, short hold, missing audio, empty transcript, transcription failure, a session
that was shut down or cancelled before the output stage, and a transcript that returns after retirement (the existing
guard returns before the output stage; such text is not user-visible and must not appear in history — this is the R-003
scope, not an exception to it). No deduplication: identical dictations are
distinct entries. There is no history toggle, pause, delete-one or retention UI.

### 4.5 Validation and privacy rules

- Trim before storing; refuse empty text at the seam (a defensive `guard` in the store, not a thrown error), and never
  store a partial write.
- History ids are unique; the reducer ignores an outcome whose entry id is already present (idempotent event replay).
- Transcript text must never be written to `EchoLogger`, diagnostics text, the output-test report, status strings, or
  alerts. Log ids, character counts, entry counts, method/reason vocabulary and the history file path only. The
  existing log line shape (`text_output …`) is preserved but drops the clipboard field.
- No status-string parsing anywhere: UI/HUD/status derive from typed enums and the reducer's projection.

## 5. User/system flows

- **F-001 — Dictation with working insertion (R-003/R-008/R-001/R-002).** Right-Option down starts a live session →
  recorder starts → HUD → release → transcribe → trim non-empty → store append committed → `insertAtCursor` types the
  text (`.inserted`) → terminal update → status "inserted at the cursor"; the new tile is first in History; the
  pasteboard is untouched. If the append fails, the pipeline still attempts insertion and F-008 applies. A session that
  is cancelled or retired before the output stage records nothing (R-003, §4.4).
- **F-002 — Insertion unavailable (R-007/R-008/R-010).** Same pipeline through the committed append, then
  `canPostEvents == false` → `.notInserted(post_event_access_missing)` (or typing fails →
  `.notInserted(typing_failed)`). No pasteboard write, no `Cmd+V`, no clipboard fallback. Status tells the user the
  transcript was saved to history and (for the permission reason) that Accessibility/PostEvent is needed to insert;
  the tile is present and copyable. If the store also fails, nothing is stored: F-008/UC-013 govern and the status
  never claims the text was saved.
- **F-003 — Browse the History tab (R-006/R-001/R-002/R-009).** User selects the History segment → the page renders
  the snapshot newest-first with per-tile timestamp + full text + Copy; Setup remains intact and one click away, and
  no I/O occurs during rendering. A dictation completing while History is open adds a tile without switching tabs,
  activating the window, or changing focus.
- **F-004 — Copy a tile (R-009).** Click Copy on tile A → event → effect → exactly one pasteboard write containing
  tile A's full stored text → completion status ("Copied to clipboard" / "Couldn't copy — clipboard write failed"). No
  other tile, render, dictation, output-diagnostic or Echo feature code writes the pasteboard; the preserved standard
  Edit-menu actions remain user-initiated only and no feature code invokes them.
- **F-005 — Clear history (R-004/R-005/R-010).** Click Clear (enabled only for a readable, non-empty history) → effect
  awaits `clearAll` → empty versioned document, empty state, "History cleared"; a second click is an idempotent
  no-op/failure-free path. A transcription that completes after the clear is saved afterwards (always-on) and appears
  as the newest tile. Unreadable store → Clear disabled, banner explains, no overwrite.
- **F-006 — Launch/load (R-005/R-006/R-010).** `runtime.start()` awaits `store.load()` and dispatches
  `.historyLoaded` before the first render **and** before the first `refresh()`/monitor creation, so no dictation can
  race an unloaded store → snapshot (including `fileURL`) into `AppState.history` → Setup tab by default; History tab
  shows entries, the empty state, or an unreadable banner naming `state.history.fileURL.path`; loading never rewrites
  the file and never touches the pasteboard.
- **F-007 — Cap and order (R-001/R-002).** While a 1000-entry history exists, the next transcription appends at the
  front and the oldest entry drops; kept entries retain full text; the count label reflects the total; relaunch reloads
  the same order.
- **F-008 — Store failure during dictation (R-010).** Append fails (unreadable file / read-only directory) → terminal
  update carries `.failed` → status does not claim the text was saved, names the failure, logs it; insertion is still
  attempted with no clipboard interaction; the history page keeps its previous entries; an unreadable discovery flips
  the projection to `.unreadable`. **Combined case:** if insertion is also unavailable (PostEvent missing or typing
  failed), the update carries both `.notInserted(<reason>)` and `.failed(<failure>)`, and the status states both facts —
  insertion did not happen and why, and the transcript could not be saved — with no "saved to history" and no "copied"
  wording (UC-013, SD-008).
- **F-009 — Preservation (R-011/R-012).** Setup is still the default page with its cards, readiness banner, advisory
  Test, login row and Advanced diagnostics; recording still uses the nonactivating HUD; close still keeps Echo
  running; Dock reopen still shows the same window; permission re-read on activation, connection receipt restore and
  login policy are unchanged; neither tab contains Speak/Services UI.
- **F-010 — Output diagnostic (R-008, realization SD-013).** Explicit "Run Output Test" waits, types the token through
  the no-clipboard path, then reports the typed method, permissions and guidance to check the target app visually. It
  reads no pasteboard, writes no pasteboard, and is never run by tests.

## 6. Interface sketch

Non-normative names; they define the compatibility boundary the implementation and tests must share.

```swift
// Sources/superwhisper/TranscriptionHistory.swift
struct TranscriptionHistoryEntry: Codable, Equatable, Sendable, Identifiable {
    let id: UUID
    let recordedAt: Date   // CodingKey "recorded_at"
    let text: String
}
enum HistoryStoreFailure: Error, Equatable, Sendable { case unreadableExistingFile, writeFailed }
enum HistoryStoreCondition: Equatable, Sendable { case readable, unreadable }
struct TranscriptionHistorySnapshot: Equatable, Sendable {
    let entries: [TranscriptionHistoryEntry]
    let cap: Int
    let condition: HistoryStoreCondition
    let fileURL: URL          // configured store URL; set on every path, including .unreadable
}
struct HistoryProjection: Equatable, Sendable {
    var entries: [TranscriptionHistoryEntry] = []
    var cap: Int = TranscriptionHistoryStore.defaultCap
    var condition: HistoryStoreCondition = .readable
    var fileURL: URL = TranscriptionHistoryStore.defaultFileURL   // replaced by .historyLoaded before first render
    var statusText: String?
}
actor TranscriptionHistoryStore {
    static let defaultCap = 1000
    static var defaultFileURL: URL { … }                    // Application Support/Echo/transcription-history.json
    static func url(alongside configURL: URL) -> URL
    init(fileURL: URL, cap: Int = Self.defaultCap)
    func load() -> TranscriptionHistorySnapshot
    func append(text: String, recordedAt: Date) -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>
    func clearAll() -> Result<Void, HistoryStoreFailure>
}

// Sources/superwhisper/DictationController.swift
enum TextInsertionFailure: String, Equatable, Sendable {
    case postEventAccessMissing = "post_event_access_missing"
    case typingFailed = "typing_failed"
}
extension TextPaster {
    enum OutputResult: Equatable, Sendable {
        case inserted
        case notInserted(TextInsertionFailure)
        var logValue: String { … }   // "inserted" / "insertion_unavailable:<reason>"
    }
    struct Dependencies { let canPostEvents: () -> Bool; let type: (String) -> Bool; let context: () -> String }
    static func insertAtCursor(_ text: String) -> OutputResult
    static func insertAtCursor(_ text: String, dependencies: Dependencies) -> OutputResult
}
enum HistoryRecordOutcome: Equatable, Sendable {
    case saved(TranscriptionHistoryEntry)
    case failed(HistoryStoreFailure)
}
enum DictationOutcome: Equatable, Sendable {
    …
    case output(insertion: TextPaster.OutputResult, history: HistoryRecordOutcome)
}
struct DictationDependencies {
    …
    let recordTranscript: @Sendable (String, Date) async -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>

    /// The single production save-closure implementation; no no-op default exists.
    static func recordSeam(historyStore: TranscriptionHistoryStore)
        -> @Sendable (String, Date) async -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>

    /// Production factory: the store is REQUIRED (no default, no store-less overload used by production).
    static func live(transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,
                     historyStore: TranscriptionHistoryStore) -> DictationDependencies
}
// Production convenience init used by MainPageRuntime.live()'s makeController:
// DictationController(transcribe: URL → Result<String, TranscriptionError>,
//                     historyStore: TranscriptionHistoryStore, …)
// `historyStore` is required there too; it cannot be omitted or defaulted.

// Sources/superwhisper/AppState.swift / AppStore.swift
enum MainTab: String, Equatable, Sendable { case setup, history }
enum AppEvent { …
    case mainTabChanged(MainTab)
    case historyLoaded(TranscriptionHistorySnapshot)
    case historyClearRequested
    case historyCleared(Result<Void, HistoryStoreFailure>)
    case historyCopyRequested(TranscriptionHistoryEntry)
    case historyCopyCompleted(TranscriptionHistoryEntry, Bool)
}
enum AppEffect { …
    case clearHistory
    case copyHistoryText(String)
}

// Sources/superwhisper/MainPageRuntime.swift
struct MainPageDependencies { …
    let historyStore: TranscriptionHistoryStore
    let copyTextToPasteboard: (String) -> Bool
}
// internal, directly testable:
enum OutputTestReportBuilder {
    static func make(token: String, frontmost: String, permissions: MainPagePermissions,
                     result: TextPaster.OutputResult) -> OutputTestReport
}

// Sources/superwhisper/UI/EchoWindowController.swift
final class EchoWindowController {
    var onMainTabChanged: ((MainTab) -> Void)?
    var onHistoryCopy: ((TranscriptionHistoryEntry) -> Void)?
    var onHistoryClear: (() -> Void)?
    // render(_ state:) additionally renders the tab strip and historyPage.render(state.history); no I/O.
}
```

## 7. Assumptions and agent decision log

### 7.1 Assumptions

| ID / source | Soft dependency and consequence if false |
|---|---|
| `ASM-009` (state, `agent_derived`, `INT-014`/`INT-018`) | Removing all automatic clipboard writes is safe because history retains the text for manual recovery. `R-010` is traced to `DEC-060`/`DEC-068`, **not** to this assumption. ASM-009 is a disclosed soft dependency: its stated consequence — if persistence fails (disk error, corrupt store, cleared history), the transcript is not recoverable through the app — motivates the status/log failure rule but does not source it, and no `ASM-*` is upgraded to a requirement. The never-overwrite clause of R-010 is the SD-005/§4.1 design constraint, disclosed in R-010 itself. A store design that hid failures would break this dependency and R-010. |
| `ASM-L1` (spec-local, not a `.hai` record) | At most one Echo process writes the history file at a time, so an in-process actor (no `flock`) is sufficient. If Echo can run concurrently (two bundles sharing `~/Library/Application Support/Echo`), interleaved whole-document writes could lose an entry; a shared file lock would then be required. This is a disclosure, not a human decision. |
| `ASM-L2` (spec-local, not a `.hai` record) | A whole-document rewrite per dictation is acceptable at the 1000-entry cap: with short dictations the file is ≲ a few hundred KB; a long-session corpus of very long transcripts could make each append rewrite tens of MB. If that becomes slow, an append-only format/compaction is a reversible follow-up, not part of this contract. |

`RES-014` (unconditional copy-before-insert, clipboard-dependent status and output test), `RES-015` (clipboard
snapshot/restore is not reliably implementable, so removal is preferred) and `RES-018` (no transcript persistence today;
a tab plus a capped FIFO store is the shape) are factual context supporting the design. They are not authority and no
requirement is traced to them. `ACT-*` records play no role here. The open question about short Speak selections is
untouched and irrelevant.

### 7.2 Reversible engineering decisions (agent-owned)

| ID | Choice, rationale, consequence if revised and affected IDs |
|---|---|
| SD-001 | Versioned JSON document `transcription-history.json` next to `config.json`, keys `version`/`entries`/`id`/`recorded_at`/`text`, default `JSONEncoder` dates for sub-second precision. The reused part is only the repository's location/atomic-write style — `ConnectionReceiptStore`/`PersistedConfig` are JSON next to `config.json` with `Data.write(options: .atomic)`, but neither has a version field and `ConnectionReceiptStore.load` returns an optional rather than a typed failure. **Schema `version: 1` and the typed `.unreadableExistingFile` failure are new SD-001 choices, not an existing convention.** If the path/format is revised, only the store and T-001 change; the R-001/R-005/R-010 contracts and the UI stay the same. Affects R-001/R-005, T-001. |
| SD-002 | Append inserts at the front; cap enforcement drops the oldest by recorded time and logs the drop; load defensively sorts by `(recorded_at desc, document order)` and caps in memory only. Makes `DEC-062` deterministic even after hand edits and keeps load read-only. Affects R-002, UC-004/011. |
| SD-003 | Whole-document atomic write (`Data.write(.atomic)`) per mutation, awaited before the outcome is published; no batching/journal/`fsync`; "durable" is defined as rename-before-return. Simplest correct persistence with the repo's existing helper pattern. If revised to an append-only/journal format, the same observable save-before-claim contract must hold; T-001's document-shape assertions would change, not R-005/R-010. Affects R-005/R-010. |
| SD-004 | One `actor` is the sole writer and serializes append/clear with no internal suspension points, so commit order equals completion order and Clear cannot interleave with an append. No `flock` (see ASM-L1). If a second writer becomes possible, serialization moves to a file lock and ASM-L1's disclosure stops applying; the observable ordering/commit rules do not change. Affects R-003/R-004, UC-006/008. |
| SD-005 | Absent file = empty readable history; unreadable/unknown-version = fail closed: never overwrite, truncate, replace or delete, disable Clear, surface the path, require manual move-aside. Matches the repository's corrupt-`config.json` policy and protects the user's only copy of past text. **R-010 records this as its explicit SD-005/§4.1 safety constraint**, not as a human-record instruction. If fail-closed is ever relaxed (auto-quarantine/reset), the no-data-destruction guarantee is lost and the change deserves explicit human sign-off rather than a silent SD revision. Affects R-010, UC-008/009. |
| SD-006 | Record only successful, non-empty, trimmed transcripts from **live** sessions that reach the output stage (not cancelled/retired before it); record **before** attempting insertion; timestamp from the injected clock; no dedupe. A transcript that returns after shutdown/cancellation/retirement never reaches the output stage and records nothing. Makes "always on" and "never lost" true without storing failures or doubling text on retries. Affects R-003/R-008/R-010, UC-001/002/012. |
| SD-007 | Remove `TextPaster`'s `copy`, `commandV` and `clipboardOnly` contract entirely; `OutputResult` becomes `.inserted` / `.notInserted(<reason>)` with reason `post_event_access_missing` or `typing_failed`; rename `pasteAtCursor` to `insertAtCursor`. A `Cmd+V` fallback after removing clipboard writes could only paste stale user clipboard text into the document, so it is removed rather than left dormant. Reintroducing any clipboard write/read fallback is not an SD revision: it contradicts R-008 and DEC-066 and would need a new human decision. Affects R-007/R-008, UC-001/002/003. |
| SD-008 | The terminal `DictationOutcome.output` carries both the typed insertion result and the typed history result, and `AppState` derives all status text from those values; no status-string parsing. Exact wording is an example; the required content is fixed per combination: **inserted + saved** → insertion is reported; **inserted + failed** → insertion is reported and the history save failure is named, never "saved"; **not-inserted + saved** → the insertion failure and its reason and "saved to history", never "copied"/clipboard; **not-inserted + failed** → the insertion failure and its reason and that the transcript could not be saved, never "saved to history" and never "copied", plus guidance to check the history file path/log. Affects R-007/R-010, UC-002/003/013. |
| SD-009 | Clear is immediate and destructive, with no confirmation dialog or undo: one explicit, clearly labeled control, disabled when empty/unreadable; success writes an empty versioned document; a transcription finishing after Clear is saved afterwards. The human asked for "a Clear button to clear everything"; a modal would be extra UI and is hard to verify offline. A later confirmation/undo can be added without changing the store contract; Clear stays the only delete path. Affects R-004, UC-006. |
| SD-010 | The tab strip is a two-segment `NSSegmentedControl` (`main-tab-selector`, "Setup"/"History") inside the existing window; `selectedMainTab` is transient `AppState` state with a `.mainTabChanged` event; default `.setup` every launch; dictation never changes it, activates the window or moves focus. The content view keeps the legacy `setup-page` identifier and `setup-scroll`/`setup-column`/card identifiers so INT-009 assertions stay literally valid; `history-page` is additive. Affects R-006/R-011, UC-010. |
| SD-011 | `HistoryPageView` renders newest-first tiles with a localized timestamp, the full wrapped non-selectable text, and a Copy button (`history-tile-<id>`, `history-time-<id>`, `history-text-<id>`, `history-copy-<id>`); the page header holds the count (`history-count`), Clear (`history-clear`) and status (`history-status`); empty and unreadable states have dedicated labels, and the unreadable label includes `projection.fileURL.path`. Every new control and label gets an `identifier` plus `setAccessibilityLabel` through the existing `identify` convention. Full text is shown rather than clamped so "Copy what you see" holds; tiles rebuild only when the entry-id list changes. If a clamped preview is later preferred, storage/copy stay full-text; only the label's line limit changes. Affects R-001/R-009, UC-005/007. |
| SD-012 | Copy is event → effect → injected `copyTextToPasteboard` → completion event; the window never writes the pasteboard itself and render performs no I/O. Keeps the reducer testable and gives the failure status an honest source. Affects R-009, UC-007. |
| SD-013 | Replace the live output diagnostic's pasteboard read with a pure `OutputTestReportBuilder` over an injected typed result; the report keeps its existing `diagnosticsText`/`method` shape and tells the user to check the target app visually. Insertion cannot be self-verified without a clipboard or accessibility read, and DEC-066/DEC-069 forbid clipboard interaction. The diagnostic is explicit-only and its result is not a pass/fail gate; a future non-clipboard verification method can replace the builder without touching dictation. Affects R-008, F-010, T-008. |
| SD-014 | Never log transcript text; log ids, character counts, totals, reasons and the history file path. Preserves the existing log's privacy posture while adding observability for cap/save/clear/copy. Affects R-010/R-013, MV-009. |
| SD-015 | Existing tests whose premise the human decisions invalidate are rewritten **in place under their existing method names** in the same suites with equal-or-stronger assertions (ledger in §10.2); **no baseline method is renamed, deleted, skipped, disabled or moved**, so all 269 baseline discovered names remain present, and genuinely new coverage is added only as new methods/new suites. The only legitimate reasons to change an existing assertion are the three ledgered classes in §10.2 — superseded premise, mechanical `DictationOutcome` re-spelling, and status-vocabulary change; anything else is a regression. Affects all T-*, §12. |
| SD-016 | `MainPageDependencies` gains the concrete `historyStore` actor plus the pasteboard sink; tests inject a store over a run-owned URL and a spy sink. Production controller composition is fixed: `DictationDependencies.recordSeam(historyStore:)` is the single save-closure implementation; `.live(transcribe:historyStore:)` and `DictationController(transcribe:historyStore:…)` require the store, and `.live()`'s `makeController` passes the same instance to both the dependencies and the controller. There is no default, optional or no-op `recordTranscript`, so a production path cannot silently skip history. Concrete actor + injected URL (like `login: any LoginItemManaging`) is the smallest seam that lets tests exercise the real store; no protocol/fake layer is added. Affects T-001/T-006/T-007. |

These are implementation choices, not human preferences. A cheap local change may revise an SD with evidence while
keeping its ID and traces. Changing `R-*` behavior, adding a third state-driven page or another tab, exposing Speak UI,
reintroducing an
automatic clipboard write, weakening the cap/order/Clear rules, or claiming INT-014 completion is **not** an SD.

## 8. Escalations

**Unresolved human escalations: none.** Review r1's single `HUMAN_ESCALATION` (SR-001) is answered by recorded
prior-session human evidence, not by a new decision: §2.2 cites the exact `which_9` selection (`INT-019`) and the
[Lead evidence artifact](<docs/evidence/INT-018/spec/prior-session-h51-resolution.md>), and INT-009 remains the
authority for R-011/§2.3. No question is re-asked and no `.hai` record is touched. Reasoning for the remaining
apparent conflicts, from reading `.hai` directly:

1. **Tab vs "no third view"** (`DEC-061` later/specific vs the prior INT-009 contract's wording and `DEC-030`/`DEC-036`): resolved by
   date and specificity as described in §2.3 — a user-navigated tab inside the existing window is not a state-driven
   page, and no recording/idle content moves into the window. No human preference is guessed.
2. **"Full text preserved" vs FIFO cap** (`DEC-059` vs `DEC-062`): not a conflict. `DEC-062` explicitly authorizes
   dropping the oldest entries once the cap is reached; `DEC-059` forbids truncating a *stored* entry. R-001/R-002
   state exactly that.
3. **"Save every transcription" vs empty/failed/cancelled results** (`DEC-060`): a failed or empty result is not a
   transcription with text, and a cancelled or post-retirement result never reaches the output stage (the existing
   retirement guard returns earlier). R-003 scopes the save rule to a live session that reaches the output stage;
   SD-006/§4.4 record the same interpretation.
4. **Clipboard removal scope** (`DEC-055`/`DEC-066` vs the old `Cmd+V` fallback): `DEC-066` says "remove every automatic
   clipboard interaction" and "does not fall back to the clipboard", so a `Cmd+V` paste of stale clipboard content is
   forbidden, not merely unused. R-009 records the dictation/history scope; item 7 records the Edit-menu boundary. No
   question remains.
5. **Clear confirmation** (`DEC-060` says only "Clear control"): a reversible UI detail owned as SD-009, not a human
   decision. If the human later wants a confirmation or undo, that is a small change.
6. **`H51` "9" (r1 SR-001):** resolved in the prior session by the human's explicit question-tool selection
   (`INT-019`), applied by the checkpoint; the four deleted intents are absent and INT-009 is retained (evidence:
   [prior-session-h51-resolution.md](<docs/evidence/INT-018/spec/prior-session-h51-resolution.md>)). This is not an
   open escalation, and GitHub issue #9 is a later, unrelated issue.
7. **Standard Edit-menu Copy vs "the only clipboard write" (r2 SR2-002):** the human records speak about the
   dictation/history flow. `INT-014`'s statement and `DEC-055`/`DEC-066`/`DEC-067`/`DEC-069` (evidence `H46`, `H51`)
   forbid *automatic* dictation clipboard interaction and make the history tile Copy the one intentional, user-driven
   write; `INT-018`'s statement ("a per-tile Copy button as the only clipboard write") sits in the same history context.
   The pre-existing standard AppKit Edit-menu responder actions in Echo's own editable setup fields
   ([EchoMainMenu.swift](<Sources/superwhisper/UI/EchoMainMenu.swift#L95-L104>)) are user-initiated platform text
   editing: its Paste command is required by `INT-003 DEC-010`/`H1` ("the OpenAI API key field accepts a pasted key"),
   the standard menu is preserved by R-011, and `EchoMainMenuTests` asserts it. The resolution recorded in R-009/§2.2/§2.3/§4.2/G9 is therefore:
   (a) Echo's dictation and history paths perform no automatic pasteboard write; (b) the explicit per-tile Copy is the
   only Echo-initiated pasteboard write in the dictation/history feature; (c) the standard Edit-menu responder actions
   are preserved, user-initiated only, and shall never be invoked programmatically by dictation, history, output or
   diagnostic code. This is a **scope/specificity resolution**, not a human conflict: no human record forbids standard
   text-field Copy, and removing the menu would contradict `DEC-010`/`H1` and the preserved INT-009 behavior. The r2
   reviewer's stated escalation condition — a human intent that standard text-field Copy itself be forbidden — is not
   present in the snapshot. No question is asked and no record is mutated.

If the independent reviewer finds a genuine contradictory or unsatisfiable human-approved record here, it must return
`HUMAN_ESCALATION` rather than accepting this writer's disposition, and the loop routes it through the escalation
router before any further draft. No escalation ID is invented.

## 9. Use cases

| ID | Scenario / steps | Expected observable result | Coverage |
|---|---|---|---|
| UC-001 | All permissions granted; hold right Option in a live session; fake provider returns a transcript; release | HUD driven as today; store gains one entry (full trimmed text, `now` timestamp) **before** insertion; text inserted via Unicode typing; status reports insertion; the History tab shows the new tile first; zero pasteboard reads/writes | R-001/003/005/008; F-001; T-001/002/003/007 |
| UC-002 | PostEvent access missing; dictate; complete a transcript | Entry saved to history; `.notInserted(post_event_access_missing)`; status says saved to history and names the Accessibility/PostEvent guidance; zero pasteboard interactions and no `Cmd+V`; tile copyable. If the append also fails, UC-013 applies and no saved claim is made | R-007/008/010; F-002; T-002/003/004/007 |
| UC-003 | PostEvent granted but Unicode typing fails; dictate | Same no-clipboard rule with `.notInserted(typing_failed)`; entry saved; distinct guidance from UC-002; no stale-clipboard paste | R-007/008; F-002; T-002/003 |
| UC-004 | Seed 1000 entries, append one more; repeat with equal timestamps; reload from disk | Oldest dropped exactly once, count stays 1000, newest first, equal timestamps keep deterministic order, kept texts unchanged and full | R-001/002; F-007; T-001 |
| UC-005 | Persist a very long multi-line transcript plus Unicode/emoji; reload; copy it | Byte-for-byte identical text after round-trip and after copy; no truncation, no normalization; tile shows the full wrapped text | R-001/009; F-003/004; T-001/005 |
| UC-006 | Clear with entries; clear again; clear while empty; clear while a transcription completes; clear on unreadable store | Successive clears are idempotent; file holds an empty version-1 document; empty state shown; a later transcription appears as newest; unreadable store → Clear disabled, nothing overwritten | R-004/005/010; F-005; T-001/004/005/006/007 |
| UC-007 | Copy tile A; then dictate, browse, run diagnostics | Exactly one Echo-initiated pasteboard write, containing A's full text and nothing else; every other dictation/history/diagnostic action performs zero pasteboard writes/reads; copy failure is surfaced. A user-invoked standard Edit-menu Copy in a setup field is outside this check (R-009) | R-009/008; F-004; T-002/005/006/007 |
| UC-008 | Launch with absent / valid / corrupt / unknown-version history file | Absent = empty state; valid = tiles newest-first; corrupt/unknown = unreadable banner naming `snapshot.fileURL.path` (the run-owned URL in tests), file preserved byte-for-byte, Clear disabled, dictation still inserts but reports the save failure | R-005/010; F-006/008; T-001/004/005/007 |
| UC-009 | Append fails because the directory is read-only | Status reports the failure and never claims the text is saved; insertion still attempted with zero clipboard interaction; previous entries intact; log line present | R-010; F-008; T-001/003/004 |
| UC-010 | Launch (manual and login); inspect tabs; switch to History and back; dictate while History is open; bring up a blocker and complete setup | Setup tab selected by default; setup card set/identifiers/readiness unchanged; History shows entries without replacing setup; dictation does not switch tabs or activate the window; no third state-driven page or recording surface; recording remains the HUD | R-006/011; F-003/009; T-005/009 |
| UC-011 | Dictate twice, quit, relaunch | Both entries persist with full text and newest-first order; timestamps preserved; no duplicate entries from reload; tab defaults to Setup | R-005/002; F-006; T-001/006/007 |
| UC-012 | Inspect logs/diagnostics after dictations, clears and copies | No transcript text appears in logs, diagnostics or reports; only ids/counts/reasons/paths | R-010/013; SD-014; T-001/010; MV-009 |
| UC-013 | PostEvent missing (or typing fails) **and** the store append fails (unreadable file / read-only directory); dictate | Terminal update carries `.notInserted(<reason>)` and `.failed(<failure>)`; status states both the insertion failure with its reason and that the transcript could not be saved to history, with no "saved to history" and no "copied" wording (for example "Couldn't insert (Accessibility access needed) and couldn't save to history — check the history file and log"); nothing is stored, previous entries are intact, the failure is logged, and there are zero pasteboard interactions | R-007/010; F-008; T-003/004/007 |
| UC-014 | Focus one of Echo's own setup text fields and use the standard Edit menu / `Cmd+C`, `Cmd+V`, `Cmd+Z`; then dictate and use history Copy/Clear | The standard menu commands behave as before and are user-initiated only; no dictation, history, output or diagnostic code invokes them programmatically; the history tile Copy remains the only Echo-initiated clipboard write in the feature and no dictation action changes the clipboard | R-009/011; `EchoMainMenuTests`; T-009/010; MV-007 |

### 9.1 Use-case → test coverage (honest mapping; SR2-004)

Every UC is covered by at least one offline test; no T-* row claims a UC its scenario does not execute. "T-007" method
names are reviewer-owned but fixed by §10.1; T-007 **does not** cover UC-004/UC-009/UC-010/UC-012, which are owned by
T-001/T-005/T-009/T-010 respectively.

| UC | Offline coverage (suite · concrete method or assertion) | Physical / manual |
|---|---|---|
| UC-001 | T-007 `testUC001DictationInsertsAndAppendsToHistoryWithoutPasteboard`; T-001 append/document tests; T-002 insertion tests; T-003 record-before-insert ordering | MV-001 |
| UC-002 | T-007 `testUC002NoPostEventSavesHistoryAndReportsSaved`; T-003 no-PostEvent outcome; T-004 status combination | MV-002 |
| UC-003 | T-002 typing-failure test; T-003 typing-failure outcome; T-004 not-inserted+saved; T-007 typing-failure variant | — (offline) |
| UC-004 | T-001 `testSeededFullHistoryDropsOnlyOldestEntryAtProductionCap`, `testAppendKeepsNewestFirstAndCapsAtConfiguredLimit`, `testLoadSortsByRecordedTimeAndPreservesDocumentOrderForTies` | MV-005 (optional/impractical) |
| UC-005 | T-001 `testLongMultilineUnicodeTextRoundTripsByteIdentical`; T-005 full-text tile and copy-callback assertions | MV-008 |
| UC-006 | T-001 `testClearAllWritesEmptyDocumentAndIsIdempotent` and corrupt-store clear failure; T-004 clear events; T-005 Clear control; T-006 `testClearEffectEmptiesStoreAndState`; T-007 `testUC006ClearThenCompletionAppearsAfter` | MV-004 |
| UC-007 | T-005 copy-click assertion; T-006 `testCopyEffectWritesExactlyTheTileTextThroughInjectedSink`; T-007 copy step; T-002/T-003 zero-pasteboard ledgers | MV-003 |
| UC-008 | T-001 `testCorruptAndUnknownVersionStoresAreUnreadableAndNeverOverwritten`; T-005 unreadable-banner assertion; T-007 `testUC008CorruptStoreBannerPreservesBytes` | MV-006a (offline basis), MV-006b (physical, may be NOT RUN) |
| UC-009 | T-001 `testAppendFailsClosedWhenDirectoryIsNotWritable` (read-only directory); T-003 `.failed` outcome; T-004 failure status; T-007 store-failure status assertion (claim half only) | — (offline; no physical check) |
| UC-010 | T-005 tab/setup assertions; T-009 `WindowLifecycleTests`/`MainPageViewTests` baseline layout and lifecycle suites; T-007 does **not** execute this | MV-007 |
| UC-011 | T-001 round-trip tests; T-006 `testLaunchLoadsHistoryBeforeMonitoring`; T-007 `testUC011RelaunchLoadsPersistedHistory` | MV-004 |
| UC-012 | T-001 log assertion; T-010 source/doc audit; the log inspection itself is physical | MV-009 |
| UC-013 | T-003 combined insertion+store failure; T-004 four SD-008 combinations; T-007 combined-failure variant | — (offline) |
| UC-014 | T-009 `EchoMainMenuTests`; T-010 `NSText`/programmatic-invocation source audit | MV-007 |

## 10. Automated test plan

All automated verification is offline and deterministic, runs under `Tests/EchoTests` with `OfflineTestCase`/
`TestPaths` isolation (`ECHO_TEST_ROOT` may be set to an absolute run-owned descendant of the worktree's `logs/`), and
never reads or writes the real pasteboard, microphone, TCC state, login items, providers or user directories. No
sleeps: clocks/timers are injected; fixtures are unique run directories with owned cleanup; an unexpected live
dependency fails the test. Any filtered command must report at least one executed test and zero failures — exit 0 with
zero tests is not a pass.

### 10.1 Test cases

| ID / suite | Required assertions | R / F / UC mapping |
|---|---|---|
| T-001 `TranscriptionHistoryStoreTests` (new file) | Real store over a run-owned directory: append → exact document shape/version/keys; two entries newest-first; long/emoji/multiline text byte-identical round-trip through a second store instance; cap enforced with a seeded 1000-entry file (oldest dropped, newest kept, count 1000); FIFO mechanics with an injected small cap; equal-timestamp deterministic order; load of a hand-written older-ordered file re-sorts; absent file = empty readable and creates nothing on load; `snapshot.fileURL` equals the injected store URL on both readable and unreadable paths; corrupt JSON/unknown version/non-file path = `.unreadable`, append/clear fail, file bytes unchanged; read-only directory = `.writeFailed` and in-memory entries unchanged; clear writes `{version:1,entries:[]}`, is idempotent, creates the file when absent; whitespace-only and duplicate-id entries dropped and counted; audio/text of dropped entries never logged. | R-001/002/004/005/010; F-005/006/007/008; UC-004/005/006/008/009/011 |
| T-002 `TextPasterTests` (bodies rewritten in place; all five baseline method names retained) | `insertAtCursor` with injected deps: no PostEvent → `.notInserted(.postEventAccessMissing)`, `type` never called, zero pasteboard writes, zero `Cmd+V`; PostEvent + typing success → `.inserted`, zero pasteboard writes; PostEvent + typing failure → `.notInserted(.typingFailed)`, no fallback of any kind; stable raw values `post_event_access_missing`/`typing_failed` and log vocabulary; the type has no clipboard/copy/`commandV` dependency at all (compile-time absence plus runtime call ledger). | R-007/008; F-001/002; UC-001/002/003 |
| T-003 `DictationControllerBehaviorTests` + `DictationFeedbackTests` (updated in place) | Record-before-insert ordering (ledger: `record` before `output`, one each); outcome carries `.saved(entry)` with the trimmed text and injected timestamp; insertion-unavailable path still records and reports the typed reason; store failure → `.failed`, no "saved" claim, insertion still attempted with zero clipboard calls; combined insertion-unavailable **and** store failure → `.output(insertion: .notInserted(<reason>), history: .failed(<failure>))`, status contains both facts and neither "saved to history" nor "copied" (SD-008, UC-013); empty transcript/failed transcription/short hold/missing audio/start failure create no entry and emit no record call; shutdown/cancellation/retired-session transcript creates no entry and no output (the R-003 live-session scope); busy/duplicate-release behavior unchanged; existing phase/session/sequence/ordering matrix retained with typed expectations. | R-003/007/008/010; F-001/002/008; UC-001/002/003/013 |
| T-004 `MainPageStateTests` + `AppStoreFlowTests` (updated/extended) | `.mainTabChanged` default `.setup` and no other effects; `.historyLoaded` populates entries/cap/condition/fileURL; `.dictationUpdated` with `.saved` inserts first and ignores a duplicate id; `.failed(.unreadableExistingFile)` flips condition; `.failed(.writeFailed)` keeps entries and surfaces status; `.historyCleared` empties and sets condition readable/status; `.historyCopyRequested` emits `.copyHistoryText` with exactly the entry text and no other text; `.historyCopyCompleted` status; all four SD-008 insertion/history combinations are asserted explicitly — inserted+saved, inserted+failed, not-inserted+saved, not-inserted+failed — each containing the required content and never "copied" unless the copy action happened, and the combined case never "saved to history"; no reducer path parses a status string or performs I/O. | R-002/004/007/009/010; F-002/004/005/008; UC-002/003/006/007/008/013 |
| T-005 `MainPageViewTests` (extended; every baseline method name retained — the one superseded premise in §10.2 changes only the assertions inside its method) | Actual `EchoWindowController`: `main-tab-selector` has exactly two segments "Setup"/"History" and selects Setup on a fresh render; `history-page` hidden while Setup selected and `setup-scroll` still present with all baseline identifiers/cards/ready-hint intact; render with entries builds tiles in order with `history-text-<id>` equal to the full text, `history-copy-<id>` per tile, formatted `history-time-<id>`, count `history-count`, Clear enabled; empty state label; unreadable state label contains the projection's run-owned `fileURL.path` (not the production default) and Clear disabled; a second render with the same ids rebuilds nothing (spy/`===` identity of tile views) and render performs no file/pasteboard access (call-ledger); clicking Copy invokes `onHistoryCopy` with exactly that entry and performs no I/O itself; clicking Clear invokes `onHistoryClear`; clicking the History segment invokes `onMainTabChanged(.history)`; tile text is non-editable/non-selectable; no Speak/Services/Start-dictating controls anywhere; Setup render still does not perform actions. | R-001/002/004/006/009/011; F-003/004/005; UC-005/007/010 |
| T-006 `MainPageRuntimeTests` (extended) | With a real store over a temp URL and a spy `copyTextToPasteboard`: `start()` loads the document into state before the first render; a dictation through the runtime appends to the real file and renders the tile; **production-composition assertion:** `DictationDependencies.recordSeam(historyStore:)` over a run-owned real store, invoked directly, commits an entry to that store (proving the single production seam is not a no-op), and the production `DictationDependencies.live(transcribe:historyStore:)` / `DictationController(transcribe:historyStore:…)` signatures require the store (source/compile-shape audit; a store-less production init is absent); `historyCopyRequested` performs exactly one sink call with the exact text and sends the completion; `historyClearRequested` empties both the file and state; a copy/clear effect after `beginShutdown` is admitted/rejected per the existing effect rules and never touches the real pasteboard; sink failure is surfaced; exit leaves no stray files outside the run root. | R-003/004/005/009/010; F-004/005/006; UC-007/008/011 |
| T-007 `MainPageIntegrationTests` (reviewer-owned, new methods) | The real chain reducer → runtime effect runner → (fixture) provider → `DictationController` → `insertAtCursor` (injected deps: one run inserts, one lacks PostEvent, one fails typing, and one variant also makes the store append fail) → real `TranscriptionHistoryStore` on a run-owned file, with the controller's `recordTranscript` set to the production `DictationDependencies.recordSeam(historyStore:)` → `.dictationUpdated` → rendered History tab: tile present/copyable/correct text/order; status text correct for each path, including the combined insertion-unavailable + store-failure case with no saved/copied claim; append committed before status; zero pasteboard calls for every dictation path; then Copy tile (exactly one spy write) and Clear (file emptied, empty state); then a second launch/load shows persisted entries; corrupt-store launch shows the banner naming the run-owned path and preserves bytes; a transcription finishing after Clear appears afterwards. The launch path is composed through the required store-backed seam (no test-only no-op default), so a missing history seam fails. Assertions read the real files and rendered views, not reducer-only simulation. **Coverage is exactly UC-001/002/003/006/007/008/011/013**, not the UCs owned by T-001/T-005/T-009/T-010 (UC-004/009/010/012; see §9.1). | R-001..R-010; F-001/002/003/004/005/006/008; UC-001/002/003/006/007/008/011/013 |
| T-008 Output diagnostic report | Pure `OutputTestReportBuilder`: `.inserted` and `.notInserted` reports include token, frontmost, ax/post/listen values, typed method and "verify the token appeared" guidance; no pasteboard line/field, no clipboard verification text; the live composition is the same builder plus `insertAtCursor` (source audit, not executed). | R-008; F-010; UC-007 |
| T-009 Preservation suites (retained; no assertion weakened) | `WindowLifecycleTests`, `MainPageStateTests` baseline methods, `AppConfigTests`, `AppStoreFlowTests`, `ProviderConnectionTests`, `VertexAuthTests`, `LaunchAtLoginTests`, `EchoMainMenuTests`, `Speech*Tests`, `AppBehaviorTests`, `PermissionGuidanceTests`, `RecordingMeterTests`, and `TextPasterTests` (five baseline methods retained by name, bodies asserting the no-clipboard contract): all pass. `EchoMainMenuTests.testEditMenuBindsPasteToCommandVThroughResponderChain` and `…testEditMenuProvidesStandardClipboardCommands` keep asserting the standard Edit-menu Copy/Cut/Paste/Select-All responder actions (R-009/R-011, UC-014); no test invokes those actions. Setup-page layout/readiness/HUD/lifecycle/advisory-Test/receipt/permission-refresh assertions remain literally in force; the two-tab change must not break the 640×560 scrollable-layout assertions. | R-011/R-012; F-009; UC-010/014 |
| T-010 Documentation/source-scope audit | `README.md`, `docs/SETUP.md`, `AGENTS.md` and `docs/troubleshooting-permissions.md` describe the History tab, persistence path/cap/Clear/copy, the absence of clipboard fallbacks and the recovery for an unreadable history file; **every current fallback promise is replaced or removed**: `README.md:15/45/185`, `docs/SETUP.md:25/205/455-456/459/474`, `docs/troubleshooting-permissions.md:33`, and the source string at `EchoWindowController.swift:184`; no doc promises a fallback that no longer exists; `spec.md`, `docs/speak-with-echo-spec.md` and `.hai` are unchanged. **Pasteboard/Edit-menu audit:** `grep` proves `copiedToClipboard`, `clipboard_only`, `cmdv_fallback`, `copyToClipboard`, `pasteWithCommandV` are gone; `NSPasteboard` appears only in the explicit history Copy sink (`MainPageRuntime.swift`) and the pre-existing Service read (`AppDelegate.swift`); `NSText.` appears only in the preserved `EchoMainMenu.swift` menu construction; no `perform(#selector(NSText.…))`, `NSApp.sendAction`, `sendAction(`, `performActionForItem` or other programmatic menu invocation exists in dictation/history/output/diagnostic code (G9). The G9 diff-scoped check proves no added `\bcatch\b` in modified or new source (the seven pre-existing catches remain); no unrelated source/test/doc churn. | R-008/R-009/R-013; F-009; UC-012/014; §12 G9 |

New-suite and additive method names only (non-normative labels; existing methods are never renamed — SD-015); the
suite names and asserted behavior above are the contract:

- `TranscriptionHistoryStoreTests`: `testAppendPersistsVersionedDocumentWithFullText`,
  `testAppendKeepsNewestFirstAndCapsAtConfiguredLimit`, `testSeededFullHistoryDropsOnlyOldestEntryAtProductionCap`,
  `testLoadSortsByRecordedTimeAndPreservesDocumentOrderForTies`, `testLongMultilineUnicodeTextRoundTripsByteIdentical`,
  `testAbsentStoreLoadsEmptyWithoutCreatingAFile`, `testCorruptAndUnknownVersionStoresAreUnreadableAndNeverOverwritten`,
  `testAppendFailsClosedWhenDirectoryIsNotWritable`, `testClearAllWritesEmptyDocumentAndIsIdempotent`,
  `testLoadDropsWhitespaceOnlyAndDuplicateIdEntries`.
- `TextPasterTests`: the five baseline methods keep their names and their bodies assert the new contract:
  `testGivenNoPostEventAccessWhenPastingThenReportsClipboardOnly` → typed no-PostEvent reason, zero pasteboard writes,
  no `Cmd+V`; `testUnicodeDeliveryCopiesFirstAndDoesNotSendCommandV` → insertion with zero pasteboard writes;
  `testFailedUnicodeUsesCommandVAfterCopying` → typing failure with no fallback;
  `testFailedEventOutputAndClipboardWriteRemainHonest` → typed honesty for both failure reasons;
  `testOutputMethodRawValuesAreStableForDiagnostics` → stable `inserted`/`insertion_unavailable` + reason vocabulary.
  No renaming; any extra coverage is a new additive method.
- `MainPageViewTests` additions: `testHistoryTabShowsNewestFirstTilesAndCopyButtons`,
  `testHistoryTabEmptyAndUnreadableStatesDisableClear`, `testHistoryRenderPerformsNoIOAndRebuildsOnlyWhenEntriesChange`,
  `testTabSelectorDefaultsToSetupAndDispatchesOnlyOnUserAction`.
- `MainPageRuntimeTests` additions: `testLaunchLoadsHistoryBeforeMonitoring`,
  `testCopyEffectWritesExactlyTheTileTextThroughInjectedSink`, `testClearEffectEmptiesStoreAndState`.
- `MainPageIntegrationTests` (reviewer-owned): `testUC001DictationInsertsAndAppendsToHistoryWithoutPasteboard`,
  `testUC002NoPostEventSavesHistoryAndReportsSaved`, `testUC003TypingFailureSavesHistoryWithoutPasteboard`,
  `testUC006ClearThenCompletionAppearsAfter`, `testUC008CorruptStoreBannerPreservesBytes`,
  `testUC011RelaunchLoadsPersistedHistory`, `testUC013CombinedInsertionAndStoreFailureClaimsNeither`.

### 10.2 Supersession ledger (why changing these existing tests is not weakening)

Baseline is 269 discovered methods and green at `v0.4.0.rc.2` (OBS-007). **Retain-name policy:** every baseline method
NAME stays in place in its existing suite; only the assertions inside it change. Genuinely new coverage is added as NEW
methods (new suites where stated). No baseline method is deleted, renamed, skipped, disabled or moved, so all 269
discovered names remain discoverable; G7's count grows only through added methods. The earlier draft's suggested
replacement names are withdrawn because they would have renamed baseline methods. For every ledgered method the build
evidence records the baseline and post-change `XCTAssert` counts (post ≥ baseline) plus the explicit "zero pasteboard
interactions" call-ledger assertion; a decrease is a regression.

Three classes of change to existing tests are permitted and must be visible in the review diff:

1. **Superseded premises** — the table below: a method that asserted a clipboard write/fallback keeps its name and now
   asserts the typed no-clipboard result instead.
2. **Mechanical `DictationOutcome` re-spelling** — methods that compare a `DictationOutcome` value now spell the same
   fact with the typed contract (`.output(method: .unicode, copiedToClipboard: true)` becomes
   `.output(insertion: .inserted, history: .saved(<entry>))`). Behavior assertions, counts and scenarios are unchanged
   or stronger; only the value's spelling moves. Affected:
   `DictationFeedbackTests.testSuccessfulSessionPublishesTypedOrderedImmutableSnapshots`,
   `…testActualTwoSessionUpdatesSurviveEveryDeliveryPermutationIncludingDelayedTerminal`, and the
   `MainPageRuntimeTests`/`ReviewNativeFixture` output fixtures.
3. **Status-vocabulary changes** — methods that assert user-visible status strings now assert the typed messages
   required by SD-008, keeping the same scenario and equal-or-stronger assertions. Affected:
   `DictationControllerBehaviorTests.testGivenValidHoldWhenKeyUpThenTranscribeOutputAndReady`
   (`Tests/EchoTests/DictationControllerBehaviorTests.swift:61-69`): the exact baseline assertion
   `"Status: transcription copied; output via unicode"` becomes the SD-008 inserted+saved message (for example
   `"Status: inserted at the cursor"`), while `"Status: ready - hold right option"` and the recording/transcribing
   statuses are unchanged. A superseded-premise method whose status text changes stays in class 1.

Any diff beyond these three classes is a regression, not a re-spelling.

| Existing method (name retained) | Invalidated premise | Same-named method now asserts |
|---|---|---|
| `TextPasterTests.testGivenNoPostEventAccessWhenPastingThenReportsClipboardOnly` | Clipboard-only fallback exists (`DEC-066`) | No-PostEvent test asserting the typed reason, zero pasteboard writes, no `Cmd+V`, no copy dependency |
| `TextPasterTests.testUnicodeDeliveryCopiesFirstAndDoesNotSendCommandV` | Copy-before-insert (`DEC-066`) | Unicode test asserting insertion with zero pasteboard writes |
| `TextPasterTests.testFailedUnicodeUsesCommandVAfterCopying` | `Cmd+V` fallback (`DEC-066`) | Typing-failure test asserting no fallback at all and the typed reason |
| `TextPasterTests.testFailedEventOutputAndClipboardWriteRemainHonest` | Clipboard write result in the output contract | Missing-PostEvent + typing-failure honesty test with typed reasons and zero clipboard calls |
| `TextPasterTests.testOutputMethodRawValuesAreStableForDiagnostics` | `unicode`/`cmdv_fallback`/`clipboard_only` vocabulary | Stable `inserted`/`insertion_unavailable` + reason vocabulary |
| `DictationControllerBehaviorTests.testGivenClipboardOnlyOutputWhenKeyUpThenExplainAccessibilityFallback` | Clipboard-only status (`DEC-068`) | Insertion-unavailable test: entry saved first, status says saved to history, zero clipboard |
| `DictationFeedbackTests.testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle` | Clipboard outcome matrix | Typed insertion+history matrix, same idle-retirement coverage |
| `MainPageViewTests.testTypedRuntimeOutcomeDoesNotReplaceSetupOrLoseClipboardFailureDistinction` | Clipboard status distinction | Insertion-unavailable vs history-failure distinction, same no-page-replacement coverage |
| `MainPageIntegrationTests.testUC008UC009FailureAndOutputFallbackRemainVisibleWithoutFullSetup` (`Tests/EchoTests/MainPageIntegrationTests.swift:558`) | Its baseline case rows `clipboard`, `copy-failed`, `command-v` assume clipboard fallbacks | Same-named method retained with the same eight-row loop and the retained `start`/`short`/`missing`/`empty`/`api` rows and expected strings; the three clipboard rows are replaced by `no-post-events` / `typing-failed` / `history-failed`, asserting history save or the no-saved claim, the correct SD-008 message, and zero pasteboard calls. No other case row or expected string changes |

All other affected files are fixture updates only. The baseline has **five** `DictationDependencies` literals, not two:
the four test literals `DictationControllerBehaviorTests.swift:231`, `DictationFeedbackTests.swift:398`,
`MainPageIntegrationTests.swift:700`, `MainPageViewTests.swift:500` (inside `testReadyHintIsNonActionable`, declared at
`:460`; fixture-only — its `.clipboardOnly` output value becomes a typed `OutputResult` value and its
phase/action-count assertions are unchanged), plus the production `DictationController.swift:270` `.live` literal, which
gains the required `historyStore`/`recordTranscript` seam. `MainPageRuntime.swift:448-452` changes to the store-backed
convenience init. `FeedbackRuntime`/`DictationDependencies` gain the seam, and `MainPageFixture`/`ReviewNativeFixture`
add `historyStore` + `copyTextToPasteboard` and the new typed output results. No fixture may quietly default to a live
dependency or a no-op seam; `MainPageViewTests.testReadyHintIsNonActionable` is asserted to remain fixture-only (no
assertion weakened).

### 10.3 Test safety

- No test may call `NSPasteboard.general`, `CGPreflightPostEventAccess`, `AXIsProcessTrusted`, `AVAudioRecorder`,
  `SMAppService`, `launchctl`, provider HTTP/token endpoints, or write outside `TestPaths.root`/`ECHO_TEST_ROOT`.
- The pasteboard is exercised only through the injected `copyTextToPasteboard` spy and the (removed) copy dependency is
  proven absent at compile time.
- No test invokes a standard Edit-menu Copy/Paste/Undo action or sends a menu action; `EchoMainMenuTests` only inspects
  the menu construction (R-009, UC-014).
- The output diagnostic is never executed (it posts real keystrokes); only its pure report builder is tested.
- Test counts, filters, exit statuses, environment (`ECHO_TEST_ROOT`) and discovery output are recorded in build
  evidence, not inferred from documentation.

## 11. Manual verification checklist — residual OS/UX evidence

Offline gates cannot prove real focus, TCC grants, physical recording, the actual pasteboard, a real provider or
next-login behavior. Record each as **PASS with evidence**, **FAIL with evidence**, or **NOT RUN (reason)**. A physical
dictation run needs explicit authorization (it records microphone audio, may call a live provider and inserts real
text); do not install, re-sign, reset TCC or launch a second app identity as an automatic prerequisite.

- **MV-001 / UC-001:** With permissions granted, focus a harmless editable target, hold right Option, speak, release:
  transcript appears at the cursor, History shows it first, copy something unrelated beforehand and confirm it is still
  on the clipboard afterwards (manual check only). HUD still does not take focus.
- **MV-002 / UC-002:** Revoke/withhold PostEvent, dictate: the status says the transcript was saved to history (and
  names the permission), no "copied" wording, and the prior clipboard content is unchanged.
- **MV-003 / UC-007:** Open History, click Copy on an older tile, paste into a scratch document: exactly that tile's
  full text. No other action (dictation, tab switch, diagnostics) changes the clipboard. A manual standard Edit-menu
  Copy inside one of Echo's own setup text fields is a separate, user-initiated action and is not part of this check.
- **MV-004 / UC-006/011:** Clear, confirm the empty state and that `~/Library/Application Support/Echo/transcription-history.json`
  now holds an empty version-1 document; dictate again and confirm one new entry; relaunch and confirm persistence.
- **MV-005 / UC-004:** Optional/impractical to reach 1000 by hand; offline T-001 is the evidence. If exercised, confirm
  the count and that the oldest entry disappears without any kept entry being truncated.
- **MV-006 / UC-008:** two variants, both run-owned; never point either at a real user's history.
  - **MV-006a (offline, executable — the acceptance basis):** T-001/T-005/T-007 over a run-owned store URL cover the
    corrupt/unknown-version file: `.unreadable` load, banner contains that run-owned `fileURL.path`, bytes unchanged,
    Clear disabled, and a failed append yields the typed failure status.
  - **MV-006b (physical app, manual, run-owned profile):** set
    `RUN_HOME=<worktree>/logs/hai-build-loop/INT-018/mv006-home`, run
    `mkdir -p "$RUN_HOME/Library/Application Support/Echo"`, write a deliberately corrupt `transcription-history.json`
    there, then launch with `CFFIXED_USER_HOME="$RUN_HOME" swift run Echo`. The `CFFIXED_USER_HOME` override (not
    `HOME`) is
    what makes `NSHomeDirectory()` and `.applicationSupportDirectory` resolve under the run profile — verified during
    drafting with a Foundation probe; plain `HOME=…` does not. Confirm the banner names
    `$RUN_HOME/Library/Application Support/Echo/transcription-history.json`, the file is byte-identical afterwards, and
    Clear is disabled. A fresh profile has no provider config, so the "dictation still reports the save failure" half
    of UC-008 is evidenced by T-003/T-007 offline rather than by live dictation; if the manual launch is not
    authorized or the override does not take effect in the launched app, record **NOT RUN (reason)** rather than
    touching the real file.
- **MV-007 / UC-010/UC-014 (INT-009/INT-013 regressions):** Setup is the default tab with unchanged cards/banner/ready hint;
  recording still shows the nonactivating HUD and hide-on-release; close keeps Echo running; Dock reopens the same
  window; provider Test is still advisory and "Connected · API checked" restores from the receipt; permission rows
  refresh on activation; launch-at-login policy is unchanged; neither tab shows Speak/Services UI. In one of Echo's own
  setup text fields, the standard Edit-menu Copy/Cut/Paste/Select-All and `Cmd+C`/`Cmd+V`/`Cmd+Z` still work and are
  user-initiated only; dictation and the History controls never trigger them.
- **MV-008 / UC-005:** Dictate a long multi-paragraph passage (or copy a long synthetic entry through the offline
  fixture): the tile shows the full text without truncation and Copy returns all of it. Update/inspect
  `README.md`/`docs/SETUP.md` afterwards.
- **MV-009 / UC-012:** Inspect `~/logs/echo_diagnostics.log` after dictations/clears/copies: history lines contain
  ids/counts/reasons/paths only, no transcript text.

An unavailable human/OS check is disclosed residual risk, not fabricated PASS. A known reproduced failure blocks
acceptance.

## 12. Milestones and done gates

Order: store/state contracts → output contract → consumers (tab/tiles) → reviewer-owned integration → docs/scope.
Every gate runs with `worktree_root` as cwd, is objective and executable, and must be recorded with its exact command,
exit status, executed-test count and snapshot hashes. Writer authority stops at this draft; no commit/push is implied.

### G0 — Authority, workspace and issue disposition

```bash
python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history
npm --prefix /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history/.hai run validate-state -- /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history/.hai/state.yaml
gh -R RohanAwhad/superwhisper-clone issue view 8 --json number,title,state,milestone,labels
git -C /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history status --short
```

Expected: matching identity/no source changes; `valid: …`; issue #8 `OPEN` with milestone `v1.0.0` and label
`enhancement`; the spec file plus the Lead evidence artifact
`docs/evidence/INT-018/spec/prior-session-h51-resolution.md` are the only new untracked content before implementation
(`logs/` is git-ignored). Record the `.hai` SHA-256 and
`captured_through` in the evidence and confirm they still equal `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`
and `seq-1482`; if they differ, stop for authority reconciliation instead of building.

### G1 — Compile

```bash
swift build
```

### G2 — Store and state contracts

```bash
swift test --filter 'EchoTests.TranscriptionHistoryStoreTests'
swift test --filter 'EchoTests.MainPageStateTests'
swift test --filter 'EchoTests.AppStoreFlowTests'
```

Each must report ≥1 executed test (including the new history-state methods) and zero failures.

### G3 — Clipboard-free output contract

```bash
swift test --filter 'EchoTests.TextPasterTests'
swift test --filter 'EchoTests.DictationControllerBehaviorTests'
swift test --filter 'EchoTests.DictationFeedbackTests'
```

### G4 — Consumers (tab, tiles, runtime effects)

```bash
swift test --filter 'EchoTests.MainPageViewTests'
swift test --filter 'EchoTests.MainPageRuntimeTests'
```

The 640×560 scrollable-setup and default-window-fit assertions must still pass with the tab strip present.

### G5 — Reviewer-owned offline integration

```bash
swift test --filter 'EchoTests.MainPageIntegrationTests'
```

The independent build reviewer writes and runs the T-007 methods through the real composition seams; the builder's
own reducer simulation does not satisfy this gate.

### G6 — Preservation regressions

```bash
swift test --filter 'EchoTests.WindowLifecycleTests'
swift test --filter 'EchoTests.AppConfigTests'
swift test --filter 'EchoTests.ProviderConnectionTests'
swift test --filter 'EchoTests.VertexAuthTests'
swift test --filter 'EchoTests.LaunchAtLoginTests'
swift test --filter 'EchoTests.EchoMainMenuTests'
swift test --filter 'EchoTests.SpeechServiceTests'
swift test --filter 'EchoTests.SpeechPlaybackTests'
```

### G7 — Full baseline + new suite, discovery

```bash
swift test list | grep -c 'EchoTests\.'   # must be > 269 (supported command; --list-tests is deprecated)
swift test
```

`swift test` must pass with zero failures/skips added, and the discovered count must be strictly greater than the
baseline 269 (the exact new count is recorded, not asserted here). Exit 0 with zero executed tests is not a pass.

### G8 — Release build

```bash
swift build -c release
```

### G9 — Documentation, clipboard and scope audit

```bash
WT=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history
cd "$WT"

# 1. Pasteboard surface: exactly the pre-existing Service read and the one explicit history Copy sink.
grep -rl 'NSPasteboard' Sources/superwhisper | sort
#    expected exactly two lines:
#      Sources/superwhisper/AppDelegate.swift      (speakSelection Service read, pre-existing)
#      Sources/superwhisper/MainPageRuntime.swift  (copyTextToPasteboard sink)
! grep -rn 'NSPasteboard' Tests/EchoTests

# 2. Removed clipboard-fallback vocabulary (expected: no matches; `!` makes the expected exit 0).
! grep -rn 'copiedToClipboard\|clipboard_only\|cmdv_fallback\|copyToClipboard\|pasteWithCommandV' Sources Tests

# 3. Standard Edit-menu selectors exist only in the preserved menu construction; no programmatic invocation.
grep -rn 'NSText\.' Sources/superwhisper
! grep -rn 'NSText\.' Sources/superwhisper | grep -v '^Sources/superwhisper/UI/EchoMainMenu.swift:'
! grep -rnE 'perform\(#selector\(NSText\.|NSApp\.sendAction|sendAction\(|performActionForItem' Sources/superwhisper

# 4. No added catch in tracked modified source (staged + unstaged; staging cannot hide it).
test -z "$(git -C "$WT" diff HEAD -U0 -- Sources/superwhisper | grep -E '^\+[^+].*\bcatch\b')"
# 5. No catch in new untracked source files.
test -z "$(git -C "$WT" ls-files --others --exclude-standard -- Sources/superwhisper \
  | while IFS= read -r f; do grep -nE '\bcatch\b' "$f"; done)"
# 6. Baseline reference: the seven pre-existing catches.
grep -rnE '\bcatch\b' Sources/superwhisper
# 7. Change scope, staged and unstaged, plus new untracked files.
git -C "$WT" status --short
git -C "$WT" diff HEAD --stat
git -C "$WT" diff --cached --stat
git -C "$WT" ls-files --others --exclude-standard
```

**Expected state and recording (SR2-003):** every `!`-prefixed command and every `test -z "$(…)"` command exits **0**;
record that exit status as the gate result. A nonzero exit means the forbidden pattern was found and the gate failed —
do not record an empty grep's exit 1 as the expected state. `grep -rl 'NSPasteboard'` must print exactly the two files
above and no others (the `speakSelection` Service parameter/read in `AppDelegate.swift`; the history
`copyTextToPasteboard` sink in `MainPageRuntime.swift`), and `TranscriptionHistory.swift`/`DictationController.swift`
must contain none. `NSText.` must appear only in `EchoMainMenu.swift`'s four responder selectors (Copy/Cut/Paste/Select
All), and the filtered `NSText.` grep plus the programmatic-invocation grep must be empty, proving no dictation, history,
output or diagnostic path triggers a standard Edit-menu action. `git diff HEAD` covers staged and unstaged tracked
changes, so a staged new `catch` cannot pass vacuously; `git diff --cached --stat` records what is staged and
`git ls-files --others --exclude-standard` lists the new source files inspected by check 5. The unconditional
`\bcatch\b` grep is informational and must show only the seven pre-existing
baseline catches at `c1053c5` — `Transcriber.swift:376`, `SpeechService.swift:123,138,239,254`,
`GeminiTranscriber.swift:73,88` (line numbers may shift if an edited file above them changes; identity and count must
not grow). Earlier draft wording claiming "only the OpenAI transport catch" was wrong: six of the seven are
pre-existing speech/Gemini catches and must not be deleted to satisfy a gate.

The `git status` diff must contain only the in-scope `Sources/superwhisper/*` files (two new + six edited),
`Tests/EchoTests/*` (new/edited suites/fixtures), `README.md`, `docs/SETUP.md`, `AGENTS.md`,
`docs/troubleshooting-permissions.md`, `docs/transcription-history-spec.md`, `devlogs.md`, and the Lead's evidence
artifact `docs/evidence/INT-018/spec/prior-session-h51-resolution.md`, with no `.hai`, `spec.md` or
`docs/speak-with-echo-spec.md` change. `EchoMainMenu.swift` is unchanged. `logs/hai-build-loop/INT-018/**` is ignored by
`.gitignore` (`/logs/`) and is evidence, not a deliverable; untracked build artifacts under `.build/`, `dist/` are
ignored, not deliverables.

### G10 — Docs content and fallback-promise removal (checked by review, not grep alone)

`README.md` and `docs/SETUP.md` describe: the History tab and how tiles/Copy/Clear work; the store path, version,
1000-entry FIFO cap, full-text preservation and no automatic clipboard interaction; recovery when the history file is
unreadable; the output diagnostic's changed limitation (verify visually, no clipboard check); removal of the
`Cmd+V`/clipboard-only fallbacks and of the `clipboard_only` troubleshooting rows. The current fallback promises that must
be replaced or removed are exactly: `README.md:15` ("`Cmd+V` fallback"), `README.md:45` ("polling/clipboard-only
dictation may remain available"), `README.md:185` ("copying to the clipboard instead of typing"), `docs/SETUP.md:25`
("`Cmd+V` and clipboard-only fallbacks"), `docs/SETUP.md:205` ("polling/clipboard-only dictation"), the
`text_output`/status example at `docs/SETUP.md:455-456`, the `method=clipboard_only` guidance at
`docs/SETUP.md:459`, the troubleshooting row at `docs/SETUP.md:474`, and
`docs/troubleshooting-permissions.md:33` ("copied to clipboard"). The source string at
`EchoWindowController.swift:184` ("Clipboard-only output may still be available") is removed or rewritten by the same
change. T-010's "no doc promises a fallback that no longer exists" check is the enforcement, not the grep alone.
`AGENTS.md` names the new store and History page in the repo map and records the "no automatic clipboard write"
convention. `devlogs.md` is updated at build-loop close by the build/orchestrator role, not by this writer.

### G11 — Authority unchanged

```bash
npm --prefix /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history/.hai run validate-state -- /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history/.hai/state.yaml
shasum -a 256 /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history/.hai/state.yaml
```

Expected unchanged SHA-256 `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`. No `.hai` edit, no
human-record rewrite, no spec-authority change.

### G12 — Disclosure and acceptance package

Record: spec path/version/SHA-256; the r1 SR-001…SR-014 disposition (Revision 2 table) and the r2 SR2-001…SR2-015
disposition (Revision 3 table); `.hai` SHA/`captured_through`; every gate's exact command, expected state, exit status and
executed count (G9's `!`/`test -z` checks must be recorded as exit 0); the T-001..T-010 trace matrix with concrete method
names and the §9.1 UC mapping; the supersession ledger diff; MV-001..MV-009 as PASS/FAIL/NOT RUN with reasons; and
confirmation that no commit, push, release, install, TCC/login mutation, live provider call, PR or GitHub issue mutation
occurred. Offline acceptance with disclosed residual physical checks is distinct from live/OS acceptance; neither
implies the other. Only the orchestrator may commit, push or open a PR.
