from pathlib import Path
import difflib
import hashlib
import json
import os
import re
import subprocess
import sys

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT = ROOT / 'logs/hai-build-loop/INT-009/m2-builder-revision'
ROUND = OUT / sys.argv[1]
ENV = dict(os.environ, ECHO_TEST_ROOT=str(ROUND / 'fixtures'))

def run(argv):
    result = subprocess.run(argv, cwd=ROOT, env=ENV, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    with (OUT / 'final-validation.log').open('ab') as log:
        log.write((json.dumps({'argv': argv, 'cwd': str(ROOT), 'environment_names': sorted(ENV)}) + '\n').encode())
        log.write(result.stdout)
        log.write(('\nEXIT_CODE=' + str(result.returncode) + '\n').encode())
    assert result.returncode == 0, argv
    return result.stdout

run(['python3', '/Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py', 'verify', '--worktree-root', str(ROOT)])
run(['swift', '--version'])
run(['git', 'diff', '--check', '--', 'Sources', 'Tests', 'Package.swift'])
status = run(['git', 'status', '--short']).decode()
run(['git', 'diff', '--stat', '--', 'Sources', 'Tests'])

def git(*args):
    return subprocess.run(['git', *args], cwd=ROOT, check=True, stdout=subprocess.PIPE).stdout

tracked = git('diff', '--name-only', '--', 'Sources', 'Tests').decode().splitlines()
untracked = git('ls-files', '--others', '--exclude-standard', '--', 'Sources', 'Tests').decode().splitlines()
changed = sorted(set(tracked + untracked))
manifest = {path: {'sha256': hashlib.sha256((ROOT / path).read_bytes()).hexdigest(), 'mode': oct((ROOT / path).stat().st_mode & 0o777), 'tracked': path in tracked} for path in changed}
for path in changed:
    lines = (ROOT / path).read_text().splitlines()
    assert not any(line.rstrip() != line for line in lines), path
    if path in untracked:
        (OUT / ('snapshot-' + path.replace('/', '__'))).write_bytes((ROOT / path).read_bytes())
assert len(changed) == 11, changed
before = json.loads((ROUND / 'before.json').read_text())
after = json.loads((ROUND / 'after.json').read_text())
assert before == after
for path, value in before.items():
    if path == 'HEAD': continue
    assert hashlib.sha256((ROOT / path).read_bytes()).hexdigest() == value['sha256'], path
    assert oct((ROOT / path).stat().st_mode & 0o777) == value['mode'], path
prior = json.loads((ROOT / 'logs/hai-build-loop/INT-009/m2-builder/coordinator/r2/before.json').read_text())
revision_paths = sorted(path for path, value in before.items() if path != 'HEAD' and prior[path] != value)
expected_revision = [
    'Sources/superwhisper/AppDelegate.swift', 'Sources/superwhisper/DictationController.swift',
    'Sources/superwhisper/MainPageRuntime.swift', 'Sources/superwhisper/UI/EchoWindowController.swift',
    'Tests/EchoTests/MainPageRuntimeTests.swift', 'Tests/EchoTests/MainPageViewTests.swift', 'Tests/EchoTests/WindowLifecycleTests.swift']
assert revision_paths == sorted(expected_revision), revision_paths
revision_diff = []
for path in revision_paths:
    prior_snapshot = ROOT / ('logs/hai-build-loop/INT-009/m2-builder/coordinator/snapshot-' + path.replace('/', '__'))
    old = prior_snapshot.read_text() if prior_snapshot.exists() else git('show', 'HEAD:' + path).decode()
    # For tracked files the prior complete source is reconstructed from the preserved diff.
    if not prior_snapshot.exists():
        previous = ROOT / 'logs/hai-build-loop/INT-009/m2-builder/coordinator/r2/before.diff'
        patch = previous.read_text().split('diff --git a/' + path + ' b/' + path + '\n')
        if len(patch) > 1:
            hunk_lines = patch[1].split('diff --git a/', 1)[0].splitlines()
            original = old.splitlines(keepends=True)
            restored = []
            cursor = 0
            for line in hunk_lines:
                if line.startswith('@@ '):
                    start = int(re.match(r'@@ -(\d+)', line).group(1)) - 1
                    restored.extend(original[cursor:start]); cursor = start
                elif line.startswith('+') and not line.startswith('+++'): restored.append(line[1:] + '\n')
                elif line.startswith('-') and not line.startswith('---'): cursor += 1
                elif line.startswith(' '): restored.append(line[1:] + '\n'); cursor += 1
            restored.extend(original[cursor:]); old = ''.join(restored)
    assert hashlib.sha256(old.encode()).hexdigest() == prior[path]['sha256'], path
    current = (ROOT / path).read_text()
    delta = list(difflib.unified_diff(old.splitlines(True), current.splitlines(True), fromfile='before/' + path, tofile='after/' + path))
    added = ''.join(line[1:] for line in delta if line.startswith('+') and not line.startswith('+++'))
    assert not re.search(r'\bcatch\b', added), path
    revision_diff.extend(delta)
(OUT / 'revision-only.diff').write_text(''.join(revision_diff))

pattern = r'^EchoTests\.[^\s]+/test[^\s]+$'
def discovered(path): return set(re.findall(pattern, path.read_text(), re.MULTILINE))
current = discovered(ROUND / 'discovery-modern.log')
previous = discovered(ROOT / 'logs/hai-build-loop/INT-009/m2-builder/coordinator/r2/discovery-modern.log')
m1 = discovered(ROOT / 'logs/hai-build-loop/INT-009/m1-review-r2/discovery-modern.log')
assert len(current) == 240 and len(previous) == 232 and len(m1) == 206 and m1 <= previous <= current
base = '6383933dd67055179ee30df315dbdf65ddbb3b18'
base_tests = git('ls-tree', '-r', '--name-only', base, '--', 'Tests').decode().splitlines()
original = set()
for path in base_tests:
    if path.endswith('Tests.swift'):
        text = git('show', base + ':' + path).decode()
        original.update('EchoTests.' + Path(path).stem + '/' + method for method in re.findall(r'    func (test\w+)\(', text))
assert len(original) == 115 and original <= current
summary = {'changed_code': manifest, 'revision_only_paths': revision_paths,
    'head': git('rev-parse', 'HEAD').decode().strip(), 'spec': before['spec.md'], 'state': before['.hai/state.yaml'],
    'captured_through': '14949c9f-d950-4978-972f-23aab682bf3a', 'source_stable_during_final_gates': True,
    'original_tests_retained': len(original), 'm1_tests_retained': len(m1), 'previous_m2_tests_retained': len(previous),
    'current_discovered': len(current), 'new_test_names': sorted(current - previous), 'status': status}
(OUT / 'verified-summary.json').write_text(json.dumps(summary, indent=2) + '\n')
(OUT / 'final-tracked.diff').write_bytes(git('diff', '--', 'Sources', 'Tests'))
print(json.dumps({'changed_code_files': len(changed), 'revision_only_paths': revision_paths,
    'original_retained': len(original), 'm1_retained': len(m1), 'previous_m2_retained': len(previous), 'discovered': len(current), 'stable': True}), flush=True)
