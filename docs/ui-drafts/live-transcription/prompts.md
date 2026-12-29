# Live-transcription HUD mockups — prompts

Generated with `gemini-3-pro-image` on Vertex AI (same recipe as [../prompts.md](../prompts.md)).
`projects/redhat-ai-analysis`, `locations/global`, `responseModalities: ["TEXT","IMAGE"]`, `imageConfig: aspectRatio 16:9, imageSize 2K`.
These are design references only; text is placeholder copy.

## 01-grow-inline.png

Grow inline — one taller card; label, 3 transcript lines, caret

```text
High-resolution macOS UI design mockup, 16:9 landscape. In the soft, out-of-focus background is a desktop: a warm-lit document window, blurred beyond legibility, cool gray-blue wallpaper at the edges; no menu bar, no dock, no other widgets. Floating above it, centered horizontally near the bottom with a soft dark drop shadow, is Echo's recording heads-up display.

The HUD is a wide rounded rectangle with 14px corner radius and a nearly opaque dark smoked-glass surface in deep warm brown #402A10, a subtle thin warm rim highlight along the top edge, and a soft real drop shadow. Typography is SF Pro, crisp and precisely spelled. Use only this palette: ember orange #E86A1F, amber #EE9733, amber honey #F4B45A, pale honey #F8D98C, cream #F7E9D2, muted tan #D2B58A, dark chip brown #4A3524. The recording waveform is a row of rounded vertical bars colored in a smooth amber-to-honey gradient.

Shared chrome, exactly as in Echo's current recording HUD: the top row has a small solid ember-orange dot then the title "Listening…" in cream semibold, with the monospaced elapsed timer "0:04" in muted tan aligned right. The footer row has a small rounded dark-brown chip reading "Gemini · gemini-3.5-flash" at left and the hint "Release right Option to transcribe" in muted tan at right. The HUD occupies roughly two thirds of the frame width. No watermark, no logo, no extra labels or icons.

VARIATION: the same card grows taller to hold the live transcript inline. Below the waveform add a small letter-spaced all-caps label "LIVE TRANSCRIPT" in muted tan, then three left-aligned lines of cream text at about 16pt, exactly:
"Today I want to talk about how we"
"can bring live transcription into Echo"
"without breaking the final transcript."
After the last word draw a thin vertical amber caret. Below the text, keep the usual footer row. The card is about 430 by 250 points: header, waveform, label, transcript block, footer — all inside one continuous dark glass card. Generous but compact padding, calm and legible.

```

## 02-transcript-tray.png

Transcript tray — current compact HUD + attached second glass tray below

```text
High-resolution macOS UI design mockup, 16:9 landscape. In the soft, out-of-focus background is a desktop: a warm-lit document window, blurred beyond legibility, cool gray-blue wallpaper at the edges; no menu bar, no dock, no other widgets. Floating above it, centered horizontally near the bottom with a soft dark drop shadow, is Echo's recording heads-up display.

The HUD is a wide rounded rectangle with 14px corner radius and a nearly opaque dark smoked-glass surface in deep warm brown #402A10, a subtle thin warm rim highlight along the top edge, and a soft real drop shadow. Typography is SF Pro, crisp and precisely spelled. Use only this palette: ember orange #E86A1F, amber #EE9733, amber honey #F4B45A, pale honey #F8D98C, cream #F7E9D2, muted tan #D2B58A, dark chip brown #4A3524. The recording waveform is a row of rounded vertical bars colored in a smooth amber-to-honey gradient.

Shared chrome, exactly as in Echo's current recording HUD: the top row has a small solid ember-orange dot then the title "Listening…" in cream semibold, with the monospaced elapsed timer "0:04" in muted tan aligned right. The footer row has a small rounded dark-brown chip reading "Gemini · gemini-3.5-flash" at left and the hint "Release right Option to transcribe" in muted tan at right. The HUD occupies roughly two thirds of the frame width. No watermark, no logo, no extra labels or icons.

VARIATION: two stacked glass cards. The top card is Echo's existing compact recording HUD, unchanged: header row with the orange dot, "Listening…" and "0:04", the amber waveform, and the bottom chip plus "Release right Option to transcribe". Directly below it, separated by a thin 8px gap and aligned to the same width, is a second smaller rounded dark glass tray (same brown #402A10, same 14px corner radius, soft shadow) holding only two left-aligned lines of cream live-transcript text at 15pt, exactly:
"so the live preview should stay display only"
"until the whole recording has been transcribed."
After the last word draw a thin vertical amber caret. The tray has no header, no footer, no buttons. The two cards read as one attached unit, like an expanding notification.

```

## 03-one-line-ticker.png

One-line ticker — one clipped transcript line inside a slightly taller HUD

```text
High-resolution macOS UI design mockup, 16:9 landscape. In the soft, out-of-focus background is a desktop: a warm-lit document window, blurred beyond legibility, cool gray-blue wallpaper at the edges; no menu bar, no dock, no other widgets. Floating above it, centered horizontally near the bottom with a soft dark drop shadow, is Echo's recording heads-up display.

The HUD is a wide rounded rectangle with 14px corner radius and a nearly opaque dark smoked-glass surface in deep warm brown #402A10, a subtle thin warm rim highlight along the top edge, and a soft real drop shadow. Typography is SF Pro, crisp and precisely spelled. Use only this palette: ember orange #E86A1F, amber #EE9733, amber honey #F4B45A, pale honey #F8D98C, cream #F7E9D2, muted tan #D2B58A, dark chip brown #4A3524. The recording waveform is a row of rounded vertical bars colored in a smooth amber-to-honey gradient.

Shared chrome, exactly as in Echo's current recording HUD: the top row has a small solid ember-orange dot then the title "Listening…" in cream semibold, with the monospaced elapsed timer "0:04" in muted tan aligned right. The footer row has a small rounded dark-brown chip reading "Gemini · gemini-3.5-flash" at left and the hint "Release right Option to transcribe" in muted tan at right. The HUD occupies roughly two thirds of the frame width. No watermark, no logo, no extra labels or icons.

VARIATION: the smallest footprint. The HUD is only slightly taller than the current one and keeps one single line of live transcript. Order inside the one dark glass card: (1) the usual header row with the ember dot, "Listening…", and "0:04"; (2) a single left-aligned line of cream text at 14pt that is clipped at the left edge with a leading ellipsis and ends with a thin amber caret, reading exactly: "…how live transcription should feel in the HUD"; (3) a slim, shorter amber waveform; (4) the usual chip and "Release right Option to transcribe" footer. No second line, no label. The card is about 430 by 178 points, compact and calm.

```

## 04-wide-split.png

Wide split — 700pt card, meter left, transcript right, footer full width

```text
High-resolution macOS UI design mockup, 16:9 landscape. In the soft, out-of-focus background is a desktop: a warm-lit document window, blurred beyond legibility, cool gray-blue wallpaper at the edges; no menu bar, no dock, no other widgets. Floating above it, centered horizontally near the bottom with a soft dark drop shadow, is Echo's recording heads-up display.

The HUD is a wide rounded rectangle with 14px corner radius and a nearly opaque dark smoked-glass surface in deep warm brown #402A10, a subtle thin warm rim highlight along the top edge, and a soft real drop shadow. Typography is SF Pro, crisp and precisely spelled. Use only this palette: ember orange #E86A1F, amber #EE9733, amber honey #F4B45A, pale honey #F8D98C, cream #F7E9D2, muted tan #D2B58A, dark chip brown #4A3524. The recording waveform is a row of rounded vertical bars colored in a smooth amber-to-honey gradient.

Shared chrome, exactly as in Echo's current recording HUD: the top row has a small solid ember-orange dot then the title "Listening…" in cream semibold, with the monospaced elapsed timer "0:04" in muted tan aligned right. The footer row has a small rounded dark-brown chip reading "Gemini · gemini-3.5-flash" at left and the hint "Release right Option to transcribe" in muted tan at right. The HUD occupies roughly two thirds of the frame width. No watermark, no logo, no extra labels or icons.

VARIATION: a wider, two-column HUD, about 700 by 168 points, same dark smoked glass and rounded corners. A thin vertical muted-tan hairline divides the card into a left meter column (about 40% width) and a right transcript column (about 60%). In the left column: the top row with the ember-orange dot, "Listening…" and the "0:04" timer, and below it the amber-to-honey waveform. In the right column: a small letter-spaced all-caps label "LIVE TRANSCRIPT" in muted tan, then three left-aligned cream lines at about 15pt, exactly:
"Add live transcription to the recording HUD,"
"but keep the one-shot transcript as"
"the single source of truth."
After the last word a thin vertical amber caret. Along the bottom of the whole card, spanning both columns, the usual footer: the chip "Gemini · gemini-3.5-flash" at left and "Release right Option to transcribe" at right.

```

## 05-caption-above.png

Caption above — unchanged compact HUD, chrome-free 2-line caption floats above

```text
High-resolution macOS UI design mockup, 16:9 landscape. In the soft, out-of-focus background is a desktop: a warm-lit document window, blurred beyond legibility, cool gray-blue wallpaper at the edges; no menu bar, no dock, no other widgets. Floating above it, centered horizontally near the bottom with a soft dark drop shadow, is Echo's recording heads-up display.

The HUD is a wide rounded rectangle with 14px corner radius and a nearly opaque dark smoked-glass surface in deep warm brown #402A10, a subtle thin warm rim highlight along the top edge, and a soft real drop shadow. Typography is SF Pro, crisp and precisely spelled. Use only this palette: ember orange #E86A1F, amber #EE9733, amber honey #F4B45A, pale honey #F8D98C, cream #F7E9D2, muted tan #D2B58A, dark chip brown #4A3524. The recording waveform is a row of rounded vertical bars colored in a smooth amber-to-honey gradient.

Shared chrome, exactly as in Echo's current recording HUD: the top row has a small solid ember-orange dot then the title "Listening…" in cream semibold, with the monospaced elapsed timer "0:04" in muted tan aligned right. The footer row has a small rounded dark-brown chip reading "Gemini · gemini-3.5-flash" at left and the hint "Release right Option to transcribe" in muted tan at right. The HUD occupies roughly two thirds of the frame width. No watermark, no logo, no extra labels or icons.

VARIATION: the recording HUD stays exactly Echo's current compact card — about 430 by 140 points with the header (ember dot, "Listening…", "0:04"), the amber waveform and the footer chip plus "Release right Option to transcribe". Floating just above it, with no card, no border, no fill and no chrome, are two lines of cream caption text at 16pt aligned to the HUD's left edge, over a very subtle soft dark scrim so they stay legible against the blurred desktop, like live subtitles. Text exactly:
"The recording is still transcribed in one shot."
"This is only a live preview."
After the last word draw a thin vertical amber caret. There is no label, no waveform on the captions, no buttons. A light 10px gap separates the caption from the HUD below.

```

## 06-split-25-75.png

Revised after review: same 430pt width, 25% waveform column / 75% transcript column, grows upward up to three lines, leading ellipsis when earlier text is hidden; header and footer stay full width.

```text
High-resolution macOS UI design mockup, 16:9 landscape. In the soft, out-of-focus background is a desktop: a warm-lit document window, blurred beyond legibility, cool gray-blue wallpaper at the edges; no menu bar, no dock, no other widgets. Floating above it, centered horizontally near the bottom with a soft dark drop shadow, is Echo's recording heads-up display.

The HUD is a rounded rectangle with 14px corner radius and a nearly opaque dark smoked-glass surface in deep warm brown #402A10, a subtle thin warm rim highlight along the top edge, and a soft real drop shadow. Typography is SF Pro, crisp and precisely spelled. Use only this palette: ember orange #E86A1F, amber #EE9733, amber honey #F4B45A, pale honey #F8D98C, cream #F7E9D2, muted tan #D2B58A, dark chip brown #4A3524. The recording waveform is a row of rounded vertical bars colored in a smooth amber-to-honey gradient. No watermark, no logo, no extra labels or icons.
VARIATION: after the first live transcript arrives, the compact recording HUD reflows into a narrow 25/75 split WITHOUT getting wider. The card has the same compact width as Echo's normal recording HUD (about 430 points wide) and only grows taller — roughly 430 by 200 points, an aspect ratio near 2.15 to 1. It is a compact card, not a wide banner.

Inside the one dark glass card, exactly three bands:

1. The top header row spans the full width, unchanged: a small solid ember-orange dot then the title "Listening…" in cream semibold at left, and the monospaced elapsed timer "0:04" in muted tan at far right.

2. The middle band is split left/right. The LEFT COLUMN is one quarter of the content width (25%): the amber-to-honey waveform is squeezed into a narrow column of about 10 rounded vertical bars, vertically centered in that column. The RIGHT COLUMN takes the remaining three quarters (75%): three left-aligned lines of cream live-transcript text at about 14pt, exactly:
"…so this is the part that only makes"
"sense when you hear the whole thing at"
"once, and then it clicks."
The first line starts with a leading ellipsis, because earlier transcript text has scrolled out of view; only the last three lines are visible. Draw a thin vertical amber caret right after the final period. No label above the text.

3. The footer row spans the full width, unchanged: a small rounded dark-brown chip reading "Gemini · gemini-3.5-flash" at left and the hint "Release right Option to transcribe" in muted tan at right.

This is NOT a wide 700-point card: the silhouette stays tall and narrow, similar in width to the compact HUD, only taller to fit the three lines of transcript. The split is clearly 25 percent waveform on the left and 75 percent text on the right.
```

## 07-split-25-75-borderless.png

Image-edit pass over 06: removes the vertical waveform/transcript divider and the header/footer separators; spacing alone defines the 25/75 columns.

```text
Edit this macOS HUD mockup image. Remove ALL thin divider borders inside the dark card: the vertical line between the waveform column and the transcript column, and the horizontal lines above and below the middle row (header separator and footer separator). The header, waveform, transcript and footer should sit directly on one continuous, uninterrupted dark warm-brown smoked-glass surface, with no hairlines, no separators, no borders, no outlines. Keep everything else exactly the same: same card size and rounded corners, same amber-ember palette, same header with the orange dot and "Listening…" and "0:04", same waveform in the left quarter, same three transcript lines on the right with the leading ellipsis and amber caret, same footer chip "Gemini · gemini-3.5-flash" and hint "Release right Option to transcribe", same blurred desktop background. No watermark. Text crisp and unchanged.```
