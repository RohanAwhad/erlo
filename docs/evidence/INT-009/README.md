# INT-009 build-loop evidence

Curated, tracked copies of the INT-009 evidence produced by the INT-009 HAI build loop
(branch `hai/INT-009-main-page`: milestones M1–M3 plus the separately authorized live
supplement). Provenance is that build loop; nothing here is hand-written summary.

These artifacts were relocated verbatim from the gitignored `logs/hai-build-loop/INT-009/`
tree after `logs/` stopped being tracked, so the evidence links in `devlogs.md` stay
durable for reviewers. Every file is byte-identical to its original — no reformatting.

- 38 markdown reports: builder plans/handoffs/retries, independent reviewer integration
  and safety-audit reports for M1–M2, milestone acceptances, defect resolutions.
- `spec-approved.json`: the spec approval record (spec/state hashes + build handoff).
- `m2-lead-preacceptance.log`, `m2-publication.log`, `m3-lead-preacceptance.log`,
  `m2-portable-evidence.json`: lead verification and publication records.
- `live-validation/`: authorization, live results, and `live-evidence.json`.

Raw runtime logs, build products, per-run test artifacts and live screenshots remain
local-only under `logs/hai-build-loop/INT-009/`. Historical `logs/...` paths inside these
copies are left as-is so they still record where each artifact was produced.
