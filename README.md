# Echo (Swift MVP)

Minimal macOS hold-to-talk transcription tool in Swift:

- Hold `right option` to record audio.
- Release `right option` to send audio to OpenAI transcription API.
- Transcribed text is inserted at the active cursor (Unicode key events, with `Cmd+V` fallback).
- API key is entered in the app UI (`NSSecureTextField`) and saved locally.
- Diagnostics button runs environment checks and writes logs to `~/logs/echo_diagnostics.log`.

## Requirements

- macOS
- Xcode command line tools / Swift 6+

## Install as app (Spotlight + optional auto-start)

```bash
./scripts/install_app.sh
```

Enable launch at login:

```bash
./scripts/install_app.sh --launch-at-login
```

This installs `~/Applications/Echo.app`.

Config file path used by the app:

`~/Library/Application Support/Echo/config.json`

## Run

```bash
swift run
```

## Permissions

Use app buttons to request/check:

- Microphone access
- Accessibility/Input Monitoring (for global hotkey + auto-paste)
- Diagnostics report (`Run Diagnostics`) for monitor/audio checks
- Output-path probe (`Run Output Test`) for cursor insertion checks

If the hotkey does not trigger, enable permissions manually in:

- System Settings > Privacy & Security > Microphone
- System Settings > Privacy & Security > Accessibility
- System Settings > Privacy & Security > Input Monitoring

Rebuilding or reinstalling the app can invalidate the granted permissions
(ad-hoc signing ties them to the binary), which shows up as dictation copying to
the clipboard instead of typing at the cursor. See
[docs/troubleshooting-permissions.md](docs/troubleshooting-permissions.md) for the
recovery procedure.
