# M2 UI helper source freeze

## Identity
- source_root: /Users/rawhad/1_Projects/personal_projects/superwhisper
- worktree_root: /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
- branch: hai/INT-009-main-page
- base_commit: 6383933dd67055179ee30df315dbdf65ddbb3b18
- session_id: session-1cc5b908-5351-4702-bc4f-c77e9f208886
- Starting accepted M1 HEAD: 69638897ef2604be2dc149260a78ada82550b7ec
- State/spec hashes verified against SPEC_APPROVED; no authority edits. Source verification returned source_changes empty.

## Changed files / API
- Sources/superwhisper/UI/EchoWindowController.swift: constructs retained setup window only; render(AppState) updates actual native controls. Exact coordinator callbacks, no ready/Speak/Services callback. Grouped fixed560pt scrollable layout, fixed460pt secure key, selected-provider fields, explicit Save/Test, receipt-scoped Connected/API checked time and limited proof copy, real permission branches/actions, state-derived count/hint, desired vs observed/pending/failure/approval/unavailable login with Retry, inline Advanced tools, typed outcome preference, UndoManager.
- Sources/superwhisper/UI/RecordingHudController.swift: init(show: @escaping (NSPanel)->Void = orderFrontRegardless, hide: @escaping (NSPanel)->Void = orderOut); internal panel/isPresented, render(DictationProjection), hide(). Non-key/non-main/nonactivating floating mouse-ignoring panel, bounded bottom placement, live immutable elapsed/history/pinned engine, no UI timer/capture/focus/output. Spies supported for tests.
- Tests/EchoTests/MainPageViewTests.swift: 13 actual native-control tests, including exact testReadyHintIsNonActionable. Real field delegate/selector/performClick and non-actionable label mouseDown; no UI twin. Both providers, all microphone branches,32 readiness combinations, AX/PostEvent/ListenEvent fallback copy, save/probe failures, desired/observed login disagreement and explicit actions, Advanced/no render callbacks, long key + both-provider min-size scroll/wrapping bounds, native HUD flags and actual projected sample/timer/model/hide/retirement. T012 uses all-fake actual DictationController right-Option down/up methods independently, plus close notification spy.

## Commands actually run
- python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root /Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page : successful, source_changes [].
- pwd; git status --short; git rev-parse HEAD; shasum -a 256 .hai/state.yaml spec.md : identity and exact authority hashes matched supplied approval.
- git diff --check -- Sources/superwhisper/UI/EchoWindowController.swift : no whitespace diagnostics.
- Static scoped grep for activation/I/O/catch/ready/Speak names: only explicit HUD presentation defaults and NSLayoutConstraint.activate, no setup activation/I/O/ready/Speak callback.
- All project command cwd explicitly set to execution root. Only assigned files/evidence changed by helper. No background jobs.

## NOT RUN / next owner
- No swift build/test/typecheck launched by helper. Coordinator owns all serial gates after this freeze; the13 methods are authored, not claimed compiled or passed. No self-verdict.
- No physical/global focus, live mic, clipboard, TCC, personal config/profile/ADC, network/login/installed-app execution, packaging or screenshot was performed. MV001..006 remain residual; native tests do not prove physical UX.
- No commit/push. Coordinator reviews combined diff and runs gates before independent reviewer. Helper source scope is frozen; changes only on explicit coordinated repair request.
