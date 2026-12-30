# INT-023 — Live transcription preview in the recording HUD

Version: **draft 2** — **DRAFT FOR INDEPENDENT REVIEW; no spec PASS claimed.** This is the canonical
contract for INT-023. It creates no second spec and changes no `.hai` record.

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-023-live-transcription-hud
  branch: hai/INT-023-live-transcription-hud
  base_commit: 94694acb5a4209cd0046bd2d5d1a19165d6c6439
session_id: session-a7c2eb6c-0cfc-4c21-a071-ac2ac313db2a
```

Scope summary: while right Option is held, the existing recording HUD periodically re-transcribes the **whole growing
recording** through the already-configured OpenAI or Gemini transcription endpoint (every 3 seconds, one preview in
flight). A non-empty preview is display- and History-draft-only. After the first accepted preview the HUD remains 430pt
wide and reflows to a borderless 25% waveform / 75% transcript split showing at most the last three lines (mockup 07).
The release-time whole-file one-shot transcription stays authoritative and is the only text ever inserted; it gets
exactly one retry for transient failures. History has one entry per dictation session: the first preview creates it,
later previews update its text in place, and the final transcript replaces that text. Cancelled or too-short holds leave
no entry. No 30-second window and no transcript reconciler exist in this intent.

## 1. Purpose and non-goals

### 1.1 Purpose

Implement INT-023 end to end in the existing recording path: the HUD gains a live preview, the dictation controller
gains the preview loop and final retry/timeout policy, the History store gains per-session draft upsert/replace/remove,
and the HUD renders the approved mockup without changing its nonactivating panel, palette, strings or idle state.

### 1.2 Non-goals

- **No rolling window, no reconciler, no merge.** No 30-second slices, overlap stitching, token-anchor reconciliation,
  transcript merging or LLM cleanup. The preview is always the whole current file (DEC-081). The final text is exactly
  the final provider result — never merged with any preview.
- **No new provider, permission, credential, streaming service or prompt strategy.** No new HTTP endpoint, model
  setting, config key or UI toggle. The existing `transcribe` closure/config is the single seam (DEC-080).
- **No preview insertion.** Previews never reach `TextPaster`/the cursor, never touch the clipboard or pasteboard, and
  never become the final transcript. History is not a clipboard path.
- **No retry for previews.** A failed preview is not retried; the next scheduled tick is the only retry (DEC-085).
- **No preview badge, label, banner, caret animation, pulse, bloom or other new decoration.** The mockup's trailing
  caret is decorative and not required (SD-010); there is no motion contract and no preview marker in History or on
  the tile (DEC-084).
- **No HUD controls.** No buttons, sliders, transcript scrolling, text selection, resize handle or interaction; the
  panel stays click-through, nonactivating and non-key.
- **No change to header/footer content, palette, panel style, corner radius, shadow or placement.**
- **No changes to existing timing/behaviour contracts:** minimum hold 0.15 s, combo cancellation latch, hotkey polling
  and release debounce, 50 ms meter cadence, 20 Hz `RecordingMeter` history, the 3 s preview tick is the only new
  timing, output-insertion order, provider config/pinning, setup, login, TCC, History cap 1000, newest-first order,
  FIFO eviction, unreadable-file protection, Clear, per-tile Copy, or the clipboard-free audit.
- **No history schema change.** Drafts are ordinary version-1 entries; no "draft"/"preview" field is persisted.
- **No version bump, release, install, DMG, TCC/mic/login mutation, commit, push, PR or issue write.** This
  writer only creates this file.

## 2. Authority and traceability

### 2.1 Authority identity

Read directly from the worktree's `.hai/state.yaml` (sha256 `e9e637ca57dc13262771cddb0ef9aa1d2f6935719e6323323ea00b776b962882`,
`captured_through: c9fb6b4b-415f-464b-96f4-fd163aba8c9a`). `INT-023`, `DEC-080`…`DEC-085` and `INS-010` are the
normative records. H61…H69 are evidence of those records only and are never cited as the source of a requirement.
`ASM-015`…`ASM-017` are soft agent assumptions (§8.1). `RES-027`…`RES-029`, `OBS-015`/`OBS-016` and the code references
below are factual context, not requirements.

### 2.2 Verbatim normative records

> **INT-023** — Echo's recording HUD shows a live transcript preview while the user records, derived by re-transcribing
> the whole growing recording through the existing provider about every three seconds. The preview is display- and
> History-only: the release-time whole-file transcription stays the only authoritative transcript and the only text ever
> inserted.
>
> **DEC-080** — Use option 2 for the preview: re-transcribe the whole growing audio file through the existing OpenAI or
> Gemini transcription endpoint; no new provider, permission or streaming service. Tick every 3 seconds, not 1.5
> seconds. Every tick sends the whole recording as-is.
>
> **DEC-081** — Defer the 30-second rolling-window preview and the transcript reconciler for later; do not build them
> now.
>
> **DEC-082** — The live-transcription HUD is mockup 07,
> docs/ui-drafts/live-transcription/07-split-25-75-borderless.png: the width stays today's 430pt. Until the first
> preview arrives the HUD stays as it is today. Then the waveform moves to the left quarter (25%) and the right three
> quarters (75%) show at most the last three transcript lines. If earlier text is hidden, the first visible line starts
> with an ellipsis. Height grows upward only as needed, capped at three lines. The full-width header (dot,
> "Listening...", timer) and footer (engine chip, release hint) stay unchanged. There are no divider borders between
> header, waveform, transcript or footer.
>
> **DEC-083** — Keep the last preview HUD visible while the recording is being transcribed and retried, instead of
> hiding it at release.
>
> **DEC-084** — History keeps one entry per dictation session: the first preview creates the draft entry, later
> previews update its text in place, and the final whole-file transcript replaces that text. If the final transcription
> fails (or is empty), the last preview remains in History and nothing is inserted. A cancelled or too-short hold
> leaves no entry. The kept preview is not visibly marked as a preview.
>
> **DEC-085** — Retry the final transcription only: one retry, two attempts in total, after an 0.8-1.2 second jittered
> gap. Retry only transient failures (transport, timeout, 429, 5xx); do not retry validation/auth failures, unreadable
> audio or an empty transcript. Preview ticks are not retried; a new tick is the retry. Cancellation/shutdown stops the
> retry immediately, and each attempt has a shorter timeout cap than the default 60 seconds.
>
> **INS-010** — Checkpoint this intent as a single intent in .hai/state.yaml, commit and push the checkpoint, and
> create a GitHub issue for it that includes mockup 07.

`INS-010` was a checkpoint/issue instruction, not product behaviour; it is already satisfied before this worktree
(`OBS-016`: issue #20 exists, checkpoint `31e4a03`, linked at `94694ac`). This spec adds no build requirement for it and
must not re-run it. Its mockup reference is honoured by DEC-082 and §11/§12.

### 2.3 Trace coverage

| Requirement | Source (all normative) |
|---|---|
| R-001 | INT-023; DEC-080 |
| R-002 | DEC-080; INT-023 (SD-001) |
| R-003 | INT-023; DEC-080, DEC-081, DEC-084 |
| R-004 | DEC-081 |
| R-005 | DEC-082; INT-023 |
| R-006 | DEC-082; INT-023 (SD-010) |
| R-007 | DEC-083 (SD-012) |
| R-008 | DEC-084; INT-023 (SD-005) |
| R-009 | DEC-084; INT-023 |
| R-010 | DEC-084 |
| R-011 | DEC-085 (SD-006…SD-008) |
| R-012 | DEC-085; DEC-080; DEC-084 (SD-003) |
| R-013 | INT-023; DEC-084 (SD-004) |
| R-014 | INT-023; DEC-080 (SD-002) |

Every decision is covered: DEC-080 → R-001/R-002/R-014; DEC-081 → R-003/R-004; DEC-082 → R-005/R-006;
DEC-083 → R-007; DEC-084 → R-003/R-008/R-009/R-010/R-013; DEC-085 → R-011/R-012/R-013. INT-023 covers all.
INS-010 is a checkpoint/issue action already satisfied before this worktree and maps to no product requirement (§2.2).
The remaining agent-owned rules (logging, clear-during-recording, shutdown draft policy, cancellation compensation)
are labelled `SD-*` in §8.2, not promoted to human requirements.

### 2.4 Relationships to existing contracts

- **INT-009 / INT-022 HUD.** The nonactivating 430×140 panel, warm amber-ember palette, identifiers, labels, fonts and
  click-through behavior are preserved. INT-023 intentionally extends: HUD visibility from `.recording` only to
  `.recording` and `.transcribing`; a preview transcript view and identifier; a dynamic preview height/frame; a
  25/75 middle band. These are exactly the changes DEC-082/DEC-083 require.
- **INT-018 History.** Version-1 document, 1000-entry cap, newest-first ordering, clear marker, unreadable-file
  protection and per-tile Copy are preserved. `record(.saved(entry))` becomes an upsert by id so the final transcript
  can replace a draft's text in place. `clearAll` retires removed ids (SD-009). No schema field is added.
- **INT-014 clipboard-free.** No pasteboard API is introduced anywhere. `PasteboardInvariantTests` must pass
  unchanged; new test files must not name pasteboard tokens.
- **Recording reliability / combo cancellation.** Hold decision, cancellation, meter and shutdown ownership only gain
  the preview cleanup hooks below; no hotkey, hold-duration or audio decisions change.

## 3. Normative requirements

IDs are stable for this intent. "Must" statements are normative only when they carry a trace in this table.

| ID | Requirement | Trace |
|---|---|---|
| R-001 | **Preview source.** While recording, Echo must produce previews only by re-transcribing the whole growing recording, as-is, through the configured existing OpenAI or Gemini transcription seam. It must not add a provider, endpoint, permission, credential, streaming service, prompt/context strategy, audio window or sample extraction. | INT-023, DEC-080 |
| R-002 | **Cadence and single flight.** The first preview tick must be scheduled 3.0 s after recording starts. After each preview attempt returns (accepted, empty, failed or timed out), the next tick must be scheduled 3.0 s later; a timed-out attempt's consumer is cancelled (SD-006) so it is no longer a live request. At most one live preview request may be in flight; no tick may be queued behind an in-flight preview. A preview must never start when not recording. | DEC-080, INT-023; SD-001 |
| R-003 | **Preview is non-authoritative.** Preview text may affect only the HUD and the per-session History draft. It must never be inserted, never alter the final text and never be reconciled or merged into it. The release-time, whole-file, one-shot transcription (repeated only by R-011) remains authoritative and the sole source of inserted text. | INT-023, DEC-080, DEC-081, DEC-084 |
| R-004 | **Deferred work stays deferred.** Echo must not implement a 30-second rolling window, overlapping-slice stitching, token anchoring or any transcript reconciler in this intent. | DEC-081 |
| R-005 | **HUD before the first preview.** Until the first accepted non-empty preview arrives, the recording HUD must remain today's compact 430pt-wide HUD (full-width header, full-width waveform, footer) with unchanged style and strings. | DEC-082, INT-023 |
| R-006 | **Preview HUD layout (mockup 07).** After the first accepted preview, while any preview is present: keep today's width (430pt, clamped as today); split the middle band 25% waveform left / 75% transcript right; show at most the last three wrapped transcript lines; prefix a single leading ellipsis to the first visible line only when earlier text is hidden; grow taller upward only as needed, capped at three lines; keep the full-width header (dot, "Listening…", timer) and footer (engine chip, release hint) unchanged; add no divider border between header, waveform, transcript and footer. | DEC-082, INT-023; SD-010 |
| R-007 | **HUD during final transcription.** The HUD must remain presented after release through `.transcribing`, including the retry gap and retry attempt, holding the last accepted preview (and frozen last levels) instead of hiding at release. If no preview exists it stays the unchanged compact HUD. It hides when the phase becomes `.idle` (terminal outcome) or on cancel/shutdown. | DEC-083; SD-012 |
| R-008 | **History draft lifecycle.** History must keep at most one entry per dictation session. The first accepted non-empty preview must create that entry; every later accepted preview must update the same entry's text in place (same id and recordedAt, position unchanged); a successful final transcript must replace that entry's text in place (same entry id). Without a draft, final save keeps today's append behavior. A kept preview must not be visibly marked or labelled as a preview. | DEC-084, INT-023; SD-005 |
| R-009 | **Final failure / empty.** When the final whole-file transcription fails after the allowed attempts, or returns an empty or whitespace-only transcript, the last accepted preview must remain the session's History entry and nothing may be inserted. | DEC-084, INT-023 |
| R-010 | **Cancelled or too-short hold.** A cancelled hold, a hold below the existing minimum, a missing-audio/failed-start session, or shutdown while still recording must leave no History entry for that session; any draft created for it must be removed. | DEC-084 |
| R-011 | **Final retry policy.** Only the final transcription is retried: exactly one retry (two attempts total) after a 0.8–1.2 s jittered gap, only for transient failures. Transient means transport failure, per-attempt timeout, HTTP 429 and HTTP 5xx (HTTP 408 counts as timeout). Validation/auth failures (e.g. HTTP 400/401/403/404/422), unreadable audio, malformed responses and an empty transcript are never retried. Preview ticks are never retried; the next tick is the retry. Cancellation or shutdown must stop the retry immediately (no further attempt after either). Every transcription attempt must be capped below the default 60 s. | DEC-085; SD-006…SD-008 |
| R-012 | **Preview failure handling.** A failed, timed-out, empty or whitespace-only preview must be ignored: no HUD change, no History mutation, no retry, no user-visible error. The last accepted preview stays displayed and the next scheduled tick may try again. A preview draft persistence failure must not hide or stop the preview. | DEC-085, DEC-080, DEC-084; SD-003 |
| R-013 | **Stale / late ordering.** A preview result may be accepted only while the controller generation, session, `.recording` phase and that in-flight attempt are current. After release, cancel, shutdown or a new session it must be dropped and may not alter HUD, History or final text. No late preview, draft write or update may overwrite a final transcript; the final text always wins. A stale `DictationUpdate` (old generation/session/sequence) must not change preview state or History. | INT-023, DEC-084; SD-004 |
| R-014 | **Whole-buffer snapshot.** Every preview request must be built from a self-contained snapshot of the entire recording as it exists at that tick — all audio captured so far, nothing later, no window or prefix selection — and the snapshot must not change while that attempt is in flight. The final transcription must use the finalized whole recording. Temporary snapshot files must be removed once their consumer returns. | INT-023, DEC-080; SD-002 |

## 4. Architecture and component boundaries

### 4.1 Current behaviour (verified at base commit)

- `DictationController` (actor) starts recording on key-down (`AudioRecorder.start` returns only `Bool`); on key-up it
  stops the recorder, decides short/missing/transcribe, sets `.transcribing`, calls `dependencies.transcribe(audioURL)`
  **once**, removes the audio, trims, saves history (`.success` → `HistoryRecordOutcome.saved`), inserts via
  `dependencies.outputText`, then sets `.idle` and publishes an outcome. There is no preview timer, snapshot, retry,
  timeout or draft state. `DictationUpdate` carries generation/session/sequence/phase/elapsed/level/engine/outcome.
- `AudioRecorder` writes a 16 kHz mono `.m4a` through `AVAudioRecorder`; it returns its URL only at `stop()`.
  `DictationDependencies.transcribe` is the single provider-agnostic `(URL) async -> Result<String, TranscriptionError>`
  closure; both providers read the whole file into request data and use `URLSession.shared` (default 60 s).
  **As implemented after review R1 the capture pipeline is `AVAudioEngine` + an input tap + a growing 16 kHz mono
  float PCM file, encoded to the same 16 kHz mono AAC high `.m4a` at `stop()`; an `AVAudioEngineConfigurationChange`
  restarts the tap/converter, and a capture failure makes `stop()` return nil (missing audio).**
- `DictationProjection` stores `controllerGeneration`, `latest`, `levels`, `outcome`; `recording` is only
  `latest.phase == .recording`; levels are cleared whenever the phase is not recording. `AppStore` folds only an
  accepted `.output(_, history)` into `HistoryProjection.record`.
- `RecordingHudController.render(_:)` hides unless `projection.recording != nil`; it lays out a 430×140 panel with a
  full-width vertical stack: header, full-width waveform (48 pt high), footer. `hudFrame(in:)` returns the compact
  frame. The existing identifiers are six; four labels are `NSTextField`s; no transcript view exists.
- `TranscriptionHistoryStore` is append-only (`append(text:recordedAt:)`); entries are immutable; `append` assigns a
  new UUID and `recordedAt`; cap enforcement drops oldest; `HistoryProjection.record(.saved(entry))` **ignores** an
  entry whose id is already present. `clearAll` writes `{"version":1,"entries":[]}` and relies on the transient
  `lastSuccessfulClearAt` guard using `entry.recordedAt`.
- No retry/timeout/classification helper exists. `TranscriptionError` has `.audioUnreadable`,
  `.transportUnavailable`, `.api(statusCode:reason:)`, `.malformedResponse`.
- Baseline: 397 test methods at `94694ac` (the latest devlogs entry records 397 passing after the recording-reliability
  fixes). Tests and logs must stay offline; a live microphone/provider check is opt-in and env-gated (§12).

### 4.2 Change boundaries

| Unit | Owns in this change | Must not own |
|---|---|---|
| `DictationController` (actor) | preview loop task, tick cadence, snapshot call, preview text/revision/draft id, attempt tokens, retry loop + jitter wait, per-attempt timeout, final replace, draft removal, all ordering guards | UI layout, persistence file format, provider configuration, insertion policy changes |
| `DictationDependencies` | new injectable seams: active recording URL, preview ticks, snapshot maker, draft upsert/remove/final replace, jitter, sleep, attempt timeout (production defaults only) | reaching into AppKit, the History store file, or env tests |
| `DictationUpdate` / `DictationProjection` | optional preview + typed draft change fields; accepted preview state and HUD presentation; frozen levels during transcribing; no state for rejected updates | I/O, timers, History persistence |
| `AppStore` / `HistoryProjection` | fold typed draft changes only from accepted updates; upsert-by-id for terminal `.saved`; remove-on-cancel in the projection | transcribe/preview orchestration |
| `TranscriptionHistoryStore` (actor) | draft upsert in place, remove, final replace-or-append, retired-id guard, existing append/clear/cap/unreadable semantics | choosing draft ids, retry, timing |
| `RecordingHudController` + pure layout helper | render for recording/transcribing; compact/preview mode switch; 25/75 split; last-three-lines + ellipsis layout; dynamic height/bottom anchor; new preview label | data fetching, timers, persistence, window activation |
| `MainPageRuntime` / `AppDelegate` | keep existing wiring; adapt HUD-visibility debug logging to the new presentation; keep shutdown responsibility | new effects or new windows |

### 4.3 What must not change

The nonactivating click-through panel and its level/collection behavior; palette (`RecordingHudPalette`), `.darkAqua`
pin and near-opaque tint; the six existing identifiers/labels/fonts/strings/tooltip; header/footer content; compact
geometry 430×140, frame clamp and bottom placement; provider selection/config/auth; the finalized `AudioRecorder`
`.m4a` format/quality (16 kHz mono AAC high; the capture internals changed to `AVAudioEngine` per the revision ledger);
minimum hold 0.15 s and combo cancellation; hotkey timing; 50 ms meter sampling; output-insertion order (history save
attempt before insertion, insertion still attempted if the save fails); clipboard-free audit; History v1 document,
cap, FIFO order, unreadable protection, Clear, per-tile Copy; existing test suite except the allowed contract
updates in §11.4.

## 5. Data model, I/O contracts, validation and state ownership

### 5.1 Constants and policy values

| Value | Value | Source |
|---|---|---|
| preview tick | 3.0 s; first after recording start, later after prior attempt returns | DEC-080 + SD-001 |
| per-attempt timeout | 15.0 s for every preview and final attempt | SD-006 (ASM-016) |
| retry gap | uniform jitter in closed range 0.8–1.2 s | DEC-085 + SD-008 |
| final attempts | at most 2 (1 retry) | DEC-085 |
| transcript column | 75% of the middle content width (waveform 25%) | DEC-082 |
| visible preview lines | at most 3 | DEC-082 |
| width | today's 430 pt (clamped to the visible frame as today) | DEC-082 |

### 5.2 Preview state (transient)

```swift
struct LiveTranscriptPreview: Equatable, Sendable {
    let text: String        // trimmed; never empty
    let revision: UInt64    // per-session accepted-preview counter, starts at 1
}

enum HistoryDraftChange: Equatable, Sendable {
    case upserted(TranscriptionHistoryEntry)  // a preview created/updated the draft text
    case removed(UUID)                        // the session draft was removed (cancel)
}

struct DictationUpdate: Equatable, Sendable {
    // existing fields unchanged: controllerGeneration, sessionID, sequence, phase,
    // elapsedSeconds, normalizedLevel, engineLabel, outcome
    let preview: LiveTranscriptPreview?   // default nil keeps existing construction sites valid
    let historyDraft: HistoryDraftChange?  // default nil
}
```

- The controller fills `preview` with the latest accepted preview on every update for the session while
  `.recording`/`.transcribing`; it is `nil` before the first accepted preview and on `.idle`.
- `DictationProjection` adds `private(set) var preview: LiveTranscriptPreview?` and
  `var hudPresentation: DictationHudPresentation?`. `DictationHudPresentation` is the read-only HUD input
  `{phase ∈ {.recording,.transcribing}, elapsedSeconds, engineLabel, levels, previewText?}`.
- `accept` keeps every existing generation/session/sequence/phase-regression guard. For an accepted update it sets
  `preview` from a non-nil `update.preview`, otherwise preserves the same-session preview during
  `.recording`/`.transcribing`; it clears `preview` on `.idle`, on a new session and in `replaceController`. `levels`
  are appended only while recording and are **frozen during `.transcribing`**, cleared on `.idle`/new
  session/`replaceController`. A rejected update changes nothing, including `historyDraft`.
- The existing `recording` computed property may stay (`phase == .recording`); the HUD/runtime use the new HUD
  presentation so `.transcribing` is presentable. No state-string parsing drives this.

### 5.3 History draft model and store contract

Drafts are ordinary `TranscriptionHistoryEntry` values in the unchanged version-1 document. No persisted flag, new
field, extra document or title. A draft's text is the last accepted preview; after a successful final it is the final
transcript. `recordedAt` is fixed at draft creation and does not change on updates or replacement (SD-005).

`TranscriptionHistoryStore` adds (names illustrative; semantics normative):

```swift
enum HistoryDraftResult: Equatable, Sendable {
    case saved(TranscriptionHistoryEntry)  // created, or existing entry's text updated in place
    case retired                           // clear epoch changed or id was removed by Clear/cancel; write nothing
    case failed(HistoryStoreFailure)
}

func currentClearEpoch() -> UInt64
func upsertPreviewDraft(id: UUID, text: String, recordedAt: Date, sessionClearEpoch: UInt64) -> HistoryDraftResult
func removePreviewDraft(id: UUID) -> Result<Void, HistoryStoreFailure>
func append(text: String, recordedAt: Date, replacingDraftID: UUID?) -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>
```

- **Upsert.** Non-empty trimmed text only. If `id` exists: replace `text` in place, keep id, `recordedAt`, index;
  no reorder, cap unchanged. If absent and not retired: insert a new entry at the front with the given id and
  `recordedAt`, enforce the existing cap and oldest-first drop; return `.saved(entry)`. If `id` is retired (removed
  by Clear or by a previous removal; see SD-009/SD-013), or the supplied `sessionClearEpoch` differs from the
  store's current clear epoch, return `.retired` and write nothing. The epoch check is the **no-draft boundary**: it
  suppresses a preview upsert even when no draft id exists yet (for example Clear in the first 3 s, or Clear racing
  the first upsert). A preview session captures the epoch at recording start, not at first preview.
- **Remove.** Remove the entry with that id if present (atomic write; cap/order otherwise unchanged) and retire the
  id so a late upsert cannot recreate it. Absent id is a success no-op. Unreadable store → `.unreadableExistingFile`
  with no write.
- **Final append/replace.** If `replacingDraftID` exists, replace its text in place (same id/recordedAt/index) and
  return that entry. If it is nil or absent (cleared/removed/evicted), create a fresh entry with a new id and the
  given final `recordedAt` at the front (normal cap). This is how a post-Clear final still appears after Clear
  (SD-009). The existing 2-argument `append(text:recordedAt:)` is the same path with `replacingDraftID: nil`.
- **Clear.** `clearAll()` keeps the existing version-1 empty-document write, but success retires every removed id so
  old drafts cannot be re-upserted and increments a transient in-store clear epoch; a preview upsert whose session
  captured an older epoch is `.retired` even with a fresh/absent id. A failed Clear changes neither entries nor
  retired ids nor the epoch. The epoch is transient store state, not a history-document field.
- **Preservation.** All existing store guarantees remain: always-on, 1000 cap, newest-first, oldest FIFO drop, atomic
  writes, unreadable existing file is never overwritten/truncated/deleted, no transcript text in logs. `record(_:)`'s
  idempotence becomes an upsert: same id and same text → no-op; same id, different text → update text in place
  (position/recordedAt unchanged). This one change is what lets the final replace a draft through the existing
  `.output(..., history: .saved(entry))` outcome.
- **Projection.** `HistoryProjection` adds `applyDraftChange(_:)`: `.upserted(entry)` follows the same upsert rules
  and the existing `lastSuccessfulClearAt` guard for new entries; `.removed(id)` removes by id. Preview-only changes
  never set `statusText`. `record(.failed)` and terminal status text keep today's meaning. The reducer applies a
  `historyDraft` only when `state.dictation.latest == update` (i.e. the update was accepted).
- **Validation.** Trim with `.whitespacesAndNewlines` exactly like today; empty previews are filtered by the
  controller before any store call; empty final transcripts take the `.emptyTranscript` path without a history write.
  UUID/order/cap validation is unchanged. Failure is a typed `HistoryStoreFailure`, never inferred from a string.

### 5.4 Orchestration contract

- **Session start.** On `handleKeyDown` the existing start-recording path creates the session; the preview state is
  reset (no preview, revision 0, no draft id). After recording starts, the controller reads the store's current clear
  epoch through an injected seam and keeps it as the session's capture (taken before the first tick, so a later
  Clear always invalidates this session's preview upserts). It starts one preview loop task fed by the injected tick
  source. The production tick source sleeps 3.0 s before each tick and yields the next tick only after the previous
  one has been consumed; the loop awaits the whole preview attempt before asking for the next tick, so overlapping
  previews/queueing are impossible.
- **Tick.** Guard `.recording`, same session, not retired; obtain `currentAudioURL`; take a fresh whole-file snapshot
  to a unique temporary URL; call the injected transcribe closure with that snapshot URL under the 15 s per-attempt
  cap; await it. After every await re-check session/phase/attempt token before using the result. Trim the returned
  text; if empty or whitespace-only, treat as an ignored preview (R-012). On a non-empty result, assign the next
  preview revision, ensure a draft id exists (created at the first accepted preview), await the draft upsert, then
  commit/publish one accepted update carrying the preview (and `historyDraft: .upserted(entry)` when saved). Every
  preview upsert carries the session's captured clear epoch; a `.retired` result marks preview-history suppressed
  for the rest of that session (HUD previews continue, no further preview upserts are attempted, and the final save
  is not gated by the epoch). Remove the snapshot after its consumer returns (defer/owned task), including after
  failure/timeout/cancel.
- **No snapshot without the recording URL.** If no active file URL or snapshot creation fails, that tick is skipped
  with a typed debug log; recording continues; the next tick may try again.
- **Release.** `handleKeyUp` cancels/stops the preview loop and invalidates the in-flight preview attempt before the
  existing hold decision. It does not wait for the preview consumer. Existing short/missing decisions unchanged. On
  `.transcribe`: set `.transcribing`, publish an update retaining the last accepted preview so the HUD stays visible,
  and run the final attempt loop on the finalized recording URL. On terminal, set `.idle`, publish outcome; HUD then
  hides.
- **Final attempts.** At most two attempts. Each is the existing whole-file transcribe call with the 15 s cap. An
  attempt success is trimmed: empty → `.emptyTranscript` (no retry, no insertion, no history rewrite); non-empty →
  final history save (replace draft if one exists, else today's append) then insertion exactly as today (save is
  attempted before insertion; insertion is still attempted if the save failed; report both outcomes through the
  existing typed `DictationOutcome.output`). A failure is classified (SD-007): if attempt 1 failed transiently, wait
  the jittered gap (injectable sleep), re-check cancellation/shutdown, then attempt 2; otherwise terminate with the
  existing `.transcriptionFailed(reason)` outcome (status text unchanged in shape). Never a third attempt. The record
  and insert steps after each await keep the existing `!isRetired`, `!Task.isCancelled`, same-session guards.
- **Cancellation / shutdown.** See SD-012/SD-013. `cancelRecording()` keeps its recording-only scope; preview/draft
  cleanup must complete before its cancellation update/cleanup is considered done. Shutdown while `.recording`
  removes the draft; shutdown during `.transcribing` or the retry gap stops the loop immediately, suppresses any
  later final result/insertion, and leaves the last accepted preview entry. Existing owned-audio cleanup remains: a
  file is removed after its in-flight consumer returns, before shutdown completes.

### 5.5 HUD display and layout contract

The HUD has two read-only display modes derived from the accepted projection: **compact** (`previewText == nil`) and
**preview** (`previewText != nil`), while presented for `.recording` or `.transcribing`. Mode is a pure function of
the projection; no timers or I/O in the view.

- **Pure line selection/semantic (SD-010).** Add a pure helper:
  ```swift
  struct LiveTranscriptLines: Equatable, Sendable { let lines: [String]; let isTruncated: Bool }
  enum LiveTranscriptLayout {
      static let maxVisibleLines = 3
      static func visibleLines(text: String, columnWidth: CGFloat,
                               measure: (String) -> CGFloat) -> LiveTranscriptLines
  }
  ```
  Split on newlines; wrap each paragraph greedily using the injected single-line width function (force-break a word
  wider than the column by characters); drop only empty trailing/paragraph lines; take the suffix of at most 3
  wrapped lines. If **any** earlier text is hidden, prefix the first visible line with exactly one `…` (U+2026) and
  set `isTruncated`; otherwise no ellipsis. Never summarise, rewrite, merge or trim interior words.
- **Production font/colour.** Transcript uses `RecordingHudPalette.primaryText` at ~14 pt system font, left aligned,
  up to 3 lines. Exact line height/spacing/font metrics are agent-owned (SD-010); the structural rules above are not.
- **Height/frame.** Compact stays `min(140, visibleFrame.height)` high and `min(430, visibleFrame.width)` wide.
  Preview height is the compact height plus whatever the transcript block needs beyond the existing 48 pt waveform
  row: `92 + max(48, textBlockHeight)` (clamped to the visible frame). `textBlockHeight` uses the chosen font/line
  spacing for the actual 1…3 visible lines. Height is monotonically non-decreasing in line count, never exceeds the
  3-line cap, and changes only as needed. `hudFrame(in:visibleFrame, previewLineCount:)` keeps today's x/width and
  bottom-anchored `y = min(visibleFrame.maxY - height, visibleFrame.minY + 28)` so growth is upward. The existing
  `hudFrame(in:)` remains the compact case (existing assertions unchanged). Recompute/apply the frame before showing
  or when the line count changes.
- **Split/no borders.** Header stays a full-width top row; footer stays a full-width bottom row. The middle band is a
  horizontal row: waveform view constrained to 25% of content width on the left, transcript label to the remaining
  75% on the right, vertically centered; no vertical divider; no horizontal separator above/below the middle; no
  `NSBox`/border layer/hairline anywhere new. The waveform view is the existing `RecordingWaveformView` (reuse, do
  not create a second waveform instance), with the same palette drawing; its bars are simply drawn in the narrower
  column. No new label ("LIVE TRANSCRIPT" etc.) and no preview badge.
- **Unchanged chrome.** Existing six identifiers/strings/fonts/accessibility labels stay. Add exactly one transcript
  label with identifier `recording-transcript-preview`, accessible label "Live transcript preview" and value equal
  to the displayed preview text. This is the only added identifier/control; update the geometry test counts as in
  §11.4. The header text remains `● Listening…` and the footer hint is unchanged even while `.transcribing`
  (DEC-082 says unchanged; no new copy is authorised).
- **Visibility.** Show for `.recording` and `.transcribing`; hide for `.idle`/no presentation. At `.transcribing`
  render the last accepted preview and the frozen levels; compact if there was no preview. Nothing in the view
  performs I/O or reads the store.

### 5.6 Validation, privacy and ownership summary

| State | Owner | Persistence | Validation / failure |
|---|---|---|---|
| recording audio file | `AudioRecorder` / controller cleanup | temp file | existing ownership; removed after consumer returns |
| preview snapshot | controller attempt task | temp file | unique URL; whole bytes at tick; removed after consumer returns |
| preview text/revision/draft id/attempt token | `DictationController` actor | transient only | trimmed non-empty; generation/session/phase/sequence/attempt guards |
| latest accepted preview + levels + HUD presentation | `DictationProjection` (reducer state) | transient | existing update ordering guards; clear on idle/new session/replaceController |
| history entries incl. one draft | `TranscriptionHistoryStore` actor | `transcription-history.json` v1 | upsert/replace/remove/cap/unreadable rules above; never log text |
| HUD view state | `RecordingHudController` | none | read-only render of projection; no timers/I/O |
| preview tick/retry timing, jitter, timeout | controller + injected seams | none | constants 3.0 s / 15.0 s / 0.8–1.2 s; jitter source injectable |

Log only ids (session/draft/entry UUIDs), revision/sequence/attempt numbers, character counts, phase/outcome and typed
failure categories, and file paths. Never log preview or final transcript text, excerpts, prompts, credentials or
tokens (SD-011). Existing `EchoLogger`/`OfflineTestCase` rules apply.

## 6. Flows

- **F-001 — Recording starts, no preview yet.** Key-down; current compact HUD appears; no preview until a non-empty
  preview result is accepted; no History change; no insertion.
- **F-002 — First accepted preview.** At 3 s the loop snapshots the whole file, calls the configured transcribe seam,
  gets non-empty trimmed text, creates the draft (if store succeeds), increments revision, publishes the accepted
  update: HUD reflows to the 25/75 split and History has one entry.
- **F-003 — Later previews.** Each tick snapshots the then-current whole file; an accepted result replaces preview
  text/revision and updates the same History entry in place; HUD shows only the last ≤3 wrapped lines, with a leading
  ellipsis when earlier text is hidden; height grows upward as needed within the cap; no insertion.
- **F-004 — Preview failure/empty/timeout.** That attempt is ignored (no HUD/History change, no retry, no error UI);
  the previous preview remains; the next tick occurs 3 s after the attempt returns.
- **F-005 — Release → final success with a draft.** Release stops preview ticks/invalidates the in-flight attempt; HUD
  stays visible in `.transcribing` with the last preview; one whole-file final call (possibly retried per F-007)
  returns non-empty text; History entry's text is replaced in place with the final text; the final text is inserted
  once; phase idle hides the HUD. Preview text is never inserted or merged.
- **F-006 — Release → final success with no preview.** No draft exists; the HUD stays visible compact through
  `.transcribing`; final success uses the existing append + insertion path; idle hides. (Fast/short holds and
  previews that never succeeded take this path.)
- **F-007 — Final transient failure → retry → success.** Attempt 1 fails transiently; wait a uniform jittered 0.8–1.2 s
  with HUD still visible holding the preview; attempt 2 succeeds → same replace/insert as F-005, one insertion.
- **F-008 — Final failure after the allowed attempts.** No insertion; if a draft exists the last preview stays in
  History (no badge); phase idle hides HUD; existing failure status/outcome is surfaced.
- **F-009 — Final empty transcript.** No retry; no insertion; last preview stays in History; HUD hides at idle.
- **F-010 — Cancel while recording (incl. combo cancel).** Stop preview loop and invalidate in-flight attempt; discard
  audio/snapshot; remove the session draft (including any write that was in flight) so no entry remains; publish the
  existing `.cancelled` outcome; HUD hides; no transcription/insertion.
- **F-011 — Too-short / missing-audio hold.** Existing decision path; no preview ever ran; no History entry.
- **F-012 — History Clear during recording/transcribing (SD-009).** Successful Clear empties History, removes and
  retires any session draft, and increments the store clear epoch; later previews are HUD-only and cannot recreate an
  entry. This holds even before a draft exists (Clear in the first 3 s) or while the first preview upsert is in
  flight: the session captured its epoch at recording start, so every later preview upsert receives `.retired`. A
  later successful final is saved as a fresh ordinary entry after Clear. Failed Clear changes nothing.
- **F-013 — Shutdown.** While recording: treated as cancellation → remove draft, clean audio, no entry. During
  `.transcribing`/retry gap: stop retries immediately, suppress final result/insertion, leave the last accepted
  preview entry; HUD hides via shutdown projection clear. Audio cleanup still waits for in-flight consumers.
- **F-014 — Late/stale completion.** Preview result or draft write arriving after release/cancel/new session or after
  the final commit is dropped/compensated; it cannot change the HUD, recreate an entry, or overwrite final text.
- **F-015 — Preview draft persistence failure.** HUD still shows/updates the preview; no overwrite of an unreadable
  History file; preview store failure is logged typed. Final success still tries insertion with the existing
  independent save/insert outcomes.

## 7. Interface sketch

Names/labels below are illustrative and may be renamed; the types/fields and observable semantics in §5 are the
contract. The existing `transcribe`, `recordTranscript`, `outputText`, `removeFile`, meter and time seams stay.

```swift
// Controller boundary (new preview/history seams; production values must be supplied).
extension DictationDependencies {
    var currentAudioURL: @Sendable () -> URL?            // recorder's active file while recording
    var previewTicks: @Sendable () -> AsyncStream<Void>  // production: 3 s before first, 3 s after each consumed tick
    var previewSleep: @Sendable (TimeInterval) async -> Void // production Task.sleep; consumed by the 3 s tick source
    var snapshotAudio: @Sendable (URL) async -> URL?     // unique whole-buffer copy/finalized snapshot
    var currentClearEpoch: @Sendable () async -> UInt64  // read at recording start; store actor's transient epoch
    var previewDraftUpsert: @Sendable (UUID, String, Date, UInt64) async -> HistoryDraftResult // last arg = session epoch
    var previewDraftRemove: @Sendable (UUID) async -> Result<Void, HistoryStoreFailure>
    var finalTranscript: @Sendable (UUID?, String, Date) async -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>
    var retryJitter: @Sendable () -> Double              // unit fraction in [0, 1); delay = 0.8 + 0.4 * fraction
    var retrySleep: @Sendable (TimeInterval) async -> Void
    var attemptTimeout: TimeInterval                     // production 15; tests may shorten the clock seam
}

// Pure HUD layout (no I/O; deterministic with an injected measure).
struct LiveTranscriptLines: Equatable, Sendable { let lines: [String]; let isTruncated: Bool }
enum LiveTranscriptLayout {
    static let maxVisibleLines = 3
    static func visibleLines(text: String, columnWidth: CGFloat,
                             measure: (String) -> CGFloat) -> LiveTranscriptLines
    static func preferredHeight(lineCount: Int, lineHeight: CGFloat, lineSpacing: CGFloat) -> CGFloat // 140 base, 48 row
    static func hudFrame(in visibleFrame: NSRect, previewLineCount: Int) -> NSRect
}

// Projection/reducer hooks.
extension DictationProjection {
    private(set) var preview: LiveTranscriptPreview?
    var hudPresentation: DictationHudPresentation? { get }
}
extension HistoryProjection {
    mutating func applyDraftChange(_ change: HistoryDraftChange)
    // existing record(.saved(entry)) becomes update-in-place for an existing id
}
```

Provider classification helper (pure, exhaustive over typed values):

```swift
static func isTransient(_ error: TranscriptionError) -> Bool {
    switch error {
    case .transportUnavailable: true
    case let .api(statusCode, _): statusCode == 408 || statusCode == 429 || (500...599).contains(statusCode)
    case .audioUnreadable, .malformedResponse: false
    }
}
// plus: a timed-out attempt is transient; an empty transcript is not retried.
```

## 8. Assumptions and decision log

### 8.1 Inherited soft assumptions (from `.hai/state.yaml`; not normative)

| ID | Statement (soft) | Spec consequence |
|---|---|---|
| ASM-015 | The preview loop starts at key-down, the first tick is ~3 s in, only one preview request is in flight, and the next tick starts after the previous call returns plus the gap. | SD-001 adopts this schedule. If false, only the tick-start/tick-gap rule and timing tests change; R-002's 3 s, single-flight requirement and R-014 stay. |
| ASM-016 | The per-attempt timeout cap (~15 s) and exact transient-error classification are implementation choices. | SD-006…SD-008 pin 15 s and the explicit list. If the value is wrong, it is a constant/classification change in the controller and its tests; no human record changes. |
| ASM-017 | What happens when History is cleared during an active recording is undecided (draft recreated by later preview or resumed only for final). | SD-009 resolves the two-way choice: retire the draft for previews; final still saves fresh. If the human later prefers recreation, only the store/projection policy and its tests change. |

Feasibility note (not an escalation): a raw byte copy of an in-progress `.m4a` may not be a decodable container for the
provider. DEC-080 mandates the whole growing file through the existing endpoint, so the implementation may locally
finalize/re-encode a whole-buffer snapshot before upload without changing that semantic (SD-002). MV-001/MV-003 in §12
are the live evidence; if the snapshot is not decodable, fixing the snapshot packaging is implementation work, not a
human decision.

### 8.2 Agent-owned decisions (SD-*)

| ID | Decision, rationale, and affected requirements |
|---|---|
| SD-001 | **Preview schedule.** First tick 3.0 s after recording start; thereafter 3.0 s after the previous preview attempt returns (success/failure/empty/timeout); one loop/one in-flight attempt; no backlog; loop stops at release/cancel/shutdown. The production tick source sleeps through an injectable sleep seam so scheduling is deterministic in tests. Implements ASM-015 and DEC-080's 3 s. Affects R-002, F-002/F-003/F-004, T-001. |
| SD-002 | **Snapshot packaging and lifecycle.** Each tick makes a unique temporary whole-buffer snapshot of the active recording and passes that URL through the existing transcribe closure; the snapshot is fixed for that attempt and removed after the consumer returns. A local finalize/re-encode of the snapshot is allowed if needed to make it provider-decodable, as long as all audio up to the tick and none after is in it. The final call uses the finalized recording URL. Affects R-014, R-001, F-002/F-003/F-014, T-002. |
| SD-003 | **Preview non-success handling.** Empty/whitespace, failed and timed-out previews are ignored: no HUD/History change, no immediate retry, no user-visible status/error. The next tick is the only retry. Preview draft store failure is logged typed and never hides/stops the preview. Affects R-012, F-004/F-015, T-004/T-015. |
| SD-004 | **Ordering guards / final-wins.** Preview acceptance requires current controllerGeneration, session, `.recording` and attempt token at the result; release/cancel/shutdown invalidate the token. Projection rejects stale sequence/generation and folds a `historyDraft` only on an accepted update. After the final transcript commits, no preview/draft write may change the entry or HUD text. A preview accepted before release survives through `.transcribing`; a late result is dropped/compensated so it leaves no draft behind. Store writes are serialized and state is re-checked after every await. Affects R-013, R-003, F-014, T-005/T-006/T-007/T-016. |
| SD-005 | **Draft identity/persistence.** One draft id per session, allocated at the first accepted preview; same id and first-preview `recordedAt` are kept across later previews and the final replacement; the entry stays in place and is never visibly marked. Drafts are ordinary v1 entries (no schema field). If the session never had an accepted preview, the final uses today's new-entry append. Affects R-008, F-002/F-003/F-005, T-007/T-008/T-010/T-011/T-017/T-018. |
| SD-006 | **Per-attempt timeout = 15 s.** Applies to every preview attempt and each final attempt; on expiry the consumer task is cancelled (`Task.cancel()`) and the outcome is a transient timeout (never a success), with no result committed. The cancelled consumer's snapshot/audio file is removed only after that consumer returns. A retry after the timeout starts at the timeout bound without awaiting the cancelled consumer; the next preview tick is scheduled 3.0 s after the timeout. Shutdown cancels an in-flight attempt synchronously, registers it as orphaned, and awaits the cleanup of timed-out (caller-released) consumers with a 1 s bound before it returns; a consumer that ignores cancellation after the bound leaves its cleanup to the consumer return, which the runtime audio-task drain still awaits for release-owned attempts. Affects R-011, R-014, F-004/F-007, T-024/T-026. |
| SD-007 | **Transient classification.** Transient: `.transportUnavailable`, timeout, `.api` with 408/429/500–599. Non-transient: `.api` with any other status (validation/auth such as 400/401/403/404/422), `.audioUnreadable`, `.malformedResponse`, and empty/whitespace success. Classification uses typed `TranscriptionError` values only. Affects R-011, F-007/F-008/F-009, T-020/T-021. |
| SD-008 | **Jitter and injectable delay.** Delay = 0.8 + 0.4 × U where U is a uniform unit fraction from an injected source; the closed range [0.8, 1.2] is asserted at both bounds. The wait is injectable/cancellable so tests need no wall clock; cancellation or shutdown during the gap prevents attempt 2 immediately. Affects R-011, T-022/T-023. |
| SD-009 | **History Clear during recording (resolves ASM-017).** The store has a transient clear epoch incremented on every successful Clear; the controller captures it at recording start. Every preview draft upsert carries that session epoch and returns `.retired` when it differs from the store's current epoch, independent of whether a draft id exists. So a successful Clear removes any draft and suppresses all later preview upserts for that session, including Clear before the first preview or racing the first upsert; previews remain HUD-only. A later successful final appends a fresh ordinary entry after Clear (new id, post-Clear recordedAt, passing the existing clear guard) and is not epoch-gated. Clear before recording starts gives the new session the newer epoch and behaves normally. Clear during transcribing/retry has the same effect. Failed Clear changes no draft/history/epoch. Affects R-008, F-012, T-013/T-014/T-019/T-038. |
| SD-010 | **HUD layout details.** Pure `visibleLines` wrapping/last-three/ellipsis algorithm (single U+2026, only when earlier text is hidden); 14 pt `primaryText` transcript; height = 92 + max(48, text block height) for 1–3 lines, compact 140, bottom-anchored same y formula and width clamp; new `recording-transcript-preview` NSTextField with accessibility label/value; no divider/border views; no caret/animation requirement. Exact font metrics/line spacing are implementation-owned. Affects R-006, R-005, F-002/F-003, T-027…T-035. |
| SD-011 | **Logging privacy.** New diagnostics never contain preview/final transcript text or excerpts; log ids, revisions/sequences, char counts, typed outcomes/status classes and paths only. Existing logging contracts stay. This is a repository privacy invariant and an agent-owned rule (it has no separate INT-023 record); it affects the §5.6 privacy boundary, F-015 and T-036. |
| SD-012 | **Shutdown policy.** Shutdown while `.recording` is a cancellation: stop previews, remove the draft (no entry), existing audio cleanup. Shutdown during `.transcribing`/retry gap: stop the retry immediately, suppress the pending final result and insertion, keep the last accepted preview entry, and let existing in-flight-consumer/audio cleanup finish. `cancelRecording()` keeps recording-only scope (SD-013). Affects R-007, R-011, R-010, F-013, T-023/T-025. |
| SD-013 | **Cancellation compensation.** Cancelling a recording invalidates the preview session, stops the preview loop, and removes the draft/retires its id before cancellation cleanup is done. If a preview store write was in flight, the controller re-checks state after the await and compensates (remove/retire the just-created id) so no entry remains; a late result may not recreate it. An already-accepted earlier preview draft is not deleted by compensation for a later rejected preview. Affects R-010, R-013, F-010/F-014, T-006/T-012. |

## 9. Escalations

**None open.** No conflicting, missing or unsatisfiable human-approved requirement was found. ASM-017 is a soft
assumption resolved as a two-way choice by SD-009, not a human escalation. ASM-016 is resolved by SD-006…SD-008.
INS-010 is already satisfied. The mid-recording `.m4a` snapshot decodability risk is implementation feasibility
(§8.1 note), to be checked by the authorized env-gated live check, not a new human decision.

## 10. Use cases

| ID | Scenario and expected outcome |
|---|---|
| UC-001 | **Short hold, no preview.** Hold < 3 s; release. Compact HUD throughout; final transcription as today (one new History entry on success, insertion once; nothing inserted and no entry if final fails). No preview request. |
| UC-002 | **First preview.** Hold past 3 s with provider returning text. Around 3 s + latency the HUD reflows to the 25/75 split and History gains one draft entry; no insertion. |
| UC-003 | **Long recording, many previews.** Preview text updates; History entry remains one (same id/date/position); HUD shows only the last 3 wrapped lines with a leading ellipsis when earlier text is hidden; height caps at 3 lines; width stays 430; no dividers. |
| UC-004 | **Release with final success.** HUD holds the last preview through `.transcribing`; final whole-file text replaces the draft in place; the final text is inserted exactly once; HUD hides at idle. |
| UC-005 | **Final transient failure then success.** First attempt transient → jittered gap ≤ 1.2 s → second attempt success → replace/insert once. HUD visible with preview throughout. |
| UC-006 | **Final fails after retry** (or non-transient immediately). No insertion; last preview stays in History (no badge); HUD hides at idle; failure outcome surfaces. |
| UC-007 | **Final empty/whitespace.** No retry; no insertion; last preview stays in History. |
| UC-008 | **Cancel a hold after previews.** Existing combo-cancel path: preview loop stopped, audio/snapshot discarded, draft removed (no History entry), no transcription/insertion, HUD hides. |
| UC-009 | **Preview fails/times out, later succeeds.** Failed attempt is ignored (no retry, no UI error); last preview stays; next scheduled tick may succeed and update HUD/History. |
| UC-010 | **Late preview after release/cancel/new session.** Delayed result is dropped; no HUD/History change; final text is not overwritten. |
| UC-011 | **History Clear during recording.** Successful Clear removes any draft; later previews are HUD-only; final success still appears as a fresh post-Clear entry. Failed Clear changes nothing. |
| UC-012 | **Shutdown.** During recording → no entry (draft removed). During transcribing/retry → no further attempts, no insertion, last preview remains in History. |
| UC-013 | **History unreadable / preview draft save fails.** No overwrite/truncate/delete; HUD preview continues; preview failure logged typed; final save/insertion behave as today. |
| UC-014 | **No preview before release** (slow/failing provider). Compact HUD; final success uses normal append + insertion; final failure leaves no entry. |
| UC-015 | **History cap/ordering with drafts.** A new draft inserts newest-first under the 1000 cap (dropping the oldest by existing rule); later in-place updates/replacement do not reorder or re-cap. |
| UC-016 | **Stale update/generation.** An old-sequence or old-generation `DictationUpdate` is rejected; it cannot change preview text/levels/history projection. |
| UC-017 | **Clear before any draft exists, or racing the first preview upsert.** Clear in the first 3 s of a hold, or completing while the first preview draft upsert is in flight, leaves History empty: the session's captured clear epoch makes every later preview upsert for that session `.retired` (no entry), while HUD previews continue; a later final success still appends one fresh post-Clear entry. A new session starts with the newer epoch and can create its draft normally. |

## 11. Automated test plan

### 11.1 Constraints

All new tests are offline, deterministic XCTest in `Tests/EchoTests` using `OfflineTestCase`/`TestPaths` scratch URLs
and injected seams. No test in the default `swift test` may use a microphone, a real provider/network, real TCC,
the user's config/ADC/profile, the clipboard/pasteboard, or a real window presentation. Preview ticks, jitter, sleep and
timeout are injected/controlled (no reliance on wall-clock sleeps; a tiny explicit timeout seam may be used inside a
test). Logs/artifacts go under `ECHO_TEST_ROOT`. Tests must not be skipped, and no existing assertion is weakened;
the baseline 397 methods remain. New files must not name pasteboard tokens (the clipboard invariant audit scans test
source text).

### 11.2 New suites and test methods

**`Tests/EchoTests/LiveTranscriptionPreviewTests.swift`**

| ID | Method | Required assertions (R / UC) |
|---|---|---|
| T-001 | `testPreviewCadenceStartsAtThreeSecondsAndDoesNotOverlap` | With a controllable tick source: no preview before 3 s; a tick's preview runs to completion before the next tick is consumed; next tick only after the 3 s gap after return; only one request in flight at any time; no tick after release. (R-002; UC-002/003) |
| T-002 | `testWholeBufferSnapshotAtTickIsSelfContainedAndRemovedAfterAttempt` | Real temp recording content: tick 1 snapshot equals all bytes so far; append more; tick 2 snapshot equals the larger whole file; changing the original while the attempt is in flight does not change its snapshot; snapshot URL differs from the recording URL and is removed after return; final call gets the finalized whole file. (R-014, R-001; UC-002/004) |
| T-003 | `testAcceptedPreviewPublishesRevisionAndNeverInserts` | Accepted previews increment revision per session and are carried on published updates; `outputText` is never called during recording/preview; no final outcome exists yet. (R-003, R-008; UC-002/003) |
| T-004 | `testPreviewFailuresAndEmptyResultsAreIgnoredAndNextTickIsTheRetry` | Transport/API failure, timeout, and empty/whitespace previews leave the last accepted preview and History unchanged; no immediate second call; a later tick can succeed; preview store failure does not stop the HUD preview. (R-012; UC-009/014) |
| T-005 | `testPreviewLoopStopsAtReleaseCancelShutdownAndLateResultsAreDropped` | Delayed preview result/finish after release, cancel or shutdown never commits preview text/history; no new tick starts; generation/session changes drop old results. (R-013, R-002; UC-010/016) |
| T-006 | `testPreviewHistoryWriteRacingCancelCannotLeaveEntry` | With a delayed draft upsert, cancel completes and the store ends with no draft id (compensated/retired); a later store completion/replay cannot recreate it. (SD-013, R-010; UC-008) |
| T-007 | `testFinalSuccessWithPreviewReplacesDraftAndInsertsOnlyFinalText` | Draft text differs from final; final success yields one History entry with the final text (same id/date/position) and exactly one insertion of the final text, never preview text or a merge. (R-003, R-008; UC-004) |
| T-008 | `testFinalFailureOrEmptyKeepsPreviewEntryAndNeverInserts` | For failure-after-retry and whitespace-only success: preview entry remains, no insertion, HUD hidden at idle, existing outcome/status typing intact. (R-009; UC-006/007) |
| T-009 | `testPreviewRequestsUseOnlyTheConfiguredTranscribeSeam` | Preview and final calls go through the one injected transcribe closure with whole-buffer snapshot/final URLs; no other provider/config/permission seam is touched; final attempts reuse the finalized file URL. (R-001, R-014; UC-002/004) |
| T-037 | `testNoRollingWindowReconcilerOrSecondTranscribeSeamIsBuilt` | **Deferred-scope negative test (R-004).** Feed synthetic ticks spanning more than 30 s: every preview request uses the whole-buffer snapshot for that tick (monotonically whole, never a strict 30 s/overlap slice) and preview text is exactly that tick's provider return (no merge/reconcile with earlier previews or final). Source-audit the preview/controller path: no rolling-window/overlap/reconciler implementation symbol or branch and no additional transcribe seam/endpoint beyond the existing single `transcribe` closure; the audit is written to fail when any such symbol/branch or second seam is introduced. (R-004; DEC-081) |

**`Tests/EchoTests/LiveTranscriptionHistoryTests.swift`**

| ID | Method | Required assertions (R / UC) |
|---|---|---|
| T-010 | `testFirstPreviewCreatesDraftAndLaterPreviewsUpdateInPlace` | Store starts empty/with entries; first preview inserts exactly one newest entry; later previews change its text, not count/id/recordedAt/index; no preview marker; projection mirrors it. (R-008; UC-002/003) |
| T-011 | `testDraftKeepsIdRecordedAtAndPositionAndRespectsCap` | Draft id/date stay across updates; with a full 1000-entry store a new draft inserts at front and drops oldest by the existing rule; updates/replacement do not reorder or re-cap. (R-008; UC-015) |
| T-012 | `testCancelShortHoldAndShutdownWhileRecordingLeaveNoEntry` | Cancel after previews removes the draft; short hold/missing-audio/failed-start add none; shutdown while recording removes the draft; History returns to its prior entries. (R-010; UC-001/008/012) |
| T-013 | `testSuccessfulClearDuringRecordingRetiresDraftAndFinalStillSaves` | Clear removes the draft and retires its id; next preview upsert returns `.retired` without writing; final success after Clear appends a fresh entry with a new id and recordedAt > clear time; existing clear guard accepts it. (SD-009; UC-011) |
| T-014 | `testFailedClearDoesNotRetireDraft` | An unreadable/write-failed Clear leaves the draft and its text; a later preview upsert still updates it. (SD-009; UC-011/013) |
| T-015 | `testPreviewHistoryFailureNeverOverwritesUnreadableStoreAndDisplayContinues` | A permission/unreadable or write-failure store is unchanged by preview upsert; preview state still publishes; failure is typed/logged; existing unreadable-file protection holds. (R-012; UC-013) |
| T-016 | `testProjectionFoldsDraftChangesOnlyForAcceptedUpdates` | `DictationUpdate.historyDraft` applies only when `projection.latest == update`; stale sequence/generation update leaves both preview projection and History entries untouched; accepted updates upsert/remove correctly. (R-013; UC-016) |
| T-017 | `testPersistedHistorySchemaRemainsVersionOneWithoutDraftMarkers` | Round-trip JSON has `version: 1` and exactly the three existing entry keys; a draft entry reloads as an ordinary entry; no draft/preview field or visible marker exists. (R-008; UC-003/013) |
| T-018 | `testFinalRecordWithSameIdReplacesTextIdempotently` | `record(.saved(entry))` with an existing id replaces text in place (position/date unchanged); repeating the same save is a no-op; a new id still inserts newest-first. (R-008; UC-004) |
| T-019 | `testFinalAfterClearedDraftAppendsFreshEntryAfterClear` | With clear completed before final, replacement id is absent; final appends new id with post-clear recordedAt and the projection keeps it (existing `lastSuccessfulClearAt` guard does not drop it). (SD-009; UC-011) |
| T-038 | `testClearBeforeFirstPreviewAndDuringFirstUpsertSuppressesTheSessionDraft` | **No-draft boundary (SD-009/UC-017).** Capture the clear epoch at recording start. (a) Clear completes in the first 3 s, before any draft exists: the first and later preview upserts carry the session's old epoch and return `.retired`; History stays empty and no id is inserted. (b) Clear completes while the first preview upsert is in flight: whichever store order results, no draft exists after Clear, later preview upserts are `.retired`, and HUD previews continue. (c) A later successful final still appends one fresh post-Clear entry; a failed Clear leaves epoch/draft/history untouched. (d) A new recording started after Clear captures the new epoch and its first preview creates a draft normally. |

**`Tests/EchoTests/LiveTranscriptionRetryTests.swift`**

| ID | Method | Required assertions (R / UC) |
|---|---|---|
| T-020 | `testTransientClassificationMatrixAndExactlyOneRetry` | `.transportUnavailable`, timeout, 408, 429, 500, 503, 599 are transient; a transient first failure yields exactly two total attempts with a success on attempt 2; a transient second failure stops at two; a first success does not retry. (R-011; UC-005/006) |
| T-021 | `testNonTransientFailuresAndEmptyTranscriptAreNotRetried` | 400/401/403/404/422, `.audioUnreadable`, `.malformedResponse` and trimmed-empty success make exactly one attempt; no retry gap; expected terminal outcome (`.transcriptionFailed`/`.emptyTranscript`). (R-011; UC-006/007) |
| T-022 | `testRetryGapJitterIsWithinClosedRange` | Injected unit fractions 0 and 1 produce delays 0.8 and 1.2 exactly; the sleep seam receives the value; no delay on success/non-transient; only the final attempt loop uses it. (R-011; UC-005) |
| T-023 | `testCancelAndShutdownDuringRetryGapStopImmediately` | Cancellation/shutdown while waiting cancels the wait and starts no second attempt; shutdown marks retired and suppresses insertion; the sleep task receives cancellation. (R-011; UC-012) |
| T-024 | `testPerAttemptTimeoutIsFifteenSecondsAndCountsAsTransient` | The default cap is 15.0 (< 60); a timed-out first attempt is transient and retried once after the gap; two timeouts terminal; no third attempt; preview timeout is ignored with no retry. (R-011, R-012; SD-006; UC-005/009) |
| T-025 | `testShutdownDuringTranscribingSuppressesResultAndKeepsLastPreview` | Shutdown mid-attempt/gap: no further attempts, no insertion, last preview entry remains, HUD hides via shutdown projection clear; audio cleanup awaits any in-flight consumer. (SD-012, R-011; UC-012) |
| T-026 | `testAudioCleanupWaitsForTimedOutConsumerReturn` | A timed-out attempt whose consumer returns later: the snapshot/final file is not removed before that consumer returns, and is removed afterward; a late result cannot be accepted; retry does not block past its timeout bound. (R-014, R-011; UC-005/010) |

**`Tests/EchoTests/LiveTranscriptionHudTests.swift`**

| ID | Method | Required assertions (R / UC) |
|---|---|---|
| T-027 | `testVisibleLinesAreLastThreeAndEllipsisOnlyWhenEarlierTextIsHidden` | Pure helper: ≤3 lines; hidden earlier lines → exactly one leading `…` on the first visible line and `isTruncated == true`; exactly-fitting text has no ellipsis; never more than 3; no summary/merge. (R-006; UC-003) |
| T-028 | `testLineWrappingUsesInjectedMeasureAndPreservesText` | Deterministic injected width measure: greedy word wrap, forced character break for an over-wide word, explicit newlines create breaks, empty trailing paragraphs dropped, interior words unchanged, the chosen suffix is the last wrapped lines. (R-006; UC-003) |
| T-029 | `testPreviewHeightGrowsUpwardOnlyAsNeededAndCapsAtThreeLines` | Preferred height for 1…3 lines is non-decreasing, equals compact baseline while the text block fits the 48 pt row, grows only when needed, never exceeds the 3-line height; clamping to the visible frame works; bottom-anchored y keeps the bottom edge fixed while height/top changes. (R-006; UC-003) |
| T-030 | `testHudKeepsFourThirtyWidthAndAnchorsBottomEdge` | Preview frames keep width min(430, visibleFrame.width), same x centering, same bottom y formula; compact `hudFrame(in:)` assertions stay; visible-frame top clamp still works. (R-006; UC-003) |
| T-031 | `testCompactHudUnchangedUntilFirstPreviewThenSplitsTwentyFiveSeventyFive` | Offscreen HUD: compact geometry/state before any preview; after a preview update the waveform is constrained to 25% of the content width and the transcript to 75% (within layout tolerance); header/footer full width; a second preview does not shrink width. (R-005/R-006; UC-002/003) |
| T-032 | `testPreviewLayoutHasNoDividerViewsAndHeaderFooterStayFullWidth` | No separator/NSBox/hairline/border views in the HUD; no layer border added; existing listening/timer/engine/hint strings/fonts/accessibility labels and full-width placement unchanged; no new label/badge. (R-006, R-005; UC-003) |
| T-033 | `testHudStaysVisibleThroughTranscribingAndRetryHoldingPreview` | Render `.transcribing` after a preview: still presented, new preview label keeps the last text, levels frozen, timer frozen; a retry gap is still presented; no hide until `.idle`. (R-007; UC-004/005) |
| T-034 | `testHudHidesAtIdleAndStaysCompactWhenNoPreview` | No preview before first preview and in `.transcribing` without any preview → compact HUD visible; `.idle` → hidden; `replaceController`/new session clears preview. (R-005, R-007; UC-001/014) |
| T-035 | `testPreviewAccessibilityAndAdditiveIdentifierUpdatesGeometryExpectations` | New preview view has identifier `recording-transcript-preview`, accessibility label/value containing the displayed preview text; existing six identifiers still exactly once; total identifiers become 7 and controls 5; all other geometry test assertions stay (the §11.4 contract update). (R-006; UC-003) |
| T-036 | `testLoggingNeverContainsPreviewOrFinalTranscriptText` | Capture the offline log sink while a distinctive preview/final text flows through the controller/runtime; assert the text (and a distinctive excerpt) is absent while ids/counts/typed events are present; source-audit new/modified `EchoLogger` calls for no transcript interpolation. (SD-011; UC-003/013) |

### 11.3 Exact commands

Run from the worktree root; every `swift test` uses a run-owned `ECHO_TEST_ROOT` under `logs/`:

```bash
cd /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-023-live-transcription-hud
python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$PWD"
shasum -a 256 .hai/state.yaml
git diff --check
swift build
ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-023/tests-preview" swift test --filter 'EchoTests.LiveTranscriptionPreviewTests'
ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-023/tests-history" swift test --filter 'EchoTests.LiveTranscriptionHistoryTests'
ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-023/tests-retry" swift test --filter 'EchoTests.LiveTranscriptionRetryTests'
ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-023/tests-hud" swift test --filter 'EchoTests.LiveTranscriptionHudTests'
ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-023/tests-pasteboard" swift test --filter 'EchoTests.PasteboardInvariantTests'
ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-023/tests-full" swift test
```

A filtered command passes only with exit 0, a non-zero executed count and zero failures. An exit 0 with zero tests,
a name typo or a skipped suite is not a pass. `swift test` must execute all baseline methods plus the 53 new methods
(≥ 450 total) with zero failures/skips. Do not run live commands as part of these commands.

### 11.4 Existing tests: preservation and the allowed contract updates

The 397 baseline methods must still pass and must not be deleted, skipped, weakened or re-pointed, except these
assertions whose contract INT-023 explicitly changes:

1. `EchoTests.MainPageViewTests.testHUDUsesNativeNonactivatingPanelAndInjectedPresentationOnly` currently asserts the
   HUD hides on `.transcribing`. Update it to assert the HUD **stays presented** through `.transcribing` (holding the
   last preview/frozen levels) and hides only on `.idle`/`replaceController`; keep every other assertion.
2. `EchoTests.RecordingHudPaletteTests.testHudKeepsGeometryControlsAndAccessibilityLabels` asserts exactly six
   identifiers and four controls. Extend (not weaken) it for the one additive preview label: seven identifiers
   (`recording-transcript-preview` once), five `NSTextField` controls; all six original identifier/string/font/
   accessibility assertions remain; compact geometry stays 430×140; add preview-state geometry expectations.
3. `EchoTests.MainPageIntegrationTests` asserts the HUD is not presented during `.transcribing` after a release. Update
   only that expectation to assert the HUD **stays presented** through `.transcribing` (R-007); every other assertion
   is unchanged. This third test update was approved by the build-loop reviewers
   (`logs/hai-build-loop/INT-023/m1-review-r1.md`, `final-review-r1.md`). Code-review R1 noted the test-integrity exception but did not authorise the wording; this ledger row records the self-amendment explicitly.

All other existing tests (including `PasteboardInvariantTests`, `DictationFeedbackTests`, `DictationControllerBehaviorTests`,
`WindowLifecycleTests`, `MainPageStateTests`) must pass unchanged. `DictationFeedbackTests`' shutdown test now awaits the
asynchronous cleanup notification in a polling loop before its assertions (same assertions, R3). If one fails because of
the intentional `.transcribing` HUD/levels/draft-preparation change, report it and update only the changed
expectation with reviewer approval — never delete or weaken it. The baseline count is verifiable with
`grep -rhoE 'func test[A-Za-z0-9_]+' Tests/EchoTests/*.swift | wc -l` (397 before this work).

## 12. Manual verification checklist (live, env-gated; authorized for this intent)

Live microphone/provider checks are authorized for this intent by the task, but only through an explicit, opt-in gate:
the operator must set `ECHO_LIVE_TRANSCRIPTION_CHECK=1` in the shell and be using a real microphone + their real
configured provider credentials. These checks never run in `swift test` and are never a prerequisite for the offline
suite; when the gate is not set or live capability is unavailable, record **NOT RUN**, never PASS. Evidence (screen
captures/log excerpts, no transcript text in logs) belongs under `logs/hai-build-loop/INT-023/live/` or docs evidence
per the build loop's convention.

| ID | Steps | Expected |
|---|---|---|
| MV-001 | Gate on; launch the debug app with a working provider; hold right Option ~8–10 s, watching the real HUD, then release. | First preview appears at about 3 s + provider latency; HUD reflows to the 25/75 split; preview updates on later ticks; release keeps HUD visible through transcribing; final transcript replaces the preview and is inserted once. A mid-recording snapshot is accepted/decodable by the provider. |
| MV-002 | Gate on; hold ~20 s with continuous speech; inspect the real HUD (incl. above/below a light document and a dark terminal). | Width stays ~430 pt; at most last 3 wrapped lines visible; leading `…` only when earlier text is hidden; height grows upward only as needed and caps at 3 lines; header/footer unchanged/full-width; no divider borders. |
| MV-003 | Gate on; repeat MV-001 with each configured provider variant available (OpenAI and/or Gemini on Vertex). | Both go through the existing configured endpoint with the whole growing file; no new provider/auth/permission prompt; preview works for each provider that is configured; snapshots are accepted (if not, record the snapshot-format defect under SD-002). |
| MV-004 | Gate on; hold ~5 s with a preview, then make the final call fail transiently (e.g. drop network just before release), observe, restore network. | HUD stays with last preview; exactly one retry after ~0.8–1.2 s; on failure the HUD hides, last preview remains in History with no badge and nothing is inserted; on restored success it replaces and inserts once. |
| MV-005 | Gate on; hold ~5 s (preview visible) then trigger the existing combo-cancel (press another key); separately hold below the minimum and release. | Cancelled: HUD hides, no transcription/insertion, History has no entry for the session. Short hold: same no-entry outcome. |
| MV-006 | Gate on; hold with a preview, click History's Clear while still holding, keep holding for another tick, then release successfully. | Draft disappears and later previews do not reappear in History (HUD still previews); final success adds one fresh ordinary entry after Clear. A failed Clear leaves the draft. |
| MV-007 | Gate on; hold ~5 s with a preview, release into the retry gap, then Quit immediately. Relaunch. | No further provider attempt after Quit; no insertion; last preview is present in History on relaunch; no leftover session draft is recreated. |
| MV-008 | Gate on; after MV-001, inspect `~/logs/echo_diagnostics.log`. | No preview/final transcript text (nor a distinctive sample phrase) appears; only ids, counts, revisions/attempt classes and typed outcomes/paths. |

The live checklist is not part of the default automated suite; it is required evidence for the end-to-end claim in
G6 when the operator has the gate and capabilities.

## 13. Done gates

All commands run from the worktree root. Every gate is objective; G6 is the only env-gated live gate.

**G0 — Workspace/authority integrity.**
`python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$PWD"` reports the same
`source_root`, `worktree_root`, `branch` and `base_commit` as the header; `.hai/state.yaml` sha256 is
`e9e637ca57dc13262771cddb0ef9aa1d2f6935719e6323323ea00b776b962882`; `git diff -- .hai/state.yaml` is empty;
`git diff --check` exits 0. No second spec exists; this file is the only spec created.

**G1 — Build.** `swift build` exits 0; `git diff --check` exits 0.

**G2 — Full offline suite.** `ECHO_TEST_ROOT="$PWD/logs/hai-build-loop/INT-023/tests-full" swift test` exits 0 with
zero failures and zero skipped tests. `swift test list`/the run includes all baseline methods and at least the 50
§11.2 methods (`>= 450` executed total), including all four `LiveTranscription*` suites. No test performs a network,
microphone, provider, TCC, clipboard or window-presentation operation.

**G3 — New deterministic suites.** Each of the four `--filter 'EchoTests.LiveTranscription…Tests'` commands in
§11.3 exits 0 with a non-zero executed count and zero failures; every T-001…T-038 in §11.2 maps to an existing test
method in the diff, and every R-001…R-014 appears in the §11.2 mapping (R-004 explicitly via T-037). The new tests
use injected tick/jitter/sleep/timeout/store seams and pass with no live gate.

**G4 — Contract/source audit.** `PasteboardInvariantTests` passes unchanged (no new pasteboard API in sources or
tests). Diff contains no 30-second/rolling-window/overlap/reconciler implementation and no new provider/endpoint/
permission (asserted by T-037, which also audits for a second transcribe seam); the one transcribe seam is reused;
snapshots are whole-buffer; new logs contain no transcript/preview text; only the six existing HUD identifiers plus
`recording-transcript-preview` exist; existing tests pass except the allowed §11.4 expectation updates, which
are additive and preserve every original assertion.

**G5 — Docs.** `README.md` describes the live transcript preview and final retry/HUD behavior for users;
`devlogs.md` has a dated INT-023 milestone; this spec path is unchanged. No unrelated docs/spec files changed.

**G6 — Authorized env-gated live check (not part of `swift test`).** With `ECHO_LIVE_TRANSCRIPTION_CHECK=1`, a real
microphone and configured provider credentials, perform §12 MV-001…MV-008 and record PASS/FAIL with evidence.
Required for the end-to-end claim: MV-001, MV-003 (snapshot decodability) and MV-004 (final retry/visibility). If
the gate or capabilities are unavailable, record NOT RUN and do not claim G6; do not run these commands in the
default suite, CI or `swift test`.

**G7 — Scope.** Changed files are limited to this spec, implementation/test files under `Sources/superwhisper` and
`Tests/EchoTests`, `README.md` and `devlogs.md`; no `.hai`, `Package.swift`, `ios/`, `scripts/`, other spec,
release/install/commit/push action unless separately authorised.

## 14. Revision ledger

| Version | Change |
|---|---|
| draft 1 | Initial writer draft from `.hai/state.yaml` INT-023, DEC-080…DEC-085, INS-010 and ASM-015…ASM-017; baseline code inspection at `94694ac`; no independent review yet. |
| draft 2 | Independent review r1 returned FAIL with exactly two SPEC_BLOCKERs. SR1-01: added T-037 (whole-file/no 30 s window/no reconciler/no second transcribe seam; R-004) to §11.2 and cited it in G3/G4; counts now 38 new methods, ≥435 total, T-001…T-038. SR1-02: added a transient store clear epoch captured at recording start, passed on every preview upsert (`.retired` on mismatch) across §5.3/§5.4/§7/SD-009/F-012/UC-017, and T-038 for Clear before the first preview and during the first upsert. Deferred WARN/NIT findings were not changed. |
| R1 | Code-review R1 fixes. Final history replace is gated by a store-checked session-liveness token revoked synchronously by `shutdown()`; cancel/shutdown await an in-flight first-preview upsert's compensation before publishing; timed-out or cancelled attempts have their consumer task cancelled; shutdown awaits in-flight/cancelled consumer audio cleanup; `AVAudioEngineConfigurationChange` rebuilds the converter and restarts the tap; failed draft removal no longer emits `.removed`; `HistoryProjection.upsert` keeps id/recordedAt; HUD preview wrapping is cached. Records the approved capture-pipeline boundary change (`AVAudioRecorder` → `AVAudioEngine` + PCM + AAC encode), the accepted route-change handling, and the third authorized existing-test update. |
| R2 | Code-review R2 fixes. The liveness lock is held across the store's check → mutate → write (`HistorySessionLiveness.withLock`); cancelling a gate registers and cancels its attempt synchronously so shutdown cannot miss it; AudioRecorder start/stop and the queued configuration-change restart share one lifecycle lock; preview acceptances are tracked in a set and drained on cancel/shutdown; HUD preview repositioning runs on every render and the cache clears on hide. Corrects the R1 ledger/§11.4 attribution (the third test update was approved by the build-loop reviewers; R1 only noted it) and refreshes counts to 50 new / 447 total. |
| R3 | Code-review R3 fixes. `.transcribing` shutdown now cancels the active attempt synchronously through `cancelCurrentAttempt()` (gate finished, orphan id registered, task cancelled) and the orphan cleanup wait is bounded at 1 s with a typed timeout log; the configuration observer captures the notified engine and the restart re-checks it under the lifecycle lock; `DictationFeedbackTests`' shutdown test awaits the asynchronous cleanup notification before asserting. Counts refreshed to 53 new / 450 total. |
