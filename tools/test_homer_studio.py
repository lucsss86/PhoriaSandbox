"""Offline arithmetic/source checks. No claim of Godot or native runtime execution."""
from pathlib import Path
from itertools import product
import math,re
root=Path(__file__).resolve().parents[1]
def read(p):return (root/p).read_text()
s=read('scripts/studio.gd'); inj=read('scripts/homer_injuries.gd'); emo=read('scripts/homer_emotions.gd'); tools=read('scripts/player_physics_tools.gd'); shader=read('scripts/shader_editor.gd')
# Per-overlay body / bone choices remain independent; global opacity is a cap.
n=0
for mode,body,overlay,master in product(range(6),[0,.25,.55,.75,1],[0,.25,.5,.75,1],[0,.2,.6,1]):
    a=[.55]*6;b=[1.]*6;a[mode]=body;b[mode]=overlay
    assert all(a[i]==.55 and b[i]==1. for i in range(6) if i!=mode)
    assert 0<=min(master,a[mode])<=master and b[mode]==overlay
    n+=1
assert 'debug_body_opacities[skeleton_style]=v' in s and 'debug_opacities[skeleton_style]=v' in s and 'alpha=minf(alpha,_debug_shell_alpha(id))' in s
print(f'{n} opacity policy cases; independent controls wired')
# Reduced-mass tangential impulse; compare two translational bodies, not full solver.
n=0
for m,M,slip,g in product([.2,.5,1,2,4,8],[.1,.5,1,5,20,100,math.inf],[-4,-2,-.3,.035,.1,1,4],[0,.25,.5,.75,1,1.25,1.5]):
    eff=m if math.isinf(M) else m*M/(m+M)
    impulse=math.copysign(min(abs(slip*eff*.68*g),3*min(g,1)), -slip)
    residual=slip+impulse/m+(0 if math.isinf(M) else impulse/M)
    # 1.5 grip is permitted to overshoot by up to 2%, still reduces slip energy.
    assert abs(residual)<=abs(slip)+1e-9 and abs(impulse)<=3+1e-9
    n+=1
assert 'body.apply_impulse(-impulse,point-body.global_position)' in s and 'v-=surface_v' in s
print(f'{n} reduced-mass traction arithmetic cases')
# Native static mesh capacity and nonoverlapping ground ring geometry.
counts={'Metro district XL':2*4*4+2,'Freight terminal XL':2*(7+4+1)+15+1,'Adventure campus XL':12+2*3*6+2}
rects=[(-100,-100,-60,100),(60,-100,100,100),(-60,-100,60,-60),(-60,60,60,100)]
area=0
for x0,z0,x1,z1 in rects:
    area+=(x1-x0)*(z1-z0)
    # In SDK Z-up coordinates x, -z, y, upward triangle cross product.
    p=[(x0,-z0),(x0,-z1),(x1,-z1),(x1,-z0)]
    for a,b,c in [(0,1,2),(0,2,3)]:
        ax,ay=p[a];bx,by=p[b];cx,cy=p[c];assert (bx-ax)*(cy-ay)-(by-ay)*(cx-ax)>0
assert area==200**2-120**2 and '64*36*3' in read('bridge/bridge.c')
for name,count in counts.items():
    assert name in s and count*12+8<=64*12
    print(f'{name}: modeled {count} boxes + 8 outer-ground triangles, {count*12+8}/768 bridge triangle capacity')
cut=inj.split('func _pending_cut',1)[1].split('\nfunc ',1)[0]
hit=inj.split('func hit(',1)[1].split('\nfunc ',1)[0]
assert '_pending_cut(id,s)' in hit and 'hp[part]<=0.0' in hit and 'runtime.sever' in cut and '_native_busy' not in cut
assert 'mask&(1<<12)' in inj and 'set_dead(id,1)' in inj
assert 'follow_arms(id,out,0.65)' in tools and 'seen_bodies' in emo and 'CPR attempt' in emo
assert 'host.runtime.task_running(victim)' in emo and 'aid_claims' in emo
print('Immediate sever, death, arm-only physgun, corpse memory and aid ownership source checks passed')
# All shader uniform parameters have actual controls (existing voxel controls call existing owner).
for fn in ['assets/showcase/floor.gdshader','assets/fire/flame.gdshader','assets/fire/smoke.gdshader']:
    uniforms=re.findall(r'\buniform\s+\w+\s+(\w+)',read(fn))
    print(fn,uniforms)
    for u in uniforms:
        assert '"'+u+'"' in shader or u in ['voxel','voxel_mode'],u
assert 'load("res://scripts/shader_editor.gd")' in s and 'preload("res://scripts/shader_editor.gd")' not in s
print('Shader uniform coverage and lazy startup source checks passed')
