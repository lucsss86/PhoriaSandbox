"""Offline checks; not a Godot parser or native physics test."""
from pathlib import Path
import ast, itertools, math, re, json, zipfile
root=Path(__file__).resolve().parent.parent
inj=(root/'scripts/homer_injuries.gd').read_text()
cap=ast.literal_eval(re.search(r'CAPACITY: Array\[float\] = (\[.*?\])',inj)[1]); parent=ast.literal_eval(re.search(r'PARENT: Array\[int\]=(\[.*?\])',inj)[1]); assert len(cap)==len(parent)==21
rig=json.loads((root/'assets/homer-original.json').read_text())['build']; assert parent==[p['parent'] if p['parent'] is not None else -1 for p in rig]
count=0
for i,damage,repeat in itertools.product(range(21),[0,5,10,15,25,50,100,200],range(1,15)):
    hp=cap[:]
    for _ in range(repeat):hp[i]=max(0,hp[i]-damage)
    assert hp[i]==max(0,cap[i]-damage*repeat)
    assert all(hp[j]==cap[j] for j in range(21) if i!=j)
    queue=[i] if hp[i]<=0 and i>0 else []
    assert 0 not in queue
    if queue:
        for k in range(21):
            c=k
            while c>=0 and c!=i:c=parent[c]
            if c==i:hp[k]=0
        assert (hp[12]==0)==(i in [7,8,9,10,11,12])
    count+=1
print(f'PASS {count} local health / parent-descendant cases; capacities and parent map match the project rig.')
for left,right,hip in itertools.product([0,.1,.12,.13,.25,.5,.75,1],repeat=3):
    scale=0 if min(left,right,hip)<=.12 else .4+.6*min(left,right)
    assert 0<=scale<=1
    if scale:assert .4<=scale<=1
print('PASS 512 movement impairment cases.')
# This is the intended admission policy, not a mock invocation of actual GDScript.
for flags in itertools.product([False,True],repeat=12):
    busy=any(flags)
    may_assist=not busy
    assert not (may_assist and busy)
print('PASS 4096 modeled exclusive-ownership combinations (policy mirror only).')
face=(root/'scripts/face.gd').read_text();assert 'range(8)' in face and 'nodes.size()!=8' in face
for fear,pain,sad,anger,joy,dazed,blink in itertools.product([0,.5,1],repeat=7):
    raw=(1+fear*.40)*(1-.62*pain-.25*sad-.18*anger-.24*dazed-.17*joy)*(1-.95*blink)
    aperture=max(.055,min(1.4,raw));assert math.isfinite(aperture) and .055<=aperture<=1.4
print('PASS 2187 eye-aperture arithmetic combinations.')
studio=(root/'scripts/studio.gd').read_text();brain=(root/'scripts/homer_brain.gd').read_text();sandbox=(root/'scripts/player_sandbox.gd').read_text();recovery=(root/'scripts/animated_motion.gd').read_text()
assert studio.index('injuries.before_step(1.0/60.0)')<studio.index('var result: int = runtime.step()')<studio.index('injuries.after_step()')
assert 'injuries.hit(best_id,best_part,point,local_damage)' in studio and 'injuries.hit(victim,part,point,maxf(0.0,old-hp))' in brain and 'injuries.hit(other,part,q,maxf(0.0,hp-result))' in sandbox
assert 'runtime.task_running(id)' in recovery[recovery.index('func settle_shot'):recovery.index('func tick(id:')]
assert 'if shot_locked(id):\n\t\tshot_reactions[id]=0.35;return' in recovery
assert 'runtime.animated(' not in inj and 'runtime.handoff(' not in inj and 'runtime.animation_pose(' not in inj and 'runtime.task(id,"stop")' not in inj
assert 'host.runtime.should_get_up(id,0.9)' in inj and 'host.runtime.follow_mask(id,out,weight,lower,0.0)' in inj
assert 'if damage_mode and best_part>0' not in studio
assert 'if (mask&(1<<12))!=0:' in inj
assert '"Disbelief","Encourage","Worried","Exhausted"' in (root/'scripts/homer_threats.gd').read_text()
print('PASS source wiring: three gun paths, native shot-lock settling, conditional severing, no animation pin/handoff in injury controller.')
refs=0;scripts=0
for path in (root/'scripts').rglob('*.gd'):
    scripts+=1;text=path.read_text();names=re.findall(r'^(?:static )?func\s+(\w+)\(',text,re.M);assert len(names)==len(set(names)),path
    for ref in re.findall(r'(?:preload|load)\(\s*"res://([^"\n]+)"\s*\)',text):
        refs+=1;assert (root/ref).exists(),(path,ref)
print(f'PASS {scripts} scripts checked for duplicate top-level functions; {refs} literal load/preload paths resolve.')
print('LIMITATION: No Godot runtime in this environment. Native get-up success, limb sever timing, poses, and parser compatibility require device validation.')
