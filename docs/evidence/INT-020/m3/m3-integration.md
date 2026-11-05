# Integration evidence: M3 (INT-020 dictation shortcut)

Reviewer-owned, offline only. All raw logs are under
`logs/hai-build-loop/INT-020/m3-review-r1-tests/`; nothing here is copied from a builder report.

## Environment

- Workspace: source_root `/Users/rawhad/1_Projects/personal_projects/superwhisper`;
  worktree_root `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`;
  branch `hai/INT-020-dictation-shortcut`; base_commit `9a268e5442a35285aad2f26ac46689427d019633`.
- `worktree.py verify` exit 0; branch/base above; `"source_changes": []`
  (`worktree-verify.json`; recorded and current source inputs identical).
- Tested HEAD `9bdf232215a4bf72eb8ccad8bab14e4670767cbd`. Unstaged diff: exactly 5 paths (README.md,
  docs/SETUP.md, AGENTS.md, devlogs.md, Tests/EchoTests/MainPageIntegrationTests.swift), 270 insertions /
  10 deletions. No staged diff and no in-scope untracked file. `git status --porcelain` before and after the run:
  ` M AGENTS.md`, ` M README.md`, ` M Tests/EchoTests/MainPageIntegrationTests.swift`, ` M devlogs.md`,
  ` M docs/SETUP.md` (`pins.txt:2-8`; `g6-g7-integrity.log:43-48`). File hashes are in the review.
- Authority pins: `.hai/state.yaml` sha256 `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`,
  1365 lines; validator exit 0 with the exact summary
  `valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`;
  spec `docs/dictation-shortcut-spec.md` sha256 `4c3a790cd52467d516a7926ad732e68d54613b3b1a7932c718b60806d0ba2d87`,
  942 lines (`pins.txt:9-17`). Pasteboard guard sha256 `3be0d7dd…` equals `HEAD` and the pinned literal
  (`pins.txt:18-20`).
- Runtime versions: Swift 6.2.3 (swiftlang-6.2.3.3.21), macOS 26.7.1 (25G241), bun 1.3.14, git 2.50.1, arm64
  (`versions.txt`).
- Environment variable names present: `ECHO_TEST_ROOT` (set to the run-owned path above for every test command).
  The shell also exports `ANTHROPIC_MODEL`, `ANTHROPIC_SMALL_FAST_MODEL`, `ANTHROPIC_VERTEX_PROJECT_ID`,
  `GOOGLE_CLOUD_PROJECT`, `GOOGLE_VERTEX_LOCATION`, `VERTEX_LOCATION`; no value is recorded or used by the
  tests. No `OPENAI_API_KEY`, Gemini credentials or live provider gate was used.
- Mode: offline/deterministic. No live authorization was present or requested; no live call, install, TCC,
  launchctl, microphone, pasteboard, real monitor start or real key monitor was performed.

## Fixture

- `ReviewNativeFixture` (`MainPageIntegrationTests.swift:1109-1134` and `:1138-1317`) composes the real `EchoAppDelegate`,
  `EchoWindowController`, `MainPageRuntime`, `RecordingHudController` and `EchoApplicationIO`; it injects
  `MainPageFixture` config/audio/history, `ReviewHTTP` transport, `ReviewLoginIO`, `CaptureSourceFixture`
  (`ShortcutCaptureSource`) and `MainPageMonitorFixture` (`ShortcutMonitoring`, production
  `ShortcutPressTracker`). `makeCaptureSource` and `heldModifierState` replace the live local monitor; the
  delegate wires are the production wires (`AppDelegate.swift:68-70`).
- Seeds: per-test config written by `ReviewNativeFixture.init` with `synthetic-m3-key`,
  `synthetic-m3-openai`, `synthetic-m3-project`, `synthetic-m3-gemini`; ADC refresh token
  `synthetic-m3-refresh`; `ReviewHTTP` canned bodies (`synthetic M3 dictation`, token/check bodies). No user
  config, ADC or shell profile is read.
- Isolation: `TestPaths.root` is `logs/hai-build-loop/INT-020/m3-review-r1-tests`; each fixture creates a
  unique directory under it. `ReviewNativeFixture.finish()` shuts the runtime down, asserts no window/HUD and
  no owned `.m4a`, then `storage.cleanup()`; `MainPageFixture.cleanup()` removes its directory.

## Commands and results

| Command | Exit/result | Evidence |
|---|---|---|
| `python3 …/worktree.py verify --worktree-root <worktree>` | 0; identity match; `"source_changes": []` | `worktree-verify.json` |
| `bun .hai/scripts/validate-state.ts .hai/state.yaml`; `shasum -a 256`; `wc -l` | exact summary; `9c427a0c…`; 1365 | `pins.txt:9-14` |
| `shasum -a 256 docs/dictation-shortcut-spec.md`; `wc -l` | `4c3a790c…`; 942 | `pins.txt:15-17` |
| `swift build` | 0; `Build complete!` | `build.log:1-3` |
| `swift test --filter 'EchoTests.ShortcutMatcherTests'` | 9 executed, 0 failures | `suites.log:28` |
| `swift test --filter 'EchoTests.ShortcutCaptureReducerTests'` | 8 / 0 | `suites.log:62` |
| `swift test --filter 'EchoTests.ShortcutReservedClassifierTests'` | 6 / 0 | `suites.log:92` |
| `swift test --filter 'EchoTests.ShortcutPressTrackerTests'` | 9 / 0 | `suites.log:128` |
| `swift test --filter 'EchoTests.AppConfigTests'` | 19 / 0 | `suites.log:184` |
| `swift test --filter 'EchoTests.MainPageRuntimeTests'` | 31 / 0 | `suites.log:264` |
| `swift test --filter 'EchoTests.MainPageViewTests'` | 24 / 0 | `suites.log:330` |
| `swift test --filter 'EchoTests.MainPageStateTests'` | 23 / 0 | `suites.log:412` |
| `swift test --filter 'EchoTests.PasteboardInvariantTests'` | 8 / 0 | `suites.log:446` |
| `swift test --filter 'EchoTests.MainPageIntegrationTests'` | 26 / 0 | `suites.log:516` |
| `swift test --filter 'EchoTests.AppStoreFlowTests'` | 25 / 0 | `suites.log:585` |
| `swift test list \| grep -c 'EchoTests\.'` | 397 | `discovery.txt:1` |
| `swift test` | 0; Executed 397, 0 failures; 0 skipped | `full-test.log:894,896`; `grep -ci skipped` = 0 |
| family-B token grep | 8 hits, all in `Tests/EchoTests/PasteboardInvariantTests.swift` table/probe | `g5.log:11-20` |
| G5.1 `.hai`; G5.2 C-002; G5.3 path; G5.4 guard; G5.5 pasteboard | all exit 0 | `g5.log:1-10` |
| added `NSPasteboard`; added `XCTSkip`; added `try/catch`; deleted files; `Sources` diff; `.hai`/spec/Package | none; none; none; none; none; none | `g5.log:21-32` |
| test-line audit / method counts / `git diff --check` | 2 removed fixture-wiring lines; 21→26 methods; clean | `g6-g7-integrity.log:33-41` |
| G6 chained doc greps | 0; AGENTS `DictationShortcut.swift` count 1 | `g6-g7-integrity.log:1-2,20-21` |
| G7 boundary form (`B=$(git rev-parse HEAD)`, `git log B..HEAD` empty, no `dist`) | 0 | `g6-g7-integrity.log:22-25` |
| G7 literal spec pin (HEAD == `9a268e5…`) | 1 — documented deviation | `g6-g7-integrity.log:26-31`; `docs/evidence/INT-020/m1/g7-pin-deviation.md` |
| 23 targeted use-case filters | 23 case passes, 0 failures | `integration-run.log:9…449` |
| offline-safety audit | no live monitor start; no live deps in the new region; no pasteboard in integration tests | `offline-safety.log:1-18` |

## Use cases

| Spec use case | Execution method | Expected | Actual | Result | Evidence |
|---|---|---|---|---|---|
| UC-001 | `AppConfigTests/testAbsentShortcutFieldDefaultsToRightOptionWithoutWriting`, `MainPageRuntimeTests/testMonitorIsBuiltWithRightOptionByDefault`, `MainPageStateTests/testDefaultCopyMatchesBaseExceptDocumentedCaseFix`, `MainPageIntegrationTests/testUC004CaptureActiveGateBlocksInstalledMonitorThroughDelegate` | absent field → right Option; first monitor right Option; R-007 default copy; a default-monitor hold starts and completes dictation | all four passed; default monitor `.rightOption`; default strings exact; after cancel `monitor.down()` started audio+session, HUD shown, `monitor.up()` produced `synthetic M3 dictation` and idle | **offline-proven** (live TCC/focus insertion not) | `integration-run.log:9,29,49,69` |
| UC-002 | `MainPageIntegrationTests/testUC002ShortcutCaptureThroughDelegatePersistsRebuildsAndRenamesGuidance`, `MainPageRuntimeTests/testDiagnosticsReportTheEffectiveShortcut`, `MainPageStateTests/testReadyGuidanceAndDictationStatusNameBoundShortcut`; use of the new binding via `testUC004CaptureCompletionSuppressionBlocksTheHeldChordThroughDelegate` | ⌘⇧D saved; card/subtitle/ready/idle status/hotkey status named; diagnostics TIP names it; the bound chord dictates | all passed; persisted `key_combination` shape, siblings intact, no `is_valid`, monitor replaced with `suppressInitialBegin == true`; copy `⇧⌘D`; diagnostics TIP custom, no default fallback; next hold started/completed a session | **offline-proven** (coverage split across four tests; live insertion residual) | `integration-run.log:89,109,129,249` |
| UC-003 | `MainPageIntegrationTests/testUC003FunctionOnlyCaptureThroughDelegatePersistsAndRendersFn`, `AppConfigTests/testShortcutRoundTripsModifierOnlyAndKeyCombination`, `MainPageRuntimeTests/testSavedShortcutIsUsedForTheNextMonitorBuild`, `ShortcutMatcherTests/testFunctionKeyBindingIsBindableAndExact`, `testMultiModifierOnlyBinding`, `ShortcutCaptureReducerTests/testMultiModifierOnlyCapture` | fn alone captures/persists (`["function"]`) and renders; modifier-only shapes round-trip; a saved binding is used by the first monitor after a fresh runtime | all passed; fn card/subtitle/ready/status show `fn`; right-Option/fn/key-combination round-trips; saved chord used by first monitor | **partial** — capture/persist/render and relaunch first-build proven (for a chord); no existing test drives a modifier-only/fn session after relaunch | `integration-run.log:149,169,189,409,429,449` |
| UC-004 | `ShortcutMatcherTests/testExtraModifierNegativeControlForDefaultAndCustomBinding`, `ShortcutPressTrackerTests/testExtraModifierMidHoldKeepsRecordingUntilBoundKeyReleases`, `MainPageIntegrationTests/testUC004CaptureActiveGateBlocksInstalledMonitorThroughDelegate`, `testUC004CaptureCompletionSuppressionBlocksTheHeldChordThroughDelegate` | Shift+right Option and extra-modifier chords never begin; mid-hold extra modifier keeps recording; only release ends; captured chord cannot start a session | all passed; pure predicates reject extra flags; tracker stays recording until the bound key releases; gate blocks injected monitor down/up; suppressed fresh monitor ignores the held chord, release disarms, next hold dictates | **offline-proven** (pure logic + injected composition); live key events residual | `integration-run.log:69,209,229,249` |
| UC-005 | `MainPageViewTests/testReservedWarningRendersBesideControl`, `ShortcutReservedClassifierTests/testWarningTextNamesTheReservedAction`, `MainPageRuntimeTests/testSavedShortcutIsUsedForTheNextMonitorBuild` (reserved-save section) | ⌘Space warning beside card; binding kept and installed; one log at save; hand edit warns without log | all passed; warning contains Spotlight text and “Echo will still use it”; reserved save built monitor 3 and logged exactly once; hand-edited reserved value warned with no log | **partial** — warning + kept/installed proven; no session is driven with the reserved binding, and live Spotlight conflict remains human | `integration-run.log:189,269,289` |
| UC-006 | `MainPageRuntimeTests/testSavedShortcutIsUsedForTheNextMonitorBuild`, `MainPageIntegrationTests/testUC008ResetThroughDelegateRemovesTheFieldAndRestoresDefaultGuidance` (fresh fixture launch after saving ⌘⇧D) | saved binding restored and active from the first monitor build | both passed; first monitor `.shortcut == chord`; reset then defaults | **offline-proven** (fresh runtime/delegate from the same config is the offline relaunch); live quit/relaunch residual | `integration-run.log:189,309` |
| UC-007 | `MainPageRuntimeTests/testShortcutSaveDuringLiveSessionDefersRebuildUntilRelease` | live session keeps old monitor; new binding saved immediately; exactly one rebuild on release; next session uses it | passed; monitor count stayed 1 during the session, config had the new binding, release produced monitor 2 with the new binding and suppression | **offline-proven** (live audio/session residual) | `integration-run.log:329` |
| UC-008 | `MainPageIntegrationTests/testUC008ResetThroughDelegateRemovesTheFieldAndRestoresDefaultGuidance`, `MainPageRuntimeTests/testShortcutSaveFailureIsReportedAndKeepsTheOldBinding`, `AppConfigTests/testUnusableShortcutFieldIsReportedAndLeftUntouched`, `MainPageViewTests/testShortcutCardShowsDefaultAndSavedBinding` | reset removes field and restores default; write failure visible; unreadable value advisory; monitor-start blocker names the binding | all passed; reset omitted the key and rebuilt right Option; write failure kept old binding; unreadable preserved and effective right Option; view rendered “Hotkey unavailable for ⇧⌘D” and unreadable advisory | **partial** — reset/unreadable/write-failure proven; monitor `start()` false is rendered by the view test but no fixture drives the runtime failure path | `integration-run.log:309,349,369,389` |

Coverage notes (not gate failures): the five new delegate methods are genuine composition tests, not a
duplicate coordinator. Their names overstate two mappings: the two “UC-004” methods prove the capture gate and
completion suppression (R-004/R-006), while UC-004’s exactness is proven by the pure suites; the UC-002 method
does not itself assert diagnostics or insertion (covered by the runtime/state tests and the suppression
method); the UC-003 method does not relaunch or drive a fn session. The UC-008 monitor-start-failure trigger
has a view surface only.

## Live calls and timings

| Service/model | Gate | Sanitized request id | Timing | Result | Evidence |
|---|---|---|---|---|---|
| none | none | none | none | no live call made | `integration-run.log`; `full-test.log` |

`ReviewHTTP` serves all HTTP; the error-looking `OpenAI API error (…)` lines in `full-test.log:898,917,919`
are canned fixtures from offline `OpenAITranscriberTests.swift:64-83`, not network calls.

## Log review

- `pins.txt:2-20`: HEAD `9bdf232`, 5 modified paths, validator exact, state/spec/guard pins as above.
- `build.log:1-3`: `Build complete!`; no warnings.
- `suites.log:28,62,92,128,184,264,330,412,446,516,585`: suite counts 9/8/6/9/19/31/24/23/8/26/25, all `0 failures`.
- `discovery.txt:1`; `full-test.log:894,896`: discovery 397; full `Executed 397 tests, with 0 failures (0 unexpected)`;
  no `skipped` line (`grep -ci skipped` = 0).
- `integration-run.log:9,29,49,69,89,109,129,149,169,189,209,229,249,269,289,309,329,349,369,389,409,429,449`:
  23 targeted `Test Case … passed` lines, each preceded by `exit=0`.
- `g5.log:1-32`: G5.1-5.5 green; family-B hits only the guard; no added pasteboard/XCTSkip/try-catch; no deleted
  file; `Sources` unchanged; `.hai`/spec/Package clean.
- `g6-g7-integrity.log:1-21`: G6 chain green; AGENTS has exactly one `DictationShortcut.swift` line and no
  right-Option match; every README/SETUP/devlogs match describes right Option as default or history.
- `g6-g7-integrity.log:22-31`: G7 boundary-relative green; literal spec pin fails only by the documented
  `9a268e5 → 9bdf232` boundary commits (spec approval, M1, M2, M2 fix).
- `g6-g7-integrity.log:33-41`: 2 removed test lines are fixture wiring only; method count 21→26; no removed test
  method; `git diff --check` clean.
- `offline-safety.log:1-18`: only two `GlobalShortcutMonitor` constructions in tests, both `stop()`-only; no
  live dependency, `NSPasteboard`, `URLSession`, TCC or local-key-monitor use in the new integration region.

## Failures and retries

- No test failure or retry in this review run. One shell job (`bash-dee0dd168e4d41ef`) exited 1 only because its
  final `grep -ci skipped` found zero matches (grep status 1); the `swift test` it wrapped exited 0 and reported
  397/0. No test was skipped or aborted.
- No builder-reported result was reused; the M3 devlogs count/review claim discrepancy is a review finding, not a
  test retry.

## Residual human UX checks

All `MV-001`…`MV-007` remain **NOT RUN** (no live install/TCC/keys/relaunch/provider permitted):

- MV-001: install/launch, grant Input Monitoring, real right-Option hold starts/ends; live setup/idle/diagnostics
  strings. NOT RUN.
- MV-002: real ⌘⇧D recording on the setup page, no keystroke leak into a text field, live dictation. NOT RUN.
- MV-003: real negative controls (⌘⇧⌃D, Shift+right Option) and real mid-hold ⌃ keeps recording until D release.
  NOT RUN.
- MV-004: real quit/relaunch restores the binding; Reset returns to right Option. NOT RUN.
- MV-005: real ⌘Space warning and functional reserved binding (Spotlight conflict expected). NOT RUN.
- MV-006: default install with no `dictation_shortcut` behaves as before. NOT RUN.
- MV-007: real `fn`-alone recording/hold and `fn`+modifier negative; Caps Lock unbindable. NOT RUN.

## Cleanup

- No server, port, daemon, install, TCC, launchctl, microphone, pasteboard, provider or real monitor process was
  started. All HTTP was the in-process `ReviewHTTP`.
- Per-test `ReviewNativeFixture.finish()` / `MainPageFixture.cleanup()` removed their fixture directories and
  asserted no owned `.m4a` remained. Residual UUID-named run directories under the run-owned
  `logs/hai-build-loop/INT-020/m3-review-r1-tests/` are test-run artifacts retained with the raw logs; no
  product/user config, ADC, shell profile, pasteboard or microphone state was touched.

## Addendum (orchestrator, 2026-11-05)

The two integration methods named `testUC004…` in this round-1 evidence snapshot were renamed in the
accepted M3 boundary (`2d19484`) to
`testShortcutCaptureGateBlocksTheInstalledMonitorThroughDelegate` and
`testShortcutCompletionSuppressionBlocksTheHeldChordThroughDelegate` (`Tests/EchoTests/MainPageIntegrationTests.swift:694`,
`:734`) because they prove R-004's capture-consumption gate and the R-006 held-chord suppression, not UC-004's
exactness (which the matcher/tracker suites cover). The independent M3 round-2 and final reviews re-ran all 23
use-case filters under the current names: 23/23 pass.
