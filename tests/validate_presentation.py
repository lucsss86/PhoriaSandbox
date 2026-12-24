"""Static contract checks; not a Godot parse or runtime test."""
import re, json
from pathlib import Path
P=Path(__file__).resolve().parents[1]
def read(name):return (P/name).read_text()
menu=read('scripts/main_menu.gd'); settings=read('scripts/presentation_settings.gd'); studio=read('scripts/studio.gd'); hero=read('scripts/menu_homer.gd');boot=read('scripts/boot_intro.gd');project=read('project.godot')
for name in ['Maps','Settings','Credits','Updates']:
 assert '"'+name+'"' in menu
assert 'run/main_scene="res://boot.tscn"' in project and 'boot_splash/show_image=false' in project
assert 'config/name="Delirium - By PVCPC"' in project # keep existing user:// directory
assert 'settings.lighting' in studio and 'config.lighting' in hero and 'lighting(host.environment' in settings
assert 'if frontend_active:return' in studio and 'if frontend_active or frontend_input_blocked:return' in studio
assert 'host._set_stage(launch_map)' in menu and 'host._set_session(launch_mode)' in menu
assert 'func _set_session(next:int)' in studio and 'Sandbox Player Mode' in studio
assert 'host.render_view.render_target_update_mode=SubViewport.UPDATE_DISABLED' in menu
assert 'host.hud.show()' in menu and 'host.frontend_input_blocked=false' in menu
assert 'func _apply_look' not in studio and 'DELIRIUM LIGHTING PRESETS' not in studio
assert 'floor_visual.material_override=floor_material' in studio
assert 'func _refresh_shadow_mode' in studio and 'key_light.shadow_enabled=shadows' in studio
assert 'WaveMotion.target' in hero and 'runtime.part_frames(actor)' in hero and 'bank.retarget' not in hero
assert 'delirium-icon-closed.png' in menu and 'Tween.TRANS_BOUNCE' in menu
assert 'ConfigFile.new()' in settings and 'load_awareness' in settings
for group in ['Graphics','Controls','Physics','Reactions','AI','Gameplay','Audio','General']:assert '"'+group+'":' in settings
for name in ['scripts/main_menu.gd','scripts/menu_homer.gd','scripts/presentation_settings.gd','scripts/boot_intro.gd','boot.tscn']:
 s=read(name)
 for path in re.findall(r'(?:preload|load)\("res://([^"%]+)"\)',s):assert (P/path).exists(), (name,path)
# All previews exist and names correspond to maps in the source scene list.
maps=re.search(r'const MAPS:Array\[String\]=\[(.*?)\]',menu).group(1)
maps=re.findall(r'"([^"]+)"',maps)
for i,m in enumerate(maps):assert (P/f'assets/ui/map_previews/{i:02}.svg').exists() and '"'+m+'"' in studio,m
assert len(maps)==24
# Verify the source pose bank used by the menu and all prior gesture data still exist.
clips=json.loads(read('assets/offboard/clips.json'))['clips']
assert all(k in clips for k in ['NB_STAND_0_CYC','GESTURE_WAVE','GESTURE_PEACE','GESTURE_FLEX','GESTURE_SHRUG'])
# Verify property routing: every directly-set key is declared in the original studio.
for group in ['Controls','Physics','Reactions','Gameplay','Audio']:
 rows=re.search(r'"'+group+r'":\s*(\[.*?\])(?:,\n|\n)',settings,re.S).group(1)
 keys=re.findall(r'\["([^"]+)",',rows)
 special={'fov','touch_size','touch_opacity','touch_left','injuries','master_volume','voice_enabled','voice_volume','morpheme_mode','morpheme_budget','fire_voxel','fire_smoke','fire_radius','fire_duration'}
 for k in keys:
  if k not in special:assert re.search(r'\bvar '+re.escape(k)+r'\b',studio),(group,k)
print(f'PASS: {len(maps)} map routes and schematics, shared lighting, startup, settings, animation, native property routing and gameplay menu boundary. Static checks only.')
