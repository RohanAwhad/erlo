VERDICT: FAIL

# INT-020 M2 — independent build review (round 3)

Milestone **M2 — runtime, state, setup-page consumers**. Reviewed code content: the 17-path M2 delta from the M1
boundary `1ef5e01d190fdec6ebe185430fa76cd95498bad8` (base `9a268e5442a35285aad2f26ac46689427d019633`, branch
`hai/INT-020-dictation-shortcut`, worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`), which was
**uncommitted (17 modified, 0 untracked)** when this review's gates ran. At 2026-11-05 01:52:30, while this review was
still in progress, an orchestrator commit **`31b74bafe0b7c42769f267fd84fbe31f4d0d8eda`** landed the same 17-path
content plus `docs/evidence/INT-020/m2/m2-review-r1..r3.md`; the committed `m2-review-r3.md` is a **stale 249-line
PASS copy of this review's first draft** (sha `2ee3868d…`), not this final report. Code content is unchanged
(`git diff 1ef5e01..31b74ba` = the reviewed 17 paths, 1048 insertions), but the commit must **not** be accepted as the
M2 boundary and the stale evidence must be replaced (M2R3-005 below). At 01:56 the tree was still moving:
`Tests/EchoTests/MainPageIntegrationTests.swift` became uncommitted-modified with new "M3 reviewer-facing
integration" UC-002/UC-004 tests, followed by `README.md`, `docs/SETUP.md` and `AGENTS.md` (M3/R-012 documentation work).
This inspection is therefore a snapshot of the 17-path content; the later test/doc-only writes do not change product
code and do not close M2R3-001.

`M2R2-001` (new binding → rebuild) **is closed** (§1). But round 3 leaves one `CODE_BLOCKER` in the same harm class:
re-recording the **already-saved** key-combination/bare-key binding performs **no rebuild**, so the one-shot
suppression is never consumed, the capture gate has already been released, and with the documented poll backend the
**installed** monitor's next 35 ms poll admits the still-held chord (`.down`) and starts a real dictation session.
This is the M1 carry-forward case "recording the current binding could start a live session"
(`docs/evidence/INT-020/m1/m1-review-r2.md:115-119`) and is exactly the unchanged-binding determinism case this
review was asked to check. Reproduced in a reviewer-only scratch test (§4); product gates themselves all pass.

All gate output was produced by this review from the worktree. Raw logs:
`logs/hai-build-loop/INT-020/m2-review-r3-tests/` (`filtered-suites.log`, `full-test.log`, `discovery.txt`).
Reviewer-only experiments used a copy at `/tmp/int020-r3-scratch` (logs:
`/tmp/int020-r3-scratch/logs/hai-build-loop/INT-020/scratch-tests/`); the worktree was not modified.

Contract pins re-verified independently:

- `docs/dictation-shortcut-spec.md` sha256
  `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`, 942 lines.
- `.hai/state.yaml` sha256
  `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`, 1365 lines; validator summary exactly
  `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`.
- Pasteboard guard `Tests/EchoTests/PasteboardInvariantTests.swift` sha256
  `3be0d7ddd38673f5a284c8e8ba0be6f18a39bad99ae8afdd78619b60be95248a` = `HEAD` = the pinned literal.

---

## Findings

### M2R3-001 — CODE_BLOCKER — completing a capture of the **already-saved key-combination/bare-key binding** (no rebuild) releases the gate with the chord held; the installed poll-only monitor's next sample emits `.down` and starts a real dictation session

- **Spec/authority:** R-004 (`docs/dictation-shortcut-spec.md:321`, capture consumes keystrokes and completion
  persists), `ASM-003` (`:695`, "pre-held keys are visible to the poll"; the base monitor fires for a key held at
  start), `SD-005` (`:708`, the poll must keep working without Input Monitoring; poll-only degraded behaviour is
  documented), R-009(b)/poll-only status (`:519`), `SD-008` (`:711`), the M1 carry-forward "when M2 wires the capture
  card it must suspend/ignore monitoring during capture (otherwise recording the **current binding** could start a
  live session)" (`docs/evidence/INT-020/m1/m1-review-r2.md:115-119`), and the round-2 correction's first option
  "keep the capture gate (or an equivalent one-shot 'suppress the next begin') in force until the captured gesture's
  keys are released" (`logs/hai-build-loop/INT-020/m2-review-r2.md:76-80`).
- **Code path (verified):**
  1. For a key-combination/bare-key capture the reducer returns `.captured` on the non-modifier keyDown; the
     controller releases the gate **before** the save (`EchoWindowController.swift:378-380` → `:391-397`,
     `:403-407`; wire `AppDelegate.swift:68-70`). The captured key is still physically held.
  2. `setDictationShortcut` saves and arms `suppressNextMonitorBegin` (`MainPageRuntime.swift:182-186`); the reducer
     observes the same binding, so `previousBinding == config.dictationShortcut.effective` and it does **not** set
     `needsControllerReconfiguration` (`AppStore.swift:154-161`).
  3. `reconcileController()` returns at `MainPageRuntime.swift:324` (`monitor != nil`, `!needsReplacement`,
     `eligible`). **No monitor is built**, so `takeSuppressNextMonitorBegin()` (`:360`, `:379-383`) is never called and
     the suppression is never applied to the installed monitor.
  4. The poll backend keeps running (`HotkeyMonitor.swift:136-137`, `:262-282`) and reconstructs current key state
     every 35 ms (`ASM-003`). The installed monitor's tracker is still `isPressed == false` (the chord began after the
     last poll; the capture completion is synchronous with the keyDown, and with no event tap the tap/global monitor
     never saw the begin — `NSEvent` global monitors do not observe the app's own events). The next poll therefore
     yields `beginSatisfied == true`, `endSatisfied == false`, the tracker emits `.down` (`DictationShortcut.swift:289-293`),
     and `hotkeyDown()` passes its guards because the gate is already off (`MainPageRuntime.swift:261`) and no session
     is in flight — a real controller session starts.
  5. On release the poll-only tracker needs 24 samples (~840 ms, `ASM-003`/`SD-005`), which exceeds the 0.15 s
     minimum hold, so the gesture can reach transcription with microphone/HUD active.
- **Reproduction (reviewer-only scratch copy of the worktree, not committed):** scratch method
  `MainPageRuntimeTests.testM2R3UnchangedCaptureCompletionPollOnlyStartsNoSession`
  (`/tmp/int020-r3-scratch/Tests/EchoTests/MainPageRuntimeTests.swift:870`) pre-saves `⌘⇧D`, starts the real runtime
  (installed fixture monitor runs the production `ShortcutPressTracker`), does
  `setCaptureActive(true) → setCaptureActive(false) → setDictationShortcut(⌘⇧D)` (same binding; monitor count stays 1),
  then feeds one poll sample `beginSatisfied: true, endSatisfied: false`:
  `XCTAssertNil(recording)` fails with a `.recording` update, `hotkeyDownCount == 1`, audio `startCount == 1`
  (log `/tmp/int020-r3-scratch/logs/hai-build-loop/INT-020/scratch-tests/unchanged-case.log:14-19`).
  The mirror-image test on a *changed* binding passes because the rebuild is seeded suppressed (builder test
  `MainPageRuntimeTests.swift:829-868`).
- **Backend caveat:** with an active event tap the tap sees the own-app keyDown before the capture completes, so the
  installed tracker is already pressed and no second `.down` occurs. But poll-only is a supported, documented state
  (R-009b, `SD-005` "must keep working without Input Monitoring", diagnostics WARN), and even a tap-availability race
  leaves the same hole. The runtime fix should not depend on which backend happens to be active.
- **Impact:** a shortcut-configuration gesture (re-recording the currently active key-combination/bare-key) starts a
  real dictation session — microphone, HUD, `hotkeyDownObserved`, and a possible transcription/provider call — the
  exact harm class M2-001/M2R2-001 were required to remove. Modifier-only captures complete on the final release and
  are unaffected.
- **Correction (within M2, no spec/authority change required):** force exactly one monitor rebuild on a **successful
  capture-completion save even when the effective binding is unchanged**, so the already-proven
  `suppressInitialBegin` gate covers the installed monitor; keep the R-006 `sessionInFlight`/busy deferral and only
  arm/rebuild from `setDictationShortcut` (reset stays non-arming). This is aligned with `SD-007`'s literal wording
  ("the reducer sets `needsControllerReconfiguration = true` on a successful shortcut save"); the M2-005 "unchanged
  binding never restarts the monitor" optimization is a builder NIT, not a spec requirement, and must yield to this
  safety requirement. Update `testSavedShortcutIsUsedForTheNextMonitorBuild`'s unchanged-save monitor-count
  expectation, and add the scratch composition test above (held poll sample after an unchanged capture completion →
  no recording/audio/controller/hotkeyDown, and the installed monitor replaced/suppressed). Alternative if the
  rebuild is to be avoided: add a runtime-level "ignore the installed monitor's satisfied begin until an observed
  release" latch; the rebuild option reuses the tested gate and is smaller.

### M2R3-002 — NIT — the one-shot suppression can outlive the capture gesture when a successful save does not rebuild

- **Ref:** R-006/R-004, `SD-007` (`docs/dictation-shortcut-spec.md:323`, `:710`); code `MainPageRuntime.swift:186`,
  `:324`, `:360`, `:379-383`; reducer `AppStore.swift:154-161`.
- **Observation:** for an unchanged binding `suppressNextMonitorBegin` stays armed until a later, unrelated build
  (provider save, permission/start-monitoring effect), which is then seeded suppressed. Its first poll normally
  disarms harmlessly (`begin=false`, `end=true`); in a narrow race a genuine press inside the first ≤35 ms window is
  ignored. No session/microphone/HUD can start from the capture gesture.
- **Impact:** worst case one dropped press, self-recovering; no gate impact. Likely moot if M2R3-001 is fixed by
  always rebuilding on a capture save (the rebuild consumes the flag immediately).
- **Correction (optional):** arm only when a rebuild will follow, or clear the flag on shutdown. Not required for M2.

### M2R3-003 — NIT — the live `makeMonitor` pass-through is a one-line wire with no composition assertion

- **Ref:** `SD-007`; code `MainPageRuntime.swift:571-574` versus the factory contract `:69`; tested halves
  `MainPageRuntimeTests.swift:800-825` and `:870-884`.
- **Observation:** the live closure forwards `suppressInitialBegin`, but `GlobalShortcutMonitor.init` defaults the
  parameter to `false` (`HotkeyMonitor.swift:56`), so dropping the live argument would compile without a failing test;
  all fixtures inject their own factory. Same class of coverage seam as accepted M2R2-004; both halves are
  behavioural and inspection confirms the wire.
- **Impact:** none today. **Correction (optional):** cover the live factory in the M3 integration fixture, or remove
  the `false` default after acceptance so omission cannot compile.

### M2R3-004 — NIT — spec G2's parenthetical method counts are historical

- **Ref:** G2 (`docs/dictation-shortcut-spec.md:857-863`) lists `T-008: 6`; the suite now has 9 methods
  (`DictationShortcutTests.swift:416`, `:441`, `:451` added). G2's operative rule — `Executed <n>` with `n` equal to
  the suite's method count — is met (9 executed / 9 methods, 0 failures); G3's `≥25` is met by 29.
- **Impact:** documentation-only staleness; no authority change. **Correction:** record current counts in M3/final
  evidence; no spec amendment needed for the M2R2-001 regression tests.

### M2R3-005 — WARN — an implementation commit and a stale PASS review copy appeared mid-review

- **Observation:** while this review was running, HEAD moved from `1ef5e01…` (clean 17-path uncommitted M2 delta) to
  `31b74bafe0b7c42769f267fd84fbe31f4d0d8eda` (`feat: wire the user-selectable dictation shortcut into the app`,
  2026-11-05 01:52:30). The commit contains the reviewed 17-path delta **plus**
  `docs/evidence/INT-020/m2/m2-review-r1.md`, `m2-review-r2.md`, and `m2-review-r3.md`; the committed r3 file is the
  **249-line first draft** of this report (VERDICT: PASS, sha `2ee3868d…`), copied before this review found
  M2R3-001. It is not this report (VERDICT: FAIL, gitignored under `logs/`).
- **Impact:** the tree content is unchanged and the gates above remain valid for it, but (a) the documented G7 form
  ("no implementation commit was made during the milestone", `docs/evidence/INT-020/m1/g7-pin-deviation.md:26-40`)
  is no longer true for this boundary, (b) the committed evidence asserts PASS and the now-false claim that
  unchanged captures cannot start a session, and (c) a reviewer cannot prove no further writes occurred after its
  last gate. This is a process/evidence defect, not a builder code defect.
- **Later drift (01:56):** `Tests/EchoTests/MainPageIntegrationTests.swift` is modified again (new uncommitted
  "M3 reviewer-facing integration" UC-002/UC-004 tests, +196 lines); this is test-only, outside the reviewed 17-path
  diff, and does not fix M2R3-001. Do not re-run this review's gates against a moving tree.
- **Correction:** do not treat `31b74ba` as the accepted M2 boundary. After M2R3-001 is fixed and re-reviewed, the
  orchestrator should replace `docs/evidence/INT-020/m2/m2-review-r3.md` with the final FAIL/PASS report, and either
  amend/squash the milestone commit at the authorized boundary or record the commit as the orchestrator's own
  boundary action with the corrected evidence; re-run the G7 check at the new boundary.

---

## 1. M2R2-001 closure proof (new-binding rebuild path) — CLOSED

**Exact path, capture completion → rebuild:**

1. The reducer returns `.captured` on the non-modifier keyDown; the controller calls `cancelShortcutCapture()` **before**
   `onShortcutCaptured?` (`EchoWindowController.swift:378-380`); the funnel releases the gate (`:391-397`, `:403-407`);
   `AppDelegate.swift:68-70` wires to `runtime.setDictationShortcut`.
2. `setDictationShortcut` saves (`MainPageRuntime.swift:182`) and **on success only** arms the one-shot (`:186`); a
   failed save never arms/rebuilds (`:183-190`).
3. The reducer observes the saved config losslessly (`AppStore.swift:155`) and sets `needsControllerReconfiguration`
   when the effective binding changed (`:154`, `:159-161`).
4. `reconcileController()` stops the old monitor synchronously (`:332`; `HotkeyMonitor.swift:145-171` removes
   tap/global monitor/timer) and, after `await retiring?.shutdown()` (`:343`), builds the only monitor at `:358-362`
   with the effective binding (`:359`) and `takeSuppressNextMonitorBegin()` (`:360`, consumed once at `:379-383`).
5. `GlobalShortcutMonitor.init` seeds the tracker (`HotkeyMonitor.swift:61`, `:66`); `start()` calls `stop()` first
   (`:88-89`) and `stop()` re-seeds from the immutable build flag (`:168`) — **the flag cannot be dropped**.
6. The gate (`DictationShortcut.swift:281-287`) returns `.none` for every sample while armed and disarms only on the
   first `!begin && end` sample (which also returns `.none`). Therefore the fresh monitor produces no `.down`, no
   `.up`, and hence no `hotkeyDown()`/session/audio/HUD/transcription before the captured keys release.

**Why disarm cannot precede release for a captured key-combination:** `endReleased` for `.key` bindings is
`!keysDown.contains(keyCode)` (`DictationShortcut.swift:222-229`) and the captured key is still held; `beginSatisfied`
requires the exact modifier set (`:211-219`), so a transient flag mismatch gives `begin=false/end=false` and stays
armed. Modifier-only captures complete on the final release, so nothing is held at rebuild. `hotkeyDown` has the
runtime capture gate (`MainPageRuntime.swift:261`) and `isReplacingController` guards (`:261`, `:289`, `:319`) as
extra belts.

**Determinism cases:**

| Case | Path | Result |
|---|---|---|
| Idle immediate rebuild | `reconcileController` guard `:323` false → stop `:332` → build after `await` `:343-362` | flag consumed by this build; fresh monitor suppresses (builder test `MainPageRuntimeTests.swift:800-825`) |
| R-006-deferred rebuild | `:323` returns while `sessionInFlight`/busy; release path `:307` (down path `:280`) re-reconciles | flag survives deferral and is consumed by the deferred build; test asserts `suppressInitialBegin == true` (`:733`) |
| Interleaved unrelated rebuild | `isReplacingController` guard `:319` returns; the in-flight retirement closure is the only build site (`:358`) and reads the one-shot at build time (`:360`) after its only `await` (`:343`) | pending capture save is consumed by that in-flight build (binding re-read at `:359`); if the build already finished, the guard is false and the normal path applies |
| Failed `start()` | one-shot consumed at `:360`, then `:366-373` stops/discards the monitor | no callbacks/session; production `start()` cannot return false (poll always installed, `HotkeyMonitor.swift:136-137`) |
| **Unchanged-binding save (no rebuild)** | reducer leaves the flag unset (`AppStore.swift:159-161`); `reconcileController` returns at `:324`; **no build consumes the one-shot** | **FAILS — M2R3-001**: the installed poll-only monitor admits the held chord after the gate release and starts a session |

**Independent reproduction of the closed new-binding path:** reviewer scratch test (outside the worktree) drives the
real `GlobalShortcutMonitor` with injected held ⌘⇧D state and `suppressInitialBegin: true` through `start()`: held
0.30 s (≈8 polls) → 0 down/0 up and still armed; release 0.20 s → disarmed, 0/0; next press → 1 down; release → 1 up.
Deleting the gate or the `stop()` re-seed makes it fire 1 down on the held chord — the round-2 repro is removed at the
real backend boundary for the rebuilt-monitor path.

---

## 2. Gate execution table

All commands from the worktree root. Test runs used
`ECHO_TEST_ROOT=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut/logs/hai-build-loop/INT-020/m2-review-r3-tests`.

| # | Command | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `python3 …/worktree.py verify --worktree-root <worktree>` **at `1ef5e01…`** | 0 | identity matches; `"source_changes": []`; source-root snapshot `.hai/state.yaml` `d9edfe8f…`, `spec.md` `f0a9c357…` (documented source-root snapshot; the execution tree's authority is `9c427a0c…`, spec `4c3a790c…`) | exit 0, no drift | YES |
| 2 | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | 0 | exact `valid: 16 intents, … 1 open questions` | exact summary | YES |
| 3 | `shasum -a 256 .hai/state.yaml`; `wc -l` | 0 | `9c427a0c…`; 1365 | authority pin | YES |
| 4 | `shasum -a 256 docs/dictation-shortcut-spec.md`; `wc -l` | 0 | `4c3a790c…`; 942 | spec pin | YES |
| 5 | `git status --porcelain` (at gate time) | 0 | 17 modified; no untracked; no `.hai`, no `dist` — now clean at `31b74ba` (M2R3-005) | M2 scope | YES (content) |
| 6 | `swift build` | 0 | `Build complete!` | exit 0 | YES |
| 7 | `swift test --filter 'EchoTests.ShortcutMatcherTests'` | 0 | `Executed 9 tests, 0 failures` | 9/0 | YES |
| 8 | `swift test --filter 'EchoTests.ShortcutCaptureReducerTests'` | 0 | `Executed 8 tests, 0 failures` | 8/0 | YES |
| 9 | `swift test --filter 'EchoTests.ShortcutReservedClassifierTests'` | 0 | `Executed 6 tests, 0 failures` | 6/0 | YES |
| 10 | `swift test --filter 'EchoTests.ShortcutPressTrackerTests'` | 0 | `Executed 9 tests, 0 failures` | 9/0 (6 + 3 suppression) | YES |
| 11 | `swift test --filter 'EchoTests.AppConfigTests'` | 0 | `Executed 19 tests, 0 failures` | 19/0 | YES |
| 12 | `swift test --filter 'EchoTests.MainPageRuntimeTests'` | 0 | `Executed 29 tests, 0 failures` | 29/0 | YES |
| 13 | `swift test --filter 'EchoTests.MainPageViewTests'` | 0 | `Executed 24 tests, 0 failures` | 24/0 | YES |
| 14 | `swift test --filter 'EchoTests.MainPageStateTests'` | 0 | `Executed 23 tests, 0 failures` | 23/0 | YES |
| 15 | `swift test --filter 'EchoTests.PasteboardInvariantTests'` | 0 | `Executed 8 tests, 0 failures` | 8/0, guard untouched | YES |
| 16 | `swift test --filter 'EchoTests.MainPageIntegrationTests'` | 0 | `Executed 21 tests, 0 failures` | 21/0 | YES |
| 17 | `swift test --filter 'EchoTests.AppStoreFlowTests'` | 0 | `Executed 25 tests, 0 failures` | 25/0 | YES |
| 18 | `swift test list \| grep -c 'EchoTests\.'` | 0 | **390** | 390 | YES |
| 19 | `swift test` | 0 | `Executed 390 tests, with 0 failures (0 unexpected)`; 0 skipped; `FULL_EXIT:0` | 390/0/0 | YES |
| 20 | family-B `grep -rn 'maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString' Sources Tests` | 0 | 8 hits, all in `PasteboardInvariantTests.swift` (`:134-139`, `:923`, `:926`) | only the guard | YES |
| 21 | G7 documented form at gate time: `git log --oneline 1ef5e01..HEAD` empty && `! -e dist` | 0 | empty; no `dist` (`docs/evidence/INT-020/m1/g7-pin-deviation.md:26-40`); **after the mid-review commit `31b74ba`, an implementation commit now exists after the boundary → G7 fails for this boundary (M2R3-005)** | no commits/artifact | YES at gate time / NO after drift |
| 22 | G5.1 `.hai` tripwire | 0 | empty | authorized delta only | YES |
| 23 | G5.2 C-002 tracked + untracked `do`/`catch` scan | 0 | empty | no new `do`/`catch` | YES |
| 24 | G5.3 path allowlist | 0 | all 17 paths admitted; no unmatched | intent files/evidence only | YES |
| 25 | G5.4 guard status + sha vs `HEAD` + pinned literal | 0 | status empty; `3be0d7d…` = `HEAD` = pin | C-001 | YES |
| 26 | G5.5 `NSPasteboard` in the six intent files | 0 | no hits | C-001 | YES |
| 27 | added `NSPasteboard` lines in the diff | 1 (no matches) | none | no new pasteboard site | YES |
| 28 | `git diff --diff-filter=D --name-only` | 0 | empty | no deleted file | YES |
| 29 | untracked-file scan (`git ls-files --others --exclude-standard`) | 0 | empty (incl. `Sources`/`Tests` C-002 scan) | no untracked files | YES |
| 30 | added `XCTSkip`/`XCTExpectFailure` | 1 (no matches) | none | no weakening | YES |
| 31 | removed lines in `Tests/` audit (`git diff -U0 Tests`) | 0 | 10 removed: `AppStoreFlowTests:65` copy case fix; 7 fixture/signature lines (`MainPageIntegrationTests` ×4 across two fixtures, `MainPageRuntimeTests` ×3); HUD hint `MainPageViewTests:566` spec-mandated neutral copy; History empty `:689` strengthened to exact copy | no deleted/weakened assertion | YES |
| 32 | `git diff --check` | 0 | clean | clean | YES |
| 33 | `git status --porcelain -- Package.swift Package.resolved` | 0 | empty | no dependency/target change | YES |
| 34 | makeMonitor site audit (`grep -rn 'makeMonitor:'`) | 0 | contract + live + 3 fixtures all carry the new `Bool` (project compiles) | all sites updated | YES |
| 35 | no real monitor `start()` in tests | 0 | only `MainPageRuntimeTests.swift:872`/`:879` construct `GlobalShortcutMonitor`; both call `stop()` only; no test uses `MainPageDependencies.live`/`liveDiagnostics` | no real monitor start | YES |
| R1 | **reviewer scratch**: unchanged-binding capture completion + held poll sample (`/tmp/int020-r3-scratch`) | **1** | recording started, `hotkeyDownCount 1`, audio `startCount 1` | no session | **NO — M2R3-001** |
| 36 | workspace drift observed after gate 19: `git log -1 --format='%H %ad %s'`; `git status --porcelain` | 0 | HEAD moved to `31b74ba` (`feat: wire …`, 01:52:30) with 17 code paths + 3 `docs/evidence/INT-020/m2/` reviews; committed r3 = stale 249-line PASS copy (sha `2ee3868d…`) vs this report (FAIL); then at 01:56 `Tests/EchoTests/MainPageIntegrationTests.swift` became modified with new uncommitted M3-style tests | review-complete immutable tree, no concurrent writes | **NO — M2R3-005** |

The product gates are green; the failure is the omitted scenario in the approved flow, reproduced independently.

---

## 3. No-regression check

- **Tracker default `false` preserves every existing call site:** `ShortcutPressTracker(suppressInitialBegin:)`
  defaults `false` (`DictationShortcut.swift:276-278`); the gate is a pure prefix and the original press/release body
  from `:289` is unchanged (R-003 extra-modifier rule, 4-poll threshold, 6× fallback intact). The six pre-existing
  tracker tests still pass in the 9-test suite.
- **Monitor event/poll/backend/single-owner/debounce unchanged:** the diff adds only the stored flag, a defaulted init
  parameter, the test-only `isSuppressingInitialBegin` accessor, and the re-seed argument in `stop()`
  (`HotkeyMonitor.swift:29`, `:56`, `:61`, `:66`, `:69-72`, `:168`). `start()` backends, `handleNSEvent` single-owner
  rule, `handle` re-enable, `sampleState` 35 ms sampling and `evaluate` are untouched.
- **Capture gate/reset/failure paths intact:** `setCaptureActive`/`hotkeyDown`/`hotkeyUp` are unchanged from round 2;
  `resetDictationShortcut` does **not** arm suppression (`MainPageRuntime.swift:195-200`); a failed save neither arms
  nor rebuilds (`:183-190`; test `MainPageRuntimeTests.swift:740-758`); the reducer's one-rebuild-on-change rule is
  unchanged for provider saves (`AppStore.swift:140-145`).
- **Scope:** no new `try`/`catch` (G5.2), no pasteboard token/API change (G5.4/5.5 + family-B), no dependency/target
  change, no deletion, no README/SETUP/AGENTS/devlogs/`.hai`/spec change, no M3 scope. The only doc delta is the
  accepted M1 G7-form note (`docs/evidence/INT-020/m1/g7-pin-deviation.md`).
- **Full suite:** 390 executed, 0 failures, 0 skipped on the unmodified worktree.

---

## 4. Test-integrity check (behavioural + mutation reasoning)

**Added:** 6 methods — three tracker tests (`DictationShortcutTests.swift:416`, `:441`, `:451`) and three runtime
composition tests (`MainPageRuntimeTests.swift:800` capture-completion build, `:829` held-chord-after-build, `:870`
real-monitor seed/re-seed). No `XCTSkip`; no deleted test method; the 10 removed lines audited above are
copy/signature/strengthening changes.

**Sensitivity of the builder's three claims (scratch copy, worktree untouched):**

| Mutation | Expected | Observed |
|---|---|---|
| **A:** delete the tracker suppression gate (`DictationShortcut.swift:281-287`) | tracker + composition tests fail | `ShortcutPressTrackerTests`: 9 executed, **8 failures**; `testSuppressedBuild…`: recording started, 1 audio start, 1 controller, `hotkeyDownCount 1` (`MainPageRuntimeTests.swift:846-849`); independent real-monitor scratch test fires 1 down on the held chord |
| **B:** remove `suppressNextMonitorBegin = true` (`MainPageRuntime.swift:186`) | capture-completion/deferred/held tests fail | `testCaptureCompletionBuilds…` fails at `:816`; `testShortcutSaveDuringLiveSession…` fails at `:733`; `testSuppressedBuild…` fails at `:838`, `:846-849` |
| **C:** make `stop()` re-seed `ShortcutPressTracker()` (`HotkeyMonitor.swift:168`) | seed test fails | `testMonitorSeedsAndKeeps…` fails at `:877` ("survives a tracker reset"); independent real-monitor test fails at `start()` seed and on the held chord |
| **Restore** | all green | tracker 9/0; seed test 0 failures |

**Missing scenario (the blocker):** none of the 29 runtime tests drives a poll sample into the **installed**
monitor after an **unchanged** capture completion. The new one-shot is only consumed at `makeMonitor`
(`MainPageRuntime.swift:360`), and the M2-005 no-rebuild assertion actively pins the unsafe path
(`MainPageRuntimeTests.swift:656-674`, monitor count stays 3 on an unchanged save). My scratch addition at
`/tmp/int020-r3-scratch/Tests/EchoTests/MainPageRuntimeTests.swift:870` fails with a `.recording` update,
`hotkeyDownCount == 1`, audio `startCount == 1`
(`/tmp/int020-r3-scratch/logs/hai-build-loop/INT-020/scratch-tests/unchanged-case.log:14-19`). It uses the production
`ShortcutPressTracker` through the fixture monitor (`MainPageRuntimeTests.swift:1055-1085`), i.e. the exact poll
decision path; the 35 ms timer only controls when that call happens, and a user holds the captured key far longer
than one interval.

**No real monitor start in product tests:** only `MainPageRuntimeTests.swift:872`/`:879` construct
`GlobalShortcutMonitor`; both call `stop()` only, and no test uses `MainPageDependencies.live`/`liveDiagnostics`.
Reviewer scratch tests did start real monitors outside the worktree for the independent proof.

---

## 5. Residual dispositions

| ID | Category | Disposition |
|---|---|---|
| **M2R3-001** | **CODE_BLOCKER** | **OPEN — return to builder.** Fix per §Finding (force the capture-completion rebuild/one-shot onto the installed monitor for unchanged bindings, or an equivalent release-armed latch), update the M2-005 expectation, add the composition test. |
| **M2R2-001** | CODE_BLOCKER (round 2) | **CLOSED for its literal new-binding/rebuild scope** — gate + seeding + one-shot proven; real-monitor repro no longer fires; mutations A/B/C fail the tests. The adjacent unchanged-binding path is M2R3-001. |
| **M2R2-002** | NIT (deinit latch) | **Accepted/unchanged** — `EchoWindowController.deinit` documents why `stop()` cannot be called and that the source owns teardown (`:449-451`, `:453-459`); the runtime gate is released on window close and the delegate retains the controller, so unreachable. Carry as documentation-only into M3. |
| **M2R2-003** | NIT (hand-edited reserved no-log sub-case) | **CLOSED in round 3** — `MainPageRuntimeTests.swift:690-706` pre-writes a hand-edited reserved config, asserts the advisory is derived and `dictation_shortcut_reserved` log count is unchanged; the 29-test suite passes. |
| **M2R2-004** | NIT (AppDelegate wire coverage) | **Accepted** — still no direct delegate composition test, but both halves are behavioural and the wire is one line; optional M3 integration extension. |
| **M2R3-002** | NIT (stale one-shot on unchanged save) | **Accepted for M2** — see finding; likely removed by the M2R3-001 fix; otherwise optional one-line hardening in M3. |
| **M2R3-003** | NIT (live factory pass-through coverage) | **Accepted for M2** — inspection confirms `MainPageRuntime.swift:571-574`; optional M3 composition coverage or removing the `false` default after acceptance. |
| **M2R3-004** | NIT (G2 count parenthetical) | **Accepted for M2** — operative gate met (executed == method count); record current counts in M3/final evidence; no spec amendment required. |
| **M2R3-005** | **WARN** (process/evidence drift) | **OPEN — orchestrator action.** `31b74ba` is not an acceptable M2 boundary (implementation commit inside the milestone, G7 form broken) and `docs/evidence/INT-020/m2/m2-review-r3.md` is the stale PASS draft; replace it with the corrected report after M2R3-001 is fixed and re-review, then re-run G7 at the authorized boundary. |
| M2R2-002/M2R2-004/M2-006 live-only premises | carried | Unchanged from round 2; not M2 gate inputs. |

---

## Evidence supporting the verdict

- HEAD/status at gate time: `1ef5e01d…`, 17 modified, 0 untracked, state `9c427a0c…`/1365, spec `4c3a790c…`/942,
  guard `3be0d7d…`. After the review's gates: HEAD `31b74ba` (same 17-path content) with a stale 249-line PASS
  `docs/evidence/INT-020/m2/m2-review-r3.md` sha `2ee3868d…` (M2R3-005; this report is `logs/…/m2-review-r3.md`, FAIL).
- Build `Build complete!`; suite counts **9/8/6/9/19/29/24/23/8/21/25**, each 0 failures; discovery **390**; full suite
  **390 executed, 0 failures, 0 skipped** (`logs/hai-build-loop/INT-020/m2-review-r3-tests/`).
- M2R2-001 new-binding trace: `EchoWindowController.swift:378-407`, `AppDelegate.swift:68-70`,
  `MainPageRuntime.swift:179-193`, `AppStore.swift:147-161`, `MainPageRuntime.swift:318-383`, `HotkeyMonitor.swift:54-89`,
  `:145-171`, `:283-301`, `DictationShortcut.swift:211-229`, `:266-292`.
- M2R3-001 evidence: unchanged save leaves the flag unconsumed (`AppStore.swift:159-161`,
  `MainPageRuntime.swift:324`), install monitor remains unsuppressed, poll emits `.down`
  (`DictationShortcut.swift:289-293`), runtime starts a session (`MainPageRuntime.swift:261-284`); scratch reproduction
  fails 3 assertions (`unchanged-case.log:14-19`).
- Mutation evidence: `/tmp/int020-r3-scratch/logs/hai-build-loop/INT-020/scratch-tests/mutation.log` (A: 8 tracker
  failures + runtime/real-monitor failures; B: 3 runtime tests; C: seed test; restored green).
- Independent real-monitor scratch test source: `/tmp/int020-r3-scratch/Tests/EchoTests/M2R3ScratchRealMonitorTests.swift`.

**Verdict: FAIL.** M2R2-001's rebuild path is genuinely closed, but the unchanged-binding capture completion still
lets a shortcut-configuration gesture start a real dictation session on the documented poll backend; that is the same
harm class and blocks M2 acceptance until fixed and covered by a behavioural test. The mid-review commit `31b74ba`
and its stale PASS evidence must also be corrected before any boundary acceptance (M2R3-005).
