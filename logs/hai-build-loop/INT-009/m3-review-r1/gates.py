from pathlib import Path
import hashlib
import json
import os
import re
import subprocess
import sys
import time

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
BASE = ROOT / 'logs/hai-build-loop/INT-009/m3-review-r1'
MODE = sys.argv[1]
assert MODE == 'baseline' or MODE == 'final' or re.fullmatch(r'integration-attempt-[0-9]+', MODE)
OUT = BASE / MODE
assert not OUT.exists(), 'Never overwrite gate evidence or reuse another build'
OUT.mkdir()
ENV = {key: os.environ[key] for key in ['PATH', 'LANG', 'LC_ALL', 'DEVELOPER_DIR', 'SDKROOT', 'TERM'] if key in os.environ}
ENV.update({
    'HOME': str(OUT / 'home'), 'CFFIXED_USER_HOME': str(OUT / 'home'),
    'TMPDIR': str(BASE / 't') + '/', 'XDG_CACHE_HOME': str(OUT / 'cache'),
    'XDG_CONFIG_HOME': str(OUT / 'config'), 'npm_config_cache': str(OUT / 'npm-cache'),
    'npm_config_update_notifier': 'false', 'NO_COLOR': '1', 'PWD': str(ROOT),
    'ECHO_TEST_ROOT': str(BASE / 'fixtures'), 'SWIFTPM_BUILD_DIR': str(OUT / 'build'),
    'SWIFTPM_MODULECACHE_OVERRIDE': str(OUT / 'module-cache'),
    'CLANG_MODULE_CACHE_PATH': str(OUT / 'module-cache'),
    'NODE_OPTIONS': '--import=' + str(BASE / 'owned-node-temp.mjs'), 'TSX_DISABLE_CACHE': '1',
})
for relative in ['home', 'cache', 'config', 'npm-cache', 'module-cache', 'swift-cache', 'swift-config', 'swift-security']:
    (OUT / relative).mkdir()
for relative in ['fixtures', 't']:
    (BASE / relative).mkdir(exist_ok=True)
ISOLATION = ['--scratch-path', str(OUT / 'build'), '--cache-path', str(OUT / 'swift-cache'),
             '--config-path', str(OUT / 'swift-config'), '--security-path', str(OUT / 'swift-security'),
             '--disable-keychain', '--disable-netrc']
filters = [
    ('main-page-state', 'EchoTests.MainPageStateTests'),
    ('provider-connection', 'EchoTests.ProviderConnectionTests'),
    ('dictation-feedback', 'EchoTests.DictationFeedbackTests'),
    ('recording-meter', 'EchoTests.RecordingMeterTests'),
    ('main-page-view', 'EchoTests.MainPageViewTests'),
    ('ready-hint-exact', 'EchoTests.MainPageViewTests/testReadyHintIsNonActionable'),
    ('launch-at-login', 'EchoTests.LaunchAtLoginTests'),
    ('window-lifecycle', 'EchoTests.WindowLifecycleTests'),
    ('main-page-runtime', 'EchoTests.MainPageRuntimeTests'),
    ('app-config', 'EchoTests.AppConfigTests'),
    ('vertex-auth', 'EchoTests.VertexAuthTests'),
    ('dictation-controller', 'EchoTests.DictationControllerBehaviorTests'),
]
checks = [
    ('worktree', ['python3', '/Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py', 'verify', '--worktree-root', str(ROOT)]),
    ('state-validation', ['npm', '--prefix', str(ROOT / '.hai'), 'run', 'validate-state', '--', str(ROOT / '.hai/state.yaml')]),
    ('hai-validation', ['/Users/rawhad/.local/bin/hai', 'validate']),
    ('base-whitespace', ['git', 'diff', '--check', '6383933dd67055179ee30df315dbdf65ddbb3b18', '--', 'Sources', 'Tests', 'docs', 'README.md', 'AGENTS.md', 'devlogs.md', 'Package.swift', 'scripts']),
    ('head-whitespace', ['git', 'diff', '--check', 'HEAD', '--', 'Sources', 'Tests', 'docs', 'README.md', 'AGENTS.md', 'devlogs.md', 'Package.swift', 'scripts']),
    ('staged-whitespace', ['git', 'diff', '--cached', '--check', '--', 'Sources', 'Tests', 'docs', 'README.md', 'AGENTS.md', 'devlogs.md', 'Package.swift', 'scripts']),
]
commands = [('versions', ['swift', '--version'])]
if MODE.startswith('integration-attempt-'):
    commands += [('integration', ['swift', 'test', '--filter', 'EchoTests.MainPageIntegrationTests'])]
elif MODE == 'final':
    commands += [('integration', ['swift', 'test', '--filter', 'EchoTests.MainPageIntegrationTests']),
                 ('build-debug', ['swift', 'build']), ('full-regression', ['swift', 'test']),
                 ('build-release', ['swift', 'build', '-c', 'release'])]
else:
    commands += checks[:3] + [('build-debug', ['swift', 'build'])]
if not MODE.startswith('integration-attempt-'):
    commands += [('discovery-prescribed', ['swift', 'test', '--list-tests']),
                 ('discovery-modern', ['swift', 'test', 'list'])]
    commands += [(name, ['swift', 'test', '--filter', selector]) for name, selector in filters]
    if MODE == 'baseline':
        commands += [('full-regression', ['swift', 'test'])] + checks[3:]
    else:
        commands += checks
results = []
for name, prescribed in commands:
    argv = prescribed.copy()
    if argv[0] == 'swift' and argv[1] in ['test', 'build']:
        argv += ISOLATION
    started = time.time()
    path = OUT / (name + '.log')
    with path.open('x') as log:
        log.write('CWD=' + str(ROOT) + '\n')
        log.write('PRESCRIBED_ARGV=' + json.dumps(prescribed) + '\n')
        log.write('ARGV=' + json.dumps(argv) + '\n')
        log.write('ENV_NAMES=' + json.dumps(sorted(ENV)) + '\n')
        log.flush()
        completed = subprocess.run(argv, cwd=ROOT, env=ENV, stdout=log, stderr=subprocess.STDOUT, timeout=600)
        log.write('\n[exit code: ' + str(completed.returncode) + ']\n')
    text = path.read_text()
    counts = re.findall(r'Executed (\d+) tests?, with (\d+) failures?', text)
    row = {'name': name, 'argv': argv, 'exit_code': completed.returncode,
           'elapsed_seconds': round(time.time() - started, 3),
           'count': int(counts[-1][0]) if counts else None,
           'failures': int(counts[-1][1]) if counts else None,
           'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
    results.append(row)
    (OUT / 'results.json').write_text(json.dumps(results, indent=2) + '\n')
    print(json.dumps(row), flush=True)
    assert completed.returncode == 0, f'{name} failed; preserve raw log and investigate'
    if argv[:2] == ['swift', 'test'] and 'list' not in argv and '--list-tests' not in argv:
        assert row['count'] and row['failures'] == 0, f'{name} must execute >0 tests with zero failures'
if not MODE.startswith('integration-attempt-'):
    def discovery(name):
        return sorted(re.findall(r'^EchoTests\.[\w]+/test\w+$', (OUT / name).read_text(), re.M))
    modern = discovery('discovery-modern.log')
    assert modern == discovery('discovery-prescribed.log') and len(modern) == len(set(modern))
    executed = sorted('EchoTests.' + suite + '/' + method for suite, method in re.findall(
        r"^Test Case '-\[EchoTests\.(\w+) (test\w+)\]' started\.", (OUT / 'full-regression.log').read_text(), re.M))
    assert executed == modern
    retention = {}
    for label, commit in [('base', '6383933dd67055179ee30df315dbdf65ddbb3b18'),
                          ('M1', '69638897ef2604be2dc149260a78ada82550b7ec'),
                          ('M2', '1091201687e6bc3717a3ccad4c034791287c741d')]:
        paths = subprocess.check_output(['git', 'ls-tree', '-r', '--name-only', commit, '--', 'Tests/EchoTests'], cwd=ROOT, env=ENV).decode().splitlines()
        names = []
        for relative in paths:
            if not relative.endswith('Tests.swift'):
                continue
            source = subprocess.check_output(['git', 'show', commit + ':' + relative], cwd=ROOT, env=ENV).decode()
            suite = re.search(r'final class (\w+Tests):', source)
            if suite:
                names += ['EchoTests.' + suite[1] + '/' + method for method in re.findall(r'func (test\w+)\s*\(', source)]
        missing = sorted(set(names) - set(modern))
        retention[label] = {'commit': commit, 'count': len(names), 'missing': missing, 'identifiers': sorted(names)}
        assert not missing
    untracked = subprocess.check_output(['git', 'ls-files', '--others', '--exclude-standard', '--', 'Sources', 'Tests', 'docs'], cwd=ROOT, env=ENV).decode().splitlines()
    whitespace = [f'{relative}:{number}' for relative in untracked if Path(relative).suffix in ['.swift', '.md']
                  for number, line in enumerate((ROOT / relative).read_text().splitlines(), 1) if line.rstrip() != line]
    assert not whitespace
    summary = {'discovered': len(modern), 'executed': len(executed), 'identifiers': modern,
               'retention': retention, 'untracked_inputs': untracked, 'untracked_whitespace': whitespace}
    (OUT / 'discovery-retention.json').write_text(json.dumps(summary, indent=2) + '\n')
    print('DISCOVERED_EXECUTED=' + str(len(modern)), flush=True)
    print('RETENTION_COUNTS=' + json.dumps({k: v['count'] for k, v in retention.items()}), flush=True)
print('ALL_GATES_PASS=true\n[exit code: 0]', flush=True)
