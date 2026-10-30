# INT-009 — Echo main page, recording HUD and app lifecycle

Version: draft 2. Status: **AWAITING_INDEPENDENT_REVIEW; not spec-approved**.
Canonical contract for this run: [spec.md](<spec.md>). Independent review has not occurred.

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
  branch: hai/INT-009-main-page
  base_commit: 6383933dd67055179ee30df315dbdf65ddbb3b18
session_id: session-1cc5b908-5351-4702-bc4f-c77e9f208886
```

Exact base commit: `6383933dd67055179ee30df315dbdf65ddbb3b18`. All project commands use the absolute execution root above as cwd, not the source checkout. Authority is the execution-tree [state.yaml](<.hai/state.yaml>): SHA-256 `bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb`, `captured_through: 14949c9f-d950-4978-972f-23aab682bf3a`. The repository validator passed before revision: 10 intents, 43 decisions, 6 instructions, 6 assumptions, 44 evidence records. Human-approved INT/DEC/INS records govern requirements. H33–H40 support their provenance; agent proposals, research, assumptions, observations and unapproved actions do not independently authorize behavior. [project.json](<.hai/project.json>) r6 and [change.main_page](<.hai/changes/change.main_page/change.json>) are operational projections, not a second intent authority.

Revision delta: retain draft-1 R/F/UC/SD/T IDs; resolve ESC-001 from checkpointed H40/DEC-043, replace its CTA placeholder with R-015, F-009, UC-010 and T-012's non-actionable guidance contract. No other spec is created.

## 1. Purpose and non-goals

Implement INT-009: replace the flat settings-like window with the app's state-driven **main page**, retain that setup page even when ready, and show actual recording feedback in a separate non-activating floating HUD. Closing the window leaves dictation running; Dock reopening and launch-at-login complete the lifecycle.

In scope: setup presentation and honest readiness, per-provider Test/Connected, existing credential/permission/diagnostic controls, structured dictation feedback and metering, recording HUD, window lifetime, login preference/default and transparent registration status. This is one intent, with the directly relevant INT-010/DEC-034 UI exclusion only.

Non-goals and authority limits:

- No third ready/idle/history page, no recording-in-main-window variant, no new record/cancel hotkey. DEC-043 replaces the rendered Start dictating button with non-actionable ready/hotkey guidance; neither recording nor window closing follows from clicking that area.
- No Speak entry point on either redesigned view, including an indirect **Open Services Settings** affordance. Do not implement INT-010's release/Service packaging gate in this run. Existing Service/backend remains outside this contract; this run does not claim all of INT-010 is complete.
- No changes to speech summarization, playback or short-selection policy. [speak-with-echo-spec.md](<docs/speak-with-echo-spec.md>) is the separate completed INT-006 contract; leave it intact.
- No provider/model additions, no company project default, no credential migration, no dependency/framework addition or iOS changes.
- No image regeneration: DEC-031/042 already have committed reference artifacts. No external image or provider calls as part of implementation verification.
- No auto-install/reinstall, TCC reset/grant manipulation, real transcript/event output or login registration during tests; no release artifact, version bump, GitHub release or publication beyond the run branch. Standing commit/push authority is orchestrator-only. This writer changes only this spec, not state, logs, code or commits.
- The completed release/workflow records (INT-002, DEC-005..009, INT-007/008, INS-001..006) remain historical/preservation context, not permission to install, message others, release or publish during these gates.

## 2. Data model, I/O, validation and state ownership

The contracts here are explicit engineering choices (SD-*), not additional human product decisions. Names in sketches may change locally; observable dataflow and test coverage remain traceable to R-*.

### 2.1 Inputs and outputs first

| Boundary | Input | Output / destination | Failure / side effects |
|---|---|---|---|
| Configuration editor | Selected `TranscriptionProvider`, secure OpenAI key draft, Gemini project/location/model drafts; current saved config | Normalized saved `AppConfig` or typed save failure; setup display model | Explicit Save only; atomic read-modify-write at injected config URL; failed save leaves saved runtime config unchanged |
| Provider Test | Request UUID, config revision, normalized **saved** selected-provider configuration, credential-context revision | `Result<ConnectionReceipt, ConnectionFailure>` returned to store with the same identity | Real provider HTTP/auth implementation in production; injected HTTP/token in tests. No audio capture, text insertion or config mutation from Test |
| Permission refresh | Mic authorization enum, AX trusted, PostEvent preflight, ListenEvent preflight, monitor status/backend | Structured permission rows + readiness blockers + guidance | Read-only preflight. Request effects happen only after the relevant user action; a request is not a grant |
| Dictation controller | Ordered down/up/shutdown events, recorder success/file/level reads, clock, transcribe and output closures | `DictationUpdate` carrying controller generation, session UUID, sequence, phase, elapsed, level and pinned engine label | Existing record→transcribe→output pipeline, cleanup and status reporting; HUD never calls output itself |
| Recording renderer | Immutable accepted recording snapshot | Recording panel presentation/update/hide on MainActor | No activation, key/main-window acquisition, focus restoration or input events |
| Login preference | Optional stored preference, setup-ready transition, explicit toggle/Retry, installed-bundle identity, observed OS status | Persisted desired preference plus distinct observed status/result | Production login adapter only; offline adapters record requested operations. Failure never becomes a false enabled label |
| Window lifecycle | Initial launch/login launch, close, Dock reopen, explicit Quit | Show/close same main window; retained app/monitor; shutdown on Quit | Closing the main window is not a shutdown event |
| Ready guidance | Derived setup blockers and current hotkey instruction | Non-actionable text on the unchanged setup page | No action/callback, automatic capture, window close or output; hold right Option remains the recording trigger |

### 2.2 Persisted state

Extend the existing schema in [Transcriber.swift](<Sources/superwhisper/Transcriber.swift#L188-L223>) narrowly:

- Keep all current provider/key/model/endpoint/Gemini keys, defaults, path and field semantics. Runtime path remains `~/Library/Application Support/Echo/config.json`.
- SD-006 adds optional JSON `launch_at_login: Bool?`: absent = neither explicitly chosen nor default resolved; `true` = requested on, whether by the one-time default or user; `false` = explicit off. This value expresses **intent**, not successful OS registration. All credential/provider/login saves preserve each other's known fields.
- Only on the first setup-ready transition with a missing preference: persist `true`, then request registration once. Persist failure means no registration attempt. An explicit choice (including Off made before setup completes) wins permanently over the default.
- Connected receipts, readiness/permissions, active requests, meter samples, recording state and OS login status are **not** persisted. A launch starts with untested connection status, not a remembered green Connected badge.
- Existing optional-field configs still decode. Login preference read/write uses injected paths; unreadable/malformed existing preference data is reported, not silently replaced by a login operation. No automatic credential/schema migration is part of this change.

### 2.3 Transient state

Store-owned state on `@MainActor`:

- `SetupDraft`: selected provider and editable fields; draft dirty/validation errors. Saved effective config remains separate from draft values.
- `ConnectionState`: `untested`, `testing(requestID, configRevision)`, `connected(receipt)`, or `failed(failure)`. Receipt includes provider/model display identity and tested time; it makes no claim of continuous connectivity or successful dictation.
- Opaque monotonically changing `configRevision` and auth-context revision, plus active Test request ID. Revision equality compares effective settings privately, not a logged secret-containing key. Changes to selected provider, selected provider's relevant credentials/project/location/model/endpoint, or observed ADC context invalidate Connected and pending requests. Editing then reverting still invalidates the old request. Login preference or diagnostics text changes do not invalidate provider validation.
- Permission snapshot, monitoring/backend state, a derived `SetupReadiness`, current status/outcome and diagnostic expansion flag.
- Accepted dictation controller generation/session/sequence and a bounded recording snapshot. The actor owns the authoritative recording phase; AppState owns a UI projection, not a second recorder state machine.
- Login preference loading/operation state, requested preference, observed OS registration status, active operation identity and visible reason. Repeated refresh/render is not another registration attempt.
- Main-window visibility and recording-panel visibility are independent. Hidden main window continues receiving state updates.

Actor-owned state in `DictationController`:

- Existing idle/recording/transcribing phase, recording start, captured file and an immutable provider/model/config snapshot for this session.
- Session UUID and update sequence; one metering task/clock source while recording. Recorder access (start, updateMeters/read, stop) is serialized through the owning actor, never from the UI timer.
- Retired/shutdown generation and cancellation/cleanup bookkeeping. After an await, a retired session cannot output text, re-show a HUD or replace newer state.

Login adapter owns OS interaction; OS state remains authoritative for **actual** enabled/approval state. The preference is not inferred from a failed registration, a bare plist's existence or a checkbox's requested position.

### 2.4 Save, Test and freshness rules — SD-001/002/003

1. Retain explicit Save actions for the selected provider. Trim keys/project; empty key/project is rejected. Blank Gemini location/model normalizes to existing defaults `global` / `gemini-3.5-flash`. Only the selected provider's fields are visible. Prefill remains persisted config → shell scan → defaults.
2. Test applies to saved effective settings. Dirty drafts show **Save changes to test**, clear Connected and disable Test; no hidden save or validation of a different configuration. A successful save normalizes displayed values and returns to untested. Provider selection persists explicitly as today, with visible save failures.
3. Test is enabled for locally valid, saved selected-provider inputs. One Test runs per current revision; repeat taps while testing do not fan out. No automatic probes on launch, rendering, permission refresh or hotkey activity. Explicit Test/Retry is the network trigger.
4. Every completion carries `(requestID, configRevision, authRevision)`. Only a matching active completion can set connected/failed. Superseding/canceling is best effort at the transport boundary; identity checks remain the correctness guard. A stale failure cannot overwrite a newer success, and a stale success cannot bless newly edited credentials. SD-003 sets a finite 15-second timeout per HTTP/token request, with timeout returning an actionable failed state rather than permanent Testing.
5. Refresh and explicit Test re-read effective saved config and an opaque ADC file-context fingerprint for Gemini (path/existence/content revision; no credential contents in logs). An observed change invalidates the receipt and active identity; the next Test uses a fresh/invalidated token cache so an old ADC token cannot validate new credentials. A connection check is point-in-time; no promise to detect an unobserved remote revocation/network outage immediately.
6. New validation failures are typed: invalid local config/unsupported probe URL, ADC missing/unreadable/unsupported/refresh error, transport/timeout, non-HTTP response, HTTP rejection with status and sanitized provider code, malformed success payload. Failed/untested is never Connected. Existing dictation `TranscriptionError` behavior remains available separately.

**Concrete production provider probes (SD-002; non-generating validation, not transcription acceptance):**

- OpenAI: derive a models metadata URL from the configured transcription API base. For an endpoint ending in `/audio/transcriptions`, replace that suffix with `/models/<percent-encoded selected model>`; retain its scheme/host/port/base prefix. Default becomes `GET https://api.openai.com/v1/models/gpt-4o-mini-transcribe`, with `Authorization: Bearer <configured key>`. Accept only HTTP 2xx with a decoded nonempty `id` matching the requested model. No default-host fallback for a custom endpoint. A custom endpoint whose base cannot be derived reports **Test unavailable for this endpoint** rather than probing a different service. Its dictation support is unchanged.
- Gemini on Vertex: obtain ADC access token through the existing in-process OAuth/token cache mechanism; then `POST https://aiplatform.googleapis.com/v1/projects/<project>/locations/<location>/publishers/google/models/<model>:countTokens`, Bearer token, JSON `{"contents":[{"role":"user","parts":[{"text":"Echo connection check."}]}]}`. Accept only HTTP 2xx with a decoded positive integer `totalTokens`. A token alone is not Connected: project/location/model-scoped HTTP success is required. No gcloud subprocess, generation, microphone data or company project fallback.
- Validate URL components/path segments at the boundary; no force-unwrapped URL built from arbitrary text, whitespace-only identifiers, embedded path traversal/query injection or empty auth token. Preserve valid custom OpenAI API bases; an invalid/unsupported probe is a transparent local failure, not a transcriber rewrite.
- The UI qualifies Connected with **API checked** and tested time/help: this proves the specified provider check, not billing availability for transcription, model audio capability, TCC grants or actual cursor insertion. Probe errors describe what failed without exposing keys, access/refresh tokens, ADC JSON or response bodies containing credentials.
- Live probes are implemented and wired, but never executed by automated verification. HTTP request construction/parsing and ADC/token boundaries are exercised offline (T-002/003/009). Provider request validity is not represented as a live-service PASS without separately authorized evidence.

### 2.5 Readiness and diagnostics — SD-004

Derive setup completion from structured facts, not human-readable runtime strings. `SetupReadiness.blockers` has at most one item per actionable capability:

1. engine: no matching current Connected receipt (including invalid, dirty, failed or testing);
2. microphone: not granted;
3. keyboard output: AX not trusted **or** PostEvent denied (one row/step, explain both individually);
4. input monitoring: ListenEvent denied;
5. hotkey availability: no active monitor after its start effect has settled (guidance in Keyboard access; do not call a poll backend an event-driven backend).

`remainingSteps = blockers.count`; singular/plural and all-ready banner derive from that value. A pending monitor start displays checking, not a transient ready claim. Zero blockers is `isSetupComplete` for the login default; recording/transcribing busy state is separate. Each blocker has an actionable row or explicit diagnostic/guidance, so the counter cannot conceal a missing capability.

This **setup checklist** is deliberately distinct from the existing runtime fallback eligibility: valid saved selected-provider configuration + microphone grant can start monitoring, even without a completed Test/AX/ListenEvent checklist. INT-009 adds truthful setup feedback, not a new ban on existing poll/clipboard fallback dictation. UI says setup is incomplete while separately explaining any available fallback; no false all-granted badge. Zero blockers yields non-actionable **Ready — hold right Option to dictate; release to transcribe and insert** guidance (wording is an SD-004 example); otherwise show the remaining-step guidance rather than claiming ready. There is no Start dictating button in either state, and no guidance target/action that records or closes the window (R-015). Runtime failure/empty result/clipboard-only status is retained as an outcome in the setup page/diagnostics, not immediately hidden by a generic Ready label.

**Advanced diagnostics** is an inline disclosure in the existing setup page, not a third page. It contains existing refresh, diagnostics, explicit output-test controls and detailed backend/PostEvent/counter/log information. Opening disclosure alone performs no microphone, network or output test. Real output tests remain deliberate production user actions only, excluded from automated tests.

### 2.6 Recording feedback, ordering and cleanup — SD-005/007

`DictationUpdate` is a structured Sendable value, independent of status strings: `(controllerGeneration, sessionID, sequence, phase, elapsedSeconds, normalizedLevel?, engineLabel, outcome?)`. Phase and pinned engine label are published after a successful recorder start; no fake Listening state on start failure. A recording snapshot shows the recording indicator, elapsed timer, live metered blue–teal bars, pinned provider/model chip and **Release right Option to transcribe** hint.

- Enable `AVAudioRecorder.isMeteringEnabled`; call `updateMeters` and read average power on the actor. SD-005 uses 20 Hz sampling, a bounded 40-sample history and a pure clamped dB→0...1 conversion (silence/invalid samples become zero). Timer text uses nonnegative elapsed duration; no wall-clock reversal or random decorative waveform. The elapsed clock/meter scheduler is injectable and test-driven without sleep.
- AppKit updates occur only on MainActor. UI receives scalars/immutable values, never an `AVAudioRecorder`, mutable actor state or unchecked cross-actor UI reference. Avoid adding unchecked Sendable just to silence Swift 6 diagnostics.
- The HUD appears **only while actual recording succeeds** and hides when recording stops, including transition to transcribing. No separate transcription/ready HUD or main-window recording content. Transcription progress/outcome can update text in the unchanged setup page.
- Release stops metering and recorder before the transcribe await. Failed start, short hold, missing audio, transcription success/failure/empty result, shutdown and permission-loss stop all retire recording feedback appropriately. Temp files created by the session are cleaned once no consumer needs them; no stale URLs reused by a later recording. An already-in-flight request may complete after cancellation, but its retired result has no output/UI effects and its file cleanup still runs.
- Configuration/provider changes while busy are saved/invalidate the connection immediately, but the active session retains its engine/config and completes with that snapshot. Rebuilding monitoring is deferred until idle; the old controller is then explicitly retired. Permission loss or explicit Quit instead invokes shutdown/cancel, closes feedback and suppresses later output. Window close is **not** cancellation.
- MainActor accepts only the current generation/session and increasing sequence. Within an active controller, key down/up are delivered in observed order; busy key-down remains a rejected/busy event, never replayed as a new recording after transcription finishes. Release-before-start, duplicate release, repeated down and old-generation callbacks cannot restart a timer, create a second session, move the paste target or regress from transcribing to recording. Use the existing actor/callback seams with small ordering guards; no event-bus/framework replacement is implied.

### 2.7 Login and lifecycle boundary — SD-006/008

Use the existing regular AppKit app and retained delegate/controller. Close red X/Cmd-W closes only the window; monitoring/controller/store remain alive. Dock reopen uses `applicationShouldHandleReopen` to reveal the retained main window without duplicating it, settings or monitors. Normal/manual and login launch both show the setup main page; only deliberate launch/reopen may activate it. Recording/status callbacks never call activation/show-main-window APIs. Explicit Quit still terminates after cleanup.

Production login adapter reports `enabled`, `disabled/notRegistered`, `requiresApproval`, `unavailable(reason)`, or `failed(operation, reason, lastObservedStatus)`. Query status on startup/refresh/operation completion. SD-008 uses `SMAppService.mainApp` on the supported macOS 13+ installed app. A bare SwiftPM executable reports **Available from an installed Echo app**, without registering a build-path executable or claiming success. No test falls back to a real OS service.

The legacy installer already writes a LaunchAgent at `~/Library/LaunchAgents/com.echo.app.plist` ([install_app.sh](<scripts/install_app.sh#L124-L148>)). The adapter detects and adopts that exact Echo-owned legacy mechanism rather than enabling a second mechanism alongside it. Ownership is established by label plus expected `/usr/bin/open` arguments and a verified Echo bundle target, not filename alone. For an adopted legacy entry, explicit user enable/disable operates on that owned entry; generated plist and command construction are pure/testable, actual writes/launchctl are behind the injected adapter. A conflicting/unrecognized file produces actionable unavailable/conflict status and is not overwritten/deleted. No broad LaunchAgent migration, removal of unrelated entries, or new fallback for a malformed bundle.

One-time default processing: missing preference + first settled zero-blocker setup → persist requested on → query/adopt/register only if needed. Duplicate refreshes, Test completion/render repeats and later readiness changes do not re-register. Thereafter OS status refresh is read-only; an OS-side disable or approval requirement is shown, not automatically countermanded on every launch. Explicit toggle or Retry is the next operation trigger. Toggle operations are serialized/coalesced to the latest desired revision; stale query/register responses cannot override a newer Off. After an in-flight operation finishes, reconcile the latest request and report observed status (T-007).

Show the actual observed state alongside any pending/requested state: **On**, **Off**, **Needs approval**, **Unavailable**, or **Couldn't enable/disable — <reason>**. Only verified enabled is a green enabled state. A failed unregister can leave the system On even though saved preference is Off; the row explains that discrepancy and offers Retry. A failure/approval state is not another setup step and never silently rolls the preference back to default-on. No automatic opening of System Settings on app startup; a user-requested guidance action can open the appropriate login-item settings.

## 3. Traceability summary and normative requirements

Only the following R-* statements are normative product requirements. Their detailed engineering realization is identified separately by SD-*. Current user execution/safety constraints in §1/§12 also limit every role; they do not become invented .hai human records.

| ID | Normative requirement | Human authority | Realization / verification |
|---|---|---|---|
| R-001 | Echo shall present a state-driven main page, not a settings-only page; exactly setup and recording are the two view types. | INT-009, DEC-029/030 | F-001/003; UC-001/004; T-001/006/009 |
| R-002 | The main window shall retain the setup page after completion; no third idle/ready/history view shall be added. | DEC-036 | F-001/004; T-001/006 |
| R-003 | Setup and recording shall follow the committed approved visual direction; recording shall use the HUD, not the main-window variant. | DEC-032/035/042 | §4 visual rubric; T-006; MV-001/002 |
| R-004 | Setup shall expose Test with a Connected state backed by a real validation call for each selected provider, not the existence of credentials/configuration. | DEC-037 | F-002; UC-002/003; T-002/003/009 |
| R-005 | Recording feedback shall be a non-activating floating HUD so dictation does not steal focus or change the paste target. | DEC-030/035 | F-003/004; T-004/005/006/009; MV-002 |
| R-006 | Closing the main window shall leave Echo and its dictation hotkey running. | DEC-038 | F-005; T-008/009; MV-003 |
| R-007 | Echo shall support starting at login; a login launch shall show its main window. | DEC-039/040 | F-006; T-007/008/009; MV-005 |
| R-008 | Launch at login shall default on once setup completes and be switchable in setup. | DEC-041 | F-006/007; UC-006/007; T-007/009 |
| R-009 | Both user-selected transcription providers shall remain interchangeable behind the current transcribe boundary, with explicit persisted selection and in-process ADC refresh for Gemini. | INT-001, DEC-001/002/003/004 | Preservation: T-003/004/010 |
| R-010 | Credential configuration shall remain possible in-window, with pasteable fixed-width OpenAI key input, Gemini fields/default model, selected-provider visibility, first-run seeding and existing prefill precedence. | INT-003, DEC-010/011/012/013/014/015/017 | F-001/002; T-001/006/010; MV-001 |
| R-011 | Saving one provider shall not clobber the other provider's stored values. | DEC-016 | T-001/010; SD-006 extends no-clobber behavior to login preference |
| R-012 | Microphone, Accessibility and Input Monitoring shall remain requestable in-window; Accessibility recovery shall retain the appropriate settings-pane and relaunch guidance. | INT-004, DEC-018/019 | F-008; T-001/006/010; MV-004 |
| R-013 | Neither redesigned view shall expose Speak with Echo UI. | INT-010, DEC-034 | T-006/009; MV-001/002; packaging gate deferred |
| R-014 | The repository's setup/orientation and user/agent documentation shall describe the changed main-page behavior consistently while preserving permission troubleshooting. | INT-005, DEC-020/021/022 | T-011; §12 M3 |
| R-015 | The rendered Start dictating button shall be replaced with a non-actionable ready/hotkey hint; the setup window stays open, and dictation retains the hold-right-Option trigger. The hint shall neither start recording nor close the window on click. | INT-009, DEC-043 | F-009; UC-010; T-006/009/012; MV-001 |

Coverage disposition:

- INT-009 DEC-029/030/032/035..041 → R-001..008. DEC-031 is already satisfied by the committed generated renders; no new generation is authorized/needed. DEC-042 preserves those references through R-003. DEC-043 → R-015. H33–H40 read directly, including H36's no-third-view and HUD selections, H38's login defaults, and H40's exact selection **Show a ready/hotkey hint instead**.
- DEC-001..004, 010..019 → R-009..012 preservation, not feature expansion. DEC-020..022 → R-014 local documentation alignment.
- DEC-005..009 and session_workflow INS records do not trigger release, install or delivery actions inside this single-intent contract. DEC-023..028 remain the other intent's contract. INT-010/DEC-033 full gating awaits its own run; DEC-034 is the specific UI constraint here.
- DEC-043 resolves the draft-1 CTA escalation. It supersedes the render's button interaction, not its overall grouped visual direction. ASM-007 was removed by the checkpoint; it is not an active dependency. No product choice remains open for INT-009.

## 4. Architecture and component boundaries

### 4.1 Existing happy path and minimal patch surface

Observed baseline, not a claim that the new feature exists:

- [AppDelegate.swift](<Sources/superwhisper/AppDelegate.swift#L14-L90>) constructs the window, wires closures, seeds/prefills config and refreshes environment. It currently terminates on window close ([lines 92–94](<Sources/superwhisper/AppDelegate.swift#L92-L94>)), has no Dock-reopen handler and no application-owned login manager.
- [AppStore.swift](<Sources/superwhisper/AppStore.swift>) reduces events into permission/monitor/diagnostic effects. [AppState.swift](<Sources/superwhisper/AppState.swift>) has readiness inputs, but UI currently consumes strings and the dictation phase lives in its actor.
- [DictationController.swift](<Sources/superwhisper/DictationController.swift#L153-L310>) already isolates recording, transcription, clock/file/output through `DictationDependencies`; use that seam. Its live recorder lacks metering; dropping the delegate's controller reference currently does not explicitly retire in-flight work.
- [Transcriber.swift](<Sources/superwhisper/Transcriber.swift>), [GeminiTranscriber.swift](<Sources/superwhisper/GeminiTranscriber.swift>) and [VertexAuth.swift](<Sources/superwhisper/VertexAuth.swift>) supply existing provider/config/auth implementations and injectable HTTP/token patterns. No current Test/Connected implementation exists.
- [EchoWindowController.swift](<Sources/superwhisper/UI/EchoWindowController.swift>) is the flat main window with save/permission/diagnostic/Services controls. Preserve its responder-chain/UndoManager behavior and [EchoMainMenu.swift](<Sources/superwhisper/UI/EchoMainMenu.swift>) Edit/Quit bindings.
- [SpeechHudController.swift](<Sources/superwhisper/UI/SpeechHudController.swift#L108-L177>) supplies an AppKit floating-panel example, not a reusable recording backend. Its panel can become key ([lines 242–253](<Sources/superwhisper/UI/SpeechHudController.swift#L242-L253>)); do not copy that behavior into the recording HUD.

Smallest intended patch:

1. Extend existing AppState/reducer with structured setup/connection/login/dictation projection and pure helpers. Keep effects in the app delegate; introduce only small HTTP/probe and login OS adapters where a genuine boundary is missing.
2. Add a focused provider-validation file and a focused login adapter file if separation improves testing; keep per-provider request-building near the existing providers. No generalized networking/service registry or reducer framework.
3. Extend DictationDependencies/controller/recorder locally for typed feedback, meter sampling and explicit shutdown/retirement.
4. Recompose EchoWindowController into grouped setup cards; add one focused recording HUD controller. Delegate routes typed callbacks to store/renderers. Do not refactor the speech feature or hotkey detection/debounce algorithm.
5. Add behavior/boundary/integration tests under the existing test target and align existing docs only after implementation. Existing package has no third-party Swift dependencies.

### 4.2 Visual reference rubric

Actual image files were opened with `read_image`, not inferred from filenames/prompts:

- [Setup reference](<docs/ui-drafts/01-setup-view.png>): centered Echo/hotkey heading; amber remaining-steps banner; rounded grouped AI engine card with explicit OpenAI/Gemini choice, provider fields/Test/Connected; Microphone card; Keyboard access rows with status pills/Grant; relaunch guidance; bottom Advanced diagnostics link. **DEC-043 replaces the rendered button with non-actionable ready/hotkey guidance; do not retain a disabled/enabled Start dictating control.** Add login switch in this setup surface using the same hierarchy, not a new page. Native spacing/type/colors are practical approximations, not a pixel-perfect screenshot requirement or a dependency on macOS Tahoe-only APIs. Status uses text as well as color. Long keys cannot widen the window; fields/help remain reachable at the supported minimum window size through sizing/scrolling.
- [HUD reference](<docs/ui-drafts/02-recording-hud.png>): compact frosted rounded panel near screen bottom, red Listening indicator, elapsed time, live blue–teal waveform, engine/model chip and release hint. SD-007 places an approximately 430×140 pt panel at bottom center inside the selected screen's visible frame, clamped on smaller screens. It has no focus-taking buttons, editable fields or new controls.
- [In-window comparison](<docs/ui-drafts/02b-recording-window.png>) is not selected: H36/DEC-035 chooses HUD, and ACT-003 labels the extra variant agent-added. Its Stop/Cancel/Esc interactions are not requirements.
- [Prompts](<docs/ui-drafts/prompts.md#L7-L9>) mention three states and a possible in-window variant; those text prompts are historical artifact context, not authority to add a third view or override DEC-035/036. State phases are not extra views.

## 5. User/system flows

- **F-001 — Launch/setup (R-001/002/007/010/012).** Load/seed configuration using existing order → populate drafts → query permissions, monitor and login status through adapters → start legacy-eligible monitoring if needed → derive checklist/banner → show setup page on launch, including login launch. Connection starts untested. No live Test or login default before settled setup completion.
- **F-002 — Edit/save/Test (R-004/009..011).** Select provider → persist choice without clobber → show its fields. Edit invalidates current test; Save validates/normalizes/persists and reconfigures the next idle dictation session. Test snapshots saved config and request identity → real provider validator → store accepts matching result → Connected/API checked or actionable failure. Late completions are ignored. No output, recording or hidden autosave.
- **F-003 — Hold-to-record (R-005/009).** Existing right-Option monitor yields ordered down → actor starts recorder → successful structured recording update → MainActor shows nonactivating HUD → actor meter samples update bounded bars/timer. Provider/model labels are pinned to that recording. Main window remains setup or remains closed; external target retains focus.
- **F-004 — Release/complete (R-002/005/009).** Up stops recorder/meter/HUD → existing short-hold/missing-file handling or transcribing phase → await pinned provider → existing trimmed transcript/output or failure path → cleanup → idle projection and pending controller reconfiguration. No activation/third page. Terminal failure/fallback outcome remains inspectable after idle.
- **F-005 — Close/reopen/Quit (R-006).** Close red X/Cmd-W → only main window closes; no stop effects. Dictation may show/hide HUD while closed. Dock reopen → same setup window using current state, no duplicate monitor. Explicit Quit → retire actor/probes/meter/HUD, stop monitors and terminate; no late output.
- **F-006 — First completed setup/login default (R-007/008).** Current Connected + all capability checks settled → if preference absent, save true once → reconcile owned legacy/current OS mechanism → report actual enabled/approval/failure. Repeated ready events are no-ops. Next genuine login launch shows main page; no view switch or headless-only launch policy.
- **F-007 — User login override/failure (R-008).** Toggle Off at any time → persist false and reconcile actual state → show Off only when observed, or transparent disable failure. Later completion of setup does not re-enable. Rapid On→Off serializes to latest request. Retry is explicit, not a render loop.
- **F-008 — Permission/diagnostic recovery (R-012).** Row Grant action → existing permission request/pane guidance → refresh read-only snapshot → display granted/needs-action and relaunch guidance when cached TCC does not change. Advanced disclosure reveals refresh/diagnostics/output tools without running them. No automatic TCC changes, recording diagnostic or output during rendering/tests.
- **F-009 — Ready/hotkey guidance (R-015).** Setup blockers clear → replace remaining-step guidance with a ready/right-Option instruction in the same setup page. No Start dictating control, guidance action or automatic window close/capture. Clicking the guidance has no recording/closing/output effect; existing right-Option down/up events alone drive F-003/004. A later blocker removes the all-ready claim, not the setup page.

## 6. Interface sketch

Non-normative names; concrete compatibility boundaries for the minimal implementation:

```swift
// Private identities are opaque; do not embed/log credentials.
struct ConnectionRequest: Sendable {
    let id: UUID
    let configRevision: UInt64
    let authRevision: UInt64
    let config: AppConfig
}
struct ConnectionReceipt: Equatable, Sendable {
    let provider: TranscriptionProvider
    let model: String
    let testedAt: Date
}
// Error cases cover §2.4, including HTTP status/provider code without secrets.
// HTTP and token seams return Result; tests never use default live dependencies.
typealias ProbeHTTP = @Sendable (URLRequest) async -> Result<HTTPReply, ConnectionFailure>
typealias ProbeToken = @Sendable () async -> Result<String, ConnectionFailure>
func validateConnection(
    _ request: ConnectionRequest,
    http: ProbeHTTP,
    token: ProbeToken
) async -> Result<ConnectionReceipt, ConnectionFailure>

struct DictationUpdate: Sendable {
    let controllerGeneration: UUID
    let sessionID: UUID
    let sequence: UInt64
    let phase: DictationPhase
    let elapsedSeconds: TimeInterval
    let normalizedLevel: Float?
    let engineLabel: String
    // Optional typed terminal outcome; not used to infer phase.
}
// Existing Dependencies gains a recorder-level sample seam/clock scheduler.
// Existing transcribe(URL) -> Result<String, TranscriptionError> stays intact.
// DictationController additionally exposes shutdown/retire, with late-result guards.

@MainActor
protocol LoginItemManaging {
    func status() async -> LoginObservation
    func setEnabled(_ enabled: Bool) async -> LoginOperationResult
}
// Values identify installed-app/legacy backend and last observed state/reason.
// Setup login preference persistence is a separate injected config operation.

// Representative event/effect additions; retain existing event paths.
// events: setupDraftEdited, providerSettingsSaved, connectionTestRequested,
// connectionTestCompleted(identity, result), dictationUpdated,
// loginPreferenceRequested, loginOperationCompleted(identity, result), loginStatusRefreshed
// effects: validateConnection(request), persistLoginPreference, reconcileLoginItem

@MainActor
// EchoWindowController.render(SetupPresentation) changes existing controls in place.
// RecordingHudController.render(RecordingPresentation?) shows/updates/hides.
// nil => hidden; panel canBecomeKey/main == false; no NSApp.activate/makeKey call.
```

New live HTTP adapters use URLSession's completion/result boundary to produce typed failures without new catch blocks. Synchronous throwing OS operations can be captured with typed `Result` and inspected, preserving the error reason; async ADC behavior can expose a small typed-result entry point while keeping existing throwing callers compatible. Factor/reuse existing refresh/parse/cache logic, not a second independent auth system. No added `catch` / `try-catch` blocks in production **or tests**; pre-existing blocks are not permission to add more. No force-crash or swallowed-success shortcuts to make failures disappear. An incompatibility with this policy is routed before implementation, not silently waived.

## 7. Assumptions and agent decision log

### 7.1 Soft assumptions

| ID / source | Dependency and consequence if false |
|---|---|
| ASM-003 (state) | A new user may lack all credentials. Empty setup remains usable for entry/guidance; Test cannot be green from prefill alone. |
| RES-004/005 (research, not authority) | TCC can be process-cached and signature-sensitive. Offline tests check mapping/effects, not real grants; MV-004 retains explicit residual check. |
| RES-011/013 (research) | Existing state/store/actor seams suffice. Source inspection supports local extensions; if extra adapter seams are needed, keep local and expose their I/O rather than a broad refactor. |
| Local soft environment assumption | Installed bundle/OS policy permits SMAppService or an owned legacy agent. If not, report unavailable/needs-approval/failure; never pretend launch-at-login works or register the SwiftPM executable. Human login verification remains residual. |

ASM-001/002/004/005/008 concern Speak and are not dependencies of INT-009. The still-open Speak short-selection question is intentionally untouched. Historical ASM-007 is resolved by H40/DEC-043 and absent from current state; do not recreate it or treat ready guidance as an agent-selected product preference.

### 7.2 Reversible engineering decisions (agent-owned)

| ID | Choice, rationale and affected IDs |
|---|---|
| SD-001 | Separate drafts from saved effective config; explicit Save then Test. Smallest adaptation of current save UI; eliminates a green badge for unsaved settings. Affects R-004/010/011, F-002, UC-002/003. |
| SD-002 | Non-generating OpenAI model metadata / Vertex countTokens probes with explicit validation scope. Genuine provider calls without microphone/transcript side effects; not claims of successful transcription. Local request format can be revised if implementation evidence shows an API incompatibility. Affects R-004/009, T-002/003. |
| SD-003 | UUID + revision-bound test receipts, transient Connected, explicit retry, finite request timeout, stale-result rejection and ADC-context cache invalidation. No stored credentials-as-proof or background network loop. Affects R-004, UC-003. |
| SD-004 | Five deduplicated setup capabilities and separate legacy runtime eligibility; inline advanced diagnostics; concise text for the human-selected ready hint. Counts/labels are derived, fallback remains available, no third page. The choice of a hint over a button is DEC-043, not this SD. Affects R-001/002/004/012/015, F-001/008/009. |
| SD-005 | Structured typed actor feedback, 20 Hz recorder metering, 40-sample bound and injected clock/scheduler. No status parsing/random waveform/recorder sharing. Affects R-005/009, T-004/005. |
| SD-006 | Optional login preference in the existing JSON, true default applied once after current complete setup; explicit choice overrides; save before OS effect. Reuses local atomic persistence and avoids readiness-loop registration. Affects R-008/011, T-001/007. |
| SD-007 | A read-only, non-key/non-main recording NSPanel at bottom center, hidden at stop/transcribing. Uses the selected HUD direction without copying speech panel's key acquisition or in-window controls. Affects R-002/003/005. |
| SD-008 | Installed-app SMAppService with adoption of a verified existing Echo legacy agent; bare developer binaries report unsupported. Keep desired/observed states distinct; serialize operation identities; no broad migration or duplicate registration. Affects R-007/008, T-007/008. |
| SD-009 | Pin busy dictation configuration and defer ordinary reconfiguration; explicit retire/shutdown handles permission loss/Quit and late completions. Prevents abandoned recorder/timer/orphan output with minimal actor changes. Affects R-005/006/009, UC-008. |
| SD-010 | Offline dependency-injected integration and AppKit structure/layout tests, with explicit residual OS UX evidence. No app install/actual TCC/login/text-output operation as a test requirement. Affects all T-*, MV-* and §12. |

These are implementation choices, not human preferences. A cheap local change can revise an SD with evidence while preserving IDs/traces. Changing DEC-043's non-actionable guidance, adding a third view, gating Speak releases or weakening human constraints cannot be relabeled an SD. Avoid a generic adapter framework: typed closures/small protocols at existing real side-effect boundaries are sufficient.

## 8. Escalations

### ESC-001 — Ready CTA preference (resolved)

H40 records the exact answer to `int009-ready-cta`: **Show a ready/hotkey hint instead**. The checkpointed DEC-043 replaces the button with non-actionable guidance, keeps the setup window open and retains hold-right-Option dictation. R-015/F-009/UC-010/T-012 implement this answer; no follow-up CTA question is pending.

**Unresolved human escalations: none identified.** This is a writer disposition, not an independent reviewer verdict. Real OS/provider execution remains unverified until separately authorized, but offline implementation gates plus an honest residual checklist support branch acceptance. A future incompatibility that changes human-facing behavior or requires live/OS mutation goes through the lead and escalation router; it is not silently solved as an SD. Speak short selections and release gating remain explicitly outside this intent.

## 9. Use cases

| ID | Scenario / steps | Expected observable result | Coverage |
|---|---|---|---|
| UC-001 | Launch with no config/credentials and all permissions missing; choose either provider; paste/edit fields; save | Setup remains the main page; accurate row/count/guidance; no green connection; selected fields only, usable fixed-width key entry; no automatic probe/default login yet | R-001/002/010/012; F-001/002; T-001/006/010 |
| UC-002 | Saved OpenAI config → Test success; saved Gemini config/ADC → Test success | Real production validators wired; offline tests prove respective request/auth/decode paths; Connected/API checked only for matching receipt. No recording/output/generation | R-004/009; F-002; T-002/003/009 |
| UC-003 | Test pending → edit/provider change/save → newer Test completes → old success/failure arrives; repeat taps, malformed/401/403/429/timeout/token failure | Old responses ignored; no fanout; failed states actionable and never green; no leaked secrets. Restart/observed config/ADC change resets validation | R-004; F-002; T-002/003 |
| UC-004 | External target focused; hold right Option; feed changing meter/time; release; complete fake transcript | Recording HUD only while recording; elapsed/bars/engine truthful; no activate/key-main call; output closure sees trimmed transcript once; setup window not replaced | R-002/003/005/009; F-003/004; T-004/005/006/009; MV-002 |
| UC-005 | Close window, dictate, then click Dock; explicitly Quit | App/monitor continues while closed; HUD can show independently; Dock reveals same setup window/current state; Quit cleans tasks and terminates | R-006; F-005; T-008/009; MV-003 |
| UC-006 | First current completed setup with preference absent; repeat refresh; next login launch | One persisted default-on request and at most one necessary registration; no repeat from render; login launch displays main page | R-007/008; F-006; T-007/008/009; MV-005 |
| UC-007 | Explicit Off before ready; later ready; rapid On→Off; enable failure/approval/unavailable; unregister failure or legacy conflict | User override preserved; latest request wins; actual OS state/failure shown; no second backend or unsafe legacy overwrite; no false On/Off | R-008; F-007; T-007/009; MV-005 |
| UC-008 | Recorder fails, short hold, missing audio, double down/up; save provider during active session; revoke eligibility/shutdown while transcription waits | No fake/hung HUD; bounded sampler canceled; active engine pinned on ordinary save; shutdown retires result/output; owned temp files removed; busy protection/fallback semantics preserved | R-005/009; F-003/004; T-004/005/009/010 |
| UC-009 | AX true but PostEvent false; ListenEvent false/poll fallback; press permission buttons; refresh after mocked result | No false fully granted/ready state; distinct PostEvent/relaunch and ListenEvent guidance; existing fallback not banned; effects correctly routed without real TCC in tests | R-012; F-008; T-001/006/010; MV-004 |
| UC-010 | All setup checks complete; inspect/click ready guidance; introduce a blocker again | Same setup window stays open; ready/right-Option text replaces button; clicking text has no capture/close/output callback. A blocker removes the ready claim. Only hold/release right Option starts/stops dictation | R-015; F-009/003/004; T-006/009/012 |
| UC-011 | Inspect both surfaces and expand diagnostics | No Speak/Services settings affordance; no speech callback from those controls; existing non-Speak diagnostics reachable without a third page | R-002/013; F-008; T-006/009; MV-001/002 |

## 10. Automated test plan

All new tests are offline and deterministic, with injected dependencies at the true side-effect boundaries. Testing a mocked final boolean alone is insufficient for Test/Connected. Test IDs describe behavioral coverage; use the named XCTest suites below (local helper/type names remain non-normative) so milestone commands are directly runnable. Each filtered command needs at least one discovered/executed test and zero failures; exit 0 with zero tests is not PASS. These verification choices are SD-010, not invented human requirements.

| ID / suggested suite | Required assertions | R / F / UC mapping |
|---|---|---|
| T-001 `MainPageStateTests` + existing config/store suites | Readiness table for every blocker combination, no duplicate AX/PostEvent step, pending/failed monitor, singular/plural/zero banner, dirty/missing config and separate fallback eligibility. Optional login-key backward decode/no-clobber across all save variants, failed save. Default/empty/prefill normalization. | R-001/002/004/008/010..012; F-001/002/006/008; UC-001/006/009 |
| T-002 `ProviderConnectionTests` | Production OpenAI request builder/parser via fake HTTP: derived standard/custom base, model escaping, auth/method, 2xx receipt, mismatched/missing id, non-HTTP, malformed JSON, 401/403/429/5xx, transport/timeout, unsupported URL, missing key. Capture proves no microphone/output or second provider request. Store sequenced tests for draft/provider/revision changes, same-values revert, out-of-order success/failure, repeat tap, explicit retry, launch reset. | R-004; F-002; UC-002/003 |
| T-003 `ProviderConnectionTests` + `VertexAuthTests` | Production Vertex countTokens builder/parser via fake HTTP+token: exact project/location/model path/host, static text-only body, Bearer token, no audio/generation, positive totalTokens; local invalid identifiers, missing/empty token, ADC error matrix, HTTP/API/malformed failures. Inject token refresh HTTP and temporary ADC to exercise actual in-process refresh without user's ADC/network. Changed ADC/effective config invalidates receipt. | R-004/009; F-002; UC-002/003 |
| T-004 `DictationFeedbackTests` + existing controller tests | Phase/session/generation/sequence transitions and elapsed/engine snapshots with fake recorder/clock/transcriber/output. No feedback on failed start; ordered down/up, short/missing/empty/API failure, clipboard-only outcome and reentry preserved. Ordinary busy save pins engine and delays reconfiguration; shutdown during suspended transcription suppresses output and late UI. | R-002/005/009; F-003/004; UC-004/008 |
| T-005 `RecordingMeterTests` | Actual sample-normalization/history helpers and actor sampling lifecycle with injected tick source: silence/extremes/NaN/elapsed bounds, exactly one sampler, bounded history, no reads after stop/short/failure/shutdown, no retired generation resurrection. No AVAudioRecorder/microphone/time sleeps in these tests. | R-003/005; F-003/004; UC-004/008 |
| T-006 `MainPageViewTests` | Instantiate actual setup controller and recording panel on MainActor (no application run/activate or show over user's apps). Stable identifiers/accessibility labels find cards/actions and provider fields; fixed key width and layout bounds; render each state, no main-window content swap/third page, diagnostics disclosure no effects, no Speak or Services-setting affordance/callback. Ready instruction is non-actionable (T-012). Recording panel style includes nonactivating/floating and `canBecomeKey == false`, `canBecomeMain == false`; live values render pinned chip/timer/waveform/hint; hide on nonrecording. Test callbacks from real controls, not duplicate static declarations only. | R-001..005/010/012/013/015; F-001..004/008/009; UC-001/004/009/010/011 |
| T-007 `LaunchAtLoginTests` | Pure policy + actual adapter logic with fake SM/status/process/filesystem: nil→ready persists true once; persistence failure prevents register; explicit false before/after ready suppresses default; one outstanding operation/latest request; repeated refresh read-only; OS disable/approval observed; enable/disable errors show actual status/reason. Bundle path checks, pure owned legacy detection/plist/commands, no duplicate backend, foreign file untouched, bare executable unavailable. | R-007/008/011; F-006/007; UC-006/007 |
| T-008 `WindowLifecycleTests` | Actual delegate lifecycle callbacks with injected window/monitor/controller/login boundaries: close returns nontermination/no stop, reopen reuses window/no new monitor, launch/login path shows main page, Quit stops/retire/hide. Recording callbacks do not activate/show main window. | R-005..008; F-001/005/006; UC-005/006 |
| T-009 `MainPageIntegrationTests` | Reviewer-owned offline driver traverses real reducer→effect handler→provider validator→render consumer with fixture HTTP/token and fake permission/monitor/login/recorder/output. Both provider Test paths reach actual request builders, receipts and visible labels. Then ready hint/no action→one default login intent, close→record/meter/release→fake output, save/reconfigure/late completions, reopen and shutdown. Capture side-effect ledger proves no escaped live operation and validates final rendering, not reducer-only simulation. | R-001..013/015; F-001..009; UC-001..011 |
| T-010 existing suites | Full baseline regression suite retained: AppBehavior/AppStore, config, permission guidance, dictation behavior/controller, Multipart/OpenAI/Gemini/VertexAuth, shell seed, TextPaster, Edit menu and speech. Update obsolete status-string expectations only when structured-equivalent coverage is stronger; no deletion/skipping/weakened assertions to pass. | R-009..012 preservation; F-001/004/008; UC-001/008/009 |
| T-011 documentation/source-scope audit | README/setup/agent descriptions match actual new controls/paths, login limitations and fallback; permission runbook retained; committed references intact; no replacement of other intent's spec, no INT-010 packaging changes or new catch blocks. | R-003/014; scope/policy gates |
| T-012 `MainPageViewTests.testReadyHintIsNonActionable` | Render blocked→ready→blocked on the actual setup controller. Assert ready/hotkey label, absence of a Start dictating NSControl and of target/action/gesture callback on the hint; interact with its region through the offline UI harness and assert zero recorder/window-close/output effects. Window remains open, content remains setup; injected right-Option events still drive recording/release independently. | R-015; F-009/003/004; UC-010 |

**Safety of implementation verification:** [TextPasterTests.swift](<Tests/EchoTests/TextPasterTests.swift#L9-L18>) currently writes the real clipboard even with `canPostEvents: false`; [Logging.swift](<Sources/superwhisper/Logging.swift#L4-L8>) defaults to a real home log. Before new milestone/full-suite gates, narrowly inject/isolate this clipboard test's sink and route test logging to a worktree-local temporary sink. Preserve its clipboard-only behavior assertions; do not turn this into an output/logger redesign. Synthetic URLs passed only to fake remove closures are not actual disk artifacts; real fixtures use unique worktree-local test directories with owned cleanup, never the user's config/ADC/profiles/logs. New integration drivers inject config/profile/ADC/permission/recorder/output/login/log boundaries and fail on an unexpected live dependency. No silent default-to-live fallback in the test harness.

Production network/auth/login implementations are not replaced by unconditional success fakes. Fake boundaries drive the real implementation code and failure decoding. Builders/reviewers record test names/counts, exit status, environment and exact snapshot/hash separately; this draft reports no implementation test PASS.

## 11. Manual verification checklist — residual OS/UX evidence

These checks distinguish adapter/presentation guarantees from real OS behavior. Offline gates do not prove TCC, global focus, physical recording, login after restart or service-side model availability. Record each as **PASS with evidence**, **FAIL with evidence**, or **NOT RUN (reason/permission needed)**. A known reproduced regression blocks acceptance; an unavailable human/OS check is disclosed residual risk, not fabricated PASS and not an endless mandatory manual-PASS loop.

- **MV-001 / UC-001/010/011:** Compare the offline injected AppKit setup surface with the committed setup image: cards/banner/field visibility/status text/diagnostics; paste a synthetic long key without expansion; inspect keyboard navigation/minimum-size layout, login switch and no Speak/Services-settings affordance. Ready state retains setup, shows right-Option guidance, and has no actionable Start dictating control; clicking guidance neither records nor closes. An actual production UI run needs separate authorization if it could trigger default login/OS effects. Do not install/re-sign as an automatic prerequisite.
- **MV-002 / UC-004/008:** Residual human on-device check, **NOT RUN by this specification task**: after separate authorization, focus a harmless target, hold right Option and observe HUD/no activation/caret change, real mic level/elapsed/engine; release hides HUD while transcribing. Include multiple displays/Spaces and main window closed/open where feasible. Do not press/release in the normal production app merely to inspect the HUD: release invokes real transcription/output. A separately authorized mic/focus run can inject offline transcribe/output; external provider calls and real text insertion still need their own approval. An offline injected preview demonstrates layout/ordering only, not real mic/global-focus/output proof.
- **MV-003 / UC-005:** Close red X/Cmd-W; confirm Echo remains in Dock/process list and hotkey still available; Dock click reopens same main page; explicit Quit terminates. Physical hotkey capture is a residual system check, not proven by delegate unit tests.
- **MV-004 / UC-009:** Human can observe permission request/pane/relaunch guidance in their environment. Never reset/grant/revoke TCC automatically. Without human consent, test only fake mappings and record OS prompt/relaunch behavior NOT RUN. Read-only existing logs are evidence of those observations only, not new grants.
- **MV-005 / UC-006/007:** With separate human authorization, installed app's actual login-item registration/approval, switch Off persistence and next real login showing main page can be checked. No automated login registration, launchctl mutation, logout/restart or install is a gate. Bare-package unavailable state is independently testable offline; it is not a real login success claim.
- **MV-006 / UC-002/003:** Actual Test against each real provider is opt-in only after separate live-call authorization. Record effective non-secret provider/model/base and response classification, not keys/tokens. Absence of a live run is disclosed; fake transport success proves code/dataflow, not external credentials or endpoint availability.

Do not use file byte count alone as proof of usable microphone audio. Do not cite structural panel tests as proof that every target app/Space kept focus. New TCC/login/paid/live external work or a product conflict goes back through the orchestrator/escalation boundary.

## 12. Milestones and done gates

Backend → consumer → integration order avoids UI scaffolding that invents backend success. Every milestone is reviewed against actual implementation in the same worktree. All commands below use explicit cwd supplied by the runner; no installation/packaging/live APIs. Writer authority stops at this draft.

### M0 — Authority/spec readiness (independent review pending)

- Verify unchanged workspace identity and source inputs; validate actual state including H40/DEC-043. ESC-001 is resolved in this revision; obtain a fresh independent spec-reviewer PASS against this canonical file and actual state, recording exact hashes. This writer does not claim PASS.
- Preserve all stable R/F/UC/SD IDs. Lead owns checkpoint/review artifacts and any later commit/push; writer does not self-review or alter .hai.

Exact prerequisite commands (cwd execution root unless otherwise stated):

```bash
python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
npm --prefix /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/.hai run validate-state -- /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/.hai/state.yaml
```

### M1 — Backend/state contracts and offline safety

Implement saved/draft/receipt/readiness/config behavior, real provider probe requests/auth, login preference/OS adapter policy and structured dictation feedback/meter/retirement. Establish injected test sinks before full-suite use; retain transcribe/config/Edit-menu compatibility. No new catch blocks.

Objective gate: compile; T-001..005, T-007 and relevant existing suites pass with fake HTTP/token/clock/recorder/login/output and temporary files. Error/revision/cancellation paths asserted, not just happy-path mocks. Reviewer confirms production factories resolve to real implementations, test factories to fakes. Targeted commands once the named suites exist:

```bash
swift build
swift test --list-tests
swift test --filter 'EchoTests.MainPageStateTests'
swift test --filter 'EchoTests.ProviderConnectionTests'
swift test --filter 'EchoTests.DictationFeedbackTests'
swift test --filter 'EchoTests.RecordingMeterTests'
swift test --filter 'EchoTests.LaunchAtLoginTests'
swift test --filter 'EchoTests.AppConfigTests'
swift test --filter 'EchoTests.VertexAuthTests'
swift test --filter 'EchoTests.DictationControllerBehaviorTests'
```

### M2 — Actual UI/lifecycle consumers

Wire real event/effect paths into the grouped setup page, Test/Connected, permission/diagnostics controls, login row and DEC-043 ready/hotkey guidance; add recording panel consumer, lifecycle close/reopen/Quit and MainActor rendering. No Speak control, third page, Start dictating button or focus activation from recording callbacks.

Objective gate: T-006/008/012 pass against actual controls/controllers; M1 remains green; panel nonactivation/phase binding/visibility and layout constraints are programmatic assertions. Compare design hierarchy through the rubric, not a subjective mandatory pixel-perfect PASS.

```bash
swift build
swift test --filter 'EchoTests.MainPageViewTests'
swift test --filter 'EchoTests.MainPageViewTests/testReadyHintIsNonActionable'
swift test --filter 'EchoTests.WindowLifecycleTests'
```

### M3 — Reviewer-owned offline integration, regressions and handoff

Independent build reviewer writes/runs T-009 through actual production composition seams with injected side effects, not builder's duplicate reducer simulator. Exercise both providers and ready/default/close/HUD/release/output-spy/reopen/error/race sequences. The reviewer can add scoped integration-test evidence, but no real OS/login/output/live calls are implied.

Objective gate: T-009/010/011/012; full suite passes without real external/network/TCC/login/mic/pasteboard/event output. Preserve all reference images and the other intent's spec. Update [README.md](<README.md>), [SETUP.md](<docs/SETUP.md>), [AGENTS.md](<AGENTS.md>) and [devlogs.md](<devlogs.md>) narrowly when implementation is accepted (lead/build roles, not this writer). Document default-on timing, Off override, window-close/Dock behavior, validation scope, legacy/bare-package limitations and residual live checks; do not announce completed INT-010 gating or a released artifact.

```bash
swift test --filter 'EchoTests.MainPageIntegrationTests'
swift build
swift test
swift build -c release
```

Final acceptance evidence includes:

1. Fresh spec-reviewer PASS against DEC-043-aligned draft 2 (or its reviewed successor); exact active workspace/session/state/spec identity and hashes.
2. Backend and consumer review PASS plus objective offline integration/regression/build exit statuses for the exact implementation snapshot; tracked diff and in-scope untracked content included.
3. T-001..012 trace matrix populated with concrete discovered/executed test names, nonzero counts and results; no disabled tests, newly added catch blocks, escaped side effects or scope creep. A nonzero command exit is investigated, not explained away by stale test counts in docs.
4. Residual MV-001..006 ledger honestly records human/OS checks not performed and why. **Offline implementation acceptance with disclosed residual checks** is distinct from **real OS/live acceptance**; neither implies the other. No unverified mandatory manual PASS is fabricated or used to block an otherwise objective offline milestone indefinitely. Known observed failures remain blockers.
5. No unresolved human escalation, independent final reviewer PASS, no auto-install/TCC/login mutation, no live external/paid call or real text output executed by tests, and no release/publication outside branch scope. Orchestrator controls all authorized artifact/checkpoint/commit/push actions.
