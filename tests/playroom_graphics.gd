extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();call_deferred("verify_graphics")
func verify_graphics()->void:
	_set_session(0);_set_stage("Empty");frontend_active=false;sandbox.ai_enabled=false;running=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	fred_skin.set_enabled(true);var id:int=sandbox.spawn("Homer",Vector3.ZERO);selected=id
	dock_visible=false;ui_hidden=true;_update_layout()
	follow=false;target=Vector3(0,.8,0);distance=3.5;yaw=.65;pitch=.3;_update_camera()
	var block:=_material(Color(.72,.74,.78));_box_static(Vector3(-1.3,.45,-.8),Vector3(.65,.9,.65),block,true);_sync_static_mesh()
	var out:=OS.get_environment("GRAPHICS_CAPTURE_DIR")
	if out.is_empty():out="/tmp/playroom-graphics"
	DirAccess.make_dir_recursive_absolute(out)
	var ok:bool=runtime.core_version()==903 and agents[id].get("fred_skin",false)
	var before:Dictionary=presentation_settings.values.duplicate(true)
	for preset in ["sandbox","atmosphere","restored"]:
		presentation_settings.values.playroom_look=preset=="atmosphere";presentation_settings.apply_graphics(self)
		for i in range(12):await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img:=render_view.get_texture().get_image();img.save_png(out.path_join(preset+".png"))
		if preset=="atmosphere":
			ok=ok and key_light.shadow_enabled and is_equal_approx(key_light.shadow_opacity,1.0) and not screen_ao_active and not contact_shadows
			ok=ok and floor_material.albedo_color.is_equal_approx(Color(.58,.59,.61)) and is_equal_approx(key_light.rotation_degrees.x,-59.0)
			ok=ok and environment.sky.sky_material is ShaderMaterial and environment.sky.sky_material.shader==preload("res://assets/showcase/playroom_sky.gdshader")
			ok=ok and agents[id].nodes[12].material_override.albedo_color.is_equal_approx(Color("5C78C4"))
		print("GRAPHICS ",preset," image=",img.get_size()," sun=",key_light.rotation_degrees," shadow=",key_light.shadow_opacity," ao=",screen_ao_active)
		ok=ok and presentation_settings.values.playroom_look==(preset=="atmosphere")
	before.playroom_look=false;ok=ok and presentation_settings.values==before
	print("PLAYROOM_GRAPHICS_PASS=",ok);get_tree().quit(0 if ok else 1)
