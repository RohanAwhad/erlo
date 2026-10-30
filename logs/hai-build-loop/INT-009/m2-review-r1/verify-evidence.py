from pathlib import Path
import hashlib
import json
import os
import re
import subprocess

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r1'
assert Path.cwd() == ROOT

def run(name, argv):
    path = OUT / (name + '.log')
    assert not path.exists()
    with path.open('x') as log:
        log.write('ARGV_JSON=' + json.dumps(argv) + '\nCWD=' + str(ROOT) + '\nENV_NAMES=' + json.dumps(sorted(os.environ)) + '\n')
        log.flush()
        result = subprocess.run(argv, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
        log.write(f'\n[exit code: {result.returncode}]\n')
    assert result.returncode == 0, (name, result.returncode)

run('after-snapshot', ['python3', str(OUT / 'snapshot.py'), 'after'])
run('after-worktree', ['python3', '/Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py', 'verify', '--worktree-root', str(ROOT)])
run('diff-check', ['git', 'diff', '--check'])
run('staged-diff-check', ['git', 'diff', '--cached', '--check'])
assert '"source_changes": []' in (OUT / 'after-worktree.log').read_text()
before = json.loads((OUT / 'before.json').read_text())
after = json.loads((OUT / 'after.json').read_text())
for key in ('cwd', 'workspace', 'session_id', 'HEAD', 'staged_diff_sha256', 'unstaged_diff_sha256', 'status', 'changed_or_untracked_and_authority', 'preservation_files'):
    assert before[key] == after[key], key

gates = json.loads((OUT / 'gate-results.json').read_text())
for gate in gates:
    raw = (OUT / (gate['name'] + '.log')).read_text()
    assert '[exit code: 0]' in raw
    assert json.loads(raw.splitlines()[0].split('=', 1)[1]) == gate['argv']
    if '--filter' in gate['argv'] or gate['name'] == 'full-regression':
        totals = [int(value) for value in re.findall(r'Executed (\d+) tests?', raw)]
        assert totals and max(totals) == gate['executed'] and max(totals) > 0
        assert 'with 0 failures' in raw

prescribed = set(re.findall(r'^EchoTests\.\w+/\w+$', (OUT / 'discovery-prescribed.log').read_text(), re.M))
modern = set(re.findall(r'^EchoTests\.\w+/\w+$', (OUT / 'discovery-modern.log').read_text(), re.M))
passed = set(a + '/' + b for a, b in re.findall(r"Test Case '-\[(EchoTests\.\w+) (\w+)\]' passed", (OUT / 'full-regression.log').read_text()))
assert len(prescribed) == 232 and prescribed == modern == passed
retention = json.loads((OUT / 'retention.json').read_text())
assert retention['original']['retained_count'] == 115 and retention['original']['missing'] == []
assert retention['accepted_m1']['retained_count'] == 206 and retention['accepted_m1']['missing'] == []

attempts = {}
for number in (2, 3):
    directory = OUT / f'attempt-{number}'
    compile_log = (directory / 'compile.log').read_text()
    raw = (directory / 'execution.log').read_text()
    summary = json.loads((directory / 'integration-result.json').read_text())
    assert '[exit code: 0]' in compile_log and not re.search(r'\b(error|warning):', compile_log)
    assert summary['checks'] == 111 and len(summary['failures']) == 2
    failures = re.findall(r'^FAIL CHECK (\d+) (.+)$', raw, re.M)
    assert [int(item[0]) for item in failures] == [101, 108]
    assert [item[1] for item in failures] == summary['failures']
    assert len(re.findall(r'^PASS CHECK ', raw, re.M)) == 109
    assert '[exit code: 1]' in raw and 'FAIL WATCHDOG' not in raw
    source_hashes = json.loads(raw.splitlines()[4].split('=', 1)[1])
    for name, digest in source_hashes.items():
        assert hashlib.sha256((directory / name).read_bytes()).hexdigest() == digest
        if number == 3:
            assert hashlib.sha256((OUT / name).read_bytes()).hexdigest() == digest
    assert raw.count('cleanup.owned-directory:') == 10
    attempts[str(number)] = summary

fixture_children = sorted(path.name for path in (OUT / 'fixtures').iterdir())
assert all(path.is_file() and path.suffix == '.log' for path in (OUT / 'fixtures').iterdir()), fixture_children
tracked_additions = '\n'.join(line[1:] for line in (OUT / 'before-unstaged.diff').read_text().splitlines() if line.startswith('+') and not line.startswith('+++'))
untracked_source = '\n'.join((ROOT / path).read_text() for path in ('Sources/superwhisper/MainPageRuntime.swift', 'Sources/superwhisper/UI/RecordingHudController.swift', 'Tests/EchoTests/MainPageRuntimeTests.swift', 'Tests/EchoTests/MainPageViewTests.swift', 'Tests/EchoTests/WindowLifecycleTests.swift'))
assert not re.search(r'\bcatch\b', tracked_additions + untracked_source)
assert not re.search(r'XCTSkip|\.skip\(', untracked_source)
summary = {
    'frozen_product_snapshot_unchanged': True,
    'HEAD': after['HEAD'],
    'staged_diff_sha256': after['staged_diff_sha256'],
    'unstaged_diff_sha256': after['unstaged_diff_sha256'],
    'authority_changed_untracked_files_verified': len(after['changed_or_untracked_and_authority']),
    'preservation_files_verified': len(after['preservation_files']),
    'discovered_and_executed_unique_methods': len(passed),
    'retention': retention,
    'integration_attempts': attempts,
    'remaining_fixture_children': fixture_children,
    'new_catch_blocks': 0,
    'new_skipped_tests': 0,
    'scope_diff_checks_exit': 0,
    'source_input_changes': []
}
path = OUT / 'verified-summary.json'
assert not path.exists()
path.write_text(json.dumps(summary, indent=2) + '\n')
print(json.dumps(summary, indent=2))
print('[exit code: 0]')
