from collections import Counter
from pathlib import Path
from typing import Any
import hashlib
import json
import re
import stat

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
OWN = ROOT / 'logs/hai-build-loop/INT-009/m3-review-r1'
FINAL = OWN / 'final'
SUITE = 'Tests/EchoTests/MainPageIntegrationTests.swift'

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def loaded(path: Path) -> Any:
    return json.loads(path.read_text())

def create(path: Path, content: str) -> None:
    assert path.parent.resolve().is_relative_to(OWN)
    with path.open('x') as output:
        output.write(content)

def discovered(path: Path) -> dict[str, int]:
    rows = {line: number for number, line in enumerate(path.read_text().splitlines(), 1)
            if re.fullmatch(r'EchoTests\.\w+/test\w+', line)}
    return rows

def executed(path: Path, outcome: str) -> dict[str, int]:
    rows = {}
    for number, line in enumerate(path.read_text().splitlines(), 1):
        match = re.match(r"Test Case '-\[EchoTests\.(\w+) (test\w+)\]' " + outcome, line)
        if match:
            identifier = 'EchoTests.' + match[1] + '/' + match[2]
            assert identifier not in rows
            rows[identifier] = number
    return rows

before_path = OWN / 'before-final/manifest.json'
after_path = OWN / 'after-final/manifest.json'
before, after = loaded(before_path), loaded(after_path)
assert before_path.read_bytes() == after_path.read_bytes()
initial = loaded(OWN / 'initial-snapshot/manifest.json')
assert set(before['files']) - set(initial['files']) == {SUITE}
assert not set(initial['files']) - set(before['files'])
assert all(before['files'][path] == initial['files'][path] for path in initial['files'])
for relative, entry in before['files'].items():
    path = ROOT / relative
    assert sha(path) == entry['sha256']
    assert format(stat.S_IMODE(path.stat().st_mode), '04o') == entry['mode']
    assert path.stat().st_size == entry['bytes']
assert before['HEAD'] == '1091201687e6bc3717a3ccad4c034791287c741d'
assert before['files']['spec.md']['sha256'] == 'f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff'
assert before['files']['.hai/state.yaml']['sha256'] == 'bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb'
source = (ROOT / SUITE).read_text()
assert not re.search(r'\bXCTSkip(?:If|Unless)?\s*\(|\bXCTExpectFailure\s*\(|\bcatch\b|continue.on.error', source)
assert not any(line != line.rstrip() for line in source.splitlines())
assert source.endswith('\n')

modern = discovered(FINAL / 'discovery-modern.log')
prescribed = discovered(FINAL / 'discovery-prescribed.log')
started = executed(FINAL / 'full-regression.log', 'started')
passed = executed(FINAL / 'full-regression.log', 'passed')
assert set(modern) == set(prescribed) == set(started) == set(passed)
assert len(modern) == 253
baseline = discovered(OWN / 'baseline/discovery-modern.log')
assert len(baseline) == 240 and set(baseline).issubset(modern)
assert set(baseline) == set(executed(OWN / 'baseline/full-regression.log', 'passed'))
integration = executed(FINAL / 'integration.log', 'passed')
assert len(integration) == 13
assert set(integration) == set(executed(FINAL / 'integration.log', 'started'))
assert set(integration) == set(modern) - set(baseline)

historical = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r1'
prior = discovered(historical / 'discovery-modern.log')
assert set(prior) == set(discovered(historical / 'discovery-prescribed.log'))
assert len(prior) == 232 and set(prior).issubset(baseline)
retention = loaded(FINAL / 'discovery-retention.json')['retention']
for label, expected in [('base', 115), ('M1', 206), ('M2', 240)]:
    assert retention[label]['count'] == expected
    assert not retention[label]['missing']
    assert set(retention[label]['identifiers']).issubset(passed)
retention['prior_M2'] = {'count': len(prior), 'missing': sorted(set(prior) - set(passed)),
                       'identifiers': sorted(prior), 'evidence': {str((historical / name).relative_to(ROOT)): sha(historical / name)
                       for name in ['discovery-modern.log', 'discovery-prescribed.log']}}

all_gates = {}
for label in ['baseline', 'final']:
    rows = loaded(OWN / label / 'results.json')
    for row in rows:
        assert row['exit_code'] == 0
        assert sha(OWN / label / (row['name'] + '.log')) == row['sha256']
        if row['count'] is not None:
            assert row['count'] > 0 and row['failures'] == 0
    all_gates[label] = rows

suite_counts = Counter(identifier.split('/')[0] for identifier in modern)
source_lines = {}
method_index = []
markdown = ['# Fresh discovery and execution index', '',
            'All 253 XCTest identifiers below appear in both fresh discovery forms and start/pass in the final full regression. Source links name the exact methods; counts exclude the separate empty Swift Testing footer.', '']
for suite, count in sorted(suite_counts.items()):
    relative = 'Tests/EchoTests/' + suite.removeprefix('EchoTests.') + '.swift'
    lines = (ROOT / relative).read_text().splitlines()
    source_lines[relative] = {match[1]: number for number, line in enumerate(lines, 1)
                              if (match := re.search(r'func (test\w+)\s*\(', line))}
    markdown += [f'## {suite} — {count} passed', '', '| Method / source | Modern discovery | Prescribed discovery | Full regression PASS |', '|---|---|---|---|']
    for identifier in sorted(name for name in modern if name.startswith(suite + '/')):
        method = identifier.split('/')[1]
        line = source_lines[relative][method]
        method_index.append({'identifier': identifier, 'source': relative, 'source_line': line,
                             'modern_line': modern[identifier], 'prescribed_line': prescribed[identifier],
                             'full_started_line': started[identifier], 'full_passed_line': passed[identifier],
                             'integration_passed_line': integration.get(identifier)})
        markdown.append(f'| [{method}](<{ROOT / relative}#L{line}>) | [listed](<{FINAL / "discovery-modern.log"}#L{modern[identifier]}>) | [listed](<{FINAL / "discovery-prescribed.log"}#L{prescribed[identifier]}>) | [passed](<{FINAL / "full-regression.log"}#L{passed[identifier]}>) |')
    markdown.append('')

fixtures = OWN / 'fixtures'
fixture_entries = sorted(fixtures.iterdir())
assert all(path.is_file() and not path.is_symlink() and path.suffix in ['.log', '.png'] for path in fixture_entries), 'Do not remove unexplained fixtures; investigate first'
fixture_manifest = {str(path.relative_to(ROOT)): {'sha256': sha(path), 'bytes': path.stat().st_size} for path in fixture_entries}
ledger_names = ['echo-tests-2706897D-356C-4310-9DEB-FC09A1B4C6C5.log', 'echo-tests-80E0AAC4-3460-4A1C-92BC-45EE63C106C1.log']
ledger = {}
for name in ledger_names:
    entries = re.findall(r'm3_native_fixture closed requests=(\d+) starts=(\d+) outputs=(\d+) removals=(\d+) replies=(\d+)', (fixtures / name).read_text())
    assert len(entries) == 28
    ledger[name] = {'closed_fixture_count': len(entries), 'totals': dict(zip(['requests', 'starts', 'outputs', 'removals', 'replies'], [sum(int(row[index]) for row in entries) for index in range(5)]))}

summary = {
    'verdict': 'PASS', 'tested_snapshot_sha256': sha(before_path), 'input_file_count': len(before['files']),
    'before_after_snapshot_identical': True, 'all_initial_inputs_preserved': True,
    'integration_file': {'path': SUITE, **before['files'][SUITE]},
    'baseline_count': len(baseline), 'final_discovered_and_passed': len(modern), 'new_integration_count': len(integration),
    'retention': retention, 'suite_counts': dict(sorted(suite_counts.items())),
    'gate_results': all_gates, 'method_index': method_index,
    'fixture_ledger': ledger, 'remaining_fixture_artifacts': fixture_manifest,
    'remaining_audio_config_adc_plist_or_fixture_directories': [],
    'new_suite_catch_skip_expectedfail_or_whitespace': [],
    'authority_manifest_sha256': sha(ROOT / 'logs/hai-build-loop/INT-009/spec-approved.json'),
}
create(OWN / 'verification.json', json.dumps(summary, indent=2) + '\n')
create(OWN / 'test-execution-index.md', '\n'.join(markdown) + '\n')
print(json.dumps({key: summary[key] for key in ['verdict', 'tested_snapshot_sha256', 'input_file_count', 'before_after_snapshot_identical', 'all_initial_inputs_preserved', 'integration_file', 'baseline_count', 'final_discovered_and_passed', 'new_integration_count', 'suite_counts', 'fixture_ledger']}, indent=2))
print('RETENTION_COUNTS=' + json.dumps({label: record['count'] for label, record in retention.items()}))
print('REMAINING_FIXTURE_ARTIFACT_COUNT=' + str(len(fixture_entries)))
print('VERIFICATION_SHA256=' + sha(OWN / 'verification.json'))
print('[exit code: 0]')
