from pathlib import Path
import hashlib
import json
import os
import re
import subprocess
import sys

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
BASE = ROOT / 'logs/hai-build-loop/INT-009/m2-builder/coordinator'
ROUND = BASE / sys.argv[1]
ROUND.mkdir(parents=True, exist_ok=False)
ENV = dict(os.environ, ECHO_TEST_ROOT=str(ROUND / 'fixtures'))
GATES = [
    ('build', ['swift', 'build']),
    ('discovery-prescribed', ['swift', 'test', '--list-tests']),
    ('discovery-modern', ['swift', 'test', 'list']),
    *[(suite, ['swift', 'test', '--filter', 'EchoTests.' + suite]) for suite in [
        'MainPageViewTests', 'MainPageViewTests/testReadyHintIsNonActionable', 'WindowLifecycleTests', 'MainPageRuntimeTests',
        'MainPageStateTests', 'ProviderConnectionTests', 'DictationFeedbackTests', 'RecordingMeterTests',
        'LaunchAtLoginTests', 'AppConfigTests', 'VertexAuthTests', 'DictationControllerBehaviorTests', 'TestPathsTests']],
    ('regression', ['swift', 'test']),
]
if len(sys.argv) > 2:
    GATES = [gate for gate in GATES if gate[0] in sys.argv[2:]]
assert GATES

def git(*args):
    return subprocess.run(['git', *args], cwd=ROOT, check=True, stdout=subprocess.PIPE).stdout

def snapshot(name):
    paths = [*ROOT.joinpath('Sources').rglob('*.swift'), *ROOT.joinpath('Tests').rglob('*.swift'), ROOT / 'Package.swift', ROOT / 'spec.md', ROOT / '.hai/state.yaml']
    data = {str(p.relative_to(ROOT)): {'sha256': hashlib.sha256(p.read_bytes()).hexdigest(), 'mode': oct(p.stat().st_mode & 0o777)} for p in sorted(paths)}
    data['HEAD'] = git('rev-parse', 'HEAD').decode().strip()
    data['status'] = git('status', '--porcelain').decode()
    (ROUND / (name + '.json')).write_text(json.dumps(data, indent=2) + '\n')
    (ROUND / (name + '.diff')).write_bytes(git('diff', '--', 'Sources', 'Tests'))
    (ROUND / (name + '-cached.diff')).write_bytes(git('diff', '--cached', '--', 'Sources', 'Tests'))

snapshot('before')
results = []
for label, command in GATES:
    path = ROUND / (label.replace('/', '-') + '.log')
    print('RUN', label, flush=True)
    with path.open('xb') as log:
        header = {'cwd': str(ROOT), 'argv': command, 'environment_names': sorted(ENV), 'fixture_root': ENV['ECHO_TEST_ROOT']}
        log.write((json.dumps(header) + '\n').encode()); log.flush()
        process = subprocess.run(command, cwd=ROOT, env=ENV, stdout=log, stderr=subprocess.STDOUT, timeout=120)
        log.write(('\nEXIT_CODE=' + str(process.returncode) + '\n').encode())
    text = path.read_text()
    tests = sorted(set(re.findall(r'^EchoTests\.[^\s]+/test[^\s]+$', text, re.MULTILINE)))
    counts = re.findall(r'Executed (\d+) tests?, with (\d+) failures?', text)
    row = {'label': label, 'argv': command, 'exit': process.returncode, 'discovered': len(tests), 'xctest_totals': counts[-1] if counts else None, 'log': str(path.relative_to(ROOT))}
    results.append(row)
    (ROUND / 'results.json').write_text(json.dumps(results, indent=2) + '\n')
    print(json.dumps(row), flush=True)
    assert process.returncode == 0, label
    if 'discovery' in label: assert tests, label
    if '--filter' in command or label == 'regression': assert counts and int(counts[-1][0]) > 0 and int(counts[-1][1]) == 0, label
snapshot('after')
print('GATES_COMPLETE', flush=True)
