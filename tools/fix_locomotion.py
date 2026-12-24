"""Align imported locomotion clips to native +Y using the average hip axis.
Only locomotion is changed; original get-up, melee and weapon data are preserved.
"""
import json, sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
path=Path(sys.argv[1] if len(sys.argv)>1 else Path(__file__).parents[1]/'assets/animations/clips.json')
clips=json.loads(path.read_text())
for name,clip in clips.items():
    if name not in ('idle','walk','run','sprint') and not (name.split('_')[0] in ('civilian','cop','bandit','combat') and name.split('_')[-1] in ('idle','walk','run','sprint')):continue
    frames=np.asarray(clip['frames'],float).reshape(-1,21,7)
    hip=frames[:,4,:3]-frames[:,1,:3]
    forward=np.cross([0,0,1],hip).mean(axis=0)
    angle=np.arctan2(-forward[0],forward[1]); rot=Rotation.from_rotvec([0,0,-angle])
    frames[:,:,:3]=rot.apply(frames[:,:,:3].reshape(-1,3)).reshape(-1,21,3)
    frames[:,:,3:]=(rot*Rotation.from_quat(frames[:,:,3:].reshape(-1,4))).as_quat().reshape(-1,21,4)
    # Remove only fixed planar offset so transitions don't slide the root sideways.
    frames[:,:,:2]-=frames[0,0,:2].copy()
    clip['frames']=frames.reshape(-1,147).round(7).tolist()
    clip['forward_alignment_deg']=round(float(np.degrees(-angle)),4)
    print(name,clip['forward_alignment_deg'])
path.write_text(json.dumps(clips,separators=(',',':')))
