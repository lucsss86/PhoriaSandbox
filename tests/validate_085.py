from pathlib import Path
import hashlib, re, subprocess, zipfile
p=Path(__file__).resolve().parents[1]
a=(p/'scripts/delirium_awareness.gd').read_text(); b=(p/'scripts/homer_brain.gd').read_text(); s=(p/'scripts/studio.gd').read_text(); c=(p/'bridge/bridge.c').read_text()
assert 'restore_delay:=3.0' in a
fresh=a[a.index('func _fresh_idle'):a.index('func _upright_tick')]
assert 'host.drag_id==id' in fresh and 'not _foot_support(id,f,3)' in fresh and 'not _foot_support(id,f,6)' in fresh
assert 'w*0.42' in a and 'float(s["upright_ground"])>=0.25' in a
assert 'runtime.rearm_idle(id,data,yaw)' in a and 'nm_agent_set_part_states(b,f,c/13)' in c
assert 's["brace"]=0.7' in a and 's["brace"]=0.28' not in a
assert 'maxf(float(s["brace"]),0.25)' in a and 'braceForImpact instanceIndex=' in a
assert '_attention(f,s)' in a and 'stiffness=5 damping=1' in a
assert int(re.search(r'var extra_flags\s*:=\s*(\d+)',s)[1]) == 511 ^ 64
assert 'var hazard_dodge := false' in s
assert 'nm_agent_follow(a,"ua",weight)' in c and 'host.runtime.follow_arms(id,out,' in b
assert 'var combat_pace:=2.25' in s and '0.20,0.43' in b and 'committed' in b
# Basic delimiter and unique declaration checks, not a GDScript parser.
methods=set(re.findall(r'\{"([a-z_]+)",\d+\}',c)); used=set()
for f in (p/'scripts').glob('*.gd'):
 t=f.read_text();used.update(re.findall(r'\bruntime\.([a-z_]+)\(',t));fn=re.findall(r'^func (\w+)\(',t,re.M);assert len(fn)==len(set(fn)),f
 if f.name not in ['homer_brain.gd','studio.gd','delirium_awareness.gd']:continue
 stack=[];quote=None;escape=False;comment=False
 for i,ch in enumerate(t):
  if comment:
   if ch=='\n':comment=False
   continue
  if quote:
   if escape:escape=False
   elif ch=='\\':escape=True
   elif ch==quote:quote=None
   continue
  if ch=='#':comment=True
  elif ch in "\"'":quote=ch
  elif ch in '([{':stack.append(ch)
  elif ch in ')]}':assert stack and stack.pop()=='([{'[')]}'.index(ch)],(f.name,i)
 assert not stack and quote is None,f.name
assert not used-methods,used-methods
print('PASS: recovery grounding and held-actor guard, hazard duration and target continuity, default reaction mask, arm-only aim, combat timing, bridge registry and source delimiters')
with zipfile.ZipFile(p.parent/'Delirium-084.zip') as z:
 for n in ['bin/libdelirium_room.so','bin/libph_euphoria_runtime.so','scripts/drawn_ui.gd','scripts/mobile_controls.gd']:
  assert hashlib.sha256(z.read(n)).digest()==hashlib.sha256((p/n).read_bytes()).digest(),n
print('PASS: original solver libraries and UI preserved')
def symbols(path,und):
 out=subprocess.check_output(['readelf','--dyn-syms','--wide',str(path)],text=True)
 return {l.split()[-1].split('@')[0] for l in out.splitlines() if len(l.split())>=8 and ('UND' in l.split())==und and l.split()[-1].startswith('nm_')}
imports=symbols(p/'bin/libdelirium_studio.so',True);exports=symbols(p/'bin/libdelirium_room.so',False);assert imports and not imports-exports,imports-exports
print(f'PASS: all {len(imports)} native SDK imports resolve')
print('NOT TESTED: Godot parser/startup, Android live recovery, hazard reactions, aim or punch speed')
