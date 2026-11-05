# INT-020 — User-selectable dictation shortcut (hold-to-talk)

Version: **draft 3**; revision 3c (round-3 review fixes).
Status: **AWAITING_INDEPENDENT_REVIEW; not spec-approved.**

Canonical contract for this run: [docs/dictation-shortcut-spec.md](<docs/dictation-shortcut-spec.md>). No independent
review of this draft has occurred; this writer does not claim PASS. The prior contracts [spec.md](<spec.md>) (INT-009),
[docs/speak-with-echo-spec.md](<docs/speak-with-echo-spec.md>) (INT-006),
[docs/transcription-history-spec.md](<docs/transcription-history-spec.md>) (INT-018) and
[docs/clipboard-free-dictation-spec.md](<docs/clipboard-free-dictation-spec.md>) (INT-014) are other intents' records.
This draft does not modify, replace, re-review or extend any of them; it cites them only as preservation context.

### Revision 3 disposition

Round-2 independent review: [spec-review-r2.md](<logs/hai-build-loop/INT-020/spec-review-r2.md>) — verdict `FAIL`
(2 `HUMAN_ESCALATION` + 7 `SPEC_BLOCKER` + 12 `WARN` + 11 `NIT`). Both escalations were answered by the human through
the question tool and recorded through the checkpoint protocol as `H60` + `DEC-079`/`DEC-080` in this worktree's
`.hai/state.yaml` (pins in the Execution identity paragraph). Draft 3 applies each bounded correction below. No
requirement was weakened, no test or gate was skipped or lost force, and every existing `R-*`, `F-*`, `UC-*`, `SD-*`,
`T-*`, `MV-*` and `C-*` keeps its meaning. Added IDs: `SD-014`, `SD-015`, `C-005`, `MV-007`, each documented where it
appears. `ESC-001` is retired as an escalation; its text is retained in §10 as history. Method-level test renames are
listed in §11 and delete nothing.

| Finding | r2 severity | Disposition in draft 3 |
|---|---|---|
| SR2-001 | HUMAN_ESCALATION | **Resolved by human authority — `DEC-079`/`H60`.** `ESC-001` retired. Exact match applies to every binding, including the implicit right Option default; disclosed delta is "holding Shift + right Option no longer dictates"; cost is one begin rule, no second tolerant predicate. `R-001`, `R-003`, `R-011`, `UC-004`, `T-001`, `MV-003`, `SD-003`, `SD-004`, `F-003` updated; `DEC-071` is read per `DEC-079` (§10). |
| SR2-002 | HUMAN_ESCALATION | **Resolved by human authority — `DEC-080`/`H60`.** `fn` (keyCode 63, `.maskSecondaryFn`) added to the modifier-only key enum and the key-combination modifier enum, and to capture, matcher, poll, display and the persisted schema. Caps Lock is the only excluded key, now a human-approved limit (latching, no hold gesture), not a technical claim. `R-002`, `SD-002`, §5.2, `T-001`, `T-002` updated. |
| SR2-003 | SPEC_BLOCKER | **Reviewer's option (b).** `R-003` text kept (begin exact; end when bound key(s) release). `ShortcutPressTracker` takes separate begin (`exact-match satisfied`) and end (`bound key(s) released`) predicates; `F-003`, `SD-003`, `SD-004`, §8 updated. Mid-hold extra-modifier case added to `T-008` and `UC-004`. |
| SR2-004 | SPEC_BLOCKER | **Scoped.** `R-001`'s byte-identity applies only to the hold-key strings enumerated in `R-007`. `R-011`'s carve-out now lists the accepted deltas: HUD release hint (binding-neutral), History empty state (binding-neutral), hotkey status line (appends the effective binding), hotkey blocker (names the binding). |
| SR2-005 | SPEC_BLOCKER | **Reviewer's option (b).** `AppBehavior.runtimeText` (idle status line) and the diagnostics TIP are in §4.1 and `SD-011`/`SD-012`; `AppStoreFlowTests:65` and `AppBehaviorTests:36-56` are in the §11.1 ledger. Default changes `Status: ready - hold right option` → `Status: ready - hold right Option`; `R-001` relaxes byte-identity for that string and for the diagnostics TIP (case only). |
| SR2-006 | SPEC_BLOCKER | **Encode/preservation contract specified (`SD-015`).** Custom `CodingKeys`/`encode(to:)` omit runtime-only fields (never emit an `isValid` key) and re-emit the decoded raw field values. Guarantee restated as "preserved across sibling read-modify-write saves through the lenient model; unknown keys are dropped like every other unknown key". `T-004` gains the unusable-value + `save(apiKey:)` assertion. |
| SR2-007 | SPEC_BLOCKER | **Phase-explicit G0a.** Pre-build status = the run's own untracked spec/evidence files plus the authorized `.hai/state.yaml` checkpoint delta; post-build status = exactly the G5 allowlist. Validator summary and pinned sha256 stay hard terms in both phases; any other `.hai` change fails. |
| SR2-008 | SPEC_BLOCKER | **G5 re-scoped.** C-002 scans the tracked diff **and** every untracked file under `Sources`/`Tests`. C-001 requires an empty `git status --porcelain -- Tests/EchoTests/PasteboardInvariantTests.swift` and a sha256 equality against `HEAD` (plus the pinned literal). |
| SR2-009 | SPEC_BLOCKER | **Seam added (`SD-014`).** Pure `HotkeyDiagnostics.text(binding:backend:hasEventDrivenBackend:)`; production `liveDiagnostics` calls it; `T-012` tests the builder offline. Count arithmetic updated everywhere to 47 new methods / `336 + 47 = 383`. |
| SR2-W01 | WARN | `SD-013` defines the display projection: `setup.saved?.dictationShortcut.effective ?? .rightOption`, described as **the binding the next session uses**, explicitly not the installed monitor's binding during R-006 deferral. |
| SR2-W02 | WARN | INT-009 range replaced by `DEC-029`/`DEC-030`/`DEC-035`/`DEC-036`/`DEC-037`/`DEC-038`/`DEC-039`/`DEC-040`/`DEC-041`; `DEC-043` is cited explicitly as the ready-hint record `R-007` modifies. INT-010's `DEC-033`/`DEC-034` are no longer attributed to INT-009 and are not cited. |
| SR2-W03 | WARN | The non-existent "`AGENTS.md`'s hotkey line" claim is dropped (no `right Option` match in AGENTS.md; its repo-map line at `AGENTS.md:20` stays accurate). README/SETUP sync stays under `DEC-022`; the `devlogs.md` clause moves to repo-policy constraint `C-005`. |
| SR2-W04 | WARN | G6 is case-insensitive (`grep -in 'right[ -]option'`) with per-file expectations: README ≥1, `docs/SETUP.md` ≥1, `devlogs.md` ≥1, `AGENTS.md` 0, and each current-instruction match must describe right Option as the default. |
| SR2-W05 | WARN | G7 pins HEAD mechanically: `git rev-parse HEAD` equals the base commit and `git log --oneline 9a268e5..HEAD` is empty, alongside `test ! -e dist`. |
| SR2-W06 | WARN | `ASM-003` restated: the event stream has no replay; the poll reconstructs current key state for the sampled codes, so pre-held keys are visible to the poll (and the base monitor already fires for a pre-held right Option). |
| SR2-W07 | WARN | Change list fixed: `LocalKeyCaptureSource` is homed in `HotkeyMonitor.swift`; all four `MainPageDependencies` memberwise sites, all three monitor-fixture constructions, all 16 `PersistedConfig(...)` sites (compile via a defaulted parameter) and a documentation row are listed in §4.1/§11.1. |
| SR2-W08 | WARN | Unreadable-shortcut logging pinned to once per launch in `MainPageRuntime.start`, message form `dictation_shortcut_unreadable …`; no load function logs (the load path is called two-to-three times per launch). |
| SR2-W09 | WARN | `captureSource.stop()` is required on capture completion, cancel, reset, window close and teardown/deinit (§5.4, `SD-008`). |
| SR2-W10 | WARN | `SD-006`'s rename inventory corrected: `ModifierMonitoring` at `HotkeyMonitor.swift:9`, `:15`, `MainPageRuntime.swift:52`, `:73`, `MainPageRuntimeTests.swift:765`; `GlobalModifierMonitor` at `HotkeyMonitor.swift:17`, `:73`, `MainPageRuntime.swift:497`, `:590`. |
| SR2-W11 | WARN | `R-009`(a) and (c) surfaces now have assertions, folded into `T-006`'s existing methods (counts unchanged): the `.hotkey` blocker names the binding; the unreadable setting renders advisory text beside the control. |
| SR2-W12 | WARN | §3 gains an authority legend; the Authority column marks agent-owned detail (`derived from INT-020; agent-owned detail — SD-00x`) for capture mechanics, flock/RMW + encode detail, the string list, the four conflict surfaces and reset (R-010 is now attributed to `SD-009`, not to `DEC-071`). |
| SR2-N01 | NIT | `keyLabel` is optional in the payload; the factory substitutes a static-table label when the capture has none. |
| SR2-N02 | NIT | `flagsState` is `() -> Set<DictationShortcutModifier>` in §4.2 and §8 (one type). |
| SR2-N03 | NIT | Accepted `key_code` range pinned to `0…127`; the `CGKeyCode` closure is only called inside that range. |
| SR2-N04 | NIT | `DictationModifierKey.optionRight.keyCode` returns the existing `rightOptionKeyCode` (one source of truth); no duplicate literal. |
| SR2-N05 | NIT | `AppConfig.loadDictationShortcut(from:)` dropped as redundant: the field rides `AppConfig.init(persisted:)`/`loadForDisplay` (minimal diff). |
| SR2-N06 | NIT | Diagnostics pin corrected: probe constructed `:590`, started `:591`, stopped `:594`; TIP at `:605`. |
| SR2-N07 | NIT | H56 is marked as a fragment: the quote drops the leading "lets talk about" that `state.yaml` carries. |
| SR2-N08 | NIT | `T-003`'s tautological method is re-aimed and renamed: two calls return equal results and the warning text names the reserved action. |
| SR2-N09 | NIT | Forward compatibility stated two-sided: an older build ignores the key on read **and drops it on its next write** (its `PersistedConfig` has no such field). |
| SR2-N10 | NIT | `ShortcutCaptureDraft` is sketched in §8: held modifier keys in press order, the set of active modifier flags, and the last non-modifier key code/label. |
| SR2-N11 | NIT | Count arithmetic updated to 47 new methods and `336 + 47 = 383`, consistent in §11, G2, G3 and G4. |

**Revision 3b (identifier/pin reconciliation; no semantic change):** the run's checkpoint records were renumbered to
`H60`, `DEC-079` and `DEC-080` (mapping tabulated in
[source-reconciliation.md](<docs/evidence/INT-020/spec/source-reconciliation.md>)), and every authority pin was updated
to the renumbered execution-tree copy — no requirement, disposition, test or gate changed meaning.

### Revision 3c disposition

Round-3 independent review: [spec-review-r3.md](<logs/hai-build-loop/INT-020/spec-review-r3.md>) — verdict `FAIL` with
1 `SPEC_BLOCKER`, 2 `WARN` and 11 `NIT`, all bounded to this document. Revision 3c fixes each one. No requirement, test
or gate changed force, no ID changed meaning, and the arithmetic stays 47 new methods / `336 + 47 = 383`: the threading
option below adds and deletes no test method.

| Finding | r3 severity | Disposition in revision 3c |
|---|---|---|
| SR3-001 | SPEC_BLOCKER | **Reviewer's option (b).** `AppBehavior.runtimeText` (`AppState.swift:184`) gains a defaulted `shortcut: DictationShortcut = .rightOption` parameter; the single production call site `AppStore.swift:299` (inside `updateDerivedTexts`, `:285-300`) passes `state.savedDictationShortcut.effective`. Option (b) is chosen over (a) because it is **one call site instead of snapshot plumbing**: no new `AppRefreshSnapshot` field and no change to its memberwise construction or to `AppBehaviorTests`' `snapshot(...)` helper. §4.1's AppStore row no longer claims `updateDerivedTexts` stays untouched, the AppState row names the threaded parameter, and §11.1 gains `AppStore.swift:285-300` with `AppBehaviorTests` marked compile-only. |
| SR3-W01 | WARN | **Hard constraint added to `C-001` and the §4.1 `DictationShortcut.swift` row.** The pasteboard guard's family-B tokens (`maskCommand`, `kVK_ANSI_V`, `osascript`, `NSAppleScript`, `dlsym`, `NSClassFromString`) are textually forbidden in every scanned product and test file, comments included. Encode the Command flag by mapping `DictationShortcutModifier` → `NSEvent.ModifierFlags` (`.command`, `.option`, `.shift`, `.control`, `.function`) and converting its `rawValue` into the needed flag type; AppKit import is permitted for that mapping only. Verified while writing this revision: `grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests` hits only `Tests/EchoTests/PasteboardInvariantTests.swift` (its own token table and probes). |
| SR3-W02 | WARN | **Reviewer's option (a).** `SD-005`, the §4.1 `HotkeyMonitor` row and §8 widen the tap and `NSEvent` monitor key filters from the bound key code to the bound key code **plus the nine bindable modifier key codes**, so a same-flag sibling press is observed as an event and R-003's exact begin is evaluated over event-observed sided state; the 35 ms poll stays the fallback. Cost: one key-code comparison per event. `R-003` is unchanged, not weakened. |
| SR3-N01 | NIT | `R-001` now scopes byte-identity to "the five strings enumerated in R-007's first sentence" (setup subtitle, ready guidance, idle status line, dictation status, diagnostics TIP), so the explicitly binding-neutral HUD/History copy is not frozen. |
| SR3-N02 | NIT | §11.1's `AppBehaviorTests:36-56` row corrected to "compile-only if `runtimeText` gains a parameter; no expectation in this 6-method suite changes"; the idle-line assertion is `AppStoreFlowTests:65`. Option (b) needs no `snapshot(...)` row, and `SD-011`'s list of changed assertions no longer implies one. |
| SR3-N03 | NIT | §11.1's fixture row now lists all three `MainPageMonitorFixture` constructions: `MainPageRuntimeTests:728`, `MainPageIntegrationTests:960`, `:1392`. |
| SR3-N04 | NIT | `R-012`'s SETUP capture/reset clause is marked agent-owned in its Authority column, so §2.1's marker list is accurate. |
| SR3-N05 | NIT | R-008's log is scoped to capture/save time, agreeing with `SD-012`; a reserved value that arrives only through a hand-edited config still warns but requires no log line. |
| SR3-N06 | NIT | §5.3 and `SD-014` name the supplier of `HotkeyDiagnostics`' `binding` input: `AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption` read beside the existing `AppConfig.load()` in `liveDiagnostics` (`MainPageRuntime.swift:584-608`, load at `:586`), so the TIP cannot silently fall back to the default. |
| SR3-N07 | NIT | G0b now says "Two such events are already recorded" — both source advances and both identity-only raw snapshots. |
| SR3-N08 | NIT | The revision-3b clause now says the source copy "already assigns two of the identifiers this run carried in revision 3" to another intent's records; the retired literals stay out of this document. |
| SR3-N09 | NIT | `R-001` scopes "writes nothing" to the load path and the `dictation_shortcut` field, and names first-run `ShellEnvSeed.seedIfConfigMissing()` (`MainPageRuntime.swift:469`; construction/write at `ShellEnvSeed.swift:65-72`) as pre-existing seeding rather than a load write. `T-004`'s "without writing" assertion targets the load API, not app startup. |
| SR3-N10 | NIT | §5.2 states which token enum applies to which field: `modifier_keys` → the nine sided `DictationModifierKey` tokens; `modifiers` → the five flag-level `DictationShortcutModifier` tokens. A token from the wrong enum is an "unknown modifier token" → `.unreadable`, so a lenient decoder cannot accept a cross-wired value. |
| SR3-N11 | NIT | `R-012`, the §4.1 docs row and G6's prose now require exactly one `AGENTS.md` repo-map line for `DictationShortcut.swift` (and no right-Option line), which is what keeps `DEC-022`'s "keep AGENTS.md and README in sync" true; G6's `AGENTS.md` grep stays empty. |

### Revision 2 disposition

Round-1 independent review: [spec-review-r1.md](<logs/hai-build-loop/INT-020/spec-review-r1.md>) — verdict `FAIL`,
returned **at its own precondition** (the mandated `worktree.py verify` exited 1 on source-checkout drift), with no
substantive finding about this document's body. Draft 2 addresses each r1 finding below. No requirement, test,
escalation or stable ID meaning was added, removed, renumbered or weakened: `R-001`…`R-012`, `F-001`…`F-007`,
`UC-001`…`UC-008`, `SD-001`…`SD-013`, `ASM-001`…`ASM-006`, `T-001`…`T-012`, `MV-001`…`MV-006`, `C-001`…`C-004` and
`ESC-001` are semantically identical to draft 1. The only gate-set changes are G0's split into G0a/G0b (SR1-002) and
two expected-file lists that now admit the orchestrator-owned evidence directory the reconciliation created; G1…G8 keep
their numbers, meaning and force.

*Note on this table as history:* the rows below record draft 2's state at that time. Where a row says the execution
tree's `.hai/state.yaml` is byte-identical to the base commit's copy, that was true at draft 2 and is **no longer
true** after the draft-3 checkpoint delta (`H60`/`DEC-079`/`DEC-080`); the Execution identity paragraph below is the
current statement.

| Finding | r1 severity | Disposition in draft 2 |
|---|---|---|
| SR1-001 | HUMAN_ESCALATION — authority baseline drift | **Resolved by orchestrator reconciliation; documented, not re-litigated.** The source checkout advanced `9a268e5` → `a21cad1` after this worktree was prepared. Execution-tree authority remains the frozen base-commit copy: sha256 `ee7d271c…`, 1343 lines, `captured_through: 8afa6282…`, validator summary unchanged, byte-identical to `9a268e5`'s copy. The drift is scoped to INT-021 records plus `captured_through`; the `INT-020` block and `H46`/`H54`/`H55`/`H56` are byte-identical across both revisions. The orchestrator saved the identity-only snapshot `logs/hai-build-loop/INT-020/source-drift-20261104T2105.json`, wrote `docs/evidence/INT-020/spec/source-reconciliation.md`, ran `worktree.py acknowledge-source`, and `worktree.py verify` is green afterwards. Summarised in the Execution identity paragraph below; no `.hai` delta applied, no re-pin of INT-020's baseline. |
| SR1-002 | SPEC_BLOCKER — G0 unsatisfiable | **Fixed by splitting G0 exactly as proposed.** G0a is the hard, always-runnable pre-build gate over worktree-local invariants (validator summary, `.hai/state.yaml` sha256, `git status --porcelain`); G0b is an orchestrator-owned workspace pre-flight for `worktree.py verify`'s four identity fields and `"source_changes": []`, explicitly not a builder/reviewer code gate, with drift-by-another-intent named as a reconciliation event rather than a build defect. G1…G8 keep their numbers and meaning (G8's reference now reads G0a). |
| SR1-003 | WARN — INT-021 could leak into an INT-020 diff | **Fixed.** §1 gains an explicit non-goal: Input Monitoring pane registration/grant is out of scope; only INT-020/`DEC-071`…`DEC-075` is authority for this run and no Input Monitoring behaviour change may land in an INT-020 diff. |
| SR1-004 | WARN — packet metadata line count | **No document change required, and none made for it.** The packet said 601 lines for a 611-line file; that is packet metadata, not a spec defect. Nothing was restructured, shortened or padded to chase a line count. |
| SR1-005 | NIT — validator command wording | **Fixed.** G0a's `npm --prefix .hai run validate-state` aside and its `tsx` explanation are removed; the gate pins only the form verified runnable from this worktree, `bun .hai/scripts/validate-state.ts .hai/state.yaml`. |

**Reconciliation and checkpoint follow-through (not review findings; disclosed for completeness).** The round-1
reconciliation created an untracked, orchestrator-owned `docs/evidence/INT-020/` directory in this worktree; the
draft-3 checkpoint protocol then added the human's round-2 answers as `H60`/`DEC-079`/`DEC-080` inside this worktree's
`.hai/state.yaml`. Three gates that enumerate expected run files therefore admit those two artifacts, or they would be
red for files the builder does not own: G0a's expected `git status --porcelain` (now phase-explicit), G5's path
tripwire (allows `docs/evidence/INT-020/.*` and ` M .hai/state.yaml`) and G5's `.hai` tripwire (allows exactly
` M .hai/state.yaml`). No gate lost force: the checkpoint delta is content-addressed by G0a's sha256 term, any other
`.hai` path or content fails, every other unexpected untracked or modified path still fails G5, and the
pasteboard/try-catch tripwires are untouched.

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut
  branch: hai/INT-020-dictation-shortcut
  base_commit: 9a268e5442a35285aad2f26ac46689427d019633
session_id: session-6efac402-fdb9-406f-9935-0ca902b6af06
```

Execution identity: base commit `9a268e5442a35285aad2f26ac46689427d019633`, branch
`hai/INT-020-dictation-shortcut`, worktree root as above. Every command in this document runs with that absolute
`worktree_root` as cwd; the source checkout is never the implementation root.

**Authority pins for this run (re-verified from this worktree while writing draft 3).** Authority is
`<worktree>/.hai/state.yaml`, which carries the human-approved `INT-020` block `DEC-071`…`DEC-075` plus the two
decisions recorded from the human's round-2 answers by the checkpoint protocol: `DEC-079` (exact matching applies to
every binding, including the implicit right Option default) and `DEC-080` (`fn` is bindable; Caps Lock stays excluded),
both citing the new evidence record `H60`.

- `bun .hai/scripts/validate-state.ts .hai/state.yaml` → exit 0, exactly `valid: 16 intents, 71 decisions, 7
  instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`.
- `shasum -a 256 .hai/state.yaml` → `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`; 1365
  lines.
- `snapshot.captured_through` → `session-6efac402-fdb9-406f-9935-0ca902b6af06#question-int020-spec-conflicts`.
- `H60` (`actor: human`, `type: explicit_selection`) carries the verbatim selections
  `q-exactness: "Exact match everywhere (Recommended)"` and `q-fn: "Allow fn to be bound (Recommended)"`.

**The authorized checkpoint delta.** The base commit's own copy (`git show HEAD:.hai/state.yaml`) is the older
baseline: sha256 `ee7d271c0afdc25a64582a430b49568ae3a2b0a5464c40a4c49d16447d1e9a83`, 1343 lines,
`captured_through: 8afa6282-3e11-4d59-9667-6de528b1169f`, validator `valid: 16 intents, 69 decisions, … 58 evidence,
…`. The difference is exactly one checkpoint delta — `git diff --numstat HEAD -- .hai/state.yaml` = `23 1` — and it is
additive: the `captured_through` advance plus `H60`, `DEC-079` and `DEC-080`. `H46`/`H54`/`H55`/`H56` and
`DEC-071`…`DEC-075` are byte-identical between the two revisions, and no other `.hai` write is authorized (G0a, G5).
The orchestrator's written disposition is
[source-reconciliation.md](<docs/evidence/INT-020/spec/source-reconciliation.md>); its earlier "byte-identical to
base" sentence describes the pre-checkpoint state and is superseded here, not edited there.

**Source-side drift during this revision — a G0b reconciliation event, not a document or build defect.** At the start
of this revision `worktree.py verify --worktree-root …` returned exit 0 with the four matching identity fields and
`"source_changes": []`. While draft 3 was being written, the *source checkout*'s own `.hai/state.yaml` advanced again
(it was `4adc33ad…` when round 1 reconciled it; it is now a newer copy carrying another intent's checkpoint), so the
same `verify` command now exits 1 with `Source inputs changed: ['.hai/state.yaml']`. Nothing in this worktree changed
to cause it: the execution-tree copy and every pin above are unchanged, and `git status --porcelain -- .hai` still
shows only ` M .hai/state.yaml`. Per G0b this is owned by the orchestrator's reconciliation procedure (snapshot,
disposition, `worktree.py acknowledge-source`, re-verify) and is **never** a builder defect. Two consequences are
recorded for the orchestrator, not for the build: the source copy does **not** contain this run's `INT-020`
`DEC-079`/`DEC-080`, and it already assigns two of the identifiers this run carried in revision 3 to another intent's
records — the identifier-space collision that revision 3b resolves by renumbering (next paragraph). Nothing in this
document depends on that merge; the execution-tree copy pinned above is the run's authority.

**Second source advance and identifier-space reconciliation (revision 3b).** The source checkout then advanced again
(`a21cad1` → `be3e4f2`) and its `.hai/state.yaml` now carries `d9edfe8f…` at 1523 lines, with INT-022 and further
INT-021 records; the orchestrator reconciled that advance by the same recorded procedure (identity-only snapshot
`logs/hai-build-loop/INT-020/source-drift-20261104T2305.json`, `worktree.py acknowledge-source` against it, `verify`
green with `"source_changes": []`). Because that newer source copy had already consumed the identifiers this run's
checkpoint records carried in revision 3, those records were renumbered to `H60`, `DEC-079` and `DEC-080` — content,
evidence and meaning unchanged, and the IDs free in both trees (mapping tabulated in
[source-reconciliation.md](<docs/evidence/INT-020/spec/source-reconciliation.md>)). No requirement, disposition, test or
gate changed meaning in revision 3b: it is an identifier-and-pin-only pass over this document.

The active human conversation was rebound to `session-6efac402-fdb9-406f-9935-0ca902b6af06`; the snapshot's earlier
provenance sessions are retained, not overwritten, and this draft mutates no `.hai` record. `swift build` at this
commit exits 0 and `swift test list` discovers 336 test methods (both re-run while writing draft 3). The full suite
was **not** run by this writer; the round-2 reviewer recorded `Executed 336 tests, with 0 failures` at the same commit.
Test evidence remains reviewer-owned (§11, §13).

Baseline facts established by reading the worktree, not from summaries: today's hotkey is modifier-only.
[HotkeyMonitor.swift](<Sources/superwhisper/HotkeyMonitor.swift#L5-L6>) fixes `rightOptionKeyCode = 61` plus a private
`optionFallbackKeyCode = 58`; `ModifierMonitoring` (`backendDescription`, `start() -> Bool`, `stop()`) is the injected
seam ([HotkeyMonitor.swift:9-13](<Sources/superwhisper/HotkeyMonitor.swift#L9-L13>)); `GlobalModifierMonitor` watches
`.flagsChanged` through a listen-only `CGEvent.tapCreate`
([:63-90](<Sources/superwhisper/HotkeyMonitor.swift#L63-L90>); mask built at `:60`), `NSEvent.addGlobalMonitorForEvents(matching:
.flagsChanged)` ([:92-98](<Sources/superwhisper/HotkeyMonitor.swift#L92-L98>)) and a 35 ms `Timer` poll that reads
`CGEventSource.keyState` ([:175-187](<Sources/superwhisper/HotkeyMonitor.swift#L175-L187),
[:237-240](<Sources/superwhisper/HotkeyMonitor.swift#L237-L240>)); the press/release state machine with
`pollReleaseStreak` and the sibling-Option release guard is
[:189-227](<Sources/superwhisper/HotkeyMonitor.swift#L189-L227>). [MainPageRuntime.swift:52](<Sources/superwhisper/MainPageRuntime.swift#L52>)
declares `makeMonitor: (down, up) -> any ModifierMonitoring`;
[reconcileController()](<Sources/superwhisper/MainPageRuntime.swift#L255-L308>) tears the monitor and controller down
and rebuilds them, deferring while a session is in flight ([:260](<Sources/superwhisper/MainPageRuntime.swift#L260>)),
builds the live monitor at [:496-500](<Sources/superwhisper/MainPageRuntime.swift#L496-L500>) and constructs the
diagnostics probe at [:590-594](<Sources/superwhisper/MainPageRuntime.swift#L590-L594>) with its TIP at
[:605](<Sources/superwhisper/MainPageRuntime.swift#L605>). [PersistedConfig](<Sources/superwhisper/Transcriber.swift#L263-L303>)
has no shortcut field; `loadLoginPreference`/`save(launchAtLogin:)`
([:205-217](<Sources/superwhisper/Transcriber.swift#L205-L217>)) is the optional-field precedent, guarded by
`withConfigLock` ([:224-238](<Sources/superwhisper/Transcriber.swift#L224-L238>)) around a whole-document
read-modify-write ([:240-260](<Sources/superwhisper/Transcriber.swift#L240-L260>)). The setup page prints a static
"Hotkey active · backend: …" line ([EchoWindowController.swift:212-218](<Sources/superwhisper/UI/EchoWindowController.swift#L212-L218>),
`identify(hotkeyDetail, "hotkey-status", …)` at [:390](<Sources/superwhisper/UI/EchoWindowController.swift#L390>)) and
static right-Option copy at [:41](<Sources/superwhisper/UI/EchoWindowController.swift#L41>),
[:185](<Sources/superwhisper/UI/EchoWindowController.swift#L185>),
[:337](<Sources/superwhisper/UI/EchoWindowController.swift#L337>),
[AppState.swift:120-134](<Sources/superwhisper/AppState.swift#L120-L134>),
[AppState.swift:184-210](<Sources/superwhisper/AppState.swift#L184-L210>) (the idle status line at
[:199](<Sources/superwhisper/AppState.swift#L199>) is lowercase "right option"),
[SetupState.swift:156](<Sources/superwhisper/SetupState.swift#L156>),
[RecordingHudController.swift:91](<Sources/superwhisper/UI/RecordingHudController.swift#L91>) and
[HistoryPageView.swift:12](<Sources/superwhisper/UI/HistoryPageView.swift#L12>). No shortcut-capture control exists.
`RES-020` describes exactly this shipped path (code inspection, `seq-1882`); it is factual context, not authority.
`Tests/EchoTests/PasteboardInvariantTests.swift` is pinned by sha256 (G5): `3be0d7ddd38673f5a284c8e8ba0be6f18a39bad99ae8afdd78619b60be95248a`,
identical in the worktree and at `HEAD`.

## 1. Purpose and non-goals

Implement INT-020: hold-to-talk works with any key combination the user binds — the eight physical modifier keys,
`fn`, or modifier(s)+key — right Option stays the default, the bound combination is matched exactly (including the
implicit default), the choice persists across launches and is shown on the setup page, and combinations macOS or other
system shortcuts commonly reserve are warned about rather than blocked. The user selects the binding on the setup page
by capturing the next key combination; Echo pre-blocks nothing; conflicts are reported instead of failing silently.

In scope: a persisted `dictation_shortcut` field with absent-field defaulting; a generalized exact-match matcher for
modifier-only and modifier+key bindings, with a begin predicate (exact match) and an end predicate (bound key(s)
released); key-event coverage in the event tap, the NSEvent global monitor and a generalized poll fallback; `fn` as a
bindable modifier (keyCode 63, `.maskSecondaryFn`); a capture control in the setup page with an explicit recording
state, cancel and reset; an advisory reserved-combination classifier with a static table; projection of the effective
binding into the strings that name the hold key; documentation.

Non-goals and authority limits (each is a hard boundary for the build loop):

- No Input Monitoring pane registration/grant, and no Input Monitoring, permission-prompt or permission-guidance
  behaviour change of any kind. That surface belongs to a separate, later intent which is **not** part of this run's
  authority: nothing in this document cites its records, and no such behaviour change may land in an INT-020 diff.
- No long-running, always-on or toggle recording mode, and no double-press/latch trigger. H46 item 3 is a separate
  feedback item that was never decided in `.hai`; it is not part of this intent and shall not be built here.
- No release, version bump, tag, DMG, re-sign, install, TCC reset, `launchctl` or login-item mutation, PR or push.
  H54 says "dont worry about releases"; INT-002/INT-007/INT-008 records are preservation context only.
- No change to right-Option behaviour for an unconfigured install beyond the exact-match rule of R-003, authorized by
  `DEC-079` and disclosed in §10 (`ESC-001` retired): holding an extra modifier alongside right Option no longer fires.
- No global shortcut registry, no reading of other applications' or macOS's live shortcut bindings, no conflict
  detection beyond R-008/R-009. Echo cannot enumerate system shortcuts and does not try.
- No change to transcription, history, insertion, permission guidance semantics, login policy, window lifecycle, HUD
  behaviour or the Services item.
- No clipboard interaction of any kind in this feature, and no new pasteboard API site anywhere (§4, C-001).
- No new third-party dependency, target, module, asset or image generation; no iOS work.
- No new `try`/`catch` or `do`/`catch` block in production or tests; pre-existing blocks are not precedent (C-002).
- No GitHub issue, milestone, comment or record mutation. `.hai/state.yaml` is read-only for this run beyond the
  already-recorded checkpoint delta; the build loop must not write it.
- This writer edits only this one spec file. Sources, tests, docs, `devlogs.md`, `.hai` and git state are the build
  loop's responsibility; commit/push remain orchestrator-owned.

## 2. Authority and traceability

Normative authority for this run is `human_approved.intents[]` and their `DEC-*`/`INS-*` children plus the `H*`
evidence they cite. `agent_context.assumptions` (`ASM-*`) are soft, `research` (`RES-*`) is factual context,
`observations` (`OBS-*`) are outcomes, and `unapproved_actions` (`ACT-*`) are neither instructions nor precedent.
Nothing below upgrades an `ASM-*`, `RES-*`, `OBS-*` or `ACT-*` into a requirement.

### 2.1 Record → requirement trace

| Record (authority) | Read as (quoted text is verbatim; "summary" marks a restatement; "fragment" marks a truncated quote) | Traces to |
|---|---|---|
| INT-020 statement (`lifecycle: active`) | "The dictation shortcut is user-selectable: hold-to-talk works with any key combination the user binds (right Option remains the default), the bound combination is matched exactly, persists across launches and is shown on the setup page, and combinations reserved by macOS or other system shortcuts are warned about rather than blocked." | R-002, R-004, R-005, R-006, R-007, R-008, R-009 |
| DEC-071 | "Right Option stays the default hold-to-talk shortcut; a configuration without a saved shortcut keeps today's behaviour." — read per `DEC-079` (below): "today's behaviour" means right Option is the default and no migration is needed, not tolerance of extra modifiers. | R-001, R-007, R-011 |
| DEC-072 | "Any key combination may be bound, including modifier-only combinations. Echo pre-blocks nothing, the user decides what combination they want." | R-002, R-008 |
| DEC-073 | "Matching is exact: the bound combination triggers only when exactly its modifiers and key are held, so holding an extra modifier does not fire the shortcut." | R-003 |
| DEC-074 | "Combinations commonly reserved by macOS or other system shortcuts surface a warning; the user may keep the combination anyway." | R-008 |
| DEC-075 | "The chosen shortcut persists across launches, applies from the next dictation session, is shown on the setup page, and shortcut conflicts are reported instead of failing silently." | R-004, R-005, R-006, R-007, R-009 |
| DEC-079 | "Exact matching applies to every binding, including the implicit right Option default: holding an extra modifier alongside right Option does not fire the shortcut. DEC-071's "keeps today's behaviour" reads as right Option remaining the default with no migration, not as tolerating extra modifiers." | R-001, R-003, R-011; §10 |
| DEC-080 | "The fn key (hardware key code 63) is bindable as a modifier-only hold-to-talk shortcut, like the eight physical modifier keys; Caps Lock stays excluded because it latches on press and has no hold gesture." | R-002, SD-002; §10 |
| H46 (item 4) | "default right option key is fine. but user should have the ability to select their shortcut." | evidence for DEC-071/DEC-072; R-001, R-004 |
| H54 | "arbitrary combo. anything is allowed. the user can decide on their own<br>warn user for OS combos<br>dont worry about releases" | evidence for DEC-072/DEC-074; R-002, R-008 |
| H55 | fragment of "…about the shortcut. we should do exact match"; the quote carries "we should do exact match" | evidence for DEC-073; R-003 |
| H56 | fragment: the record begins "lets talk about" before this text — "#6 feat: user-selectable dictation shortcut — persisted configurable hold-to-talk shortcut (right Option stays default), conflicts reported, shown on setup page. No .hai intent (INT-017 was deleted at H51)." | evidence for DEC-075; R-005, R-007, R-009 |
| H60 (`explicit_selection`) | `q-exactness: "Exact match everywhere (Recommended)"`; `q-fn: "Allow fn to be bound (Recommended)"` | evidence for DEC-079/DEC-080; R-001, R-002, R-003 |
| INT-005 DEC-020, DEC-022 | summary: SETUP.md is the single hand-off document; "Keep AGENTS.md and README in sync with the shipped version." | R-012 |
| INT-009 DEC-029, DEC-030, DEC-035, DEC-036, DEC-037, DEC-038, DEC-039, DEC-040, DEC-041 | summary: main page = app's state-driven main page; setup view plus recording view; recording feedback stays in the nonactivating HUD; no third state-driven page; setup Test receipt; close is not Quit; start-at-login and its default | R-011 |
| INT-009 DEC-043 | "Replace the rendered Start dictating button with a non-actionable ready/hotkey hint instead; keep the setup window open and retain hold-right-Option dictation." — the ready/hotkey hint record that R-007 modifies (its text becomes binding-aware; the hold-right-Option expectation remains the default) | R-007, R-011 |
| INT-014 DEC-055, DEC-066, DEC-067; INT-018 DEC-060, DEC-061, DEC-068 | summary: dictation never touches the clipboard automatically; history is the durable record; the only clipboard write is the explicit History Copy | R-011, C-001 |

Every `R-*` below is listed in at least one row above, except clauses explicitly marked agent-owned in §3's Authority
column (`R-010`, and the marked details inside R-004/R-005/R-007/R-009/R-012). No row cites a record this draft did not
read directly.

### 2.2 Records this spec deliberately does not use as requirements

- `RES-020` (code inspection of the shipped monitor path) is factual context and motivates §4/§5; it adds no
  requirement and is not cited by any `R-*`.
- `ASM-001`…`ASM-006` in §9 are this draft's soft assumptions with stated consequences; none is an instruction.
- `OBS-*`, `ACT-*` and the remaining open question in state are out of scope and unread as authority.
- H46 items 1, 2 and 3 (Input Monitoring onboarding, clipboard, long-running recording) belong to other intents or to
  undecided work; §1 excludes them.
- The newer source-side checkpoint (another intent's Input Monitoring records) is **not** authority here: it is not in
  this run's authority file, and §1 excludes its surface from an INT-020 diff.

## 3. Normative requirements

Observable language only. `SD-*` describes engineering realization; `F-*`/`UC-*`/`T-*`/`MV-*` are verification
designs. Type and string examples are non-normative unless an `R-*` says otherwise.

**Authority column legend.** A `DEC-*`/`INT-*`/`H*` reference is human-approved authority. The marker `derived from
INT-020; agent-owned detail — SD-00x` means this spec's writer chose that mechanism to realize a human record that does
not dictate it; the build loop may revise it without a `.hai` change, and it must not be reported to the human as
DEC-authorized.

| ID | Requirement | Authority |
|---|---|---|
| R-001 | When `config.json` has no `dictation_shortcut` (field absent or `null`), or no config file exists, the effective binding shall be right Option (`CGKeyCode` 61) held alone. The load path shall write nothing and no load shall migrate, rewrite or normalize `dictation_shortcut`; first-run config creation by the existing `ShellEnvSeed.seedIfConfigMissing()` call (`MainPageRuntime.swift:469`, which constructs and writes a `PersistedConfig` at `ShellEnvSeed.swift:65-72`) is pre-existing seeding, not a load write. For that binding the five strings enumerated in R-007's first sentence shall be byte-identical to the base commit's copy, except the idle status line and the diagnostics TIP, where the base's lowercase "right option" becomes "right Option" (case only; `SD-011`). | DEC-071, DEC-079 |
| R-002 | The user shall be able to bind any representable combination: (a) one or more of the nine bindable modifier keys held alone — the eight physical modifier keys (left/right Control, Option, Shift, Command) plus `fn` (keyCode 63, `.maskSecondaryFn`) — or (b) any set of the five modifier flags (control, option, shift, command, function) plus one non-modifier key, including the empty modifier set (a bare key). Echo shall not pre-block, deny, require confirmation for, or silently replace any representable combination, including combinations listed in R-008's table. For this intent "representable" is scoped to keys that report a held state in the event streams Echo already observes. Caps Lock is the only excluded key: `DEC-080` makes that exclusion a human-approved limit (it latches on press, so it has no hold gesture), not a claim that Echo cannot see it. | DEC-072, DEC-080, INT-020 |
| R-003 | Matching shall be exact. A binding shall begin only while exactly the bound modifier flags and bound key are held; if any additional modifier flag is held, the binding shall not begin — including right Option with an extra modifier held (the implicit default is matched exactly too). A binding ends when its bound key(s) are no longer held, whatever the modifier state does at that moment: an extra modifier pressed or released mid-hold neither ends nor restarts it. | DEC-073, DEC-079 |
| R-004 | The setup page shall offer a shortcut capture control. Activating it shall enter an explicit recording state whose visible text states that the next combination will be bound; `Escape` or the control's cancel action shall abandon the capture with no config write and no saved-change claim; a completed capture shall be persisted immediately through R-005. While recording, captured keystrokes shall be consumed by the capture and shall not reach Echo's editable text fields. Capture mechanics (recording text, consumption, modifier-history rule) are this spec's realization. | INT-020, DEC-075, H46; derived from INT-020; agent-owned detail — SD-008 |
| R-005 | The chosen binding shall persist in `config.json` as `dictation_shortcut` and be restored at every launch. The write shall be a flock-guarded read-modify-write that preserves every sibling field (`transcription_provider`, `openai_api_key`, `openai_transcription_model`, `openai_transcription_endpoint`, `gemini_*`, `launch_at_login`). A present-but-unusable value shall be reported per R-009 and never silently repaired: its recognized raw fields are preserved across sibling read-modify-write saves through the lenient persisted model (`SD-015`), it stays unusable and reported, and the effective binding for that launch is right Option (R-001) until the user captures again. (A non-object JSON value has no recognized fields; a sibling save normalizes it to `{}` without changing any of those outcomes.) No migration, no schema version, no rewrite on load. Persistence mechanics are this spec's realization. | DEC-075; flock/RMW + encode contract: agent-owned detail — SD-001, SD-015 |
| R-006 | A saved binding shall take effect at the next monitor rebuild and shall never interrupt a live dictation session: while a session is in flight the previously installed monitor stays in place, and the new binding is used from the next session onward. When no session is in flight the rebuild happens at save time. | DEC-075 |
| R-007 | The setup page shall display the effective binding. Every user-facing string that names the hold key — setup subtitle, ready guidance, idle status line, dictation status for recording and short-hold, and the diagnostics TIP — shall name the effective binding, and for the R-001 default those strings shall equal the base commit's copy except the case fixes R-001 states. Two further surfaces become binding-neutral instead of dynamic: the HUD release hint and the History empty state. The hotkey status line appends the effective binding to its existing `backend: …` fragment, and the hotkey blocker names the binding. The string list and propagation are this spec's realization of "shown on the setup page"; the DEC set does not enumerate strings. | DEC-075, DEC-071, DEC-043; derived from INT-020; agent-owned detail — SD-011 |
| R-008 | When the effective binding equals an entry of a static table of combinations commonly reserved by macOS or other system shortcuts, Echo shall surface an advisory warning adjacent to the capture control and, when that binding is captured or saved, log it once (`dictation_shortcut_reserved shortcut=… name=…`). The warning shall never block, revert, delay or confirm the binding, and the user keeps the combination. A reserved value that reaches `config.json` only by hand edit still warns but needs no log line: the log site is pinned to capture/save time (`SD-012`). The table is a pure function of the binding; Echo reads no OS or third-party bindings, and the table's incompleteness is acceptable. | DEC-074 |
| R-009 | Shortcut conflicts shall be reported, never silently swallowed: (a) the monitor cannot start, or is stopped, → the existing `.hotkey` setup blocker and its status text, naming the binding; (b) the active backend set is reported through the existing `backendDescription` display so a poll-only fallback is visible, and the diagnostics output names the binding; (c) a present-but-unusable `dictation_shortcut` → advisory text beside the control plus exactly one log line per launch; (d) a failed shortcut write → the typed persistence failure rendered beside the control. None of these may be reported only in a log. The four surfaces are this spec's realization of "conflicts are reported instead of failing silently". | DEC-075; derived from INT-020; agent-owned detail — SD-012 |
| R-010 | The setup page shall offer a reset-to-default action that removes the saved field (absent, not "right option persisted") and restores R-001, taking effect at the next monitor rebuild under R-006. The DEC set does not ask for a reset action; this is an agent-owned convenience that makes R-001's resting state reachable in one action. | derived from INT-020; agent-owned detail — SD-009 |
| R-011 | Existing behaviour shall be preserved: setup readiness blockers and ordering, permission gating, `reconcileController` retirement/busy rules, the nonactivating recording HUD, history, insertion, login, diagnostics, the Services item and the main-page tab shell. An install that never opens the capture control shall behave as at the base commit, except for the accepted deltas this spec discloses: R-003's exactness rule (taken with `DEC-079`), the binding-neutral HUD release hint, the binding-neutral History empty-state copy, the hotkey status line's appended binding, the hotkey blocker's named binding, and the two R-001 case fixes. | INT-009 DEC-029, DEC-030, DEC-035, DEC-036, DEC-037, DEC-038, DEC-039, DEC-040, DEC-041, DEC-043; DEC-071, DEC-079; INT-014 DEC-055, DEC-066, DEC-067; INT-018 DEC-060, DEC-061, DEC-068 |
| R-012 | Repository documentation shall describe the configurable shortcut consistently: `README.md` and `docs/SETUP.md` wherever they name right Option as the hold key, and `docs/SETUP.md` shall document the persisted `dictation_shortcut` key and the capture/reset controls (wording and placement: derived from INT-020; agent-owned detail — SD-008, SD-009). `AGENTS.md` gains exactly one repo-map line naming `Sources/superwhisper/DictationShortcut.swift` and no other edit: it has no right-Option hotkey line, so G6's `grep -in 'right[ -]option' AGENTS.md` stays empty and its existing `HotkeyMonitor.swift` repo-map line at `AGENTS.md:20` stays accurate — that is what keeps `DEC-022`'s "keep AGENTS.md and README in sync with the shipped version" true for the new source file. `devlogs.md` is governed by repo policy, not by this requirement (`C-005`). | INT-005 DEC-020, DEC-022; SETUP capture/reset clause: derived from INT-020; agent-owned detail — SD-008, SD-009 |

### 3.1 Build constraints (not product requirements)

These constrain how R-001…R-012 may be realized. They come from repository policy
([AGENTS.md](<AGENTS.md>)) and this run's scope, not from a human `.hai` record; they are therefore `C-*`, not `R-*`.

| ID | Constraint | Checked by |
|---|---|---|
| C-001 | No pasteboard API site may be added, removed or moved. `Tests/EchoTests/PasteboardInvariantTests.swift` must pass byte-identically (sha256 `3be0d7d…`, unchanged since `HEAD`), including its two allowed sites and token counts. **Token rule (hard):** that guard's family-B token list — `maskCommand`, `kVK_ANSI_V`, `osascript`, `NSAppleScript`, `dlsym`, `NSClassFromString` — is textually forbidden in every scanned product and test file, comments included. The Command flag must therefore be encoded without those literals: map `DictationShortcutModifier` → `NSEvent.ModifierFlags` (`.command`, `.option`, `.shift`, `.control`, `.function`; an AppKit import is permitted for this mapping) and convert that flag's `rawValue` into the needed flag type. No forbidden literal may appear in code or comments. | T-009, G3, G5; reviewer `grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests` (hits only in the guard file, §3.1) |
| C-002 | No new `try`/`catch` or `do`/`catch` block in `Sources/` or `Tests/`, including in new untracked files. Recoverable failures use the existing `try?` + typed `Result` + surfaced status/log pattern. | T-011, G5 |
| C-003 | Automated tests stay offline: no real TCC, microphone, login, pasteboard, provider, global-input or local-key-monitor operation; the capture source, key state, clock and monitor factory are injected. | T-001…T-008, T-012, §11.3 |
| C-004 | Minimal diff: no unrelated rename, reformat or refactor; no new dependency/target/module; new source lives in the existing `Echo` target. | G6, G7 |
| C-005 | Repository policy (not a `.hai` record): `devlogs.md` records the change, as `AGENTS.md` requires for user-facing behaviour; README/SETUP stay in sync per `DEC-022`. | G6 prose criterion, G5 path allowlist |

**C-001 token rule, and how to verify it.** `testNoClipboardMediatedPasteOrDynamicDispatchVectorExists`
(`Tests/EchoTests/PasteboardInvariantTests.swift:672-715`) counts each family-B token (table at `:133-140`) in every
product file and every non-guard test file after normalization strips only whitespace/newlines (`:251-265`), so a
comment containing a token fails exactly like code does; the file itself is pinned byte-identically and cannot be
relaxed. Verify from the worktree root, expecting hits **only** in the guard's own token table and probes:

```bash
grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests
```

The rule exists because the guard's purpose is "no clipboard-mediated paste", which a Command-modifier comparison does
not violate; the token-free encoding above keeps a functionally correct implementation green.

## 4. Architecture and component boundaries

### 4.1 Files touched

| File | Change | Stays untouched |
|---|---|---|
| `Sources/superwhisper/DictationShortcut.swift` (**new**) | `DictationShortcutModifier` (five cases incl. `function`), `DictationModifierKey` (nine cases incl. `function` = keyCode 63), `DictationShortcut` (+ factories/normalization/`displayName`), `DictationShortcutSetting`, `ShortcutKeyLabel`, `ShortcutInputState` + `beginSatisfied`/`endReleased` predicates, `ShortcutCaptureInput`/`Draft`/`Outcome` + pure reducer, `ShortcutReservedClassifier` + table, `ShortcutPressTracker` (two-predicate debounce state machine). No I/O. AppKit is imported only for the `NSEvent.ModifierFlags` ↔ `CGEventFlags` mapping that encodes the Command flag without the guard's forbidden literals (`C-001`); no family-B token may appear in this file's code or comments. | — |
| [HotkeyMonitor.swift](<Sources/superwhisper/HotkeyMonitor.swift>) | `GlobalModifierMonitor` → `GlobalShortcutMonitor(shortcut:onKeyDown:onKeyUp:keyState:flagsState:)`; protocol renamed `ModifierMonitoring` → `ShortcutMonitoring` with the same three members (SD-006). Also hosts `ShortcutCaptureSource` and its only production implementation `LocalKeyCaptureSource` (local `NSEvent` monitor that consumes events) — the file already imports AppKit (`:1`). Tap mask `.flagsChanged\|.keyDown\|.keyUp`, and the key filter admits the bound key code **plus the nine bindable modifier key codes** (58/61/59/62/56/60/55/54/63) so a same-flag sibling press arrives as an event (SD-005; cost: one comparison per event); `NSEvent` matching `[.flagsChanged, .keyDown, .keyUp]` with the same key filter; generalized poll sampling (bound key(s), the nine modifier key codes incl. `fn` 63, and flags, SD-005); press/release handled by `ShortcutPressTracker`; `optionFallbackKeyCode` and the sibling-Option guard removed; `rightOptionKeyCode` kept and reused by `optionRight.keyCode` (N04). | The protocol's member set (`backendDescription`, `start`, `stop`), tap re-enable on `.tapDisabledByTimeout`/`.tapDisabledByUserInput`, the 35 ms/4-poll/×6 debounce numbers, the `EchoLogger` start line |
| [Transcriber.swift](<Sources/superwhisper/Transcriber.swift>) | `PersistedConfig.dictationShortcut` (+ defaulted parameter so existing constructions compile), `CodingKeys` case `dictation_shortcut`, `PersistedDictationShortcut` with lenient non-throwing decode and raw-field encode (`SD-015`); `AppConfig.dictationShortcut`; `AppConfig.save(dictationShortcut:to:)`. No separate load function (N05). | Every existing save/load, `withConfigLock`, `readPersisted`, `write`, `ConfigPersistenceFailure` cases, provider/Gemini/login behavior |
| [MainPageRuntime.swift](<Sources/superwhisper/MainPageRuntime.swift>) | `makeMonitor` gains the binding parameter; `saveDictationShortcut` seam; `setDictationShortcut`/`resetDictationShortcut`; monitor built from `state.activeDictationShortcut` (SD-013); unreadable-shortcut log once per launch in `start` (SD-012/F-004); pure `HotkeyDiagnostics` builder at file scope (`SD-014`) that `liveDiagnostics` calls, including the binding-aware TIP. | `reconcileController`'s ordering/guards, `hotkeyDown`/`hotkeyUp`, permission/login/history effects, pasteboard Copy site |
| [AppStore.swift](<Sources/superwhisper/AppStore.swift>) | `AppEvent.dictationShortcutChanged(Result<AppConfig, ConfigPersistenceFailure>)` + reducer arm (observe saved config, force one rebuild, clear/set the failure); `updateDerivedTexts` (`:285-300`) gains **one argument** at its `AppBehavior.runtimeText` call (`:299`): `state.savedDictationShortcut.effective`, passed as the new defaulted `shortcut:` parameter (SR3-001 option (b) — one call site instead of snapshot plumbing). | Every other event/reducer arm, the snapshot's nine existing fields (`:144-154`), effects table |
| [AppState.swift](<Sources/superwhisper/AppState.swift>) | `dictationShortcutFailure`, `activeDictationShortcut`, `savedDictationShortcut`, shortcut-aware `dictationStatus` (`:120-134`), `setupReadiness` (`:136-141`), `AppBehavior.runtimeText` (`:184-210`, string at `:199`) gains a defaulted `shortcut: DictationShortcut = .rightOption` parameter and renders the effective binding in the idle status line; `SetupReadiness` gains a defaulted binding parameter. | Projections, the status vocabulary (the set of statuses), permission text, `AppRefreshSnapshot`'s field set (`:144-154`) |
| [SetupState.swift](<Sources/superwhisper/SetupState.swift>) | `SetupReadiness.guidance` renders the bound label (`:154-158`); `init(…, dictationShortcut:)` with a default argument (`:160-170`). | `SetupBlocker`, blocker ordering, `ProviderSetupState` |
| [EchoWindowController.swift](<Sources/superwhisper/UI/EchoWindowController.swift>) | New "Dictation shortcut" card: value label, Record/Cancel, Reset, warning detail, save-failure detail, unreadable advisory, `identify(…, "shortcut-*")` ids; capture state machine + injected `makeCaptureSource`; subtitle (`:337`), readyHint (`:185`), hotkey-detail (`:212-218`) copy use the label; `hotkey-status` stays `:390`. | Card/layout conventions, existing ids and assertions, tab shell, render order |
| [AppDelegate.swift](<Sources/superwhisper/AppDelegate.swift>) | Two callback wires: `onShortcutCaptured`, `onShortcutReset` (pattern at `:51-67`). | Everything else |
| [RecordingHudController.swift](<Sources/superwhisper/UI/RecordingHudController.swift>) | Release hint becomes binding-neutral ("Release to transcribe", `:91`), so it is never wrong for a custom binding. | HUD layout, nonactivating behavior, timer/waveform |
| [HistoryPageView.swift](<Sources/superwhisper/UI/HistoryPageView.swift>) | Empty-state copy becomes binding-neutral ("…hold your dictation shortcut to dictate…", `:12`). | Tile rendering, Clear/Copy |
| `README.md`, `docs/SETUP.md`, `AGENTS.md`, `devlogs.md` | R-012/C-005 documentation: README/SETUP copy wherever it names right Option as the hold key; SETUP documents `dictation_shortcut` and the capture/reset controls; AGENTS.md gains exactly one repo-map line for `Sources/superwhisper/DictationShortcut.swift` and no other edit (no right-Option hotkey line to fix, `:20` unchanged); `devlogs.md` gains the change entry. | Every other doc and section; no unrelated rewrite |
| Tests | New `Tests/EchoTests/DictationShortcutTests.swift`; targeted edits to `MainPageRuntimeTests`/`MainPageIntegrationTests`/`AppConfigTests`/`MainPageViewTests`/`MainPageStateTests`/`AppStoreFlowTests`/`AppBehaviorTests` (§11, §11.1). | Every other test; `PasteboardInvariantTests` byte-identical |

Not touched: `DictationController.swift`, `TranscriptionHistory*`, `TextPaster*`, `ProviderConnection.swift`,
`LaunchAtLogin.swift`, `UI/EchoMainMenu.swift`, `Speech*`, `ShellEnvSeed.swift`, `scripts/`, `Package.swift`.

### 4.2 Injected boundaries that make it offline-testable

1. **Monitor factory** — `makeMonitor(binding, down, up) -> any ShortcutMonitoring` (existing seam, one parameter
   wider). Tests record the binding each built monitor received.
2. **Capture source** — `ShortcutCaptureSource` protocol with `start(onEvent:) -> Bool` / `stop()`;
   `LocalKeyCaptureSource` (defined in `HotkeyMonitor.swift`) is the only production implementation and is installed
   through `EchoWindowController.makeCaptureSource` (default closure), so tests push synthetic
   `ShortcutCaptureInput` values and never install a local key monitor. `stop()` is called on completion, cancel,
   reset, window close and teardown (SD-008, §5.4).
3. **Key/flag state for the poll** — `GlobalShortcutMonitor` takes `keyState: (Int64) -> Bool` and
   `flagsState: () -> Set<DictationShortcutModifier>`, defaulting to `CGEventSource`; the debounce machine itself
   lives in the pure `ShortcutPressTracker`, so it is tested with synthetic samples.
4. **Config file URL** — existing `to url:` overloads; tests use `TestPaths` run-owned directories.
5. **Runtime clock/now** — existing `now` seam, unchanged.
6. **Diagnostics text** — pure `HotkeyDiagnostics.text(binding:backend:hasEventDrivenBackend:)` (`SD-014`), called
   by production `liveDiagnostics` and directly by tests; no live work in the builder.

## 5. Data model, I/O contracts, validation and state ownership

### 5.1 Persisted shape (non-normative JSON example)

```json
{
  "transcription_provider": "gemini",
  "gemini_project": "their-project",
  "launch_at_login": true,
  "dictation_shortcut": {
    "kind": "key_combination",
    "modifiers": ["shift", "command"],
    "key_code": 2,
    "key_label": "D"
  }
}
```

Modifier-only variants: `{"kind": "modifier_keys", "modifier_keys": ["option_right"]}` and, for `fn`,
`{"kind": "modifier_keys", "modifier_keys": ["function"]}`. A combination with `fn` is
`{"kind": "key_combination", "modifiers": ["function"], "key_code": 2}`. Reset removes the key entirely (the encoder
omits a `nil` optional). `key_label` is display-only and never used for matching; a config without it renders from the
static label table.

### 5.2 Decode / encode compatibility

- Field absent or `null` → `DictationShortcutSetting.default` → R-001. No write on the load path, and no load migrates
  or normalizes `dictation_shortcut` (R-001, R-005; first-run `ShellEnvSeed` seeding is a separate, pre-existing write
  path).
- Field present and valid → `.configured(shortcut)`.
- Field present but not decodable, or decodable but not representable (unknown `kind`, empty `modifier_keys`,
  duplicate keys, an unknown **or cross-wired** modifier token, a `key_combination` whose `key_code` is a modifier key
  code, `key_code` outside `0…127`) → `PersistedDictationShortcut.isValid == false` → `.unreadable`. The two token
  enums are field-specific, so a lenient decoder cannot accept a cross-wired value: `modifier_keys` takes the nine
  sided `DictationModifierKey` tokens (`control_left`…`command_right`, `function`; e.g. `"modifier_keys":
  ["option_right"]`), while `modifiers` takes the five flag-level `DictationShortcutModifier` tokens (`control`,
  `option`, `shift`, `command`, `function`). `"modifier_keys": ["command"]` and `"modifiers": ["option_right"]` are
  therefore unknown tokens → `.unreadable`. The rest of the config still decodes and R-009(c) reports it.
- Decoding is lenient only for this optional field: `PersistedConfig`'s synthesized `Codable` stays as it is, and
  `PersistedDictationShortcut.init(from:)` must not throw. It validates `decoder.container(keyedBy:)` with `try?`, so a
  non-object JSON value (for example `"dictation_shortcut": "right_option"`) yields an all-nil, `isValid == false`
  model instead of making the whole config `invalidExistingConfig`.
- **Encode/preservation contract (SD-015).** `PersistedDictationShortcut` declares exactly five `CodingKeys`
  (`kind`, `modifier_keys`, `modifiers`, `key_code`, `key_label`) and a custom `encode(to:)` that re-emits the decoded
  raw field values and nothing else: `isValid` is a decode-time verdict, is not a `CodingKey`, and **no `isValid` key
  is ever written**. Guarantee, restated precisely: a saved value is *preserved across sibling read-modify-write
  saves through the lenient model*; unknown keys inside the object are dropped like every other unknown key in
  `config.json`; a non-object value has no raw fields, so a sibling save rewrites it as `{}` (still unusable, still
  reported, effective binding unchanged, no crash).
- Forward compatibility is two-sided: an older Echo build ignores the unknown key when reading (per-key JSON
  decoding) but **drops it on its next write**, because its `PersistedConfig` has no such field. A newer build sees
  absent → default. No version number, no migration.

### 5.3 Boundary I/O contracts

| Boundary | Input | Output | Validation | Failure behaviour |
|---|---|---|---|---|
| Config read (load) | file `Data` at a `URL` | `AppConfig` whose `dictationShortcut` is `.default`/`.configured`/`.unreadable` (via `readPersisted`/`loadForDisplay`) | shape + representability (§5.2) | `.invalidExistingConfig` only when the whole file is undecodable (pre-existing); `.unreadable` for this field alone |
| Config write (save) | `DictationShortcut?` (`nil` = reset) + `URL` | `Result<AppConfig, ConfigPersistenceFailure>` | in-memory type is total; re-encodes under `withConfigLock` | `.writeFailed` if the encode/atomic write fails; nothing else is modified |
| Capture source | `ShortcutCaptureInput` (flagsChanged/keyDown, key code, active modifiers, characters) | `ShortcutCaptureOutcome` (`.pending`, `.captured`, `.cancelled`, `.ignored`) | Escape cancels; Caps Lock ignored; `fn` and every other modifier/key representable | no failure path; an unfinished capture simply stays pending; `stop()` on completion/cancel/reset/close/teardown |
| Matcher | `ShortcutInputState` (modifier flags, tracked sided modifier keys, keys down) | begin predicate = exact match; end predicate = bound key(s) released | pure, total | none |
| Monitor lifecycle | binding + callbacks | `start() -> Bool`, `backendDescription`, down/up callbacks | existing | `start()` false or no event-driven backend → `.hotkey` blocker / reported backend (R-009) |
| Setup display | `AppState` | labels and advisory strings | pure projection | no failure path |
| Diagnostics | binding (`AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption`, read beside the existing `AppConfig.load()` in `liveDiagnostics`, `MainPageRuntime.swift:584-608`, load at `:586`) + backend description + `hasEventDrivenBackend` | `String` (pure builder) | pure, total | no failure path |

### 5.4 State ownership — persisted vs transient

| State | Owner | Lifetime |
|---|---|---|
| `dictation_shortcut` (the binding) | `PersistedConfig` → `AppConfig.dictationShortcut` | persisted, survives launches |
| Binding the next session uses ("effective binding") | `AppState` projection `setup.saved?.dictationShortcut.effective ?? .rightOption` (SD-013) | recomputed from saved config; can differ from the installed monitor during R-006 deferral |
| Installed monitor's binding | the live monitor instance | per monitor instance, until the next rebuild |
| Capture in-progress flag, held-modifier draft, live preview | `EchoWindowController` (MainActor UI state) | transient, never persisted; `stop()` clears it on completion, cancel, reset, window close and deinit |
| `dictationShortcutFailure` | `AppState` | transient UI feedback until the next successful save |
| `backendDescription`, `isMonitoring`, down/up counters | `AppState` | transient runtime observation |

Nothing else persists. No draft of a captured-but-unsaved binding exists: capture completion writes immediately
(R-004), and reset writes absence (R-010).

## 6. Flows

**F-001 — capture and save a combination.** Setup page → "Record shortcut" → `beginShortcutCapture()` installs the
injected capture source and shows the recording state → the user presses ⌘⇧D → `.captured(.key([shift, command], 2,
"D"))` → source stops, `onShortcutCaptured` → `runtime.setDictationShortcut` → `save(dictationShortcut:to:)` →
`.dictationShortcutChanged(.success(config))` → reducer observes the config, sets one pending rebuild →
`reconcileController()` rebuilds the monitor with the new binding (immediately when idle) → the card and R-007 copy
re-render from the new state.

**F-002 — modifier-only binding.** Record → hold right Option alone → release → `.captured(.modifierKeys([.optionRight]))`
(the set held immediately before the final release) → saved as `modifier_keys: ["option_right"]`. Multi-key variant:
hold ⌃⌥ (left Control, right Option), release both → `["control_left", "option_right"]`, matched exactly. `fn`
variant: hold only `fn` → release → `.captured(.modifierKeys([.function]))` → `modifier_keys: ["function"]`
(`DEC-080`).

**F-003 — exact-match begin, key-release end.** Monitor receives `flagsChanged`/`keyDown` → builds
`ShortcutInputState` → the **begin** predicate is true only when the flag set and key set match exactly →
`ShortcutPressTracker` emits `.down` once (repeat `keyDown` is throttled by the pressed flag) → runtime starts a
session. The **end** predicate is true only when the bound key(s) are no longer held — a `keyUp` for the bound key, or
for a modifier-only binding the bound modifier keys no longer all being down. While the session runs, an extra
modifier pressed or released changes neither predicate's end condition, so recording continues; when the end predicate
holds, the tracker's release streak reaches the threshold → `.up` → session ends. With an extra modifier held at
begin time the begin predicate never becomes true, so no session starts; with an extra modifier pressed mid-hold the
end predicate stays false, so the session does not end.

**F-004 — launch restore.** `prepareConfiguration`/`readSaved` decode the field → absent → `.default` (right Option,
R-001 copy); valid → `.configured`; unreadable → `.unreadable` → right Option is effective, the card shows the advisory
text, and `MainPageRuntime.start` logs **once per launch**, after `observeSavedSettings()`:
`EchoLogger.log("dictation_shortcut_unreadable source=config")` (the load path is called two-to-three times per launch,
so no load function logs). Monitor built from the effective binding on the first `refresh()`.

**F-005 — reset to default.** "Reset to default" → `runtime.resetDictationShortcut()` →
`save(dictationShortcut: nil)` → the key is omitted from the rewritten file → success path re-observes the config →
rebuild → R-001 copy and behaviour. `captureSource.stop()` runs as part of the reset.

**F-006 — invalid or reserved capture.** Reserved: capture completes and saves (never blocked, DEC-072/DEC-074); the
classifier returns the table entry; the warning text renders beside the control and
`EchoLogger.log("dictation_shortcut_reserved shortcut=… name=…")`. Escape: `.cancelled`, no write, recording state
clears, the previously saved binding and its text are unchanged. Caps Lock only: `.ignored`, capture stays recording,
preview text advises pressing another combination (`fn` alone is a valid capture, not `.ignored`).

**F-007 — monitor start failure / degraded backend.** `start()` returns false → existing path clears the controller
and sends `.monitoringUpdated(isMonitoring: false, backendDescription: "none")` → `.hotkey` blocker → hotkey status
names the binding and the guidance (R-009a). Poll-only: `backendDescription` is `"poll"`, the status line keeps its
`backend: …` fragment with the binding appended, diagnostics names the binding (R-009b).

## 7. Use cases

| ID | Scenario | Covers |
|---|---|---|
| UC-001 | Fresh install, no config: holding right Option dictates; the R-007 strings match the base commit apart from the two documented case fixes. | R-001, R-011 |
| UC-002 | Bind ⌘⇧D on the setup page, use it, see it named in the setup page, the idle status line, the dictation status and the diagnostics output. | R-002, R-004, R-005, R-007 |
| UC-003 | Bind a modifier-only combination (right Option re-bound explicitly, ⌃⌥, or `fn` alone), use it, restart, use it again. | R-002, R-005, R-006 |
| UC-004 | Exactness negative controls and the mid-hold case: with the default, Shift+right Option does not dictate; with ⌘⇧D, ⌘⇧⌃D does not dictate; starting with ⌘⇧D and pressing ⌃ mid-hold keeps the recording running, releasing ⌃ does not end it, and only releasing D ends it. | R-003 |
| UC-005 | Bind a reserved combination (⌘Space): warning appears, binding is kept and functional. | R-008 |
| UC-006 | Relaunch after binding: the binding is restored and active from the first monitor build. | R-005, R-006 |
| UC-007 | Save a new binding during a live session: the session finishes on the old binding, the next session uses the new one. | R-006 |
| UC-008 | Conflict paths: monitor refuses to start; saved value unreadable; shortcut write fails; reset to default. | R-009, R-010 |

## 8. Interface sketch (Swift; non-normative but concrete)

```swift
enum DictationShortcutModifier: String, CaseIterable, Codable, Sendable {
    case control, option, shift, command, function          // five modifier flags
    var symbol: String { … }        // "⌃" "⌥" "⇧" "⌘" "fn"
    var flag: CGEventFlags { … }    // NSEvent.ModifierFlags (.command … .function) → rawValue; never the maskCommand literal (C-001)
    var displayName: String { … }   // "Control" … "fn"
}

enum DictationModifierKey: String, CaseIterable, Codable, Sendable {
    case controlLeft = "control_left", controlRight = "control_right"
    case optionLeft = "option_left", optionRight = "option_right"
    case shiftLeft = "shift_left", shiftRight = "shift_right"
    case commandLeft = "command_left", commandRight = "command_right"
    case function = "function"                            // keyCode 63, no side (DEC-080)
    var keyCode: Int64 { … }   // 59/62, 58/61 (optionRight returns rightOptionKeyCode), 56/60, 55/54, 63
    var modifier: DictationShortcutModifier { … }
    var displayName: String { … }         // "right Option", "fn"
}

struct DictationShortcut: Equatable, Sendable {
    enum Binding: Equatable, Sendable {
        case modifierKeys([DictationModifierKey])          // ≥1 key, normalized
        case key(modifiers: [DictationShortcutModifier], keyCode: Int, keyLabel: String?)
    }
    let binding: Binding
    static let rightOption: DictationShortcut
    static func modifierKeys(_ keys: [DictationModifierKey]) -> DictationShortcut?
    static func key(modifiers: [DictationShortcutModifier], keyCode: Int, keyLabel: String?) -> DictationShortcut?
    var displayName: String   // "right Option" | "left Control + right Option" | "⇧⌘D" | "fn" | "D"
}

enum DictationShortcutSetting: Equatable, Sendable {
    case `default`
    case configured(DictationShortcut)
    case unreadable
    var effective: DictationShortcut { … }   // .default/.unreadable → .rightOption
}

/// Lenient decode target: never throws, so a bad preference cannot make the whole config undecodable.
struct PersistedDictationShortcut: Codable, Equatable {
    var kind: String?
    var modifierKeys: [String]?      // "modifier_keys"
    var modifiers: [String]?
    var keyCode: Int?                // "key_code", accepted 0…127
    var keyLabel: String?            // "key_label", display only
    var isValid: Bool                // decode-time verdict; not a CodingKey; never encoded (SD-015)
    init(from decoder: Decoder) throws   // try? container; non-object → all nil, isValid false
    func encode(to encoder: Encoder) throws   // re-emits the five raw fields only
}

struct ShortcutInputState: Equatable, Sendable {
    var modifierFlags: Set<DictationShortcutModifier>
    var modifierKeys: Set<DictationModifierKey>   // sided keys plus .function
    var keysDown: Set<Int>
}
extension DictationShortcut {
    func beginSatisfied(by state: ShortcutInputState) -> Bool    // exact match (DEC-073, DEC-079)
    func endReleased(by state: ShortcutInputState) -> Bool       // bound key(s) released (R-003)
}

struct ShortcutPressTracker: Equatable, Sendable {
    enum SignalSource { case event, poll }
    enum Transition: Equatable { case none, down, up }
    private(set) var isPressed: Bool
    mutating func ingest(beginSatisfied: Bool, endSatisfied: Bool, source: SignalSource) -> Transition  // 0.035 s / 4-poll / ×6 preserved
}

struct ShortcutCaptureDraft: Equatable, Sendable {
    var heldModifierKeys: [DictationModifierKey]          // press order; last release decides (SD-008)
    var activeModifiers: Set<DictationShortcutModifier>   // flags at the input being processed
    var lastNonModifierKeyCode: Int?
    var lastNonModifierKeyLabel: String?
}
struct ShortcutCaptureInput: Equatable, Sendable {
    enum Kind: Equatable, Sendable { case flagsChanged, keyDown }
    let kind: Kind
    let keyCode: Int
    let activeModifiers: [DictationShortcutModifier]
    let charactersIgnoringModifiers: String?
}
enum ShortcutCaptureOutcome: Equatable, Sendable {
    case pending(held: [DictationModifierKey], preview: String?)
    case captured(DictationShortcut)
    case cancelled
    case ignored                     // Caps Lock, and any unstorable shape
}
enum ShortcutCaptureReducer {
    static func apply(_ input: ShortcutCaptureInput, to draft: inout ShortcutCaptureDraft) -> ShortcutCaptureOutcome
}

struct ReservedEntry: Equatable, Sendable { let name: String; let modifiers: [DictationShortcutModifier]; let keyCode: Int }
enum ShortcutReservedClassifier {
    static let table: [ReservedEntry]
    static func reservation(for shortcut: DictationShortcut) -> ReservedEntry?
    static func warningText(for shortcut: DictationShortcut) -> String?
}

/// Pure diagnostics builder (SD-014); production liveDiagnostics calls it, offline tests call it directly.
enum HotkeyDiagnostics {
    static func text(binding: DictationShortcut, backend: String, hasEventDrivenBackend: Bool) -> String
    // "PASS hotkey monitor start (event-driven backend active) · binding: right Option"
    // "INFO hotkey backend=eventTap,poll · binding: right Option"
    // "TIP hold right Option for 1s and click Refresh Status"
    // liveDiagnostics supplies binding = AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption (MainPageRuntime.swift:586; SD-014)
}

@MainActor protocol ShortcutCaptureSource: AnyObject {
    func start(onEvent: @escaping (ShortcutCaptureInput) -> Void) -> Bool
    func stop()
}
@MainActor final class LocalKeyCaptureSource: ShortcutCaptureSource { … }   // in HotkeyMonitor.swift; consumes events

final class GlobalShortcutMonitor: @unchecked Sendable {                     // was GlobalModifierMonitor
    init(shortcut: DictationShortcut,
         keyState: @escaping (Int64) -> Bool = {   // same two sources as today's poll (HotkeyMonitor.swift:237-240)
             CGEventSource.keyState(.hidSystemState, key: CGKeyCode($0))
                 || CGEventSource.keyState(.combinedSessionState, key: CGKeyCode($0))
         },
         flagsState: @escaping () -> Set<DictationShortcutModifier> = { … },
         onKeyDown: @escaping () -> Void, onKeyUp: @escaping () -> Void)
    // Event key filter (SD-005): bound key code + the nine modifier key codes
    // (58/61/59/62/56/60/55/54/63), so a same-flag sibling press is event-observed.
    var hasEventDrivenBackend: Bool
}

// MainPageDependencies (main runtime seams; labels fixed, order may move)
let makeMonitor: (DictationShortcut, @escaping @MainActor () -> Void, @escaping @MainActor () -> Void) -> any ShortcutMonitoring
let saveDictationShortcut: (DictationShortcut?) -> Result<AppConfig, ConfigPersistenceFailure>

// MainPageRuntime
func setDictationShortcut(_ shortcut: DictationShortcut)
func resetDictationShortcut()

// AppConfig
static func save(dictationShortcut: DictationShortcut?, to url: URL) -> Result<AppConfig, ConfigPersistenceFailure>

// AppState / AppStore
var dictationShortcutFailure: ConfigPersistenceFailure? { get set }
var activeDictationShortcut: DictationShortcut { get }          // the binding the next session uses (SD-013)
var savedDictationShortcut: DictationShortcutSetting { get }
case dictationShortcutChanged(Result<AppConfig, ConfigPersistenceFailure>)
static func runtimeText(for snapshot: AppRefreshSnapshot, runtimeOverride: String?,
                        shortcut: DictationShortcut = .rightOption) -> String   // idle line names the binding

// EchoWindowController
var onShortcutCaptured: ((DictationShortcut) -> Void)?
var onShortcutReset: (() -> Void)?
var makeCaptureSource: () -> any ShortcutCaptureSource      // default: { LocalKeyCaptureSource() }
```

## 9. Assumptions and agent decision log

### 9.1 Assumptions (soft; consequence if false)

| ID | Assumption | If false |
|---|---|---|
| ASM-001 | A listen-only `CGEvent` tap and `NSEvent` global monitor can observe `.keyDown`/`.keyUp` for arbitrary keys, and `.flagsChanged` for `fn` (keyCode 63), under the same Input Monitoring grant that already feeds `.flagsChanged` today. | Keep `.flagsChanged` for modifier-only bindings and report key-combination bindings as degraded (poll-only) through R-009b; do not add a new permission prompt. |
| ASM-002 | `NSEvent.charactersIgnoringModifiers` yields a usable label for the captured key on the user's layout. | Fall back to the static label table and finally "Key \(keyCode)"; matching is unaffected because the label is display-only. |
| ASM-003 | The event stream has no replay: a key already held before the monitor starts produces no synthetic event. The 35 ms poll reconstructs current key state for the sampled codes, so pre-held keys are visible to the poll (the base monitor already fires for a right Option held at start), while held `fn`/combination state is seen at the next sample rather than instantly. | Nothing breaks: exactness is evaluated over state observed since start, and a pre-held modifier is picked up by the poll within one interval; documented in SD-003/SD-005. |
| ASM-004 | macOS/third-party reserved combinations cannot be read programmatically, so the warning table is static and incomplete. | Warning coverage is narrower; R-008's "incompleteness is acceptable" already covers it. |
| ASM-005 | Pure shortcut logic can be tested without a running app event loop, as the existing suites already do. | Tests would have to drive an `NSApplication` run loop, which C-003 forbids; the pure/OS split in §4.2 avoids that. |
| ASM-006 | The 336 discovered baseline methods pass at this commit (round-2 review recorded `Executed 336 tests, with 0 failures`; not re-run by this writer). | The build loop's G4 baseline is red before the change; escalate rather than adjust this spec. |

### 9.2 Reversible engineering decisions (agent-owned)

| ID | Decision | Rationale | Reversibility |
|---|---|---|---|
| SD-001 | One nested optional object `dictation_shortcut` with a `kind` discriminator, decoded leniently into `.default`/`.configured`/`.unreadable`; no schema version; reset = key omitted. | Matches the flat snake_case, optional-field precedent of `launch_at_login`; a single object keeps the file hand-editable; lenient decode prevents one bad preference from bricking `AppConfig` (`invalidExistingConfig` would otherwise block every save). | Field name/shape is local to `PersistedConfig` + one decoder; changing it later needs a migration, which is why absent-means-default is chosen now. |
| SD-002 | Two binding kinds: sided physical modifier keys (including `fn`) for modifier-only bindings, flag-level modifiers (including `.function`) for key combinations. Caps Lock is not bindable, by human decision. | The default is right Option *specifically* (left Option must not fire), so modifier-only bindings need sides; ⌘⇧D must not care which Shift, so key combinations need flags. `DEC-080` makes `fn` bindable like the eight physical keys; Caps Lock latches on press and has no hold gesture, which is the human-approved reason it stays out. | Binding kinds are internal to `DictationShortcut`; a future third kind decodes as `.unreadable` and is reported, not crashed on. |
| SD-003 | Two predicates over one `ShortcutInputState`: **begin** = exact match of modifier flags and bound key/key set; **end** = the bound key(s) are no longer held, independent of modifier flags. Other non-modifier keys being held does not block a modifier-only binding. | `DEC-073`/`DEC-079` fix begin; R-003's second sentence fixes end, and today's monitor already ignores a modifier pressed on a different key code mid-hold, so key-release end preserves that behaviour instead of truncating recordings. | Predicates are two pure functions. |
| SD-004 | Extract the press/release machine into `ShortcutPressTracker` with the two predicates above, and keep today's numbers (0.035 s, 4 polls, ×6 when no event release was seen); drop `optionFallbackKeyCode` and its sibling-Option guard. | Mechanical generalization preserves release latency and debounce by construction. The tracker can no longer derive begin and end from one boolean (SR2-003), so `ingest` takes both. The sibling guard's premise (tolerate a second Option key) is incompatible with exact begin matching, which never starts when another Option key is down. | Restoring the guard is a local change in the tracker; the numbers are constants. |
| SD-005 | Backends: tap mask `.flagsChanged\|.keyDown\|.keyUp` filtered to the bound key code **plus the nine bindable modifier key codes** (58/61/59/62/56/60/55/54/63); `NSEvent` matching `[.flagsChanged, .keyDown, .keyUp]` with the same key-code filter; poll samples `CGEventSource.keyState` for the bound key, the nine bindable modifier key codes (58/61/59/62/56/60/55/54/63) and `flagsState` for flags. The widened event filter is what makes R-003/SD-004's "never starts when another Option key is down" true over **event-observed** sided state: a same-flag sibling press (left Option while the binding is right Option) now arrives as a `flagsChanged` event the tap and the global monitor deliver and the matcher sees, instead of waiting for the next 35 ms poll sample; the poll stays the fallback. Cost: one key-code comparison per event (the base already receives every `flagsChanged` event before filtering). Degraded poll-only behaviour: up to 35 ms detection and up to ~140 ms (4 samples) or ~840 ms (24 samples) release lag. | The poll already exists and must keep working without Input Monitoring; the event filter stays a small fixed key-code set rather than every key; sampling `fn` is what makes a `fn`-only binding work on the poll. | Backend set is additive; disabling the key events reverts to modifier-only monitoring. |
| SD-006 | Rename `GlobalModifierMonitor` → `GlobalShortcutMonitor` and `ModifierMonitoring` → `ShortcutMonitoring`; update the nine references: protocol declaration `HotkeyMonitor.swift:9`, extension `:15`, `MainPageRuntime.swift:52` (dependency type) and `:73` (stored property), fixture conformance `MainPageRuntimeTests.swift:765`; class declaration `HotkeyMonitor.swift:17`, event-tap cast `:73`, `MainPageRuntime.swift:497` (live closure) and `:590` (diagnostics probe). | Both names would actively mislead after key combinations are supported; the rename is mechanical and compile-checked. | Pure rename, no behaviour. |
| SD-007 | Take-effect boundary = the reducer sets `needsControllerReconfiguration = true` on a successful shortcut save and calls the existing `reconcileController()`; the existing `sessionInFlight`/`isBusy` guard defers the rebuild to the session's release path. No `forceStop`. | Reuses the provider-save mechanism exactly, cannot cancel a live session, and is directly observable in tests through the monitor factory. | One reducer line; switching to immediate `forceStop` would violate R-006. |
| SD-008 | Capture UI: a "Dictation shortcut" card with the current value, `Record shortcut`/`Cancel`, and `Reset to default`; recording shows "Press the combination you want to hold. Escape cancels."; capture binds the modifier set held immediately before the final modifier release; `LocalKeyCaptureSource` consumes captured keystrokes and `stop()` runs on completion, cancel, reset, window close and `deinit`. | One card keeps the page's card convention; consuming keystrokes stops a captured letter from leaking into the API-key field; the modifier-only rule is the only deterministic way to express "these keys held alone" from a press/release stream; an unremoved local monitor would keep eating keystrokes after the window closes. | Card, reducer and stop-sites are additive; the rule is one function in the reducer. |
| SD-009 | Include reset-to-default (button + `save(dictationShortcut: nil)`). | Agent-owned convenience (R-010 is not entailed by `DEC-071`): reset restores "field absent", which is the exact shape R-001 anchors on, in one action, without requiring the user to rediscover that right Option can be re-captured. Omitting it would leave a persisted explicit binding as the only way back. | One button and one seam; removing it needs no data migration. |
| SD-010 | Reserved table: ~18 static entries covering Spotlight/input-source (⌘Space, ⌘⌥Space, ⌃Space, ⌃⌥Space), app/window switching (⌘Tab, ⌘\`), screenshots (⌘⇧3/4/5), session (⌘⇧Q, ⌘⌥Esc), Mission Control/Spaces (⌃↑/↓/←/→), Finder (⌘⇧A, ⌘⇧G), editing/settings (⌘⇧V, ⌘,), and F11. Warning text: "macOS commonly uses this combination for <name>. Echo will still use it; change the shortcut if it doesn't reach Echo." | Deterministic and testable; matches DEC-074's "commonly reserved"; no OS reads (ASM-004). | Table entries are data; adding/removing is one line each. |
| SD-011 | Display: `displayName` renders modifier-only bindings in words ("right Option", "fn") and key combinations in symbols ("⇧⌘D", with `fn` appended before the key label); the default renders exactly "right Option". Propagate into setup subtitle, ready guidance, idle status line, dictation status, the hotkey status line (appended after the existing `backend: …` fragment) and the diagnostics TIP; make the HUD release hint and History empty-state copy binding-neutral instead of dynamic. | Keeps existing assertions valid for the default apart from the two documented case fixes (`MainPageViewTests:209`, `:496`, `MainPageStateTests:28`, `AppStoreFlowTests:65`, `MainPageIntegrationTests:1052`; `AppBehaviorTests:36-56` is compile-only under the new defaulted parameter and needs no expectation change); the HUD/History labels are read while holding or when empty, where a neutral sentence is always correct and needs no new plumbing. | Strings and one accessor. |
| SD-012 | Conflict text and log sites: hotkey blocker gains "for <binding>"; unreadable value → "Saved shortcut couldn't be read; using right Option until you record a new one." plus exactly one `dictation_shortcut_unreadable source=config` log per launch from `MainPageRuntime.start`; write failure → the existing `ConfigPersistenceFailure` mapping rendered beside the control; reserved → one `dictation_shortcut_reserved shortcut=… name=…` log at save time. | R-009 wants each conflict visible where the user acts and in the same vocabulary the page already uses for save failures; pinning the log site stops the 2–3 load calls per launch from duplicating it. | Strings and one call site. |
| SD-013 | State ownership as in §5.4. The display/runtime projection is `setup.saved?.dictationShortcut.effective ?? .rightOption`, described as **the binding the next session uses**; it is not the installed monitor's binding, which lags during R-006 deferral. | With SD-007's deferral the saved config changes immediately while the monitor keeps the old binding; the card and R-007 copy must advertise the binding the next session will use, not a binding that is already retired. | One computed property on `AppState`; the monitor still owns its own binding. |
| SD-014 | Add a pure `HotkeyDiagnostics.text(binding:backend:hasEventDrivenBackend:) -> String` builder (file scope in `MainPageRuntime.swift`) that renders the PASS/WARN start line with the binding, the `INFO hotkey backend=… · binding: …` line and the binding-aware TIP; production `liveDiagnostics` appends its output instead of building those lines inline. The `binding` argument is supplied by `liveDiagnostics` as `AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption` read beside its existing `AppConfig.load()` (`MainPageRuntime.swift:586`) — never a hard-coded `.rightOption` — so the TIP cannot silently fall back to the default. | `liveDiagnostics` is private and performs live work (real config, monitor, audio probe), so it cannot be called offline (C-003); a pure builder is the only seam that lets T-012 assert product text rather than a fixture. | Builder is one function; `liveDiagnostics` keeps its live lines. |
| SD-015 | Persisted encode/preservation contract: five `CodingKeys`; a non-throwing `init(from:)` that treats a non-object value as all-nil/`isValid == false`; an `encode(to:)` that re-emits only the five raw fields, never `isValid`. | A whole-document read-modify-write re-encodes every field on every sibling save (`apiKey`, provider, Gemini, login), so "untouched" is only true if the model round-trips its recognized raw fields and omits runtime verdicts; otherwise a sibling save silently rewrites or pollutes the user's value. | Encoder and keys are one type; changing the shape later needs a migration. |

## 10. Resolutions, retired escalation and disclosed limits

**ESC-001 — RETIRED as an escalation; resolved by human authority (`DEC-079`, evidence `H55`, `H60`).** Round 2
escalated whether `DEC-071`'s "keeps today's behaviour" grandfathers tolerance of extra modifiers on the implicit
default binding. The human answered "Exact match everywhere (Recommended)", recorded as `DEC-079`: exact matching
applies to every binding, including the implicit right Option default, and `DEC-071`'s "keeps today's behaviour" reads
as right Option remaining the default with no migration, not as tolerating extra modifiers. Consequences, stated in
full:

- The disclosed user-visible delta is one sentence: **holding Shift + right Option no longer dictates**. It applies
  to every install, configured or not (R-001, R-003, R-011, UC-001, UC-004, T-001, MV-003).
- The cost of this choice is a **single rule**: one begin predicate (exact match) for every binding, with no second
  tolerant predicate, no install-specific branch, no grandfathered default (SD-003, SD-004). The earlier draft
  understated this as a one-line override; that was wrong and is corrected here.
- `DEC-071` remains authority for the default itself (right Option, no migration, no new UI step) and is read per
  `DEC-079`.

**Caps Lock exclusion — human-approved limit (`DEC-080`, evidence `H54`, `H60`).** `fn` (keyCode 63,
`.maskSecondaryFn`) is bindable exactly like the eight physical modifier keys (R-002, SD-002, §5.2, §8). Caps Lock
remains the only excluded key, for the reason `DEC-080` gives: it latches on press and has no hold gesture. This is a
human-approved limit, not a technical claim that Echo cannot observe Caps Lock, and it is not a pre-block of a
representable combination in `DEC-072`'s sense — `DEC-080` is the specific, later record for this key. No other
combination is excluded; every table-warned combination still binds.

No other escalation exists. Every remaining choice in §9.2 is a reversible engineering decision with a stated
rationale; the DEC set covers default, selectability, exactness (including the default), warning and
persistence/application/visibility/conflict-reporting, and no INT-020 record is left without a realizing requirement.

## 11. Automated test plan

All tests are offline (C-003). New suites live in `Tests/EchoTests/DictationShortcutTests.swift`; additions to
existing suites follow each suite's `OfflineTestCase`/`TestPaths` conventions. **47 new methods minimum**; discovery
must end at **≥ 383** (`336 + 47`). Source-text audits are supplementary only — every behavioural claim below has a
non-source assertion. Method renames relative to draft 2 are marked *(renamed)*; no method is deleted there or here.

| ID | New/updated methods (suite) | Asserts | Maps to |
|---|---|---|---|
| T-001 | `ShortcutMatcherTests` (9): `testModifierOnlyBindingRequiresExactSidedSet`, `testModifierOnlyBindingRejectsExtraModifierFlag`, `testKeyCombinationRequiresExactModifierSet`, `testExtraModifierNegativeControlForDefaultAndCustomBinding`, `testKeyCombinationWithoutModifiersMatchesBareKey`, `testEmptyStateSatisfiesNothing`, `testModifierKeyTrackerTracksSidesAndReconcilesFlags`, `testMultiModifierOnlyBinding`, `testFunctionKeyBindingIsBindableAndExact` | exactness (R-003), arbitrary bindings (R-002) incl. `fn`, sided defaults (R-001) | R-001..R-003; F-003; UC-001/003/004 |
| T-002 | `ShortcutCaptureReducerTests` (8): `testModifierOnlyCaptureBindsKeyHeldBeforeRelease`, `testMultiModifierOnlyCapture`, `testKeyCombinationCaptureIncludesActiveModifiers` (extended: `fn`+key includes `.function`), `testEscapeCancelsCapture`, `testCapsLockIsIgnoredAndCaptureStaysPending` *(renamed)*, `testFunctionKeyCaptureBindsFnAlone`, `testLivePreviewNamesCandidate`, `testPendingUntilLastModifierReleases` | capture semantics (R-004), no pre-blocking (R-002), `fn` capture (DEC-080) | R-002, R-004; F-002, F-006; UC-002/003 |
| T-003 | `ShortcutReservedClassifierTests` (6): `testEveryTableEntryProducesWarning`, `testUnlistedCombinationHasNoWarning`, `testModifierOnlyBindingsHaveNoWarning`, `testWarningTextNamesTheReservedAction`, `testClassifierIsDeterministicAndNamesTheReservedAction` *(renamed/re-aimed)*, `testTableHasNoDuplicateEntries` | advisory-only warning (R-008) | R-008; F-006; UC-005 |
| T-004 | `AppConfigTests` (6): `testAbsentShortcutFieldDefaultsToRightOptionWithoutWriting` (asserts on the load API — `AppConfig.loadForDisplay(from:)`/`readPersisted` — not on app startup, where first-run `ShellEnvSeed` seeding may create the config file), `testShortcutRoundTripsModifierOnlyAndKeyCombination` (incl. `fn`), `testShortcutSavePreservesAllSiblingFields`, `testUnusableShortcutFieldIsReportedAndLeftUntouched` (extended: unusable value + `save(apiKey:)` → value still unusable and reported, effective binding unchanged, no crash, no `isValid` key in the file), `testShortcutResetOmitsField`, `testConcurrentShortcutAndApiKeyWritersPreserveBoth` | persistence, default, sibling preservation, encode contract (R-001, R-005, R-010, SD-015) | R-001, R-005, R-010; F-004, F-005; UC-001/006 |
| T-005 | `MainPageRuntimeTests` (4): `testMonitorIsBuiltWithRightOptionByDefault`, `testSavedShortcutIsUsedForTheNextMonitorBuild`, `testShortcutSaveDuringLiveSessionDefersRebuildUntilRelease`, `testShortcutSaveFailureIsReportedAndKeepsTheOldBinding`, plus the fixture recording each built monitor's binding | take-effect boundary (R-006), conflict reporting (R-009d) | R-005, R-006, R-009; F-001, F-007; UC-007/008 |
| T-006 | `MainPageViewTests` (4): `testShortcutCardShowsDefaultAndSavedBinding` (extended: a `.hotkey` blocker renders status text naming the binding — R-009a — and an `.unreadable` setting renders advisory text beside the control — R-009c), `testReservedWarningRendersBesideControl`, `testCaptureRecordingStateAndCancelRestore`, `testShortcutSaveFailureRendersBesideControl` | setup-page display (R-007), warning surface (R-008), all four conflict surfaces (R-009) | R-004, R-007, R-008, R-009; UC-002/005/008 |
| T-007 | `MainPageStateTests` (3): `testReadyGuidanceAndDictationStatusNameBoundShortcut`, `testDefaultCopyMatchesBaseExceptDocumentedCaseFix` *(renamed)*, `testShortcutChangedReducerForcesOneRebuildAndObserversConfig` | R-007 propagation, R-001's exact copy terms, R-006 reducer wiring | R-001, R-006, R-007, R-011; UC-001/002 |
| T-008 | `ShortcutPressTrackerTests` (6): `testEventReleaseNeedsFourPollSamples`, `testNoEventReleaseUsesSixTimesThreshold`, `testResampleSatisfiedCancelsRelease`, `testRepeatDownIsThrottled`, `testPollOnlyDownFiresOnce`, `testExtraModifierMidHoldKeepsRecordingUntilBoundKeyReleases` | debounce equivalence (SD-004), begin/end split (R-003, SR2-003) | R-003; F-003/007; UC-004 |
| T-009 | `PasteboardInvariantTests` (runs unmodified on every `swift test`; no method added, removed or edited there; file sha256 pinned) | C-001 | C-001; G3, G5 |
| T-010 | `swift test` (full) | no regression (R-011) | G4 |
| T-011 | Scope audits run by the reviewer (commands in §13 G5/G6) | C-002, C-004 | C-002, C-004 |
| T-012 | `MainPageRuntimeTests.testDiagnosticsReportTheEffectiveShortcut` — offline test of the pure `HotkeyDiagnostics` builder (default and custom binding, PASS vs WARN, backend text, TIP names the binding) | R-009b, SD-014 | R-009; F-007 |

### 11.1 Supersession ledger for existing tests and call sites (no method is deleted, skipped or renamed)

| Existing method/site | Reason | Change |
|---|---|---|
| `MainPageRuntime.swift:467`, `MainPageRuntimeTests:704`, `MainPageIntegrationTests:938`, `:1376` (`MainPageDependencies(...)` memberwise constructions) | the dependency list gains `saveDictationShortcut` | mechanical: supply the seam (or a default); compile-only |
| `MainPageRuntimeTests:727-728`, `MainPageIntegrationTests:959-960`, `:1391-1392` (`makeMonitor` literals and their `MainPageMonitorFixture` constructions at `:728`, `:960`, `:1392`) and `MainPageRuntimeTests:765-774` (`MainPageMonitorFixture` definition, renamed to `ShortcutMonitoring`) | the seam gained the binding parameter and the protocol was renamed | mechanical: add `shortcut:`/record it; same assertions plus recording |
| `MainPageViewTests:566` (HUD hint contains "right Option") | the HUD copy becomes binding-neutral (SD-011) | assertion becomes `contains("Release to transcribe")` |
| `AppStoreFlowTests:65` (`runtimeText` equality with "Status: ready - hold right option") | the idle status line becomes binding-aware (SD-011, SR2-005) | expected string becomes `"Status: ready - hold right Option"` |
| `AppStore.swift:285-300` (`updateDerivedTexts`, whose `AppBehavior.runtimeText` call is at `:299`) | production call site: the idle status line must name the effective binding (R-007, SD-011) | **one added argument** — `state.savedDictationShortcut.effective` into the new defaulted `shortcut:` parameter (SR3-001 option (b): no `AppRefreshSnapshot` field, no snapshot/memberwise construction change) |
| `AppBehaviorTests:36-56` (two `runtimeText` call sites, `:37` and `:46`) | `AppBehavior.runtimeText` gains the defaulted `shortcut:` parameter; neither call site asserts the idle line (they assert the missing-config and accessibility-fallback strings) | **compile-only**: no expectation in this 6-method suite changes; the idle-line assertion is `AppStoreFlowTests:65` |
| `MainPageStateTests:10`, `:26`, `:29`, `:32`, `:35` (`SetupReadiness(...)`) | new parameter with a default argument | compile-only; expected strings for the default are unchanged |
| `PersistedConfig(...)` sites: `Transcriber.swift:241`, `ShellEnvSeed.swift:65`, `WindowLifecycleTests:257`, `:308`, `:341`, `MainPageStateTests:91`, `:130`, `MainPageRuntimeTests:687`, `MainPageIntegrationTests:263`, `:297`, `:930`, `:1347`, `ProviderConnectionTests:70`, `:111`, `:131`, `:139` | new stored property | compile-only if the new parameter is defaulted; no call site changes behaviour |

## 12. Manual verification checklist — **NOT RUN**

Every item requires live OS interaction and is explicitly **NOT RUN** until a human authorizes it (no automated test
may perform it, C-003).

| ID | Check | Status |
|---|---|---|
| MV-001 | Install/launch, grant Input Monitoring, hold right Option → dictation starts and ends; setup page, idle status and diagnostics still name right Option (capitalised). | NOT RUN |
| MV-002 | Record ⌘⇧D on the setup page, dictate with it; confirm the captured keystroke did not leak into any text field. | NOT RUN |
| MV-003 | Negative controls: hold ⌘⇧⌃D → nothing happens; hold Shift+right Option → nothing happens (the `DEC-079` delta); start ⌘⇧D and press ⌃ mid-hold → recording keeps running, releasing ⌃ does not end it, releasing D ends it. | NOT RUN |
| MV-004 | Quit and relaunch → the binding is restored and works on the first session; reset returns to right Option. | NOT RUN |
| MV-005 | Record ⌘Space → the reserved warning is visible and the binding still works (and still opens Spotlight when Echo is focused elsewhere — expected, not a bug). | NOT RUN |
| MV-006 | Existing default install behaviour: with no `dictation_shortcut` in `config.json`, everything behaves as before the change (aside from MV-003). | NOT RUN |
| MV-007 | `fn` binding: record `fn` alone → saved; hold `fn` → dictation starts and ends on release; hold `fn` + another modifier → nothing happens; Caps Lock still cannot be bound. | NOT RUN |

## 13. Done gates

Run from the worktree root. Each gate states its expected result; a gate fails on any other result. **G0a and G1…G8
are builder/reviewer gates**; **G0b is an orchestrator-owned workspace pre-flight** and is not a code gate (see G0b
below). G0a and G7 are runnable at any phase; **G2–G6 are post-build gates** (G2–G4 need the new suites, G5.4's first
term requires `Sources/superwhisper/DictationShortcut.swift`, and G6 needs the documentation edits), so a pre-build red
on those is expected and is not a defect.

**G0a — worktree-local authority invariants (hard gate; always runnable, phase-explicit expectations).**

```bash
# G0a hard terms — one chained command; any mismatch fails the gate
test "$(bun .hai/scripts/validate-state.ts .hai/state.yaml)" = "valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions" \
  && test "$(shasum -a 256 .hai/state.yaml | awk '{print $1}')" = "9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad" \
  && test "$(wc -l < .hai/state.yaml | tr -d ' ')" = "1365"
# phase status — compared literally against the expected block below
git status --porcelain
```

Expected in **both** phases: the chained command exits 0 (validator output exactly `valid: 16 intents, 71 decisions, 7
instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`; sha256
`9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`; 1365 lines).

`git status --porcelain` is phase-explicit:

- **Pre-build** (before any source/test/doc change): exactly
  ` M .hai/state.yaml`, `?? docs/dictation-shortcut-spec.md`, `?? docs/evidence/INT-020/`.
- **Post-build** (G8's review state): every entry is admitted by the G5 path tripwire (the intent's source, test and
  documentation files plus those three entries); any path it does not admit fails.

The ` M .hai/state.yaml` entry is the **human-approved checkpoint delta** (`H60`, `DEC-079`, `DEC-080`, plus the
`captured_through` advance). It is authorized and content-addressed by the sha256 term above; any *other* modified,
added or deleted path under `.hai/` fails this gate (and G5). `bun` is on PATH in this worktree and
`.hai/scripts/validate-state.ts` is the verified runnable form; no npm wrapper and no `tsx` invocation is part of this
gate, and `tsx` is not on PATH here.

**G0b — orchestrator-owned workspace pre-flight (not a builder/reviewer code gate).** At the moment the orchestrator
publishes a packet to the builder or accepts one from the reviewer, it runs

```bash
python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify \
  --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut
```

and expects exit 0 with the four matching identity fields (`source_root`, `worktree_root`, `branch`, `base_commit`)
and `"source_changes": []`. This term is owned by the run's source-input bookkeeping, not by the code under review. If
a *different* intent's checkpoint advances the source `<source_root>/.hai/state.yaml` again, that is an **orchestrator
reconciliation event**: the orchestrator re-runs the recorded procedure (save the identity-only `--allow-source-drift`
snapshot, write the disposition under `docs/evidence/INT-020/spec/`, `worktree.py acknowledge-source` against that
snapshot, re-run `worktree.py verify`) instead of failing the build gate. A source-side advance caused by another
intent is **never a builder defect**; a builder must not edit `.hai/`, re-prepare the worktree, or change this document
to make G0b pass. G0a stays green throughout such an event because the execution-tree copy and its pins are untouched,
and INT-020's own authority is unaffected. (Two such events are already recorded: the source checkout advanced twice
during draft 3 — see the Execution identity paragraph.)

**G1 — compile.** `swift build` → exit 0, `Build complete!`.

**G2 — new pure suites.** Each command must print `Executed <n> tests, with 0 failures` with `n` equal to the number
of methods in the suite (T-001: 9, T-002: 8, T-003: 6, T-008: 6).

```bash
swift test --filter 'EchoTests.ShortcutMatcherTests'
swift test --filter 'EchoTests.ShortcutCaptureReducerTests'
swift test --filter 'EchoTests.ShortcutReservedClassifierTests'
swift test --filter 'EchoTests.ShortcutPressTrackerTests'
```

**G3 — config, runtime, view, state, guard.** Expect `Executed ≥ 19` (AppConfigTests 13 + 6), `≥ 25`
(MainPageRuntimeTests 20 + 5, including T-012), `≥ 24` (MainPageViewTests 20 + 4), `≥ 23` (MainPageStateTests
20 + 3), and a green `PasteboardInvariantTests`, all with `0 failures`.

```bash
swift test --filter 'EchoTests.AppConfigTests'
swift test --filter 'EchoTests.MainPageRuntimeTests'
swift test --filter 'EchoTests.MainPageViewTests'
swift test --filter 'EchoTests.MainPageStateTests'
swift test --filter 'EchoTests.PasteboardInvariantTests'
```

**G4 — discovery and full suite.** `swift test list | grep -c 'EchoTests\.'` → `≥ 383`; `swift test` → exit 0, zero
failures, executed count equal to the discovered count.

**G5 — scope and hygiene tripwires.** Run each numbered line separately; each must exit 0 (each is written to fail
when the rule is broken). A shell block's last status does not speak for all its lines, so G5.4, G6 and G7 chain their
terms with `&&`.

```bash
# G5.1 — the only .hai change is the authorized checkpoint delta (content pinned by G0a)
test -z "$(git status --porcelain -- .hai | grep -vE '^ M \.hai/state\.yaml$')"

# G5.2 — C-002: no new do/catch block, in tracked changes AND in every untracked new file
test -z "$({ git diff -U0 -- Sources Tests; git ls-files --others --exclude-standard -- Sources Tests | while IFS= read -r file; do git diff --no-index -U0 -- /dev/null "$file"; done; } | grep -E '^\+' | grep -Ev '^\+\+\+' | grep -E '(^|[^A-Za-z0-9_])(do|catch)([[:space:]]+[A-Za-z_][A-Za-z0-9_]*)*[[:space:]]*\{')"

# G5.3 — path tripwire: only this intent's files, the run artifacts, docs and the authorized .hai delta
test -z "$(git status --porcelain | awk '{print $2}' | grep -vE '^(docs/dictation-shortcut-spec\.md|docs/evidence/INT-020/.*|\.hai/state\.yaml|Sources/superwhisper/(DictationShortcut|HotkeyMonitor|Transcriber|MainPageRuntime|AppStore|AppState|SetupState|AppDelegate)\.swift|Sources/superwhisper/UI/(EchoWindowController|RecordingHudController|HistoryPageView)\.swift|Tests/EchoTests/[A-Za-z]+\.swift|README\.md|docs/SETUP\.md|AGENTS\.md|devlogs\.md)$')"

# G5.4 — C-001: the pasteboard guard suite is untouched (one chained command; any failing term fails it)
test -f Sources/superwhisper/DictationShortcut.swift \
  && test -z "$(git status --porcelain -- Tests/EchoTests/PasteboardInvariantTests.swift)" \
  && test "$(shasum -a 256 Tests/EchoTests/PasteboardInvariantTests.swift | awk '{print $1}')" = "$(git show HEAD:Tests/EchoTests/PasteboardInvariantTests.swift | shasum -a 256 | awk '{print $1}')" \
  && test "$(shasum -a 256 Tests/EchoTests/PasteboardInvariantTests.swift | awk '{print $1}')" = "3be0d7ddd38673f5a284c8e8ba0be6f18a39bad99ae8afdd78619b60be95248a"

# G5.5 — no pasteboard API in the files this intent touches
test -z "$(grep -rn 'NSPasteboard' Sources/superwhisper/HotkeyMonitor.swift Sources/superwhisper/DictationShortcut.swift Sources/superwhisper/AppState.swift Sources/superwhisper/AppStore.swift Sources/superwhisper/SetupState.swift Sources/superwhisper/UI/EchoWindowController.swift 2>/dev/null)"
```

The path tripwire admits exactly two non-code run artifacts — this spec file and the orchestrator-owned
`docs/evidence/INT-020/` directory — plus ` M .hai/state.yaml`, whose content is pinned by G0a, next to the files this
intent may touch; any other untracked or modified path still fails it, so the guard is unchanged in force.
`logs/hai-build-loop/…` is git-ignored (`.gitignore` line 9) and therefore never appears in these commands. G5.2's
pattern matches a `do`/`catch` token followed by any number of identifier words and whose block opener `{` is on the
same added line; verified to match `do {`, `catch {`, `catch let error {` and `catch let e where e is X {` and not to
match identifiers such as `doNothing` or prose. The builder must not introduce those forms at all, including with the
brace on a following line.

**G6 — documentation and copy consistency.**

```bash
test -n "$(grep -n 'dictation_shortcut' docs/SETUP.md)" \
  && test -n "$(grep -in 'right[ -]option' README.md)" \
  && test -n "$(grep -in 'right[ -]option' docs/SETUP.md)" \
  && test -n "$(grep -in 'right[ -]option' devlogs.md)" \
  && test -z "$(grep -in 'right[ -]option' AGENTS.md)"
grep -rin 'right[ -]option' README.md docs/SETUP.md AGENTS.md devlogs.md
```

Expected: the persisted key is documented in `docs/SETUP.md`; README, SETUP and `devlogs.md` each mention right Option
(case-insensitively) and every surviving mention describes it as the **default**, not the only option; `AGENTS.md`
contains no such mention and gains only the one `DictationShortcut.swift` repo-map line (its `HotkeyMonitor.swift`
repo-map line at `:20` must stay accurate). The chained term is the mechanical part; the final `grep` is the
human/reviewer prose check.

**G7 — no release/install/live action.** HEAD is still exactly the base commit and no commit was added; no `dist`
artifact exists; no `scripts/install_app.sh`, `launchctl`, `tccutil`, signing or provider call was run.

```bash
test "$(git rev-parse HEAD)" = 9a268e5442a35285aad2f26ac46689427d019633 \
  && test -z "$(git log --oneline 9a268e5..HEAD)" \
  && test ! -e dist
```

**G8 — reviewer-owned integration evidence.** The independent build reviewer runs **G0a** and **G1…G7** (G0b stays
orchestrator-owned) plus T-005/T-006 through the real composition seams and records the transcript under a git-ignored
run-owned path (`logs/hai-build-loop/INT-020/…`). The builder's own reducer/fixture simulation does not satisfy this
gate.
