"""Bake authentic left/right stop animations from supplied WADs, preserving other clips."""
import json,zlib,numpy as np
from pathlib import Path
p=Path(__file__).resolve().parents[1]; dst=p/'assets/animations/clips.json'; out=json.loads(dst.read_text())
import bake_gtaiv as g
for role,file in [('','move_player.wad'),('civilian_','sandbox/move_m@casual.wad'),('bandit_','sandbox/move_gng@generic_a.wad'),('cop_','sandbox/move_cop.wad')]:
 d=zlib.decompress((g.assets/file).read_bytes()[12:]); available=g.o.dictionary(d)
 for gait,prefix in [('walk','w'),('run','r'),('sprint','s')]:
  for side in ['l','r']:
   name=prefix+'stop_'+side
   if name not in available:continue
   nf,duration,tracks=g.o.clip(d,name); frames=[]; mover=next((v for k,b,v in tracks if k==5 and b==0),np.zeros((nf,3))); delta=g.alignment.apply(mover-mover[0]); travel=float(np.linalg.norm(delta[-1,:2]))
   for f in range(nf):
    src=g.globalpose(tracks,f);qs=[g.alignment*src[j][1]*g.srcidle[j][1].inv()*g.alignment.inv()*g.tg[i][1] for i,j in enumerate(g.mapping)];root=g.tg[0][0]+g.alignment.apply(src[g.mapping[0]][0]-g.srcidle[g.mapping[0]][0]);pos=[];row=[]
    for i,q in enumerate(qs):
     v=root if g.par[i] is None else pos[g.par[i]]+qs[g.par[i]].apply(g.bind[i][0]);pos.append(v);row.extend([*(v+q.apply(g.offset[i])),*q.as_quat()])
    frames.append([round(float(v),7) for v in row])
   assert np.isfinite(frames).all();key=role+gait+'_stop_'+side;out[key]={'duration':duration,'frames':frames,'travel':travel,'source':file,'name':name,'root_progress':np.linalg.norm(delta[:,:2],axis=1).tolist()};print(key,nf,round(duration,3),round(travel,3))
dst.write_text(json.dumps(out,separators=(',',':')))
