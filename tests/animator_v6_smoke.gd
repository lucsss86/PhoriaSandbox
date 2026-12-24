extends "res://scripts/studio.gd"
var checks:=0
var fails:=0
func check(ok:bool,label:String)->void:
	checks+=1;print("CHECK ",label," ",ok)
	if not ok:fails+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("demo")
func demo()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend._enter_game();frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer");_set_session(3)
	var a=animator;var w=a.workspace;var k:String=a.target_key
	check(w.setup_complete and is_instance_valid(w.workspace_delete_button),"workspace fully initialized")
	check(a.delete_buttons.size()==3 and a.delete_buttons.has(w.workspace_delete_button),"all delete controls registered")
	a.clear_key_selection();check(a.delete_buttons.all(func(b):return b.disabled),"delete controls disabled without selection")
	a.length=1.0;a.duration_input.set_value_no_signal(1.0);a.timeline.max_value=1.0
	a.whole_pose.button_pressed=true;a.add_pose();a.seek(.5);a.add_pose();a.seek(0.0)
	check(a.tracks[k].keys.size()==2,"two keys")
	a.select_timeline_key(k,1);check(a.delete_buttons.all(func(b):return not b.disabled),"all delete controls enabled with selection");w.workspace_delete_button.pressed.emit();check(a.tracks[k].keys.size()==1 and is_equal_approx(float(a.tracks[k].keys[0].t),0.0),"delete only selected key")
	a.undo();check(a.tracks[k].keys.size()==2,"undo selected deletion")
	a.clear_key_selection();a.delete_key();check(a.tracks[k].keys.size()==2,"no deletion without selection")
	check(a.delete_buttons.all(func(b):return b.disabled),"delete controls disabled after selection cleared")
	a.set_frame_mode(true);a.lanes._begin(Vector2(a.lanes._x(.5)+1,6));check(a.selected_key_index()==1,"frame cell selects exact key")
	a.clear_key_selection();a.set_frame_mode(false);a.seek(.25);a.physics_duration.value=.5;a._insert("physics","full euphoria")
	a._insert("reaction","full euphoria","headLook start=true")
	var keys:Array=a.tracks[k].keys;var reaction_index:int=-1
	for i in range(keys.size()):
		if keys[i].kind=="reaction":reaction_index=i;break
	a.select_timeline_key(k,reaction_index);a.delete_key();check(a.tracks[k].keys.size()==3 and a.tracks[k].keys.any(func(f):return f.kind=="physics"),"delete behavior without deleting underlying physics")
	a.undo();check(a.tracks[k].keys.size()==4,"undo behavior deletion")
	# Restore a simple animation for the remaining tests.
	for i in range(a.tracks[k].keys.size()-1,-1,-1):
		if a._is_range(a.tracks[k].keys[i]):a.select_timeline_key(k,i);a.delete_key()
	a.choose_tool("Camera");a.choose_tool("Move");check(a.freecam_enabled and free_move,"freecam persists on tool switch")
	a.choose_tool("Camera");check(not a.freecam_enabled and not free_move,"camera toggle off")
	w.toggle_shelf();w.select_spawn_category("Geometry");w.layout()
	for i in range(4):await get_tree().process_frame
	w.layout();await get_tree().process_frame
	check(w.spawn_tabs.has("NPCs") and w.spawn_tabs.has("Geometry") and w.npc_tabs.size()==5,"original categories and geometry")
	var card:Button=w.shelf_drag_items[0].button
	var pos:Vector2=card.get_global_rect().get_center()
	var item:Dictionary=w.pick_spawn_item(pos);check(item.get("kind","")=="geometry","bottom card picked")
	var before:int=props.size()
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=pos;press.device=0
	check(catalog.input(press) and is_instance_valid(catalog.preview),"original drag begins")
	press.pressed=false;catalog.input(press);await get_tree().physics_frame;await get_tree().physics_frame
	check(props.size()==before,"drop inside menu does not spawn")
	press.pressed=true;catalog.input(press)
	var drop:=Vector2.ZERO
	for yy in range(80,500,10):
		for xx in range(100,1200,20):
			var test:=Vector2(xx,yy)
			if not _inside_view(test):continue
			var vp:Vector2=_view_point(test);var from:Vector3=cam.project_ray_origin(vp);var dir:Vector3=cam.project_ray_normal(vp)
			var h:Dictionary=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+dir*100))
			if not h.is_empty() and h.normal.y>.35:drop=test;break
		if drop!=Vector2.ZERO:break
	check(drop!=Vector2.ZERO,"valid world drop point")
	var motion:=InputEventMouseMotion.new();motion.position=drop;motion.device=0;catalog.input(motion)
	await get_tree().physics_frame;await get_tree().physics_frame
	check(catalog.valid and catalog.preview.visible,"blue drag preview in world")
	press.pressed=false;press.position=drop;catalog.input(press)
	await get_tree().physics_frame;await get_tree().physics_frame
	check(props.size()==before+1,"geometry drag drop creates prop")
	if props.size()>before:
		var prop:RigidBody3D=props.back();var pk:String=str(prop.get_meta("animator_id",""));check(a.bindings.has(pk),"dragged object registered on timeline")
		w.toggle_shelf();a.choose_tool("Remove");a.remove_track(pk);check(not a.bindings.has(pk) and props.size()==before,"remove object and track")
	else:w.toggle_shelf()
	a.remove_static(floor_visual.get_parent());check(is_instance_valid(floor_visual) and a.removed_static.is_empty(),"baseplate protected")
	w.select_spawn_category("Homers");w.toggle_shelf();w.layout();await get_tree().process_frame;await get_tree().process_frame;w.layout();await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/mnt/data/Animator-V6-Spawnmenu.png")
	w.toggle_shelf();a.choose_tool("Pose");a.seek(0.0)
	cam.global_transform=Transform3D(Basis.IDENTITY,Vector3(3,1.8,4)).looking_at(Vector3(0,.9,0));a.add_camera()
	a.seek(1.0);a.cameras[a.camera_key].global_transform=Transform3D(Basis.IDENTITY,Vector3(-2,1.8,4)).looking_at(Vector3(0,.9,0));a.add_camera();a.seek(0.0);a.start_export()
	check(a.recording,"AVC export starts")
	var guard:=0
	while a.recording and guard<500:
		await get_tree().process_frame;guard+=1
	check(not a.recording and a.export_result=="saved" and FileAccess.file_exists(a.record_path),"AVC export completes")
	if FileAccess.file_exists(a.record_path):DirAccess.copy_absolute(ProjectSettings.globalize_path(a.record_path),"/mnt/data/Animator-V6-Export.mp4")
	await get_tree().process_frame;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/mnt/data/Animator-V6-Export-UI.png")
	print("RESULT ",checks-fails,"/",checks," passed");get_tree().quit(fails)
