extends Node
# Actual Compatibility renderer test: captures same unmoving scene with SSAO on/off.
func _ready()->void:call_deferred("run")
func capture(vp:SubViewport)->Image:
	for i in range(8):await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()
func run()->void:
	var vp:=SubViewport.new();vp.size=Vector2i(960,720);vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp)
	var config=preload("res://scripts/presentation_settings.gd").new(false);config.select_style(3);config.values.ssao=true
	var preview=preload("res://scripts/menu_homer.gd").new();vp.add_child(preview)
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/homer-gta1040.json"))
	preview.setup(config,null,data.build)
	preview.camera.position=Vector3(2.1,1.9,4.0);preview.camera.look_at(Vector3(0.0,.75,0));preview.camera.size=2.5
	# Keep a receiver box adjacent to Fred and the floor.
	var box:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=Vector3(.4,.35,.4);box.mesh=mesh;box.position=Vector3(.65,.175,0)
	box.material_override=StandardMaterial3D.new();box.material_override.albedo_color=Color(0.84,0.86,0.89);preview.add_child(box)
	var receiver:=ShaderMaterial.new();receiver.shader=preload("res://assets/showcase/studio_geometry_grade.gdshader");config.configure_studio_ao(receiver);box.material_overlay=receiver
	var on:Image=await capture(vp);on.save_png("user://studio_ssao_on.png")
	config.values.ssao=false;preview.refresh();box.material_overlay=preview.studio_body_material
	var off:Image=await capture(vp);off.save_png("user://studio_ssao_off.png")
	var different:int=0;var darker:int=0
	for y in range(on.get_height()):
		for x in range(on.get_width()):
			var a:Color=on.get_pixel(x,y);var b:Color=off.get_pixel(x,y)
			var delta:float=b.get_luminance()-a.get_luminance()
			if absf(delta)>0.005:different+=1
			if delta>0.005:darker+=1
	print("STUDIO_SSAO_GPU_CHANGED_PIXELS ",different," DARKER ",darker)
	if darker<20 or darker<different*.8:
		push_error("No reliable receiver SSAO darkening detected");get_tree().quit(1);return
	print("STUDIO_SSAO_GPU_PASS")
	get_tree().quit(0)
