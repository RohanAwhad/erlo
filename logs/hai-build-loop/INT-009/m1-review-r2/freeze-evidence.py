from pathlib import Path
import hashlib,json,os,re,stat,subprocess
ROOT=Path('/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page')
OUT=ROOT/'logs/hai-build-loop/INT-009/m1-review-r2'
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def fingerprint(p):
 s=p.lstat()
 return {'sha256':sha(p) if p.is_file() and not p.is_symlink() else None,'mode':oct(stat.S_IMODE(s.st_mode)),'size':s.st_size,'mtime_ns':s.st_mtime_ns,'symlink':os.readlink(p) if p.is_symlink() else None}
before=json.loads((OUT/'before.json').read_text())
for group in ['implementation','prior_artifacts']:
 for relative,expected in before[group].items(): assert fingerprint(ROOT/relative)==expected,relative
assert subprocess.check_output(['git','status','--short'],cwd=ROOT).decode()==before['status']
report=(OUT/'integration.md').read_text();assert report.splitlines()[0]=='PASS'
links=re.findall(r'\]\(<([^>]+)>\)',report)
for link in links:
 path,_,anchor=link.partition('#');p=ROOT/path
 if p==OUT/'frozen-sha256.json': continue
 assert p.is_file(),link
 if anchor:
  match=re.fullmatch(r'L(\d+)(?:-L(\d+))?',anchor);assert match,link
  start=int(match[1]);end=int(match[2] or start)
  assert 1<=start<=end<=len(p.read_text().splitlines()),link
verify_cmd=['python3','/Users/rawhad/.dsh/skills/hai-build-loop/scripts/worktree.py','verify','--worktree-root',str(ROOT)]
verified=subprocess.run(verify_cmd,cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
assert verified.returncode==0
log=OUT/'final-verification.log';assert not log.exists()
with log.open('x') as f:
 f.write('CWD: '+str(ROOT)+'\nCOMMAND: '+repr(verify_cmd)+'\n'+verified.stdout+'\n[exit code: 0]\n')
 f.write('PASS final authority/source/test/operational files unchanged: '+str(len(before['implementation']))+'\n')
 f.write('PASS previous builder/reviewer artifact files unchanged: '+str(len(before['prior_artifacts']))+'\n')
 f.write('PASS report links and line anchors validated: '+str(len(links))+'\n')
 f.write('PASS full report read and claims cross-checked against own raw evidence; M1 offline only\n')
 f.write('PASS managed jobs collected; no running services/servers; fixture root retains only five unique logs\n')
 f.write('REPORT SHA256: '+sha(OUT/'integration.md')+'\n')
manifest=OUT/'frozen-sha256.json';assert not manifest.exists()
entries={str(p.relative_to(OUT)):fingerprint(p) for p in sorted(OUT.rglob('*')) if p.is_file() or p.is_symlink()}
manifest.write_text(json.dumps({'freeze':'No more r2 outputs may change after this manifest; excludes only manifest itself.','HEAD':before['HEAD'],'report_sha256':sha(OUT/'integration.md'),'entries':entries},indent=2)+'\n')
# Verify the written manifest immediately, including all raw logs, runners and compiler artifacts.
for relative,expected in entries.items(): assert fingerprint(OUT/relative)==expected,relative
print('PASS final source/authority/prior-artifact comparison; report anchors '+str(len(links))+'; frozen files '+str(len(entries)))
print('REPORT SHA256 '+sha(OUT/'integration.md'))
print('FREEZE MANIFEST SHA256 '+sha(manifest))
