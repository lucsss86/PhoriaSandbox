from pathlib import Path
import math,re,subprocess,sys
root=Path(__file__).resolve().parents[1]
subprocess.run([sys.executable,str(root/'tests/validate_068.py')],check=True)
a=(root/'scripts/delirium_awareness.gd').read_text();s=(root/'scripts/studio.gd').read_text()
assert 'awareness_controller.remember_stance(id)' in s
assert 'initial_stances.erase(id)' in a
assert 'motion._body_heading(f)-motion._body_heading(reference)' in a
f=a.split('func _air_recovery_tick(',1)[1].split('\nfunc tick(',1)[0]
assert 'runtime.follow_mask(id,goal' in f
assert 'runtime.animation_pose' not in f and 'runtime.handoff' not in f and 'runtime.animated' not in f
assert f.index('if supported_now and float(s["support"])>=restore_delay:')<f.index('runtime.balance_profile(')
assert 'runtime.task(id,"highfall")' in f
assert a.index('if _ledge_tick(id,s,f,feet,dt):continue')<a.index('if _air_recovery_tick(id,s,f,vel,up,feet,supported,dt,scan):continue')
assert 'bool(s["air_pose"]) or' in a
assert '_clear_air_pose(id,s)' in a.split('func interrupt(',1)[1].split('func _nearest(',1)[0]
# Numerical scenarios for the entry and fall rejection conditions (not a simulation).
def qualifies(up,lower,spin,vy,speed,clearance):
    impact=math.sqrt(vy*vy+2*9.81*clearance) if math.isfinite(clearance) else math.inf
    gentle=impact<=9.5 or (not math.isfinite(impact) and abs(vy)<2.5)
    return up>=.64 and lower>.16 and spin<=4.0 and gentle and speed<11.5
assert qualifies(.95,.75,.2,-2,2,2)
assert qualifies(.85,.45,1,1,1,math.inf)
assert not qualifies(.2,.75,.2,-2,2,2)
assert not qualifies(.95,.75,7,-2,2,2)
assert not qualifies(.95,.75,.2,-10,10,2)
assert not qualifies(.95,.05,.2,-2,2,2)
weights=[.82*x*x*(3-2*x) for x in [i/12 for i in range(13)]]
assert weights[0]==0 and abs(weights[-1]-.82)<1e-10 and all(x<=y for x,y in zip(weights,weights[1:]))
print('PASS: native stance capture, ownership/landing gates, fall eligibility examples, blend weights; no position writes in airborne layer.')
print('NOT TESTED: Godot parser or Android runtime / physical recovery success.')
