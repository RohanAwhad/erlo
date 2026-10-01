# Echo — Setup & Orientation Guide

> **For AI coding agents and new contributors.** Read this first, then start work.
> It explains what Echo is, how the repo is laid out, how to build/install it on
> macOS, and how to set up each transcription provider (OpenAI and Gemini on
> Vertex AI) including credentials.
>
> Companion docs (read as needed):
> - `AGENTS.md` — coding conventions, build/test commands, repo policy.
> - `devlogs.md` — chronological project history and rationale.
> - `docs/troubleshooting-permissions.md` — macOS TCC permission recovery.
> - `docs/RESEARCH_superwhisper_echo.md` — deep architecture report.
> - `.hai/` — HAI Project IR (run `hai tui` or `hai status` to see intent vs. implemented).

---

## 1. What Echo is

Echo is a macOS **hold-to-talk dictation** utility written in Swift (SwiftPM
executable named `Echo`, in the directory `superwhisper/`):

1. Hold the **right Option** key → the microphone records.
2. Release → the audio is transcribed by the selected provider.
3. The transcript is inserted at the cursor in whatever app is focused
   (synthetic Unicode keystrokes, with `Cmd+V` and clipboard-only fallbacks).

Two transcription providers, chosen from a dropdown in the app window:

- **OpenAI** — uses an API key you paste into the UI.
- **Gemini (Vertex AI)** — uses your Google Application Default Credentials
  (ADC); no API key is stored in Echo.

Zero third-party SwiftPM dependencies; everything (HTTP, multipart, OAuth
refresh, hotkey capture, text injection) is hand-rolled on Foundation/AppKit.

---

## 2. Repository map

```
Sources/superwhisper/
  AppDelegate.swift          lifecycle, effect runner, diagnostics, @main
  AppState.swift             root state, pure behavior helpers, PermissionGuidance
  AppStore.swift             reducer: AppEvent -> [AppEffect] (mini-TCA)
  DictationController.swift   record->transcribe->output actor; AudioRecorder; TextPaster
  HotkeyMonitor.swift        event tap + global monitor + poll, debounced release
  Transcriber.swift          AppConfig/PersistedConfig, OpenAITranscriber, TranscriberFactory
  GeminiTranscriber.swift    VertexGeminiTranscriber (Vertex generateContent)
  VertexAuth.swift           VertexTokenProvider (ADC OAuth token minting + cache)
  Logging.swift              EchoLogger -> ~/logs/echo_diagnostics.log
  UI/EchoWindowController.swift   window, API key field, provider dropdown, buttons
  UI/EchoMainMenu.swift      app + Edit menu (so Cmd+V works)
Tests/EchoTests/             71 tests (behavior, config, auth, transcribers)
scripts/install_app.sh       builds + signs + installs ~/Applications/Echo.app
```

**Key architectural seam:** `DictationController` consumes a provider-agnostic
closure `(URL) async -> Result<String, TranscriptionError>`.
`TranscriberFactory.makeTranscribe(config:)` picks OpenAI or Gemini by
`config.provider`. To add a third provider, implement that signature and add a
case to the factory — nothing else in the pipeline changes.

---

## 3. Prerequisites

- macOS 13+ (developed/tested on macOS 26).
- Swift 6.2+ (`swift --version`). Install via Xcode or the Swift toolchain.
- For the Gemini provider: the **Google Cloud SDK** (`gcloud`) — used once to
  create ADC credentials. It is **not** needed at runtime (Echo refreshes the
  token itself).
- Optional but recommended: an **Apple Development** code-signing identity (see
  §5) so macOS permissions survive rebuilds.

---

## 4. Build, run, test

```bash
swift build                 # debug build
swift build -c release      # release build
swift test                  # run all tests (expect: all passing)
swift run                   # run from the package (dev)
```

`swift run` launches an unsigned/ad-hoc binary; for real use install the app
bundle (next section) so it has a stable TCC identity.

---

## 5. Install as a macOS app

```bash
./scripts/install_app.sh                   # build + sign + install ~/Applications/Echo.app
./scripts/install_app.sh --launch-at-login # also start at login
```

What the script does:

1. `swift build -c release`.
2. Assembles `~/Applications/Echo.app` (bundle id `com.echo.app`).
3. **Signs it.** It auto-detects an `Apple Development` identity via
   `security find-identity -v -p codesigning`. Override with
   `ECHO_SIGNING_IDENTITY="<identity name>"`. If no identity exists it falls back
   to ad-hoc signing with a warning.

### Why signing matters (important)

macOS TCC (privacy permissions) identifies the app differently per signature:

| Signature | TCC keys on | Permissions survive a rebuild? |
|---|---|---|
| Ad-hoc (`--sign -`) | binary **cdhash** | ❌ new hash every build → re-grant every time |
| **Certificate** | bundle id + certificate | ✅ yes |

With a certificate, `install_app.sh` can be re-run after code changes and your
Microphone/Accessibility/etc. grants persist. Verify which mode is active:

```bash
codesign -dv ~/Applications/Echo.app 2>&1 | grep -E "Signature|TeamIdentifier"
codesign -dr - ~/Applications/Echo.app 2>&1 | tail -1   # names the cert, or shows cdhash
```

If you don't have a certificate, get a free one by signing into Xcode with an
Apple ID (Xcode ▸ Settings ▸ Accounts ▸ Manage Certificates ▸ + ▸ Apple
Development), then re-run the installer.

### Install from a prebuilt release (friends)

Maintainers produce the artifact with `scripts/package_release.sh`, which writes
`dist/Echo-<version>.dmg` (signed, **not notarized** — see below). To install:

1. Download the DMG from the repo's **Releases** page (the repo is private, so
   you must be a collaborator).
2. Open the DMG, drag **Echo** into **Applications**.
3. macOS quarantines downloaded, un-notarized apps. Clear the flag once:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Echo.app
   ```
   Or: try to open the app, then **System Settings ▸ Privacy & Security ▸ Open
   Anyway**.
4. Launch Echo and continue at §6 (permissions). Credentials: §7–§9.

On first launch with no `config.json`, Echo seeds one from your shell profiles
(§10.1), so if you already `export OPENAI_API_KEY` / `GOOGLE_CLOUD_PROJECT` in
`~/.zshrc` you can start dictating with no manual configuration.

To build the release artifact locally:

```bash
./scripts/package_release.sh                 # -> dist/Echo-0.1.0.dmg (+ sha256)
ECHO_VERSION=0.2.0 ./scripts/package_release.sh
```

---

## 6. Grant macOS permissions (one time per identity)

Echo needs up to four TCC permissions. Launch the app, then use its buttons:

| Button / pane | Permission | Needed for |
|---|---|---|
| **Request Microphone** | Microphone | recording audio (required) |
| **Request Accessibility** | Accessibility + Post Events | typing the transcript at the cursor (required) |
| (System Settings ▸ Input Monitoring) | Input Monitoring | faster hotkey release (optional) |

Steps:

1. Click **Request Microphone** → Allow.
2. Click **Request Accessibility** → it opens the right System Settings pane and
   tells you what's missing. Enable **Echo** under **Accessibility** (and
   optionally **Input Monitoring**).
3. **Quit and relaunch Echo.** This step is easy to miss: `CGPreflight*Access()`
   is cached per process at launch, so Post Events reads `false` until you
   restart.
4. Click **Run Diagnostics** and confirm:
   ```
   INFO microphone status=authorized
   INFO accessibility trusted=true
   INFO post-event access=true
   ```

If the Request Accessibility button seems to do nothing, or permissions look
stuck after a signing change, follow `docs/troubleshooting-permissions.md`
(the `tccutil reset` + relaunch recipe).

---

## 7. Choose a provider

In the app window, pick **Transcription provider: OpenAI** or **Gemini
(Vertex)**. The choice is saved to `config.json` and persists. Switching
rebuilds the pipeline immediately.

The window shows only the selected provider's fields: the OpenAI API key box
(and **Save API Key**) for OpenAI; the Vertex project / location / model fields
(and **Save Gemini Settings**) for Gemini. Fields are prefilled from the
persisted config, falling back to your shell profiles (§10.1), then defaults.

---

## 8. Provider A — OpenAI

1. Obtain an API key from <https://platform.openai.com/api-keys>.
2. Ensure the key's project has access to a transcription model (e.g.
   `gpt-4o-mini-transcribe`, `whisper-1`). Some projects return 403
   `model_not_found` for these — that's an account/project access issue, not an
   Echo bug. (This limitation is exactly why the Gemini provider exists.)
3. Paste the key in the UI and click **Save API Key**.
4. Ensure the provider dropdown is set to **OpenAI**.

Config keys used: `openai_api_key`, `openai_transcription_model` (default
`gpt-4o-mini-transcribe`), `openai_transcription_endpoint` (default
`https://api.openai.com/v1/audio/transcriptions`).

Billing note: a `429 insufficient_quota` means the OpenAI account is out of
credits. Echo surfaces this as `Status: transcription failed - <reason>` and
logs the full body to `~/logs/echo_diagnostics.log`.

---

## 9. Provider B — Gemini on Vertex AI

Echo authenticates to Vertex using your **Application Default Credentials**. No
API key is stored. At runtime Echo reads the ADC file and refreshes the OAuth
token itself (no `gcloud` subprocess), so startup is fast and works under the
GUI app's minimal PATH.

### 9.1 Install the Google Cloud SDK (once)

<https://cloud.google.com/sdk/docs/install> — or `brew install --cask
google-cloud-sdk`. Confirm:

```bash
gcloud --version
```

### 9.2 Create Application Default Credentials (once)

```bash
gcloud auth application-default login
```

This opens a browser, then writes:

```
~/.config/gcloud/application_default_credentials.json
```

**Echo requires an `authorized_user` ADC file** (the kind produced by the
command above). Service-account ADC files are **not** currently supported — the
app rejects them with `gemini auth: unsupported ADC type ...`. The file must
contain `client_id`, `client_secret`, and `refresh_token`.

### 9.3 Point ADC at a project with Vertex AI (once)

You need a GCP project that has the Vertex AI API enabled and where your user
has permission to call it:

```bash
# Set the quota/billing project used for Vertex calls:
gcloud auth application-default set-quota-project YOUR_PROJECT_ID

# Enable the Vertex AI API on that project (if not already):
gcloud services enable aiplatform.googleapis.com --project YOUR_PROJECT_ID

# Ensure your user can invoke Vertex (ask an admin if you lack permission):
gcloud projects add-iam-policy-binding YOUR_PROJECT_ID \
  --member="user:YOUR_EMAIL" --role="roles/aiplatform.user"
```

> Company note: there is **no** baked-in default project (a hardcoded one would
> send other users' audio to the developer's company project). On first launch
> Echo seeds `gemini_project` from `GOOGLE_CLOUD_PROJECT` /
> `GCLOUD_PROJECT` / `CLOUDSDK_CORE_PROJECT` in your shell profiles (§10.1);
> otherwise set `gemini_project` in `config.json` (§10).

### 9.4 Configure Echo for Gemini

Either pick **Gemini (Vertex)** in the dropdown (writes `transcription_provider`
for you), or edit `config.json` (§10). Relevant keys:

| Key | Default | Notes |
|---|---|---|
| `gemini_project` | *(none — required)* | your GCP project id; seeded from `GOOGLE_CLOUD_PROJECT` etc. (§10.1) or set here |
| `gemini_location` | `global` | Gemini 3.x serves **only** on `global`; 2.5 also on `us-central1` |
| `gemini_model` | `gemini-3.5-flash` | default; good latency/quality balance for dictation |

Model/latency notes (measured): `gemini-2.5-flash` ≈ 1.3s, `gemini-3.5-flash` ≈
1.8s (the default), `gemini-3.8-flash` ≈ 4.7s. For interactive dictation prefer
a flash model. The request always sets `thinkingConfig.thinkingBudget = 0`
(mandatory — 3.x latency explodes otherwise).

### 9.5 Verify your Vertex access from the shell (optional sanity check)

```bash
# ADC token should mint without error:
gcloud auth application-default print-access-token >/dev/null && echo "ADC OK"

# A minimal generateContent call (host is aiplatform.googleapis.com for all locations):
TOKEN=$(gcloud auth application-default print-access-token)
curl -s -X POST \
  "https://aiplatform.googleapis.com/v1/projects/YOUR_PROJECT_ID/locations/global/publishers/google/models/gemini-2.5-flash:generateContent" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"contents":[{"role":"user","parts":[{"text":"Reply with: ok"}]}],"generationConfig":{"thinkingConfig":{"thinkingBudget":0}}}'
```

HTTP 200 with a text part means Echo's Gemini path will work. Common errors:
`PERMISSION_DENIED` (missing IAM role / API not enabled), `RESOURCE_EXHAUSTED`
(quota), 404 (wrong location — use `global` for 3.x). Note: the
`{location}-aiplatform.googleapis.com` host 404s for `global`; always use plain
`aiplatform.googleapis.com`.

### 9.6 If Gemini auth fails later

ADC access tokens auto-refresh, but the underlying ADC login can expire after
long idle periods. If Echo shows `Status: Gemini (Vertex) transcription failed -
gemini auth: ...`, run `gcloud auth application-default login` again.

---

## 10. `config.json` reference

Path: `~/Library/Application Support/Echo/config.json` (plaintext JSON).

| Key | Applies to | Default |
|---|---|---|
| `transcription_provider` | both | `openai` (`openai` \| `gemini`) |
| `openai_api_key` | OpenAI | — |
| `openai_transcription_model` | OpenAI | `gpt-4o-mini-transcribe` |
| `openai_transcription_endpoint` | OpenAI | `https://api.openai.com/v1/audio/transcriptions` |
| `gemini_project` | Gemini | *(none — required)* |
| `gemini_location` | Gemini | `global` |
| `gemini_model` | Gemini | `gemini-3.5-flash` |

Example (Gemini on your own project):

```json
{
  "transcription_provider": "gemini",
  "gemini_project": "my-gcp-project",
  "gemini_location": "global",
  "gemini_model": "gemini-3.5-flash"
}
```

Readiness: OpenAI needs a non-empty `openai_api_key`; Gemini needs a non-empty
`gemini_project`. Saving the API key is read-modify-write and never clobbers the
other keys.

### 10.1 First-run seeding (no `config.json` yet)

On launch, if `config.json` does **not** exist, Echo reads `~/.zshenv`,
`~/.zprofile`, and `~/.zshrc` (in that order; later assignments win) plus the
launch environment, and seeds `config.json` from the first name found:

| Config key | Env var (priority order) |
|---|---|
| `openai_api_key` | `OPENAI_API_KEY` |
| `gemini_project` | `GOOGLE_CLOUD_PROJECT`, `GCLOUD_PROJECT`, `CLOUDSDK_CORE_PROJECT` |
| `gemini_location` | `GOOGLE_VERTEX_LOCATION`, `VERTEX_LOCATION`, `GOOGLE_CLOUD_LOCATION` |

Provider: **gemini** when a project was found, otherwise openai. Nothing is
written (and the file stays absent) when neither an OpenAI key nor a project is
found. An existing `config.json` is never touched. The result is logged as
`env_seed ...` in `~/logs/echo_diagnostics.log`.

Only literal assignments are parsed (`export NAME=value` or `NAME=value`);
commented lines are skipped, matching quotes and trailing `# comments` are
stripped. Values produced by command substitution (`NAME=$(op read ...)`) are
not resolved — put those directly in `config.json` instead.

---

## 11. Verify end to end

1. Launch Echo; set the provider; grant permissions (§6).
2. Hold **right Option**, speak a sentence, release.
3. The transcript should appear at your cursor.
4. Tail the log to confirm:

```bash
tail -f ~/logs/echo_diagnostics.log
```

A healthy dictation looks like:

```
transcriber_provider=gemini
hotkey_down count=1
recording_file bytes=43993
Status: transcribing... (captured 43993 bytes)
text_output access ax=true post=true listen=true
text_output method=unicode
Status: transcription copied; output via unicode
```

If `method=clipboard_only` appears, Post Events is not granted — the text was
copied to the clipboard instead of typed; fix permissions (§6) and relaunch.

---

## 12. Troubleshooting quick reference

| Symptom | Likely cause | Fix |
|---|---|---|
| Can't paste the API key | (historical; fixed) missing Edit menu | ensure you're on a current build |
| Can't download the release | repo is private | ask for collaborator access |
| `Status: ...transcription failed - insufficient_quota` | OpenAI out of credits | add OpenAI billing, or switch to Gemini |
| `Status: Gemini (Vertex) transcription failed - PERMISSION_DENIED` | no Vertex IAM / API disabled | §9.3 |
| `gemini auth: ADC missing` | no ADC login | `gcloud auth application-default login` |
| `gemini auth: unsupported ADC type ...` | ADC is a service account | re-run ADC login as a user |
| Text copies but doesn't type (`method=clipboard_only`) | Post Events not granted | §6, then relaunch |
| Permissions lost after reinstall | ad-hoc signed build | sign with a certificate (§5) |
| Hotkey/typing broke after a rebuild | TCC identity changed | `docs/troubleshooting-permissions.md` |

---

## 13. Where state lives

- Config: `~/Library/Application Support/Echo/config.json`
- Diagnostics log: `~/logs/echo_diagnostics.log`
- ADC credentials: `~/.config/gcloud/application_default_credentials.json`
- Installed app: `~/Applications/Echo.app` (bundle id `com.echo.app`)
- Project intent/progress: `.hai/` (run `hai status` / `hai tui`)
