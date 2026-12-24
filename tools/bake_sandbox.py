"""Bake extra clips from the user's GTA IV dictionaries with existing Delirium retargeter."""
import json, zlib, numpy as np
import bake_gtaiv as g
from pathlib import Path
p=g.p; assets=g.assets; o=g.o; R=g.R
out=json.loads((assets/'clips.json').read_text())
sets={ 'civilian':('move_m@casual.wad',['idle','walk','run','sprint']), 'bandit':('move_gng@generic_a.wad',['idle','walk','run','sprint']), 'cop':('move_cop.wad',['idle','walk','run']), 'hero_melee':('melee_player_unarmed.wad',['hook_r','hook_l','uppercut_r','knee']), 'civilian_melee':('melee_ped_unarmed.wad',['jab','hook_r','hook_l','shove']), 'bandit_melee':('melee_gang_unarmed.wad',['jab','r_cross','r_hook','l_hook']), 'cop_melee':('melee_gang_unarmed.wad',['jab','r_cross','r_hook','l_hook']), 'base_melee':('melee_unarmed_base.wad',['block','jab','cross_r']), 'pistol':('gun@handgun.wad',['fire','reload','unholster']), 'rifle':('gun@ak47.wad',['fire','reload']), 'smg':('gun@mp5k.wad',['fire','reload']), 'shotgun':('gun@shotgun.wad',['fire','reload']), 'cop_action':('cop.wad',['copm_gunstance','copm_idle_2_gunstance']), 'combat':('move_combat_strafe.wad',['idle','walk','run','walk_strafe_l','walk_strafe_r','walk_strafe_b'])}
for group,(file,names) in sets.items():
 d=zlib.decompress((assets/'sandbox'/file).read_bytes()[12:])
 for name in names:
  try:
   nf,duration,tracks=o.clip(d,name); assert nf>=2 and duration>0 and len(tracks)>10
   frames=[];mover=next((v for k,b,v in tracks if k==5 and b==0),np.zeros((nf,3)))
   for f in range(nf):
    src=g.globalpose(tracks,f);qs=[g.alignment*src[j][1]*g.srcidle[j][1].inv()*g.alignment.inv()*g.tg[i][1] for i,j in enumerate(g.mapping)];root=g.tg[0][0]+g.alignment.apply(src[g.mapping[0]][0]-g.srcidle[g.mapping[0]][0]);pos=[];row=[]
    for i,q in enumerate(qs):
     v=root if g.par[i] is None else pos[g.par[i]]+qs[g.par[i]].apply(g.bind[i][0]);pos.append(v);row.extend([*(v+q.apply(g.offset[i])),*q.as_quat()])
    frames.append([round(float(v),7) for v in row])
   assert np.isfinite(frames).all()
   out[group+'_'+name]={'duration':duration,'frames':frames,'travel':float(np.linalg.norm(mover[-1]-mover[0])),'source':file,'name':name}
   print(group+'_'+name,nf,round(duration,2))
  except Exception as e:print('SKIPPED',group,name,str(e))
(assets/'clips.json').write_text(json.dumps(out,separators=(',',':')))
print('total',len(out))
