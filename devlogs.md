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
