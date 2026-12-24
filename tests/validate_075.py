from pathlib import Path
import re, subprocess, wave, hashlib
p=Path(__file__).resolve().parents[1]
b=(p/'bridge/bridge.c').read_text(); m=set(re.findall(r'\{"([a-z_]+)",\d+\}',b)); methods=set()
for f in (p/'scripts').glob('*.gd'):
 t=f.read_text(); methods.update(re.findall(r'\bruntime\.([a-z_]+)\(',t)); fn=re.findall(r'^func (\w+)\(',t,re.M); assert len(fn)==len(set(fn)),f
assert not methods-m, methods-m
print('PASS: all GDScript native calls registered; no duplicate function declarations.')
def syms(file,und):
 lines=subprocess.check_output(['readelf','--dyn-syms','--wide',str(file)],text=True).splitlines();return {l.split()[-1] for l in lines if len(l.split())>=8 and l.split()[-1].startswith('nm_') and (l.split()[6]=='UND')==und}
required=syms(p/'bin/libdelirium_studio.so',True); supplied=syms(p/'bin/libdelirium_room.so',False);assert required<=supplied,required-supplied
assert 'nm_agent_gun_ready' in required
print('PASS:',len(required),'native SDK imports resolved.')
voices=list((p/'assets/voices').glob('*.wav'));assert len(voices)==45
for v in voices:
 with wave.open(str(v)) as w: assert w.getnchannels()==1 and w.getsampwidth()==2 and w.getnframes()>1000
print('PASS: 45 original mono PCM voice files.')
if (p.parent/'d074/bin').exists():
 for name in ['libdelirium_room.so','libph_euphoria_runtime.so']:
  assert hashlib.sha256((p/'bin'/name).read_bytes()).digest()==hashlib.sha256((p.parent/'d074/bin'/name).read_bytes()).digest()
 print('PASS: previous solver libraries unchanged.')
t=(p/'scripts/homer_brain.gd').read_text(); s=(p/'scripts/studio.gd').read_text(); ps=(p/'scripts/player_sandbox.gd').read_text()
assert 'set_attacker(id,bones,1)' in t and 'runtime.gun_ready(id)' in t and 'dir=arm_dir' in t and 'runtime.weapon_shot' in t
assert 'func _witness_decide(' in t and 'func _threat_response(' in t and 'temperament' in t
assert 'FloatingWeapon.new()' in ps and 'var gun=FloatingWeapon.new();b.add_child(gun)' in s
assert 'Preview witness injury reaction' in s
print('PASS: witness, native aiming/readiness, shot and floating-geometry paths present.')
print('NOT TESTED: Godot parser, Android launch, live physical behavior or sound quality.')
