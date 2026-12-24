extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("render_homer")
func render_homer()->void:
	if runtime==null:push_error("native unavailable");get_tree().quit(1);return
	_set_session(0);_set_stage("Empty");frontend_active=false;sandbox.ai_enabled=false;running=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_clear_props();dock_visible=false;ui_hidden=true;_update_layout()
	select_character_model("Wilma")
	var id:int=sandbox.spawn("Homer",Vector3.ZERO)
	if id<0:get_tree().quit(2);return
	selected=id;follow=false;running=false
	var n:Array=agents[id].nodes
	print("ACTUAL_WILMA ",agents[id].character_model," ",n.size()," face=",agents[id].face.size()," head=",n[12].position," core=",runtime.core_version())
	face_clock=1.2;_update_homer(id)
	var vp:=SubViewport.new();vp.size=Vector2i(720,900);vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;vp.msaa_3d=Viewport.MSAA_4X;add_child(vp)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("e3eaf1");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=.32;vp.add_child(env)
	for node in n+agents[id].face:
		var copy:=MeshInstance3D.new();copy.mesh=node.mesh;copy.material_override=node.material_override;copy.transform=node.global_transform;copy.visible=node.visible;vp.add_child(copy)
	var floor_node:=MeshInstance3D.new();var mesh:=PlaneMesh.new();mesh.size=Vector2(30,30);floor_node.mesh=mesh;floor_node.material_override=_material(Color("e3eaf1"));floor_node.position.y=-.02;vp.add_child(floor_node)
	for data in [[Vector3(-3,5,5),.65],[Vector3(4,3,3),.25],[Vector3(0,4,-4),.35]]:
		var light:=DirectionalLight3D.new();vp.add_child(light);light.position=data[0];light.look_at(Vector3(0,.9,0));light.light_energy=data[1];light.shadow_enabled=data[1]>1.0
	var camera:=Camera3D.new();vp.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.05;camera.position=Vector3(0,.87,4);camera.look_at(Vector3(0,.87,0));camera.make_current()
	var preview:=TextureRect.new();preview.texture=vp.get_texture();preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);var layer:=CanvasLayer.new();layer.layer=200;add_child(layer);layer.add_child(preview)
	for i in range(12):await RenderingServer.frame_post_draw
	var im:=vp.get_texture().get_image();im.save_png("/mnt/data/Wilma_Fixed_Render.png")
	print("RENDER SAVED ",im.get_size());get_tree().quit()
