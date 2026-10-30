from pathlib import Path
from collections import Counter
import hashlib
import json
import re
import subprocess

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
OWN = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r2'
assert OWN.resolve(strict=True) == OWN
HEAD = '69638897ef2604be2dc149260a78ada82550b7ec'

def git(*args):
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True, check=True).stdout

def save(name, data):
    with (OWN / name).open('x') as output:
        json.dump(data, output, indent=2, sort_keys=True)
        output.write('\n')

assert git('rev-parse', 'HEAD').decode().strip() == HEAD
tracked_tests = git('ls-tree', '-r', '--name-only', HEAD, '--', 'Tests').decode().splitlines()
unchanged = {path: hashlib.sha256((ROOT / path).read_bytes()).hexdigest() for path in tracked_tests if (ROOT / path).is_file() and (ROOT / path).read_bytes() == git('show', HEAD + ':' + path)}
assert len(unchanged) == len(tracked_tests)
changed = git('diff', '--name-status', HEAD).decode().splitlines()
untracked = git('ls-files', '--others', '--exclude-standard', '--', 'Sources', 'Tests').decode().splitlines()
diff = git('diff', '--no-ext-diff', HEAD, '--', 'Sources', 'Tests').decode()
added = '\n'.join(line[1:] for line in diff.splitlines() if line.startswith('+') and not line.startswith('+++'))
added += '\n' + '\n'.join((ROOT / path).read_text() for path in untracked if path.endswith('.swift'))
new_catch = re.findall(r'^\s*(?:}\s*)?catch\b.*|^\s*do\s*\{.*', added, re.MULTILINE)
assert not new_catch
# Test-only policy: production already has intentional output/permission delay boundaries.
test_diff = git('diff', '--no-ext-diff', HEAD, '--', 'Tests').decode()
added_tests = '\n'.join(line[1:] for line in test_diff.splitlines() if line.startswith('+') and not line.startswith('+++'))
added_tests += '\n' + '\n'.join((ROOT / path).read_text() for path in untracked if path.startswith('Tests/') and path.endswith('.swift'))
prohibited_test_controls = re.findall(r'XCTSkip|XCTExpectFailure|#if\s+(?:DEBUG|TEST)|Task\.sleep|Thread\.sleep|usleep', added_tests)
assert not prohibited_test_controls
assert not any(row.startswith('D\t') for row in changed)
assert not any(re.search(r'(?:\.github/|\.gitlab|\.gitignore|Package\.swift|scripts/|SPEAK_WITH_ECHO_SPEC|ui-drafts/|troubleshooting-permissions)', row) for row in changed)
revision = (ROOT / 'logs/hai-build-loop/INT-009/m2-builder-revision/revision-only.diff').read_text()
removed_assertions = [line for line in revision.splitlines() if re.match(r'^-.*\b(?:XCTAssert|XCTFail|func test|final class .*Tests)', line)]
assert not removed_assertions
save('scope-and-integrity.json', {
    'accepted_M1_HEAD': HEAD,
    'accepted_M1_test_and_fixture_files_unchanged_count': len(unchanged),
    'accepted_M1_unchanged_files_sha256': unchanged,
    'tracked_M2_changes': changed,
    'untracked_in_scope_code': untracked,
    'new_catch_blocks': new_catch,
    'new_skip_expected_failure_wallclock_test_controls': prohibited_test_controls,
    'removed_revision_assertions_or_test_declarations': removed_assertions,
    'package_CI_scripts_images_permission_runbook_Speak_spec_unchanged': True,
})
fixtures = OWN / 'fixtures'
assert fixtures.resolve(strict=True) == fixtures and fixtures.parent == OWN
remaining = sorted(fixtures.iterdir())
assert all(path.is_file() and not path.is_symlink() and path.suffix in {'.log', '.png'} and path.resolve(strict=True).parent == fixtures for path in remaining)
save('cleanup.json', {
    'fixture_root': str(fixtures),
    'temporary_fixture_directories_remaining': 0,
    'config_ADC_profile_audio_plist_files_remaining': 0,
    'only_retained_component_evidence': dict(Counter(path.suffix for path in remaining)),
    'retained_component_evidence_names': [path.name for path in remaining],
    'reviewer_fixture_cleanup_evidence': ['attempt-1/execution.log', 'attempt-2/execution.log'],
    'build_cache_and_attempt_artifacts_retained': True,
    'deletion_in_this_final_audit': False,
})
print(f'Accepted M1 files byte-for-byte unchanged: {len(unchanged)}')
print(f'Tracked changes: {len(changed)}; new code/test files: {len(untracked)}; new catch/skip controls: 0; removed revision assertions: 0')
print(f'Owned temporary fixture children remaining: 0; retained component log/PNG evidence: {len(remaining)}')
print('[exit code: 0]')
