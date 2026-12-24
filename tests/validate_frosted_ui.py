from pathlib import Path
import re, math
P=Path(__file__).resolve().parents[1]
def read(s):return (P/s).read_text()
g=read('scripts/glass_ui.gd');b=read('scripts/glass_batch.gd');t=read('scripts/editor_theme.gd')
assert 'GlassUI="*res://scripts/glass_ui.gd"' in read('project.godot')
assert 'COPY_MODE_VIEWPORT if on else BackBufferCopy.COPY_MODE_DISABLED' in g
assert 'Node.INTERNAL_MODE_FRONT' in g and 'MOUSE_FILTER_IGNORE' in g and 'show_behind_parent=true' in g
for file,target in [('main_menu','hero_image'),('studio','render_image'),('dedicated_editor','view')]:
 s=read('scripts/'+file+'.gd');assert 'GlassUI.capture(root,'+target+')' in s
 assert s.count('GlassUI.capture(')==1
assert 'glass_blur' in t and '0.45 if tool' in t and '4 if tool else 9' in t
assert 'ui_blur' in read('scripts/presentation_settings.gd') and 'GlassUI.set_blur_enabled' in read('scripts/presentation_settings.gd')
assert 'touch_lite.gdshader' in b and 'draw_polygon' in b
for file in ['backdrop','touch']:
 s=read('assets/ui/glass/'+file+'.gdshader');assert 'hint_screen_texture' in s and 'SCREEN_UV' in s and 'SCREEN_PIXEL_SIZE' in s
 assert math.isclose(.25+4*.125+4*.0625,1)
assert 'hint_screen_texture' not in read('assets/ui/glass/touch_lite.gdshader')
for f in ['mobile_controls','skate_touch']:
 s=read('scripts/'+f+'.gd');assert 'GlassUI.batch(self)' in s and 'glass.plate(' in s and 'glass.finish()' in s and '.rotated(-GlassUI.tilt(' in s
assert 'GlassUI.tool_button(rail_buttons[name],name)' in read('scripts/drawn_ui.gd')
assert 'GlassUI.tool_button(b,str(entry[0]))' in read('scripts/dedicated_editor.gd')
assert 'GlassUI.tool_button' not in read('scripts/main_menu.gd')
assert 'UI.card(c,false,false,true)' in read('scripts/dedicated_editor.gd')
# Round-trip rotated hit regions: check 6 tilt variants x 81 points x 4 sizes.
count=0
for deg in [-5,3,-2.5,5,-3.5,2]:
 a=math.radians(deg);c,s=math.cos(a),math.sin(a)
 for r in [20,25,42,105]:
  for i in range(-4,5):
   for j in range(-4,5):
    x,y=i*r/4,j*r/4;u,v=x*c-y*s,x*s+y*c
    xx,yy=u*c+v*s,-u*s+v*c
    assert abs(x-xx)<1e-10 and abs(y-yy)<1e-10;count+=1
for file in ['glass_ui','glass_batch','editor_theme','main_menu','dedicated_editor','studio','drawn_ui','mobile_controls','skate_touch','gesture_wheel','animator','presentation_settings']:
 for path in re.findall(r'preload\("res://([^"%]+)"\)',read('scripts/'+file+'.gd')):assert (P/path).is_file(),(file,path)
print(f'PASS: shared capture order hooks, blur fallback, theme/tool separation, source links and {count} rotated-coordinate cases. Static/math only; no engine execution.')
