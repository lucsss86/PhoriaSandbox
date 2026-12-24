import sys,json,re,zlib,hashlib
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R
p=Path(__file__).resolve().parents[1];sys.path.insert(0,str(p/'tools'));import bake_original as o
b=(p/'bin/libdelirium_room.so').read_bytes();i=b.index(b'"format": "nm-character-1"');a=b.rfind(b'{',0,i);rig=json.JSONDecoder().raw_decode(b[a:].decode('utf8','replace'))[0];(p/'assets/homer-original.json').write_text(json.dumps(rig))
parts=rig['build'];n=len(parts);par=[x['parent'] for x in parts];turn=R.from_rotvec([0,0,np.pi]);p0=np.array(parts[0]['frame']['pos']);g=[(turn.apply(np.array(x['frame']['pos'])-[p0[0],p0[1],1]),turn*R.from_quat(x['frame']['rot'])) for x in parts];orig=[v+q.apply(x['anchor']) if x['parent'] is not None else v for x,(v,q) in zip(parts,g)];bind=[(g[0][0],g[0][1]) if i==0 else (g[par[i]][1].inv().apply(orig[i]-orig[par[i]]),g[par[i]][1].inv()*g[i][1]) for i in range(n)];offset=[q.inv().apply(v-a) for (v,q),a in zip(g,orig)];assets=p/'assets/animations'
def resource(name):return zlib.decompress((assets/name).read_bytes()[12:])
bones=o.skeleton(resource('player.wft'));names={x[0].lower():i for i,x in enumerate(bones)}; ids={x[2]:i for i,x in enumerate(bones)}; mapping=[names[x['name'].lower()] for x in parts]
def globalpose(tracks,frame):
 pose=[(x[3].copy(),x[4]) for x in bones];pose[0]=(np.zeros(3),R.identity())
 for kind,bone,vals in tracks:
  if bone not in ids or kind==5:continue
  i=ids[bone];v=vals[frame];pos,rot=pose[i];pose[i]=(v,rot) if kind==0 else (pos,R.from_quat(v))
 result=[]
 for i,(v,q) in enumerate(pose):
  parent=bones[i][1];result.append((v,q) if parent is None else (result[parent][0]+result[parent][1].apply(v),result[parent][1]*q))
 return result
move=resource('move_player.wad');idle=o.clip(move,'idle');srcidle=globalpose(idle[2],0);tg=[]
for i,(v,q) in enumerate(bind):tg.append((v,q) if par[i] is None else (tg[par[i]][0]+tg[par[i]][1].apply(v),tg[par[i]][1]*q))
# Convert world-space source motion deltas into the target idle heading.
source_side=srcidle[mapping[4]][0]-srcidle[mapping[1]][0]
target_side=tg[4][0]-tg[1][0]
axis_angle=np.arctan2(target_side[1],target_side[0])-np.arctan2(source_side[1],source_side[0])
alignment=R.from_rotvec([0,0,axis_angle])
print('Source-to-target heading:',np.degrees(axis_angle))
clips={}
for key,raw,name in [('front','get_up.wad','get_up_fast'),('back','get_up_back.wad','get_up_fast'),('idle','move_player.wad','idle'),('walk','move_player.wad','walk'),('run','move_player.wad','run'),('sprint','move_player.wad','sprint')]:
 d=resource(raw);nf,duration,tracks=o.clip(d,name);frames=[];mover=next((v for k,b,v in tracks if k==5 and b==0),np.zeros((nf,3)))
 for f in range(nf):
  src=globalpose(tracks,f);qs=[alignment*src[j][1]*srcidle[j][1].inv()*alignment.inv()*tg[i][1] for i,j in enumerate(mapping)];root=tg[0][0]+alignment.apply(src[mapping[0]][0]-srcidle[mapping[0]][0]);root=root+(alignment.apply(mover[f]) if key in ("front","back") else 0);pos=[];out=[]
  for i,q in enumerate(qs):
   v=root if par[i] is None else pos[par[i]]+qs[par[i]].apply(bind[i][0]);pos.append(v);actual=v+q.apply(offset[i]);out.extend([*actual,*q.as_quat()])
  frames.append([round(float(v),7) for v in out])
 assert np.isfinite(frames).all();clips[key]={'duration':duration,'frames':frames,'travel':float(np.linalg.norm(mover[-1]-mover[0]))};print(key,nf,duration,clips[key]['travel'])
(assets/'clips.json').write_text(json.dumps(clips,separators=(',',':')))
