# Coordinator r1 login-checkbox repair / source freeze

- Same inherited workspace/session as plan/handoff; worktree verify again returned source_changes empty.
- Read coordinator/r1/MainPageViewTests.log directly: lines18–20 show actual Off.performClick produced callback false instead of true. This is a real control behavior defect, not an assertion to relax.
- Root cause: allowsMixedState=true introduces Off→Mixed, while callback correctly translates only On to enabled. Removed tri-state behavior (allowsMixedState=false). Nil preference displays the intended future default On, explicitly qualified by existing 'Defaults on after setup is complete; choose Off anytime' detail; observed OS status remains separate and never inferred from the checkbox.
- Only EchoWindowController.swift and MainPageViewTests.swift changed for this repair. Existing Off→On performClick assertion preserved. Added testLoginDefaultCanBeExplicitlyDisabledBeforeSetupCompletes: actual initial nil checkbox click emits false once, no callback from render, requested Off remains through later actual LoginPolicy readiness transition. Total authored native tests now14.
- No build/test/typecheck gates run. Coordinator r2 owns verification; no pass claimed. No background jobs. Scope re-frozen after repair; coordinator notified before its next serial job. Existing r1 failure logs preserved.
