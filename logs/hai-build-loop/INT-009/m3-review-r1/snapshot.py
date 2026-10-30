from pathlib import Path
import hashlib
import json
import os
import re
import stat
import subprocess
import sys

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
BASE = ROOT / 'logs/hai-build-loop/INT-009/m3-review-r1'
LABEL = sys.argv[1]
assert re.fullmatch(r'[a-z0-9-]+', LABEL)
OUT = BASE / LABEL
assert not OUT.exists(), 'Do not overwrite a snapshot'
OUT.mkdir()
ENV = {'PATH': os.environ['PATH'], 'HOME': str(BASE / 'baseline/home')}
SCOPES = ['Sources', 'Tests', 'docs', 'scripts', 'ios', 'Package.swift', 'README.md', 'AGENTS.md', 'devlogs.md', 'spec.md', '.hai', '.gitignore']
def git(*args):
    return subprocess.check_output(['git', *args], cwd=ROOT, env=ENV)
def digest(data):
    return hashlib.sha256(data).hexdigest()
tracked = set(git('ls-files', '-z', '--', *SCOPES).decode().strip('\0').split('\0'))
untracked = set(filter(None, git('ls-files', '--others', '--exclude-standard', '-z', '--', *SCOPES).decode().strip('\0').split('\0')))
files = {}
for relative in sorted(tracked | untracked):
    path = ROOT / relative
    assert path.resolve().is_relative_to(ROOT), relative
    assert path.is_file() and not path.is_symlink(), relative
    files[relative] = {'sha256': digest(path.read_bytes()), 'mode': format(stat.S_IMODE(path.stat().st_mode), '04o'),
                       'bytes': path.stat().st_size, 'tracked': relative in tracked}
tracked_diff = git('diff', '--binary', 'HEAD', '--')
staged_diff = git('diff', '--cached', '--binary', '--')
(OUT / 'tracked.diff').write_bytes(tracked_diff)
(OUT / 'staged.diff').write_bytes(staged_diff)
(OUT / 'base-product.diff').write_bytes(git('diff', '--binary', '6383933dd67055179ee30df315dbdf65ddbb3b18', '--', 'Sources', 'Tests', 'README.md', 'AGENTS.md', 'docs/SETUP.md', 'devlogs.md', 'Package.swift', 'scripts'))
for relative in sorted(untracked):
    destination = OUT / 'untracked' / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes((ROOT / relative).read_bytes())
    destination.chmod(stat.S_IMODE((ROOT / relative).stat().st_mode))
manifest = {'workspace': {'source_root': '/Users/rawhad/1_Projects/personal_projects/superwhisper', 'worktree_root': str(ROOT),
                         'branch': git('branch', '--show-current').decode().strip(), 'base_commit': '6383933dd67055179ee30df315dbdf65ddbb3b18'},
            'session_id': 'session-1cc5b908-5351-4702-bc4f-c77e9f208886', 'HEAD': git('rev-parse', 'HEAD').decode().strip(),
            'tracked_diff_sha256': digest(tracked_diff), 'staged_diff_sha256': digest(staged_diff),
            'base_product_diff_sha256': digest((OUT / 'base-product.diff').read_bytes()),
            'status': git('status', '--short').decode().splitlines(), 'untracked_inputs': sorted(untracked), 'files': files}
(OUT / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
protected = git('diff', '--name-only', '6383933dd67055179ee30df315dbdf65ddbb3b18', '--', 'scripts', 'Package.swift', 'docs/ui-drafts', 'docs/troubleshooting-permissions.md', 'docs/speak-with-echo-spec.md', 'ios').decode().splitlines()
product_delta = git('diff', '--unified=0', '6383933dd67055179ee30df315dbdf65ddbb3b18', '--', 'Sources', 'Tests').decode()
added = [line[1:] for line in product_delta.splitlines() if line.startswith('+') and not line.startswith('+++')]
catch_additions = [line for line in added if re.search(r'\bcatch\b', line) and not line.lstrip().startswith('//')]
skips = [line for line in added if re.search(r'\bXCTSkip(?:If|Unless)?\s*\(|\bXCTExpectFailure\s*\(|continue.on.error', line, re.I)]
old_test_changes = git('diff', '--name-only', '1091201687e6bc3717a3ccad4c034791287c741d', '--', 'Tests').decode().splitlines()
fixture_changes = git('diff', '--name-only', '6383933dd67055179ee30df315dbdf65ddbb3b18', '--', 'Tests/EchoTests/Fixtures').decode().splitlines()
static = {'protected_scope_changes_from_base': protected, 'added_catch_lines': catch_additions,
          'added_skip_expectedfail_lines': skips, 'old_test_changes_from_M2': old_test_changes,
          'fixture_changes_from_base': fixture_changes, 'file_count': len(files)}
(OUT / 'static-audit.json').write_text(json.dumps(static, indent=2) + '\n')
assert not protected and not catch_additions and not skips and not old_test_changes and not fixture_changes
print(json.dumps({'snapshot': str(OUT / 'manifest.json'), 'sha256': digest((OUT / 'manifest.json').read_bytes()), **static}, indent=2))
print('[exit code: 0]')
