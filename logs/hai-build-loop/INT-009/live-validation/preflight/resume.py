from __future__ import annotations

import hashlib
import json
import subprocess
from pathlib import Path
from typing import Any

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
OWN = ROOT / 'logs/hai-build-loop/INT-009/live-validation/preflight'
arguments = json.loads((OWN / 'path-confinement.log').read_text().splitlines()[0].removeprefix('ARGV_JSON='))
run, profile, temporary, app = Path(arguments[0]).parent, Path(arguments[1]), Path(arguments[2]), Path(arguments[3])
assert run.resolve(strict=True).is_relative_to(OWN.resolve(strict=True))
assert all(path.resolve(strict=True).is_relative_to(run.resolve()) for path in (profile, temporary, app))
env: dict[str, str] = {'PATH': '/usr/bin:/bin:/usr/sbin:/sbin', 'HOME': str(profile), 'CFFIXED_USER_HOME': str(profile), 'TMPDIR': str(temporary) + '/', 'LANG': 'en_US.UTF-8', 'LC_ALL': 'en_US.UTF-8', 'CLANG_MODULE_CACHE_PATH': str(run / 'module-cache'), 'SWIFTPM_MODULECACHE_OVERRIDE': str(run / 'module-cache')}
native_temporary = json.loads((OWN / 'temp-diagnostic.json').read_text())['nsTemporary']
commands: list[tuple[str, list[str]]] = [
    ('compile-path-probe-v2', ['/usr/bin/swiftc', '-module-cache-path', str(run / 'module-cache'), str(OWN / 'PathProbe-v2.swift'), '-o', str(run / 'path-probe-v2')]),
    ('path-confinement-v2', [str(run / 'path-probe-v2'), str(profile), str(temporary), str(app), native_temporary]),
]
for name, argv in commands:
    with (OWN / (name + '.log')).open('x') as output:
        output.write('ARGV_JSON=' + json.dumps(argv) + '\nCWD=' + str(ROOT) + '\nENV_NAMES=' + json.dumps(sorted(env)) + '\n')
        output.flush()
        result = subprocess.run(argv, cwd=ROOT, env=env, stdout=output, stderr=subprocess.STDOUT)
        output.write(f'\n[exit code: {result.returncode}]\n')
    assert result.returncode == 0, name
    print(f'{name}: exit=0', flush=True)
source = ROOT / 'logs/hai-build-loop/INT-009/m3-review-r1/final/build/arm64-apple-macosx/release/Echo'
executable = app / 'Contents/MacOS/Echo'
import plistlib
info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
metadata: dict[str, Any] = {
    'run_root': str(run), 'profile': str(profile), 'temporary': str(temporary),
    'native_temporary': native_temporary, 'temporary_policy': 'Verified user-private Darwin temp; only app-owned UUID recordings, never broad deletion.',
    'app': str(app), 'executable': str(executable), 'bundle_id': info['CFBundleIdentifier'],
    'source_binary': str(source.relative_to(ROOT)), 'source_binary_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
    'pre_sign_copy_equality_asserted': True,
    'copy_assertion_evidence': 'prepare.py:31-35, preceding successful signing steps in driver.log',
    'post_sign_executable_sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
    'source_review_report_sha256': '30553aeacda798d6b2f8eb3e0bac55dcd22cee2f095d83cc21dfeeaf9d389349',
    'environment': env, 'app_launched': False, 'personal_credentials_read': False,
}
with (OWN / 'workspace.json').open('x') as output:
    json.dump(metadata, output, indent=2)
    output.write('\n')
print('PASS: private home/config/auth/profile/log isolation and native temp ownership verified; no Echo launch.', flush=True)
