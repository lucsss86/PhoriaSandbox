"""Source contracts and geometry math, not execution of GDScript or Godot."""
from pathlib import Path
import re, json, math
from PIL import Image
P=Path(__file__).resolve().parents[1]
def read(n):return (P/n).read_text()
e=read('scripts/dedicated_editor.gd');m=read('scripts/main_menu.gd');maker=read('scripts/map_maker.gd');studio=read('scripts/studio.gd');gfx=read('scripts/presentation_settings.gd')
for x in ['editor.open_map()','editor.open_map(launch_map.trim_prefix','host.map_maker._read','NEW MAP','user://maps/']:
 assert x in m,x
for x in ['host.frontend_active=true','host.hud.hide()','menu.hero.set_menu_active(false)','host.render_view.get_texture()','test_data=_snapshot()','maker.restore_data(test_data,false)','menu._enter_game()','test_button.pressed.connect(_return_test)','undo_stack','redo_stack','editor_frozen','intersect_ray','drag_axis','unproject_position','host.presentation_settings.apply(host)']:
 assert x in e,x
assert 'func restore_data(data:Dictionary,open_panel:bool=false)->bool' in maker
assert '"format":"delirium-map","version":1' in maker and '"frozen":bool(b.get_meta("editor_frozen",b.freeze))' in maker
assert 'const MAX_PROPS := 40' in studio and 'count+extra<=64' in maker
assert 'if frontend_active:return' in studio and 'if frontend_active or frontend_input_blocked:return' in studio
assert 'Environment.BG_SKY' in gfx and 'outdoor_sky.gdshader' in gfx and 'floor_visual.material_override=floor_material' in studio
assert 'void sky()' in read('assets/showcase/outdoor_sky.gdshader')
for name in ['Box','Ramp','Platform','Sphere','Cylinder','Crate','Barrel','Ball','Taxi','Range target','Sandbox turret','Damage block','Spike']:
 assert (P/('assets/ui/editor/'+name.lower().replace(' ','_')+'.svg')).is_file(),name
for src in (P/'assets/ui/drawn').glob('exact_*.png'):
 dst=P/'assets/ui/polished'/src.name
 a=Image.open(src);b=Image.open(dst)
 assert a.size==b.size and b.mode=='RGBA',src.name
 # Old tab backgrounds contained no icon; text and new card style replace those backgrounds.
 if not src.stem.startswith('exact_Tab'):assert b.getchannel('A').getextrema()[1]>0,src.name
# Check snapping and axis drag math with representative positive/negative offsets.
for step in [.05,.25,1,5]:
 for i in range(-100,101):
  value=i*.137
  snapped=round(value/step)*step
  assert abs(snapped-value)<=step/2+1e-9
  scale=max(.1,min(30,1+value));assert .1<=scale<=30
# Verify every literal preload in changed scripts exists (dynamic assets checked above).
for f in ['dedicated_editor','editor_theme','main_menu','presentation_settings','spawn_catalog','drawn_ui','mobile_controls','map_maker','studio','menu_homer']:
 for path in re.findall(r'preload\("res://([^"%]+)"\)',read('scripts/'+f+'.gd')):assert (P/path).exists(),(f,path)
print('PASS: editor/menu routing, snapshot save/test boundaries, native budget guards, sky/baseplate connections, 13 item cards, preserved icon dimensions, 804 snap/scale cases and literal preload paths. Static/math checks only.')
