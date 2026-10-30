from pathlib import Path
import json,os,subprocess,sys
root=Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
out=root/'logs/hai-build-loop/INT-009/m1-review-r2'
files=['AppState.swift','AppStore.swift','DictationController.swift','Transcriber.swift','GeminiTranscriber.swift','VertexAuth.swift','SetupState.swift','ProviderConnection.swift','LaunchAtLogin.swift','Logging.swift']
attempt=sys.argv[1]
executable=out/('component-probes-'+attempt)
command=['swiftc','-swift-version','6','-parse-as-library',*[str(root/'Sources/superwhisper'/f) for f in files],str(out/'component-probes.swift'),'-o',str(executable)]
results=[]
for name,cmd in [('component-compile-'+attempt,command),('component-execution-'+attempt,[str(executable)])]:
 log=out/(name+'.log');assert not log.exists()
 with log.open('w') as stream:
  stream.write('CWD: '+str(root)+'\nCOMMAND: '+repr(cmd)+'\nENVIRONMENT NAMES: '+','.join(sorted(os.environ))+'\n');stream.flush()
  p=subprocess.run(cmd,cwd=root,stdout=stream,stderr=subprocess.STDOUT)
  stream.write('\n[exit code: '+str(p.returncode)+']\n')
 print(name,p.returncode,flush=True);results.append({'name':name,'command':cmd,'exit_code':p.returncode})
 if p.returncode: break
(out/('component-results-'+attempt+'.json')).write_text(json.dumps(results,indent=2)+'\n')
raise SystemExit(results[-1]['exit_code'])
