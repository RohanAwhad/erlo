# INT-014 build-loop evidence

Curated, tracked copies of the INT-014 (`hai-implement-intent`) spec-loop evidence.
Run workspace: branch `hai/INT-014-clipboard-free-dictation`, base
`8bad157739290616465261d392de7fe1f9598d83`.

Raw runtime logs, build products, per-run test artifacts and the raw (git-ignored)
copies of the review reports remain local under `logs/hai-build-loop/INT-014/`.
`logs/` is git-ignored by this repository, so this directory keeps the audit trail
durable for later reviewers.

## Spec loop

- `spec-approved.json` — the `SPEC_APPROVED` handoff: workspace/session identity,
  exact spec and `.hai` hashes + `captured_through`, the 10-trace coverage table,
  the 12 use cases, 7 manual verification checks, done gates G0–G9 with their exact
  command blocks, milestone chunking M1–M2, unresolved soft assumptions, reviewer
  PASS evidence and the residual WARN/NIT dispositions carried into the build loop.
- `spec-reviews/spec-review-r1.md` — independent round 1: `FAIL`
  (1 `SPEC_BLOCKER`, 10 `WARN`, 5 `NIT`).
- `spec-reviews/spec-review-r2.md` — independent round 2: `FAIL`
  (1 `SPEC_BLOCKER`, 5 `WARN`, 3 `NIT`; 13 r1 items verified fixed, 3 partial).
- `spec-reviews/spec-review-r3.md` — independent round 3: **`PASS`**
  (0 escalation, 0 blocker, 7 `WARN`, 4 `NIT`). The reviewer reproduced the spec's
  self-consistency harness in its own simulated post-build tree: 10/10 gate blocks
  green and 16/17 negative controls red as claimed.

## Canonical spec

`docs/clipboard-free-dictation-spec.md` (draft 3, sha256
`777a9ae4667e6b83e4e090f03c8fe28e38e24671a483ad5bd4f07501bc9f0a8c`) is the
reviewed build contract. Its header keeps the draft status it had when reviewed;
approval is recorded by `spec-approved.json` and the r3 report, never by writer
self-approval, and the file is not edited after the approving review.

## Authority

`.hai/state.yaml` at the time of approval: sha256
`02aacad05d4c998255b8c9e1e866d1a087680e7cb1249b2019481588dc9f1581`,
`captured_through: seq-1482`, validator green. Human-approved INT-014
(`DEC-055`, `DEC-066`, `DEC-067`, evidence `H46`/`H51`) plus the preserved
INT-018/INT-009/INT-013/INT-003/INT-010/INT-006 records are normative. This spec
does not close INT-014's lifecycle and makes no GitHub, release or shipped-build
claim; those three decisions are recorded as unresolved escalations E-001–E-003.

## Build loop

The executable audit package is `docs/evidence/INT-014/clipboard-audit.md`
(enumerated pasteboard sites, complete token accounting, done-gate rows G0–G9
with recorded `rc`, documentation read-through, residual disclosures and the
manual checks marked NOT RUN).

- **M1 — `bd47af8`**: the guard suite
  (`Tests/EchoTests/PasteboardInvariantTests.swift`, 8 methods T-001–T-008) plus
  the one-line `AGENTS.md` convention entry. Independent review verdict
  `PASS_WITH_WARN` (1 `WARN`: `#filePath` identity check failed for
  symlink-canonicalised checkouts; 4 `NIT`s, no blocker). Gates G1–G3 green,
  reviewer-run G5 audit green, 336/336 tests.
- **M2 — `07ba442`**: the `WARN` repaired (both root and candidate paths
  canonicalised; verified load-bearing by mutation) and the cheap `NIT`s fixed,
  plus the evidence document, the devlogs phase entry and the offline acceptance
  checks. Independent review verdict **`PASS`** (4 documentation-only `NIT`s, 3
  fixed afterwards; the fourth is the pre-existing baseline test *names*, which
  §10.2 forbids renaming and which are disclosed rather than "fixed").
- **Final integrated review — `PASS`** over the whole run (fresh reviewer: all
  ten gates re-executed from the spec's own §12 blocks, 336/336 tests, 328
  baseline methods untouched, six mutation controls red, authority unchanged,
  no GitHub/release/install/TCC/live action). Five documentation-fidelity `NIT`s
  were fixed after that verdict and the same reviewer independently re-verified
  the exact final tree with a `PASS` addendum; one further documentation-only
  `NIT` (the historical G7 status snapshot in the evidence document does not
  enumerate a later evidence-index edit; every G7 assertion still passes) is
  disclosed, not fixed.
- Verbatim independent review reports: `build-loop/m1-review-r1.md`,
  `build-loop/m2-review-r1.md`, `build-loop/final-integration-review.md`
  (including the post-PASS addendum). Raw gate logs, control transcripts and the
  builder notes remain local under the git-ignored
  `logs/hai-build-loop/INT-014/`.
