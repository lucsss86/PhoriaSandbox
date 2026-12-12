extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected
	_set_session(3)
	var a=animator;var k:String=a.target_key
	check(a.entered and not k.is_empty(),"Animator enters")
	check(a.muscle_buttons.size()==2,"both muscle buttons support mode selection")
	check(a._muscle_policy({})==a.MUSCLE_DEVELOPER,"legacy muscle keys retain Developer")
	a._set_muscle_mode(a.MUSCLE_ADAPTIVE)
	check(a.muscle_mode==0 and a.muscle_buttons[0].text.contains("Adaptive"),"Adaptive selected")
	a._set_muscle_mode(a.MUSCLE_BALANCER)
	check(a.muscle_mode==1 and a.muscle_buttons[1].text.contains("Balance"),"Balancer Priority selected")
	a._set_muscle_mode(a.MUSCLE_DEVELOPER)
	check(a.onion_previous.button_pressed and a.onion_next.button_pressed,"both ghosts enabled by default")
	a.part=16;a.whole_pose.button_pressed=false
	var f:PackedFloat32Array=runtime.part_frames(id)
	a.playhead=0.0;a.add_pose();a.physics_duration.value=2.0;a.add_physics()
	a.playhead=0.3;a._edit_actor(k,f,Vector3.ZERO,Vector3.UP,0.9);a.add_muscular()
	var target:PackedFloat32Array=runtime.part_frames(id)
	a.playhead=1.0;a._edit_actor(k,f,Vector3.ZERO,Vector3.UP,-0.7);a.add_muscular()
	a.seek(0.6);a.part=16;a._update_overlay()
	check(a._neighbor_pose(k,0.6,true)["kind"]=="muscle" and a._neighbor_pose(k,0.6,false)["kind"]=="muscle","neighbors include muscle keys")
	check(a._neighbor_pose(k,0.6,true).get("muscle_mode",-1)==a.MUSCLE_DEVELOPER,"muscle key records native policy")
	check(a.overlay.previous[16].visible and a.overlay.following[16].visible,"both ghost meshes visible")
	check(a.overlay.outline.mesh==agents[id].nodes[16].mesh,"outline shares exact selected limb mesh")
	check(a.overlay.points[0].visible and a.overlay.points[1].visible,"parent chain visible")
	a.onion_previous.button_pressed=false
	check(not a.overlay.previous[16].visible and a.overlay.following[16].visible,"independent ghost toggle")
	a.onion_previous.button_pressed=true
	a.seek(0.0);a.toggle_play()
	check(a.playing and not a.overlay.root.visible,"ghosts hidden in playback")
	for i in range(25):a.tick(1.0/60.0)
	check(a.muscle_owned.has(k),"native muscular key owns joint drives")
	print("DRIVE ",runtime.stable_status(id)," ERROR ",a.muscle_error)
	var before:PackedFloat32Array=runtime.part_frames(id)
	a._hybrid(k,0.6,a._active_range(k,0.6),true)
	check(before==runtime.part_frames(id),"muscular pose does not overwrite physics transforms")
	var q0:Quaternion=recovery._q(before,16)
	for i in range(20):a.tick(1.0/60.0)
	var q1:Quaternion=recovery._q(runtime.part_frames(id),16)
	check(q0.angle_to(q1)>0.02,"physical movement during native muscle playback")
	a.stop()
	check(a.muscle_owned.is_empty(),"native ownership released on stop")
	a.seek(0.6);a._update_overlay()
	check(a.overlay.root.visible,"ghosts restored after stop")
	a.dirty=false;a.save_pending=false;_set_session(0)
	check(not a.entered and not is_instance_valid(a.overlay.root),"overlays removed on exit")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
