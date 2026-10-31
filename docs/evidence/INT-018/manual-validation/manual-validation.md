# INT-018 manual / live validation

Authorized by the human on 2026-10-31 (America/New_York): *"I authorize you to run the
manual checks yourself. The validation, manual validation loop."* This is the run's
manual-validation record for the INT-018 build (branch
`hai/INT-018-transcription-history`). It supplements the offline acceptance evidence;
it does not change the approved spec or the final offline PASS.

## Build under test

- Code: branch tip `7e6ef04` (source-identical to accepted M4 `edd4a05`; `7e6ef04` is
  devlogs only). Binary: `.build/release/Echo`, built during the M4 final review.
- Isolated bundle: `/tmp/int018-live/Echo INT018.app`, `CFBundleIdentifier
  com.echo.int018test`, `CFBundleShortVersionString 0.4.0.int018`, signed with
  `Apple Development: rohanawhad@icloud.com (6HE87835JP)`.
- Private profile: `HOME`/`CFFIXED_USER_HOME` = `/tmp/int018-live/home`. The real
  installed Echo, its config, history and logs were not used as the app's runtime
  profile. The history file was seeded with synthetic entries; for the live provider
  path the real Gemini config and ADC were **copied** into the private profile (no
  secret values are recorded here or in any screenshot/log).
- Interaction: Accessibility API presses (`AXUIElementPerformAction`), synthesized
  right-Option hold via `CGEvent` `.flagsChanged` keyCode 61, synthetic speech via
  macOS `say`, window screenshots via `screencapture -l <windowid>`.
- Audio: the default input/output were temporarily switched to *MacBook Air
  Microphone* / *MacBook Air Speakers* (volume 85) only for the dictation runs, then
  the volume was restored to 38. At cleanup the AirPods were no longer connected, so
  the built-in devices remained the system defaults (original desired state could not
  be re-applied once the hardware disappeared).

## Results

| Check | Result | Evidence |
|---|---|---|
| MV-001 dictation → history + insert at cursor | **PASS (live)** | Round 3: spoken sentence transcribed through Gemini Vertex and inserted into the focused scratch app: `TARGET_TEXT=[...Please save this sentence to the transcription history and insert it at the cursor without changing my clip]`; history JSON gained that entry (`chars=107`); log lines 22-26 (`recording_file bytes=50663`, `history_saved id=2DF68E8E… chars=107 total=3`, `text_output … method=inserted`, `Status: inserted at the cursor`). HUD screenshot while recording: `shots/09-recording-hud-fullscreen.png` (HUD "Listening… 0:01", engine chip, release hint; menu bar still owned by the target app — HUD did not take focus). |
| MV-002 insertion-unavailable messaging | **NOT RUN (live)** | Not reproducible in this environment: the new bundle inherits the host process's Accessibility/PostEvent grants, so `canPostEvents == false` cannot be forced without a TCC change on a test bundle. Covered offline by T-003/T-004/T-007 (status never says "copied"/"saved" incorrectly), and live checks below prove dictation does not write the clipboard. |
| MV-003 per-tile Copy is the only clipboard write | **PASS (live)** | Pressed tile Copy → `pbpaste` returned exactly that tile's full text; status `history-status = "Copied to clipboard"`; history JSON unchanged (4 entries). Screenshot `shots/03-history-copy.png`. Every dictation run had identical clipboard SHA-256 before/after (see below). |
| MV-004 Clear + empty document + persistence | **PASS (live)** | Clear → `history-count 0 of 1000 entries`, empty-state label, `history-clear enabled=false`, `history-status "History cleared"`, file becomes `{"version":1,"entries":[]}`; relaunch shows the same empty/persisted state. Screenshots `04-history-cleared.png`, `05-relaunch-cleared.png` (local raw log set). Live entries also persisted across a later relaunch (`history_load count=3`, screenshot `11-relaunch-persisted.png`). |
| MV-005 1000-entry cap | **NOT RUN (live)** | Impractical to reach by hand; offline T-001 proves cap/FIFO/order/tie behavior at the production cap. |
| MV-006a corrupt-store (offline basis) | **PASS** | T-001/T-005/T-007 (reviewer-owned) assert `.unreadable`, fail-closed append/clear, banner path, immutable bytes. |
| MV-006b corrupt-store banner (live) | **PASS (live)** | 27-byte corrupt file seeded; relaunch: banner `"History file is unreadable at /tmp/int018-live/home/Library/Application Support/Echo/transcription-history.json. Echo will not overwrite it; move it aside to recover."`, count hidden, Clear disabled, file SHA-256 unchanged (`ac5046c2…`), log line 4 `history_load condition=unreadable … reason=decode_failed`. Screenshot `06-corrupt-store.png`. |
| MV-007 INT-009/INT-013 preservation | **PARTIAL PASS (live)** | Setup page and Setup/History tabs render (`01-setup-tab.png`); the recording HUD is nonactivating while another app owns the menu bar; closing the window kept the process alive and a Dock click reopened the same retained window with the History tab and 3 entries (`12-reopen-after-close.png`); AX tree shows no Speak/Services/Start-dictating controls. Not exercised live: the provider **Test** button (live transcription already exercised provider auth), TCC revoke/re-grant, next-login, multi-display. |
| MV-008 long-text display/copy | **PARTIAL PASS (live)** | Seeded 4-entry profile rendered newest-first with a 150+ char wrapped entry in full (`02-history-tab.png`); the live 107-char entry wrapped in full and copied byte-exactly. A multi-paragraph transcript was not spoken. |
| MV-009 log privacy | **PASS (live)** | `grep -c` for the spoken transcript text in `echo_diagnostics.log` = **0**; log lines contain ids, character counts, totals, methods, reasons and paths only. |

Live clipboard hashes (R-008/R-009) — `pbpaste | shasum -a 256` before/after each
dictation on the new build: unchanged in all three runs (e.g. round 3
`35ff124e…` → `35ff124e…`). The only pasteboard write observed from the new build is
the explicit tile Copy above.

## Interference and honest limitations

- The **installed** Echo (`com.echo.app`, v0.4.0.rc.2 — before the history feature) was
  running and also binds the global right-Option hotkey. During the first attempt it
  transcribed the same synthesized speech and wrote its transcript to the clipboard
  (that old build's fallback behavior). It was quit before the clean runs and
  relaunched afterwards. All clipboard-unchanged evidence above comes from runs where
  only the new build was listening.
- The first attempt also typed into Echo itself because the activation click landed on
  the Echo window; the clean run activated the scratch target and verified
  insert-at-cursor there.
- `MV-002` cannot be forced live in this environment (permissions are inherited from
  the host process); it remains covered offline only.
- No TCC grant/revoke, login-item change, install over the user's `Echo.app`, version
  bump, release, PR, or GitHub issue mutation was performed.

## Cleanup

- Test apps (preview Echo and scratch target) quit; only the user's installed Echo
  remains running (relaunched via LaunchServices after the checks).
- Clipboard restored from the pre-test backup (`605` bytes).
- Audio input/output temporarily switched for dictation; volume restored to `38`;
  AirPods were disconnected at cleanup time, so built-in defaults were left in place.
- The temporary offscreen preview test file was deleted from the worktree;
  `git status` for the branch is clean apart from this evidence addition.
- Raw environment evidence (screenshots incl. full-screen HUD, `echo_diagnostics.log`)
  is retained locally under `logs/hai-build-loop/INT-018/manual-validation/`; the
  curated Echo-window screenshots are committed next to this report.
