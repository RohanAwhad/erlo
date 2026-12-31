# Install or update Erlo (macOS)

Erlo is a hold-to-talk dictation app: hold **right Option**, speak, release, and the
transcript is inserted at the cursor. This page is an **agent runbook** — hand it to
Claude Code / Codex / any agentic harness on the Mac that should run Erlo. Humans can
follow the same commands.

Requirements: macOS 13+ on Apple Silicon (`uname -m` = `arm64`). The DMG contains
an Apple Development-signed app; the app is **not notarized**.

---

## Runbook (what the agent should do)

### 1. Check preconditions

```bash
uname -m                                   # must be arm64
sw_vers -productVersion                    # must be >= 13
command -v gh && gh auth status            # gh installed and logged in
gh api repos/RohanAwhad/erlo >/dev/null   # collaborator access
```

- `gh` missing → ask before `brew install gh`.
- Not logged in → ask the user to run `gh auth login` (they complete the browser flow).
- `gh api` returns 404/403 → the user hasn't accepted the repo invite yet (or is logged
  in as the wrong account). **Stop and tell them.** Do not try public/raw URLs.

### 2. Pick the version

- Use the version the user was told to test. For a normal install, omit the tag and
  `gh` uses the latest **stable** release.
- Prereleases must be named explicitly — `gh release download <tag>` — because `gh`
  treats a prerelease as *not* latest. Example: `v0.4.0.rc.2`.
- `gh release list --repo RohanAwhad/erlo` shows which tags exist
  (prereleases are marked `Pre-release`).

### 3. Download the DMG

Check for the exact expected file first; do not reuse a stale DMG from an older
version.

```bash
ls ~/Downloads/Erlo-*.dmg
gh release download <tag> --repo RohanAwhad/erlo \
  --pattern 'Erlo-*.dmg' --dir ~/Downloads --clobber
```

The asset is named `Erlo-<version>.dmg`.

### 4. Install or upgrade safely

Quit Erlo first if it is running.

If this is an upgrade from the previous name, do these steps **in this order** so the old app, its login agent and its data
remain restorable. The installer script performs this order automatically; this is the manual `/Applications`
runbook.

<!-- legacy-identifiers:start -->
1. **Back up a verified previous-name login agent before moving anything.** Also quit any running Echo instance. The canonical agent is
   `~/Library/LaunchAgents/com.echo.app.plist` (label `com.echo.app`, `ProgramArguments` exactly
   `["/usr/bin/open", "<absolute path>"]`, `RunAtLoad` true, `KeepAlive` false, optional Boolean `Disabled`).
   It is an Echo agent only when its target is a verified app with `CFBundleIdentifier com.echo.app`,
   `CFBundleExecutable Echo` and an existing executable. For that verified agent, unload the old job and
   byte-copy the original plist to `~/Library/Application Support/Erlo/Legacy/com.echo.app.plist.<timestamp>`.
   Never delete or overwrite a foreign/unrecognized plist.
2. **Move a verified `/Applications/Echo.app` aside** to `/Applications/Echo.app.legacy-<timestamp>` (only after
   the agent backup). Move it only when it verifies as `CFBundleIdentifier com.echo.app`,
   `CFBundleExecutable Echo` with a present executable; otherwise leave it and warn. Never delete it.
3. **Install `/Applications/Erlo.app`** from the DMG as below, keeping the same bundle id and signing identity.
4. **After installing, write the same-path/same-label agent targeting `/Applications/Erlo.app`** when step 1
   found a previous-name agent. Load it only when that old agent was enabled; a disabled old agent stays
   disabled. When no previous-name agent existed, write/load a fresh Erlo agent only with
   `--launch-at-login` and only when the canonical path does not hold an unrecognized foreign file. A verified
   current-name Erlo agent may be reused; never overwrite an unbacked-up verified legacy plist or a foreign one.
<!-- legacy-identifiers:end -->

The manual DMG install:

```bash
osascript -e 'quit app "Erlo"' 2>/dev/null   # approve the automation prompt if shown
DMG="$HOME/Downloads/Erlo-<version>.dmg"
MP="$(hdiutil attach "$DMG" -nobrowse | tail -1 | awk -F'\t' '{print $NF}')"
codesign --verify --deep --strict "$MP/Erlo.app"     # must pass
# Existing non-legacy Erlo.app only: move the old copy aside rather than deleting it.
[ -d /Applications/Erlo.app ] && mv /Applications/Erlo.app "/Applications/Erlo.app.old-$(date +%Y%m%d-%H%M%S)"
cp -R "$MP/Erlo.app" /Applications/
hdiutil detach "$MP" -quiet
```

- Confirm the resolved target is exactly `/Applications/Erlo.app` before any move or replacement.
- Keep the same bundle id and signing identity (team `X4S29CEYYG`). The retained bundle id plus the same
  certificate is what carries existing Microphone/Accessibility/PostEvent/Input Monitoring grants across the
  rename: do not reset TCC; verify the grants after updating.
<!-- legacy-identifiers:start -->
  The retained bundle id is `com.echo.app` (documented legacy identifier, not current product naming).
<!-- legacy-identifiers:end -->
- `/Applications` not writable → **ask before using sudo**, then run the same steps with `sudo`.
- If the user installed from source before, the bundle may be at `~/Applications/Erlo.app` instead; update that
  copy the same way (the installer backs up a verified previous-name app bundle).

<!-- legacy-identifiers:start -->
### 4.1 Rollback after trying Erlo

Quit Erlo, restore the backed-up `Echo.app` (or reinstall the old release) to `/Applications/Echo.app`, restore
the login-agent backup from `~/Library/Application Support/Erlo/Legacy/com.echo.app.plist.<timestamp>` if needed,
and launch Echo. Old config, History, receipt and diagnostic log remain at the legacy paths. Changes made only in
Erlo after migration are not copied back.
<!-- legacy-identifiers:end -->

### 5. Clear the Gatekeeper quarantine

The app is signed but not notarized, so clear the flag once:

```bash
xattr -dr com.apple.quarantine /Applications/Erlo.app
```

If macOS still blocks launch: **System Settings ▸ Privacy & Security ▸ Open Anyway**,
then relaunch.

### 6. Credentials (ask before writing anything)

Ask the user which provider they want: **OpenAI** (API key) or **Gemini (Vertex)** (ADC).

First check whether first-launch seeding will work — Erlo seeds a config from shell
profiles when `config.json` is absent. If these are already exported, you can skip
writing the config:

Check only matching filenames, never print assignment values:

```bash
grep -lE '^(export )?(OPENAI_API_KEY|GOOGLE_CLOUD_PROJECT|GCLOUD_PROJECT|CLOUDSDK_CORE_PROJECT)=' \
  ~/.zshenv ~/.zprofile ~/.zshrc 2>/dev/null
```

Config path: `~/Library/Application Support/Erlo/config.json` (mode `600`, holds the
API key). **Merge into an existing file — never clobber it.**
Valid keys: `transcription_provider`, `openai_api_key`, `openai_transcription_model`,
`openai_transcription_endpoint`, `gemini_project`, `gemini_location`, `gemini_model`,
`launch_at_login`.

**OpenAI** (ask for the key, write it without echoing it into logs):

```json
{
  "transcription_provider": "openai",
  "openai_api_key": "<key>"
}
```

Defaults cover `gpt-4o-mini-transcribe` and the public endpoint.

**Gemini (Vertex)**:

```bash
command -v gcloud || brew install --cask google-cloud-sdk   # ask first
gcloud auth application-default login                        # user does the browser sign-in
```

```json
{
  "transcription_provider": "gemini",
  "gemini_project": "<project-id>",
  "gemini_location": "global",
  "gemini_model": "gemini-3.5-flash"
}
```

The project needs Vertex AI enabled. If the user doesn't know the project id, check
`gcloud config get-value project`.

Write the config atomically (temp file in the same directory + `mv`), keep mode `600`,
and never print the API key.

Alternatively, launch the app and let the user fill in the setup page — the config
keys above are exactly what the UI saves.

### 7. Launch

```bash
open /Applications/Erlo.app
```

The setup page opens. It shows a **"N steps left"** banner and cards for **AI engine**,
**Microphone**, **Accessibility**, **Input Monitoring**, **Launch at login** and
**Advanced diagnostics**.

### 8. Permissions — the user grants all three in one pass

The setup page has three permission rows: **Microphone**, **Accessibility**, and
**Input Monitoring**. Each has a **Grant** button. Microphone/Accessibility use a
macOS prompt or Settings pane; Input Monitoring requests access but does not open
Settings itself. Ask the user **once**, in a single message covering all three,
then wait for one confirmation — do not ask row by row.

> Please click **Grant** on each of these three rows on the Erlo setup page:
>
> 1. **Microphone** — **Grant** → **Allow** in the macOS prompt.
> 2. **Accessibility** — **Grant** → enable **Erlo** under Accessibility → return to
>    Erlo. This also covers PostEvent cursor insertion; without it, the transcript is
>    saved to the History tab instead of being inserted.
> 3. **Input Monitoring** — **Grant** → follow **Open System Settings** if macOS
>    offers it, or open **Privacy & Security → Input Monitoring** yourself and enable
>    **Erlo**. Required for complete setup. If Erlo is absent, use **+** to add the
>    installed app.
>
> Tell me when all three rows show **Granted**.

The agent can't click these itself; only the user can. Once they confirm all three
rows read **Granted**, move on to verification. The rows refresh when the user returns
to Erlo. A stale Input Monitoring grant may need off/on or remove/re-add of the
installed app; quit and reopen Erlo if the row still shows **Needs action**.

Do not click **Run Diagnostics** / **Run Output Test** for the user; those can use the
microphone or insert a test token and are for them to trigger explicitly.

### 9. Verify

Print the short getting-started steps for the user:

> **Using Erlo**
>
> 1. Put the cursor where the text should go.
> 2. Hold the **right Option** key and speak.
> 3. Release the key — the transcript is inserted at the cursor.

Then this single verification instruction — no further questions:

> Focus a scratch text editor (e.g. TextEdit), hold the **right Option** key, and say
> exactly: "Hi, i am using rohan's echo for speech to text". Release the key.

That dictation is the verification. Collect the evidence:

- Version:
  ```bash
  plutil -extract CFBundleShortVersionString raw /Applications/Erlo.app/Contents/Info.plist
  ```
- Provider: check `transcription_provider` in the config (or the setup page).
- Log:
  ```bash
  tail -20 ~/logs/erlo_diagnostics.log
  ```
  - Success: `text_output ... method=inserted`.
  - `method=insertion_unavailable:post_event_access_missing` → Accessibility/PostEvent
    isn't live yet: the transcript was saved to the History tab instead of typed.
    Re-check System Settings ▸ Accessibility and try the dictation once more.
- **Start at login**: once setup is complete, Erlo defaults to **Start Erlo at login**
  on (when no preference was saved). Tell the user; they can turn it off with the
  switch on the setup page.

### 10. Report

Reply with:

- Installed version (`CFBundleShortVersionString`).
- Configured provider (OpenAI / Gemini) — never the key itself.
- Permission state (Microphone / Accessibility / Input Monitoring) and whether the
  setup banner still shows steps left.
- The `~/logs/erlo_diagnostics.log` evidence line from the test dictation.
- Any deviation, e.g. Not connected on Test, insertion unavailable (transcript saved
  to History instead), setup incomplete.

---

## Safety rules for the agent

- Never `sudo` without explicit user approval.
- Never print, log, or paste an API key; write it straight into the config.
- Never overwrite a non-Erlo filesystem path; resolve paths before deleting.
- Don't reset TCC permissions unless asked (see [UNINSTALL.md](UNINSTALL.md)).
- Don't touch `~/Library/Application Support/Erlo/config.json` before the user picks a
  provider.
- If any step fails, stop and report the exact command + error — don't guess.

## Troubleshooting

- Permission pane doesn't list Erlo → relaunch the app, click **Grant** again.
- Hotkey dead / slow release → check **Input Monitoring** and relaunch; see
  [docs/troubleshooting-permissions.md](docs/troubleshooting-permissions.md).
- Setup page says **Needs action** or "N steps left" → the row's guidance says exactly
  what to enable.
- Full setup/permissions/credentials reference: [docs/SETUP.md](docs/SETUP.md).
