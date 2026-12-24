extends "res://scripts/studio.gd"
var failures:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected
	_set_session(3)
	var a=animator;var k:String=a.target_key
	var base:PackedFloat32Array=runtime.part_frames(id)
	a.part=14;a.whole_pose.button_pressed=false
	a.playhead=0.0;a.add_pose();a.physics_duration.value=2.0;a.add_physics()
	a.playhead=0.25;a._edit_actor(k,base,Vector3.ZERO,Vector3.FORWARD,1.2);a.add_muscular()
	a.playhead=0.75;a._edit_actor(k,base,Vector3.ZERO,Vector3.FORWARD,-1.1);a.add_muscular()
	a.playhead=0.50;a._edit_actor(k,base,Vector3.ZERO,Vector3.FORWARD,0.1);a._update_time();a._update_overlay()
	a.part_picker.select(14)
	target=Vector3(0,0.85,0);yaw=0.05;pitch=0.08;distance=3.9
	for i in range(8):await get_tree().process_frame
	check(a.overlay.outline.visible,"selected limb mesh visible in renderer")
	check(a.overlay.previous[14].visible and a.overlay.following[14].visible,"both colored pose ghosts visible")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/mnt/data/Delirium-Animator-Muscle-Preview.png")
	# Real scene ray selects the actual arm, not an overlay.
	var arm:Vector3=agents[id].nodes[14].global_position
	var from:Vector3=arm+Vector3(0,0,2)
	check(a.pick(from,(arm-from).normalized()) and a.part==14,"ray selects actual limb through nonphysical overlays")
	a.end_drag()
	a.onion_next.button_pressed=false;a.save()
	check(FileAccess.file_exists(a.project_path),"timeline saved")
	a.load_saved()
	check(not a.onion_next.button_pressed and a.onion_previous.button_pressed,"onion preferences restored from save")
	var count:=0
	for track in a.tracks.values():
		for key in track["keys"]:
			if key.kind=="muscle":count+=1
	check(count==2,"muscular keys survive save/load")
	a.dirty=false;a.save_pending=false
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
