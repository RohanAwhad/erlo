# UI renders — prompts

Generated with `gemini-3-pro-image` on Vertex AI
(`projects/redhat-ai-analysis/locations/global/publishers/google/models/gemini-3-pro-image:generateContent`,
`responseModalities: ["TEXT","IMAGE"]`, `imageConfig.aspectRatio`, `imageSize: 2K`).

Design intent: the window is the app's **main page**, not a settings page.
It has three states — setup (blocked), ready (idle), and recording/transcribing.
Speak with Echo is a gated dev feature and appears nowhere in this UI.

## 01-setup-view.png

Native macOS Tahoe app window, 760x620, centered content column:
title + hotkey subtitle, amber "N steps left" banner, grouped cards for
AI engine (provider segmented control + project/location/model + Test),
Microphone, Keyboard access (Accessibility / Input Monitoring rows with
status pills and Grant buttons), disabled "Start dictating" CTA,
"Advanced diagnostics" as a bottom-left link.

## 02-recording-hud.png (recommended daily surface)

Compact floating frosted HUD (~430x140) near the bottom of the screen:
red dot + "Listening…", timer, live blue-teal waveform,
"Gemini · gemini-3.5-flash" chip, "Release ⌥ to transcribe" hint.
Must be implemented as a non-activating `NSPanel` so the target app keeps
focus and the paste target never changes.

## 02b-recording-window.png (in-window variant)

Same recording state rendered inside the main window instead of a HUD:
"Listening…" header + timer, full-width waveform, mic panel,
Stop and transcribe / Cancel, release + Esc hints, engine + elapsed footer.
Use only when the window is already open; a main window cannot be the
primary recording surface because dictation targets another app.
