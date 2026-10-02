# Spec — INT-006 "Speak with Echo"

**Version:** 1.8.0
**Changelog:**

> **Namespace note (`R9-10`).** `F-nn` in this changelog denotes a **round-1 review finding**
> (`F-01`…`F-19`); `F-nn` in §5 and in the flow cross-references (e.g. `F-05` in §10.1) denotes one of
> the five **flows**. The two namespaces are kept distinct here and neither is renumbered.

- 1.0.0 — initial canonical spec for INT-006 (first SPEC_WRITER round).
- 1.1.0 — verification-layer revision after SPEC_REVIEWER round 1 (FAIL, no `HUMAN_ESCALATION`). Fixed the
  impossible checklist ordering (M-7/M-8 contents swapped, `G-10` re-anchored after M-8); replaced the
  `tail`-based test gates with explicit XCTest-summary + exit-code assertions (`G-3`, `G-4`); corrected the
  dependency gate (`G-2`); made the hygiene/secret scan cover new *and* modified files instead of an empty
  `git diff` (`G-8`); added `AGENTS.md` and `docs/SETUP.md` to the touched-file set for `DEC-022`/`DEC-020`;
  specified end-of-track semantics (`R-008`, `SD-005`, §6 delegate hook, `UC-12`); made the `SD-*`-sourced
  concretes visible in the trace table (`R-003`, `R-006`, `R-008`, `R-012`, `R-014`, `R-015`, `R-019`,
  `R-020`); added offline coverage for `R-007`–`R-009`, `R-011` and `UC-12`/`UC-13`/`UC-14` via a pure seek
  helper, a narrow injectable player seam and a controls-layout assertion; specified the cold-launch focus
  limitation (`N-13`, `R-010`, `UC-18`) and the run-level disposition of `INS-001`/`INS-002`; reworded
  `R-019` to state per-class reporting channels; relabelled `G-5` honestly as a heuristic; tightened
  `M-5`/`M-6` and added `G-11` so registration, delivery and the error channel are actually observed.
  Addendum (same revision): `F-6` reclassified as blocking — dismissal is now triggered **only** by reaching
  the end while playing (`audioPlayerDidFinishPlaying`), a paused forward seek to the end clamps and leaves
  the panel open, and `R-008`/`SD-005`/§4.7/`F-04`/§6/`UC-12`/`UC-14` all agree; §4.7 now acknowledges the
  deliberate `try`/`catch` mapping style as a flagged deviation from the standing fail-fast preference
  (`F-15`) without weakening `R-016`–`R-019`; `G-8` now greps the new devlogs phase heading rather than a
  string already present at `base_commit` (`F-16`), scopes its file set to the delivery surface so a
  `.hai/state.yaml` checkpoint cannot fail it for an unrelated reason, and excludes `.hai/` from the content
  scans (its human quotes contain matchable words) (`F-19`); `F-01`/§3.4 now put pre-flight solely inside
  `start(selection:)` so the busy flag cannot be check-then-act raced (`F-17`); the presentation seam returns
  `SpeakPlaybackStart` so a decode failure and an output-device failure are reported distinctly
  (`F-18`, `R-018`, new `SpeakWithEchoError.playbackUnavailable`); `G-9` gained `test -f` guards (`F-19`).
- 1.2.0 — execution-verified revision after SPEC_REVIEWER round 3 (FAIL, no `HUMAN_ESCALATION`). Fixed the two
  compile defects in §6 with the compiler: `SpeakAudioPlaying.play` is now `@discardableResult func play() -> Bool`
  (`R3-1`, "candidate has non-matching type '() -> Bool'" reproduced under `-swift-version 6`), and the presenter
  uses an isolated conformance `NSObject, @MainActor AVAudioPlayerDelegate` (`R3-2`, `#ConformanceIsolation`
  reproduced). Corrected `R-019`/`SD-012`/`M-7`: the service `error` out-parameter is set but, per Apple's
  Services Implementation Guide and my own probe (`windows_after=[]`, `delivered=true` with the pointer set), it
  is **console-logged, not alerted**, so the guaranteed user-visible channels are the log and the status line
  (`R3-3`). Made `G-4` prove what it exists to prove by counting skipped *cases* and naming all three live tests,
  and made `G-3`/`G-4` tolerate and report XCTest's skip clause and singular "1 test" form (`R3-4`, `R3-5`);
  added positive-count and named-`passed` assertions to every filtered run (`R3-6`); tightened `G-3`'s floor and
  added presence assertions for the four highest-value tests (`R3-7`). Re-pinned the end-of-track trigger to
  **one** deterministic owner after measuring real `AVAudioPlayer` behaviour — a seek to exactly `duration` while
  playing is applied but then wraps the playhead to 0 and replays (the delegate fires about a full track later), a paused seek to the end applies with no callback, and resuming at the
  end restarts from the beginning with no callback — so the controller ends the track, the delegate covers only
  the natural end, and dismissal is one-shot (`R3-8`). Replaced the throwaway-invocation priming in M-5/M-7 with
  the documented `NSUpdateDynamicServices()`/`pbs -update` rescan after reproducing `delivered=false` on the first
  two deliveries after `lsregister -f` and `delivered=true` immediately after the rescan (`R3-9`); kept
  `CFBundleName == NSPortName == Echo` in the scratch bundle and isolate by `CFBundleIdentifier`/
  `CFBundleDisplayName` only (`R3-10`, after my own probe showed the name mismatch is not the discriminator —
  priming is — the gratuitous rename is gone anyway). Stated the §11/§12 interleaving and the single shared shell
  (`R3-11`). Corrected the `GeminiTranscriber.swift` line references to `71-77, 86-91, 99-105` (`R3-12`), fixed
  the trace-table `SD-*` attributions and added `SD-013` for the decode-vs-output distinction (`R3-13`), and gave
  `EchoAppDelegate` an injectable test seam so the handler tests' "never started" claim is observable (`R3-14`).
- 1.3.0 — round 4 (FAIL, no `HUMAN_ESCALATION`): two default gates that had never been executed were fixed and
  then **executed against real `swift test` output**. `G-3`'s `test "$S" -eq 0` was unsatisfiable because the
  three `XCTSkipUnless` live tests live in the same target (a plain run reports `Executed 137 tests, with 3 tests
  skipped and 0 failures` — 85 baseline + 52 default + 3 guarded live); it now requires `S -eq 3`, counts skipped *cases* (`== 3`) and names all three live
  tests as skipped-and-not-passed (`R4-1`). The named-test greps used a dot separator where XCTest prints a space
  (`-[Module.Class method]`), so they could never match — verified: the dot form matches 0 lines in the repo's own
  85-test log and in a purpose-built skip package, the space form matches; `G-4` now uses the space form for all
  three named live tests plus the not-passed guard (`R4-2`). `M-6`'s stub provider now actually sets
  `error.pointee`, so `probe_caller_windows=[]` and `G-11`'s window check stop being vacuous (`R4-3`). `R-008`'s
  rationale was corrected to the measured semantics: a playing seek to exactly `duration` **applies**, the
  playhead **wraps to 0 and replays**, and the delegate fires about a full track later — relying on it would
  silently replay the track (`R4-4`; also recorded: `duration-0.05` finishes immediately, a paused seek applies
  with no callback, resume-at-the-end restarts from ~0 with no callback, and `stop()`/`pause()` fire no delegate).
  `M-3`/`M-4` now assert the plist values and heredoc counts for real instead of leaving them in comments
  (`R4-5`). Pre-flight status/log ownership is now the coordinator's alone, with an injectable `log` seam so the
  handler tests observe exactly one log line and one status without writing the human's diagnostics log
  (`R4-6`). Plus the cheap NITs: `SpeakPlaybackStart` in §3.1, `DEC-025` added to `R-006`'s trace, a
  `malformedTokenResponse` row in §4.7, new `SD-014` for the plist concretes and `R-010`'s non-goal reference
  removed from the `SD-*` column, the layout-call claim in §10.1 corrected, §11's phase list aligned with §12,
  `EVID` declared in the `G-4`/`G-11` blocks, `ASM-002` added to §13, and the injected-seam test rows asserting
  status rather than an unobservable panel (`R4-7`…`R4-13`).

- 1.4.0 — round 5 (FAIL, no `HUMAN_ESCALATION`): one design gap and two "prose instead of assertion" gates.
  `R-020`'s busy window now explicitly spans the **whole** run — from acceptance until the presentation layer
  reports playback over — via the presenter's `onPlaybackEnded` completion hook plus a busy test of
  `isSpeaking || presenter.isPlaying`; §2.2/§3.4/§4.5/§6/§10.1/`UC-10`/M-7 step 4 are aligned, two offline rows
  were added (reject a second `start` while playback is active; accept it again once the hook fires) and M-7
  step 4(b) re-invokes the Service **while audio is audibly playing** (`R5-1`). `G-3` asserts the default-suite
  arithmetic `N - S - 85 >= 51` instead of a total floor four tests looser than its own rationale (a plain run
  reports `Executed 140 tests, with 3 tests skipped and 0 failures` = 85 baseline + 52 default + 3 guarded live)
  (`R5-2`). `G-2` now captures a **clean** build (`swift package clean`, `tee "$EVID/build.log"`) and asserts no
  `warning:`/`error:` lines — measured 0/0 on this tree (`R5-3`). `G-10` is a real command block: M-1/M-8 capture
  same-format snapshots, the gate diffs them with the log-line count filtered out, asserts the fields are
  populated, asserts the human's bundle is still registered at its own path, and asserts zero probe service ids
  remain (`R5-4`). `SD-002`/§4.3 no longer claim synthesis runs on `global`: both calls use the persisted
  `gemini_location`, with TTS availability outside `global` stated as unverified (`R5-5`). The panel's window
  level/collection behaviour, non-activating show path and screen lookup are pinned in §6, with the cross-app
  ordering itself left as a residual M-7 check (`R5-6`). §4.8/`M-8` disclose the scratch bundle's possible TCC
  list entry with the scoped `tccutil reset All com.echo.app.speakscratch`, plus the shared-`NSPortName` caveat
  that M-7's setup now guards (`R5-7`, `R5-12`). Send-type assertions are order-independent set checks
  (`R5-9`), `M-4` extracts the whole `NSServices` block with awk instead of a self-truncating `sed` range
  (`R5-10`), failure-log counting is stated as "one failure line, transition lines separate" (`R5-11`), and
  `G-11` declares `EVID` (`R5-8`).
- 1.5.0 — round 6 (FAIL, no `HUMAN_ESCALATION`): one wrong gate assertion plus cheap hardening. `M-4`'s
  `<string>` count of 2 was unsatisfiable for any conforming block (measured: 5 strings in the expanded
  layout, 4 in the compact one), its `sed`/`awk` terminator never fired on the compact layout, and the
  whole block was masked by a missing `set -e` (an absent block passed because the final `diff` of two
  empty extractions succeeds). It is now a self-checking subshell with a nesting-aware extraction, four
  key assertions, four value assertions, non-empty/`wc -l`/`EOF` runaway guards, and a comparison of the
  extracted `<string>` **values** — layout-agnostic and non-vacuous; executed against nine fixtures
  (conforming expanded/compact, same content in two layouts, two one-character differences, a missing key,
  an absent block, an unterminated block) with the expected PASS/FAIL on each (`R6-1`). Added
  `testCoordinatorClearsBusyAfterFailure` so the "clear the flag when a run fails before playback" rule is
  actually asserted (three failure paths), and `testBusyStaysSetWhenTheCompletionHookFiresDuringPlayback`
  so the `|| isPlaybackActive()` term is pinned rather than redundant-looking (`R6-2`, `R6-11`). `G-8`'s
  attribution scan is now attribution-specific — a bare `generated by` false-positived on R-001's own
  "generated by `scripts/install_app.sh`" wording; verified that the benign phrasing no longer matches
  while five real attribution forms still do (`R6-3`). Plus: M-1's unclosed fence (`R6-4`), the
  `servicesProvider` cast that actually compiles (`R6-5`), the presenter's first-teardown/foreign-player
  rules (`R6-6`), `G-10` hash-shape assertions instead of merely-present keys (`R6-7`),
  `ECHO_LIVE_SPEAK_LOCATION` defaulting to the config's location so the probe matches the product
  (`R6-8`), `DEC-002`/`DEC-012`/`SD-010` added to the R-016/R-005/R-017 trace cells (`R6-9`), the
  `reachedEnd` invariant made explicit (`R6-10`), the two Swift 6 facts for the main-actor fake player and
  the `MainActor.run` hop recorded and compiled with a negative control (`R6-12`), and M-8 removing the
  live test's audition WAV (`R6-13`).
- 1.6.0 — round 7 (FAIL, no `HUMAN_ESCALATION`): the gate blocks themselves were not self-checking, which
  is the most serious instance yet of the recurring "reads as an assertion, cannot fail" class. Reproduced:
  a bare command sequence reports only its last command's status, so `G-2` exited 0 with `warning:` and
  `error:` lines in its build log, `G-3` exited 0 with `S = 0` **and all three paid live tests passed**,
  `G-10` exited 0 with its snapshots missing or with a changed/truncated hash, `app_registered_path=0` and
  `log_lines=` dropped, and `M-3` exited 0 with the whole `NSServices` array absent (its final `diff`
  compared two empty extractions). Reproduced separately: a `!`-negated command is exempt from `set -e`
  (`bash -c 'set -e; ! true; echo survived'` exits 0), so every negative assertion was inert in both
  execution modes — including `M-4`'s `! … grep '^EOF$'` guard, which passed an unterminated block whose
  runaway extraction stayed under 30 lines. Every block (`G-2`…`G-11`, `M-2`…`M-6`, `M-8`) now runs in a
  `( set -e … )` subshell, every negative condition is a positive `test` on a count or a captured string
  (`test "$(grep -cE …)" -eq 0`, `test -z "$(… || true)"`), and `G-8`'s expected-to-match-nothing scans are
  captured with `|| true`, the index is restored, and the result is asserted with `test -z` (`R7-1`,
  `R7-2`). `M-4` no longer compares the two heredocs as raw text — `NSPortName` may be a literal or the
  script's own variable and both render to `Echo`, so a conforming pair failed spuriously; cross-path
  equality is asserted on the **rendered** arrays in M-3, and `SD-014` records the freedom (`R7-4`). Also:
  the stale "default suite has no skips at all" claim in the registration row (`R7-3`), the foreign-player
  guard moved onto `audioPlayerDidFinishPlaying` where it can actually see the player (`R7-6`), the
  hermeticity disclosure that the pre-existing 85-test suite reaches live endpoints and appends to the
  human's log, absorbed by `G-10`'s filtered line and ignored by `G-3`'s criteria (`R7-5`), and the M-8
  preamble now names all the artifacts it deletes (`R7-7`). `R7-8` was an informational note with no
  action required (51 rows is at the top of what a reviewer can hold; `G-3`'s floor already tolerates one
  legitimate merge) — recorded here so its status is knowable from the artifacts rather than absent.
- 1.7.0 — round 8 (FAIL, no `HUMAN_ESCALATION`): the service handler's out-parameter becomes
  `AutoreleasingUnsafeMutablePointer<NSString?>` (`R8-1`). The round-8 reviewer measured a deterministic
  `SIGSEGV` in XCTest's `XCTMemoryChecker` when a runtime-constructed message is written through the
  non-optional pointee; **my own probe could not reproduce it** (seven message constructions plus two
  delegate shapes all ran `Executed 1 test, with 0 failures`), so the change is justified on correctness —
  `NSString **` starts nil, the non-optional form asserts a pointee the contract never guarantees — and it
  is verified to keep the same ObjC selector (`responds(to:)` true) while both §10.1 rows read back their
  messages, including the oversize row's interpolated runtime value. `G-1` is now a `set -e` subshell like
  every other block (`R8-3`), `G-3`'s pre-existing-test check is scoped to modifications
  (`--diff-filter=M`) so a staged new test file is not a false red (`R8-2`), `G-LIVE` asserts three
  executed live tests and three skipped ones when ungated so a renamed class cannot make the paid gate
  vacuous (`R8-9`), M-5's record greps are line-anchored against lookalikes (`R8-8`), `R-001` says the
  *rendered* `NSServices` contracts must match rather than the heredoc text (`R8-10`), the registration row
  requires touching `NSApplication.shared` first (`R8-4`), the panel configuration is extracted into an
  assertable `SpeakPanelConfiguration` with a new offline row (`R8-5`), the privacy row covers the injected
  log recorder as well as statuses (`R8-6`), the foreign-player guard appears in the residual table
  (`R8-11`), and M-6's whole step — setup included — runs in the `set -e` subshell (`R8-12`).
  `R7-8` was an informational note with **no action required** (52 §10.1 rows is at the top of what a
  reviewer can hold; `G-3`'s arithmetic depends on the exact count and its floor already tolerates one
  legitimate merge) — recorded here so its status is knowable from the artifacts rather than absent; the
  count is 52 as of this entry, not the 51 that was true at round 7 (`R9-8`).
  `R8-7` was the same kind of informational note and is recorded here the way `R7-8` is: 52 §10.1 rows
  (51 at round 7, plus the `R8-5` panel-configuration row) is at the top of what a reviewer can hold,
  and `G-3`'s floor `N - S - 85 >= 51` already tolerates the single legitimate merge (`R9-2`).
- 1.8.0 — round 9 (`PASS`, no `HUMAN_ESCALATION`) delta, with this run's two human answers folded in. The
  one substantive fix is the Launch Services residue assertion (`R9-1`): `G-10`/`M-8` compared the count
  of matching probe service ids against **zero**, which is unsatisfiable once a matching record's bundle
  no longer exists on disk — the round-9 reviewer measured `lsregister -u <path>` failing `-10814` for a
  deleted bundle with the record surviving `pbs -update` (my own probes on macOS 26.7 unregistered a
  dangling record successfully in three shapes and saw `-10814` only for a path with no record at all, so
  the purge step below is retained for the environment where `-u` cannot remove a dangling record, while
  the baseline-delta assertion is what makes the gate satisfiable in both). `M-1` now records that count
  as a **baseline field** (`probe_service_ids=`), and `G-10`/`M-8` assert the **baseline delta** — the
  count must not have increased — with a documented purge step (recreate a bundle at the record's own
  path, `lsregister -f`, then `-u`) and an explicit rule that records present in the `M-1` baseline,
  including any belonging to another process, are baseline rather than this run's residue and must be
  left alone (`R9-1`). `R-002`'s no-trigger scope gains an executable assertion: `G-9` also scans the two
  new source files for `MPRemoteCommandCenter`/`addGlobalMonitorForEvents`/`CGEventTap`/
  `AXIsProcessTrusted`, mirrored in §2.2 and §10.1 (`R9-4`). `R-019` now says exactly one **failure**
  line, because the mandated status route itself appends a `runtime_override=Status: …` line through the
  pre-existing renderer (`AppDelegate.swift:217-238`) — a literal "exactly one diagnostic line" could not
  be met by the mandated wiring (`R9-5`). `G-8`'s `assisted by` alternative is qualified to
  `assisted by (an? )?(ai|llm|claude|gpt|copilot)`, so "assisted by hand" no longer false-reds the
  hygiene gate while the real attribution forms still match (measured) (`R9-3`); `G-11`'s `message:` grep
  is line-anchored like M-5's (`R9-6`); §6 records both caller shapes for the `R8-1` out-parameter —
  `var err: NSString! = nil` compiles and then traps deterministically (`Exited with unexpected signal
  code 5`, "Unexpectedly found nil while implicitly unwrapping") while `var err: NSString?` + `&err` does
  not compile against the non-optional pointee, and the optional pointee removes the trap (measured)
  (`R9-7`); the v1.7.0 entry now records `R8-7` and its restated `R7-8` paragraph says 52 rows, with the
  missing blank line restored (`R9-2`, `R9-8`); `SpeakPanelConfiguration` is listed in §3.1's UI row and
  §3.3's "only type that touches AppKit" claim is reconciled to "the UI file is the only place AppKit is
  touched" (`R9-9`); and a one-line namespace note distinguishes the round-1 review findings
  `F-01`…`F-19` from §5's flows `F-01`…`F-05` without renumbering either (`R9-10`). Two run-level human
  answers are folded in: live Vertex calls are **authorised for this run** (billed to the project in the
  live config, no cap), so `M-7` and `G-LIVE` are executed — still gated behind `ECHO_LIVE_SPEAK=1` and
  still outside the default gate set — and every log-derived claim is scoped to this run's window or
  markers, because pre-existing `speak_*` lines written by an unrelated process are not evidence for this
  run and must not be allowed to satisfy any assertion. One editorial correction inside a sentence this
  delta already rewrites: the §11 preamble listed `SERVICE_TOOL` among the shared shell variables, but no
  block ever defines it — the setup block defines `PBS`, and the preamble now names that.

## Workspace identity

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-006-speak-with-echo
  branch: hai/INT-006-speak-with-echo
  base_commit: 574ca501664a84d2ef7600c9a1145278a7317a4d
session_id: session-df0b3461-77e2-4b9f-8452-b00d8d443372
```

Authority: `.hai/state.yaml` in this worktree, `captured_through: b8b5078b-e8a2-4689-8a23-9f12dc9afefc`
(validated: `cd .hai && npm run validate-state -- <worktree_root>/.hai/state.yaml` → `valid`).
All paths below are relative to `worktree_root` unless absolute. Every requirement in §2 was read
against that file, not against a summary of it.

Baseline measured in this worktree at `base_commit`: `swift build` → `Build complete!`;
`swift test` → `Executed 85 tests, with 0 failures`.

---

## 1. Purpose and non-goals

### 1.1 Purpose

Echo can already turn speech into text. `INT-006` adds the reverse direction, scoped to exactly what
the human asked for in `H30`/`H31`:

> Select text anywhere, choose **Speak with Echo** from the macOS Services menu, and Echo speaks an
> executive summary of that selection with pause / back 10 s / forward 10 s / close controls.

The trigger is the macOS **Services** entry (`DEC-023`); the spoken content is a roughly one-third
executive summary (`DEC-024`); the summary step runs on Gemini `gemini-3.5-flash` on Vertex AI
(`DEC-025`); playback offers the four controls (`DEC-026`); audio only, no summary text on screen
(`DEC-027`); one fixed default voice, no picker (`DEC-028`).

### 1.2 Non-goals (v1)

| # | Non-goal | Basis |
|---|---|---|
| N-1 | No summary text, transcript, or caption anywhere user-visible (including the controls). | `DEC-027` |
| N-2 | No voice picker, voice list, or voice setting. | `DEC-028` |
| N-3 | No hotkey trigger (and therefore no new Input Monitoring / Accessibility requirement for this feature). | `DEC-023` |
| N-4 | No `MPRemoteCommandCenter` / media-key integration, and no global Escape event tap. `DEC-026` requires four *offered* controls; `H30`'s "escape or like a close button" is satisfied by the visible `Close` control. Adding either later is a new human decision, not a v1 detail. | `DEC-026`, run constraint |
| N-5 | No replay / resume-after-close / re-open affordance, and no retention of generated audio. Nothing is kept after dismissal (`SD-004`, `SD-005`); `ASM-005` is **not** adopted as a requirement. | `DEC-026`, authority rules |
| N-6 | No progress HUD / busy indicator before audio is ready. The four controls appear when audio is ready; progress and failures go to the diagnostics log and Echo's existing status line. Not requested by `DEC-023`/`026`/`027`, and adding a pre-playback panel would be new user-visible surface. Trade-off recorded in `SD-012`. | scope |
| N-7 | No OpenAI speech path and no provider-dispatch factory: v1 synthesis is Vertex-only. | `DEC-025`, `SD-010` |
| N-8 | No on-device fallback (`say`, `AVSpeechSynthesizer`) when Vertex fails; failures are explicit. | `INT-006` |
| N-9 | No new config keys, no config-schema change, no new persisted state. | `SD-009` |
| N-10 | No release/version bump and no GitHub release in this run: `DEC-008` ("ship each accepted change as a version bump plus a freshly built release artifact", from the completed `INT-002`) is **not discharged here**. Commits go to `hai/INT-006-speak-with-echo`; nothing is pushed to `main` and no release is published. The version bump and artifact happen later on the release path. | run constraint |
| N-11 | No third-party Swift dependency, no Xcode target, no bundle resources (SwiftPM executable target only). | `AGENTS.md`, `Package.swift` |
| N-12 | No change to dictation, config handling, permissions flow, or the human's installed `~/Applications/Echo.app`. | `AGENTS.md`, run constraint |
| N-13 | No change to the existing launch path to suppress focus stealing on a cold launch. `applicationDidFinishLaunching` still shows the window and calls `NSApplication.shared.activate(ignoringOtherApps: true)` (`AppDelegate.swift:73-74`); `R-010`'s guarantee is therefore the **warm** case, and cold-launch focus behaviour is disclosed as a known limitation (§4.8, `UC-18`, M-7) instead of being silently implied. | minimal-diff preference, `R-010` |

### 1.3 Disposition of run-level instructions (`INT-007`, lifecycle `completed`)

`INT-007`/`INS-001`/`INS-002` were captured for the earlier session workflow. Disposition for this run,
stated rather than left silent:

| INS | Applies here? | Disposition |
|---|---|---|
| `INS-001` — "Commit and push every accepted change." | Yes, in part | The **commit** half applies: accepted work is committed to this run's branch `hai/INT-006-speak-with-echo`. The **push** half is a delivery action owned by the pipeline/human, not by this spec: no gate in §12 pushes anything, nothing is pushed to `main`, and no release is published (`N-10`). |
| `INS-002` — "Rebuild and reinstall the local app bundle to verify fixes live." | Constrained | The intent (verify the real thing, not a simulation) is preserved in a **scratch bundle** with a distinct bundle id (M-5/M-6/M-7): the feature is built, bundled, registered with Launch Services and exercised for real. Reinstalling `~/Applications/Echo.app` is explicitly forbidden for every automated step in this run, so no gate, test or checklist step may overwrite, re-sign or launch the human's bundle; that reinstall requires an explicit human go-ahead and is out of scope here. |

---

## 2. Traceability summary and normative requirements

Trace sources are exact `human_approved` records in `.hai/state.yaml` (`INT-*`/`DEC-*`/`INS-*`).
`H30`/`H31` are cited as *evidence* inside those records; they are never used as a substitute for a
normative record. `ASM-*` and `RES-*` are **not** used as requirement sources.

### 2.1 Trace table

Every normative requirement must trace to at least one `human_approved` record. Where a requirement is
human-approved only in *shape* and needs a concrete value or channel the human never fixed, that concrete is
agent-owned and lives in an `SD-*`; the third column names it, so the boundary between the human-approved part
and the agent-owned part is visible at a glance instead of hidden inside a trace.

| R | Traces to (human-approved) | Agent-owned concretes (`SD-*`, not human-approved) | What the source says |
|---|---|---|---|
| R-001 | `INT-006`, `DEC-023` | `SD-014` (the plist concretes: `NSMessage`, menu name, send types, port name) | Reachable from other apps through a macOS Services item on the selection |
| R-002 | `DEC-023` | — | "v1 has no hotkey trigger" |
| R-003 | `INT-006`, `DEC-023` | `SD-009` (which config reader, no new config key, provider-independent) | Reads a selection made in another app; the user stays where they are |
| R-004 | `DEC-024` | — | "executive summary of roughly one third of the original text, not a verbatim reading" |
| R-005 | `DEC-025`, `DEC-012` | `SD-001` (the model is a compiled constant, not the user-editable transcription field) | "Start with Gemini, using gemini-3.5-flash for the summary step" |
| R-006 | `INT-006`, `DEC-025` | `SD-002` (synthesis model/payload), `SD-003` (fixed voice), `SD-004` (one in-memory buffer, played whole; relies on `ASM-001`) | Read **aloud** (`INT-006`), and "Start with Gemini" scopes this feature's backend (`DEC-025`); the TTS model itself is agent-owned |
| R-007 | `DEC-026` | — | "pause/resume" |
| R-008 | `DEC-026` | `SD-005` (what reaching the end does) | "back 10 seconds, forward 10 seconds" |
| R-009 | `DEC-026` | `SD-004` (in-memory audio), `SD-005` (release on close) | "close" |
| R-010 | `DEC-026`, `INT-006` | — (scope is the warm case; the cold-launch exclusion is the non-goal `N-13`, not an `SD-*` concrete) | Controls are usable while the user works elsewhere ("I could be anywhere on any other window", `H30` evidence) |
| R-011 | `DEC-027` | — | "Play audio only … showing the summary text in the controls is deferred" |
| R-012 | `DEC-028` | `SD-003` (which single voice) | "Use the default voice, with no voice picker in this release" |
| R-013 | `INT-006` | — | Reads a *text selection*; nothing selected is not a reading |
| R-014 | `INT-006` | `SD-006` (the size bound; rejection-instead-of-truncation follows from the trace) | Same: the feature is bounded by a selection, and must not silently misread it |
| R-015 | `DEC-025` | `SD-009` (non-gated config read, project-only readiness) | Gemini on Vertex is the vehicle; without a Vertex project there is no summary step |
| R-016 | `INT-006`, `DEC-002` | — | Reading aloud must not crash or lie when credentials are absent (`DEC-002`: read ADC and refresh the OAuth token in-process, no `gcloud` subprocess) |
| R-017 | `INT-006` | `SD-010` (the `error.status`-else-`error.message` extraction is the reused `failureReason` parser, not a new one) | Same, for service-side failures |
| R-018 | `INT-006` | `SD-013` (the seam distinguishes decode failure from output-device failure) | "read out loud" is impossible with undecodable audio; say so |
| R-019 | `INT-006`, `DEC-023` | `SD-011` (what may be logged), `SD-012` (which channel per failure class) | An intent that silently does nothing when invoked is not served by the feature (`INT-006`), and the invocation always happens from another app, which fixes where a failure can surface (`DEC-023`) |
| R-020 | `DEC-026` | `SD-008` (busy rejection instead of interruption) | The four controls control *the* playback; a second concurrent playback would have no coherent control set |
| R-021 | `DEC-024` | `SD-007` (the prompt-level answer for short input) | "not a verbatim reading" is a property of the summary, not a mode to toggle |

### 2.2 Normative requirements

`MUST`/`MUST NOT` below are used **only** where a trace exists in §2.1.

**Trigger and reachability**

- **R-001 (INT-006, DEC-023).** Echo MUST publish exactly one macOS Service named `Speak with Echo`
  that operates on the current text selection. The `NSServices` declaration MUST be present in the
  Info.plist generated by `scripts/install_app.sh` **and** by `scripts/package_release.sh`, and both
  MUST declare the same `NSServices` contract — the **rendered** values identical, so a literal name in
  one script and the equivalent shell variable in the other is conforming (`R8-10`; the heredoc text
  itself may differ, and `M-3` compares the rendered arrays). The declaration MUST use `NSMessage` = `speakWithEcho`,
  `NSPortName` = the app name, `NSMenuItem.default` = `Speak with Echo`, and `NSSendTypes` covering
  selected plain text. The provider object MUST be registered as `NSApp.servicesProvider` at launch.
- **R-002 (DEC-023).** No hotkey, no media-key command handler, and no global event tap may trigger
  or control this feature in v1, and the feature MUST NOT require any TCC permission that the user
  has not already granted for dictation. **Asserted by:** §12 `G-9`'s forbidden-symbol scan over the
  two new source files — `MPRemoteCommandCenter`, `addGlobalMonitorForEvents`, `CGEventTap` and
  `AXIsProcessTrusted` MUST NOT appear in either file (`R9-4`).
- **R-003 (INT-006, DEC-023).** The selection MUST be read from the pasteboard handed to the service
  handler, synchronously, before the handler returns. Invoking the feature MUST NOT require Echo to
  be frontmost, MUST NOT require the user to switch applications, and MUST NOT depend on which
  transcription provider (`transcription_provider`) is selected (the concrete config read is
  `SD-009`).

**Content**

- **R-004 (DEC-024).** The spoken content MUST be an executive summary of the selection, produced by
  a prompt that instructs compression to roughly one third of the original length, flowing prose
  suitable for reading aloud, and output of the summary only. There MUST NOT be a verbatim-reading
  mode, prompt variant, or code path.
- **R-021 (DEC-024).** The same prompt MUST be used for every selection length. There MUST NOT be a
  short-selection branch, minimum-length threshold, or special "read it as-is" mode; very short
  selections flow through the identical path (`SD-007`).
- **R-005 (DEC-025).** The summary step MUST call Gemini on Vertex AI with model `gemini-3.5-flash`,
  on the endpoint form `https://aiplatform.googleapis.com/v1/projects/{project}/locations/{location}/publishers/google/models/{model}:generateContent`,
  using a bearer token minted by the existing `VertexTokenProvider` and the persisted
  `gemini_project` / `gemini_location`.
- **R-006 (INT-006).** The summary text MUST be synthesized to speech on Vertex AI as a single
  complete audio buffer, and that whole buffer MUST be played. The synthesis model and voice are
  agent-owned constants (`SD-002`, `SD-003`).
- **R-012 (DEC-028).** Exactly one fixed built-in voice MUST be used for every user and every
  invocation. There MUST be no voice picker, voice list, voice setting, or any other voice-selection
  UI.

**Playback**

- **R-007 (DEC-026).** Playback MUST offer pause/resume: pausing halts audio at its current position,
  and resuming continues from that position (never from the start or from a stale position).
- **R-008 (DEC-026).** Playback MUST offer back 10 seconds and forward 10 seconds, seeking exactly
  10 seconds and clamped to the track bounds (`[0, duration]`). A seek MUST NOT by itself toggle the
  play/pause state. End-of-track has exactly **one deterministic owner per case** and dismissal is
  one-shot (`SD-005`):
  - The **natural** end of the track while playing is signalled by
    `audioPlayerDidFinishPlaying(_:successfully:)`.
  - A forward seek that lands at the end while **playing** MUST end the track through the controller
    (stop + one end-of-track signal) rather than by waiting for a callback: measured on this platform,
    setting `currentTime` to exactly `duration` while playing is applied, but the playhead then **wraps
    to 0 and replays the whole track**, with the delegate firing only about a full track later — so
    trusting the delegate there would silently replay the summary, which `SD-005`/`N-5` forbid.
  - A forward seek that lands at the end while **paused** clamps to `duration` and leaves the panel
    open with the player still paused — measured: the seek applies, no callback fires, and a seek is
    not a finish.
  - Resuming while parked at the end MUST end the track instead of resuming, because measured
    `play()` at the end restarts the track from the beginning with no callback — which would be an
    accidental replay, forbidden by `SD-005`/`N-5`.
  - Whatever the source, at most one end-of-track signal may reach the presentation layer per playback;
    a second one (for example a late AppKit callback after the controller already ended the track) MUST
    be ignored.
- **R-009 (DEC-026).** Playback MUST offer close. Close MUST stop playback immediately and dismiss
  the controls.
- **R-010 (DEC-026, INT-006).** The controls MUST be visible while audio is playing and MUST be usable
  without activating Echo: clicking any control MUST leave the frontmost application unchanged, and
  audio MUST keep playing while the user's other application stays frontmost. This guarantee is
  scoped to the **warm** case, where Echo is already running; the cold-launch case (Echo not running,
  Launch Services starting it) is excluded and disclosed as `N-13` / §4.8 / `UC-18`.
- **R-011 (DEC-027).** The controls MUST display no summary text, transcript, or caption.

**Validation and failure**

- **R-013 (INT-006).** An empty or whitespace-only selection MUST be rejected explicitly, before any
  network call, with no audio and no controls shown.
- **R-014 (INT-006).** A selection longer than the bound in `SD-006` MUST be rejected explicitly,
  before any network call. Silent truncation is forbidden.
- **R-015 (DEC-025).** If no readable config exists or the persisted `gemini_project` is empty, the
  invocation MUST be rejected explicitly, before any network call, with a message naming the missing
  setting (which reader and which readiness gate is `SD-009`).
- **R-016 (INT-006).** Authentication MUST use the existing ADC token provider. When ADC is missing,
  unreadable, of an unsupported type, or the token refresh fails, the invocation MUST fail
  explicitly with an actionable reason; it MUST NOT crash and MUST NOT play audio.
- **R-017 (INT-006).** A non-2xx response MUST fail explicitly and carry the HTTP status plus Google's
  own reason (`error.status`, else `error.message`); a body that cannot be parsed into a summary MUST
  fail explicitly as a malformed response; a parseable but empty summary MUST fail explicitly.
- **R-018 (INT-006).** Audio that cannot be decoded MUST fail explicitly and MUST NOT present
  controls. Audio that decodes but cannot start (`AVAudioPlayer.play()` returns false, e.g. no output
  device) MUST fail with its own distinct reason rather than being reported as an undecodable file, so
  the status stays actionable.
- **R-019 (INT-006, DEC-023).** Failures MUST NOT be silent, and this requirement states exactly what
  each failure class gets rather than an absolute the Services mechanism cannot meet:
  - **Every** failure (pre-flight and post-return) MUST write exactly one **failure** diagnostic line to
    `~/logs/echo_diagnostics.log` and MUST update Echo's existing status line, both written by the
    coordinator and by nothing else (the handler writes neither; stage-transition lines are separate and
    §10.1 counts failure lines only). **These two are the guaranteed
    user-visible channels for every failure class.** The status update renders through the pre-existing
    status path, which appends its own `runtime_override=Status: …` line (`AppDelegate.swift:217-238`);
    that renderer line is pre-existing, is not a failure line, and is not counted by this requirement
    (`R9-5`).
  - **Pre-flight rejections only** (R-013/R-014/R-015/R-020) MUST *additionally* set the service
    handler's `error` out-parameter to a non-nil string. That is the documented contract for a failed
    service, and it is cheap, but it MUST NOT be relied on as a user-visible channel: Apple's Services
    Implementation Guide states that the method "simply sets the pointer given by the error argument to
    a non-nil `NSString` and returns. The error message is logged to the console", and a probe of a real
    `NSServices` provider plus `NSPerformService` confirmed the calling application creates **no window
    and no alert** (`windows_after=[]`) while the call still returns true. Setting it is therefore
    bookkeeping/console output, not an alert.
  - **Post-return failures** (R-016/R-017/R-018) necessarily lack even that out-parameter: the selector
    has already returned, so the log line and status line are *all* the reporting there is. This is a
    disclosed limit of the `DEC-023` trigger, chosen over inventing a failure HUD nobody asked for
    (`N-6`, `SD-012`); the log line is the audit trail, and the status line is the visible one.
  The per-class channels are agent-owned (`SD-012`); the log-content rules are `SD-011`.
- **R-020 (DEC-026).** At most one run may be in flight, and the busy window MUST span the **whole**
  run — from acceptance until the presentation layer reports that playback is over (natural end,
  seek-to-end, or close), or until the run fails before playback starts. Concretely: the coordinator
  holds its run flag until the presenter's completion hook fires, **and** the busy test is
  `isSpeaking || presenter.isPlaying`, so a missed completion cannot silently unblock it. A new
  invocation inside that window MUST be rejected explicitly as busy (`SD-008`) and MUST NOT interrupt,
  replace, or layer over the current playback (`UC-10`).

---

## 3. Architecture and component boundaries

One feature, one vertical slice. No new module, layer, factory, or protocol hierarchy.

### 3.1 New files

| File | Contents | Why separate |
|---|---|---|
| `Sources/superwhisper/SpeakWithEcho.swift` | `SpeakWithEchoError`, `SpeakPlaybackStart`, `SpeakWithEchoService`, `SpeakRequest`, `SpeakWithEchoSelection`, `SpeakWithEchoPreflight`, `SpeakWithEchoPrompt`, `SpeakWithEchoEndpoints`, `VertexTextSummarizer`, `VertexSpeechSynthesizer`, `SpeakWithEchoDependencies`, `@MainActor SpeakWithEchoCoordinator`, plus the AppKit-free playback seam `SpeakAudioPlaying` (one protocol, with `extension AVAudioPlayer: SpeakAudioPlaying {}`; its requirement signatures must match `AVAudioPlayer`'s, see §6), `SpeakPlaybackPosition`, `@MainActor SpeakPlaybackController` and `SpeakControlsLayout` | Keeps the feature's network/validation seam in one non-AppKit file, mirroring how `GeminiTranscriber.swift` holds a provider seam. The playback seam lives here too so the seek/pause/resume/close logic is unit-testable without a window server |
| `Sources/superwhisper/UI/SpeakControlsPanel.swift` | `SpeakControlsPanel` (`NSPanel` subclass), `SpeakPanelConfiguration` (the panel's pinned AppKit configuration — `R8-5`), `@MainActor SpeakAudioPresenter` (builds the `AVAudioPlayer` and the panel, owns the `AVAudioPlayerDelegate` hook, routes the four buttons into `SpeakPlaybackController`) | AppKit/AVFoundation code belongs with the existing `UI/` files; §6's sketch spans both new source files, and the config struct lives here with the panel it configures (`R9-9`) |
| `Tests/EchoTests/SpeakWithEchoTests.swift` | Default-suite, fully offline tests | Injection idiom mirrors `GeminiTranscriberTests`/`VertexAuthTests` |
| `Tests/EchoTests/SpeakWithEchoLiveTests.swift` | Env-gated live tests, skipped by default | Keeps the paid-network tests physically separate from the offline suite |

### 3.2 Existing files touched (small, local edits)

| File | Edit |
|---|---|
| `Sources/superwhisper/AppDelegate.swift` | Set `NSApp.servicesProvider = self` via a small `registerServicesProvider()` called during `applicationDidFinishLaunching`; add the `@objc speakWithEcho(_:userData:error:)` handler with the `AutoreleasingUnsafeMutablePointer<NSString?>` out-parameter (`R8-1`); own one `SpeakAudioPresenter` and one `SpeakWithEchoCoordinator`; route coordinator status to the existing `store.send(.runtimeOverrideUpdated(...))` path; add the internal test-only `init(speakCoordinator:presenter:)` so §10.1's handler tests can observe that a rejected pre-flight starts nothing (`R3-14`) |
| `scripts/install_app.sh` | Add the `NSServices` array to the Info.plist heredoc (~lines 35–62) |
| `scripts/package_release.sh` | Add the identical `NSServices` array to the Info.plist heredoc (~lines 44–71) |
| `README.md` | Short section for the Services trigger, Gemini requirement, and the four controls |
| `AGENTS.md` | `DEC-022` ("Keep AGENTS.md and README in sync with the shipped version"): add the two new source files and the new test file to the module list (~`AGENTS.md:11-22`) and correct the test-status line (~`AGENTS.md:26`, "85 tests" → the new count) |
| `docs/SETUP.md` | `DEC-020` ("docs/SETUP.md is the single document to hand a coding agent: repo map, install, and credentials for both providers"): the §2 repo map lists both the module list and the test count and would otherwise be stale. Update the repo map (2 new files + new test count) and add the Speak with Echo trigger to §1's feature list plus a one-line note that it needs Gemini/Vertex. **Decision:** touch it, because `DEC-020` makes this file part of what must not go stale for a coding agent, and two of its lines are made false by this change. |
| `devlogs.md` | Phase entry for this work |
| `Sources/superwhisper/UI/EchoWindowController.swift` | **No change required.** It already exposes `update(permissionText:runtimeText:)`, which is the status surface used for progress/failure text |

`Package.swift`, `AppConfig`/`PersistedConfig`, the transcriber types, and the dictation path are
**not** modified.

### 3.3 Reuse (no duplicate implementations)

- `VertexTokenProvider` (`actor`, `accessToken(now:)`, `VertexAuthError`) — unchanged, injected as a
  `TokenProvider` closure, exactly as `VertexGeminiTranscriber` does.
- `AppConfig` / `AppConfig.loadForDisplay()` — the only config reader.
- `VertexGeminiTranscriber.extractText(from:)` and `.failureReason(statusCode:body:)` — pure,
  endpoint-family-correct parsers for the summary response; reused instead of copied (`SD-010`).
- `EchoLogger.log` for diagnostics; `AppEvent.runtimeOverrideUpdated` for the status line.
- `AVAudioPlayer` (AVFoundation is already imported by `AppDelegate`/`DictationController`).

No refactor of existing files is in scope: the transcriber's `map(authError:)` is **not** extracted
into a shared helper, because that would touch a working, tested path for no behavioral gain.
`SpeakWithEchoError` therefore carries its own small auth mapping that mirrors the existing one.

Implementation note (non-normative): the `SpeakAudioPlaying` protocol is a *one-protocol, one-line*
seam (`extension AVAudioPlayer: SpeakAudioPlaying {}`), not a hierarchy — it exists so the four
control behaviours and the end-of-track path can be tested offline with a fake player instead of a
window server. AppKit stays in `UI/SpeakControlsPanel.swift`: the `SpeakAudioPresenter`, the
`SpeakControlsPanel` it configures and the `SpeakPanelConfiguration` it reads; `SpeakWithEcho.swift`
is AppKit-free (its only platform import is AVFoundation, for the one-line `AVAudioPlayer`
conformance) (`R9-9`).

### 3.4 Boundaries

```
other app ──Services──▶ AppKit ──selector──▶ EchoAppDelegate.speakWithEcho(_:userData:error:)
                                                   │  (main thread, synchronous)
                                                   ├─ NSPasteboard.string(forType: .string)
                                                   └─ SpeakWithEchoCoordinator.start(selection:)
                                                          │ pre-flight lives ONLY here (emptiness, size,
                                                          │ config, busy) — no second check in the handler
                                                   ├─ .failure ─▶ coordinator already wrote the single
                                                   │              log line + single status; the handler
                                                   │              sets ONLY the error out-parameter
                                                   └─ .success ─▶ returns immediately
                                                          ▼ Task { } (main actor, awaits I/O)
                                       VertexTextSummarizer  ──▶ Vertex generateContent (gemini-3.5-flash) ──▶ summary text
                                       VertexSpeechSynthesizer ─▶ Vertex generateContent (TTS model)        ──▶ WAV Data
                                       SpeakAudioPresenter.play(Data) ──▶ AVAudioPlayer + SpeakControlsPanel
```

Ownership (one writer per artifact — `R4-6`):

- `EchoAppDelegate` (@MainActor): service provider registration, pasteboard read, setting the error
  out-parameter from the coordinator's `.failure`, and rendering whatever status the coordinator emits.
  It observes no pre-flight rule itself and writes **no** log line or status of its own.
- `SpeakWithEchoCoordinator` (@MainActor): **sole** owner of pre-flight and of the busy flag, plus
  per-invocation dependency construction, and the **sole writer** of every stage status and of the one
  diagnostic log line per failure (rejection included). Its `log`/`onStatus` closures are injectable, so
  a test observes exactly one of each without touching the human's diagnostics log.
- `SpeakAudioPresenter` (@MainActor): the panel and the one `AVAudioPlayer`; the four control actions;
  the `audioPlayerDidFinishPlaying` finish route; and the **completion hook** (`onPlaybackEnded`,
  invoked exactly once per playback) through which the coordinator learns the run is over — the busy
  window therefore outlives play-start (`R-020`).
- `VertexTextSummarizer` / `VertexSpeechSynthesizer` (Sendable structs): request construction,
  transport, response parsing. No UI, no state.

---

## 4. Data model, I/O contracts, validation, state, side effects, failures

### 4.1 Types (normative names/shapes; bodies in §6)

```swift
enum SpeakWithEchoError: Error, Equatable, Sendable {
    case emptySelection
    case selectionTooLong(characterCount: Int)
    case notConfigured
    case busy
    case transportUnavailable
    case api(statusCode: Int, reason: String)
    case malformedResponse
    case emptySummary
    case audioUndecodable       // AVAudioPlayer(data:) could not decode the bytes (R-018)
    case playbackUnavailable    // decoded, but AVAudioPlayer.play() returned false (e.g. no output device)

    var shortReason: String { get }   // single user-facing phrase per case
}

struct SpeakRequest: Equatable, Sendable {
    let selection: String   // trimmed, non-empty, <= SpeakWithEchoSelection.maximumCharacters
    let project: String     // non-empty
    let location: String    // non-empty
}

/// What the presentation seam reports back, so a decode failure and a start failure cannot be
/// conflated (R-018).
enum SpeakPlaybackStart: Equatable, Sendable {
    case started
    case undecodableAudio
    case outputUnavailable
}
```

### 4.2 Validation boundaries

| Boundary | Rule | On violation |
|---|---|---|
| Pasteboard read | `pboard.string(forType: .string)`; `nil` is treated as empty | `emptySelection` |
| Selection normalisation | trim leading/trailing whitespace and newlines | trimmed value is what flows onward |
| Selection emptiness | trimmed value must be non-empty | `emptySelection` |
| Selection size | `trimmed.count <= SpeakWithEchoSelection.maximumCharacters` (100 000, `SD-006`) | `selectionTooLong(characterCount:)` |
| Config presence | `AppConfig.loadForDisplay()` must return a config with non-empty `geminiProject` | `notConfigured` |
| Concurrency | coordinator must not already be running | `busy` |
| Summary response | parseable `candidates[0].content.parts[*].text`, joined and trimmed, non-empty | `malformedResponse` / `emptySummary` |
| Synthesis response | a part with `inlineData.mimeType` beginning `audio/` and a base64-decodable `inlineData.data` | `malformedResponse` |
| Audio decode | `AVAudioPlayer(data:)` must succeed | `audioUndecodable` |

Nothing else is validated; in particular the selection's *language* and *content* are not inspected.

### 4.3 Wire payloads (exact)

**Summary call** (R-005):

```
POST https://aiplatform.googleapis.com/v1/projects/{project}/locations/{location}/publishers/google/models/gemini-3.5-flash:generateContent
Authorization: Bearer <ADC-minted token>
Content-Type: application/json
```

```json
{
  "contents": [
    { "role": "user", "parts": [ { "text": "<SpeakWithEchoPrompt.summarize>\n\n<selection>" } ] }
  ],
  "generationConfig": { "temperature": 0, "maxOutputTokens": 65536, "thinkingConfig": { "thinkingBudget": 0 } }
}
```

Mirrors the existing `VertexGeminiTranscriber.requestBody` shape minus the inline audio. Response
parsing reuses `VertexGeminiTranscriber.extractText(from:)`.

**Synthesis call** (R-006; model/voice per `SD-002`/`SD-003`):

```
POST https://aiplatform.googleapis.com/v1/projects/{project}/locations/{location}/publishers/google/models/gemini-3.8-flash-tts:generateContent
Authorization: Bearer <ADC-minted token>
Content-Type: application/json
```

```json
{
  "contents": [ { "role": "user", "parts": [ { "text": "<summary>" } ] } ],
  "generationConfig": {
    "responseModalities": [ "AUDIO" ],
    "speechConfig": { "voiceConfig": { "prebuiltVoiceConfig": { "voiceName": "Kore" } } }
  }
}
```

Deliberately minimal, per the documented TTS surface: no `temperature`, no `thinkingConfig` (those
belong to the text models; an unsupported field would be a 400). Expected response (verified live in
`RES-006` for this model family):

```json
{ "candidates": [ { "content": { "parts": [ { "inlineData": { "mimeType": "audio/wav", "data": "<base64 RIFF…>" } } ] } } ] }
```

**Locality (R5-5).** Both calls use the persisted `gemini_location` (`DEC-012`'s user-editable
field) — the same value for the summary and the synthesis step, so a run never splits across locations
silently. `RES-006` verified TTS availability on `locations/global` **only**; availability elsewhere is
**unverified**, so a user with a non-global location gets an explicit Google error rather than a silent
fallback (nothing here forces `global`, and `SD-002`'s earlier "on `locations/global`" wording was
wrong about the wired value). `ECHO_LIVE_SPEAK_LOCATION` exists so that gap can be probed deliberately,
and M-7 records the location a walkthrough actually used.

The synthesizer accepts any `audio/*` inline part and returns its decoded bytes; playability is
decided by the single decode gate (§4.2), so an unexpected headerless format fails as
`audioUndecodable` with the received mime type logged. The synthesis request uses
`timeoutInterval = 180` (TTS generation for a multi-minute summary can exceed URLSession's 60 s
default); the summary request uses the default.

### 4.4 Prompt (`SpeakWithEchoPrompt.summarize`) — text is non-normative, required content is normative

Required content (R-004, R-021): executive summary; roughly one third of the length; keep the main
claim and the facts/names/numbers that carry meaning; flowing prose for reading aloud; no headings,
bullets, markdown, preamble, or closing remarks; output only the summary; and the instruction that
text already too short to compress is returned essentially unchanged (`SD-007`).

```text
Summarize the text that follows as an executive summary of roughly one third of its length.
Keep the main claim and the facts, names and numbers that carry its meaning; drop repetition and
detail a listener can infer. Write flowing prose that can be read aloud: no headings, no bullet
points, no markdown, no preamble, no closing remarks, and no reference to these instructions.
If the text is already too short to compress, return it essentially unchanged.
Output only the summary.
```

### 4.5 State ownership

| State | Owner | Persisted? |
|---|---|---|
| Selection text | coordinator task, then synthesizer request body | No — in memory only |
| Summary text | coordinator task | No — in memory only, never displayed (`DEC-027`), never logged (`SD-011`) |
| Generated audio | `Data` handed from synthesizer to presenter | No — in memory only (`SD-004`); released on dismissal |
| `isSpeaking` busy flag | `SpeakWithEchoCoordinator` (@MainActor) | No — set on acceptance and cleared **only** when the presentation layer reports the playback over, or when the run fails before playback starts (`R-020`) |
| Panel + `AVAudioPlayer` | `SpeakAudioPresenter` (@MainActor) | No — created on ready, released on dismissal; `onPlaybackEnded` is the completion hook that releases the coordinator's busy flag |
| Token cache | existing `VertexTokenProvider` actor | In memory, unchanged |

No new `config.json` key, no temp audio file, no on-disk artifact. `EchoLogger` appends to the
existing diagnostics log — that is the only write the feature performs.

### 4.6 Side effects

- Two Vertex AI `generateContent` calls per invocation, billed to the project in the user's config
  (the price of `DEC-025`/`INT-006`; disclosed here, not separately approved).
- One status-line update per stage; one diagnostic log line per stage transition and per failure (the
  pre-existing status renderer appends its own `runtime_override=Status: …` line for the status update —
  that renderer line is not a failure line, `R-019`).
- Audio output through the default output device.
- No clipboard write, no keystroke synthesis, no TCC prompt, no config write.

### 4.7 Failure behaviour (exhaustive)

| Situation | Stage | Result | User-visible outcome |
|---|---|---|---|
| Selection missing / whitespace only | pre-flight (sync) | `.emptySelection` | service `error` out-parameter set (console-logged, **no alert** — R-019); status + log; no panel |
| Selection > 100 000 chars | pre-flight (sync) | `.selectionTooLong` | as above |
| No config / empty `gemini_project` | pre-flight (sync) | `.notConfigured` | as above, message names `gemini_project` |
| Another run in flight | pre-flight (sync) | `.busy` | as above |
| ADC missing / unreadable / unsupported type | auth (async) | `.api(401, "gemini auth: …")` | status + log only; no panel |
| Token refresh non-2xx | auth (async) | `.api(<status>, "gemini auth: <google reason>")` | as above |
| Token response unparseable / not HTTP (`VertexAuthError.malformedTokenResponse`) | auth (async) | `.malformedResponse` (the mirrored `map(authError:)`) | status + log; no panel |
| Transport error | both calls (async) | `.transportUnavailable` | as above |
| Non-2xx from Vertex | both calls (async) | `.api(statusCode, reason)` (`error.status`, else `error.message`, else `HTTP <code>`) | as above; reason printed in status |
| Body not parseable as a summary | summary (async) | `.malformedResponse` | as above |
| Summary parses but is empty | summary (async) | `.emptySummary` | as above; synthesis is never called |
| No `audio/*` inline part / base64 undecodable | synthesis (async) | `.malformedResponse` | as above |
| Bytes not decodable by `AVAudioPlayer` | playback (async) | `.audioUndecodable` | as above; no controls appear |
| Bytes decode but `AVAudioPlayer.play()` returns false (e.g. no output device) | playback (async) | `.playbackUnavailable` | status + log with its own reason; panel dismissed; **never** reported as `audioUndecodable` (R-018) |
| Playback reaches the end naturally, while playing | playback | normal end | the **delegate** (`audioPlayerDidFinishPlaying`) fires the single end-of-track signal → controls dismiss (`SD-005`, `UC-14`) |
| Forward 10 s lands at the end **while playing** | playback | normal end | clamped to `duration`; the **controller** fires the single end-of-track signal and stops the player (measured: the seek applies, then the playhead wraps to 0 and replays, with the delegate firing only about a full track later — so the delegate must not be the trigger here) → controls dismiss (`R-008`, `SD-005`) |
| Forward 10 s lands at the end **while paused** | playback | normal | clamped to `duration`; the player stays paused, no end-of-track signal, panel **stays open** (measured: the seek applies and no callback fires) — a seek is not a finish (`R-008`) |
| Resume while parked at the end | playback | normal end | the controller ends the track instead of resuming (measured: `play()` at the end restarts the track from the beginning with no callback, which would be an accidental replay) → controls dismiss (`R-008`, `SD-005`) |
| Back 10 s at/past the start | playback | normal | clamped to `0`; play/pause state unchanged (`R-008`) |

No broad `catch`-and-ignore exists anywhere in this path: each stage maps its failure to one
`SpeakWithEchoError` case, logs once, updates status once, and returns.

**Acknowledged deviation from a standing human preference (for review, not silent).** The human's
standing instruction is "do not add `try`/`catch` blocks unless I explicitly ask; let exceptions
surface". `R-016`–`R-019` deliberately keep the mapping style above instead, because this is a new
network path on a user-invoked background service where an uncaught `URLError`/decode throw would
produce no status, no log line and no user-visible reason — the exact outcome `INT-006` cannot tolerate.
The mandated shape is the **accepted repo precedent**, not a new invention: `VertexGeminiTranscriber`
does the same `do/catch` + map-to-typed-failure at its auth, transport and API-error stages
(`GeminiTranscriber.swift:71-77, 86-91, 99-105`), and the repo `AGENTS.md` endorses `try?` + explicit status/log
updates on genuinely recoverable runtime paths while forbidding broad catch-and-ignore. Every mapping here
is narrow (one typed error per stage), never swallowing: nothing is caught without producing a typed
failure, a log line and a status. Flagged here so the human can object in review; if the preference wins,
the requirements change with it (they cannot be met silently otherwise).

### 4.8 Known limitations (disclosed, not silently implied)

1. **Cold-launch focus.** If Echo is not running, invoking the Service makes Launch Services launch
   it; `applicationDidFinishLaunching` shows the window and calls
   `NSApplication.shared.activate(ignoringOtherApps: true)` (`AppDelegate.swift:73-74`), so on that
   first invocation the user's app does **not** stay frontmost. `R-010` is the warm guarantee; the
   cold path keeps the existing launch behaviour (`N-13`) and is checked in M-7 rather than "fixed"
   by adding a launch-behaviour branch.
2. **Failure reporting through the Services mechanism.** The `error` out-parameter is set for pre-flight
   rejections, but Apple documents it as console-logged and a probe confirmed the caller shows no alert
   (`windows_after=[]`); post-return failures have no out-parameter at all because the selector has already
   returned (`R-019`). In practice the diagnostics log line and Echo's status line are the only user-visible
   reporting for every failure class.
3. **Cross-app window ordering is specified, not measured.** §6 pins `level = .floating`,
   `isFloatingPanel`, `hidesOnDeactivate = false` and `[.canJoinAllSpaces, .fullScreenAuxiliary]` so the
   controls survive the user clicking back into the other app, but no ordering experiment was run; M-7
   step 6 exercises it (raise the other app's window, then click a control) and it stays a residual
   manual check rather than a verified guarantee.
4. **Scratch-bundle footprint: a possible TCC list entry.** Launching the scratch bundle exercises the
   normal launch path against the human's live config; because it has a distinct bundle id, macOS may
   add an unchecked entry for `com.echo.app.speakscratch` to a privacy list (no prompt is triggered —
   the app only *reads* permission state and attempts a listen-only event tap). The human's own bundle
   and grants are untouched; `M-8` records this and offers the scoped cleanup
   `tccutil reset All com.echo.app.speakscratch`.
5. **The scratch bundle shares `NSPortName = Echo` with the human's install** (`R5-12`), deliberately,
   because that is what the shipped plist does. M-7 therefore requires the human's app to be stopped (or
   explicitly recorded as running) before priming, so a delivery cannot be attributed ambiguously.
6. **Short-selection behaviour is a live observation.** See `SD-007`/`ASM-S1` and §7.1.

---

## 5. Flows

- **F-01 Invocation.** User selects text in another app → `Services ▸ Speak with Echo` → AppKit
  invokes `speakWithEcho(_:userData:error:)` on the main thread → the handler reads
  `pboard.string(forType: .string)` synchronously and calls `SpeakWithEchoCoordinator.start(selection:)`
  → `start` owns the whole pre-flight (emptiness, size, config, busy) and answers synchronously: on
  `.failure` the coordinator has already written the single diagnostic line and the single status for the
  rejection, and the handler's only remaining job is to set the `error` out-parameter to that error's
  reason; on `.success` the coordinator has already kicked off its detached run and the handler returns.
  The handler performs no pre-flight check of its own and writes no log/status, and the busy flag is only
  ever read inside `start` (no check-then-act race, one writer per artifact — `R4-6`).
- **F-02 Summary.** Coordinator sets busy, emits `Status: summarizing selection…`, calls
  `VertexTextSummarizer.summarize` (token → POST → parse) → summary text or a failure.
- **F-03 Synthesis.** Emits `Status: generating speech…`, calls `VertexSpeechSynthesizer.synthesize`
  (token → POST → inline `audio/*` part → base64 decode) → audio `Data` or a failure.
- **F-04 Playback.** Presenter builds `AVAudioPlayer(data:)`; on success shows the non-activating
  panel bottom-centre of the screen holding the pointer and starts playback; emits
  `Status: speaking (Pause, Back 10s, Forward 10s, Close)`; controls act as R-007/R-008/R-009. The
  panel is dismissed on Close, on the single end-of-track signal (`SD-005`), or — for a rejected
  selection — never, because playback never started. The end-of-track signal has one owner per case
  (`R-008`): the controller for a forward seek that lands at the end while playing and for a resume
  while parked at the end, the delegate for the natural end while playing; the presentation layer
  dismisses at most once per playback, and on dismissal the player and the audio are released.
- **F-05 Reporting.** Every stage transition and failure is logged; every failure updates the status
  line; pre-flight rejections additionally set the service `error` pointer, which per Apple is
  console-logged rather than alerted (`R-019`, measured).

---

## 6. API / interface sketch

Contract-bearing signatures are normative; bodies are not. `SpeakWithEchoService` holds the constants
that must match the plist.

```swift
enum SpeakWithEchoService {
    static let menuName = "Speak with Echo"      // must equal NSServices.NSMenuItem.default
    static let messageName = "speakWithEcho"     // must equal NSServices.NSMessage
}

enum SpeakWithEchoSelection {
    static let maximumCharacters = 100_000       // SD-006
    static func validate(_ raw: String) -> Result<String, SpeakWithEchoError>
}

enum SpeakWithEchoPreflight {
    /// Synchronous, network-free: emptiness, size, config, busy.
    static func check(
        config: AppConfig?,
        selection: String,
        isBusy: Bool
    ) -> Result<SpeakRequest, SpeakWithEchoError>
}

enum SpeakWithEchoPrompt {
    static let summarize: String                 // §4.4
}

enum SpeakWithEchoEndpoints {
    static let host = "https://aiplatform.googleapis.com"   // RES-002/RES-006: never {location}-aiplatform
    static func generateContent(project: String, location: String, model: String) -> URL
}

struct VertexTextSummarizer: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    typealias TokenProvider = @Sendable () async throws -> String

    static let model = "gemini-3.5-flash"                       // SD-001 (DEC-025)
    let project: String
    let location: String
    let model: String
    let tokenProvider: TokenProvider
    let dataLoader: DataLoader

    init(config: AppConfig, auth: VertexTokenProvider = VertexTokenProvider(), session: URLSession = .shared)
    init(project: String, location: String, model: String = VertexTextSummarizer.model,
         tokenProvider: @escaping TokenProvider, dataLoader: @escaping DataLoader)

    func summarize(_ text: String) async -> Result<String, SpeakWithEchoError>
    static func requestBody(text: String) -> Data          // pure, testable
    static func map(authError: Error) -> SpeakWithEchoError
}

struct VertexSpeechSynthesizer: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    typealias TokenProvider = @Sendable () async throws -> String

    static let model = "gemini-3.8-flash-tts"                   // SD-002
    static let voiceName = "Kore"                               // SD-003
    static let requestTimeout: TimeInterval = 180

    let project: String
    let location: String
    let voiceName: String
    let tokenProvider: TokenProvider
    let dataLoader: DataLoader

    init(config: AppConfig, auth: VertexTokenProvider = VertexTokenProvider(), session: URLSession = .shared)
    init(project: String, location: String, voiceName: String = VertexSpeechSynthesizer.voiceName,
         tokenProvider: @escaping TokenProvider, dataLoader: @escaping DataLoader)

    func synthesize(_ text: String) async -> Result<Data, SpeakWithEchoError>
    static func requestBody(text: String, voiceName: String) -> Data              // pure, testable
    static func extractAudio(from data: Data) -> (mimeType: String, bytes: Data)? // pure, testable
    static func map(authError: Error) -> SpeakWithEchoError
}

struct SpeakWithEchoDependencies: Sendable {
    let summarize: @Sendable (String) async -> Result<String, SpeakWithEchoError>
    let synthesize: @Sendable (String) async -> Result<Data, SpeakWithEchoError>
    /// Reports *why* playback could not start, so a decode failure and a start failure stay distinct
    /// (R-018): `.undecodableAudio` → `.audioUndecodable`, `.outputUnavailable` → `.playbackUnavailable`.
    let play: @Sendable (Data) async -> SpeakPlaybackStart

    static func live(
        project: String,
        location: String,
        presenter: SpeakAudioPresenter
    ) -> SpeakWithEchoDependencies
}

// MARK: AppKit-free playback seam (offline-testable; one protocol, one conformance)

protocol SpeakAudioPlaying: AnyObject {
    var currentTime: TimeInterval { get set }
    var duration: TimeInterval { get }
    var isPlaying: Bool { get }
    // `AVAudioPlayer.play()` is `open func play() -> Bool`, so the requirement must match that
    // signature: a `() -> ()` requirement does not conform (verified error under -swift-version 6:
    // "candidate has non-matching type '() -> Bool'"). The return is discardable at call sites.
    @discardableResult func play() -> Bool
    func pause()
    func stop()
}

extension AVAudioPlayer: SpeakAudioPlaying {}   // no wrapper type; the signature above is what makes it work

enum SpeakPlaybackPosition {
    static let skipInterval: TimeInterval = 10  // DEC-026 "10 seconds"
    /// Pure and total: clamps to [0, duration]; `reachedEnd` is true when the target is the end.
    /// **Invariant (R6-10):** only `skipForward` acts on `reachedEnd`; `skipBackward` never ends the
    /// track, so a backward seek in a zero-duration track returning `(0, true)` is inert by contract
    /// (the flag describes the *target*, not the direction).
    static func seek(
        current: TimeInterval,
        delta: TimeInterval,
        duration: TimeInterval
    ) -> (target: TimeInterval, reachedEnd: Bool)
}

/// Owns one player and the four behaviours. No AppKit, so it is unit-testable with a fake player.
/// End-of-track is one-shot: the controller emits `onEndOfTrack` at most once per playback, whichever
/// route triggered it (R-008).
@MainActor
final class SpeakPlaybackController {
    init(player: SpeakAudioPlaying, onEndOfTrack: @escaping () -> Void)
    private(set) var didEnd: Bool
    var pauseResumeTitle: String { get }        // "Pause" while playing, "Resume" while paused
    /// Pause keeps the position; resume continues from it. If the player is parked at the end,
    /// this ends the track instead of resuming (measured: `play()` at the end restarts from the
    /// beginning with no callback — an accidental replay, forbidden by SD-005).
    func togglePauseResume()
    func skipBackward(by: TimeInterval)         // clamped at 0; never changes play/pause state
    /// Clamps to `duration`. If the player is playing and the target reaches the end, the controller
    /// stops the player and emits `onEndOfTrack` itself (measured: the seek applies but the playhead
    /// then wraps to 0 and replays, so waiting for the delegate would replay the track). If paused, it
    /// only clamps — no signal, panel stays.
    func skipForward(by: TimeInterval)
    func handlePlaybackFinished()               // the delegate path (natural end): emits once (UC-14)
    func close()                                // AVAudioPlayer.stop(); emits once (R-009)
}

enum SpeakControlsLayout {
    /// Exactly the four control titles, in order; the panel has no other text-bearing view (R-011).
    static func titles(pauseResumeTitle: String) -> [String]   // [pauseResumeTitle, "Back 10s", "Forward 10s", "Close"]
}

@MainActor
final class SpeakWithEchoCoordinator {
    /// `makeDependencies: nil` means the live wiring
    /// (`SpeakWithEchoDependencies.live(project:location:presenter:)`);
    /// `isPlaybackActive: nil` means `{ presenter.isPlaying }`.
    init(
        presenter: SpeakAudioPresenter,
        onStatus: @escaping (String) -> Void,
        log: @escaping (String) -> Void = { EchoLogger.log($0) },   // injectable: tests record instead of writing the human's log
        loadConfig: @escaping () -> AppConfig? = { AppConfig.loadForDisplay() },
        makeDependencies: ((SpeakRequest, SpeakAudioPresenter) -> SpeakWithEchoDependencies)? = nil,
        isPlaybackActive: (() -> Bool)? = nil
    )
    private(set) var isSpeaking: Bool          // set on acceptance, cleared by playbackDidEnd()/failure
    /// `isSpeaking || isPlaybackActive()` — the busy window covers playback, not just the network steps.
    func busy() -> Bool
    /// Called (via `presenter.onPlaybackEnded`) exactly once per playback; clears the busy flag.
    func playbackDidEnd()
    /// Synchronous pre-flight, then a detached run. On `.failure` the coordinator has already written the
    /// one log line and the one status for the rejection; the service handler only forwards the error's
    /// reason to its `error` out-parameter (`R4-6`: one writer per artifact).
    func start(selection: String) -> Result<SpeakRequest, SpeakWithEchoError>
}

@MainActor
final class SpeakAudioPresenter: NSObject, @MainActor AVAudioPlayerDelegate {
    /// Builds the player, shows the panel and starts playback. Returns `.undecodableAudio` when
    /// `AVAudioPlayer(data:)` throws, `.outputUnavailable` when it builds but `play()` returns false,
    /// `.started` otherwise.
    func play(_ audio: Data) -> SpeakPlaybackStart
    /// Idempotent teardown: the **first** teardown of a playback clears `isPlaying` and invokes
    /// `onPlaybackEnded` exactly once (R-020's completion signal); later calls are no-ops.
    func dismiss()
    private(set) var isPlaying: Bool
    /// Set by the coordinator at accept time; the presenter calls it exactly once per playback, after
    /// teardown, so the coordinator can clear its busy flag at the real end of the run.
    var onPlaybackEnded: (() -> Void)?

    /// The one AppKit→logic hook for the natural end of the track. AppKit fires it when playback
    /// reaches the end while playing — it does **not** fire for a seek (measured), which is why the
    /// controller owns the seek-to-end case and why a paused forward seek leaves the panel open.
    /// It opens with `guard player === self.player else { return }`, so a late or foreign callback
    /// (e.g. from a previous run's player) cannot tear down the current playback. That guard has to
    /// live here rather than in `dismiss()`: `dismiss()` takes no player and cannot know which one
    /// ended (R6-6, R7-6).
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool)
    // → playbackController.handlePlaybackFinished() → (one-shot) onEndOfTrack → dismiss()
}

/// The panel's AppKit configuration, extracted from the view so it is assertable **without a window
/// server** (R8-5). A `.normal`-level, activating panel would pass every other gate while breaking
/// R-010's "controls stay visible while audio is playing" and UC-15's "clicks land".
struct SpeakPanelConfiguration: Equatable {
    let styleMask: NSWindow.StyleMask
    let level: NSWindow.Level
    let isFloatingPanel: Bool
    let hidesOnDeactivate: Bool
    let becomesKeyOnlyIfNeeded: Bool
    let collectionBehavior: NSWindow.CollectionBehavior

    static let controlsPanel = SpeakPanelConfiguration(
        styleMask: [.nonactivatingPanel, .titled],   // no .closable: the four buttons are the controls
        level: .floating,
        isFloatingPanel: true,
        hidesOnDeactivate: false,
        becomesKeyOnlyIfNeeded: true,
        collectionBehavior: [.canJoinAllSpaces, .fullScreenAuxiliary]
    )
}

final class SpeakControlsPanel: NSPanel {
    override var canBecomeKey: Bool { true }       // clicks work without activating the app

    init() {
        let c = SpeakPanelConfiguration.controlsPanel
        super.init(contentRect: .zero, styleMask: c.styleMask, backing: .buffered, defer: false)
        level = c.level
        isFloatingPanel = c.isFloatingPanel
        hidesOnDeactivate = c.hidesOnDeactivate
        becomesKeyOnlyIfNeeded = c.becomesKeyOnlyIfNeeded
        collectionBehavior = c.collectionBehavior
        // placed bottom-centre of the screen holding the pointer
        //   (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main)
        // and shown with orderFrontRegardless(), so it appears without activating Echo.
    }
}
```

App delegate additions:

```swift
@MainActor
final class EchoAppDelegate: NSObject, NSApplicationDelegate {
    override init()                               // production: builds the live presenter + coordinator
    /// Test-only seam (internal, not public API): lets a test inject a coordinator built on stub
    /// dependencies, so "pre-flight rejected ⇒ nothing started" is observable (R3-14, §10.1).
    init(speakCoordinator: SpeakWithEchoCoordinator, presenter: SpeakAudioPresenter)

    func registerServicesProvider()                // NSApp.servicesProvider = self; callable from a test
    // called from applicationDidFinishLaunching

    @objc func speakWithEcho(
        _ pboard: NSPasteboard,
        userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString?>   // `NSString **`; the pointee starts nil
    )
}
```

**Why the out-parameter is optional (`R8-1`).** A service out-parameter *is* `NSString **`: the caller
hands in a variable that starts `nil`, and the handler may set it. `AutoreleasingUnsafeMutablePointer<NSString>`
(non-optional) asserts a non-nil initial pointee the contract never guarantees. Measured on this machine
under `swiftc -swift-version 6` against the **non-optional** pointee, both caller shapes a test can write
are unusable:

- `var err: NSString! = nil` + `&err` **compiles** and then traps deterministically as soon as the handler
  writes through the pointer: `Fatal error: Unexpectedly found nil while implicitly unwrapping an
  Optional value`, `Trace/BPT trap: 5`, process exit 133 — i.e. `Exited with unexpected signal code 5`,
  the round-9 reviewer's measurement, reproduced here.
- `var err: NSString?` + `&err` **does not compile** — `cannot convert value of type
  'AutoreleasingUnsafeMutablePointer<NSString?>' to expected argument type
  'AutoreleasingUnsafeMutablePointer<NSString>'` — so §10.1's mandated `var err: NSString?` + `&err`
  idiom cannot be written against that signature at all.

The round-8 reviewer additionally measured a deterministic `SIGSEGV` in XCTest's `XCTMemoryChecker` when
a runtime-constructed message is written through the non-optional pointee; my own seven-message probe
(`as NSString`, `NSString(string:)`, `NSString(format:)`, `.copy()`, a helper return, the general
pasteboard, an out-of-scope message, plus the original two delegate shapes) did not hit *that* crash, so
the reproduced defect is the caller shape above (`R9-7`). The **optional pointee removes the trap**: it is
the exact translation of `NSString **`, it has the same ObjC ABI and the same
`speakWithEcho:userData:error:` selector (verified `responds(to:)` true for both pointee types), it cannot
assume a pointee the caller is not required to provide, and both the `var err: NSString?` and
`var err: NSString!` callers compile and run against it. Verified with the optional form:
`var err: NSString?` + `&err` compiles and reads back `handler message`; the empty-selection row reads
back `nothing selected`; and the oversize row reads back the interpolated
`selection too long (11 characters; limit 10)`.

Note on language mode (both verified by compiling under `swiftc 6.2.3 -swift-version 6`, the mode this
package builds in): the `@discardableResult func play() -> Bool` requirement is required for the
`extension AVAudioPlayer: SpeakAudioPlaying {}` conformance to exist at all, and the presenter needs the
**isolated conformance** `NSObject, @MainActor AVAudioPlayerDelegate` — the plain conformance fails with
`#ConformanceIsolation` ("conformance … crosses into main actor-isolated code"), because
`AVAudioPlayerDelegate` is not main-actor annotated in the SDK while the presenter is `@MainActor`.
The whole of this sketch (protocol, `AVAudioPlayer` conformance, pure seek helper, controller with the
one-shot guard, a fake player, the presenter, the dependency and coordinator shapes, and the delegate
sketch including the test-only initializer) typechecks as one file under `-swift-version 6`; the
compiler additionally required `override init()` on the `NSObject` subclass, which the sketch now shows.
Two further Swift 6 facts apply to the test seam and the live wiring (`R6-12`, both verified by
compiling): a **main-actor fake player** must declare an isolated conformance
(`final class FakeSpeakAudioPlayer: @MainActor SpeakAudioPlaying`, or the witness cannot satisfy the
nonisolated requirements), and `SpeakWithEchoDependencies.live`'s `play` must hop actors —
`{ data in await MainActor.run { presenter.play(data) } }` — because `SpeakAudioPresenter` is
`@MainActor` while the dependency closure is `@Sendable`.

The four control buttons are `NSButton`s on `SpeakControlsPanel` with selector actions on the
presenter and callback-style routing (`onPauseResume`, `onBack10`, `onForward10`, `onClose`), matching
the existing `EchoWindowController` convention. Titles (non-normative): `Pause`/`Resume`,
`Back 10s`, `Forward 10s`, `Close`.

---

## 7. Assumptions and agent decision log

### 7.1 Soft assumptions (`ASM-*`) this spec depends on

| ASM | Status in state | Dependency and consequence if false |
|---|---|---|
| `ASM-001` | `agent_derived` | The ~⅓ summary stays inside one synthesis request and one audio file, so back/forward seek within a single track (R-006/R-008). If false, synthesis must be chunked and seeking must cross chunk boundaries — a spec change to R-006/R-008 plus new tests. |
| `ASM-002` | `unverified` | A Services item is visible in the apps the user selects text in (`DEC-023`). If false, v1 has no trigger for that app; the item is the only trigger because no hotkey is allowed (R-002). Note: the verified behaviour is stronger than the assumption's wording — Launch Services can launch the provider on demand, but the first delivery after registration can fail until the provider has been launched once (see §11, M-5/M-6). No requirement is built on "Echo is running". |
| `ASM-004` | `agent_derived` | **Not adopted.** The synthesis model and voice are fixed by `SD-002`/`SD-003` as agent-owned choices, not human-approved, and no `R-*` cites `ASM-004`. `DEC-025` fixes only the summary model. |
| `ASM-005` | `agent_derived` | **Not adopted.** `DEC-026` requires a `close` control, nothing about retaining audio. `SD-004`/`SD-005` choose in-memory audio released on dismissal, so no replay/resume-after-close affordance exists and no user-visible behaviour depends on `ASM-005`. |

Spec-local soft assumption (not in `.hai/state.yaml`; proposed for the next checkpoint):
`ASM-S1` — *the summary model follows the prompt for text already shorter than its own summary and
returns it essentially unchanged* (`SD-007`). If false (e.g. it replies "too short to summarize"),
the consequence is a prompt-wording change inside `SD-007`, not a new code path or mode.

What is deterministically assertable about `ASM-S1` and what is not (stated rather than implied):
the offline suite proves the *structural* half — a short selection takes the identical path, produces
no error, hits no threshold, and reaches synthesis and playback (`R-021`); it cannot prove what the
model returns, because that requires a paid call. The substantive half is therefore only a **live
observation** (`ECHO_LIVE_SPEAK_SHORT=1`, §10.2) with the residual recorded here: if the live probe
shows a refusal or a meta-reply instead of the text, the fix is prompt wording inside `SD-007`, and
the observation must be re-run. No gate claims more than that.

The divergence from `ASM-004`/`ASM-005` should be re-recorded at the next intent checkpoint so the
state stops carrying agent-derived assumptions this spec does not follow.

### 7.2 Agent decision log (`SD-*`) — every entry is agent-owned and **not** human-approved

| SD | Decision | Rationale | Alternatives rejected | Exact change if the human disagrees |
|---|---|---|---|---|
| `SD-001` | The summary model is the compiled constant `gemini-3.5-flash`, not `config.geminiModel`. | `DEC-025` names the model unconditionally; `gemini_model` is the user-editable *transcription* field, so reading it would let an unrelated edit silently move the summary off `DEC-025`. | Reading `config.geminiModel`; adding a `gemini_summary_model` config key (new persisted surface, N-9). | One line: pass `config.geminiModel` into `VertexTextSummarizer`, or add the config key (then a new `R-*` for the key and `AppConfig`/`ConfigTests` updates). |
| `SD-002` | Synthesis model `gemini-3.8-flash-tts`, called on the **persisted** `gemini_location` (same value as the summary call), minimal TTS payload, `timeoutInterval = 180`. | `RES-006` (live probe) shows the model exists on `global` and returns a complete `audio/wav` part; the document-minimal payload avoids 400s from unsupported fields. Using the persisted location keeps one location per run and honours `DEC-012`; TTS availability outside `global` is unverified, which is an explicit failure rather than a silent redirect. | `gemini-3.8-flash-lite-tts`; `gemini-2.5-flash-preview-tts`/`-pro` (raw `audio/L16` needing a WAV header — new wrapping code); OpenAI TTS (N-7). | Swap the `model` constant (and, if the replacement returns raw PCM, add PCM→WAV wrapping in the synthesizer — new code, new tests). |
| `SD-003` | Exactly one voice, `Kore`, sent as `speechConfig.voiceConfig.prebuiltVoiceConfig.voiceName`. | `DEC-028` allows the default voice but the TTS API selects a voice explicitly; "default" therefore means *one fixed built-in voice for everyone, no picker*. `RES-006` did not record accepted voice names for this model, so the name is verified by the env-gated live probe (§10). | Omitting `speechConfig` (may be rejected / undefined voice); any voice-selection UI (forbidden by `DEC-028`). | One-line constant swap to another built-in voice accepted by the model; the no-picker contract (`R-012`) is unchanged. |
| `SD-004` | The generated WAV is held in memory and played with `AVAudioPlayer(data:)`; no temp file, nothing on disk. | Removes temp-file lifecycle, cleanup, and any retention/privacy question; a ~⅓ summary is a few MB. | Writing `$TMPDIR/echo-speak-*.wav` and playing from the URL; streaming. | Write the bytes to a temp file, play from the URL, delete on dismissal; behaviourally identical for the user. |
| `SD-005` | `close` stops playback, dismisses the panel, and releases the audio. The same dismissal happens at end-of-track, with **one deterministic trigger per case and a one-shot guard**: the delegate covers the natural end while playing; the controller covers a forward seek that lands at the end while playing (measured: the seek applies and the playhead then wraps to 0 and replays, with the delegate firing only about a full track later, so the delegate cannot be the trigger there) and a resume while parked at the end (measured: `play()` at the end restarts from the beginning with no callback, which would be an accidental replay); a paused seek to the end does **not** dismiss (measured: the seek applies, no callback). Any second end-of-track signal for the same playback is ignored. No replay/resume-after-close/re-open affordance exists. | `DEC-026` requires `close`; `ASM-005`'s "keep it for the session so it can be replayed" was never asked for and must not become visible behaviour. Leaving the trigger to the delegate alone does not work on this platform, and leaving a paused player parked at the end would either be dead UI or silently restart the track. | Keeping the audio and showing Play-again; auto-replaying; keeping the panel open after a natural finish; dismissing on a paused seek to the end; letting both the seek path and the delegate path dismiss. | Remove the end-of-track dismissal (panel lingers until Close), or retain the `Data` for a future replay affordance — the latter needs a new human decision and a new `R-*`. Reverting only the paused-seek clause means dismissing whenever a clamp reaches the end. |
| `SD-006` | Reject selections longer than 100 000 characters (no truncation). | Bounds cost, latency, and audio length for a single request/one track (`ASM-001`), and keeps the ~⅓ summary inside the TTS input budget. | Truncating silently (hides data loss); no bound at all (a whole-document selection would bill and play for many minutes). | Change the constant (or add a truncation path — that would need its own `R-*` and an explicit statement of what the listener loses). |
| `SD-007` | **Answer to the `open_questions` entry.** No short-selection behaviour is added: the same prompt serves every length, and text already shorter than its own ~⅓ summary comes back essentially unchanged (so it is effectively read aloud). No threshold constant, no branch, no verbatim mode. | `DEC-024` says "executive summary … not a verbatim reading", which forbids a verbatim *mode*; a threshold would be an invented product rule with no human source; the prompt instruction keeps one code path. This is the agent-owned, reversible answer the run authorises. | A minimum-length constant with a "read verbatim" branch (contradicts `DEC-024` as a mode); rejecting short selections with an error (invents a rule the human never stated); escalating a one-line reversible prompt choice. | Either change the prompt wording (still inside `SD-007`), or take a human decision for real new behaviour — reject short selections, or read them verbatim — which then needs its own `R-*` traced to that decision, a code path, and tests. |
| `SD-008` | A new invocation while a run is in flight is rejected as `.busy`, and the run stays in flight **until the presentation layer reports playback over** (or the run fails before playback); it never interrupts or replaces the current playback. | Mirrors the existing `DictationBehavior.keyDownDecision → .busy` precedent for the same "one operation at a time" problem, and keeps the four controls bound to exactly one playback (`R-020`). | Interrupting and restarting with the new selection; queueing selections. | Stop the current playback and start the new one (single change in the coordinator's busy branch; `R-020` would be reworded). |
| `SD-009` | Read the persisted `gemini_project`/`gemini_location` through `AppConfig.loadForDisplay()` and require only a non-empty project; do **not** require `transcription_provider == gemini`, and add no config key. | `DEC-025` makes the speech path Gemini-based regardless of the dictation provider; `AppConfig.load()` gates readiness per provider and would wrongly reject a Gemini-configured app that is currently dictating through OpenAI. | Requiring the user to select Gemini first (unrequested friction); a new `speech_*` config block (new persisted surface). | Change the gate (e.g. require the Gemini provider selection) — a behaviour change that would need human sign-off plus tests. |
| `SD-010` | Reuse `VertexTokenProvider`, `AppConfig`, `VertexGeminiTranscriber.extractText(from:)`/`.failureReason(statusCode:body:)`, and `EchoLogger`; no provider-dispatch factory in v1 (one synthesis backend). | `RES-008` (reuse the existing seams) plus the repo's reuse-first/minimal-diff rules; a factory with one case is speculative. | Duplicating the JSON parsers; adding a `SpeechSynthesizerFactory` mirroring `TranscriberFactory` now. | Add the factory (and an OpenAI TTS case) when a second synthesis provider is actually approved — `TranscriberFactory` is the template. |
| `SD-011` | Log and display lengths, statuses, model ids, and reasons only. Never log or persist the selection text, the summary text, or the audio bytes. | Both are the user's private content from another app; `DEC-027` already keeps the summary off-screen, and a diagnostics file is not the place to put third-party document text. | Logging the summary for debugging (leaks document text into `~/logs/echo_diagnostics.log`). | Log the summary text (or a prefix) — a privacy regression that should be an explicit human decision. |
| `SD-012` | Pre-flight rejections also set the service `error` out-parameter (the documented contract for a failed service) **and** are always logged and statused — but the out-parameter is not treated as a user-visible channel, because Apple documents it as console-logged and a probe of a real provider + `NSPerformService` showed no window or alert in the caller. Post-return failures are reported by log + status only. | The user is in another application, so Echo's window is not a reliable channel; Apple's own guide and my probe both show the error pointer produces no alert, so claiming one would be a false expectation. Pre-flight rejections still set it because it is the documented, zero-cost contract and appears on the console. Avoids adding a new failure UI (N-6). | Silent no-op (violates `R-019`); relying on the error pointer as the user-visible channel (measured false); a custom failure HUD (new user-visible surface nobody asked for). | Drop the out-parameter entirely (console detail lost), or add a failure HUD/Notification — the latter needs a human preference. |
| `SD-013` | The presentation seam reports `SpeakPlaybackStart` (`.started` / `.undecodableAudio` / `.outputUnavailable`) instead of a single `Bool`. | A `Bool` cannot distinguish "these bytes are not audio" from "the audio decoded but the device would not start it"; the first is a content problem and the second an environment problem, and reporting the second as `audioUndecodable` would send the user hunting for the wrong cause (R-018). | A `Bool` with a note in the docs (conflates the two, and the note does not survive the next caller); a plain `Result<(), SpeakWithEchoError>` built inside the presenter (moves error construction into the UI layer). | Return `Bool` again and log the distinction only, or collapse both into one reason — a wording change in `R-018` plus a one-line seam change. |
| `SD-014` | The Services plist concretes are agent-owned: `NSMessage` = `speakWithEcho`, `NSMenuItem.default` = `Speak with Echo`, `NSPortName` = the app name (`Echo`), `NSSendTypes` = `NSStringPboardType` + `public.utf8-plain-text`. The port name may be written as a literal or through the script's own variable (`${APP_NAME}`, `${APP_EXECUTABLE_NAME}`) — the **rendered** value is what `R-001` requires, and M-3 compares the rendered arrays (R7-4). | `DEC-023` fixes only that a Services item exists on the selection; the message/port/type strings are dictated by AppKit, and naming them here keeps them from being read as human-approved. | A different menu name; declaring only the legacy `NSStringPboardType` or only `public.utf8-plain-text`; omitting `NSPortName` (no port, no delivery). | Rename the menu item (then `SpeakWithEchoService.menuName`, both plists and `G-6`/`G-7` move together) or narrow the send types — a one-line plist change on both install paths plus the constant. |

---

## 8. Escalations

**None.**

Why nothing here is human-owned-and-blocking:

- The two concrete values the human never fixed — the synthesis model/voice — are reversible local
  choices recorded as `SD-002`/`SD-003`, each with a one-constant reversal path and no dependence on
  `ASM-004`.
- What `close` does with the generated audio is an internal detail, recorded as `SD-004`/`SD-005` with
  no user-visible consequence beyond dismissal.
- The single `open_questions` entry (very short selections) is answered inside `SD-007` as a
  prompt-level, agent-owned, reversible choice, per the run authorisation — not as a new mode.
- No human-approved record conflicts with another: `DEC-023`–`DEC-028` are mutually consistent, and
  `DEC-008` is not dropped but explicitly deferred to the release path (`N-10`).

If the human disagrees with any `SD-*`, §7.2 states the exact change; none of them requires rewriting
this spec's normative core except `SD-007`, whose alternative would add a new human-owned mode.

---

## 9. Use cases

| UC | Scenario | Expected outcome |
|---|---|---|
| UC-01 | Happy path: select a paragraph in another app → Services ▸ Speak with Echo | Two Vertex calls; controls appear; the ~⅓ summary is spoken; frontmost app unchanged |
| UC-02 | Very short selection (e.g. one sentence) | Same single path; audio is the text essentially unchanged; no error, no separate mode (`R-021`, `SD-007`) |
| UC-03 | Nothing selected / whitespace only | Rejected pre-flight; status + log, and the service `error` pointer is set (console-logged, no alert — `R-019`); no network call, no panel (`R-013`) |
| UC-04 | Selection above the size bound | Rejected pre-flight with the character count; no truncation (`R-014`) |
| UC-05 | Gemini project empty or config unreadable | Rejected pre-flight naming `gemini_project`; no network call (`R-015`) |
| UC-06 | ADC missing/expired | Failure status + log with the `gcloud auth application-default login` hint; no panel, no crash (`R-016`) |
| UC-07 | Vertex returns 403 `PERMISSION_DENIED` / 429 `RESOURCE_EXHAUSTED` | Status shows Google's reason; nothing is spoken (`R-017`) |
| UC-08 | Vertex returns an unparseable body / an empty summary | Explicit malformed/empty failure; synthesis is not attempted for an empty summary (`R-017`) |
| UC-09 | Audio bytes are not decodable (e.g. headerless PCM) | Explicit `audioUndecodable`; no controls appear (`R-018`) |
| UC-10 | Second invocation **while audio is audibly playing** (and also during summary/synthesis) | Rejected as busy; current playback continues untouched, no second panel, no interruption (`R-020`, `SD-008`); the window ends when playback ends or the run fails before playback |
| UC-11 | Pause, then resume | Audio halts, then continues from the same position; the toggle's title flips (`R-007`); if the player is parked at the end, "resume" ends the track instead of restarting it (`R-008`) |
| UC-12 | Back 10 s, forward 10 s (at the start, mid-track, and past the end) | Exactly 10 s, clamped; a seek does not by itself toggle play/pause. A forward seek landing at the end while **playing** ends the track and dismisses (controller-owned signal, because AVFoundation fires no callback for it); the same seek while **paused** clamps to the end and leaves the panel open, still paused (`R-008`, `SD-005`, §4.7) |
| UC-13 | Press Close mid-playback | Audio stops immediately, controls disappear, audio released (`R-009`, `SD-005`) |
| UC-14 | Audio finishes naturally (while playing) | The `audioPlayerDidFinishPlaying` path emits the single end-of-track signal and dismisses; a paused player parked at the end is *not* a finish and keeps the panel (`SD-005`, `R-008`) |
| UC-15 | User clicks controls while another app is frontmost | Clicks land; the other app stays frontmost; no summary text is visible anywhere (`R-010` warm case, `R-011`) |
| UC-16 | Network offline during either call | `transportUnavailable`; status + log; no panel (`R-017`) |
| UC-17 | An app hides the Services submenu | No trigger exists for that app; accepted limit of `DEC-023`; `ASM-002` consequence documented (`N-3`) |
| UC-18 | Echo is **not** running and the user picks the Service | Launch Services starts Echo; its window appears and takes focus before audio plays. Disclosed cold-launch behaviour, not a violation of R-010 (`N-13`, §4.8); M-7 checks it and confirms the *second* invocation is the warm, non-stealing case |

---

## 10. Automated test plan

Default suite = `swift test` (offline, injected closures/fixtures only — no sockets, no ADC, no
`URLSession.shared` in the new tests). Live = env-gated and skipped by default.

**Honest scope of "offline" (R7-5).** That claim covers the **new** files only. The pre-existing 85-test
suite is neither offline nor hermetic: a plain `swift test` on this tree prints `Gemini API error (403)`,
`OpenAI API error (401)` and `OpenAI API error (429): You have no credits remaining.` from tests that
reach live provider endpoints, and it appends to the human's `~/logs/echo_diagnostics.log` (measured:
12809 → 12843 lines across one default run). That behaviour belongs to `INT-001`/`INT-003`'s existing
tests and is out of scope here (`N-12` forbids touching them), so it is disclosed rather than fixed: the
appends are absorbed by `G-10`'s filtered `log_lines=` comparison (which is why that one line is excluded
from the isolation diff), and `G-3`'s pass criteria are the XCTest summary/exit code, so those printed
provider errors neither fail nor flatter the gate.

**Log-derived claims are scoped to this run.** Any claim read out of `~/logs/echo_diagnostics.log` is
scoped to this run's own window or to this run's own markers (capture the line count or a marker line
before the step and read only what was appended after it); pre-existing `speak_*` lines written by an
unrelated process are **not** evidence for this run and cannot be allowed to satisfy any assertion.
That is also why `G-10` filters the `log_lines=` field out of the isolation diff entirely: a line count is
a disclosure, never evidence of this feature's behaviour.

### 10.1 Default suite — `Tests/EchoTests/SpeakWithEchoTests.swift`

| Test | Covers | Assertions |
|---|---|---|
| `testSelectionValidateTrimsAndAccepts` | R-013, UC-01 | `"  hi\n"` → `.success("hi")` |
| `testSelectionValidateRejectsEmptyAndWhitespace` | R-013, UC-03 | `""`, `" \n\t"` → `.emptySelection` |
| `testSelectionValidateRejectsOverlongAtBoundary` | R-014, UC-04 | `maximumCharacters` accepted; `maximumCharacters + 1` → `.selectionTooLong(characterCount:)` |
| `testPreflightRejectsMissingConfig` | R-015, UC-05 | `nil` config → `.notConfigured` |
| `testPreflightRejectsEmptyProject` | R-015, UC-05 | config with `geminiProject: ""` → `.notConfigured` |
| `testPreflightRejectsWhenBusy` | R-020, UC-10 | `isBusy: true` → `.busy` |
| `testPreflightAcceptsAndCarriesProjectAndLocation` | R-003, R-005 | `.success(SpeakRequest(selection:project:location:))` with defaults applied |
| `testSummaryPromptEncodesExecutiveSummaryContract` | R-004, R-021 | prompt contains "one third", "executive summary", prose-only constraints, "Output only the summary"; contains no verbatim-mode instruction |
| `testEndpointsUseAiplatformHostForBothModels` | R-005, R-006 | exact URLs for `gemini-3.5-flash` and `gemini-3.8-flash-tts`; host is `aiplatform.googleapis.com` for a `global` location |
| `testSummaryRequestBodyCarriesPromptAndSelection` | R-004, R-005 | single user part whose text contains the prompt and the selection; `temperature == 0`; `thinkingBudget == 0`; no `inlineData` |
| `testSummarySuccessReturnsTrimmedText` | R-005 | injected 200 + candidates → `.success("summary")` |
| `testSummaryAuthMissingADCMapsToActionableApiFailure` | R-016, UC-06 | token closure throws `.adcMissing`; loader must not be called; `.api(401, reason contains "ADC missing")` |
| `testSummaryNon2xxMapsToApiFailureWithGoogleReason` | R-017, UC-07 | 403 + `{"error":{"status":"PERMISSION_DENIED"}}` → `.api(403, "PERMISSION_DENIED")` |
| `testSummaryTransportErrorMapsToTransportUnavailable` | R-017, UC-16 | loader throws → `.transportUnavailable` |
| `testSummaryMalformedBodyMapsToMalformedResponse` | R-017, UC-08 | `{}` / `{"candidates":[]}` → `.malformedResponse` |
| `testSummaryEmptyTextMapsToEmptySummary` | R-017, UC-08 | `{"candidates":[{"content":{"parts":[{"text":"   "}]}}]}` → `.emptySummary` |
| `testSynthesisRequestBodyHasAudioModalityAndFixedVoice` | R-006, R-012 | `responseModalities == ["AUDIO"]`; `voiceName == VertexSpeechSynthesizer.voiceName`; exactly one text part; no `temperature`/`thinkingConfig` |
| `testSynthesisExtractAudioDecodesInlineWavPart` | R-006 | base64 `RIFF…` + `audio/wav` → bytes with `RIFF` magic; mime returned |
| `testSynthesisExtractAudioReturnsNilWithoutAudioPart` | R-018, UC-09 | text-only parts → `nil` |
| `testSynthesisExtractAudioReturnsNilForUndecodableBase64` | R-018, UC-09 | non-base64 `data` → `nil` |
| `testSynthesisNon2xxAndTransportMapToFailures` | R-017, UC-07, UC-16 | 429 `RESOURCE_EXHAUSTED` → `.api(429, …)`; loader throw → `.transportUnavailable` |
| `testCoordinatorRunsSummaryThenSynthesisThenPlay` | R-004, R-005, R-006, UC-01 | injected closures observe the order and that `play` receives the synthesized bytes; `.success` returned synchronously; the run stays busy while playback is active and only clears when the presentation hook reports the end (R-020) |
| `testCoordinatorDoesNotSynthesizeWhenSummaryFails` | R-017 | synthesize closure `XCTFail`s; failure status emitted |
| `testCoordinatorDoesNotPlayWhenSynthesisFails` | R-017 | play closure `XCTFail`s |
| `testCoordinatorReportsUndecodableAudio` | R-018, UC-09 | `play` returns `.undecodableAudio` → exactly one `.audioUndecodable` status and exactly one **failure** log line naming that failure (`F-05`/§4.6 stage-transition lines are separate and not counted here), and `play` was called once (the panel is injected away at this seam, so the assertion is on the reported failure, not on UI) |
| `testCoordinatorReportsOutputUnavailableDistinctly` | R-018 | `play` returns `.outputUnavailable` → a distinct `.playbackUnavailable` status and one **failure** log line for that reason, never reported as undecodable (status/log assertion, not UI; transition lines excluded as above) |
| `testCoordinatorRejectsEmptySelectionWithoutAnyCall` | R-013 | both closures `XCTFail`; `.failure(.emptySelection)` |
| `testCoordinatorSendsShortSelectionThroughTheSamePath` | R-021, UC-02 | a 12-word selection reaches summarize+synthesize+play with no branch |
| `testCoordinatorRejectsSecondStartWhileBusy` | R-020, UC-10 | first run held open by a continuation (before playback); second `start` → `.failure(.busy)`; first closures called once |
| `testCoordinatorRejectsSecondStartWhilePlaybackIsActive` | R-020, UC-10 | injected `play` returns `.started` and the injected `isPlaybackActive` reports `true` (playback under way): a second `start` → `.failure(.busy)`, the first run's `summarize`/`synthesize`/`play` were each called exactly once, and no second player was created. This is the window §4.5/§6 previously left uncovered |
| `testCoordinatorClearsBusyWhenPlaybackEnds` | R-020, UC-10 | after `.started`, a second `start` is `.busy`; invoking the presenter's stored `onPlaybackEnded` hook (and letting `isPlaybackActive` report `false`) makes the next `start` accepted again |
| `testCoordinatorClearsBusyAfterFailure` | R-020, UC-10 | the flag must not survive a failed run: for each of (a) `summarize` failing, (b) `play` returning `.undecodableAudio`, (c) `play` returning `.outputUnavailable`, assert that a following `start` is **accepted** (`.success`), i.e. the coordinator does not stay `.busy` for ever. Covers the failure paths §2.2/§4.5 require to clear it (`R6-2`) |
| `testBusyStaysSetWhenTheCompletionHookFiresDuringPlayback` | R-020, UC-10 | the OR term is load-bearing, not decoration: with injected `isPlaybackActive == true`, calling `playbackDidEnd()` (as a premature/duplicate completion would) leaves `busy()` **true** and a second `start` still `.busy`; only when `isPlaybackActive` also reports `false` does the next `start` succeed (`R6-11`) |
| `testStatusesNeverContainSelectionOrSummaryText` | SD-011 | collect emitted statuses **and recorded log lines** (the injected `log` recorder, not just `onStatus`); neither channel contains a distinctive sentinel word from the selection or the summary — so an implementation that logs the summary fails offline instead of only in the manual M-7 step 7 (`R8-6`) |
| `testAppDelegateImplementsServiceSelector` (@MainActor) | R-001 | `EchoAppDelegate()` `responds(to: NSSelectorFromString("\(SpeakWithEchoService.messageName):userData:error:"))` is true |
| `testServiceConstantsMatchPlistContract` | R-001 | `menuName == "Speak with Echo"`, `messageName == "speakWithEcho"` (the shell gates in §12 check the plists against these strings) |
| `testRegisterServicesProviderSetsNSAppServicesProvider` (@MainActor) | R-001 | **first touch `NSApplication.shared`** (in a plain XCTest process `NSApp` is `nil`, and the production `NSApp.servicesProvider = self` would trap; after touching it, the assignment, the `as AnyObject?` cast and `responds(to:)` all succeed — `R8-4`), assert `XCTAssertNotNil(NSApp)`, then call the small `registerServicesProvider()` step that `applicationDidFinishLaunching` invokes and assert `(NSApp.servicesProvider as AnyObject?) === delegate` (the cast is required — `servicesProvider` is `Any?`, and the direct `===` does not compile). Required, not optional: `NSApplication.shared` plus an `NSApp.servicesProvider` assignment were measured to work inside an XCTest process (`Test Case … passed`, 0.030 s), so the new default-suite tests have no skips of their own; the only skips in the target are the three env-gated live cases (`G-3` asserts `S -eq 3` and names all three as skipped-and-not-passed). If the registration genuinely could not be exercised, that is a spec-change request, not a silent skip. |
| `testServiceHandlerReportsEmptySelectionThroughErrorOutParameter` (@MainActor) | R-013, R-019, UC-03 | build the delegate through the §6 test seam with a coordinator whose `summarize`/`synthesize` closures `XCTFail`; put an empty string on a named `NSPasteboard`; call the real `speakWithEcho(_:userData:error:)` (whose out-parameter is `AutoreleasingUnsafeMutablePointer<NSString?>`); declare `var err: NSString?` **before** the call and pass `&err` (`R8-1`: the `&err` idiom only typechecks against the optional pointee); then assert `err as String?` is the empty-selection message, that neither stub closure ran, and that the injected `log`/`onStatus` recorders each fired **exactly once** with the rejection reason (observable only because of the injected seams — `R3-14`, `R4-6`; the recorder also keeps the test from writing the human's diagnostics log) |
| `testServiceHandlerReportsOversizeSelectionThroughErrorOutParameter` (@MainActor) | R-014, R-019, UC-04 | same seam and the same `var err: NSString?` + `&err` idiom; the pasteboard holds `maximumCharacters + 1` characters, so this row's message is a **runtime** value — assert `err as String?` names both the length and the limit, neither stub closure ran, and the recorders fired exactly once each (this is the row the reviewer could not make pass with a non-optional pointee, `R8-1`) |
| `testPlaybackSeekArithmeticIsExactAndClamped` | R-008, UC-12 | table-driven `SpeakPlaybackPosition.seek`: `(0, +10, 60) → (10, false)`; `(55, +10, 60) → (60, true)`; `(60, +10, 60) → (60, true)`; `(5, −10, 60) → (0, false)`; `(0, −10, 60) → (0, false)`; `(0, −10, 0) → (0, true)` |
| `testPlaybackPauseThenResumeKeepsPosition` | R-007, UC-11 | fake player: `togglePauseResume()` → `pause()` called, `isPlaying == false`; second toggle → `play()` called and `currentTime` unchanged across the pair |
| `testPlaybackPauseResumeTitleFollowsState` | R-007 | title is `Pause` while playing and `Resume` while paused |
| `testPlaybackBackwardSeekDoesNotChangePlayPauseState` | R-008 | paused → still paused after a backward seek; playing → still playing |
| `testPlaybackForwardSeekAtTheEndWhilePlayingEndsTheTrack` | R-008, SD-005, UC-12 | playing: a forward seek reaching/passing `duration` clamps to `duration`, calls `stop()` and emits `onEndOfTrack` exactly once — the controller owns the signal here, because measured AVFoundation wraps the playhead to 0 and replays the track instead of finishing, so waiting for the delegate would replay the summary |
| `testPlaybackForwardSeekAtTheEndWhilePausedKeepsPlayerPaused` | R-008, UC-12 | paused: the same seek clamps to `duration`, does **not** call `stop()`, does **not** emit `onEndOfTrack`, and leaves the player paused with the panel still up |
| `testPlaybackForwardSeekShortOfTheEndKeepsState` | R-008 | from 10 s of a 60 s track: target 20 s, `onEndOfTrack` not fired, play/pause state unchanged |
| `testPlaybackResumeAtTheEndEndsInsteadOfRestarting` | R-008, SD-005 | paused at `duration`: `togglePauseResume()` does **not** call `play()` (measured: `play()` at the end restarts from the beginning with no callback) and instead emits one end-of-track signal |
| `testPlaybackEndOfTrackIsOneShot` | R-008, SD-005 | after any end-of-track route, a second trigger (`handlePlaybackFinished()` twice, or `close()` after a finish) emits nothing further: `onEndOfTrack` fires exactly once per playback |
| `testPlaybackNaturalFinishFiresEndOfTrack` | SD-005, UC-14 | `handlePlaybackFinished()` (the delegate path) fires `onEndOfTrack` exactly once |
| `testPlaybackCloseStopsPlayerAndEndsTheTrack` | R-009, SD-005, UC-13 | `close()` → `stop()` called, `onEndOfTrack` fired, no further `play()` |
| `testPanelConfigurationIsNonActivatingAndFloating` | R-010, UC-15 | `SpeakPanelConfiguration.controlsPanel` equals the pinned values: `styleMask` contains `.nonactivatingPanel` and not `.closable`/`.resizable`, `level == .floating`, `isFloatingPanel`, `!hidesOnDeactivate`, `becomesKeyOnlyIfNeeded`, `collectionBehavior == [.canJoinAllSpaces, .fullScreenAuxiliary]`. An offline proxy for `R-010` that needs no window server (`R8-5`) |
| `testControlsLayoutExposesExactlyFourControlsAndNoText` | R-007, R-008, R-009, R-011 | `SpeakControlsLayout.titles(pauseResumeTitle:)` has exactly four entries in order (`Back 10s`, `Forward 10s`, `Close` fixed). Its only input is the pause/resume toggle's own label — a fixed control title, never selection or summary content — and the presenter's only data input is the audio `Data`, so no user text can reach the panel. (`titles(pauseResumeTitle:)` is the one parameterised call in the layout; the claim is that it carries no *content*, not that it takes no argument.) |

**Residual coverage, stated honestly.** Some parts of `R-007`–`R-011` cannot be automated in the default
suite, and no gate pretends otherwise:

| Residual | Why it cannot be automated here | Where it is covered |
|---|---|---|
| `R-007`/`R-008`'s *audible* behaviour (audio really halts, really resumes from the same spot, really jumps 10 s of sound) | Needs a real output device and an audible timeline; the offline tests assert the controller's calls and signals, not sound | Manual M-7 step 5 |
| `R-008`'s platform edges — that a playing seek to exactly `duration` applies and then wraps the playhead to 0 and replays (delegate about a full track later), that `duration-0.05` finishes immediately, that a paused seek applies silently, that resume-at-the-end restarts from ~0, and that `stop()`/`pause()` fire no delegate | Measured on this machine (`r3-verify` probes) and therefore encoded as the controller's deterministic rules, but the *device* behaviour can differ by macOS/AVFoundation version | Manual M-7 step 5 (the paused-seek + resume-at-end observations); the design does not depend on the callback either way |
| `R-009`/`UC-13`'s visible dismissal, end-of-track dismissal wiring, `R-011`'s "nothing textual on screen" | Needs a real panel and a window server; the offline tests cover the controller logic, the one-shot guard and the layout contract, not the pixels | Manual M-7 steps 5 and 7 |
| `R-010`'s "frontmost application unchanged" | Needs a real window server and a second application | Manual M-7 step 6 (warm case); `UC-18`/`N-13` for the cold case |
| The `audioPlayerDidFinishPlaying` foreign-player guard (`guard player === self.player`, `R6-6`) | Needs a real delegate callback delivered for a player that is no longer current, i.e. a window server and two players | Residual manual: M-7 step 5 covers the single-player end-of-track path, and the guard is a one-line identity check whose absence would show up as a second dismissal (`R8-11`) |
| `ASM-S1`'s substantive claim (what the model returns for short input) | Needs a paid model call | Env-gated `ECHO_LIVE_SPEAK_SHORT=1` (§10.2) plus the in-product observation in M-7 step 8 |
| `R-002`'s no-trigger scope (no hotkey, no media-key command handler, no global event tap, no TCC permission beyond dictation's) | A negative source claim has no runtime observable inside an offline XCTest process; the executable form is a scan of the shipped sources | §12 `G-9`'s forbidden-symbol scan over the two new source files — `MPRemoteCommandCenter`, `addGlobalMonitorForEvents`, `CGEventTap`, `AXIsProcessTrusted` (`R9-4`) |

### 10.2 Env-gated live tests — `Tests/EchoTests/SpeakWithEchoLiveTests.swift`

Skipped by default via `try XCTSkipUnless(ProcessInfo.processInfo.environment["ECHO_LIVE_SPEAK"] == "1")`.
These make **paid** Vertex calls, billed to the project in the live config. **Human authorisation for this
run was granted** (explicit yes, no cap), so §11 M-7 and `G-LIVE` are executed in this run — but the gate
is unchanged: the tests still run only when `ECHO_LIVE_SPEAK=1` is set explicitly, and they are still
outside the default gate set, so they must never run as part of `swift test` or of `G-1`…`G-11`.

| Test | Gate | Assertions |
|---|---|---|
| `testLiveSummaryCallReturnsASummary` | `ECHO_LIVE_SPEAK=1` | real ADC token + real `generateContent`; summary non-empty, shorter than the input fixture, and logged as `chars_in`/`chars_out` |
| `testLiveSynthesisReturnsPlayableWav` | `ECHO_LIVE_SPEAK=1` | synthesis of that summary returns `Data`; `AVAudioPlayer(data:)` succeeds with `duration > 0`; the WAV is written to `ECHO_LIVE_SPEAK_OUT` (default `$TMPDIR/echo-speak-live-<uuid>.wav`) and the path is printed so the human can audition it |
| `testLiveShortSelectionIsNotRefused` | `ECHO_LIVE_SPEAK=1` + `ECHO_LIVE_SPEAK_SHORT=1` | a ~15-word selection returns a non-empty summary that is not a refusal or a meta-reply; the returned text and its length are printed as the `SD-007`/`ASM-S1` evidence. It does **not** assert equality with the input (the prompt asks for a summary, and exact wording is not promised); the substantive claim stays a disclosed live observation (§7.1) |

Environment variables: `ECHO_LIVE_SPEAK`, `ECHO_LIVE_SPEAK_SHORT`, `ECHO_LIVE_SPEAK_PROJECT`
(optional override; default = `gemini_project` from the human's config, read-only),
`ECHO_LIVE_SPEAK_LOCATION` (optional override; default = the config's `gemini_location`, so the probe
exercises the same location the product uses — §4.3/`SD-002`; set it explicitly to `global` to
reproduce the `RES-006` measurement, and note that a non-global value makes TTS availability the thing
under test), `ECHO_LIVE_SPEAK_OUT` (optional WAV path).
Record project/location/model ids, call durations and byte counts; never record token or credential
values.

---

## 11. Manual verification checklist

Run everything from `worktree_root`. **All M-blocks share one shell session** (they define and reuse
`SCRATCH`, `SCRATCH_B`, `LSR`, `PBS`, `EVID` — see the setup block below); if a session is lost,
re-run the setup block first. Steps **M-1…M-6 make no Vertex call at all**; **M-7 is the only step that
spends money** (two paid Vertex calls per invocation), and its Vertex calls are **authorised for this
run** (explicit human yes; billed to the project in the live config, with no cap), so M-7 and `G-LIVE`
are executed — the step is still written so a re-run without authorisation can skip it, and M-8 runs
either way; **M-8 is cleanup and isolation re-check and is the last step** — it deletes the scratch install,
bundle, probe and release artifacts created by M-2/M-3/M-5/M-6/M-7 (plus the live test's audition WAV), so
running it earlier invalidates them.

Interleaving with §12 (identical to the execution order stated there): run **G-1…G-5, G-9** against the
code first; then **M-1…M-6**; then **G-6, G-7, G-11** (they read the M-2/M-3/M-5/M-6 artifacts, which
M-8 deletes); then **G-8** (hygiene on the final tree); then the gated **M-7** and **G-LIVE**; then
**M-8** last; then **G-10**. A literal "M-1…M-8 then G-1…G-11" pass would fail G-6/G-7 spuriously, which
is why the order is stated here rather than implied.

**Shared shell setup** (defines every variable the blocks below use):

```bash
EVID="$PWD/logs/hai-build-loop"; mkdir -p "$EVID"
SCRATCH="$PWD/.build/hai-speak-scratch/installer"       # gitignored; not /tmp
SCRATCH_B="$PWD/.build/hai-speak-scratch/bundle"        # scratch app bundle (distinct bundle id)
LSR=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
PBS=/System/Library/CoreServices/pbs                    # documented debug tool; do not depend on its interface
```

**M-1 Pre-flight isolation evidence.** Capture it to a file, because `G-10` diffs this capture against
the post-`M-8` one (the changing log-line count is isolated on its own line so it can be filtered, and the
`probe_service_ids=` field is a **baseline** measured as a delta — `R9-1` — not an invariant to be
diffed). M-1 is the first step of the checklist phase, so this is the Launch Services baseline taken
**before any bundle of this run is registered**, and `G-10`/M-8 measure their residue against it. If
`$EVID/m1-isolation.txt` already exists from an earlier revision without the `probe_service_ids=` field,
re-run this block **before** M-5/M-6/M-7 register anything and keep the new capture as the baseline: a
capture taken after this run has registered a bundle is not a baseline, and re-baselining over this run's
own residue would make the delta assertion vacuous.

```bash
{
  echo "config_hash=$(shasum -a 256 "$HOME/Library/Application Support/Echo/config.json")"
  echo "app_identity=$(codesign -dv "$HOME/Applications/Echo.app" 2>&1 | grep -E 'Identifier|TeamIdentifier' | tr '\n' ' ')"
  echo "app_plist_hash=$(shasum -a 256 "$HOME/Applications/Echo.app/Contents/Info.plist")"
  echo "app_registered_path=$("$LSR" -dump 2>/dev/null | grep -c "path: *$HOME/Applications/Echo.app")"
  # R9-1 baseline: how many Launch Services service records already match this run's probe services
  # BEFORE anything is registered. A record can outlive its bundle and cannot always be removed
  # (measured: `lsregister -u` on a deleted bundle fails `-10814` on some systems and the record survives
  # `pbs -update`), so residue is asserted as a delta against this number, never against zero. Whatever
  # this baseline counts — including a record belonging to another process — is baseline, not this run's
  # residue, and must be left alone.
  echo "probe_service_ids=$("$LSR" -dump 2>/dev/null | grep -c -E 'service id:.*(Speak with Echo|Echo Services Probe)')"
  echo "log_lines=$(wc -l < "$HOME/logs/echo_diagnostics.log" | tr -d ' ')"
} | tee "$EVID/m1-isolation.txt"
```

**M-2 Installer-path plist check, in a scratch HOME that is never registered** (`HOME` is not
overridden by `homeDirectoryForCurrentUser`, but `install_app.sh` *does* use `$HOME` for its output
paths, so this is safe and hermetic):

```bash
( set -e
  SCRATCH="$PWD/.build/hai-speak-scratch/installer"     # gitignored; not /tmp
  mkdir -p "$SCRATCH/home"
  env -u OPENAI_API_KEY HOME="$SCRATCH/home" ./scripts/install_app.sh
  PLIST="$SCRATCH/home/Applications/Echo.app/Contents/Info.plist"
  plutil -lint "$PLIST"
  # assertions, not comments (R4-5): a comment would still "pass" if the block were missing, and the
  # `set -e` subshell is what stops a later command from masking an earlier failure (R7-1)
  test "$(plutil -extract NSServices.0.NSMenuItem.default raw "$PLIST")" = "Speak with Echo"
  test "$(plutil -extract NSServices.0.NSMessage raw "$PLIST")" = "speakWithEcho"
  test "$(plutil -extract NSServices.0.NSPortName raw "$PLIST")" = "Echo"
  test "$(plutil -extract CFBundleIdentifier raw "$PLIST")" = "com.echo.app"
  # send types as a SET, not by index: SD-014 does not make the order normative (R5-9)
  TYPES=$(plutil -extract NSServices.0.NSSendTypes xml1 -o - "$PLIST")
  test "$(echo "$TYPES" | grep -c '<string>')" -eq 2
  echo "$TYPES" | grep -q 'NSStringPboardType'
  echo "$TYPES" | grep -q 'public\.utf8-plain-text'
)
```

`lsregister` must **not** be run on this bundle (it carries `com.echo.app`); the directory is deleted in
M-8. The subshell's exit status is the check: lint OK and every `test` above true.

**M-3 Release-path plist check** (builds `dist/` only, inside the worktree):

```bash
( set -e
  ECHO_VERSION=0.0.0-speakscratch ./scripts/package_release.sh
  RELEASE_PLIST=dist/Echo.app/Contents/Info.plist
  plutil -lint "$RELEASE_PLIST"
  test "$(plutil -extract NSServices.0.NSMessage raw "$RELEASE_PLIST")" = "speakWithEcho"
  test "$(plutil -extract NSServices.0.NSMenuItem.default raw "$RELEASE_PLIST")" = "Speak with Echo"
  # RENDERED equality of the whole parsed array across the two install paths. This is the authoritative
  # cross-path check (the heredocs themselves may legitimately differ — see M-4/R7-4); and because the
  # subshell aborts on the first failure, an absent array fails at the `test` above instead of being
  # masked by a `diff` of two empty extractions (R7-1).
  diff <(plutil -extract NSServices xml1 -o - "$RELEASE_PLIST") \
       <(plutil -extract NSServices xml1 -o - "$SCRATCH/home/Applications/Echo.app/Contents/Info.plist")
)
```

**M-4 Both scripts declare the service** (catches the "one install path only" defect directly in the
sources). It asserts each script's block **independently** and deliberately does **not** compare the two
heredocs as raw text: `NSPortName` may legitimately be written as a literal (`Echo`) or through the
script's own variable (`${APP_NAME}`, `${APP_EXECUTABLE_NAME}`) — the same style the neighbouring
`CFBundleExecutable`/`CFBundleName` keys already use — and those render identically. Measured: a raw-text
comparison fails such a conforming pair (R7-4), so cross-path equality is asserted on the **rendered**
`NSServices` arrays in M-3 (and therefore in `G-7`) instead:

```bash
# Self-checking: `set -e` in a subshell, so a failed assertion cannot be masked by a later command
# (measured: without it, an absent block passed because the final `diff` of two empty extractions
# succeeds). Layout-agnostic: the extraction is nesting-aware, so it works for both the expanded block
# and the compact one-line form M-6 shows, and it stops at the NSServices array's own closing tag.
( set -e
  test "$(grep -c '<key>NSServices</key>' scripts/install_app.sh)" -eq 1
  test "$(grep -c '<key>NSServices</key>' scripts/package_release.sh)" -eq 1
  test "$(grep -c '<string>speakWithEcho</string>' scripts/install_app.sh)" -eq 1
  test "$(grep -c '<string>speakWithEcho</string>' scripts/package_release.sh)" -eq 1
  block() { awk '
    /<key>NSServices<\/key>/ { inb=1 }
    inb {
      print
      line=$0; o=gsub(/<array>/, "", line); c=gsub(/<\/array>/, "", line)
      depth += o - c
      if (started && depth <= 0) exit
      if (o > 0) started=1
    }' "$1"; }
  values() { block "$1" | grep -o '<string>[^<]*</string>' | sed -E 's/<\/?string>//g'; }
  for f in scripts/install_app.sh scripts/package_release.sh; do
    test -n "$(block "$f")"                                    # non-empty
    test "$(block "$f" | wc -l | tr -d ' ')" -le 30            # no runaway extraction
    test "$(block "$f" | grep -c '^EOF$')" -eq 0               # positive form: `!` is exempt from `set -e`
    block "$f" | grep -q '<key>NSMenuItem</key>'
    block "$f" | grep -q '<key>NSMessage</key>'
    block "$f" | grep -q '<key>NSPortName</key>'
    block "$f" | grep -q '<key>NSSendTypes</key>'
    values "$f" | grep -qx 'Speak with Echo'
    values "$f" | grep -qx 'speakWithEcho'
    values "$f" | grep -qx 'NSStringPboardType'
    values "$f" | grep -qx 'public.utf8-plain-text'
  done
)
```

**M-5 Scratch Services registration with a distinct bundle id** (the deterministic registration gate;
verified method). **Isolation comes from `CFBundleIdentifier` (and optionally `CFBundleDisplayName`)
only** — `CFBundleName` stays equal to `NSPortName` (the executable name, `Echo`, per `R-001`),
because that is what the shipped plist does and because a gratuitously renamed `CFBundleName` is an
untested divergence from it. (Measured: the mismatch is not the discriminator for delivery — priming is
— but there is no benefit to the rename and one less variable in the only end-to-end check.)

```bash
( set -e
  rm -rf "$SCRATCH_B"; mkdir -p "$SCRATCH_B"
  cp -R dist/Echo.app "$SCRATCH_B/EchoSpeakScratch.app"
  plutil -replace CFBundleIdentifier -string com.echo.app.speakscratch "$SCRATCH_B/EchoSpeakScratch.app/Contents/Info.plist"
  plutil -replace CFBundleDisplayName -string "Echo Speak Scratch" "$SCRATCH_B/EchoSpeakScratch.app/Contents/Info.plist"
  test "$(plutil -extract CFBundleName raw "$SCRATCH_B/EchoSpeakScratch.app/Contents/Info.plist")" = "Echo"
  test "$(plutil -extract NSServices.0.NSPortName raw "$SCRATCH_B/EchoSpeakScratch.app/Contents/Info.plist")" = "Echo"
  codesign --force --deep --sign - --identifier com.echo.app.speakscratch "$SCRATCH_B/EchoSpeakScratch.app"

  "$LSR" -f "$SCRATCH_B/EchoSpeakScratch.app"
  "$PBS" -update                                 # documented rescan; debug-only tool, see the note below
  "$LSR" -dump | grep -A5 'service id:.*Speak with Echo' | tee "$EVID/m5-lsregister.txt"
  # positive assertions on the captured record (a bare `tee` only proves the pipeline ran)
  grep -qE 'menu: +Speak with Echo[[:space:]]*$' "$EVID/m5-lsregister.txt"
  grep -qE 'port: +Echo[[:space:]]*$' "$EVID/m5-lsregister.txt"
  grep -qE 'message: +speakWithEcho[[:space:]]*$' "$EVID/m5-lsregister.txt"
  grep -qE 'send types:.*public\.utf8-plain-text' "$EVID/m5-lsregister.txt"
  grep -qE "send types:.*NSStringPboardType" "$EVID/m5-lsregister.txt"
)
```

Expected record: `menu: Speak with Echo`, `port: Echo` (from `NSPortName`), `message: speakWithEcho`,
`timeout: -1`, `send types:` containing `public.utf8-plain-text` and `"NSStringPboardType"` — and the
block's own greps assert exactly those records. The `menu`/`port`/`message` patterns are line-anchored
(`[[:space:]]*$`) so lookalikes such as `port: EchoSpeakScratch` or `message: speakWithEcho2` fail
(measured: the anchored forms pass the real record and fail both lookalikes — `R8-8`).

**Priming, measured rather than assumed.** A single `lsregister -f` is *not* enough for delivery:
measured on this machine, the first **two** `NSPerformService` calls after registration returned
`delivered=false` with no provider launch, and the very next call succeeded once the services database
had been rescanned. So run a rescan after registering — `pbs -update` (CLI) or `NSUpdateDynamicServices()`
(the supported API; the M-6 caller calls it) — and expect any delivery attempted before that to miss.
`pbs` is Apple-documented as a debugging tool with no guaranteed interface, so the checklist only uses
its `-update`/`-dump_pboard` for evidence, never as part of the shipped product.

Optional secondary evidence that the service is recognized (`pbs -dump_pboard`, debug tool):
`"$PBS" -dump_pboard | grep -A8 'Speak with Echo'`.

Unregister it immediately after the record is captured, so M-6's probe is the only service of its kind
registered while it runs:

```bash
"$LSR" -u "$SCRATCH_B/EchoSpeakScratch.app"
```

**M-6 Delivery plumbing, without any Vertex call.** A stub provider bundle with the *same*
`NSServices` contract and a handler of the same signature, plus a caller that performs the service.
Register → launch once → quit → deliver (verified method). The probe uses a distinct bundle id and a
distinct menu name (`Echo Services Probe`) so it can never be confused with the real service:

```bash
# The whole step — setup, delivery and assertions — is one `set -e` subshell (R8-12), so a failed
# `swiftc`/`codesign`/`lsregister` cannot be masked by the trailing evidence greps. `G-11` still
# re-asserts the captured evidence content; this block's exit status is the step's own gate.
( set -e
mkdir -p "$SCRATCH_B/ProbeProvider.app/Contents/MacOS"
cat > "$SCRATCH_B/ProbeProvider.app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>ProbeProvider</string>
  <key>CFBundleIdentifier</key><string>com.echo.app.speakprobe</string>
  <key>CFBundleName</key><string>ProbeProvider</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>NSServices</key><array><dict>
    <key>NSMenuItem</key><dict><key>default</key><string>Echo Services Probe</string></dict>
    <key>NSMessage</key><string>speakWithEcho</string>
    <key>NSPortName</key><string>ProbeProvider</string>
    <key>NSSendTypes</key><array>
      <string>NSStringPboardType</string><string>public.utf8-plain-text</string>
    </array>
  </dict></array>
</dict></plist>
EOF
cat > "$SCRATCH_B/provider.swift" <<'EOF'
import AppKit

final class ProbeProvider: NSObject {
    @objc func speakWithEcho(_ pboard: NSPasteboard, userData: String,
                             error: AutoreleasingUnsafeMutablePointer<NSString?>) {   // same ABI as the app's handler
        let text = pboard.string(forType: .string) ?? "<none>"
        print("probe_provider_received length=\(text.count)")
        // Set the error pointer on purpose: this is what makes the caller's `windows=[]` observation
        // meaningful instead of vacuous (R4-3). Apple documents it as console-logged, not alerted.
        error.pointee = "probe rejection message" as NSString
        print("probe_provider_error_set=true")
        fflush(stdout)
    }
}

let provider = ProbeProvider()
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.servicesProvider = provider
app.finishLaunching()
app.run()
EOF
swiftc -o "$SCRATCH_B/ProbeProvider.app/Contents/MacOS/ProbeProvider" "$SCRATCH_B/provider.swift"
codesign --force --deep --sign - --identifier com.echo.app.speakprobe "$SCRATCH_B/ProbeProvider.app"
"$LSR" -f "$SCRATCH_B/ProbeProvider.app"
"$LSR" -dump | grep -A5 'service id:.*Echo Services Probe'

cat > "$SCRATCH_B/caller.swift" <<'EOF'
import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.finishLaunching()

// Documented, supported rescan (Services Implementation Guide). Measured: without it, deliveries
// immediately after registration return false and launch nothing.
NSUpdateDynamicServices()
RunLoop.main.run(until: Date().addingTimeInterval(0.5))

let general = NSPasteboard.general
let saved = general.string(forType: .string)          // preserve the user's clipboard text
general.clearContents()
general.setString("echo services probe sentinel", forType: .string)

let delivered = NSPerformService("Echo Services Probe", general)
RunLoop.main.run(until: Date().addingTimeInterval(0.5))
print("probe_caller_delivered=\(delivered)")
print("probe_caller_windows=\(NSApp.windows.map { String(describing: type(of: $0)) })")

general.clearContents()
if let saved { general.setString(saved, forType: .string) }
exit(delivered ? 0 : 1)
EOF

# delivery + positive assertions on the captured evidence
  "$SCRATCH_B/ProbeProvider.app/Contents/MacOS/ProbeProvider" > "$SCRATCH_B/provider.log" 2>&1 &
  sleep 2
  swift "$SCRATCH_B/caller.swift" | tee "$EVID/m6-delivery.txt"      # caller exits 1 when delivery fails
  grep -E 'probe_provider_(received|error_set)' "$SCRATCH_B/provider.log" | tee -a "$EVID/m6-delivery.txt"

  pkill -f "$SCRATCH_B/ProbeProvider.app/Contents/MacOS" || true
  sleep 1
  swift "$SCRATCH_B/caller.swift" | tee -a "$EVID/m6-delivery.txt"   # on-demand launch path

  # assertions on what was captured, not on a pipeline's status
  test "$(grep -c 'probe_caller_delivered=true' "$EVID/m6-delivery.txt")" -ge 2
  test "$(grep -c 'probe_provider_received length=' "$EVID/m6-delivery.txt")" -ge 1
  test "$(grep -c 'probe_provider_error_set=true' "$EVID/m6-delivery.txt")" -ge 1
  test "$(grep -c 'probe_caller_windows=\[\]' "$EVID/m6-delivery.txt")" -ge 2
)
```

Expected: delivery `true`, the provider log records the sentinel **and** `probe_provider_error_set=true`
(the provider really does set `error.pointee`), `probe_caller_windows=[]` — so the "no alert" observation
is meaningful rather than vacuous (`R4-3`) and is the `R-019`/`SD-012` measurement — and the general
pasteboard still holds the user's previous plain-text string afterwards. This proves the plist keys,
registration, and AppKit delivery of a handler with the exact signature Echo uses — with no Vertex call
and no cost.

What M-5/M-6 observe, and what they do **not**: together they observe the `NSServices` contract in the
Launch Services database (menu name, `message: speakWithEcho`, `port`, send types), real delivery to a
handler of the exact signature, and that a set `error` pointer produces no caller window. They do not
exercise Echo's own provider registration; that is observed by the registration test in §10.1
(`NSApp.servicesProvider` is set) and, in the live walkthrough, by M-7 (which cannot deliver at all
unless Echo registered itself as the provider).

Unregister and remove the probe now — M-7 registers the real scratch bundle again, and nothing else may
be registered under a colliding name while it runs:

```bash
pkill -f "$SCRATCH_B/ProbeProvider.app/Contents/MacOS" || true
"$LSR" -u "$SCRATCH_B/ProbeProvider.app" || true
rm -rf "$SCRATCH_B/ProbeProvider.app" "$SCRATCH_B/provider.swift" "$SCRATCH_B/caller.swift" "$SCRATCH_B/provider.log"
```

**M-7 Human-visible acceptance walkthrough — the only paid step.** Two Vertex calls per invocation, billed
to the project named in the live config. **Human authorisation for this run was granted in advance**
(explicit yes; no cap), so this step and `G-LIVE` are executed in this run; the step stays written so a
re-run without authorisation can skip it, and M-8 runs either way.

**Log scoping for every observation in this step.** Any line read out of
`~/logs/echo_diagnostics.log` is scoped to this run's own window — capture `wc -l` (or a marker line)
before the invocation and read only what was appended after it. Pre-existing `speak_*` lines written by an
unrelated process are not evidence for this run and cannot satisfy step 4's busy-line expectation.

0. **Preconditions and priming.** The scratch bundle deliberately keeps `CFBundleName == NSPortName ==
   Echo` (`R5-12`), so it shares a port name with the human's install: confirm the human's app is **not
   running** before priming, or record that it is (and treat an ambiguous delivery as a limitation, not a
   pass):
   `pgrep -fl "$HOME/Applications/Echo.app/Contents/MacOS/Echo" || echo "human app not running"`.
   Then re-register the scratch real bundle built in M-5 (it was unregistered after the record was
   captured) and prime the services database: `"$LSR" -f "$SCRATCH_B/EchoSpeakScratch.app"` then
   `"$PBS" -update` (or launch the scratch app once and quit it). Measured: without a rescan or a launch,
   the **first two** `NSPerformService` calls returned `delivered=false` and launched nothing, and the
   next call succeeded — so a miss here is expected behaviour, not a failure.
1. **Cold-launch check (`UC-18`, `N-13`).** With the scratch app not running, invoke the Service from
   TextEdit with a small selection: expect Echo to launch, its window to appear and take focus (the
   existing `activate(ignoringOtherApps: true)` path), and audio to play. If the item appears to do
   nothing, repeat the invocation once (pre-priming misses are expected, see step 0) and record which
   attempt succeeded. Record this as the disclosed cold-launch behaviour, then quit the scratch app.
2. **Warm case.** Relaunch the scratch app (`open -n "$SCRATCH_B/EchoSpeakScratch.app"` — a scratch copy
   with the distinct bundle id, **never** the human's `~/Applications/Echo.app`), then in TextEdit (or
   Safari) select a paragraph of real text and record the frontmost app.
3. Right-click the selection → `Services ▸ Speak with Echo` (or the app menu → Services).
4. **Error channel + busy rejection, in both windows (`R-019`, `R-020`, `SD-008`, `SD-012`).**
   (a) While the first invocation is still summarizing/generating (a few seconds — the panel has not
   appeared yet), invoke the Service again from the same selection. (b) Then, **while the audio is
   audibly playing**, invoke it a third time. In both windows expect **no second panel**, no interruption
   of the audio already playing, a busy line **appended to Echo's diagnostics log during this run's window
   (count the lines before the invocation and read only the new ones — see the log-scoping rule above)**
   and the same busy text on Echo's status line, and
   (optionally) the rejection text on the process console — the `error` pointer is console-logged,
   **not** alerted, so do not wait for a dialog (`R-019`, `SD-012`; measured). Window (b) is what
   `R-020`'s busy lifetime exists for (`R5-1`); record both observations.
5. Expect the controls panel to appear (bottom centre of the screen holding the pointer) and to speak a
   summary clearly shorter than the selection — roughly a third. Then confirm the four controls:
   `Pause` halts and `Resume` continues from the same position; `Back 10s`/`Forward 10s` move audibly by
   about ten seconds and are clamped; `Close` stops and dismisses. Also exercise `R-008`'s measured
   edge cases: pause, then press `Forward 10s` near the end — the player clamps to the end and the panel
   **stays** open, still paused, and no dismissal happens; then press `Resume` — the track must **end and
   dismiss**, never restart from the beginning. Confirm no summary text, transcript or caption is visible
   anywhere and no voice control exists (`DEC-027`, `DEC-028`).
6. Confirm TextEdit remained the frontmost application throughout (clicking controls must not activate
   Echo) — check the menu bar still shows TextEdit. This is `R-010`'s warm guarantee. Then raise
   TextEdit's own window by clicking **into** it, and click a control again: the panel must still be
   visible and must still take clicks (this is the cross-app ordering case that §6's
   `level = .floating` / `collectionBehavior` configuration exists for; it is a residual manual check,
   not a measured guarantee).
7. **Natural end (`UC-14`, `SD-005`).** Invoke once more and let the audio finish without touching
   anything: expect the panel to dismiss by itself. Then confirm privacy:
   `grep -c '<a distinctive word from the selection>' ~/logs/echo_diagnostics.log` → `0` (`SD-011`).
8. **Short selection (`SD-007`, `ASM-S1`).** Select one short sentence and invoke: expect it to be
   spoken essentially as-is, with no error and no separate mode. Record what was spoken as the live
   evidence for the open-question answer; a refusal or meta-reply means a prompt-wording fix inside
   `SD-007` (not a new mode).
9. Sign-off: the summary is intelligible and faithful at ~⅓ length; the voice is acceptable; the four
   controls are the only controls. Record the project/location/model ids and the call durations (never
   tokens or credential values). Run the live test class (§10.2) — authorised for this run — and audition
   the WAV it prints.

**M-8 Cleanup and isolation re-check — the last step; `G-10` is evaluated here.**

```bash
( set -e
  pkill -f "$SCRATCH_B/EchoSpeakScratch.app/Contents/MacOS" || true
  "$LSR" -u "$SCRATCH_B/EchoSpeakScratch.app" || true
  # optional, scoped: drop any TCC list entry the scratch bundle's launch may have created (R5-7)
  tccutil reset All com.echo.app.speakscratch || true
  rm -f "${TMPDIR:-/tmp}"/echo-speak-live-*.wav        # the live test's audition artifact (R6-13)
  rm -rf "$PWD/.build/hai-speak-scratch" dist/Echo.app dist/dmg-staging "dist/Echo-0.0.0-speakscratch.dmg"
  # positive residue assertions: cleanup that cannot fail is not cleanup
  # R9-1: Launch Services residue is a DELTA against the M-1 baseline, not zero. A matching record can
  # outlive its bundle and `lsregister -u` cannot always remove it (measured: `-10814` on some systems,
  # with the record surviving `pbs -update`), and a record that was already there at M-1 — whoever it
  # belongs to — is baseline, not this run's residue, and must be left alone.
  BASE=$(sed -nE 's/^probe_service_ids=([0-9]+)$/\1/p' "$EVID/m1-isolation.txt")
  test -n "$BASE"
  CUR=$("$LSR" -dump | grep -c -E 'service id:.*(Speak with Echo|Echo Services Probe)' || true)
  echo "probe_service_ids: baseline=$BASE after_cleanup=$CUR"
  test "$CUR" -le "$BASE"
  test -z "$(ls "${TMPDIR:-/tmp}"/echo-speak-live-*.wav 2>/dev/null || true)"
  test ! -e "$PWD/.build/hai-speak-scratch"
  test ! -e dist/Echo.app
)
```

**If `test "$CUR" -le "$BASE"` fails** (the count *increased*), this run left a Launch Services record
behind: run the documented purge step below, then re-run M-8's block (it is idempotent) and only then
re-capture the snapshot — `G-10` asserts the same delta and would otherwise be red for the same reason.
The purge exists because a record whose bundle is gone cannot always be unregistered directly (measured:
`lsregister -u <path>` → `failed to scan …: -10814` on some systems, the record surviving `pbs -update`),
so a bundle has to be recreated at the path Launch Services recorded before `-u` can remove the record.
It is scoped to the paths this run itself registers — measured: a `service id:` record in
`lsregister -dump` carries no `path:` line of its own (the path lives on the separate bundle record), so
the two paths this run registers under its own scratch root are used directly instead of being parsed out
of the dump; a matching record whose path is **not** under this
run's scratch root is not this run's residue, is left alone, and is recorded and escalated instead.

```bash
( set -e
  PAT='service id:.*(Speak with Echo|Echo Services Probe)'
  BASE=$(sed -nE 's/^probe_service_ids=([0-9]+)$/\1/p' "$EVID/m1-isolation.txt")
  test -n "$BASE"
  # every bundle this run registers lives under its own scratch root, so those are the only paths this
  # purge may touch
  for B in "$SCRATCH_B/EchoSpeakScratch.app" "$SCRATCH_B/ProbeProvider.app"; do
    if [ -e "$B" ]; then
      "$LSR" -u "$B" || true                       # still on disk: the normal unregister
    else
      # recreate a minimal bundle at the recorded path, re-register it, then unregister the path
      mkdir -p "$B/Contents/MacOS"
      printf '%s\n' \
        '<?xml version="1.0" encoding="UTF-8"?>' \
        '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
        '<plist version="1.0"><dict>' \
        '  <key>CFBundleExecutable</key><string>PurgeOnly</string>' \
        '  <key>CFBundleIdentifier</key><string>com.echo.app.speakpurge</string>' \
        '  <key>CFBundlePackageType</key><string>APPL</string>' \
        '</dict></plist>' > "$B/Contents/Info.plist"
      printf 'int main(void){return 0;}\n' > "$SCRATCH_B/purge.c"
      cc -o "$B/Contents/MacOS/PurgeOnly" "$SCRATCH_B/purge.c"
      "$LSR" -f "$B"
      "$LSR" -u "$B"
      rm -rf "$B"
    fi
  done
  CUR=$("$LSR" -dump | grep -c -E "$PAT" || true)
  echo "probe_service_ids: baseline=$BASE after_purge=$CUR"
  test "$CUR" -le "$BASE"     # still failing ⇒ the residue is not this run's: stop and escalate
)
```

Then **re-capture the isolation evidence** in the same format, so `G-10` can diff it:
```bash
{
  echo "config_hash=$(shasum -a 256 "$HOME/Library/Application Support/Echo/config.json")"
  echo "app_identity=$(codesign -dv "$HOME/Applications/Echo.app" 2>&1 | grep -E 'Identifier|TeamIdentifier' | tr '\n' ' ')"
  echo "app_plist_hash=$(shasum -a 256 "$HOME/Applications/Echo.app/Contents/Info.plist")"
  echo "app_registered_path=$("$LSR" -dump 2>/dev/null | grep -c "path: *$HOME/Applications/Echo.app")"
  echo "probe_service_ids=$("$LSR" -dump 2>/dev/null | grep -c -E 'service id:.*(Speak with Echo|Echo Services Probe)')"
  echo "log_lines=$(wc -l < "$HOME/logs/echo_diagnostics.log" | tr -d ' ')"
} | tee "$EVID/m8-isolation.txt"
```

Then repeat M-1 and confirm: `config.json` hash **byte-identical**, `codesign -dv` identifier/team and
the installed app's `Info.plist` hash **unchanged**, the Launch Services probe-service-id count **not
increased** over the M-1 baseline (equality is the expected case; whatever the baseline counted — a
record belonging to another process included — is baseline and stays), and the new
`~/logs/echo_diagnostics.log` lines are only the expected ones (a scratch bundle appends to the
human's live log — that append is the evidence the flow ran, and it is disclosed, not hidden). Log lines
are read **in this run's window** (the log-scoping rule in M-7 and §10.1): lines written by an unrelated
process are not evidence for this run and cannot substitute for this run's own markers. M-7 **was**
executed in this run (authorisation was granted), so lines attributable to its Vertex calls are expected;
for a re-run that skips M-7, no new lines should be attributable to a Vertex call. Evidence transcripts
for this run go under `logs/hai-build-loop/` in the worktree, not
into the human's log.

---

## 12. Done gates

Objective, ordered, executable from `worktree_root`. G-1…G-11 are the default gate set. G-LIVE is separate
and outside that set: human authorisation for this run's live Vertex calls **was granted** (explicit yes,
no cap, billed to the project in the live config), so G-LIVE is executed in this run — it stays reachable
only by setting `ECHO_LIVE_SPEAK=1` explicitly, and nothing in G-1…G-11 sets it. Gates never touch
`~/Applications/Echo.app`, `~/Library/Application Support/Echo/config.json`, the M-2 bundle, or any
`source_root` path. `EVID=logs/hai-build-loop` (gitignored) holds the captured evidence; create it first:
`mkdir -p "$EVID"`.

**Every block below is self-checking, and that is a requirement of the block, not a style note.** A bare
command sequence reports only its *last* command's status (measured: `G-2` exited 0 with `warning:` and
`error:` lines in its build log; `G-3` exited 0 with `S = 0` and all three paid live tests `passed`;
`G-10` exited 0 with its snapshots missing, with a changed/truncated hash, with
`app_registered_path=0`, or with `log_lines=` dropped; `M-3` exited 0 with the whole `NSServices` array
absent because its final `diff` compared two empty extractions). So every block runs inside a
`( set -e … )` subshell (or `set -euo pipefail`), which scopes the errexit to the block and makes any
failed assertion abort it.

**Negative conditions are always written as positive assertions.** A `!`-negated command is exempt from
`set -e` — measured: `bash -c 'set -e; ! true; echo survived'` exits 0 — so `! grep -q …` can never
fail a block. The rules used throughout: `test "$(grep -cE '<pattern>' file)" -eq 0` for "must not
appear"; `test -z "$(grep … || true)"` for "must produce no output"; and for **expected-to-fail** scans
(`G-8`'s attribution/secret scans are *supposed* to match nothing) the output is captured with
`|| true`, the index is restored, and the result is asserted with `test -z`. Every such assertion in
this spec was executed against a bad input and shown to fail.

**Execution order with §11 (so no gate reads an artifact M-8 has already deleted):**

1. Code-only offline gates, any time after the implementation exists: **G-1, G-2, G-3, G-4, G-5, G-9**.
2. Offline checklist: **M-1, M-2, M-3, M-4, M-5, M-6** (one shell session; see §11's setup block).
3. Gates that read those artifacts — **before M-8**: **G-6, G-7** (M-2's plist, M-3's `dist/Echo.app`) and
   **G-11** (M-5/M-6 evidence).
4. Hygiene gate on the final tree: **G-8**.
5. Live steps, **authorised for this run** (still gated behind `ECHO_LIVE_SPEAK=1`): **M-7**, then **G-LIVE**.
6. Cleanup, last: **M-8** — then **G-10** (it re-reads the M-1 hashes after M-8).

1. **G-1 Branch and base** (self-checking like every other block — `R8-3`; two bare commands would let a
   mechanical runner report the gate green on the wrong branch):
   ```bash
   ( set -e
     test "$(git rev-parse --abbrev-ref HEAD)" = "hai/INT-006-speak-with-echo"
     git merge-base --is-ancestor 574ca501664a84d2ef7600c9a1145278a7317a4d HEAD
   )
   ```
2. **G-2 Clean build, zero warnings, dependency-free package.** The warning claim is an assertion now,
   not prose: clean first (an incremental build prints nothing, so `warning:` would be invisible), then
   capture and grep. Measured on the base tree: `warning lines: 0`, `error lines: 0`:
   ```bash
   ( set -e
     EVID=logs/hai-build-loop; mkdir -p "$EVID"
     swift package clean >/dev/null 2>&1
     swift build 2>&1 | tee "$EVID/build.log" >/dev/null
     test "${PIPESTATUS[0]}" -eq 0
     grep -q 'Build complete!' "$EVID/build.log"
     test "$(grep -cE 'warning:' "$EVID/build.log")" -eq 0
     test "$(grep -cE 'error:' "$EVID/build.log")" -eq 0
     test "$(grep -cE '^[[:space:]]*\.package\(' Package.swift)" -eq 0
     test "$(grep -cE '^[[:space:]]*dependencies:' Package.swift)" -eq 1
   )
   ```
   The two `Package.swift` checks target the only legitimate `dependencies` occurrences (the comment on
   line 16 and the test target's internal `dependencies: ["Echo"]` on line 23); a third-party package
   would appear as a `.package(` line. `swift package clean` also means the later `swift test` runs from
   scratch — slower, but it removes any "no output because nothing rebuilt" ambiguity.
3. **G-3 Offline test suite (XCTest summary + exit code, never `tail`).** The regex tolerates every
   XCTest form measured here — `Executed 85 tests, with 0 failures`,
   `Executed 140 tests, with 3 tests skipped and 0 failures`, and the singular
   `Executed 1 test, with 0 failures`:
   ```bash
   ( set -e
     EVID=logs/hai-build-loop; mkdir -p "$EVID"
     swift test 2>&1 | tee "$EVID/unit.log" >/dev/null
     test "${PIPESTATUS[0]}" -eq 0
     SUMMARY=$(grep -oE 'Executed [0-9]+ tests?, with( [0-9]+ tests skipped and)? [0-9]+ failures' "$EVID/unit.log" | tail -1)
     echo "$SUMMARY"
     N=$(sed -E 's/Executed ([0-9]+) tests?,.*/\1/' <<<"$SUMMARY")
     F=$(sed -E 's/.* ([0-9]+) failures/\1/' <<<"$SUMMARY")
     S=$(sed -E 's/.*with ([0-9]+) tests skipped and.*/\1/' <<<"$SUMMARY"); case "$SUMMARY" in *"tests skipped"*) ;; *) S=0 ;; esac
     test -n "$SUMMARY" && test "$F" -eq 0 && test "$S" -eq 3
     test $((N - S - 85)) -ge 51        # default-suite tests beyond the 85 baseline (skipped live excluded)
     echo "total=$N failures=$F skipped=$S" | tee "$EVID/g3-summary.txt"   # skips are reported, never absorbed
     # only MODIFICATIONS to pre-existing tests are forbidden: a staged-but-uncommitted new test file
     # (a normal state mid-build) must not turn this red (R8-2)
     test -z "$(git diff --name-only --diff-filter=M HEAD -- Tests/EchoTests)"
     # the three skips must be exactly the env-gated live tests, and none of them may have run
     test "$(grep -cE "Test Case '.*' skipped" "$EVID/unit.log")" -eq 3
     for t in testLiveSummaryCallReturnsASummary testLiveSynthesisReturnsPlayableWav testLiveShortSelectionIsNotRefused; do
       grep -qE "Test Case '-\[EchoTests\.SpeakWithEchoLiveTests $t\]' skipped" "$EVID/unit.log"
       test "$(grep -cE "Test Case '-\[EchoTests\.SpeakWithEchoLiveTests $t\]' passed" "$EVID/unit.log")" -eq 0
     done
     # the highest-value default-suite tests must be present and passing
     for t in testRegisterServicesProviderSetsNSAppServicesProvider \
              testServiceHandlerReportsEmptySelectionThroughErrorOutParameter \
              testServiceHandlerReportsOversizeSelectionThroughErrorOutParameter \
              testCoordinatorRejectsSecondStartWhileBusy; do
       grep -qE "Test Case '-\[EchoTests\.SpeakWithEchoTests $t\]' passed" "$EVID/unit.log"
     done
   )
   ```
   `tail` is deliberately not used for the summary: the swift-testing runner prints
   `Test run with 0 tests in 0 suites passed` last, ~26 lines *after* the XCTest summary, so a `tail`
   gate could pass on a failing suite. **`S` is 3, not 0**: the three live tests are `XCTSkipUnless`
   cases *in the same test target* (`N-11` forbids touching `Package.swift`, and no `swift test` flag
   excludes a class), so a plain run reports them as skipped — an earlier revision demanded `S = 0` and
   was therefore unsatisfiable. Requiring `S -eq 3`, naming the three cases, and asserting that none of
   them ran keeps the safety property that matters: if a live test lost its guard it would appear as
   `passed` (not skipped), the case count would drop below 3, and this gate fails before any paid call
   could be read as green. The count is asserted on the **default-suite** arithmetic
   `N - S - 85 >= 51`, not on a loose total: a plain post-implementation run reports
   `Executed 140 tests, with 3 tests skipped and 0 failures` (85 baseline + 52 default + 3 guarded live
   tests counted as executed), so `140 - 3 - 85 = 52` and the 51 floor tolerates exactly the single merge
   this spec justifies (the paused-seek assertions may share a case) — an earlier `N >= 131` floor was
   four tests looser than its own rationale claimed (`R5-2`). The four named presence assertions cover the
   highest-value rows, whose absence a count-based floor alone could not catch: the
   provider-registration test, the two error-channel handler tests, and the busy-continuation test. The
   last check proves no pre-existing test file was modified. Note that the pre-existing suite prints
   live-provider error lines and appends to the human's diagnostics log (disclosed in §10, `R7-5`); this
   gate deliberately keys on the XCTest summary and exit code, so those prints affect neither the count
   arithmetic nor the pass criteria.
4. **G-4 New suite green, live suite skipped by default.** Skipped tests are counted as **cases**, not
   lines, and each live test is named: measuring showed three skips produce ten lines containing
   "skipped", so a line count would pass with live tests ungated — and an ungated live test would spend
   money inside the default suite. The named patterns use XCTest's **space** separator
   (`Test Case '-[Module.Class method]' …`): a dot form matches nothing (verified against the repo's own
   85-test log and against a purpose-built skip package, where the space form matched and the dot form
   matched zero lines).
   ```bash
   ( set -e
     EVID=logs/hai-build-loop; mkdir -p "$EVID"
     swift test --filter 'EchoTests.SpeakWithEchoTests' 2>&1 | tee "$EVID/new-suite.log" >/dev/null
     test "${PIPESTATUS[0]}" -eq 0
     NEW=$(grep -oE 'Executed [0-9]+ tests?, with( [0-9]+ tests skipped and)? [0-9]+ failures' "$EVID/new-suite.log" | tail -1)
     echo "$NEW"
     NNEW=$(sed -E 's/Executed ([0-9]+) tests?,.*/\1/' <<<"$NEW")
     FNEW=$(sed -E 's/.* ([0-9]+) failures/\1/' <<<"$NEW")
     test -n "$NEW" && test "$FNEW" -eq 0 && test "$NNEW" -ge 51   # an unmatched filter reports 0 tests
     swift test --filter 'EchoTests.SpeakWithEchoLiveTests' 2>&1 | tee "$EVID/live-skip.log" >/dev/null
     test "${PIPESTATUS[0]}" -eq 0
     test "$(grep -cE "Test Case '.*' skipped" "$EVID/live-skip.log")" -eq 3
     for t in testLiveSummaryCallReturnsASummary testLiveSynthesisReturnsPlayableWav testLiveShortSelectionIsNotRefused; do
       grep -qE "Test Case '-\[EchoTests\.SpeakWithEchoLiveTests $t\]' skipped" "$EVID/live-skip.log"
       test "$(grep -cE "Test Case '-\[EchoTests\.SpeakWithEchoLiveTests $t\]' passed" "$EVID/live-skip.log")" -eq 0
     done
     test "$(grep -cE 'with [1-9][0-9]* failures' "$EVID/live-skip.log")" -eq 0
   )
   ```
   Exactly three skipped *cases*, each the named live test, and none of them passed, so the paid calls
   provably do not run by default. (`skipped` is XCTest's own wording for an `XCTSkipUnless` throw.)
5. **G-5 Default suite is network-free — a necessary textual condition, labelled as such.**
   ```bash
   ( set -e
     test -f Tests/EchoTests/SpeakWithEchoTests.swift
     test "$(grep -cE 'URLSession|VertexTokenProvider\(|init\(config:' Tests/EchoTests/SpeakWithEchoTests.swift)" -eq 0
   )
   ```
   The `test -f` guard and the positive count both matter: `grep` on a missing file returns 2, which a
   `!`-negated form would silently turn into a pass (and `!` is exempt from `set -e` anyway). This is a **heuristic proxy, not a proof**: it asserts that no default-suite
   test reaches a default-configured client, so every seam must be injected. What actually keeps the suite
   offline is structural (both network types take injected `TokenProvider`/`DataLoader` closures, and the
   default `init(config:…)`/`URLSession` paths are never constructed in these files) plus G-4's
   case-level skip assertion. A stronger runtime proof (blocking sockets for the test process) is not
   expressible as a portable gate; the residual is stated rather than papered over.
6. **G-6 Installer-path plist (real script, scratch HOME).** M-2's block — which runs in its own
   `( set -e … )` subshell, so a failed assertion aborts it and its exit status *is* the gate — passes:
   `plutil -lint` OK and every `test`/`grep` in it exits 0: `NSMessage` = `speakWithEcho`,
   `NSMenuItem.default` = `Speak with Echo`, `NSPortName` = `Echo`, `CFBundleIdentifier` =
   `com.echo.app`, and the two send types present as a set (count 2 + both greps, order-independent);
   this bundle is never registered with `lsregister`.
7. **G-7 Release-path plist.** M-3's block (also a `( set -e … )` subshell, so its `plutil` equality
   assertions cannot be masked by a later `diff` of two empty extractions) exits 0, and M-4's
   self-checking subshell exits 0 (its non-empty/`wc -l`/positive-`EOF`-count assertions, its four key
   and four value assertions, and the per-script structural checks described there).
8. **G-8 Docs and hygiene over new *and* modified content.** The `-N` (intent-to-add) step is what makes
   untracked new files appear in `git diff`; a bare `git diff HEAD` is empty today and would scan nothing,
   while new files are exactly what must be scanned. The scope is the delivery surface only, and the final
   comparison works whether the work is left uncommitted or committed on the branch.
   ```bash
   BASE=574ca501664a84d2ef7600c9a1145278a7317a4d
   EVID=logs/hai-build-loop; mkdir -p "$EVID"
   SCOPE="Sources Tests scripts README.md AGENTS.md devlogs.md docs spec.md"
   ( set -e
     BASE=574ca501664a84d2ef7600c9a1145278a7317a4d
     EVID=logs/hai-build-loop; mkdir -p "$EVID"
     SCOPE="Sources Tests scripts README.md AGENTS.md devlogs.md docs spec.md"
     git add -A -N -- .
     git diff --stat -- .                                  # must list every new + modified file
     # attribution-specific forms only: a bare `generated by` false-positives on legitimate prose such as
     # R-001's "the Info.plist generated by scripts/install_app.sh" (R6-3), so the pattern requires an
     # agent/assistant as the actor — and the `assisted by` alternative is qualified the same way (R9-3),
     # because a bare `assisted by` matched honest prose such as "assisted by hand". Verified:
     # `Co-authored-by: Claude`, `generated by Claude Code`, `AI-generated`, `assisted by an LLM`,
     # `assisted by Claude`, `assisted by gpt-4` and `assisted by copilot` all match, while
     # "assisted by hand", "assisted by a human", "generated by scripts/install_app.sh" and
     # "generated by hand" do not.
     ATTR=$(git diff -- . ':(exclude)spec.md' ':(exclude).hai' | grep -nEi 'co-authored-by:|generated by (claude|gpt|ai|copilot|an? (ai|llm))|ai-generated|assisted by (an? )?(ai|llm|claude|gpt|copilot)' || true)
     SECRET=$(git diff -- . ':(exclude)spec.md' ':(exclude).hai' | grep -nE 'AIza[0-9A-Za-z_-]{35}|ya29\.[0-9A-Za-z_-]+|BEGIN [A-Z ]*PRIVATE KEY|"client_secret"[[:space:]]*:[[:space:]]*"[A-Za-z0-9_-]{20,}"' || true)
     git reset -q -- .                                     # always runs, before any assertion can abort
     test -z "$ATTR"                                       # positive form: empty is the good case
     test -z "$SECRET"
     ACTUAL=$( { git diff --name-only "$BASE" -- $SCOPE; git ls-files --others --exclude-standard -- $SCOPE; } | sort -u)
     EXPECTED=$(printf '%s\n' AGENTS.md README.md devlogs.md docs/SETUP.md spec.md \
       scripts/install_app.sh scripts/package_release.sh \
       Sources/superwhisper/AppDelegate.swift Sources/superwhisper/SpeakWithEcho.swift \
       Sources/superwhisper/UI/SpeakControlsPanel.swift \
       Tests/EchoTests/SpeakWithEchoTests.swift Tests/EchoTests/SpeakWithEchoLiveTests.swift | sort)
     test "$ACTUAL" = "$EXPECTED"
     grep -q 'Speak with Echo' README.md
     grep -nE '^### Phase:.*(Speak|INT-006)' devlogs.md    # the *new* phase heading, not the pre-existing mention
     grep -q 'SpeakWithEcho.swift' AGENTS.md && grep -q 'SpeakWithEcho.swift' docs/SETUP.md
     test "$(grep -o '85 tests' AGENTS.md docs/SETUP.md | wc -l | tr -d ' ')" -eq 0
   )
   ```
   Two deliberate exclusions, each with a reason: `spec.md` carries this gate's own pattern strings (it
   would match itself and it ships nothing), and `.hai/` is the harness's checkpoint surface — the
   checkpoint protocol writes `.hai/state.yaml` during delivery, it is not a delivery artifact of this
   feature, and its human-quote text already contains words this pattern matches (`H26` quotes "claude
   code prompt"). Everything else in the `EXPECTED` set — including `AGENTS.md` and `docs/SETUP.md`, which
   `DEC-022`/`DEC-020` require to stay in sync — is both scanned and whitelisted, so the scans and the file
   set can no longer contradict each other. The `devlogs.md` check greps for the **new phase heading**
   (`^### Phase: …`), because a bare `grep 'Speak with Echo' devlogs.md` already passes at `base_commit`
   (`devlogs.md:260` mentions INT-006) and would detect nothing.
   Note for runners using `set -e`: the two scans are *expected* to exit 1 (no matches), so capture
   their status instead of aborting, and always execute `git reset -q -- .` afterwards — a leftover
   intent-to-add entry would make G-3's `git diff --name-only HEAD -- Tests/EchoTests` list the new test
   files. Gates are run in order, and G-8 ends with the reset.
9. **G-9 The feature writes nothing and adds no trigger path** (`N-9`, `N-12`, `SD-004`, `SD-009`,
   and `R-002`'s no-hotkey/no-media-key/no-event-tap/no-new-TCC scope — `R9-4`):
   ```bash
   ( set -e
     test -f Sources/superwhisper/SpeakWithEcho.swift
     test -f Sources/superwhisper/UI/SpeakControlsPanel.swift
     FORBIDDEN=$(grep -nE 'AppConfig\.save|createFile|write\(to:|FileManager\.default\.removeItem' \
       Sources/superwhisper/SpeakWithEcho.swift Sources/superwhisper/UI/SpeakControlsPanel.swift || true)
     test -z "$FORBIDDEN"
     # R-002 / R9-4: no hotkey, media-key handler, global event tap, or new TCC gate may appear in the two
     # new files. This is the only executable form of that negative scope claim: a scope violation
     # introduced here would otherwise pass every other gate.
     TRIGGER=$(grep -nE 'MPRemoteCommandCenter|addGlobalMonitorForEvents|CGEventTap|AXIsProcessTrusted' \
       Sources/superwhisper/SpeakWithEcho.swift Sources/superwhisper/UI/SpeakControlsPanel.swift || true)
     test -z "$TRIGGER"
   )
   ```
   The two `test -f` guards keep a missing file from passing either scan by accident, and the positive
   `test -z` forms are what make the "writes nothing" and "adds no trigger" claims able to fail. `R-002`
   is a negative claim about scope, so its executable form is this source scan rather than a runtime
   assertion (mirrored in §2.2 and §10.1's residual table).
10. **G-10 Isolation evidence — evaluated after M-8, the last checklist step.** Executable, not by-eye:
    it diffs the two captured snapshots (with the legitimately changing log-line count and the
    baseline-relative `probe_service_ids=` field filtered out) and asserts the Launch Services state as a
    **delta against the M-1 baseline**, never against zero (`R9-1`). Measured on this machine: the human's
    bundle is still registered at its own path (`path: /Users/<user>/Applications/Echo.app`), and the
    matching-probe-service-id count is unchanged from the baseline.
    ```bash
    ( set -e
      EVID=logs/hai-build-loop; mkdir -p "$EVID"
      test -f "$EVID/m1-isolation.txt"
      test -f "$EVID/m8-isolation.txt"
      # log_lines= grows legitimately; probe_service_ids= is a baseline whose *delta* is asserted below,
      # so neither is part of the "nothing else changed" diff (R9-1)
      diff <(grep -vE '^(log_lines|probe_service_ids)=' "$EVID/m1-isolation.txt") \
           <(grep -vE '^(log_lines|probe_service_ids)=' "$EVID/m8-isolation.txt")
      grep -qE '^config_hash=[0-9a-f]{64}  ' "$EVID/m8-isolation.txt"   # shape, not just a present key (R6-7)
      grep -qE '^app_plist_hash=[0-9a-f]{64}  ' "$EVID/m8-isolation.txt"
      grep -qE '^app_identity=.*Identifier=' "$EVID/m8-isolation.txt"
      grep -qE '^app_registered_path=[1-9]' "$EVID/m8-isolation.txt"    # still registered at its own path
      test "$(grep -c 'log_lines=' "$EVID/m8-isolation.txt")" -eq 1    # only the log grew, on one line
      # R9-1: the baseline field must exist in both snapshots and the count must not have INCREASED.
      # Zero is not the assertion: a matching record can predate this run (or outlive its bundle), and
      # such a record — whoever it belongs to — is baseline, not this run's residue.
      test "$(grep -cE '^probe_service_ids=[0-9]+$' "$EVID/m1-isolation.txt")" -eq 1
      test "$(grep -cE '^probe_service_ids=[0-9]+$' "$EVID/m8-isolation.txt")" -eq 1
      BASE=$(sed -nE 's/^probe_service_ids=([0-9]+)$/\1/p' "$EVID/m1-isolation.txt")
      AFTER=$(sed -nE 's/^probe_service_ids=([0-9]+)$/\1/p' "$EVID/m8-isolation.txt")
      test -n "$BASE"
      test -n "$AFTER"
      LSR=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
      LIVE=$("$LSR" -dump | grep -c -E 'service id:.*(Speak with Echo|Echo Services Probe)' || true)
      echo "probe_service_ids: baseline=$BASE snapshot=$AFTER live=$LIVE"
      test "$AFTER" -le "$BASE"
      test "$LIVE" -le "$BASE"
      test "$("$LSR" -dump | grep -c "path: *$HOME/Applications/Echo.app")" -ge 1
    )
    ```
    Together those assertions are the executable form of "the human's install was never touched": its
    config hash, signature identity, `Info.plist` hash and registered path are identical before and
    after, the only permitted difference is the appended diagnostics line count, and no **new** scratch
    service registration survives. The `log_lines=` field is filtered out and is not evidence for
    anything: it is a disclosure, and any log-derived claim is read in this run's own window (§10.1,
    M-7) — pre-existing `speak_*` lines from an unrelated process can neither satisfy nor fail this
    gate.
11. **G-11 Services contract observed, not assumed** (M-5 + M-6 evidence, plus the handler tests):
    ```bash
    ( set -e
      EVID=logs/hai-build-loop; mkdir -p "$EVID"
      test -f "$EVID/m5-lsregister.txt"
      test -f "$EVID/m6-delivery.txt"
      grep -qE 'message: +speakWithEcho[[:space:]]*$' "$EVID/m5-lsregister.txt"   # line-anchored (R9-6), as M-5's own greps are
      grep -qE 'send types:.*public\.utf8-plain-text' "$EVID/m5-lsregister.txt"
      grep -q 'probe_caller_delivered=true' "$EVID/m6-delivery.txt"
      grep -qE 'probe_provider_received length=[0-9]+' "$EVID/m6-delivery.txt"
      grep -q 'probe_provider_error_set=true' "$EVID/m6-delivery.txt"    # the error pointer really was set
      grep -qE 'probe_caller_windows=\[\]' "$EVID/m6-delivery.txt"        # measured: no alert appears

      swift test --filter 'EchoTests.SpeakWithEchoTests/testServiceHandlerReports' 2>&1 | tee "$EVID/g11-handlers.log" >/dev/null
      test "${PIPESTATUS[0]}" -eq 0
      HANDLERS=$(grep -oE 'Executed [0-9]+ tests?, with [0-9]+ failures' "$EVID/g11-handlers.log" | tail -1); echo "$HANDLERS"
      test "$(sed -E 's/Executed ([0-9]+) tests?,.*/\1/' <<<"$HANDLERS")" -eq 2   # unmatched filter reports 0
      test "$(grep -cE "Test Case '.*testServiceHandlerReports(Empty|Oversize)SelectionThroughErrorOutParameter\]' passed" "$EVID/g11-handlers.log")" -eq 2

      swift test --filter 'EchoTests.SpeakWithEchoTests/testRegisterServicesProviderSetsNSAppServicesProvider' \
        2>&1 | tee "$EVID/g11-registration.log" >/dev/null
      test "${PIPESTATUS[0]}" -eq 0
      grep -qE "Test Case '.*testRegisterServicesProviderSetsNSAppServicesProvider\]' passed" "$EVID/g11-registration.log"
    )
    ```
    Every filtered run asserts a positive test count *and* the named test-case line, because an unmatched
    `--filter` exits 0 and prints `Executed 0 tests, with 0 failures` (measured). This covers `R-001`'s
    registration inside the app and the plist/delivery contract outside it, plus `R-019`'s error
    out-parameter and the measured fact that it is console-logged rather than alerted. The live
    walkthrough's M-7 step 4 adds the real-app observation of that channel; M-7 was executed in this run
    (authorisation was granted), so that observation is part of this run's evidence.
12. **G-LIVE (opt-in, outside the default gate set; human authorisation for this run's paid Vertex calls
    was granted — the gate still runs only when `ECHO_LIVE_SPEAK=1` is set explicitly).** Positive counts,
    so a renamed live class cannot let the paid gate "pass" without running anything (`R8-9`):
    ```bash
    ( set -e
      EVID=logs/hai-build-loop; mkdir -p "$EVID"
      # without the gate: the three live tests must be present and skipped, not silently absent
      swift test --filter 'EchoTests.SpeakWithEchoLiveTests' 2>&1 | tee "$EVID/glive-ungated.log" >/dev/null
      test "$(grep -cE "Test Case '.*' skipped" "$EVID/glive-ungated.log")" -eq 3
      # with this run's authorisation and the gate set explicitly: three executed live tests, zero failures
      ECHO_LIVE_SPEAK=1 swift test --filter 'EchoTests.SpeakWithEchoLiveTests' 2>&1 | tee "$EVID/glive.log" >/dev/null
      test "${PIPESTATUS[0]}" -eq 0
      LIVE=$(grep -oE 'Executed [0-9]+ tests?, with( [0-9]+ tests skipped and)? [0-9]+ failures' "$EVID/glive.log" | tail -1); echo "$LIVE"
      test -n "$LIVE"
      test "$(sed -E 's/Executed ([0-9]+) tests?,.*/\1/' <<<"$LIVE")" -eq 3
      test "$(sed -E 's/.* ([0-9]+) failures/\1/' <<<"$LIVE")" -eq 0
      test "$(grep -cE "Test Case '.*' passed" "$EVID/glive.log")" -eq 3
    )
    ```
    Assertions to record alongside it: summary non-empty and shorter than the input, generated audio
    decodable with `duration > 0`, WAV path printed for audition. Extended run:
    `ECHO_LIVE_SPEAK=1 ECHO_LIVE_SPEAK_SHORT=1 swift test --filter 'EchoTests.SpeakWithEchoLiveTests'`
    adds the `SD-007` short-selection probe (then four passed cases are expected). Also report the honest
    deferral of `DEC-008`: no version bump, no release artifact, no push to `main` in this run (`N-10`).

---

## 13. Open items carried forward (non-normative)

- `ASM-004`/`ASM-005` in `.hai/state.yaml` should be re-recorded at the next intent checkpoint to
  match `SD-002`/`SD-003`/`SD-004`/`SD-005`; `ASM-002` should be re-worded too (Launch Services can
  launch the provider on demand, so "the app is running when the item is chosen" is stronger than the
  verified behaviour, and the real constraint is that the provider was registered and the services
  database primed at least once); `ASM-S1` (`SD-007`'s expectation) should be added there.
- The `open_questions` entry is answered by `SD-007`; if the human wants a different short-selection
  behaviour, that is new human-owned scope with a new `R-*` (see `SD-007`'s reversal column).
- `DEC-008` (release artifact per accepted change) remains open for this change and is discharged on
  the release path, not on this branch (`N-10`).
- No media-key or Escape handling exists in v1 (`N-4`); adding either later is a new human decision.
- `INS-002`'s reinstall half is deliberately not discharged here (§1.3): the human's bundle is untouched
  by every step, and a real reinstall is a human decision taken outside this run.
- `AGENTS.md` and `docs/SETUP.md` become part of the diff (`DEC-022`/`DEC-020`) even though the feature
  itself is two source files and two test files; the reviewer should expect that churn.
- Two spec rules rest on measurements taken on macOS 26 / AVFoundation `r3-verify`/`r4-verify` probes
  rather than on documentation: `R-008`'s platform edges (a playing seek to exactly `duration` applies
  and then wraps the playhead to 0 and replays, the delegate firing about a full track later;
  `duration-0.05` finishes immediately; a paused seek applies with no callback; resume-at-the-end
  restarts from ~0 with no callback; `stop()`/`pause()` fire no delegate) and the Services priming rule
  (`delivered=false` until `NSUpdateDynamicServices()`/`pbs -update`). The design deliberately does not
  depend on the callback either way, and M-7 re-observes the device behaviour; if a different macOS
  version behaves differently, the controller's deterministic rules still hold and only M-7's wording
  needs a note.
- `pbs` is used in the checklist only as a rescan/diagnostic (Apple documents it as a debug tool with no
  guaranteed interface); nothing in the shipped product depends on it.
