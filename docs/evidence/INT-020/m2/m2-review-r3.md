VERDICT: PASS

# INT-020 M2 — independent build review (round 3)

Milestone **M2 — runtime, state, setup-page consumers**. Reviewed tree: HEAD
`1ef5e01d190fdec6ebe185430fa76cd95498bad8` (M1 boundary; `git log --oneline <HEAD>..HEAD` empty), base
`9a268e5442a35285aad2f26ac46689427d019633`, branch `hai/INT-020-dictation-shortcut`, worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`.
M2 is uncommitted: **17 modified paths, 0 untracked, 0 deleted, no `.hai` delta, no `dist`**.
Round-2's single `CODE_BLOCKER` **M2R2-001 is closed** (proof §1). No new blocker, spec or authority change.
Three `NIT`s are recorded with explicit dispositions (§5); none affects a done-gate.

All gate output was produced by this review from the worktree. Raw logs:
`logs/hai-build-loop/INT-020/m2-review-r3-tests/` (`filtered-suites.log`, `full-test.log`, `discovery.txt`).
Reviewer-only mutation experiments used a copy at `/tmp/int020-r3-scratch` (log:
`/tmp/int020-r3-scratch/logs/hai-build-loop/INT-020/scratch-tests/mutation.log`); the worktree was not modified.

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

No `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED`.

### M2R3-001 — NIT — the one-shot suppression can outlive the capture gesture when a successful save does not rebuild

- **Ref:** R-006/R-004, `SD-007` (`docs/dictation-shortcut-spec.md:323`, `:710`); code
  `MainPageRuntime.swift:179-193`, `:358-362`, `:379-383`; reducer `AppStore.swift:154-161`.
- **Observation:** `setDictationShortcut` arms `suppressNextMonitorBegin` on every successful save (`:186`), but the
  reducer only requests a rebuild when the effective binding changed (`AppStore.swift:159-161`). For an unchanged
  binding (`reconcileController` returns at `:324`) the flag stays armed until a *later, unrelated* build (provider
  save, permission/start-monitoring effect, etc.). That later build is seeded suppressed, and its first poll
  normally disarms harmlessly (`begin=false`, `end=true`). In the unlikely event the user presses and holds the bound
  chord inside that first ≤35 ms window (rebuild already defers while a session is in flight, `:323`), that one press
  is ignored; release disarms and the retry works. No session, microphone, HUD or transcription can start from a
  capture gesture.
- **Impact:** worst case one dropped genuine press in a narrow race, self-recovering; no security/privacy/session
  effect and no gate impact.
- **Correction (optional):** arm only when the saved effective binding will change (`previous != shortcut`), or clear
  the flag on the next non-rebuild save. Not required for M2.

### M2R3-002 — NIT — the live `makeMonitor` pass-through is a one-line wire with no composition assertion

- **Ref:** `SD-007`; code `MainPageRuntime.swift:571-574` versus the factory contract `:69`; tested halves
  `MainPageRuntimeTests.swift:800-825` (runtime passes the flag) and `:870-884` (real monitor seeds/re-seeds it).
- **Observation:** the live closure forwards `suppressInitialBegin` to `GlobalShortcutMonitor`, but
  `GlobalShortcutMonitor.init` defaults the parameter to `false` (`HotkeyMonitor.swift:56`), so the live wire could be
  dropped in a later edit with no test failing; all fixtures inject their own factory. Same class of coverage seam as
  accepted M2R2-004 (AppDelegate wire); the two halves are each behavioural.
- **Impact:** none today; inspection confirms the wire.
- **Correction (optional):** extend the M3 integration fixture to build `MainPageDependencies.live`'s monitor factory
  (or assert the live closure source), or remove the `false` default after M2 acceptance so omission cannot compile.

### M2R3-003 — NIT — spec G2's parenthetical method counts are historical

- **Ref:** G2 (`docs/dictation-shortcut-spec.md:857-863`) lists `T-008: 6`; the suite now has 9 methods
  (`DictationShortcutTests.swift:416`, `:441`, `:451` added). G2's operative rule — `Executed <n>` with `n` equal to
  the suite's method count — is met exactly (9 executed/9 methods, 0 failures). G3's `≥25` remains met by 29.
- **Impact:** documentation-only staleness; no behaviour or authority change.
- **Correction:** record the final per-suite counts in M3/final evidence; no spec amendment is required to accept M2
  (the three added tests are the requested regression cover for M2R2-001).

---

## 1. M2R2-001 closure proof (verified from code, not the builder report)

**Exact path, capture completion → build:**

1. The capture reducer returns `.captured` on the non-modifier keyDown for key-combination/bare-key captures; the
   controller calls `cancelShortcutCapture()` **before** `onShortcutCaptured?` (`EchoWindowController.swift:378-380`).
   `cancelShortcutCapture()` runs the single gate funnel `setShortcutCaptureActive(false)` (`:391-397`, `:403-407`).
   `AppDelegate.swift:68-70` wires that callback to `runtime.setDictationShortcut`.
2. `setDictationShortcut` saves (`MainPageRuntime.swift:182`), and **on success only** arms the one-shot
   `suppressNextMonitorBegin = true` (`:186`, before `send`/reconcile); failure never arms, so the old binding and the
   old monitor stay (`:183-190`).
3. `send(.dictationShortcutChanged(result))` (`:190`) runs the reducer (`AppStore.swift:147-162`): it observes the saved
   config losslessly (`:155`) and sets `needsControllerReconfiguration` only when
   `previousBinding != config.dictationShortcut.effective` (`:154`, `:159-161`).
4. `reconcileController()` (`:192`) stops the old monitor synchronously (`:332`; `stop()` removes tap/global
   monitor/timer, `HotkeyMonitor.swift:145-171`) and, after `await retiring?.shutdown()` (`:343`), builds the one and
   only monitor at `:358-362` with the **effective** binding (`state.activeDictationShortcut`, `:359` — `SD-013`) and
   `takeSuppressNextMonitorBegin()` (`:360`, one-shot consume `:379-383`).
5. `GlobalShortcutMonitor.init` seeds the tracker (`HotkeyMonitor.swift:61`, `:66`); `start()` calls `stop()` first
   (`:88-89`), and `stop()` re-seeds from the immutable build flag (`:168`) — **the flag cannot be dropped** by the
   internal reset. The first poll (`sampleState` at 35 ms) and every event go through `evaluate` (`:285-301`) into
   `tracker.ingest` (`DictationShortcut.swift:280`).
6. The gate (`DictationShortcut.swift:281-287`) returns `.none` for **every** sample while armed, and disarms only on
   the first sample with `!beginSatisfied && endSatisfied`; that sample also returns `.none`. Therefore no `.down`, no
   `.up`, hence no `hotkeyDown()`/controller session/audio/HUD/transcription can be produced by the fresh monitor
   before the captured keys release.

**Why disarm cannot precede release for the captured chord:** for `.key`/bare-key bindings `endReleased` is
`!keysDown.contains(keyCode)` (`DictationShortcut.swift:222-229`) and the captured key is still physically held for
key-combination/bare-key captures, so `end=true` is impossible while held; `beginSatisfied` additionally requires the
exact modifier set (`:211-219`), so a transient flag mismatch yields `begin=false/end=false` and stays armed.
Modifier-only captures complete on the final release, so nothing is held at rebuild. The new monitor's `.down` is the
only caller of `hotkeyDown()` (`HotkeyMonitor.swift:297`); the runtime's capture gate (`MainPageRuntime.swift:261`) and
`isReplacingController` guard (`:261`, `:289`, `:319`) are an additional belt around any stale old-monitor callback.

**Determinism cases (all traced; tests in §4):**

| Case | Path | Result |
|---|---|---|
| Idle immediate rebuild | `reconcileController` guard `:323` false → stop `:332` → build after `await` `:343-362` | flag consumed by this build; fresh monitor seeds suppression |
| R-006-deferred rebuild | `:323` returns while `sessionInFlight`/busy; release path `:307` (and down path `:280`) re-reconciles | flag survives the deferral and is consumed by the deferred build; test asserts `suppressInitialBegin == true` (`MainPageRuntimeTests.swift:733`) |
| Interleaved unrelated rebuild | `isReplacingController` guard `:319` returns; the in-flight retirement closure is the only build site (`:358`) and reads the one-shot at build time (`:360`) after its only `await` (`:343`) | the pending capture save is consumed by that in-flight build (binding is re-read from state at `:359`); if the build already finished, `isReplacingController` is false and the normal path runs |
| Failed `start()` | one-shot consumed at `:360`, then `:366-373` stops/discards the monitor | no callbacks and no session; production `start()` cannot return false because it always installs the poll backend and returns `!backends.isEmpty` (`HotkeyMonitor.swift:136-137`) |
| Unchanged-binding save | reducer leaves the flag unset (`AppStore.swift:159-161`); `reconcileController` returns at `:324` | no build occurs; the installed monitor already saw the gesture's begin (runtime gate blocked it) so its later `.up` is a no-op without `sessionInFlight` (`MainPageRuntime.swift:289-292`); captured gesture cannot start a session (residual M2R3-001) |

**Independent reproduction:** reviewer scratch test (outside the worktree) constructs the **real**
`GlobalShortcutMonitor` with injected held ⌘⇧D state plus re-seeding through `start()`: while held for 0.30 s (≈8
polls) → 0 downs, 0 ups, still armed; release 0.20 s → disarmed, 0/0; next press → 1 down; release → 1 up after the
24-poll fallback. Deleting the tracker gate or dropping the `stop()` re-seed makes that test fail (1 down on the held
chord) — the round-2 repro is genuinely removed at the real backend boundary.

---

## 2. Gate execution table

All commands from the worktree root. Test runs used
`ECHO_TEST_ROOT=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut/logs/hai-build-loop/INT-020/m2-review-r3-tests`.

| # | Command | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `python3 …/worktree.py verify --worktree-root <worktree>` | 0 | identity matches; `"source_changes": []`; source-root snapshot `.hai/state.yaml` `d9edfe8f…`, `spec.md` `f0a9c357…` (documented source-root snapshot — the execution tree's authority is `9c427a0c…`, spec `4c3a790c…`) | exit 0, no drift | YES |
| 2 | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | 0 | exact `valid: 16 intents, … 1 open questions` | exact summary | YES |
| 3 | `shasum -a 256 .hai/state.yaml`; `wc -l` | 0 | `9c427a0c…`; 1365 | authority pin | YES |
| 4 | `shasum -a 256 docs/dictation-shortcut-spec.md`; `wc -l` | 0 | `4c3a790c…`; 942 | spec pin | YES |
| 5 | `git status --porcelain` | 0 | 17 modified; no untracked; no `.hai`, no `dist` | M2 scope | YES |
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
| 21 | G7 documented form: `git log --oneline "$(git rev-parse HEAD)"..HEAD` empty && `! -e dist` | 0 | empty; no `dist` (`docs/evidence/INT-020/m1/g7-pin-deviation.md:26-40`) | no commits/artifact | YES |
| 22 | G5.1 `.hai` tripwire | 0 | empty | authorized delta only | YES |
| 23 | G5.2 C-002 tracked + untracked `do`/`catch` scan | 0 | empty | no new `do`/`catch` | YES |
| 24 | G5.3 path allowlist | 0 | all 17 paths admitted; no unmatched | intent files/evidence only | YES |
| 25 | G5.4 guard status + sha vs `HEAD` + pinned literal | 0 | status empty; `3be0d7d…` = `HEAD` = pin | C-001 | YES |
| 26 | G5.5 `NSPasteboard` in the six intent files | 0 | no hits | C-001 | YES |
| 27 | added `NSPasteboard` lines in the diff | 1 (no matches) | none (existing sites untouched) | no new pasteboard site | YES |
| 28 | `git diff --diff-filter=D --name-only` | 0 | empty | no deleted file | YES |
| 29 | untracked-file scan (`git ls-files --others --exclude-standard`) | 0 | empty (incl. `Sources`/`Tests` C-002 scan) | no untracked files | YES |
| 30 | added `XCTSkip`/`XCTExpectFailure` | 1 (no matches) | none | no weakening | YES |
| 31 | removed lines in `Tests/` audit (`git diff -U0 Tests`) | 0 | 10 removed: `AppStoreFlowTests:65` copy case fix; 7 fixture/signature lines (`MainPageIntegrationTests` ×4 across two fixtures, `MainPageRuntimeTests` ×3); HUD hint `MainPageViewTests:566` spec-mandated neutral copy; History empty `:689` strengthened to exact copy | no deleted/weakened assertion | YES |
| 32 | `git diff --check` | 0 | clean | clean | YES |
| 33 | `git status --porcelain -- Package.swift Package.resolved` | 0 | empty | no dependency/target change | YES |
| 34 | makeMonitor site audit (`grep -rn 'makeMonitor:'`) | 0 | contract + live + 3 fixtures all carry the new `Bool` (project compiles) | all sites updated | YES |
| 35 | no real monitor `start()` in tests | 0 | only `MainPageRuntimeTests.swift:872`/`:879` construct `GlobalShortcutMonitor`; both call `stop()` only; no test uses `MainPageDependencies.live`/`liveDiagnostics` | no real monitor start | YES |

---

## 3. No-regression check

- **Tracker default `false` preserves every existing call site:** `ShortcutPressTracker(suppressInitialBegin:)`
  defaults `false` (`DictationShortcut.swift:276-278`); the gate is a pure prefix, and the original press/release body
  from `:289` is byte-for-byte unchanged (R-003 extra-modifier rule, 4-poll threshold, 6× fallback all intact). The six
  pre-existing tracker tests still pass in the 9-test suite.
- **Monitor event/poll/backend/single-owner/debounce unchanged:** the diff adds only the stored flag, a defaulted init
  parameter, the test-only `isSuppressingInitialBegin` accessor, and the re-seed argument in `stop()`
  (`HotkeyMonitor.swift:29`, `:56`, `:61`, `:66`, `:69-72`, `:168`). `start()`'s backends, `handleNSEvent` single-owner
  rule, `handle` re-enable, `sampleState` 35 ms sampling and `evaluate` are untouched.
- **Capture gate/reset/failure paths intact:** `setCaptureActive`/`hotkeyDown`/`hotkeyUp` are unchanged from round 2;
  `resetDictationShortcut` does **not** arm suppression (`MainPageRuntime.swift:195-200`, mouse-initiated, no held
  chord); a failed save neither arms nor rebuilds (`:183-190`; test `MainPageRuntimeTests.swift:740-758`); the reducer's
  one-rebuild-on-change rule is unchanged for provider saves (`AppStore.swift:140-145`).
- **Scope:** no new `try`/`catch` (G5.2), no pasteboard token/API change (G5.4/5.5 + family-B), no dependency/target
  change, no deletion, no README/SETUP/AGENTS/devlogs/`.hai`/spec change, no M3 scope. The only doc delta is the
  accepted M1 G7-form note (`docs/evidence/INT-020/m1/g7-pin-deviation.md`).
- **Full suite:** 390 executed, 0 failures, 0 skipped on the unmodified worktree.

---

## 4. Test-integrity check (behavioural + mutation reasoning)

**What was added:** 6 methods — three tracker tests (`DictationShortcutTests.swift:416`, `:441`, `:451`) and three
runtime composition tests (`MainPageRuntimeTests.swift:800` capture-completion build, `:829` held-chord-after-build,
`:870` real-monitor seed/re-seed). No `XCTSkip`, no deleted test method, no weakened assertion (10 removed lines
audited above are copy/signature/strengthening changes).

**Judged sensitivity (scratch copy at `/tmp/int020-r3-scratch`, worktree untouched):**

| Mutation | Expected | Observed |
|---|---|---|
| **A:** delete the tracker suppression gate (`DictationShortcut.swift:281-287`) | tracker + composition tests fail | `ShortcutPressTrackerTests`: 9 executed, **8 failures**; `testSuppressedBuild…`: recording started, 1 audio start, 1 controller, `hotkeyDownCount 1` (`MainPageRuntimeTests.swift:846-849`); independent real-monitor scratch test fires 1 down on the held chord |
| **B:** remove `suppressNextMonitorBegin = true` (`MainPageRuntime.swift:186`) | capture-completion/deferred/held tests fail | `testCaptureCompletionBuilds…` fails at `:816` (`false != true`); `testShortcutSaveDuringLiveSession…` fails at `:733`; `testSuppressedBuild…` fails at `:838`, `:846-849` |
| **C:** make `stop()` re-seed `ShortcutPressTracker()` (`HotkeyMonitor.swift:168`) | seed test fails | `testMonitorSeedsAndKeeps…` fails at `:877` ("survives a tracker reset"); independent real-monitor test fails at `start()` seed and on the held chord |
| **Restore** | all green again | tracker 9/0; seed test 0 failures |

Baseline on the unmodified copy: tracker 9/0, `testSuppressedBuild…` 0, `testShortcutSaveDuringLiveSession…` 0,
`testMonitorSeeds…` 0. The scratch test runs the **real** monitor poll loop rather than a fixture: held 0.3 s → no
down/up and still armed; release → disarmed with no owed up; next press → down; release → up. No builder test calls a
real `GlobalShortcutMonitor.start()` (`:872`/`:879` call only `stop()`), so the new unit suite remains deterministic
and offline.

**Residual not covered:** the live factory pass-through (M2R3-002) and the AppDelegate wire (M2R2-004) remain
inspection-only seams; both are one-line wires whose two halves are tested.

---

## 5. Residual dispositions

| ID | Category | Disposition |
|---|---|---|
| **M2R2-001** | CODE_BLOCKER (round 2) | **CLOSED** — gate + seeding + one-shot proven above; real-monitor scratch reproduction no longer fires; mutation A/B/C remove the fix and the tests fail. |
| **M2R2-002** | NIT (deinit latch) | **Accepted/unchanged** — `EchoWindowController.deinit` documents why `stop()` cannot be called and that the source owns teardown (`EchoWindowController.swift:449-451`, `:453-459`); the runtime gate is released on window close and the delegate retains the controller (`AppDelegate.swift`), so unreachable. Carry as documentation-only into M3. |
| **M2R2-003** | NIT (hand-edited reserved no-log sub-case) | **CLOSED in round 3** — `MainPageRuntimeTests.swift:690-706` pre-writes a hand-edited reserved config, asserts the advisory is derived and `dictation_shortcut_reserved` log count is unchanged; the 29-test suite passes. |
| **M2R2-004** | NIT (AppDelegate wire coverage) | **Accepted** — still no direct delegate composition test, but both halves are behavioural and the wire is one line; optional M3 integration extension. |
| **M2R3-001** | NIT (stale one-shot on unchanged save) | **Accepted for M2** — see finding; worst case one dropped press at a later unrelated build, self-recovering; no session/audio/HUD. Optional one-line hardening in M3. |
| **M2R3-002** | NIT (live factory pass-through coverage) | **Accepted for M2** — inspection confirms `MainPageRuntime.swift:571-574`; optional M3 composition coverage or removing the `false` default after acceptance. |
| **M2R3-003** | NIT (G2 count parenthetical) | **Accepted for M2** — operative gate met (executed == method count); record current counts in M3/final evidence; no spec amendment required to accept M2. |
| M2R2-002/M2R2-004/M2-006 live-only premises | carried | Unchanged from round 2; not M2 gate inputs. |

---

## Evidence supporting the verdict

- HEAD/status/pins: `1ef5e01d…`, 17 modified, 0 untracked, state `9c427a0c…`/1365, spec `4c3a790c…`/942, guard
  `3be0d7d…`.
- Build `Build complete!`; suite counts **9/8/6/9/19/29/24/23/8/21/25**, each 0 failures; discovery **390**; full suite
  **390 executed, 0 failures, 0 skipped** (`logs/hai-build-loop/INT-020/m2-review-r3-tests/`).
- M2R2-001 trace: `EchoWindowController.swift:378-407`, `AppDelegate.swift:68-70`, `MainPageRuntime.swift:179-193`,
  `AppState.swift:118-129`, `AppStore.swift:147-161`, `MainPageRuntime.swift:318-383`, `HotkeyMonitor.swift:54-89`,
  `:145-171`, `:283-301`, `DictationShortcut.swift:211-229`, `:266-292`.
- Mutation evidence: `/tmp/int020-r3-scratch/logs/hai-build-loop/INT-020/scratch-tests/mutation.log` (A: 8 tracker
  failures + runtime/real-monitor failures; B: 3 runtime tests; C: seed test; restored green).
- Independent real-monitor scratch test source: `/tmp/int020-r3-scratch/Tests/EchoTests/M2R3ScratchRealMonitorTests.swift`.

**Verdict: PASS.** M2 is accepted at its boundary; M2R2-001 is genuinely closed and every residual above has an
explicit disposition. No commit/push was made; worktree state is exactly the builder's 17 uncommitted paths.
