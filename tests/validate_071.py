from pathlib import Path
import re, math, subprocess, sys, hashlib
root=Path(__file__).resolve().parents[1]
a=(root/'scripts/delirium_awareness.gd').read_text(); m=(root/'scripts/animated_motion.gd').read_text(); s=(root/'scripts/studio.gd').read_text(); b=(root/'bridge/bridge.c').read_text()
def block(t,name):return t.split('func '+name+'(',1)[1].split('\nfunc ',1)[0]
# The pose layer only changes relative targets; it must not exclude its actor from physics.
f=block(a,'_air_recovery_tick')
assert 'runtime.animated(id,0)' in f
assert 'runtime.animated(id,1)' not in f
for forbidden in ('runtime.animation_pose','runtime.handoff','runtime.pose_target','runtime.recover','runtime.impulse','runtime.task(id,"rise")','runtime.task(id,"highfall")','recovery.begin('):assert forbidden not in f,forbidden
assert 'runtime.follow_mask(id,goal' in f
assert 'bodyBalance start=false' in f
assert f.index('if supported_now and float(s.get("landing_support_time",0.0))')<f.index('runtime.balance_profile(')
assert 'bool(s["air_pose"]) or float(s["air_candidate"])>0.0' in block(a,'busy')
assert 'initial_stances[id]=f.duplicate()' in block(a,'tick')
assert 'motion._body_heading(f)-motion._body_heading(reference)' in block(a,'_air_stance')
assert 'if(r->agents[j]&&!r->animated[j])' in b
# Guard every full-body animation acquisition involved in the reported issue.
g=block(m,'_grounded_for_getup');assert 'up.z>0.60' in g and '_supported_part(id,f,part)' in g
p=block(m,'_supported_part');assert 'runtime.contact(id,part)' in p and 'normal.y>0.55' in p
begin=block(m,'begin');assert begin.index('if not _grounded_for_getup(id,lay)')<begin.index('runtime.animated(id,1)')
t=block(m,'tick');assert 'runtime.should_get_up' not in t and t.index('if not _grounded_for_getup(id,frames)')<t.index('and begin(id)')
assert 'float(still[id])>=1.0' in t
for name in ('locomotion','action'):
    c=block(m,name);assert c.index('not feet_supported(id)')<c.index('runtime.animated(id,1)')
assert 'not recovery.feet_supported(id)' in block(s,'_walk_actor')
assert 'if _awareness_busy(id):continue' in block(s,'_physics_process')
# Model gate examples: at apex, upside down, lying on floor and upright grounded.
def getup(up,torso_contact,normal,velocity,dwell):return up<=.60 and torso_contact and normal>.55 and velocity<.35 and dwell>=1
assert not getup(.98,False,1,0,10) # upright apex
assert not getup(.2,False,1,0,10) # horizontal apex
assert not getup(.2,True,0,0,10) # wall contact
assert not getup(.98,True,1,0,10) # upright fallen bit is not get-up
assert getup(.15,True,1,.1,1.01)
def prepare(up,spin,vy,speed,clearance):
    impact=math.sqrt(vy*vy+2*9.81*clearance) if math.isfinite(clearance) else math.inf
    return up>=.64 and spin<=4 and (impact<=9.5 or (not math.isfinite(impact) and abs(vy)<2.5)) and speed<11.5
assert prepare(.95,.2,0,0,2) and prepare(.85,.3,2,2,1)
assert not prepare(.2,.2,0,0,2) and not prepare(.95,6,-2,2,1)
assert not prepare(.95,.2,-12,12,2)
for p in (root/'bin').glob('*.so'):
    assert hashlib.sha256(p.read_bytes()).digest()==hashlib.sha256((root.parent/'d070'/'bin'/p.name).read_bytes()).digest()
print('PASS: airborne pose-only control, native stepping enabled, no unsupported get-up/walk/action acquisition, ground-contact dwell and eligibility examples, original binaries unchanged.')
print('NOT TESTED: Godot parser, Android launch, native simulation dynamics and landing success.')
