from collections import Counter
from hashlib import sha256
from pathlib import Path
import json
import re
import subprocess

root = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
assert Path.cwd().resolve() == root.resolve()
evidence = root / 'logs/hai-build-loop/INT-009/m1-builder'

def git(*args: str) -> str:
    return subprocess.check_output(['git', *args], cwd=root, text=True)

changed = sorted(set(git('diff', '--name-only', '--', 'Sources/superwhisper', 'Tests/EchoTests').splitlines() +
                     git('ls-files', '--others', '--exclude-standard', '--', 'Sources/superwhisper', 'Tests/EchoTests').splitlines()))
assert changed
assert all(p.startswith(('Sources/superwhisper/', 'Tests/EchoTests/')) for p in changed)
protected = ['spec.md', '.hai/state.yaml', 'README.md', 'AGENTS.md', 'devlogs.md', 'Package.swift', 'docs', 'scripts', 'Sources/superwhisper/AppDelegate.swift', 'Sources/superwhisper/UI']
assert subprocess.run(['git', 'diff', '--exit-code', '--', *protected], cwd=root, capture_output=True).returncode == 0
expected_hashes = {'spec.md': 'f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff',
                   '.hai/state.yaml': 'bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb'}
assert {p: sha256((root / p).read_bytes()).hexdigest() for p in expected_hashes} == expected_hashes
names = [line for line in (evidence / 'modern-test-list-r3.log').read_text().splitlines() if line.startswith('EchoTests.')]
assert len(names) == len(set(names)) == 197
suites = Counter(name.split('/')[0].split('.')[1] for name in names)
commands = {}
for name in ['verify', 'diff-check', 'swift-version', 'os-version', 'build', 'test-list', 'modern-test-list', 'state', 'provider', 'feedback', 'meter', 'login', 'config', 'auth', 'controller', 'full']:
    path = evidence / f'{name}-r3.log'
    text = path.read_text()
    assert '[exit code: 0]' in text, path
    commands[name] = {'command': text.splitlines()[0], 'exit_code': 0, 'raw_log': str(path)}
    matches = re.findall(r'Executed (\d+) tests?, with 0 failures', text)
    if name in ['state', 'provider', 'feedback', 'meter', 'login', 'config', 'auth', 'controller', 'full']:
        assert matches and int(matches[-1]) > 0, path
        commands[name]['executed_count'] = int(matches[-1])
assert commands['full']['executed_count'] == 197
result = {
    'category': 'BUILDER_COMPLETE_PENDING_INDEPENDENT_REVIEW',
    'milestone': 'M1',
    'workspace': {'source_root': '/Users/rawhad/1_Projects/personal_projects/superwhisper', 'worktree_root': str(root),
                  'branch': git('branch', '--show-current').strip(), 'base_commit': '6383933dd67055179ee30df315dbdf65ddbb3b18'},
    'session_id': 'session-1cc5b908-5351-4702-bc4f-c77e9f208886',
    'head': git('rev-parse', 'HEAD').strip(),
    'authority_sha256': expected_hashes,
    'protected_tracked_paths_unchanged': protected,
    'changed_code_sha256': {p: sha256((root / p).read_bytes()).hexdigest() for p in changed},
    'discovered_count': len(names), 'discovered_by_suite': dict(sorted(suites.items())),
    'final_commands': commands,
    'no_live_external_authorization': True,
    'residual_checks': 'M2 consumers and M3 reviewer integration not executed; MV001..006 real OS/provider checks NOT RUN',
    'jobs_collected': ['bash-a30a53a76a904ef3', 'bash-6c1b0fc050664948', 'bash-4edb9110d4e44821'],
    'helper_writers_joined': ['1e461c7d-a0c8-4107-a01e-592e10788467', '83e9cfab-36ff-4020-941f-1ee146ab1416', '1dc63592-638a-4b4b-a578-551bb783d9d9'],
}
path = evidence / 'final-audit.json'
path.write_text(json.dumps(result, indent=2) + '\n')
print(f'Changed code files: {len(changed)}; discovered/executed: {len(names)}/{commands["full"]["executed_count"]}; failed: 0')
print(f'Authority unchanged; protected paths unchanged; manifest: {path}')
print('[exit code: 0]')
