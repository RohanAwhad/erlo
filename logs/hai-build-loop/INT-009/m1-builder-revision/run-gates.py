from hashlib import sha256
from pathlib import Path
import json
import os
import re
import shlex
import subprocess
import sys

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
BASE = ROOT / 'logs/hai-build-loop/INT-009'
assert Path.cwd().resolve() == ROOT.resolve()
attempt = sys.argv[1]
assert re.fullmatch(r'r[0-9]+', attempt)
out = BASE / 'm1-builder-revision' / attempt
assert not out.exists(), 'Never overwrite an attempt'
out.mkdir(parents=True)
fixture = out / 'fixtures'
env = dict(os.environ, ECHO_TEST_ROOT=str(fixture))

def digest(path: Path) -> str:
    return sha256(path.read_bytes()).hexdigest()

def git(*args: str) -> str:
    return subprocess.check_output(['git', *args], cwd=ROOT, text=True)

def source_snapshot() -> dict[str, str]:
    names = set(git('diff', '--name-only', '--', 'Sources', 'Tests').splitlines())
    names.update(git('ls-files', '--others', '--exclude-standard', '--', 'Sources', 'Tests').splitlines())
    return {name: digest(ROOT / name) for name in sorted(names)}

# Hash previously located evidence files, not current source or generated build caches.
preserved: dict[str, str] = {}
for name in ['m1-builder', 'm1-review-r1']:
    directory = BASE / name
    for path in directory.iterdir():
        if path.is_file():
            preserved[str(path.relative_to(ROOT))] = digest(path)
old_log = BASE / 'm1-builder/test-fixtures/echo-tests.log'
preserved[str(old_log.relative_to(ROOT))] = digest(old_log)
anchor = BASE / 'm1-builder-revision/r1/preserved-evidence-before.json'
if attempt != 'r1':
    assert preserved == json.loads(anchor.read_text()), 'Prior evidence changed across failed attempts'
(out / 'preserved-evidence-before.json').write_text(json.dumps(preserved, indent=2) + '\n')
before = source_snapshot()
(out / 'source-before.json').write_text(json.dumps(before, indent=2) + '\n')
records: dict[str, dict] = {}

def run(name: str, argv: list[str], test: bool = False) -> str:
    path = out / f'{name}.log'
    with path.open('x') as log:
        log.write(f'CWD: {ROOT}\nCOMMAND: {shlex.join(argv)}\nECHO_TEST_ROOT: {fixture}\n')
        log.flush()
        result = subprocess.run(argv, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT)
        log.write(f'\n[exit code: {result.returncode}]\n')
    text = path.read_text()
    record = {'argv': argv, 'cwd': str(ROOT), 'ECHO_TEST_ROOT': str(fixture), 'exit_code': result.returncode, 'raw_log': str(path)}
    if test and result.returncode == 0:
        counts = re.findall(r'Executed (\d+) tests?, with 0 failures', text)
        assert counts and int(counts[-1]) > 0, f'No nonzero successful XCTest count: {path}'
        record['executed_count'] = int(counts[-1])
    records[name] = record
    (out / 'gate-results.json').write_text(json.dumps(records, indent=2) + '\n')
    print(f'{name}: exit={result.returncode}; count={record.get("executed_count", "n/a")}; raw={path}', flush=True)
    if result.returncode:
        raise SystemExit(result.returncode)
    return text

run('verify', ['python3', '/Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py', 'verify', '--worktree-root', str(ROOT)])
run('swift-version', ['swift', '--version'])
run('os-version', ['sw_vers'])
run('diff-check', ['git', 'diff', '--check'])
run('build', ['swift', 'build'])
run('discovery-deprecated', ['swift', 'test', '--list-tests'])
listed = run('discovery-modern', ['swift', 'test', 'list'])
discovered = [line for line in listed.splitlines() if line.startswith('EchoTests.')]
assert len(discovered) == len(set(discovered)) > 197
for suite in ['TestPathsTests', 'MainPageStateTests', 'ProviderConnectionTests', 'DictationFeedbackTests', 'RecordingMeterTests', 'LaunchAtLoginTests', 'AppConfigTests', 'VertexAuthTests', 'DictationControllerBehaviorTests']:
    run(suite, ['swift', 'test', '--filter', f'EchoTests.{suite}'], test=True)
run('regression', ['swift', 'test'], test=True)
assert records['regression']['executed_count'] == len(discovered)
after = source_snapshot()
assert after == before, 'Source changed during serial gates'
assert all(digest(ROOT / name) == value for name, value in preserved.items()), 'Prior evidence changed'
expected_authority = {'spec.md': 'f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff', '.hai/state.yaml': 'bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb'}
assert {name: digest(ROOT / name) for name in expected_authority} == expected_authority
assert not git('diff', '--name-only', '--', 'spec.md', '.hai/state.yaml', 'devlogs.md', 'AGENTS.md', 'Package.swift', 'docs', 'scripts', 'Sources/superwhisper/AppDelegate.swift', 'Sources/superwhisper/UI')
original = json.loads((BASE / 'm1-builder/final-audit.json').read_text())['changed_code_sha256']
manifest = {
    'category': 'BUILDER_REVISION_COMPLETE_PENDING_INDEPENDENT_REVIEW',
    'workspace': {'source_root': '/Users/rawhad/1_Projects/personal_projects/superwhisper', 'worktree_root': str(ROOT), 'branch': git('branch', '--show-current').strip(), 'base_commit': '6383933dd67055179ee30df315dbdf65ddbb3b18'},
    'session_id': 'session-1cc5b908-5351-4702-bc4f-c77e9f208886', 'head': git('rev-parse', 'HEAD').strip(),
    'authority_sha256': expected_authority, 'full_changed_code_sha256': after,
    'revision_delta_files': [name for name, value in after.items() if original.get(name) != value],
    'source_unchanged_during_gates': True, 'prior_evidence_files_unchanged': len(preserved),
    'discovered_count': len(discovered), 'full_executed_count': records['regression']['executed_count'],
    'fixture_root': str(fixture), 'remaining_fixture_entries': sorted(path.name for path in fixture.iterdir()),
    'real_OS_provider_manual_checks': 'NOT RUN', 'gates': records,
}
(out / 'snapshot.json').write_text(json.dumps(manifest, indent=2) + '\n')
print(f'Final: {len(discovered)} discovered/executed; {len(after)} full changed-code hashes; {len(preserved)} prior evidence files unchanged; snapshot={out / "snapshot.json"}', flush=True)
print('[exit code: 0]', flush=True)
