# INT-009 authorized live validation

Supplement to the frozen offline acceptance. The offline [final review](<logs/hai-build-loop/INT-009/m3-review-r1/integration.md>) (PASS, report SHA256 `30553aeacda798d6b2f8eb3e0bac55dcd22cee2f095d83cc21dfeeaf9d389349`) is unchanged; this page records work run afterwards under separate human authorization.

## Authorization

The user asked, verbatim:

> you can do a live integration/behaviour test and take screenshots and finally when you raise a pr, attach those

and then chose to run the provider check by symlinking the existing ADC into the isolated profile for one Test. Operational limits are recorded in [authorization.md](<logs/hai-build-loop/INT-009/live-validation/authorization.md>). No approved requirement, gate or offline evidence byte was modified.

## Setup under test

- Binary: the release build produced by the accepted M3 gate run, `logs/hai-build-loop/INT-009/m3-review-r1/final/build/arm64-apple-macosx/release/Echo`, SHA256 `3238c2ea37338b6f10a431e21201a4b6a8f0b7846cc11f695c2c65b33339d495`, copied into an ad-hoc signed temporary bundle with a distinct identifier `com.echo.int009.live.reaaa1796e7`. The installed app was not touched or replaced.
- Isolated profile: private `HOME`/`CFFIXED_USER_HOME` with empty shell profiles, its own `config.json`, and a scrubbed environment. A standalone Foundation path probe confirmed config/ADC/profile/log paths resolve inside the profile and that the writable temporary directory is the user-private Darwin temp directory (mode `0700`, owned by the current user).
- Provider credential: the real ADC file was symlinked into the isolated profile for the single Gemini Test and the symlink was removed afterwards. The file was never copied, logged or modified.
- Capture: window-ID `screencapture` of the app's own windows only; the project identifier is masked in the published setup image.

## Results

| ID | Result | Observation |
|---|---|---|
| LV-001 | PASS | The real app launched its actual AppKit setup window (700x892) in a blocked state, with truthful permission rows, a nonactionable "Save changes to test" state and no Start/Speak/Services control. |
| LV-002 | PASS | Pressing the native **Test** button performed a real Vertex `countTokens` round trip with the real ADC and settled on **Connected** with the receipt `API checked · Oct 30, 2026 at 3:23 AM · Gemini (Vertex) · gemini-3.5-flash` and its explicit "does not verify audio, billing or cursor insertion" limit. |
| LV-003 | PASS | The close control hid the only window while the process kept running; a real Dock click reopened the **same retained setup window** (identical window id) with state intact. |
| LV-004 | PASS | A real right-Option hold started an actual microphone recording. The nonactivating HUD showed "Listening…", elapsed time, a live waveform, the pinned engine and the release hint. Releasing recorded through the real Vertex API and inserted the transcript via unicode output. |
| LV-005 | NOT RUN | Actual next-login/restart, TCC grant or revoke, multi-display/Spaces behaviour and physical keyboard-only traversal were not exercised. |

## Screenshots

![Setup page connected through a real provider Test](<logs/hai-build-loop/INT-009/live-validation/screenshots/setup-connected.png>)

![Nonactivating recording HUD during a real recording](<logs/hai-build-loop/INT-009/live-validation/screenshots/recording-hud.png>)

![Blocked setup state on first launch](<logs/hai-build-loop/INT-009/live-validation/screenshots/setup-blocked.png>)

## Limits

- This is a live check of one provider/model on one machine, not a release gate. It does not establish availability for other accounts, billing behaviour, or Service/install/login packaging.
- The recording used synthesized right-Option events; the microphone, transcriber and API calls were real.
- Diagnostics from the isolated profile confirm the live path: `monitor_start`, `text_output method=unicode` and `dictation_status Status: transcription copied; output via unicode`.

Machine-readable summary: [live-evidence.json](<logs/hai-build-loop/INT-009/live-validation/live-evidence.json>).
