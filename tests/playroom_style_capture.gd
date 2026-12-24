extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	hud.show();render_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	ui_hidden=true;dock_visible=false;_update_layout();follow=false;render_scale=1.0;_resize_render()
	for n in ui_root.get_children():
		if n is Control and n!=render_image:n.hide()
	for id in agents.keys():selected=id;_remove_homer()
	var id:int=sandbox.spawn("Homer",Vector3.ZERO)
	selected=id
	var viewer:=Camera3D.new();render_view.add_child(viewer);viewer.global_position=Vector3(3.2,1.65,4.3);viewer.look_at(Vector3(0,.85,0));viewer.fov=38;viewer.make_current()
	for i in range(25):await get_tree().process_frame
	set_physics_process(false)
	await RenderingServer.frame_post_draw
	render_view.get_texture().get_image().save_png("/mnt/data/Delirium-Original-Palette-Render.png")
	print("AO enabled: ",is_instance_valid(screen_ao) and screen_ao.visible)
	_set_screen_ao(false)
	for i in range(3):await get_tree().process_frame
	await RenderingServer.frame_post_draw
	render_view.get_texture().get_image().save_png("/mnt/data/Delirium-AO-Off.png")
	print("CAPTURED PLAYROOM")
	get_tree().quit()
