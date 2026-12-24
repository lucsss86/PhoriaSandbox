extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func capture(name:String)->void:
	for i in range(4):await get_tree().process_frame
	await RenderingServer.frame_post_draw
	render_view.get_texture().get_image().save_png("/mnt/data/"+name+".png")
func begin()->void:
	_set_stage("Room");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	hud.show();render_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	ui_hidden=true;dock_visible=false;_update_layout();follow=false
	for n in ui_root.get_children():
		if n is Control and n!=render_image:n.hide()
	for id in agents.keys():selected=id;_remove_homer()
	var id:int=sandbox.spawn("Homer",Vector3.ZERO);selected=id
	var profile=PresentationSettings.new(true);profile.reset()
	profile.apply(self)
	RenderingServer.directional_shadow_atlas_set_size(2048,true)
	var viewer:=Camera3D.new();render_view.add_child(viewer);viewer.global_position=Vector3(3.2,1.65,4.3);viewer.look_at(Vector3(0,.85,0));viewer.fov=38;viewer.make_current()
	for i in range(25):await get_tree().process_frame
	set_physics_process(false)
	assert(is_equal_approx(render_scale,0.65));assert(key_light.shadow_enabled);assert(screen_ao.visible);assert(screen_ao.material_override.get_shader_parameter("mobile_quality"))
	print("CHECK mobile profile: shadows and 8-sample AO active, resolution unchanged")
	key_light.shadow_enabled=false;_set_screen_ao(false,true)
	await capture("Delirium-Mobile-Shading-Before")
	key_light.shadow_enabled=true
	await capture("Delirium-Mobile-Shading-Shadows")
	_set_screen_ao(true,true)
	await capture("Delirium-Mobile-Shading-After")
	assert(key_light.shadow_enabled and screen_ao.visible)
	profile.values.ssao=false;profile.values.shadows=false;profile.apply(self)
	assert(not key_light.shadow_enabled and not screen_ao.visible)
	print("CHECK mobile toggles respected")
	get_tree().quit()
