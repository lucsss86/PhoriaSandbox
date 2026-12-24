from pathlib import Path
import re, subprocess, wave, zipfile, hashlib, math
p=Path(__file__).resolve().parents[1]
b=(p/'bridge/bridge.c').read_text(); m=set(re.findall(r'\{"([a-z_]+)",\d+\}',b)); methods=set()
for f in (p/'scripts').glob('*.gd'):
 t=f.read_text(); methods.update(re.findall(r'\bruntime\.([a-z_]+)\(',t)); fn=re.findall(r'^func (\w+)\(',t,re.M);assert len(fn)==len(set(fn)),f
assert not methods-m, methods-m
print('PASS: native method registration and duplicate declaration checks')
base=p.parent/'Delirium-076.zip'
with zipfile.ZipFile(base) as z:
 for path in ['bin/libdelirium_room.so','bin/libdelirium_studio.so','bin/libph_euphoria_runtime.so']:
  assert hashlib.sha256(z.read(path)).hexdigest()==hashlib.sha256((p/path).read_bytes()).hexdigest()
 for v in (p/'assets/voices').glob('*.wav'):
  assert hashlib.sha256(z.read(str(v.relative_to(p)))).digest()==hashlib.sha256(v.read_bytes()).digest()
assert len(list((p/'assets/voices').glob('*.wav')))==45
with wave.open(str(p/'assets/sfx/game_pop.wav')) as w: assert w.getnchannels()==1 and w.getsampwidth()==2 and w.getnframes()>1000
print('PASS: 3 native binaries and original 45 voices unchanged; new sound valid PCM')
t=(p/'scripts/homer_brain.gd').read_text(); ps=(p/'scripts/player_sandbox.gd').read_text(); studio=(p/'scripts/studio.gd').read_text()
fire=t[t.index('func _fire_gun('):t.index('func _pickup(')]
assert 'runtime.weapon_shot(target,weapon' in fire and 'reaction_shot' not in fire and 'runtime.gun_ready(id)' in fire
assert 'shot_feedback' in fire and fire.index('shot_feedback')<fire.index('runtime.ray_pick')
assert 'time>=float(a.get("next_fire",0.0))' in t
assert 'role in ["Cop","Bandit"] else -1' in ps and 'head.add_child(hat)' in ps
assert 'entries.size()>48' in t and 'identities[id]=next_identity' in t and 'memory_bias(a,b)' in t and 'recall(id,b)' in t
assert 'walk_pace:=0.78' in t and '_turn_toward(id,' in t and 'bodyBalance useBodyTurn=true' in t
assert 'Inspect selected Homer' in studio and 'Physical walk pace' in studio
assert math.isclose((.78-.55)/.55, .41818181818)
print('PASS: native shot path, repeat trigger, role hats/equipment, bounded memories, native turn and pace source checks')
print('NOT TESTED: Godot GDScript parser, Android runtime, actual gun firing, gait speed, hat alignment, or emotional decision quality')
