# Gate failures and retries

## r1
- Workspace verify and whitespace gate exit0; production `swift build` exit0.
- `swift test --list-tests` exit1 during test compilation. Swift6 rejected non-Sendable `change` closure captured inside OSAllocatedUnfairLock.withLock in FeedbackRuntime.configure (DictationFeedbackTests line275).
- Fixed narrowly: annotate configure's closure parameter @Sendable. No unchecked annotation, deleted test or weakened assertion.
- Compiler/test discovery stopped before running any suite. Raw [test-list-r1.log](<test-list-r1.log>) retained. Retrying full serial gate sequence as r2.
- Toolchain warns accepted-spec `--list-tests` spelling is deprecated in favor of `swift test list`; this is command compatibility, not a source warning. Will also run modern discovery to document clean equivalent output.

## r2 and final r3
- r2 entire sequence exit0: production build, discovery, all named M1 suites and full offline regression (197 XCTest tests, zero failures).
- Final contract review caught readiness detail: hotkey is a blocker only after monitor start settles. Pending start now stays Checking (not a transient ready claim) without adding a settled-failure step. Updated exhaustive readiness truth table and explicit pending zero-step/not-complete assertion. This is a code-only correction to SD-004, not a spec change; previous passing r2 evidence is retained but is not acceptance for this final change.
- r3 reruns entire serial gate sequence from final source, with both prescribed deprecated and modern discovery commands, environment version records, all filters and full regression.
