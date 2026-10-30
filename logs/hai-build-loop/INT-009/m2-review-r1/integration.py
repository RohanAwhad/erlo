from pathlib import Path
import hashlib
import json
import os
import subprocess
import sys

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r1'
BUILD = OUT / 'fresh-build/arm64-apple-macosx/debug'
name = sys.argv[1]
assert name.startswith('attempt-') and '/' not in name and '..' not in name
attempt = OUT / name
assert not attempt.exists(), 'Preserve previous attempts unchanged'
attempt.mkdir()
env = dict(os.environ)
env['ECHO_TEST_ROOT'] = str(OUT / 'fixtures')
env['SWIFTPM_BUILD_DIR'] = str(OUT / 'fresh-build')
env['REVIEW_ATTEMPT_NAME'] = name
sources = [OUT / 'ReviewFixtures.swift', OUT / 'ReviewIntegration.swift']
for source in sources:
    (attempt / source.name).write_bytes(source.read_bytes())
objects = (BUILD / 'Echo.product/Objects.LinkFileList').read_text().splitlines()
assert len(objects) == 20 and all(Path(path).is_file() for path in objects)
command = ['swiftc', '-swift-version', '6', '-target', 'arm64-apple-macosx13.0', '-parse-as-library', '-g', '-module-name', 'M2ReviewIntegration', '-I', str(BUILD / 'Modules'), *map(str, sources), *objects, '-o', str(attempt / 'review-integration')]

def run(label, argv):
    with (attempt / (label + '.log')).open('x') as log:
        log.write('ARGV_JSON=' + json.dumps(argv) + '\n')
        log.write('CWD=' + str(ROOT) + '\n')
        log.write('ENV_NAMES=' + json.dumps(sorted(env)) + '\n')
        log.write('ISOLATION=' + json.dumps({k: env[k] for k in ('ECHO_TEST_ROOT', 'SWIFTPM_BUILD_DIR', 'REVIEW_ATTEMPT_NAME')}) + '\n')
        log.write('SOURCE_SHA256=' + json.dumps({p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in sources}) + '\n')
        log.flush()
        process = subprocess.run(argv, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT)
        log.write(f'\n[exit code: {process.returncode}]\n')
    print(label + ' [exit code: ' + str(process.returncode) + ']', flush=True)
    return process.returncode

code = run('compile', command)
if code == 0:
    code = run('execution', [str(attempt / 'review-integration')])
print('[exit code: ' + str(code) + ']', flush=True)
sys.exit(code)
