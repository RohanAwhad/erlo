# M2 explicit Quit cleanup — escalation-router disposition

```yaml
route: PROCEED
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
  branch: hai/INT-009-main-page
  base_commit: 6383933dd67055179ee30df315dbdf65ddbb3b18
session_id: session-1cc5b908-5351-4702-bc4f-c77e9f208886
caller_phase: M2 consumer implementation
classification: two_way_decision
authority: agent_derived
decision: Preserve in-flight file ownership during ordinary retirement; explicit Quit must not authorize application termination before owned audio consumers have drained and their cleanup has run.
evidence:
  - spec.md:122 permits an in-flight request to return after cancellation, with no retired output/UI and eventual file cleanup.
  - spec.md:128 explicitly requires Quit to terminate after cleanup.
  - Sources/superwhisper/DictationController.swift:425-429 owns the transcription file until the asynchronous dependency returns and only then removes it.
  - Sources/superwhisper/DictationController.swift:461-477 retires the actor and stops recorder/sampler but does not synchronously drain an in-flight transcriber.
assumption_update_ids: []
next_skill: hai-build-loop
resume_after_checkpoint: none
```

These requirements can be met together without authority/spec edits: immediately stop eligibility, reject stale results and cancel scheduled work; for explicit Quit, track/drain the owned audio-consumer task before the delegate's termination reply. Permission-loss retirement may remain non-blocking. A deterministic suspended-transcriber fixture can prove that retirement is immediate but termination authorization waits until the fixture is released, the owned file is cleaned and no output is emitted. Do not claim actual process/global OS verification from that fixture. The builder chooses the smallest implementation; an inability to satisfy this existing contract must return a precise spec-change proposal rather than silently weaken it.
