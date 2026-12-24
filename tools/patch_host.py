from pathlib import Path
import sys
base=Path(sys.argv[1]);out=Path(sys.argv[2]);out.mkdir(exist_ok=True)
def patch(name, pairs):
    p=base/name;s=p.read_text()
    for a,b in pairs:
        assert a in s,(name,a[:100]);s=s.replace(a,b,1)
    (out/name).write_text(s)
patch('studio.gd',[
('const SESSION_NAMES=["Playroom","GTA IV Hero","Physical Homer","Animator","Skate 3"]','const SESSION_NAMES=["Playroom","GTA IV Hero","Physical Homer","Animator","Skate 3","Sandbox Player Mode"]\nconst OffboardSandbox=preload("res://scripts/sandbox_offboard_mode.gd")\nvar offboard_sandbox'),
('sandbox=PlayerSandbox.new(self)','sandbox=PlayerSandbox.new(self)\n\toffboard_sandbox=OffboardSandbox.new(self)\n\toffboard_sandbox.health=ProgressBar.new()\n\toffboard_sandbox.health.max_value=200\n\toffboard_sandbox.health.show_percentage=true\n\toffboard_sandbox.health.mouse_filter=Control.MOUSE_FILTER_IGNORE\n\trender_image.add_child(offboard_sandbox.health)\n\toffboard_sandbox.health.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)\n\toffboard_sandbox.health.offset_left=18\n\toffboard_sandbox.health.offset_right=198\n\toffboard_sandbox.health.offset_top=-40\n\toffboard_sandbox.health.offset_bottom=-18\n\toffboard_sandbox.health.hide()'),
('if click_walk_id==selected:_cancel_click_walk()','if offboard_sandbox!=null and offboard_sandbox.actor==selected:offboard_sandbox.leave()\n\tif click_walk_id==selected:_cancel_click_walk()'),
('if sandbox!=null:\n\t\tsandbox.beam_tick()','if offboard_sandbox!=null:offboard_sandbox.hud_tick()\n\tif sandbox!=null:\n\t\tsandbox.beam_tick()'),
('"Native Skate 3 skating, off-board movement and Hall of Meat"]','"Native Skate 3 skating, off-board movement and Hall of Meat", "Board-free Skate offboard locomotion, parkour, fists, physgun and gun"]'),
('if next==4 and (skate==null or not skate.can_enter()):','if next==5 and (offboard_sandbox==null or not offboard_sandbox.ready()):\n\t\t_mode_notice("Sandbox Player requires the offboard animation bank. Install assets/offboard from the patch.");return\n\tif next==4 and (skate==null or not skate.can_enter()):'),
('if session_mode==4 and skate!=null and skate.active:skate.leave()','if session_mode==5 and offboard_sandbox!=null:offboard_sandbox.leave()\n\tif session_mode==4 and skate!=null and skate.active:skate.leave()'),
('sandbox.roles[selected]="Hero" if session_mode==1 else "Controlled Homer"','sandbox.roles[selected]="Hero" if session_mode in [1,5] else "Controlled Homer"'),
('session_mode=next;player_mode=next in [1,2]','session_mode=next;player_mode=next in [1,2,5]'),
('if next==2:_sandbox_tool("Hero melee")','if next in [2,5]:_sandbox_tool("Hero melee")'),
('sandbox.spawn("Hero" if session_mode==1 else "Controlled Homer",Vector3.ZERO)','sandbox.spawn("Hero" if session_mode in [1,5] else "Controlled Homer",Vector3.ZERO)'),
('func _hero_jump()->void:\n','func _hero_jump()->void:\n\tif session_mode==5 and offboard_sandbox!=null:\n\t\toffboard_sandbox.request_jump();return\n'),
('KEY_J:\n\t\t\t\t\tif agents.has(sandbox.hero):\n\t\t\t\t\t\t_release_native_authority(sandbox.hero);recovery.cancel(sandbox.hero);runtime.task(sandbox.hero,"jump")\n\t\t\t\t\treturn','KEY_J:_hero_jump();return\n\t\t\t\tKEY_SPACE:\n\t\t\t\t\tif session_mode==5:_hero_jump();return\n\t\t\t\tKEY_O:\n\t\t\t\t\tif session_mode==5:offboard_sandbox.request_climb();return\n\t\t\t\tKEY_X:\n\t\t\t\t\tif session_mode==5:offboard_sandbox.request_release();return\n\t\t\t\tKEY_H:\n\t\t\t\t\tif session_mode==5 and Input.is_physical_key_pressed(KEY_SHIFT):offboard_sandbox.request_gesture("G_BODYTWEAK_NB_CYC_CANNONBALL");return'),
('if _skate_owns(id) or (injuries!=null and injuries.owns(id)):return false','if _skate_owns(id) or (offboard_sandbox!=null and offboard_sandbox.owns(id)) or (injuries!=null and injuries.owns(id)):return false'),
('if best_id>=0 and _skate_owns(best_id) and tool in ["Grab","Push","Shoot","Melee","Blast"]:skate.bail("sandbox interaction")','if best_id>=0 and _skate_owns(best_id) and tool in ["Grab","Push","Shoot","Melee","Blast"]:skate.bail("sandbox interaction")\n\tif best_id>=0 and offboard_sandbox!=null and tool in ["Grab","Push","Shoot","Melee","Blast"]:offboard_sandbox.interrupt(best_id)'),
('func _set_stage(which:String) -> void:\n','func _set_stage(which:String) -> void:\n\tif offboard_sandbox!=null:offboard_sandbox.leave()\n'),
('_button(tab,"Jump",_hero_jump)\n\t_button(tab,"Sprint toggle",_sprint_toggle)','_button(tab,"Jump",_hero_jump)\n\t_button(tab,"Offboard climb / pull up (O)",func():\n\t\tif session_mode==5:offboard_sandbox.request_climb())\n\t_button(tab,"Offboard release ledge (X)",func():\n\t\tif session_mode==5:offboard_sandbox.request_release())\n\tfor gesture_name in ["CANNONBALL","FLAIL","JUMPKICK","SWAN_DIVE","TORPEDO"]:\n\t\t_button(tab,"Air gesture: "+gesture_name,func():\n\t\t\tif session_mode==5:offboard_sandbox.request_gesture("G_BODYTWEAK_NB_CYC_"+gesture_name))\n\t_button(tab,"Sprint toggle",_sprint_toggle)'),
('if click_walk_id<0:return\n\tvar id:int=click_walk_id','if click_walk_id<0:return\n\tif session_mode==5:_cancel_click_walk();return\n\tvar id:int=click_walk_id'),
])
patch('player_sandbox.gd',[
('if studio.session_mode==1:\n\t\t_hero_strike_start();return','if studio.session_mode in [1,5]:\n\t\t_hero_strike_start();return'),
('brain.player_aim_tick(dt,move)\n\tplayer_tools.tick(dt,move)','if studio.session_mode!=5:\n\t\tbrain.player_aim_tick(dt,move)\n\t\tplayer_tools.tick(dt,move)\n\telse:\n\t\tvar f:PackedFloat32Array=studio.runtime.part_frames(hero) if studio.agents.has(hero) else PackedFloat32Array()\n\t\tif f.size()==147:player_tools.update_head_tracking(hero,f,dt)'),
('if not roles.has(id):continue\n\t\tif studio.fire_system','if not roles.has(id):continue\n\t\tif studio.session_mode==5 and id==hero:\n\t\t\tif studio.recovery.action_states.has(id):\n\t\t\t\tstudio.recovery.action_tick(id,dt);_hero_strike_contact(dt)\n\t\t\telse:\n\t\t\t\tif hero_queued:_hero_strike_start()\n\t\t\t\tstudio.offboard_sandbox.tick(move,dt)\n\t\t\tcontinue\n\t\tif studio.fire_system'),
('if id==hero:player_tools.reset();hero=-1;hero_melee.clear();hero_queued=false','if id==hero:\n\t\tif studio.offboard_sandbox!=null:studio.offboard_sandbox.leave()\n\t\tplayer_tools.reset();hero=-1;hero_melee.clear();hero_queued=false'),
('func clear()->void:\n\tplayer_tools.reset()','func clear()->void:\n\tif studio.offboard_sandbox!=null:studio.offboard_sandbox.leave()\n\tplayer_tools.reset()'),
])
