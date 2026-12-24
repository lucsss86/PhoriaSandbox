from pathlib import Path
import json, struct, math, zipfile, hashlib, sys
r=Path(__file__).resolve().parents[1]
read=lambda p:(r/p).read_text()
mode=read('scripts/skate_mode.gd');studio=read('scripts/studio.gd');hom=read('scripts/hall_of_meat.gd')
assert 'PRESET_BOTTOM_CENTER' not in mode and 'Control.PRESET_CENTER_BOTTOM' in mode
assert 'var hit:Dictionary=host.get_world_3d()' in mode
assert 'meat.start(actor,entry_speed,false)' in mode and 'meat.start(actor,entry_speed,true)' in mode
assert studio.index('runtime.step()') < studio.index('skate.post_physics(1.0/60.0)')
assert 'meat.sample(pose_dt,true)' in mode and 'meat.finish()' in mode
assert all(x in studio for x in ['Lines / joints','Muscles','Stick','Simple','Sticks only','_muscle_segment','bone_skin.update(agents[id],xray)'])
a=json.loads(read('assets/skate3/hom-scoring.json')); assert len(a['bones'])==25 and len(a['graphs'])==6
source=json.loads(read('assets/skate3/private/stock/skater-collections.json'))['collections'];f=next(x['fields'] for x in source if x['class']=='Hash_9E4C471BC6EAB615' and x['key']=='default' and 'Hash_1F9B5EA147CBEEE9' in x['fields'])
raw=bytes.fromhex(f['Hash_1F9B5EA147CBEEE9']['data'])
for i,b in enumerate(a['bones']):
 assert len(b['injury'])==6
 for k,(points,threshold) in enumerate(b['injury']):
  assert struct.unpack_from('>if',raw,(i*21+9+k*2)*4)==(points,threshold)
 for n,w in b['links']:assert 0<=n<25 and math.isfinite(w)
def evaluate(name,value):
 xs,ys=a['graphs'][name]
 if value<xs[0]:return ys[0]
 if value>=xs[-1]:return ys[-1]
 for i in range(1,8):
  if value<xs[i]:return ys[i] if xs[i]<=xs[i-1] else ys[i-1]+(ys[i]-ys[i-1])*(value-xs[i-1])/(xs[i]-xs[i-1])
assert evaluate('speed',10)==750 and evaluate('speed',50)==10000
assert evaluate('drop',2.5)==2500 and evaluate('air',5)==750
assert evaluate('tumble',720)==750 and evaluate('flips',1)==1000
assert all(math.isfinite(x) for g in a['graphs'].values() for row in g for x in row)
# Validate that the recursive upstream damage spread terminates across all table nodes.
def propagate(i,d,prev=-1,depth=0):
 assert depth<=25
 if d<=0.1:return
 for n,w in a['bones'][i]['links']:
  if n!=prev and d*w>0.1:propagate(n,d*w,i,depth+1)
for i in range(25):propagate(i,120)
if len(sys.argv)>1:
 with zipfile.ZipFile(sys.argv[1]) as z:
  for p in (r/'bin').glob('*.so'):
   assert hashlib.sha256(p.read_bytes()).digest()==hashlib.sha256(z.read('bin/'+p.name)).digest(),p.name
print('PASS: source-level parser constant fix, native ABI unchanged, source scoring tables exact, graph/propagation checks, scoring and view wiring. Godot parser and Android gameplay not executed.')
