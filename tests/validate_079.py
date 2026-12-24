from pathlib import Path
import re, subprocess, zipfile, hashlib
p=Path(__file__).resolve().parents[1]
b=(p/'bridge/bridge.c').read_text(); methods=set(re.findall(r'\{"([a-z_]+)",\d+\}',b)); used=set()
for f in (p/'scripts').glob('*.gd'):
 t=f.read_text();used.update(re.findall(r'\bruntime\.([a-z_]+)\(',t));names=re.findall(r'^func (\w+)\(',t,re.M);assert len(names)==len(set(names)),f
assert used<=methods,used-methods
assert {'start_fire','update_fire','is_burning'}<=methods
get=lambda lib: subprocess.check_output(['readelf','-Ws',str(p/'bin'/lib)],text=True)
bridge=get('libdelirium_studio.so'); sdk=get('libdelirium_room.so')
imports=set(re.findall(r'\bUND\s+(nm_\w+)\b',bridge));exports=set(re.findall(r'\b(?:GLOBAL|WEAK)\s+DEFAULT\s+\d+\s+(nm_\w+)\b',sdk));assert imports<=exports,imports-exports
print(f'PASS: bridge method registration; {len(imports)} native imports resolved')
with zipfile.ZipFile(p.parent/'Delirium-078.zip') as z:
 for name in ['bin/libdelirium_room.so','bin/libph_euphoria_runtime.so']:
  assert hashlib.sha256(z.read(name)).digest()==hashlib.sha256((p/name).read_bytes()).digest(),name
print('PASS: native solver and Morpheme binaries unchanged from 0.78')
f=(p/'scripts/bevy_fire.gd').read_text();s=(p/'scripts/studio.gd').read_text();c=(p/'scripts/spawn_catalog.gd').read_text()
for snippet in ['12.0+40.0*r*r','5.0 if voxel','rng.randf()<0.1','rng.randf()<0.12','rng.randf_range(0.45,0.85)','rng.randf_range(2.5,4.0)','VOXEL=0.07','range(21)','runtime.start_fire(id,hp)','runtime.update_fire(id,1,hp)','runtime.is_burning(id)','runtime.animated(id,0)','var duration:=6.0','var damage_per_second:=25.0']:
 assert snippet in f,snippet
assert '"fire":' in c and 'fire_system.add(at)' in c
assert s.index('fire_system.gameplay(1.0/60.0)') < s.index('var result: int = runtime.step()')
assert 'fire_system.active(id)' in s and 'fire_system.active(id)' in (p/'scripts/player_sandbox.gd').read_text()
for name in ['flame','smoke']:
 t=(p/f'assets/fire/{name}.gdshader').read_text();assert 'void fragment()' in t and 'fbm(' in t and t.count('{')==t.count('}')
print('PASS: Bevy emission constants, native fire routing, AI arbitration, spawn catalog and shader source checks')
print('NOT TESTED: Godot GDScript/shader compilation, device rendering, fire spread, performance, or native reaction behavior')
