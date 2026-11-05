VERDICT: FAIL

# INT-020 M2 — independent build review (round 2)

Milestone **M2 — runtime, state and setup-page consumers**. Reviewed tree: HEAD
`1ef5e01d190fdec6ebe185430fa76cd95498bad8` (the accepted M1 boundary; `git log --oneline 1ef5e01..HEAD` is empty),
base `9a268e5442a35285aad2f26ac46689427d019633`, branch `hai/INT-020-dictation-shortcut`, worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`.
M2's work is uncommitted: 15 modified paths, no untracked files, no `.hai` delta, no `dist`.

Contract pins re-verified independently:

- `docs/dictation-shortcut-spec.md` sha256
  `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`, 942 lines.
- `.hai/state.yaml` sha256
  `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`, 1365 lines; validator summary exactly
  `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`.
- Pasteboard guard `Tests/EchoTests/PasteboardInvariantTests.swift` sha256
  `3be0d7ddd38673f5a284c8e8ba0be6f18a39bad99ae8afdd78619b60be95248a` = `HEAD` = the pinned literal.

The builder report was not used as evidence. All gate output below was produced by this review from the worktree;
raw logs are in `logs/hai-build-loop/INT-020/m2-review-r2-tests/` (`gates.txt`, per-suite `*.log`, `full-test.log`,
`discovery.txt`). Reviewer-only scratch experiments used a copy at `/tmp/int020-r2-scratch`; the worktree was not
modified (and no scratch mutation was left behind).

---

## Findings

### M2R2-001 — CODE_BLOCKER — completing a capture for a **new key-combination/bare-key binding** rebuilds the monitor while the captured chord is still held; the fresh monitor's first poll treats that held chord as a press and starts a real session (and can reach a transcription)

- **Spec/authority:** R-004 (`docs/dictation-shortcut-spec.md:321`, capture consumes keystrokes and completion
  persists), R-006 (`:323`, a saved binding takes effect at the next monitor rebuild; a rebuild when idle happens at
  save time), `SD-008` (`:711`, capture mechanics), `ASM-003` (`:695`, pre-held keys are visible to the 35 ms poll),
  and the recorded M1 carry-forward "capture must suspend/ignore monitoring so a captured binding cannot start a
  dictation session" (`docs/evidence/INT-020/m1/m1-review-r2.md:115-119`; `m2-review-r1.md:196`). The captured
  gesture is not supposed to start a dictation; the round-1 correction closed that for *while capture is active*,
  but not at the completion→rebuild boundary.
- **Evidence / exact path:**
  1. `EchoWindowController.receiveShortcutCapture` completes on the captured **keyDown** and calls
     `cancelShortcutCapture()` **before** `onShortcutCaptured?(shortcut)` (`Sources/superwhisper/UI/EchoWindowController.swift:378-380`).
     `cancelShortcutCapture()` funnels `setShortcutCaptureActive(false)` (`:391-397`, `:403-407`), so the runtime gate
     is already off when the save runs.
  2. `AppDelegate` wires that callback to `runtime.setDictationShortcut` (`Sources/superwhisper/AppDelegate.swift:68-70`);
     `setDictationShortcut` saves, sends `.dictationShortcutChanged`, and calls `reconcileController()`
     (`MainPageRuntime.swift:176-186`). The reducer sets `needsControllerReconfiguration` because the binding changed
     (`AppStore.swift:147-163`).
  3. `reconcileController` is not deferred when idle (`MainPageRuntime.swift:310-317`), so it stops the old monitor
     and builds the new one with `state.activeDictationShortcut` — the freshly captured binding (`:350`).
  4. The new `GlobalShortcutMonitor.start()` schedules its 35 ms poll (`HotkeyMonitor.swift:21`, `:250-260`), and
     `sampleState` reconstructs `keysDown`/`activeFlags` from key state (`:262-271`). A **fresh** tracker has
     `isPressed == false`, so its first `beginSatisfied` sample returns `.down` (`DictationShortcut.swift:273-279`),
     which calls `runtime.hotkeyDown()` with the capture gate already off.
  5. For key-combination and bare-key captures the reducer returns `.captured` on the non-modifier `keyDown`
     (`DictationShortcut.swift:393-419`); the user's chord is still physically held while the monitor is rebuilt.
  Reviewer scratch evidence (not committed, not part of the worktree): a fresh `GlobalShortcutMonitor` with an
  injected held ⌘⇧D state fires `.down` within 0.3 s (`Executed 1 test, 0 failures`), and a runtime composition test
  that starts the real runtime, sets an injected held ⌘⇧D, calls `setDictationShortcut(⌘⇧D)` (so the monitor is
  rebuilt with that binding while the chord is "held"), and waits 300 ms observes `audio.snapshot().startCount`
  increase — i.e. the fresh monitor starts a controller session. A separate scratch run also shows the round-1
  gate-removal experiment: deleting `!isCaptureActive` from `hotkeyDown` makes
  `testCaptureActiveGateIgnoresBoundKeysUntilCaptureEnds` fail with 5 assertions (so that new test is behavioural and
  does detect a removed gate).
- **Reproduction in the real flow:** click Record, press ⌘⇧D (or a bare key), release. The keyDown that completes
  capture is processed by the tap while the key is held; the monitor is rebuilt and its first poll (≈35 ms after
  start) reports the still-held chord. With the event-driven release path the tracker needs 4 poll samples
  (≈140 ms) after the release, so a typical 50–150 ms key hold gives a recording of roughly (release − start) + 140 ms, typically at or above the 0.15 s
  `minimumHoldSeconds` (`AppState.swift:251`), so the controller can publish a transcription instead of a short-hold.
  With the poll-only fallback the release needs 24 samples (~840 ms), which certainly reaches the transcription
  path. The session also shows the HUD/microphone briefly even when it ends as a short hold.
- **Impact:** a shortcut-configuration gesture can start a real dictation session, start the microphone, and issue a
  transcription/provider call with the setup window in front (possible insertion/status side effects) — the exact
  class of harm M2-001 was required to remove. It is specific to key-combination and bare-key captures; modifier-only
  captures complete on the final release and are not affected, and the exact round-1 reproduction (re-recording the
  *active* binding) is fixed.
- **Correction:** keep the capture gate (or an equivalent one-shot "suppress the next begin") in force until the
  captured gesture's keys are released, or seed/ignore the freshly rebuilt monitor's first satisfied sample when it
  is rebuilt during a capture completion. Add a composition test that completes a key-combination capture while the
  chord is held and proves no controller/audio start after the rebuild, then re-run the gates. This is a local
  capture/reconcile change; no spec or `.hai` change is required.

### M2R2-002 — NIT — controller deinit without a window close would leave the runtime capture gate latched

- **Spec/authority:** R-004/SD-008 (`docs/dictation-shortcut-spec.md:321`, `:711`), M2-001 gate contract.
- **Evidence:** `EchoWindowController.deinit` sets `captureSource = nil` but cannot call the main-actor
  `onShortcutCaptureActiveChanged?(false)` (`Sources/superwhisper/UI/EchoWindowController.swift:453-459`); the comment
  says the gate is released on window close and the delegate retains the controller for the app lifetime. The window
  delegate is set (`:138`) and `windowWillClose` funnels `cancelShortcutCapture()` (`:449-451`), and `AppDelegate`
  strongly retains `windowController` (`AppDelegate.swift:29`, `:47`), so this is unreachable in the shipped app.
- **Impact:** theoretical only (a future controller released without a close while recording would leave
  `isCaptureActive == true` and suppress all hotkeys); no observable product path today.
- **Correction:** if the deinit contract is meant to be airtight, release the gate through a nonisolated/MainActor
  teardown hook or document the retained-controller invariant beside the gate (already partly documented). No M2
  action required.

### M2R2-003 — NIT — the R-008 "hand-edited reserved value warns but needs no log" sub-case is still unasserted

- **Spec/authority:** R-008 (`docs/dictation-shortcut-spec.md:325`), `SD-012` (`:712`), round-1 M2-004.
- **Evidence:** the new runtime test asserts the reserved **save** logs exactly one line, and the failed-write test
  asserts zero (`MainPageRuntimeTests.swift:656-668`, `:730-738`); the unreadable launch test asserts exactly one
  (`:635-689`). The view test asserts the reserved advisory for a hand-edited `state.setup.saved` value
  (`MainPageViewTests.swift:844-859`), but no test starts from a hand-edited reserved config and asserts that the
  load path logs **no** `dictation_shortcut_reserved` line. Code inspection says it cannot log: the only reserved
  log site is the successful save (`MainPageRuntime.swift:180-183`); the load path logs only the unreadable case
  (`:121-126`).
- **Impact:** a future load-path log could regress uncovered. Low risk; code is correct.
- **Correction:** add one runtime assertion with a pre-written reserved config: warning is visible/derived, count of
  `dictation_shortcut_reserved` lines is unchanged. Optional.

### M2R2-004 — NIT — the new `onShortcutCaptureActiveChanged` AppDelegate wire has no direct composition assertion

- **Spec/authority:** M2-001 correction (`m2-review-r1.md:67-73`), R-004/SD-008.
- **Evidence:** the runtime test calls `runtime.setCaptureActive` directly (`MainPageRuntimeTests.swift:743-778`); the
  view test observes the controller callback sequence (`MainPageViewTests.swift:861-926`); no test constructs the
  real `EchoAppDelegate` and drives Record → capture → `.captured` to prove the `AppDelegate.swift:70` closure is
  present. The line is a one-line wire and the two halves are tested, so this is a coverage seam, not a defect.
- **Impact:** none today; a future delegate-wiring regression would not be caught by the two halves alone.
- **Correction:** optionally extend the integration fixture to click Record and assert the runtime gate; not required
  for M2 acceptance.

---

## M2-001 closure audit (mandatory criterion)

The round-1 defect was "the installed monitor still sees the capture keystrokes while the card records". The fix is
an explicit gate in the runtime:

- `hotkeyDown` returns **before** `send(.hotkeyDownObserved)` when `isCaptureActive`
  (`Sources/superwhisper/MainPageRuntime.swift:252-253`), so while capture is active it starts no controller session,
  emits no dictation update, increments no `hotkeyDownObserved` and triggers no reconcile via the down path.
- `hotkeyUp` is gated by `!isCaptureActive || sessionInFlight` (`:278-282`), so an up during capture is ignored unless a
  session began before capture. When it is admitted, it can only end the existing session and clear
  `sessionInFlight`/`releaseInFlight` in the release Task (`:284-302`); it cannot start a session. This is the sound
  way to avoid a stranded `sessionInFlight` that would defer every later rebuild. There is no dedicated test for this
  pre-capture-session exception (NIT).
- The gate is a single funnel on the controller: `setShortcutCaptureActive` (`EchoWindowController.swift:403-407`) is
  called with `true` only after a successful `source.start()` (`:348-366`) and with `false` by
  `cancelShortcutCapture()` (`:391-397`), which is reached by completion (`.captured`, `:378-380`), Escape/toggle
  (`.cancelled` and the Cancel title, `:381-382`, `:337-339`), reset (`:341-346`), window close (`:449-451`), and a
  failed source start (`:349-355`, which never sets the gate true). The AppDelegate wire is present
  (`AppDelegate.swift:70`).
- Deinit is the only path that does not call the callback (M2R2-002); it is unreachable while the app retains the
  controller and closes the window first.
- The new test is behavioural and sensitive: `testCaptureActiveGateIgnoresBoundKeysUntilCaptureEnds`
  (`MainPageRuntimeTests.swift:743-778`) drives the real runtime and fixture monitor, asserts no recording, no audio
  start, no controller, zero hotkey counters and no monitor rebuild while gated, then proves the normal path returns
  after `setCaptureActive(false)`. A scratch mutation that removes `!isCaptureActive` from `hotkeyDown` produced 5
  assertion failures (line 759/761/762/769/775 in the scratch copy), so the test is not vacuous.
- **Conclusion:** M2-001 is **CLOSED for its literal while-active criterion and its exact round-1 reproduction**. It is
  **not sufficient to accept M2** because the same user goal fails at the adjacent completion→rebuild boundary
  (M2R2-001, CODE_BLOCKER): a *new* key-combination binding is captured, the gate is released, and the freshly built
  monitor fires from the still-held chord.

---

## Round-1 finding closure table

| ID | Round-1 category | Status in round 2 | Evidence / residual |
|---|---|---|---|
| **M2-001** | WARN (must close before M3/final PASS) | **CLOSED for the while-active criterion; new blocker at the completion boundary** | Gate in `MainPageRuntime.swift:248-302`, funnel `EchoWindowController.swift:391-407`, wire `AppDelegate.swift:70`; test `MainPageRuntimeTests.swift:743-778`; scratch mutation fails without the gate. M2R2-001 remains. |
| **M2-002** | NIT (deinit contract) | **CLOSED (documented)** | `EchoWindowController.deinit` (`:453-459`) states the source owns its deinit teardown and why `stop()` cannot be called; `ShortcutCaptureSource` doc (`HotkeyMonitor.swift:290-299`) states the same; production `LocalKeyCaptureSource.deinit` removes its monitor (`:330-334`). Residual M2R2-002 is the theoretical gate/latch path. |
| **M2-003** | NIT (hand-edited valid binding) | **CLOSED** | `AppStore.savedSettingsObserved` also compares `old.dictationShortcut.effective` (`AppStore.swift:165-171`); `hasSameConnectionSettings` untouched (`ProviderConnection.swift:222-230`); reducer test asserts the flag, receipt, revisions and draft (`MainPageStateTests.swift:515-583`). Code path is clear; no end-to-end refresh test, but the seam is asserted. |
| **M2-004** | NIT (log counts + copy) | **CLOSED (one sub-case unasserted, M2R2-003)** | Reserved save = exactly one and failed write = zero (`MainPageRuntimeTests.swift:656-668`, `:730-738`); unreadable = one per launch (`:635-689`); hotkey-status binding appended (`MainPageViewTests.swift:797-842`); History empty neutral copy exact (`:687-691`). Hand-edited reserved no-log remains unasserted. |
| **M2-005** | NIT (no-op save rebuilds) | **CLOSED** | Reducer only sets `needsControllerReconfiguration` when `previousBinding != config.dictationShortcut.effective` (`AppStore.swift:154-162`); runtime test re-saves the same reserved binding and asserts monitor count stays 3 (`MainPageRuntimeTests.swift:656-674`); reducer test asserts no flag (`MainPageStateTests.swift:555-560`). |
| **M2-006** | NIT (pre-held `fn` premise) | **CARRIED, accepted** | No change to the `CGEventSource.keyState` seed premise (`EchoWindowController.swift:461-470`); live-only, assigned to `MV-007` with M1R2-001. Disposition below. |
| **M2-007** | NIT (G7 documented form) | **CLOSED** | `docs/evidence/INT-020/m1/g7-pin-deviation.md:26-39` is boundary-relative and full-hash; `git rev-parse HEAD` is 40 chars (`1ef5e01d…`), `git log --oneline <HEAD>..HEAD` empty, `test ! -e dist`; the packet's full-hash form exits 0. (The record's earlier table rows are the historical M1 observation and are superseded by the disposition.) |

---

## Gate execution table

All commands from the worktree root. Test runs used
`ECHO_TEST_ROOT=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut/logs/hai-build-loop/INT-020/m2-review-r2-tests`;
raw logs are in that directory (`gates.txt` is the consolidated record).

| # | Command | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `python3 …/worktree.py verify --worktree-root <worktree>` | 0 | identity fields match; `"source_changes": []`; source-input snapshot `d9edfe8f…` (documented source-root value; the execution-tree authority is `9c427a0c…`) | exit 0, no source changes | YES |
| 2 | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | 0 | exact `valid: 16 intents, … 1 open questions` | exact string | YES |
| 3 | `shasum -a 256 .hai/state.yaml`; `wc -l` | 0 | `9c427a0c…`; 1365 | authority pin | YES |
| 4 | `shasum -a 256 docs/dictation-shortcut-spec.md`; `wc -l` | 0 | `4c3a790c…`; 942 | spec pin | YES |
| 5 | `git status --porcelain` | 0 | 15 modified, no untracked, no `.hai`, no `dist` | M2 scope | YES |
| 6 | `swift build` | 0 | `Build complete!` | exit 0 | YES |
| 7 | `swift test --filter 'EchoTests.AppConfigTests'` | 0 | `Executed 19 tests, 0 failures` | 19/0 | YES |
| 8 | `swift test --filter 'EchoTests.ShortcutMatcherTests'` | 0 | `Executed 9 tests, 0 failures` | 9/0 | YES |
| 9 | `swift test --filter 'EchoTests.ShortcutCaptureReducerTests'` | 0 | `Executed 8 tests, 0 failures` | 8/0 | YES |
| 10 | `swift test --filter 'EchoTests.ShortcutReservedClassifierTests'` | 0 | `Executed 6 tests, 0 failures` | 6/0 | YES |
| 11 | `swift test --filter 'EchoTests.ShortcutPressTrackerTests'` | 0 | `Executed 6 tests, 0 failures` | 6/0 | YES |
| 12 | `swift test --filter 'EchoTests.MainPageRuntimeTests'` | 0 | `Executed 26 tests, 0 failures` | 26/0 (≥25) | YES |
| 13 | `swift test --filter 'EchoTests.MainPageViewTests'` | 0 | `Executed 24 tests, 0 failures` | 24/0 | YES |
| 14 | `swift test --filter 'EchoTests.MainPageStateTests'` | 0 | `Executed 23 tests, 0 failures` | 23/0 | YES |
| 15 | `swift test --filter 'EchoTests.PasteboardInvariantTests'` | 0 | `Executed 8 tests, 0 failures` | 8/0, unmodified | YES |
| 16 | `swift test --filter 'EchoTests.MainPageIntegrationTests'` | 0 | `Executed 21 tests, 0 failures` | 21/0 | YES |
| 17 | `swift test --filter 'EchoTests.AppStoreFlowTests'` | 0 | `Executed 25 tests, 0 failures` | 25/0 | YES |
| 18 | `swift test list \| grep -c 'EchoTests\.'` | 0 | **384** | 384 | YES |
| 19 | `swift test` | 0 | `Executed 384 tests, with 0 failures (0 unexpected)`; 0 skipped | 384/0 | YES |
| 20 | `grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests` | 0 | 8 hits, all in `PasteboardInvariantTests.swift` (`:134-139`, `:923`, `:926`) | only the guard | YES |
| 21 | G5.1 `.hai` tripwire | 0 | empty | only authorized delta | YES |
| 22 | G5.2 tracked + untracked `do`/`catch` scan | 0 | empty | C-002 | YES |
| 23 | G5.3 path allowlist | 0 | all 15 paths admitted; no unmatched | only intent files/evidence | YES |
| 24 | G5.4 guard status + sha vs `HEAD` + pinned literal | 0 | status empty; `3be0d7d…` = `HEAD` = pin | C-001 | YES |
| 25 | G5.5 `NSPasteboard` in the six intent files | 0 | no hits | C-001 | YES |
| 26 | added `NSPasteboard` lines in `Sources` | 1 (no matches) | none; pre-existing sites are `AppDelegate.swift:122`, `MainPageRuntime.swift:581` | no new pasteboard site | YES |
| 27 | `git diff --diff-filter=D --name-only` | 0 | empty | no deleted file | YES |
| 28 | added `XCTSkip`/`XCTExpectFailure` | 1 (no matches) | none; pre-existing `XCTSkip` at `MainPageViewTests.swift:32` not executed | no weakening | YES |
| 29 | removed lines in `Tests` | 0 | exactly 3: `AppStoreFlowTests:65`, HUD hint `MainPageViewTests:566`, History empty `:687-689` | two ledger + one strengthening replacement | YES |
| 30 | `git diff --check` | 0 | clean | clean | YES |
| 31 | `git status --porcelain -- Package.swift Package.resolved` | 0 | empty | no dependency/target change | YES |
| 32 | added `import` lines | 0 | only `+import CoreGraphics` | system framework, allowed | YES |
| 33 | untracked-file count / C-002 untracked scan | 0 | 0 untracked | none | YES |
| 34 | G7 documented full-hash form (`B=$(git rev-parse HEAD)`; `git log "$B"..HEAD`; `! -e dist`) | 0 | all three true; `B` is 40 chars | exit 0 | YES |
| 35 | G7 against the accepted M1 boundary (`HEAD == 1ef5e01…`, `git log 1ef5e01..HEAD` empty, no `dist`) | 0 | all true | exit 0 | YES |
| 36 | test-method counts vs `HEAD` | 0 | Runtime 20→26, View 20→24, State 20→23; other suites unchanged | +13 vs `HEAD`; discovery 384 = 336 base + 48 | YES |

`python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root <worktree>` printed
(exit 0):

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
  "current_source_inputs": { "…same as source_inputs…" },
  "source_changes": []
}
```

The JSON hashes the **source checkout**; the execution-tree authority is `9c427a0c…` (gate rows 3/4), which is the
documented M1/M2 separation and not a builder defect.

**Gate notes.** (a) `swift test` prints pre-existing simulated provider error lines (`OpenAI API error (429)`); they
are fixture responses, not live calls. (b) The `worktree.py verify` JSON hashes the **source checkout**
(`d9edfe8f…`), while the execution-tree authority is `9c427a0c…`; this is the documented G0b/source-drift separation
and not a builder defect. (c) G6/G8 are M3/final gates and are correctly absent from M2.

---

## Requirement spot-check

| Requirement | Code evidence | Test evidence | Status |
|---|---|---|---|
| **R-006** — save takes effect at the next monitor rebuild; a live session stays on the old monitor; rebuild at save time when idle | `setDictationShortcut` save→`.dictationShortcutChanged`→`reconcileController` (`MainPageRuntime.swift:176-186`); reducer flag only on a changed effective binding (`AppStore.swift:154-162`); deferral on `sessionInFlight`/`isBusy` (`:315`); new monitor built from `state.activeDictationShortcut` (`:350`) | `testShortcutSaveDuringLiveSessionDefersRebuildUntilRelease` (`MainPageRuntimeTests.swift:692-718`): monitor 1/stop 0 while live, file saved immediately, monitor 2 after release; `testSavedShortcutIsUsedForTheNextMonitorBuild` (`:635-690`); no-op save count (`:656-674`) | PASS (the capture-rebuild boundary is M2R2-001) |
| **R-007** — effective binding shown in subtitle, ready guidance, idle line, recording/short-hold status, diagnostics TIP, hotkey-status append and blocker; HUD/History neutral; dynamic VoiceOver labels; default copy = base apart from the two case fixes | `AppState.saved/active` (`:121-129`), `dictationStatus` (`:131-146`), readiness (`:148-154`), `runtimeText` (`:197-224`); `SetupReadiness.guidance` (`SetupState.swift:157-166`); `EchoWindowController` subtitle/ready (`:214-220`), hotkey status/blocker (`:245-250`), card (`:415-418`), detail (`:424-447`); HUD (`RecordingHudController.swift:91`); History (`HistoryPageView.swift:12`); diagnostics (`MainPageRuntime.swift:642-652`) | `MainPageViewTests` card/hotkey append/unreadable (`:797-859`); `MainPageStateTests` guidance/status/copy (`:453-513`); HUD and History assertions (`MainPageViewTests.swift:566`, `:687-691`); diagnostics builder (`MainPageRuntimeTests.swift:780-795`) | PASS |
| **R-008** — reserved advisory adjacent, never blocking; exactly one reserved log at capture/save; hand-edited reserved warns without a log | warning in `shortcutDetailText` (`EchoWindowController.swift:424-447`) and the card (`:567-572`); one save-time log (`MainPageRuntime.swift:180-183`); no load-path reserved log | warning text (`MainPageViewTests.swift:844-859`); save count + failed-write zero (`MainPageRuntimeTests.swift:656-668`, `:730-738`); classifier 6/0 | PASS (hand-edited no-log assertion gap = M2R2-003) |
| **R-009** — (a) `.hotkey` blocker + binding status; (b) backend visible + diagnostics names binding; (c) unreadable advisory + one log per launch; (d) typed write failure beside the control | (a) `:248`; (b) `:250`, diagnostics builder (`MainPageRuntime.swift:44-53`, `:642-652`); (c) advisory `:443-445`, log `:121-126`; (d) failure switch `:430-440`, reducer failure `AppStore.swift:147-153` | (a)+(c) `MainPageViewTests.swift:797-842`; (b) `MainPageRuntimeTests.swift:780-795`; (c) one-log launch `:635-689`; (d) `MainPageViewTests.swift:928-956` + `MainPageRuntimeTests.swift:720-741` | PASS |
| **R-010** — reset removes the field (absent), restores right Option, takes effect at next rebuild; UI action asserted | `resetDictationShortcut` (`MainPageRuntime.swift:188-193`); `AppConfig.save(dictationShortcut: nil)`; UI action (`EchoWindowController.swift:341-346`) | raw file lacks `dictation_shortcut`, state default, monitor 2 right Option (`MainPageRuntimeTests.swift:635-657`); reset action `MainPageViewTests.swift:919-922`; AppConfig 19/0 | PASS |
| **R-011** — preserve readiness/permissions/HUD/history/insertion/login/lifecycle/tabs; only the disclosed deltas | source diff is confined to the runtime/state/setup/view/HUD/History; `SetupReadiness` blocker construction unchanged; HUD/History neutral; login/insertion/Services untouched | full suite 384/0; integration 21/0; AppStoreFlow 25/0; no unrelated product change | PASS |
| **C-001** — no new pasteboard site; guard byte-identical; forbidden tokens only in the guard; token-free Command flag | guard status empty, sha `3be0d7d…` = `HEAD` = pin; token grep only the guard; no added `NSPasteboard` line in `Sources`; Command is encoded through `NSEvent.ModifierFlags` rawValue | PasteboardInvariant 8/0; gate rows 20, 24, 25, 26 | PASS |
| **C-002** — no new `do`/`catch` | G5.2 tracked + untracked scan empty; the new controller code has no `try`/`catch` (the only added `try?` is the test log read) | gate row 22 | PASS |
| **C-003** — offline tests | capture source, key/flags state, clock, monitor factory and config are injected; the new tests use `CaptureSourceFixture`, `MainPageMonitorFixture`, a temp config and the run-owned log sink; no committed test installs a real local/global monitor | tests 384/0; scratch real-monitor runs were reviewer-only, outside the worktree | PASS |
| **C-004** — minimal diff, no new dependency/target/module | 15 files, 821 insertions/33 deletions; `Package.swift` untouched; only `+import CoreGraphics` (system framework) | gate rows 31, 32; path allowlist | PASS |
| **C-005 / R-012** — docs/devlogs | correctly absent in M2 (M3 owns README/SETUP/AGENTS/devlogs) | no docs beyond the orchestrator-owned G7 evidence | NOT IN M2 SCOPE |

---

## Test-integrity check

- **No test file deleted or renamed:** `git diff --diff-filter=D --name-only` is empty; all five changed test files keep
  their names and suites.
- **No test method deleted:** method counts `HEAD → now`: MainPageRuntimeTests 20→26, MainPageViewTests 20→24,
  MainPageStateTests 20→23, AppConfigTests 19→19, MainPageIntegrationTests 21→21, AppStoreFlowTests 25→25,
  PasteboardInvariantTests 8→8. Baseline 336 + 48 new = **384** discovered and executed.
- **Only three removed assertion lines in the entire diff:** `AppStoreFlowTests.swift:65` and the HUD hint
  `MainPageViewTests.swift:566` are the two §11.1 ledger entries; the History empty assertion
  (`MainPageViewTests.swift:687-689`) is the strengthening replacement reported by the builder (exact neutral copy
  instead of "not empty"). No other existing expectation was changed; `MainPageIntegrationTests` changes are the two
  dependency-seam additions only.
- **No weakening/skipping:** no added `XCTSkip`/`XCTExpectFailure`, no `.disabled`, no throw-only stubs; the only
  `XCTSkip` in the suite is the pre-existing screen-availability guard at `MainPageViewTests.swift:32`, not executed
  (0 skipped in the full run).
- **Guard integrity:** `Tests/EchoTests/PasteboardInvariantTests.swift` is byte-identical to `HEAD` and to the pinned
  sha; its 8 methods pass.
- **New tests are behavioural:** the capture gate test drives the real runtime and fixture monitor and fails under a
  scratch gate-removal mutation (5 assertions); the save/defer test observes monitor instances, bindings, stop counts
  and raw file contents; the no-op test observes the monitor count and the reducer flag; the log-count test reads the
  run-owned log sink and compares deltas; the view tests assert rendered controls/copy and callback sequences. The
  reducer test's `needsControllerReconfiguration` assertions are the SR4-W01/T-007 contract seam, not an
  implementation mirror.

---

## Defect search notes

- **Capture/monitor lifecycle (new):** the while-active gate is correct (M2-001), but completion releases it before
  the save/rebuild and the fresh monitor's poll then sees the still-held captured chord (M2R2-001). This is the only
  blocker found.
- **Release paths:** complete, cancel/toggle, Escape, reset, window close and failed source start all reach the single
  `setShortcutCaptureActive(false)` funnel; the callback is guarded for idempotence. Deinit does not call the callback,
  but the controller is app-lifetime and the window delegate is set, so the latch is theoretical (M2R2-002).
- **Pre-capture-session exception:** `hotkeyUp` admits a release only when `sessionInFlight` is already true; it cannot
  create a session and it clears both flags in the release Task, so it prevents a stranded `sessionInFlight`. No
  dedicated test exists (NIT).
- **No-op save:** the reducer compares the effective binding and skips the rebuild flag; the runtime test confirms no
  monitor restart. The saved/config projection is consistent (`activeDictationShortcut` is computed from
  `setup.saved`), and the reconcile path also reads that projection, so a hand-edited binding cannot leave the UI
  advertising a binding the next monitor will not run (M2-003).
- **Lossless shortcut save (SR4-W01):** `observeShortcutSaved` only assigns `saved`; the reducer test confirms the
  Gemini Connected receipt, revisions, draft and dirty-draft survival, and the failure arm leaves the old binding and
  no rebuild.
- **Logging:** one `dictation_shortcut_unreadable source=config` in `start` after the load observations (once per
  launch by the `didStart` guard); one reserved line only on a successful save. The unreadable/load path cannot emit
  the reserved line by inspection; the hand-edited no-log sub-case is unasserted (M2R2-003).
- **Copy surfaces:** no stale dynamic hold-key string remains; the only `right option` literals left in
  `DictationController.swift` are `onStatus` log strings wired to `EchoLogger`, not the UI, and R-011/§4.1 keeps that
  file untouched. The static `EchoWindowController` placeholders are rendered over before the window is shown.
- **Diagnostics:** the pure builder names the binding in PASS/WARN, backend and TIP; `liveDiagnostics` supplies the
  on-disk effective binding, not a hard-coded default.
- **Rebuild storms:** one flag, cleared by `.dictationControllerChanged`; the live test observes exactly one new
  monitor; a no-op save observes none.
- **State desync:** `savedDictationShortcut` is computed; `setup.saved` is updated by exactly one new seam; a failed
  save leaves the file, `setup.saved` and the monitor unchanged.
- **Scope creep:** none; the only non-code change is the orchestrator-owned G7 evidence record, which is in the G5.3
  allowlist and is not an implementation commit.

---

## Scope check

- **In scope and present:** `MainPageRuntime` (`saveDictationShortcut` seam, `set`/`reset`, capture gate,
  active-binding monitor build, unreadable log, reserved log, diagnostics), `AppStore` (event/arm/rebuild predicate),
  `AppState` (failure, saved/active, dynamic status/readiness/runtime text), `SetupState` (lossless seam,
  binding-aware guidance/init), `EchoWindowController` (card, capture state machine, gate funnel, injected seams,
  dynamic copy/labels, reserved/unreadable/failure details), `AppDelegate` (three wires), HUD/History neutral copy,
  targeted tests.
- **Correctly absent (M3):** README/SETUP/AGENTS/devlogs, final G8 composition/live checks, release/install actions.
- **No unrelated change:** no `Package.swift`, no dependency/target, no pasteboard site, no `.hai` delta, no deleted
  or renamed test, no new `do`/`catch`, no M3 artifact. `git diff --check` is clean.

---

## Residual dispositions

| Residual | Category | Disposition / owner |
|---|---|---|
| **M2R2-001** — capture completion for a new key-combination/bare-key binding starts a session from the still-held chord | **CODE_BLOCKER** | **Return to builder before M2 acceptance.** Keep the gate/suppression until the captured keys release (or ignore the fresh monitor's first satisfied sample), add a composition regression test, re-run gates. |
| **M2-001** — while-capture monitor overlap | WARN (round 1) | **CLOSED for the literal criterion** (gate + behavioural test + scratch mutation); not sufficient for the milestone because of M2R2-001. |
| **M2-006** — pre-held `fn` depends on `CGEventSource.keyState(63)` | NIT | Accepted, code unchanged, live-only. Owner: human/live verification; `MV-007` must run before the feature is called live-verified. Fallback fix if it fails is to seed/merge `.function` from `flagsState` (M1R2-001 correction), no spec change. |
| **M1R2-001** — single-owner monitor / poll `keyState` authority | WARN carried from M1 | Accepted by M1 as the recommended option; M2 does not alter the monitor. `MV-001`/`MV-003`/`MV-007` remain the live gate. |
| **M2R2-002** — deinit without window close latches the gate | NIT | Accepted as unreachable with the retained app-lifetime controller and `windowWillClose`; document/optionally harden during M3. |
| **M2R2-003** — hand-edited reserved no-log unasserted | NIT | Optional assertion; code is correct by inspection. |
| **M2R2-004** — AppDelegate capture-gate wire not end-to-end asserted | NIT | Optional integration coverage; the two halves are tested. |
| **M2-007** — G7 documented form | NIT (round 1) | **CLOSED**; the documented full-hash/boundary form is accurate and green at this boundary. |
| **M2-002/M2-003/M2-004/M2-005** | NITs (round 1) | **CLOSED** as tabulated above; M2R2-003 is the one remaining optional sub-assertion. |

---

## Evidence supporting the verdict

- **Gates:** `worktree.py verify` exit 0 with `"source_changes": []`; validator exact; authority sha `9c427a0c…`
  (1365 lines); spec sha `4c3a790c…` (942 lines); build 0; targeted suites 19/9/8/6/6/26/24/23/8/21/25 all 0
  failures; discovery 384; full suite **384/0, 0 skipped**; guard sha `3be0d7d…`; token grep only the guard; G5.1–G5.5
  green; no new `NSPasteboard` line; no deleted test/file; no added skip; G7 full-hash green; no untracked; no `.hai`
  delta; `Package.swift` untouched; diff check clean.
- **M2-001:** the gate is present on both monitor callbacks, funnelled from every reachable exit path, wired in
  `AppDelegate`, and the new test fails if the gate is removed (scratch mutation, 5 assertion failures). The
  pre-capture-session `hotkeyUp` exception is sound in code (cannot start a session; clears the in-flight flags), with
  no dedicated test.
- **M2-002…M2-005:** deinit contract documented; hand-edited valid binding reaches the rebuild flag without touching
  `hasSameConnectionSettings`; reserved/unreadable log counts, hotkey-status binding and History neutral copy are
  asserted behaviourally; a no-op save skips the monitor restart and the assertions prove it.
- **M2R2-001 (blocker):** code order (`EchoWindowController.swift:378-380` releases the gate before the save), the
  rebuild with the new binding (`MainPageRuntime.swift:176-186`, `:310-350`), the fresh monitor's 35 ms poll
  (`HotkeyMonitor.swift:21`, `:250-271`), and the fresh tracker's `.down` (`DictationShortcut.swift:273-279`) combine
  to a real session. Two reviewer-only scratch tests (outside the worktree) confirmed the mechanism and the runtime
  composition: a fresh monitor fires `.down` for a held chord, and a runtime rebuild while the chord is "held"
  increases `audio.startCount`; a separate scratch run proved the round-1 gate test is mutation-sensitive. The release
  lag (4 polls ≈ 140 ms; 24 in poll-only) can push the session past the 0.15 s minimum hold, so this can reach the
  transcription/provider path, not just a HUD flash.

**Verdict: FAIL — one `CODE_BLOCKER` (M2R2-001). No `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED`; all static,
build and test gates are green.**
