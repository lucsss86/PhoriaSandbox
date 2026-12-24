#!/usr/bin/env python3
"""Build an experimental GTA IV physical reference from supplied Fred.art-derived
character data, player.wft and move_player.wad. No guessed executable offsets.
The Native SDK's nmrs::asset_layout convention is reproduced for the anchors.
"""
import json, zlib, hashlib, copy
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R
import bake_original as dec
ROOT=Path(__file__).resolve().parents[1]
A=ROOT/'assets'; AN=A/'animations'
def load(p): return json.loads(p.read_text())
def dump(p,d): p.write_text(json.dumps(d,separators=(',',':'))+'\n')
def resource(p):return zlib.decompress(p.read_bytes()[12:])
def vec(x):return np.asarray(x,dtype=float)
def norm(q):return R.from_quat(q)
def output(x):return [round(float(v),8) for v in x]
rig=load(A/'homer-gtaiv.json'); old=load(A/'homer-original.json'); parts=rig['build']; parents=[p['parent'] for p in parts]
bones=dec.skeleton(resource(AN/'player.wft')); names={b[0].lower():i for i,b in enumerate(bones)}; ids={b[2]:i for i,b in enumerate(bones)}
map_bones=[names[p['name'].lower()] for p in parts]
base=[(vec(b[3]),b[4]) for b in bones];base[0]=(np.zeros(3),R.identity())
pose=list(base)
nf,duration,tracks=dec.clip(resource(AN/'move_player.wad'),'idle')
for kind,bone,frames in tracks:
 if bone not in ids or kind not in (0,1) or ids[bone]==0:continue
 i=ids[bone]; p,q=pose[i];pose[i]=(vec(frames[0]),q) if kind==0 else (p,norm(frames[0]))
def globalize(local):
 out=[]
 for i,(p,q) in enumerate(local):
  j=bones[i][1];out.append((p,q) if j is None else (out[j][0]+out[j][1].apply(p),out[j][1]*q))
 return out
base,pose=globalize(base),globalize(pose)
# Native nmrs::ours converts the asset coordinate system by 180 degrees around Z.
ours=R.from_euler('z',180,degrees=True)
# Source player left hip points along +Y. Delirium left hip is along +X.
side=base[map_bones[1]][0]-base[map_bones[4]][0]
side2=ours.apply(vec(rig['parts'][1]['frame'][3])-vec(rig['parts'][4]['frame'][3]))
heading=R.from_rotvec([0,0,np.arctan2(side2[1],side2[0])-np.arctan2(side[1],side[0])])
zero=[]; centre=[]; rot=[]; pos=[]
for k,p in enumerate(parts):
 frame=rig['parts'][k]['frame']; q=ours*R.from_matrix(vec(frame[:3]));zero.append(q);centre.append(ours.apply(frame[3]));j=map_bones[k];rot.append(heading*pose[j][1]*base[j][1].inv()*heading.inv()*q)
for i,p in enumerate(parts):
 j=parents[i]
 if j is None:pos.append(np.zeros(3));continue
 pivot=ours.apply(rig['joints'][i-1]['pos'])
 ap=zero[j].inv().apply(pivot-centre[j]);ac=zero[i].inv().apply(pivot-centre[i]);p['anchor_parent']=output(ap);p['anchor']=output(ac)
 p['rest']=output((zero[i].inv()*zero[j]).as_quat());pos.append(pos[j]+rot[j].apply(ap)-rot[i].apply(ac))
# Original player.wft contains a 21-child composite bound. Its child order matches the
# Fred rig (pelvis, both legs, spine, head, both arms). Extract dimensions directly.
w=resource(AN/'player.wft'); import struct
u=lambda at:struct.unpack_from('<I',w,at)[0]
f=lambda at,n:np.array(struct.unpack_from('<'+'f'*n,w,at))
def ptr(at):
 a=u(at);assert a>>28==5;return a&0xfffffff
composite=ptr(ptr(0xe4)+12);kids=ptr(composite+0x80); inertia=ptr(0xf0)
assert w[composite+4]==12 and struct.unpack_from('<H',w,composite+0x90)[0]==21
for i,p in enumerate(parts):
 k=ptr(kids+i*4);kind=w[k+4];extent=(f(k+0x10,3)-f(k+0x20,3))/2
 assert kind in (1,3) and np.all(extent>0) and np.all(extent<.5)
 p['radius']=float(min(extent[0],extent[2]));p['half']=float(max(0,extent[1]-p['radius']))
 p['length']=2*p['half'] if kind==1 else 0.0
 if kind==3:p['boxed']=output(extent);p['radius']=float(min(extent));p['half']=0.0
 else:p.pop('boxed',None)
 moments=f(inertia+i*16,3);assert np.isfinite(moments).all() and np.all(moments>=0);p['inertia']=output(moments)
# Match physical foot support rather than choosing an arbitrary pelvis height.
def extent_z(p,q):
 if 'boxed' in p:return float(np.abs(q.as_matrix()[2])@vec(p['boxed']))
 return p['radius']+p['half']*abs(q.apply([0,1,0])[2])
low=min(pos[i][2]-extent_z(p,rot[i]) for i,p in enumerate(parts));lift=-low
for i,p in enumerate(parts):
 pos[i]=pos[i]+[0,0,lift];p['bind']=output(rot[i].as_quat());p['frame']={'pos':output(pos[i]),'rot':output(rot[i].as_quat())}
assert .65<pos[0][2]<1.25 and pos[12][2]>1.3
assert np.linalg.norm(pos[3]-pos[6])<.85
for i,p in enumerate(parts):
 if parents[i] is not None:
  j=parents[i];assert np.linalg.norm(pos[j]+rot[j].apply(p['anchor_parent'])-pos[i]-rot[i].apply(p['anchor']))<1e-6
# Retarget the existing full animation library, preserving root motion and all metadata.
# Transform each part's authored world rotation delta from the previous idle reference.
clips=load(AN/'clips.json');orig=np.array(clips['idle']['frames'][0]).reshape(21,7)
old_q=[norm(x[3:]) for x in orig]
# AnimatedMotion expects canonical clip facing (left-to-right thigh axis near +X),
# then applies the current actor heading. Preserve that convention independently
# of the native spawn orientation.
old_side=orig[4,:3]-orig[1,:3];new_side=pos[4]-pos[1]
clip_align=R.from_rotvec([0,0,np.arctan2(old_side[1],old_side[0])-np.arctan2(new_side[1],new_side[0])])
clip_rot=[clip_align*q for q in rot];new_root=clip_align.apply(pos[0])-[0,0,1.0]
for name,c in clips.items():
 for fi,raw in enumerate(c['frames']):
  ar=np.array(raw).reshape(21,7);q=[norm(ar[i,3:])*old_q[i].inv()*clip_rot[i] for i in range(21)];at=[];out=[]
  for i,p in enumerate(parts):
   j=parents[i];at.append(new_root+ar[0,:3]-orig[0,:3] if j is None else at[j]+q[j].apply(p['anchor_parent'])-q[i].apply(p['anchor']))
   out.extend(output(at[i]));out.extend(output(q[i].as_quat()))
  c['frames'][fi]=out
 assert np.isfinite(c['frames']).all(),name
# Write a separate profile so fallback retains the existing animations and rig.
dump(A/'homer-gta1040.json',rig);dump(AN/'clips-gta1040.json',clips)
report={'source':'Fred.art-derived native joint/part data + supplied player.wft PC fragment + move_player.wad idle frame 0','parts':len(parts),'joints':len(rig['joints']),'clips':len(clips),'idle_frames':nf,'height_pelvis_m':round(float(pos[0][2]),5),'height_head_m':round(float(pos[12][2]),5),'foot_separation_m':round(float(np.linalg.norm(pos[3]-pos[6])),5),'limitation':'Reference retarget and native asset-layout convention, not an exact upstream collision-link derivation. No runtime test.'}
dump(A/'gtaiv'/'stance1040_report.json',report);print(report)
