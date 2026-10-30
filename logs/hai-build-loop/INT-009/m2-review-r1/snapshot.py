from pathlib import Path
import hashlib
import json
import os
import stat
import subprocess
import sys

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r1'
PHASE = sys.argv[1]
assert PHASE in ('before', 'after')

def git(*args):
    return subprocess.check_output(['git', *args], cwd=ROOT)

def fingerprint(relative):
    path = ROOT / relative
    return {'path': relative, 'sha256': hashlib.sha256(path.read_bytes()).hexdigest(), 'mode': format(stat.S_IMODE(path.stat().st_mode), '04o')}

staged = git('diff', '--cached', '--binary', '--no-ext-diff')
unstaged = git('diff', '--binary', '--no-ext-diff')
changed = set(git('diff', 'HEAD', '--name-only').decode().splitlines())
untracked = set(git('ls-files', '--others', '--exclude-standard').decode().splitlines())
paths = set(p for p in changed | untracked if p.startswith(('Sources/', 'Tests/', '.hai/')))
paths.update(['.hai/state.yaml', 'spec.md', 'Package.swift', 'AGENTS.md', 'devlogs.md', 'logs/hai-build-loop/INT-009/spec-approved.json', 'logs/hai-build-loop/INT-009/spec-review-r1.md'])
# Full source/test preservation fingerprints are small; no generated build/evidence traversal.
source_paths = git('ls-files', '--', 'Sources', 'Tests', 'scripts', 'docs', 'Package.swift', 'README.md', 'AGENTS.md', 'devlogs.md').decode().splitlines()
record = {
    'cwd': str(ROOT),
    'workspace': {'source_root': '/Users/rawhad/1_Projects/personal_projects/superwhisper', 'worktree_root': str(ROOT), 'branch': git('branch', '--show-current').decode().strip(), 'base_commit': '6383933dd67055179ee30df315dbdf65ddbb3b18'},
    'session_id': 'session-1cc5b908-5351-4702-bc4f-c77e9f208886',
    'HEAD': git('rev-parse', 'HEAD').decode().strip(),
    'staged_diff_sha256': hashlib.sha256(staged).hexdigest(),
    'unstaged_diff_sha256': hashlib.sha256(unstaged).hexdigest(),
    'status': git('status', '--short').decode(),
    'environment_names': sorted(os.environ),
    'changed_or_untracked_and_authority': [fingerprint(p) for p in sorted(paths)],
    'preservation_files': [fingerprint(p) for p in source_paths],
}
for name, content in [(f'{PHASE}.json', json.dumps(record, indent=2).encode()), (f'{PHASE}-staged.diff', staged), (f'{PHASE}-unstaged.diff', unstaged)]:
    target = OUT / name
    assert not target.exists(), target
    target.write_bytes(content)
print(json.dumps({key: record[key] for key in ('HEAD', 'staged_diff_sha256', 'unstaged_diff_sha256', 'status')}, indent=2))
print('snapshot files:', len(record['changed_or_untracked_and_authority']), 'preservation files:', len(source_paths))
