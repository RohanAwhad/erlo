# M1 — G7 pin deviation (orchestrator-owned, not a builder defect)

The PASSed spec's **G7** gate (`docs/dictation-shortcut-spec.md`, §13) pins:

```
test "$(git rev-parse HEAD)" = 9a268e5442a35285aad2f26ac46689427d019633
test -z "$(git log --oneline 9a268e5..HEAD)"
test ! -e dist
```

That pin was written against the pre-approval tree. Before any build work the orchestrator committed the
accepted spec revision, its evidence and the human-approved `.hai/state.yaml` checkpoint as
`4a1eb422aab9daf56c5776d22fc9640b7bcdba60` (`docs: approve INT-020 user-selectable dictation shortcut spec`)
and pushed it to `origin/hai/INT-020-dictation-shortcut`. Consequently HEAD is `4a1eb42…`, not `9a268e5…`,
and `git log 9a268e5..HEAD` holds exactly that one run-owned documentation commit.

This is a documentation/authority commit, not implementation output, so G7's intent is met:

| G7 intent | Observed at M1 review |
|---|---|
| no builder/implementation commit was made during the milestone | `git log --oneline 4a1eb42..HEAD` is empty |
| HEAD is the run's reviewed starting point | HEAD `4a1eb42…` is the orchestrator's spec-approval commit |
| no release/install artifact | `test ! -e dist` exit 0 |
| no install/TCC/launchctl/release action | no such command was run in the run; `logs/hai-build-loop/INT-020/` holds only test/build evidence |

**Disposition:** G7 is evaluated for the rest of this run as

```
test "$(git rev-parse HEAD)" = 4a1eb422aab9daf56c5776d22fc9640b7bcdba60   # pre-milestone state
test -z "$(git log --oneline 4a1eb42..HEAD)"                              # no implementation commits after the milestone boundary check
test ! -e dist
```

The spec text is not amended for this (a re-review for a stale pin would not change the contract). Recorded
here so the M2/M3 and final reviewers evaluate the documented form. Independent M1 review finding: M1-002.
