"""Offline contact geometry and source integration checks; not native simulation."""
from pathlib import Path
import numpy as np
from scipy.optimize import lsq_linear
P=Path(__file__).resolve().parents[1]
def read(name):return (P/'scripts'/f'{name}.gd').read_text()
f=read('team_fighters');b=read('homer_brain');s=read('studio');p=read('player_sandbox');v=read('voxel_damage');o=read('sandbox_offboard_mode');a=read('offboard_emotes');i=read('homer_injuries')
for move in ['jab','hook','kick','guard','thrust','slash','overhead']:assert '"'+move+'"' in f
assert 'segment_contact(' in f and 'c0.lerp(c,t),d0.lerp(d,t)' in f
assert 'host.runtime.impulse(enemy,part,c,j);host.runtime.impulse(id,int(a.hand),palm,-j)' in f
assert f.index('if clash(brain,id,a,palm,tip,velocity)')<f.index('brain.blade_contact(victim')
assert 'if move=="kick":host.runtime.follow_mask' in f
assert 'brain._melee_contact' in f and '"pierce" if piercing else "cut"' in b
assert 'host.runtime.sever(target,joint_part' in b and 'host.damage_mode' in b
assert 'has_exit and mode=="pierce"' in v and 'mode=="cut"' in v and 's["wound"].mesh=m' in v
assert 'if part==12:fatal_hit(victim,point)' in b and 'fatal_hit(best_id,point)' in s and 'brain.fatal_hit(other,q)' in p
assert 'host.sandbox.brain.fatal_hit(id,host.runtime.center(id),true)' in i
assert 'fatal_motion.clear()' in b and 'fatal_motion.erase(id)' in b
assert b.index('if remaining<=0.0:',b.index('func fatal_tick'))<b.index('if f.size()!=147:continue',b.index('func fatal_tick'))
assert 'finalize_death(id);continue' in b and 'host.runtime.network_lock(id,1)' in b
assert 'host.runtime.task(id,"relax");host.runtime.set_dead(id,1)' in b
assert 'sandbox.brain.fatal_tick(1.0/60.0)' in s
assert 'f=gta_punch_tick(f,dt' in o and 'hero_melee_hook_l' in o and 'base_melee_cross_r' in o and 'for i in range(7,21)' in o and 'strike_contact(actor,previous_pose,out,dt,"PUNCH")' in o
# Mirror segment closest-point math and independently solve constrained minimization.
def seg(a,b,c,d):
 u=b-a;v=d-c;w=a-c;aa=u@u;bb=u@v;cc=v@v;dd=u@w;ee=v@w;den=aa*cc-bb*bb
 clip=lambda x:float(np.clip(x,0,1))
 pairs=[(0,clip(ee/cc) if cc>1e-6 else 0),(1,clip((bb+ee)/cc) if cc>1e-6 else 0),(clip(-dd/aa) if aa>1e-6 else 0,0),(clip((bb-dd)/aa) if aa>1e-6 else 0,1)]
 if den>1e-6:
  t,q=(bb*ee-cc*dd)/den,(aa*ee-bb*dd)/den
  if 0<=t<=1 and 0<=q<=1:pairs.append((t,q))
 return min(np.linalg.norm(w+u*t-v*q)**2 for t,q in pairs)
rng=np.random.default_rng(87)
for j in range(600):
 a,b,c,d=rng.normal(size=(4,3))
 if j%7==0:b=a.copy()
 if j%11==0:d=c.copy()
 if j%13==0:d=c+(b-a)*0.5
 result=lsq_linear(np.column_stack((b-a,c-d)),c-a,bounds=(0,1),tol=1e-12)
 assert abs(seg(a,b,c,d)-2*result.cost)<1e-6,(j,seg(a,b,c,d),2*result.cost)
print('PASS: 600 segment contact cases (including parallel/degenerate), physical clash routing, seven strike/guard modes, shared voxel modes, three headshot paths, bounded fatal cleanup, camera-directed punch source contracts. No native gameplay test.')
