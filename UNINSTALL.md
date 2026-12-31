# Uninstall Erlo (macOS)

Removes the Erlo app, its login item, permissions, saved API key and diagnostics log.
This page is an **agent runbook** — hand it to Claude Code / Codex / any agentic
harness on the Mac that should remove Erlo.

Erlo can be installed in two places: `/Applications/Erlo.app` (DMG install, normal for
friends) or `~/Applications/Erlo.app` (built from source with `scripts/install_app.sh`).
It may be in both — handle whichever exists.

---

## Runbook (what the agent should do)

### 1. Confirm scope with the user

Ask which of these to remove (default: app + login item + permissions; ask about data):

- The app bundle (`/Applications/Erlo.app` and/or `~/Applications/Erlo.app`).
- Login item (Erlo may start at login by default).
- Permission grants (Microphone / Accessibility / Input Monitoring / PostEvent).
- Config `~/Library/Application Support/Erlo/` — **contains the OpenAI API key**.
- Diagnostics log `~/logs/erlo_diagnostics.log`.
- Downloaded DMG(s) in `~/Downloads`.

Do not delete anything until the user confirms.

### 2. Quit Erlo

```bash
osascript -e 'quit app "Erlo"'   # approve the automation prompt if macOS shows one
sleep 2
pgrep -x Erlo && pkill -TERM -x Erlo
pgrep -x Erlo   # must print nothing before deleting the bundle
```

### 3. Remove the login item

Erlo registers through `SMAppService.mainApp` (and, only if the legacy
`--launch-at-login` installer was used, a launch agent).

- Open **System Settings ▸ General ▸ Login Items**, select **Erlo**, click **−**.
  (Deleting the app usually removes it, but a stale entry can survive a reinstall.)
<!-- legacy-identifiers:start -->
- Legacy agent, only if it exists:
  ```bash
  PLIST="$HOME/Library/LaunchAgents/com.echo.app.plist"
  [ -f "$PLIST" ] && launchctl bootout "gui/$(id -u)/com.echo.app" 2>/dev/null
  rm -f "$PLIST"
  ```

Verify: `launchctl print "gui/$(id -u)" 2>/dev/null | grep -i "com.echo.app"` should
be empty, and Login Items should no longer list Erlo.
<!-- legacy-identifiers:end -->

### 4. Reset permissions — **before deleting the app**

`tccutil` resolves the bundle id, so run this while Erlo is still installed. This is
optional and irreversible for that app; ask first.

<!-- legacy-identifiers:start -->
```bash
tccutil reset Microphone com.echo.app
tccutil reset Accessibility com.echo.app
tccutil reset ListenEvent com.echo.app
```
<!-- legacy-identifiers:end -->

PostEvent (cursor insertion) has no separate System Settings pane; removing the app
and its Accessibility grant covers it. If Erlo still appears under any pane in
**System Settings ▸ Privacy & Security**, remove it there manually.

### 5. Delete the app bundle(s)

Resolve and print the exact path first; then remove only Erlo bundles:

```bash
for APP in /Applications/Erlo.app "$HOME/Applications/Erlo.app"; do
  [ -d "$APP" ] && echo "removing $APP" && rm -rf "$APP"
done
```

`/Applications` not writable → ask before using `sudo`.

Also detach any leftover mounted volume and remove downloads:

```bash
for V in /Volumes/Erlo*; do [ -d "$V" ] && hdiutil detach "$V" -quiet; done
rm -f "$HOME"/Downloads/Erlo-*.dmg
```

### 6. Delete data (only if the user agreed)

```bash
rm -rf "$HOME/Library/Application Support/Erlo"    # config + API key
rm -f  "$HOME/logs/erlo_diagnostics.log"           # diagnostics log
```

<!-- legacy-identifiers:start -->
Optional leftovers: `~/Library/Saved Application State/com.echo.app.savedState`,
`~/Library/Caches/com.echo.app`, `~/Library/Preferences/com.echo.app.plist`
(remove if present; Erlo itself doesn't rely on them).
<!-- legacy-identifiers:end -->

If Erlo was built from source with `scripts/install_app.sh`, the repo clone is the
user's to keep — mention it, don't delete it.

### 7. Verify and report

<!-- legacy-identifiers:start -->
```bash
pgrep -x Erlo                                  # empty
ls /Applications/Erlo.app "$HOME/Applications/Erlo.app" 2>/dev/null   # no such file
ls ~/Library/LaunchAgents | grep -i echo       # empty
ls "$HOME/Library/Application Support/Erlo" 2>/dev/null || echo "config removed"
tail ~/logs/erlo_diagnostics.log 2>/dev/null || echo "log removed"
```
<!-- legacy-identifiers:end -->

Report:

- What was removed (app path(s), login item, permissions, config, log, DMG).
- What was kept and why (e.g. user asked to keep config).
- Any leftovers: stale Login Items entry, Privacy & Security entries, mounted volume.

<!-- legacy-identifiers:start -->
If you upgraded from Echo, the old app may remain as a `.legacy-<timestamp>` backup beside the installed app, the
original login-agent backup under `~/Library/Application Support/Erlo/Legacy/`, and the untouched legacy data
at `~/Library/Application Support/Echo/` and `~/logs/echo_diagnostics.log`. Remove those only if the user asks;
they are the rollback copy.
<!-- legacy-identifiers:end -->

### Notes

- Reinstalling is the reverse: [INSTALL.md](INSTALL.md). Because fresh installs use the
  same signing identity, whatever grants were **not** reset here will be reused.
- Resetting permissions means a reinstall will ask for Microphone / Accessibility /
  Input Monitoring again; that is expected.
