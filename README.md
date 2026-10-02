# Echo (Swift MVP)

> **New here (human or AI agent)?** Start with
> [docs/SETUP.md](docs/SETUP.md) — repo map, installing the macOS release,
> permissions, and credentials for both OpenAI and Gemini/Vertex.

Minimal macOS hold-to-talk transcription tool in Swift:

- Hold `right option` to record audio.
- Release `right option` to transcribe via the selected provider.
- Transcribed text is inserted at the active cursor (Unicode key events, with `Cmd+V` fallback).
- Two transcription providers, chosen from a dropdown in the app:
  - **OpenAI** — uses an API key entered in the UI (`NSSecureTextField`).
  - **Gemini (Vertex AI)** — uses your `gcloud` Application Default Credentials; no key needed.
- Diagnostics button runs environment checks and writes logs to `~/logs/echo_diagnostics.log`.
- **Speak with Echo**: select text in another app and choose `Services ▸ Speak with Echo`
  to hear an executive summary of that selection (audio only).

## Transcription providers

Pick the provider in the **Transcription provider** dropdown; the choice is saved to
`config.json` and persists across launches.

### OpenAI
Paste an OpenAI API key and click **Save API Key**.

### Gemini (Vertex AI)
Authenticates with your Google Application Default Credentials (ADC); no API key is
stored in Echo. The OAuth refresh runs in-process (no `gcloud` subprocess).

```bash
gcloud auth application-default login   # only if ADC is missing/expired
```

Config keys (all optional, with defaults):

| Key | Default | Notes |
|---|---|---|
| `transcription_provider` | `openai` | `openai` or `gemini` |
| `gemini_project` | *(none — required)* | GCP project with Vertex AI enabled; seeded from `GOOGLE_CLOUD_PROJECT` (etc.) on first launch |
| `gemini_location` | `global` | Gemini 3.x serves only on `global` |
| `gemini_model` | `gemini-3.5-flash` | default; low-latency default for dictation |

## Requirements

- macOS 13+ on Apple Silicon (release builds).
- Swift 6.2+ toolchain only if building from source
  ([docs/SETUP.md](docs/SETUP.md) §4).

## Speak with Echo (macOS Services)

Select text anywhere, then `Services ▸ Speak with Echo` (right-click the selection, or the
app menu). Echo speaks an executive summary of roughly one third of the selection through
the default output device.

- Needs the **Gemini/Vertex** path: a non-empty `gemini_project` plus Application Default
  Credentials (see above). It does not use the OpenAI key, and it adds no new macOS
  permission — the trigger is the Services item, not a hotkey.
- The floating panel offers **Pause/Resume**, **Back 10s**, **Forward 10s** and **Close**.
  It stays usable while another app is frontmost, and clicking it does not activate Echo.
- Audio only: no transcript, no summary text on screen, one fixed voice and no voice picker.
- Rejections — nothing selected, a selection over 100 000 characters, no `gemini_project`,
  or a run already in progress — are reported on Echo's status line and in
  `~/logs/echo_diagnostics.log`. There is no dialog: macOS console-logs the Services error
  string rather than alerting it.

## Install as app (Spotlight + optional auto-start)

```bash
./scripts/install_app.sh
```

Enable launch at login:

```bash
./scripts/install_app.sh --launch-at-login
```

This installs `~/Applications/Echo.app`.

### Prebuilt release (no toolchain needed)

Maintainers produce `dist/Echo-<version>.dmg` with `./scripts/package_release.sh`.
To install: download the DMG from the repo's Releases page (the repo is private,
so you must be a collaborator), drag **Echo** into Applications, then clear the
quarantine flag once (the build is signed but not notarized):

```bash
xattr -dr com.apple.quarantine /Applications/Echo.app
```

On first launch with no `config.json`, Echo seeds credentials from your shell
profiles (`~/.zshenv`, `~/.zprofile`, `~/.zshrc`): `OPENAI_API_KEY`,
`GOOGLE_CLOUD_PROJECT`/`GCLOUD_PROJECT`/`CLOUDSDK_CORE_PROJECT`,
`GOOGLE_VERTEX_LOCATION`/`VERTEX_LOCATION`/`GOOGLE_CLOUD_LOCATION`. See
[docs/SETUP.md](docs/SETUP.md) §5, §10.1.

Config file path used by the app:

`~/Library/Application Support/Echo/config.json`

## Run

```bash
swift run
```

## Permissions

Use app buttons to request/check:

- Microphone access (`Request Microphone`)
- Accessibility (`Request Accessibility`) — typing at the cursor
- Input Monitoring (`Request Input Monitoring`) — optional, smoother hotkey release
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
