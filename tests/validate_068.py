from pathlib import Path
import re, math, hashlib
root=Path(__file__).resolve().parents[1]
a=(root/'scripts/delirium_awareness.gd').read_text(); studio=(root/'scripts/studio.gd').read_text(); bridge=(root/'bridge/bridge.c').read_text()
# Direct registered methods; no new unbound native calls.
methods=set(re.findall(r'\{"([a-z_]+)",\d+\}',bridge))
used=set(re.findall(r'\bruntime\.([a-z_]+)\(',a+studio))
assert not used-methods,used-methods
# All new configuration values have a matching controller field.
options=re.search(r'var awareness_options:Dictionary=\{([^\n]+)\}',studio)[1]
for name in re.findall(r'"([a-z_]+)":',options): assert re.search(r'^var '+name+r'\b',a,re.M),name
assert 'braceForImpact instanceIndex=' in a and 'headLook " if s["look"]' in a
assert 'upperBodyFlinch start=true' in a and 'runtime.hazard(' not in a
assert 'runtime.is_fallen(id)' in a and 'runtime.balance_profile(' in a
assert 'pedalLegs start=true' in a and 'foot_time' in a and 'lost_time' in a
assert 'spin.cross(near-t.origin)' in a and '_part_velocity(m,part,vel)' in a
# Check the ported values against exact source profile.
task=(root/'assets/gtaiv/taskParams.txt').read_text()
for key,value in {'braceDistance':0.65,'braceTargetPredictionTime':0.45,'braceReachAbsorbtionTime':0.15,'braceGrabStrength':40,'braceGrabDistance':2,'braceGrabReachAngle':1.5,'braceLegStiffness':12,'backBendAmount':-0.55,'handDistanceVertical':0.15,'handDistanceLeftRight':0.05,'handDistanceFrontBack':0.15,'noiseScale':0.1,'balanceGrabPedalRadius':0.3,'balanceGrabPedalSpeedMax':8,'balanceGrabPedalStiffness':10}.items():
    match=re.search(r'^\s*'+key+r'\s+([-\d.]+)',task,re.M);assert match and float(match[1])==value,(key,value)
# Model-level checks of swept collision math, including moving away, crossing, and stationary axes.
def hit(p,v,h,limit=.75):
    en,lv=0.,limit
    for x,y,z in zip(p,v,h):
        if abs(y)<.0001:
            if abs(x)>z:return math.inf
            continue
        a,b=(-z-x)/y,(z-x)/y
        en=max(en,min(a,b));lv=min(lv,max(a,b))
        if en>lv:return math.inf
    return en
assert abs(hit((2,0,0),(-4,0,0),(.5,.5,.5))-.375)<1e-9
assert math.isinf(hit((2,0,0),(4,0,0),(.5,.5,.5)))
assert math.isinf(hit((2,2,0),(-4,0,0),(.5,.5,.5)))
assert hit((.1,0,0),(0,0,0),(.5,.5,.5))==0
# GDScript delimiter check outside string literals and comments (not a parser).
for path in (root/'scripts').glob('*.gd'):
    t=path.read_text();t=re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|#[^\n]*','',t)
    stack=[]
    for ch in t:
        if ch in '([{':stack.append(ch)
        elif ch in ')]}':
            assert stack and stack.pop()=='([{'[')]}'.index(ch)],path.name
    assert not stack,path.name
print(f'PASS: {len(methods)} native method registrations; awareness settings, native live updates, GTA IV parameter checks, swept collision model cases, delimiters in all scripts.')
print('NOT TESTED: Godot parser, Android load, live physical behavior, exact NaturalMotion controller equivalence.')
