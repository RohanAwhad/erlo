# superwhisper (Swift MVP)

Minimal macOS hold-to-talk transcription tool in Swift:

- Hold `right option` to record audio.
- Release `right option` to send audio to OpenAI transcription API.
- Transcribed text is pasted at the current cursor using `Cmd+V` simulation.

## Requirements

- macOS
- Xcode command line tools / Swift 6+

## Install as app (Spotlight + optional auto-start)

```bash
export OPENAI_API_KEY="<your_key>"
./scripts/install_app.sh
```

Enable launch at login:

```bash
export OPENAI_API_KEY="<your_key>"
./scripts/install_app.sh --launch-at-login
```

This installs `~/Applications/SuperWhisper.app`.

Config file path used by the app:

`~/Library/Application Support/SuperWhisper/config.json`

## Run

```bash
export OPENAI_API_KEY="<your_key>"
swift run
```

Optional env vars:

```bash
export OPENAI_TRANSCRIPTION_MODEL="gpt-4o-mini-transcribe"
export OPENAI_TRANSCRIPTION_ENDPOINT="https://api.openai.com/v1/audio/transcriptions"
```

## Permissions

On first run, macOS should prompt for:

- Microphone access
- Accessibility/Input Monitoring (for global hotkey + auto-paste)

If the hotkey does not trigger, enable permissions manually in:

- System Settings > Privacy & Security > Microphone
- System Settings > Privacy & Security > Accessibility
- System Settings > Privacy & Security > Input Monitoring
