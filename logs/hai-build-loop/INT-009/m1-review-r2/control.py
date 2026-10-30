from pathlib import Path
import hashlib,json,os,re,stat,subprocess,sys
ROOT=Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT=ROOT/'logs/hai-build-loop/INT-009/m1-review-r2'
FIX=OUT/'fixtures'
def git(*args): return subprocess.check_output(['git',*args],cwd=ROOT)
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def fingerprint(p):
 s=p.lstat()
 return {'sha256':digest(p) if p.is_file() and not p.is_symlink() else None,'mode':oct(stat.S_IMODE(s.st_mode)),'size':s.st_size,'mtime_ns':s.st_mtime_ns,'symlink':os.readlink(p) if p.is_symlink() else None}
def snapshot(name):
 files=sorted(set(git('ls-files','-z').decode().strip('\0').split('\0')) | set(git('ls-files','--others','--exclude-standard','-z').decode().strip('\0').split('\0')))
 scoped={f:fingerprint(ROOT/f) for f in files if f and (f.startswith(('Sources/','Tests/','.hai/')) or f in ['spec.md','AGENTS.md','devlogs.md','Package.swift']) and (ROOT/f).exists()}
 prior={str(p.relative_to(ROOT)):fingerprint(p) for p in (ROOT/'logs').rglob('*') if p.is_file() and OUT not in p.parents}
 data={'HEAD':git('rev-parse','HEAD').decode().strip(),'branch':git('branch','--show-current').decode().strip(),'status':git('status','--short').decode(),'authority':{f:fingerprint(ROOT/f) for f in ['spec.md','.hai/state.yaml']},'implementation':scoped,'prior_artifacts':prior}
 target=OUT/(name+'.json'); assert not target.exists();target.write_text(json.dumps(data,indent=2)+'\n')
 for label,args in [('tracked',('diff','--no-ext-diff')),('staged',('diff','--cached','--no-ext-diff')),('base-head',('diff','--no-ext-diff','6383933dd67055179ee30df315dbdf65ddbb3b18','HEAD'))]:
  target=OUT/(name+'-'+label+'.diff'); assert not target.exists();target.write_bytes(git(*args))
 print(name,'implementation files',len(scoped),'preexisting artifact files',len(prior))
def run(name,cmd,env):
 target=OUT/(name+'.log');assert not target.exists()
 with target.open('w') as f:
  f.write('CWD: '+str(ROOT)+'\nCOMMAND: '+repr(cmd)+'\nENVIRONMENT NAMES: '+','.join(sorted(env))+'\nECHO_TEST_ROOT: '+str(FIX)+'\n'); f.flush()
  p=subprocess.run(cmd,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT)
  f.write('\n[exit code: '+str(p.returncode)+']\n')
 text=target.read_text(); counts=re.findall(r'Executed (\d+) tests?, with (\d+) failures?',text)
 print(name,'exit',p.returncode,'counts',counts[-1:] or '-',flush=True)
 return {'name':name,'command':cmd,'exit_code':p.returncode,'counts':counts[-1:]}
def gates():
 env=dict(os.environ); env['ECHO_TEST_ROOT']=str(FIX)
 # Isolate compiler build output as well as application fixtures; exact prescribed command arguments unchanged.
 env['SWIFTPM_BUILD_DIR']=str(OUT/'fresh-build')
 commands=[('worktree-verify',['python3','/Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py','verify','--worktree-root',str(ROOT)]),('state-validation',['npm','--prefix',str(ROOT/'.hai'),'run','validate-state','--',str(ROOT/'.hai/state.yaml')]),('versions',['swift','--version']),('build',['swift','build']),('discovery-deprecated',['swift','test','--list-tests']),('discovery-modern',['swift','test','list'])]
 suites=['MainPageStateTests','ProviderConnectionTests','DictationFeedbackTests','RecordingMeterTests','LaunchAtLoginTests','AppConfigTests','VertexAuthTests','DictationControllerBehaviorTests','TestPathsTests']
 commands += [(s,['swift','test','--filter','EchoTests.'+s]) for s in suites]
 commands += [('regression',['swift','test'])]
 result=[]
 for name,cmd in commands:
  row=run(name,cmd,env);result.append(row)
  if row['exit_code'] or (name in suites+['regression'] and (not row['counts'] or int(row['counts'][0][0]) == 0 or int(row['counts'][0][1]) != 0)): break
 (OUT/'gate-results.json').write_text(json.dumps(result,indent=2)+'\n')
 assert len(result)==len(commands) and all(r['exit_code']==0 for r in result)
if sys.argv[1]=='snapshot': snapshot(sys.argv[2])
elif sys.argv[1]=='gates': gates()
