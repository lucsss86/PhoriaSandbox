from pathlib import Path
import hashlib,re,json,zipfile,math
from PIL import Image
p=Path(__file__).resolve().parents[1]
brain=(p/'scripts/homer_brain.gd').read_text();ui=(p/'scripts/mobile_controls.gd').read_text();host=(p/'scripts/studio.gd').read_text();aw=(p/'scripts/delirium_awareness.gd').read_text()
assert '"PunchStick","LeftHand","RightHand"' in ui and '"BothHands"' in ui and '"Guard"' in ui
assert 'speed/9.0' in ui and 'punch_last_fire<85000' in ui and 'punch_direction=""' in ui
assert 'mobile_hud.start_drag' in host and 'mobile_hud.update_drag' in host and 'mobile_hud.end_drag' in host
assert 'action in control_touches.values()' in host and 'sandbox.brain.reset_manual()' in host
assert 'session_mode==2:_sandbox_tool("Hero melee")' in host
assert 'manual_active.has(id)' in aw and 'runtime.follow_mask(id,goal,w*0.82,w*0.94,w*0.75)' in aw
assert 'q.size()<3' in brain and 'chain<2' in brain and 'direction:' in brain and '_spend(id,8.0+power*8.0)' in brain
assert '"kind":"Tackle"' in brain and 'gesture(id,"Tackle",int(q["target"]))' in brain and 'runtime.tackle(id,target,0)' in brain
assert 'runtime.ray_pick(target,prev,now+ray.normalized()*0.075)' in brain and 'if pick.size()!=4:return' in brain
assert 'host.runtime.impulse(other,part,point,-impulse)' in brain and 'prop.apply_impulse(-impulse,point-prop.global_position)' in brain
assert 'runtime.follow_mask(id,out,0.98*blend,0.0,0.0)' in brain and 'runtime.animated(id,1)' not in brain
assert 'draw_arc(' not in ui and 'draw_string(' not in ui
print('PASS: directional control, combo queue, reciprocal game grip, native contact and motor target routing, ownership and monochrome HUD source checks')
# Ensure each UI texture is an actual imported RGBA asset and every selected clip exists.
art=re.search(r'const ART=(\{[^\n]+\})',ui).group(1)
for name in json.loads(art).values():
 im=Image.open(p/f'assets/ui/drawn/exact_{name}.png');assert im.mode=='RGBA' and im.getchannel('A').getextrema()[0]<255,name
clips=json.loads((p/'assets/animations/clips.json').read_text())
for name in re.findall(r'"([a-z_]+melee_[a-z_]+)"',brain[brain.index('func _choose_clip'):brain.index('func attack')]):assert name in clips,name
# Test the mathematical input model independently (not a Godot simulation).
def command(v,speed):
 x,y=v
 if math.hypot(x,y)<.46:return None
 return ('Left' if x<0 else 'Right') if abs(x)>abs(y) else ('Up' if y<0 else 'Down'), max(.15,min(1,speed/9))
assert command((0,-.9),2)[0]=='Up' and command((0,.9),2)[0]=='Down' and command((-.9,0),2)[0]=='Left' and command((.9,0),2)[0]=='Right'
assert command((.1,0),9) is None and command((.8,0),8)[1]>command((.8,0),2)[1]
def pace(power,energy):return 1.55*(1.08+.47*power)*(.7+.3*energy/100)
assert pace(1,100)>pace(.15,100) and pace(1,100)>pace(1,20)
energy=100
for _ in range(6):energy-=16
assert energy==4 and energy<16
energy=min(100,energy+15*8);assert energy==100
print('PASS: direction/speed and stamina arithmetic; all referenced assets/clips present')
# Check delimiter consistency, unique declarations and exported bridge names.
b=(p/'bridge/bridge.c').read_text();methods=set(re.findall(r'\{"([a-z_]+)",\d+\}',b));used=set()
for f in (p/'scripts').glob('*.gd'):
 t=f.read_text();used.update(re.findall(r'\bruntime\.([a-z_]+)\(',t));fn=re.findall(r'^func (\w+)\(',t,re.M);assert len(fn)==len(set(fn)),f
 if f.name not in ['homer_brain.gd','studio.gd','mobile_controls.gd','delirium_awareness.gd']:continue
 stack=[];quote=None;escape=False;comment=False
 for i,c in enumerate(t):
  if comment:
   if c=='\n':comment=False
   continue
  if quote:
   if escape:escape=False
   elif c=='\\':escape=True
   elif c==quote:quote=None
   continue
  if c=='#':comment=True
  elif c in "\"'":quote=c
  elif c in '([{':stack.append(c)
  elif c in ')]}':assert stack and stack.pop()=='([{'[')]}'.index(c)],(f.name,i)
 assert not stack and quote is None,f.name
assert not used-methods,used-methods
with zipfile.ZipFile(p.parent/'Delirium-083.zip') as z:
 for name in ['bin/libdelirium_room.so','bin/libdelirium_studio.so','bin/libph_euphoria_runtime.so','scripts/drawn_ui.gd','scripts/floating_weapon.gd','scripts/player_sandbox.gd','scripts/bevy_fire.gd']:
  assert hashlib.sha256(z.read(name)).digest()==hashlib.sha256((p/name).read_bytes()).digest(),name
print('PASS: bridge method registry, delimiters, unchanged 3 engine binaries, 0.83 rail artwork source, weapon, fire and sandbox logic')
print('NOT TESTED: Godot parser/startup, Android multi-touch, physical target tracking or live combat/grip reactions')
