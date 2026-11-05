# INT-020 — independent spec review, round 1

Reviewer role: SPEC_REVIEWER (round 1, independent). Reviewed artifact: `docs/dictation-shortcut-spec.md`
(611 lines on disk; the review packet said 601), status `AWAITING_INDEPENDENT_REVIEW; not spec-approved`.
Workspace under audit: worktree `/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut`,
branch `hai/INT-020-dictation-shortcut`, base commit `9a268e5442a35285aad2f26ac46689427d019633`.

```
VERDICT: FAIL
```

**The mandated first step did not hold, so the substantive audit was not performed.** Per the review contract
("Expect matching `source_root`/`worktree_root`/`branch`/`base_commit` and `\"source_changes\": []`. If it does not
match, report FAIL with the observed JSON and stop."), I stopped at the precondition. Nothing below is a finding
about the spec's requirements, traces, I/O design, gates or test counts except where explicitly stated; those were
not examined.

---

## HUMAN_ESCALATION

### SR1-001 — Authority baseline drift: source `.hai/state.yaml` moved after this worktree was prepared

**Spec section/IDs:** preamble "Execution identity" (`docs/dictation-shortcut-spec.md:21-28`); gate **G0**
(`docs/dictation-shortcut-spec.md:535-551`).

**`.hai`/repo evidence (read-only, all commands run from the worktree or against `git show`):**

- Mandated command, run verbatim:
  ```
  python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify \
    --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut
  ```
  exits **1** with:
  ```
  ValueError: Source inputs changed: ['.hai/state.yaml']; reconcile before resuming
  ```
- Identity-only form (`--allow-source-drift`) prints the observed JSON recorded in the next section:
  `source_inputs[".hai/state.yaml"].sha256 = ee7d271c…` versus `current_source_inputs[".hai/state.yaml"].sha256 = 4adc33ad…`,
  `"source_changes": [".hai/state.yaml"]`. `source_root`/`worktree_root`/`branch`/`base_commit` all match the record.
- Cause is a **committed** advance of the source checkout, not uncommitted edits: `git -C <source_root> status` is
  clean (`## main...origin/main`), and source HEAD is
  `a21cad1864d4641c5eaf02da039567db20fbda3d` — *docs: checkpoint Input Monitoring grant intent* — whose parent is
  exactly `9a268e5442a35285aad2f26ac46689427d019633`.
- `git diff 9a268e5 a21cad1 -- .hai/state.yaml` (69 insertions, 2 deletions) adds **INT-021** (`:1007-1030`),
  `DEC-076`/`DEC-077`, `H57` (`:527-533`), `RES-021`/`RES-022`, `ASM-010`, one `open_questions` entry, and moves
  `snapshot.captured_through` from `8afa6282-3e11-4d59-9667-6de528b1169f` to `2ee2e046-0536-458c-8e3a-febb88d2bbe7`.
- The worktree's authority file is **byte-identical to the base-commit copy** (`<worktree>/.hai/state.yaml == git show
  9a268e5:.hai/state.yaml`, compared programmatically), so the frozen authority the spec pins is intact; only the
  *source baseline* moved.
- The drift touches no INT-020 record: the lines mentioning `INT-020`/`DEC-071..075` are identical in both revisions
  (7 lines, compared programmatically). INT-021 is a separate, later intent.

**Impact.** The loop's own precondition (frozen `.hai` authority during spec review) is currently violated. I cannot
certify a review grounded in a file that is no longer the source-of-record, and the spec's G0 gate is red in the live
workspace (SR1-002). This is an owner decision about *which* snapshot is authoritative, not something I can resolve by
reading code.

**Concrete question for the human.** Is the worktree snapshot at `9a268e5` (`captured_through: 8afa6282…`, sha256
`ee7d271c…`) still the authority for INT-020 — in which case reconcile the drift (`worktree.py verify
--allow-source-drift` output saved to a file, then `worktree.py acknowledge-source --snapshot <file>`) and re-run
round 1 — or should this worktree be re-prepared on `a21cad1` and the spec re-pinned to
`captured_through: 2ee2e046-0536-458c-8e3a-febb88d2bbe7`, sha256 `4adc33ad…`, validator counts as they then stand
(INT-021 adds 1 intent, 2 decisions, 1 instruction, 2 research, 1 assumption)?

---

## SPEC_BLOCKER

### SR1-002 — G0's `"source_changes": []` expectation is unsatisfiable in the current workspace

**Spec section/IDs:** `docs/dictation-shortcut-spec.md:535-551` (G0) and `:21-28` (identity paragraph pinning
`captured_through: 8afa6282…`, sha256 `ee7d271c…`, and asserting `verify` reported `source_changes: []`).

**Evidence:** running G0's first command now yields exit 1 (`Source inputs changed: ['.hai/state.yaml']`), so the gate's
stated expected result fails; the spec's own second gate command (`bun .hai/scripts/validate-state.ts`) and third
(`shasum -a 256 .hai/state.yaml`) still pass, which isolates the failure to the source-drift term.

**Impact.** An accepted implementation on this worktree would fail G0 as written, at every gate run, until the drift is
reconciled; and if the worktree is re-prepared at `a21cad1`, G0's pinned `captured_through`/sha256 become wrong and the
gate fails for the opposite reason. Either way the document as written is not currently runnable to its stated result.

**Concrete correction (one of):**
1. Reconcile the environment and re-pin the identity paragraph + G0's expected sha/`captured_through` to the reconciled
   baseline (no other spec change needed), or
2. Split G0: keep the *worktree-local* invariants (`shasum`, validator summary, `git status --porcelain`) as the
   hard pre-build gate that the builder/reviewer must always satisfy, and move `source_changes: []` into an explicitly
   orchestrator-owned pre-flight statement so a coordinator-side checkpoint of a *different* intent does not read as a
   spec-gate failure. Option 2 keeps the guard while making the spec's pass condition achievable across a long loop.

I am not asserting the writer was wrong about the facts at write time — the pinned sha256 does match the worktree file
exactly (`ee7d271c0afdc25a64582a430b49568ae3a2b0a5464c40a4c49d16447d1e9a83`, 1343 lines). The blocker is that the
gate is now false and the spec does not say what to do about it.

---

## WARN

### SR1-003 — Re-preparing at `a21cad1` would surface an out-of-scope intent to the builder

If the human chooses re-preparation, `<worktree>/.hai/state.yaml` will then contain **INT-021** (Input Monitoring
registration/grant, `DEC-076`/`DEC-077`). INT-021's subject touches the same `SetupState`/`SetupReadiness` and
`PermissionGuidance` code that any INT-020 setup-page edit touches, so a builder reading state.yaml could fold Input
Monitoring work into an INT-020 diff. If re-preparation is chosen, the build prompt should name INT-020/DEC-071..075 as
the only authority for the run.

### SR1-004 — Spec file length differs from the review packet

Packet says 601 lines; `wc -l docs/dictation-shortcut-spec.md` → **611**. Harmless (packet metadata), noted only so the
next round's packet is accurate.

---

## NIT

### SR1-005 — G0 documents a `tsx` workaround rather than pinning one runnable form

`docs/dictation-shortcut-spec.md:549-550` explains that `npm --prefix .hai run validate-state` is "equivalent … once
`.hai` dependencies are installed" and that `tsx` is not on PATH. The `bun` form does work here (verified below), so
this is editorial: either drop the parenthetical or state it as the fallback with the exact failure it addresses.

---

## Verified trace coverage

**NOT ESTABLISHED — not performed in this round.** Per the stop rule, I did not read `INT-020`/`DEC-071..075`/`H46`/
`H54`/`H55`/`H56` in full, did not trace any `R-*`, and therefore cannot state `R-*` → record pairs or a count of
applicable normative records versus covered ones. I verified only two authority-level facts: (a) the worktree
`state.yaml` is byte-identical to the base commit's copy and validates; (b) the drift between the worktree copy and
source HEAD is confined to INT-021 and `snapshot.captured_through`, with the `INT-020`/`DEC-071..075` lines identical
in both revisions. Any trace table produced this round would be unverified, so I am not producing one.

## Gate execution evidence

All commands run from `<worktree>`, read-only.

| # | Command (as the spec pins it) | Observed (trimmed) | Spec expectation | Match |
|---|---|---|---|---|
| 1 | `worktree.py verify --worktree-root <worktree>` | exit 1; `ValueError: Source inputs changed: ['.hai/state.yaml']; reconcile before resuming` | exit 0, matching identity, `"source_changes": []` | **NO** |
| 2 | same, `--allow-source-drift` (diagnostic only) | full identity JSON; `source_changes: [".hai/state.yaml"]` | — | n/a |
| 3 | `bun .hai/scripts/validate-state.ts .hai/state.yaml` | `valid: 16 intents, 69 decisions, 7 instructions, 18 research, 7 assumptions, 10 observations, 4 unapproved actions, 58 evidence, 1 open questions`, exit 0 | identical string | **YES** |
| 4 | `shasum -a 256 .hai/state.yaml` | `ee7d271c0afdc25a64582a430b49568ae3a2b0a5464c40a4c49d16447d1e9a83`, 1343 lines | `ee7d271c…`, 1343 lines | **YES** |
| 5 | `git status --porcelain` | `?? docs/dictation-shortcut-spec.md` (nothing under `.hai/`) | exactly that | **YES** |

Not run: **G1** (`swift build`), **G2–G5** (suite counts / `swift test list` totals), the `test -z` / `grep` /
`test ! -e dist` tripwires, and every `swift test --filter` gate — the review stopped at G0, so no claim is made about
them, including the spec's stated `336` discovered methods and `T-001: 8, T-002: 7, T-003: 6, T-008: 5` counts.

### Observed identity JSON (verbatim, `--allow-source-drift`)

```json
{
  "source_root": "/Users/rawhad/1_Projects/personal_projects/superwhisper",
  "worktree_root": "/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-020-dictation-shortcut",
  "branch": "hai/INT-020-dictation-shortcut",
  "base_commit": "9a268e5442a35285aad2f26ac46689427d019633",
  "source_inputs": {
    ".hai/state.yaml": {
      "sha256": "ee7d271c0afdc25a64582a430b49568ae3a2b0a5464c40a4c49d16447d1e9a83",
      "mode": 420
    },
    "docs/dictation-shortcut-spec.md": null,
    "spec.md": {
      "sha256": "f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff",
      "mode": 420
    }
  },
  "current_source_inputs": {
    ".hai/state.yaml": {
      "sha256": "4adc33adb99738a499cafbc758cfc2793a2f4408d82b0e8ebba7cd7339ccf15a",
      "mode": 420
    },
    "docs/dictation-shortcut-spec.md": null,
    "spec.md": {
      "sha256": "f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff",
      "mode": 420
    }
  },
  "source_changes": [
    ".hai/state.yaml"
  ]
}
```

Note `"docs/dictation-shortcut-spec.md": null` in `source_inputs`: the spec was an input declared absent at prepare
time, which is why its own untracked presence in the worktree is expected and not drift.

## Code/test-impact verification

**NOT VERIFIED.** I did not read `Sources/superwhisper/**`, `Tests/EchoTests/**`, `Package.swift` or the prior intent
specs, so I make no claim about whether §4.1's change list is complete, whether the hotkey/`ModifierMonitoring`/
`PersistedConfig`/`withConfigLock`/`reconcileController` baseline facts are accurate, or whether any test fixture update
is missing. Statements in the spec about file:line baselines are therefore neither confirmed nor refuted here.

## Evidence supporting the verdict

- The single mandated precondition command exits 1 with `Source inputs changed: ['.hai/state.yaml']`; the contract
  makes a non-empty `source_changes` a FAIL.
- The drift is real and committed (`source_root` HEAD `a21cad1`, clean tree), not a tooling artifact: baseline sha
  `ee7d271c…` ≠ current `4adc33ad…`.
- The drift is **scoped to a different intent** (INT-021) and to `snapshot.captured_through`; the worktree authority
  file is byte-identical to base `9a268e5` and validates cleanly — so remediation is cheap and the spec's pinned
  facts about the worktree copy are accurate.
- The spec's own G0 gate asserts `"source_changes": []`, which is currently red; that is a document-level satisfiability
  blocker (SR1-002) requiring either reconciliation + re-pin or a G0 split.
- Because the authority baseline is unresolved, certifying the draft's traces, coverage, gates and test counts on this
  snapshot would not be trustworthy; I declined to do so rather than produce an unverified PASS/FAIL on the spec body.

**Next action for the orchestrator:** resolve SR1-001 (reconcile or re-prepare), then re-run spec review round 1. No
spec edit was made by this reviewer.
