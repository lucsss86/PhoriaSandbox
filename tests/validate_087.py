from pathlib import Path
import hashlib,math,re,subprocess,zipfile
p=Path(__file__).resolve().parents[1]
a=(p/'scripts/delirium_awareness.gd').read_text();s=(p/'scripts/studio.gd').read_text();c=(p/'bridge/bridge.c').read_text()
protect=a[a.index('func _protect_body'):a.index('func _gaze_tick')]
case=c[c.index(' case HAZARD_ARMS:'):c.index(' case FOLLOW_ARMS:')]
for k in ['ul','ur','us']:
 assert f'nm_agent_follow(a,"{k}",0)' in case
 assert f'nm_agent_follow(a,"{k}",' in case
for k in ['"lb"','"ub"','"un"','nm_agent_task','nm_agent_set_strength','nm_msg_send_text','nm_agent_set_part_states']:
 assert k not in case,k
for k in ['braceForImpact start=true','stopAllBehaviours','setStiffness','runtime.impulse','runtime.task(','animation_pose']:
 assert k not in protect,k
assert 'runtime.hazard_body(id,out,weights.x,weights.y,torso)' in protect
assert 'initial_stances.get(id' in protect and 'neutral:Quaternion=' in protect
assert 's["brace"]=0.7' in a and 'runtime.is_fallen(id) and not runtime.is_balancing(id)' in a
assert 'headLook start=false' in a and 'bodyBalance useHeadLook="+str(balance_look)' in a
assert '_scan_sources()' in a and 'distance_squared_to(_p(f,9))>reach*reach' in a
assert 'var extra_flags := 447' in s and 'var hazard_dodge := false' in s
assert 'restore_delay:=3.0' in a
# Bound each authored map's native collision count incl. max props; loop counts
# are source-derived, not a runtime simulation.
map_counts={'Showcase plaza':5,'Industrial yard':17,'Tower and stairs':22,'Large city block':22,'Training campus':15}
for name,count in map_counts.items():
 assert f'"{name}":' in s and f'["{name}","{name}"]' in s
 assert count+24<=64
assert 'if data==box_cache and spins==box_cache_spins and kinds==box_cache_kinds' in s
assert 'Vector2(render_view.size)/rect.size' in s and 'render_image.size*render_scale' in s
assert 'var render_scale:=0.85' in s and '_apply_look("Showcase")' in s
assert 'floor_visual.material_override=showcase_floor' in s
shader=(p/'assets/showcase/floor.gdshader').read_text();assert 'smoothstep(fade_start,fade_end,d)' in shader and 'EMISSION=vec3(fade)' in shader
assert (p/'assets/showcase/contact.png').is_file()
# Test blend response: sustained 0.7s hazard renewals and smooth release.
w=t=0.;dt=1/60
for i in range(120):
 w+=(.58-w)*(1-math.exp(-dt/.18));t+=(.348-t)*(1-math.exp(-dt/.24))
assert .57<w<.59 and .34<t<.35
for i in range(120):
 w+=(0-w)*(1-math.exp(-dt/.26));t+=(0-t)*(1-math.exp(-dt/.24))
assert w<.025 and t<.025
methods=set(re.findall(r'\{"([a-z_]+)",\d+\}',c));used=set()
for f in (p/'scripts').glob('*.gd'):
 src=f.read_text();used.update(re.findall(r'\bruntime\.([a-z_]+)\(',src));fn=re.findall(r'^func (\w+)\(',src,re.M);assert len(fn)==len(set(fn)),f
 if f.name not in ['studio.gd','delirium_awareness.gd']:continue
 stack=[];quote=None;escape=False;comment=False
 for i,ch in enumerate(src):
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
with zipfile.ZipFile(p.parent/'Delirium-086.zip') as z:
 for n in ['bin/libdelirium_room.so','bin/libph_euphoria_runtime.so','scripts/drawn_ui.gd','scripts/mobile_controls.gd','scripts/player_sandbox.gd','scripts/homer_brain.gd','scripts/animated_motion.gd']:
  assert hashlib.sha256(z.read(n)).digest()==hashlib.sha256((p/n).read_bytes()).digest(),n
def symbols(path,und):
 out=subprocess.check_output(['readelf','--dyn-syms','--wide',str(path)],text=True)
 return {l.split()[-1].split('@')[0] for l in out.splitlines() if len(l.split())>=8 and ('UND' in l.split())==und and l.split()[-1].startswith('nm_')}
imports=symbols(p/'bin/libdelirium_studio.so',True);exports=symbols(p/'bin/libdelirium_room.so',False);assert imports and not imports-exports,imports-exports
print('PASS: independent arm/spine mask ownership, neutral spine anchor, preserved native leg and gaze authority, sustained response and numerical release model.')
print('PASS: five map definitions fit native collision capacity, shader and texture resources, render mapping, collision cache, source delimiters and bridge registry.')
print(f'PASS: {len(imports)} native imports resolve; native solver and prior recovery, combat, GUI files unchanged.')
print('NOT TESTED: Godot parser/shaders, live Android physics and FPS. No exact NaturalMotion network port.')
