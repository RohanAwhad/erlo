# INT-020 build-loop evidence

Curated, tracked evidence for the INT-020 (`hai-implement-intent`) run —
"the dictation shortcut is user-selectable". Branch
`hai/INT-020-dictation-shortcut`, base commit
`9a268e5442a35285aad2f26ac46689427d019633`, worktree
`.hai-worktrees/INT-020-dictation-shortcut`.

These files are verbatim copies of what the independent reviewers produced or what the run
recorded; raw runtime logs, per-run test artifacts and the git-ignored originals stay under
`logs/hai-build-loop/INT-020/`. `logs/` is git-ignored by this repository, so this directory
keeps the audit trail durable.

## Spec loop

- [`spec-approved.json`](spec-approved.json) — the `SPEC_APPROVED` handoff: workspace/session
  identity, exact spec and `.hai` hashes + `captured_through`, trace coverage, automated tests,
  use cases, done gates, M1–M3 chunking, carried WARN/NIT dispositions.
- [`spec/source-reconciliation.md`](spec/source-reconciliation.md) — the two source-checkout
  advances observed during the run, their inspection, the `acknowledge-source` reconciliations
  and the ID renumbering that keeps a later branch-to-main union collision-free.
- [`spec-reviews/spec-review-r1.md`](spec-reviews/spec-review-r1.md) — independent round 1:
  `FAIL` at its own precondition (source drift), no body findings.
- [`spec-reviews/spec-review-r2.md`](spec-reviews/spec-review-r2.md) — independent round 2:
  `FAIL` (2 `HUMAN_ESCALATION`, 7 `SPEC_BLOCKER`, 12 WARN, 11 NIT).
- [`spec-reviews/spec-review-r3.md`](spec-reviews/spec-review-r3.md) — independent round 3:
  `FAIL` (1 `SPEC_BLOCKER`, 2 WARN, 11 NIT).
- [`spec-reviews/spec-review-r4.md`](spec-reviews/spec-review-r4.md) — independent round 4:
  **`PASS`** (no escalation, no blocker; 1 WARN, 7 NIT).

The two round-2 escalations were answered by the human through the question tool and captured
via the checkpoint protocol as `H60`/`DEC-079`/`DEC-080` in the run's `.hai/state.yaml`
(exact match applies to every binding including the implicit right Option default; `fn` is
bindable with Caps Lock the only exclusion).

## Milestones

- [`m1/`](m1) — M1 (contracts, persistence, matcher/capture/tracker, generalized monitor,
  commit `1ef5e01`): independent review r1 `PASS_WITH_WARN` (dual-backend sided-state hazard),
  r2 `PASS_WITH_WARN` after the single-owner fix. Includes
  [`m1/g7-pin-deviation.md`](m1/g7-pin-deviation.md), the recorded boundary-relative G7 form.
- [`m2/`](m2) — M2 (runtime, state and setup-page consumers, commits `31b74ba` + `9bdf232`):
  r1 `PASS_WITH_WARN`, r2 `FAIL` (capture completion rebuilt the monitor with the chord held),
  r3 `FAIL` (`M2R3-001`: the unchanged-binding capture completion never rebuilt, so the held
  chord could start a dictation), r4 **`PASS`** after the forced-rebuild/suppression fix.
  [`m2/boundary-correction.md`](m2/boundary-correction.md) records the premature `31b74ba`
  boundary commit and the corrected evidence/acceptance.
- [`m3/`](m3) — M3 (delegate integration tests + R-012/C-005 documentation, commit `2d19484`):
  r1 `FAIL` (the required devlog falsely reported an M2 r3 PASS and carried stale counts),
  r2 **`PASS`** after the documentation fixes. [`m3/m3-integration.md`](m3/m3-integration.md)
  is the reviewer-owned integration evidence (the G8 raw copy lives under the git-ignored
  `logs/hai-build-loop/INT-020/`).

## Residuals disclosed to the human

- `MV-001`…`MV-007` (physical install, Input Monitoring grant, real key replay, reserved
  conflict, quit/relaunch, conflict paths, `fn` hold-to-talk) are **NOT RUN** — this run made no
  live OS, microphone, provider, install, TCC or release action.
- Open NITs carried: `M2R4-001` (committed coverage for the suppression-latch clear/exactly-once
  edges) and `M2R4-002` (SD-007 mechanism wording); accepted older NITs `M2R2-002`,
  `M2R2-004`, `M2R3-003`, `M2R3-004`.
- Live-only premises: `M1R2-001` (single-owner monitor / poll `keyState` authority) and
  `M2-006` (pre-held `fn` seed) need `MV-001`/`MV-003`/`MV-007`.
- The spec's literal `G7` HEAD pin is historically unsatisfied by the run's own boundary
  commits; the recorded boundary-relative form is used (see `m1/g7-pin-deviation.md` and
  `m2/boundary-correction.md`).
