extends "res://scripts/studio.gd"
var fails:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:fails+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("demo")
func snap(path:String)->void:
	for i in range(4):await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
func demo()->void:
	_set_stage("Empty");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected
	_set_session(3);var a=animator;var k:String=a.target_key
	a.project_title="Euphoria Studio Test";a.workspace.title_edit.text=a.project_title
	a.length=3.0;a.duration_input.set_value_no_signal(3.0);a.timeline.max_value=3.0
	var base:PackedFloat32Array=runtime.part_frames(id)
	a.whole_pose.button_pressed=true;a.add_pose();a.physics_duration.value=2.5;a._insert("physics","full euphoria")
	a.part=14;a.whole_pose.button_pressed=false;a.playhead=.5;a._edit_actor(k,base,Vector3.ZERO,Vector3.FORWARD,.7);a.add_muscular()
	a.playhead=1.25;a._edit_actor(k,base,Vector3.ZERO,Vector3.FORWARD,-.6);a.add_muscular()
	a.seek(.75);a.part=14;a.choose_tool("Move");target=Vector3(0,.85,0);yaw=.2;pitch=.10;distance=3.9
	check(a.workspace.behavior.get_item_text(0)=="Full Euphoria","Full Euphoria first")
	check(a.workspace.behavior.item_count>20,"native behavior catalog populated")
	check(a.muscle_buttons.size()==2,"existing muscle keys retained")
	await snap("/mnt/data/Animator-Keys.png")
	a.edit_fps=24;a.set_frame_mode(true);a.choose_tool("Behavior")
	await snap("/mnt/data/Animator-Behaviors.png")
	a.choose_tool("Camera");a.set_frame_mode(false);a.seek(0);a.toggle_play()
	var start_yaw:float=yaw
	for i in range(40):
		yaw=start_yaw+float(i)*.012
		await get_tree().physics_frame
	check(a.playing,"camera movement does not stop animation")
	a.stop();a.save();a.export_bvh()
	check(FileAccess.file_exists(a.project_path),"saved project exists")
	check(FileAccess.file_exists("user://animations/exports/Euphoria Studio Test_"+k+".bvh"),"BVH written")
	var n:int=a.tracks[k].keys.size();a.undo();check(a.tracks[k].keys.size()<n,"undo key addition");a.redo();check(a.tracks[k].keys.size()==n,"redo key addition")
	a.dirty=false;a.save_pending=false
	a.length=1.5;a.duration_input.set_value_no_signal(1.5);a.timeline.max_value=1.5;a.project_title="Euphoria Animation Demo";a.start_export()
	var guard:int=0
	while a.recording and guard<240:
		await get_tree().process_frame;guard+=1
	check(FileAccess.file_exists(a.record_path),"MP4 written")
	if FileAccess.file_exists(a.record_path):DirAccess.copy_absolute(ProjectSettings.globalize_path(a.record_path),"/mnt/data/Animator-Simulation.mp4")
	if not is_instance_valid(frontend):_initialize_frontend()
	frontend.show_menu();frontend._switch_tab("Animator")
	await snap("/mnt/data/Animator-Gallery.png")
	print("RESULT ",fails," failures");get_tree().quit(fails)
