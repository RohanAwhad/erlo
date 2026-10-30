# Uninstall Echo (macOS)

Removes the Echo app, its login item, permissions, saved API key and diagnostics log.
This page is an **agent runbook** — hand it to Claude Code / Codex / any agentic
harness on the Mac that should remove Echo.

Echo can be installed in two places: `/Applications/Echo.app` (DMG install, normal for
friends) or `~/Applications/Echo.app` (built from source with `scripts/install_app.sh`).
It may be in both — handle whichever exists.

---

## Paste this into the agent

```text
Uninstall Echo from this Mac by following UNINSTALL.md in the private repo RohanAwhad/superwhisper-clone (fetch it with `gh api repos/RohanAwhad/superwhisper-clone/contents/UNINSTALL.md --jq .content | base64 -d`; if that fails, stop and tell me), and ask me before deleting anything or resetting permissions.
Quit Echo, remove its login item, reset its Microphone/Accessibility/Input Monitoring grants while the app is still installed, then delete the app bundle and my choice of config.json (it holds an API key) and the diagnostics log.
Report exactly what was removed, what was kept, and any leftover login-item or Privacy & Security entries.
```

---

## Runbook (what the agent should do)

### 1. Confirm scope with the user

Ask which of these to remove (default: app + login item + permissions; ask about data):

- The app bundle (`/Applications/Echo.app` and/or `~/Applications/Echo.app`).
- Login item (Echo may start at login by default).
- Permission grants (Microphone / Accessibility / Input Monitoring / PostEvent).
- Config `~/Library/Application Support/Echo/` — **contains the OpenAI API key**.
- Diagnostics log `~/logs/echo_diagnostics.log`.
- Downloaded DMG(s) in `~/Downloads`.

Do not delete anything until the user confirms.

### 2. Quit Echo

```bash
osascript -e 'quit app "Echo"'   # approve the automation prompt if macOS shows one
sleep 2
pgrep -x Echo && pkill -TERM -x Echo
pgrep -x Echo   # must print nothing before deleting the bundle
```

### 3. Remove the login item

Echo registers through `SMAppService.mainApp` (and, only if the legacy
`--launch-at-login` installer was used, a launch agent).

- Open **System Settings ▸ General ▸ Login Items**, select **Echo**, click **−**.
  (Deleting the app usually removes it, but a stale entry can survive a reinstall.)
- Legacy agent, only if it exists:
  ```bash
  PLIST="$HOME/Library/LaunchAgents/com.echo.app.plist"
  [ -f "$PLIST" ] && launchctl bootout "gui/$(id -u)/com.echo.app" 2>/dev/null
  rm -f "$PLIST"
  ```

Verify: `launchctl print "gui/$(id -u)" 2>/dev/null | grep -i "com.echo.app"` should
be empty, and Login Items should no longer list Echo.

### 4. Reset permissions — **before deleting the app**

`tccutil` resolves the bundle id, so run this while Echo is still installed. This is
optional and irreversible for that app; ask first.

```bash
tccutil reset Microphone com.echo.app
tccutil reset Accessibility com.echo.app
tccutil reset ListenEvent com.echo.app
```

PostEvent (cursor insertion) has no separate System Settings pane; removing the app
and its Accessibility grant covers it. If Echo still appears under any pane in
**System Settings ▸ Privacy & Security**, remove it there manually.

### 5. Delete the app bundle(s)

Resolve and print the exact path first; then remove only Echo bundles:

```bash
for APP in /Applications/Echo.app "$HOME/Applications/Echo.app"; do
  [ -d "$APP" ] && echo "removing $APP" && rm -rf "$APP"
done
```

`/Applications` not writable → ask before using `sudo`.

Also detach any leftover mounted volume and remove downloads:

```bash
for V in /Volumes/Echo*; do [ -d "$V" ] && hdiutil detach "$V" -quiet; done
rm -f "$HOME"/Downloads/Echo-*.dmg
```

### 6. Delete data (only if the user agreed)

```bash
rm -rf "$HOME/Library/Application Support/Echo"    # config + API key
rm -f  "$HOME/logs/echo_diagnostics.log"           # diagnostics log
```

Optional leftovers: `~/Library/Saved Application State/com.echo.app.savedState`,
`~/Library/Caches/com.echo.app`, `~/Library/Preferences/com.echo.app.plist`
(remove if present; Echo itself doesn't rely on them).

If Echo was built from source with `scripts/install_app.sh`, the repo clone is the
user's to keep — mention it, don't delete it.

### 7. Verify and report

```bash
pgrep -x Echo                                  # empty
ls /Applications/Echo.app "$HOME/Applications/Echo.app" 2>/dev/null   # no such file
ls ~/Library/LaunchAgents | grep -i echo       # empty
ls "$HOME/Library/Application Support/Echo" 2>/dev/null || echo "config removed"
tail ~/logs/echo_diagnostics.log 2>/dev/null || echo "log removed"
```

Report:

- What was removed (app path(s), login item, permissions, config, log, DMG).
- What was kept and why (e.g. user asked to keep config).
- Any leftovers: stale Login Items entry, Privacy & Security entries, mounted volume.

### Notes

- Reinstalling is the reverse: [INSTALL.md](INSTALL.md). Because fresh installs use the
  same signing identity, whatever grants were **not** reset here will be reused.
- Resetting permissions means a reinstall will ask for Microphone / Accessibility /
  Input Monitoring again; that is expected.
