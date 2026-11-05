VERDICT: PASS_WITH_WARN

# INT-020 M2 — independent build review (round 1)

Milestone **M2 — runtime, state and setup-page consumers**. Reviewed tree: HEAD
`1ef5e01d190fdec6ebe185430fa76cd95498bad8` (the accepted M1 boundary; `git log --oneline 1ef5e01..HEAD`
is empty), base `9a268e5442a35285aad2f26ac46689427d019633`, branch `hai/INT-020-dictation-shortcut`,
worktree `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`.
M2's work is uncommitted: 13 modified paths, no untracked files (`git status --porcelain` below).

Contract pins re-verified independently:

- `docs/dictation-shortcut-spec.md` sha256
  `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`, 942 lines.
- `.hai/state.yaml` sha256
  `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`, 1365 lines; validator summary exactly
  `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`.
- Pasteboard guard `Tests/EchoTests/PasteboardInvariantTests.swift` sha256
  `3be0d7ddd38673f5a284c8e8ba0be6f18a39bad99ae8afdd78619b60be95248a` = `HEAD` = the pinned literal.

No builder report artifact exists under `logs/hai-build-loop/INT-020/` or `docs/evidence/INT-020/` in this
worktree. The review therefore reads the tree, tests and raw gate logs directly; the builder claims
quoted in the packet are assessed against code and assertions, not against a report.

---

## Findings

### M2-001 — WARN — the capture control does not suspend/ignore the installed monitor: re-recording the active binding starts a real dictation session during capture

- **Spec/authority:** R-004 (`docs/dictation-shortcut-spec.md:321`, capture consumption and capture
  mechanics), R-006 (`:323`, a saved binding takes effect at the next rebuild and never interrupts a live
  session), §5.4 (`:469`), `SD-008` (`:711`); recorded M1 carry-forward in
  `docs/evidence/INT-020/m1/m1-review-r2.md:115-119` ("capture must suspend/ignore monitoring … M2 +
  MV-002"); `spec-approved.json` M2 scope. This is a WARN, not a `CODE_BLOCKER`, because R-004's literal
  "captured keystrokes … shall not reach Echo's editable text fields" **is** met: `LocalKeyCaptureSource`
  returns `nil` from its local monitor (`Sources/superwhisper/HotkeyMonitor.swift:306-346`). The spec does
  not define a monitor-suspend seam, and capture mechanics are explicitly agent-owned (`SD-008`).
- **Evidence / exact reproduction path:** `EchoWindowController.beginShortcutCapture()`
  (`Sources/superwhisper/UI/EchoWindowController.swift:345-365`) installs the injected capture source and
  only manipulates UI state; it never tells `MainPageRuntime` that capture is active. The runtime's
  `GlobalShortcutMonitor` is already installed (`Sources/superwhisper/MainPageRuntime.swift:299-340`, built
  with `self.state.activeDictationShortcut` at `:339`). That monitor's listen-only session tap is
  `.cgSessionEventTap` / `.listenOnly` over `flagsChanged|keyDown|keyUp`
  (`Sources/superwhisper/HotkeyMonitor.swift:77-130`), and its 35 ms poll samples the bound key and nine
  modifier key codes (`:262-272`). Local-monitor consumption happens after the tap has already seen the
  event. Therefore, while the card is recording, pressing/releasing the **currently installed** binding:
  1. is consumed from the setup window's editable fields (R-004 satisfied), but
  2. reaches `GlobalShortcutMonitor.evaluate()` → `onKeyDown` → `MainPageRuntime.hotkeyDown()`
     (`MainPageRuntime.swift:244-269`), which sets `sessionInFlight = true` and calls
     `DictationController.handleKeyDown()` (`DictationController.swift:357-373`);
  3. on release `hotkeyUp()` ends the session through `handleKeyUp()`; a hold long enough to pass the
     short-hold threshold transcribes (and may insert after a transcript). A quick tap produces at least
     the HUD/short-hold path.
  The already-saved binding is the trigger; capturing a *different* combination does not trigger it
  because `beginSatisfied` is exact. The most likely path is the common one: click Record, then
  press/release right Option to keep/re-record the default (or re-record any current binding).
- **Does any existing test catch it?** No. `MainPageViewTests` injects `CaptureSourceFixture` and never
  installs a runtime/monitor (`Tests/EchoTests/MainPageViewTests.swift:854-907`); `MainPageRuntimeTests`
  uses fake `MainPageMonitorFixture`s and never drives the capture card
  (`MainPageRuntimeTests.swift:659-685`); `MainPageIntegrationTests` wires the real delegate but no test
  clicks Record (`MainPageIntegrationTests.swift:938-965`, `:1379-1402`). `MV-002` is NOT RUN.
- **Impact:** unexpected microphone session/HUD/status activity while the user is only configuring the
  binding; if the binding is held long enough, a transcription may be attempted, and an insertion target
  in the setup window is possible. It also exercises the R-006 deferral with an accidental session, so
  the new binding is applied only after the release, not at save time.
- **Correction:** add an explicit capture-active gate, e.g. `MainPageRuntime.setCaptureActive(_:)` that
  either suppresses `hotkeyDown()` while capture is active or stops/rebuilds the monitor around capture;
  call it from `beginShortcutCapture`/`cancelShortcutCapture` (and the completion path), and add one
  composition test that a bound combination delivered while capture is recording starts no controller.
  If deliberately deferred, this must be closed before M3/final PASS and before `MV-002` is marked run;
  otherwise capture is not live-safe. This does not need a spec change: it is an agent-owned detail under
  `SD-008` and R-004's capture mechanics.

### M2-002 — NIT — deinit does not call `stop()`; it relies on the production source's deinit

- **Spec/authority:** §5.4 (`docs/dictation-shortcut-spec.md:469`) and `SD-008` (`:711`) require
  `captureSource.stop()` on teardown/deinit; `ShortcutCaptureSource` (`:643-646`) promises only a
  `stop()` seam, not deinit cleanup.
- **Evidence:** `Sources/superwhisper/UI/EchoWindowController.swift:439-443` sets `captureSource = nil`;
  the comment explains that `LocalKeyCaptureSource.deinit` removes its monitor
  (`HotkeyMonitor.swift:326-330`). Completion/cancel/reset/window-close all call `stop()`
  (`EchoWindowController.swift:386-392`, `:435-437`; test `MainPageViewTests.swift:854-907`), so
  production is safe. The deviation is only the deinit contract: a future/custom `ShortcutCaptureSource`
  that depends on `stop()` would leak its local monitor when the controller is deallocated without a
  window close.
- **Impact:** no observable product leak today (the only production source self-cleans); a contract and
  future-implementation hazard.
- **Correction:** call a main-actor teardown hook from deinit (or add a documented `teardown()`/deinit
  guarantee to the protocol), or amend the spec comment to state the source owns its deinit cleanup.

### M2-003 — NIT — a valid hand-edited shortcut read by a mid-launch refresh can make the UI advertise a binding the installed monitor is not running

- **Spec/authority:** R-006 (`docs/dictation-shortcut-spec.md:323`), `SD-013` (`:716` notes the lag only
  for R-006 deferral), R-009(c) (`:326`, hand-edited unusable values) — hand-edited **valid** values are
  not assigned a rebuild trigger.
- **Evidence:** `MainPageRuntime.observeSavedSettings()` (`:222-240`) → `.savedSettingsObserved`
  (`AppStore.swift:161-166`) sets `needsControllerReconfiguration` only when
  `!old.hasSameConnectionSettings(as: config)`; the shortcut is deliberately outside that comparison
  (`ProviderConnection.swift:222-230`). A subsequent `refresh()` calls `reconcileController()`
  (`MainPageRuntime.swift:207-219`), which sees `monitor != nil`, `needsReplacement == false`, `eligible`
  and returns (`:299-308`). The card, subtitle, ready guidance, idle line and hotkey status immediately
  use the new `state.activeDictationShortcut` (`AppState.swift:121-154`,
  `EchoWindowController.swift:214-250`), while the monitor keeps the old binding until some other rebuild
  (save, permission change, relaunch).
- **Impact:** bounded to a manual `config.json` edit followed by a mid-launch refresh; not the normal
  save path, and R-006 only promises "at the next monitor rebuild". No test covers this. It is the one
  residual "projection advertises a binding the monitor is not running" path outside the spec-sanctioned
  R-006 deferral.
- **Correction:** in `.savedSettingsObserved`, also set `needsControllerReconfiguration` when
  `old.dictationShortcut != config.dictationShortcut` (one predicate), or record it as a manual-only
  limitation and add it to `MV-004`/`MV-006`; do not change `hasSameConnectionSettings` (it is shared with
  provider/test logic).

### M2-004 — NIT — the R-008/R-009(c) log-count requirements and two copy surfaces have no assertion

- **Spec/authority:** R-008 (`docs/dictation-shortcut-spec.md:325`, exactly one reserved log on
  capture/save; hand-edited reserved warns with no log), R-009(c) (`:326`, exactly one unreadable log per
  launch), R-007 (`:324`, hotkey status append; HUD/History neutral copy).
- **Evidence:** the log sites are correct by inspection — `MainPageRuntime.setDictationShortcut`
  (`:175-185`) logs `dictation_shortcut_reserved shortcut=… name=…` only on `.success`, and
  `MainPageRuntime.start` (`:121-125`) logs `dictation_shortcut_unreadable source=config` once after
  `observeSavedSettings`; reset logs neither. But no test asserts either line count or the hand-edited
  no-log case. `testShortcutSaveDuringLiveSessionDefersRebuildUntilRelease` uses an unreserved
  `⌃⌥S`, and no runtime test loads an `.unreadable` config. The History empty-state string
  (`HistoryPageView.swift:12`) and the hotkey active-status append
  (`EchoWindowController.swift:250`) are also asserted nowhere; only the `.hotkey` blocker
  (`:248`) is tested.
- **Impact:** the two log-count requirements and two low-risk copy paths could regress without a gate.
  Code is correct now; this is a test-coverage gap, not a product defect.
- **Correction:** add one runtime test with an injected log sink (or a source audit if a sink is
  unavailable) for the reserved and unreadable single-line counts, and fold the two copy assertions into
  the existing T-006 methods; keep them behavioral, not implementation mirrors.

### M2-005 — NIT — a no-op shortcut save still forces a monitor restart

- **Spec/authority:** R-006 (`docs/dictation-shortcut-spec.md:323`), `SD-007` (`:710`).
- **Evidence:** the success arm sets `needsControllerReconfiguration = true` unconditionally
  (`AppStore.swift:147-161`), even when `state.setup.saved?.dictationShortcut` already equals the saved
  value (e.g., Reset when already default, or re-saving the same binding). `reconcileController`
  (`MainPageRuntime.swift:299-340`) then stops the monitor and retires/rebuilds the controller. This is
  one rebuild, not a storm (`.dictationControllerChanged` clears the flag at `:180-183`; the runtime test
  observes exactly one extra monitor), but it is unnecessary and briefly widens the event gap.
- **Impact:** small UX/latency cost only; no correctness violation (a rebuild is always allowed).
- **Correction:** compare the old/new `DictationShortcutSetting` before setting the flag, or leave as an
  accepted simplicity trade-off.

### M2-006 — NIT — the M1-005 seed is closed for key-state-visible modifiers, but a pre-held `fn` still depends on the unverified `CGEventSource.keyState(63)` premise

- **Spec/authority:** M1-005 (`docs/evidence/INT-020/m1/m1-review-r2.md:96`), R-002/DEC-080
  (`docs/dictation-shortcut-spec.md:319`), `ASM-001`/`ASM-003` (`:693-695`), carried `M1R2-001`
  (`m1-review-r2.md:42-72`), `SD-005` (`:708`).
- **Evidence:** `EchoWindowController.beginShortcutCapture` seeds `heldModifierKeys`, `activeModifiers`
  and `downModifierKeys` from `heldModifierState()` (`:345-365`), and
  `liveHeldModifierState()` (`:445-452`) derives modifier **keys** from `CGEventSource.keyState` for all
  nine codes including `fn` 63. For the eight physical modifiers this is reliable and the T-006 pre-held
  case asserts the fix (`MainPageViewTests.swift:880-888`). If `keyState(63)` is false for a held `fn`, a
  capture started while `fn` was already held does not seed `downModifierKeys` for it; a subsequent
  `flagsChanged` release is treated as an unrecognized pending event (the reducer's
  `wasDown || flagHeld` guard at `DictationShortcut.swift:363-381`), so that pre-held-`fn` release is not
  captured. The normal flow (start capture, then hold `fn`) is unaffected. This is the same unverified
  premise as `M1R2-001`, not a new regression.
- **Impact:** one edge of M1-005 remains live-only/unverified; no offline proof is possible under C-003.
- **Correction:** when the flag is present but the key state is not sampled, seed `downModifierKeys` from
  the `.function` flag (or merge flags into the seed), and cover `fn` in `MV-007`; otherwise record the
  residual with `M1R2-001`.

### M2-007 — NIT — the packet's G7 command form and the recorded deviation pin do not match the current boundary (orchestrator-owned, not a builder defect)

- **Spec/authority:** G7 (`docs/dictation-shortcut-spec.md:930-937`), documented deviation
  `docs/evidence/INT-020/m1/g7-pin-deviation.md:28-32`.
- **Evidence:** the packet's exact command `test "$(git rev-parse HEAD)" = 1ef5e01` exits **1** because
  `git rev-parse HEAD` returns the full 40-character hash
  `1ef5e01d190fdec6ebe185430fa76cd95498bad8`; the corrected form
  `test "$(git rev-parse HEAD)" = 1ef5e01d190fdec6ebe185430fa76cd95498bad8 && test -z "$(git log --oneline 1ef5e01..HEAD)" && test ! -e dist`
  exits **0**. The written deviation record still pins `4a1eb422…`, one boundary behind the accepted M1
  commit `1ef5e01…`; the task packet pins `1ef5e01`. The G7 intent (no implementation commit during M2,
  no `dist`) is satisfied.
- **Impact:** a mechanical gate result is red only because of the short-hash form; a later reviewer could
  mis-report G7. No product impact.
- **Correction:** evaluate G7 with the full hash (or `git rev-parse --short HEAD`) and update the
  deviation record at the M2 acceptance boundary. This is orchestrator-owned, not a code change.

---

## Carried-disposition closure table

| Carried disposition | Status in M2 | Evidence / residual |
|---|---|---|
| **SR4-W01** — shortcut-save success arm must not lose the Gemini receipt/authContext or an unsaved draft | **CLOSED** | `ProviderSetupState.observeShortcutSaved` (`SetupState.swift:112-118`) only assigns `saved`; the success arm (`AppStore.swift:147-161`) does not touch `draft`, `configRevision`, `authRevision`, `authContext` or `connection`; `T-007` (`MainPageStateTests.swift:515-562`) asserts connected receipt, revisions, draft and dirty-draft preservation. See the invariant proof below. |
| **SR4-N01** — the two VoiceOver labels become dynamic | **CLOSED** | `EchoWindowController.render` calls `identify(subtitleLabel, …, "\(shortcutLabel) dictation guidance")` (`:214-216`) and the same for `ready-hint` (`:217-219`); `T-006` asserts default/custom labels (`MainPageViewTests.swift:795-825`). |
| **SR4-N04** — Reset UI action asserted | **CLOSED** | `shortcutResetPressed` (`EchoWindowController.swift:338-343`) invokes `onShortcutReset`; `T-006` asserts `resets == 1` (`MainPageViewTests.swift:904-905`). `T-005` also asserts the reset writes absence and rebuilds (`MainPageRuntimeTests.swift:635-657`). |
| **SR4-N07** — capture `start()` false stays out of recording and surfaces a typed failure | **CLOSED** | `beginShortcutCapture` (`:345-355`) calls `source.stop()`, sets `captureFailure = .sourceUnavailable`, never sets `isRecordingShortcut`; `T-006` asserts title stays Record, detail text and stop count (`MainPageViewTests.swift:909-931`). |
| **M1-003** — `HotkeyDiagnostics` inert; wire `liveDiagnostics` and add T-012 | **CLOSED** | `MainPageRuntime.swift:631-643` computes `binding = AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption` and appends `HotkeyDiagnostics.text(binding:backend:hasEventDrivenBackend:)`; `T-012` (`MainPageRuntimeTests.swift:707-720`) asserts default/custom, PASS/WARN, backend and TIP. |
| **M1-005** — capture start must seed held modifier keys/flags | **CLOSED for key-state-visible modifiers; PARTIAL for pre-held `fn`** | Seed at `EchoWindowController.swift:356-360`; `T-006` pre-held right Option case (`MainPageViewTests.swift:880-888`) passes. `fn` shares `M1R2-001`'s unverified `CGEventSource.keyState(63)` premise (M2-006); no offline proof possible. |
| **Capture/monitor overlap** — recorded M1 carry-forward: capture must suspend/ignore monitoring so a captured binding cannot start a dictation session | **OPEN — accepted residual WARN** | M2-001. Not a `CODE_BLOCKER`: R-004's literal editable-text-field clause is met by the local monitor, and the spec has no monitor-suspend seam; capture mechanics are agent-owned `SD-008`. Disposition: close before M3/final PASS and before `MV-002` is marked run; add a composition test. |
| **M1R2-001** — single-owner monitor trade-off; poll's `keyState` authority for `fn` | **CARRIED, unchanged by M2** | M1 accepted this as the recommended option (`m1-review-r2.md:42-72`, `:236-245`); M2 does not alter the monitor. `MV-001`/`MV-003`/`MV-007` remain the verification gate; `M2-006` adds the capture-seed instance of the same premise. |
| SR4-N02 / N03 / N05 / N06 (M1/no-new-work dispositions) | No M2 action required | C-001 token grep clean (`M2-007` is G7 only); counts are exact (no G2/G4 deviation); `AppConfig` init default remains. |
| M1-002 / documented G7 deviation | Carried (orchestrator-owned) | The intent is green at `1ef5e01`; the written record still names `4a1eb42` (M2-007). |

### SR4-W01 invariant analysis (adequacy and honesty)

`.connected` is installed only by `ProviderSetupState.completeTest` when `!isDirty` and the request
revisions still match (`SetupState.swift:127-140`). After that:
`edit()` invalidates the connection whenever the edited draft differs in a connection setting
(`:72-79`, `hasSameConnectionSettings` ignores `dictationShortcut`, `ProviderConnection.swift:222-230`);
`observeSaved` only invalidates when the saved connection settings differ (`:81-99`); `savedSettings`
rewrites the draft and invalidates (`:101-110`); `observeShortcutSaved` only assigns `saved` (`:112-118`).
A dirty draft therefore cannot coexist with `.connected` through the public state transitions (dirty from
a connection-setting edit implies invalidation; dirty from `saved == nil` implies no receipt). The test
asserts the two reachable halves: (1) a clean shortcut save leaves the `.connected` receipt, revisions and
draft intact; (2) a dirty shortcut save leaves the unsaved draft and dirty flag intact (with the connection
already `.untested`). That is adequate and honest; asserting the literal simultaneous state would require
bypassing the invariant. The seam is the minimal lossless choice: `observeSaved` would compare connection
settings and can reset `authContext` when called with a nil context (`:94-98`); `savedSettings` would
overwrite the draft and invalidate (`:104-108`).

---

## Gate execution table

All commands run from the worktree root. Targeted and full runs used
`ECHO_TEST_ROOT=<worktree>/logs/hai-build-loop/INT-020/m2-review-r1-tests`; raw logs are in that directory
(`01-swift-build.log` … `14-full-test.log`, `13-discovery-count.txt`).

`python3 …/worktree.py verify --worktree-root <worktree>` exited **0** and printed:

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

The JSON hashes the **source checkout**; the execution-tree authority is `9c427a0c…` (below), as documented
in the M1 r2 review (`m1-review-r2.md:152-155`) and the spec (`:159-186`). Both are expected; neither is a
builder defect.

`git status --porcelain` (13 modified, no untracked, no `.hai`, no docs, no `dist`):

```
 M Sources/superwhisper/AppDelegate.swift
 M Sources/superwhisper/AppState.swift
 M Sources/superwhisper/AppStore.swift
 M Sources/superwhisper/MainPageRuntime.swift
 M Sources/superwhisper/SetupState.swift
 M Sources/superwhisper/UI/EchoWindowController.swift
 M Sources/superwhisper/UI/HistoryPageView.swift
 M Sources/superwhisper/UI/RecordingHudController.swift
 M Tests/EchoTests/AppStoreFlowTests.swift
 M Tests/EchoTests/MainPageIntegrationTests.swift
 M Tests/EchoTests/MainPageRuntimeTests.swift
 M Tests/EchoTests/MainPageStateTests.swift
 M Tests/EchoTests/MainPageViewTests.swift
```

| # | Command | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `worktree.py verify --worktree-root <worktree>` | 0 | identity fields match; `"source_changes": []`; source-input snapshots `d9edfe8f…` (as documented) | exit 0, no source changes | YES |
| 2 | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | 0 | `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions` | exact string | YES |
| 3 | `shasum -a 256 .hai/state.yaml`; `wc -l` | 0 | `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`; 1365 | authority pin | YES |
| 4 | `shasum -a 256 docs/dictation-shortcut-spec.md`; `wc -l` | 0 | `4c3a790c…`; 942 | contract pin | YES |
| 5 | `swift build` | 0 | `Build complete! (0.18s)`; no warnings/errors | exit 0 | YES |
| 6 | `swift test --filter 'EchoTests.AppConfigTests'` | 0 | `Executed 19 tests, with 0 failures` | 19/0 | YES |
| 7 | `swift test --filter 'EchoTests.ShortcutMatcherTests'` | 0 | `Executed 9 tests, with 0 failures` | 9/0 | YES |
| 8 | `swift test --filter 'EchoTests.ShortcutCaptureReducerTests'` | 0 | `Executed 8 tests, with 0 failures` | 8/0 | YES |
| 9 | `swift test --filter 'EchoTests.ShortcutReservedClassifierTests'` | 0 | `Executed 6 tests, with 0 failures` | 6/0 | YES |
| 10 | `swift test --filter 'EchoTests.ShortcutPressTrackerTests'` | 0 | `Executed 6 tests, with 0 failures` | 6/0 | YES |
| 11 | `swift test --filter 'EchoTests.MainPageRuntimeTests'` | 0 | `Executed 25 tests, with 0 failures` | 25/0 | YES |
| 12 | `swift test --filter 'EchoTests.MainPageViewTests'` | 0 | `Executed 24 tests, with 0 failures` | 24/0 | YES |
| 13 | `swift test --filter 'EchoTests.MainPageStateTests'` | 0 | `Executed 23 tests, with 0 failures` | 23/0 | YES |
| 14 | `swift test --filter 'EchoTests.PasteboardInvariantTests'` | 0 | `Executed 8 tests, with 0 failures` | 8/0, unmodified | YES |
| 15 | `swift test --filter 'EchoTests.MainPageIntegrationTests'` | 0 | `Executed 21 tests, with 0 failures` | 21/0 | YES |
| 16 | `swift test --filter 'EchoTests.AppStoreFlowTests'` (extra) | 0 | `Executed 25 tests, with 0 failures` | 25/0 | YES |
| 17 | `swift test list \| grep -c 'EchoTests\.'` | 0 | **383** | 383 | YES |
| 18 | `swift test` | 0 | `Executed 383 tests, with 0 failures (0 unexpected)`; discovery 383 = executed 383; no `skipped` | 383/0 | YES |
| 19 | `grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests` | 0 | 8 hits, all in `Tests/EchoTests/PasteboardInvariantTests.swift` (`:134-139`, `:923`, `:926`) | only the guard | YES |
| 20 | G5.1 `.hai` tripwire | 0 | empty (checkpoint committed at `1ef5e01`) | only authorized delta | YES |
| 21 | G5.2 tracked + untracked `do`/`catch` scan | 0 | no match | C-002 | YES |
| 22 | G5.3 path allowlist | 0 | all 13 paths admitted; no untracked | only intent files | YES |
| 23 | G5.4 guard status + sha vs HEAD + pinned literal | 0 | status empty; `3be0d7d…` = HEAD = pin | C-001 | YES |
| 24 | G5.5 `NSPasteboard` in the six intent files | 0 | no hits | C-001 | YES |
| 25 | `git diff`-added `NSPasteboard` lines in `Sources` | 1 (no matches) | none; pre-existing sites remain in `AppDelegate.swift:121` and `MainPageRuntime.swift:570` (covered by the preserved History Copy/Services behavior) | no new pasteboard site | YES |
| 26 | G7 full-hash documented form: `HEAD == 1ef5e01d… && git log 1ef5e01..HEAD empty && ! -e dist` | 0 | all three true | exit 0 | YES |
| 27 | Packet's literal G7: `test "$(git rev-parse HEAD)" = 1ef5e01` | **1** | `git rev-parse HEAD` is the full hash; short form compares unequal | exit 0 | **form only** — see M2-007 |
| 28 | Spec-literal G7 (`HEAD == 9a268e5…`, `git log 9a268e5..HEAD`) | 1 | HEAD `1ef5e01…`; two run-owned commits after base (spec approval `4a1eb42`, M1 `1ef5e01`); `dist` absent | documented deviation | **accepted** (M1-002 / M2-007) |
| 29 | `git diff --check` | 0 | clean | clean | YES |
| 30 | `git status --porcelain -- Package.swift Package.resolved` | 0 | empty | no dependency/target change | YES |
| 31 | `git diff -U0 -- Sources \| grep '^+import'` | 0 | only `+import CoreGraphics` (system framework; allowed) | no new dependency | YES |
| 32 | untracked-file count / C-002 untracked scan | 0 | 0 untracked files | none | YES |
| 33 | `git diff --diff-filter=D --name-only` | 0 | empty | no deleted test/product file | YES |
| 34 | `git diff -U0 -- Tests \| grep '^-'` | 0 | exactly two removed assertion lines (`AppStoreFlowTests:65`, HUD hint) | only mandated changes | YES |
| 35 | `git diff -U0 -- Tests \| grep -E '^\+.*(XCTSkip\|XCTExpectFailure)'` | 1 (no matches) | none added; pre-existing `XCTSkip` at `MainPageViewTests.swift:32` unchanged and not executed (0 skipped) | no weakening | YES |
| 36 | `git status --porcelain -- .hai`; `git log --oneline 1ef5e01..HEAD \| wc -l`; `test ! -e dist` | 0 | empty; 0; absent | G0a/G7 | YES |

**Gate notes.** (a) The packet's G7 short-hash mismatch is a command-form issue, not a tree state issue;
the full-hash form is green (M2-007). (b) The guard file's sha is unchanged and matches `HEAD`; the
PasteboardInvariant suite is 8/0. (c) `swift test` prints pre-existing simulated provider error lines
(e.g., `OpenAI API error (429)`); they are fixture responses, not live calls, and the suite is 383/0.
(d) `G6` (documentation) and `G8` (reviewer-owned end-to-end composition) are M3 gates; no M2 docs/devlogs
work was attempted, as required.

---

## Requirement-to-code mapping

| Requirement | Code evidence | Test evidence | Status |
|---|---|---|---|
| **R-006** — save takes effect at the next monitor rebuild; a live session stays on the old monitor; no session-in-flight interruption; rebuild at save time when idle | `MainPageRuntime.setDictationShortcut` (`:172-185`) saves, emits `.dictationShortcutChanged`, then calls `reconcileController`; `resetDictationShortcut` (`:187-191`) is identical; the reducer sets `needsControllerReconfiguration` (`AppStore.swift:147-161`); `reconcileController` computes `needsReplacement` (`:299-308`), defers on `sessionInFlight \|\| state.dictation.isBusy` before teardown (`:308`), and builds the new monitor from `state.activeDictationShortcut` (`:339`) after retirement; `.dictationControllerChanged` clears the flag (`AppStore.swift:180-183`) | `testShortcutSaveDuringLiveSessionDefersRebuildUntilRelease` (`MainPageRuntimeTests.swift:659-685`): monitor count 1 and `stopCount == 0` while live, file saved immediately, monitor count 2 after release; `testSavedShortcutIsUsedForTheNextMonitorBuild` (`:635-657`) and `testMonitorIsBuiltWithRightOptionByDefault` (`:622-633`) | PASS |
| **R-007** — setup page displays the effective binding; subtitle, ready guidance, idle status line, recording/short-hold dictation status, diagnostics TIP, hotkey status append and hotkey blocker all name it; HUD and History neutral; dynamic VoiceOver labels; default copy = base apart from the two case fixes | `AppState.savedDictationShortcut`/`activeDictationShortcut` (`:121-129`), `dictationStatus` (`:131-146`), `setupReadiness` (`:148-154`), `AppBehavior.runtimeText` (`:197-224`); `SetupReadiness.guidance` (`SetupState.swift:163-166`); `EchoWindowController` subtitle/ready (`:214-219`), hotkey status/blocker (`:245-250`), card value (`:401-408`), reserved/unreadable detail (`:410-432`); `RecordingHudController.swift:91` neutral; `HistoryPageView.swift:12` neutral; diagnostics TIP via `HotkeyDiagnostics` (`MainPageRuntime.swift:43-55`, `:631-643`) | `testShortcutCardShowsDefaultAndSavedBinding` (`MainPageViewTests.swift:795-835`), `testReservedWarningRendersBesideControl` (`:837-852`), `testReadyGuidanceAndDictationStatusNameBoundShortcut` (`MainPageStateTests.swift:453-477`), `testDefaultCopyMatchesBaseExceptDocumentedCaseFix` (`:479-513`), `testShortcutChangedReducer…` idle line (`:515-562`), HUD assertion (`MainPageViewTests.swift:566`); History empty copy not asserted (M2-004) | PASS |
| **R-008** — reserved advisory adjacent to the control, never blocking; exactly one `dictation_shortcut_reserved …` log on capture/save; hand-edited reserved warns with no log | `EchoWindowController.shortcutDetailText` returns `ShortcutReservedClassifier.warningText` when no failure/recording/unreadable state (`:410-431`); the card places the detail under Record/Reset (`:548-556`); `MainPageRuntime.setDictationShortcut` logs once on `.success` (`:175-185`); `ShortcutReservedClassifier` table/reservation (`DictationShortcut.swift:441-475`); no load-path reserved log | `testReservedWarningRendersBesideControl` (`MainPageViewTests.swift:837-852`); T-003 classifier suite 6/0; reserved log count untested (M2-004) | PASS (log code correct; assertion gap) |
| **R-009** — (a) monitor cannot start/stopped → `.hotkey` blocker + status naming binding; (b) `backendDescription` visible and diagnostics names binding; (c) unreadable → advisory beside control + exactly one `dictation_shortcut_unreadable source=config` log per launch; (d) failed write → typed failure beside control; none log-only | (a) `EchoWindowController.swift:248` "Hotkey unavailable for \(binding)"; (b) `:250` backend + binding; `MainPageRuntime.liveDiagnostics` binding supplier + `HotkeyDiagnostics` (`:631-643`); (c) advisory `:429-431`, log `MainPageRuntime.swift:121-125`, `DictationShortcutSetting.unreadable` (`AppState.swift:123-129`); (d) failure switch `:418-428`, state `AppState.swift:107`, reducer failure `AppStore.swift:147-153` | (a)+(c) `testShortcutCardShows…` (`MainPageViewTests.swift:827-835`); (b) `testDiagnosticsReportTheEffectiveShortcut` (`MainPageRuntimeTests.swift:707-720`); (c) log count untested; (d) `testShortcutSaveFailureRendersBesideControl` (`MainPageViewTests.swift:909-931`) + `testShortcutSaveFailureIsReportedAndKeepsTheOldBinding` (`MainPageRuntimeTests.swift:687-705`); unreadable log untested | PASS (log code correct; assertion gap) |
| **R-010** — reset removes the saved field (absent, not persisted right Option), restores right Option, takes effect at the next rebuild; UI action asserted | `AppConfig.save(dictationShortcut: nil)` omits the optional field (`Transcriber.swift:225-234`, `PersistedConfig` encode); runtime `resetDictationShortcut` (`MainPageRuntime.swift:187-191`); UI `shortcutResetPressed` (`EchoWindowController.swift:338-343`); rebuild via the shared reconcile path | `testSavedShortcutIsUsedForTheNextMonitorBuild` (`:635-657`) asserts raw file lacks `dictation_shortcut`, state `.default`, monitor count 2 and last binding right Option; `testCapture…` asserts the reset action (`MainPageViewTests.swift:904-905`); `testShortcutResetOmitsField` (AppConfig 19/0) | PASS |
| **R-011** — preserve permissions/readiness ordering/HUD/history/insertion/login/lifecycle/tabs; only accepted deltas | Diff scope is 8 source files + 5 test files; `SetupReadiness` blocker construction unchanged (`SetupState.swift:169-181`); HUD hint neutral (`RecordingHudController.swift:91`); History empty neutral (`HistoryPageView.swift:12`); login/lifecycle/insertion/history/Services untouched; full suite 383/0; no docs/devlogs in M2 | Full `swift test` 383/0; integration 21/0; AppStoreFlow 25/0; `git diff` has no unrelated product change | PASS |
| **C-001** — no new pasteboard site; guard byte-pinned; family-B tokens forbidden; token-free Command flag | Guard status empty and sha `3be0d7d…` = HEAD; token grep only the guard; no added `NSPasteboard` line in `Sources`; Command flag is encoded through `NSEvent.ModifierFlags` rawValue (M1) | PasteboardInvariant 8/0; gate rows 19, 23, 24, 25 | PASS |
| **C-002** — no new `do`/`catch` | G5.2 tracked + untracked scan empty; new code uses no `do`/`catch` | Gate row 21 | PASS |
| **C-003** — offline tests | Capture source, key/flag state, clock, monitor factory injected; view tests use `CaptureSourceFixture`; runtime tests use `MainPageMonitorFixture` and temp config; no real local monitor/TCC/provider/pasteboard operation | Tests 383/0; no test installs a real monitor | PASS |
| **C-004** — minimal diff, no new dependency/target/module | 13 files, 646 insertions/26 deletions; `Package.swift` untouched; only `+import CoreGraphics` (system framework, allowed); no unrelated rename/reformat | `git diff --numstat`; gate rows 30-31; path allowlist | PASS |
| **C-005 / R-012** — docs/devlogs | Correctly absent in M2; M3 owns README/SETUP/AGENTS/devlogs | `git status` has no docs change; M3 gate | NOT IN M2 SCOPE |

---

## Test-integrity check

- **No test file deleted or renamed:** `git diff --diff-filter=D --name-only` is empty; all five changed test
  files keep their names and suites.
- **No test method deleted:** `func test` counts are `HEAD → now`: MainPageRuntimeTests 20 → 25,
  MainPageViewTests 20 → 24, MainPageStateTests 20 → 23, AppConfigTests 19 → 19,
  MainPageIntegrationTests 21 → 21, AppStoreFlowTests 25 → 25, PasteboardInvariantTests 8 → 8. The only
  removed assertion lines in the whole test diff are the two mandated expectation changes:
  `AppStoreFlowTests.swift:65` (`right option` → `right Option`) and `MainPageViewTests.swift:566`
  (`contains("right Option")` → `contains("Release to transcribe")`); both are exactly the §11.1 ledger
  entries.
- **No weakening/skipping:** no added `XCTSkip`/`XCTExpectFailure`; the only `XCTSkip` in the suite is the
  pre-existing screen-availability guard at `MainPageViewTests.swift:32`, not executed (0 skipped in the
  full run); no `.disabled`, no `throw`-only stubs, no empty test bodies.
- **Guard integrity:** `Tests/EchoTests/PasteboardInvariantTests.swift` is byte-identical to `HEAD` and to
  the pinned sha; its 8 methods run green.
- **New tests are behavioral:** T-005/T-006/T-007 use injected monitors/capture sources and assert
  user-observable state, file contents, callbacks and rendered copy. `testShortcutChangedReducer…` asserts
  the reducer seam fields (`needsControllerReconfiguration`, `configRevision`, `authRevision`) because
  that is the SR4-W01 contract and the spec's T-007 target; it is not a mirror of the whole reducer. No new
  source-text assertion was added (the one source audit is pre-existing).
- **Counts:** 336 baseline + 47 new = 383 discovered, 383 executed, 0 failures; targeted counts exactly
  match the spec (AppConfig 19, pure 9/8/6/6, runtime 25, view 24, state 23, pasteboard 8, integration 21).

---

## Defect search notes

- **Stale copy paths:** all user-facing hold-key strings derive from `state.activeDictationShortcut` or the
  live diagnostics binding: `EchoWindowController.swift:214-219`, `:245-250`, `:401-408`,
  `AppState.swift:131-154`, `:197-224`, `SetupState.swift:163-166`,
  `MainPageRuntime.swift:631-643`. The remaining `right option` literals in `DictationController.swift`
  (`:373`, `:383`, `:404`, `:451`) are `onStatus` strings wired only to
  `EchoLogger.log("dictation_status …")` (`MainPageRuntime.swift:554`), not the UI; leaving them is correct
  under R-011/§4.1 ("DictationController.swift stays untouched"). The static initial strings in
  `EchoWindowController` (`:54-59`, `:496`, `:561`) are default placeholders; the window is shown only after
  `runtime.start()` has rendered (`AppDelegate.swift:85-92`), so they are not an observable stale path.
  The `shortcutDetail` unreadable text says "right Option" because that is the effective binding.
- **Projection vs installed monitor:** the R-006 deferral intentionally lets the card and copy advertise
  the next-session binding (SD-013); the monitor stays old and is rebuilt at release (test). The remaining
  desync is the hand-edit/refresh edge in M2-003; the normal save path is consistent
  (`savedDictationShortcut` is computed from `setup.saved`, and both are updated by the success arm).
- **State desync:** `savedDictationShortcut` is computed; `setup.saved` is assigned by exactly one new seam;
  `observeShortcutSaved` does not touch the draft, revisions, authContext or connection; a failed save
  leaves `setup.saved` and the monitor untouched (`testShortcutSaveFailure…`). No draft mutation on a
  successful shortcut save (`testShortcutChanged…` asserts dirty-draft survival).
- **Capture state machine:** completion (`:373-375`), cancel (`:386-392`), reset (`:338-343`), window close
  (`:435-437`) and start failure (`:348-354`) all stop/clear; a double start is guarded by
  `!isRecordingShortcut` (`:345-346`); Escape returns `.cancelled` and resets the reducer draft; Caps Lock
  stays recording with the notice (`:379-382`); the pre-held seed is asserted for right Option. Residuals:
  deinit contract (M2-002) and the pre-held `fn` premise (M2-006); the monitor overlap is M2-001.
- **Reducer rebuild storms:** one flag, set once on a successful save and cleared by
  `.dictationControllerChanged` (`AppStore.swift:180-183`); the live test observes exactly one new monitor;
  no loop. No-op saves cause one unnecessary rebuild (M2-005), not a storm.
- **Log duplication:** one `dictation_shortcut_unreadable` call in `start` (once per launch; `didStart`
  guard) and one `dictation_shortcut_reserved` call per successful `setDictationShortcut`; reset and load
  paths do not log. Correct by inspection; not asserted (M2-004).
- **Implementation-shaped tests:** none beyond the deliberate reducer-seam assertions described above.
  T-006's `source.startCount/stopCount` and button titles are the external control contract; T-005's
  monitor fixture records the binding the production seam received, which is the observable R-006 fact.
- **Capture/monitor overlap category judgment:** recorded in M2-001. R-004's literal editable-text-field
  clause is satisfied by the consuming local monitor; the spec defines no monitor-suspend seam and marks
  capture mechanics agent-owned, so a spec change is not required. It remains a real interaction bug and
  the M1 carry-forward stays open; disposition: fix before M3/final PASS and before `MV-002` is marked run.

---

## Scope check

- **In scope and present:** `MainPageRuntime` (`saveDictationShortcut` seam, `set`/`reset`, active-binding
  monitor build, one-per-launch unreadable log, reserved log, `HotkeyDiagnostics` call), `AppStore`
  (`.dictationShortcutChanged` + reducer arm + `updateDerivedTexts` argument), `AppState`
  (`dictationShortcutFailure`, `saved`/`active`, dynamic `dictationStatus`, readiness, `runtimeText`),
  `SetupState` (`observeShortcutSaved`, binding-aware guidance/init), `EchoWindowController` (card,
  capture state machine, injected seams, dynamic copy, dynamic accessibility labels, conflicts),
  `AppDelegate` (two wires), HUD/History neutral copy, targeted tests.
- **Correctly absent (M3):** README/SETUP/AGENTS/devlogs, `MainPageIntegrationTests` beyond the two
  `saveDictationShortcut` fixture seams, full final composition/G8, any release/install action.
- **No unrelated change:** no `Package.swift`, no dependency/target, no pasteboard site, no `.hai` delta,
  no docs, no deleted/renamed test, no new `do`/`catch`, no M3 artifact.
- **No untracked files:** `git ls-files --others --exclude-standard` is empty; the G5.3 allowlist covers all
  13 modified paths. `git diff --check` is clean.

---

## Evidence supporting the verdict

- **Gates:** `worktree.py verify` exit 0 with `"source_changes": []`; validator summary exact; authority
  sha `9c427a0c…` (1365 lines); spec sha `4c3a790c…` (942 lines); build 0; targeted suites 19/9/8/6/6/25/24/23/8/21
  all 0 failures; discovery 383; full suite 383/0, 0 skipped; guard sha `3be0d7d…`; token grep only the
  guard; G5.1–G5.5 green; no new `NSPasteboard` line; no untracked; G7 full-hash green.
- **R-006:** the save→emit→reconcile path and the `sessionInFlight`/`isBusy` deferral are exercised by
  `testShortcutSaveDuringLiveSessionDefersRebuildUntilRelease` (monitor count and stop counts, immediate
  file save, rebuild only on release) and the reset/saved launch tests.
- **R-007/R-001 copy:** the five default strings match the base copy (subtitle, guidance, recording,
  short-hold; idle/TIP differ only by the documented `right Option` case), and all propagate a custom
  binding in the setup card, subtitle, ready guidance, idle line, dictation status, diagnostics TIP,
  hotkey status and hotkey blocker; HUD/History are neutral; the two VoiceOver labels are dynamic.
- **R-008/R-009:** the reserved warning, unreadable advisory, `.hotkey` blocker and typed write failure are
  rendered beside the relevant control (tests), and the reserved/unreadable log sites are single-call by
  inspection; the diagnostics builder is offline-tested with default/custom bindings.
- **R-010:** reset writes absence (raw-file assertion), restores right Option and rebuilds; the UI action
  is asserted.
- **SR4-W01:** the lossless seam and T-007 assertions are adequate and honest; the literal
  dirty-draft+connected-receipt state is unreachable by the documented invariant (proof above).
- **M1-003/M1-005:** diagnostics wiring and T-012 are present; the pre-held seed is present and tested for
  right Option, with the `fn` premise recorded as the same M1R2-001 risk.
- **Residuals:** M2-001 (capture/monitor overlap, WARN) must be closed before live verification; M2-002…
  M2-007 are NITs with explicit dispositions. No `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or
  `HAI_CHANGE_REQUESTED` was found.

**Verdict: PASS_WITH_WARN — M2 is accepted with the explicit residual dispositions above; proceed to M3
with M2-001 tracked as the one live-safety item.**
