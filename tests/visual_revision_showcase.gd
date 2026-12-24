extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("showcase")
func wait_for(seconds:float)->void:
	await get_tree().create_timer(seconds,true,false,true).timeout
func capture(path:String)->void:
	await get_tree().process_frame;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
func showcase()->void:
	if runtime==null:print("RUNTIME_MISSING");get_tree().quit(1);return
	presentation_settings.values.experimental_ui=true;touch_seen=true;dock_visible=false;follow=false;free_move=true;running=false;target=Vector3(0,6,-12);distance=58;yaw=.18;pitch=.31;_update_camera();_update_layout()
	await wait_for(.7);print("SHOWCASE_READY")
	await wait_for(1.0)
	_open_named("Spawn");await wait_for(.8)
	catalog._toggle_expanded();await wait_for(1.0)
	await capture("/mnt/data/Spawnmenu-Inset-Actual.png")
	await wait_for(1.5)
	catalog._primary("Objects");await wait_for(1.0)
	catalog._toggle_expanded();await wait_for(.5)
	drawn_ui._close_menu();_set_session(3);await wait_for(.6)
	target=Vector3(0,1.5,0);distance=7.5;yaw=.5;pitch=.2;_update_camera();_update_layout()
	await wait_for(.6);await capture("/mnt/data/Animator-Dark-Actual.png")
	await wait_for(1.5)
	animator.choose_tool("Behavior");await wait_for(.7);await capture("/mnt/data/Animator-Dark-Behavior.png")
	await wait_for(1.4)
	animator.choose_tool("Pose");animator.set_frame_mode(true);await wait_for(1.0)
	animator.workspace.toggle_shelf();await wait_for(1.3)
	print("SHOWCASE_DONE");await wait_for(.4);get_tree().quit()
