from pathlib import Path
import hashlib
import json
import os
import re
import subprocess
import time

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
BASE = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r2'
OUT = BASE / 'gates-attempt-2'
assert OUT.resolve(strict=True) == OUT
BUILD = OUT / 'fresh-build'
assert not BUILD.exists(), 'Do not reuse any previous build products'
ENV = {name: os.environ[name] for name in ['PATH', 'LANG', 'LC_ALL', 'DEVELOPER_DIR', 'SDKROOT', 'TERM'] if name in os.environ}
ENV.update({
    'HOME': str(OUT / 'process-home'), 'CFFIXED_USER_HOME': str(OUT / 'process-home'),
    'TMPDIR': str(BASE / 't') + '/', 'XDG_CACHE_HOME': str(OUT / 'cache'),
    'npm_config_cache': str(OUT / 'npm-cache'), 'npm_config_update_notifier': 'false',
    'ECHO_TEST_ROOT': str(BASE / 'fixtures'), 'SWIFTPM_BUILD_DIR': str(BUILD),
    'SWIFTPM_MODULECACHE_OVERRIDE': str(OUT / 'module-cache'), 'CLANG_MODULE_CACHE_PATH': str(OUT / 'module-cache'),
    'NODE_OPTIONS': '--import=' + str(BASE / 'owned-node-temp.mjs'), 'TSX_DISABLE_CACHE': '1', 'NO_COLOR': '1', 'PWD': str(ROOT),
})
for name in ['process-home', 'process-tmp', 'cache', 'npm-cache', 'fixtures', 'module-cache', 'swift-cache', 'swift-config', 'swift-security']:
    path = OUT / name
    assert path.resolve().is_relative_to(OUT)
    path.mkdir(exist_ok=True)
with (OUT / 'execution-environment.json').open('x') as output:
    json.dump({'names': sorted(ENV), 'isolation': {key: value for key, value in ENV.items() if str(BASE) in value}}, output, indent=2)
ISOLATION = ['--scratch-path', str(BUILD), '--cache-path', str(OUT / 'swift-cache'), '--config-path', str(OUT / 'swift-config'), '--security-path', str(OUT / 'swift-security'), '--disable-keychain', '--disable-netrc']
commands = [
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
    ('tracked-whitespace', ['git', 'diff', '--check', 'HEAD', '--', 'Sources', 'Tests', 'docs', 'README.md', 'AGENTS.md', 'devlogs.md', 'Package.swift']),
    ('staged-whitespace', ['git', 'diff', '--cached', '--check', '--', 'Sources', 'Tests', 'docs', 'README.md', 'AGENTS.md', 'devlogs.md', 'Package.swift']),
]
results = []
for name, prescribed in commands:
    argv = prescribed + ISOLATION if prescribed[:2] in [['swift', 'build'], ['swift', 'test']] else prescribed
    path = OUT / (name + '.log')
    started = time.monotonic()
    with path.open('x') as log:
        log.write('PRESCRIBED_ARGV_JSON=' + json.dumps(prescribed) + '\n')
        log.write('ARGV_JSON=' + json.dumps(argv) + '\nCWD=' + str(ROOT) + '\n')
        log.write('ENV_NAMES=' + json.dumps(sorted(ENV)) + '\n')
        log.write('ISOLATION=' + json.dumps({key: value for key, value in ENV.items() if str(BASE) in value}) + '\n')
        log.flush()
        process = subprocess.run(argv, cwd=ROOT, env=ENV, stdout=log, stderr=subprocess.STDOUT)
        log.write(f'\n[exit code: {process.returncode}]\n')
    text = path.read_text()
    tests = re.findall(r"^Test Case '-\[EchoTests\.(\w+) (test\w+)\]' started\.", text, re.M)
    passed = re.findall(r"^Test Case '-\[EchoTests\.(\w+) (test\w+)\]' passed", text, re.M)
    discoveries = re.findall(r'^EchoTests\.[^\s]+/test[^\s]+$', text, re.M)
    row = {'name': name, 'prescribed_argv': prescribed, 'argv': argv, 'exit': process.returncode, 'executed': len(tests), 'passed': len(passed), 'discovered': len(discoveries), 'elapsed_seconds': round(time.monotonic() - started, 3), 'raw_sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
    results.append(row)
    with (OUT / 'gate-results.json').open('w') as output:
        json.dump(results, output, indent=2)
    print(json.dumps(row), flush=True)
    assert process.returncode == 0, 'Gate failed; preserve raw output and investigate: ' + name
    if '--filter' in prescribed or prescribed == ['swift', 'test']:
        assert len(tests) > 0 and len(tests) == len(passed) and len(set(tests)) == len(tests), name
    if name.startswith('discovery'):
        assert discoveries and len(set(discoveries)) == len(discoveries), name

modern = set(re.findall(r'^EchoTests\.[^\s]+/test[^\s]+$', (OUT / 'discovery-modern.log').read_text(), re.M))
prescribed = set(re.findall(r'^EchoTests\.[^\s]+/test[^\s]+$', (OUT / 'discovery-prescribed.log').read_text(), re.M))
assert modern == prescribed
retention = {}
for label, commit in [('original', '6383933dd67055179ee30df315dbdf65ddbb3b18'), ('accepted_m1', '69638897ef2604be2dc149260a78ada82550b7ec')]:
    files = subprocess.check_output(['git', 'ls-tree', '-r', '--name-only', commit, 'Tests/EchoTests'], cwd=ROOT, env=ENV).decode().splitlines()
    names = set()
    for path in files:
        if not path.endswith('.swift'):
            continue
        source = subprocess.check_output(['git', 'show', commit + ':' + path], cwd=ROOT, env=ENV).decode()
        suites = re.findall(r'(?:final\s+)?class\s+(\w+Tests)\s*:', source)
        if not suites:
            continue
        assert len(suites) == 1
        names.update('EchoTests.' + suites[0] + '/' + method for method in re.findall(r'func\s+(test\w+)\s*\(', source))
    retention[label] = {'commit': commit, 'baseline_count': len(names), 'retained': len(names & modern), 'missing': sorted(names - modern), 'identifiers': sorted(names)}
r1 = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r1/discovery-modern.log'
names = set(re.findall(r'^EchoTests\.[^\s]+/test[^\s]+$', r1.read_text(), re.M))
retention['prior_m2'] = {'baseline_input': str(r1.relative_to(ROOT)), 'baseline_sha256': hashlib.sha256(r1.read_bytes()).hexdigest(), 'baseline_count': len(names), 'retained': len(names & modern), 'missing': sorted(names - modern), 'identifiers': sorted(names)}
retention['current'] = {'discovered': len(modern), 'identifiers': sorted(modern)}
with (OUT / 'retention.json').open('x') as output:
    json.dump(retention, output, indent=2)
assert [retention[k]['baseline_count'] for k in ['original', 'accepted_m1', 'prior_m2']] == [115, 206, 232]
assert all(not retention[k]['missing'] for k in ['original', 'accepted_m1', 'prior_m2'])
full = (OUT / 'full-regression.log').read_text()
executed = set('EchoTests.' + suite + '/' + method for suite, method in re.findall(r"^Test Case '-\[EchoTests\.(\w+) (test\w+)\]' started\.", full, re.M))
assert executed == modern
untracked = subprocess.check_output(['git', 'ls-files', '--others', '--exclude-standard', '--', 'Sources', 'Tests'], cwd=ROOT, env=ENV).decode().splitlines()
violations = []
for relative in untracked:
    for number, line in enumerate((ROOT / relative).read_text().splitlines(), 1):
        if line.rstrip() != line:
            violations.append(f'{relative}:{number}')
with (OUT / 'untracked-whitespace.json').open('x') as output:
    json.dump({'paths': untracked, 'trailing_whitespace': violations}, output, indent=2)
assert not violations
print('RETENTION=' + json.dumps({key: {field: value for field, value in row.items() if field != 'identifiers'} for key, row in retention.items()}), flush=True)
print('ALL_COMPONENT_GATES_PASS=true\n[exit code: 0]', flush=True)
