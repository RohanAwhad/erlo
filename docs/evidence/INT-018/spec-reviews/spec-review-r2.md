# SPEC_REVIEW r2 — INT-018 transcription history (draft 2)

Role: **SPEC_REVIEWER (independent, review round 2)**. I did not write this draft and did not use
the writer's revision table as evidence. Every claim below was read from the worktree, the
transcript, `.hai/state.yaml`, source, tests, docs, and GitHub.

- **Verdict: `FAIL`**
  - 2 × `SPEC_BLOCKER` (SR2-001, SR2-002)
  - 5 × `WARN` (SR2-003…SR2-007)
  - 8 × `NIT` (SR2-008…SR2-015)

All fourteen r1 findings are **genuinely fixed at the point they were raised**; the two blockers
are new defects introduced or left exposed by the r1 fixes (R-003's absolute save rule and
R-009's absolute global clipboard rule). They are not re-reports of SR-002/SR-003 in their
original form.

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

`python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root <worktree>`:

```json
{"source_root": ".../superwhisper", "worktree_root": ".../.hai-worktrees/INT-018-transcription-history",
 "branch": "hai/INT-018-transcription-history",
 "base_commit": "c1053c5b030ab2374b9b00d678b77e3730c2dbe3",
 "source_inputs": {".hai/state.yaml": {"sha256": "02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581", "mode": 420},
                   "docs/transcription-history-spec.md": null},
 "source_changes": []}
```

Authority validation (`cd <worktree>/.hai && npm run validate-state -- state.yaml`, and the
`npm --prefix …` form used by G0), both exit 0:

```
valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations,
       4 unapproved actions, 53 evidence, 1 open questions
```

Recomputed hashes (match the claimed values exactly):

```
02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581  .hai/state.yaml
35829cb19154c8217ef2382ba56dc46ba7bf99ba67bff64b0aa5ee8b6b7e4283  docs/transcription-history-spec.md
3b5e125a9592df2126278401008970aca1e6a70d56454b6f5be74b209495baa1  logs/hai-build-loop/INT-018/spec-review-r1.md
422200c96466c870b76ddda1784ca21432178c7099cde6a7dab68be05dc9ec15  docs/evidence/INT-018/spec/prior-session-h51-resolution.md
```

`captured_through: seq-1482` is at `.hai/state.yaml:9`. `git status --short` at review time:

```
?? docs/evidence/INT-018/
?? docs/transcription-history-spec.md
```

`git diff --stat` and `git diff --cached --stat` are empty. `HEAD` is
`c1053c5b030ab2374b9b00d678b77e3730c2dbe3`, branch `hai/INT-018-transcription-history`.
`logs/` is ignored by `.gitignore:9` (`/logs/`). The evidence artifact's mtime (20:21:53) is
older than the spec's (20:28:31) and its hash equals the Lead's claimed value, consistent with
"untouched by the writer"; the transcript/state checks below independently establish its content.

## Per-r1-finding resolution (all fourteen checked independently)

| r1 | Status | Independent evidence |
|---|---|---|
| SR-001 `HUMAN_ESCALATION` (H51 "9") | **Resolved** | Reproduced the exact transcript line: `zstd -dc <session-645…>/session.v4.jsonl.zstd \| sed -n '1481p' \| python3 …` prints `{"answers":[{"id":"which_9","selected":["INT-019 — feedback triage workflow (Recommended)"]}]}`. The `ask_user_question` call at line 1480 offers `INT-019`, `INT-009`, `Both` and the question says it will delete only those records and keep GitHub issues #5/#6/#7 untouched. `.hai/state.yaml` has no `INT-015`/`016`/`017`/`019` (grep count 0 each) and `INT-009` is `lifecycle: active` at line 684. GitHub issue #9 is `OPEN`, title `feat: amber-ember palette for the recording HUD`, `createdAt 2026-10-31T00:13:59Z`, after the checkpoint `c1053c5` (2026-10-30 19:55:24 -0400). Issue #8 is `OPEN`, milestone `v1.0.0`, label `enhancement`. §2.2/§8 now cite the prior selection instead of claiming "already reflected". One NIT on the evidence table's seq column (SR2-011), not on the human-selection fact. |
| SR-002 `SPEC_BLOCKER` (absolute save/kept) | **Resolved as raised** | R-003 is now "attempt to save … stored only if the store accepts it (R-010)"; R-007 now conditions "kept … told it was saved" on the store accepting it and defers failure to R-010; F-008 has the combined case; UC-013 exists; SD-008 fixes all four insertion/history status combinations; T-003/T-004/T-007 assert them. The store-failure contradiction is gone. A **different** absolute (cancelled/retired sessions) remains: SR2-001. |
| SR-003 `SPEC_BLOCKER` (R-009 "for this feature") | **Resolved as raised** | R-009 now reads "that explicit user action is the only pasteboard write Echo performs"; §1/§2.2 say "Echo's app code" and correctly treat the Services `speakSelection` pasteboard read (`AppDelegate.swift:116-118`) as a read, not a write. A **different** counterexample remains: the preserved standard Edit-menu Copy: SR2-002. |
| SR-004 `SPEC_BLOCKER` (fileURL missing) | **Resolved** | `fileURL: URL` is in `TranscriptionHistorySnapshot` and `HistoryProjection` (§4.2 line 331; interface sketch lines 445-456); §4.1/§4.2/§4.3 state it is set on every path including `.unreadable`; F-006/UC-008/MV-006 use it; T-005 asserts the rendered unreadable label contains the injected run-owned path. `HistoryProjection` defaults to `defaultFileURL` but is replaced by `.historyLoaded` before first render; the pre-load default is not rendered as unreadable. |
| SR-005 `SPEC_BLOCKER` (G9 false catch claim) | **Resolved as raised** | Recomputed baseline: exactly 7 `\bcatch\b` occurrences at `Transcriber.swift:376`, `SpeechService.swift:123,138,239,254`, `GeminiTranscriber.swift:73,88`. G9 now has a diff-scoped added-catch check plus the new-untracked-file check and the seven-location baseline. T-010 is aligned. Gate mechanics have a WARN: SR2-003. |
| SR-006 `SPEC_BLOCKER` (ledger wrong/renamed) | **Resolved as raised** | The nonexistent `testTerminalEmptyFailureAndInsertionOutcomesSurviveIdle` is gone; the real `DictationFeedbackTests.testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle` (`Tests/EchoTests/DictationFeedbackTests.swift:86`) is retained. `DictationControllerBehaviorTests.testGivenValidHoldWhenKeyUpThenTranscribeOutputAndReady` (`:37`) is moved to a third "status-vocabulary" class with the exact baseline `"Status: transcription copied; output via unicode"` at `:66`. SD-015 states the retain-name policy; all five `TextPasterTests` names exist and are retained; the suggested replacement names are withdrawn. A fixture-ledger undercount remains: SR2-005. |
| SR-007 `WARN` (R-011 advisory Test trace) | **Resolved** | R-011 no longer claims the advisory Test as INT-009 behavior; it says it is preserved by R-012 (DEC-049). R-012 cites DEC-049/DEC-050/DEC-051. NIT: R-011's authority range still includes DEC-037: SR2-014. |
| SR-008 `WARN` (DEC-021 missing) | **Resolved** | R-013 now cites `INT-005 DEC-020, DEC-021, DEC-022`; §2.2 line 165 names the same three. `.hai/state.yaml:604-615` contains all three. |
| SR-009 `WARN` (false "versioned JSON" claim) | **Resolved** | §3.1 and SD-001 now describe the actual pattern: `ProviderConnection.swift:251-306` has no version and `ConnectionReceiptStore.load` returns optional; `Transcriber.swift:249-260` uses `encoded.write(to:options:.atomic)`; config has no version. The history store's `version: 1` and typed `.unreadableExistingFile` are explicitly called new SD-001 choices. |
| SR-010 `WARN` (spec.md "accepted") | **Resolved** | Header and §2.3 call `spec.md` "the prior INT-009 contract" and cite commit `474f48d` (2026-10-30 00:02) and checkpoint `c1053c5` (19:55); `spec.md:3` still reads `AWAITING_INDEPENDENT_REVIEW; not spec-approved`, as disclosed. |
| SR-011 `WARN` (MV-006 not executable) | **Resolved** | MV-006a is the offline basis (T-001/T-005/T-007 over run-owned stores); MV-006b is a `CFFIXED_USER_HOME` run-owned profile with explicit `NOT RUN` fallback. I independently probed Foundation: `CFFIXED_USER_HOME=/tmp/… swift -e …` gave `HOME=/tmp/…` and `APP=/tmp/…/Library/Application Support`; plain `HOME=` did not. The claim is accurate. |
| SR-012 `WARN` (ASM-009 upgraded) | **Resolved as raised** | §7.1 now traces R-010 to DEC-060/DEC-068, says ASM-009 is a disclosed soft dependency whose consequence motivates the failure rule but does not source it, and marks the no-overwrite half as an SD-005 design constraint. ASM-009 remains `status: agent_derived` at `.hai/state.yaml:1137-1145`. Residual wording issue: SR2-007. |
| SR-013 `NIT` ("third view type" ambiguity) | **Resolved** | R-006 now forbids "a third state-driven page" and states a user-navigated History tab inside the one window is what DEC-061 adds. The §2.3 date/specificity reconciliation is genuine (prior `spec.md` R-002 literally says "no third idle/ready/history view"; DEC-061 is later and specific). NIT: §2.3 still says DEC-030's "two views" "still hold": SR2-008. |
| SR-014 `NIT` (T-009 "TextPaster's replacements") | **Resolved** | T-009 names `TextPasterTests` and its five retained methods. NIT: §10.2 still names "`MainPageIntegrationTests` variant table" rather than the actual method: SR2-010. |

## New findings

### SR2-001 — `SPEC_BLOCKER` — R-003 "every successful, non-empty transcription" contradicts §4.4/SD-006/T-003's cancelled/retired-session exception

**Spec location:** R-003 line 125; §4.4 lines 371–373 ("Never recorded: … a session that was shut
down or cancelled, and a transcript that returns after retirement"); SD-006 line 556
("cancelled/retired sessions record nothing"); T-003 line 637 ("shutdown/cancellation/retired-session
transcript creates no entry and no output").

**Authority/evidence:** `.hai/state.yaml:892-896` (`DEC-060`: "Save every transcription to history
always…"), `:467-474` (`H50`: "History saving always on"). No human record addresses a transcript
that returns after the session is cancelled/retired. The existing controller has a retirement guard
that returns before the output stage; §4.4 says such text "must not appear in history". R-003 is the
only normative save rule and is absolute: "every successful, non-empty transcription".

**Impact:** A builder following R-003 literally would store a late/cancelled transcript and violate
§4.4/SD-006/T-003. A builder following §4.4 would violate R-003. The conflict is about user text
being persisted, not cosmetic wording. It also weakens the R-003 → UC-001/002/013 and T-001/003/007
traces.

**Correction:** Scope R-003 to the live pipeline, e.g. "Echo shall attempt to save every successful,
non-empty transcription from a live session that has not been cancelled or retired before the output
stage…"; state that a transcript returning after retirement is not user-visible and records nothing.
Align §4.4/SD-006/T-003. No human decision is needed: the human's "every transcription" concerns a
completed dictation, and the existing guard already drops retired text.

### SR2-002 — `SPEC_BLOCKER` — R-009's global "only pasteboard write Echo performs" is contradicted by the preserved standard Edit-menu Copy that T-009 requires to keep passing

**Spec location:** R-009 line 131; §1 lines 81–83 ("Echo's app code performs no pasteboard write
other than the explicit tile Copy (R-009)"); §2.2 lines 146–148 ("R-009 states that rule globally");
§4.2 line 336 ("The only pasteboard write in Echo"); T-009 line 643 (requires `EchoMainMenuTests` to
pass); T-010 line 644 and G9 lines 873/884–885 (only `NSPasteboard` is grepped).

**Evidence (independently read):**
- `Sources/superwhisper/UI/EchoMainMenu.swift:95-99` adds an Edit-menu `Copy` item with
  `#selector(NSText.copy(_:))` and key equivalent `c`; `:100-104` adds `Paste` with
  `#selector(NSText.paste(_:))`. `NSText.copy(_:)` writes the pasteboard when invoked in a text
  field. The Edit menu is intentionally preserved so Cmd+V works in the setup text fields
  (`docs/SETUP.md:76`).
- `Tests/EchoTests/EchoMainMenuTests.swift:20-34` asserts the standard Edit menu clipboard commands,
  including `("Copy", "c", #selector(NSText.copy(_:)))`; `:9-17` asserts Paste. T-009 says
  `EchoMainMenuTests` must pass ("no assertion weakened").
- The Services `speakSelection` handler (`Sources/superwhisper/AppDelegate.swift:116-118`) is a
  **read** of the Service argument, so it is correctly not a write. That part of r1 SR-003 is
  resolved.
- G9/T-010 only grep for `NSPasteboard` in `Sources`; `NSText.copy(_:)` contains no `NSPasteboard`
  literal, so the gate cannot detect this second write path.

**Impact:** R-009 is false as written in the shipped app. A builder trying to satisfy it literally
would have to remove the standard Edit-menu Copy, breaking `EchoMainMenuTests`, T-009 and INT-009
preservation. A builder preserving the Edit menu violates R-009. The "only pasteboard write"
verification is also unable to prove the claim.

**Correction:** Scope the rule to Echo's own dictation/history feature code: "the only pasteboard
write initiated by Echo's dictation/history code is the explicit tile Copy." Disclose that the
standard Edit-menu responder-chain `Copy`/`Paste` in setup text fields is preserved, user-initiated
AppKit text editing, not an Echo feature write. Align §1/§2.2/§4.2/T-010/G9. Do not remove the Edit
menu. If the human's "only clipboard write" is intended to forbid standard text-field Copy too, that
is a human-owned conflict and must route through `hai-escalation-router`; the current context (H51
about dictation/history; README's "pasteable secure API-key field"; `EchoMainMenuTests`) supports
the scoping instead.

### SR2-003 — `WARN` — G9's "must be empty" commands exit 1 in the expected state, and the diff-scoped checks are vacuous once changes are staged

**Spec location:** G9 lines 871–890.

**Evidence (executed on the clean baseline):**
- `git diff -U0 -- Sources/superwhisper | grep -nE '^\+[^+].*\bcatch\b'` exits **1** (empty), which
  is the desired no-added-catch state but is a nonzero exit status.
- `grep -rn 'copiedToClipboard\|clipboard_only\|cmdv_fallback\|copyToClipboard\|pasteWithCommandV' Sources Tests`
  currently exits 0 with 45 baseline lines; after the change it should be empty, so the gate's
  passing state is exit **1** again.
- `git diff -U0` sees only unstaged tracked changes; `git ls-files --others` sees only untracked
  files. If the builder stages the modified/new source, both diff-scoped checks see nothing and
  pass vacuously, even with a new `catch`. `git diff --cached` is not checked.
- The baseline catch count/locations are correct (7, as listed).

**Impact:** A gate runner that records exit status can mark the expected state as failed, or pass
vacuously when changes are staged. Acceptance evidence could be wrong either way.

**Correction:** Use `! grep -qE …` / `test -z "$(grep …)"` and state that exit 0 is expected; use
`git diff HEAD -- Sources/superwhisper` (or combine `git diff` and `git diff --cached`) and a
`git status --porcelain`/`git diff --cached --name-only --diff-filter=A` check for new source, so
staged and unstaged additions are both inspected. Keep the exact seven-location assertion.

### SR2-004 — `WARN` — T-007's mapping claims UC-001…UC-013, but the described integration steps do not execute UC-004, UC-009, UC-010 or UC-012; T-003 also claims UC-004

**Spec location:** T-007 line 641 (mapping `R-001..R-010; F-001..F-008; UC-001..UC-013`); T-003 line
637 (mapping includes `UC-004`).

**Evidence:** T-007's scenario is dictation/no-PostEvent/typing-failure/store-failure → rendered
History → Copy → Clear → relaunch → corrupt store → post-Clear append. It does not seed 1000 entries
or test equal timestamps (UC-004), a read-only directory (UC-009), tab/setup preservation (UC-010),
or log privacy (UC-012). Those are covered by T-001 (UC-004/009), T-005/T-009 (UC-010) and T-010
(UC-012), so the suite as a whole is covered; T-007's range claim is what is inaccurate. T-003 is a
controller/feedback suite and does not exercise the store cap either.

**Impact:** The coverage matrix overstates what the integration gate proves; a reviewer could accept
UC-004/009/010/012 on T-007's word without the scenario being run.

**Correction:** Narrow T-007's mapping to the UCs it exercises (at least
UC-001/002/003/005?/006/007/008/011/013) or add the missing scenarios; remove UC-004 from T-003 and
leave it on T-001.

### SR2-005 — `WARN` — §10.2's "two dependency-struct literals" undercounts the fixture changes and omits a baseline test whose inline fixture changes

**Spec location:** §10.2 lines 714–717; `Tests/EchoTests/DictationControllerBehaviorTests.swift:231`,
`DictationFeedbackTests.swift:398`, `MainPageIntegrationTests.swift:700`,
`MainPageViewTests.swift:500` (inside `testReadyHintIsNonActionable`, `:460`); production
`Sources/superwhisper/DictationController.swift:270` and `:331`.

**Evidence:** There are **four** test `DictationDependencies(` literals, not two, plus the production
`.live` literal. `MainPageViewTests.swift:500` is a baseline test whose inline `outputText` fixture
returns `.init(method: .clipboardOnly, copiedToClipboard: true)`; its assertions are about
phase/action counts, so the change is fixture-only, but the ledger does not name it. The ledger is
the control that proves changes are limited to the three ledgered classes; an undercount is a real
test-integrity gap even when the individual change is benign.

**Impact:** A reviewer comparing the diff to the ledger would see unlisted fixture changes and
cannot tell whether they are benign or hidden assertion changes.

**Correction:** Name every affected fixture/literal and state that each is a fixture-only update
(no assertion weakening); remove the "two" count. Include `MainPageViewTests.testReadyHintIsNonActionable`
in the "all other affected files" list.

### SR2-006 — `WARN` — The production history seam through `DictationDependencies.live` / the `DictationController(transcribe:)` convenience init is not defined

**Spec location:** §3.2 lines 273–277 ("`makeController` forwards the store's append as the
controller's `recordTranscript` seam"); §6 lines 491–494 (`DictationDependencies { … recordTranscript … }`);
`Sources/superwhisper/DictationController.swift:266-279` (`DictationDependencies.live(transcribe:)`,
which has no store), `:331` (`dependencies = .live(transcribe: transcribe)`); `Sources/superwhisper/MainPageRuntime.swift:448-452`
(`makeController` currently uses `DictationController(transcribe: …)`).

**Evidence:** `MainPageRuntime.live()`'s `makeController` calls the convenience initializer, which
constructs `DictationDependencies.live(transcribe:)`; that factory has no `historyStore`. The spec's
§3.2 says `makeController` forwards the store, but the interface sketch and §3.1 do not say what
`.live`/the convenience init does for `recordTranscript`. If a builder adds a no-op or failure
default there, the production path silently misses history saving (R-003) or always reports a save
failure. The designated `DictationController` init at `:245-264` can take the full dependencies, so
this is fixable in the two listed files, but the contract should be explicit.

**Impact:** The production composition can diverge from the tested composition; `R-003`/`R-010` are
then untested on the actual launch path.

**Correction:** State that `MainPageRuntime.live`'s `makeController` constructs the designated
`DictationDependencies` with `recordTranscript: { await store.append(text: $0, recordedAt: $1) }`
(or injects the store into the convenience init) and that `DictationController(transcribe:)` either
takes the seam or is not used by production. Add a test that the production composition uses the
store, not a no-op.

### SR2-007 — `WARN` — R-010's no-overwrite clause is a normative SHALL sourced only from SD-005, and its "silently" wording is weaker than SD-005's "never"

**Spec location:** R-010 line 132; SD-005 line 555; §4.1 lines 320–325.

**Authority/evidence:** R-010's human authority column is `INT-018, DEC-060, DEC-068`; those support
"save only after commit" and "surface the failure", not "an unreadable file is never overwritten".
SD-005 says "never overwrite, disable Clear, surface the path, require manual move-aside" and "if
fail-closed is ever relaxed … explicit human sign-off rather than a silent SD revision". R-010 says
"never be **silently** overwritten, truncated or deleted (SD-005 design constraint)". The
parenthetical discloses the design source (r1 SR-012's requested option), but the clause remains in
the normative row and is weaker than SD-005. A builder could implement a non-silent "reset" that
satisfies R-010 but violates SD-005/§4.1/UC-008.

**Impact:** An untraced normative SHALL and a wording gap on the user's only copy of past text.
This is conservative/protective, so it is not a behavioral conflict like SR2-001/SR2-002, but it
does not meet the "every normative R-* traces to a real INT/DEC/INS" requirement.

**Correction:** Move the no-overwrite sentence out of R-010 into SD-005/§4.1 as a design constraint,
or keep it in R-010 with "never overwritten, truncated or deleted" and an explicit statement that it
is an SD-005 safety constraint not sourced from DEC-060/DEC-068. If it must be normative human
authority, there is no such record and it would need escalation; the current fail-closed behavior is
already supported by the SD/§4.1 design.

## NITs

| ID | Location | Source/evidence | Impact | Correction |
|---|---|---|---|---|
| SR2-008 | §2.3 line 186: "`DEC-030` … still hold" | `.hai/state.yaml:695-699` DEC-030 says the main page has **two** views; the History page is literally a third view. DEC-061 is later/specific, so this is not a human conflict. | The reconciliation is genuine but the wording is literally false; a reader could think DEC-030 was not modified. | Say "DEC-030's two **state-driven** views remain; DEC-061 adds a user-navigated History tab" and keep the no-third-state-driven-page rule in R-006. |
| SR2-009 | §3.1 lines 239–241 vs 248–249 | Item 1 puts `HistoryProjection` in `TranscriptionHistory.swift`; item 4 says AppState/AppStore "add … `HistoryProjection`". | Minor ownership ambiguity for the builder. | Say the type lives in `TranscriptionHistory.swift`; `AppState` owns a `history: HistoryProjection` property and the reducer transitions. |
| SR2-010 | §10.2 line 712 | The row names "`MainPageIntegrationTests` variant table"; the actual method is `testUC008UC009FailureAndOutputFallbackRemainVisibleWithoutFullSetup` at `Tests/EchoTests/MainPageIntegrationTests.swift:558` (cases at `:559`, expected strings at `:585`). | The test-integrity ledger should name the method it authorizes changing. | Name the method and list the retained case-row slots. |
| SR2-011 | Evidence artifact line 59 | Table says line 1478 = `seq 1477`; decompressed line 1478 is `seq 1476` (`{"seq":1476,"time":1793404035378,"type":"user/message"}`). Other rows (1480=1478, 1481=1479, 1482=1480, 1484=1482) are correct; the reproduce command and the human selection are exact. | Provenance table has an off-by-one seq for the H51 row; the selection evidence itself is unaffected. | Correct the seq to 1476 (or label the column as decompressed line index). |
| SR2-012 | G7 line 856 | `swift test --list-tests` is deprecated per `AGENTS.md` ("List available tests: `swift test list` (`swift test --list-tests` is deprecated)"). Both commands returned 269 here. | Deprecated invocation may disappear; the repo already has the supported command. | Use `swift test list \| grep -c 'EchoTests\.'`. |
| SR2-013 | §2.2 line 158 | Says "INT-013 (`DEC-049..DEC-054`): preserved via R-012"; R-012 cites only DEC-049/050/051. DEC-052/053/054 are install/runbook/release records not touched by this run. | Overbroad range could imply this run owns release/runbook decisions it does not. | Say DEC-049/050/051 are preserved by R-012; DEC-052/053/054 are untouched historical/release records outside this run. |
| SR2-014 | R-011 line 133 | Authority range `DEC-035..DEC-043` includes DEC-037 (Test), while the row says the advisory Test is preserved by R-012. R-011 may preserve the Test **UI** as part of the setup page. | Duplicate/ambiguous trace; a builder could think the advisory behavior is R-011's. | Clarify "R-011 preserves the setup Test control as part of the page; the advisory behavior is R-012 (DEC-049)". |
| SR2-015 | G10 lines 901–904 | G10 names README/SETUP removal of `Cmd+V`/clipboard-only and the `clipboard_only` troubleshooting rows, but the docs also say `README.md:45` and `docs/SETUP.md:205` "polling/clipboard-only dictation may remain available", `SETUP.md:459/474` `method=clipboard_only` rows, and `README.md:185` "clipboard instead of typing". T-010's "no doc promises a fallback" covers them, but G10's list is incomplete. | A builder following only G10's examples could leave stale fallback promises. | Enumerate all current doc locations (README 15/45/185; SETUP 25/205/459/474; troubleshooting 33) and require the T-010 "no fallback promise" check. |

## Verified trace coverage (R → authority)

| R | Human authority (`.hai`) | Independent judgment |
|---|---|---|
| R-001 | INT-018, DEC-059 (`:878-891`) | Supported: 1000 entries, full text, no truncation. H50 line 472. |
| R-002 | DEC-062 (`:901-905`) | Supported: newest-first by time, FIFO drop at cap. H49 line 463. |
| R-003 | DEC-060 (`:892-896`) | **Contradicted** by §4.4/SD-006/T-003's cancelled/retired exception (SR2-001). The "attempt / store only if accepted" part resolves SR-002. |
| R-004 | DEC-060 (`:892-896`) | Supported: Clear removes the entire history. |
| R-005 | INT-018, DEC-059 (`:878-891`) | Supported: persisted history read at launch, survives relaunch. H49/H50 "history"/"save". |
| R-006 | DEC-061, DEC-036, DEC-035, DEC-030 | Supported after the date/specificity resolution: DEC-061 (`:897-900`) is later/specific and adds a tab; DEC-036 (`:715-719`) forbids an idle/ready view; DEC-035 (`:710-714`) keeps recording in the HUD. NIT SR2-008. |
| R-007 | DEC-068 (`:906-911`) | Supported: insertion-unavailable → history kept when accepted, told saved, no clipboard; store failure defers to R-010. F-002/UC-002/UC-013/SD-008 consistent. |
| R-008 | INT-014 DEC-055 (`:862-865`), DEC-066 (`:866-871`) | Supported: no automatic dictation pasteboard write, no Cmd+V/clipboard fallback. |
| R-009 | DEC-069 (`:912-916`), INT-014 DEC-067 (`:872-876`) | Tile Copy behavior supported. The global "only pasteboard write" is **contradicted** by the preserved Edit-menu Copy (SR2-002). The Services `speakSelection` read is correctly not a write. |
| R-010 | INT-018, DEC-060, DEC-068 | Supported for "saved only after commit" and failure surfacing. The no-overwrite clause is an SD-005 design constraint with a weaker "silently" wording (SR2-007). |
| R-011 | INT-009 DEC-029..DEC-032, DEC-035..DEC-043; INT-010 DEC-034 | Supported for page/HUD/lifecycle/no-Speak preservation. DEC-037 pointer NIT SR2-014. |
| R-012 | DEC-049, DEC-050, DEC-051 (`:822-836`) | Supported exactly: advisory Test, persisted receipt, activation permission re-read. |
| R-013 | INT-005 DEC-020/DEC-021/DEC-022 (`:604-615`) | Supported. The docs to update exist (README 15/45/185; SETUP 25/205/459/474; troubleshooting 33). NIT SR2-015. |
| R-014 | INS-009 (`:922-925`), DEC-070 (`:917-920`) | Supported: issue #8 is OPEN, milestone v1.0.0, label enhancement; body matches; no mutation. Issue #9 is the later amber-ember issue. |

No normative `R-*` is entirely untraced. The defects are the two absolute over-broad statements
(SR2-001/R-003, SR2-002/R-009) and the R-010 SD-sourced no-overwrite clause (SR2-007).

## Sensitive-area checks

- **R-003/R-007/R-010 conditional save+claim:** the store-failure path is now coherent: R-003
  attempts, R-010 forbids a saved claim on failure, R-007 conditions the "saved to history" message
  on acceptance, F-008/UC-013/SD-008 define the combined insertion-unavailable + store-failure
  status (both facts, no "saved to history", no "copied"), and T-003/T-004/T-007 assert it. The
  remaining R-003 absolute is the retired/cancelled case (SR2-001).
- **R-009 vs DEC-069/DEC-067/INT-018/Services read:** the tile Copy and the Services read are
  correct; the global "only pasteboard write" is false because of the preserved Edit-menu
  `NSText.copy(_:)` (SR2-002). The gate only greps `NSPasteboard` and cannot see it.
- **`fileURL` in snapshot/projection/banner:** `TranscriptionHistorySnapshot.fileURL` and
  `HistoryProjection.fileURL` are present, set on every path including `.unreadable`, and T-005
  asserts the rendered banner contains the injected run-owned path; MV-006a/MV-006b are executable
  (CFFIXED probe verified). No remaining defect.
- **§2.2 H51/issue #9:** exact selection verified; state has INT-015/016/017/019 absent and INT-009
  active; issue #9 is the amber-ember issue created 2026-10-31T00:13:59Z after the 19:55 checkpoint.
  The "already reflected" claim is gone. NIT on the evidence table's seq column (SR2-011).
- **§2.3 INT-009/DEC-061 tab:** genuine wording/date resolution. Prior `spec.md` R-002 literally
  says "no third idle/ready/history view" (verified at `spec.md:145`); DEC-061 is later and
  specific; DEC-036 forbids an idle/ready view rather than a user-navigated tab; DEC-035 keeps
  recording in the HUD. No human conflict, no escalation. NIT on the literal "DEC-030 still hold"
  (SR2-008).
- **INT-014 scope:** implements DEC-055/DEC-066/DEC-067 for dictation output and the tile Copy;
  explicitly does not claim INT-014 complete, does not close issue #4, and leaves other clipboard
  behavior untouched. Issue #4 is still OPEN (verified). Good.
- **INT-013 preservation:** R-012 cites DEC-049/050/051; the advisory Test, receipt and activation
  refresh are preserved. DEC-052/053/054 are release/runbook records not changed. NIT SR2-013.
- **Issue #8 disposition:** verified `OPEN`, title, milestone `v1.0.0`, label `enhancement`, body
  states the desired behavior. No issue was created/mutated/closed by this review.
- **G9 catch baseline:** 7 pre-existing catches verified at the exact locations; the diff-scoped
  check is the right replacement for r1 SR-005. WARN SR2-003 on gate mechanics.
- **G7 baseline:** `swift test list` and `swift test --list-tests` both discovered **269** methods
  (exit 0). The spec's >269 requirement is satisfiable via the listed new tests; SD-015's retain-name
  policy was checked against the actual baseline: the five `TextPasterTests` names,
  `DictationFeedbackTests.testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle`,
  `DictationControllerBehaviorTests.testGivenClipboardOnly...`,
  `DictationControllerBehaviorTests.testGivenValidHold...`,
  `MainPageViewTests.testTypedRuntimeOutcome...`,
  `DictationFeedbackTests.testSuccessfulSession...` and `testActualTwoSession...` all exist; the
  nonexistent `testTerminalEmptyFailureAndInsertionOutcomesSurviveIdle` is absent.
- **Layout gates:** the 640×560 assertions exist at `Tests/EchoTests/MainPageViewTests.swift:330,369,374,414`;
  the `EchoMainMenu` Edit-menu tests exist at `EchoMainMenuTests.swift:9-34` (the R-009 conflict).
- **ASM/SD discipline:** ASM-009 is `agent_derived` and not upgraded; ASM-L1/L2 are disclosed
  spec-local assumptions; SD-* are scoped/reversible. The R-010 no-overwrite clause is the one
  residual SD-as-normative wording (SR2-007).

## Scope/authority integrity

- Worktree verifier: matching source_root/worktree/branch/base; `source_changes: []` before and
  after this audit.
- `.hai/state.yaml` sha256 `02aacad…` and `captured_through: seq-1482` unchanged; validator exit 0.
- `git status --short` contains only the new spec and the Lead evidence directory; `git diff --stat`
  and `git diff --cached --stat` are empty. No code, test, `.hai`, `spec.md`,
  `docs/speak-with-echo-spec.md`, README/SETUP/AGENTS or devlogs edit by this reviewer or the writer.
- No GitHub issue was created, edited, closed, commented on or milestone-mutated. #8 OPEN in
  v1.0.0; #4 OPEN; #9 OPEN (amber-ember); #5/#6/#7 exist OPEN.
- No release, tag, DMG, install, re-sign, TCC reset, `launchctl`, login-item, PR or push action.
- The only file this reviewer created is this report under ignored `logs/hai-build-loop/INT-018/`.

## Commands actually run (cwd = worktree unless noted)

1. `python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root <worktree>`
   → matching identity, state sha `02aacad…`, `source_changes: []`.
2. `cd .hai && npm run validate-state -- state.yaml` → valid counts (above), exit 0.
3. `npm --prefix <worktree>/.hai run validate-state -- <worktree>/.hai/state.yaml` → same, exit 0.
4. `shasum -a 256 .hai/state.yaml docs/transcription-history-spec.md logs/.../spec-review-r1.md docs/evidence/.../prior-session-h51-resolution.md`
   → `02aacad…`, `35829cb…`, `3b5e125a…`, `422200c…`.
5. `git status --short`, `git diff --stat`, `git diff --cached --stat`, `git rev-parse HEAD`,
   `git branch --show-current` → only `?? docs/evidence/INT-018/` and
   `?? docs/transcription-history-spec.md`; empty diffs; `c1053c5…`; `hai/INT-018-transcription-history`.
6. `grep -n 'captured_through' .hai/state.yaml` → `seq-1482` at line 9.
7. `zstd -dc <prior session>/session.v4.jsonl.zstd | sed -n '1481p' | python3 -c …` → exact
   `{"answers":[{"id":"which_9","selected":["INT-019 — feedback triage workflow (Recommended)"]}]}`.
8. `… sed -n '1478p'` → `{"seq":1476,"time":1793404035378,"type":"user/message"}`; `… '1480p'` →
   `tool/call` `ask_user_question` with `INT-019`/`INT-009`/`Both`; `… '1482p'` → `step/end`;
   `… '1484p'` → `seq 1482`, assistant text
   "Got it — INT-019 it is. Executing: history issue + milestone, then pruning/updating the checkpoint."
9. `grep -c 'id: INT-0…'` / intent listing → INT-015/016/017/019 count 0; INT-009 active; INT-014
   and INT-018 active.
10. `gh issue view 8/9/4 --json …` and `gh issue list --state all` → #8 OPEN title
    `feat: transcription history with per-tile copy buttons`, milestone v1.0.0, enhancement,
    createdAt `2026-10-30T23:48:38Z`; #9 OPEN `feat: amber-ember palette for the recording HUD`,
    createdAt `2026-10-31T00:13:59Z`; #4 OPEN; #5/#6/#7 OPEN.
11. `grep -rnE '\bcatch\b' Sources/superwhisper` → 7 lines at the exact baseline locations;
    `grep -rn 'NSPasteboard' Sources/superwhisper` → 3 baseline lines
    (`DictationController.swift:127`, `MainPageRuntime.swift:519`, `AppDelegate.swift:116`).
12. `git diff -U0 -- Sources/superwhisper | grep -nE '^\+[^+].*\bcatch\b'` → exit 1, empty;
    `git ls-files --others … | while … grep` → exit 0, empty;
    `grep -rn 'copiedToClipboard\|…' Sources Tests` → exit 0, 45 baseline lines. (G9 baseline
    mechanics; WARN SR2-003.)
13. `swift test list` and `swift test --list-tests` → exit 0, 269 discovered `EchoTests.` methods
    each. (This built the test target; `.build` is git-ignored. No source/test edit.)
14. Test suite existence: `grep -rln 'class <Suite>' Tests/EchoTests` for all G2–G6 suites →
    all exist (`TranscriptionHistoryStoreTests` is new; all others found).
15. Method existence loop over the §10.2 ledger names → the five TextPasterTests, the real
    DictationFeedback method, `testGivenClipboardOnly…`, `testGivenValidHold…`,
    `testTypedRuntimeOutcome…`, `testSuccessfulSession…`, `testActualTwoSession…` exist;
    `testTerminalEmptyFailureAndInsertionOutcomesSurviveIdle` does not.
16. `nl -ba Tests/EchoTests/DictationControllerBehaviorTests.swift | sed -n '37,75p'` → status at
    line 66 exactly `"Status: transcription copied; output via unicode"`; line 67
    `"Status: ready - hold right option"`.
17. `nl -ba Sources/superwhisper/ProviderConnection.swift | sed -n '245,310p'` and
    `nl -ba Sources/superwhisper/Transcriber.swift | sed -n '240,270p'` → no version field;
    optional receipt load; `Data.write(…, options: .atomic)`; spec's §3.1/SD-001 accurate.
18. `sed -n '1,12p' spec.md`, `git log --format='%h %ad %s' -- spec.md`, `… -- .hai/state.yaml`,
    `git log -1 --format=… HEAD` → spec.md `474f48d` 2026-10-30 00:02; state `c1053c5` 19:55; header
    `AWAITING_INDEPENDENT_REVIEW; not spec-approved`.
19. `grep -rn 'NSPasteboard.general\|AXIsProcessTrusted\|CGPreflightPostEventAccess\|AVAudioRecorder\|SMAppService\|launchctl' Tests/EchoTests`
    → only `launchctl` string fixtures in `LaunchAtLoginTests` (no execution) and an `SMAppService`
    comment; no real pasteboard/TCC/audio calls.
20. `nl -ba Sources/superwhisper/UI/EchoMainMenu.swift | sed -n '85,115p'`;
    `nl -ba Tests/EchoTests/EchoMainMenuTests.swift | sed -n '1,40p'` → standard Edit-menu Copy
    with `NSText.copy(_:)`; tests assert it. (SR2-002.)
21. `env CFFIXED_USER_HOME=/tmp/… swift -e 'import Foundation; …'` → `HOME=/tmp/…`,
    `APP=/tmp/…/Library/Application Support`; plain `HOME=/tmp/…` → `HOME=/Users/rawhad`,
    `APP=/Users/rawhad/…`. Confirms MV-006b.
22. `grep -rn 'DictationDependencies(' Sources Tests` → production `DictationController.swift:270`,
    tests `DictationControllerBehaviorTests.swift:231`, `DictationFeedbackTests.swift:398`,
    `MainPageIntegrationTests.swift:700`, `MainPageViewTests.swift:500`; §10.2 says "two" (SR2-005).
23. `grep -n '640\|560' Tests/EchoTests/*.swift` → the 640×560 assertions exist at
    MainPageViewTests:330/369/374/414.
24. `nl -ba docs/evidence/.../prior-session-h51-resolution.md | sed -n '55,66p'` → seq table; line 59
    claims 1477 for the line-1478 record (actual 1476). NIT SR2-011.
25. `git check-ignore -v logs/hai-build-loop/INT-018/x.md` → `.gitignore:9:/logs/`.
26. Re-ran `git status --short` / `git diff --stat` after the audit → only the spec and evidence
    directory; diffs empty.

I did **not** run the full `swift test` suite or `swift build`; the audit is read-only and the
spec's own G1/G7 are the build-loop execution gates. `swift test list`/`--list-tests` independently
establish the 269 baseline. No full-suite PASS is claimed from this review.

## Verdict and routing

**`FAIL`.**

- `SPEC_BLOCKER` **SR2-001** (R-003 retired/cancelled contradiction) and **SR2-002** (R-009 global
  claim vs preserved Edit-menu Copy) must be fixed and re-reviewed. Both are writer-fixable without
  a human decision under the current human context; SR2-002 would become a `HUMAN_ESCALATION` only
  if the human's "only clipboard write" is intended to forbid the standard text-field Edit menu.
- The five `WARN`s (SR2-003…SR2-007) should be folded into the next draft; SR2-003/SR2-006 are the
  most important because they affect gate executability and production composition.
- The eight `NIT`s are editorial/ledger precision; none alone controls the verdict.
- All fourteen r1 findings are resolved at the point raised; this FAIL is not a re-report of r1.

— Reviewer, SPEC_REVIEWER independent pass, session `session-8b477f33-0abf-4948-8d48-b06deba89da4`
