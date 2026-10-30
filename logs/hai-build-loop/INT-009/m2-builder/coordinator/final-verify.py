from pathlib import Path
import hashlib
import json
import os
import re
import subprocess

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT = ROOT / 'logs/hai-build-loop/INT-009/m2-builder/coordinator'
ENV = dict(os.environ, ECHO_TEST_ROOT=str(OUT / 'r2/fixtures'))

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
assert len(changed) == 10, changed
before = json.loads((OUT / 'r2/before.json').read_text())
after = json.loads((OUT / 'r2/after.json').read_text())
for path, value in before.items():
    if path not in ('status', 'HEAD'): assert after[path] == value, path
for path, value in manifest.items(): assert before[path]['sha256'] == value['sha256'], path

pattern = r'^EchoTests\.[^\s]+/test[^\s]+$'
def discovered(path): return set(re.findall(pattern, path.read_text(), re.MULTILINE))
current = discovered(OUT / 'r2/discovery-modern.log')
m1 = discovered(ROOT / 'logs/hai-build-loop/INT-009/m1-review-r2/discovery-modern.log')
assert len(current) == 232 and len(m1) == 206 and m1 <= current
base = '6383933dd67055179ee30df315dbdf65ddbb3b18'
base_tests = git('ls-tree', '-r', '--name-only', base, '--', 'Tests').decode().splitlines()
original = set()
for path in base_tests:
    if path.endswith('Tests.swift'):
        text = git('show', base + ':' + path).decode()
        methods = re.findall(r'    func (test\w+)\(', text)
        original.update('EchoTests.' + Path(path).stem + '/' + method for method in methods)
assert len(original) == 115 and original <= current, sorted(original - current)
summary = {'changed_code': manifest, 'head': git('rev-parse', 'HEAD').decode().strip(),
    'spec': before['spec.md'], 'state': before['.hai/state.yaml'],
    'captured_through': '14949c9f-d950-4978-972f-23aab682bf3a', 'source_stable_during_r2': True,
    'original_tests_retained': len(original), 'm1_tests_retained': len(m1), 'current_discovered': len(current),
    'new_test_names': sorted(current - m1), 'status': status}
(OUT / 'verified-summary.json').write_text(json.dumps(summary, indent=2) + '\n')
(OUT / 'final-tracked.diff').write_bytes(git('diff', '--', 'Sources', 'Tests'))
print(json.dumps({'changed_code_files': len(changed), 'original_retained': len(original), 'm1_retained': len(m1), 'discovered': len(current), 'stable': True}), flush=True)
