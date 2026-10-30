# INT-009 M2 acceptance

- Decision: accept **M2**, not final INT-009 delivery, on independent round-2 **PASS**.
- Review: [independent report](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/m2-review-r2/integration.md>), SHA256 `11b369dc71622e020010e63454ef807975a3361d4b73347ebc192947d51d2717`.
- Accepted snapshot: HEAD `69638897ef2604be2dc149260a78ada82550b7ec` plus tracked diff SHA256 `c0c0a34dbace204aac8c378de29f79c6c45c14626d06f7ce1096f724c22afb56` and all in-scope untracked sources/tests; the complete 82-file snapshot is pinned in the review.
- Lead independently rechecked every snapshot hash/mode, status/diff, all 98 reviewer evidence hashes, report hash and worktree identity before any acceptance metadata changes: [raw verification](</Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/m2-lead-preacceptance.log>).
- Workspace retained: `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page`; branch `hai/INT-009-main-page`; immutable base `6383933dd67055179ee30df315dbdf65ddbb3b18`; human session `session-1cc5b908-5351-4702-bc4f-c77e9f208886`.

## Accepted outcome

Actual persistent setup controls, provider checks, read-only recording HUD, close/Dock/Quit callbacks, login policy and diagnostics now consume the accepted state/backend contracts through the production runtime. Native Quit and permission retirement revoke queued work/output before asynchronous actor retirement; owned audio cleanup still precedes termination. Newly observed saved settings govern the next idle session without changing a busy session's pinned configuration.

- Independent component gates: 20 commands; both discovery forms 240; full regression **240/240**, original115/M1206/priorM2232 retained.
- Independent compiled integration: **291/291**, expanded to **311/311** against freshly built production objects and actual native controls with injected I/O boundaries.
- Prior C001/C002/W001 closed by independent reproductions. No open CODE_BLOCKER/SPEC_CHANGE_REQUESTED/HAI_CHANGE_REQUESTED/WARN.
- N001 is optional sample-output spelling only (`authorized` vs actual `granted`); assigned to immediate M3 documentation reconciliation before final independent review, not silently discarded.
- Final T-009 named integration suite, final T-011 documentation reconciliation, release build and overall final PASS remain M3.
- MV-001..006 physical/live portions remain **NOT RUN**. No app installation, release/version change, live provider call, personal config/ADC access, microphone/clipboard/TCC/login mutation or real-focus acceptance occurred.

## Publication and immutable evidence policy

- Publication is limited to the dedicated branch and accepted M2 source/tests/docs plus relevant checkpoints, phase history and verified evidence. No merge, PR, release or worktree cleanup.
- The independent report and raw attempts are immutable. Lead-only acceptance/devlog/checkpoint metadata added after snapshot verification are not falsely presented as reviewer-authored content.
- Retain portable reports, selected exact raw command logs, runner/fixture source, compact source/diff/hash manifests, and representative synthetic native images. Compiled integration executables, scratch builds/caches, recursive generated-artifact inventories, duplicate source/diff snapshots, redundant successful builder-gate logs and other synthetic captures stay local, not in Git. Every failed gate's raw log and both independent reviewers' actual integration/component results remain versioned. Their immutable manifests may still describe retained local files; this is explicit curation, not erasure of failed attempts.
- All failed builder/reviewer attempts remain available and selected failure evidence is versioned. Raw logs/diffs may preserve harmless compiler/test whitespace; product/docs/metadata whitespace is checked separately rather than rewriting frozen evidence.
- Durable-team capacity was reached. Round 2 used fresh independent subagent `0520e7da-127f-4693-9b86-104b27160428`; no builder or prior reviewer context was reused. Its final notification confirms all five jobs collected and all writes frozen.
