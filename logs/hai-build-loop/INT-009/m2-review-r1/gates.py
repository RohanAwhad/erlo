from pathlib import Path
import json
import os
import re
import subprocess
import time

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r1'
ENV = dict(os.environ)
ENV['ECHO_TEST_ROOT'] = str(OUT / 'fixtures')
ENV['SWIFTPM_BUILD_DIR'] = str(OUT / 'fresh-build')
assert not Path(ENV['SWIFTPM_BUILD_DIR']).exists(), 'Fresh isolated build is required'
commands = [
    ('worktree', ['python3', '/Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py', 'verify', '--worktree-root', str(ROOT)]),
    ('versions', ['swift', '--version']),
    ('state-validation', ['npm', '--prefix', str(ROOT / '.hai'), 'run', 'validate-state', '--', str(ROOT / '.hai/state.yaml')]),
    ('build', ['swift', 'build']),
    ('discovery-prescribed', ['swift', 'test', '--list-tests']),
    ('discovery-modern', ['swift', 'test', 'list']),
    ('main-page-view', ['swift', 'test', '--filter', 'EchoTests.MainPageViewTests']),
    ('ready-hint-exact', ['swift', 'test', '--filter', 'EchoTests.MainPageViewTests/testReadyHintIsNonActionable']),
    ('window-lifecycle', ['swift', 'test', '--filter', 'EchoTests.WindowLifecycleTests']),
    ('main-page-runtime', ['swift', 'test', '--filter', 'EchoTests.MainPageRuntimeTests']),
    ('main-page-state', ['swift', 'test', '--filter', 'EchoTests.MainPageStateTests']),
    ('provider-connection', ['swift', 'test', '--filter', 'EchoTests.ProviderConnectionTests']),
    ('dictation-feedback', ['swift', 'test', '--filter', 'EchoTests.DictationFeedbackTests']),
    ('recording-meter', ['swift', 'test', '--filter', 'EchoTests.RecordingMeterTests']),
    ('launch-at-login', ['swift', 'test', '--filter', 'EchoTests.LaunchAtLoginTests']),
    ('app-config', ['swift', 'test', '--filter', 'EchoTests.AppConfigTests']),
    ('vertex-auth', ['swift', 'test', '--filter', 'EchoTests.VertexAuthTests']),
    ('dictation-controller', ['swift', 'test', '--filter', 'EchoTests.DictationControllerBehaviorTests']),
    ('full-regression', ['swift', 'test']),
]
results = []
for name, argv in commands:
    path = OUT / (name + '.log')
    assert not path.exists(), path
    started = time.monotonic()
    with path.open('x') as log:
        log.write('ARGV_JSON=' + json.dumps(argv) + '\n')
        log.write('CWD=' + str(ROOT) + '\n')
        log.write('ENV_NAMES=' + json.dumps(sorted(ENV)) + '\n')
        log.write('ISOLATION=' + json.dumps({key: ENV[key] for key in ('ECHO_TEST_ROOT', 'SWIFTPM_BUILD_DIR')}) + '\n')
        log.flush()
        result = subprocess.run(argv, cwd=ROOT, env=ENV, stdout=log, stderr=subprocess.STDOUT)
        log.write(f'\n[exit code: {result.returncode}]\n')
    text = path.read_text()
    tests = re.findall(r'Test Case .* started\.', text)
    discoveries = re.findall(r'^EchoTests\.[^\s]+/test[^\s]+$', text, re.M)
    row = {'name': name, 'argv': argv, 'exit': result.returncode, 'executed': len(tests), 'discovered': len(discoveries), 'elapsed_seconds': round(time.monotonic() - started, 3)}
    results.append(row)
    print(json.dumps(row), flush=True)
    if result.returncode != 0:
        break
    if ('--filter' in argv or argv == ['swift', 'test']) and not tests:
        raise RuntimeError('Zero test execution: ' + name)
    if name.startswith('discovery') and not discoveries:
        raise RuntimeError('Zero discovered tests: ' + name)
(OUT / 'gate-results.json').write_text(json.dumps(results, indent=2))
assert len(results) == len(commands) and all(row['exit'] == 0 for row in results), 'A component gate failed; raw logs preserved'
# Compare discovered methods with the actual original and accepted M1 source sets.
current = set(re.findall(r'^EchoTests\.[^\s]+/test[^\s]+$', (OUT / 'discovery-modern.log').read_text(), re.M))
retention = {}
for label, commit in [('original', '6383933dd67055179ee30df315dbdf65ddbb3b18'), ('accepted_m1', '69638897ef2604be2dc149260a78ada82550b7ec')]:
    paths = subprocess.check_output(['git', 'ls-tree', '-r', '--name-only', commit, 'Tests/EchoTests'], cwd=ROOT).decode().splitlines()
    names = set()
    for path in paths:
        if not path.endswith('.swift'):
            continue
        source = subprocess.check_output(['git', 'show', commit + ':' + path], cwd=ROOT).decode()
        suites = re.findall(r'(?:final\s+)?class\s+(\w+Tests)\s*:', source)
        if not suites:
            continue
        assert len(suites) == 1, path
        names.update('EchoTests.' + suites[0] + '/' + method for method in re.findall(r'func\s+(test\w+)\s*\(', source))
    retention[label] = {'commit': commit, 'method_count': len(names), 'retained_count': len(names & current), 'missing': sorted(names - current)}
(OUT / 'retention.json').write_text(json.dumps(retention, indent=2))
print('RETENTION=' + json.dumps(retention), flush=True)
assert all(not row['missing'] for row in retention.values())
print('[exit code: 0]', flush=True)
