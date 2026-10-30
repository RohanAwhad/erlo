# INT-009 M2 builder plan / typed I/O

## Identity and authority
- source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
- worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
- branch: hai/INT-009-main-page; base_commit: 6383933dd67055179ee30df315dbdf65ddbb3b18
- session_id: session-1cc5b908-5351-4702-bc4f-c77e9f208886
- Start HEAD: 69638897ef2604be2dc149260a78ada82550b7ec. Worktree verify succeeded before writes.
- Actual spec SHA f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff; state SHA bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb; captured_through 14949c9f-d950-4978-972f-23aab682bf3a. Separate SPEC_APPROVED and spec-review-r1 establish approval despite preserved draft header. M1 independent r2 PASS read; C001/C002/C003 preserved.
- Preexisting untracked checkpoints 0012-delivery.json and 0013-implementation.json are lead-owned; do not change.

## Outcome / exact scope
M2 spec §12: actual R001..015 consumers (R014 documentation reserved to lead/M3), T006/T008/T012 plus runtime-boundary/regression tests. Two surfaces only: retained grouped setup + nonactivating recording HUD. DEC043 ready hint is nonactionable; no Start dictating or Speak/Services UI. Existing registered Service/backend and packaging remain untouched. Both committed direction images opened with read_image; 02b not selected.

## Actual flow and typed contracts
- EchoAppDelegate owns MainPageRuntime and the retained EchoWindowController/RecordingHudController. Lifecycle callbacks call runtime launch/show/shutdown; ordinary recording/render never activates or presents setup.
- MainPageRuntime is justified as the single production event/effect runner with injectable real I/O, not an alternate test coordinator. AppDelegate delegates all main-page actions/effects to it. Small `MainPageDependencies` closure struct centralizes required config/prefill/auth/provider/permission/monitor/actor/login/diagnostic/output boundaries, with explicit live factory and no global test mode.
- UI receives `render(_ state: AppState)` immutable snapshot; HUD receives `render(_ projection: DictationProjection)`. Rendering performs no config/network/login/permission/output I/O. Structured generation/session/sequence/phase/levels/pinned engine feed HUD; legacy strings never determine phase. Typed outcome remains visible in setup.
- Exact setup callbacks: `onDraftEdited: ((SetupDraft) -> Void)?`; `onSaveSettings: (() -> Void)?`; `onSelectProvider: ((TranscriptionProvider) -> Void)?`; `onTestConnection: (() -> Void)?`; `onRequestMicrophone/onRequestAccessibility/onRequestInputMonitoring/onRefreshStatus/onRunDiagnostics/onRunOutputTest/onOpenPrivacySettings/onRetryLogin: (() -> Void)?`; `onLoginEnabled: ((Bool) -> Void)?`; `onAdvancedChanged: ((Bool) -> Void)?`. No ready or Speak callback. Normal UndoManager/Edit responder chain retained. Programmatic render does not trigger callbacks.
- HUD construction accepts explicit presentation closures `(NSPanel) -> Void` for order-front-regardless/order-out (live defaults); tests inject spies, never actually show a window. Panel remains non-key/non-main/nonactivating/floating, no controls or first responder/pasteboard/activation calls. Setup constructor constructs only; intentional production show goes through delegate/runtime closure.
- Runtime `send(AppEvent)` => actual AppStore reducer => AppEffect => injected production I/O => completion events => render. `connectionTestRequested` yields exactly one immutable ConnectionRequest (minimal AppEffect seam), snapshotting saved config/current auth context after explicit refresh; production invokes M1 ProviderConnection validator with 15-second HTTP/token defaults. Before completion, reobserve latest config AND ADC context, then apply identity-bound result so mid-metadata ADC edits cannot green stale receipt.
- Login event/effects bridge actual settled setupReadiness to existing LoginPolicy. Persistence result precedes OS reconcile; explicit Off/latest revision wins. Startup/Refresh query only; explicit toggle/Retry or first missing-preference completed setup triggers reconcile. Existing real LoginItemAdapter retained.
- Monitor behavior protocol only start/stop/backend. Actor factory returns actual DictationController built with pinned AppConfig/generation/onUpdate and existing DictationDependencies in live factory. Ordered down/up bridge awaits actor entry but does not serialize behind suspended transcription; busy key-down rejected, never replayed. Saves invalidate receipt immediately; if actor busy defer replacement. Before a new recorder owner, await old shutdown; permission loss/Quit retires immediately and rejects late generations. Close is no stop. Dock reopen always reveals retained setup regardless of HUD visibility.

## Disjoint implementation split (one helper only, requested through lead)
- UI helper: only Sources/superwhisper/UI/EchoWindowController.swift, new UI/RecordingHudController.swift, Tests/EchoTests/MainPageViewTests.swift, own m2-builder/ui-helper evidence. Implements callbacks/render contract above and T006/T012 actual native-control tests. May not change AppState/AppStore/runtime/delegate/backend. No concurrent gates; helper freezes and stops before builder gates.
- Builder coordinator: AppDelegate.swift, AppState.swift, AppStore.swift, new MainPageRuntime.swift, minimal HotkeyMonitor.swift protocol; Tests/EchoTests/WindowLifecycleTests.swift + MainPageRuntimeTests.swift; evidence. Reviews final combined diff, audits end-to-end safety, runs serial gates only after helper frozen.

## Steps / gates
1. Read actual backend/source/test safety paths, not just reports; establish exact production closure dependencies and UI seam. Write plan before implementation (this file).
2. Implement consumer event/effect bridge and lifecycle, using reviewed M1 types/functions; no backend algorithm rewrite/new catch blocks.
3. Add actual delegate lifecycle and real production runtime tests with explicit fake I/O; helper adds actual native control/HUD tests. No app run/activation/live defaults.
4. Freeze sources/helper; audit entire test I/O and all new dependency defaults. Run serial with ECHO_TEST_ROOT=<worktree_root>/logs/hai-build-loop/INT-009/m2-builder/coordinator/<round>/fixtures: swift build; swift test --list-tests; swift test list; swift test --filter EchoTests.MainPageViewTests; swift test --filter EchoTests.MainPageViewTests/testReadyHintIsNonActionable; swift test --filter EchoTests.WindowLifecycleTests; swift test --filter EchoTests.MainPageRuntimeTests; M1 MainPageStateTests/ProviderConnectionTests/DictationFeedbackTests/RecordingMeterTests/LaunchAtLoginTests/AppConfigTests/VertexAuthTests/DictationControllerBehaviorTests/TestPathsTests; swift test. Require nonzero discovery/executed counts; retain original115/current206 methods.
5. Preserve raw argv/cwd/env NAMES, all failed attempts, snapshots/hashes/modes for all changed tracked/untracked code; code/docs/metadata diff check excludes intentionally immutable logs. Compact trace handoff, no self-PASS. No commits/push/docs/devlog/spec/state/package/scripts edits.

## Two-way engineering choices
- Single production MainPageRuntime isolates existing side effects for reviewer-owned M3 without a second simulator; closures/protocol rather than framework.
- UI consumes AppState/DictationProjection directly to avoid duplicating state/readiness business logic.
- Native offline flags/layout/actions demonstrate structure only, NOT physical global focus, login, TCC, mic or live provider availability. MV001..006 remain residual not run without separate authorization.
