from pathlib import Path
import hashlib
import json
import re
import stat
import subprocess

ROOT = Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page').resolve(strict=True)
OWN = ROOT / 'logs/hai-build-loop/INT-009/m2-review-r2'
GATE = OWN / 'gates-attempt-2'
assert OWN.resolve(strict=True) == OWN

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def write_new(name, text):
    with (OWN / name).open('x') as output:
        output.write(text)

def link(label, path, first=None, last=None):
    path = Path(path)
    target = path if path.is_absolute() else ROOT / path
    suffix = '' if first is None else f'#L{first}' + (f'-L{last}' if last is not None else '')
    return f'[{label}](<{target}{suffix}>)'

def own(label, path, first=None, last=None):
    return link(label, OWN / path, first, last)

def ev(first, last, label='native integration'):
    return own(f'{label}:{first}–{last}', 'attempt-2/execution.log', first, last)

before = json.loads((OWN / 'before-snapshot.json').read_text())
after = json.loads((OWN / 'after-snapshot.json').read_text())
assert before == after
for name, value in before['files'].items():
    path = ROOT / name
    assert path.resolve(strict=True).is_relative_to(ROOT) and not path.is_symlink()
    assert sha(path) == value['sha256']
    assert format(stat.S_IMODE(path.stat().st_mode), '04o') == value['mode']
status = subprocess.run(['git', 'status', '--short'], cwd=ROOT, capture_output=True, check=True).stdout.decode()
assert status == before['status']
assert sha(OWN / 'before-snapshot.json') == sha(OWN / 'after-snapshot.json')
gates = json.loads((GATE / 'gate-results.json').read_text())
assert len(gates) == 20 and all(row['exit'] == 0 for row in gates)
for row in gates:
    assert sha(GATE / (row['name'] + '.log')) == row['raw_sha256']
    if row['executed']: assert row['executed'] == row['passed']
retention = json.loads((GATE / 'retention.json').read_text())
for key, expected in [('original', 115), ('accepted_m1', 206), ('prior_m2', 232)]:
    assert retention[key]['baseline_count'] == retention[key]['retained'] == expected
    assert retention[key]['missing'] == []
assert retention['current']['discovered'] == 240
for name, count in [('attempt-1', 291), ('attempt-2', 311)]:
    result = json.loads((OWN / name / 'integration-result.json').read_text())
    raw = (OWN / name / 'execution.log').read_text()
    assert result['checks'] == count and result['failures'] == []
    assert len(re.findall(r'^PASS CHECK ', raw, re.MULTILINE)) == count
    assert not re.search(r'^FAIL', raw, re.MULTILINE)
    assert raw.rstrip().endswith('[exit code: 0]')
    compile_log = (OWN / name / 'compile.log').read_text()
    hashes = json.loads(next(line.split('=', 1)[1] for line in compile_log.splitlines() if line.startswith('SOURCE_SHA256=')))
    for source, digest in hashes.items(): assert sha(OWN / name / source) == digest
    if name == 'attempt-2':
        for source, digest in hashes.items(): assert sha(OWN / source) == digest
assert (OWN / 'attempt-1/linked-objects.json').read_bytes() == (OWN / 'attempt-2/linked-objects.json').read_bytes()
for relative, digest in json.loads((OWN / 'attempt-2/linked-objects.json').read_text()).items():
    assert sha(OWN / relative) == digest

excluded = {'artifact-manifest.json', 'integration.md', 'final-verification.json', 'finalize.log'}
artifacts = {}
for directory in [OWN, GATE, OWN / 'attempt-1', OWN / 'attempt-2', OWN / 'fixtures']:
    for path in sorted(directory.iterdir()):
        if path.is_file() and not path.is_symlink() and path.name not in excluded:
            assert path.resolve(strict=True).is_relative_to(OWN)
            artifacts[str(path.relative_to(OWN))] = {'sha256': sha(path), 'bytes': path.stat().st_size}
manifest = {'policy': 'Only root evidence, direct gate/attempt artifacts and 12 retained fixture logs/images; no recursive cache/build inventory. Report/final verification/log are excluded to avoid circular hashes.', 'artifacts': artifacts}
write_new('artifact-manifest.json', json.dumps(manifest, indent=2, sort_keys=True) + '\n')
manifest_sha = sha(OWN / 'artifact-manifest.json')

mapping = {
    'main-page-view': 'T-006', 'ready-hint-exact': 'T-012 exact method', 'window-lifecycle': 'T-008',
    'main-page-runtime': 'Additional production runner', 'main-page-state': 'T-001',
    'provider-connection': 'T-002/003', 'dictation-feedback': 'T-004', 'recording-meter': 'T-005',
    'launch-at-login': 'T-007', 'app-config': 'T-001/preservation', 'vertex-auth': 'T-003',
    'dictation-controller': 'T-004/preservation', 'full-regression': 'T-010/M1 retention',
}
rows = []
for row in gates:
    if not row['executed']: continue
    raw = (GATE / (row['name'] + '.log')).read_text().splitlines()
    total = next(i for i, line in enumerate(raw, 1) if re.search(r'Executed ' + str(row['executed']) + r' tests?, with 0 failures', line))
    tail = len(raw)
    command = ' '.join(row['prescribed_argv'])
    rows.append(f"| {mapping[row['name']]} | `{command}` | {row['executed']} / 0 | {link('raw result', GATE / (row['name'] + '.log'), total, tail)} |")
gate_table = '\n'.join(rows)

report = f'''# INT-009 — M2 independent build review, round 2

**Verdict: PASS**

- M2 offline acceptance only. **0 CODE_BLOCKER, 0 SPEC_CHANGE_REQUESTED, 0 HAI_CHANGE_REQUESTED, 0 WARN; 1 optional NIT.** Prior C001, C002 and W001 are closed by fresh reproductions, not by the builder's report.
- Fresh debug build; both discovery commands found **240** tests; every required filter was nonzero and green; full suite **240 passed / 0 failures**. Reviewer-owned compiled integration: **291/0**, then **311/0** after adding lifecycle cases. {own('component completion', 'gates-attempt-2/driver.log', 21, 23)}; {own('full suite', 'gates-attempt-2/full-regression.log', 563, 594)}; {own('first integration', 'attempt-1/execution.log', 1193, 1196)}; {ev(1287, 1290, 'second integration')}.
- **MV-001..006 remain NOT RUN for physical/live acceptance.** Offline native controls, true implementation adapters and injected boundaries are the evidence here. No product/spec/state/checkpoint edits, delegation, commit or push.

## 1. Authority and exact frozen snapshot

- Execution root: `{ROOT}`. Branch `hai/INT-009-main-page`; base `6383933dd67055179ee30df315dbdf65ddbb3b18`; accepted M1 HEAD `{before['head']}`. Owner session `session-1cc5b908-5351-4702-bc4f-c77e9f208886`.
- Canonical approval is {link('spec-approved.json', 'logs/hai-build-loop/INT-009/spec-approved.json', 1, 16)} and the independent {link('spec review', 'logs/hai-build-loop/INT-009/spec-review-r1.md')}. The draft's historical pending header is not a new lack of approval. DEC-043 replaces the reference image's Start button with non-actionable guidance; DEC-034 removes only Speak UI from these surfaces. {link('state decisions', '.hai/state.yaml', 651, 673)}.
- {link('state.yaml', '.hai/state.yaml')} SHA256 `{before['files']['.hai/state.yaml']['sha256']}`; captured-through `14949c9f-d950-4978-972f-23aab682bf3a`.
- {link('spec.md', 'spec.md')} SHA256 `{before['files']['spec.md']['sha256']}`.
- {own('before snapshot', 'before-snapshot.json')} and {own('after snapshot', 'after-snapshot.json')} are byte-identical, SHA256 `{sha(OWN / 'before-snapshot.json')}`. They inventory **82** source/test/docs/config/authority/approval/checkpoint files, including all five untracked production/test additions, file modes, HEAD, branch, status and diff hashes. {own('equality result', 'after-capture.log', 1, 4)}.
- Tracked HEAD diff SHA256 `{before['head_diff_sha256']}`; staged diff is empty. Full {own('tracked patch', 'before-tracked.diff')} and the untracked-file hashes are retained, not inferred from HEAD alone.
- Worktree verification returned `source_changes: []` before and after. {own('initial isolation', 'before-worktree.log', 13, 23)}; {own('final isolation', 'after-worktree.log', 13, 23)}. The verifier's historical source-root state hash is **not** substituted for the execution-tree authority hash above.

## 2. Findings and prior-failure disposition

| ID / category | Disposition | Independently verified evidence |
|---|---|---|
| C001 / prior CODE_BLOCKER | **Closed.** Native Quit revokes admission in its synchronous callback turn. Queued Test, login registration, Grant and output effects never enter their I/O boundaries; termination is still deferred. | {link('AppDelegate:95–107', 'Sources/superwhisper/AppDelegate.swift', 95, 107)}; {link('runtime admission/drain:336–390', 'Sources/superwhisper/MainPageRuntime.swift', 336, 390)}; {ev(510, 534)}. |
| C002 / prior CODE_BLOCKER | **Closed.** Test's saved-settings observation reconciles idle ownership before HTTP suspension. New provider, key and model are used by the next actual dictation; missing/invalid settings block stale starts. Busy work remains pinned and no rejected down is replayed. | {link('runtime:136–151', 'Sources/superwhisper/MainPageRuntime.swift', 136, 151)}; {link('replacement:214–266', 'Sources/superwhisper/MainPageRuntime.swift', 214, 266)}; {ev(535, 575)}; {ev(906, 1008)}. |
| W001 / prior WARN | **Closed.** Actual title and subtitle native frames are centered, not just a centered parent container: 320 at width 640 and 350 at width 700, OpenAI/Gemini × blocked/ready. | {link('heading:287–293', 'Sources/superwhisper/UI/EchoWindowController.swift', 287, 293)}; {link('supported full-width stack:411–422', 'Sources/superwhisper/UI/EchoWindowController.swift', 411, 422)}; {ev(576, 726, 'eight-state geometry matrix')}. |
| N001 / NIT, low | Optional documentation literal polish, no M2 correctness/gate impact. The diagnostic example says `status=authorized`; this source emits `status=granted`. Suggested owner: lead during M3 documentation reconciliation. No human review or spec change needed. | {link('SETUP:187–193', 'docs/SETUP.md', 187, 193)} versus {link('live diagnostics:505–508', 'Sources/superwhisper/MainPageRuntime.swift', 505, 508)} and {link('permission text:30–35', 'Sources/superwhisper/AppState.swift', 30, 35)}. Both words describe a granted permission; the documented action/guidance remains correct. |

No unresolved product warning was hidden as a manual limitation. N001 is a sample-output spelling nit, not a changed permission contract or a waived failure.

### Additional cancellation/race challenges

- **Consumer returned before actor shutdown was scheduled:** release a held actual-parser result from the real retirement render, twice via native Quit and twice via native Refresh with microphone loss. Cancellation is already observable; the real owned file is removed; no output or generation/HUD resurrection; Quit replies after cleanup. {ev(727, 859)}. The source cancels down/release tasks before detaching/rendering and checks cancellation only **after** consumer-file cleanup: {link('runtime:223–239', 'Sources/superwhisper/MainPageRuntime.swift', 223, 239)}, {link('actor:425–429', 'Sources/superwhisper/DictationController.swift', 425, 429)}.
- **Cancellation without any shutdown call:** cancelled key-down/up entry cannot start/consume; a cancelled held consumer returns and removes its file before the test invokes shutdown at all. An already-cancelled shutdown task still retires the actor. {ev(876, 905)}; {link('actor shutdown:461–476', 'Sources/superwhisper/DictationController.swift', 461, 476)}.
- **Queued native key tasks and active recording:** same-turn down/up→Quit never starts a recorder; Quit during recording hides HUD synchronously, stops once, removes the non-consumed file and replies once. {ev(860, 875)}; {ev(1193, 1217)}.
- **Previously retired consumers, plural:** after microphone-loss retirement, permission recovery installs a second generation while the first consumer is held. Quit cannot reply after only one consumer returns; both files are removed before the one reply, with zero late output. {ev(1237, 1286)}. The earlier single-retired-consumer case also passes: {ev(476, 509)}.
- **Late Test after Quit:** pre-existing metadata work may finish, but cannot restore Connected, install an actor, register default login or emit output. {ev(1218, 1236)}. Repeated Test/preflight/postflight supersession and ADC-file mutation also passed: {ev(268, 363)}.
- **Suspected HUD-width issue was tested, not asserted as a defect:** although its stack requests `.width`, actual native waveform bounds are **398×48**, all five visible elements have positive contained frames, and changing actor meter samples reach the view. {ev(417, 432)}. No invented equal-card-width or pixel-perfect gate.

## 3. Independently executed gates

- Toolchain: Apple Swift **6.2.3**, arm64 host; integration target macOS 13. {own('version evidence', 'gates-attempt-2/versions.log', 6, 9)}; {own('integration compile argv/source hashes', 'attempt-2/compile.log', 1, 7)}.
- Each raw log records prescribed argv, actual argv, explicit execution cwd, inherited environment **names**, owned isolation paths and exit status. Only safety/path flags were added to SwiftPM: dedicated scratch/cache/config/security/module-cache, no keychain/netrc; no changed test filter or product feature flag. {own('gate runner', 'gates-retry.py')}; {own('all command records', 'gates-attempt-2/gate-results.json')}.
- State validation: **10 intents, 43 decisions, 6 instructions, 13 research, 6 assumptions, 5 observations, 3 unapproved actions, 44 evidence, 1 open question**; exit 0. {own('validator result', 'gates-attempt-2/state-validation.log', 10, 14)}.
- `swift build`: exit 0. {own('fresh debug build', 'gates-attempt-2/build.log', 34, 36)}. Both `swift test --list-tests` and `swift test list`: **240** discovered, exits 0. {own('discovery counts', 'gates-attempt-2/gate-results.json', 74, 129)}. The prescribed old option's deprecation warning is tooling-only; the modern form also ran.

| Gate | Prescribed command | Executed / failures | Exact evidence |
|---|---|---:|---|
{gate_table}

- Tracked and staged whitespace checks exit 0; in-scope untracked whitespace list is empty. {own('tracked', 'gates-attempt-2/tracked-whitespace.log', 1, 7)}; {own('staged', 'gates-attempt-2/staged-whitespace.log', 1, 7)}; {own('untracked', 'gates-attempt-2/untracked-whitespace.json', 1, 10)}.
- **Retention derived independently:** original **115/115**, accepted M1 **206/206**, prior M2 **232/232**, current **240**. Original/M1 identifiers were derived from the actual commits; prior-M2 discovery was used only as the historical identifier set, not as present PASS evidence. {own('retention summary', 'gates-attempt-2/driver.log', 21, 23)}; {own('full identifier sets', 'gates-attempt-2/retention.json')}.
- All **24** accepted-M1 test/fixture files are byte-for-byte unchanged. Revision tests are additive; no removed assertion/test declaration, new skip/expected-failure/wall-clock test control, catch block, CI/package/script/reference-image/runbook/Speak-spec change. Direct test-content review accompanied these mechanical checks. {own('integrity result', 'integrity-attempt-2.log', 1, 4)}; {own('scope and file hashes', 'scope-and-integrity.json', 1, 53)}; {link('revision-only diff', 'logs/hai-build-loop/INT-009/m2-builder-revision/revision-only.diff', 169, 554)}.

## 4. Reviewer-owned integration and true I/O boundaries

- Actual path: **native delegate/control → MainPageRuntime → AppStore/reducer/effects → production validator/auth/login/dictation/transcriber → existing native setup/HUD**. {link('composition:44–83', 'Sources/superwhisper/AppDelegate.swift', 44, 83)}. No parallel coordinator or final-connected boolean replaced this flow.
- {own('fixture implementation', 'ReviewFixtures.swift')} supplies actual AppConfig persistence in unique owned directories, real ProviderConnection and VertexTokenProvider, actual LoginItemAdapter with OS spies, real DictationController/OpenAI/Vertex transcribers and TextPaster decisions. Only transport, filesystem location, recorder/meter/clock, permission/monitor, output, login OS, Service registration, presentation and termination I/O are injected.
- {own('native scenarios', 'ReviewIntegration.swift')} and {own('round-2 edge scenarios', 'ReviewEdges.swift')} were compiled against this review's **20 freshly built production objects**. Both attempts retain exact source copies, compiler command, object hashes, raw stdout/stderr, diagnostic sink, JSON result and binary. {own('compile/object identities', 'attempt-2/linked-objects.json')}; {own('runner', 'integration.py')}.
- The older reviewer driver was read only as a reproduction seed. Both new runs used new round-2 credential/model/project values and fresh UUID fixture directories; the second run added active-recording Quit, post-Quit Test and two-generation drain cases. The immutable first run remains **291/0**, latest **311/0**; neither is an XCTest count nor physical acceptance.
- Callback/task ordering uses checked continuations, not polling or sleep. A 90-second timer is only a fail-fast watchdog. Actual delegate Quit and native permission Refresh release held consumers inside the synchronous retirement render; a separate actor cancellation test establishes safety even before shutdown is invoked.
- Successful fake output proves **spies**, not clipboard mutation or insertion into another app. Expected 503/empty/fallback diagnostics were read and matched the injected scenarios, not ignored as unexplained errors. {own('output/failure diagnostic sink', 'attempt-2/integration-diagnostics.log', 61, 89)}; {ev(1052, 1192)}.

## 5. UC-001..011 trace

Each row combines component and integration evidence; physical/live substeps are expressly reserved below. The empty/missing-config state matrix is component evidence, not a claim that the standalone integration launched the user's real first-run app.

| Use case | Code / offline behavior | Executable evidence |
|---|---|---|
| UC-001 | Empty/missing-provider cannot Test or claim Connected; real setup construction, selected fields, long fixed-width key, native edit/save, no launch probe/default registration. {link('state tests:150–160', 'Tests/EchoTests/MainPageStateTests.swift', 150, 160)}; {link('setup construction:79–91', 'Sources/superwhisper/UI/EchoWindowController.swift', 79, 91)}. | T-001/006/010 above; {ev(7, 53)}; eight-state geometry matrix. |
| UC-002 | Saved settings go through actual OpenAI metadata and Vertex ADC/countTokens builders/parsers; receipt alone drives Connected and limited-proof copy. {link('request path:109–151', 'Sources/superwhisper/MainPageRuntime.swift', 109, 151)}. | T-002/003; {ev(28, 63)}. |
| UC-003 | Retryable HTTP/parse/timeout; config revision and ADC context reject stale responses; repeat taps coalesce; no post-Quit result acceptance. {link('postflight:275–285', 'Sources/superwhisper/MainPageRuntime.swift', 275, 285)}. | T-002/003; {ev(64, 87)}; {ev(268, 363)}; {ev(1218, 1236)}. |
| UC-004 | Actual actor sequence/meter/elapsed/pinned engine feed read-only HUD; only recording is shown; output closure fires after release. {link('HUD render:39–62', 'Sources/superwhisper/UI/RecordingHudController.swift', 39, 62)}. | T-004/005/006; {ev(373, 470)}. |
| UC-005 | Close is nontermination; Dock reuses retained setup even with HUD; synchronous admission retirement, asynchronous cleanup and one termination reply. {link('lifecycle:86–107', 'Sources/superwhisper/AppDelegate.swift', 86, 107)}. | T-008; {ev(373, 376)}; {ev(449, 452)}; {ev(476, 534)}; {ev(1193, 1286)}. |
| UC-006 | Same launch path presents retained setup; missing preference defaults once after current setup, persistence must succeed before register, refresh never repeats. {link('launch:72–83', 'Sources/superwhisper/AppDelegate.swift', 72, 83)}; {link('login effects:316–332', 'Sources/superwhisper/MainPageRuntime.swift', 316, 332)}. | T-007/008; {ev(148, 185)}. |
| UC-007 | Actual requested versus observed login UI; nil→Off, failure/retry, latest On→Off intent, approval, valid legacy adoption and foreign legacy isolation. {link('login presentation:195–234', 'Sources/superwhisper/UI/EchoWindowController.swift', 195, 234)}. | T-007; {ev(18, 25)}; {ev(186, 267)}; {ev(1009, 1051)}. Bare-executable/unavailable adapter checks are in the 38-test suite. |
| UC-008 | Busy session remains pinned; no replay; short/empty/error/fallback retained; cancellation cannot emit after retirement; owned consumer files cleaned before Quit reply. {link('runtime ordering:159–266', 'Sources/superwhisper/MainPageRuntime.swift', 159, 266)}; {link('actor cleanup:425–476', 'Sources/superwhisper/DictationController.swift', 425, 476)}. | T-004/005/010; {ev(727, 1008)}; {ev(1052, 1192)}; {ev(1237, 1286)}. Failed-start/missing-audio cases also pass component gates. |
| UC-009 | Grant/Advanced route to explicit effects; truthful setup is stricter than polling/clipboard runtime fallback; permission-loss retirement cannot leak output. {link('permission refresh:122–133', 'Sources/superwhisper/MainPageRuntime.swift', 122, 133)}. | T-001/006/010; {ev(88, 114)}; {ev(792, 859)}; {ev(1052, 1110)}. |
| UC-010 | No target/action on guidance; blocked→ready→blocked retains setup and clicking the text has no capture/close/output effect. {link('hint:350–354', 'Sources/superwhisper/UI/EchoWindowController.swift', 350, 354)}. | Exact T-012 **1/0**, T-006 **15/0**; {ev(19, 20)}; {ev(40, 42)}; geometry matrix uses real readiness transitions. |
| UC-011 | Setup and HUD have no Speak/Services-settings affordance; disclosure is not a third page and has no I/O until explicit actions. Existing Service/backend remains separate. {link('control wiring:51–76', 'Sources/superwhisper/AppDelegate.swift', 51, 76)}. | T-006; {ev(42, 42)}; {ev(93, 114)}; retained speech/menu regression suites within full **240/0**. |

## 6. Visual/layout and documentation audit

- Read the committed {link('setup reference', 'docs/ui-drafts/01-setup-view.png')} and {link('HUD reference', 'docs/ui-drafts/02-recording-hud.png')}. DEC-043, not the old rendered Start button, governs behavior.
- Native setup headings are centered in the actual document for all **8** width/provider/readiness combinations. Cards/controls stay within the scrollable document at 640/700 width and 560 height; vertical scrolling remains available, horizontal scrolling absent; the OpenAI key stays 460 points. {ev(576, 726)}. Font/spacing/card-width pixel identity was not invented as a gate.
- Native HUD has listening label, elapsed time, changing microphone-level history, pinned engine and release guidance. Flags are nonactivating/nonkey/nonmain; process-owned responder/content/presentation spies do not change on recording. {ev(417, 432)}; {link('panel restrictions:148–151', 'Sources/superwhisper/UI/RecordingHudController.swift', 148, 151)}.
- Visually inspected the synthetic {own('HUD PNG', 'attempt-1/synthetic-recording-hud.png')} and {own('640-point setup PNG', 'attempt-1/matrix-openai-640-blocked.png')}. Offscreen AppKit caching renders some standalone setup text as opaque blocks; that capture is **not** proof of production paint, text legibility or OS focus. W001 closure relies on native field text/alignment/frame assertions, not those cached glyphs. Cards and HUD are useful supplemental hierarchy evidence only.
- Independently compared {link('README', 'README.md', 7, 42)}, {link('login README', 'README.md', 104, 116)}, {link('setup lifecycle/permissions', 'docs/SETUP.md', 141, 204)}, {link('Test documentation', 'docs/SETUP.md', 210, 237)} and {link('agent guidance', 'AGENTS.md')} to the actual controls/factories. Setup/runtime distinction, limited API receipt, saved/draft behavior, desired/observed login, no third view/Start, close/Dock/Quit, explicit Advanced effects and bare/legacy limitations match. N001 is the sole optional literal polish noted above.
- {link('devlog:364–372', 'devlogs.md', 364, 372)} correctly records M2 as unaccepted **at that historical entry**, prior failure/revision work and pending formal M3/final reconciliation; it does not invalidate this new review. This reviewer did not rewrite it.

## 7. Safety, cleanup, attempts and evidence integrity

- Read code/test I/O before running gates. {own('pre-execution safety audit', 'safety-audit.md')}; {own('integration safety audit', 'integration-safety.md')}. Production live factories were inspected, not called. No actual app.run/activation, mic/TCC/hotkey capture, clipboard/event output, provider call, login registration/launchctl mutation, Service registration, installation, signing or restart. No personal config, ADC or profiles were used. Actual transport requests were consumed by the private URLProtocol without opening external sockets.
- Isolated process home/temp/cache and ECHO_TEST_ROOT are recorded in {own('environment record', 'gates-attempt-2/execution-environment.json')} and {own('integration environment', 'attempt-2/execution.log', 1, 5)}. The sole tsx local IPC socket remains under the owned temp root; it is not an external provider/network call.
- Each native fixture checked recorder stop/no visible window/no remaining audio, then verified its resolved owned parent/prefix before removal. Final inventory: **0 fixture directories; 0 config/ADC/profile/audio/plist files** remain. Retained fixture evidence is only **8 logs + 4 PNGs**; build caches/binaries/raw attempts are intentionally retained, not recursively inventoried. {own('cleanup inventory', 'cleanup.json', 1, 29)}; {own('cleanup/integrity result', 'integrity-attempt-2.log', 1, 4)}.
- Investigated and preserved every nonzero command:
  1. Initial state-validator launch: tsx Unix-socket path too long, no build/tests reached. {own('original failure', 'state-validation.log', 14, 31)}. Retry kept exact npm command and changed only TMPDIR spelling via {own('owned Node preload', 'owned-node-temp.mjs')}; same resolved owned directory, then all 20 commands passed.
  2. Mistyped integration runner path, Python exited 2 before opening/compiling/running anything. {own('launch error', 'integration-launch-error.log', 1, 8)}. Corrected invocation is the second successful **311/0** run.
  3. First static helper accidentally matched intentional production delay calls with a test-only no-sleep pattern. {own('original audit failure', 'integrity.log', 1, 5)}. {own('correctly scoped audit', 'integrity-attempt-2.py')} checks only test controls for that rule and passes; no product/test edits were made. These are reviewer tooling errors, not concealed product test failures.
- All **5** started background jobs were collected **after completion notifications**, never polled or waited on. No running job or delegated agent remains. {own('job/attempt ledger', 'execution-history.json', 1, 25)}.
- Compact {own('artifact SHA256 manifest', 'artifact-manifest.json')} contains **{len(artifacts)}** evidence files, SHA256 `{manifest_sha}`. It excludes recursive build/cache inventories and circular report/final-certificate hashes. Source snapshots, raw gate hashes, attempt source snapshots, linked objects and PASS counts were revalidated before assembling this report.

## 8. Residual manual/live verification and milestone boundary

| Check | Status | Residual / owner / disposition |
|---|---|---|
| MV-001 | **NOT RUN** for real app/physical UI | Offline controls, frame matrix, long key and hint checks passed; physical paste/navigation/full paint review requires separately authorized human app run. Owner: lead/human. |
| MV-002 | **NOT RUN** | No real microphone, external focused target, caret, multiple displays/Spaces or actual output. Native panel flags/spies are not global focus proof. Owner: human with separate authorization. |
| MV-003 | **NOT RUN** | Delegate close/Dock/Quit callbacks and fake monitor continuation passed; actual process/Dock/hotkey behavior needs physical app run. Owner: human. |
| MV-004 | **NOT RUN** | Fake permission mappings/buttons/guidance passed; no TCC grant/revoke/reset or real prompt/relaunch observation. Owner: human. |
| MV-005 | **NOT RUN** | Actual adapter logic/status/legacy decisions exercised with injected OS boundaries; no installed registration, approval, logout/restart/next login. Owner: human. |
| MV-006 | **NOT RUN** | Real request/auth/parse implementations exercised offline; no real OpenAI/Vertex credentials, availability, billing or service-side model check. Owner: human after explicit live-call approval. |

These residuals are expressly allowed by {link('spec manual boundary', 'spec.md', 349, 360)} and are not fabricated PASS or a reproduced defect. Formal T-009 named integration suite, final T-011/M3 reconciliation and release build remain **M3**, per {link('milestone definition', 'spec.md', 397, 429)}; this standalone native review evidence does not claim those final delivery gates completed. N001 may be polished by the lead then without changing product behavior.

**Handoff:** M2 round 2 PASS on the exact frozen snapshot above. All jobs collected; no product/authority/checkpoint writes; no commit/push. Reviewer evidence writes are **FROZEN after final verification/readback**. The report hash is recorded separately in the final verification certificate and handoff, avoiding self-referential hashing.
'''
write_new('integration.md', report)

citations = re.findall(r'\]\(<([^>]+)>\)', report)
for target in citations:
    path_text, marker, fragment = target.partition('#')
    path = Path(path_text)
    assert path.is_absolute() and path.is_file(), target
    if marker:
        match = re.fullmatch(r'L(\d+)(?:-L(\d+))?', fragment)
        assert match, target
        start, end = int(match.group(1)), int(match.group(2) or match.group(1))
        assert 1 <= start <= end <= len(path.read_text().splitlines()), target
verification = {
    'verdict': 'PASS', 'milestone': 'INT-009 M2 round 2',
    'report_sha256': sha(OWN / 'integration.md'), 'artifact_manifest_sha256': manifest_sha,
    'source_snapshot_sha256': sha(OWN / 'before-snapshot.json'), 'frozen_source_files_reverified': len(before['files']),
    'source_status_unchanged': True, 'raw_gate_hashes_reverified': len(gates), 'nonzero_filter_and_full_test_runs': len(rows),
    'integration_checks': [291, 311], 'integration_failures': [0, 0], 'linked_production_objects_reverified': 20,
    'retention': {'original': 115, 'accepted_M1': 206, 'prior_M2': 232, 'current': 240},
    'report_file_line_links_validated': len(citations), 'artifact_manifest_files': len(artifacts),
    'categories': {'CODE_BLOCKER': 0, 'SPEC_CHANGE_REQUESTED': 0, 'HAI_CHANGE_REQUESTED': 0, 'WARN': 0, 'NIT': 1},
    'all_jobs_collected': True, 'running_jobs': 0, 'manual_MV_001_through_006': 'NOT RUN physical/live',
}
write_new('final-verification.json', json.dumps(verification, indent=2, sort_keys=True) + '\n')
print(json.dumps(verification, indent=2, sort_keys=True))
print('[exit code: 0]')
