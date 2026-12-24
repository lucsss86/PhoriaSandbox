extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func snapshot(path:String)->void:
	for i in range(6):await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
func begin()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend._enter_game();frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer");var id:int=selected
	_set_session(3);var a=animator;var k:String=a.target_key
	a.project_title="Puppeteer and Euphoria";a.workspace.title_edit.text=a.project_title
	a.length=2.0;a.duration_input.set_value_no_signal(2.0);a.timeline.max_value=2.0
	var base:PackedFloat32Array=runtime.part_frames(id)
	a.whole_pose.button_pressed=true;a.add_pose();a.whole_pose.button_pressed=false
	a.part=16;a.part_picker.select(16);a.choose_tool("Puppeteer")
	var hand:Vector3=agents[id].nodes[16].global_position
	a.drag_start=base;a.drag_point=hand;a.playhead=.4;a._puppet(hand+Vector3(.15,.45,-.12));a.add_pose()
	target=Vector3(0,.85,0);yaw=.1;pitch=.09;distance=3.5
	a._update_time();await snapshot("/mnt/data/Animator-V3-Puppeteer.png")
	a.physics_duration.value=1.6;a._insert("physics","full euphoria")
	a.playhead=.7;a.physics_duration.value=.65;a._insert("reaction","full euphoria","headLook start=true")
	a.playhead=.9;a.physics_duration.value=.5;a.event_data={"type":"shot","part":9,"point":agents[id].nodes[9].global_position,"local_point":Vector3.ZERO,"direction":Vector3.RIGHT,"strength":100.0};a._insert("reaction","full euphoria");a.event_data.clear()
	a.seek(.4);a.choose_tool("Behavior")
	for i in range(a.workspace.behavior.item_count):
		if a.workspace.behavior.get_item_text(i)=="headLook":a.workspace.behavior.select(i);a.workspace._select_behavior(i);break
	await snapshot("/mnt/data/Animator-V3-Behaviors.png")
	a.choose_tool("Camera");a.start_export()
	var guard:int=0
	while a.recording and guard<600:
		await get_tree().process_frame;guard+=1
	if FileAccess.file_exists(a.record_path):DirAccess.copy_absolute(ProjectSettings.globalize_path(a.record_path),"/mnt/data/Animator-V3-Demo.mp4")
	print("V3 EXPORT ",FileAccess.file_exists(a.record_path)," errors ",a.behavior_errors)
	a.dirty=false;a.save_pending=false;get_tree().quit(0)
