from pathlib import Path
from datetime import datetime, timezone
import hashlib
import json
import re
import stat
import subprocess

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r1'
assert Path.cwd() == ROOT
manifest = OUT / 'frozen-sha256.json'
assert not manifest.exists()
after = json.loads((OUT / 'after.json').read_text())
for item in after['changed_or_untracked_and_authority'] + after['preservation_files']:
    path = ROOT / item['path']
    assert hashlib.sha256(path.read_bytes()).hexdigest() == item['sha256'], item['path']
    assert format(stat.S_IMODE(path.stat().st_mode), '04o') == item['mode'], item['path']
for key, args in [('unstaged_diff_sha256', ['git', 'diff', '--binary', '--no-ext-diff']), ('staged_diff_sha256', ['git', 'diff', '--cached', '--binary', '--no-ext-diff'])]:
    assert hashlib.sha256(subprocess.check_output(args, cwd=ROOT)).hexdigest() == after[key]
assert subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT).decode().strip() == after['HEAD']
report = (OUT / 'integration.md').read_text()
links = re.findall(r'\]\(<([^>]+)>\)', report)
for destination in links:
    name, _, anchor = destination.partition('#')
    path = ROOT / name
    if path == manifest:
        continue
    assert path.is_file(), destination
    if anchor:
        numbers = [int(value) for value in re.findall(r'L(\d+)', anchor)]
        assert numbers and min(numbers) > 0 and max(numbers) <= len(path.read_text().splitlines()), destination

# Inventory was enumerated with the glob tool; exclude only generated SwiftPM caches.
top = '''snapshot.py before.json before-staged.diff before-unstaged.diff safety-audit.md gates.py
worktree.log versions.log state-validation.log build.log discovery-prescribed.log discovery-modern.log
main-page-view.log ready-hint-exact.log window-lifecycle.log main-page-runtime.log main-page-state.log
provider-connection.log dictation-feedback.log recording-meter.log launch-at-login.log app-config.log
vertex-auth.log dictation-controller.log full-regression.log gate-results.json retention.json integration.py
ReviewFixtures.swift ReviewIntegration.swift verify-evidence.py after.json after-staged.diff after-unstaged.diff
after-snapshot.log after-worktree.log diff-check.log staged-diff-check.log verified-summary.json integration.md freeze.py'''.split()
files = [OUT / name for name in top]
for attempt in (1, 2, 3):
    names = ['ReviewFixtures.swift', 'ReviewIntegration.swift', 'compile.log']
    if attempt > 1:
        names += ['review-integration', 'execution.log', 'integration-diagnostics.log', 'integration-result.json', 'synthetic-setup-gemini-advanced-minimum.png', 'synthetic-setup-gemini-ready.png', 'synthetic-recording-hud.png']
    files += [OUT / f'attempt-{attempt}' / name for name in names]
files += [OUT / 'fixtures' / name for name in json.loads((OUT / 'verified-summary.json').read_text())['remaining_fixture_children']]
records = []
for path in sorted(files):
    assert path.is_file() and path.resolve().is_relative_to(OUT.resolve()), path
    records.append({'path': str(path.relative_to(ROOT)), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest(), 'bytes': path.stat().st_size, 'mode': format(stat.S_IMODE(path.stat().st_mode), '04o')})
value = {'verdict': 'FAIL', 'created_at': datetime.now(timezone.utc).isoformat(), 'HEAD': after['HEAD'], 'report_links_checked': len(links), 'artifact_count': len(records), 'artifacts': records}
manifest.write_text(json.dumps(value, indent=2) + '\n')
readback = json.loads(manifest.read_text())
assert readback == value
for record in readback['artifacts']:
    assert hashlib.sha256((ROOT / record['path']).read_bytes()).hexdigest() == record['sha256']
print('final source hashes/modes and diff/HEAD: unchanged')
print('report links and line ranges checked:', len(links))
print('frozen artifacts:', len(records))
print('report SHA256:', hashlib.sha256((OUT / 'integration.md').read_bytes()).hexdigest())
print('manifest SHA256:', hashlib.sha256(manifest.read_bytes()).hexdigest())
print('[exit code: 0]')
