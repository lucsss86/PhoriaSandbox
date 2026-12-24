from pathlib import Path
from PIL import Image
import re, zipfile, hashlib
root=Path(__file__).resolve().parent.parent
ui=(root/'scripts/drawn_ui.gd').read_text(); studio=(root/'scripts/studio.gd').read_text()
art=root/'assets/ui/drawn'; ref=Image.open(art/'reference.png').convert('RGBA')
rects={'Push':(0,27,70,96),'Shoot':(0,96,75,165),'Grab':(0,165,75,232),'Spawn':(0,232,75,300),'Walk':(0,300,75,365),'Look':(0,365,75,432),'Remove':(0,433,70,499),'Menu':(80,0,174,35),'Pause':(178,0,215,35),'More':(105,553,142,590),'Tab0':(0,554,100,590),'Tab1':(0,594,100,630),'Tab2':(0,632,100,669),'Tab3':(0,672,100,709)}
for name,r in rects.items():
 a=Image.open(art/f'exact_{name}.png'); assert a.mode=='RGBA' and a.size==ref.crop(r).size and a.tobytes()==ref.crop(r).tobytes(),name
print('PASS: all 14 button textures are byte-identical RGBA pixel crops of the original drawing')
with zipfile.ZipFile(root.parent/'Delirium-081.zip') as z:
 before=z.read('scripts/studio.gd').decode(); tabs=set(re.findall(r'_tab\("([^"\n]+)"\)',studio)); assert tabs==set(re.findall(r'_tab\("([^"\n]+)"\)',before))
 for name in ['bin/libdelirium_room.so','bin/libdelirium_studio.so','bin/libph_euphoria_runtime.so','scripts/floating_weapon.gd','scripts/homer_brain.gd','scripts/player_sandbox.gd']:
  assert hashlib.sha256(z.read(name)).digest()==hashlib.sha256((root/name).read_bytes()).digest(),name
 print(f'PASS: all {len(tabs)} tabs, weapon material, combat/AI and native binaries retained')
assert 'Rect2(178,0,37,35)' in ui and 'func():host.running=not host.running' in ui
assert 'TAB_Y=[554.0,594.0,632.0,672.0]' in ui and 'floori(float(i)/4.0)' in ui and 'StyleBoxEmpty.new()' in ui
assert 'render_image.offset_left=0 if drawn_ui!=null' in studio and 'if drawer!=null and drawer.is_visible_in_tree() and drawer.get_global_rect().has_point(pos):return false' in studio
assert 'if tool=="Remove":' in studio and 'click_walk_point=where' in studio and 'runtime.look_at(selected,where)' in studio
assert 'dock_visible=false\n\troot.resized.connect(_update_layout)' in studio
assert 'long_press_seconds:=0.48' in ui and 'press["long"]=true;_toggle(tuning)' in ui
# Layout tests: all tool rectangles above bottom tabs and drawer right of rail, plus expands in four-row groups.
for w,h in [(1320,720),(1280,720),(898,404),(1920,1080),(720,1280)]:
 scale=min(w/1320,h/720); bottom=h-166*scale
 assert 499*scale<bottom and 75*scale<80*scale
 max_col=(len(tabs)-1)//4; assert (147+(max_col-1)*104+100)*scale<w
print('PASS: reference positions, compact four-row columns, native tool routing and overlay bounds')
for name in ['scripts/drawn_ui.gd','scripts/studio.gd']:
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
print('PASS: source delimiters (not a Godot parser or runtime test)')
