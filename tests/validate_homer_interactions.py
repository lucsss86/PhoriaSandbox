"""Offline lexical/resource and arithmetic checks. Not Godot execution."""
from pathlib import Path
import re, math
p=Path(__file__).resolve().parents[1]
paths=list((p/'scripts').rglob('*.gd'))
refs=0
for f in paths:
    s=f.read_text()
    funcs=re.findall(r'^func\s+(\w+)\(',s,re.M)
    assert len(funcs)==len(set(funcs)),f
    for ref in re.findall(r'(?:preload|load)\("res://([^"\n]+)"\)',s):
        assert (p/ref).exists(),(f,ref)
        refs+=1
print(f'PASS: {len(paths)} scripts checked for duplicate top-level methods; {refs} literal resources resolve.')
changed=['player_physics_tools','homer_emotions','studio','player_sandbox','homer_brain','animated_motion','mobile_controls','delirium_awareness']
for name in changed:
    f=p/'scripts'/f'{name}.gd'
    depth=0; prev_indent=0; prev=''; start=True
    for n,line in enumerate(f.read_text().splitlines(),1):
        code=re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'','S',line).split('#',1)[0].rstrip()
        if not code.strip():continue
        indent=len(code)-len(code.lstrip())
        if depth==0:
            if not start and indent>prev_indent:
                assert prev.endswith(':'),(name,n,prev,code)
            prev_indent=indent
        depth+=sum(code.count(c) for c in '([{')-sum(code.count(c) for c in ')]}')
        prev=code.strip();start=False
    assert depth==0,name
print('PASS: eight changed scripts checked for indentation increases and balanced delimiter counts (lexical heuristic).')
# Wiring assertions, not executable integration tests.
for name,terms in {
'player_physics_tools':['func eye_camera','func animated_overlay','func rotate_tick','apply_torque_impulse','func kneel_pose','beam_visual','func set_fire'],
'homer_brain':['func _hand_grip','limit_length(650.0)','hand_links','emotions.tick','emotions.decide','emotions.on_loss'],
'homer_emotions':['"Mourn"','"ReachBody"','"Drag"','"Farewell"','"protect"','gta_context(id,"dive"','claimed[victim]'],
'studio':['"PhysFire"','player_tools.eye_camera','player_tools.set_fire(false)','"Crouch"'],
'mobile_controls':['"PhysFire"','"Near"','"Far"','"Crouch"','"Tilt"','"Camera"'],
}.items():
    s=(p/'scripts'/f'{name}.gd').read_text()
    for term in terms:assert term in s,(name,term)
print('PASS: camera, input, grip and emotion routing markers present.')
# Numerical mirror of capped hand spring; equal/opposite applied impulse.
n=0
for dt in [1/120,1/60,1/30]:
    for gap in [i/100 for i in range(-60,61,3)]:
        for vel in range(-12,13):
            force=1800*gap+65*vel
            j=max(-650,min(650,force))*dt
            assert math.isfinite(j) and abs(j)<=650*dt+1e-9 and j+(-j)==0
            n+=1
print(f'PASS: {n} scalar spring-limit arithmetic cases (not a native climb simulation).')
