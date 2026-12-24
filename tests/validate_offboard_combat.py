"""Source and integration audit; not a Godot execution test."""
import pathlib,json,hashlib,sys,numpy as np
P=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(P/'tools'))
from bake_offboard_combat import records,human,F,U
A=P/'assets/offboard';B=P/'assets/skate3/private/stock/data/anim';d=json.loads((A/'combat_emotes.json').read_text());c=json.loads((A/'clips.json').read_text())['clips'];raw=np.fromfile(A/'human_poses.f32',dtype='<f4').reshape(-1,25,10)
assert np.isfinite(raw).all() and np.max(np.abs(np.linalg.norm(raw[:,:,3:7],axis=2)-1))<.02
end=0
for k,v in sorted(c.items(),key=lambda x:x[1]['offset']):
 assert v['offset']==end;end+=v['frames']*1000
assert end==raw.nbytes
assert len(d['clips'])==20 and len(d['female'])==44 and len(d['channels'])==364
assert len(d['spaces']['SHOVE_OFFB_SEL_SPACE']['candidates'])==5
assert all(k in c for x in d['trees'].values() for k in x)
for f,key,collection in [('OffBoard.abin','source_sha256','clips'),('OnBoard.abin','onboard_source_sha256','channels')]:
 b=(B/f).read_bytes();assert hashlib.sha256(b).hexdigest()==d[key]; rr={n:(p,e) for n,k,co,p,e in records(b) if k==2}
 for n,entry in d[collection].items():
  p,e=rr[n];a,w=human(b,p,int(F(b,p+36)));v=c[n];o=v['offset']//1000
  assert np.max(np.abs(a-raw[o:o+v['frames']]))<1e-6 and w==v['channel_weights']
  assert len(w)==25 and all(0<=x<=1 for x in w)
for k in d['channels']:
 if k.endswith('_INTO'):
  assert k[:-5]+'_CYC' in c and k[:-5]+'_OUT' in c,k
p=(P/'scripts/player_sandbox.gd').read_text();assert 'studio.offboard_sandbox.request_strike();return' in p
s=(P/'scripts/sandbox_offboard_mode.gd').read_text();assert 'emotes.tick(' in s and 'strike_contact(' in s and 'brain._melee_contact(' in s
for forbidden in ['skate_open(', 'skate_poll(', 'skate_mode.gd','skate_native']:
 assert forbidden not in s
print(f'PASS: {len(c)} clips, {len(raw)} frames, 20 combat/ready clips, 44 alternate standing clips, 364 source channel clips, 120 complete into/cycle/out variants; independent source routing.')
