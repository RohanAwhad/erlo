# INT-022 — Warm amber-ember recording HUD palette

Version: **draft 4**. Status: **AWAITING_INDEPENDENT_REVIEW; not spec-approved.** This writer does not claim an
independent review, a reviewer verdict or `PASS`. Draft 4 revises the same canonical file after independent review r3
(PASS with two NITs); no second spec exists.

Canonical contract for this run: [docs/amber-ember-hud-spec.md](<docs/amber-ember-hud-spec.md>). This file is the only
spec created by this run.

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-022-amber-ember-hud
  branch: hai/INT-022-amber-ember-hud
  base_commit: ce27890a33b7802e8e2333fd5f1c129eb9e6601c
session_id: session-398e7722-754d-4bab-8b13-b109741f4370
```

Scope summary: this is one bounded visual change to the existing recording HUD. The HUD keeps its current
non-activating panel, geometry, controls, timing, data flow and idle state; every Echo-authored color inside it moves to
one shared, reusable warm amber-ember palette, and the `.hudWindow` vibrancy is pinned dark and covered by a **nearly
opaque** warm smoked tint (alpha 0.97) so the surface neither becomes a light frosted panel in light appearance nor
carries a blue, teal, red or purple backdrop hue in any appearance or over any backdrop (DEC-079). No layout, behaviour,
persistence, accessibility label, clipboard or network path is added. The change is implemented in the existing HUD file
plus one new offline test file; no new UI or recording feature is introduced.

Other intents' records are not modified by this specification: [spec.md](<spec.md>) is INT-009's contract (read here for
the HUD baseline, **INT-009 SD-007 (panel placement)** and the HUD colour clauses superseded in §2.5),
[docs/speak-with-echo-spec.md](<docs/speak-with-echo-spec.md>) is INT-006's,
[docs/clipboard-free-dictation-spec.md](<docs/clipboard-free-dictation-spec.md>) is INT-014's and
[docs/transcription-history-spec.md](<docs/transcription-history-spec.md>) is INT-018's. The amber-ember render studies
live only on branch `docs/hud-mockups` at commit `ea16e80`; they are read-only palette studies, not pixel contracts
(ASM-011). This branch's [docs/ui-drafts/](<docs/ui-drafts>) contains only the INT-009 drafts.

## 1. Purpose and non-goals

### 1.1 Purpose

Implement INT-022 in the shipped `RecordingHudController` HUD: one warm amber-ember language (ember-orange dot,
amber-to-honey waveform, warm off-white primary text, dim warm secondary text, dark nearly opaque smoked warm glass), no
blue/teal/red/purple in the authored surface or in any glass composite over any possible backdrop (DEC-079),
low-brightness glass, legibility over light documents, dark terminals, fullscreen video and both system appearance modes,
recording state legible without hue alone, and the same palette available to a later compact recording indicator.

### 1.2 Non-goals

- No compact pill or second recording indicator is built. Only the shared palette is reusable (INT-022 says "any later
  recording indicator"; the pill itself is future work).
- No layout/geometry change: panel stays 430 x 140 pt at bottom centre of the selected screen's visible frame, with the
  same clamping, z-order, borderless/nonactivating style, click-through and shadow.
- No timing or motion change: no animation, pulse, bloom animation, level-reactive glow or transition. The existing
  panel shadow (`hasShadow = true`) stays; no new glow/shadow is added (SD-008).
- No text, accessibility label, tooltip, identifier, control count or interaction change.
- No change to idle state (HUD hidden), setup/history windows, dictation logic, `DictationProjection`,
  `RecordingMeter.historyLimit`, sampling cadence, persistence or provider behaviour.
- No clipboard/pasteboard API addition, no live network/AI call, no new logging of user content.
- No image regeneration and no dependency on `docs/ui-drafts` geometry. The render's larger panel, ~48 bars, orb dot,
  `⌥` option glyph, chip border and sparkle are not copied (ASM-011).
- No README/SETUP rewrite: their current HUD description remains accurate. No other intent's spec, `.hai/state.yaml` or
  `docs/ui-drafts/` file is edited. `devlogs.md` gets one phase-level entry per the repo Done Checklist; it is not a
  user-facing documentation rewrite.
- No new surface translucency option, opacity setting or preference: DEC-079 fixes the near-opaque surface in code, not in
  configuration. The draft-1 10% translucent glass is not built.

## 2. Authority and traceability

### 2.1 Authority identity

The execution tree is the verified worktree above. At draft 1 the required verifier reported the same `worktree_root`,
branch and base commit with no source changes and the spec did not exist yet, so it was the only new file. At drafts 2 and 3 the
same verifier still reports the same identity and no source changes; the spec is untracked and remains the only new file
(all changes below are prospective). All commands in this document use that absolute worktree as cwd; the source checkout
is read-only.

Normative authority is `<worktree>/.hai/state.yaml`, SHA-256
`368d35060e75f0587762079084220a5fdea83ccff8ff1a19314007c38010b6d9`, snapshot `captured_through: seq-589` from
checkpoint commit `2eb760e` ("docs: checkpoint nearly-opaque HUD surface decision"). That checkpoint's
`snapshot.source_session` is the active conversation `session-398e7722-754d-4bab-8b13-b109741f4370`; the prior
checkpoint provenance is retained, not overwritten: draft 1 read SHA-256
`d9edfe8fd30760874340b7bfda45d4564c7d7b703f462873246d4af974743566`, `captured_through: seq-203`, from checkpoint session
`session-b265422c-ade6-4c2e-9e86-e23b6ff5a988`. The only authority delta between the two snapshots is INT-022's new H60
evidence and its DEC-079 child (§2.2); no other intent's records were changed for this revision.

### 2.2 Verbatim INT-022, H59, H60 and DEC-079

`human_approved.intents[]` entry **INT-022** (`scope: project`, `lifecycle: active`, `evidence: [H59, H60]`) states
verbatim:

> The recording HUD speaks one warm amber-ember visual language: an ember-orange recording dot, an amber-to-honey
> waveform gradient, warm off-white primary text and dim warm secondary text on smoked warm glass, at low brightness and
> with no blue, teal, red or purple in the recording surface; it stays legible over light documents, dark terminals,
> fullscreen video and both light and dark appearance modes, keeps the recording state distinguishable without relying on
> hue alone, reuses the same palette for any later recording indicator such as a compact pill, and leaves layout, timing,
> accessibility labels, behaviour and the idle state unchanged.

INT-022 now has exactly one decision child, **DEC-079** (`evidence: [H60]`), which is normative and states verbatim:

> The recording HUD surface is nearly opaque: no backdrop colour may show through enough to make the recording surface
> read as blue, teal, red or purple. The "no blue, teal, red or purple in the recording surface" rule therefore holds for
> every possible background, not only Echo-authored colours. The exact tint values and opacity remain agent-owned
> implementation detail.

Evidence record **H59** states verbatim:

> /hai-checkpoint-intent this as a new intent

Evidence record **H60** (`type: explicit_selection`, `actor: human`, `source_ref:
session-398e7722-754d-4bab-8b13-b109741f4370`) records `selections.hud_glass_opacity:
"1. Nearly opaque (Recommended)"` and `quote: 1. Nearly opaque (Recommended)`.

H59 is the human instruction that caused this intent to be checkpointed; it supports INT-022's provenance but is not a
normative requirement. H60 supports DEC-079 and is not a substitute trace. `R-005` traces to `INT-022` **and `DEC-079`**
(the near-opaque surface); every other `R-*` traces to `INT-022`. There is no `INS-*` child, and no decision/instruction
ID is invented. `H59` is not treated as a substitute trace.

### 2.3 Supporting context (not normative)

| ID | Use in this spec | Authority |
|---|---|---|
| RES-023 | Issue #9's requested palette and its owner-preferred render 11b. | Factual context only. |
| RES-024 | The whole palette surface is `RecordingHudController.swift`; three color sites plus `.hudWindow`; existing tests cannot assert color offline. | Factual context only. |
| RES-025 | Pixel measurements of render 11b (geometry, literal hexes, contrast failures). | Render study, not a pixel spec. |
| RES-026 | Renders are generative studies; issue #9's Current Behavior may describe the render. | Factual caution; the current-behaviour probe in §4.1 is the evidence actually used. |
| ASM-011 | Render geometry/bar count/orb/chip border are artifacts. | Soft assumption; see §8.1. |
| ASM-012 | Render's literal secondary hexes fail WCAG AA. | Soft assumption; resolved by SD-004/SD-006. |
| ASM-013 | "Shape, glow and motion" rendering does not exist yet. | Soft assumption; resolved by SD-008. |
| ASM-014 | Shipped HUD may already render dark via `.hudWindow`. | Soft and `unverified` (state status retained); §4.1's probe does not establish it on this toolchain. Not load-bearing: SD-005's pin + 0.97 tint guarantees R-007. |

### 2.4 Clause coverage

| INT-022 clause (fragment) | Implementing `R-*` |
|---|---|
| "one warm amber-ember visual language" | R-001 |
| "an ember-orange recording dot" | R-002 |
| "an amber-to-honey waveform gradient" | R-003 |
| "warm off-white primary text and dim warm secondary text on smoked warm glass" | R-004 |
| "at low brightness" | R-005 |
| "no blue, teal, red or purple in the recording surface" | R-005 (every authored colour, both glass composites and the glass composite over **every possible backdrop**, per DEC-079) |
| "stays legible over light documents, dark terminals, fullscreen video" | R-006 |
| "both light and dark appearance modes" | R-007 |
| "keeps the recording state distinguishable without relying on hue alone" | R-008 |
| "reuses the same palette for any later recording indicator such as a compact pill" | R-001 (shared palette; the pill is a non-goal) |
| "leaves layout ... unchanged" | R-009 |
| "leaves ... accessibility labels ... unchanged" | R-009 |
| "leaves ... timing, ... behaviour and the idle state unchanged" | R-010, R-011 |
| DEC-079 "nearly opaque ... every possible background, not only Echo-authored colours" | R-005 |

Every row is covered. No clause is implemented by a soft assumption alone. DEC-079 is what makes the strong reading of
"in the recording surface" binding; H60 supports it. §2.5 records the one cross-intent clause this change supersedes.

**Cross-intent trace.** [spec.md](<spec.md#L146>) R-003 (the committed approved visual direction, DEC-032/035/042) and
its [§4.2 HUD bullet](<spec.md#L193>) (red Listening indicator, blue–teal waveform; also [spec.md:117](<spec.md#L117>))
are the only clauses INT-022 supersedes, and only in their **HUD colour/material realization**; see §2.5. The rest of
INT-009's HUD contract stays in force and is verified here: 430 x 140 pt panel, nonactivating panel, no focus-taking
controls/editable fields, bottom-centre placement inside the visible frame with clamping, click-through, shadow and
**INT-009 SD-007 (panel placement)**. This intent does not edit `spec.md`.

### 2.5 Supersession of INT-009's HUD colour clauses

This subsection is the scoped override that the approved INT-009 contract requires; it does not amend `spec.md`.

1. **Superseded source.** [spec.md](<spec.md#L146>) **R-003** ("Setup and recording shall follow the committed approved
   visual direction; recording shall use the HUD, not the main-window variant") and its
   [§4.2 HUD bullet](<spec.md#L193>) ("red Listening indicator ... live blue–teal waveform") — repeated as "live metered
   blue–teal bars" at [spec.md:117](<spec.md#L117>) — specify the HUD's red dot and blue–teal waveform.
2. **What INT-022 supersedes.** Only the HUD **colour and material realization** of INT-009 R-003/§4.2: the red
   Listening dot becomes ember `#E86A1F` (R-002), the blue–teal waveform becomes the amber-to-honey gradient (R-003), and
   the appearance-adaptive frosted glass becomes the dark-pinned, nearly opaque warm smoked surface (R-004/R-005/R-007,
   SD-005). Nothing else in INT-009 R-003's visual direction is changed: the HUD is still the selected recording surface.
3. **What INT-022 preserves.** Every other INT-009 HUD clause remains binding and is verified by R-009/T-006: 430 x 140 pt
   panel; nonactivating, borderless, non-key/non-main panel; no focus-taking buttons, editable fields or new controls;
   bottom-centre placement inside the selected screen's visible frame with clamping; click-through
   (`ignoresMouseEvents`); panel shadow; **INT-009 SD-007 (panel placement)**, qualified here as the panel-placement
   decision, not this spec's SD-007 hue/brightness predicate. INT-009's "uses the selected HUD direction without copying
   the speech panel's key acquisition" is likewise preserved.
4. **Other specs' "unchanged"/"preserved" wording.** [docs/clipboard-free-dictation-spec.md](<docs/clipboard-free-dictation-spec.md#L230>)
   R-008 and [docs/transcription-history-spec.md](<docs/transcription-history-spec.md#L164>) R-011 preserve the HUD's
   **behaviour and presence** (nonactivating recording feedback, the same panel, no Speak UI, no clipboard path). They do
   not freeze the palette; this spec supersedes only the HUD colour/material realization, in this branch, without editing
   either file.
5. **No weakened existing test.** No existing test encodes the old palette:
   `grep -rn "NSColor\|systemRed\|systemBlue\|systemTeal\|secondaryLabelColor\|labelColor" Tests/EchoTests/*.swift`
   returns **0** matches (re-run at draft 2). Therefore no expected value is changed, deleted, skipped or re-pointed.
   The legitimate assertion changes to existing tests are: **none**. All new assertions live in the new
   `RecordingHudPaletteTests` suite; §11.4 permits adding assertions elsewhere but this spec needs no edit to an existing
   expected value. This resolves reviewer finding SR1-002.

## 3. Normative requirements

Only these statements are normative product requirements. Agent-owned choices that realize them are the `SD-*` entries
in §8.2. Every `R-*` trace is `INT-022` except `R-005`, whose near-opaque-surface clause also traces to `DEC-079`
(supported by `H60`); `H59` supports the intent record but is not an independent trace. `R-011` is an invariant derived
from INT-022's "behaviour ... unchanged" plus repo policy, not a new human clause.

| ID | Normative requirement | Trace | Verification |
|---|---|---|---|
| R-001 | The recording HUD shall use one warm amber-ember palette: every Echo-authored color rendered by the HUD (dot, waveform, text, chip and glass tint) shall resolve from a single shared palette definition, and that same definition shall be the one a later recording indicator can reuse. No HUD color site shall retain an independent system accent color; the system material and panel shadow are not palette colors. | INT-022 | T-001, T-005; SD-001 |
| R-002 | The recording dot shall be ember-orange and shall remain the existing leading `●` glyph of the existing "Listening…" label. It shall not become a separate view, orb, glow, larger shape or layout element. | INT-022 | T-005; SD-002 |
| R-003 | The waveform shall draw its existing bars with an amber-to-honey gradient from the shared palette, with no shadow, bloom or new drawing pass. | INT-022 | T-003, T-004; SD-003 |
| R-004 | Primary text shall be warm off-white and secondary text dim warm, on a smoked warm glass surface. The title and engine-chip text shall be primary; the elapsed timer and release hint shall be secondary; the chip background shall be the warm chip fill, not a system-label tint. | INT-022 | T-001, T-002, T-005; SD-004, SD-005 |
| R-005 | The glass surface shall satisfy the warm-band, low-brightness and channel-order predicate (this spec's SD-007) for **every possible blurred backdrop**, not only Echo-authored colours or neutral composites: no composite may read blue, teal, red or purple, and the surface must stay low brightness. The same predicate shall hold for every authored palette colour, every modeled glass/chip composite and the waveform gradient; near-white text and the small ember/waveform marks are bounded separately (SD-007) rather than treated as surfaces. The exact tint and opacity are agent-owned (SD-005) and are chosen so this holds with margin. | INT-022, DEC-079 | T-001, T-003, T-004, T-007; SD-005, SD-006, SD-007 |
| R-006 | The HUD shall remain legible over a light document, a dark terminal and fullscreen video, including the lightest and darkest modeled glass composites: primary text at least 7:1, secondary text at least 4.5:1, and chip text at least 4.5:1. | INT-022 | T-002; SD-005, SD-006 |
| R-007 | The HUD shall present the same smoked warm surface and the same palette in both light and dark system appearance modes; it shall not revert to a light/adaptive frosted panel in light appearance. | INT-022 | T-005; MV-001, MV-004; SD-005 |
| R-008 | The recording state shall remain distinguishable without hue: the existing "Listening…" text, live level bars, elapsed timer, engine label and release hint shall remain present and functional, and no new cue that changes layout or timing shall be added. | INT-022 | T-005, T-006; MV-001, MV-002; SD-008 |
| R-009 | Layout, geometry, panel size/position/clamping, z-order, borderless nonactivating style, click-through, panel shadow, text strings, font sizes, control count, identifiers, tooltips and accessibility labels shall remain unchanged. | INT-022 | T-006; SD-001, SD-005 |
| R-010 | Timing, motion, data flow, persistence, dictation behaviour and the idle state (HUD hidden) shall remain unchanged. No new animation, pulse, bloom animation, level-reactive glow or transition shall be introduced. Any static addition shall not change geometry, timing or motion. | INT-022 | T-005, T-006; existing HUD suites; SD-005, SD-008 |
| R-011 | The change shall add no new side effects: no pasteboard/clipboard API site, no live network or AI call, no persisted state or configuration key, and no logging of user content. This is an invariant derived from INT-022's "leaves ... behaviour ... unchanged" and the repo's clipboard/logging policy, not a new human clause; its measurable realization is SD-010. | INT-022 ("behaviour ... unchanged") | T-006; PasteboardInvariantTests; UC-010; SD-009, SD-010 |

## 4. Architecture and component boundaries

### 4.1 Current behaviour (verified)

The shipped code is [RecordingHudController.swift](<Sources/superwhisper/UI/RecordingHudController.swift#L1-L182>).
Verified facts:

| Area | Current shipped behaviour |
|---|---|
| Panel | 430 x 140 pt `NSPanel`, `[.borderless, .nonactivatingPanel]`, floating level, `hidesOnDeactivate = false`, `becomesKeyOnlyIfNeeded = true`, `ignoresMouseEvents = true`, clear background, `hasShadow = true`, `[.canJoinAllSpaces, .fullScreenAuxiliary]`; positioned at bottom centre of `(NSScreen.main ?? NSScreen.screens.first)`'s visible frame and clamped. |
| Glass | `NSVisualEffectView` material `.hudWindow`, blending `.behindWindow`, state `.active`, corner radius 14, masks to bounds, identifier `recording-hud`. No `appearance` is set. |
| Title | `NSTextField(labelWithString: "● Listening…")`, 18 pt semibold; only the first glyph is recolored `.systemRed`; the rest uses the default `labelColor`. Accessibility label `Recording: listening`. |
| Timer | 18 pt `.monospacedDigitSystemFont(weight: .regular)`, `.secondaryLabelColor`, identifier `recording-elapsed`, accessibility label `Recording elapsed time`. |
| Engine chip | Plain `NSView`, corner radius 9, layer background `labelColor` at 8% alpha; `engineLabel` 11 pt medium, default `labelColor`, truncating tail, compression resistance low; no chip identifier; accessibility label `Pinned recording engine and model`. `engineLabel.toolTip` is **`nil` at construction**; every `render` re-sets it to the current `recording.engineLabel`, so it tracks a changed label. |
| Hint | 10 pt `NSTextField(labelWithString: "Release right Option to transcribe")`, `.secondaryLabelColor`, identifier `recording-release-hint`, accessibility label equal to its string. |
| Waveform | `RecordingWaveformView`, 48 pt high, `RecordingMeter.historyLimit == 40` bars, width `max(1, 0.55 * step)`, height `max(3, level * bounds.height)`, rounded caps, centered vertically; color is `NSColor.systemBlue.blended(withFraction: index/(count-1), of: .systemTeal)`; no shadow, bloom, animation or level-reactive glow. Accessibility label `Live microphone levels`. |
| Idle | `hide()` clears `levels` and hides the panel; `render` with no recording calls `hide()`. No other idle surface. |

**ASM-014 resolution — the shipped material is not guaranteed dark.** Code inspection alone proves only that the
material is `.hudWindow` and that Echo never pins an appearance. An offscreen AppKit probe on the current toolchain
(Swift 6.2.3, macOS 26 arm64, no screen capture and no recording) showed:

- an unpinned `.hudWindow` effect view resolves `NSAppearanceNameVibrantLight` under Aqua and
  `NSAppearanceNameVibrantDark` under Dark Aqua;
- the reviewer-reproduced cached material fills were approximately **0.774** gray in Aqua and **0.440** gray in Dark
  Aqua; pinning `appearance = NSAppearance(named: .darkAqua)` produced **0.440** in both system appearances. The
  draft-1 "0.37" fill was not reproduced and is withdrawn;
- the dynamic `labelColor` resolves dark in vibrant light and light in vibrant dark, so the current title/timer/hint
  follow system appearance even though the HUD material is a HUD material.

Probe shape: construct an `NSVisualEffectView` with `.hudWindow` / `.behindWindow` / `.active`, resolve its
`effectiveAppearance`, then `bitmapImageRepForCachingDisplay` and sample the cached fill under Aqua and Dark Aqua;
repeat with `appearance = NSAppearance(named: .darkAqua)`. A second run placed the effect view over a white-backed
view in an offscreen panel (`.withinWindow` and `.behindWindow`) and again sampled the cached fill. No screen capture,
TCC prompt, microphone or recording was used.

Therefore the premise "the shipped HUD already renders dark through `.hudWindow`" is **not established** on this
toolchain; ASM-014 remains **`unverified`**, not falsified. The verified current behaviour is an appearance-adaptive
frosted HUD: light-ish in light appearance and dark-ish in dark appearance. Issue #9's "light frosted panel" line may
therefore describe the running build in light appearance; RES-026's "render, not build" caution is retained as a caution
but is not used as evidence. This does not change the implementation: INT-022 requires a dark warm, nearly opaque surface
in both modes, so SD-005 pins dark and overlays the warm tint regardless of what the material's default is. The material
default is **not load-bearing for any `R-*`**: even an unpinned light material contributes at most 3% to the composite.
If another OS version renders `.hudWindow` dark already, the pinned tint still produces the required surface and the delta
is smaller.

The probe is an approximation, not a pixel contract: the window-server blur/material is not deterministic offscreen, and
no test asserts its pixels. The contrast model in §5.2 bounds the material's output between black and white, which is
conservative for any backdrop and any OS version; the all-backdrop proof in §5.3/T-007 is stronger and does not depend on
the probe at all.

### 4.2 Patch surface

| Path | Change |
|---|---|
| [Sources/superwhisper/UI/RecordingHudController.swift](<Sources/superwhisper/UI/RecordingHudController.swift>) | Add `RGB8`, `@MainActor enum RecordingHudPalette`, and the passive `RecordingHudGlassTintView` at file scope; pin the effect view to `.darkAqua`; add the tint below the existing stack; replace the title/dot, timer, hint, engine-chip and waveform color sites with palette values. Extract the existing placement math into the pure `hudFrame(in:)` / internal `positionPanel(in:)` seam (identical geometry, no behaviour change) so R-009 is executable offline. No other logic changes. |
| [Tests/EchoTests/RecordingHudPaletteTests.swift](<Tests/EchoTests/RecordingHudPaletteTests.swift>) | New offline `OfflineTestCase` suite: palette constants/predicates, all-backdrop conformance, contrast model, gradient, offscreen waveform pixels, HUD consumer wiring and preservation assertions. |
| [docs/amber-ember-hud-spec.md](<docs/amber-ember-hud-spec.md>) | This contract only. |
| [devlogs.md](<devlogs.md>) | One phase-level entry after implementation, per the repo Done Checklist. No user-facing documentation rewrite. |

The palette lives in the existing HUD file rather than a new file: this is the smallest patch, the type is module-internal
so a future pill can consume it without moving code, and extraction to `RecordingHudPalette.swift` later would be a
mechanical move with no value changes. The `hudFrame(in:)` extraction moves the five existing lines of placement
arithmetic behind a pure function with the same constants (430 x 140, bottom-centre, `visible.minY + 28`, `min(...)`
clamping); the panel's rendered frame is unchanged. No `Package.swift`, `DictationController.swift`,
`AppDelegate.swift`, `RecordingMeter`, state file, other spec or UI draft is touched.

### 4.3 What must not change

- Panel content size 430 x 140, position/clamping, z-order, style mask, floating level, `ignoresMouseEvents`,
  `hasShadow`, collection behaviour, `isOpaque`, background color.
- Stack rows, spacing (10/12), insets (16/14), waveform height 48, chip padding, fonts, line-break and compression
  priorities; no new stack view or control.
- The six existing identifiers, all accessibility labels/tooltips, the four label strings and the engine label's
  truncation/tooltip behavior.
- Recording projection/render/hide logic, `RecordingMeter.historyLimit`, 20 Hz sampling and all timing.
- Dictation, transcription, output, history, setup, login and idle-state code.

## 5. Data model, I/O contracts and state ownership

### 5.1 Palette values and state

This section defines the agent-owned palette/material values (SD-001…SD-007); SD-008…SD-010 are cross-cutting choices
recorded in §8.2. They are not additional human requirements. All colors are authored in sRGB with the exact 8-bit values
below; `NSColor` is created with `NSColor(srgbRed:green:blue:alpha:)`, never from display-P3 or a system dynamic color.

| Palette symbol | Hex | Alpha | Role |
|---|---|---|---|
| `smokedGlassTint` | `#402A10` | 0.97 | Nearly opaque passive tint over the `.hudWindow` material |
| `emberDot` | `#E86A1F` | 1.0 | Existing leading `●` glyph |
| `waveformAmber` | `#EE9733` | 1.0 | Waveform stop at fraction 0.0 |
| `waveformAmberHoney` | `#F4B45A` | 1.0 | Waveform stop at fraction 0.5 |
| `waveformHoney` | `#F8D98C` | 1.0 | Waveform stop at fraction 1.0 |
| `primaryText` | `#F7E9D2` | 1.0 | Title and engine-chip text |
| `secondaryText` | `#D2B58A` | 1.0 | Timer and release hint |
| `chipFill` | `#4A3524` | 0.62 | Engine-chip background over the glass |

**What "nearly opaque" means in the shipped view (DEC-079).** The tint is composited at alpha 0.97 over the
`.hudWindow` material, so the material's blurred output contributes **at most 3%** (`1 - alpha`; at most 7.65 of 255 per
channel). The backdrop is effectively invisible as colour: over the whole `[0,255]^3` backdrop space the composite stays
in a tight warm box of R 62-70, G 41-48, B 16-23 (§5.3), a maximum channel variation of 8; a saturated blue video frame
can no longer make the surface read blue/teal/red/purple. "Smoked warm glass" is satisfied as a **dark, nearly opaque
smoked surface** with a small residual material translucency, not as the draft-1 10% translucent wash. The material and
pin are kept because they provide the smoked texture and the appearance invariance (R-007); they are not load-bearing for
the hue guarantee.

The palette is immutable static data. There is no persisted state, no config key, no preference, no cache and no new
transient application state. The only new view is a passive tint (`RecordingHudGlassTintView`) constrained to the
effect view's bounds; it is not a control, has no identifier/label, is not focusable, and does not participate in
layout of the existing stack. The mutable HUD state remains the existing `isPresented`, the four label strings and
`RecordingWaveformView.levels`; no new mutable state is introduced.

### 5.2 Contrast model and exact ratios

The model is deliberately simple and reproducible; it is not a claim about window-server blur pixels.

- Channel values `C` are 8-bit sRGB in `[0, 255]`.
- `relativeLuminance(RGB)` uses the WCAG 2.x formula:
  `c = C / 255`; `c' = c / 12.92` when `c <= 0.04045`, otherwise `((c + 0.055) / 1.055)^2.4`;
  `L = 0.2126 * R' + 0.7152 * G' + 0.0722 * B'`.
- `contrastRatio(a, b) = (max(La, Lb) + 0.05) / (min(La, Lb) + 0.05)`.
- Alpha compositing is per 8-bit channel in encoded sRGB:
  `round(alpha * top + (1 - alpha) * bottom)`, with halves rounded away from zero (the same rounding measured from
  AppKit's offscreen compositing to within 1/255 per channel).
- The glass is modeled at alpha 0.97 over the two extreme backdrops `#FFFFFF` (lightest possible blurred backdrop) and
  `#000000` (darkest), then the chip is modeled over each glass composite. Because the per-channel composite and the
  WCAG luminance are monotone non-decreasing in each backdrop channel, no intermediate backdrop can produce a glass
  luminance outside `[0.026474, 0.034779]`, so these two composites bound every possible backdrop for legibility. The
  hue/brightness proof for **every** backdrop is separate and exhaustive (§5.3, T-007).

| Modeled surface | Composition | Hex | Luminance |
|---|---|---|---|
| Glass over white | tint 0.97 over `#FFFFFF` | `#463017` | 0.034779 |
| Glass over black | tint 0.97 over `#000000` | `#3E2910` | 0.026474 |
| Chip over white | chip fill 0.62 over glass-over-white | `#48331F` | 0.038443 |
| Chip over black | chip fill 0.62 over glass-over-black | `#45301C` | 0.034630 |

| Role | Foreground | Modeled background | Ratio | Threshold |
|---|---|---|---|---|
| Primary text | `#F7E9D2` | glass over white `#463017` (lightest) | **10.3452** | ≥ 7:1 |
| Primary text | `#F7E9D2` | glass over black `#3E2910` (darkest) | **11.4686** | ≥ 7:1 |
| Secondary text | `#D2B58A` | glass over white `#463017` | **6.3205** | ≥ 4.5:1 |
| Secondary text | `#D2B58A` | glass over black `#3E2910` | **7.0069** | ≥ 4.5:1 |
| Chip text (primary) | `#F7E9D2` | chip over white `#48331F` | **9.9166** | ≥ 4.5:1 |
| Chip text (primary) | `#F7E9D2` | chip over black `#45301C` | **10.3634** | ≥ 4.5:1 |
| Ember dot (non-text, SD quality) | `#E86A1F` | glass over white `#463017` | **3.8409** | ≥ 3:1 |
| Ember dot (non-text, SD quality) | `#E86A1F` | glass over black `#3E2910` | **4.2580** | ≥ 3:1 |
| Waveform amber stop (non-text, SD quality) | `#EE9733` | glass over white `#463017` | **5.3727** | ≥ 3:1 |
| Waveform amber stop (non-text, SD quality) | `#EE9733` | glass over black `#3E2910` | **5.9562** | ≥ 3:1 |
| Waveform amber-honey stop (non-text, SD quality) | `#F4B45A` | glass over white `#463017` | **6.7958** | ≥ 3:1 |
| Waveform amber-honey stop (non-text, SD quality) | `#F4B45A` | glass over black `#3E2910` | **7.5338** | ≥ 3:1 |
| Waveform honey stop (non-text, SD quality) | `#F8D98C` | glass over white `#463017` | **9.0206** | ≥ 3:1 |
| Waveform honey stop (non-text, SD quality) | `#F8D98C` | glass over black `#3E2910` | **10.0002** | ≥ 3:1 |

Among the gradient stops the lowest contrast is `waveformAmber` (the ember dot is lower still at **3.8409**); the honey
stop is the highest. These non-text ratios are SD quality
targets, not additional human thresholds. `T-002` recomputes **all fourteen** published ratios above from the palette
constants with this formula and asserts every 4-decimal value to `accuracy: 0.0005` before asserting the thresholds;
`T-003` re-asserts the six waveform-stop rows. The table is therefore exactly reproducible for every published value.

Draft 1's 0.90-tint model is withdrawn. For the record, its honey-over-black ratio recomputed to **12.8373**, not the
published 12.8370 (reviewer finding SR1-004, a 0.00034 4-dp error below its own assertion tolerance); no draft-1 composite
or ratio is a current value. The current model's honey-over-black ratio is **10.0002**.

### 5.3 Warm-band and low-brightness predicate (this spec's SD-007)

For every authored palette color, every modeled surface composite, every glass composite over a backdrop, and 101 evenly
spaced waveform-gradient samples:

1. HSB hue is inside the closed interval **18°…55°**. A color with `max(R,G,B) == min(R,G,B)` has hue 0 by definition
   and fails. The lower bound excludes the red family (hue 0/360 through orange-red below 18°); the upper bound excludes
   yellow-green, green, teal, blue and purple above 55°. This is intentionally stricter than "no blue, teal, red or
   purple" so the result is unambiguously warm.
2. `R > G > B` strictly. This is a cheap explicit channel-order invariant: for any non-achromatic color whose hue is in
   `[18°, 55°]`, `max(R,G,B)` is `R` and the hue formula already implies `R > G > B`, so this rule is implied by rule 1
   and is kept as belt-and-braces, not as the rule that rejects gray. Neutral gray fails rule 1 (hue 0), not rule 2.
3. `max(R,G,B) <= 0xF8` (248). This bounds near-white text and accents so no channel reaches pure 255 and no gray/white
   surface is possible.
4. For area fills only — `smokedGlassTint`, `chipFill`, both glass composites, both chip composites and every
   glass-over-backdrop composite — HSB brightness `max(R,G,B) / 255 <= 0.35` (max channel <= 89 = `0x59`). The "low
   brightness" clause is applied to the glass and chip surfaces, not to text or the small ember/waveform marks:
   legibility requires near-white text, and the accent marks are bright marks on a low-brightness surface.

**Every-backdrop conformance (DEC-079, R-005).** The tint is `#402A10` at alpha 0.97. For every possible blurred backdrop
`b` in `[0,255]^3`, the composite is `round(0.97 * tint + 0.03 * b)` per channel. Because each channel is affine in `b`,
the set of composites is the box **R 62-70, G 41-48, B 16-23**; every one of those integer triples is achievable by an
independent backdrop channel, so checking the box is exhaustive. On that box:

- **minimum hue 22.9787°** at composite `#462917` (70, 41, 23), reached by backdrop `(255, 0, 255)` — margin 4.9787° above
  the 18° band edge and 2.9787° above the 20° test threshold;
- **maximum hue 41.7391°** at composite `#3E3010` (62, 48, 16), reached by backdrop `(0, 255, 0)` — 13.2609° below the
  55° edge and 11.2609° below the 53° test threshold;
- `R > G > B` everywhere with minimum gaps `R - G >= 14` and `G - B >= 18`;
- **maximum channel 70**, so the area-fill brightness rule holds with 19 to spare;
- therefore no backdrop can introduce a blue, teal, red or purple reading, and no composite can exceed the low-brightness
  limit. The continuous-space worst case is a corner of the composite box: a linear-fractional hue has its extrema at
  box vertices, so the 8 backdrop corners bound the continuous box — the unrounded corners are 22.64° (min) and 42.36°
  (max), and the 8-bit rounded extrema asserted below are 22.9787° and 41.7391°. The draft-2 audit also enumerated all
  **256^3** integer backdrops with **0 violations**, and T-007 enumerates the deterministic 16-value grid (0, 17, …, 238,
  255; 16^3 = 4096 points, which includes all 8 corners) and asserts these published extrema.

The chip is modeled over the glass extremes in §5.2; the chip composite is affine in the glass colour, so over the glass
box R 62-70 / G 41-48 / B 16-23 its channels lie in the box **R 69-72, G 48-51, B 28-31**. That box's hue extrema are
**24.8780°** at (72, 48, 31) and **33.6585°** at (69, 51, 28), with max channel 72 and minimum gaps `R - G >= 18`,
`G - B >= 17`, so every chip-over-backdrop composite also passes rules 1-4. Exact published values: glass-white
`#463017`, glass-black `#3E2910`, chip-white `#48331F`, chip-black `#45301C`; all four pass rules 1-4 (hues 31.91°, 32.61°,
29.27°, 29.27°; max channels 70, 62, 72, 69).

No saturation floor is imposed: warm off-white `#F7E9D2` has saturation 0.15, so a floor such as 0.25 would reject the
required primary text. Warmth is enforced by hue + the explicit channel order instead.

Negative controls that must be rejected: `#FF0000` (red), `#FF3B30` (system red family), `#0000FF` (blue), `#008080`
(teal), `#800080` (purple), `#808080` (neutral gray, equal channels) and `#FFFFFF` (channel bound). Controls that isolate
one rule: `#170702` has hue 14.29° while passing channel order, channel bound and (non-area) brightness, so it isolates
rule 1; `#E8C080` is warm (hue 36.92°) with `R > G > B` and max channel 232, but fails the area-fill brightness rule, so
it isolates rule 4; `#FFF0E0` is warm with `R > G > B` but fails rule 3 with max channel 255. The strict-order rule has no
isolating failure because it is implied by rule 1 (see above); T-001 calls the channel-order predicate directly to prove
the invariant. Positive controls are every value in §5.1, the four composites in §5.2, every backdrop-grid composite in
T-007 and the 101 waveform samples.

### 5.4 State ownership

`RecordingHudPalette` owns only color constants and pure derivations. `RecordingHudController` continues to own its
panel/labels/waveform and `isPresented`; `RecordingWaveformView` continues to own `levels`; `DictationProjection` and
`RecordingMeter` are untouched. The tint view owns no state beyond its layer color. No palette, text or chip color is
derived from `NSColor.labelColor`, `secondaryLabelColor`, `systemRed`, `systemBlue`, `systemTeal` or the current
appearance at runtime; the system material and shadow keep their AppKit-provided rendering.

The existing I/O boundary is unchanged: `render(_ projection: DictationProjection)` consumes the same projection and
calls the same injected `show`/`hide` closures; `RecordingWaveformView.levels: [Float]` remains the only waveform input.
The new palette functions are pure: `color(RGB8, alpha) -> NSColor`, `waveformColor(at: CGFloat) -> NSColor`,
`composite(RGB8, alpha, over: RGB8) -> RGB8`, `relativeLuminance`/`contrastRatio` returning `Double`, and `hue` returning
`Double` with `isWarm`/`isLowBrightness` returning `Bool`; the bounds `warmHueLowerBound`, `warmHueUpperBound`,
`surfaceHueMargin`, `surfaceBrightnessLimit` and `channelLimit` are static constants. They perform no I/O, throw no
errors and cannot fail; non-finite fraction/alpha maps to 0 and component values are clamped to `0...255`/`0...1` as §7
states. No persisted state, config key, callback or transient app state is added.

## 6. Flows

- **F-001 — Recording starts and the HUD shows (R-001…R-010).** Existing right-Option down/actor recorder success
  produces the existing `DictationProjection`. `render` updates timer/engine/levels and shows the panel exactly when it
  did before. The palette is already applied to the static views; the waveform redraw uses the new gradient. No new
  callback, timer, animation or activation is introduced; the external paste target retains focus.
- **F-002 — Recording ends and the HUD hides (R-009…R-011).** Existing transcribing/idle projection calls `hide()`:
  `levels` is cleared and the panel orders out. The tint and palette remain dormant with the panel; idle state is
  unchanged and no new state is persisted.
- **F-003 — System appearance switches mid-recording (R-007, R-009).** Aqua ↔ Dark Aqua changes the app's appearance, but
  the effect view is pinned to `.darkAqua` and every text/accent color is explicit sRGB; the glass remains smoked, the
  stack does not re-layout, the panel is not re-presented and the recording continues. The only system-styled surface
  left is the panel shadow, outside the recording surface.
- **F-004 — Backdrop changes under the HUD (R-005, R-006).** A light document, dark terminal or fullscreen video changes
  the material's blurred backdrop. The 97% tint dominates: every composite over the full `[0,255]^3` backdrop space lands
  in the warm box R 62-70 / G 41-48 / B 16-23 (§5.3), so no backdrop can introduce a cool hue, and the modeled
  lightest/darkest composites in §5.2 bound the legibility ratios. Only the residual 3% material luminance varies; no code
  path runs and no re-render is required beyond the existing 20 Hz level updates.

## 7. Interface sketch

The names below are the contract names used by the automated tests. They are module-internal (`@testable import Echo`
only); no public API is added.

```swift
struct RGB8: Equatable, Sendable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8
    init(_ red: UInt8, _ green: UInt8, _ blue: UInt8)
    var hex: UInt32 { get }
}

@MainActor
enum RecordingHudPalette {
    static let smokedGlassTint: RGB8          // 0x402A10
    static let smokedGlassTintAlpha: CGFloat  // 0.97
    static let emberDot: RGB8                 // 0xE86A1F
    static let waveformAmber: RGB8            // 0xEE9733
    static let waveformAmberHoney: RGB8       // 0xF4B45A
    static let waveformHoney: RGB8            // 0xF8D98C
    static let primaryText: RGB8              // 0xF7E9D2
    static let secondaryText: RGB8            // 0xD2B58A
    static let chipFill: RGB8                 // 0x4A3524
    static let chipFillAlpha: CGFloat         // 0.62
    static let warmHueLowerBound: Double      // 18
    static let warmHueUpperBound: Double      // 55
    static let surfaceHueMargin: Double       // 2.0
    static let surfaceBrightnessLimit: Double // 0.35
    static let channelLimit: UInt8            // 0xF8

    static func color(_ rgb: RGB8, alpha: CGFloat = 1) -> NSColor
    static func waveformColor(at fraction: CGFloat) -> NSColor
    static func composite(_ top: RGB8, alpha: CGFloat, over bottom: RGB8) -> RGB8
    static func relativeLuminance(_ rgb: RGB8) -> Double
    static func contrastRatio(_ foreground: RGB8, _ background: RGB8) -> Double
    static func hue(of rgb: RGB8) -> Double
    static func isWarm(_ rgb: RGB8) -> Bool
    static func isLowBrightness(_ rgb: RGB8) -> Bool
}

@MainActor
final class RecordingHudGlassTintView: NSView {
    // Initial layer background = color(smokedGlassTint, alpha: smokedGlassTintAlpha)
    // No identifier, no accessibility label, no control behavior.
}

@MainActor
extension RecordingHudController {
    // Pure placement seam extracted from positionPanel(); identical geometry.
    static func hudFrame(in visibleFrame: NSRect) -> NSRect
    func positionPanel(in visibleFrame: NSRect)
}
```

Representative consumer changes in `RecordingHudController.setupUI` (no logic changes elsewhere):

```swift
background.appearance = NSAppearance(named: .darkAqua)
let tint = RecordingHudGlassTintView()
tint.translatesAutoresizingMaskIntoConstraints = false
background.addSubview(tint)   // added before the existing column, so the tint stays below the stack
NSLayoutConstraint.activate([
    tint.leadingAnchor.constraint(equalTo: background.leadingAnchor),
    tint.trailingAnchor.constraint(equalTo: background.trailingAnchor),
    tint.topAnchor.constraint(equalTo: background.topAnchor),
    tint.bottomAnchor.constraint(equalTo: background.bottomAnchor),
])

let title = NSMutableAttributedString(
    string: "● Listening…",
    attributes: [.foregroundColor: RecordingHudPalette.color(RecordingHudPalette.primaryText)]
)
title.addAttribute(.foregroundColor, value: RecordingHudPalette.color(RecordingHudPalette.emberDot),
                   range: NSRange(location: 0, length: 1))
timerLabel.textColor = RecordingHudPalette.color(RecordingHudPalette.secondaryText)
hint.textColor = RecordingHudPalette.color(RecordingHudPalette.secondaryText)
engineLabel.textColor = RecordingHudPalette.color(RecordingHudPalette.primaryText)
chip.layer?.backgroundColor = RecordingHudPalette.color(
    RecordingHudPalette.chipFill, alpha: RecordingHudPalette.chipFillAlpha
).cgColor
// RecordingWaveformView.draw:
let color = RecordingHudPalette.waveformColor(at: fraction)
```

`waveformColor(at:)` clamps `fraction` to `0...1`; a non-finite fraction maps to 0. It interpolates piecewise-linearly
between the three stops in encoded sRGB, rounding each channel to the nearest byte with the same half-away-from-zero
rule as `composite` (`0.0…0.5` uses amber→amber-honey; `0.5…1.0` uses amber-honey→honey). The existing index fraction
`index / (historyLimit - 1)` is unchanged. `composite` clamps alpha to `0...1`; a non-finite alpha maps to 0.

## 8. Assumptions and agent decision log

### 8.1 Soft assumptions (from `.hai/state.yaml`)

| ID | Status | Dependency in this spec and consequence if false |
|---|---|---|
| ASM-011 | agent_derived | The render's geometry, ~48 bars, orb dot, `⌥` option glyph, chip border and sparkle are artifacts. If this is false, the intent's "layout unchanged" clause still binds, so the implementation would not copy them; only the palette values are used. |
| ASM-012 | agent_derived | The render's literal secondary hexes fail AA; the palette is lightened. If false (the render hexes actually pass), the chosen warm palette still satisfies R-004/R-006; only the aesthetic distance from the render changes. |
| ASM-013 | agent_derived | Glow/bloom and motion do not exist in the shipped HUD; "shape, glow and motion" cannot all be preserved literally. Resolved by SD-008: no glow, no motion; the existing text, level bars and timer are the non-hue cues. If a human later requires the render's glow, that is a new decision, not an SD. |
| ASM-014 | unverified | The premise "already dark" was tested offscreen (§4.1) and is **not established** on this toolchain; `.hudWindow` is appearance-adaptive on macOS 26. The state status stays `unverified` (not falsified); the reviewer-reproduced values are ≈0.774 Aqua / ≈0.440 Dark Aqua, pinned ≈0.440, and the material default is not load-bearing for any `R-*`. SD-005 pins dark + the 0.97 tint regardless. If another OS renders it dark already, the same code still produces the required surface and the visual delta is smaller. |

`RES-023…RES-026` are factual context; they do not authorize a requirement. No `ASM-*` is upgraded to `R-*`.

### 8.2 Agent-owned decisions

| ID | Decision, rationale, reversibility, affected IDs |
|---|---|
| SD-001 | Put `RGB8` and `RecordingHudPalette` at file scope in `RecordingHudController.swift`; make them internal, with no new file and no controller-private color literals. Smallest patch; a future pill in the same module can reuse the type; extraction to its own file later is mechanical. Reversible. Affects R-001…R-007. |
| SD-002 | Recolor the existing `●` glyph to `#E86A1F`; do not add a separate dot view or halo. Preserves layout, font metrics, accessibility text and the 18 pt title; the render's glowing orb is geometry not required by INT-022. Reversible to any other ember hex without layout change. Affects R-002, R-009. |
| SD-003 | Waveform stops `#EE9733` at 0.0, `#F4B45A` at 0.5, `#F8D98C` at 1.0; piecewise-linear sRGB interpolation; same 40 bars/index math; no shadow/bloom. Deterministic and close to the render's amber→honey, without copying its ~48 bars or bloom. Reversible by changing three constants. Affects R-003, R-005. |
| SD-004 | Text roles: primary `#F7E9D2` (title and engine chip), secondary `#D2B58A` (timer and hint); chip fill `#4A3524` at 0.62 alpha. The timer keeps `.monospacedDigitSystemFont` and 18 pt; the hint keeps 10 pt; the engine keeps 11 pt medium and tail truncation. Rationale: passes the required ratios with margin, keeps hierarchy, avoids the render's failing `#796143`/`#8b7f6c` secondaries. Reversible constants. Affects R-004, R-006, R-009. |
| SD-005 | Pin the effect view to `NSAppearance(named: .darkAqua)` and add a passive `RecordingHudGlassTintView` (`#402A10`, alpha 0.97) filling its bounds below the existing stack (added before the stack, so it stays behind it). This is required because the unpinned `.hudWindow` is appearance-adaptive on macOS 26 (§4.1), so a tint alone would still follow appearance. The 97/3 tint is the **nearly opaque** reading of DEC-079: over every backdrop the composite stays in the warm box R 62-70 / G 41-48 / B 16-23 with ≥4.98° hue margin (§5.3), so no saturated backdrop can make the surface read blue/teal/red/purple, and the material contributes at most 3% for the smoked texture. Legibility ratios are recomputed for the new composites (§5.2). No geometry or timing change. Reversible (alpha/hex/pin), but lowering alpha or changing the hue outside the proven box requires a new DEC-079 conformance proof, not a silent constant change. Affects R-004, R-005, R-006, R-007, R-010. |
| SD-006 | Contrast model and thresholds: encoded-sRGB alpha compositing over black/white extremes (which bound every backdrop because per-channel compositing and WCAG luminance are monotone), nested chip composite, WCAG luminance/ratio formula; primary ≥7:1, secondary ≥4.5:1, chip text ≥4.5:1; ember/waveform non-text ≥3:1 as a quality target. Rationale: INT-022's "stays legible" needs an objective, offline-reproducible bar; the model is conservative and matches measured AppKit compositing to ≤1/255. Thresholds are agent quality choices, not new human requirements. Reversible by table revision. Affects R-005, R-006. |
| SD-007 | Hue/brightness predicate: hue in [18°, 55°], strict `R > G > B`, max channel ≤ `0xF8`; area fills also `max channel <= 0x59` (brightness ≤ 0.35); achromatic colors fail. Applied to every authored palette colour, both chip composites, the 101 waveform samples and the glass composite over **every** backdrop, with a ≥2° hue margin for surfaces (test threshold [20°, 53°]). Rationale: objectively implements "no blue, teal, red or purple in the recording surface" under DEC-079, which explicitly extends the rule to every possible background; the near-opaque tint makes the backdrop's own pixels unable to supply a cool hue. `R > G > B` is a redundant explicit invariant implied by the hue band, not a separately necessary rejection rule. Negative controls isolate the hue (`#170702`), channel-bound (`#FFF0E0`) and area-brightness (`#E8C080`) rules; `#FF0000`, `#FF3B30`, `#0000FF`, `#008080`, `#800080`, `#808080`, `#FFFFFF` remain prohibited families. Reversible interval/limits only with an equivalent proof. Affects R-005. |
| SD-008 | No new glow, bloom, shadow, pulse, transition or animation; keep the existing panel `hasShadow` only. Resolve ASM-013 as: motion out, new glow out; hue-independent state relies on the existing "Listening…" words, live level bars, elapsed timer, engine label and hint. Rationale: the intent's "timing unchanged" and the shipped HUD has no glow; adding one would expand scope without a normative requirement. Reversible only by a new human decision. Affects R-008, R-010. |
| SD-009 | Testability seam: pure palette functions (`color`, `waveformColor`, `composite`, `relativeLuminance`, `contrastRatio`, `hue`, `isWarm`, `isLowBrightness`) plus the deterministic backdrop grid, an offscreen `NSBitmapImageRep` draw of `RecordingWaveformView`, and the pure `hudFrame(in:)`/internal `positionPanel(in:)` placement extraction; tests read explicit view colours, tint/chip layers and the panel's frame, never `NSVisualEffectView` blur pixels and never a real screen for the geometry assertions. No screen, TCC, microphone, network, pasteboard or human is required. Rationale: makes the colour/contrast/gradient/geometry claims executable and deterministic offline. Reversible only by an equivalent stronger seam. Affects all `R-*` verification. |
| SD-010 | Side-effect realization for R-011: the patch adds only view construction, one passive tint view and pure palette/geometry functions; it introduces no pasteboard, network, persistence or user-content-logging API site. The measurable check is the existing `PasteboardInvariantTests` source audit (unchanged, still enforced by `swift test`), T-006's HUD view-tree assertions and the full suite; `UC-010` records the audit. Rationale: INT-022's "behaviour unchanged" plus `AGENTS.md`'s clipboard/logging conventions make this an invariant, not a new feature. Reversible only by a new human decision that adds such a side effect. Affects R-011 |

## 9. Escalations

### 9.1 Resolved — SR1-001 / H60 / DEC-079 (near-opaque surface)

Draft 1's open question was whether "no blue, teal, red or purple in the recording surface" forbids backdrop hue bleed
through the 10% translucent tint. **It is resolved in the strict direction.** The human replaced the earlier long
question with a shorter one and selected **"1. Nearly opaque (Recommended)"**; the selection is recorded as evidence
**H60** and as **DEC-079** under INT-022 (§2.2), with checkpoint commit `2eb760e` and state SHA-256 `368d3506…` (see
[logs/hai-build-loop/INT-022/escalation-resolution-r1.md](<logs/hai-build-loop/INT-022/escalation-resolution-r1.md>)).
DEC-079 is normative: no backdrop colour may show through enough to make the surface read blue, teal, red or purple, for
**every possible background**, not only Echo-authored colours; only the exact tint values/opacity remain agent-owned.

Draft 2 implements that decision: SD-005 changes the tint to `#402A10` at alpha 0.97, and R-005/§5.3/T-007 prove that every
glass composite over the full backdrop space stays inside the warm band with margin. No unresolved human escalation
remains, and §9 no longer contains a conditional "needs a new decision" clause.

**Rejected alternative (not built).** The draft-1 reading — 10% translucent glass with the predicate applied only to
authored palette colours and neutral composites — is rejected for this branch. It remains a **future human choice** only:
reintroducing translucency that can carry a backdrop hue requires a new explicit human decision (a new `H60`-style
selection / `DEC-*`), not an agent edit to SD-005. The exact tint values are likewise agent-owned only within the proven
near-opaque box.

Other tensions remain resolved inside INT-022, as before:

- ASM-012's failing render secondaries conflict with "stays legible"; INT-022 explicitly requires legibility, so the
  palette is lightened rather than copying the render (SD-004).
- ASM-014's "already dark" premise is not established; INT-022 explicitly requires a dark warm surface in both appearance
  modes, so pinning dark is implementation, not a new product choice (SD-005). ASM-014 stays `unverified`.
- ASM-013's glow/motion wording is not part of INT-022's statement; "timing unchanged" and "without relying on hue alone"
  are satisfied by existing text/shape/timer cues, so no glow or motion is added (SD-008).

### 9.2 Unresolved escalations

**None identified.** The remaining choices (hexes inside the proven box, the hue interval and margin, the test seam, the
`devlogs` entry) are two-way, reversible engineering decisions. No clause is unsatisfiable.

## 10. Use cases

| ID | Scenario / steps | Expected observable result | Coverage |
|---|---|---|---|
| UC-001 | Record over a light document (white editor), light system appearance | Nearly opaque smoked warm glass `#463017` model; ember dot, amber→honey bars, cream title, sand timer/hint; no blue/teal/red/purple; primary/secondary ratios 10.35/6.32 over the lightest model; layout unchanged | R-001…R-007; F-001, F-004; T-001/002/005/007; MV-001 |
| UC-002 | Record over a dark terminal | Same palette over the dark model `#3E2910`; ratios 11.47/7.01; surface remains smoked and low brightness; no light flip | R-004…R-007; F-001, F-004; T-002/005/007; MV-002 |
| UC-003 | Record over fullscreen video with bright and dark frames | Panel remains readable over both; the 3% material contribution is bounded: every backdrop composite over `[0,255]^3` stays in the warm box R 62-70 / G 41-48 / B 16-23, worst hue 22.98° at backdrop `(255,0,255)`, so a bright blue/teal frame cannot make the surface read cool; no layout/activation change | R-005…R-007; F-001, F-004; T-002/007; MV-003 |
| UC-004 | Toggle light ↔ dark appearance mid-recording | Effect view stays `.darkAqua`; text/tint colors are identical; no light frosted panel, no re-layout, no re-presentation | R-007, R-009; F-003; T-005; MV-004 |
| UC-005 | Recording starts, levels/timer/engine update, release, transcribing, idle | HUD appears only while recording; palette applied to every site; timer/engine/levels truthful; hide clears levels and hides panel; idle state unchanged | R-001…R-010; F-001/002; T-005/006; existing HUD suites |
| UC-006 | First frame / empty or NaN levels array | Exactly 40 zero-baseline bars still draw (height 3 pt) in palette colors; no crash, no shift, no extra bars | R-003, R-005, R-009; T-004; existing `testHUD…` |
| UC-007 | Engine label longer than the chip | Text truncates as today, chip remains warm with the same padding/corner radius and accessibility label; `engineLabel.toolTip` is `nil` before the first render, then re-set to the current engine label on every render (so it tracks a changed label) | R-004, R-009; T-005/006 |
| UC-008 | Reduced Transparency / Increase Contrast enabled | Not promised: a separate high-contrast palette, border or theme. Promised: the explicit sRGB text/tint colors do not depend on those settings and the layout/control inventory does not change; Reduce Transparency may make the material more opaque (checked manually, not a promised pixel result) | R-004, R-006, R-009; MV-005 (manual, optional) |
| UC-009 | A future compact pill wants the same language | `RecordingHudPalette` is the single module-internal source; no second color table exists. Building the pill is explicitly out of scope | R-001; §1.2 |
| UC-010 | Regression audit: pasteboard/network/persistence/logging | No new pasteboard API site, live call, config key or content log; `PasteboardInvariantTests` passes unchanged | R-011; T-006; full suite |

## 11. Automated test plan

### 11.1 Design constraints

All new tests are offline, deterministic, AppKit-only and MainActor-scoped. They construct views/panels offscreen, never
call `NSApplication.run`, never activate or show over user apps, never record from a microphone, never capture or assert a
real screen's pixels, never run a TCC/pasteboard/network operation, and never require a human. `NSVisualEffectView` blur
pixels are explicitly not asserted; the tests assert palette constants, modeled composites, the deterministic
every-backdrop grid, pure functions, explicit view colours, pixels drawn by `RecordingWaveformView` into an
`NSBitmapImageRep`, and the pure placement helper. The bitmap is explicitly cleared before drawing —
`NSGraphicsContext.current?.cgContext.clear(bounds)` (or a fill with `.clear` compositing), never a
transparent-colour fill — and uses `.deviceRGB` so 8-bit samples are exact; the fresh buffer happens to be zeroed today
but the test must not rely on that (SR1-015). Appearance isolation does **not** use
`NSAppearance.performAsCurrentDrawingAppearance` for `effectiveAppearance`: T-005b binds `NSApplication.shared` first,
then sets/restores `app.appearance` and asserts the view's own pinned `appearance` (SR1-003). Logs go under
`ECHO_TEST_ROOT` via `OfflineTestCase`/`TestPaths`.
No new `try/catch` blocks. No implementation or new test exists yet; this draft reports no test PASS. The §4.1 appearance
probes are reconnaissance, not an implementation or rendering gate.

### 11.2 Suites and methods

New file: `Tests/EchoTests/RecordingHudPaletteTests.swift`, class `RecordingHudPaletteTests: OfflineTestCase`. Eleven
methods:

| ID | Method | Required assertions | R / UC |
|---|---|---|---|
| T-001 | `testPaletteHexTableMatchesContract` | Exact 8-bit values/alpha for all eight palette entries in §5.1 including tint `#402A10` alpha 0.97; `RGB8.hex` values; the predicate bounds (`warmHueLowerBound` 18, `warmHueUpperBound` 55, `surfaceHueMargin` 2.0, `surfaceBrightnessLimit` 0.35, `channelLimit` 0xF8); no system dynamic colours in the palette. | R-001, R-004 |
| T-001 | `testWarmPredicateAcceptsPaletteAndRejectsProhibitedFamilies` | Every palette value, all four composites, the T-007 grid composite set and 101 waveform samples satisfy `isWarm`; the tint, chip fill, all four composites and every grid composite satisfy `isLowBrightness`; negative controls `#FF0000`, `#FF3B30`, `#0000FF`, `#008080`, `#800080`, `#808080`, `#FFFFFF` fail; rule-isolating controls `#170702` fails hue only (it passes `R > G > B`), `#E8C080` passes hue/order/bound but fails area brightness only, `#FFF0E0` passes hue/order but fails the channel bound only. The hue getter, channel-order predicate (`R > G > B`, asserted directly), channel bound and brightness are asserted separately so a failure identifies the rule; the test records that strict order has no isolating failure because the hue band implies it. | R-005 |
| T-002 | `testSurfaceAndChipCompositeHexesMatchModel` | `composite` reproduces `#463017`, `#3E2910`, `#48331F`, `#45301C` exactly; clamping and non-finite alpha; luminances match §5.2 to 6 dp (0.034779, 0.026474, 0.038443, 0.034630). | R-006 |
| T-002 | `testContrastRatiosMatchPublishedValuesAndThresholds` | Recomputed ratios match **all fourteen** published values — primary 10.3452/11.4686, secondary 6.3205/7.0069, chip 9.9166/10.3634, ember 3.8409/4.2580, amber 5.3727/5.9562, amber-honey 6.7958/7.5338, honey 9.0206/10.0002 — to `accuracy: 0.0005`; primary ≥7, secondary ≥4.5, chip ≥4.5, non-text ≥3; symmetry `ratio(a,b) == ratio(b,a)`; black/white sanity 21:1. | R-006 |
| T-003 | `testWaveformGradientStopsClampAndRemainWarm` | `waveformColor(at: 0/0.5/1)` equals the three stops; `-1` and `.nan` map to the 0.0 stop, `2` maps to the 1.0 stop; 101 samples remain warm, hue range 32.09°-42.78°, max channel 248, and channels are **non-decreasing** (byte-rounded; not strictly increasing); no blue-dominant sample; the three waveform stop rows of §5.2 are re-asserted (5.3727/5.9562, 6.7958/7.5338, 9.0206/10.0002). | R-003, R-005 |
| T-004 | `testWaveformDrawsPalettePixelsOffscreen` | Create a `.deviceRGB` 400 x 48 bitmap and **clear it explicitly** with `NSGraphicsContext.current?.cgContext.clear(bounds)` (an `.clear` compositing fill), never a transparent-colour fill, **before** `view.draw(bounds)`; every bar-centre sample equals `waveformColor(at: CGFloat(index) / 39)` within 1/255 and alpha 1; every fully opaque pixel is warm; inter-bar gap alpha 0 (valid only because of that explicit clear); no pixel has a blue-dominant channel. | R-003, R-005 |
| T-004 | `testEmptyLevelsDrawFortyPaletteBaselineBars` | With `levels = []`, all 40 bar-centre pixels are opaque and palette-coloured at the mid-line; no extra bars; no crash. | R-003, R-009; UC-006 |
| T-005 | `testHudAppliesPaletteToEveryColorSite` | Effect view material `.hudWindow`, blending `.behindWindow`, state `.active`, corner radius 14, identifier `recording-hud`; **`background.appearance?.name == .darkAqua`** and `effectiveAppearance.name == .darkAqua`; exactly one `RecordingHudGlassTintView` with `#402A10`/0.97; listening string `● Listening…`, dot attribute ember, remainder primary; timer/hint secondary; engine primary; chip background chip-fill/0.62. No `systemRed`/`systemBlue`/`systemTeal`/`secondaryLabelColor`/`labelColor` result. | R-001…R-005, R-007 |
| T-005 | `testHudPinsDarkAppearanceInBothSystemAppearances` (T-005b) | First bind `let app = NSApplication.shared` — a filtered XCTest process has no `NSApp` until that call, so `NSApp.appearance` must never be read first — then capture `app.appearance` and `defer`-restore it; for each host appearance (`.aqua`, `.darkAqua`): set `app.appearance`, construct/refresh the HUD, assert the effect view's **pinned `appearance` property** is `.darkAqua`, its `effectiveAppearance.name` is `.darkAqua`, and the resolved title/tint colours equal the explicit palette values. Because an unpinned view under `.aqua` resolves `VibrantLight` (SR1-003 probe), passing under `.aqua` proves the explicit pin rather than the host. Do not use `performAsCurrentDrawingAppearance` to control `effectiveAppearance`. | R-007; UC-004 |
| T-006 | `testHudKeepsGeometryControlsAndAccessibilityLabels` | **Geometry:** `hudFrame(in: NSRect(0,0,1440,875)) == (505,28,430,140)`; `hudFrame(in: NSRect(0,0,320,200)) == (0,28,320,140)` (clamped width); `hudFrame(in: NSRect(0,0,1440,120)) == (505,0,430,120)` (clamped height); `positionPanel(in:)` applies those frames to the panel. **Panel:** content size 430 x 140; style mask contains `.borderless` and `.nonactivatingPanel`; `isFloatingPanel`; `level == .floating`; `ignoresMouseEvents`; `hidesOnDeactivate == false`; `becomesKeyOnlyIfNeeded == true`; `isOpaque == false`; `backgroundColor == .clear`; `hasShadow`; `collectionBehavior` contains `.canJoinAllSpaces` and `.fullScreenAuxiliary`. **Tree:** six identifiers exactly once; total descendant `NSControl` count == 4 (the four labels) and no button/slider/secure field/text view; the tint has no identifier/label, is not an `NSControl`, and appears earlier in `background.subviews` than the stack column (so it sits below the existing stack). **Text:** the four label strings/fonts unchanged; accessibility labels unchanged; `engineLabel.toolTip` is `nil` before `render` and equals the engine label after a render projection. **Wiring:** after `render` with a show spy, if `NSScreen.main ?? NSScreen.screens.first` exists the panel frame equals `hudFrame(in: visibleFrame)`; on a host with no screen the test records the screen path as not applicable and claims no PASS for it (the fixed-frame assertions above still run). | R-008, R-009; UC-005/007 |
| T-007 | `testSurfaceStaysWarmOverEveryBackdrop` | Deterministic, no I/O, no screen: enumerate every backdrop in the 16-value grid `0, 17, …, 238, 255` (`16^3 = 4096` points, including all 8 corners) plus all 8 corners explicitly; for each, `composite(smokedGlassTint, alpha: 0.97, over: backdrop)` must satisfy (a) hue `>= warmHueLowerBound + surfaceHueMargin` (≥20°) and `<= warmHueUpperBound - surfaceHueMargin` (≤53°), (b) strict `R > G > B`, (c) max channel ≤ 89 (area-fill brightness) and ≤ 0xF8. Then compose the chip fill at 0.62 over each glass composite and assert the same predicate. Publish and assert the observed extrema to `accuracy: 0.0005`: **glass min hue 22.9787°** at backdrop `(255, 0, 255)` → `#462917`; **glass max hue 41.7391°** at `(0, 255, 0)` → `#3E3010`; **chip hues 24.8780°-33.6585°**; **max channel 72** (glass 70); **min `R - G` 14 (glass) / 18 (chip)**; **min `G - B` 18 (glass) / 17 (chip)**; zero violations. Assert the eight glass corner composites exactly: `#3E2910`, `#3E2917`, `#3E3010`, `#3E3017`, `#462910`, `#462917`, `#463010`, `#463017`. | R-005; UC-003 |

`RecordingHudPaletteTests` uses `MainActor.run`/`@MainActor` test bodies as the existing HUD tests do, and
`try XCTUnwrap` for optional AppKit values. It does not write temporary files beyond the normal test log root. T-005b
binds `NSApplication.shared` before touching its appearance and restores `app.appearance` in a `defer`; T-004 clears its
bitmap with `cgContext.clear`; T-007 is pure arithmetic over the grid.

### 11.3 Exact commands

Run from the worktree root. Every `swift test` command sets an explicit run-owned root under `logs/`:

```bash
cd /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-022-amber-ember-hud
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-writer/palette" swift test --filter 'EchoTests.RecordingHudPaletteTests'
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-writer/views" swift test --filter 'EchoTests.MainPageViewTests'
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-writer/lifecycle" swift test --filter 'EchoTests.WindowLifecycleTests'
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-writer/integration" swift test --filter 'EchoTests.MainPageIntegrationTests'
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-writer/pasteboard" swift test --filter 'EchoTests.PasteboardInvariantTests'
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-writer/full" swift test
```

A filtered command passes only with exit 0, a discovered/executed count greater than zero, and zero failures. Exit 0 with
zero tests, a filtered name typo or a skipped suite is not a pass.

### 11.4 Existing tests that must pass unchanged

These are not weakened, skipped, deleted or re-pointed:

- `EchoTests.MainPageViewTests.testHUDUsesNativeNonactivatingPanelAndInjectedPresentationOnly`
- `EchoTests.MainPageViewTests.testHUDRetirementAndFailedStartNeverShowAndElapsedIsBounded`
- `EchoTests.WindowLifecycleTests` (including the HUD construction at
  [WindowLifecycleTests.swift:400](<Tests/EchoTests/WindowLifecycleTests.swift#L400>) and
  `testCloseKeepsActualActorAndMonitorAliveDockReopensOriginalEvenWhenHUDIsVisible`)
- `EchoTests.MainPageIntegrationTests` (including the HUD assertions at
  [MainPageIntegrationTests.swift:135](<Tests/EchoTests/MainPageIntegrationTests.swift#L135>) and the HUD constructions
  at approximately lines 978 and 1362)
- `EchoTests.PasteboardInvariantTests` — the source-text audit must still see no new pasteboard API site; the new test
  file must not name pasteboard tokens.
- `EchoTests.MainPageViewTests.testReadyHintIsNonActionable` and all other setup/history/window tests.

Adding assertions is allowed; changing an existing expected value to accommodate a palette regression is not. At draft 2,
`grep -rn "NSColor\|systemRed\|systemBlue\|systemTeal\|secondaryLabelColor\|labelColor" Tests/EchoTests/*.swift` returns
**0** matches, so no existing test encodes the old palette and the legitimate assertion change to an existing test is
**none**. The new tint is an `NSView` (not an `NSControl`); the cited tests look for buttons/specific identifiers and do
not assert HUD descendant counts or `contentView` identity, so the added subview does not alter their expected values.

## 12. Manual verification checklist — residual human checks

These are **NOT RUN by this spec-writing task** and are not automatable offline: a real screen over real backdrops, a
human eye at real brightness, and system appearance/accessibility settings. Record each as PASS with evidence, FAIL with
evidence, or NOT RUN with reason/permission needed. Do not trigger a production recording merely to look at the HUD:
holding right Option invokes real transcription/output. Use a separately authorized run with injected transcribe/output,
or an offline preview built for inspection. The render studies on `docs/hud-mockups` are not evidence of the shipped HUD.

- **MV-001 / UC-001:** On a light document (white editor) in light appearance, at normal brightness, the panel reads as
  dark, nearly opaque smoked warm glass; the title is warm off-white, timer/hint are dim warm but legible, the dot is
  ember-orange, the waveform is amber→honey; no blue, teal, red or purple is visible in the HUD. Check the panel still
  sits bottom centre and does not steal focus.
- **MV-002 / UC-002:** Same over a dark terminal. Confirm the warm hierarchy is preserved and the surface does not turn
  gray/blue; check the timer and 10 pt hint are legible without squinting.
- **MV-003 / UC-003:** Same over fullscreen video (bright and dark frames). Confirm legibility and that the residual 3%
  material contribution cannot make the surface read as a blue/teal/red/purple Echo accent; a saturated blue frame should
  still look like the same dark warm panel.
- **MV-004 / UC-004:** Switch macOS appearance light ↔ dark while the HUD is visible (or between two recordings).
  Confirm no light frosted flash, no layout shift, no re-presentation and no unreadable black-on-dark text.
- **MV-005 / UC-008:** Optional: enable Reduce Transparency and Increase Contrast and confirm the surface remains
  readable and the layout is unchanged. A separate high-contrast theme, border or palette is **not** promised.
- **MV-006 / UC-005/007:** Confirm idle state is unchanged (HUD hidden, no floating ghost), a long engine label still
  truncates, and after a first render the tooltip equals the engine label; the accessibility label readout is unchanged.
  These can be checked with the existing offline/injected HUD if a real recording is not authorized.

## 13. Done gates

These gates are prospective and run only after independent spec review and human approval; this draft claims none of
them. They are ordered palette/contract → HUD consumers → integration/regression/scope. Run all commands from the
worktree root; a gate passes only when every command exits 0 and the stated condition holds.

### G0 — Workspace and authority unchanged

```bash
python3 /Users/rawhad/.ai-dotfiles/claude/skills/hai-build-loop/scripts/worktree.py verify \
  --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-022-amber-ember-hud
shasum -a 256 .hai/state.yaml
git status --porcelain=v1 --untracked-files=all
```

Pass: verifier exits 0 with the same `worktree_root`, `branch` and `base_commit`; `.hai/state.yaml` SHA-256 is
`368d35060e75f0587762079084220a5fdea83ccff8ff1a19314007c38010b6d9` (`captured_through: seq-589`, checkpoint commit
`2eb760e`); only the canonical spec (and later, the allowed source/test/docs files) are new; `.hai/state.yaml` is not
modified after `2eb760e`. The state file legitimately changed **at** `2eb760e` before implementation; that committed
change is the authority itself, not a build edit, and G4's scope diff starts there.

Note: `worktree.py verify`'s `source_inputs[".hai/state.yaml"]` hashes the read-only **source checkout**, which remains at
the draft-1 snapshot (`d9edfe…`); the execution-tree authority is the worktree file, which the `shasum` line above hashes
from the worktree cwd and must be `368d3506…`. The verifier's pass criterion here is identity/isolation (`worktree_root`,
`branch`, `base_commit`, no source-checkout changes), not the worktree authority hash.

### G1 — Palette contract compiles and is executable

```bash
swift build
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-gates/palette" \
  swift test --filter 'EchoTests.RecordingHudPaletteTests'
```

Pass: `swift build` exits 0; the palette suite exits 0 with **all eleven methods** executed (or more, never fewer) and
zero failures; the exact composite hexes, all fourteen published ratios, the hue/brightness predicate, the every-backdrop
grid (T-007, min hue 22.9787 / max 41.7391 / max channel 70 / zero violations), the gradient and offscreen pixels pass.

### G2 — HUD consumers preserve layout and accessibility

```bash
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-gates/views" \
  swift test --filter 'EchoTests.MainPageViewTests'
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-gates/lifecycle" \
  swift test --filter 'EchoTests.WindowLifecycleTests'
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-gates/palette-views" \
  swift test --filter 'EchoTests.RecordingHudPaletteTests'
```

Pass: all three suites exit 0; the existing HUD presentation/retirement/visibility tests pass unchanged; panel content
remains 430 x 140; the frame/clamping helper assertions, six identifiers exactly once, tooltip-on-render and the
no-new-control/accessibility assertions pass in `RecordingHudPaletteTests` (T-005/T-006). G2's stated condition is now
checked by a command G2 itself runs; it does not rely on G1 having run first.

### G3 — Integration, regression and side-effect invariants

```bash
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-gates/integration" \
  swift test --filter 'EchoTests.MainPageIntegrationTests'
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-gates/pasteboard" \
  swift test --filter 'EchoTests.PasteboardInvariantTests'
ECHO_TEST_ROOT="$PWD/logs/echo-test-runs/INT-022-gates/full" \
  swift test
swift build -c release
```

Pass: each command exits 0; the full suite reports zero failures and a nonzero executed count; the pasteboard audit
passes unchanged; release build exits 0. No live network/TCC/microphone/clipboard/output is required.

### G4 — Scope and palette-source audit

Boundary: `2eb760e`, the last authority checkpoint (HEAD at draft 3) — **not** the older base `ce27890`. The state file
legitimately changed in `2eb760e` before implementation, so the scope diff starts there; a later `.hai/state.yaml` change
would still appear and fail.

```bash
git status --porcelain=v1 --untracked-files=all
git diff --name-only 2eb760e
git diff --stat 2eb760e
if sed -E 's@//.*$@@' Sources/superwhisper/UI/RecordingHudController.swift \
  | grep -nE 'systemRed|systemBlue|systemTeal|secondaryLabelColor|labelColor'; then
  echo "forbidden system color site remains"; exit 1
fi
```

Pass: the change set since `2eb760e` plus untracked additions contains only the canonical
[docs/amber-ember-hud-spec.md](<docs/amber-ember-hud-spec.md>),
[Sources/superwhisper/UI/RecordingHudController.swift](<Sources/superwhisper/UI/RecordingHudController.swift>),
[Tests/EchoTests/RecordingHudPaletteTests.swift](<Tests/EchoTests/RecordingHudPaletteTests.swift>) and
[devlogs.md](<devlogs.md>) (the repo Done Checklist); the grep prints nothing and the block continues. No
`.hai/state.yaml`, other intent's spec, `Package.swift`, `docs/ui-drafts/` file or unrelated source change is present. The
grep strips `//` comment text before matching, so a comment may name the replaced system colours; a **code** site may not
(the HUD file uses only `//` comments; a future block comment must also be stripped or avoid these tokens). `labelColor`
is forbidden in HUD code because all HUD colours must come from the palette; it remains legal elsewhere. SR1-007 and
SR1-008 are the reasons for the allowed-set and comment-stripping rules.

The manual checklist in §12 is a disclosure, not an executable done gate; it never overrides G0–G4 and never converts an
unrun check into PASS. A known reproduced legibility/hue/layout regression blocks acceptance even if G0–G4 are green.

## 14. Revision ledger

| Version | Date | Author | Status | Change |
|---|---|---|---|---|
| draft 1 | 2026-11-04 | SPEC_WRITER | awaiting independent review; not spec-approved | Initial canonical contract for INT-022: current-behaviour probe and ASM-014 resolution, 11 normative requirements, palette/contrast/hue contract, flows, interface sketch, four soft assumptions, nine agent decisions, use cases, offline tests, manual checks and ordered done gates. |
| draft 2 | 2026-11-05 | SPEC_WRITER | awaiting independent review; not spec-approved | Revision in the same file after the r1 FAIL: DEC-079/H60 near-opaque surface (`#402A10`, alpha 0.97) with every-backdrop conformance and new T-007; new §2.5 INT-009 HUD-colour supersession; SR1-003…SR1-015 corrections; recomputed palette/composites/luminances/14 ratios; SD-010; 11 test methods; G0/G1/G2/G4 updated; new `devlogs.md` allowance. No surviving ID renumbered. |
| draft 3 | 2026-11-05 | ORCHESTRATOR (surgical r2 corrections) | awaiting independent review; not spec-approved | Corrects the five r2 findings only: T-005b binds `NSApplication.shared` before reading its appearance (SR2-001, a real crash risk in a filtered test process); tooltip wording re-set per render (SR2-002); unrounded max hue 42.36° (SR2-003); lowest-contrast sentence names the ember dot below the amber stop (SR2-004); T-004 requires an explicit `cgContext.clear` (SR2-005). No requirement, threshold, ID or disposition changed; §16 records the dispositions. |
| draft 4 | 2026-11-05 | ORCHESTRATOR (surgical r3 NIT corrections) | awaiting independent review; not spec-approved | Fixes the two r3 NITs only: the 41.7391° corner is `#3E3010` (62, 48, 16), not `#463010`, in §5.3 and T-007 (SR3-001 — a literal assertion of the old arrow would have failed); the §15 SR1-014 row no longer attributes the re-set-per-render tooltip claim to T-006 (SR3-002). No requirement, threshold, numeric value, ID or gate changed; §17 records the dispositions. |

## 15. Revision 2 — reviewer-finding disposition

Source: [logs/hai-build-loop/INT-022/spec-review-r1.md](<logs/hai-build-loop/INT-022/spec-review-r1.md>). All fifteen
findings are addressed; none is rejected. "Fixed" means the draft-2 text is changed, not that an independent reviewer has
accepted it.

| Finding | Disposition | Sections changed |
|---|---|---|
| SR1-001 (HUMAN_ESCALATION) | **Fixed.** Escalation resolved by the human's H60 selection and DEC-079; the tint is now `#402A10` at 0.97 and R-005/§5.3/T-007 prove every backdrop composite stays warm with margin. The 10% alternative is recorded as rejected/future-human-only. | §2.2, §3 R-005, §5.1, §5.2, §5.3, §6 F-004, §7, §8.2 SD-005/SD-007, §9, §10 UC-001/002/003, §11 T-007, §13 G1 |
| SR1-002 (SPEC_BLOCKER) | **Fixed.** New §2.5 records the scoped supersession of INT-009 R-003/§4.2 HUD colours only, preserves every other INT-009 HUD clause (INT-009 SD-007 qualified), explains other specs' "unchanged" wording, records 0 colour assertions in `Tests/EchoTests`, and states the legitimate existing-test assertion change is **none**. | §2 intro, §2.4 cross-intent trace, §2.5, §11.4 |
| SR1-003 (WARN) | **Fixed.** T-005 asserts `background.appearance?.name == .darkAqua` directly; T-005b binds `NSApplication.shared` first (a filtered XCTest process has no `NSApp` before that), sets/restores `app.appearance` and asserts the pinned property + effective appearance, and explicitly forbids using `performAsCurrentDrawingAppearance` for this. | §11.1, §11.2 T-005 |
| SR1-004 (WARN) | **Fixed.** Draft-1 honey-over-black is recorded as 12.8373 (not 12.8370) for the withdrawn model; the current model is recomputed and T-002 now asserts **all fourteen** published ratios, with T-003 re-asserting the waveform rows. | §5.2, §11.2 T-002/T-003 |
| SR1-005 (WARN) | **Fixed.** T-006 now covers frame/clamping via the pure `hudFrame(in:)`/`positionPanel(in:)` seam, style mask/level/flags/collection behaviour/opacity/background/shadow, total control count, identifiers, tooltip timing, and tint-below-stack subview order. | §4.2, §5.4, §7, §8.2 SD-009, §11.2 T-006 |
| SR1-006 (WARN) | **Fixed.** G2 runs `RecordingHudPaletteTests` itself, so its panel-size/identifier/tooltip/label condition is checked by its own commands. | §13 G2 |
| SR1-007 (WARN) | **Fixed.** G4's allowed set includes `devlogs.md` and the canonical spec; forbidden `.hai/state.yaml`/other specs/`Package.swift`/`docs/ui-drafts/`/unrelated source; boundary is `2eb760e`, the committed authority checkpoint, with the state change explained. | §1.2, §4.2, §13 G4 |
| SR1-008 (NIT) | **Fixed.** G4 strips `//` comments before the colour grep, so comments may name old colours while code sites may not. | §13 G4 |
| SR1-009 (NIT) | **Fixed.** §5.3 now presents `R > G > B` as a redundant explicit invariant implied by the hue band (not the gray rejection), and adds isolating controls `#170702` (hue only), `#E8C080` (area brightness only) and `#FFF0E0` (channel bound only). | §5.3, §8.2 SD-007, §11.2 T-001 |
| SR1-010 (NIT) | **Fixed.** T-003 says channels are **non-decreasing** (byte-rounded), not monotonic/strict. | §11.2 T-003 |
| SR1-011 (NIT) | **Fixed.** ASM-014 remains `unverified`; §4.1 uses the reviewer-reproduced ≈0.774 Aqua / ≈0.440 Dark Aqua / pinned ≈0.440 values and withdraws 0.37; the material default is explicitly not load-bearing for any `R-*`. | §2.3, §4.1, §8.1 |
| SR1-012 (NIT) | **Fixed.** R-010 no longer embeds the tint view; R-011 is an explicit no-new-side-effects invariant traced to INT-022's "behaviour unchanged" plus repo policy, with SD-010 as its measurable realization. | §3 R-010/R-011, §8.2 SD-010 |
| SR1-013 (NIT) | **Fixed.** Cross-spec reference now says **INT-009 SD-007 (panel placement)** and the amber predicate is "this spec's SD-007"; §2.5 repeats the qualification. | Header scope, §2.4, §2.5, §5.3, §8.2 SD-007 |
| SR1-014 (NIT) | **Fixed (wording corrected in drafts 3 and 4).** §4.1 and UC-007 state `engineLabel.toolTip` is `nil` at construction and is re-set to the current engine label on every `render` (it tracks a changed label); the draft-2 "unchanged thereafter" wording was wrong and is withdrawn. T-006 asserts only nil-before-render and equality after one render projection; it does not itself claim the re-set-per-render behaviour (review r3, SR3-002). | §4.1, §10 UC-007, §11.2 T-006 |
| SR1-015 (NIT) | **Fixed (wording corrected in draft 3).** T-004 explicitly clears the bitmap with `NSGraphicsContext.current?.cgContext.clear(bounds)` (`.clear` compositing, not a transparent-colour fill) before drawing and uses `.deviceRGB`; the gap alpha-0 assertion depends on that clear. | §11.1, §11.2 T-004 |

Draft-2 arithmetic was recomputed with an external Python 3 script (numpy 2.5.0): palette predicate, four composites,
14 ratios, 101 gradient samples, all seven negative controls plus the three isolating controls, the glass **and** chip
composite boxes, and an exhaustive `256^3` backdrop scan (0 violations) plus the `16^3 + 8` corner grid published in
§5.3/T-007. No value in this spec is hand-written without that recomputation; the exact commands are in the writer's
return report.

## 16. Revision 3 — reviewer-finding disposition (independent review r2)

Source: [logs/hai-build-loop/INT-022/spec-review-r2.md](<logs/hai-build-loop/INT-022/spec-review-r2.md>) (FAIL: one
SPEC_BLOCKER, four NIT). All five are corrected; none is rejected and no requirement or threshold changed.

| Finding | Disposition | Sections changed |
|---|---|---|
| SR2-001 (SPEC_BLOCKER, T-005b crash) | **Fixed.** A filtered XCTest process has no `NSApp` until `NSApplication.shared` is touched, so the draft-2 wording would trap. T-005b now binds `let app = NSApplication.shared` first, captures/`defer`-restores `app.appearance`, sets `app.appearance` per host appearance and asserts the view's pinned `appearance` plus `effectiveAppearance`. | §11.1, §11.2 T-005, §15 SR1-003 row |
| SR2-002 (NIT, tooltip wording) | **Fixed.** The code re-sets `engineLabel.toolTip` on every `render`, so §4.1, UC-007 and §15 no longer say "unchanged thereafter"; T-006's nil-before/equals-after-render wording already matched the code and is unchanged. | §4.1, §10 UC-007, §15 SR1-014 row |
| SR2-003 (NIT, unrounded max hue) | **Fixed.** The unrounded continuous corner maximum is 42.3582° → **42.36°** at 2 dp; §5.3 now says 42.36°. The asserted 8-bit rounded extrema (22.9787° / 41.7391°) and all fourteen ratios were already exact and are unchanged. | §5.3 |
| SR2-004 (NIT, "lowest-contrast stop") | **Fixed.** The sentence now says the amber stop is the lowest among the gradient stops and names the ember dot as lower still (3.8409), so it no longer contradicts the ratio table. | §5.2 |
| SR2-005 (NIT, explicit clear) | **Fixed.** T-004 (and §11.1) now require `NSGraphicsContext.current?.cgContext.clear(bounds)` or an `.clear` compositing fill — explicitly not a transparent-colour fill — so the gap alpha-0 assertion does not depend on a freshly zeroed buffer. | §11.1, §11.2 T-004, §15 SR1-015 row |

This revision changes no `R-*`, `UC-*`, `SD-*`, `T-*`, `G*` ID, no palette value, no composite, no ratio, no threshold and
no gate condition. It is a correctness/wording pass over the r2 findings only.


## 17. Revision 4 — reviewer-finding disposition (independent review r3)

Source: [logs/hai-build-loop/INT-022/spec-review-r3.md](<logs/hai-build-loop/INT-022/spec-review-r3.md>) (PASS: 0
SPEC_BLOCKER, 0 WARN, 2 NIT). Both NITs are corrected; no requirement, threshold, numeric value, ID or gate changed.

| Finding | Disposition | Sections changed |
|---|---|---|
| SR3-001 (NIT) | **Fixed.** The 41.7391° glass corner is composite `#3E3010` (62, 48, 16) from backdrop `(0, 255, 0)`; the draft-3 arrow wrongly printed `#463010`, which is (70, 48, 16) and 35.56°. Corrected in the §5.3 extremum bullet and in T-007's published-extrema arrow, so a literal assertion cannot encode the wrong hex. The eight-corner list already contained the correct value; no numeric extremum, box bound or proof changes. | §5.3, §11.2 T-007 |
| SR3-002 (NIT) | **Fixed.** The §15 SR1-014 row no longer attributes the re-set-per-render tooltip behaviour to T-006; §4.1 and UC-007 state the behaviour, and T-006 asserts only nil-before-render plus equality after one render projection. | §15 SR1-014 row |

This revision changes no `R-*`, `UC-*`, `SD-*`, `T-*`, `G*` ID, no palette value, no composite, no ratio, no threshold and
no gate condition; it is a two-token factual/wording correction over the r3-reviewed draft 3 (`17d208bf…`).
