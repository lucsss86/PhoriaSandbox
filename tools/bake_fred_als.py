"""Bake the project's licensed ALS GLB into Fred's direct 21-part format.
No skeleton/AnimationTree is instantiated at runtime. Run with numpy/scipy.
"""
import json, pathlib, struct, zlib
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
ROOT=pathlib.Path(__file__).resolve().parents[1]
with (ROOT/'addons/godot_als/character/als_character.glb').open('rb') as f:
 f.read(12); n,_=struct.unpack('<II',f.read(8)); g=json.loads(f.read(n)); n,_=struct.unpack('<II',f.read(8)); binary=f.read(n)
def read(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']]
 width={'SCALAR':1,'VEC3':3,'VEC4':4}[a['type']]
 return np.ndarray((a['count'],width),dtype='<f4',buffer=binary,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',width*4),4)).copy()
nodes=g['nodes']; parents={j:i for i,n in enumerate(nodes) for j in n.get('children',[])}
T=np.array([n.get('translation',[0,0,0]) for n in nodes]); Q=np.array([n.get('rotation',[0,0,0,1]) for n in nodes])
# ALS faces glTF +Z; direct Fred faces native -Y. Both retain left +X.
# This is a proper +90 degree X rotation, not a reflection.
C=np.array([[1,0,0],[0,0,-1],[0,1,0]])
def world(t,q):
 pp=[];rr=[]
 for i in range(len(nodes)):
  p=parents.get(i,-1);rot=R.from_quat(q[i])
  pp.append(t[i] if p<0 else pp[p]+rr[p].apply(t[i]));rr.append(rot if p<0 else rr[p]*rot)
 return np.array(pp)@C.T,[R.from_matrix(C@r.as_matrix()@C.T) for r in rr]
refp,refr=world(T,Q)
mapping=[2,50,51,53,56,57,59,3,3,4,5,48,49,6,7,8,9,27,28,29,30]
children={1:2,2:3,4:5,5:6,7:9,8:9,9:10,10:11,11:12,13:14,14:15,15:16,17:18,18:19,19:20}
def align(a,b):
 a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);c=np.cross(a,b);s=np.linalg.norm(c);d=np.clip(a@b,-1,1)
 if s<1e-7:return R.identity() if d>0 else R.from_rotvec(np.pi*np.cross(a,[1,0,0])/max(np.linalg.norm(np.cross(a,[1,0,0])),1e-6))
 return R.from_rotvec(c/s*np.arctan2(s,d))
clips={'walk_N':'walk','walk_S':'walk_backward','walk_NE':'walk_right_forward','walk_NW':'walk_left_forward','walk_SE':'walk_right_backward','walk_SW':'walk_left_backward','run_N':'run_forward','run_S':'run_backward','run_NE':'run_right_forward','run_NW':'run_left_forward','run_SE':'run_right_backward','run_SW':'run_left_backward','sprint_N':'sprint','start':'sprint_acceleration','stop':'stop','stop_right':'stop_right','jump':'jump','jump_run_left':'jump_run_left','jump_run_right':'jump_run_right','jump_walk_left':'jump_walk_left','jump_walk_right':'jump_walk_right','fall':'fall','land':'land_light','land_heavy':'land_heavy','mantle_low':'mantle_low','mantle_high':'mantle_high'}
anim={a['name']:a for a in g['animations']}; samples={}
for name,src in clips.items():
 a=anim[src];length=max(g['accessors'][s['input']]['max'][0] for s in a['samplers']);count=max(2,round(length*30)+1);times=np.linspace(0,length,count)
 ts=np.repeat(T[None],count,axis=0);qs=np.repeat(Q[None],count,axis=0)
 for ch in a['channels']:
  node=ch['target']['node'];path=ch['target']['path']
  if path not in ('translation','rotation'):continue
  s=a['samplers'][ch['sampler']];x=read(s['input']).ravel();y=read(s['output'])
  if s.get('interpolation','LINEAR')=='CUBICSPLINE':y=y[1::3]
  if path=='translation':ts[:,node]=np.array([np.interp(times,x,y[:,k]) for k in range(3)]).T
  else:qs[:,node]=y[0] if len(x)==1 else Slerp(x,R.from_quat(y))(np.clip(times,x[0],x[-1])).as_quat()
 samples[name]=([world(t,q) for t,q in zip(ts,qs)],(count-1)/length)
# True lateral gait is a phase-matched blend of the two supplied strafe diagonals.
out=ROOT/'assets/animations/fred_sandbox'
for profile in ['gta1040','gtaiv','original']:
 rig=json.loads((ROOT/('assets/homer-'+profile+'.json')).read_text())['build']
 native=[R.from_quat(p['frame']['rot']) for p in rig];cal=[]
 for i,n in enumerate(mapping):
  q=native[i]
  if i in children:
   j=children[i];a=q.apply(np.array(rig[j]['anchor_parent'])-rig[i]['anchor']);b=refp[mapping[j]]-refp[n]
   if np.linalg.norm(a)>1e-6 and np.linalg.norm(b)>1e-6:q=align(a,b)*q
  # Feet point toward native +Y; preserve native foot roll and align its forward axis.
  cal.append(q)
 index={};data=[]
 for name,(frames,fps) in samples.items():
  index['als/'+name]={'offset':len(data),'count':len(frames),'fps':fps,'loop':name.startswith(('walk_','run_','sprint_')) or name=='fall'}
  start=frames[0][0][2]-frames[0][0][1];end=frames[-1][0][2]-frames[-1][0][1]
  for k,(sp,sr) in enumerate(frames):
   q=[sr[n]*refr[n].inv()*cal[i] for i,n in enumerate(mapping)]
   pelvis=sp[2]-sp[1];drift=pelvis-(start+(end-start)*k/(len(frames)-1))
   centers=[np.array([np.clip(drift[0],-.07,.07),np.clip(drift[1],-.07,.07),rig[0]['frame']['pos'][2]+pelvis[2]-refp[2,2]])]
   for i in range(1,21):
    p=rig[i]['parent'];centers.append(centers[p]+q[p].apply(rig[i]['anchor_parent'])-q[i].apply(rig[i]['anchor']))
   if not name.startswith(('jump','fall','mantle')):
    feet=[]
    for i in (3,6):
     part=rig[i];box=part.get('boxed');reach=np.abs(q[i].as_matrix()[2])@np.array(box) if box else abs(q[i].as_matrix()[2,1])*part['half']+part['radius']
     feet.append(centers[i][2]-reach)
    centers=[v-np.array([0,0,min(feet)]) for v in centers]
   data.extend(np.concatenate([np.r_[centers[i],q[i].as_quat()] for i in range(21)]))
 arr=np.rint(np.array(data).reshape(-1,7)*np.array([4096]*3+[32767]*4)).clip(-32767,32767).astype('<i2')
 (out/('als_'+profile+'.bin')).write_bytes(zlib.compress(arr.tobytes(),9))
 (out/('als_'+profile+'.json')).write_text(json.dumps(index,separators=(',',':')))
 print(profile,len(index),'clips',len(arr)//21,'frames')
