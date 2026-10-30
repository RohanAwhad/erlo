from __future__ import annotations

import hashlib
import json
import os
import plistlib
import shutil
import subprocess
import uuid
from pathlib import Path
from typing import Any

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
OWN = ROOT / 'logs/hai-build-loop/INT-009/live-validation/preflight'
SOURCE = ROOT / 'logs/hai-build-loop/INT-009/m3-review-r1/final/build/arm64-apple-macosx/release/Echo'
assert OWN.resolve(strict=True).is_relative_to(ROOT / 'logs')
assert SOURCE.is_file() and not SOURCE.is_symlink()
os.umask(0o077)
run = OWN / ('run-' + uuid.uuid4().hex[:12])
assert not run.exists()
run.mkdir(mode=0o700)
profile, temporary = run / 'profile', run / 'tmp'
profile.mkdir(mode=0o700)
temporary.mkdir(mode=0o700)
module_cache = run / 'module-cache'
module_cache.mkdir(mode=0o700)
app = run / 'Echo INT-009 Live.app'
macos = app / 'Contents/MacOS'
macos.mkdir(parents=True, mode=0o700)
executable = macos / 'Echo'
assert executable.resolve().is_relative_to(run.resolve()) and not executable.exists()
source_sha = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
shutil.copy2(SOURCE, executable)
copy_sha = hashlib.sha256(executable.read_bytes()).hexdigest()
assert source_sha == copy_sha
bundle_id = 'com.echo.int009.live.r' + uuid.uuid4().hex[:10]
info: dict[str, Any] = {
    'CFBundleExecutable': 'Echo', 'CFBundleIdentifier': bundle_id,
    'CFBundlePackageType': 'APPL', 'CFBundleName': 'Echo INT009 Live',
    'CFBundleDisplayName': 'Echo INT009 Live', 'CFBundleInfoDictionaryVersion': '6.0',
    'CFBundleVersion': '1', 'CFBundleShortVersionString': '0.0.1',
    'LSMinimumSystemVersion': '13.0',
    'NSMicrophoneUsageDescription': 'Temporary INT-009 validation app. Microphone is used only for an explicitly approved short dictation check.',
}
with (app / 'Contents/Info.plist').open('xb') as output:
    plistlib.dump(info, output, sort_keys=True)
config = profile / 'Library/Application Support/Echo/config.json'
config.parent.mkdir(parents=True, mode=0o700)
with config.open('x') as output:
    json.dump({'transcription_provider': 'openai', 'launch_at_login': False}, output)
    output.write('\n')
for name in ('.zshenv', '.zprofile', '.zshrc'):
    (profile / name).touch(mode=0o600, exist_ok=False)
env: dict[str, str] = {
    'PATH': '/usr/bin:/bin:/usr/sbin:/sbin', 'HOME': str(profile),
    'CFFIXED_USER_HOME': str(profile), 'TMPDIR': str(temporary) + '/',
    'LANG': 'en_US.UTF-8', 'LC_ALL': 'en_US.UTF-8',
    'CLANG_MODULE_CACHE_PATH': str(module_cache),
    'SWIFTPM_MODULECACHE_OVERRIDE': str(module_cache),
}
results: list[dict[str, Any]] = []

def execute(name: str, argv: list[str]) -> None:
    path = OWN / (name + '.log')
    with path.open('x') as output:
        output.write('ARGV_JSON=' + json.dumps(argv) + '\nCWD=' + str(ROOT) + '\n')
        output.write('ENV_NAMES=' + json.dumps(sorted(env)) + '\n')
        output.flush()
        result = subprocess.run(argv, cwd=ROOT, env=env, stdout=output, stderr=subprocess.STDOUT)
        output.write(f'\n[exit code: {result.returncode}]\n')
    results.append({'name': name, 'argv': argv, 'exit': result.returncode, 'log': str(path.relative_to(ROOT))})
    print(f'{name}: exit={result.returncode}', flush=True)
    assert result.returncode == 0, f'Preflight failed; inspect {path}. No app launch is permitted.'

execute('plist', ['/usr/bin/plutil', '-lint', str(app / 'Contents/Info.plist')])
execute('sign-owned-wrapper', ['/usr/bin/codesign', '--force', '--sign', '-', '--identifier', bundle_id, str(app)])
execute('verify-owned-wrapper', ['/usr/bin/codesign', '--verify', '--strict', '--verbose=2', str(app)])
execute('signature', ['/usr/bin/codesign', '-d', '--verbose=4', str(app)])
probe = run / 'path-probe'
execute('compile-path-probe', ['/usr/bin/swiftc', '-module-cache-path', str(module_cache), str(OWN / 'PathProbe.swift'), '-o', str(probe)])
execute('path-confinement', [str(probe), str(profile), str(temporary), str(app)])
metadata: dict[str, Any] = {
    'run_root': str(run), 'profile': str(profile), 'temporary': str(temporary),
    'app': str(app), 'executable': str(executable), 'bundle_id': bundle_id,
    'source_binary': str(SOURCE.relative_to(ROOT)), 'source_binary_sha256': source_sha,
    'pre_sign_copy_sha256': copy_sha,
    'post_sign_executable_sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
    'source_review_report_sha256': '30553aeacda798d6b2f8eb3e0bac55dcd22cee2f095d83cc21dfeeaf9d389349',
    'app_launched': False, 'personal_credentials_read': False, 'environment': env, 'commands': results,
}
with (OWN / 'workspace.json').open('x') as output:
    json.dump(metadata, output, indent=2)
    output.write('\n')
print('PASS: isolated profile and distinct-ID current release wrapper prepared; no Echo launch or live I/O.', flush=True)
