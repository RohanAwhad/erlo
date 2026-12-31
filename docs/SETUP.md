# Erlo — Setup & Orientation Guide

> **Installing Erlo?** Start at §5. **Working on the code?** This doc covers
> what Erlo is, the repo layout, and how to install it on macOS plus how to set
> up each transcription provider (OpenAI and Gemini on Vertex AI) including
> credentials.
>
> Companion docs (read as needed):
> - `AGENTS.md` — coding conventions, build/test commands, repo policy.
> - `devlogs.md` — chronological project history and rationale.
> - `docs/troubleshooting-permissions.md` — macOS TCC permission recovery.
> <!-- legacy-identifiers:start -->
> - `docs/RESEARCH_superwhisper_echo.md` — deep architecture report.
> <!-- legacy-identifiers:end -->
> - `.hai/` — HAI Project IR (run `hai tui` or `hai status` to see intent vs. implemented).

---

## 1. What Erlo is

Erlo is a macOS **hold-to-talk dictation** utility written in Swift (SwiftPM
executable named `Erlo`, in this repository):

1. Hold the **right Option** key → the microphone records.
2. Release → the audio is transcribed by the selected provider.
3. The transcript is inserted at the cursor in whatever app is focused
   (synthetic Unicode keystrokes; no clipboard write and no `Cmd+V` fallback).
   Every successful dictation is also saved automatically to the **History** tab.

The main window has two tabs: **Setup** (the default) and **History**. Setup is
grouped into AI engine, Microphone, Keyboard access and Launch at login. A separate
nonactivating HUD shows levels, elapsed time, the pinned engine/model and a release
hint only while recording. Release hides the HUD; the setup page retains
transcription/output outcomes. There is no Start button or third ready page:
readiness shows right-Option guidance.

The **History** tab lists saved transcripts newest-first with their full text and a
**Copy** button per tile; **Clear** removes the whole list (the file becomes an empty
version-1 document). Saving is always on and independent of setup completeness.
History persists in
`~/Library/Application Support/Erlo/transcription-history.json`, a versioned JSON
document capped at 1000 entries (oldest dropped FIFO). Dictation never writes the
clipboard: when cursor insertion is unavailable the transcript is still saved to
History, and the status says so. An unreadable history file is never overwritten; see
§12.2 for recovery.

Two transcription providers, chosen from the **AI engine** selector:

- **OpenAI** — uses an API key you paste into the UI.
- **Gemini (Vertex AI)** — uses your Google Application Default Credentials
  (ADC); no API key is stored in Erlo.

It also has **Speak with Erlo**: select text in any app, right-click
**Services ▸ Speak with Erlo**, and Erlo speaks a short executive summary of it
(`gemini-3.5-flash` summary → `gemini-3.8-flash-tts`), with a floating
back-10s / play-pause / forward-10s / close panel. It always uses Gemini on
Vertex, so a `gemini_project` must be configured; the Services item appears only
from an installed `.app` (not `swift run`). The redesigned setup page has no Speak
or Services-settings control. The existing Service/backend remains unchanged;
INT-010's release gate is separate work. See the [README](<../README.md#existing-speak-service-separate-feature>) for the walkthrough.

Zero third-party SwiftPM dependencies; everything (HTTP, multipart, OAuth
refresh, hotkey capture, text injection, speech playback) is hand-rolled on
Foundation/AppKit/AVFoundation/MediaPlayer.

---

## 2. Repository map

```
Sources/erlo/
  AppDelegate.swift          retained windows, native callbacks/lifecycle, Service registration, @main
  MainPageRuntime.swift      production effect runner; explicit config/auth/OS/audio/login I/O
  AppState.swift             root state, typed feedback, PermissionGuidance
  AppStore.swift             reducer: AppEvent -> [AppEffect]
  SetupState.swift           saved/draft receipts, setup readiness, ordered HUD projection
  ProviderConnection.swift   non-generating OpenAI/Vertex checks with typed results
  LaunchAtLogin.swift        desired/observed policy; native/verified legacy login adapters
  DictationController.swift   record->meter->transcribe->output actor; AudioRecorder; TextPaster
  TranscriptionHistory.swift  versioned history document, 1000-entry actor store, projection/status
  HotkeyMonitor.swift        event tap + global monitor + poll, debounced release
  Transcriber.swift          AppConfig/PersistedConfig, OpenAITranscriber, TranscriberFactory
  GeminiTranscriber.swift    VertexGeminiTranscriber (Vertex generateContent)
  VertexAuth.swift           VertexTokenProvider (ADC OAuth token minting + cache)
  SpeechService.swift        Speak-with-Erlo backend: summarize + synthesize + pipeline
  SpeechPlayback.swift       SpeechPlayer (AVAudioPlayer wrapper, ±10s seek)
  Logging.swift              ErloLogger -> ~/logs/erlo_diagnostics.log
  ShellEnvSeed.swift         first-run config seeding from shell profiles
  LegacyIdentity.swift       the single home for retained legacy identifiers
  LegacyDataMigration.swift  copy-forward transactional data migration + typed report
  LoginIdentityMigration.swift  app-side previous-name login-agent retirement
  UI/ErloWindowController.swift   persistent setup cards + Setup/History tab shell, state rendering
  UI/HistoryPageView.swift        History tab: newest-first tiles, per-tile Copy, Clear, unreadable banner
  UI/RecordingHudController.swift read-only nonactivating recording panel + waveform
  UI/ErloMainMenu.swift      app + Edit menu (so Cmd+V works)
  UI/SpeechHudController.swift    existing separate playback panel + media controls
Tests/ErloTests/             offline behavior/native-control/adapter tests; list with swift test list
scripts/install_app.sh       builds + signs + installs ~/Applications/Erlo.app
scripts/package_release.sh   builds the distributable DMG (dist/Erlo-<version>.dmg)
```

**Key architectural seam:** `DictationController` consumes a provider-agnostic
closure `(URL) async -> Result<String, TranscriptionError>`.
`TranscriberFactory.makeTranscribe(config:)` picks OpenAI or Gemini by
`config.provider`. To add a third provider, implement that signature and add a
case to the factory — nothing else in the pipeline changes.

---

## 3. Prerequisites

- macOS 13+ on Apple Silicon (developed/tested on macOS 26).
- For the Gemini provider: the **Google Cloud SDK** (`gcloud`) — used once to
  create ADC credentials. It is **not** needed at runtime (Erlo refreshes the
  token itself).
- Building from source additionally needs a Swift 6.2+ toolchain; see
  `AGENTS.md`.

---

## 4. Building from source (developers)

This guide installs the prebuilt release. For the repo toolchain — `swift build`
/ `swift test` / `swift run`, `scripts/install_app.sh`, signing and TCC notes —
see `AGENTS.md`.

---

## 5. Install Erlo

The prebuilt release is the supported install path. Maintainers produce the
artifact with `scripts/package_release.sh`, which writes
`dist/Erlo-<version>.dmg` containing an Apple Development-signed app (**not
notarized**). To install:

1. Download the DMG from the repo's **Releases** page (the repo is private, so
   you must be a collaborator).
2. Open the DMG, drag **Erlo** into **Applications**.
3. macOS quarantines downloaded, un-notarized apps. Clear the flag once:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Erlo.app
   ```
   Or: try to open the app, then **System Settings ▸ Privacy & Security ▸ Open
   Anyway**.
4. Launch Erlo and continue at §6 (permissions). Credentials: §7–§9.

On first launch with no `config.json`, Erlo seeds one from your shell profiles
(§10.1), so if you already `export OPENAI_API_KEY` / `GOOGLE_CLOUD_PROJECT` in
`~/.zshrc` you can start dictating with no manual configuration.

Maintainers: to build the artifact locally:

```bash
./scripts/package_release.sh                 # -> dist/Erlo-0.7.0.dmg (+ sha256)
ERLO_VERSION=0.7.0 ERLO_BUILD=10 ./scripts/package_release.sh
```

---

### 5.1 Launch at login and window lifecycle

- **Start Erlo at login** defaults on once setup is complete, only when the optional
  `launch_at_login` preference is absent. Choose Off at any time, including before
  setup completes; an explicit saved Off is not overwritten by refresh or relaunch.
- The checkbox represents the requested preference/default. The row separately
  reports actual macOS **On / Off / Needs approval / Unavailable**, pending work and
  errors. Saving the preference does not mean registration succeeded. Approve Erlo
  under **System Settings → General → Login Items**, then Retry if needed.
- Refresh observes the current OS status; it does not silently re-enable an item
  you disabled in System Settings. Toggle or Retry is an explicit reconciliation.
- Verified installed bundles use `SMAppService.mainApp`. A recognized existing Erlo
  launch agent from `--launch-at-login` is adopted rather than creating a duplicate.
  Conflicting/unrecognized agents are left untouched with an explanation. If both
  Erlo's own legacy agent and the native main-app item are registered (for example
  the legacy installer was run after the native default), the native mechanism wins:
  the next toggle unloads and removes Erlo's own verified legacy agent so the switch
  keeps working. Foreign launch agents are never touched. Bare SwiftPM executables
  cannot register themselves and show Unavailable.
- Normal and login launches both open the same setup page. Red X / Cmd-W closes
  only that window: dictation continues. The Dock icon reopens the retained window,
  including while the recording HUD is visible. **Quit Erlo** stops monitoring,
  retires recording/queued work and waits for owned audio cleanup before termination.

This describes the behavior shipped in the `v0.5.0` release. Automated
verification uses injected OS boundaries; actual next-login, focus, TCC and provider
access need separate manual checks (one live pass was done before the RC).

---

<!-- legacy-identifiers:start -->
### 5.2 Upgrade from Echo: migration, login agent and rollback

On first Erlo launch, when a new-path file is missing and the legacy source exists, the app copies
`~/Library/Application Support/Echo/{config.json,transcription-history.json,connection-receipt.json}` to
`~/Library/Application Support/Erlo/` byte-for-byte and then copies `~/logs/echo_diagnostics.log` best-effort to
`~/logs/erlo_diagnostics.log`. It never moves, merges or overwrites; an existing new-path file wins; the lock is
not copied; a fresh install creates no files. The three required copies are staged in same-directory temp files
and published only when every stage succeeds. A required-copy failure shows a local error naming the paths,
stops that launch before other new-path state is written, and retries the complete attempt on the next launch.
Config keys (including `launch_at_login` and `live_transcription_enabled`) and History's version-1 format are
unchanged; Google ADC at `~/.config/gcloud/application_default_credentials.json` is read unchanged.

The installer verifies and retargets a previous-name `~/Library/LaunchAgents/com.echo.app.plist` (label
`com.echo.app`) before moving a verified `~/Applications/Echo.app` to a timestamped `.legacy-<timestamp>` sibling.
It byte-copies the original plist to `~/Library/Application Support/Erlo/Legacy/` first, installs `Erlo.app`, then
writes the same path/label targeting `~/Applications/Erlo.app`; an enabled agent stays enabled, a disabled one
stays disabled, and foreign/unrecognized plists are never touched (the flag skips its write and prints the
conflict). Without the installer, the first Erlo launch retires a verified previous-name agent only while its
`Echo.app` target still verifies, then registers the normal Erlo login item when the retired state or migrated
preference is on. The retained bundle id `com.echo.app` and the same signing identity keep existing Microphone,
Accessibility/PostEvent and Input Monitoring grants; never run `tccutil reset` automatically.

To roll back: quit Erlo, restore the backed-up `Echo.app` (or reinstall the old release), restore the login-agent
backup if needed, and launch Echo. The legacy config, History, receipt and log are still at their legacy paths;
Erlo-only changes are not copied back.
<!-- legacy-identifiers:end -->

See [README.md](../README.md#retained-legacy-identifiers) for the retained legacy identifier table.

### 5.3 License, independence and the name-conflict record

Erlo is licensed under the MIT License ([LICENSE](../LICENSE)), copyright (c) 2026 Rohan Awhad. Erlo is an
independent project and is not affiliated with, endorsed by, or sponsored by Apple, OpenAI, Google, or any other
company. The preliminary name-conflict screen is recorded in
[docs/name-conflict-check.md](name-conflict-check.md) and is explicitly not legal clearance.


## 6. Grant macOS permissions (one time per identity)

Erlo reports four OS permission facts in three actionable rows. Use **Grant** next
to a missing capability; Erlo re-reads permissions when you return to it, and the
text explains denied/restricted states and when a reopen is still needed.

| Row / action | Permission | Needed for |
|---|---|---|
| **Microphone → Grant** | Microphone | recording audio |
| **Keyboard access / Accessibility → Grant** | Accessibility + PostEvent | automatic cursor insertion; counted as one setup step |
| **Keyboard access / Input Monitoring → Grant** | Input Monitoring | the required Input Monitoring setup step |

Input Monitoring is required to complete setup. **Grant** is the only place Erlo
asks for it: the button makes one macOS access request (for a never-asked identity
that is the **Keystroke Receiving** prompt) and never opens System Settings — the row
text states the exact remaining action instead. Automatic listing at launch is
deferred, so a fresh launch shows **Needs action** without a prompt.

Steps:

1. Click **Grant** beside Microphone → Allow. If already denied, enable Erlo in
   **Privacy & Security → Microphone**; macOS may not prompt again.
2. Click **Grant** beside Accessibility, then enable **Erlo** in its System Settings
   pane. Accessibility alone is insufficient when PostEvent still reads missing.
3. Click **Grant** beside Input Monitoring so macOS can ask for access, then follow
   the remaining action the row shows:
   - **No decision yet (unknown):** choose **Open System Settings** on the
     **Keystroke Receiving** prompt, or open
     **System Settings → Privacy & Security → Input Monitoring** and turn **Erlo**
     on if it is listed. If Erlo is not listed, click **+** and choose Erlo from the
     Applications folder (`~/Applications/Erlo.app` for a local build).
   - **Listed with the switch off (denied):** turn **Erlo** on in
     **System Settings → Privacy & Security → Input Monitoring**. If that does not
     take effect, toggle Erlo off and on, or remove Erlo with **−** and re-add
     `~/Applications/Erlo.app` with **+**.

   The polling fallback may still work, with slower release detection.
4. Return to Erlo after granting — it re-checks permissions on activation. If a row
   still reads **Needs action**, quit and reopen Erlo (PostEvent/Input Monitoring
   observations can occasionally remain stale in the current process).
5. Open **Advanced diagnostics** and use **Refresh Status**. **Run Diagnostics** is
   an explicit monitor/microphone probe; look for:
   ```
   INFO microphone status=granted
   INFO accessibility trusted=true
   INFO post-event access=true
   ```

The setup banner additionally requires saved provider settings (the live API Test is
advisory, not a setup step) and settled hotkey availability. It never calls a pending
monitor ready. Complete setup is deliberately
stricter than runtime eligibility: valid saved provider settings plus microphone
access can still let dictation run. Without keyboard access the transcript is saved
to History but not inserted at the cursor. A missing permission is
not shown as granted merely because dictation still runs.

Advanced also contains **Run Output Test** (inserts a token after 2.5 seconds; switch
to the target app) and **Open Privacy Settings**. Opening the disclosure does not
run a probe. If Grant seems ineffective after a signing change, follow the unchanged
[permission runbook](<troubleshooting-permissions.md>) for the reset/relaunch procedure.

---

## 7. Choose a provider

In **AI engine**, select **OpenAI** or **Gemini (Vertex)**. The choice is saved to
`config.json`; failures are visible. An idle pipeline adopts changed saved settings.
If recording/transcribing is already busy, that session keeps its original engine
and configuration; replacement is deferred until it finishes.

Only the selected provider's fields are shown: the fixed-width pasteable OpenAI key
box and **Save API Key**, or Vertex project/location/model and **Save Gemini Settings**.
Fields are prefilled from persisted config, then shell profiles (§10.1), then defaults.
Blank Gemini location/model normalize to `global` / `gemini-3.5-flash` on Save.

### 7.1 Save, Test and Connected

- Save first. Dirty inputs display **Save changes to test** and disable Test; neither
  editing nor saving creates Connected. Only an explicit **Test** performs the check.
- OpenAI: `GET <configured API base>/models/<selected model>`, derived from an endpoint
  ending in `/audio/transcriptions`; the decoded model ID must match. An unsupported
  custom endpoint reports **Test unavailable for this endpoint**, never a different
  host. Existing dictation endpoint behavior is unchanged.
- Gemini: ADC token refresh followed by a project/location/model-scoped text-only
  `countTokens` request. A token alone is not success. Neither check records audio or
  generates a transcript; each HTTP/token request has a 15-second timeout.
- **Connected · API checked** includes the tested time/model. It is a point-in-time
  API check, not proof of transcription billing/audio support, TCC or cursor insertion.
- Receipts are remembered across launches and restored only while the saved settings
  (and, for Vertex, the ADC file) still match; any relevant edit/save or observed
  config/ADC change invalidates them. The Test is advisory and never a setup blocker;
  Refresh and Test re-read local saved state, and refresh never probes the
  network. Remote revocation/outages are not continuously monitored.
- Typed failures remain visible without exposing credentials/response bodies. On
  complete setup, the same page displays a non-actionable ready/right-Option hint.

---

## 8. Provider A — OpenAI

1. Obtain an API key from <https://platform.openai.com/api-keys>.
2. Ensure the key's project has access to a transcription model (e.g.
   `gpt-4o-mini-transcribe`, `whisper-1`). Some projects return 403
   `model_not_found` for these — that's an account/project access issue, not an
   Erlo bug. (This limitation is exactly why the Gemini provider exists.)
3. Paste the key in the UI and click **Save API Key**.
4. Ensure **OpenAI** is selected under AI engine, then click **Test** (§7.1).

Config keys used: `openai_api_key`, `openai_transcription_model` (default
`gpt-4o-mini-transcribe`), `openai_transcription_endpoint` (default
`https://api.openai.com/v1/audio/transcriptions`).

Billing note: a `429 insufficient_quota` means the OpenAI account is out of
credits. Erlo surfaces this as `Status: transcription failed - <reason>` and
logs the full body to `~/logs/erlo_diagnostics.log`.

---

## 9. Provider B — Gemini on Vertex AI

Erlo authenticates to Vertex using your **Application Default Credentials**. No
API key is stored. At runtime Erlo reads the ADC file and refreshes the OAuth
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

**Erlo requires an `authorized_user` ADC file** (the kind produced by the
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
> Erlo seeds `gemini_project` from `GOOGLE_CLOUD_PROJECT` /
> `GCLOUD_PROJECT` / `CLOUDSDK_CORE_PROJECT` in your shell profiles (§10.1);
> otherwise set `gemini_project` in `config.json` (§10).

### 9.4 Configure Erlo for Gemini

Select **Gemini (Vertex)** in AI engine (writes `transcription_provider`), enter the
project/location/model and **Save Gemini Settings**, then **Test** (§7.1). You can
also edit `config.json` (§10) and use Refresh Status. Relevant keys:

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

HTTP 200 with a text part verifies that shell request only; it is not audio transcription,
permission or insertion acceptance. This is an optional live/generating call, not the
app's non-generating Test and not part of automated verification. Common errors:
`PERMISSION_DENIED` (missing IAM role / API not enabled), `RESOURCE_EXHAUSTED`
(quota), 404 (wrong location — use `global` for 3.x). Note: the
`{location}-aiplatform.googleapis.com` host 404s for `global`; always use plain
`aiplatform.googleapis.com`.

### 9.6 If Gemini auth fails later

ADC access tokens auto-refresh, but the underlying ADC login can expire after
long idle periods. If Erlo shows `Status: Gemini (Vertex) transcription failed -
gemini auth: ...`, run `gcloud auth application-default login` again.

---

## 10. `config.json` reference

Path: `~/Library/Application Support/Erlo/config.json` (plaintext JSON).

| Key | Applies to | Default |
|---|---|---|
| `transcription_provider` | both | `openai` (`openai` \| `gemini`) |
| `openai_api_key` | OpenAI | — |
| `openai_transcription_model` | OpenAI | `gpt-4o-mini-transcribe` |
| `openai_transcription_endpoint` | OpenAI | `https://api.openai.com/v1/audio/transcriptions` |
| `gemini_project` | Gemini | *(none — required)* |
| `gemini_location` | Gemini | `global` |
| `gemini_model` | Gemini | `gemini-3.5-flash` |
| `launch_at_login` | startup | optional Boolean; missing enables the once-after-setup default; explicit `false` wins |

Example (Gemini on your own project):

```json
{
  "transcription_provider": "gemini",
  "gemini_project": "my-gcp-project",
  "gemini_location": "global",
  "gemini_model": "gemini-3.5-flash"
}
```

Minimum runtime configuration: OpenAI needs a non-empty `openai_api_key`; Gemini
needs a non-empty `gemini_project`. The complete setup checklist also needs Test and
the permission/hotkey facts in §6–§7. Saving provider fields/login preference preserves
the other known config fields. Connected receipts are never persisted in this file.

### 10.1 First-run seeding (no `config.json` yet)

On launch, if `config.json` does **not** exist, Erlo reads `~/.zshenv`,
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
`env_seed ...` in `~/logs/erlo_diagnostics.log`.

Only literal assignments are parsed (`export NAME=value` or `NAME=value`);
commented lines are skipped, matching quotes and trailing `# comments` are
stripped. Values produced by command substitution (`NAME=$(op read ...)`) are
not resolved — put those directly in `config.json` instead.

---

## 11. Verify end to end

These are deliberate **manual/live** checks, not results established by offline tests.
The INT-009 automated path does not launch/install the app, call real providers, change
login/TCC, write your clipboard or record microphone audio.

1. Launch Erlo; choose/save the provider; press Test (§7.1); grant permissions (§6).
   Review the startup preference (§5.1) before completing setup.
2. Focus an editable target app. Hold **right Option**, speak a sentence, release.
   The HUD should show levels/time/engine without taking focus, then hide on release.
3. Confirm insertion, or — when Accessibility/PostEvent is missing — that the
   transcript is saved to the History tab. Close the setup
   window, dictate again, and use the Dock icon to reopen the same setup page.
4. Tail the log to inspect the actual result (the file is created lazily on the
   first diagnostic line, so dictate once if it does not exist yet):

```bash
tail -f ~/logs/erlo_diagnostics.log
```

A healthy dictation looks like:

```
transcriber_provider=gemini
hotkey_down count=1
recording_file bytes=43993
Status: transcribing... (captured 43993 bytes)
text_output frontmost=com.apple.TextEdit access ax=true listen=true post=true method=inserted
Status: inserted at the cursor
```

If `method=insertion_unavailable:post_event_access_missing` appears, Post Events is
not granted — the transcript was saved to the History tab instead of typed; fix
permissions (§6) and relaunch. A `typing_failed` reason means PostEvent is granted but
the target app refused the synthetic text input; the transcript is still in History.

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
| Text is saved to History but isn't inserted (`method=insertion_unavailable:post_event_access_missing`) | Post Events not granted | §6, then relaunch |
| `Couldn't save — the existing configuration is unreadable` | `config.json` exists but is not valid JSON/Erlo config | §12.1 |
| Permissions lost after reinstalling a locally-built dev copy | ad-hoc signing (cdhash-bound TCC identity) | `docs/troubleshooting-permissions.md` |
| Hotkey/typing broke after a rebuild | TCC identity changed | `docs/troubleshooting-permissions.md` |

### 12.1 Recovering from an unreadable `config.json`

If the setup page reports **"Couldn't save — the existing configuration is
unreadable. It was not replaced."**, the app deliberately refuses to overwrite a
corrupt file: every read-modify-write save path fails closed, so setup cannot
complete until the file is repaired or moved aside. Recover by backing it up and
letting Erlo create a fresh one:

```bash
CONFIG="$HOME/Library/Application Support/Erlo/config.json"
mv "$CONFIG" "$CONFIG.corrupt-$(date +%Y%m%d-%H%M%S)"
```

Then reopen Erlo (or press **Refresh Status**) and save your provider settings
again from the setup page. The backup keeps the old bytes for inspection; the app
never silently replaces an unreadable configuration on its own.

### 12.2 Recovering from an unreadable `transcription-history.json`

If the History tab shows an unreadable-file banner naming
`~/Library/Application Support/Erlo/transcription-history.json`, Erlo failed closed:
it will not overwrite, truncate or delete the file, Clear stays disabled, and new
dictations report that the save failed. Recover by moving the file aside and
relaunching so Erlo creates a fresh empty version-1 document:

```bash
HISTORY="$HOME/Library/Application Support/Erlo/transcription-history.json"
mv "$HISTORY" "$HISTORY.corrupt-$(date +%Y%m%d-%H%M%S)"
```

The backup keeps the old bytes for inspection. Loading history never rewrites the
file, so a rename plus relaunch is the only recovery path.

---

## 13. Where state lives

- Config: `~/Library/Application Support/Erlo/config.json` (its sibling
  `.config.json.lock` serializes in-app read-modify-write saves; leave it alone)
- Transcription history: `~/Library/Application Support/Erlo/transcription-history.json`
  (versioned JSON, newest-first, at most 1000 entries)
- Diagnostics log: `~/logs/erlo_diagnostics.log`
- ADC credentials: `~/.config/gcloud/application_default_credentials.json`
- Installed app: `~/Applications/Erlo.app` (retained bundle id; see the README retained-legacy table)
- Project intent/progress: `.hai/` (run `hai status` / `hai tui`)
