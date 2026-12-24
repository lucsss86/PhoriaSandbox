from pathlib import Path
import json, math, hashlib, re
import numpy as np
from scipy.spatial.transform import Rotation as R
root=Path(__file__).resolve().parents[1]; a=root/'assets';s=(root/'scripts/studio.gd').read_text();m=(root/'scripts/animated_motion.gd').read_text()
def read(p):return json.loads(p.read_text())
r=read(a/'homer-gta1040.json');orig=read(a/'homer-gtaiv.json');parts=r['build']; assert len(parts)==21 and len(r['joints'])==20
assert r['joints']==orig['joints'] and r['parts']==orig['parts'] and r['self_collision']==orig['self_collision']
for i,p in enumerate(parts):
 assert p['mass']>0 and p['radius']>0 and p['half']>=0 and all(v>=0 for v in p['inertia']);q=R.from_quat(p['frame']['rot']);at=np.array(p['frame']['pos']);assert abs(np.linalg.norm(p['frame']['rot'])-1)<1e-6
 j=p['parent']
 if j is not None:
  parent=parts[j];assert j<i;target=np.array(parent['frame']['pos'])+R.from_quat(parent['frame']['rot']).apply(p['anchor_parent']);assert np.linalg.norm(target-at-q.apply(p['anchor']))<1e-6
clips=read(a/'animations/clips-gta1040.json');old=read(a/'animations/clips.json');assert set(clips)==set(old) and len(clips)==75
for name,c in clips.items():
 assert {k:v for k,v in c.items() if k!='frames'}=={k:v for k,v in old[name].items() if k!='frames'}
 f=np.asarray(c['frames']).reshape(-1,21,7);assert np.isfinite(f).all();assert np.max(abs(np.linalg.norm(f[:,:,3:],axis=2)-1))<1e-6
 for i,p in enumerate(parts):
  j=p['parent']
  if j is None:continue
  pa=f[:,j,:3]+R.from_quat(f[:,j,3:]).apply(p['anchor_parent']);ca=f[:,i,:3]+R.from_quat(f[:,i,3:]).apply(p['anchor']);assert np.max(np.linalg.norm(pa-ca,axis=1))<1e-6,(name,i)
assert 'var character_profile := "gta1040"' in s and 'var number_profile := "gta1040"' in s
assert 'Recovery.new(runtime,rig,character_profile == "gta1040")' in s and 'clips-gta1040.json' in m
assert 'runtime.balance_profile(id, Vector3.ZERO, 0)' in s
assert 'character-profile-072.txt' in s and 'number-profile-072.txt' in s
assert (a/'gtaiv/number_profiles/gta1040.txt').read_bytes()==(a/'gtaiv/number_profiles/matched.txt').read_bytes()
aud=read(a/'gtaiv/number_profiles/gta1040_verified_reads.json');assert aud['count']==98 and aud['unresolved']==608
print('PASS: original ART joint and part data retained; 21 geometry definitions, consistent native joint pivots; all 75 clips finite with valid quaternions and anchors; new and fallback profile routing; extracted-number provenance; no guessed offset overrides.')
print('NOT TESTED: Godot parser and launch, native Android stability, actual balancing pose and reaction equivalence.')
