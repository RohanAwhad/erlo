# Revision attempts (all retained)

- Prior independent review's C001/C002/C003 failures and all prior builder/reviewer evidence remain untouched; no old runner was executed because its hardcoded output would write into prior evidence.
- Revision r1: verify/version/whitespace/build/both discovery commands exit0;206 discovered. TestPathsTests executed4, one failed: an existing symlink followed by a not-yet-existing leaf was not resolved by Foundation's whole-path resolvingSymlinksInPath, and the escape test correctly rejected the implementation. Raw [failure](<r1/TestPathsTests.log#L16-L30>). Remaining suites were not run in r1.
- Corrected only fixture path canonicalization: walk/resolve each path component and check containment before descending, so an existing symlink cannot hide behind a nonexistent final leaf. Existing escape assertion retained unchanged. No catch/unchecked annotations or production test-mode branch added.
- r2 retries complete serial gates with its own distinct ECHO_TEST_ROOT; preservation hash comparison anchored to r1's before-snapshot, so prior evidence equality covers failed attempts too.
- One literal edit lookup initially missed whitespace and made no change; immediately retried the exact read substring. No data/source overwrite or gate impact.
