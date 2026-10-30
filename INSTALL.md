# Install or update Echo (macOS)

Echo is a hold-to-talk dictation app: hold **right Option**, speak, release, and the
transcript is inserted at the cursor. This page is an **agent runbook** — hand it to
Claude Code / Codex / any agentic harness on the Mac that should run Echo. Humans can
follow the same commands.

Requirements: macOS 13+ on Apple Silicon (`uname -m` = `arm64`). The DMG is signed
with an Apple Development certificate but **not notarized**.

---

## Paste this into the agent

```text
Install or update Echo from the private GitHub repo RohanAwhad/superwhisper-clone on this Mac; the build to install is v0.4.0.rc.1 (swap the tag if I named another one), and if gh auth or the collaborator invite fails, stop and tell me.
Ask me which provider (OpenAI key or Gemini/Vertex ADC) before touching config.json, merge into any existing config instead of clobbering it, and walk me through the Microphone, Accessibility and Input Monitoring grants one at a time.
Fetch and follow INSTALL.md from that repo (`gh api repos/RohanAwhad/superwhisper-clone/contents/INSTALL.md --jq .content | base64 -d`), then verify dictation and report the installed version, the configured provider, and the ~/logs/echo_diagnostics.log evidence line.
```

The repo is **private**: the machine needs `gh` logged in as a collaborator. If the
repo or release can't be reached, stop and ask the user to accept the invite or run
`gh auth login`.

---

## Runbook (what the agent should do)

### 1. Check preconditions

```bash
uname -m                                   # must be arm64
sw_vers -productVersion                    # must be >= 13
command -v gh && gh auth status            # gh installed and logged in
gh api repos/RohanAwhad/superwhisper-clone >/dev/null   # collaborator access
```

- `gh` missing → ask before `brew install gh`.
- Not logged in → ask the user to run `gh auth login` (they complete the browser flow).
- `gh api` returns 404/403 → the user hasn't accepted the repo invite yet (or is logged
  in as the wrong account). **Stop and tell them.** Do not try public/raw URLs.

### 2. Pick the version

- Use the version the user was told to test. For a normal install, omit the tag and
  `gh` uses the latest **stable** release.
- Prereleases must be named explicitly — `gh release download <tag>` — because `gh`
  treats a prerelease as *not* latest. Example: `v0.4.0.rc.1`.
- `gh release list --repo RohanAwhad/superwhisper-clone` shows which tags exist
  (prereleases are marked `Pre-release`).

### 3. Download the DMG

Check for the exact expected file first; do not reuse a stale DMG from an older
version.

```bash
ls ~/Downloads/Echo-*.dmg
gh release download <tag> --repo RohanAwhad/superwhisper-clone \
  --pattern 'Echo-*.dmg' --dir ~/Downloads --clobber
```

The asset is named `Echo-<version>.dmg`.

### 4. Install

Quit Echo first if it's running, then install:

```bash
osascript -e 'quit app "Echo"' 2>/dev/null   # approve the automation prompt if shown
DMG="$HOME/Downloads/Echo-<version>.dmg"
MP="$(hdiutil attach "$DMG" -nobrowse | tail -1 | awk -F'\t' '{print $NF}')"
codesign --verify --deep --strict "$MP/Echo.app"     # must pass
rm -rf /Applications/Echo.app                        # existing install only
cp -R "$MP/Echo.app" /Applications/
hdiutil detach "$MP" -quiet
```

- Confirm the resolved path is exactly `/Applications/Echo.app` before any `rm -rf`.
- Replacing an existing install is safe: same bundle id + signing identity
  (`com.echo.app`, team `X4S29CEYYG`), so Microphone/Accessibility/Input Monitoring
  grants survive the update.
- `/Applications` not writable → **ask before using sudo**, then run the same steps
  with `sudo`.
- If the user installed from source before, the bundle may be at
  `~/Applications/Echo.app` instead; update that copy the same way.

### 5. Clear the Gatekeeper quarantine

The app is signed but not notarized, so clear the flag once:

```bash
xattr -dr com.apple.quarantine /Applications/Echo.app
```

If macOS still blocks launch: **System Settings ▸ Privacy & Security ▸ Open Anyway**,
then relaunch.

### 6. Credentials (ask before writing anything)

Ask the user which provider they want: **OpenAI** (API key) or **Gemini (Vertex)** (ADC).

First check whether first-launch seeding will work — Echo seeds a config from shell
profiles when `config.json` is absent. If these are already exported, you can skip
writing the config:

```bash
grep -hE '^(export )?(OPENAI_API_KEY|GOOGLE_CLOUD_PROJECT|GCLOUD_PROJECT|CLOUDSDK_CORE_PROJECT)=' \
  ~/.zshenv ~/.zprofile ~/.zshrc 2>/dev/null
```

Config path: `~/Library/Application Support/Echo/config.json` (mode `600`, holds the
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
open /Applications/Echo.app
```

The setup page opens. It shows a **"N steps left"** banner and cards for **AI engine**,
**Microphone**, **Accessibility**, **Input Monitoring**, **Launch at login** and
**Advanced diagnostics**.

### 8. Permissions — the user must click these; go one at a time

For each row, ask the user to click **Grant** next to the row, then wait for them to
confirm before moving on. The row status should flip to **Granted**.

1. **Microphone** → **Grant** → **Allow** in the macOS prompt.
2. **Accessibility** → **Grant** → System Settings opens → enable **Echo** under
   Accessibility → return to Echo. (This also covers PostEvent cursor insertion;
   without it, output falls back to clipboard-only.)
3. **Input Monitoring** → **Grant** → enable **Echo** under Input Monitoring. Optional
   but recommended — it makes hotkey release detection smoother.

Do not click **Run Diagnostics** / **Run Output Test** for the user; those can use the
microphone or insert a test token and are for them to trigger explicitly.

### 9. Relaunch

Permission state can be stale, so relaunch:

```bash
osascript -e 'quit app "Echo"'   # approve the automation prompt if macOS shows one
open /Applications/Echo.app
```

If the app is still running afterwards, `pkill -TERM -x Echo` and relaunch.

### 10. Verify

- Version:
  ```bash
  plutil -extract CFBundleShortVersionString raw /Applications/Echo.app/Contents/Info.plist
  ```
- Provider: check `transcription_provider` in the config (or the setup page).
- Setup page: press **Test** on the AI engine card → label becomes **Connected**
  (this is an API check only — it does not prove audio/billing/cursor insertion).
  Save first if the page says **Save changes to test**.
- Dictation: ask the user to focus a scratch text editor (e.g. TextEdit), hold
  **right Option**, say a sentence, and release. Then:
  ```bash
  tail -20 ~/logs/echo_diagnostics.log
  ```
  - Success: `text_output method=unicode`.
  - `method=clipboard_only` → Accessibility/PostEvent isn't live yet: re-check
    System Settings ▸ Accessibility, relaunch, and try again.
- **Start at login**: once setup is complete, Echo defaults to **Start Echo at login**
  on (when no preference was saved). Tell the user; they can turn it off with the
  switch on the setup page.

### 11. Report

Reply with:

- Installed version (`CFBundleShortVersionString`).
- Configured provider (OpenAI / Gemini) — never the key itself.
- Permission state (Microphone / Accessibility / Input Monitoring) and whether the
  setup banner still shows steps left.
- The `~/logs/echo_diagnostics.log` evidence line from the test dictation.
- Any deviation, e.g. Not connected on Test, clipboard-only output, setup incomplete.

---

## Safety rules for the agent

- Never `sudo` without explicit user approval.
- Never print, log, or paste an API key; write it straight into the config.
- Never overwrite a non-Echo filesystem path; resolve paths before deleting.
- Don't reset TCC permissions unless asked (see [UNINSTALL.md](UNINSTALL.md)).
- Don't touch `~/Library/Application Support/Echo/config.json` before the user picks a
  provider.
- If any step fails, stop and report the exact command + error — don't guess.

## Troubleshooting

- Permission pane doesn't list Echo → relaunch the app, click **Grant** again.
- Hotkey dead / slow release → check **Input Monitoring** and relaunch; see
  [docs/troubleshooting-permissions.md](docs/troubleshooting-permissions.md).
- Setup page says **Needs action** or "N steps left" → the row's guidance says exactly
  what to enable.
- Full setup/permissions/credentials reference: [docs/SETUP.md](docs/SETUP.md).
