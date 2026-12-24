from pathlib import Path
import zipfile,hashlib
from PIL import Image
root=Path(__file__).resolve().parent.parent
s=(root/'scripts/delirium_awareness.gd').read_text(); ui=(root/'scripts/drawn_ui.gd').read_text(); studio=(root/'scripts/studio.gd').read_text()
assert 'var restore_delay:=3.0' in s and '"restore_delay":3.0' in studio
assert 'not (held or feet)' in s and 'if _upright_tick(id,s,f,dt):continue' in s
assert 'runtime.handoff(id,data)>=0' in s and 'runtime.balance_profile(id,Vector3.ZERO,0)' in s
assert 'runtime.grab(id,host.drag_part,anchor,host.grab_smoothed)' in s
assert 'q*host.grab_anchor_local' in s
new=s[s.index('func _clear_upright'):s.index('func tick(dt:float)')]
assert not any(x in new for x in ['runtime.animated(id,1)','animation_pose','runtime.recover(','runtime.task(id,"rise")'])
assert 'runtime.follow_mask(id,goal,w*0.82,w*0.94,w*0.75)' in new
assert 'runtime.is_severed(id,part)' in new and 'recent_hit' in new
assert 'host._toggle_camera)' in ui and 'host._switch_mode)' in ui
for name in ['Camera','Mode']:
 im=Image.open(root/f'assets/ui/drawn/exact_{name}.png');assert im.mode=='RGBA' and im.size==(36,36) and im.getchannel('A').getextrema()==(0,255)
# Eligibility dwell model: reset on unsafe pose; held actors do not need floor.
def timer(seq):
 t=0; fired=[]
 for i,e in enumerate(seq):
  t=t+1/60 if e else 0
  if t+1e-5>=3: fired.append(i+1);t=0
 return fired
assert timer([True]*179)==[] and timer([True]*180)==[180]
assert timer([True]*179+[False]+[True]*180)==[360]
with zipfile.ZipFile(root.parent/'Delirium-082.zip') as z:
 for name in ['bin/libdelirium_room.so','bin/libdelirium_studio.so','bin/libph_euphoria_runtime.so','scripts/homer_brain.gd','scripts/player_sandbox.gd','scripts/floating_weapon.gd']:
  assert hashlib.sha256(z.read(name)).digest()==hashlib.sha256((root/name).read_bytes()).digest(),name
print('PASS: source wiring, 180-step continuous confirmation model, transparent icon assets, no animation/pin path, native/AI binaries unchanged')
# Delimiter validation for all changed scripts. Does not replace Godot parser.
for name in ['scripts/drawn_ui.gd','scripts/delirium_awareness.gd','scripts/studio.gd']:
 t=(root/name).read_text();stack=[];quote=None;escape=False;comment=False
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
  elif c in ')]}':assert stack and stack.pop()=='([{'[')]}'.index(c)],(name,i)
 assert not stack and quote is None,name
print('PASS: source delimiters; Godot runtime untested')
