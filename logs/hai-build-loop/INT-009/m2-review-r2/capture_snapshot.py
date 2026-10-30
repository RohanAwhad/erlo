from pathlib import Path
import hashlib
import json
import os
import stat
import subprocess
import sys

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
OWN = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r2'
assert OWN.resolve(strict=True) == OWN and OWN.is_relative_to(ROOT / 'logs')
PHASE = sys.argv[1]
assert PHASE in ('before', 'after')
SCOPE = ['Sources', 'Tests', 'docs', 'scripts', 'Package.swift', 'README.md', 'AGENTS.md', 'devlogs.md', 'spec.md', '.hai/state.yaml']

def git(*argv):
    result = subprocess.run(['git', *argv], cwd=ROOT, capture_output=True, check=True)
    return result.stdout

def sha(data):
    return hashlib.sha256(data).hexdigest()

def save(name, data):
    target = OWN / name
    assert target.parent.resolve() == OWN
    with target.open('xb') as output:
        output.write(data)

tracked = set(git('ls-files', '-z', '--', *SCOPE).decode().split('\0')) - {''}
untracked = set(git('ls-files', '--others', '--exclude-standard', '-z', '--', *SCOPE).decode().split('\0')) - {''}
paths = sorted(tracked | untracked)
files = {}
for relative in paths:
    path = ROOT / relative
    assert path.resolve(strict=True).is_relative_to(ROOT) and not path.is_symlink()
    files[relative] = {'sha256': sha(path.read_bytes()), 'mode': format(stat.S_IMODE(path.stat().st_mode), '04o'), 'tracked': relative in tracked}
extras = ['logs/hai-build-loop/INT-009/spec-approved.json', 'logs/hai-build-loop/INT-009/spec-review-r1.md']
for path in sorted((ROOT / '.hai/changes/change.main_page/checkpoints').glob('*.json')):
    extras.append(str(path.relative_to(ROOT)))
for relative in extras:
    path = ROOT / relative
    files[relative] = {'sha256': sha(path.read_bytes()), 'mode': format(stat.S_IMODE(path.stat().st_mode), '04o'), 'tracked': bool(git('ls-files', '--', relative))}
unstaged = git('diff', '--no-ext-diff', '--binary')
staged = git('diff', '--no-ext-diff', '--cached', '--binary')
combined = git('diff', '--no-ext-diff', '--binary', 'HEAD')
snapshot = {
    'workspace': {'source_root': '/Users/rawhad/1_Projects/personal_projects/superwhisper', 'worktree_root': str(ROOT), 'branch': git('branch', '--show-current').decode().strip(), 'base_commit': '6383933dd67055179ee30df315dbdf65ddbb3b18'},
    'session_id': 'session-1cc5b908-5351-4702-bc4f-c77e9f208886',
    'head': git('rev-parse', 'HEAD').decode().strip(),
    'staged_diff_sha256': sha(staged),
    'unstaged_diff_sha256': sha(unstaged),
    'head_diff_sha256': sha(combined),
    'status': git('status', '--short').decode(),
    'files': files,
}
assert snapshot['head'] == '69638897ef2604be2dc149260a78ada82550b7ec'
assert snapshot['workspace']['branch'] == 'hai/INT-009-main-page'
assert files['spec.md']['sha256'] == 'f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff'
assert files['.hai/state.yaml']['sha256'] == 'bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb'
save(f'{PHASE}-snapshot.json', (json.dumps(snapshot, indent=2, sort_keys=True) + '\n').encode())
save(f'{PHASE}-tracked.diff', combined)
verification = subprocess.run(['python3', '/Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py', 'verify', '--worktree-root', str(ROOT)], cwd=ROOT, capture_output=True)
save(f'{PHASE}-worktree.log', verification.stdout + verification.stderr + f'\n[exit code: {verification.returncode}]\n'.encode())
assert verification.returncode == 0
assert json.loads(verification.stdout)['source_changes'] == []
print(f'{PHASE}: HEAD={snapshot["head"]}; files={len(files)}; snapshot_sha256={sha((OWN / (PHASE + "-snapshot.json")).read_bytes())}')
print(f'state={files[".hai/state.yaml"]["sha256"]}; spec={files["spec.md"]["sha256"]}')
if PHASE == 'after':
    before = json.loads((OWN / 'before-snapshot.json').read_text())
    assert before == snapshot, 'Frozen source/authority/evidence snapshot drifted'
    print('FROZEN_SNAPSHOT_IDENTICAL=true')
print('[exit code: 0]')
