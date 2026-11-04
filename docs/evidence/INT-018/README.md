# INT-018 build-loop evidence

Curated, tracked copies of the INT-018 (`hai-implement-intent`) spec-loop evidence,
branch `hai/INT-018-transcription-history`, base
`c1053c5b030ab2374b9b00d678b77e3730c2dbe3`. Provenance is the INT-018 run; these
files are byte-verbatim copies of the artifacts the independent reviewers produced
or the run's own handoff records.

Raw runtime logs, build products, per-run test artifacts and the raw (git-ignored)
copies of the review reports remain local under `logs/hai-build-loop/INT-018/`.
`logs/` is git-ignored by this repository, so this directory keeps the audit trail
durable for later reviewers.

## Spec loop

- `spec-approved.json` — the `SPEC_APPROVED` handoff: workspace/session identity,
  exact spec and `.hai` hashes + `captured_through`, 14-trace coverage table,
  automated-test plan, 14 use cases, done gates G0–G12 with commands, milestone
  chunking M1–M4, unresolved soft assumptions, reviewer PASS evidence and the
  residual WARN/NIT dispositions carried into the build loop.
- `spec/prior-session-h51-resolution.md` — evidence resolving the only
  `HUMAN_ESCALATION` (r1 SR-001): the prior session's recorded question-tool
  selection `INT-019 — feedback triage workflow (Recommended)` for H51's
  "get rid of int 15, 16,17, 9", with transcript path/sha and a verified
  reproduce command. No `.hai` record was changed.
- `spec-reviews/spec-review-r1.md` — independent round 1: `FAIL`
  (1 HUMAN_ESCALATION, 5 SPEC_BLOCKER, 6 WARN, 2 NIT).
- `spec-reviews/spec-review-r2.md` — independent round 2: `FAIL`
  (2 SPEC_BLOCKER, 5 WARN, 8 NIT; all r1 findings verified fixed).
- `spec-reviews/spec-review-r3.md` — independent round 3: **`PASS`**
  (0 escalation, 0 blocker, 3 WARN, 9 NIT).

## Canonical spec

`docs/transcription-history-spec.md` (draft 3, sha256
`67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408`) is the
reviewed build contract. Its header keeps the draft status it had when reviewed;
approval is recorded by `spec-approved.json` and the r3 report, never by writer
self-approval, and the file is not edited after the approving review.

## Authority

`.hai/state.yaml` at the time of approval: sha256
`02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`,
`captured_through: seq-1482`, validator green. Human-approved INT-018
(`DEC-059/060/061/062/068/069/070`, `INS-009`) plus the preserved
INT-009/INT-013/INT-014 records are normative; INT-014 completion is not claimed
by this run. GitHub issue #8 tracks the work in milestone `v1.0.0` and is not
mutated.

## Residual review items

The r3 PASS carries 3 WARN + 9 NIT findings; their build-time dispositions are
recorded in `spec-approved.json` (`residual_warn_nits`) and must be honoured by
the build loop (Clear disabled when empty/unreadable, catch-audit covers tests,
T-007 method set/coverage as named).

## Build loop (M1–M4) and final verdict

One execution worktree (`.hai-worktrees/INT-018-transcription-history`, branch
`hai/INT-018-transcription-history`) carried all milestones; an independent
builder/reviewer pair ran each one, and the reviewer-owned T-007 integration was
written and executed by the final reviewer.

| Milestone | Commit | Reviewer verdict | Notable repair / residual |
|---|---|---|---|
| M1 store + state contracts | `90734d9` | r1 `FAIL` → r2 `PASS_WITH_WARN` | r1 CODE_BLOCKER: permission-denied store was treated as absent and could overwrite; fixed with `stat(2)`/read error classification + fail-closed regressions |
| M2 clipboard-free output + composition | `5792c08` | `PASS_WITH_WARN` | 4 WARNs handed to M3/M4 (mid-save cancellation, rejected late terminal, copy ordering, stale fallback copy) |
| M3 History tab consumers | `f2d5007` | `PASS_WITH_WARN` | new M3-001 Clear vs in-flight-terminal ordering residual; carried WARNs owned by M4/final |
| M4 docs + clear-ordering fix + final integration | (this commit) | **`PASS`** | reviewer-authored T-007 8/8, G0–G12 green, 328/328 tests, release build green; M4-001 residual disclosed |

Evidence directories: `m1-reviews/`, `m2-reviews/`, `m3-reviews/`,
`m4-final/` (each holds the raw independent report(s), byte-identical). The
final reviewer wrote the T-007 methods into
`Tests/EchoTests/MainPageIntegrationTests.swift` (UC-001/002/003/006/007/008/011/013)
and produced `m4-final/…-integration.md` with the command/use-case/log/cleanup
record; `m4-final/…-review-final.md` is the accepting final verdict.

### Disclosed residuals (offline acceptance)

- `M4-001` WARN: a save initiated at/before a successful Clear but committed
  after `clearAll` stays in the authoritative store and is hidden from the live
  projection until reload (self-heals, no data loss, never resurrects cleared
  text). An exact live fix would need a store commit-generation contract, not
  required by any done gate.
- `M3-002`/`M3-003` WARN: mid-save cancellation and sequence-rejected terminal
  entries are store-authoritative and surface on the next load, not immediately
  in the live tab; regression-tested, spec-consistent.
- `M4-002`/`M4-003`/`M4-004` and earlier NITs: optional polish only (output-test
  docs wording, `INSTALL.md` not in the G9 allow-list, an additive test-name
  label, copy text-identity, render no-I/O evidence breadth).
- Physical/live checks: after the offline acceptance PASS the human authorized a
  manual validation loop (2026-10-31). Most MVs then passed live on an isolated
  preview bundle (distinct bundle id + private HOME): dictation through Gemini
  Vertex, HUD, per-tile Copy as the only pasteboard write, Clear, relaunch
  persistence, corrupt-store banner/no-overwrite, close/reopen and log privacy.
  MV-002 (insertion-unavailable) and MV-005 (1000-entry cap) remain offline-only,
  and the provider Test/TCC-change/next-login portions of MV-007 were not
  re-exercised. Full results, evidence and cleanup are in
  [manual-validation/manual-validation.md](manual-validation/manual-validation.md).
  The offline acceptance basis remains T-001/T-005/T-006/T-007 and the G-series
  gates.
