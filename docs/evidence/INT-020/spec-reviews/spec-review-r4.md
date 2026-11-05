# INT-020 — independent spec review, round 4

Reviewer role: SPEC_REVIEWER (round 4, independent). Artifact reviewed: `docs/dictation-shortcut-spec.md`,
draft 3 / revision 3c, **942 lines**, sha256 `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`
(re-verified with `shasum -a 256`). Worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`, branch
`hai/INT-020-dictation-shortcut`, base commit `9a268e5442a35285aad2f26ac46689427d019633`. I did not write this
draft: every `.hai` quotation, code pin, test count and gate result below was re-derived from the worktree's
`.hai/state.yaml`, from the base-commit sources/tests, or from a command I ran. Nothing repeats a writer claim
unverified.

**Precondition (green).** `python3 …/worktree.py verify --worktree-root <worktree>` exits 0 with the four identity
fields matching the workspace record and `"source_changes": []`:

```json
{
  "source_root": "/Users/rawhad/1_Projects/personal_projects/superwhisper",
  "worktree_root": "/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut",
  "branch": "hai/INT-020-dictation-shortcut",
  "base_commit": "9a268e5442a35285aad2f26ac46689427d019633",
  "source_changes": []
}
```

Artifact pins, all verified by me:

| Item | Observed | Spec claim | Match |
|---|---|---|---|
| spec sha256 / lines | `4c3a790c…2d87` / 942 | same | yes |
| `.hai/state.yaml` sha256 / lines | `9c427a0c…fad` / 1365 | same | yes |
| validator | `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions` | same | yes |
| `snapshot.captured_through` | `session-6efac402-fdb9-406f-9935-0ca902b6af06#question-int020-spec-conflicts` | same | yes |
| checkpoint delta vs `HEAD` | `git diff --numstat HEAD -- .hai/state.yaml` = `23 1`, 3 hunks | "exactly one checkpoint delta … `23 1`" | yes |
| delta content | `captured_through` + `H60` (`state.yaml:527-533`) + `DEC-079` (`:1011-1017`) + `DEC-080` (`:1018-1023`); nothing else | same | yes |
| frozen blocks | `INT-020` statement/evidence, `H46`/`H54`/`H55`/`H56`, `DEC-071`…`DEC-075` byte-identical between `9a268e5` and the worktree | same | yes |
| base copy | `git show 9a268e5:.hai/state.yaml` = `ee7d271c…`, 1343 lines, `captured_through: 8afa6282…`, 69 decisions | same | yes |
| source copy (reconciled) | `d9edfe8f…`, 1523 lines, `captured_through: seq-203`, contains `H58` (`:534`) and `DEC-078` (`:1046`), no `H60`/`DEC-079`/`DEC-080` | "already assigns two of the identifiers … to another intent's records" | yes |

```
VERDICT: PASS
```

No `HUMAN_ESCALATION`, no `SPEC_BLOCKER`. All 14 round-3 findings are genuinely resolved, and none of the fixes
introduced a distinct defect or weakened a requirement, test or gate. One new `WARN` (`SR4-W01`) is a build-time
state-update hazard that is bounded, non-normative and does not make the contract unsatisfiable; seven `NIT`s are
documentation/precision items. Both round-2 escalations remain settled by `H60`/`DEC-079`/`DEC-080` and are not
re-opened.

---

## HUMAN_ESCALATION

**None.** Checked, not assumed:

- `SR2-001` (exactness vs `DEC-071`'s "keeps today's behaviour") is settled by `DEC-079` (`state.yaml:1011-1017`,
  evidence `[H55, H60]`), whose text matches the spec's §2.1 quotation verbatim (I diffed it programmatically).
  `H60` (`:527-533`) carries the verbatim selection `q-exactness: "Exact match everywhere (Recommended)"`. §10
  (722-735) retains `ESC-001` as history and no longer argues a conflict.
- `SR2-002` (`fn` bindable) is settled by `DEC-080` (`:1018-1023`, evidence `[H54, H60]`, selection
  `q-fn: "Allow fn to be bound (Recommended)"`). `R-002` (319), `SD-002` (705), `SD-005` (708), §5.2 (429-434),
  §8 (550-551) and §10 (737-742) implement key code 63 and present Caps Lock's exclusion as the human-approved
  limit `DEC-080` states.
- The reset control (`R-010`/`SD-009`), the capture mechanics (`R-004`/`SD-008`) and the string list
  (`R-007`/`SD-011`) are marked agent-owned in §3's Authority column (311-314) and are disclosed choices, not
  unresolved human questions.

I found no new genuinely human-owned choice. Escalating a technical finding below would be manufacturing an
escalation.

---

## SPEC_BLOCKER

**None.** I re-derived the r3 blocker's whole chain and could not construct a requirement the spec both mandates
and makes unrealizable.

- `R-007` (324) requires the idle status line to name the effective binding; `AppBehavior.runtimeText`
  (`AppState.swift:184-210`, string at `:199`) is the only producer; its only production call site is
  `AppStore.swift:299`, inside `updateDerivedTexts` (`:285-300`). The draft now names that function as changed
  (§4.1 AppStore row, 367), adds one argument at `:299`, and lists the site in §11.1 (778). A defaulted third
  parameter keeps `AppBehaviorTests.swift:37`/`:46` compiling (verified: those are the only other callers).
- The change list's other "stays untouched" cells were checked against what the requirements force:
  `reconcileController`'s `makeMonitor` call at `MainPageRuntime.swift:295` is covered by the change column
  ("monitor built from `state.activeDictationShortcut`"); `AppRefreshSnapshot`'s nine fields genuinely need no
  change under option (b); `PersistedConfig` sites, four `MainPageDependencies` sites, three monitor fixtures and
  `SetupReadiness` sites all compile under the documented defaulted parameters (all re-enumerated below).

The one state-update seam that is genuinely under-specified is `SR4-W01` (WARN); it has working, if lossy,
realizations inside the stated "untouched" boundary, so it does not rise to a blocker.

---

## WARN

### SR4-W01 — The `dictationShortcutChanged` success arm's `ProviderSetupState` update is unspecified, and both obvious realizations regress the setup page (Gemini "Connected" receipt, or the unsaved draft)

**Spec location/IDs.** §4.1 AppStore row (367, "reducer arm (observe saved config, force one rebuild, clear/set the
failure)"); §4.1 SetupState row (369, "Stays untouched: `SetupBlocker`, blocker ordering, **`ProviderSetupState`**");
`SD-013` (716), §5.4 (467) — the effective binding is read from `setup.saved`; `F-001` (481-483); `T-007` (763,
`testShortcutChangedReducerForcesOneRebuildAndObserversConfig`); `R-011` (328, "Existing behaviour shall be
preserved") and its INT-009 summary row (287) which includes "setup Test receipt".

**Code evidence.** `state.setup.saved` must change for the new binding to take effect: `MainPageRuntime.swift`
builds the monitor from `state.activeDictationShortcut`, and `SD-013`/§5.4 define that projection as
`setup.saved?.dictationShortcut.effective ?? .rightOption`. `ProviderSetupState.saved` is `private(set)`
(`SetupState.swift:39`), so the AppStore arm can only use an existing mutating method:

- `observeSaved(_:authContext:)` (`SetupState.swift:81-99`). With the defaulted `authContext: nil`, for a Gemini
  config it takes `if config?.provider == .gemini, authContext != observedContext` (`:94`) — the stored
  `authContext` is non-nil after launch (`observeSavedSettings` mints it, `MainPageRuntime.swift:176-190`) — so it
  sets `authContext = nil`, increments `authRevision`, and sets `connection = .untested` (`:95-97`). The
  just-restored/persisted "Connected" receipt (`DEC-037`) disappears after recording a shortcut until the user
  tests again. For OpenAI the call is clean.
- `savedSettings(_:)` (`:101-109`) always does `draft = SetupDraft(config:)` (discarding unsaved setup edits),
  `saveFailure = nil`, and `invalidateConfig()` (`connection = .untested`) for every provider.

Neither method is named by the spec, and passing the current `authContext` is impossible from `AppStore.swift`
because `authContext` is `private` (`SetupState.swift:45`) and the event carries only a `Result<AppConfig, …>`.

**Impact.** A user who records a shortcut on a Gemini setup silently loses the "Connected" badge (and any Test
in-flight identity); a user with unsaved setup-field edits may lose them if the builder picks `savedSettings`.
`T-007`'s planned assertion ("observes config") does not pin the draft, the connection receipt or the auth context,
so the regression would ship green. No requirement is contradicted (R-011's preservation promise is scoped to
installs that never open the capture control), but this is an undisclosed side effect of an under-specified state
update.

**Concrete correction (bounded).** In §4.1, replace the AppStore parenthetical with the exact update and relax the
SetupState "Stays untouched" cell: either (a) add one mutating seam on `ProviderSetupState` — e.g.
`mutating func observeShortcutSaved(_ config: AppConfig)` that assigns `saved` and touches nothing else — and name
it in §4.1/§8; or (b) have `setDictationShortcut` re-observe (`await observeSavedSettings()`, which re-mints the
Gemini `authContext`) and keep the new event only for the failure surface, adjusting `F-001`/`SD-007`'s ordering.
Either way, extend `T-007` with one assertion that a dirty draft and a `.connected` receipt survive a shortcut
save (and a Gemini authContext is not reset).

---

## NIT

- **SR4-N01 — R-007's "every user-facing string" reaches two VoiceOver accessibility labels that still name right
  Option, and they are outside the five-string list and the ledger.** `identify(_:_:_:)` sets
  `view.setAccessibilityLabel(name)` (`EchoWindowController.swift:437-440`), and the draft makes the subtitle and
  ready hint dynamic, but their accessible names remain `"Right Option dictation guidance"`
  (`EchoWindowController.swift:339`) and `"Right Option dictation instruction"` (`:396`). After binding ⌘⇧D,
  VoiceOver reads "Right Option …" over a subtitle that says "Hold ⇧⌘D …". `R-007`'s em-dash list (324) can be read
  as exhaustive (and `R-001` freezes exactly those), so a literal builder leaves the stale labels; no test asserts
  them. Either scope R-007 to the visible five categories and say the accessibility labels stay as-is, or add the
  two label updates to §4.1's EchoWindowController row (no ledger row is needed: no test asserts them).
- **SR4-N02 — the concrete §8 sketch contains the family-B literal it forbids.** Line 541's comment ends
  "…never the `maskCommand` literal (C-001)", and C-001 (338) makes that token forbidden in code and comments in
  every scanned file. §8 is labelled "non-normative but concrete", so a builder copying the sketch into
  `DictationShortcut.swift` turns `T-009`/G3/G5.4 red for a reason C-001 itself created. Reword the comment to
  "no forbidden flag literal (C-001)" (or drop the parenthetical). Residual of SR3-W01; the rule text itself is
  correct.
- **SR4-N03 — G2 demands exact suite sizes while §11 says "minimum" and G4 says "≥".** §11 (751-753) says "47 new
  methods minimum", but G2 (856) requires "`Executed <n> tests` with `n` equal to the number of methods in the
  suite (T-001: 9, T-002: 8, T-003: 6, T-008: 6)". A builder who adds a fifth `ShortcutReservedClassifierTests`
  method while stabilizing (allowed by "minimum" and by G4's `≥`) fails G2. Change G2 to `≥ 9/8/6/6` with
  `0 failures`, or state that these suites must contain exactly the listed methods.
- **SR4-N04 — R-010's Reset control has no automated assertion of its UI action.** `T-004`'s
  `testShortcutResetOmitsField` covers the persistence path (`save(dictationShortcut: nil)`), but no listed method
  drives the card's "Reset to default" control and asserts `onShortcutReset`/the rendered default. `R-010` (327) is
  agent-owned, and `MV-004` covers it manually; add the assertion to `T-006`'s
  `testCaptureRecordingStateAndCancelRestore` (or a stated manual-only note) so the visible control is not untested.
- **SR4-N05 — §5.2's cross-wired-token rule has no test assertion.** The N10 fix makes `"modifier_keys":
  ["command"]` and `"modifiers": ["option_right"]` hard `.unreadable` cases (§5.2, 429-434), but `T-004`'s six
  methods only say "unusable value". Add the two cross-wired cases to
  `testUnusableShortcutFieldIsReportedAndLeftUntouched` (one decode → `.unreadable` assertion each).
- **SR4-N06 — §4.1 does not name `AppConfig.init(persisted:)` or the defaulted `AppConfig` parameter.** The row
  (365) says only "`AppConfig.dictationShortcut`". The field must be mapped in
  `AppConfig.init(persisted:)` (`Transcriber.swift:69-81`, the only load mapping) for `R-005`'s restore, and the
  memberwise init (`:45-67`) needs a defaulted `dictationShortcut:` so the **55** `AppConfig(…)` construction sites
  (e.g. `AppStoreFlowTests.swift:467`, `MainPageStateTests.swift:44/62/154`, `ProviderConnectionTests.swift:38`,
  `MainPageViewTests.swift:798`) keep compiling with no ledger entries. Say both explicitly, as the draft already
  does for `PersistedConfig` and `SetupReadiness`.
- **SR4-N07 — the capture source's `Bool` result has no defined false case.** §4.2 (384) and §8 (644) declare
  `start(onEvent:) -> Bool`, while §5.3's capture row (456) says "no failure path; an unfinished capture simply
  stays pending". If `start` returns false (no local monitor), the recording state must not be entered; the spec
  does not say what the card shows. State the false branch (stay out of the recording state, render the existing
  typed failure/detail, or make `start` non-returning).

---

## r3 finding resolution table (all 14)

Statuses: **R** = resolved, **R\*** = resolved with a residual NIT. Every row was re-checked against the file and
the code, not against the draft's disposition table.

| Finding | r3 severity | Status | Evidence in revision 3c / worktree |
|---|---|---|---|
| SR3-001 | SPEC_BLOCKER | **R** | §4.1 AppStore row (367) now names `updateDerivedTexts` (`AppStore.swift:285-300`) and its one added argument at `:299`; AppState row (368) adds the defaulted `shortcut:` parameter at `AppState.swift:184`; §8 (678-679) shows the signature; §11.1 (778-779) lists the call site and marks `AppBehaviorTests:36-56` compile-only; `T-007` (763) and `AppStoreFlowTests:65` align on "Status: ready - hold right Option". Code pins re-verified: `AppState.swift:108/144-154/184/199`, `AppStore.swift:285/299`, `EchoWindowController.swift:222`, and `AppBehavior.runtimeText` has exactly one production caller (`:299`). No snapshot field is added, so `AppRefreshSnapshot` (9 fields) and the `snapshot(...)` helper genuinely need no change. |
| SR3-W01 | WARN | **R\*** | `C-001` (338) adds the hard token rule; §3.1 (344-355) states the guard's mechanics and the token-free encoding; §4.1's `DictationShortcut.swift` row (363) repeats the rule; §8 (541) sketches the `NSEvent.ModifierFlags` → `CGEventFlags` mapping. Verified against the guard: family B is exactly those six tokens (`PasteboardInvariantTests.swift:133-139`), normalization strips only whitespace/newlines (`:251-262`, `whitespaceFree` `:264-266`), product scans pass `exempt: []` (`:568`), only the guard file is exempt in the test target (`:700`, `:708`), and `testNoClipboardMediatedPasteOrDynamicDispatchVectorExists` spans `:672-715`. The prescribed encoding is workable and token-free: `NSEventModifierFlagCommand = 1 << 20 = kCGEventFlagMaskCommand`, `NSEventModifierFlagFunction = 1 << 23 = kCGEventFlagMaskSecondaryFn` (SDK `NSEvent.h:171-175`, `CGEventTypes.h:87-92`), same for option/shift/control; `grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests` hits only the guard (its table and two probes). Residual: the §8 comment itself contains the literal → SR4-N02. |
| SR3-W02 | WARN | **R** | `SD-005` (708), §4.1's HotkeyMonitor row (364) and §8 (657-659) now widen the tap and `NSEvent` filters to the bound key code **plus** 58/61/59/62/56/60/55/54/63 — exactly the eight sided modifiers plus `fn` 63 (verified against the base filters at `HotkeyMonitor.swift:145-151`/`:166-172`, tap mask `:60`, poll `:175-187`/`:237-240`). The base does receive every `flagsChanged` event before its per-key filter, and a same-flag sibling now arrives as an event, so `R-003`'s exact begin is evaluated on event-observed sided state; the 35 ms poll remains the fallback. `R-003` (320) is unchanged and no weaker. Residual observation-window caveat for pre-held keys is the already-disclosed `ASM-003` (695), not a contradiction. |
| SR3-N01 | NIT | **R** | `R-001` (318) now scopes byte-identity to "the five strings enumerated in R-007's first sentence"; the HUD hint and History empty state live in R-007's later sentences and are explicitly binding-neutral (324), with their own §4.1 rows (372-373) and `R-011` delta (328). |
| SR3-N02 | NIT | **R** | §11.1 (779) is corrected: "compile-only … no expectation in this 6-method suite changes; the idle-line assertion is `AppStoreFlowTests:65`". Verified: `AppBehaviorTests` has exactly 6 methods (`:6/16/26/36/45/59`), the `runtimeText` calls are at `:37`/`:46`, and they assert the missing-config and accessibility-fallback strings. `SD-011` (714) repeats the compile-only status. |
| SR3-N03 | NIT | **R** | §11.1's fixture row (775) now lists all three constructions: `MainPageRuntimeTests:728`, `MainPageIntegrationTests:960`, `:1392` (verified), alongside the `:765-774` definition. |
| SR3-N04 | NIT | **R** | `R-012`'s Authority cell (329) carries "SETUP capture/reset clause: derived from INT-020; agent-owned detail — SD-008, SD-009", so §2.1's exception list (292) is accurate. |
| SR3-N05 | NIT | **R** | `R-008` (325) now pins the log to "when that binding is captured or saved" and states a hand-edited reserved value "still warns but needs no log line"; `SD-012` (715) pins the log at save time. The warning is a pure function of the effective binding, so a relaunch still renders it. |
| SR3-N06 | NIT | **R** | §5.3's diagnostics row (460) and `SD-014` (717) name the supplier `AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption`, "read beside the existing `AppConfig.load()`" — verified: `liveDiagnostics` is `MainPageRuntime.swift:584-608` and `AppConfig.load()` is at `:586`; `loadForDisplay()` is the no-argument counterpart (`Transcriber.swift:112-116`). |
| SR3-N07 | NIT | **R** | G0b (850) now says "Two such events are already recorded"; both identity-only snapshots exist (`logs/hai-build-loop/INT-020/source-drift-20261104T2105.json`, `…2305.json`). |
| SR3-N08 | NIT | **R** | The revision-3b paragraph (168) now says "two of the identifiers this run carried in revision 3". Verified against the reconciled source copy `d9edfe8f…`: `H58` at `:534` and `DEC-078` at `:1046` are assigned to another intent; `DEC-079` is free there. No retired literal (`H58`, `DEC-078`, old pin `882aaf2a…`) appears in the spec (grep). |
| SR3-N09 | NIT | **R** | `R-001` (318) scopes "writes nothing" to the load path and the `dictation_shortcut` field and names pre-existing seeding (`MainPageRuntime.swift:469`, `ShellEnvSeed.swift:65-72` — verified); `T-004` (760) asserts on `AppConfig.loadForDisplay(from:)`/`readPersisted`, not app startup. |
| SR3-N10 | NIT | **R** | §5.2 (429-434) states the field-specific token enums (nine sided `DictationModifierKey` tokens for `modifier_keys`; five flag tokens for `modifiers`), and gives both cross-wired examples as `.unreadable`. |
| SR3-N11 | NIT | **R** | `R-012` (329), §4.1's docs row (374) and G6's prose (926-927) require exactly one `AGENTS.md` repo-map line for `DictationShortcut.swift` and no right-Option line; verified `AGENTS.md:20` is the `HotkeyMonitor.swift` repo-map line and `grep -ic 'right[ -]option' AGENTS.md` = 0, so G6's negative term stays green. |

No r3 finding was silently dropped, and no fix weakened a requirement, test or gate. The only residual is
SR3-W01's self-referential sketch comment (SR4-N02), which does not change the rule.

---

## Verified trace coverage

Every `R-*` re-read against the record text in the worktree's `.hai/state.yaml` (not against the draft's summary).
The §2.1 quotations were checked programmatically: normalizing whitespace, every claimed-verbatim quote
(INT-020 statement, `DEC-071`…`075`, `DEC-079`, `DEC-080`, H46 item 4, H54, H55 fragment, H56 fragment, H60's two
selections, INT-009 `DEC-043`, INT-005 `DEC-022`) is present in `state.yaml` character-for-character.

| Req | Record I confirmed | My independent judgement |
|---|---|---|
| R-001 | `DEC-071` (`state.yaml:985-989`), `DEC-079` (`:1011-1017`), `H60` (`:527-533`), INT-020 statement (`:975-983`) | Default + "no saved shortcut keeps today's behaviour" is `DEC-071`; `DEC-079` supplies the exact-match reading of "today's behaviour" verbatim. The five-string byte-identity with two named case fixes is a disclosed agent scoping; the HUD/History are outside it by construction. Residuals: SR3-N01/N09 both fixed; a11y-label scope → SR4-N01. |
| R-002 | `DEC-072` (`:990-994`), `DEC-080` (`:1018-1023`), `H54` (`:503-510`), `H60` | "Any key combination … pre-blocks nothing" is literal; `DEC-080` makes `fn` a human-approved inclusion and Caps Lock a human-approved exclusion. The nine key codes in §8 are the correct Carbon codes (54/55 command, 56/60 shift, 58/61 option, 59/62 control, 63 fn). Representability scoping is agent-owned and disclosed. Token trap for Command is disclosed (C-001). |
| R-003 | `DEC-073` (`:995-999`), `DEC-079` | Begin rule is verbatim `DEC-073` + `DEC-079`; end rule ("bound key(s) released, whatever modifiers do") is the writer's resolution of the mid-hold case and is consistent across R/F/SD/UC/T. The r3 observational bound is now closed by the widened filter (SR3-W02 resolved); the pre-held-key window is `ASM-003`. |
| R-004 | INT-020 statement, `DEC-075` (`:1005-1009`), `H46` (`:442-456`, item 4) | Selectability + capture control + persistence is supported; recording text, Escape, keystroke consumption and the modifier-history rule are marked agent-owned (`SD-008`). Boundary: capture-start false case → SR4-N07. |
| R-005 | `DEC-075`; precedent `Transcriber.swift:69-81` (`init(persisted:)`), `:205-217` (optional-field precedent), `:224-238` (`withConfigLock`), `:240-260` (whole-document RMW), `:263-303` (`PersistedConfig`, 8 `CodingKeys` at `:293-302`) | Persistence and next-session application are `DEC-075`. `save(draft:)` is already an RMW of the persisted object (`:187-203`), so the new field is preserved without touching it. Encode/preservation (`SD-015`) is precise and matches the actual write paths. Residual wording gap → SR4-N06. |
| R-006 | `DEC-075` "applies from the next dictation session"; `MainPageRuntime.swift:200-246` (down/up release paths call `reconcileController()`), `:255-308` (rebuild, deferral at `:260`), `AppStore.swift:166` (flag cleared on `.dictationControllerChanged`) | Supported and realizable: the existing `sessionInFlight`/`isBusy` guard defers, the flag survives the deferral (cleared only when the rebuild sends `.dictationControllerChanged`), and `saveSettings` (`:132`) is the exact send-then-reconcile precedent. No `forceStop` needed. |
| R-007 | `DEC-075` "shown on the setup page", `DEC-071`, `DEC-043` (`:797-801`) | "Shown on the setup page" supports the card and the five strings; the hotkey-status append and blocker naming are disclosed deltas (`R-011`), and the HUD/History become neutral. Realization is now complete for the idle line (SR3-001 fixed), diagnostics (SR3-N06 fixed); a11y labels → SR4-N01. |
| R-008 | `DEC-074` (`:1000-1004`), `H54` | Supported verbatim ("warn … the user may keep the combination anyway"); the static table is a disclosed agent-owned mechanism (`SD-010`), and the r3 log-timing ambiguity is fixed (`SD-012`/`R-008`). |
| R-009 | `DEC-075` "conflicts are reported instead of failing silently" | Principle supported; all four surfaces now have assertions (`T-005` d, `T-006` a/c, `T-012` b) and none is log-only. |
| R-010 | none — agent-owned (`SD-009`); `DEC-071` only establishes the resting default | Correctly disclosed as not entailed by the DEC set. Makes R-001's resting state reachable and is reversible. Test coverage of the UI action → SR4-N04. |
| R-011 | INT-009 `DEC-029` (`:738-742`), `030` (`:743-747`), `035` (`:758-762`), `036` (`:763-767`), `037` (`:768-772`), `038` (`:773-777`), `039` (`:778-781`), `040` (`:782-785`), `041` (`:786-790`), `043` (`:797-801`); `DEC-071`/`DEC-079`; INT-014 `DEC-055` (`:910-913`), `066` (`:914-919`), `067` (`:920-924`); INT-018 `DEC-060` (`:940-944`), `061` (`:945-948`), `068` (`:954-959`) | Preservation is supported in substance and the carve-out names every accepted delta. Crucially, all ten INT-009 records are attributable (no INT-010 mis-attribution), and `DEC-043` is explicitly identified as the ready-hint record R-007 modifies. The `reconcileController` call site change is inside the disclosed monitor-build change, not a preservation breach. |
| R-012 | INT-005 `DEC-020` (`:652-656`), `DEC-022` (`:661-664`) | Supported; the AGENTS.md clause is now a factual, testable statement (no right-Option line; one repo-map line added), which keeps `DEC-022` satisfiable without breaking G6. |

**My applicable-record count: 30 human-approved normative records bear on this change.**

- **Direct (8):** INT-020 statement, `DEC-071`, `072`, `073`, `074`, `075`, `079`, `080`.
- **Documentation (2):** INT-005 `DEC-020`, `DEC-022`.
- **Main page / HUD / ready hint preservation (10):** INT-009 `DEC-029`, `030`, `035`, `036`, `037`, `038`, `039`,
  `040`, `041`, `043`.
- **Clipboard (3):** INT-014 `DEC-055`, `066`, `067`.
- **History (4):** INT-018 `DEC-060`, `061`, `068` cited; `DEC-069` (per-tile Copy is the only clipboard write)
  uncited but preserved by C-001 and the pinned allowed site (`copyTextToPasteboard`).
- **Speak-with-Echo gating (1):** INT-010 `DEC-034` — covered by §4.1's not-touched list (`Speech*`,
  `UI/EchoMainMenu.swift`), G5.3's path allowlist and R-011's Services-item clause.
- **Setup-page preservation (1):** INT-013 `DEC-049` (the provider Test never blocks setup) — covered by R-011's
  "setup readiness blockers and ordering"; the new card adds no blocker.
- **Sibling-field preservation (1):** INT-003 `DEC-016` — covered by R-005's sibling list, `SD-015` and `T-004`.

So **26/30 are cited by ID with matching text**; **4/30 are realized by preservation/exclusion but not cited**
(`DEC-034`, `DEC-049`, `DEC-069`, `DEC-016`). None is contradicted. Records I deliberately do not count as
applicable: INT-009 `DEC-031/032/042` (image renders / committed renders), INT-005 `DEC-021` (permission
troubleshooting doc), INT-013 `DEC-050`–`054` (receipt persistence, runbook, re-read, release), INT-018
`DEC-059`/`062` (cap/order), INT-004 `DEC-018`/`019` (permission buttons), INT-003 `DEC-010`–`017` except
`DEC-016`, INT-002 `DEC-005`–`009` (release/distribution; H54 excludes releases), INT-011/012 (release/docs
runbooks), INT-001/006 (providers/Speak). `INT-020` has no `INS-*`; the existing `INS-*` belong to
INT-007/008/018 and are irrelevant. `ASM-*`/`RES-*`/`OBS-*`/`ACT-*` are not upgraded anywhere — verified
(`RES-020` is cited only as §2.2 factual context; its `seq-1882` and description match `state.yaml:1181-1191`).

---

## Code/test-impact verification

Re-derived from the base commit and compared with §4.1 (361-378) and §11.1 (770-781).

### Production pins (all verified at the base commit)

| Spec pin | Observed |
|---|---|
| `HotkeyMonitor.swift:5-6` `rightOptionKeyCode = 61`, private `optionFallbackKeyCode = 58` | exact |
| `HotkeyMonitor.swift:9-13` `ModifierMonitoring` three members | exact |
| `HotkeyMonitor.swift:60` tap mask; `:63-90` tap; `:92-98` `NSEvent` global monitor | exact |
| `HotkeyMonitor.swift:145-151`/`:166-172` per-key filters; `:175-187` 35 ms poll; `:189-227` state machine (sibling guard `:217`); `:237-240` two-source `keyState` | exact |
| `MainPageRuntime.swift:52` `makeMonitor`; `:73` stored monitor; `:255-308` `reconcileController` (deferral `:260`); `:295` monitor build; `:467` `MainPageDependencies`; `:496-500` live closure; `:584-608` `liveDiagnostics` (`AppConfig.load()` `:586`; probe `:590-594`; TIP `:605`) | exact |
| `Transcriber.swift:69-81` `init(persisted:)`; `:205-217` optional-field precedent; `:224-238` `withConfigLock`; `:240-260` RMW; `:263-303` `PersistedConfig` (8 `CodingKeys` `:293-302`) | exact |
| `AppState.swift:108` stored `runtimeText`; `:120-134` `dictationStatus`; `:136-141` `setupReadiness`; `:144-154` 9-field snapshot; `:184-210` `runtimeText` (string `:199`) | exact |
| `AppStore.swift:285-300` `updateDerivedTexts` (snapshot `:286-296`, call `:299`); flag cleared at `:166` | exact |
| `SetupState.swift:154-158` `guidance`; `:160-170` `init`; `:81-99` `observeSaved`; `:101-109` `savedSettings`; `saved`/`authContext` visibility `:39/:45` | exact |
| `EchoWindowController.swift:41` static hint; `:184-185` dynamic; `:212-218` hotkey detail; `:222` runtime label; `:337` subtitle; `:339` subtitle a11y label; `:390` `hotkey-status`; `:396` ready-hint a11y label; `:437-440` `identify` sets `setAccessibilityLabel` | exact |
| `AppDelegate.swift:51-67` callback wires; `RecordingHudController.swift:91`; `HistoryPageView.swift:12`; `AGENTS.md:20`; `.gitignore:9` `/logs/` | exact |
| `PasteboardInvariantTests.swift` sha `3be0d7dd…`; family B `:133-139`; normalize `:251-262`/`:264-266`; product `exempt: []` `:568`; guard exemption `:700/:708`; test `:672-715`; 8 methods | exact |

### Change-list completeness

| Area | Change required (my reading) | In the draft? |
|---|---|---|
| `DictationShortcut.swift` (new) | model, begin/end predicates, capture reducer, reserved table, press tracker; no I/O; token-free flag mapping | yes (363) |
| `HotkeyMonitor.swift` | protocol/class rename (9 references verified: `HotkeyMonitor:9`, `:15`, `:17`, `:73`, `MainPageRuntime:52`, `:73`, `:497`, `:590`, `MainPageRuntimeTests:765`), tap/filters/poll/tracker, capture source, remove fallback guard | yes (364); nine-reference count exact |
| `Transcriber.swift` | `PersistedConfig` field + `CodingKeys`, lenient model + raw encode, `AppConfig` field, save seam | yes (365); `init(persisted:)` mapping implicit → SR4-N06 |
| `MainPageRuntime.swift` | `makeMonitor` binding, save seam, set/reset, launch log, pure diagnostics | yes (366); call site `:295` covered by "monitor built from …"; supplier pinned |
| `AppStore.swift` | event + arm + one argument at `:299` | yes (367) |
| `AppState.swift` | new projections, `dictationStatus`, `setupReadiness`, `runtimeText` param | yes (368) |
| `SetupState.swift` | `guidance`, defaulted `init` param | yes (369); `ProviderSetupState` declared untouched → SR4-W01 |
| `EchoWindowController.swift` | card, capture machine, subtitle/readyHint/hotkey copy | yes (370) |
| `AppDelegate.swift` | two wires | yes (371) |
| HUD / History copy | neutral hint / neutral empty state | yes (372-373) |
| docs | README/SETUP/AGENTS/devlogs | yes (374) |
| Tests | new suite + targeted edits | yes (375, §11.1) |

**Verified as needing no change** (matches §4.1's not-touched list): `DictationController.swift` (its
`onStatus("… right option")` strings at `:373/383/404/451` reach only `EchoLogger` through
`MainPageRuntime.swift:507`, so they are not user-facing and `DictationControllerBehaviorTests` must stay green),
`TranscriptionHistory*`, `TextPaster*`, `ProviderConnection.swift`, `LaunchAtLogin.swift`, `UI/EchoMainMenu.swift`,
`Speech*`, `ShellEnvSeed.swift` (its `PersistedConfig(...)` at `:65` compiles via the defaulted parameter),
`scripts/`, `Package.swift` (two targets; new files are auto-included).

### Test ledger and arithmetic

| Site | Requirement | Status |
|---|---|---|
| `DictationShortcutTests.swift` (new) | `ShortcutMatcherTests` 9, `ShortcutCaptureReducerTests` 8, `ShortcutReservedClassifierTests` 6, `ShortcutPressTrackerTests` 6 = 29 | listed (709-716, G2); names present |
| `AppConfigTests` +6 | suite is `XCTestCase` + `TestPaths.makeDirectory()` (`AppConfigTests.swift:7-20`) | listed; 13 + 6 = 19 ✓ (observed baseline 13) |
| `MainPageRuntimeTests` +5 | T-005 4 + T-012 1; suite is `OfflineTestCase` (`:8`), so the pure builder is callable | listed; 20 + 5 = 25 ✓ (observed 20) |
| `MainPageViewTests` +4 | card, reserved warning, recording/cancel, save failure; HUD assertion `:566` changes | listed; 20 + 4 = 24 ✓ (observed 20) |
| `MainPageStateTests` +3 | readiness/copy/reducer; `SetupReadiness(...)` at `:10/26/29/32/35` compile via the default | listed; 20 + 3 = 23 ✓ (observed 20) |
| `MainPageIntegrationTests` | dependency blocks `:938`/`:1376`; monitor literals `:959`/`:1391`; fixtures `:960`/`:1392`; ready-hint `:1052` stays valid for the default | listed and exact |
| `AppStoreFlowTests:65` | the only idle-line assertion; becomes capital "Option" | listed; `runtimeText`'s other assertions (`:84/106/173/193/208/225/236`) are override/initial strings and unchanged (verified) |
| `AppBehaviorTests:36-56` | compile-only under the defaulted parameter; calls at `:37`/`:46`; 6 methods | listed; correct |
| `PersistedConfig(...)` sites | 16 total | **exactly** the 16 listed: `Transcriber.swift:241`, `ShellEnvSeed.swift:65`, `WindowLifecycleTests:257/308/341`, `MainPageStateTests:91/130`, `MainPageRuntimeTests:687`, `MainPageIntegrationTests:263/297/930/1347`, `ProviderConnectionTests:70/111/131/139` |
| `MainPageDependencies(...)` sites | 4 | exactly `MainPageRuntime.swift:467`, `MainPageRuntimeTests:704`, `MainPageIntegrationTests:938`, `:1376` |
| Monitor fixtures | 3 constructions + definition | `MainPageRuntimeTests:728`, `MainPageIntegrationTests:960`, `:1392`, definition `:765-774` |

Arithmetic: 29 (new file) + 6 + 5 + 4 + 3 = **47**; 336 + 47 = **383**; G3 floors 19/25/24/23 are exactly
baseline+new (13/20/20/20 observed). No method is deleted, skipped or renamed relative to the repo; the
`*(renamed)*` markers are draft-2→draft-3 spec renames, and they do not change the net count.

Would not compile if §4.1 were followed literally: nothing I could construct (the defaulted parameters keep all 16
`PersistedConfig`, 55 `AppConfig` and 5 `SetupReadiness` construction sites compiling; four dependency sites and
three fixtures are listed; the single `runtimeText` production call site is now listed). Would not satisfy a
requirement: none found; the state-update seam is under-specified but implementable (SR4-W01).

---

## Gate execution evidence

All commands run from the worktree root at `HEAD = 9a268e5…`. I changed no product, authority or git state; the
only writes were SwiftPM's `.build` cache and run-owned, git-ignored test artifacts under
`logs/hai-build-loop/INT-020/reviewer-r4-test-root{,2}` (`git status --porcelain` was unchanged afterwards, and the
spec/state/guard hashes were unchanged).

| Gate | Command (verbatim) | Observed | Expected | Match |
|---|---|---|---|---|
| G0b | `python3 …/worktree.py verify --worktree-root …` | exit 0; four identity fields; `"source_changes": []` | same | **yes** |
| G0a hard | `bun .hai/scripts/validate-state.ts .hai/state.yaml` + sha + `wc -l` | exit 0; exact summary string; `9c427a0c…`; 1365 | identical | yes |
| G0a status (pre-build) | `git status --porcelain` | ` M .hai/state.yaml`, `?? docs/dictation-shortcut-spec.md`, `?? docs/evidence/INT-020/` | those three | **yes** |
| G0a status (post-build) | — | not runnable in a spec review | G5 allowlist | n/a |
| G1 | `swift build` | exit 0, `Build complete! (0.18s)` | exit 0 | yes |
| G2 | `swift test --filter 'EchoTests.Shortcut…'` | not runnable: suites do not exist yet | 9/8/6/6 | n/a (post-build) |
| G3 | `swift test --filter` for the five suites | baselines green: `AppConfigTests` 13, `MainPageRuntimeTests` 20, `MainPageViewTests` 20, `MainPageStateTests` 20, `PasteboardInvariantTests` 8 (0 failures) | ≥19/25/24/23 + green guard | n/a (post-build); arithmetic ✓ |
| G4 discovery | `swift test list \| grep -c 'EchoTests\.'` | `336` | 336 baseline; ≥383 post-build | yes for baseline |
| G4 full | `swift test` | `Executed 336 tests, with 0 failures (0 unexpected)`; exit 0 | zero failures | **yes** (independently validates ASM-006) |
| G5.1 | `.hai` status tripwire | exit 0 | exit 0 | yes |
| G5.2 | do/catch diff + untracked scan | exit 0 (vacuous pre-build — no `Sources`/`Tests` changes); the exact inner pipeline matches `do {`, `catch {`, `catch let e where e is X {` and ignores `doNothing`, `undo {`, `try?` (verified by feeding synthetic added lines) | exit 0 when clean | mechanics ✓; meaningful only post-build |
| G5.3 | path tripwire | exit 0 | exit 0 | yes |
| G5.4 | pasteboard guard pin | fails term 1: `Sources/superwhisper/DictationShortcut.swift` absent | exit 0 post-build | expected red pre-build |
| G5.5 | `grep -rn NSPasteboard` on six files | exit 0 vacuously (new file absent; `2>/dev/null` hides the grep error) | exit 0 | vacuous pre-build; meaningful post-build |
| C-001 token grep | `grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests` | 9 hits, all in `PasteboardInvariantTests.swift` (table `:134-139`, probes `:923`, `:926`) | hits only in the guard | yes |
| G6 | chained doc greps | fails only on `grep -n 'dictation_shortcut' docs/SETUP.md` (empty); README 3, SETUP 4, devlogs 5, AGENTS 0 right-option matches | exit 0 post-build | expected red pre-build; not passing-for-the-wrong-reason |
| G7 | HEAD pin + empty log + `test ! -e dist` | exit 0 (`HEAD = 9a268e5…`, empty `git log --oneline 9a268e5..HEAD`, no `dist`) | exit 0 | yes |
| G8 | reviewer-owned | not runnable in a spec review | post-build | n/a |

**Gate quality notes.**

- Not trivially true for a correct implementation: G0a (content-addressed sha + validator + line count), G1, G4,
  G5.1/G5.3, G5.4 (sha equality to `HEAD` plus the literal pin), G6's chained terms, G7.
- Vacuous **at draft** and disclosed as post-build: G2, G3, G5.2 (no diff), G5.5 (missing new file), G5.4/G6 (red
  by design). This matches the spec's own phase statement (800-804).
- Mis-scoped: **G2** demands exact suite sizes while §11 says "minimum" and G4 uses `≥` → SR4-N03. No gate is
  unsatisfiable for an implementation that follows the listed method names exactly.
- G5.2's brace-on-next-line escape is disclosed by the spec (907-911) and remains an acceptable tripwire.
- Post-build-only gates: G2, G3 (new methods), G4's ≥383 term, G5.4, G5.5, G6, G8; G0a's post-build status block
  is a reviewer comparison, not a command.
- `swift test` prints three synthetic `OpenAI API error` lines (401/429 and the fixture 503) from offline tests —
  no live call; C-003 intact.

---

## Evidence supporting the verdict

**What holds (independently re-verified).** The authority work is exact: pins, line counts, validator string and
`captured_through` match; the delta is exactly the authorized three hunks (`23 1`) and contains nothing else;
`INT-020`, `DEC-071`…`DEC-075`, `H46`/`H54`/`H55`/`H56` are byte-identical to the base commit; the two new
decisions implement the human's two selections verbatim and the draft no longer argues a conflict; no retired ID
(`H58`, `DEC-078`, old pin `882aaf2a…`) survives in the spec, and the "two of the identifiers" statement is true
of the reconciled source copy. All 16 §2.1 authority quotations match `state.yaml` character-for-character.

The baseline code audit is accurate to the line: every pin I re-derived (protocol/class sites, tap mask, filters,
poll, tracker, `reconcileController` guard and deferral, live monitor and diagnostics probe/TIP, `PersistedConfig`,
`withConfigLock`, `init(persisted:)`, `loadForDisplay`, every "right Option" string and `identify` call, the 16
`PersistedConfig(...)` sites, four dependency blocks, three fixture constructions, `AGENTS.md:20`, `.gitignore:9`)
is correct. Test arithmetic is exact: 47 new methods, 336→383, 19/25/24/23 floors over observed baselines
13/20/20/20, guard 8, full suite 336/0.

All 14 r3 findings are closed: SR3-001 is fixed in substance (the idle line is threaded through the one existing
production call site with a defaulted parameter, and the change list and ledger now name it), SR3-W01's rule is
stated and the encoding is provably token-free, SR3-W02's widened filter is consistent with the base tap, R-003 and
the poll fallback, and the eleven NITs each have a concrete, correct fix. No fix introduced a new defect or
weakened a requirement, test or gate; the only residual is the copy-paste hazard in the §8 comment (SR4-N02).

**Why PASS despite SR4-W01.** The WARN is an under-specified state update, not a contradiction: the requirement
(new binding effective, card correct) is satisfiable inside §4.1's boundary, and the collateral is limited to the
setup page's Test receipt (Gemini) or the unsaved draft (if `savedSettings` is chosen). It does not make any
requirement unsatisfiable, does not contradict a human record, and is a bounded two-line spec edit plus one test
assertion. The reviewer standard applied in rounds 2-3 reserved `SPEC_BLOCKER` for requirements the change list
made unrealizable; nothing here meets that bar. I recommend the writer folds SR4-W01 and the NITs into a 3d pass
(the build loop may also resolve SR4-W01 exactly as stated), but the document is a sound, actionable build
contract as written.

---

## Process notes (not findings, for the orchestrator)

1. `docs/evidence/INT-020/spec/source-reconciliation.md:88-108` still narrates the round-2 checkpoint with the
   pre-renumbering labels (`H58`, `DEC-078`, `DEC-079`) and the retired pin `882aaf2a…`; the authoritative mapping
   table at `:123-131` is correct, and the spec's citations are correct. The spec deliberately does not edit the
   orchestrator's file (131-133, 156-157); a one-line "superseded by the renumbering table below" note there would
   help the next reader.
2. Both source advances are recorded with identity-only snapshots under `logs/hai-build-loop/INT-020/`, and
   `worktree.py verify` is green with `"source_changes": []`. No action.
3. The live source checkout still does not contain this run's `H60`/`DEC-079`/`DEC-080`; as in r3, delivery must
   carry that execution-tree checkpoint delta into the source authority (or re-record it there), otherwise
   `DEC-079`/`DEC-080` never reach the project of record. The spec correctly treats the execution-tree copy as the
   run's authority.
4. No file was modified by this review except this report. The spec, `.hai/state.yaml`, sources, tests, docs and
   the evidence directory were read only; `git status --porcelain` and the three pinned hashes were re-checked after
   the test runs and are unchanged.
