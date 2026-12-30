# Echo (Swift MVP)

> **New here (human or AI agent)?** Start with
> [docs/SETUP.md](docs/SETUP.md) — repo map, installing the macOS release,
> permissions, and credentials for both OpenAI and Gemini/Vertex.
>
> **Installing or removing Echo on someone else's Mac?** Hand them
> [INSTALL.md](INSTALL.md) or [UNINSTALL.md](UNINSTALL.md) — agent-facing runbooks
> with the exact commands, credential rules and permission walkthrough.

Minimal macOS hold-to-talk transcription tool in Swift:

- Hold `right option` by itself to record audio; activation remains immediate.
- Release `right option` after an uninterrupted hold to transcribe via the selected provider.
- If Echo is still transcribing when you press right Option again, release it and start a fresh hold once Echo is ready. An ignored hold stays ignored even if you switch providers.
- Combining right Option with another key (including Backspace/Delete or another modifier) cancels and discards the recording without transcription, History or text insertion. Native shortcuts are untouched. The hold stays cancelled until Option is fully released; the HUD may briefly appear before the second key arrives.
- Transcribed text is inserted at the active cursor (synthetic Unicode keystrokes; no clipboard write and no `Cmd+V` fallback).
- Every successful transcript is saved automatically to a **History** tab — no toggle, no per-session opt-in.
- The main window has two tabs: **Setup** (the default: AI engine, Microphone, Keyboard access and Launch at login) and **History**.
- Choose **OpenAI** (pasteable secure API-key field) or **Gemini (Vertex)** (Google Application Default Credentials) in the AI engine selector.
- **Save**, then **Test** the selected provider. Saving alone never means Connected.
- A separate, nonactivating recording HUD shows microphone levels, elapsed time, the active engine and a release hint.
- **Live transcription is opt-in** via the **Live transcription** checkbox at the bottom of the Setup tab (`Show live transcription while recording`). It is off by default: Echo sends the audio once, after you release right Option, so no preview calls consume tokens. When on, every 3 seconds Echo re-transcribes the whole recording so far with the provider you already configured (no new provider or streaming service). Previews are provisional; only the final whole-file transcript is inserted. After the first preview the HUD switches to a borderless 25% waveform / 75% transcript split showing at most the last three lines.
- On release the HUD immediately changes from **Listening…** to **Transcribing…** with an animated ellipsis and a gentle waveform shimmer while the final request is in flight. That wait is the provider round-trip; the HUD no longer looks frozen during it.
- Closing the setup window keeps Echo running; click its Dock icon to reopen it. Use **Quit Echo** to stop the app.
- **Advanced diagnostics** exposes Refresh Status, Run Diagnostics, Run Output Test and Privacy Settings. Diagnostics write to `~/logs/echo_diagnostics.log`; the explicit diagnostic/output tests can use the microphone or insert a test token.

The main page, History and clipboard-free dictation shipped in `v0.5.0`.
Release `v0.6.0` adds right-Option combo cancellation, the amber-ember recording
HUD and clearer Input Monitoring registration/recovery guidance.

## History

Every successful dictation is saved automatically to
`~/Library/Application Support/Echo/transcription-history.json` — a newest-first,
versioned JSON document capped at 1000 entries (oldest dropped FIFO) that keeps each
transcript's full text. The **History** tab shows those entries newest-first with
their timestamps and full text; each tile has a **Copy** button that copies exactly
that tile's text, and **Clear** removes the whole history (the file becomes an empty
version-1 document). Saving is always on. Dictation never writes the clipboard, so
when cursor insertion is unavailable the transcript is still kept here and the status
says it was saved to history.

When the live transcription toggle is on, the preview is also kept in History as one provisional
entry for that session: the first non-empty preview creates it, later previews update its text
in place, and the final transcript replaces it. It is an ordinary entry with no visible preview
label. If the final transcription fails or is empty, the last preview stays in History and
nothing is inserted; cancelled or too-short holds leave no history entry. Clearing History
during a recording removes that draft, later previews stay HUD-only for that session, and a
successful final still saves a fresh entry. With live transcription off, History gets only the
final transcript after release.

An unreadable history file is never overwritten, truncated or deleted: the tab shows
its path and disables Clear. Recover by moving it aside (for example
`transcription-history.json.corrupt-<date>`) and relaunching to start a fresh history;
see [docs/SETUP.md](docs/SETUP.md) §12.2.

## Transcription providers

Pick **OpenAI** or **Gemini (Vertex)** in the **AI engine** selector; the choice is saved to
`config.json` and persists across launches. Only that provider's fields are shown.
Save edited fields before pressing **Test**; dirty fields show **Save changes to test**.

**Connected · API checked** means the saved configuration passed a non-generating
check: OpenAI model metadata, or Vertex text-only `countTokens` after ADC refresh.
It does **not** prove transcription billing/audio support, microphone permissions
or cursor insertion. Each HTTP/token request has a 15-second timeout. An unsupported
custom OpenAI endpoint reports Test unavailable rather than checking a different host.
The last successful check is remembered across launches (`connection-receipt.json`)
until the saved settings — or, for Vertex, the ADC file — change; it is advisory and
never blocks setup. Refresh Status re-reads local state but never runs a provider
probe automatically.

The setup counter covers saved provider settings (the live Test is advisory, not a
step), microphone, keyboard output
(Accessibility **and** PostEvent), Input Monitoring and settled hotkey availability.
When complete, the same page shows a **ready/right-Option hint**, not a Start button.
Existing dictation keeps running with incomplete setup when valid saved provider
settings and microphone access are present; keyboard access only controls whether the
transcript is inserted at the cursor. Without Accessibility/PostEvent the transcript is
saved to History instead of typed, with matching guidance.
The HUD stays visible while recording and through the final transcription (including the
retry) and hides at idle, on cancel or when shut down. With live transcription on it holds
the last preview; with it off the HUD keeps the full-width waveform until release. Failures
and empty results remain visible on the setup page.
Provider changes apply to the next session. If the recorder returns an empty file, Echo discards it and reports missing audio without sending a request.

Final transcription retries once after a 0.8–1.2 s jittered gap, and only for transient
failures (transport errors, a 15-second attempt timeout, HTTP 429 or 5xx; HTTP 408 counts as
a timeout). Validation/auth failures, unreadable audio, malformed responses and empty
transcripts are not retried. Every transcription attempt is capped at 15 seconds. A failed
or empty preview is ignored: the last preview stays on screen and in History, and the next
3-second tick is its only retry.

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

## Existing Speak Service (separate feature)

The setup page has no Speak or Services-settings controls. The previously registered
macOS Service and speech backend are unchanged here; INT-010's release-packaging
feature gate is separate work, not implemented by this redesign.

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
- If it still does not show in the Services menu, enable it manually under **System
  Settings ▸ Keyboard ▸ Keyboard Shortcuts ▸ Services ▸ Text**.

## Requirements

- macOS 13+ on Apple Silicon (release builds).
- Swift 6.2+ toolchain only if building from source
  ([docs/SETUP.md](docs/SETUP.md) §4).

## Install as app (Spotlight + login preference)

```bash
./scripts/install_app.sh
```

This installs `~/Applications/Echo.app`. In the setup page, **Start Echo at login**
defaults on once setup completes if no preference was saved. You can choose Off
before completion; an explicit Off survives refresh and relaunch. The optional
`launch_at_login` JSON boolean stores the request, not proof of OS registration.
The row separately shows actual **On / Off / Needs approval / Unavailable**, pending
work and failures. Use **Retry** after fixing a failure or approving Echo in macOS
Login Items; Refresh observes OS state without silently turning it back on.

Installed bundles use the native login service. A recognized existing Echo launch
agent from the legacy installer is adopted instead of creating a second backend;
unknown/conflicting registrations are left unchanged. If both Echo's own legacy
agent and the native item are registered, the native mechanism wins and the next
toggle removes Echo's own verified legacy agent (foreign agents are untouched).
Bare `swift run` cannot register a login item and reports that limitation. Normal
and login launches both show the setup window. See
[setup guide](<docs/SETUP.md#51-launch-at-login-and-window-lifecycle>) for details.

The legacy installer option is still available (not changed by INT-009):

```bash
./scripts/install_app.sh --launch-at-login
```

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

If that file is corrupt, Echo refuses to overwrite it and every save fails closed
until it is repaired or moved aside. To recover, rename it (for example
`config.json.corrupt-<date>`) and save the settings again from the setup page; see
[docs/SETUP.md](docs/SETUP.md) §12.1.

## Run

```bash
swift run
```

For intermittent recording stops, launch a build containing the [recording
diagnostics](docs/recording-reliability.md) with `LOGGING_LEVEL=debug` in its
environment. This adds timing, hotkey, recorder, HUD and audio measurements to
`~/logs/echo_diagnostics.log`. The extra trace is off by default. Treat the log
as private and share only reviewed lines.

## Permissions

Each permission row has its own **Grant** button. Grant makes the macOS access
request and reports what it observes; the Input Monitoring row never opens System
Settings, so its text names the exact remaining action instead. Keyboard access
shows Accessibility and PostEvent separately in its guidance; neither one alone
means cursor insertion is ready, and without them dictation still saves to History
but does not insert.

Input Monitoring is required to complete setup. Click **Grant** beside it so macOS
can ask for access (a never-asked Echo gets the **Keystroke Receiving** prompt), then
open **System Settings → Privacy & Security → Input Monitoring** and turn **Echo**
on. If Echo is not listed there, click **+** and choose Echo from the Applications
folder. If that does not take effect, toggle Echo off and on, or remove Echo with
**−** and re-add `~/Applications/Echo.app` with **+**. Echo re-checks when you
return; if the row still shows **Needs action**, quit and reopen Echo. The polling
fallback may still work, with slower release detection.

Automatic listing at launch is deferred: Echo is registered by the Grant request or
by adding it in the pane, never in the background, so a fresh launch shows
**Needs action** without a prompt. [docs/SETUP.md §6](docs/SETUP.md#6-grant-macos-permissions-one-time-per-identity)
walks through the whole grant; [docs/troubleshooting-permissions.md](docs/troubleshooting-permissions.md)
covers a grant that stays stale after a rebuild.

Under **Advanced diagnostics**, use **Refresh Status**, **Run Diagnostics** (includes
a short microphone probe), or **Run Output Test** (deliberately inserts a token after
2.5 seconds; switch to the target app). Opening the disclosure itself runs no probes.

If the hotkey does not trigger, enable permissions manually in:

- System Settings > Privacy & Security > Microphone
- System Settings > Privacy & Security > Accessibility

Then check that the Input Monitoring setup step above is complete.

Rebuilding or reinstalling the app can invalidate the granted permissions
(ad-hoc signing ties them to the binary), which shows up as insertion no longer
happening — the transcript is still saved to the History tab. See
[docs/troubleshooting-permissions.md](docs/troubleshooting-permissions.md) for the
recovery procedure.
