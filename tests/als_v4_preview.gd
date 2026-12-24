extends "res://tests/als_model.gd"
func make_preview()->void:
	if DisplayServer.get_name()=="headless":return
	var vp:=SubViewport.new();vp.size=Vector2i(512,512);vp.own_world_3d=true;vp.transparent_bg=false;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp)
	var mesh:=MeshInstance3D.new();mesh.mesh=agents[ids[0]].als_skin.mesh.mesh;vp.add_child(mesh)
	var skeleton:=Skeleton3D.new();vp.add_child(skeleton)
	var data:Dictionary=agents[ids[0]].als_skin
	for i in range(21):skeleton.add_bone("native_"+str(i));skeleton.set_bone_pose_scale(i,data.fit.sizes[i])
	mesh.skin=data.fit.skin;mesh.skeleton=mesh.get_path_to(skeleton)
	var f:PackedFloat32Array=als_mannequin.idle_target(ids[0],0.0);var root:Vector3=als_mannequin._frame(f,0).origin
	for i in range(21):
		var t:Transform3D=als_mannequin._frame(f,i)
		skeleton.set_bone_pose_position(i,t.origin+t.basis*data.fit.anchors[i]-root)
		skeleton.set_bone_pose_rotation(i,t.basis.get_rotation_quaternion())
	var light:=DirectionalLight3D.new();vp.add_child(light);light.rotation_degrees=Vector3(-35,-25,0);light.light_energy=1.5
	var env:=WorldEnvironment.new();var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color("b9cbe0");e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color.WHITE;e.ambient_light_energy=.75;env.environment=e;vp.add_child(env)
	var camera:=Camera3D.new();vp.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.15;camera.current=true
	for name in ["side","front"]:
		camera.position=Vector3(3,.03,0) if name=="side" else Vector3(0,.03,3);camera.look_at(Vector3(0,-.08,0))
		await get_tree().process_frame;await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("user://als_v4_"+name+".png")
	vp.queue_free()
