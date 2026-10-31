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

## 03-recording-hud-compact-pill.png (subtle option A)

Voice-gated compact capsule (~140x28) at the bottom center: red dot plus six
blue-teal level bars, and nothing else — no timer, engine chip or release hint.
Appears only while voice activity is present and fades out after ~400 ms of
silence; still a non-activating, click-through panel.

## 04-recording-hud-breathing-dot.png (subtle option B)

A single ~20 pt red dot with a faint teal ring and halo at the bottom right
above the Dock. Diameter/opacity track microphone level; no panel, no
waveform, no text. Weakest "am I recording?" signal of the three.

## 05-recording-hud-edge-glow.png (subtle option C)

A thin (~3 pt) full-width glow hugging the bottom screen edge, blue-to-teal,
with bloom intensity tracking microphone level. Zero occlusion, but it needs
multi-display, fullscreen and notch checks before shipping.

## 06-siri-orb-top-right-light.png / 06b-siri-orb-top-right-dark.png (ambient option D)

Siri-like glowing sphere (~34 pt) floating top-right just below the menu bar,
inset from the right edge: warm amber-to-deep-orange monochrome gradient,
specular highlight, soft bloom and one or two concentric voice-level ripples.
Orange both distinguishes it from Siri's blue-purple orb and matches macOS's
orange microphone-in-use convention. `06` is over a light editor, `06b` over
a dark terminal — the HUD floats over whatever app is focused, so placement
must also stay clear of Notification banners.

## 07-amber-edge-aura-light.png and 07b-amber-edge-aura-light.png (ambient option E)

Warm amber aura hugging all four screen edges, audio-reactive: Apple
Intelligence's perimeter glow but orange instead of rainbow. `07` is the
first pass and much too strong; `07b` is the intended subtlety — a ~2 pt
hairline at low opacity with no tint on the content behind it.

## 08-amber-corner-bloom-top-right.png and 08b-amber-corner-bloom-top-right.png (ambient option F)

Soft amber bloom spilling from the top-right corner with a small voice-level
ring and no sphere at all, so it never reads as Siri. `08` is the first pass
and too large; `08b` is the intended ~90 pt spill.

## 09-liquid-glass-orb-light.png / 09b-liquid-glass-orb-dark.png (Liquid Glass orb)

Minimal Liquid Glass sphere top-right below the menu bar, macOS Tahoe 26
material: refractive glass, specular highlight, fresnel rim, faint chromatic
dispersion, tiny amber ember core pulsing with voice level. Rendered over a
light editor and a dark terminal. The model ignored the requested scale and
drew the sphere at ~1/8.5 and ~1/11.5 of screen width instead of 1/20.

## 09c-liquid-glass-orb-exact-1-20-dark.png / 09d-liquid-glass-orb-exact-1-20-light.png (exact scale)

Deterministic composites, not model renders: the sphere from `09b` is cropped
and pasted at exactly 69 px — 1/20 of the 1376 px draft width, i.e. 75.6 pt on
a 1512-pt-wide 14-inch MacBook — over the clean backgrounds in `10`/`10b`.
Placement is 48 px off the right edge, below the menu bar. `09d` therefore
shows the smoked-glass crop on light content; regenerate the light material
separately if the lighter refraction matters.

## 10-clean-light-bg.png / 10b-clean-dark-bg.png

Overlay-free light-editor and dark-terminal screenshots used as compositing
bases for `09c`/`09d`; keep free of any indicator, orb or panel.

## 11-amber-ember-hud-dark.png / 11b-amber-ember-hud-light.png (amber-ember full HUD)

The current 430x140 HUD re-colored to an amber-ember palette: smoked
charcoal-brown Liquid Glass panel, glowing ember-orange recording dot, warm
honey "Listening…" text, dim amber monospaced timer, amber-gradient waveform
with ember glow, warm engine chip and release hint. Low-brightness heat — no
blue, teal, red or purple. Rendered over a dark terminal and a light editor.
The dark panel stays readable on light content but reads heavier than the
current light-glass HUD.

## 11c-amber-ember-pill-dark.png (amber-ember compact pill)

The voice-gated 140x28 pill from option A re-colored: ember dot plus six
amber level bars inside smoked warm glass, no text, no timer, no hint.
