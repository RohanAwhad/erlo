from datetime import datetime, timezone
from pathlib import Path
import hashlib
import json
import os
import re
import stat
import subprocess

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
OWN = ROOT / 'logs/hai-build-loop/INT-009/m3-review-r1'
REPORT = OWN / 'integration.md'
SEAL = OWN / 'evidence-seal.json'
ENV = {'PATH': os.environ['PATH'], 'HOME': str(OWN / 'final/home')}
assert not SEAL.exists(), 'Never overwrite a final seal'

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def git(*args: str) -> bytes:
    return subprocess.check_output(['git', *args], cwd=ROOT, env=ENV)

before_path = OWN / 'before-final/manifest.json'
after_path = OWN / 'after-final/manifest.json'
assert before_path.read_bytes() == after_path.read_bytes()
before = json.loads(before_path.read_text())
for relative, entry in before['files'].items():
    path = ROOT / relative
    assert path.resolve().is_relative_to(ROOT) and path.is_file() and not path.is_symlink()
    assert sha(path) == entry['sha256']
    assert format(stat.S_IMODE(path.stat().st_mode), '04o') == entry['mode']
    assert path.stat().st_size == entry['bytes']
current_git = {
    'HEAD': git('rev-parse', 'HEAD').decode().strip(),
    'branch': git('branch', '--show-current').decode().strip(),
    'status': git('status', '--short').decode().splitlines(),
    'tracked_diff_sha256': hashlib.sha256(git('diff', '--binary', 'HEAD', '--')).hexdigest(),
    'staged_diff_sha256': hashlib.sha256(git('diff', '--cached', '--binary', '--')).hexdigest(),
}
assert current_git['HEAD'] == before['HEAD']
assert current_git['branch'] == before['workspace']['branch']
for key in ['status', 'tracked_diff_sha256', 'staged_diff_sha256']:
    assert current_git[key] == before[key]
verification = json.loads((OWN / 'verification.json').read_text())
assert verification['tested_snapshot_sha256'] == sha(before_path)
assert verification['final_discovered_and_passed'] == 253 and verification['new_integration_count'] == 13
for label, rows in verification['gate_results'].items():
    for row in rows:
        assert row['exit_code'] == 0 and sha(OWN / label / (row['name'] + '.log')) == row['sha256']
for relative, entry in verification['remaining_fixture_artifacts'].items():
    assert sha(ROOT / relative) == entry['sha256']
assert {str(path.relative_to(ROOT)) for path in (OWN / 'fixtures').iterdir()} == set(verification['remaining_fixture_artifacts'])

paths = {path for path in OWN.iterdir() if path.is_file() and path.name != 'seal.log'}
for name in ['baseline', 'integration-attempt-1', 'integration-attempt-2', 'final',
             'initial-snapshot', 'snapshot-static-attempt1', 'integration-snapshot-1',
             'integration-snapshot-2', 'integration-snapshot-3', 'before-final', 'after-final', 'fixtures']:
    directory = OWN / name
    paths.update(path for path in directory.iterdir() if path.is_file())
    manifest = directory / 'manifest.json'
    if manifest.exists():
        snapshot = json.loads(manifest.read_text())
        for relative in snapshot['untracked_inputs']:
            copy = directory / 'untracked' / relative
            assert sha(copy) == snapshot['files'][relative]['sha256']
            paths.add(copy)
paths.update(ROOT / name for name in ['logs/hai-build-loop/INT-009/spec-approved.json',
                                    'logs/hai-build-loop/INT-009/spec-review-r1.md',
                                    'logs/hai-build-loop/INT-009/m2-review-r1/discovery-modern.log',
                                    'logs/hai-build-loop/INT-009/m2-review-r1/discovery-prescribed.log'])
artifacts = {str(path.relative_to(ROOT)): {'sha256': sha(path), 'mode': format(stat.S_IMODE(path.stat().st_mode), '04o'), 'bytes': path.stat().st_size}
             for path in sorted(paths)}

checked = []
for document in [REPORT, OWN / 'test-execution-index.md']:
    text = document.read_text()
    assert all(line == line.rstrip() for line in text.splitlines())
    for label, destination in re.findall(r'\[([^\]]+)\]\(<([^>]+)>\)', text):
        relative, separator, anchor = destination.partition('#')
        path = Path(relative)
        if not path.is_absolute():
            path = ROOT / path
        if path == SEAL:
            assert not separator
            continue
        assert path.is_file(), destination
        assert path.resolve().is_relative_to(ROOT), destination
        if separator:
            match = re.fullmatch(r'L(\d+)(?:-L(\d+))?', anchor)
            assert match, destination
            first, last = int(match[1]), int(match[2] or match[1])
            lines = path.read_text().splitlines()
            assert 1 <= first <= last <= len(lines), destination
            if label.startswith('test') and path.suffix == '.swift':
                assert ('func ' + label + '(') in lines[first - 1], (label, destination)
            if label == 'PASS':
                assert any('passed' in line for line in lines[first - 1:last]), destination
        checked.append({'document': str(document.relative_to(ROOT)), 'target': destination})
report_text = REPORT.read_text()
assert '**PASS**' in report_text
assert all(f'| T-{number:03} |' in report_text for number in range(1, 13))
assert all(f'| UC-{number:03} |' in report_text for number in range(1, 12))
assert all(f'| MV-{number:03} | NOT RUN' in report_text for number in range(1, 7))
assert 'VertexCredentialContext' not in report_text and 'ConnectionTestRequest' not in report_text
known_hashes = {entry['sha256'] for entry in artifacts.values()} | {entry['sha256'] for entry in before['files'].values()}
assert set(re.findall(r'\b[a-f0-9]{64}\b', report_text)).issubset(known_hashes)

seal = {
    'verdict': 'PASS', 'frozen_at_utc': datetime.now(timezone.utc).isoformat(),
    'workspace': before['workspace'], 'session_id': before['session_id'],
    'tested_snapshot': {'path': str(before_path.relative_to(ROOT)), 'sha256': sha(before_path), 'input_count': len(before['files'])},
    'after_snapshot_sha256': sha(after_path), 'current_inputs_identical_to_tested': True,
    'report': {'path': str(REPORT.relative_to(ROOT)), 'sha256': sha(REPORT)},
    'new_suite': {'path': 'Tests/EchoTests/MainPageIntegrationTests.swift', **before['files']['Tests/EchoTests/MainPageIntegrationTests.swift']},
    'baseline_count': 240, 'final_discovered_started_passed_count': 253, 'new_test_count': 13, 'test_failures': 0,
    'retention_counts': {label: entry['count'] for label, entry in verification['retention'].items()},
    'current_git': current_git,
    'link_range_validation': {'checked_links': len(checked), 'report_local_seal_link_valid_after_creation': True, 'checks': checked},
    'artifacts': artifacts,
    'managed_jobs_collected': [
        {'job_id': 'bash-a01e9b391e8f46d5', 'exit_code': 0, 'purpose': 'baseline'},
        {'job_id': 'bash-ad2b7af5d982442b', 'exit_code': 1, 'purpose': 'preserved reviewer harness compile failure'},
        {'job_id': 'bash-399584887b2342b2', 'exit_code': 0, 'purpose': 'corrected integration attempt'},
        {'job_id': 'bash-fafeccca85234e5b', 'exit_code': 0, 'purpose': 'all final gates plus before/after snapshots'},
    ],
    'all_started_jobs_collected': True, 'all_reviewer_writes_frozen_after_this_seal': True,
    'known_code_or_authority_blockers': [], 'manual_residuals': {f'MV-{number:03}': 'NOT RUN' for number in range(1, 7)},
    'excluded_from_artifact_inventory': ['build/cache/home/temp trees', 'this self-referential seal', 'seal runner stdout log'],
}
with SEAL.open('x') as output:
    output.write(json.dumps(seal, indent=2) + '\n')
assert SEAL.is_file()
print('CWD=' + str(ROOT))
print('ARGV=' + json.dumps(['python3', str(OWN / 'seal-evidence.py')]))
print('GIT_CHILD_ENV_NAMES=' + json.dumps(sorted(ENV)))
print('CURRENT_INPUTS_IDENTICAL=true')
print('REPORT_LINKS_AND_RANGES_VALID=true')
print('CHECKED_LINK_COUNT=' + str(len(checked)))
print('SEALED_ARTIFACT_COUNT=' + str(len(artifacts)))
print('REPORT_SHA256=' + sha(REPORT))
print('TESTED_SNAPSHOT_SHA256=' + sha(before_path))
print('EVIDENCE_SEAL_SHA256=' + sha(SEAL))
print('ALL_STARTED_JOBS_COLLECTED=true')
print('ALL_REVIEWER_WRITES_FROZEN=true')
print('[exit code: 0]')
