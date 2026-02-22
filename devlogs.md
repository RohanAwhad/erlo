## 2026-02-21

### Phase: Swift MVP bootstrap

- Initialized Swift executable package for `superwhisper`.
- Implemented global `left control` hold detection via event tap.
- Implemented press-to-record and release-to-stop flow with `AVAudioRecorder`.
- Added OpenAI multipart transcription request (`/v1/audio/transcriptions`).
- Added direct paste-to-cursor behavior using pasteboard + simulated `Cmd+V`.
- Added first-run permission prompting for microphone and accessibility.
- Added README with run/permission instructions.

### Phase: Menu bar app + install flow

- Switched hotkey from `left control` to `right option` (hold-to-record, release-to-transcribe).
- Converted runtime to a menu bar app lifecycle (`NSApplication` + app delegate).
- Added app menu with quick actions (open privacy settings, quit).
- Added config fallback file support at `~/Library/Application Support/SuperWhisper/config.json`.
- Added installer script `scripts/install_app.sh` to create `~/Applications/SuperWhisper.app`.
- Added optional login auto-start wiring via `./scripts/install_app.sh --launch-at-login`.

### Phase: Rename app identity

- Renamed app-facing name from `SuperWhisper` to `Echo`.
- Updated app support config directory to `~/Library/Application Support/Echo/config.json`.
- Updated installer-generated app bundle name to `~/Applications/Echo.app`.

### Phase: Discoverability improvements

- Added startup notification (`Echo is running`) after monitor initialization.
- Updated menu bar item icon to a visible waveform/mic symbol with text fallback.
- Kept a strongly retained app delegate instance to stabilize menu bar lifecycle.

### Phase: Window UI + in-app API key entry

- Replaced menu bar-first UX with a regular app window UI.
- Added secure API key input and save flow directly in app (`NSSecureTextField`).
- Added explicit UI actions to request microphone/accessibility and refresh status.
- Updated runtime status text to show ready/error/permission state in-window.
- Switched package executable identity to `Echo` and updated installer build path.
- Added ad-hoc codesign in installer to keep stable bundle identity for TCC.

### Phase: Diagnostics + hotkey reliability

- Added in-app `Run Diagnostics` button with pass/fail checks for config, monitor startup, and audio capture.
- Added diagnostics logging to `~/logs/echo_diagnostics.log`.
- Added hotkey event counters (`down/up`) to permission status text for live validation.
- Added runtime status updates on key-down/key-up (`recording` -> `transcribing` -> `ready`).
- Expanded option-key detection to accept both right-option and left-option keycodes.

### Phase: Background hotkey improvements

- Added polling-based key-state backend (`CGEventSource.keyState`) in addition to event tap/monitors.
- Added backend visibility in UI permission line and diagnostics output.
- Added clearer status transitions with capture byte count during transcription.
- Updated accessibility label behavior to show fallback-active state when hotkey events are observed.

### Phase: Active-window text insertion

- Added direct Unicode text injection to the active cursor target (works better in terminal and background app focus).
- Kept previous clipboard + `Cmd+V` approach as a fallback path.
- Added logging of frontmost app and insertion method for debugging paste behavior.

### Phase: Poll release debounce

- Added polling release debounce (4 consecutive `up` polls) before firing `onKeyUp`.
- Kept immediate `onKeyUp` for event-driven backends (`CGEventTap` / `NSEvent flagsChanged`).
- This reduces false short recordings caused by transient poll-state flapping while key is still held.

### Phase: Output-path diagnostics

- Added `Run Output Test` UI action to isolate cursor insertion without needing transcription.
- Added explicit post-event/listen-event access indicators in diagnostics and runtime permission line.
- Added output-path logging for AX/post/listen access and frontmost app during text insertion.

### Phase: Right-option stability refinement

- Switched hotkey registration to right-option key only for key-down activation.
- Changed release behavior to require poll-confirmed stable-up before firing `onKeyUp`.
- Event-source `keyUp` signals are now treated as release candidates, with final release confirmed by poll to avoid false quick-release while key remains held.
