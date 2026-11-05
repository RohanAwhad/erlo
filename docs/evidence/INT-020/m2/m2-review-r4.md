VERDICT: PASS

# INT-020 M2 — independent build review (round 4)

## Scope, tree and pins

Reviewed the uncommitted **M2R3-001 fix** on top of HEAD `31b74ba` in worktree
`/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`
(branch `hai/INT-020-dictation-shortcut`, base `9a268e54…`). At both the start and the end of this
review `git status --porcelain` was identical: **10 modified paths + 1 untracked file** (the brief said
9; the extra is the corrected `docs/evidence/INT-020/m2/m2-review-r3.md`):

- M2 fix (in scope): `Sources/superwhisper/MainPageRuntime.swift` (+35/−), `Sources/superwhisper/AppStore.swift`
  (comment only, +2/−1), `Tests/EchoTests/MainPageRuntimeTests.swift` (+107/−3), `Tests/EchoTests/MainPageStateTests.swift` (+4/−2).
- M3 / R-012 work (scoped out): 5 new uncommitted integration tests (+233/−2) in
  `Tests/EchoTests/MainPageIntegrationTests.swift`, plus `README.md`, `docs/SETUP.md`, `AGENTS.md`, `devlogs.md`.
  These are reached only by the gate commands that run the whole suite (`MainPageIntegrationTests` 26, G6,
  discovery/full suite). Their 5 methods are 5 of the 397 discovered tests; the M2 fix itself adds exactly
  2 runtime methods.
- Orchestrator evidence (not product code): corrected `docs/evidence/INT-020/m2/m2-review-r3.md` and the
  untracked `docs/evidence/INT-020/m2/boundary-correction.md`.

The tree was quiescent (same status/HEAD before and after); this reviewer wrote only under `logs/`
(git-ignored) and a `/tmp` copy. The worktree files were not modified.

Pins re-verified independently:

- `python3 …/worktree.py verify --worktree-root <worktree>` → exit 0, `"source_changes": []`; recorded and
  current source inputs identical (source-root snapshot `.hai/state.yaml` `d9edfe8f…`, `spec.md` `f0a9c357…`;
  the execution tree's authority is the newer `9c427a0c…` below, as documented in rounds 1–3).
- `.hai/state.yaml` sha256 `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`, 1365 lines;
  validator: `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`.
- `docs/dictation-shortcut-spec.md` sha256 `4c3a790c…`, 942 lines.
- `Tests/EchoTests/PasteboardInvariantTests.swift` clean, sha256 `3be0d7dd…` = `HEAD` = pinned literal (G5.4).
- Corrected r3 evidence: `docs/evidence/INT-020/m2/m2-review-r3.md` sha256 `a3a67247a219fe36182f2abb50a6e4bc9631af5844eeabef74f80eae44064579`,
  `VERDICT: FAIL`, byte-identical to `logs/hai-build-loop/INT-020/m2-review-r3.md` (`cmp` exit 0).

## Findings

### M2R4-001 — NIT — the new latch-clear sites and the one-shot force clear have no committed regression test

- **Ref:** `MainPageRuntime.swift:329-337` (no-owner clear), `:355-363` (post-await ineligible clear),
  `:395-406` (one-shot clears both latches); tests `MainPageRuntimeTests.swift:747`, `:907`, `:669-676`.
- **Observation:** removing either `clearPendingCaptureSuppression()` call leaves the committed 31-test runtime
  suite green (mutations C and D below); only reviewer scratch tests in `/tmp` distinguish the behaviour. The
  fixed behaviour is correct on inspection and was proved by scratch, but a future refactor could reintroduce
  the M2R3-002 leak (stale latch seeds an unrelated later build / extra rebuild after a capture save) without a
  red test.
- **Impact:** none on the M2 gates; the harmful path (held chord starts a session) is covered. **Correction
  (optional):** add one compact test in M3 (capture save while ineligible → later eligible build is
  `suppressInitialBegin == false`; capture save of the current binding followed by reset → no second build).

### M2R4-002 — NIT — SD-007's mechanism sentence is now split between reducer and runtime

- **Ref:** `SD-007` (`docs/dictation-shortcut-spec.md` §9.2, agent-owned/reversible), `AppStore.swift:147-166`
  (comment-only change), `MainPageRuntime.swift:185-200`, `:329-330`.
- **Observation:** SD-007 says "the reducer sets `needsControllerReconfiguration = true` on a successful
  shortcut save"; the reducer still does so for a **changed** binding, while an **unchanged** capture
  completion is forced by the runtime's `forceMonitorRebuild`. The observable contract (R-006: rebuild at save
  when idle, never interrupt a live session; R-004 completion persists) is met, and the comment at
  `AppStore.swift:158-160` records the split.
- **Impact:** documentation-only; SD-007 is an agent-owned implementation choice, not human authority.

## 1. M2R3-001 closure proof (backend-independent)

**Exact path, capture completion → installed monitor replaced and suppressed:**

1. The window controller's capture reducer returns `.captured`, calls `cancelShortcutCapture()` **before**
   `onShortcutCaptured?` (`EchoWindowController.swift:378-380`); that funnel stops the local source and
   releases the gate through `setShortcutCaptureActive(false)` (`:391-398`). The delegate wires the callback to
   `runtime.setDictationShortcut` (`AppDelegate.swift:68`) and the gate to `setCaptureActive`
   (`AppDelegate.swift:70`).
2. `setDictationShortcut` saves (`MainPageRuntime.swift:188`) and **only on success** arms **both** latches:
   `suppressNextMonitorBegin = true` and `forceMonitorRebuild = true` (`:189-193`). A failed save arms neither
   (`:189`), so it can neither rebuild nor suppress.
3. The reducer observes the saved config losslessly and leaves the restart flag alone when the effective
   binding is unchanged (`AppStore.swift:147-166`; comment at `:158-160`). For an unchanged capture completion
   it is therefore the **runtime** latch, not the reducer flag, that forces replacement.
4. `reconcileController` computes `needsReplacement` including `forceMonitorRebuild` (`MainPageRuntime.swift:329-330`),
   so even with `monitor != nil`, `!state.needsControllerReconfiguration`, and `eligible`, the installed-guard
   at `:332` cannot return. The old monitor is stopped and discarded (`:339-350`); the only build site is the
   post-retirement closure (`:355-386`), which re-reads the current binding after its only `await`.
5. That closure passes `takeSuppressNextMonitorBegin()` into the factory (`:373-375`); `take…` returns the
   suppression **and clears both latches** (`:395-398`, `:403-406`). `GlobalShortcutMonitor.init` seeds the
   tracker (`HotkeyMonitor.swift:56-66`), `start()` calls `stop()` first (`:88-89`), and `stop()` re-seeds from
   the immutable build flag (`:145-168`) — the seed cannot be dropped by the start-time reset.
6. The tracker gate (`DictationShortcut.swift:280-287`) returns `.none` for **every** sample while armed and
   disarms only on the first `!beginSatisfied && endSatisfied` sample, which also returns `.none`. Both
   backends feed the same `evaluate` (`HotkeyMonitor.swift:274-296`), so this is event-tap/poll independent.
7. For the still-held captured chord, `beginSatisfied` is true and `endReleased` is false
   (`DictationShortcut.swift:211-229`): the first poll after `start()` returns `.none`, emits no `.down`, calls
   no `hotkeyDown`, starts no session/audio/HUD, and leaves `hotkeyDownCount` unchanged. On release the next
   sample is `!begin && end`: it disarms and emits nothing. The following hold produces `.down` and dictates
   normally. Modifier-only captures complete on the final release, so their first sample is already
   `!begin && end` and disarms immediately.

**Determinism cases:**

| Case | Path | Result |
|---|---|---|
| Unchanged capture completion, idle | arm `:192-193` → `needsReplacement` `:329-330` → build `:355-386` seeded `true` | **held chord produces no `.down`/session/audio/HUD; release disarms; next hold dictates** (test `MainPageRuntimeTests.swift:907-960`) |
| Changed capture completion | same forced rebuild plus reducer flag `AppStore.swift:160-161`; one reconcile call | exactly one rebuild (count 2→3 in `:669-676`); seeded suppression (`:833-860`) |
| R-006 deferral (live session / busy) | `:331` returns; release path `:311` re-reconciles | latch survives; deferred build consumes it (`MainPageRuntimeTests.swift:747-770`; suppression asserted at `:767`) |
| In-flight replacement from another save | first guard `:326` returns; the in-flight closure is the only build site and reads the one-shot at `:375` after its only `await` | pending capture save is consumed by that build; if it aborts ineligible it is cleared `:362` |
| No installed owner (ineligible) | `:333-337` | latch cleared; no stale suppression or force on a later build (scratch mutation D proof) |
| Redeemed once | `take…` clears both `:397-406` | a later binding-unchanged reset does not rebuild (scratch exactly-once proof; mutation C) |
| Failed save | arm block not entered `:189` | no rebuild, no arm (`MainPageRuntimeTests.swift:773-790`; monitors stay 1) |
| `resetDictationShortcut` | unchanged (`:202-207`); never arms | reset build is unsuppressed (`MainPageRuntimeTests.swift:833-860`); unchanged reset after a capture save does not rebuild (scratch) |
| Shutdown | latch dies with the runtime; no later build | unreachable, no session |

**No backend dependence:** the replacement decision is in the runtime, above the monitor; both
`event`/`global` and `poll` paths decide through the same `ShortcutPressTracker.ingest` gate; a pre-held key
produces no synthetic event (`ASM-003`), so the poll is the path that would have admitted the chord before this
fix, and it is now suppressed. The fix does not rely on tap availability or timing.

**Safety of the forced rebuild:** R-006's deferral guard (`:331`) keeps a live session on the old monitor and
the old controller; the rebuild re-reads the binding and config after retirement (`:356-371`). A second capture
save during an in-flight rebuild is coalesced into that build (the closure reads the latest binding and the
latch is still armed), so it cannot lose suppression.

## 2. M2R3-002 / M2-005 judgment

**M2R3-002 (latch leak) — CLOSED.** The original leak ("unchanged save performs no rebuild, the one-shot
survives and seeds an unrelated later build") cannot occur now: an unchanged successful save always forces a
rebuild, and the two no-owner/ineligible paths clear both latches (`MainPageRuntime.swift:333-337`, `:355-363`).
The only surviving-latch windows are the intentional R-006 deferrals, which end in a consuming build (or a
clear when the post-retirement guard fails). Verified by inspection plus scratch reproduction: with the
no-owner clear removed, a later eligible build is seeded suppressed (`suppressInitialBegin == true`); with the
fix, it is `false`. The suite does not cover this (M2R4-001 NIT), but the code is correct.

**M2-005 expectation update 3→4 — CORRECT trade.** The test sequence is launch 1 → reset 2 → changed save 3 →
**unchanged re-save 4**; the 3→4 change plus `last?.suppressInitialBegin == true` and `last?.shortcut == reserved`
(`MainPageRuntimeTests.swift:669-676`) is exactly "every successful capture save rebuilds once". `setDictationShortcut`
is reachable only from capture completion (`AppDelegate.swift:68`; no other caller in `Sources/`), and only its
success branch arms `forceMonitorRebuild`, so **no non-capture path rebuilds more than before**: provider draft
saves (`:141-145`), external re-observation (`:167-174`), `resetDictationShortcut` (`:202-207`) and failed saves
are unchanged. The no-restart-on-unchanged optimization was the builder's M2-005 choice, not a spec requirement,
and it yields to the safety requirement; the cost is one idle monitor/controller recreation per user-initiated
capture save, which R-006 permits ("when no session is in flight the rebuild happens at save time").

## 3. Gate execution table

All commands from the worktree root. Test runs used
`ECHO_TEST_ROOT=<worktree>/logs/hai-build-loop/INT-020/m2-review-r4-tests` (logs: `filtered-suites.log`,
`full-test.log`, `discovery.txt`, `pins.txt`).

| # | Command | Exit | Observed | Expected | Match |
|---|---|---|---|---|---|
| 1 | `worktree.py verify --worktree-root <worktree>` | 0 | identity matches; `"source_changes": []`; recorded == current source inputs | no drift | YES |
| 2 | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | 0 | exact `valid: 16 intents, … 1 open questions` | exact summary | YES |
| 3 | `shasum -a 256 .hai/state.yaml`; `wc -l` | 0 | `9c427a0c…`; 1365 | authority pin | YES |
| 4 | `shasum -a 256 docs/dictation-shortcut-spec.md`; `wc -l` | 0 | `4c3a790c…`; 942 | spec pin | YES |
| 5 | `git status --porcelain` (start and end) | 0 | 10 modified + 1 untracked; no `.hai`, no `dist`; identical start/end | quiescent M2+M3 tree | YES |
| 6 | `swift build` | 0 | `Build complete!` | exit 0 | YES |
| 7 | `swift test --filter 'EchoTests.ShortcutMatcherTests'` | 0 | 9 executed, 0 failures | 9/0 | YES |
| 8 | `swift test --filter 'EchoTests.ShortcutCaptureReducerTests'` | 0 | 8/0 | 8/0 | YES |
| 9 | `swift test --filter 'EchoTests.ShortcutReservedClassifierTests'` | 0 | 6/0 | 6/0 | YES |
| 10 | `swift test --filter 'EchoTests.ShortcutPressTrackerTests'` | 0 | 9/0 | 9/0 | YES |
| 11 | `swift test --filter 'EchoTests.AppConfigTests'` | 0 | 19/0 | 19/0 | YES |
| 12 | `swift test --filter 'EchoTests.MainPageRuntimeTests'` | 0 | **31/0** (r3 29 + 2 M2 tests) | 31/0 | YES |
| 13 | `swift test --filter 'EchoTests.MainPageViewTests'` | 0 | 24/0 | 24/0 | YES |
| 14 | `swift test --filter 'EchoTests.MainPageStateTests'` | 0 | 23/0 | 23/0 | YES |
| 15 | `swift test --filter 'EchoTests.PasteboardInvariantTests'` | 0 | 8/0, guard untouched | 8/0 | YES |
| 16 | `swift test --filter 'EchoTests.MainPageIntegrationTests'` | 0 | **26/0** (21 committed + 5 uncommitted M3) | 26/0 | YES |
| 17 | `swift test --filter 'EchoTests.AppStoreFlowTests'` | 0 | 25/0 | 25/0 | YES |
| 18 | `swift test list \| grep -c 'EchoTests\.'` | 0 | **397** | 397 | YES |
| 19 | `swift test` | 0 | **Executed 397 tests, with 0 failures (0 unexpected)**; 0 skipped (`grep -ci skipped` = 0) | 397/0/0 | YES |
| 20 | family-B grep (`maskCommand\|kVK_ANSI_V\|NSAppleScript\|osascript\|dlsym\|NSClassFromString`) | 0 | 8 hits, all in `PasteboardInvariantTests.swift` | only the guard | YES |
| 21 | task-exact G7 `test -z "$(git log --oneline "$(git rev-parse HEAD)"..HEAD)" && test ! -e dist` | 0 | empty; no `dist` (vacuous: both sides are HEAD) | no commits after HEAD, no artifact | YES (vacuous) |
| 22 | G7 boundary-relative, B=`31b74ba`: `git log --oneline "$B"..HEAD`; `test ! -e dist` | 0 | empty; no `dist` | no commits after boundary | YES |
| 23 | G7 literal (spec): HEAD == `9a268e5…`; `git log 9a268e5..HEAD` empty; no `dist` | 1 | HEAD `31b74ba`; `git log 1ef5e01..HEAD` = `31b74ba` | literal spec pin | **NO** — documented deviation (M2R3-005 / `boundary-correction.md`); evaluated boundary-relatively |
| 24 | G5.1 `.hai` tripwire | 0 | empty | authorized delta only | YES |
| 25 | G5.2 C-002 tracked + untracked `do`/`catch` scan | 0 | empty | no new `do`/`catch` | YES |
| 26 | G5.3 path tripwire | 0 | all 10 modified + 1 untracked admitted | allowlist | YES |
| 27 | G5.4 guard status + sha vs `HEAD` + pinned literal | 0 | clean; `3be0d7d…` = `HEAD` = pin | C-001 | YES |
| 28 | G5.5 `NSPasteboard` in the six intent files | 0 | empty | C-001 | YES |
| 29 | added `NSPasteboard` lines (`git diff -U0 \| grep '^+'`) | 1 | none | no new pasteboard site | YES |
| 30 | `git diff --diff-filter=D --name-only` | 0 | empty | no deleted file | YES |
| 31 | untracked-file scan (`git ls-files --others --exclude-standard`) | 0 | only `docs/evidence/INT-020/m2/boundary-correction.md`; no untracked `Sources`/`Tests` | run evidence only | YES |
| 32 | added `XCTSkip`/`XCTExpectFailure` | 1 | none in source (one prose hit in corrected evidence) | no weakening | YES |
| 33 | test-line-removal audit (`git diff -U0 Tests`) | 0 | 7 removed lines: 2 integration fixture wiring (M3), 3 runtime (2 comments + count 3→4), 2 state (comment + assertion message); all accounted, no assertion dropped | no deleted/weakened test | YES |
| 34 | `git diff --check`; `git status --porcelain -- Package.swift Package.resolved` | 0 | clean; no dependency/target change | clean | YES |
| 35 | G6 documentation chain (M3-scope docs reached by the gate) | 0 | `docs/SETUP.md` has the key; README/SETUP/devlogs mention right Option; AGENTS has none | M3 docs consistent | YES |
| 36 | no real monitor `start()` in tests | 0 | only two `GlobalShortcutMonitor` constructions (`MainPageRuntimeTests.swift:973`, `:980`), both `stop()` only; no live deps | no OS monitor start | YES |
| M1 | **reviewer scratch baseline** (`/tmp/int020-r4-scratch`, unchanged code) | 0 | 2 scratch tests, 0 failures | exactly-one + no-owner green | YES |
| M2 | **mutation A** (delete `forceMonitorRebuild = true`) | **1** | runtime 31 tests / **10 failures** (incl. new tests at `:934-950`, `:764-767`, count at `:672`); scratch 3 failures | new tests fail | YES |
| M3 | **mutation B** (delete `suppressNextMonitorBegin = true`) | **1** | runtime **12 failures** (incl. unchanged test session start, `:938`, `:947-950`); scratch 1 | new tests fail | YES |
| M4 | **mutation C** (`take…` clears only the suppression) | 0 suite / 1 scratch | runtime 31/0 (suite blind); scratch exactly-once fails (monitor count 3 ≠ 2) | one-shot clear is load-bearing | **NIT M2R4-001** |
| M5 | **mutation D** (drop the no-owner clear) | 0 suite / 1 scratch | runtime 31/0 (suite blind); scratch no-owner fails (`suppressInitialBegin true ≠ false`) | clear is load-bearing | **NIT M2R4-001** |
| — | restore + verify | 0 | `restore-ok`; worktree unchanged; scratch baseline 2/0 | clean | YES |

## 4. Test-integrity check

- **Added (M2):** 2 behavioural runtime methods — `testUnchangedShortcutSaveDuringLiveSessionDefersAndConsumesSuppression`
  (`MainPageRuntimeTests.swift:747`) and `testUnchangedCaptureCompletionSuppressesTheInstalledPollMonitor`
  (`:907`). The latter pre-saves ⌘⇧D, runs the real runtime against the fixture monitor, releases the capture
  gate, re-saves the **same** binding, asserts the installed monitor was replaced (`count 2`, `stopCount 1`,
  `suppressInitialBegin true`), feeds the production tracker one held-chord poll sample, asserts no
  recording/audio/controller/`hotkeyDown`, then releases, holds again and completes a normal dictation. It is
  the reviewer's round-3 scratch scenario, now committed and stricter.
- **No real monitor start:** the only `GlobalShortcutMonitor` constructions (`:973`, `:980`) never call `start()`;
  the seed test calls `stop()` and inspects the seed. No test uses `MainPageDependencies.live`.
- **No weakening:** no test method deleted, skipped, renamed or expected to fail; no `XCTSkip`/`XCTExpectFailure`
  added; the 7 removed lines are fixture wiring, comments, and the intentional 3→4 expectation (replaced with
  two stronger assertions). `PasteboardInvariantTests` is byte-identical to the pin. No new `try`/`catch`, no
  pasteboard token, no deleted file, no dependency change.
- **Assertions are behavioural and backend-independent:** the fixture monitor runs the production
  `ShortcutPressTracker` and the test drives `sample(...)`, i.e. the same decision point the 35 ms poll reaches;
  the timer only determines when that call happens. The suppression is asserted through the factory-visible
  build flag and through the absence of session/audio/HUD/controller effects, not through private runtime state.
- **Mutation sensitivity (reviewer scratch, `/tmp/int020-r4-scratch`; worktree untouched):** A and B fail the
  new tests (and the M2-005 count test) with the exact expected assertions — removing the force rebuild leaves
  the old monitor and the held sample starts a session; removing the suppression arm leaves the new monitor
  unsuppressed and the held sample starts a session. C and D prove the added clears are load-bearing but the
  committed suite does not observe them (M2R4-001). Restoring the file returns the scratch suite to 2/0.
- **Coverage seam:** the live `makeMonitor` pass-through is still a one-line wire (M2R3-003, accepted); the
  delegate-level M3 tests (uncommitted) exercise a changed-binding capture, not the unchanged case, so M2's
  committed unchanged composition test remains the primary evidence.

## 5. Residual dispositions

| ID | Category | Disposition |
|---|---|---|
| **M2R3-001** | CODE_BLOCKER (round 3) | **CLOSED.** Unchanged capture completion now forces one monitor rebuild with the proven one-shot; held chord produces no `.down`/session/audio/HUD; release disarms; next hold dictates. Tests at `MainPageRuntimeTests.swift:907-960`; mutations A/B fail as expected. |
| **M2R3-002** | NIT (round 3) | **CLOSED.** Both latches clear on no-owner/ineligible paths and are consumed once at build; scratch D proves the clear; suite coverage gap recorded as M2R4-001. |
| **M2-005 expectation** | builder NIT (round 3) | **ACCEPTED.** 3→4 is the correct observable for "every successful capture save rebuilds once"; no non-capture path arms the force latch; reset unchanged. |
| M2R3-003 | NIT (live factory pass-through) | Accepted/unchanged; optional M3 composition coverage or removing the `false` default after acceptance. |
| M2R3-004 | NIT (G2 parenthetical `T-008: 6`) | Accepted; operative rule met (9 executed / 9 methods); record current counts in M3/final evidence. |
| **M2R3-005** | WARN (round 3, process/evidence) | **CLOSED by correction.** `docs/evidence/INT-020/m2/m2-review-r3.md` is now the final FAIL report (sha `a3a67247…`); `boundary-correction.md` records the premature `31b74ba`; G7 is evaluated boundary-relatively at the corrected boundary (see §6). |
| M2R2-001 | CODE_BLOCKER (round 2) | Closed; rebuild + seeding + one-shot proven again in mutations A/B and round-3 scratch. |
| M2R2-002 / M2R2-004 | NITs | Accepted/unchanged; no new impact; unreachable deinit path and one-line delegate wire as before. |
| **M2R4-001** | NIT | Open (optional): add committed coverage for the no-owner clear and exactly-one rebuild; no gate impact. |
| **M2R4-002** | NIT | Open (documentation-only): SD-007's mechanism sentence now split reducer/runtime; comments record it; SD-007 is agent-owned. |

## 6. Boundary statement

- **M2 is ACCEPTED.** The accepted M2 boundary is **`31b74ba` + this round's fix commit** (the commit that
  carries the uncommitted M2 fix and the corrected evidence). `31b74ba` alone is not the boundary (M2R3-005);
  the boundary pair is.
- **G7, boundary-relative form:** the documented form (`docs/evidence/INT-020/m1/g7-pin-deviation.md:26-40`)
  is `B=<accepted boundary>`; `git log B..HEAD` empty; no `dist`. At the corrected boundary the fix commit is
  itself `B`, so no implementation commit follows it and the tree is release-free. The **literal** spec G7
  (HEAD == `9a268e5…`) is historically unsatisfied by `31b74ba`; that deviation is recorded in M2R3-005 and
  `boundary-correction.md` and cannot be undone without rewriting history. The task-exact gate
  (`git log HEAD..HEAD`) is vacuous and passes.
- **Corrected evidence in place:** r3 FAIL report (sha `a3a67247…`) replaces the stale PASS draft;
  `boundary-correction.md` records the premature commit and defers acceptance to this PASS; the r3/spec/state
  pins above are unchanged.
- **Boundary commit hygiene:** the uncommitted M3 docs (`README.md`, `docs/SETUP.md`, `AGENTS.md`,
  `devlogs.md`) and the 5 uncommitted M3 integration tests are **not** M2 content and must not be mixed into
  the M2 boundary commit; they were reached here only by the whole-suite/G6/MainPageIntegrationTests gates.
- M2 done-gates: G1 pass; G2 timings/counts meet the operative executed==method rule (T-008 9/9; parenthetical
  `6` historical); G3 all `≥` met (19/31/24/23/8); G4 discovery 397 ≥ 383 and executed == discovered; G5 all
  pass; G6 pass on the M3 docs; G7 boundary-relative pass, literal deviation documented; G8 reviewer evidence
  under `logs/hai-build-loop/INT-020/`.

## Evidence supporting the verdict

- Closure path: `EchoWindowController.swift:378-398`, `AppDelegate.swift:68-70`, `MainPageRuntime.swift:185-200`,
  `:325-387`, `:395-406`, `AppStore.swift:147-166`, `HotkeyMonitor.swift:56-66`, `:88-89`, `:145-168`, `:274-296`,
  `DictationShortcut.swift:211-229`, `:280-287`.
- New/changed tests: `MainPageRuntimeTests.swift:669-676` (M2-005 4 + suppression), `:747-770` (deferred
  unchanged), `:833-860` (capture completion build), `:862-905` (suppressed build recovery), `:907-960`
  (unchanged composition), `:773-790` (failed save no rebuild); `MainPageStateTests.swift` unchanged-binding
  assertion still false with the updated comment.
- Gate logs: `logs/hai-build-loop/INT-020/m2-review-r4-tests/filtered-suites.log` (11 suites, each `Executed n
  tests, with 0 failures`, exits 0), `full-test.log` (`Executed 397 tests, with 0 failures (0 unexpected)`, 0
  skipped), `discovery.txt` (`397`), `pins.txt`.
- Mutation/scratch: `/tmp/int020-r4-scratch/logs/hai-build-loop/INT-020/scratch-tests/mutation.log` (A: runtime
  10 failures; B: runtime 12; C: runtime 0 / scratch count-3 failure; D: runtime 0 / scratch suppress-true
  failure; restore-ok), `baseline.log` (2/0), scratch tests
  `/tmp/int020-r4-scratch/Tests/EchoTests/M2R4ScratchTests.swift`.
- Evidence correction: `docs/evidence/INT-020/m2/m2-review-r3.md` sha `a3a67247…` (FAIL, `cmp` equal to the
  reviewer log copy); `docs/evidence/INT-020/m2/boundary-correction.md`.

**Verdict: PASS.** M2R3-001 is genuinely closed at the runtime boundary, backend-independently, with one
behaviourally sensitive composition test and a correct M2-005 expectation trade; all product gates are green
on a quiescent tree. M2R3-002 is closed and M2R3-005 is corrected by the recorded boundary/evidence action.
The only open items are two NITs (missing committed coverage for the latch-clear edges; SD-007 mechanism
wording) with no gate or safety impact. Accept M2 at the boundary `31b74ba` + this round's fix commit.
