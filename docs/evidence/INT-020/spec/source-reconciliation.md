# INT-020 — source-input reconciliation after the worktree was prepared

Orchestrator-owned reconciliation record, written under the worktree contract's
"Source authority changes" procedure (`hai-build-loop/references/worktree-isolation.md`). It records a
source-checkout advance that happened after this run's worktree was prepared, its inspected scope, and
the explicit disposition. It does not change human-approved intent, does not copy source files into the
execution tree, and does not renew any review PASS by itself.

## Workspace identity (unchanged by this reconciliation)

```yaml
workspace:
  source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
  worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut
  branch: hai/INT-020-dictation-shortcut
  base_commit: 9a268e5442a35285aad2f26ac46689427d019633
session_id: session-6efac402-fdb9-406f-9935-0ca902b6af06
```

## What drifted

- Prepared baseline (recorded by `worktree.py prepare`): source `.hai/state.yaml` sha256
  `ee7d271c0afdc25a64582a430b49568ae3a2b0a5464c40a4c49d16447d1e9a83` (mtime 20:51).
- Observed at 21:05: source `.hai/state.yaml` sha256
  `4adc33adb99738a499cafbc758cfc2793a2f4408d82b0e8ebba7cd7339ccf15a`.
- Cause: a committed checkpoint in the source checkout — source HEAD moved
  `9a268e5` → `a21cad1` ("docs: checkpoint Input Monitoring grant intent"), parent exactly the base
  commit, source working tree clean.
- Scope of the diff (`git diff 9a268e5 a21cad1`): `.hai/state.yaml` only, +69/−2. It adds `H57`,
  `INT-021` (Input Monitoring grant) with `DEC-076`/`DEC-077`, `RES-021`/`RES-022`, `ASM-010` and one
  `open_questions` entry, and advances `snapshot.captured_through`
  `8afa6282-3e11-4d59-9667-6de528b1169f` → `2ee2e046-0536-458c-8e3a-febb88d2bbe7`.

## Inspected disposition: irrelevant to this run's INT-020 authority

- The execution-tree authority file `<worktree>/.hai/state.yaml` was not touched by this run and remains
  byte-identical to the base commit's copy: sha256
  `ee7d271c0afdc25a64582a430b49568ae3a2b0a5464c40a4c49d16447d1e9a83`, 1343 lines,
  `captured_through: 8afa6282-3e11-4d59-9667-6de528b1169f`.
- Programmatic comparison of the `human_approved` INT-020 block between `9a268e5` and `a21cad1`
  reports no changed line: the only intra-block difference is the appended `INT-021` entry that follows
  INT-020 before `agent_context:`. `H46`, `H54`, `H55`, `H56` compare byte-identical, as do
  `INT-020` and `DEC-071`…`DEC-075`.
- `bun .hai/scripts/validate-state.ts .hai/state.yaml` in the execution tree prints
  `valid: 16 intents, 69 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 58 evidence, 1 open questions`
  (unchanged).

Therefore the reconciled delta applied to this run is **none**: the run keeps the prepared authority
snapshot (no `.hai` write from the drift, no state copy, no re-preparation, no base-commit change).
Re-preparing the worktree at `a21cad1` would only add a different intent's records and would invalidate
the run's already recorded authority hashes for no INT-020 benefit.

`INT-021` is explicitly **out of scope** for this run: INT-020/DEC-071..075 (plus the later checkpointed
`DEC-079`/`DEC-080`) are the only authority named in builder and reviewer prompts, and the INT-021 surface
(Input Monitoring pane registration/grant) must not be implemented, expanded or partially landed in an
INT-020 diff.

**Delivery note (supersedes the earlier draft sentence "this branch does not modify `.hai/state.yaml`").**
At the time of this first reconciliation the execution tree did not modify `.hai/state.yaml`. It does now:
the human's round-2 answers were captured as `H60`/`DEC-079`/`DEC-080` (next section), so this branch
carries an additive three-hunk `.hai/state.yaml` delta on top of base `9a268e5`. The newer source copy
(`be3e4f2` + uncommitted `d9edfe8f…`) adds its own INT-021/INT-022 records and does not contain this run's
checkpoint, so the eventual delivery to `main` must reconcile the two additive deltas — the run's records
were renumbered above the source's union-max precisely so that merge is a pure union, not an ID collision.
That merge is a separate, human-authorized delivery step; this run does not merge.

## Reconciliation actions and evidence

1. Identity-only snapshot saved before acknowledge:
   [source-drift-20261104T2105.json](<logs/hai-build-loop/INT-020/source-drift-20261104T2105.json>)
   (git-ignored raw evidence; it contains `source_inputs` and `current_source_inputs` with
   `"source_changes": [".hai/state.yaml"]`).
2. `worktree.py acknowledge-source --worktree-root <worktree> --snapshot <that file>` → identity and
   current source fingerprints matched; baseline updated to sha `4adc33ad…`.
3. `worktree.py verify --worktree-root <worktree>` afterwards → matching four identity fields,
   `"source_changes": []`, exit 0.
4. Spec re-PASS: because the round-1 independent review stopped at the precondition and returned
   `FAIL`, the canonical spec is revised (draft 2) for the r1 findings and re-reviewed by a fresh
   independent reviewer before any build work. See `spec-reviews/` and `spec-approved.json` in this
   directory.

## Subsequent authority checkpoint inside the execution tree (not a source drift)

> **Superseded labels (annotated 2026-11-04 after the second source advance).** This section narrates the
> checkpoint as first recorded. Those three records were later renumbered to `H60`/`DEC-079`/`DEC-080` and
> the authority pin moved to `9c427a0c…` for the reasons and mapping table in the *second* advance section
> below; the record content, evidence and meaning are unchanged. Read the labels here through that mapping.
> The canonical spec already cites only the final IDs/pins.

Round 2 of the independent spec review returned `FAIL` with two `HUMAN_ESCALATION` findings
(`SR2-001` exact matching vs the implicit right Option default; `SR2-002` whether `fn` may be excluded
from bindable keys). Per the escalation contract the orchestrator paused and asked the human two
bounded questions; the human selected both recommended options. The answers were recorded through the
checkpoint protocol inside this execution tree, which is the only change made to the run's authority:

- `H58` (`type: explicit_selection`, `source_ref: session-6efac402-fdb9-406f-9935-0ca902b6af06#question-int020-spec-conflicts`)
  with the verbatim selections `q-exactness: "Exact match everywhere (Recommended)"` and
  `q-fn: "Allow fn to be bound (Recommended)"`.
- `DEC-078` under INT-020: exact matching applies to every binding, including the implicit right Option
  default (holding an extra modifier alongside right Option does not fire); `DEC-071`'s "keeps today's
  behaviour" reads as right Option remaining the default with no migration rather than tolerating extra
  modifiers. Evidence `[H55, H58]`.
- `DEC-079` under INT-020: `fn` (key code 63) is bindable as a modifier-only hold-to-talk shortcut like
  the eight physical modifier keys; Caps Lock stays excluded because it latches. Evidence `[H54, H58]`.
- `snapshot.captured_through` advanced to the question-answer reference above.

Resulting authority pins (verified): `.hai/state.yaml` sha256
`882aaf2a04878b0d7cc12c32087eae46ddb83b88af2ef9d117be0a7df029debf`, 1365 lines, validator
`valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`.
`INT-020`, `DEC-071`…`DEC-075` and `H46`/`H54`/`H55`/`H56` are unchanged; the delta is additive only.
`worktree.py verify` remains green (`"source_changes": []`) because the *source* checkout's copy was not
touched by this checkpoint — the edit lives only in the execution tree, so this is a run-local,
human-approved authority advance rather than a source-authority change. The canonical spec is re-pinned
to these values in revision 3 and re-reviewed by a fresh independent reviewer before any build work.

## Second source advance and ID-space reconciliation (same procedure)

While revision 3 was being written, the source checkout advanced twice more (`a21cad1` → `be3e4f2`,
uncommitted `M .hai/state.yaml` at `d9edfe8fd30760874340b7bfda45d4564c7d7b703f462873246d4af974743566`,
1523 lines) adding INT-022 (HUD visual language) and further INT-021 records (`H57`…`H59`, `DEC-076`…`DEC-078`).
Scope and disposition are unchanged: another intent's human-approved records only, no INT-020 record touched,
run authority stays the execution-tree copy. Reconciled again per the recorded procedure
(`verify --allow-source-drift` snapshot saved as
[source-drift-20261104T2305.json](<logs/hai-build-loop/INT-020/source-drift-20261104T2305.json>`),
`acknowledge-source` against it, `verify` green with `"source_changes": []`).

**Identifier allocation.** That advance consumed `H58` and `DEC-078` for INT-021, which would have collided
with this run's checkpoint records (`H58`, `DEC-078`, `DEC-079`) when the run branch is later reconciled into
`main`. The execution-tree records were therefore renumbered, without changing their content, evidence or
meaning, to IDs free in both the run snapshot and the newest source copy (union max before allocation:
`H59`, `DEC-078`, `INT-022`):

| Run record (unchanged content) | Final ID |
|---|---|
| Human question-tool selections (`exact match everywhere`; `fn` bindable) | `H60` |
| Exact matching applies to every binding, including the implicit default | `DEC-079` |
| `fn` bindable as a modifier-only hold-to-talk key; Caps Lock excluded | `DEC-080` |

`INT-020`, `DEC-071`…`DEC-075`, `H46`, `H54`, `H55`, `H56` remain byte-identical. Final authority pins:
sha256 `9c427a0cd44daefb8ec39a840db0323b0b5304cf362a4b69cae9b686f9928fad`, 1365 lines, validator
`valid: 16 intents, 71 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 59 evidence, 1 open questions`,
`captured_through: session-6efac402-fdb9-406f-9935-0ca902b6af06#question-int020-spec-conflicts`.
The canonical spec is re-pinned to these values (revision 3b) and re-reviewed by a fresh independent reviewer
before any build work.

## Third and fourth source advances and the delivery-time identifier renumbering

Two sibling intents delivered to `main` after this run was prepared, so the "pure union" assumption
recorded above no longer holds:

- **Third advance.** PR #13 (`hai/INT-022-amber-ember-hud`) merged as `e59ca85` (2026-11-05 11:00 EST),
  adding `H60` and `DEC-079` for INT-022 and advancing `snapshot` to `session-398e7722…` / `seq-589`.
- **Fourth advance.** PR #12 (`hai/INT-021-input-monitoring`) merged as `61b4b61` (11:08 EST), adding
  `OBS-011`…`OBS-014`. Union max before this delivery merge: `H60`, `DEC-079`, `INT-022`.

This branch's checkpoint records had been allocated as `H60`, `DEC-079`, `DEC-080`, which now collide
with INT-022's `H60`/`DEC-079`. INT-022's labels are locked by its merged spec
(`docs/amber-ember-hud-spec.md` cites them 27 times), so this run's records were renumbered a second
time, again without changing their content, evidence or meaning:

| Run record (unchanged content) | Final ID |
|---|---|
| Human question-tool selections (`exact match everywhere`; `fn` bindable) | `H61` |
| Exact matching applies to every binding, including the implicit default | `DEC-080` |
| `fn` bindable as a modifier-only hold-to-talk key; Caps Lock excluded | `DEC-081` |

Delivery merge `4a565bb` (parents `b47385c`, `61b4b61`) keeps `main`'s newer snapshot and every
INT-021/INT-022 record, appends `H61`/`DEC-080`/`DEC-081`, unions the two `devlogs.md` phase sets, and
resolves the code overlaps: the hotkey-unavailable detail keeps this run's binding-aware label but
drops the Input Monitoring claim INT-021 removed, and two INT-020 tests are aligned with INT-021's
`inputMonitoringAccess` tri-state API and with the binding-neutral HUD hint this run introduced
(INT-022's palette test asserted the old `Release right Option to transcribe` copy).

Validation after the merge: `valid: 18 intents, 75 decisions, 7 instructions, 24 research,
12 assumptions, 14 observations, 4 unapproved actions, 63 evidence, 1 open questions` (= `main`'s
counts plus exactly this run's three records); `swift build` green; `swift test` 416 executed,
0 failures, 0 skipped (397 from this branch plus the INT-021/INT-022 coverage).

**Historical artifacts are intentionally not rewritten.** The canonical spec, this run's review
reports, the code traceability comments and the acceptance pins still cite the branch-time labels
(`H60`, `DEC-079`, `DEC-080`) and the approved spec sha256 `4c3a790c…`; rewriting them would falsify
the verbatim review record and the approval pins. Apply the table above when reading those artifacts
against the merged `.hai/state.yaml`. Re-pinning the canonical spec to the final IDs would be a
`hai-spec-loop` action and is left to the human.
