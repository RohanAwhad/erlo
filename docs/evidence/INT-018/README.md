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
