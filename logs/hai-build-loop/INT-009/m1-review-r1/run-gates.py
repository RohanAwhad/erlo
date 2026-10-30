import pathlib, subprocess, json, re, datetime, os
ROOT = pathlib.Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT = ROOT / 'logs/hai-build-loop/INT-009/m1-review-r1'
FIXTURE = ROOT / 'logs/hai-build-loop/INT-009/m1-builder/test-fixtures'
LOGGER = FIXTURE / 'echo-tests.log'
start = LOGGER.stat().st_size if LOGGER.exists() else 0
before = sorted(p.name for p in FIXTURE.iterdir()) if FIXTURE.exists() else []
commands = [('state-validation', ['npm', '--prefix', str(ROOT/'.hai'), 'run', 'validate-state', '--', str(ROOT/'.hai/state.yaml')]), ('build', ['swift','build']), ('discovery-deprecated', ['swift','test','--list-tests']), ('discovery-modern', ['swift','test','list'])]
for suite in ['MainPageStateTests','ProviderConnectionTests','DictationFeedbackTests','RecordingMeterTests','LaunchAtLoginTests','AppConfigTests','VertexAuthTests','DictationControllerBehaviorTests']:
    commands.append((suite, ['swift','test','--filter','EchoTests.'+suite]))
commands.append(('regression', ['swift','test']))
results=[]
for name, command in commands:
    log = OUT / (name+'.log')
    assert not log.exists(), 'Never overwrite review command history'
    with log.open('w') as stream:
        stream.write('CWD: '+str(ROOT)+'\nCOMMAND: '+repr(command)+'\nSTART: '+datetime.datetime.now(datetime.timezone.utc).isoformat()+'\n'); stream.flush()
        result = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT)
        stream.write('\n[exit code: '+str(result.returncode)+']\n')
    text=log.read_text(); counts=re.findall(r'Executed (\d+) tests?, with (\d+) failures?', text)
    discovered=len(re.findall(r'^EchoTests\.[^\n]+/', text, re.M))
    entry={'name':name,'command':command,'exit_code':result.returncode,'executed':int(counts[-1][0]) if counts else None,'failures':int(counts[-1][1]) if counts else None,'discovered':discovered,'log':str(log.relative_to(ROOT))}
    if name in ['regression','MainPageStateTests','ProviderConnectionTests','DictationFeedbackTests','RecordingMeterTests','LaunchAtLoginTests','AppConfigTests','VertexAuthTests','DictationControllerBehaviorTests']:
        entry['nonzero_count_gate']=bool(counts and int(counts[-1][0])>0 and int(counts[-1][1])==0)
    if name.startswith('discovery'): entry['nonzero_count_gate']=discovered>0
    results.append(entry)
    print(json.dumps(entry),flush=True)
    (OUT/'gate-results.json').write_text(json.dumps(results,indent=2)+'\n')
if LOGGER.exists(): (OUT/'own-test-diagnostics.log').write_bytes(LOGGER.read_bytes()[start:])
after=sorted(p.name for p in FIXTURE.iterdir()) if FIXTURE.exists() else []
(OUT/'fixture-ledger.json').write_text(json.dumps({'log_pre_run_offset':start,'before_names':before,'after_names':after,'new_names':sorted(set(after)-set(before))},indent=2)+'\n')
assert all(x['exit_code']==0 and x.get('nonzero_count_gate', True) for x in results), 'A component gate failed; inspect retained logs'
