"""Import original weapon aim transitions without replacing the existing clip library."""
from pathlib import Path
import json,zlib,numpy as np
p=Path(__file__).resolve().parents[1];dst=p/'assets/animations/clips.json';out=json.loads(dst.read_text())
import bake_gtaiv as g
for key,file in [('pistol','gun@handgun.wad'),('rifle','gun@ak47.wad'),('smg','gun@mp5k.wad'),('shotgun','gun@shotgun.wad')]:
 d=zlib.decompress((g.assets/'sandbox'/file).read_bytes()[12:]);nf,duration,tracks=g.o.clip(d,'holster_2_aim');frames=[]
 for f in range(nf):
  src=g.globalpose(tracks,f);qs=[g.alignment*src[j][1]*g.srcidle[j][1].inv()*g.alignment.inv()*g.tg[i][1] for i,j in enumerate(g.mapping)];root=g.tg[0][0]+g.alignment.apply(src[g.mapping[0]][0]-g.srcidle[g.mapping[0]][0]);pos=[];row=[]
  for i,q in enumerate(qs):
   v=root if g.par[i] is None else pos[g.par[i]]+qs[g.par[i]].apply(g.bind[i][0]);pos.append(v);row.extend([*(v+q.apply(g.offset[i])),*q.as_quat()])
  frames.append([round(float(v),7) for v in row])
 assert np.isfinite(frames).all();out[key+'_aim']={'duration':duration,'frames':frames,'travel':0.,'source':file,'name':'holster_2_aim'}
 print(key,nf,duration)
dst.write_text(json.dumps(out,separators=(',',':')))
