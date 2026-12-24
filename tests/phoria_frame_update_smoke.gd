extends "res://scripts/studio.gd"
var checks:=0
var fails:=0
func check(ok:bool,label:String)->void:
	checks+=1;print("CHECK ",label," ",ok)
	if not ok:fails+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend._enter_game();frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected
	_set_session(3)
	var a=animator;var k:String=a.target_key
	check(a.entered and not k.is_empty(),"Animator entered")
	if k.is_empty():get_tree().quit(1);return
	a.set_frame_mode(true);a.length=0.5;a.timeline.max_value=a.length;a.duration_input.set_value_no_signal(a.length)
	a.seek(0.0);a.whole_pose.button_pressed=true;a.add_pose()
	check(a.frame_count()==15,"15 frames at 30 FPS")
	a.insert_frame();check(a.frame_count()==16 and absf(a.playhead-1.0/30.0)<.001,"insert shared frame")
	a.delete_frame();check(a.frame_count()==15,"delete shared frame")
	a.seek(0.0);a.frame_duration.value=15;a.physics_duration.value=0.5;a._insert("physics","balance")
	var range_key:Dictionary=a._active_range(k,0.0)
	check(not range_key.is_empty() and absf(a._range_end(k,range_key)-.5)<.001,"physics range is 15 frames")
	a.resize_range(k,range_key,1,0.411)
	check(absf(a._range_end(k,range_key)-12.0/30.0)<.001,"range resize snaps to frame")
	a.resize_range(k,range_key,1,.5)
	a.seek(0.0);a.whole_pose.button_pressed=false;a.part=16;a.frame_edit_kind="muscle"
	a.dragging=true;a.drag_start=runtime.part_frames(id)
	var initial:PackedFloat32Array=a.drag_start.duplicate()
	a._edit_actor(k,initial,Vector3.ZERO,Vector3.UP,.95)
	check(a.muscle_drag_started and a.muscle_drag_value.size()==147,"live drag has native muscle target")
	check(a.muscle_drag_mask.size()==21 and a.muscle_drag_mask[16]>0.0,"correct limb mask")
	var moved:float=0.0
	for i in range(16):
		a._tick_drag_muscle()
		var actual:PackedFloat32Array=runtime.part_frames(id)
		moved=maxf(moved,recovery._q(initial,16).angle_to(recovery._q(actual,16)))
	check(a.muscle_owned.has(k),"stable animator accepted live target")
	check(moved>.01,"native character moved during stopped edit")
	a.end_drag()
	check(a.tracks[k].keys.any(func(row):return row.kind=="muscle"),"automatic muscle key committed")
	check(not a.playing,"playback remained stopped")
	check(a.preview_pending,"edit queued automatic physical bake")
	for i in range(100):
		a.tick(1.0/60.0)
		if not a.preview_pending and not a.preview_baking:break
	check(not a.preview_pending and not a.preview_baking,"automatic preview finished")
	check(a._cached_frame(12),"physical frames cached without playback")
	check(absf(a.playhead)<.001,"selected edit frame restored")
	a.seek(1.0/30.0);a.frame_edit_kind="pose";a.dragging=true;a.drag_start=runtime.part_frames(id);a.part=16
	a._edit_actor(k,a.drag_start,Vector3.ZERO,Vector3.UP,-.2);a.end_drag()
	check(a.tracks[k].keys.any(func(row):return row.kind=="pose" and absf(float(row.t)-1.0/30.0)<.001),"automatic pose key committed")
	a._cancel_preview(true);a.preview_pending=false
	var injuries_script=preload("res://scripts/homer_injuries.gd")
	var profiles:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/gtaiv/native_weapon_power.json"))
	var pistol_ok:=true;var shotgun_ok:=true
	for limb in [1,2,3,4,5,6,13,14,15,16,17,18,19,20]:
		for name in ["pistol","baretta","deagle"]:
			var data:Dictionary=profiles[name]
			var damage:float=injuries_script.profile_damage(limb,data.damage,data.force,name)
			if 2.0*damage>=injuries_script.CAPACITY[limb]:pistol_ok=false
		var sg:Dictionary=profiles.shotgun
		var damage:float=injuries_script.profile_damage(limb,sg.damage,sg.force,"shotgun")
		if damage>=injuries_script.CAPACITY[limb] or 2.0*damage<injuries_script.CAPACITY[limb]:shotgun_ok=false
	check(pistol_ok,"two pistol hits do not exhaust fresh limbs")
	check(shotgun_ok,"two shotgun hits can exhaust fresh limbs")
	check(injuries_script.profile_damage(16,20.0,30.0,"shotgun")>injuries_script.profile_damage(16,20.0,15.0,"shotgun"),"shot strength affects local health")
	check(ProjectSettings.get_setting("application/config/name")=="Phoria:Sandbox","game display name")
	check(load("res://assets/phoria-icon.png") is Texture2D,"app icon imported")
	a.dirty=false;a.save_pending=false;_set_session(0)
	var pistol:int=sandbox._find_weapon("pistol")
	var shotgun:int=sandbox._find_weapon("shotgun")
	check(pistol>=0 and shotgun>=0,"native weapon profiles found")
	damage_mode=true;injuries.dismemberment_enabled=true
	_spawn_homer(Vector3(3,0,0),"Homer");var pid:int=selected
	var pframe:PackedFloat32Array=runtime.part_frames(pid)
	var hit:=Vector3(pframe[16*7],pframe[16*7+2],-pframe[16*7+1])
	for n in range(2):injuries.firearm_hit(pid,16,hit,sandbox.weapon_damage(pistol),sandbox.weapon_power(pistol),pistol)
	check(not runtime.is_severed(pid,16) and injuries.health(pid,16)>0.0,"native pistol limb stays attached")
	_spawn_homer(Vector3(-3,0,0),"Homer");var sid:int=selected
	var sf:PackedFloat32Array=runtime.part_frames(sid)
	var sh:=Vector3(sf[16*7],sf[16*7+2],-sf[16*7+1])
	injuries.firearm_hit(sid,16,sh,sandbox.weapon_damage(shotgun),sandbox.weapon_power(shotgun),shotgun)
	check(not runtime.is_severed(sid,16),"one shotgun hit leaves fresh limb attached")
	injuries.firearm_hit(sid,16,sh,sandbox.weapon_damage(shotgun),sandbox.weapon_power(shotgun),shotgun)
	check(runtime.is_severed(sid,16),"two shotgun hits trigger native cut")
	_spawn_homer(Vector3(0,0,3),"Homer");var hid:int=selected
	var hf:PackedFloat32Array=runtime.part_frames(hid)
	var hh:=Vector3(hf[12*7],hf[12*7+2],-hf[12*7+1])
	var prior:PackedFloat32Array=runtime.part_motion(hid)
	var result:float=sandbox.brain.weapon_reaction(hid,pistol,12,hh,Vector3.RIGHT,200.0,0.0,true)
	print("HEAD REACTION ",result," power ",sandbox.weapon_power(pistol)," dead ",runtime.is_dead(hid)," before motion size ",prior.size()," status ",runtime.last_error())
	var immediate:PackedFloat32Array=runtime.part_motion(hid)
	print("IMMEDIATE ",immediate.slice(72,78))
	for i in range(5):runtime.step()
	var after_head:PackedFloat32Array=runtime.part_frames(hid)
	print("HEAD POS ",hf.slice(84,87)," after ",after_head.slice(84,87))
	var motion:PackedFloat32Array=runtime.part_motion(hid)
	print("AFTER MOTION ",motion.size()," ",motion.slice(72,78))
	var impact:float=0.0
	if prior.size()==126 and motion.size()==126:impact=absf(motion[12*6]-prior[12*6])
	print("HEAD IMPACT ",impact)
	check(result==0.0 and impact>0.05,"fatal head hit retains native impulse")
	presentation_settings.values.touch_size=25.0;_update_layout();_rotation_tick(0.0)
	check(absf(rotation_pad.scale.x-.5)<.001 and absf(drawn_ui.touch_scale()-.5)<.001,"touch size controls rotation pad and tool rail")
	presentation_settings.values.touch_size=50.0;_update_layout();_rotation_tick(0.0)
	check(rotation_pad.scale==Vector2.ONE and absf(drawn_ui.touch_scale()-1.0)<.001,"default touch size preserved")
	print("RESULT ",checks-fails,"/",checks," failures ",fails)
	get_tree().quit(fails)
