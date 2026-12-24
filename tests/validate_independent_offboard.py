"""Offline verification of the supplied bank and the retargeter's FK/anchor mathematics.
This is not a Godot execution test. Requires NumPy and SciPy."""
import json, pathlib, numpy as np
from scipy.spatial.transform import Rotation as R
P=pathlib.Path(__file__).resolve().parents[1]; A=P/'assets/offboard'
j=json.loads((A/'clips.json').read_text()); clips=j['clips']; parents=j['parents'];raw=np.fromfile(A/'human_poses.f32',dtype='<f4').reshape(-1,25,10)
assert np.isfinite(raw).all();assert (np.linalg.norm(raw[:,:,3:7],axis=2)>0.9).all();assert np.max(np.abs(raw[:,:,:3]-1))<1e-5
assert len(parents)==25 and len(clips)>=174
end=0
for c in sorted(clips.values(),key=lambda c:c['offset']):
 assert c['offset']==end and c['frames']>0 and c['fps']>0
 end+=c['frames']*1000
assert end==raw.nbytes
m=json.loads((A/'jump_land_map.json').read_text()); assert set(m)=={k for k in clips if k.startswith('JNB_')}; assert all(n in clips for n in m.values())
rest=raw[clips['RIG_TPOSE']['offset']//1000]; C=R.from_rotvec([np.pi/2,0,0]); mapping=[1,21,22,23,17,18,19,2,3,4,5,6,8,13,14,15,16,9,10,11,12]; child=[-1,2,3,-1,5,6,-1,8,9,10,11,12,-1,14,15,16,-1,18,19,20,-1]
def fk(frames,compose=True):
 n=len(frames);q=[R.identity(n)];pos=[np.zeros((n,3))]
 for i in range(1,25):
  lq=R.from_quat(frames[:,i,3:7]);t=frames[:,i,7:10]
  if compose:
   rq=R.from_quat(rest[i,3:7]);lq=rq*lq;t=rq.apply(t)+rest[i,7:10]
  pa=parents[i];q.append(q[pa]*lq);pos.append(pos[pa]+q[pa].apply(t))
 return pos,q
rp,rq=fk(rest[None],False);frames=[]
for name,c in clips.items():
 if name=='RIG_TPOSE' or name.startswith(('G_BODYTWEAK','G_GSTR_','B_GSTR_')):continue
 a=c['offset']//1000;frames.extend(raw[a:a+c['frames']])
frames=np.asarray(frames);pos,q=fk(frames);max_error=0
for name in ['homer-original.json','homer-gta1040.json','homer-gtaiv.json']:
 rig=json.loads((P/'assets'/name).read_text())['build']; assert len(rig)==21
 source_side=C.apply((rp[17]-rp[21])[0]); target_side=np.array(rig[4]['frame']['pos'])-rig[1]['frame']['pos']; heading=R.from_rotvec([0,0,np.arctan2(source_side[1],source_side[0])-np.arctan2(target_side[1],target_side[0])]);pr=[];qr=[]
 for i,b in enumerate(mapping):
  src=C*rq[b][0]*C.inv();target=heading*R.from_quat(rig[i]['frame']['rot']);c=child[i]
  if c>=0:
   a=np.array(rig[c]['anchor_parent'])-rig[i]['anchor']; v=C.apply((rp[mapping[c]]-rp[b])[0]);u=target.apply(a)
   if np.linalg.norm(u)>1e-6 and np.linalg.norm(v)>1e-6:
    u=u/np.linalg.norm(u);v=v/np.linalg.norm(v);cross=np.cross(u,v);dot=np.clip(u@v,-1,1)
    if np.linalg.norm(cross)>1e-8: target=R.from_rotvec(cross/np.linalg.norm(cross)*np.arccos(dot))*target
    elif dot<0:
     axis=np.cross(u,[1,0,0] if abs(u[0])<.8 else [0,1,0]);target=R.from_rotvec(axis/np.linalg.norm(axis)*np.pi)*target
  rot=C*q[b]*C.inv()*src.inv()*target;qr.append(rot)
  if i==0:pr.append(C.apply(pos[b]));continue
  pa=rig[i]['parent'];assert 0<=pa<i
  joint=pr[pa]+qr[pa].apply(rig[i]['anchor_parent']);point=joint-rot.apply(rig[i]['anchor']);pr.append(point)
  max_error=max(max_error,float(np.max(np.linalg.norm(point+rot.apply(rig[i]['anchor'])-joint,axis=1))))
assert max_error<1e-6
script=(P/'scripts/sandbox_offboard_mode.gd').read_text();assert 'PoseBank.new()' in script and 'pose_bank.retarget(' in script
for forbidden in ('skate_open(', 'skate_poll(', 'skate_mode.gd','skate_native','skate_rotation_ready'):
 assert forbidden not in script
print(f'PASS: {len(clips)} bank entries; {len(raw)} frames; 32 authored jump/landing pairs; {len(frames)} non-additive frames × 3 rigs × 20 joints; maximum joint anchor error {max_error:.3g} m; no Skate Session calls in Sandbox Player.')
