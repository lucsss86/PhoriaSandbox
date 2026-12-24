extends "res://scripts/studio.gd"
var fails:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1;print("CHECK ",label," ",ok)
	if not ok:fails+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("demo")
func snap(path:String)->void:
	for i in range(5):await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
func demo()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend._enter_game();frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	_set_session(3);var a=animator;var k:String=a.target_key
	a.project_title="Cinematic Studio";a.workspace.title_edit.text=a.project_title
	a.length=2.0;a.duration_input.set_value_no_signal(2.0);a.timeline.max_value=2.0
	a.whole_pose.button_pressed=true;a.add_pose()
	var view0:=Transform3D(Basis.IDENTITY,Vector3(3,1.8,4)).looking_at(Vector3(0,.9,0))
	var view1:=Transform3D(Basis.IDENTITY,Vector3(-3,1.4,4)).looking_at(Vector3(0,.9,0))
	cam.global_transform=view0;a.add_camera();var ck:String=a.camera_key
	check(a.cameras.size()==1 and a.tracks[ck].keys.size()==1,"cinematic key creates camera")
	a.seek(2.0);a.cameras[ck].global_transform=view1;a.add_camera()
	check(a.cameras.size()==1 and a.tracks[ck].keys.size()==2,"second camera key uses same track")
	a.seek(1.0);check(a.cameras[ck].global_position.distance_to(view0.origin.lerp(view1.origin,.5))<.01,"interpolated camera position")
	check(a.cameras[ck].global_basis.get_rotation_quaternion().angle_to(view0.basis.get_rotation_quaternion().slerp(view1.basis.get_rotation_quaternion(),.5))<.01,"interpolated camera orientation")
	a.preview_camera=true;a.camera_tick();check(cam.global_transform.is_equal_approx(a.cameras[ck].global_transform),"preview uses shot camera")
	check(not a.cameras[ck].visible,"camera marker hidden in preview")
	a.preview_camera=false;a.choose_tool("Camera");a.camera_tick();check(a.cameras[ck].visible,"editor freecam shows marker")
	a.seek(0.0);a.choose_tool("Lamp");cam.global_transform=Transform3D(Basis.IDENTITY,Vector3(2,3,2)).looking_at(Vector3(0,1,0));a.scene_lighting.add_lamp();var lk:String=a.target_key
	check(a.lights.has(lk) and a.bindings[lk].type=="light","lamp registered")
	var light_pose:Transform3D=a.lights[lk].global_transform
	a.scene_lighting.configure(lk,{"color":Color("ffd39a"),"energy":5.0,"range":12.0,"angle":40.0,"shadows":true})
	check(is_equal_approx(a.scene_lighting.properties(lk).energy,5.0),"lamp parameters applied")
	a.seek(2.0);var end_pose:Transform3D=light_pose;end_pose.origin+=Vector3(-2,0,0);a._apply(lk,end_pose);a.add_pose();a.seek(1.0)
	check(a.lights[lk].global_position.distance_to(light_pose.origin.lerp(end_pose.origin,.5))<.01,"lamp pose interpolation")
	a.scene_lighting.set_sky({"top":Color("42608b"),"horizon":Color("f0bba6"),"bottom":Color("687b91")})
	check(environment.background_mode==Environment.BG_SKY and environment.sky.sky_material.sky_top_color.is_equal_approx(Color("42608b")),"custom sky applied")
	a.workspace.refresh_lamp();target=Vector3(0,1,0);yaw=.30;pitch=.12;distance=5.7
	await snap("/mnt/data/Animator-V5-Lighting.png")
	a.choose_tool("Move");a.target_key=ck;a._refresh_tracks();a.seek(0.75)
	await snap("/mnt/data/Animator-V5-Camera.png")
	a.workspace.toggle_sky();await snap("/mnt/data/Animator-V5-Sky.png");a.workspace.toggle_sky()
	a.save();var project:String=a.project_path;a.load_saved()
	check(a.cameras.has(ck) and a.tracks[ck].keys.size()==2,"camera restored")
	check(a.lights.has(lk) and is_equal_approx(a.scene_lighting.properties(lk).energy,5.0),"lamp restored")
	check(a.scene_lighting.sky_settings.top.is_equal_approx(Color("42608b")),"sky restored")
	var path:String=a.scene_lighting.export_camera();var doc:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path));check(doc.cameras.size()==1 and doc.animations[0].channels.size()==2,"glTF camera animation channels")
	var gd:=GLTFDocument.new();var state:=GLTFState.new();check(gd.append_from_file(path,state)==OK,"Godot can import glTF camera")
	DirAccess.copy_absolute(path,"/mnt/data/Animator-V5-Camera.gltf")
	a.seek(0.0);a.start_export();check(a.recording,"MP4 recording starts")
	var guard:=0
	while a.recording and guard<500:
		await get_tree().process_frame;guard+=1
	check(not a.recording and FileAccess.file_exists(a.record_path),"MP4 export completes")
	if FileAccess.file_exists(a.record_path):DirAccess.copy_absolute(ProjectSettings.globalize_path(a.record_path),"/mnt/data/Animator-V5-Cinematic.mp4")
	a.leave();check(not a.lights[lk].visible and not a.scene_lighting.sky_active,"leave restores normal scene lighting")
	print("RESULT ",checks-fails,"/",checks," passed");get_tree().quit(fails)
