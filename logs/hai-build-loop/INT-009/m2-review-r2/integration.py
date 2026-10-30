from pathlib import Path
import hashlib
import json
import os
import subprocess
import sys

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
OUT = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r2'
GATE = OUT / 'gates-attempt-2'
BUILD = GATE / 'fresh-build/arm64-apple-macosx/debug'
assert OUT.resolve(strict=True) == OUT
assert BUILD.resolve(strict=True).is_relative_to(OUT)
name = sys.argv[1]
assert name.startswith('attempt-') and '/' not in name and '..' not in name
attempt = OUT / name
assert not attempt.exists(), 'Previous attempts remain immutable'
results = json.loads((GATE / 'gate-results.json').read_text())
assert len(results) == 20 and all(row['exit'] == 0 for row in results)
assert next(row for row in results if row['name'] == 'full-regression')['executed'] == 240
attempt.mkdir()
env = {key: os.environ[key] for key in ['PATH', 'LANG', 'LC_ALL', 'DEVELOPER_DIR', 'SDKROOT', 'TERM'] if key in os.environ}
env.update(json.loads((GATE / 'execution-environment.json').read_text())['isolation'])
env['REVIEW_ATTEMPT_NAME'] = name
env['PWD'] = str(ROOT)
sources = [OUT / name for name in ['ReviewFixtures.swift', 'ReviewIntegration.swift', 'ReviewEdges.swift']]
for source in sources:
    with (attempt / source.name).open('xb') as output:
        output.write(source.read_bytes())
objects = (BUILD / 'Echo.product/Objects.LinkFileList').read_text().splitlines()
assert len(objects) == 20
for path in objects:
    assert Path(path).is_file() and Path(path).resolve(strict=True).is_relative_to(BUILD)
with (attempt / 'linked-objects.json').open('x') as output:
    json.dump({str(Path(path).relative_to(OUT)): hashlib.sha256(Path(path).read_bytes()).hexdigest() for path in objects}, output, indent=2)
argv = ['swiftc', '-swift-version', '6', '-target', 'arm64-apple-macosx13.0', '-parse-as-library', '-g', '-module-name', 'M2RoundTwoIntegration', '-module-cache-path', str(GATE / 'module-cache'), '-I', str(BUILD / 'Modules'), *map(str, sources), *objects, '-o', str(attempt / 'review-integration')]

def run(label, argv):
    with (attempt / (label + '.log')).open('x') as log:
        log.write('ARGV_JSON=' + json.dumps(argv) + '\nCWD=' + str(ROOT) + '\n')
        log.write('ENV_NAMES=' + json.dumps(sorted(env)) + '\n')
        log.write('ISOLATION=' + json.dumps({key: value for key, value in env.items() if str(OUT) in value or key == 'REVIEW_ATTEMPT_NAME'}) + '\n')
        log.write('SOURCE_SHA256=' + json.dumps({source.name: hashlib.sha256(source.read_bytes()).hexdigest() for source in sources}) + '\n')
        log.flush()
        process = subprocess.run(argv, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT)
        log.write(f'\n[exit code: {process.returncode}]\n')
    print(f'{label} [exit code: {process.returncode}]', flush=True)
    return process.returncode

code = run('compile', argv)
if code == 0:
    code = run('execution', [str(attempt / 'review-integration')])
print(f'[exit code: {code}]', flush=True)
sys.exit(code)
