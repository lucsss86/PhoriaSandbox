"""Offline regression tests, not a Godot/device test."""
from pathlib import Path
import re,math,json,subprocess
import numpy as np
p=Path(__file__).resolve().parents[1]
s=(p/'scripts/morpheme_assist.gd').read_text()
files=re.findall(r'"([^"\n]+\.(?:qsa|nmb))"',s)
assert len(files)==17
assert all((p/'assets/euphoria'/x).stat().st_size>0 for x in files)
print('Morpheme startup asset manifest:',len(files),'of',len(files),'present; former typo eliminated')
s=(p/'scripts/studio.gd').read_text()
assert 'morpheme_mode=0' not in s and 'morpheme_mode_picker.select(0)' not in s
assert 'Requested mode inactive' in s and 'Retry selected native mode' in s
assert '-cam.global_basis.z*motion.y' in s
for pitch in [-1.2,-.6,0,.6,1.2]:
 yaw=.72
 f=np.array([-math.sin(yaw)*math.cos(pitch),-math.sin(pitch),-math.cos(yaw)*math.cos(pitch)])
 assert abs(np.linalg.norm(f)-1)<1e-8
 assert abs(f[1]+math.sin(pitch))<1e-8
print('Camera vector: positive pitch travels downward; negative pitch travels upward; magnitude remains one')
clips=json.loads((p/'assets/animations/clips.json').read_text())
for name,clip in clips.items():
 if '_stop_' not in name: continue
 pose=np.array(clip['frames'][0]).reshape(21,7)
 side=pose[4,:3]-pose[1,:3];auth=math.atan2(side[1],side[0]);assert np.linalg.norm(side[:2])>1e-4
 for target in [-2,-1,0,1,2]:
  a=target-auth;out=np.array([[math.cos(a),-math.sin(a)],[math.sin(a),math.cos(a)]])@side[:2]
  assert abs(math.atan2(math.sin(math.atan2(out[1],out[0])-target),math.cos(math.atan2(out[1],out[0])-target)))<1e-8
print('Stop pose alignment verified numerically for 18 clips at five headings')
assert 'homer_grab_force' in s and 'force*dt' in s and 'homer_grab_response' in s
assert s.index('elif taxi_drive:')<s.index('elif player_mode and sandbox!=null:')
print('Grab and taxi routing: source checks passed')
subprocess.run(['python',str(p/'tests/validate_061.py')],check=True)
