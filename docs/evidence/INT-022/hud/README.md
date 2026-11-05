# INT-022 recording HUD — visual evidence (branch-only, not part of the PR diff)

Screenshots of the **shipped** `RecordingHudController` view tree from branch
`hai/INT-022-amber-ember-hud`, captured to keep the feature branch's scope audit clean
(the approved spec's G4 allows only the spec, the HUD source, the test file and `devlogs.md`).

Method: a temporary, uncommitted XCTest harness (deleted after the run) constructed the real
`RecordingHudController`, fed it a `DictationProjection` with 48 synthetic levels and the label
`Gemini · gemini-3.5-flash`, and ordered the real non-activating `NSPanel` front above a synthetic
backdrop window; `/usr/sbin/screencapture -x -o` captured the screen and the panel frame
(430x140 pt at 520,28 on a 1470x956 pt display, 2x backing scale) was cropped with a 28 pt margin.

- No microphone, dictation, transcription, provider/API call, clipboard write, TCC grant or user data was involved.
- The backdrops are synthetic (drawing only): a light document-like page, a dark terminal-like page and a
  saturated blue page. The real HUD material (`.hudWindow` vibrancy) is composited by the window server as shipped.
- Files: `int022-hud-light.png`, `int022-hud-dark.png`, `int022-hud-blue.png` (972x392 px each).
