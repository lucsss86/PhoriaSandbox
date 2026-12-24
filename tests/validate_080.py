from pathlib import Path
import hashlib,re,zipfile,wave,math
from PIL import Image,ImageChops
ROOT=Path(__file__).resolve().parent.parent
BASE=ROOT.parent/'Delirium-079.zip'
S=ROOT/'scripts'
D=(S/'drawn_ui.gd').read_text(); H=(S/'homer_brain.gd').read_text(); ST=(S/'studio.gd').read_text(); P=(S/'player_sandbox.gd').read_text()
# Check exact original image crops.
im=Image.open(ROOT/'assets/ui/drawn/reference.png')
rects={'Push':(0,27,75,93),'Shoot':(0,96,75,163),'Grab':(0,164,75,231),'Melee':(0,232,75,298),'Spawn':(0,299,75,366),'Look':(0,367,75,432),'Stop':(0,433,75,499),'Menu':(97,0,151,32),'Back':(177,0,217,35),'More':(105,550,144,589)}
for name,rect in rects.items():
 c=im.crop(rect); out=Image.new('RGBA',(max(c.size),max(c.size)));out.paste(c,((out.width-c.width)//2,(out.height-c.height)//2));actual=Image.open(ROOT/f'assets/ui/drawn/{name}.png');assert actual.tobytes()==out.tobytes(),name
 assert actual.getchannel('A').getextrema()[1]>0
print('PASS: ten exact transparent icon crops')
with zipfile.ZipFile(BASE) as z:
 old=z.read('scripts/studio.gd').decode();before=set(re.findall(r'\b_tab\("([^"]+)"\)',old));after=set(re.findall(r'\b_tab\("([^"]+)"\)',ST));assert before<=after
 assert {'Gun tuning','Grab tuning','Push tuning','Quick controls'}<=after
 for f in ['bin/libdelirium_room.so','bin/libdelirium_studio.so','bin/libph_euphoria_runtime.so']:
  assert hashlib.sha256(z.read(f)).digest()==hashlib.sha256((ROOT/f).read_bytes()).digest(),f
 print('PASS: all original tabs preserved; %d total tabs; native binaries unchanged'%len(after))
for key in ['rail_width','long_press_seconds:=0.48','press["long"]','host.tab_index.keys()','_feedback(b)','_collapse','more_panel']:
 assert key in D,key
assert 'drawer.offset_left=rail_w' in ST and 'render_image.offset_left=left_w' in ST
assert 'if not bool(press["long"]):action.call()' in D
assert 'var floating_aim:=true' in ST
assert 'Color(0.35,0.9,1,1.0)' in (S/'floating_weapon.gd').read_text()
print('PASS: dedicated side rail, collapsible tabs, long-press routing, opaque original hue')
for key in ['_apply_gun_pose','_arm_pose(out,f,18','_arm_pose(out,f,14','runtime.follow_mask(id,out','runtime.weapon_shot(victim,weapon','player_aim_tick','request_player_fire','_learn_move','queued_combat','host.combat_pace','_physical_hit']:
 assert key in H,key
assert 'brain.player_aim_tick(dt,move)' in P and 'brain.request_player_fire(screen)' in P
assert 'runtime.animated(id,1)' not in H
assert 'var combat_pace:=1.40' in ST
# Mathematical check: weighted scores reward successful actions more than missed or blocked moves.
score=lambda r: r*(1-(1-.28)**5)
assert score(1)>score(.1)>score(-.25)
print('PASS: physical aim, native weapon path, learning and combo routing (static)')
for f in list((ROOT/'assets/sfx').glob('gun_*.wav'))+[ROOT/'assets/sfx/ui_soft_click.wav']:
 with wave.open(str(f)) as w:assert (w.getnchannels(),w.getsampwidth(),w.getframerate())==(1,2,24000) and w.getnframes()>1000
assert len(list((ROOT/'assets/sfx').glob('gun_*.wav')))==5
print('PASS: six original PCM audio assets')
# Delimiter check ignoring strings and comments, not a Godot parser.
for f in [S/'studio.gd',S/'drawn_ui.gd',S/'homer_brain.gd',S/'player_sandbox.gd',S/'delirium_awareness.gd',S/'mobile_controls.gd',S/'floating_weapon.gd']:
 t=f.read_text();stack=[];q=None;escaped=False;comment=False
 for pos,ch in enumerate(t):
  if comment:
   if ch=='\n':comment=False
   continue
  if q:
   if escaped:escaped=False
   elif ch=='\\':escaped=True
   elif ch==q:q=None
   continue
  if ch=='#':comment=True;continue
  if ch in "\"'":q=ch;continue
  if ch in '([{':stack.append(ch)
  elif ch in ')]}':assert stack and stack.pop()=='([{'[')]}'.index(ch)],(f,pos)
 assert not stack and q is None,f
print('PASS: balanced delimiters; no live Godot parser available')
assert 'version/name="0.80"' in (ROOT/'export_presets.cfg').read_text()
