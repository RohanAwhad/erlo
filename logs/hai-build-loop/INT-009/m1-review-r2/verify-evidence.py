from pathlib import Path
import hashlib,json,re,subprocess,stat
root=Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
out=root/'logs/hai-build-loop/INT-009/m1-review-r2'
def load(name): return json.loads((out/name).read_text())
def git(*a): return subprocess.check_output(['git',*a],cwd=root)
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
before,after=load('before.json'),load('after.json')
assert before['HEAD']==after['HEAD']=='474f48d22406517124ab82c1fd3f2ce6bab02051'
assert before['implementation']==after['implementation'], 'Source/test/authority/operational edits during review'
assert before['prior_artifacts']==after['prior_artifacts'], 'A previous builder/reviewer artifact changed'
assert before['status']==after['status'], 'Tracked/untracked status changed during review'
assert (out/'before-tracked.diff').read_bytes()==(out/'after-tracked.diff').read_bytes()
assert (out/'before-staged.diff').read_bytes()==b''==(out/'after-staged.diff').read_bytes()
assert sha(root/'spec.md')=='f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff'
assert sha(root/'.hai/state.yaml')=='bf07998fa3c3848a26d940663e69955701e2095b1f8b15b221b60ef777a5f0cb'
expected={'MainPageStateTests':10,'ProviderConnectionTests':15,'DictationFeedbackTests':9,'RecordingMeterTests':6,'LaunchAtLoginTests':38,'AppConfigTests':12,'VertexAuthTests':11,'DictationControllerBehaviorTests':7,'TestPathsTests':4,'regression':206}
for name,n in expected.items():
 text=(out/(name+'.log')).read_text()
 assert '[exit code: 0]' in text
 counts=re.findall(r'Executed (\d+) tests, with (\d+) failures',text)
 assert tuple(map(int,counts[-1]))==(n,0)
 assert not re.search(r'(?i)\bskipped\b|XCTSkip|fatal error|unexpected signal',text)
lists=[]
for name in ['discovery-deprecated','discovery-modern']:
 lines=(out/(name+'.log')).read_text().splitlines()
 tests=[x for x in lines if re.match(r'^EchoTests\.[^/]+/test',x)]
 assert len(tests)==206 and len(set(tests))==206
 lists.append(set(tests))
assert lists[0]==lists[1]
for suite,n in expected.items():
 if suite != 'regression': assert sum(x.startswith('EchoTests.'+suite+'/') for x in lists[0])==n
baseline_tests={}
for p in (root/'Tests/EchoTests').glob('*.swift'):
 relative=str(p.relative_to(root))
 tracked=git('ls-files',relative).decode().strip()
 if not tracked: continue
 old=git('show','6383933dd67055179ee30df315dbdf65ddbb3b18:'+relative).decode()
 old_names=set(re.findall(r'func (test\w+)\(',old));new_names=set(re.findall(r'func (test\w+)\(',p.read_text()))
 assert old_names<=new_names,(relative,old_names-new_names)
 baseline_tests[relative]=len(old_names)
assert sum(baseline_tests.values())==115
preserved=['docs/ui-drafts/01-setup-view.png','docs/ui-drafts/02-recording-hud.png','docs/ui-drafts/02b-recording-window.png','docs/ui-drafts/prompts.md','docs/speak-with-echo-spec.md','scripts/install_app.sh','scripts/package_release.sh','Package.swift','Sources/superwhisper/HotkeyMonitor.swift','Sources/superwhisper/UI/EchoMainMenu.swift']
for path in preserved: assert git('show','6383933dd67055179ee30df315dbdf65ddbb3b18:'+path)==(root/path).read_bytes()
assert not re.search(r'^\+[^+].*\bcatch\b',(out/'before-tracked.diff').read_text(),re.M)
for args in [('diff','--check'),('diff','--cached','--check')]: subprocess.run(['git',*args],cwd=root,check=True)
# No component seed data remains; tests retain only their unique application diagnostics.
remaining=sorted(str(p.relative_to(out)) for p in (out/'fixtures').rglob('*'))
assert len(remaining)==5 and all('/echo-tests-' in p and p.endswith('.log') for p in remaining)
for attempt,checks in [('attempt2',38),('attempt3',41)]:
 text=(out/('component-execution-'+attempt+'.log')).read_text()
 assert f'RESULT checks={checks} failures=0' in text and '[exit code: 0]' in text
 assert len(re.findall(r'^PASS ',text,re.M))==checks and not re.search(r'^FAIL ',text,re.M)
 compile_text=(out/('component-compile-'+attempt+'.log')).read_text()
 assert '[exit code: 0]' in compile_text and not re.search(r'warning:|error:',compile_text)
assert (out/'fresh-build/arm64-apple-macosx/debug/Echo').is_file()
warning_lines=[]
for p in out.glob('*.log'):
 if p.name in ['component-compile-attempt1.log']: continue
 for i,line in enumerate(p.read_text().splitlines(),1):
  if re.search(r'warning:|error:',line): warning_lines.append({'log':p.name,'line':i,'text':line})
assert len(warning_lines)==1 and warning_lines[0]['log']=='discovery-deprecated.log' and warning_lines[0]['line']==5
untracked=git('ls-files','--others','--exclude-standard','-z').decode().strip('\0').split('\0')
scoped=[p for p in untracked if p.startswith(('Sources/','Tests/'))]
manifest={p:after['implementation'][p] for p in scoped}
assert len(manifest)==10
result={'HEAD':after['HEAD'],'branch':after['branch'],'authority':after['authority'],'working_diff_sha256':sha(out/'after-tracked.diff'),'base_HEAD_diff_sha256':sha(out/'after-base-head.diff'),'staged_diff':'empty','tracked_modified_files':len(git('diff','--name-only').decode().splitlines()),'source_test_authority_metadata_unchanged':True,'source_test_authority_files_compared':len(before['implementation']),'prior_artifacts_unchanged':len(before['prior_artifacts']),'untracked_source_test':manifest,'gate_counts':expected,'discovered_deprecated':206,'discovered_modern':206,'baseline_test_methods_retained':sum(baseline_tests.values()),'preserved_files_sha256':{p:sha(root/p) for p in preserved},'remaining_fixture_logs':remaining,'warnings':warning_lines,'component_assertions':{'attempt2':38,'attempt3':41},'component_actual_actor_delivery_permutations':720,'services_started':[]}
(out/'verified-summary.json').write_text(json.dumps(result,indent=2)+'\n')
rows=['# Reviewed in-scope untracked source/test manifest','', '| File | SHA-256 | Mode |','|---|---|---|']
for p,info in manifest.items(): rows.append(f'| [{Path(p).name}](<{p}>) | `{info["sha256"]}` | `{info["mode"]}` |')
(out/'untracked-manifest.md').write_text('\n'.join(rows)+'\n')
print(json.dumps({'verified':True,'gate_counts':expected,'discovery':206,'baseline_preserved':115,'in_scope_untracked':len(scoped),'source_and_authority_unchanged':len(before['implementation']),'prior_artifacts_unchanged':len(before['prior_artifacts']),'working_diff_sha256':result['working_diff_sha256'],'remaining_fixture_files':len(remaining),'warnings':warning_lines},indent=2))
