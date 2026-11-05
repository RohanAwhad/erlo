VERDICT: PASS_WITH_WARN

Milestone: **M1 round 2 — re-review after the builder's warning-fix round.** Run INT-020, branch
`hai/INT-020-dictation-shortcut`, worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`.
Reviewed tree: HEAD `4a1eb422aab9daf56c5776d22fc9640b7bcdba60` (the run's spec-approval commit; 0 commits after it),
base `9a268e5442a35285aad2f26ac46689427d019633`, exactly eight uncommitted code/test paths (6 modified, 2 new) plus
the orchestrator-owned `docs/evidence/INT-020/m1/` directory. Contract pins re-verified independently:
`docs/dictation-shortcut-spec.md` sha256 `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`
(942 lines), `.hai/state.yaml` sha256 `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`
(1365 lines), validator summary exactly `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions,
10 observations, 4 unapproved actions, 59 evidence, 1 open questions`.

**M1 is accepted.** The M1-001 fix is correct and complete for the defect it named; M1-004 is closed by a real
assertion extension; M1-005 is comment-only and correctly deferred; M1-003 remains M2 wiring. One residual WARN
(M1R2-001: the single-owner trade-off plus the poll's `keyState` authority, including the unverified `fn` premise) is
recorded with an explicit disposition, and one NIT (M1R2-002: comment precision) is non-blocking. The G7 deviation is
accurate and accepted in its documented form. **No `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED`.**

---

## Round-2 delta — exactly the three expected files, nothing else

The builder's round-2 changes are isolated to three files and are exactly the three fix areas:

| File | Round-2 change | Proof |
|---|---|---|
| `Sources/superwhisper/HotkeyMonitor.swift` | +2 comment lines above the global-monitor install (`:115-116`) and the 5-line single-owner guard/comment/blank at `:166-171`; net **+7** lines | `git diff --numstat` HotkeyMonitor `182/76`; r1 recorded `+512/−93` tracked, current is `+540/−93` (= +28 tracked: +7 here, +21 in AppConfigTests); every r1-cited anchor after the guard maps to the current file at exactly **+7** (`:202-206`→`:209-213`, `:255-264`→`:262-271`, `:266-280`→`:273-287`, `:283-340`→`:290-347`, `:305`→`:312`, `:311-317`→`:318-324`, `:319-323`→`:326-330`), while the tap-creation block `:86-113` is **unshifted** and the global-monitor block `:115-121` matches current `:117-123` minus the two new comments |
| `Sources/superwhisper/DictationShortcut.swift` | +1 comment line at `:348` (`// Capture start: the M2 capture-source caller must seed …`); **no behavioural change** | every r1-cited anchor through `:346` is unshifted; every anchor after `:348` is **+1** (`:344-431`→`:344-432`, `:385-389`→`:386-390`, `:404-414`→`:405-415`, `:407-412`→`:408-413`) |
| `Tests/EchoTests/AppConfigTests.swift` | +21-line non-object block inside `testUnusableShortcutFieldIsReportedAndLeftUntouched` (`:310-330`); no new method | the method ended at `:309` in r1 and ends at `:330` now; the next method shifts `:311`→`:332` (+21); AppConfigTests method count is 19, unchanged |

All other M1 files were last written at 23:41–23:43 (`Transcriber.swift`, `MainPageRuntime.swift`,
`MainPageRuntimeTests.swift`, `MainPageIntegrationTests.swift`, `DictationShortcutTests.swift`), before the r1 review
(23:59); the three changed files are timestamped 00:00:27–00:00:32. `git diff --shortstat` is `6 files changed, 540
insertions(+), 93 deletions(-)` versus r1's `+512/−93`; the +28 is exactly 7 + 21. No product, test, docs, `Package.swift`
or `.hai` path outside the three files changed in this round.

---

## Findings

### M1R2-001 — WARN (accepted residual) — the single-owner rule makes the global monitor inert while the tap is installed, and the 35 ms poll still *replaces* event-derived state, so a tap that stops delivering (or a code `CGEventSource.keyState` cannot report, notably `fn`) falls back to the 24-sample ceiling

- **Spec/authority:** `SD-005` (`docs/dictation-shortcut-spec.md:708`, poll samples the nine modifier key codes incl.
  `fn` 63 and is "the fallback"; documents "up to ~140 ms (4 samples) or ~840 ms (24 samples) release lag"), `ASM-003`
  (`:695`), `R-002` (`:319`), `R-003` (`:320`), `MV-001` (`:790`), `MV-003` (`:792`), `MV-007` (`:796`), §4.1
  HotkeyMonitor row (`:364`).
- **Evidence:** the ownership guard is `Sources/superwhisper/HotkeyMonitor.swift:166-171`; the tap path is
  `:192-214` and the poll is `:250-271`. `sampleState` (`:262-271`) does **not toggle** — it replaces
  `activeFlags`, `modifierKeysDown` and `keysDown` from `CGEventSource.flagsState`/`keyState` every 35 ms. With the
  tap installed, `handleNSEvent` returns at `:170` before mutating any state, so the global monitor contributes only
  `hasGlobalMonitor`/`backendDescription`/`hasEventDrivenBackend` (`:35-37`, `:65-67`, `:120-123`, `:128`), never
  press state. If the tap is installed but stops delivering (disabled and re-enabled, permission revoked mid-run, or
  a code `keyState` cannot sample), only the poll remains and the tracker's no-event-release threshold is 24 samples
  (`DictationShortcut.swift:266-267`, `:296-300`) — SD-005's documented ~840 ms degraded case. For `fn` specifically,
  the poll's sided state is `CGEventSource.keyState(63)`; SD-005 says sampling `fn` is what makes a `fn`-only binding
  work, `ASM-001` covers `.flagsChanged` for `fn`, and `MV-007` is **NOT RUN**. If `keyState(63)` is false for a held
  `fn`, the poll clears the tap's correct event state within 35 ms and a held `fn` session ends after 24 no-event
  samples (~840 ms) even though the key is down.
- **Impact:** bounded and live-only. The default right Option and key-combination paths are unaffected while the tap
  delivers (event release seeds the 4-sample path, exactly as at base); the degraded case is the no-event-release
  fallback the spec already documents. No offline test can establish tap liveness or `keyState(63)` (`C-003` forbids
  installing real event/local monitors in tests), so this is a manual-check dependency, not a code defect observable
  in this milestone. The dual-backend *duplicate-toggle* premise that made r1 M1-001 a WARN is gone; this residual is
  the trade-off the r1 correction explicitly proposed as option (1), and the poll-overwrite/`fn` dependency predates
  the fix (the fix actually improves the `fn` failure from 4 samples to 24 by removing the duplicate press).
- **Correction / disposition:** **accepted for M1** as the r1-recommended single-owner option; no change requested now.
  M2/M3 must run `MV-001`, `MV-003` and especially `MV-007` before the feature is called live-verified. If `MV-007`
  shows `fn` ending early, the minimal fix is local to `sampleState`/`update`: derive `.function`'s presence from
  `flagsState().contains(.function)` (already sampled and reliable) or merge event-observed keys instead of replacing
  them with the poll sample; no requirement or schema changes. Optionally, expose a delivery counter in diagnostics so
  a dead-but-installed tap is visible (R-009b currently reports the installed backend set, not liveness).

### M1R2-002 — NIT — the new ownership comment's "sole mutator" wording is imprecise

- **Spec/authority:** none; internal maintainability of `SD-005`'s ownership rule.
- **Evidence:** `Sources/superwhisper/HotkeyMonitor.swift:167-169` says the tap is "the sole mutator of the tracked
  press state", but `sampleState` (`:262-271`) also mutates/replaces `activeFlags`, `modifierKeysDown` and `keysDown`
  every 35 ms. The intended invariant is "sole **event-path** mutator; the poll resamples", which is what makes the
  duplicate-delivery fix correct.
- **Impact:** documentation only; a future maintainer could misread the invariant and add an event-path mutation that
  reintroduces double handling.
- **Correction:** reword to "the tap is the sole event-path mutator; the 35 ms poll resamples and replaces the derived
  state" (one-line comment edit, may be carried in M2).

---

## Round-1 finding closure

| Round-1 finding | Disposition | Evidence |
|---|---|---|
| **M1-001** WARN — non-idempotent dual-backend sided-modifier bookkeeping | **CLOSED** (residual M1R2-001 accepted) | `handleNSEvent` returns at `HotkeyMonitor.swift:170` before any state mutation when `hasEventTap` is true; the tap is the only event-path mutator. Same-flag sibling case is closed by construction: the tap delivers one `flagsChanged` per physical transition and the `update` toggle (`:224-238`) is correct for a single delivery, while the poll replacement (`:262-271`) is idempotent (sets membership from physical key state, never toggles), so no delivery can clear a held sibling. `T-001` also rejects the both-Options set at the matcher (`DictationShortcutTests.swift:25-39`). The `fn` duplicate-press path is closed (no trailing second delivery to seed a 4-sample release); the remaining `fn` exposure is the poll's `keyState(63)` authority, recorded as M1R2-001 and deferred to `MV-007`. No ownership flapping (state is stable between `start()`/`stop()`, both of which reset), tap re-enable is untouched (`:192-198`), stop/start reset is unchanged (`:134-160`), and the capture source is not touched by the fix. See the detailed verification below. |
| **M1-002** WARN — stale G7 HEAD pin (orchestrator-owned) | **ACCEPTED-WITH-DISPOSITION** | Documented form `HEAD == 4a1eb42… && git log 4a1eb42..HEAD empty && ! -e dist` exits **0**. The spec-literal pin exits 1 as expected. `docs/evidence/INT-020/m1/g7-pin-deviation.md` is accurate on every checkable term: HEAD `4a1eb42…`; `git log 9a268e5..HEAD` = exactly the one docs commit `4a1eb42`; `origin/hai/INT-020-dictation-shortcut` = `4a1eb42`; `dist` absent; the commit touches only `.hai/state.yaml`, the spec and five evidence files (no `Sources`, `Tests`, `Package.swift`); no non-docs/state path. Its "no install/TCC/launchctl/release action" row is an orchestrator attestation not verifiable from the tree, but no artifact contradicts it (`dist` absent). One descriptive sentence is stale — `logs/hai-build-loop/INT-020/` now also holds spec/M1 reviews and drift snapshots, not "only test/build evidence" — non-material to G7. |
| **M1-003** NIT — inert `HotkeyDiagnostics`, diagnostics wiring/TIP case in M2 | **DEFERRED (M2)** | `HotkeyDiagnostics` is still inert: definition at `Sources/superwhisper/MainPageRuntime.swift:43-54`, no call site (`grep -rn HotkeyDiagnostics Sources Tests` finds only the definition). `liveDiagnostics` still builds the lines inline at `:609-610`, still constructs the probe with `shortcut: .rightOption` at `:607`, and still emits the lowercase TIP at `:622`. M2 must call `HotkeyDiagnostics.text(binding: AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption, backend: …, hasEventDrivenBackend: …)` and add `T-012`. |
| **M1-004** NIT — non-object decode / `{}` normalization untested | **CLOSED** | `Tests/EchoTests/AppConfigTests.swift:282-330` (non-object block `:310-330`) now asserts: the file still decodes (non-nil `loadForDisplay` with an explicit message), `.unreadable`, effective `.rightOption`; `save(apiKey:)` succeeds past the bad value; the reloaded apiKey is the new key; the setting is still `.unreadable`; the effective value equals the pre-save value; the raw field is rewritten as an empty object `{}`; and no `isValid` key is written. `AppConfigTests` is 19 methods (6 shortcut methods, unchanged), 19/0 green. The effective-equality assertion is inherently `.rightOption` for both `.unreadable` and `.default`, but the stronger `.unreadable` assertion on the preceding line is what actually locks the value, so the pair is sound. |
| **M1-005** NIT — capture reducer misreads a release of a modifier held before capture started | **DEFERRED (M2, comment-only)** | `Sources/superwhisper/DictationShortcut.swift:348` adds the M2 obligation comment; the reducer code is byte-for-byte unchanged apart from that line (offset proof above). The edge remains unimplemented and untested, no worse than r1. M2's capture wiring must seed the draft from the currently held modifiers/flags (or reset the local monitor baseline); add the case to `T-002` if cheap. |

### M1-001 fix verification (the four required checks)

1. **No state mutation before the ownership check.** `handleNSEvent` (`HotkeyMonitor.swift:166-190`) has
   `guard !hasEventTap else { return }` as its first statement (`:170`); `activeFlags`, `modifierKeysDown`, `keysDown`
   and the tracker are untouched on that path. The tap path `handle` (`:192-214`) and the poll `sampleState`
   (`:262-271`) have no ownership check and are the same code as r1 (uniform +7 offset, no other hunk).
2. **The global monitor is still installed and still reported.** It is installed unconditionally for
   `[.flagsChanged, .keyDown, .keyUp]` (`:117-119`); `hasGlobalMonitor` is set (`:120-123`); `backendDescription`
   appends `globalMonitor` (`:128`); `hasEventDrivenBackend` remains `hasEventTap || hasGlobalMonitor` (`:65-67`).
3. **A failed tap creation leaves the global monitor as owner.** `hasEventTap` is set only inside the successful
   `if let eventTap` block (`:104-113`) and reset in `stop()` (`:153`); with no tap, `handleNSEvent` runs and owns
   state. The tap re-enable path for `.tapDisabledByTimeout`/`.tapDisabledByUserInput` is unchanged (`:192-198`).
4. **The poll reconciler and tap path are unchanged.** Both are identical to r1 apart from the global +7 line shift;
   neither gained an ownership branch. The single-owner comment at `:115-116` accurately describes the install.

**No new defect introduced by the fix** in the probed interactions: ownership cannot flap (it changes only at
`start()`/`stop()`, which reset state), tap re-enable still works, stop/start resets state and backend flags, and the
capture source is untouched. The one behavioural trade-off is M1R2-001. **Capture-source interaction (not new, M2
carry-forward):** `LocalKeyCaptureSource` is a local monitor that consumes app-local events, while the tap is a
listen-only session-level tap, so captured keystrokes still reach the monitor's event path; when M2 wires the capture
card it must suspend/ignore monitoring during capture (otherwise recording the current binding could start a live
session). This is not in M1 (the card does not exist yet) and is not introduced by this fix; `MV-002` should cover it.

---

## Gate execution table

All commands run from the worktree root with
`ECHO_TEST_ROOT=<worktree>/logs/hai-build-loop/INT-020/m1-review-r2-tests`. Raw logs:
`logs/hai-build-loop/INT-020/m1-review-r2-tests/` (`01-swift-build.log` … `10-full.log`, `exit-codes.txt`,
`09-discovery-count.txt`).

`worktree.py verify` returned exit 0 with this JSON:

```json
{
  "source_root": "/Users/rawhad/1_Projects/personal_projects/superwhisper",
  "worktree_root": "/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut",
  "branch": "hai/INT-020-dictation-shortcut",
  "base_commit": "9a268e5442a35285aad2f26ac46689427d019633",
  "source_inputs": {
    ".hai/state.yaml": {"sha256": "d9edfe8fd30760874340b7bfda45d4564c7d7b703f462873246d4af974743566", "mode": 420},
    "docs/dictation-shortcut-spec.md": null,
    "spec.md": {"sha256": "f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff", "mode": 420}
  },
  "current_source_inputs": {
    ".hai/state.yaml": {"sha256": "d9edfe8fd30760874340b7bfda45d4564c7d7b703f462873246d4af974743566", "mode": 420},
    "docs/dictation-shortcut-spec.md": null,
    "spec.md": {"sha256": "f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff", "mode": 420}
  },
  "source_changes": []
}
```

The `source_inputs` values are **source-checkout** snapshots, not the worktree pins: the spec's Execution identity
paragraph (`docs/dictation-shortcut-spec.md:156-200`) documents the source copy at `d9edfe8f…` (1523 lines, INT-021/022
records) versus the execution-tree copy `9c427a0c…` (1365 lines), and the orchestrator's acknowledgement keeps
`verify` green with `"source_changes": []`. Both are expected; neither is a builder defect.

| # | Command | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `python3 …/worktree.py verify --worktree-root <worktree>` | 0 | four identity fields match the packet; `"source_changes": []`; source-side `.hai/state.yaml` `d9edfe8f…`, `docs/dictation-shortcut-spec.md` `null`, `spec.md` `f0a9c3…` (source-checkout snapshots) | exit 0, identity match, no source changes | YES |
| 2 | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | 0 | `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions` | identical string | YES |
| 3 | `shasum -a 256 .hai/state.yaml`; `wc -l` | 0 | `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`; 1365 | same | YES |
| 4 | `shasum -a 256 docs/dictation-shortcut-spec.md`; `wc -l` | 0 | `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`; 942 | same | YES |
| 5 | G0a chained hard terms | 0 | all three terms true | exit 0 | YES |
| 6 | `git status --porcelain` | 0 | 6 ` M` (HotkeyMonitor, MainPageRuntime, Transcriber, AppConfigTests, MainPageIntegrationTests, MainPageRuntimeTests) + 2 `??` (DictationShortcut.swift, DictationShortcutTests.swift) + `?? docs/evidence/INT-020/m1/`; no `.hai`, `Package.swift`, `README`, `AGENTS`, `devlogs`, `dist` path | post-build paths admitted by G5.3 | YES |
| 7 | `swift build` | 0 | `Build complete! (0.20s)`; 0 warning lines | exit 0 | YES |
| 8 | `swift test --filter 'EchoTests.ShortcutMatcherTests'` | 0 | `Executed 9 tests, with 0 failures (0 unexpected)` | 9/0 (G2) | YES |
| 9 | `swift test --filter 'EchoTests.ShortcutCaptureReducerTests'` | 0 | `Executed 8 tests, with 0 failures` | 8/0 (G2) | YES |
| 10 | `swift test --filter 'EchoTests.ShortcutReservedClassifierTests'` | 0 | `Executed 6 tests, with 0 failures` | 6/0 (G2) | YES |
| 11 | `swift test --filter 'EchoTests.ShortcutPressTrackerTests'` | 0 | `Executed 6 tests, with 0 failures` | 6/0 (G2) | YES |
| 12 | `swift test --filter 'EchoTests.AppConfigTests'` | 0 | `Executed 19 tests, with 0 failures`; 19 `func test` methods | ≥19/0 (G3), method count unchanged | YES |
| 13 | `swift test --filter 'EchoTests.MainPageRuntimeTests'` (extra) | 0 | `Executed 20 tests, with 0 failures` | M1 compile-preserve | YES (M1) |
| 14 | `swift test --filter 'EchoTests.PasteboardInvariantTests'` | 0 | `Executed 8 tests, with 0 failures` | green, unmodified | YES |
| 15 | `swift test list \| grep -c 'EchoTests\.'` | 0 | 371 | 371 for M1 (336 + 35); spec ≥383 is M3 | YES (M1) |
| 16 | `swift test` | 0 | `Executed 371 tests, with 0 failures (0 unexpected)`; discovery 371 = executed 371; no skipped/`XCTSkip`/`XCTExpectFailure` lines | 371/0 | YES |
| 17 | `grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests` | 0 | 8 hits, all in `Tests/EchoTests/PasteboardInvariantTests.swift` (`:134-139` token table, `:923`, `:926` probes) | hits only in the guard | YES |
| 18 | G7 documented form: `HEAD == 4a1eb42… && test -z "$(git log --oneline 4a1eb42..HEAD)" && test ! -e dist` | 0 | all three true | exit 0 | YES |
| 19 | G7 spec-literal form: `HEAD == 9a268e5… && test -z "$(git log 9a268e5..HEAD)" && ! -e dist` | 1 | HEAD `4a1eb42…`; `git log 9a268e5..HEAD` = one docs commit `4a1eb42 docs: approve …`; `dist` absent | exit 0 | **NO** — accepted M1-002 deviation |
| 20 | `git log --oneline 4a1eb42..HEAD` | 0 | empty | empty | YES |
| 21 | `git rev-parse origin/hai/INT-020-dictation-shortcut` | 0 | `4a1eb422aab9daf56c5776d22fc9640b7bcdba60`; branch in sync | `4a1eb42…` | YES |
| 22 | G5.1 `git status --porcelain -- .hai` tripwire | 0 | empty | only the authorized delta (committed in `4a1eb42`) | YES |
| 23 | G5.2 tracked **and** untracked `do`/`catch` scan | 0 | no match | exit 0 (C-002) | YES |
| 24 | G5.3 path allowlist | 0 | all 9 status paths match the intent allowlist (evidence dir included) | exit 0 | YES |
| 25 | G5.4 guard status + sha vs HEAD + pinned literal | 0 | status empty; sha256 `3be0d7ddd38673f5a284c8e8ba0be6f18a39bad99ae8afdd78619b60be95248a` = HEAD = pin | exit 0 (C-001) | YES |
| 26 | G5.5 `NSPasteboard` in the six intent files | 0 | no hits | exit 0 | YES |
| 27 | `git diff --check` | 0 | clean | clean | YES |
| 28 | `git status --porcelain -- Package.swift Package.resolved`; `git diff -U0 -- Sources \| grep '^+import'` | 0/1 | no dependency/target change; no new import in tracked diffs; new files import AppKit/Foundation/XCTest only | C-004 / C-001 | YES |
| 29 | stale-name scan `ModifierMonitoring\|GlobalModifierMonitor\|optionFallbackKeyCode` in `Sources Tests` | 1 | no hits | no product/test hits | YES |
| 30 | M2/M3 marker scan `dictationShortcutChanged\|saveDictationShortcut\|activeDictationShortcut\|savedDictationShortcut\|makeCaptureSource\|onShortcutCaptured\|onShortcutReset\|dictation_shortcut_unreadable\|dictation_shortcut_reserved\|shortcut-*` in `Sources Tests` | 1 | no hits | no M2/M3 artifact pulled in | YES |

Notes: the two `OpenAI API error (401/429)` and one `Gemini API error (403)` / `OpenAI API error (503)` stderr lines in
the full-suite log are pre-existing simulated fixture responses (`Tests/EchoTests/OpenAITranscriberTests.swift:64-83`,
`SpeechServiceTests.swift:116`, `MainPageIntegrationTests.swift:176`), not live provider calls; the suite is the same
371/0 as the M1 baseline + 35 new methods. The `.hai` delta, the spec and the evidence directory are committed in
`4a1eb42`, so G5.1 is empty by design; `worktree.py verify` snapshots the source checkout, which is why its
`source_inputs` hash differs from the worktree authority pin (`9c427a0c…`) as the spec documents.

---

## Requirement-to-code spot-check (M1 slice)

| Requirement | Code evidence | Test evidence | Status |
|---|---|---|---|
| **R-001** default = right Option; absent/`null` → `.default`; unreadable → right Option effective; load writes nothing | `DictationShortcutSetting.effective` `DictationShortcut.swift:238-243`; `AppConfig.init(persisted:)` `Transcriber.swift:83` (`?.setting ?? .default`); `save(dictationShortcut:)` `:225-233`; live monitor built from `config.dictationShortcut.effective` `MainPageRuntime.swift:312` | `AppConfigTests.testAbsentShortcutFieldDefaultsToRightOptionWithoutWriting` (`:204-218`, file bytes unchanged, no file created); `testShortcutResetOmitsField` (`:332-345`); `ShortcutMatcherTests.testModifierOnlyBindingRequiresExactSidedSet` (`DictationShortcutTests.swift:25-39`, default == `.rightOption`) | PASS (M1 scope; the five-string copy is M2/M3) |
| **R-002** any representable combination incl. nine sided modifiers + `fn`; no pre-block | enums `DictationShortcut.swift:6-137` (fn keyCode 63 at `:96`; `optionRight` reuses `rightOptionKeyCode` at `:91`); factories `:174-194`; `displayName` `:196-208`; key-combo factory from capture `:408-413` | `ShortcutMatcherTests` 9 methods incl. `testFunctionKeyBindingIsBindableAndExact` (`:143-156`), bare key, multi-key, sided sides; `ShortcutCaptureReducerTests.testFunctionKeyCaptureBindsFnAlone` (`:239-245`); `AppConfigTests.testShortcutRoundTripsModifierOnlyAndKeyCombination` (`:220-250`, fn-only + fn+D) | PASS |
| **R-003** exact begin (flags **and** sided/key set); extra modifier never begins; end when bound key(s) release whatever the modifiers do | `beginSatisfied` `DictationShortcut.swift:211-220`; `endReleased` `:223-230`; tracker `:254-311`; monitor filter `HotkeyMonitor.swift:69-75`, `:81-83`, `:117`, predicates through `evaluate` `:273-287` | `ShortcutMatcherTests` 9 methods (extra flags, both Options, empty state, fn, multi, bare key); `ShortcutPressTrackerTests` 6 methods (4-poll, 24-poll, streak reset, mid-hold extra modifier) `:340-415` | PASS at the contract/pure layer; live exactness has accepted residual M1R2-001 |
| **R-004** capture semantics (Escape cancels, modifier-only binds the keys held before final release, key combos include active flags, Caps Lock ignored, fn valid); UI card is M2 | `ShortcutCaptureInput`/`Draft`/`Outcome` `DictationShortcut.swift:313-340`; reducer `:344-432` (Escape 53 `:345`, Caps 57 `:346`, final release `:376-383`, key combo `:405-415`); `ShortcutCaptureSource` / `LocalKeyCaptureSource` `HotkeyMonitor.swift:290-347` | `ShortcutCaptureReducerTests` 8 methods (`DictationShortcutTests.swift:159-270`) | PASS (M1 pure seam; card/wiring is M2) |
| **R-005** persist `dictation_shortcut`; flock RMW preserving siblings; `nil` omits; unusable preserved and reported; non-object → `{}` on sibling save; no load write | `PersistedConfig.dictationShortcut` `Transcriber.swift:289`, `CodingKeys` `:322`; `PersistedDictationShortcut` `:329-430` (lenient decode, raw-only encode, field-specific validation); `save(dictationShortcut:)` `:225-233` inside `withConfigLock`/`readPersisted`/`write` | `AppConfigTests` 6 shortcut methods (`:204-370`), incl. the extended unusable-value test (`:282-330`): non-object → `.unreadable`, whole file still decodes, sibling `save(apiKey:)` succeeds, rewrite is `{}`, still unusable, effective unchanged, no `isValid` | PASS |
| **C-001** no new pasteboard site; guard byte-pinned; no family-B token; token-free Command flag | Command flag via `NSEvent.ModifierFlags.rawValue` `DictationShortcut.swift:33-49`; no forbidden literal in code/comments | guard 8/8 green; sha == HEAD == `3be0d7d…`; token grep only the guard | PASS |
| **C-002** no new `try`/`catch` or `do`/`catch` | no block; the only new `try`s are `container.encodeIfPresent` in `encode(to:)` and throwing test methods | G5.2 tracked + untracked scan empty | PASS |
| **C-003** tests offline | pure matcher/tracker/reducer/classifier; no real monitor/TCC/pasteboard/provider/local-key monitor; `AppConfigTests` uses `TestPaths` temp dirs | all 371 offline green; monitor event paths are not offline-tested (installing real monitors would violate C-003), which is why the fix is verified by inspection + the tracker suites + MV checks | PASS |
| **C-004** minimal diff, no new dependency/target/module | 6 modified + 2 new files; `Package.swift`/`Package.resolved` untouched; no new import beyond AppKit/Foundation/XCTest; no unrelated rename/reformat; round-2 delta is exactly 3 files / +29 lines | `git status`/`git diff --numstat`; G5.3; G5.4 | PASS |

M2/M3 requirements (R-006/R-007/R-008/R-009/R-010/R-011/R-012, C-005, T-005/T-006/T-007/T-012, docs) are correctly
**not** attempted in M1.

---

## Scope check

- **Round-2 delta:** exactly `HotkeyMonitor.swift` (+7), `DictationShortcut.swift` (+1 comment) and `AppConfigTests.swift`
  (+21) — the three fix areas. No other product/test file touched (mtimes and offset proof above).
- **Correctly absent (M2/M3):** no `AppEvent.dictationShortcutChanged`/reducer arm, no `AppState`
  `activeDictationShortcut`/`savedDictationShortcut`/`dictationShortcutFailure`, no `SetupState`/guidance change; no
  `EchoWindowController` card, capture state machine, ids or `makeCaptureSource`; no `AppDelegate` wires; no
  `MainPageRuntime.saveDictationShortcut`/`setDictationShortcut`/`resetDictationShortcut`, no unreadable/reserved log
  sites, no `liveDiagnostics` wiring (M1-003); no HUD/History copy, no docs (`README`, `SETUP`, `AGENTS`, `devlogs`),
  no `T-005`/`T-006`/`T-007`/`T-012`, no full-suite expansion to ≥383 (M1 is correctly 371).
- **Hygiene:** no new `do`/`catch`, no pasteboard API or family-B token, no new dependency/target/module, no test
  deletion or weakening (`git diff` shows only the two monitor-fixture signature changes and the AppConfig extension;
  no `XCTSkip`/`XCTExpectFailure`; counts only grew), no `.hai` change, no `dist`, no install/release action artifact.
- **Only non-code addition:** the orchestrator-owned `docs/evidence/INT-020/m1/` (untracked evidence, admitted by
  G5.3), plus this review's git-ignored run logs under `logs/hai-build-loop/INT-020/`.

---

## Residual dispositions (all explicit; none blocks M1)

| Residual | Disposition | Owner / gate |
|---|---|---|
| Single-owner trade-off: global monitor inert while the tap is active; if the tap stops delivering, only the 35 ms poll remains and the no-event-release ceiling is 24 samples (~840 ms) | **Accepted** — the r1-recommended option (1); SD-005 documents the ~840 ms degraded case; R-009b still reports the installed backend set | M2/M3 manual checks `MV-001`, `MV-003`; no code change now |
| Unobservable premise: "tap installed ⇒ tap delivering" (and the poll's `keyState(63)` authority for `fn`) | **Accepted as unverifiable offline** (`C-003`); the duplicate-delivery premise that r1 M1-001 rested on is moot after the fix | `MV-007` (`fn` hold-to-talk) must be run at M3; if it fails, derive `fn` from `flagsState` or merge poll/event state |
| Documented G7 deviation (spec pin `9a268e5…` vs run HEAD `4a1eb42…`) | **Accepted** — documented form exits 0; the deviation record is accurate on every checkable term; the spec text is intentionally not amended | M2/M3/final reviewer use the documented form |
| M1-003 — inert `HotkeyDiagnostics` / diagnostics TIP still M2 | **Deferred** — builder-only in M1; M2 must wire the call site and add `T-012` | M2 |
| M1-005 — capture-start pre-held modifier edge | **Deferred** — comment-only, obligation recorded at `DictationShortcut.swift:348`; reducer behaviour unchanged | M2 capture wiring; optionally `T-002` |
| M2 carry-forward (not an M1 defect): capture must suspend/ignore monitoring so a captured binding cannot start a dictation session, since the listen-only session tap still sees locally consumed keys | **Recorded** — not introduced by the r2 fix; no capture UI exists in M1 | M2 + `MV-002` |

---

## Evidence supporting the verdict

- **Fix correctness:** `handleNSEvent` returns before any state mutation under `hasEventTap`; the tap is the sole
  event-path mutator, one `flagsChanged` per physical transition, and the poll replacement is idempotent. The two
  cases r1 named are closed by construction: (a) same-flag sibling presses can no longer clear a held sibling, and the
  matcher independently rejects a both-Options set (`T-001`); (b) the `fn` duplicate-press/trailing-release path is
  gone, leaving only the spec-documented poll premise (`MV-007`, M1R2-001). A failed tap leaves the global monitor as
  owner; both installed backends are still reported; the poll and tap paths are unchanged.
- **M1-004:** the extended test feeds the exact non-object value from §5.2, proves the whole file still decodes and a
  sibling write succeeds, asserts the raw value normalizes to `{}`, and keeps `.unreadable`/right Option with no
  `isValid` write. 19/0 green, method count unchanged.
- **M1-005:** a single comment line; the reducer's behaviour is untouched (offset proof), and the M2 seeding
  obligation is recorded at the seam.
- **Gates:** build 0; the four pure suites 9/8/6/6; AppConfig 19; pasteboard 8; full suite 371/0 with discovery 371;
  G0a, G5.1–G5.5, G7-documented, guard sha and token grep all green; G7-literal red only by the accepted stale pin.
- **Hygiene:** the round-2 diff is exactly the three expected files (+29 lines: +7/+1/+21); no M2/M3 artifact, no new
  `try`/`catch`, no pasteboard token, no dependency, no test weakening, no `.hai`/docs/`Package.swift`/`dist` change.
- **Residual risk:** M1R2-001 (single-owner + poll/`fn` premise) is the only live-behaviour risk; it is bounded,
  documented by SD-005/ASM-003, unverifiable offline, and assigned to `MV-001`/`MV-003`/`MV-007`. M1R2-002 is a
  comment wording nit. Nothing in this review is a `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED`.

**Verdict: PASS_WITH_WARN — M1 accepted; proceed to M2 with the recorded dispositions.**
