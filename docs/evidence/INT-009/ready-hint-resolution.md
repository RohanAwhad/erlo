# INT-009: ready hint resolution

## Workspace
- source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
- worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
- branch: hai/INT-009-main-page
- base_commit: 6383933dd67055179ee30df315dbdf65ddbb3b18
- session_id: session-1cc5b908-5351-4702-bc4f-c77e9f208886

## Routing
- route: PROCEED
- caller_phase: Phase 1 / SPEC_WRITER
- authority: human_approved
- decision: Replace the rendered action button with a non-actionable ready/hotkey hint, keeping the setup window open and preserving hold-right-Option dictation.
- next_skill: hai-spec-loop (checkpoint completed)

## Exact question-tool provenance
- Question ID: int009-ready-cta
- Question: Once setup is ready, what should “Start dictating” do?
- Selected label, verbatim: `Show a ready/hotkey hint instead`
- Selected option description: `Replace the button with guidance; keep the setup window open.`
- DSH question call record: seq-234
- DSH tool-result record: seq-235, message id `14949c9f-d950-4978-972f-23aab682bf3a`
- Agent proposal: seq-233
- The existing transcript fetcher omits tool-result selections. The exact result was separately extracted from the same session's recorded `tool/result` event; no human-message id was invented.

## Checkpoint result
- Added A4 / H40 / DEC-043; removed resolved agent assumption ASM-007.
- Prior snapshot source_session remains in Git history and existing evidence refs remain unchanged.
- Active snapshot source_session: session-1cc5b908-5351-4702-bc4f-c77e9f208886
- captured_through: 14949c9f-d950-4978-972f-23aab682bf3a
- State SHA-256: bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb
- `npm run validate-state -- state.yaml`: exit 0, 10 intents / 43 decisions / 6 instructions / 6 assumptions / 44 evidence.
- `npm run render-state -- state.yaml --view summary`: exit 0; INT-009 has 13 decisions and no remaining assumptions.
- No code, spec approval, live API calls, application installation, permission changes or login registration occurred during this resolution.
