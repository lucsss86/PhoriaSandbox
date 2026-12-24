"""Validate baked data against the supplied ABIN and original SQT tracks.
This is a data/math test; it does not execute the Godot scripts.
"""
import sys,pathlib,json,math,struct
P=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(P/'tools'))
from bake_offboard_selection import extract
A=P/'assets/offboard'; clips=json.loads((A/'clips.json').read_text())['clips']; g=json.loads((A/'selection_graph.json').read_text()); b=(P/'assets/skate3/private/stock/data/anim/OffBoard.abin').read_bytes()
for k,v in extract(b,{n:clips[n] for n in g["attributes"]}).items(): assert g[k]==v

def delta(p,x,y):
    span=p['maximum']-p['minimum']
    if span>0.0000152587890625:x/=span;y/=span
    if p['mode']==1 and x>y:return 1-x+y
    if p['mode']==2:return min(abs(y-x),1-abs(y-x))
    return y-x

def select(space,inputs):
    return min(space['candidates'],key=lambda c:sum(p['weight']*delta(p,inputs[p['name']],y)**2 for p,y in zip(space['parameters'],c['values'])))['clip']

assert len(g['spaces'])==9
mapping=json.loads((A/'jump_land_map.json').read_text());jumps=set();stops=set()
for n,s in g['spaces'].items():
    for c in s['candidates']:
        assert select(s,dict(zip((p['name'] for p in s['parameters']),c['values'])))==c['clip'],(n,c)
        (jumps if n.startswith('SS_NB_JUMP') else stops).add(c['clip'])
assert len(jumps)==32 and jumps==set(mapping) and len(stops)==28
# Stop selector follows forward cadence, not nearest rounded quarter.
s=g['spaces']['NB_RUN_FWD_INTO_STAND_0'];assert select(s,{'CADENCESTARTPERCENT':0.01})=='NB_RUN_FWD_25_INTO_STAND_0';assert select(s,{'CADENCESTARTPERCENT':0.99})=='NB_RUN_FWD_0_INTO_STAND_0'
# Authored landing branch window begins halfway through the clip.
assert g['attributes']['NB_LAND_BIG_GRND_0_INTO_STAND']['CANBRANCH']=={'start':.5,'end':1.,'value':1.}
raw=(A/'human_poses.f32').read_bytes(); count=0; maxerr=0
for n,t in g['trajectories'].items():
    c=clips[n];assert len(t['xz'])==c['frames'] and t['fps']==c['fps']
    for i,(x,z) in enumerate(t['xz']):
        a,_,b=struct.unpack_from('<3f',raw,c['offset']+i*1000+28);maxerr=max(maxerr,abs(a-x),abs(b-z));count+=1
    assert all(math.isfinite(x) and math.isfinite(z) for x,z in t['xz'])
assert maxerr<1e-6
print(f'PASS: 9 selection spaces, all 60 candidates self-select, 129 attribute tables, {len(g["trajectories"])} trajectories / {count} samples match bank (max error {maxerr:.3g} m).')
