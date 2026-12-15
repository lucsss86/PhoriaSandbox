#!/usr/bin/env python3
"""Integrate only verified native outputs from a clean checkout, never Godot imports."""
from pathlib import Path
import os,shutil,subprocess as sp,sys,tempfile
root=Path(__file__).resolve().parents[1];branch=os.environ['GITHUB_REF_NAME'];built=os.environ['GITHUB_SHA']
def git(*args,cwd=root,check=True):return sp.run(['git',*args],cwd=cwd,check=check,text=True,stdout=sp.PIPE).stdout.strip()
paths=([str(p.relative_to(root)) for folder,ext in [('bin/windows','*.dll'),('bin/linux','*.so')] for p in (root/folder).glob(ext)] if sys.argv[1]=='pc' else ['bin/libdelirium_room.so','bin/libdelirium_studio.so','bin/libdelirium_skate.so'])
assert paths and all((root/p).is_file() for p in paths)
git('config','user.name','github-actions[bot]');git('config','user.email','41898282+github-actions[bot]@users.noreply.github.com')
git('fetch','origin',branch);head=git('rev-parse','FETCH_HEAD')
# A newer native source requires its own build, so do not overwrite it with stale outputs.
changed=git('diff','--name-only',built,head,'--','bridge','skate_native','native093','tools/prepare_feature_sdk.py','tools/prepare_optiphoria.py')
if changed:
 print('Newer native source exists; leaving branch binaries to its matching build:',changed);sys.exit(0)
with tempfile.TemporaryDirectory(prefix='native-integration-') as temp:
 checkout=Path(temp)/'checkout';git('worktree','add','--detach',str(checkout),head)
 try:
  for name in paths:
   dest=checkout/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(root/name,dest)
  git('add','-f','--',*paths,cwd=checkout)
  if not git('diff','--cached','--name-only',cwd=checkout):print('Matching native binaries already integrated');sys.exit(0)
  git('commit','-m','Integrate verified hazard and transition native runtime [skip ci]',cwd=checkout)
  for attempt in range(3):
   result=sp.run(['git','push','origin','HEAD:refs/heads/'+branch],cwd=checkout)
   if result.returncode==0:break
   git('fetch','origin',branch,cwd=checkout);git('rebase','FETCH_HEAD',cwd=checkout)
  else:raise RuntimeError('Branch advanced repeatedly during native integration')
 finally:git('worktree','remove','--force',str(checkout))
