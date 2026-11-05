VERDICT: PASS_WITH_WARN

Milestone: **M1 — shortcut contracts, persistence, matcher/capture/tracker, generalized monitor.**
Run: INT-020, branch `hai/INT-020-dictation-shortcut`, worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`.
Reviewed tree: HEAD `4a1eb422aab9daf56c5776d22fc9640b7bcdba60` (the run's spec-approval commit; 0 commits after it),
base `9a268e5442a35285aad2f26ac46689427d019633`, and exactly eight uncommitted working-tree paths (6 modified, 2 new).
Contract pins re-verified independently: `docs/dictation-shortcut-spec.md` sha256
`4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87` (942 lines, matches the handoff), `.hai/state.yaml`
sha256 `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad` (1365 lines), validator summary exactly
`valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59
evidence, 1 open questions`. No blocker, spec-change or `.hai`-change finding was found; two residual risks and three
non-blocking nits are recorded below.

---

## Findings

### M1-001 — WARN — the event-side sided-modifier bookkeeping is not idempotent and assumes exactly-once delivery from two simultaneously installed backends

- **Spec/authority:** §4.1 HotkeyMonitor row (tap + `NSEvent` filters widened so "a same-flag sibling press arrives as
  an event"), `SD-005` (`dictation-shortcut-spec.md:708`), `R-003` (`:320`, exact begin), `T-001`
  `testModifierOnlyBindingRequiresExactSidedSet`, `MV-001`/`MV-003`/`MV-007` (`:790-796`).
- **Evidence:** `Sources/superwhisper/HotkeyMonitor.swift:217-231` derives press/release for a sided modifier key from
  set membership: `if modifierKeysDown.contains(modifierKey) || !flags.contains(modifierKey.modifier) { remove } else
  { insert }`. Both installed event backends feed that same state: the event tap at `:86-113` → `:202-206`, and
  `NSEvent.addGlobalMonitorForEvents` at `:115-121` → `:178-183`. A second delivery of the *same* press for an
  already-tracked key therefore takes the `contains` branch and **removes** it. The 35 ms poll (`:255-264`) replaces
  `modifierKeysDown` from `CGEventSource.keyState`, which repairs the set one interval later for ordinary modifier
  keys, so the default right-Option path and key-combination paths still work. The residual cases are: (a) a same-flag
  sibling held at begin (press left Option, then right Option while the left key's duplicate delivery has already
  cleared it) can satisfy `beginSatisfied` even though the sided set is not exact — a direct `R-003`/`DEC-079` window
  until the next poll, after which the tracker has already fired `.down` and `endReleased` stays false; (b) an `fn`-only
  binding depends on `CGEventSource.keyState(63)` reporting the held `fn` for the poll to restore the set, otherwise the
  trailing duplicate press seeds the release candidate and the poll can end the session after ~4 samples.
- **Impact:** bounded but real: the poll masks it for single-modifier and key combinations; the same-flag-sibling
  exactness case and `fn` hold-to-talk are the exposed surfaces. The base monitor was immune because it derived event
  state from flags rather than toggling a set; this is a new assumption introduced by the generalized bookkeeping.
- **Correction:** make the sided state update idempotent or single-owner. Minimal options: (1) when `hasEventTap` is
  true, let only the tap mutate `modifierKeysDown`/`activeFlags` and use the global monitor only as backend evidence
  (and vice versa when the tap is absent); or (2) de-duplicate identical `flagsChanged` deliveries by
  `(eventTimestamp, keyCode, flags)` before `update`. Confirm with `MV-001`/`MV-003`/`MV-007` (a runtime counter on
  `update` is enough to establish whether both backends deliver each physical event). If the duplicate premise is
  confirmed, this finding should be upgraded to `CODE_BLOCKER` before M3, because it breaks the exact-begin clause of
  `R-003`.
- **Why not a blocker now:** I could not verify the duplicate-delivery premise offline; the poll fallback restores
  ordinary state within one 35 ms interval, and the two exposed cases are the ones the spec's own manual checks cover.

### M1-002 — WARN — spec G7's HEAD pin is stale relative to the run's own spec-approval commit (orchestrator-owned, not a builder defect)

- **Spec/authority:** `docs/dictation-shortcut-spec.md:930-937` (G7: `git rev-parse HEAD` equals `9a268e5…`, empty
  `git log --oneline 9a268e5..HEAD`, `test ! -e dist`) vs the packet statement that HEAD should be the run's
  spec-approval commit and `.hai/state.yaml`'s delta is committed in it.
- **Evidence:** `git rev-parse HEAD` = `4a1eb422aab9daf56c5776d22fc9640b7bcdba60`; `git log --oneline 9a268e5..HEAD` =
  one commit, `4a1eb42 docs: approve INT-020 user-selectable dictation shortcut spec`; `dist` absent;
  `git log --oneline 4a1eb42..HEAD` is empty. The failing commit is the orchestrator's approval commit (it adds
  `docs/dictation-shortcut-spec.md`, the r1–r4 reviews, the handoff and the `.hai` checkpoint delta), not builder work.
- **Impact:** the two literal terms of G7 can never pass in this run; the gate's operative intent (no builder commit, no
  install/release action, no `dist`) is satisfied. No code or test consequence.
- **Correction:** orchestrator action only — re-pin G7 for this run (e.g. HEAD == `4a1eb42…`, empty
  `4a1eb42..HEAD`, `test ! -e dist`) or record the deviation in the run's evidence before M3 closes G7.

### M1-003 — NIT — `HotkeyDiagnostics` landed in M1 but has no caller, and the diagnostics TIP/case fix is still M2

- **Spec/authority:** `SD-014` (`dictation-shortcut-spec.md:717`), §4.1 MainPageRuntime row (`:366`), `SR3-N06`
  (`:81`), handoff milestone M2 ("…launch log, `HotkeyDiagnostics`").
- **Evidence:** `Sources/superwhisper/MainPageRuntime.swift:43-54` adds the pure builder with the documented signature
  and text. `liveDiagnostics` (`:601-626`) still builds the PASS/WARN/INFO lines inline at `:609-610`, still constructs
  the probe with `shortcut: .rightOption` at `:607`, and still emits the lower-case
  `TIP hold right option for 1s …` at `:622`; no call site of `HotkeyDiagnostics.text` exists.
- **Impact:** none at runtime (the enum is inert), but M1 leaves dead code and the M2 wiring/TIP case fix has no
  prepare/execute evidence yet. The M1 acceptance wording asks for the builder, and the handoff schedules its wiring for
  M2; this is recorded so the M2 reviewer insists on the call site and `T-012`.
- **Correction:** M2 must call `HotkeyDiagnostics.text(binding: AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption,
  backend: …, hasEventDrivenBackend: …)` from `liveDiagnostics`; if M1 was not meant to carry the builder at all, move it
  with the M2 patch so no dead code is merged.

### M1-004 — NIT — the non-object `dictation_shortcut` decode and its sibling-save `{}` normalization are implemented but untested

- **Spec/authority:** §5.2 (`dictation-shortcut-spec.md:435-445`): a non-object value must yield an all-nil,
  `isValid == false` model (not `invalidExistingConfig`), and a sibling save rewrites it as `{}` without changing the
  effective binding; `SD-015` (`:718`).
- **Evidence:** `Sources/superwhisper/Transcriber.swift:364-370` uses `try? decoder.container(keyedBy:)` and returns
  before throwing, and `:384-391` `encodeIfPresent`s only the five raw fields, so the behaviour is correct by
  inspection. `Tests/EchoTests/AppConfigTests.swift:282-309` exercises only object-shaped unusable values; no test feeds
  `"dictation_shortcut": "right_option"` or asserts the `{}` rewrite after `save(apiKey:)`.
- **Impact:** low — a decode regression here would otherwise be silent; the spec's own example is unasserted.
- **Correction:** add one variant to `testUnusableShortcutFieldIsReportedAndLeftUntouched` (string value → `.unreadable`,
  sibling save → file contains an empty object, effective binding unchanged, no whole-file decode failure).

### M1-005 — NIT — capture reducer can misread a release of a modifier held before capture started as a press

- **Spec/authority:** `SD-008` (`dictation-shortcut-spec.md:711`), §5.3 capture contract (`:456`), `F-002`/`F-006`.
- **Evidence:** `Sources/superwhisper/DictationShortcut.swift:362-389`: direction is inferred from
  `downModifierKeys`/`activeModifiers`, so an untracked modifier whose flag survives because a same-flag sibling is
  held is treated as a new press (`wasDown == false`, `flagHeld == true`). Example: capture starts while left Option is
  physically held (no event is replayed), user presses right Option, then releases left Option — the left release is
  added as a press, `downModifierKeys` never empties, and the capture stays `.pending` until another gesture.
- **Impact:** edge only (requires holding a modifier while activating capture), but it is a stuck-pending path that no
  test covers.
- **Correction:** when M2 installs the capture source, seed the draft from the currently held modifier keys/flags at
  capture start (the capture source can report the initial `NSEvent.modifierFlags`), or explicitly reset the local
  monitor's baseline; add the case to `T-002` if it is cheap.

---

## Gate execution table

All commands run from the worktree root with `ECHO_TEST_ROOT=<worktree>/logs/hai-build-loop/INT-020/m1-review-r1-tests`.
Raw logs: `logs/hai-build-loop/INT-020/m1-review-r1-tests/*.log`.

| # | Command | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `python3 …/worktree.py verify --worktree-root <worktree>` | 0 | identity fields = source/worktree/branch/base from the packet; `"source_changes": []`; source-side inputs `.hai/state.yaml` `d9edfe8f…`, `spec.md` `f0a9c…`, `docs/dictation-shortcut-spec.md` `null` (these are **source-checkout** snapshots, not the worktree pins) | exit 0, four identity fields, no source changes | YES |
| 2 | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | 0 | `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions` | identical string | YES |
| 3 | `shasum -a 256 .hai/state.yaml`; `wc -l` | 0 | `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`; 1365 | same | YES |
| 4 | G0a chained hard terms | 0 | all three terms true | exit 0 | YES |
| 5 | `git status --porcelain` | 0 | 6 ` M Sources|Tests` + 2 `?? Sources/superwhisper/DictationShortcut.swift` + `?? Tests/EchoTests/DictationShortcutTests.swift`; **no** `.hai`, `docs`, `Package.swift`, `README`, `AGENTS`, `devlogs`, `dist` paths | M1 post-build paths, all admitted by G5.3 | YES |
| 6 | `swift build` | 0 | `Build complete!` | exit 0 | YES |
| 7 | `swift test --filter 'EchoTests.ShortcutMatcherTests'` | 0 | `Executed 9 tests, with 0 failures` | 9 / 0 (G2 exact) | YES |
| 8 | `swift test --filter 'EchoTests.ShortcutCaptureReducerTests'` | 0 | `Executed 8 tests, with 0 failures` | 8 / 0 | YES |
| 9 | `swift test --filter 'EchoTests.ShortcutReservedClassifierTests'` | 0 | `Executed 6 tests, with 0 failures` | 6 / 0 | YES |
| 10 | `swift test --filter 'EchoTests.ShortcutPressTrackerTests'` | 0 | `Executed 6 tests, with 0 failures` | 6 / 0 | YES |
| 11 | `swift test --filter 'EchoTests.AppConfigTests'` | 0 | `Executed 19 tests, with 0 failures` | ≥ 19 / 0 | YES |
| 12 | `swift test --filter 'EchoTests.PasteboardInvariantTests'` | 0 | `Executed 8 tests, with 0 failures` | green, unmodified | YES |
| 13 | `swift test --filter 'EchoTests.MainPageRuntimeTests'` | 0 | `Executed 20 tests, with 0 failures` | M1 compile-preserve (M2 target ≥25) | YES (M1) |
| 14 | `swift test --filter 'EchoTests.MainPageViewTests'` | 0 | `Executed 20 tests, with 0 failures` | M1 compile-preserve (M2 target ≥24) | YES (M1) |
| 15 | `swift test --filter 'EchoTests.MainPageStateTests'` | 0 | `Executed 20 tests, with 0 failures` | M1 compile-preserve (M2 target ≥23) | YES (M1) |
| 16 | `swift test list \| grep -c 'EchoTests\.'` | 0 | 371 | 371 for M1 (`336 + 35`); spec end-state ≥383 is M3 | YES |
| 17 | `swift test` | 0 | `Executed 371 tests, with 0 failures (0 unexpected)`; no skipped/warning lines | 371 / 0 | YES |
| 18 | `grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests` | 0 | 8 hits, all in `Tests/EchoTests/PasteboardInvariantTests.swift` (its own table `:134-139` and probes `:923,:926`) | hits only in the guard | YES |
| 19 | `git diff -U0 -- Sources Tests \| … \| grep -E '(^|[[:space:]])(do\|catch)[[:space:]]*\{'` (packet form) | 1 | no output (no matches) | no matches | YES |
| 20 | G5.2 spec form (tracked diff **and** every untracked `Sources`/`Tests` file) | 0 | no `do`/`catch` block | exit 0 | YES |
| 21 | G5.1 `git status --porcelain -- .hai` tripwire | 0 | empty | only authorized delta (now committed) | YES |
| 22 | G5.3 path allowlist | 0 | all 8 paths match the intent allowlist | exit 0 | YES |
| 23 | G5.4 guard status + sha vs HEAD + pinned literal | 0 | status empty; sha256 `3be0d7ddd38673f5a284c8e8ba0be6f18a39bad99ae8afdd78619b60be95248a` = HEAD = pin | exit 0 | YES |
| 24 | G5.5 `NSPasteboard` in the six `grep`-ed files | 0 | no hits | exit 0 | YES |
| 25 | stale rename grep `ModifierMonitoring\|GlobalModifierMonitor` in `Sources Tests`; `optionFallbackKeyCode` in `Sources Tests` | 1 | no hits (doc/evidence hits only, which are historical text) | no product/test hits | YES |
| 26 | G7 `HEAD == base && empty 9a268e5..HEAD && ! -e dist` | 1 | HEAD `4a1eb42…`; log = one docs commit; `dist` absent | HEAD `9a268e5…`; empty log | **NO** — M1-002 (stale pin; orchestrator commit) |
| 27 | `test ! -e dist` alone | 0 | absent | absent | YES |

Notes: the `.hai` delta, the spec and the evidence directory are committed inside `4a1eb42`, so the spec's *pre-build*
`git status` block (`:823-826`) is historical; the post-build allowlist is what applies and it is green. `worktree.py
verify` snapshots the **source checkout** (`source_root`), which is why its `source_inputs` sha `d9edfe8f…` differs from
the worktree's authority pin `9c427a0c…`; both match the spec's own description of the two trees (`:159-180`).

---

## Requirement-to-code mapping (M1 slice)

| Requirement | Code evidence | Test evidence | Status |
|---|---|---|---|
| **R-001** default = right Option, absent/`null` → `.default`, unreadable → right Option effective, load writes nothing | `DictationShortcutSetting.effective` `DictationShortcut.swift:233-244`; `AppConfig.init(persisted:)` `Transcriber.swift:83` (`?.setting ?? .default`); `save(dictationShortcut:)` `Transcriber.swift:225-234`; monitor built with `config.dictationShortcut.effective` `MainPageRuntime.swift:312` | `AppConfigTests.testAbsentShortcutFieldDefaultsToRightOptionWithoutWriting` (`AppConfigTests.swift:204-219`, data unchanged, no file created); `testShortcutResetOmitsField` (`:311-325`); `ShortcutMatcherTests.testModifierOnlyBindingRequiresExactSidedSet` (default == `.rightOption`, `DictationShortcutTests.swift:25-39`) | PASS (M1 scope; R-001's five-string copy is M2/M3) |
| **R-002** any representable combination, incl. nine sided modifiers + `fn`, no pre-block | enums `DictationShortcut.swift:6-137` (keyCode 63 at `:96`; `optionRight` reuses `rightOptionKeyCode` at `:91`); factories `:174-194` (empty key set nil, modifier/lock key codes rejected incl. 57); `displayName` `:196-208`; capture factory path `:407-412` | `ShortcutMatcherTests` (9 methods, incl. `testFunctionKeyBindingIsBindableAndExact`, bare key, multi-key, sided sides `DictationShortcutTests.swift:25-156`); `T-002` `testFunctionKeyCaptureBindsFnAlone` (`:239-245`); `AppConfigTests.testShortcutRoundTripsModifierOnlyAndKeyCombination` (fn-only + fn+D round-trip `AppConfigTests.swift:220-250`) | PASS |
| **R-003** exact begin (flags **and** sided/key set; extra modifier never begins), end when bound key(s) release whatever the modifiers do | `beginSatisfied` `DictationShortcut.swift:211-220`; `endReleased` `:223-230`; tracker `:254-311`; monitor predicates `HotkeyMonitor.swift:266-280` | `T-001` 9 methods (extra flags, both Options, empty state, fn, multi, bare key); `T-008` 6 methods (4-poll/24-poll/streak reset/mid-hold extra modifier keep recording) `DictationShortcutTests.swift:338-414` | PASS at the contract/pure layer; runtime exactness has M1-001 WARN |
| **R-004** capture semantics (Escape cancels, modifier-only binds the keys held before final release, key combos include active flags, Caps Lock ignored, `fn` valid) — UI card is M2 | `ShortcutCaptureInput`/`Draft`/`Outcome` `DictationShortcut.swift:313-340`; reducer `:344-431` (`escapeKeyCode` 53 `:345`, caps 57 `:346`, gesture keys `:385-389`, final release `:376-382`, key combo `:404-414`); `ShortcutCaptureSource`/`LocalKeyCaptureSource` `HotkeyMonitor.swift:283-340` (false branch `:305`, stop `:311-317`, deinit `:319-323`) | `T-002` 8 methods `DictationShortcutTests.swift:159-270` | PASS (M1 pure seam; card/wiring is M2) |
| **R-005** persist `dictation_shortcut`; flock RMW preserving siblings; `nil` omits; unusable value preserved and reported; no load API/write | `PersistedConfig.dictationShortcut` + `CodingKeys` `Transcriber.swift:289,322`; `PersistedDictationShortcut` `:329-430` (lenient `init(from:)` `:364-382`, raw-only encode `:384-391`, `setting` `:393-409`, field-specific token/duplicate/range validation `:411-429`); `save(dictationShortcut:to:)` `:225-234` inside `withConfigLock` `:241-255` / `readPersisted` `:257-264` / `write` `:266-277` | `T-004` 6 methods `AppConfigTests.swift:204-350` (absent/no write, round-trip incl. fn, sibling preservation incl. provider/model/endpoint/gemini/login, unusable + `save(apiKey:)` + cross-wired `.unreadable` + no `isValid` key + raw-field preservation, reset omission, concurrent writers) | PASS |
| **C-001** no new pasteboard site; guard byte-pinned; no family-B token in code/comments; token-free Command flag | `DictationShortcutModifier.flagRawValue/flag` via `NSEvent.ModifierFlags.rawValue` `DictationShortcut.swift:33-49`; no forbidden literal in the file (comment at `:4-5` is token-free) | guard 8/8 green; sha == HEAD == `3be0d7d…`; token grep only guard | PASS |
| **C-002** no new `try`/`catch` or `do`/`catch` | no new block; the only new `try`s are `container.encodeIfPresent` inside `encode(to:)` and throwing test methods | G5.2 tracked + untracked scan empty | PASS |
| **C-003** tests offline | pure matcher/tracker/reducer/classifier; no monitor, TCC, pasteboard, provider, real key monitor, or user config; `AppConfigTests` uses `TestPaths` temp dirs | all 371 offline; no skipped/live test; test suite green | PASS |
| **C-004** minimal diff, no new dependency/target/module | 6 modified + 2 new files; Package.swift untouched; no new import beyond AppKit/Foundation/XCTest; no unrelated rename/reformat; diff `+512/−93` on tracked files | `git status`/`git diff --stat`; C-001 guard | PASS |

M2/M3 requirements (R-006/R-007/R-008/R-009/R-010/R-011/R-012, C-005, T-005/T-006/T-007/T-012, docs) are correctly
**not** attempted here; see scope check.

---

## Defect search notes (what I probed and found)

1. **Matcher / state model.** Probed exact flags vs exact sided set, both-Options, left-vs-right Option, multi-modifier,
   bare key, `fn` alone and `fn`+key, empty state, unrelated held key, duplicate factory keys, Caps Lock rejection,
   key-code range 0…127, modifier key codes in `key_code`, and display names (default, multi, symbols, static-table
   fallback `Key N`). All behave as specified; `beginSatisfied` and `endReleased` are mutually exclusive for every
   representable binding, so the tracker cannot see both predicates at once. No defect found.
2. **Tracker transitions.** Re-derived the base numbers from `git show HEAD:Sources/superwhisper/HotkeyMonitor.swift`
   (4-sample seed on event release, 24-sample ceiling without one) and compared with `ShortcutPressTracker`
   (`DictationShortcut.swift:254-311`): event seed → 3 polls to `.up`; no event → 24 polls; `begin`/`end == false`
   resets the streak; repeat `begin` while pressed is throttled; the removed sibling-Option guard was the only base
   branch not carried over, and `SD-004` removes it deliberately. No defect found.
3. **Monitor event/poll reconciliation.** Traced press, release, extra-modifier-before-begin, extra-modifier-mid-hold,
   same-flag sibling press and release, pre-held key at start, key-combination keyDown/keyUp, tap re-enable on
   `tapDisabled*`, stop/restart, `deinit`, and the capture source's nil-monitor false branch. The one real hazard is
   M1-001 (duplicate delivery across the two installed backends); everything else reconciles. `start()` still returns
   `!backends.isEmpty` (poll always present), so the R-009a "start false" path remains unreachable exactly as at base —
   preserved, not a regression.
4. **Capture reducer.** Probed Escape (with modifiers held), Caps Lock (keyDown and flagsChanged), `fn` alone,
   `fn`+key, multi-modifier spread and release order, key label trimming/uppercasing, empty previews, and
   `charactersIgnoringModifiers == nil`. The gesture-wide "keys held before the final release" rule matches `F-002`'s
   explicit expected sets and all eight `T-002` methods. Found M1-005 (pre-held modifier at capture start) as an
   untested edge; no defect in the specified paths.
5. **Persistence/decode/encode.** Re-derived every §5.2 unreadable case: unknown kind, empty `modifier_keys`, duplicate
   tokens in either field, cross-wired tokens in both directions, out-of-range `key_code`, modifier key code in
   `key_combination`, Caps Lock 57, non-object value, and non-string field types. Verified the encoder writes exactly the
   five `CodingKeys`, never `isValid`, omits the key on `nil`, and that a sibling `save(apiKey:)` re-emits the decoded raw
   fields (test asserts canonical equality and the absence of `isValid` in the file). Also checked the missing-file
   (`readPersisted` → empty config), corrupt-file (`invalidExistingConfig`), and concurrent-writer (`flock`) paths.
   Only M1-004 (non-object/`{}` assertion gap) was found.
6. **Consumers / rebuild correctness.** `makeMonitor` has the binding parameter at all four production/test sites
   (`MainPageRuntime.swift:69,312,513`; fixtures `MainPageRuntimeTests.swift:727,765-780`,
   `MainPageIntegrationTests.swift:959,1391`); the live monitor is built from `config.dictationShortcut.effective`
   where `config` is re-read after the retirement await (`MainPageRuntime.swift:301-312`), so the unreadable/default
   cases resolve to right Option at launch. No M2 save seam, event, projection or UI was added.
7. **Swift 6 / `Sendable`.** Built with Swift 6.2.3 and tools-version 6.2 (Swift 6 language mode): the
   `@MainActor ShortcutMonitoring` protocol vs nonisolated `GlobalShortcutMonitor` witnesses, `@unchecked Sendable`
   monitor, `Sendable` value types, `@MainActor` capture source, and `nonisolated(unsafe)` monitor handle for
   `LocalKeyCaptureSource.deinit` all compile and pass. `swift test` logs no concurrency warnings. `deinit`-based
   AppKit teardown is inherited from the base monitor and is not new.
8. **Tests themselves.** Counted methods by suite (9/8/6/6 + 6 AppConfig), checked for `XCTSkip`/`XCTExpectFailure`/`.disabled`
   (none), deleted or weakened existing assertions (none; the only removed test lines are the two `makeMonitor` closure
   signatures and the fixture initializer), real OS calls in the new tests (none), and tautology risk (T-003's
   `testEveryTableEntryProducesWarning` is table-driven but asserts the public classifier; the warning-text methods name
   the action, so they are behavioural rather than implementation mirrors).
9. **Scope/tripwires.** No new pasteboard API, no family-B token, no `do`/`catch`, no `.hai`/docs/`Package.swift`/git
   change, no `dist`, no new dependency, no M2 marker (`dictationShortcutChanged`, `saveDictationShortcut`,
   `activeDictationShortcut`, `savedDictationShortcut`, `makeCaptureSource`, `onShortcutCaptured`, `onShortcutReset`,
   capture card ids, `dictation_shortcut_unreadable`, `dictation_shortcut_reserved`) in `Sources`/`Tests`.

---

## Scope check (correctly absent because it is M2/M3)

- No `AppEvent.dictationShortcutChanged` / reducer arm, no `AppState` `activeDictationShortcut`/
  `savedDictationShortcut`/`dictationShortcutFailure`, no `SetupState`/`SetupReadiness` guidance change, no
  `AppBehavior.runtimeText` threading.
- No `EchoWindowController` "Dictation shortcut" card, capture state machine, ids, or `makeCaptureSource`; no
  `AppDelegate` `onShortcutCaptured`/`onShortcutReset` wires.
- No `MainPageRuntime.saveDictationShortcut` seam, no `setDictationShortcut`/`resetDictationShortcut`, no
  `dictation_shortcut_unreadable` once-per-launch log, no `dictation_shortcut_reserved` log, no `liveDiagnostics`
  wiring (M1-003).
- No HUD release-hint or History empty-state copy change, no docs (`README.md`, `docs/SETUP.md`, `AGENTS.md`,
  `devlogs.md`), no `T-005`/`T-006`/`T-007`/`T-012`, no full-suite count expansion to ≥383 (M1 is correctly 371).
- The only M2-listed artifact present is the inert pure `HotkeyDiagnostics` builder (M1 acceptance names it); see
  M1-003.

---

## Evidence supporting the verdict

- **Authority and identity:** the worktree verify is green with `"source_changes": []` and matching identity fields;
  the state validator summary, sha256 and line count match the contract exactly; the spec sha256 matches the handoff;
  HEAD is the spec-approval commit with zero commits after it; the working tree contains exactly the intended M1 paths.
- **Build and tests:** `swift build` exits 0; all four new pure suites are exactly 9/8/6/6 with 0 failures;
  `AppConfigTests` is 19 with 0 failures (≥19 gate); `PasteboardInvariantTests` is 8/8 with the file byte-identical to
  HEAD and to the pinned sha; the full suite is `Executed 371 tests, with 0 failures`, equal to the discovery count and
  to the M1 arithmetic `336 + 35`.
- **Hygiene:** C-001/C-002/C-005-path/C-004 tripwires are green; the guard's status is clean and its sha unchanged;
  no forbidden token, no `NSPasteboard`, no `do`/`catch`, no stale protocol/class name, no `optionFallbackKeyCode`, no
  `.hai`/`docs`/`Package.swift` change, no `dist`.
- **Contract reading:** every M1 slice item in §4.1/§4.2 and every M1 test in §11 is implemented with a matching
  behavioural assertion; the accepted base-behaviour changes are only the spec-authorized ones (exact begin, removal
  of the sibling-Option release tolerance, key-event coverage), and the default binding still resolves to right Option
  everywhere.
- **Residual risk:** M1-001 (dual-backend event bookkeeping) is the only finding that could affect live behaviour; it is
  not observable offline, is bounded by the 35 ms poll for the default and key-combination paths, and is covered by the
  spec's manual checks (MV-001/MV-003/MV-007). M1-002 is an orchestrator-owned record staleness (G7), not a build
  defect. No `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED` was found.
