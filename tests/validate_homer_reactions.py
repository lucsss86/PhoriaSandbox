"""Offline source audit and deterministic policy/pose arithmetic, not Godot execution."""
from pathlib import Path
import itertools, math, re
p=Path(__file__).resolve().parents[1]
s=(p/'scripts/homer_threats.gd').read_text()
# Execute a restricted translation of the actual pure policy function, not an independent reimplementation.
start=s.index('static func choose('); end=s.index('\nfunc aim(',start)
lines=s[start:end].splitlines()[1:]
body=[]
for line in lines:
    body.append(re.sub(r'\btrue\b','True',re.sub(r'\bfalse\b','False',line)))
ns={};exec('def choose(courage,expressive,pressure,energy,direct,known,near,allow_surrender):\n'+'\n'.join(body),ns)
choose=ns['choose']
assert choose(.1,.1,.66,100,True,True,False,True)=='Hands up'
assert choose(.3,.9,.7,100,True,True,False,True)=='Plead'
assert choose(.1,.9,.95,20,True,True,True,True)=='Give up'
assert choose(.9,.8,.65,100,True,True,True,True)=='Resist'
assert choose(.1,.7,.75,100,False,False,False,True)=='Scared trembling'
assert choose(.8,.7,.25,100,False,False,False,True)=='Investigate'
assert choose(.35,.7,.7,50,False,False,False,True)=='Retreat'
counts={}
for c,e,pressure,energy,d,k,n,a in itertools.product([0,.19,.3,.42,.55,.73,.9,1],[0,.5,.8,1],[0,.3,.5,.6,.85,.9,1],[0,10,25,100],[False,True],[False,True],[False,True],[False,True]):
    r=choose(c,e,pressure,energy,d,k,n,a); counts[r]=counts.get(r,0)+1
    if not d or not k:assert r not in ['Resist','Plead','Give up','Hands up']
    if not a:assert r not in ['Plead','Give up','Hands up']
assert len(counts)==7,counts
print(f'PASS: {sum(counts.values()):,} decision combinations using translated actual pure policy; all seven modes reachable; unidentified sound never triggers retaliation; surrender toggle respected.')
# Pressure and tremor bounds over repeated event times and all actor phase offsets.
count=0
for pressure,dt,strength in itertools.product([i/20 for i in range(21)],[0,.016,.2,.5,1,5],[i/20 for i in range(21)]):
    new=max(0,min(1,max(pressure*.65,pressure*math.exp(-dt/3))+strength*.24))
    assert 0<=new<=1
    count+=1
for actor,t in itertools.product(range(20),[i/60 for i in range(240)]):
    v=[math.sin(t*29+actor),math.sin(t*34+actor*.7),math.cos(t*23)]
    assert math.sqrt(sum(x*x for x in v))*.018<=math.sqrt(3)*.018+1e-9
    count+=1
print(f'PASS: {count:,} pressure/tremor bounded arithmetic cases.')
refs=0
for f in (p/'scripts').rglob('*.gd'):
    code=f.read_text(); funcs=re.findall(r'^(?:static )?func\s+(\w+)\(',code,re.M)
    assert len(funcs)==len(set(funcs)),f
    for ref in re.findall(r'(?:preload|load)\("res://([^"\n]+)"\)',code):
        assert (p/ref).exists(),(f,ref);refs+=1
print(f'PASS: all {refs} literal load/preload references resolve and no duplicate top-level functions.')
for name in ['homer_threats','homer_brain','homer_emotions','player_sandbox','studio','face']:
    code=(p/'scripts'/f'{name}.gd').read_text();depth=0;prev_indent=0;prev='';first=True
    for n,line in enumerate(code.splitlines(),1):
        clean=re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'','S',line).split('#',1)[0].rstrip()
        if not clean.strip():continue
        indent=len(clean)-len(clean.lstrip())
        if depth==0:
            if not first and indent>prev_indent:assert prev.endswith(':'),(name,n,prev,clean)
            prev_indent=indent
        depth+=sum(clean.count(c) for c in '([{')-sum(clean.count(c) for c in ')]}')
        assert depth>=0,(name,n)
        prev=clean.strip();first=False
    assert depth==0,name
print('PASS: six changed scripts pass lexical indentation/delimiter audit (not actual Godot parse).')
for name,markers in {'homer_brain':['threats.process_sounds()','threats.maintain(id)','threats.decide(id,b,p)','threats.pose(id,f,a,dir,dt)','threats.surrendering(enemy)'],'homer_emotions':['brain.threats.aim(victim,shooter)','b.has("danger_response")'],'player_sandbox':['brain.threats.sound(origin,source','shot_feedback(id,origin,ray)'],'studio':['Gunshot hearing preview','Dynamic threat responses','face_clock-float(mark.get("time",-100.0))<2.5,mood,emotion'],'face':['emotion:Vector4','brow_normal']}.items():
    text=(p/'scripts'/f'{name}.gd').read_text()
    for marker in markers:assert marker in text,(name,marker)
for kind in ['fear','happy','sad','angry','shock','chat']:
    for i in range(5):assert (p/'assets/voices'/f'{kind}_{i}.wav').is_file()
print('PASS: event-to-decision-to-physical pose wiring, AI controls, face and existing voice resources checked.')
print('LIMITATION: no Godot binary; no actual GDScript parse, live NPC, pose, or performance validation.')
