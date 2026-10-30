#!/bin/bash
set -u
ROOT=/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page
EVIDENCE="$ROOT/logs/hai-build-loop/INT-009/m1-builder"
ATTEMPT="${1:?attempt required}"
if [ "$PWD" != "$ROOT" ]; then printf 'Wrong cwd: %s\n' "$PWD"; exit 90; fi
run() {
  local name="$1"; shift
  local log="$EVIDENCE/$name-$ATTEMPT.log"
  printf 'COMMAND cwd=%s: ' "$ROOT" > "$log"
  printf '%q ' "$@" >> "$log"
  printf '\n' >> "$log"
  "$@" >> "$log" 2>&1
  local result=$?
  printf '\n[exit code: %s]\n' "$result" >> "$log"
  printf '%s: exit=%s evidence=%s\n' "$name" "$result" "$log"
  if [ "$result" -ne 0 ]; then exit "$result"; fi
}
run verify python3 /Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py verify --worktree-root "$ROOT"
run diff-check git diff --check
run swift-version swift --version
run os-version sw_vers
run build swift build
run test-list swift test --list-tests
run modern-test-list swift test list
run state swift test --filter EchoTests.MainPageStateTests
run provider swift test --filter EchoTests.ProviderConnectionTests
run feedback swift test --filter EchoTests.DictationFeedbackTests
run meter swift test --filter EchoTests.RecordingMeterTests
run login swift test --filter EchoTests.LaunchAtLoginTests
run config swift test --filter EchoTests.AppConfigTests
run auth swift test --filter EchoTests.VertexAuthTests
run controller swift test --filter EchoTests.DictationControllerBehaviorTests
run full swift test
