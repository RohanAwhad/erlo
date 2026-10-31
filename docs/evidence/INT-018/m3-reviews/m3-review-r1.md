# INT-018 M3 independent build review — round 1

**Verdict: `PASS_WITH_WARN`**

| Field | Value |
|---|---|
| Milestone | M3 — History tab consumers (window/tab/tiles/copy/clear) |
| Round | 1 |
| Workspace | source_root `/Users/rawhad/1_Projects/personal_projects/superwhisper`; worktree_root `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-018-transcription-history`; branch `hai/INT-018-transcription-history`; base `c1053c5b030ab2374b9b00d678b77e3730c2dbe3` |
| Session | `session-8b477f33-0abf-4948-8d48-b06deba89da4` |
| Tree reviewed | HEAD `5792c0861ad4d5498cbf17cb701b98f27a8e685a` (= upstream, accepted M2) plus **6 modified + 1 new** uncommitted M3 paths |
| Spec | `docs/transcription-history-spec.md`, draft 3, 1104 lines, SHA-256 `67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408` (recomputed) |
| Spec handoff | `docs/evidence/INT-018/spec-approved.json`: `SPEC_APPROVED`, `draft 3, independently PASSed by spec-review-r3 (2026-10-30)`, same spec SHA and state SHA, `captured_through: seq-1482` |
| Authority | `.hai/state.yaml`, SHA-256 `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`, `captured_through: seq-1482` (recomputed) |
| Workspace verification | `worktree.py verify` rc 0; identity matched; **`source_changes: []`**; source checkout clean |
| State validation | rc 0: `valid: 15 intents, 64 decisions, 7 instructions, 17 research, 7 assumptions, 8 observations, 4 unapproved actions, 53 evidence, 1 open questions` |
| Gates | **G1 PASS; G4 PASS (view 20/20, runtime 19/19); full suite 316/316, 0 failures, 0 skips; discovery 316; preservation PASS** |
| Commit/push | none: HEAD `5792c08` = upstream; 0 ahead/behind; nothing staged; no non-log untracked file except the new M3 source |
| Report scope | M3 only; M4/G5–G12 not attempted; no T-007 methods authored or modified |

## Summary

M3 implements the approved History-tab consumer surface against the accepted M1/M2 contracts. The actual
`EchoWindowController` now owns exactly two segments (`main-tab-selector`, "Setup"/"History"); `.selectedMainTab`
defaults to `.setup`, render sets the segment/page without dispatching, and only the selector action sends
`onMainTabChanged`. The new `HistoryPageView` renders newest-first tiles with the full non-editable/non-selectable
text, localized timestamp, per-tile `history-copy-<id>` button, count, status, Clear, empty state, and an unreadable
banner naming `projection.fileURL.path`; Clear is disabled when empty **or** unreadable (SR3-002). The runtime's copy
effect now resolves the entry from current state before the sink write, makes exactly one sink call with that entry's
text, and completes a miss with failure status rather than silently losing it (M1R2-003). The clear effect awaits
`clearAll` and applies success/failure status; copy and clear after shutdown are rejected before the sink/store. All
M3 gates and preservation regressions pass, the 269 baseline + 298 M1 + 307 M2 method names are all retained (316
discovered, exactly nine M3 additions), no baseline test body was changed, and nothing is staged or committed.

One new **WARN** was established by review: a Clear completion and a dictation terminal update are delivered by
independent main-actor tasks with no clear epoch/ordering guard. If a save committed before Clear but its terminal
`Task { @MainActor }` update runs after `.historyCleared`, the reducer folds the saved entry back into the cleared
projection: the store is empty but a tile (and its Copy button) reappears with status "History cleared"; the inverse
order can drop a just-saved tile from state until reload. The store remains authoritative and reload recovers, so this
is a transient state/store divergence, not data loss. Two further WARNs are accepted M2 residuals now covered by
regression tests: a mid-save cancellation commits the entry but publishes no `.output` terminal (M2-001), and a
rejected late terminal is not folded (M2-002); both are consistent with R-003/§4.4/SD-006, have no rollback and no
corruption, and remain owned by M4/final for consumer reconciliation or documentation. M2-003's stale clipboard
fallback string/docs are explicitly M4/G10 scope and unchanged here by design. NITs cover the text-keyed copy
identity/optional completion payload, partial no-I/O test evidence, and a formatting-sensitive source audit.

No `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED` was established.

## Findings

### M3-001 — `WARN`: Clear and an in-flight dictation terminal update have no ordering guard; the cleared tile can reappear, or a just-saved tile can be dropped from state until reload

- **Category:** `WARN` (real cross-event ordering residual; store authoritative; no data loss; owner M4/final).
- **Location:** `Sources/superwhisper/DictationController.swift:438-440` (save awaited before insertion; insertion may take time), `Sources/superwhisper/MainPageRuntime.swift:249-253` (accepted update sends `.dictationUpdated`), `:290` (terminal update is delivered by a separate `Task { @MainActor }`), `:348-352` (clear effect is a separate scheduled task that sends `.historyCleared` after `clearAll`), `Sources/superwhisper/AppStore.swift:165-170` (fold only "accepted" terminal update), `Sources/superwhisper/TranscriptionHistory.swift:65-73` (`record(.saved)` inserts newest-first), `Sources/superwhisper/MainPageRuntime.swift:356` (Copy resolves from projection and copies a stale tile's text).
- **Evidence:** I built and ran a probe against the real built `Echo` module (`logs/hai-build-loop/INT-018/m3-review-r1/probe-clear-terminal.swift`; compile/link rc 0; run rc 0):
  ```
  loaded=["saved before clear"]
  after-clear=[] status=History cleared
  after-late-terminal=["saved before clear"] status=History cleared
  ```
  The probe uses the real `AppStore`/reducer, not a reimplementation. The event order is reachable in production:
  the dictation save runs before insertion (`DictationController.swift:438-440`), the terminal update is enqueued as
  its own main-actor task (`MainPageRuntime.swift:290`), and the clear continuation also runs on the main actor after
  `store.clearAll()` (`:348-352`). Neither path carries a clear epoch/generation, and `DictationProjection.accept`
  (`SetupState.swift:188-208`) only checks generation/sequence/session, not clear ordering. If the save committed
  before `clearAll` and the terminal task runs after `.historyCleared`, state re-adds the already-cleared entry. The
  inverse delivery order (append after clear, terminal folded before `.historyCleared`) can empty state while the new
  entry remains in the file; the tile then appears only on reload. No M3 test covers either ordering:
  `testClearEffectEmptiesStoreAndState` (`Tests/EchoTests/MainPageRuntimeTests.swift:441-486`) clears with no
  concurrent terminal, and `testRejectedLateTerminal...` (`:533-568`) covers only a sequence-rejected update.
- **Impact:** After Clear, a cleared tile can reappear with status "History cleared" and remain Copy-able until the
  next launch/load; or a just-saved transcript can be missing from the History tab until reload. The file is correct
  and authoritative; the divergence is transient and has no data loss or TCC/clipboard side effect. Because the tile
  is in state, the explicit Copy action can copy the text again after Clear, which is a user-visible surprise.
- **Correction / carry:** add a clear epoch/revision to `AppState`/`HistoryProjection` and ignore `.saved` outcomes
  committed under an older epoch (or reload/reconcile the authoritative store snapshot after clear and gate late
  terminal folds), with regression tests for both orderings (save-before-clear/terminal-after; save-after-clear/
  terminal-before-clear-event). **Owner: M4/final.** M3's G4 suites and the sequential F-005 contract pass; this is a
  cross-event edge outside G4's test list and is recorded as a residual, not a done-gate failure.

### M3-002 — `WARN` (carried M2-001): mid-save cancellation commits the live entry but publishes no `.output` terminal; projection stays stale until reload

- **Category:** `WARN` (accepted residual; no data loss; owner M4/final).
- **Location:** `Sources/superwhisper/DictationController.swift:438-439` (record, then retire/cancel guard before insertion/output), `:456-470` (`shutdown` publishes `.cancelled`), `Sources/superwhisper/AppStore.swift:165-170` (fold only on accepted terminal).
- **Evidence:** new regression test `Tests/EchoTests/MainPageRuntimeTests.swift:488-531` drives the real
  `DictationController` with an injected suspending `recordTranscript`; it calls `shutdown()` mid-save, releases the
  seam, and asserts insertion output is empty, the only published outcome is `.cancelled`, the audio file is removed,
  the store contains exactly one `"mid-save cancellation"` entry, and a second store instance reloads it. The test
  passed (`Executed 1 test, with 0 failures`; suite 19/19). This reproduces the M2-001 condition without sleeps
  (`SuspendingRecordGate` continuations).
- **Spec judgment:** consistent with R-003/§4.4/SD-006. The save began while the session was live and had reached the
  output stage (transcription returned non-empty before shutdown); R-003's prohibition covers only sessions
  cancelled/retired **before** the output stage. Suppressing insertion and the `.output` terminal after retirement is
  the correct cancellation behavior, and no rollback of the committed entry is invented (the store is authoritative;
  the next `historyLoaded` recovers it). `.cancelled` is a terminal *cancellation* update, not a saved-output
  terminal; the report's M2 wording "no terminal output" should be read precisely as "no `.output`".
- **Impact:** no data loss; the just-saved transcript can be absent from the History tab until relaunch. M2-001's
  correction allowed either consumer reconciliation or documenting reload-only visibility; M3 added the test but no
  reconciliation/documentation. **Owner: M4/final.** This does not fail G4 (G4 covers tab/tiles/runtime effects, not
  this M2 pipeline edge).

### M3-003 — `WARN` (carried M2-002): a rejected late terminal is not folded; a committed entry can be absent from state until reload

- **Category:** `WARN` (accepted residual; no corruption/data loss; owner M4/final).
- **Location:** `Sources/superwhisper/AppStore.swift:165-170` (fold only when `state.dictation.latest == update`), `Sources/superwhisper/SetupState.swift:188-208` (generation/sequence/session guard), `Sources/superwhisper/TranscriptionHistory.swift:65-73` (idempotent insert).
- **Evidence:** new regression test `Tests/EchoTests/MainPageRuntimeTests.swift:533-568` seeds two real store
  entries, sends an accepted terminal (`sequence=5`) and then a late terminal (`sequence=4`) carrying the committed
  entry; state keeps only the accepted entry, the late update is rejected, status/condition are uncorrupted
  (`entries == ["accepted entry"]`, `.readable`, `statusText == nil`, dictation status still "inserted at the cursor"),
  then a real `historyStore.load()` (`historyLoaded`) recovers `["late committed entry", "accepted entry"]`. Passed
  individually and in the 19/19 suite.
- **Spec judgment:** consistent with T-004's accepted-update fold and SD-008; the spec does not require folding a
  sequence/session-rejected update. The store is authoritative and the projection deduplicates by id. The residual is
  the same store/state divergence class as M3-001 but caused by the sequence guard rather than Clear; no corruption.
- **Impact:** a saved tile can be missing from the History tab until reload. **Owner: M4/final** (consider folding a
  committed `.saved` by id even when the update is rejected, or a reload/reconcile policy; add a negative test if the
  behavior changes). M3's G4 is not blocked by this M2 residual.

### M3-004 — `WARN` (carried M2-003): the removed clipboard-fallback promise still appears in the setup UI and docs; M4/G10 owns removal

- **Category:** `WARN` (explicitly deferred to M4 by the approved milestone chunking; no M3 UI/doc change expected).
- **Location:** `Sources/superwhisper/UI/EchoWindowController.swift:203` ("Clipboard-only output may still be
  available."); `README.md:15,45`; `docs/SETUP.md:25,205`; `docs/troubleshooting-permissions.md:33` (verified still
  present in the working tree). M3's diff contains no docs/README/SETUP/troubleshooting change, as required by the
  M3 scope.
- **Impact:** between M3 and M4 the setup page/docs still advertise a fallback that no longer exists — a misleading
  textual inconsistency, not an M3 behavior regression. **Owner: M4** (T-010/G10). This is a carried residual and is
  not a reason to block M3.

### M3-005 — `NIT`: copy identity is text-keyed and the completion payload is optional; acceptable local compatibility-boundary choice, no observable text difference

- **Category:** `NIT` (behavior preserved; §6 non-normative; owner M4/final if per-tile identity is ever needed).
- **Location:** `Sources/superwhisper/AppStore.swift:76` (`historyCopyCompleted(TranscriptionHistoryEntry?, Bool)`),
  `:99-102` (reducer emits `.copyHistoryText(entry.text)` and ignores the completion entry),
  `Sources/superwhisper/MainPageRuntime.swift:353-362` (re-resolves `first(where: { $0.text == text })`),
  `Tests/EchoTests/MainPageRuntimeTests.swift:395-439` (duplicate-text/stale/sink-failure test).
- **Judgment:** §6 explicitly says "Non-normative names; they define the compatibility boundary the implementation
  and tests must share", and §4's preamble permits local shape changes while observable contracts/traces stay true.
  F-004/SD-012/R-009 require exactly one sink write with the clicked tile's full text and a completion status; the
  implementation resolves before writing, writes exactly `entry.text` once, completes a miss with failure status, and
  surfaces sink failure. With duplicate texts the resolved entry may be the newest same-text entry rather than the
  clicked id, but the copied bytes are identical and the reducer ignores the payload; the M1R2-003 duplicate-text
  warning's observable impact is nil. The optional is therefore **not** a `CODE_BLOCKER` or
  `SPEC_CHANGE_REQUESTED`; it is a minor type-level weakening of an already-non-normative sketch. If per-tile status
  or identity is later required, carry the entry id through the effect/event instead of re-resolving by text.
- **Owner:** M4/final (optional cleanup).

### M3-006 — `NIT`: the "render performs no I/O" test evidence is partial; only the tile-identity check is a strong behavioral proof

- **Category:** `NIT` (test-evidence strength; source audit establishes the contract).
- **Location:** `Tests/EchoTests/MainPageViewTests.swift:708-753`; `Sources/superwhisper/UI/HistoryPageView.swift:34-54`; `Sources/superwhisper/UI/EchoWindowController.swift:126-133`.
- **Analysis:** the `===` identity assertions are real: `rebuildTiles` removes and recreates tile/text views
  (`HistoryPageView.swift:134-146,148-196`), so an unexpected rebuild changes object identity. The callback ledger
  (`onCopy`/`onClear`/`onMainTabChanged`) is real: a render-triggered action would append. But
  `FileManager.default.fileExists(atPath:)` and `contentsOfDirectory == []` prove only that render did not **create**
  a file in the watched empty directory; they cannot detect a read (reading a nonexistent path also passes). The view
  test never injects the store/sink/pasteboard, so the no-I/O claim is structural rather than call-ledger-proven. The
  independent source audit is the actual proof: `HistoryPageView` imports only AppKit, `render` touches only
  `projection` values (`:34-54`), and `EchoWindowController.render`/`HistoryPageView` contain no file/store/pasteboard
  access; `NSPasteboard` remains only in `AppDelegate`/`MainPageRuntime` (G9). The claim "render never creates or
  reads the history file" in the test message is therefore stronger than the assertion.
- **Correction / carry:** if stronger regression evidence is wanted, add a source-level no-I/O assertion or a
  render harness with injected file/store/pasteboard spies; do not treat the current `fileExists` check as proof of
  no reads. **Owner: M4/final (test-strength only).**

### M3-007 — `NIT`: the T-006 source/compile-shape audit's negative checks are formatting-sensitive

- **Category:** `NIT` (test-strength; the absence holds by inspection).
- **Location:** `Tests/EchoTests/MainPageRuntimeTests.swift:570-613` (`testProductionControllerCompositionRequiresHistoryStoreBySourceAudit`); `Sources/superwhisper/DictationController.swift:261-279` (store-backed `.live`), `:320-335` (store-backed convenience init).
- **Analysis:** the positive `contains` assertions pin exact source formatting, and the negative assertions
  `contains("func live(transcribe:")` / `contains("init(transcribe:")` would not match a store-less declaration split
  across lines (e.g. `func live(\n        transcribe:`). My source read confirms no store-less production factory or
  init exists (`grep -n 'init('` shows only the typed convenience init, dependency init, and `.live`; the `.live`
  requires `historyStore`), so T-006's intent is met. The test can become brittle on a pure reformat and is not an
  airtight compile-shape proof. **Owner: M4/final** if strengthened; no M3 behavior impact.

No other findings. No `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED`.

## Diff integrity and scope

`git status --porcelain -uall` shows exactly the expected M3 paths and nothing else:

| Status | Path |
|---|---|
| `M` | `Sources/superwhisper/AppDelegate.swift` (+3 lines) |
| `M` | `Sources/superwhisper/AppStore.swift` (+3/−1; disclosed `historyCopyCompleted` payload widening) |
| `M` | `Sources/superwhisper/MainPageRuntime.swift` (+9/−5; copy effect resolve-before-write) |
| `M` | `Sources/superwhisper/UI/EchoWindowController.swift` (+45/−12; tab strip/history page) |
| `M` | `Tests/EchoTests/MainPageRuntimeTests.swift` (+258/−1; additive tests + `copySucceeds` fixture knob) |
| `M` | `Tests/EchoTests/MainPageViewTests.swift` (+181/−0; additive tests) |
| `??` | `Sources/superwhisper/UI/HistoryPageView.swift` (new, 220 lines; read in full) |

`git diff HEAD --stat`: 6 files, 499 insertions, 19 deletions; plus the 220-line new file. `git diff --cached --stat`
is empty; `git ls-files --others --exclude-standard` is only the new source. `git diff HEAD --stat -- Package.swift
docs .hai README.md AGENTS.md devlogs.md Sources/superwhisper/DictationController.swift
Sources/superwhisper/TranscriptionHistory.swift Sources/superwhisper/UI/EchoMainMenu.swift
Sources/superwhisper/UI/RecordingHudController.swift` is empty.

- **No** docs/README/SETUP/AGENTS/devlogs/spec/`.hai`/`Package.swift` changes (M4/G10 scope).
- **No** changes to `DictationController.swift`, `TextPaster`, `TranscriptionHistory.swift`, `EchoMainMenu.swift`,
  `RecordingHudController.swift`, or other M1/M2 accepted files.
- The only accepted-contract delta beyond the new UI is the disclosed `AppStore.historyCopyCompleted` optional
  payload (`AppStore.swift:76`); §5 F-004/SD-012/R-009 observable behavior is preserved (see M3-005).
- `EchoWindowController`'s setup refactor is limited to moving the existing `scroll` local into `setupScroll`,
  preserving `setup-page`/`setup-scroll`/`setup-column`/cards/ready-hint and the 640×560 `contentMinSize` and
  `defaultContentSize` (`EchoWindowController.swift:102,112,302-333,410`).
- `HistoryPageView.swift` was read fully: 220 lines, AppKit only, no store/pasteboard/file I/O, identifiers and
  accessibility labels on every control, tile map keyed by button object identity, full-text labels.

## Contract trace coverage for M3

| Requirement / contract | Verdict | Evidence |
|---|---|---|
| §5 F-003 / SD-010 / R-006 / UC-010: two-segment tab, default Setup, user action dispatches, render never dispatches, setup remains intact, no third page/recording content | **PASS** | `EchoWindowController.swift:49-58,126-133,293,302-321`; `AppStore.swift:88-90`; `HistoryPageView.swift:34-54`; `MainPageViewTests.swift:755-790` (2 segments, labels, selected 0, render ledger empty, selector sends `.setup`/`.history`, no extra segments); `testConstructor...:8`, `testNativeHeading...:367`, `testLongKey...:326` pass |
| §5 F-003 / SD-011 / R-001/R-002 / UC-005: newest-first tiles, full wrapped non-editable/non-selectable text, localized time, per-tile Copy, count, status | **PASS** | `HistoryPageView.swift:134-197`; `MainPageViewTests.swift:610-673` (tile order `[newest, older]`, full long/Unicode text equality, `isEditable=false`, `isSelectable=false`, `maximumNumberOfLines=0`, `.byWordWrapping`, formatted time, count "2 of 1000", Copy enabled/click dispatches older); store order is M1 `TranscriptionHistoryStore` |
| §5 F-004 / SD-012 / R-009 / UC-007 / M1R2-003: copy resolves before write, exactly one sink call with that entry's text, miss no write + completion, sink failure surfaced, no UI pasteboard | **PASS with NIT M3-005** | `MainPageRuntime.swift:353-362`; `AppStore.swift:76,99-102`; `MainPageRuntimeTests.swift:395-439` (one `["duplicate text"]`, miss keeps sink empty + `copyFailed`, sink failure surfaces, no store mutation, after-shutdown no sink); `MainPageViewTests.swift:660-665` (view only callback); G9 `NSPasteboard` only AppDelegate/MainPageRuntime |
| §5 F-005 / SD-009 / R-004 / UC-006 / SR3-002: Clear enabled only for readable non-empty, awaits `clearAll`, empties file/state on success, failure keeps entries + status, idempotent second clear, unreadable never overwritten | **PASS sequential; WARN M3-001 for concurrent terminal** | `HistoryPageView.swift:37`; `MainPageViewTests.swift:687,701` (disabled empty/unreadable); `MainPageRuntimeTests.swift:441-486` (state/file empty, version 1 empty document, second clear status, corrupt clear failure keeps bytes, `clearFailed`); `AppStore.swift:94-98`; `TranscriptionHistory.swift:75-86`; M1 reducer failure-keeps-entries tests remain |
| §5 F-006 / R-005: launch/load before first render, snapshot including `fileURL` in state, History shows entries/empty/unreadable, no rewrite/pasteboard | **PASS (M2 test + M3 consumer)** | `MainPageRuntime.swift:96-101`; `MainPageRuntimeTests.swift:319-349` (M2 `testLaunchLoadsHistoryBeforeMonitoring`, first render entries/fileURL, monitors 0); M3 view renders the projection's `fileURL` in `HistoryPageView.swift:42-46`; `testHistoryTabEmpty...:694-704` proves run-owned path not default |
| §5 F-008 / R-010: unreadable banner names the resolved path, count hidden, Clear disabled, no overwrite | **PASS** | `HistoryPageView.swift:35-48`; `MainPageViewTests.swift:694-701`; runtime corrupt clear test `MainPageRuntimeTests.swift:478-483` preserves bytes |
| §5 F-009 / R-011: Setup default/present, cards/ready-hint identifiers, 640×560 scroll/layout, HUD, close, no Speak UI, EchoMainMenu untouched | **PASS** | `EchoWindowController.swift:102,112,302-333`; `MainPageViewTests.swift:8-25,326-370` pass; `WindowLifecycleTests` 11/11; `EchoMainMenuTests` 4/4; no diff to HUD/menu; `MainPageViewTests.swift:669-674` scans for Speak/Services/Start-dictating |
| §10.1 T-005 (extended `MainPageViewTests`) | **PASS** | Four new names at `MainPageViewTests.swift:610,675,708,755`; all individually 1/0 and suite 20/0; baseline 16 names retained |
| §10.1 T-006 (extended `MainPageRuntimeTests`) | **PASS** | `MainPageRuntimeTests.swift:395,441,570` (copy/clear/source audit) plus M2 `testProductionRecordSeam...:298` and `testLaunchLoads...:319`; suite 19/0; new M2-001/2 tests at `:488,533` also pass |
| §12 G4 (consumers done gate) | **PASS** | `swift test --filter 'EchoTests.MainPageViewTests'` 20/0; `...MainPageRuntimeTests'` 19/0; full 316/0/0; layout tests at 640×560 pass |
| M1R2-003 (copy order/miss/duplicate/stale) | **PASS with NIT M3-005** | resolve-before-write + miss completion + duplicate/stale/sink-failure tests; text identity limitation noted |
| M2-001 / M2-002 (owners M3) | **Regression tests added; behavior residual WARN M3-002/M3-003** | `MainPageRuntimeTests.swift:488-531,533-568`; consistent with R-003/§4.4/SD-006; store authoritative |
| M2-006 (source/compile-shape audit) | **PASS with NIT M3-007** | `MainPageRuntimeTests.swift:570-613`; no store-less production init by source read |
| M2-003 (docs fallback) | **M4/G10** | carried WARN M3-004; no M3 docs change by design |
| T-007 reviewer-owned integration | **Not authored (correct)** | no `testUC001...`/`UC002...`/`UC003...`/`UC006...`/`UC008...`/`UC011...`/`UC013...` methods in `Tests/EchoTests`; M4 owns |
| §7 SD-010/SD-011/SD-012 | **PASS** | two-segment `NSSegmentedControl`; transient `MainTab`; tiles/identifiers/accessibility; copy event→effect→injected sink; render I/O-free (source audit) |
| §4.2/§4.3 I/O/state ownership | **PASS** | projection transient, fileURL from snapshot; runtime owns effects; view no domain state; status persists across tabs; no reducer I/O |

## Tab consumer details

- `main-tab-selector` is an `NSSegmentedControl(labels: ["Setup", "History"], trackingMode: .selectOne)` with
  `segmentDistribution = .fillEqually`, `selectedSegment = 0`, identifier/accessibility label set in the lazy
  initializer (`EchoWindowController.swift:49-58`). Exactly two segments; no third.
- `render` computes `showingSetup = state.selectedMainTab == .setup`, sets `tabSelector.selectedSegment` (0/1),
  `setupScroll.isHidden = !showingSetup`, `historyPage.isHidden = showingSetup`, then
  `historyPage.render(state.history)` (`:126-133`). Programmatic selection does not send the action; the test's
  `tabs.isEmpty` assertions after both renders confirm render never dispatches (`MainPageViewTests.swift:768-781`).
- `tabPressed` reads `tabSelector.selectedSegment == 1 ? .history : .setup` and only then calls
  `onMainTabChanged` (`:293`); `EchoAppDelegate` wires it to `runtime.send(.mainTabChanged($0))`
  (`AppDelegate.swift:65`); the reducer sets `state.selectedMainTab` and returns no effects (`AppStore.swift:88-90`).
- Setup content remains the same `contentView` with `setup-page`, and `setupScroll` retains `setup-scroll`; the
  document column/cards/`ready-hint` are untouched (`:302-333,410`); `contentMinSize = 640×560` and
  `defaultContentSize()` are unchanged (`:102,112`). The only visible structural change is the tab strip above the
  setup scroll; baseline 640×560/700 scrollable-layout tests pass.
- History selection shows the additive `history-page` and hides `setup-scroll`; no recording content is introduced,
  no recording state drives a page, and the HUD remains untouched (no diff to `RecordingHudController`).
- No Speak/Services/Start-dictating control: the test scans all `NSButton`s (`MainPageViewTests.swift:669-674`);
  the new view has none; `EchoMainMenu` is unchanged.

## Tile/history page details

- `HistoryPageView.render` updates count (`"\(count) of \(cap) entries"`), hides count on unreadable, enables Clear
  only when `condition == .readable && !entries.isEmpty` (`HistoryPageView.swift:35-37`), shows `statusText` when
  non-empty, shows the unreadable banner with `projection.fileURL.path`, hides empty/tiles on unreadable, and hides
  empty when entries exist (`:38-48`).
- Tiles are built in projection order (newest-first; the store sorts/loads newest-first and `HistoryProjection.record`
  inserts first); each tile has `history-time-<id>`, `history-copy-<id>`, `history-text-<id>`, and `history-tile-<id>`
  identifiers plus accessibility labels (`:148-196`). Text is a wrapping `NSTextField` with
  `isEditable = false`, `isSelectable = false`, `maximumNumberOfLines = 0`, `.byWordWrapping` (`:159-166`).
- Tiles rebuild only when the entry-id signature changes: `tileSignature: [UUID]` is compared before
  `rebuildTiles` (`:50-53,134-146`). The view test asserts `===` identity across two renders with the same ids and
  different identity after a changed id list, and that the old tile is disposed (`MainPageViewTests.swift:708-753`).
  This is a real behavioral check (rebuild replaces views).
- Every new control/label uses `identify` (identifier + `setAccessibilityLabel`) or explicit identifier +
  `setAccessibilityLabel` for the scroll view (`HistoryPageView.swift:57-75,93-94,153,157,166,182,206-209`);
  `main-tab-selector` does too (`EchoWindowController.swift:54`).
- Empty state label is non-empty and visible only when readable/empty; unreadable banner names the run-owned
  projection path and not `TranscriptionHistoryStore.defaultFileURL`; count hidden; Clear disabled. Both states are
  asserted in `testHistoryTabEmptyAndUnreadableStatesDisableClear` (`MainPageViewTests.swift:675-706`).
- No Speak/Services/Start-dictating; no store/file/pasteboard access in the view; no `NSPasteboard` in Tests.

## Copy and clear consumers

### Copy (M1R2-003)

- The reducer emits exactly `.copyHistoryText(entry.text)` on `.historyCopyRequested` and no other effect
  (`AppStore.swift:99-100`); `.historyCopyCompleted` updates only status via `completeCopy` (`:101-102`,
  `TranscriptionHistory.swift:87-89`).
- The runtime resolves the entry from current state **before** the sink write, makes exactly one
  `copyTextToPasteboard(entry.text)` call, and sends a completion with `true/false`; if no entry matches it sends
  `.historyCopyCompleted(nil, false)` and never touches the sink (`MainPageRuntime.swift:353-362`).
- Evidence: `testCopyEffectWritesExactlyTheTileTextThroughInjectedSink` (`MainPageRuntimeTests.swift:395-439`)
  seeds duplicate text, asserts one sink write and `copySucceeded`, sends an unprojected entry and asserts sink empty +
  `copyFailed`, makes the sink return false and asserts the failure is surfaced, and after `shutdown()` asserts both
  a clear and copy never reach the store/sink. Passed (1/0 individually; suite 19/0).
- Remaining NIT M3-005: duplicate texts resolve the first same-text entry, not necessarily the clicked id; the bytes
  are identical and the reducer ignores the completion entry, so the observable F-004/R-009 contract holds. The
  optional completion payload is an acceptable local choice under non-normative §6; no normative contradiction.
- The view itself never writes the pasteboard: `HistoryPageView.copyPressed` only calls `onCopy?(entry)`
  (`HistoryPageView.swift:199-202`), and `onHistoryCopy` is wired through the delegate to the runtime
  (`AppDelegate.swift:66`).

### Clear

- The reducer emits `.clearHistory` (`AppStore.swift:94-95`); the runtime awaits `historyStore.clearAll()` and sends
  `.historyCleared(result)` from a scheduled main-actor task (`MainPageRuntime.swift:348-352`); the reducer empties
  entries/condition/status or keeps entries and sets `clearFailed` (`TranscriptionHistory.swift:75-86`).
- `testClearEffectEmptiesStoreAndState` (`MainPageRuntimeTests.swift:441-486`) asserts state empty, condition
  readable, `HistoryStatusText.cleared`, a real `{version:1, entries:[]}` document, idempotent second clear, and, on
  an unreadable file, condition/status/entries unchanged and the corrupt bytes preserved. Passed.
- Clear disabled empty/unreadable is implemented at `HistoryPageView.swift:37` and asserted at
  `MainPageViewTests.swift:687,701` (SR3-002 satisfied).
- After `shutdown()`, `runtime.send` is guarded (`MainPageRuntime.swift:119-120`) and the test asserts a clear/copy
  after shutdown never reaches the store/sink (`MainPageRuntimeTests.swift:429-437`).
- The concurrent-clear/terminal ordering residual is M3-001; the sequential F-005 contract passes.

## `AppStore.historyCopyCompleted` payload widening — judgment

The builder changed `case historyCopyCompleted(TranscriptionHistoryEntry, Bool)` to
`case historyCopyCompleted(TranscriptionHistoryEntry?, Bool)` (`AppStore.swift:76`) to express "no resolved text, no
sink write" on a copy miss. §6 is explicitly **non-normative** ("Non-normative names; they define the compatibility
boundary the implementation and tests must share"), and §4's preamble permits local shape changes while observable
contracts, identifiers and traces stay true. F-004/SD-012/R-009 require: exactly one sink write with the tile's full
text; the completion status surfaced; no other pasteboard write. The optional only adds a nil case for a miss that
performs **no** write; the reducer still derives status from the Bool (`AppStore.swift:101-102`), and existing
non-optional test call sites remain source-compatible. No normative requirement fixes the event payload or the
optionality. I therefore judge this an **acceptable local compatibility-boundary choice (NIT M3-005)**, not a
`CODE_BLOCKER` or `SPEC_CHANGE_REQUESTED`. A dedicated `.historyCopyMissed` event or carrying the entry id through
`.copyHistoryText` would be clearer if per-tile identity/status is later needed, but neither is required by the
approved contract.

## Test integrity

### Method-name preservation

- Baseline at `c1053c5`: **269** unique `func test…` names.
- M1 start `90734d9`: **298**; M2 accepted `5792c08`: **307**; current working tree: **316**.
- `comm -23` for baseline/M1/M2 names vs current: **zero missing** in all three sets.
- Exactly nine M3 additions (`comm -13`), all expected:
  `testHistoryTabShowsNewestFirstTilesAndCopyButtons`, `testHistoryTabEmptyAndUnreadableStatesDisableClear`,
  `testHistoryRenderPerformsNoIOAndRebuildsOnlyWhenEntriesChange`,
  `testTabSelectorDefaultsToSetupAndDispatchesOnlyOnUserAction`,
  `testCopyEffectWritesExactlyTheTileTextThroughInjectedSink`, `testClearEffectEmptiesStoreAndState`,
  `testMidSaveCancellationRecoversCommittedEntryOnNextLoad`,
  `testRejectedLateTerminalUpdateCannotCorruptStateAndRecoversOnNextLoad`,
  `testProductionControllerCompositionRequiresHistoryStoreBySourceAudit`.
- No T-007 reviewer-owned method names were authored (grep for all seven `testUC…` names: none).

### Diff of existing tests

`git diff HEAD -- Tests/EchoTests/MainPageViewTests.swift` has **zero removed lines** (181 additions only).
`git diff HEAD -- Tests/EchoTests/MainPageRuntimeTests.swift` has exactly **one removed line**, the disclosed
`MainPageFixture` sink closure replaced by `return copySucceeds` (`:701`), plus `var copySucceeds = true` (`:619`);
all remaining changes are additive test methods/helpers. No baseline test assertion, scenario, or name was changed,
deleted, renamed, skipped, disabled, or moved. The builder's claim of "additive only + one fixture knob" is confirmed.

### Skip/sleep/bypass audit

- No `XCTSkip`, `XCTExpectFailure`, `sleep(`, `Thread.sleep`, or `usleep` in any M3-added test/source hunk
  (`git diff HEAD -- Tests | grep '^+'` scan: none; new `HistoryPageView.swift`: none).
- The only `XCTSkip` in the touched suites is the pre-existing no-screen guard at
  `MainPageViewTests.swift:32`; it did not trigger on this machine (the test passed; no skip line in the full log).
  This is baseline behavior, not an M3 bypass.
- No `#if` test guards, no `.only`, no `try?`-weakened assertions in the new tests; the source-audit test uses direct
  `XCTAssertTrue/False`.
- Full log has no `skipped`/`XCTSkip` line and zero failures; `Executed 316 tests, with 0 failures (0 unexpected)`.

### Are the new tests real behavior tests?

- View tests instantiate the actual `EchoWindowController` and actual `HistoryPageView` offscreen; the window is
  never shown (`XCTAssertFalse(controller.window?.isVisible)`), and they drive actual controls/clicks
  (`MainPageViewTests.swift:610-790`).
- Runtime tests use the actual `MainPageRuntime`, a real `TranscriptionHistoryStore` over `TestPaths` run-owned URLs,
  and a spy `copyTextToPasteboard` (`MainPageRuntimeTests.swift:395,441,533`). `testMidSave...` uses the actual
  `DictationController` with injected dependencies and a suspending real record seam (`:488`). The source-audit test
  reads the real worktree sources (`:570`).
- No real pasteboard (`grep -rn NSPasteboard Tests/EchoTests` → none), no mic/TCC/login/provider/network/user-dir
  access in the new tests: all I/O is injected; `ECHO_TEST_ROOT` pointed at
  `logs/hai-build-loop/INT-018/m3-review-r1/echo-test-root` and `TestPaths` confined fixture paths there. The
  `testProductionControllerComposition...` read is worktree-source-only.
- The render test uses `===` identity and a callback ledger, not just a mock; its limitations are NIT M3-006.
- Each of the nine new tests was run individually: all `Executed 1 test, with 0 failures`. The suites were also run:
  view 20/0, runtime 19/0.

### Source-audit test (T-006)

`testProductionControllerCompositionRequiresHistoryStoreBySourceAudit` (`MainPageRuntimeTests.swift:570-613`)
asserts the store-backed `.live`/convenience-init signatures, the absence of a store-less `func live(transcribe:` /
`init(transcribe:` spelling, the single production construction in `MainPageRuntime.live()`, and the store/sink
composition. My independent source read confirms `DictationController.swift:261-279,320-335` require
`historyStore`, `DictationDependencies.recordTranscript` is non-optional (`:211`), and
`MainPageRuntime.swift:495-505` passes the same store instance. The negative checks are formatting-sensitive (NIT
M3-007), not behaviorally wrong.

## Preservation

- `swift test --filter 'EchoTests.WindowLifecycleTests'`: **11 executed, 0 failures**. The retained lifecycle tests
  cover the shared manual/login main window, close/reopen, Quit retirement/cleanup, actual controls/store effects,
  permission refresh, and refresh retirement.
- `swift test --filter 'EchoTests.MainPageViewTests'`: **20 executed, 0 failures**, including the baseline
  `testConstructorBuildsRetainedSetupWithoutPresentingAWindow`, `testDefaultWindowFitsTheVisibleFrameAndIsCentered`,
  `testLongKeyAndDynamicCopyStayInsideScrollableMinimumLayout`, and
  `testNativeHeadingAndGroupedColumnAreCenteredAtMinimumAndDefaultWidthsBlockedAndReady` (640×560/700 layout). The tab
  strip did not break the scrollable setup layout.
- `swift test --filter 'EchoTests.EchoMainMenuTests'`: **4 executed, 0 failures**; `EchoMainMenu.swift` has no diff.
- `RecordingHudController.swift`, `EchoMainMenu.swift`, setup cards/ready-hint, and the HUD path are untouched; no
  Speak UI appears in the new page (test scan) and `DEC-034` remains satisfied.
- Full suite **316/316, 0 failures**; all baseline/M1/M2 names present.

## Gates (run by me; cwd = worktree; `ECHO_TEST_ROOT=$PWD/logs/hai-build-loop/INT-018/m3-review-r1/echo-test-root`)

| Gate | Command | Result | Evidence |
|---|---|---|---|
| G0 identity | `python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root $PWD` | rc 0; identity matched; `source_changes: []` | `m3-review-r1/g0-worktree-verify.log` |
| G0 state | `cd .hai && npm run validate-state -- state.yaml` | rc 0; `valid: 15 intents, 64 decisions, …` | `m3-review-r1/g0-validate-state.log` |
| G0 hashes | `shasum -a 256 .hai/state.yaml docs/transcription-history-spec.md` | state `02aacad05d…`; spec `67b2871176…`; `captured_through: seq-1482` | `m3-review-r1/hashes.log` |
| G1 compile | `swift build` | rc 0; `Build complete! (0.17s)` | `m3-review-r1/g1-build.log` |
| G4 view | `swift test --filter 'EchoTests.MainPageViewTests'` | rc 0; **20 executed, 0 failures** | `m3-review-r1/g4-MainPageViewTests.log` |
| G4 runtime | `swift test --filter 'EchoTests.MainPageRuntimeTests'` | rc 0; **19 executed, 0 failures** | `m3-review-r1/g4-MainPageRuntimeTests.log` |
| G2 state | `swift test --filter 'EchoTests.MainPageStateTests'` | rc 0; **20 executed, 0 failures** | `m3-review-r1/g4-MainPageStateTests.log` |
| G2 flow | `swift test --filter 'EchoTests.AppStoreFlowTests'` | rc 0; **22 executed, 0 failures** | `m3-review-r1/g4-AppStoreFlowTests.log` |
| Preservation lifecycle | `swift test --filter 'EchoTests.WindowLifecycleTests'` | rc 0; **11 executed, 0 failures** | `m3-review-r1/g4-WindowLifecycleTests.log` |
| Preservation menu | `swift test --filter 'EchoTests.EchoMainMenuTests'` | rc 0; **4 executed, 0 failures** | `m3-review-r1/preservation-EchoMainMenuTests.log` |
| Discovery | `swift test list \| grep -c 'EchoTests\.'` | **316** (269 baseline + 29 M1 + 9 M2 + 9 M3) | `m3-review-r1/test-list.log`, `discovery-count.txt` |
| Full suite | `swift test` | rc 0; **316 executed, 0 failures (0 unexpected), 0 skips** | `m3-review-r1/full-test.log` |
| New tests individually | nine `swift test --filter 'EchoTests.<suite>/<method>'` runs | rc 0 each; **1 executed, 0 failures** each | `m3-review-r1/new-*.log` |
| G9 clipboard | `grep -rl 'NSPasteboard' Sources/superwhisper` | exactly `AppDelegate.swift`, `MainPageRuntime.swift` | `m3-review-r1/g9-audit.log` |
| G9 tests clipboard | `grep -rn 'NSPasteboard' Tests/EchoTests` | no matches (rc 1 expected) | same |
| G9 vocabulary | `grep -rn 'copiedToClipboard\|clipboard_only\|cmdv_fallback\|copyToClipboard\|pasteWithCommandV' Sources Tests` | no matches (rc 1 expected) | same |
| G9 NSText/menu | `grep -rn 'NSText\.' Sources/superwhisper`; filtered/programmatic invocation greps | only `EchoMainMenu.swift:92,97,102,107`; filtered/menu-invocation greps empty | same |
| G9 added catch | `git diff HEAD -U0 -- Sources/superwhisper \| grep '^+…catch'`; same for Tests; new untracked source | all empty (rc 1 expected) | same |
| G9 baseline catch | `grep -rnE '\bcatch\b' Sources/superwhisper`; Tests | 7 pre-existing source catches; 2 pre-existing test catches (`VertexAuthTests.swift:236,238`) | `m3-review-r1/catch-baseline.log` |
| Scope | `git status --porcelain -uall`; `git diff HEAD --stat`; `git diff --cached --stat`; `git ls-files --others --exclude-standard` | exactly 6 M + 1 new; no docs/.hai/package; no staged; only new source untracked | `m3-review-r1/scope.log` |
| Commit/push | `git rev-parse HEAD`; `git rev-parse @{u}`; `git rev-list --left-right --count HEAD...@{u}` | HEAD = upstream `5792c08`; `0 0`; no commit/push | `scope.log` |
| Source checkout | `git -C /Users/rawhad/1_Projects/personal_projects/superwhisper status --porcelain -uall` | 0 lines | `scope.log` |
| Race probe | `swiftc -I .build/debug/Modules …probe-clear-terminal.swift $(ls .build/debug/Echo.build/*.o \| grep -v AppDelegate.swift.o) -o …probe`; run | compile 0; run 0; output quoted in M3-001 | `m3-review-r1/probe-clear-terminal.*` |

Builder logs under `logs/hai-build-loop/INT-018/m3-builder/` independently agree on the gate counts (G1 rc 0, view
20, runtime 19, state 20, flow 22, lifecycle 11, full 316, discovery 316, G9 two `NSPasteboard` files, 7 source
catches). I did not rely on them; every result above was rerun by me. The builder's `g9-audit.log` does not list the
two pre-existing test catches from SR3-003; my `catch-baseline.log` records them (M4/G9 disclosure completeness, not
a behavior defect).

## Authority and workspace

- `worktree.py verify` rc 0; source_root/worktree_root/branch/base match the handoff; **`source_changes: []`**.
- `.hai/state.yaml` regex sha `02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`; spec
  `67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408`; `captured_through: seq-1482`; validator
  rc 0; no `.hai`/spec diff.
- The tab is authorized by `DEC-061` (`.hai/state.yaml:897`), the Copy button by `DEC-069` (`:912`), history replacing
  the clipboard-only fallback by `DEC-068` (`:906`), setup/HUD/no-third-state-page by `DEC-030/DEC-035/DEC-036`
  (`:695,710,715`), and no Speak UI by `DEC-034` (`:767`). The spec's §2.3/§8 resolution of DEC-061 vs INT-009's
  two-view wording is accepted as the later/specific decision; the implementation introduces a user-navigated tab,
  not a third state-driven page or recording surface.
- No commit, push, release, install, TCC/login mutation, live provider call, PR or GitHub issue mutation was made by
  this review. The source checkout remains clean; nothing is staged; HEAD equals upstream; no non-log untracked
  artifacts exist outside `logs/`.

## Observations (not M3 findings)

- The spec file's own line 3 still reads "Status: **AWAITING_INDEPENDENT_REVIEW; not spec-approved**", while the
  approved handoff `docs/evidence/INT-018/spec-approved.json` records `SPEC_APPROVED` with the same spec SHA and
  reviewer r3 PASS. This is pre-existing/unchanged and out of M3 scope; M4/G12 should cite the handoff, not treat the
  writer's status line as approval.
- Builder `g9-audit.log` omits the SR3-003 two-pre-existing-test-catch baseline listing; my `catch-baseline.log`
  supplies it. M4/G9 should include it in the final disclosure.
- M3-001's probe uses the real `AppStore`; it proves the reducer's state outcome for the late-terminal event order. The
  runtime reachability is established by the separate main-actor Task at `MainPageRuntime.swift:290` and the separate
  clear continuation at `:348-352`, not by the probe alone. No test was added (the reviewer may not edit product
  tests); M4 can add the regression test.

## Reviewer file-edit confirmation

I wrote only:
`logs/hai-build-loop/INT-018/m3-review-r1.md` (this report) and evidence files under
`logs/hai-build-loop/INT-018/m3-review-r1/` (including gate logs, name-set evidence, the clear/terminal probe source,
binary, and output). I edited **no** file under `Sources/`, `Tests/`, `docs/`, `.hai/`, `Package.swift`, `README.md`,
`AGENTS.md`, `devlogs.md`, or the spec. `git status --short` after review still shows exactly the seven M3 paths and
nothing else; source checkout remains clean.

## Verdict rationale

`PASS_WITH_WARN`: all M3 required gates (G4 view/runtime, G1 compile, full suite, discovery, preservation,
clipboard/scope audits) pass, the approved contract is implemented, and the test-integrity/preservation requirements
hold. The WARNs are: one new cross-event ordering residual between Clear and an in-flight dictation terminal
(M3-001), two accepted M2 pipeline residuals now covered by regression tests (M3-002/M3-003), and the M4-scope docs
residual (M3-004). None is a `CODE_BLOCKER`, `SPEC_CHANGE_REQUESTED` or `HAI_CHANGE_REQUESTED`; the store remains
authoritative, no data is lost, and M3's done gate plus preservation pass. M4/final owns the residuals and the NIT
cleanups.
