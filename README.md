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
- **Speak with Echo** — select text in any app, right-click **Services ▸ Speak with
  Echo**, and Echo reads it back as a short spoken executive summary.
- Diagnostics button runs environment checks and writes logs to `~/logs/echo_diagnostics.log`.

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

## Speak with Echo (text-to-speech)

Select text in any app that offers macOS Services, then right-click
**Services ▸ Speak with Echo** (also under the app-menu Services submenu). Echo:

1. summarizes the selection with `gemini-3.5-flash` on Vertex — an **executive
   summary** (the gist, ~⅓ length), not a verbatim reading;
2. synthesizes that summary to speech with `gemini-3.8-flash-tts`;
3. plays it in a small floating panel that does not steal focus, with four
   controls — **back 10s / play-pause / forward 10s / close** (Esc also closes),
   mirrored onto the system media keys.

Notes:
- Speak always uses **Gemini on Vertex** regardless of the transcription provider,
  so it needs a `gemini_project` configured (same ADC credentials as dictation).
  Without one, the panel says so instead of failing silently.
- This release plays **audio only**; showing the summary text is deferred. One
  fixed default voice, no picker.
- The Services item is declared in the bundle `Info.plist`, so it appears only
  from an **installed `.app`** (`./scripts/install_app.sh` or the release DMG) —
  not from `swift run`, which has no `Info.plist`.
- If it still does not show in the Services menu, enable it under **System
  Settings ▸ Keyboard ▸ Keyboard Shortcuts ▸ Services ▸ Text**. The Echo window
  has an **Open Services Settings** button that jumps to the Keyboard pane.

## Requirements

- macOS 13+ on Apple Silicon (release builds).
- Swift 6.2+ toolchain only if building from source
  ([docs/SETUP.md](docs/SETUP.md) §4).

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
