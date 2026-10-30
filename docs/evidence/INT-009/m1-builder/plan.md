# M1 backend/state implementation plan

Workspace: source_root=/Users/rawhad/1_Projects/personal_projects/superwhisper; worktree_root=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page; branch=hai/INT-009-main-page; base_commit=6383933dd67055179ee30df315dbdf65ddbb3b18.
Session: session-1cc5b908-5351-4702-bc4f-c77e9f208886.
HEAD at start: 474f48d22406517124ab82c1fd3f2ce6bab02051.
Spec SHA256 f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff; state SHA256 bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb; captured_through=14949c9f-d950-4978-972f-23aab682bf3a. SPEC_APPROVED and spec-review-r1 PASS read; reviewed draft header preserved.

## Outcome / typed boundaries
- AppState: saved AppConfig vs SetupDraft; ConnectionIdentity(UUID, configRevision UInt64, authRevision UInt64); ConnectionState/Receipt/Failure; deduplicated SetupReadiness. Pure state transitions produce request values. Setup completeness is separate from preexisting config+mic monitoring/poll/clipboard eligibility.
- ProviderConnection: AppConfig -> validated URLRequest -> injected Result HTTP/token -> sanitized typed ConnectionReceipt/Failure. Real OpenAI metadata GET / Vertex countTokens POST; 15s request timeout, no generation/capture/output. Vertex auth adds typed-result entry sharing existing parse/refresh/cache, private ADC context invalidation, preserves existing throwing transcriber callers.
- AppConfig: optional launch_at_login with injected URL, Result preference persistence; atomic read-modify-write preserves provider siblings; unreadable existing config fails visibly.
- Login: desired preference vs observed OS status, persistence-before-effect, operation UUID/revision, one outstanding latest-request reconciliation, read-only refresh. Real installed SMAppService or verified-owned legacy backend with injected OS/files/processes.
- Dictation: immutable typed phase/generation/session/sequence/elapsed/level/engine/outcome; actor owns recorder/meter; 20Hz ticks and clock injectable, history bounded40. Stop/shutdown retire feedback; late transcriber result cannot output/revive; clean owned files.

## Write ownership
- Builder: AppState.swift/SetupState.swift/AppStore.swift/Transcriber.swift/ProviderConnection.swift/VertexAuth.swift/Logging.swift; MainPageStateTests.swift/ProviderConnectionTests.swift/VertexAuthTests.swift; shared TestPaths fixture helper and existing real-temp test replacements; own logs. Minimal GeminiTranscriber/SpeechService auth-case compatibility switches + SpeechPipeline temporaryDirectory injection (existing WAV fixture safety only).
- task-4 helper 1e461c7d-a0c8-4107-a01e-592e10788467: DictationController.swift; DictationFeedbackTests.swift/RecordingMeterTests.swift/TextPasterTests.swift/DictationControllerBehaviorTests.swift.
- task-5 helper 83e9cfab-36ff-4020-941f-1ee146ab1416: LaunchAtLogin.swift/LaunchAtLoginTests.swift only.
- Helpers may not execute builds/tests/formatters; builder joins all writers before serial gates. Lead read-only for Sources/Tests. Advisory parent-task overlap acknowledged; actual helper scopes disjoint.
- Helper coordination update: task-4 and task-5 are both CLAIMED by builder on helpers' behalf at revision2 because child task tools are not exposed. Helpers may PROCEED NOW in assigned scopes; builder completes tasks after handoff. Returned subagent IDs cannot be targeted by send_message (runtime returns active teammate not found). All proposed helper signatures are accepted, including Result-based login status. TestPaths.makeDirectory() throws -> URL and TestPaths.configureLogging() now exist in Tests/EchoTests/TestPaths.swift; inherit OfflineTestCase instead of XCTestCase to install explicit worktree-local log sink (no hidden production test mode). DictationPhase will be Sendable. No compilation/tests until both helpers finish.

## Steps / gates
1. Establish narrow injected clipboard sink and explicit worktree-local log/temp fixtures before any suite. No implicit global fake-success/test-mode production behavior.
2. Implement contracts locally, add T001..005/T007 edge/revision/failure tests. Preserve existing transcribe interfaces and baseline assertions.
3. Join helpers; review combined diff and safety seams. Run serial commands from execution root: swift build; swift test --list-tests; swift test --filter 'EchoTests.MainPageStateTests'; swift test --filter 'EchoTests.ProviderConnectionTests'; swift test --filter 'EchoTests.DictationFeedbackTests'; swift test --filter 'EchoTests.RecordingMeterTests'; swift test --filter 'EchoTests.LaunchAtLoginTests'; swift test --filter 'EchoTests.AppConfigTests'; swift test --filter 'EchoTests.VertexAuthTests'; swift test --filter 'EchoTests.DictationControllerBehaviorTests'. Run relevant retained suites and full offline regression only after safety audit. Record nonzero discovered/executed counts and exact exits, preserve failures/retries.
4. Review final snapshot/diff/hashes, report residuals/choices/evidence. No self-assigned milestone PASS.

## Non-goals / constraints
No UI/delegate lifecycle consumers until independent M1 acceptance and M2 assignment. No spec/state/IR/devlog changes, commit/push, app run/install/release/version bump. No live network/provider/token/ADC/profile/home config/log/clipboard/mic/audio/output/event/login/launchctl/TCC operations. All actual fixtures under execution tree. No new catch/do-catch blocks, generic frameworks or fake production default-success.

## Reversible choices
- Small focused provider/login files at missing side-effect boundaries rather than generic frameworks.
- Existing reducer remains compatible; new setup pure state helpers are consumed by M2 without a duplicate test-only effect runner.
- Explicit injected logger destination / fixture helper, not a hidden XCTest production switch.
