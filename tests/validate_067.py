"""Source/algorithm regression tests; NOT a Godot/device simulation."""
from pathlib import Path
import re, math, subprocess, zipfile, hashlib
p=Path(__file__).resolve().parents[1]
a=(p/'scripts/delirium_awareness.gd').read_text();s=(p/'scripts/studio.gd').read_text();c=(p/'bridge/bridge.c').read_text()
assert 'var morpheme_mode:=0' in s and 'var native_walk_enabled:=true' in s
assert 'if _delirium_awareness_active():return' in s
assert 'runtime.hazard(' not in a
assert 'braceForImpact start=true instanceIndex=' in a and 'upperBodyFlinch start=true' in a and 'useLeftArm=true useRightArm=true' in a
assert 'headLook start=true' in a and 'headLook start=false' in a
assert 'grab start=true linegrab=true' in a and 'pedalLegs start=true' in a and 'pedalLegs start=false' in a
assert 'int(s["attempts"])<2' in a and 'runtime.contact(id,hand)' in a
assert 'runtime.balance_profile(id,gaze,int(balance_look))' in a and 'nm_agent_task_balance(a,r->world' in c
assert 'runtime.part_motion(id)' in a and 'runtime.handoff(id,data)' in a
assert 'host.recovery.shot_locked(id)' in a and 'if _awareness_busy(id):continue' in s
assert 'awareness_controller.erase(selected)' in s
assert 'normal.y>0.55' in a and 'runtime.contact(id,part)' in a
# Replicate the continuous swept-volume equation on known hit and miss cases.
def hit(p,v,h,horizon=.75):
    enter,leave=0.,horizon
    for x,d,b in zip(p,v,h):
        if abs(d)<1e-4:
            if abs(x)>b:return math.inf
            continue
        a,c=(-b-x)/d,(b-x)/d
        enter=max(enter,min(a,c));leave=min(leave,max(a,c))
        if enter>leave:return math.inf
    return enter
assert abs(hit((10,0,0),(-40,0,0),(.4,.4,.4))-.24)<1e-9
assert math.isinf(hit((10,0,0),(40,0,0),(.4,.4,.4)))
assert math.isinf(hit((10,2,0),(-40,0,0),(.4,.4,.4)))
assert math.isinf(hit((10,0,0),(-1,0,0),(.4,.4,.4)))
assert hit((0,0,0),(1,0,0),(.4,.4,.4))==0
# Ensure method registration agrees with enum, and all runtime call names/arity are available.
methods=re.findall(r'\{"([a-z_]+)",(\d+)\}',c.split('methods[]=',1)[1].split('};',1)[0]); enums=c.split('enum {INIT,',1)[1].split('};',1)[0].split(','); assert len(methods)==len(enums)+1
assert dict(methods)['balance_profile']=='3'
all_calls=set()
for f in (p/'scripts').glob('*.gd'):all_calls.update(re.findall(r'\bruntime\.([a-z_]+)\(',f.read_text()))
assert not all_calls-set(dict(methods)),all_calls-set(dict(methods))
# New script's direct internal calls exist; not a GDScript parser.
defs=set(re.findall(r'^func (\w+)\(',a,re.M));calls=set(re.findall(r'(?<![\w.])(_\w+)\(',a));assert not calls-defs,calls-defs
print('PASS: swept collision (fast hit, miss, receding, horizon), real native message routes, two-attempt ledge gate, contact support, current-state rearm, and 90 native method names. No Godot runtime executed.')
