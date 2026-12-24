"""Offline source/asset validation, not a Godot or device integration test."""
import json,re,subprocess,hashlib,zipfile
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
p=Path(__file__).resolve().parents[1]
clips=json.loads((p/'assets/animations/clips.json').read_text()); rig=json.loads((p/'assets/homer-original.json').read_text())['build']
worst=0.; qerr=0.
for name,clip in clips.items():
 f=np.asarray(clip['frames'],dtype=float).reshape(-1,21,7);assert len(f)>1 and np.isfinite(f).all() and clip['duration']>0,name
 qerr=max(qerr,float(np.abs(np.linalg.norm(f[:,:,3:],axis=2)-1).max()))
 for i,part in enumerate(rig):
  par=part['parent']
  if par is None:continue
  a=f[:,par,:3]+Rotation.from_quat(f[:,par,3:]).apply(np.broadcast_to(part['anchor_parent'],(len(f),3)).copy())
  b=f[:,i,:3]+Rotation.from_quat(f[:,i,3:]).apply(np.broadcast_to(part['anchor'],(len(f),3)).copy())
  worst=max(worst,float(np.linalg.norm(a-b,axis=1).max()))
 if '_stop_' in name:assert len(clip['root_progress'])==len(f)
assert qerr<1e-5 and worst<1e-4
c=(p/'bridge/bridge.c').read_text();m=re.search(r'methods\[\].*?=\{(.*?)\};',c,re.S);methods=dict(re.findall(r'\{"([^"]+)",(\d+)\}',m.group(1)));used=set()
for file in (p/'scripts').glob('*.gd'):used.update(re.findall(r'\bruntime\.([a-z_]+)\(',file.read_text()))
assert not used-set(methods),used-set(methods)
assert 'advisor_move' in methods
print('Clip count:',len(clips),'stop:',sum('_stop_' in k for k in clips),'aim:',sum(k.endswith('_aim') for k in clips))
print('Worst quaternion norm error:',qerr,'worst anchor error (m):',worst)
print('Native method registrations:',len(methods),'unregistered script calls:',len(used-set(methods)))
print('Native library hashes:')
for name in ['libdelirium_room.so','libph_euphoria_runtime.so']:
 print(name,hashlib.sha256((p/'bin'/name).read_bytes()).hexdigest())
