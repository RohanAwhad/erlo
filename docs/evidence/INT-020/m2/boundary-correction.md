# M2 boundary correction (orchestrator record)

Transparency record for a premature boundary commit in this run.

- `31b74ba` (`feat: wire the user-selectable dictation shortcut into the app`) was committed by the
  orchestrator at 2026-11-05 01:52:30 while the M2 round-3 independent review was still running. The
  review had produced a first-draft report whose verdict was `PASS`; the orchestrator copied that draft
  into `docs/evidence/INT-020/m2/m2-review-r3.md` and committed it.
- The reviewer's **final** round-3 report (same git-ignored path, since replaced with the final copy) was
  `VERDICT: FAIL` with `M2R3-001` (CODE_BLOCKER): completing a capture of the already-saved
  key-combination/bare-key binding performed no monitor rebuild, so the one-shot `suppressInitialBegin`
  gate was never applied to the installed poll-only monitor and the held chord could start a real
  dictation session. It also recorded `M2R3-005` (WARN) for this commit and the stale evidence file.
- Corrections applied: (1) `docs/evidence/INT-020/m2/m2-review-r3.md` now holds the reviewer's final
  `FAIL` report verbatim; (2) the builder fixed `M2R3-001` by forcing exactly one monitor rebuild on every
  successful capture-completion save (with the proven suppression), plus the unchanged-binding
  composition test and the M2-005 expectation update; (3) M2 acceptance is deferred to the round-4
  independent review on a quiescent tree, and the accepted M2 boundary is the commit that carries the
  round-4 `PASS` and the corrected evidence — not `31b74ba` alone.
- The product content of `31b74ba` is unchanged and was reviewed (its 17-path delta matches the reviewed
  content); only the evidence file and the acceptance label were wrong. The documented G7 form is
  re-evaluated at the corrected boundary.
