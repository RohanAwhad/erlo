# INT-020 — independent spec review, round 3

Reviewer role: SPEC_REVIEWER (round 3, independent). Artifact reviewed: `docs/dictation-shortcut-spec.md`,
draft 3 / revision 3b, **892 lines**, sha256 `780db8d42509835ec00e4b4e169d8652b8b513453995e03690d7deeaa45e2772`
(re-verified myself with `shasum -a 256`). Worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`, branch
`hai/INT-020-dictation-shortcut`, base commit `9a268e5442a35285aad2f26ac46689427d019633`. I did not write this
draft: every `.hai` quote, every code pin and every gate result below was re-derived from the worktree's
`.hai/state.yaml`, from the base-commit sources/tests, or from a command I ran. Nothing here repeats a writer
claim unverified.

**Precondition (green).** `worktree.py verify --worktree-root <worktree>` exits 0 with the four identity fields
matching the workspace record and `"source_changes": []`:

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
| spec sha256 / lines | `780db8d4…e2772` / 892 | same | yes |
| `.hai/state.yaml` sha256 / lines | `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad` / 1365 | same | yes |
| validator | `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions` | same | yes |
| `snapshot.captured_through` | `session-6efac402-fdb9-406f-9935-0ca902b6af06#question-int020-spec-conflicts` | same | yes |
| checkpoint delta vs `HEAD` | `git diff --numstat HEAD -- .hai/state.yaml` = `23 1`, 3 hunks | "exactly one checkpoint delta … `23 1`" | yes |
| delta content | `captured_through` + `H60` (`state.yaml:527-533`) + `DEC-079` (`:1011-1017`) + `DEC-080` (`:1018-1023`); nothing else | same | yes |
| frozen blocks | `INT-020` statement/evidence, `H46`/`H54`/`H55`/`H56`, `DEC-071`…`DEC-075` byte-identical between `9a268e5` and the worktree | same | yes |
| base copy | `git show 9a268e5:.hai/state.yaml` = `ee7d271c…`, 1343 lines, no `H60`/`DEC-079`/`DEC-080` | same | yes |

```
VERDICT: FAIL
```

One `SPEC_BLOCKER` (SR3-001) and two `WARN`s (SR3-W01/SR3-W02) remain, plus eleven `NIT`s. No
`HUMAN_ESCALATION` remains: both round-2 escalations are answered by `DEC-079`/`DEC-080` with `H60`, and the draft
now implements exactly those answers with no residual conflict argument. The blocking defect is not the human
authority; it is that the draft's change list forbids the only call site that can realize R-007's idle status line,
and the test ledger omits the resulting compile-impact sites.

---

## HUMAN_ESCALATION

**None.** Checked, not assumed:

- `SR2-001` (exactness vs `DEC-071`'s "keeps today's behaviour") is settled by `DEC-079` (`state.yaml:1011-1017`,
  evidence `[H55, H60]`), whose text is exactly "Exact matching applies to every binding, including the implicit
  right Option default … DEC-071's 'keeps today's behaviour' reads as right Option remaining the default with no
  migration, not as tolerating extra modifiers." `H60` (`:527-533`) carries the verbatim selection
  `q-exactness: "Exact match everywhere (Recommended)"`. The draft's §10 (672-694) records this as a retired
  escalation and no longer argues that the two records conflict. Nothing human-owned is left open.
- `SR2-002` (`fn` bindable?) is settled by `DEC-080` (`state.yaml:1018-1023`, evidence `[H54, H60]`, selection
  `q-fn: "Allow fn to be bound (Recommended)"`). The draft implements `fn` (keyCode 63, `.maskSecondaryFn`) in
  `R-002` (295), `SD-002` (657), §5.1/§5.2, §8 (502-511) and the capture paths; Caps Lock's exclusion is presented
  as the human-approved limit `DEC-080` states, not a technical claim. Nothing left to ask.
- The reset control (R-010/SD-009), the capture mechanics (R-004/SD-008) and the string list (R-007/SD-011) remain
  agent-owned and are explicitly marked as such in §3's Authority column — they are disclosed choices, not
  unresolved human questions.

I found no new genuinely human-owned choice. Escalating one of the technical findings below would be manufacturing
an escalation.

---

## SPEC_BLOCKER

### SR3-001 — R-007's idle status line cannot be implemented without editing `AppStore.updateDerivedTexts`, which §4.1 declares untouched; the compile-impact ledger omits the site

**Spec location/IDs.** `R-007` (299, "idle status line … shall name the effective binding"); `R-001` (294, the case
exception for the idle line); `SD-011` (666); §4.1 `AppStore.swift` row (**330**, change column; "Stays untouched:
… `updateDerivedTexts` …"); §4.1 `AppState.swift` row (**331**, "`AppBehavior.runtimeText` idle status line
(`:184-210`, string at `:199`) becomes binding-aware"); §11.1 (729-730); `T-007` (715); G3 (816-818); G4 (828).

**Code evidence — the only producer of the string is `updateDerivedTexts`.**

- `AppState.swift:108`: `var runtimeText = "Status: starting..."` — a stored property, not computed.
- `AppState.swift:144-154`: `struct AppRefreshSnapshot: Equatable` — ten stored fields, **no binding field**.
- `AppState.swift:184-210`, string at `:199`: `static func runtimeText(for snapshot: AppRefreshSnapshot,
  runtimeOverride: String?) -> String` — the function has no binding input, and `AppState.setup.saved` /
  `savedDictationShortcut` are not reachable from it.
- `AppStore.swift:285-300`: `private static func updateDerivedTexts` builds the snapshot at `:286-296` and assigns
  `state.runtimeText = AppBehavior.runtimeText(for: snapshot, runtimeOverride: state.runtimeOverride)` at `:299`.
  It is called from nine reducer arms (`AppStore.swift:196, 219, 223, 227, 231, 244, 251, 256, 267`), including
  `.monitoringUpdated` (`:219`) — the exact event `AppStoreFlowTests.swift:65` drives.
- Production call graph: `AppBehavior.runtimeText` has **one** call site in `Sources/` (the `AppStore.swift:299`
  line; `grep -rn runtimeText Sources` also shows the stored property and `EchoWindowController.swift:222`, which
  only reads it).

Consequently, to make the idle line binding-aware the builder must do one of:

1. add `dictationShortcut` to `AppRefreshSnapshot` (`AppState.swift:144-154`), pass it at `AppStore.swift:286-296`,
   and update `AppBehaviorTests.swift:79-101`'s `snapshot(...)` helper (`:90`) — three sites, none of them in
   §4.1's change list or §11.1's ledger; or
2. add a `shortcut:` parameter to `AppBehavior.runtimeText` and pass `state.savedDictationShortcut.effective` at
   `AppStore.swift:299` — one site, still inside `updateDerivedTexts`.

Every path edits `updateDerivedTexts`, which §4.1 puts in the AppStore row's "Stays untouched" column. There is no
third path: `AppState.runtimeText` is stored and assigned only there, and the draft's own §11.1 (729) requires
`store.state.runtimeText` itself to become `"Status: ready - hold right Option"`, so moving the transform into
`EchoWindowController:222` is excluded.

**Impact.** A builder that follows §4.1 literally leaves the most prominent idle line reading "Status: ready - hold
right option" for every binding — the exact defect `SR2-005` reported — and `T-007`
(`testDefaultCopyMatchesBaseExceptDocumentedCaseFix`) plus `AppStoreFlowTests:65` cannot both pass. A builder that
satisfies R-007 edits a function the spec says is untouched, and the §11.1 ledger's premise ("no method is deleted,
skipped or renamed"; only the listed sites change) is false for the chosen threading. This is an internal
contradiction between R-007, the AppState row and the AppStore row — the same defect class as SR2-004/SR2-005, one
layer below the string the writer already fixed.

**Concrete correction (bounded, five lines of spec).** In §4.1: remove `updateDerivedTexts` from the AppStore
"Stays untouched" column and name the change — `AppStore.swift:285-300`, pass the effective binding into
`AppBehavior.runtimeText` — and add the chosen threading to the AppState row: either (a) `AppRefreshSnapshot` gains
`dictationShortcut` (`AppState.swift:144-154`) with arguments at `AppStore.swift:286` and
`AppBehaviorTests.swift:90`, or (b) `AppBehavior.runtimeText` gains a defaulted `shortcut:` parameter
(`AppState.swift:184`) with the argument at `AppStore.swift:299`. In §11.1: add the `AppRefreshSnapshot`
construction sites (`AppStore.swift:286`, `AppBehaviorTests.swift:90`) if (a) is chosen; no method count changes.

---

## WARN

### SR3-W01 — The pasteboard guard textually forbids `maskCommand` in every product/test file; the spec's Command-modifier mapping has no disclosed token-free encoding

**Spec location/IDs.** `C-001` (314, "must pass byte-identically … including its two allowed sites and token
counts"); §4.1 `DictationShortcut.swift` row (326, "no AppKit beyond `CGKeyCode`/`CGEventFlags` mapping"); §8
`DictationShortcutModifier.flag` (498, `// .maskControl … .maskSecondaryFn`); `R-002` (295, Command is bindable);
`T-009` (717); G3/G5.4.

**Evidence.** `Tests/EchoTests/PasteboardInvariantTests.swift` defines family B as
`["maskCommand", "kVK_ANSI_V", "osascript", "NSAppleScript", "dlsym", "NSClassFromString"]` (`:133-142`) and runs
`forbiddenTokenViolations(tokens: familyB, …)` for **every** scanned file with no product exemption (`:363`; the
product scan passes `exempt: []` at `:566-568`; the test target exempts only the guard file itself at `:355`,
`:708`). `testNoClipboardMediatedPasteOrDynamicDispatchVectorExists` (`:672-716`) asserts
`occurrenceCount(of: token, in: normalized) == 0` for every family-B token in every product file and every non-guard
test file. Normalization strips only whitespace/newlines (`:251-265`), so a comment containing the token also fails.
The file is pinned byte-identically by `C-001` and G5.4 (sha256 `3be0d7dd…`, verified identical at `HEAD`), so it
cannot be relaxed.

Observed today: `grep -rn maskCommand Sources` returns no product hit (the token appears only inside the guard), so
the suite is green **now**. The new feature must recognize the Command modifier: R-002 makes Command one of the
eight physical modifier keys, `SD-002`/§8 model flag-level modifiers, and the natural realization of §8's
`var flag: CGEventFlags` is `.maskCommand` — in `DictationShortcut.swift` and/or `HotkeyMonitor.swift`. Any such
occurrence (even in a comment) turns `T-009`/G3/G5.4 red for a functionally correct implementation.

**Impact.** A first-pass build fails a mandated, unmodifiable guard for a reason unrelated to clipboard behaviour,
and the builder has to discover an undocumented encoding constraint. The guard's purpose (no clipboard-mediated
paste) is not served by rejecting a Command-modifier comparison.

**Concrete correction.** Add one sentence to C-001/§4.1: the pasteboard guard's family-B token list (notably
`maskCommand` and `kVK_ANSI_V`) is textually forbidden in every scanned file; encode the Command flag without that
literal — e.g. `CGEventFlags(rawValue: UInt64(1) << 20)` in `DictationShortcut.swift`, or map
`NSEvent.ModifierFlags.command` where AppKit is already imported (`HotkeyMonitor.swift:1`) — and keep the token out
of comments too.

### SR3-W02 — SD-004's "exact begin matching never starts when another Option key is down" is only true after a poll sample, because SD-005 filters the event tap to the bound key code

**Spec location/IDs.** `R-003` (296, absolute begin rule); `SD-002` (657, sided modifier model); `SD-004` (659,
"The sibling guard's premise … is incompatible with exact begin matching, which never starts when another Option key
is down"); `SD-005` (660, "tap mask … filtered to the bound key code"); §4.1 `HotkeyMonitor` row (327, "Tap mask
`.flagsChanged|.keyDown|.keyUp` with key filtering"); `ASM-003` (647, concedes "held `fn`/combination state is seen
at the next sample rather than instantly"); `UC-004` (486), `T-001`/`T-008`.

**Evidence.** The base tap and global monitor filter on a single key code (`HotkeyMonitor.swift:145-151`,
`:166-172`) and the current sibling-Option guard is poll-based (`:181`, `:217`, `:233-235`) — i.e. the base already
accepts a poll window. The draft keeps that pattern: SD-005 filters the tap to "the bound key code" and samples the
nine modifier key codes only in the 35 ms poll. For a modifier-only binding, the event that begins the session sees
`modifierFlags` (which cannot distinguish left/right Option) and whatever `modifierKeys` the tracker has accumulated
from earlier polls/events. Pressing a **second same-flag sibling** (left Option) less than one poll interval before
the bound right Option therefore produces no observed event, and `beginSatisfied` can return true although the
sided key set is not exact — contradicting R-003's "begin only while exactly the bound … key are held" and
SD-004's "never". Extra *flags* (Shift, Control, Command with a different flag) are visible in the same event's
`flags` and are rejected immediately, so only same-flag siblings are affected. `T-001`/`T-008` build synthetic
`ShortcutInputState` values, so no planned test can catch this.

**Impact.** A user holding left Option and pressing right Option quickly can start a dictation the spec says must
not start; the behavior is explained away by ASM-003 rather than stated in R-003. Low probability, but it is a
normative absolute with an unstated observational bound.

**Concrete correction (either).** (a) widen the tap/NSEvent filter to the nine modifier key codes plus the bound key
code (the base already receives every `flagsChanged` event before filtering; the cost is a comparison per event);
or (b) keep the filter and state the bound in R-003/SD-004: begin is evaluated over state observed since the
monitor started, with same-flag sibling keys observed within one 35 ms poll interval, and add that caveat to
`UC-004`/`MV-003`.

---

## NIT

- **SR3-N01 — R-001's "hold-key strings enumerated in R-007" is ambiguous about the HUD/History strings.** R-001
  (294) makes "the hold-key strings enumerated in R-007" byte-identical for the default "except the idle status
  line and the diagnostics TIP", but R-007 (299) explicitly makes the HUD release hint and the History empty state
  **binding-neutral**, i.e. different for the default. R-011 (304) discloses both deltas, so nothing is hidden, but
  a literal builder could read R-001 as freezing the HUD hint. Say "the five strings enumerated in R-007's first
  sentence". (§4.1 `RecordingHudController.swift:91`/`HistoryPageView.swift:12` already state the new copy.)
- **SR3-N02 — §11.1's `AppBehaviorTests:36-56` row is factually wrong.** The two call sites
  (`AppBehaviorTests.swift:37` and `:46`) assert `"Status: paste API key and click Save API Key"` and
  `"Status: ready (accessibility check shows missing; hotkey is active)"`; neither is the idle line
  `"Status: ready - hold right option"` as produced through `state.runtimeText` (that assertion is
  `AppStoreFlowTests.swift:65`), and no method in this
  6-method suite exercises the ready/idle branch with `accessibilityTrusted == true`. The row's own second half
  ("the missing-config/fallback assertions are unchanged") contradicts its first half. Reword to "compile-only if
  `runtimeText` gains a parameter; no expectation in this file changes", and list the `snapshot(...)` helper
  (`:79-101`, constructs `AppRefreshSnapshot` at `:90`) if the snapshot approach of SR3-001 is chosen.
- **SR3-N03 — §11.1's fixture row omits one construction.** It lists `MainPageRuntimeTests:765-774` (the fixture
  *definition*), `MainPageIntegrationTests:960` and `:1392` (constructions), but the construction in this file is at
  `MainPageRuntimeTests:728` (inside the `makeMonitor` literal at `:727`). Observed sites: `:728`, `:960`, `:1392`.
- **SR3-N04 — §2.1 claims a marker R-012 does not carry.** Lines 267-269 say the unlisted-clause exception includes
  "the marked details inside `R-004`/`R-005`/`R-007`/`R-009`/`R-012`". `R-004`, `R-005`, `R-007` and `R-009` carry
  "agent-owned detail" markers; R-012 (305) carries none. Either mark R-012's "SETUP documents the persisted key and
  the capture/reset controls" clause, or drop R-012 from that exception list.
- **SR3-N05 — R-008's "log it" has no launch-time realization.** R-008 (301) says Echo "shall surface an advisory
  warning … and log it" whenever the effective binding is reserved, but SD-012 (667) pins the reserved log to "one
  `dictation_shortcut_reserved …` log at save time". After a relaunch with a reserved value (including one
  hand-edited into `config.json`), the warning renders but no log is required. Either scope R-008's log to capture/
  save time or require the launch-time log the way F-004/SD-012 do for the unreadable case.
- **SR3-N06 — §5.3's diagnostics row has no supplier for its `binding` input.** The row (417) takes "binding +
  backend description + `hasEventDrivenBackend`", but `liveDiagnostics` is `private static`
  (`MainPageRuntime.swift:584`), wired as `diagnostics: liveDiagnostics` (`:516`), and has no access to `AppState`;
  §8's dependency sketch (617-618) changes only `makeMonitor` and `saveDictationShortcut`. State the supplier (e.g.
  `AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption` read beside the existing
  `AppConfig.load()` at `:585`, or a `(DictationShortcut) -> String` dependency) so the TIP cannot silently fall
  back to the default.
- **SR3-N07 — G0b understates the recorded reconciliation events.** G0b (801-802) says "One such event is already
  recorded"; two source advances are recorded (`logs/hai-build-loop/INT-020/source-drift-20261104T2105.json` and
  `…2305.json`, described at spec lines 135-156). Change "One" to "Two". Documentation-only; the procedure text is
  correct.
- **SR3-N08 — the revision-3b clause "it already assigns the identifiers this run carried in revision 3" is true
  for two of the three.** The newest source copy (`d9edfe8f…`) assigns `H58` and `DEC-078` to INT-021 records;
  `DEC-079` is free there (`grep` of `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai/state.yaml`). Say
  "two of the identifiers" or "the identifiers it would otherwise collide with". No retired literal appears in the
  spec (verified: no `H58`, `DEC-078` or `882aaf2a`).
- **SR3-N09 — R-001's "no config file exists … Loading such a configuration shall write nothing" collides with
  pre-existing first-run seeding.** `MainPageRuntime.swift:469` calls `ShellEnvSeed.seedIfConfigMissing()`, which
  writes a `PersistedConfig` (`ShellEnvSeed.swift:65`) when the file is absent — so the *app* does write a config on
  first run. The intended claim (the load path does not write, and no load migrates the shortcut field) is right;
  scope R-001's sentence to the load path/`dictation_shortcut` field so it is not read as forbidding seeding.
  `T-004`'s `testAbsentShortcutFieldDefaultsToRightOptionWithoutWriting` should assert on the load API, not on
  app startup.
- **SR3-N10 — §5.2 does not say which token enum applies to which field.** "Unknown modifier token" (390) covers
  both `modifier_keys` (nine sided `DictationModifierKey` tokens: `option_right`, …) and `modifiers` (five
  flag-level `DictationShortcutModifier` tokens: `option`, …). The §5.1 examples imply the split; one clause would
  stop a lenient decoder accepting `"modifier_keys": ["command"]` or `"modifiers": ["option_right"]` as valid.
- **SR3-N11 — R-012 asserting "`AGENTS.md` needs no edit" sits uneasily beside `DEC-022`.** `DEC-022`
  (`state.yaml:661-664`) says "Keep AGENTS.md and README in sync with the shipped version"; the new
  `Sources/superwhisper/DictationShortcut.swift` is absent from AGENTS.md's repo map (`AGENTS.md:16-26`), and the
  new config key from its config-path line. Adding one repo-map line would satisfy both documents and does not
  affect G6's negative grep (`grep -in 'right[ -]option' AGENTS.md` stays empty). If "no edit" is deliberate, say
  why "in sync" is still met.

---

## Judgement calls in revision 3b (as requested)

1. **Renumber described using only the new IDs, old→new mapping delegated to `source-reconciliation.md` —
   acceptable.** Verified: the spec contains no `H58`, `DEC-078`, `H59`, `DEC-076`/`DEC-077` or the retired
   `882aaf2a…` pin; `DEC-079` now means exactness everywhere (23 line mentions) and `DEC-080` means `fn` (20
   line mentions), matching `state.yaml:1011-1023`; the mapping table exists in
   `docs/evidence/INT-020/spec/source-reconciliation.md:118-123`. The revision-3 disposition table (26-27) was
   rewritten to the new IDs rather than left with stale ones. No change needed beyond SR3-N08's wording.
2. **The reworded clause naming the source copy's identifiers — acceptable with a tightening.** Spec lines 143-145
   now say "it already assigns the identifiers this run carried in revision 3 to another intent's records" instead
   of naming them. It is true for `H58`/`DEC-078` and false for `DEC-079` (free in the source), so SR3-N08 asks for
   "two of the identifiers". Keeping the retired literals out of the spec is the right trade; the clause stays true
   under that one-word change.
3. **G0b's "One such event is already recorded" when two occurred — NIT (SR3-N07), not a WARN.** The sentence is a
   parenthetical pointer; the same document documents both advances and both raw snapshots at lines 135-156, and
   the gate's operative text (procedure, ownership, "never a builder defect") is unaffected. It is a one-word
   documentation slip, not a mis-scoped gate.

---

## r2 finding resolution table (all 32)

Statuses: **R** = resolved, **R\*** = resolved with a residual NIT, **OPEN** = not fully resolved.

| Finding | r2 severity | Status | Evidence in draft 3 / worktree |
|---|---|---|---|
| SR2-001 | HUMAN_ESCALATION | **R** | §10 (674-687) retires `ESC-001` and states `DEC-079`/`H60` as the answer; `R-001` (294), `R-003` (296), `R-011` (304), `UC-001` (483), `UC-004` (486), `T-001` (`testExtraModifierNegativeControlForDefaultAndCustomBinding`, 709), `MV-003` (743), `SD-003` (658) all carry the exact-match-including-default rule; the "one rule, no second tolerant predicate" cost is stated (683-685). `state.yaml:1011-1017`, `:527-533`. No conflict argument remains (grep: no "cannot both hold"/"aggregate"). |
| SR2-002 | HUMAN_ESCALATION | **R** | `R-002` (295) nine keys incl. `fn`; `SD-002` (657); §5.1 `["function"]`/`["modifier_keys":["function"]]` (378-379); §5.2 valid; §8 `function` = keyCode 63 (507); `T-001` `testFunctionKeyBindingIsBindableAndExact`, `T-002` `testFunctionKeyCaptureBindsFnAlone`, `MV-007` (747); Caps Lock exclusion stated as `DEC-080`'s human limit, not a technical claim (691-694). `state.yaml:1018-1023`. |
| SR2-003 | SPEC_BLOCKER | **R** | `R-003` begin/end split (296); `F-003` rewritten (448-456); `SD-003` (658) and `SD-004` (659) two predicates; §8 `ingest(beginSatisfied:endSatisfied:source:)` (558); `UC-004` (486) and `T-008` `testExtraModifierMidHoldKeepsRecordingUntilBoundKeyReleases` (716). The old "the exact-match predicate … ends the session" wording is gone; F-003's parenthetical is gone. |
| SR2-004 | SPEC_BLOCKER | **R\*** | `R-001` scope limited to "the hold-key strings enumerated in R-007" (294); `R-011` carve-out now lists exactness, HUD hint, History empty state, hotkey-status append, hotkey-blocker name and the two case fixes (304); §4.1 rows for `RecordingHudController` (335) and `HistoryPageView` (336); §11.1 HUD assertion row (728). Residual wording ambiguity → SR3-N01. |
| SR2-005 | SPEC_BLOCKER | **OPEN** | The string is now in §4.1 (331) and `SD-011` (666), `AppStoreFlowTests:65` is in §11.1 (729), and R-001 discloses the case fix (294) — but the **call site** (`AppStore.updateDerivedTexts`, `AppStore.swift:285-300`) is absent from the change list and explicitly declared untouched, and the `AppBehaviorTests` ledger row is inaccurate → **SR3-001** (blocker) + SR3-N02. |
| SR2-006 | SPEC_BLOCKER | **R** | `SD-015` (670): five `CodingKeys`, non-throwing `init(from:)`, custom `encode(to:)` re-emitting raw fields, never `isValid`; `R-005` restated "preserved across sibling read-modify-write saves through the lenient persisted model" and the non-object → `{}` case (298); §5.2 (396-405); `T-004` `testUnusableShortcutFieldIsReportedAndLeftUntouched` extended with the unusable-value + `save(apiKey:)` assertion (712). The write path is whole-document RMW (`Transcriber.swift:240-260`, `:132-149`), so the contract is the right shape. |
| SR2-007 | SPEC_BLOCKER | **R** | G0a (757-783) is phase-explicit: hard terms (validator/sha/lines) + pre-build status = ` M .hai/state.yaml`, `?? docs/dictation-shortcut-spec.md`, `?? docs/evidence/INT-020/` (observed exactly), post-build = G5 allowlist. G8 (889-892) runs G0a after the build without contradiction. |
| SR2-008 | SPEC_BLOCKER | **R** | G5.2 (840) scans `git diff` **and** `git ls-files --others` + `git diff --no-index` per untracked file — I tested the exact command; it detects `do {`, `} catch {`, `catch let error {`, `catch let e where e is X {` in an untracked file and ignores `doNothing`/`undo {`/`try?`. G5.4 (846-849) chains `test -f`, empty `git status --porcelain -- Tests/EchoTests/PasteboardInvariantTests.swift`, sha equality vs `HEAD` and the pinned literal `3be0d7dd…` (verified identical). Partially acknowledged gap: a brace on the following line escapes G5.2 (spec says so, 861-862) — acceptable for a tripwire. Residual for C-001's family-B tokens → SR3-W01. |
| SR2-009 | SPEC_BLOCKER | **R\*** | `SD-014` (669) pure `HotkeyDiagnostics.text(binding:backend:hasEventDrivenBackend:)`; `T-012` (720) tests it offline in `MainPageRuntimeTests` (`OfflineTestCase`, `MainPageRuntimeTests.swift:8`); `liveDiagnostics` (`MainPageRuntime.swift:584-608`) keeps its live lines; counts updated to 47/383. Residual: supplier of the binding → SR3-N06. |
| SR2-W01 | WARN | **R** | `SD-013` (668) defines `setup.saved?.dictationShortcut.effective ?? .rightOption` as "the binding the next session uses", explicitly not the installed monitor's; §5.4 (424) repeats it; §8 exposes `activeDictationShortcut` (629). |
| SR2-W02 | WARN | **R\*** | §2.1 (263-264) and R-011 (304) cite INT-009 `DEC-029/030/035/036/037/038/039/040/041/043`; `DEC-043` is named as the ready-hint record R-007 modifies; INT-010's `DEC-033`/`DEC-034` are no longer attributed to INT-009 and are not cited (they are covered by §4.1's not-touched list and G5.3's exclusion — see trace count). `state.yaml:738-801`. |
| SR2-W03 | WARN | **R\*** | The non-existent AGENTS.md hotkey line is gone; `R-012` (305) says AGENTS.md has no right-Option line and its repo-map entry at `AGENTS.md:20` stays accurate (verified `AGENTS.md:20` is the HotkeyMonitor repo-map line, 0 case-insensitive matches); `devlogs.md` moved to repo-policy `C-005` (318). Residual: AGENTS.md/DEC-022 sync judgement → SR3-N11. |
| SR2-W04 | WARN | **R** | G6 (864-878) is `grep -in 'right[ -]option'` with per-file expectations; observed counts README 3, `docs/SETUP.md` 4, `devlogs.md` 5, `AGENTS.md` 0 — all four terms behave as the spec says, and the only failing term at draft is the intended `dictation_shortcut` one. |
| SR2-W05 | WARN | **R** | G7 (883-887) pins `git rev-parse HEAD` = base and an empty `git log --oneline 9a268e5..HEAD`, plus `test ! -e dist`; all three observed green. |
| SR2-W06 | WARN | **R** | `ASM-003` (647) restated exactly as proposed: no event replay, poll reconstructs current state for sampled codes, pre-held right Option already fires at the base; SD-003/SD-005 reference it. Verified against `HotkeyMonitor.swift:181-195`, `:237-240`. |
| SR2-W07 | WARN | **R\*** | (a) `LocalKeyCaptureSource` homed in `HotkeyMonitor.swift` (§4.1 327, §8 603); (b) four `MainPageDependencies` sites listed and verified (`MainPageRuntime.swift:467`, `MainPageRuntimeTests:704`, `MainPageIntegrationTests:938`, `:1376`); (c) fixture definition + two constructions listed; (d) 16 `PersistedConfig(...)` sites — I re-grepped: exactly the 16 listed; (e) docs row added (337). Residual: the `MainPageRuntimeTests:728` construction is not listed → SR3-N03. |
| SR2-W08 | WARN | **R** | `SD-012` (667) + `F-004` (460-462): one log per launch in `MainPageRuntime.start` (after `observeSavedSettings()`, `MainPageRuntime.swift:96-105`), message `dictation_shortcut_unreadable source=config`; no load function logs. Load-path multiplicity confirmed (`observeSavedSettings` reads 2-3 times, `:179-190`; `prepareConfiguration` at `:469`). |
| SR2-W09 | WARN | **R** | `stop()` required on completion, cancel, reset, window close and teardown/deinit in §4.2 item 2 (350-351), §5.4 (426) and `SD-008` (663). |
| SR2-W10 | WARN | **R** | `SD-006` (661) lists nine sites; verified: `ModifierMonitoring` at `HotkeyMonitor.swift:9`, `:15`, `MainPageRuntime.swift:52`, `:73`, `MainPageRuntimeTests.swift:765`; `GlobalModifierMonitor` at `HotkeyMonitor.swift:17`, `:73`, `MainPageRuntime.swift:497`, `:590`. Exactly nine. |
| SR2-W11 | WARN | **R** | `T-006` (714) is extended in place: `testShortcutCardShowsDefaultAndSavedBinding` asserts the `.hotkey` blocker names the binding (a) and the `.unreadable` advisory beside the control (c); count stays 4, so G3's 20+4 is unchanged. |
| SR2-W12 | WARN | **R\*** | §3 legend (287-290) plus markers on R-004/R-005/R-007/R-009 and R-010 attributed to `SD-009` (303) — all verified. Residual: §2.1 claims R-012 also has a marker it does not carry → SR3-N04. |
| SR2-N01 | NIT | **R** | Payload `keyLabel: String?` (§8 516), factory substitutes the static table (§5.1 381-382, ASM-002 646). |
| SR2-N02 | NIT | **R** | `flagsState: () -> Set<DictationShortcutModifier>` in §4.2 item 3 (353) and §8 (611). |
| SR2-N03 | NIT | **R** | Accepted `key_code` range `0…127` in §5.2 (390) and §8 (537); the closure is only called inside the range. |
| SR2-N04 | NIT | **R** | §8 (508) `optionRight returns rightOptionKeyCode`; §4.1 (327) "kept and reused" — one source of truth (`HotkeyMonitor.swift:5`). |
| SR2-N05 | NIT | **R** | No separate load function: §4.1 (328) "No separate load function (N05)"; §8 `AppConfig` has only the save seam (624-625); the field rides `init(persisted:)` (`Transcriber.swift:73-85`) / `loadForDisplay` (`:118-126`). |
| SR2-N06 | NIT | **R** | Diagnostic pins: probe constructed `:590`, started `:591`, stopped `:594`, TIP `:605` — all verified in `MainPageRuntime.swift:584-608`. |
| SR2-N07 | NIT | **R** | §2.1 marks H56 as a fragment and quotes the omitted "lets talk about" (260). |
| SR2-N08 | NIT | **R** | `T-003`'s tautological method is replaced by `testClassifierIsDeterministicAndNamesTheReservedAction` (711); the table still has six methods. |
| SR2-N09 | NIT | **R** | §5.2 (403-405) states the two-sided forward-compat behaviour (older builds drop the key on their next write). |
| SR2-N10 | NIT | **R** | `ShortcutCaptureDraft` sketched in §8 (561-566): held modifier keys in press order, active flag set, last non-modifier key code/label. |
| SR2-N11 | NIT | **R** | 47 new methods / `336 + 47 = 383`, consistent in §11 (703-705), G2 (807), G3 (816-818) and G4 (828); I re-derived 9+8+6+6+4+4+3+6+1 = 47 and the G3 suite arithmetic (13+6=19, 20+5=25, 20+4=24, 20+3=23). |

**Count (32/32 accounted for): 6 of the 9 r2 blockers/escalations fully resolved (SR2-001/002/003/006/007/008), 2
resolved with a residual NIT (SR2-004, SR2-009), 1 not fully resolved (SR2-005 → SR3-001); of the WARNs, 8 fully
resolved (W01, W04, W05, W06, W08, W09, W10, W11) and 4 with a residual NIT (W02, W03, W07, W12); all 11 NITs
resolved.** No r2 finding was silently dropped, and no r2 finding is claimed resolved on the writer's word alone —
each row above was re-checked against the file/`state.yaml`/code.

---

## Verified trace coverage

Every `R-*` re-read against the record text in the worktree's `.hai/state.yaml` (not against the draft's summary).
Quotations in §2.1 are verbatim (I diffed them against the YAML); the failures below are realization/coverage, not
quotation.

| Req | Record I confirmed | My independent judgement |
|---|---|---|
| R-001 | `DEC-071` (`state.yaml:985-989`), `DEC-079` (`:1011-1017`), `H60` (`:527-533`), INT-020 statement (`:975-983`) | Default + "no saved shortcut keeps today's behaviour" is `DEC-071`; `DEC-079` supplies the exact-match reading of "today's behaviour" verbatim. Byte-identity scoped to the R-007 list with the two case fixes is a disclosed agent choice. Residuals: SR3-N01/N09, and the realization blocker SR3-001 for the idle line. |
| R-002 | `DEC-072` (`:990-994`), `DEC-080` (`:1018-1023`), `H54` (`:503-510`), `H60` | "Any key combination … pre-blocks nothing" is literal; `DEC-080` makes `fn` a human-approved inclusion and Caps Lock a human-approved exclusion. The representability scoping is agent-owned and disclosed. Side observation: the Command-flag token trap (SR3-W01). |
| R-003 | `DEC-073` (`:995-999`), `DEC-079` | Begin rule is verbatim `DEC-073` + `DEC-079`; the end rule ("bound key(s) released, whatever modifiers do") is the writer's resolution of the mid-hold case and is now consistent across R/F/SD/UC/T. The absolute "exactly held" begin has the poll-window caveat (SR3-W02). |
| R-004 | INT-020 statement, `DEC-075` (`:1005-1009`), `H46` (`:442-456`, item 4) | Selectability + capture control + persistence is supported; the recording text, Escape, keystroke consumption and modifier-history rule are marked agent-owned (`SD-008`) as they must be. |
| R-005 | `DEC-075`; precedent `Transcriber.swift:205-217` (optional field), `:224-238` (`withConfigLock`), `:240-260` (whole-document RMW), `:263-303` (`PersistedConfig`) | Persistence and next-session application are `DEC-075`. The sibling list is exactly `PersistedConfig.CodingKeys` (`Transcriber.swift:293-302`, 8 keys). The encode/preservation clause and `SD-015` are now precise, and the non-object → `{}` consequence is disclosed. |
| R-006 | `DEC-075` "applies from the next dictation session"; `MainPageRuntime.swift:200-246` (down/up release path calls `reconcileController()` at `:220`/`:244`), `:255-260` (deferral) | Supported and realizable through the existing `sessionInFlight`/`isBusy` guard; the claim that a save cannot cancel a live session is correct for the base code. |
| R-007 | `DEC-075` "shown on the setup page", `DEC-071`, `DEC-043` (`:797-801`) | "Shown on the setup page" supports the card and the setup strings; "every user-facing string" is broader than the record and marked agent-owned. Realization has the `updateDerivedTexts` gap (SR3-001) and the diagnostics supplier gap (SR3-N06). |
| R-008 | `DEC-074` (`:1000-1004`), `H54` | Supported verbatim ("warn … the user may keep the combination anyway"); the static table is a disclosed agent-owned mechanism (`SD-010`). Residual log-timing ambiguity SR3-N05. |
| R-009 | `DEC-075` "conflicts are reported instead of failing silently" | Principle supported; the four surfaces are marked agent-owned and now have assertions (T-006, F-004, T-012). No surface is log-only. |
| R-010 | none — agent-owned (`SD-009`); `DEC-071` only establishes the resting default | Correctly disclosed as not entailed by the DEC set ("The DEC set does not ask for a reset action"). Not a contradiction: it makes R-001's resting state reachable and is reversible. |
| R-011 | INT-009 `DEC-029` (`:738-742`), `DEC-030` (`:743-747`), `DEC-035` (`:758-762`), `DEC-036` (`:763-767`), `DEC-037` (`:768-772`), `DEC-038` (`:773-777`), `DEC-039` (`:778-781`), `DEC-040` (`:782-785`), `DEC-041` (`:786-790`), `DEC-043` (`:797-801`); `DEC-071`/`DEC-079`; INT-014 `DEC-055` (`:910-913`), `DEC-066` (`:914-919`), `DEC-067` (`:920-924`); INT-018 `DEC-060` (`:940-944`), `DEC-061` (`:945-948`), `DEC-068` (`:954-959`) | Preservation is supported in substance and the carve-out now names every accepted delta. The INT-009 range is correct (no INT-010 records mis-attributed), and `DEC-043` is explicitly identified as the record R-007 modifies. |
| R-012 | INT-005 `DEC-020` (`:652-656`), `DEC-022` (`:661-664`) | Supported; the AGENTS.md clause is now a factual statement (no hotkey line, repo-map line at `AGENTS.md:20` accurate). Residual judgement: adding the new file to AGENTS.md's repo map would better satisfy `DEC-022` (SR3-N11). |

**My applicable-record count: 30 human-approved normative records bear on this change.**

- **Direct (8, all cited):** INT-020 statement, `DEC-071`, `072`, `073`, `074`, `075`, `079`, `080`.
- **Documentation (2, both cited):** INT-005 `DEC-020`, `DEC-022`.
- **Main page / HUD / ready hint preservation (10, all cited):** INT-009 `DEC-029`, `030`, `035`, `036`, `037`,
  `038`, `039`, `040`, `041`, `043`.
- **Clipboard (3, all cited):** INT-014 `DEC-055`, `066`, `067`.
- **History (4, 3 cited):** INT-018 `DEC-060`, `061`, `068` cited; `DEC-069` (the per-tile Copy is the only
  clipboard write) uncited but preserved by C-001 and the pinned allowed site (`copyTextToPasteboard`).
- **Speak-with-Echo gating (1, uncited):** INT-010 `DEC-034` — covered by §4.1's not-touched list (`Speech*`,
  `UI/EchoMainMenu.swift`), G5.3's path allowlist and R-011's Services-item clause.
- **Setup-page preservation (1, uncited):** INT-013 `DEC-049` (the provider Test never blocks setup) — covered by
  R-011's "setup readiness blockers and ordering"; the new card adds no blocker.
- **Sibling-field preservation (1, uncited):** INT-003 `DEC-016` — covered by R-005's sibling list and `T-004`.

So **26/30 are cited by ID with matching text; 4/30 are realized by preservation/exclusion but not cited.** None is
contradicted. Records I deliberately do not count as applicable: INT-009 `DEC-031/032/042` (image-render records),
INT-005 `DEC-021` (permission troubleshooting doc), INT-013 `DEC-050`–`DEC-054` (receipt/runbook/permission-re-read
surfaces untouched), INT-018 `DEC-059`/`062` (store cap/order untouched), INT-004 `DEC-018`/`019` (permission
buttons untouched), INT-003 `DEC-010`–`DEC-017` except `DEC-016` (config fields untouched). `INT-020` has no
`INS-*`; the existing `INS-*` belong to INT-007/008/018 and are irrelevant. `ASM-*`/`RES-*`/`OBS-*`/`ACT-*` are not
upgraded anywhere — verified (`RES-020` is cited only as §2.2 factual context).

---

## Code/test-impact verification

Re-derived from the base commit and compared with §4.1 (324-341) and §11.1 (722-732).

### Production changes

| Area | Change required (my reading) | In the draft? |
|---|---|---|
| `Sources/superwhisper/DictationShortcut.swift` (new) | binding model, begin/end predicates, capture reducer, reserved table, press tracker; no I/O | yes (§4.1 326) |
| `HotkeyMonitor.swift` | protocol/class rename (`:9`,`:15`,`:17`,`:73`), tap mask (`:60`), filters (`:145-151`,`:166-172`), poll (`:175-187`,`:229-240`), tracker (`:189-227`), remove `optionFallbackKeyCode` (`:6`,`:217`,`:233-235`), add `ShortcutCaptureSource`/`LocalKeyCaptureSource` | yes (327); `SD-006`'s nine reference sites verified exactly |
| `Transcriber.swift` | `PersistedConfig` field + `CodingKeys` (`:263-303`, keys `:293-302`), lenient nested model + raw-field encode, `AppConfig` field/`init(persisted:)` (`:73-85`), save seam modelled on `:209-217` | yes (328); no separate load function (`:118-126` already carries it) |
| `MainPageRuntime.swift` | `makeMonitor` binding (`:52`,`:73`,`:295`,`:496-500`), `saveDictationShortcut` dependency (`:467` live block), `set`/`reset`, unreadable log in `start` (`:96-105`), `HotkeyDiagnostics` at file scope and `liveDiagnostics` (`:584-608`) | yes (329); diagnostics binding supplier → SR3-N06 |
| `AppStore.swift` | event + reducer arm | yes (330) — **but `updateDerivedTexts` (`:285-300`) is required and declared untouched; `AppRefreshSnapshot` construction (`:286-296`) and `runtimeText` call (`:299`) are omitted → SR3-001** |
| `AppState.swift` | `dictationShortcutFailure`, `activeDictationShortcut`, `savedDictationShortcut`, `dictationStatus` (`:120-134`), `setupReadiness` (`:136-141`), `AppBehavior.runtimeText` (`:184-210`, `:199`), and — if the snapshot carries the binding — `AppRefreshSnapshot` (`:144-154`) | partly (331); the snapshot/per-argument threading is missing → SR3-001 |
| `SetupState.swift` | `guidance` (`:154-158`), `init` (`:160-170`) with a defaulted binding | yes (332) |
| `EchoWindowController.swift` | shortcut card, capture state machine, `makeCaptureSource`, subtitle/readyHint/hotkey-detail copy (`:41`,`:185`,`:212-218`,`:337`), `hotkey-status` (`:390`) | yes (333); render entry is `:222` (`state.dictationStatus ?? state.runtimeText`) |
| `AppDelegate.swift` | two wires | yes (334), pattern `:51-67` verified |
| `RecordingHudController.swift` | release hint `:91` | yes (335) |
| `HistoryPageView.swift` | empty state `:12` | yes (336) |
| docs | README/SETUP copy, SETUP key + controls, AGENTS unchanged, devlogs entry | yes (337); AGENTS/DEC-022 judgement SR3-N11 |

**Verified as needing no change** (matches §4.1's not-touched list): `DictationController.swift`,
`TranscriptionHistory*`, `TextPaster*`, `ProviderConnection.swift`, `LaunchAtLogin.swift`, `UI/EchoMainMenu.swift`,
`Speech*`, `ShellEnvSeed.swift`, `scripts/`, `Package.swift` (two targets: `Echo`, `EchoTests`).
One nuance worth recording: `DictationController.swift:373/383/404/451` does emit "right option" status strings, but
they surface only through `onStatus` → `EchoLogger.log` (`MainPageRuntime.swift:507`), so leaving them is correct;
changing them would break `DictationControllerBehaviorTests`, which is not in the ledger.

### Tests

| Site | Requirement | Status |
|---|---|---|
| `Tests/EchoTests/DictationShortcutTests.swift` (new) | `ShortcutMatcherTests` 9, `ShortcutCaptureReducerTests` 8, `ShortcutReservedClassifierTests` 6, `ShortcutPressTrackerTests` 6 | listed, method names all present in §11 (709-716), counts correct |
| `AppConfigTests` +6 | uses the suite's `XCTestCase` + `TestPaths.makeDirectory()` convention (`AppConfigTests.swift:7-20`) | listed; 13 + 6 = 19 ✓ |
| `MainPageRuntimeTests` +4 (T-005) +1 (T-012) | fixture records the binding; suite is `OfflineTestCase` (`:8`) so the pure builder is callable | listed; 20 + 5 = 25 ✓; construction at `:728` unlisted (SR3-N03) |
| `MainPageViewTests` +4 | card, reserved warning, recording/cancel, save failure; HUD assertion `:566` changes | listed; 20 + 4 = 24 ✓ |
| `MainPageStateTests` +3 | readiness/copy/reducer; existing `SetupReadiness(...)` at `:10/26/29/32/35` compile with the default argument | listed; 20 + 3 = 23 ✓ |
| `MainPageIntegrationTests` | memberwise dependency blocks `:938`/`:1376`, monitor literals `:959`/`:1391`, fixture `:960`/`:1392` | listed and verified; ready-hint assertion `:1052` stays valid for the default |
| `AppStoreFlowTests:65` | idle-line expectation becomes capitalised | listed; the only existing assertion of `state.runtimeText`'s idle line (`DictationControllerBehaviorTests` asserts `DictationController`'s log-only `onStatus` strings, a different producer) |
| `AppBehaviorTests:36-56` | — | **inaccurate row** (SR3-N02); the `snapshot(...)` helper `:79-101` is unlisted if the snapshot gains a field |
| `PasteboardInvariantTests` | unmodified, pinned | `:846-849` pins status + sha vs `HEAD` + literal; 8 tests, green at baseline |

**Would not compile if §4.1 were followed literally:** nothing (the defaulted `PersistedConfig`/`SetupReadiness`
parameters keep all 16/6 existing sites compiling; four `MainPageDependencies` sites and three fixture
constructions are listed). **Would not satisfy R-007 as written:** the idle status line (SR3-001).

---

## Gate execution evidence

All commands run from the worktree root at `HEAD = 9a268e5…`. No product, authority or git state was modified.

| Gate | Command (verbatim) | Observed | Expected | Match |
|---|---|---|---|---|
| G0b (orchestrator) | `python3 …/worktree.py verify --worktree-root …` | exit 0; four identity fields; `"source_changes": []` | same | **yes** |
| G0a hard | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | exact summary string (above), exit 0 | identical | yes |
| G0a hard | `shasum -a 256 .hai/state.yaml` | `9c427a0c…`; 1365 lines | identical | yes |
| G0a status (pre-build) | `git status --porcelain` | ` M .hai/state.yaml`, `?? docs/dictation-shortcut-spec.md`, `?? docs/evidence/INT-020/` | those three | **yes** |
| G0a status (post-build) | — | not runnable yet (build files absent) | G5 allowlist | n/a |
| G1 | `swift build` | exit 0, `Build complete!` | exit 0 | yes |
| G2 | `swift test --filter 'EchoTests.Shortcut…'` | not runnable: suites do not exist | 9/8/6/6 | n/a (post-build) |
| G3 | `swift test --filter` for five suites | not runnable: new methods absent; baselines verified green: `AppConfigTests` 13, `MainPageRuntimeTests` 20, `MainPageViewTests` 20, `MainPageStateTests` 20, `PasteboardInvariantTests` 8 (all 0 failures) | ≥19/25/24/23 + green guard | n/a (post-build); arithmetic ✓ |
| G4 discovery | `swift test list \| grep -c 'EchoTests\.'` | `336` | 336 baseline; ≥383 post-build | yes for baseline |
| G4 full | `swift test` | `Executed 336 tests, with 0 failures (0 unexpected)`; exit 0 | zero failures | yes (validates ASM-006) |
| G5.1 | `.hai` status tripwire | exit 0 | exit 0 | yes |
| G5.2 | do/catch diff + untracked scan | exit 0 (vacuous pre-build); a synthetic `do { … } catch { … }` file through the exact inner pipeline reports both lines, and the negative controls (`doNothing`, `undo {`, `try?`) are ignored | exit 0 when clean | mechanics verified; vacuous now |
| G5.3 | path tripwire | exit 0 | exit 0 | yes |
| G5.4 | pasteboard guard pin | fails term 1: `Sources/superwhisper/DictationShortcut.swift` absent | exit 0 post-build | expected red pre-build |
| G5.5 | `grep -rn NSPasteboard` on six files | exit 0 vacuously (new file absent; `2>/dev/null` hides the grep error) | exit 0 | vacuous pre-build; post-build meaningful |
| G6 | chained doc greps | fails on `grep -n 'dictation_shortcut' docs/SETUP.md` (empty); all four right-option terms behave as stated: README 3, SETUP 4, devlogs 5, AGENTS 0 | exit 0 post-build | expected red pre-build; not "passing for the wrong reason" any more |
| G7 | HEAD pin + empty log + no `dist` | exit 0 (`HEAD = 9a268e5…`, `git log --oneline 9a268e5..HEAD` empty, `test ! -e dist`) | exit 0 | yes |
| G8 | reviewer-owned | not runnable in a spec review | post-build | n/a |

Gate quality notes: G0a is now genuinely runnable in both phases; G5.2 is no longer vacuous for the new files (I
exercised its `git diff --no-index` branch); G5.4 closes the "guard may be edited" hole; G6 no longer passes for the wrong
reason; G7 is mechanical. The only gate hazard I found is not a scoping error but an undisclosed token constraint
that makes an unmodified, mandated test reject a natural implementation (SR3-W01). `swift test` prints three
synthetic `OpenAI API error` lines (503/401/429) from offline fixtures (`OpenAITranscriberTests.swift:64`,
`MainPageIntegrationTests.swift:571`) — no live call; C-003 is intact.

---

## Evidence supporting the verdict

**What holds (independently re-verified).** The authority work is strong: the pins, line counts, validator string
and `captured_through` are exact; the delta is exactly the authorized three hunks (`23 1`) and contains nothing
else; `INT-020`, `DEC-071`…`DEC-075`, `H46`/`H54`/`H55`/`H56` are byte-identical to the base commit; the two new
decisions implement the human's two selections verbatim and the draft no longer argues a conflict; no retired ID
(`H58`, `DEC-078`, old pin `882aaf2a…`) survives. The baseline code audit is unusually accurate: every pin I
checked (protocol/class sites, tap mask, filters, poll, tracker, `reconcileController` range and deferral, live
monitor and diagnostics probe/TIP, `PersistedConfig`, `withConfigLock`, `loadLoginPreference`, every "right Option"
string, `HotkeyDiagnostics` targets) is correct, and the 16 `PersistedConfig(...)` sites, four dependency blocks and
three fixture constructions match the file. Test arithmetic is exact (47 new methods, 336→383, 19/25/24/23; base
suites 13/20/20/20, guard 8, full suite 336/0). Both r2 escalations are genuinely closed; 8 of the 9 r2 blockers are fixed
in substance (two with a residual NIT) and the ninth is SR3-001; the 12 WARNs and 11 NITs are all addressed except the
residuals listed.

**Why it still fails.** SR2-005's fix stopped one layer short. R-007 and §4.1's AppState row require
`AppBehavior.runtimeText` to name the effective binding, but the only production call site
(`AppStore.swift:299`) sits inside `updateDerivedTexts`, which §4.1's AppStore row puts in "Stays untouched", and
neither the snapshot (`AppState.swift:144-154`) nor the call-site argument appears in §4.1 or §11.1. A faithful
builder therefore either leaves the idle line stale (R-007 violated, T-007 and `AppStoreFlowTests:65`
contradictory) or edits a site the spec says is untouched, and the ledger's claim that only the listed existing
test sites change is false. That is a bounded, five-line spec correction — not a redesign — but it is a normative
requirement versus the change list, so it is a `SPEC_BLOCKER` under the same standard r2 applied to SR2-004/005.

The two `WARN`s are build-hazards the gates would catch late: the unmodifiable pasteboard guard textually forbids
`maskCommand` (the natural encoding of a Command modifier that R-002 requires), and SD-004's absolute "never starts
when another Option key is down" is only true after a 35 ms poll sample because SD-005 filters the event tap to the
bound key code. Neither makes the contract unsatisfiable; both deserve one sentence before the build.

**Process notes (not findings, for the orchestrator).**

1. The live source checkout has advanced past this run (`be3e4f2` + uncommitted `M .hai/state.yaml` →
   `d9edfe8f…`, 1523 lines) and its copy contains **no** `H60`/`DEC-079`/`DEC-080` and no record of the
   question-tool session (`grep session-6efac402` and `question-int020-spec-conflicts` → no hits; its
   `captured_through` is still `seq-203` under `session-b265422c…`). The human's round-2 answer exists only in this
   execution tree. The spec is explicit that the execution-tree copy is the run's authority, and G0a/G5.1/G5.3
   authorize the uncommitted ` M .hai/state.yaml`; delivery must carry that delta into the source authority (or
   re-record it there), otherwise `DEC-079`/`DEC-080` never reach the project of record.
2. `docs/evidence/INT-020/spec/source-reconciliation.md:56` still says "this branch does not modify
   `.hai/state.yaml`", which is stale relative to the authorized worktree delta. The spec correctly says that
   sentence is superseded (lines 131-133) and does not edit the orchestrator's file; the reconciliation doc could
   gain a one-line note for the next reader.
3. `worktree.py verify` is green now, but only because the baseline was refreshed after the second advance; the
   spec's G0b paragraph documents the procedure, and the two raw snapshots are present under
   `logs/hai-build-loop/INT-020/`. No action.

No file was modified by this review except this report. The spec, `.hai/state.yaml`, sources, tests and docs were
read only.
