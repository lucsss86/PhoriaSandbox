extends "res://scripts/studio.gd"
var ticks:=0
var ids:Array[int]=[]
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");running=false
	if is_instance_valid(frontend):frontend.root.hide()
	for old in agents.keys():selected=old;_remove_homer()
	select_character_model("ALS")
	for body in ["Average","Small","Large","Fat","Lanky","Stocky","Custom"]:
		_spawn_homer(Vector3(ids.size()*1.6,0,0),"Homer",body,0,PackedFloat32Array([1.1,1.3,1.15,1.2,1.1,1.05,90,0]) if body=="Custom" else PackedFloat32Array())
		ids.append(selected)
		assert(agents[selected].has("als_skin"))
		var data:Dictionary=agents[selected].als_skin
		assert(data.fit.source_asset.ends_with("A_Als_Idle.A_Als_Idle"))
		assert(data.fit.idle.size()>2)
		assert(data.fit.idle[0]!=data.fit.idle[20],"authored idle must actually animate")
		assert(data.fit.sizes[1].y>0.2 and data.fit.sizes[1].y<3.0)
		var target:PackedFloat32Array=als_mannequin.idle_target(selected,0.0)
		var anchor_error:float=0.0
		for i in range(1,21):
			var part:Dictionary=agents[selected].rig[i];var parent:int=part.parent
			var a:Vector3=recovery._p(target,i)+recovery._q(target,i)*als_mannequin.Rig.vec(part.anchor)
			var b:Vector3=recovery._p(target,parent)+recovery._q(target,parent)*als_mannequin.Rig.vec(part.anchor_parent)
			anchor_error=maxf(anchor_error,a.distance_to(b))
		assert(anchor_error<.0001)
		var m=als_mannequin;var rig_map=m.Rig.new();assert(rig_map.bind(m.source,agents[selected].rig))
		var actual:PackedFloat32Array=runtime.part_frames(selected)
		var hip_points:Array[Vector3]=[]
		for i in [1,4]:
			var actual_hip:Vector3=recovery._p(actual,i)+recovery._q(actual,i)*m.Rig.vec(agents[selected].rig[i].anchor)
			var actual_parent:Vector3=recovery._p(actual,0)+recovery._q(actual,0)*m.Rig.vec(agents[selected].rig[i].anchor_parent)
			assert(actual_hip.distance_to(actual_parent)<.001,"native hip anchor mismatch")
			hip_points.append(actual_hip)
		var authored_span:float=rig_map.source_rest[1].origin.distance_to(rig_map.source_rest[4].origin)
		var actual_span:float=hip_points[0].distance_to(hip_points[1])
		print("ALS_NATIVE_HIP_SPAN ",body," native=",actual_span," source=",authored_span)
		if body=="Average":
			assert(absf(actual_span-authored_span)<.001,"average ALS hip spacing must preserve source width")
			var bind_basis:Basis=data.fit.skin.get_bind_pose(0).basis
			assert(bind_basis.get_scale().distance_to(Vector3.ONE)<.001,"average pelvis must not be stretched")
		var seam_error:float=0.0
		for i in [1,2,3,4,5,6]:
			var parent:int=agents[selected].rig[i].parent
			var source_joint:Vector3=rig_map.source_rest[i].origin
			var parent_frame:Transform3D=m._frame(target,parent)
			var child_frame:Transform3D=m._frame(target,i)
			parent_frame.origin+=parent_frame.basis*data.fit.anchors[parent]
			child_frame.origin+=child_frame.basis*data.fit.anchors[i]
			parent_frame.basis=parent_frame.basis.scaled_local(data.fit.sizes[parent])
			child_frame.basis=child_frame.basis.scaled_local(data.fit.sizes[i])
			var p:Vector3=parent_frame*data.fit.skin.get_bind_pose(parent)*source_joint
			var c:Vector3=child_frame*data.fit.skin.get_bind_pose(i)*source_joint
			seam_error=maxf(seam_error,p.distance_to(c))
		assert(seam_error<.0001,"visible hip/knee/ankle bind seam")
		print("ALS_VISUAL_LEG_SEAM_ERROR ",body," ",seam_error)
		print("ALS_IDLE_ANCHOR_ERROR ",body," ",anchor_error)
		print("ALS_MODEL_SIZE ",body," thigh scale=",data.fit.sizes[1].y," idle samples=",data.fit.idle.size())
	for id in ids:runtime.task(id,"balance")
	var camera:=Camera3D.new();render_view.add_child(camera);camera.position=Vector3(4.8,3,12);camera.look_at(Vector3(4.8,1,0));camera.current=true
	running=true
	make_preview()
func make_preview()->void:
	var vp:=SubViewport.new();vp.size=Vector2i(160,192);vp.own_world_3d=true;vp.transparent_bg=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp)
	var mesh:=MeshInstance3D.new();mesh.mesh=agents[ids[0]].als_skin.mesh.mesh;vp.add_child(mesh)
	var skeleton:=Skeleton3D.new();vp.add_child(skeleton)
	var data:Dictionary=agents[ids[0]].als_skin
	for i in range(21):skeleton.add_bone("native_"+str(i));skeleton.set_bone_pose_scale(i,data.fit.sizes[i])
	mesh.skin=data.fit.skin;mesh.skeleton=mesh.get_path_to(skeleton)
	var f:PackedFloat32Array=als_mannequin.idle_target(ids[0],0.0)
	var root:Vector3=als_mannequin._frame(f,0).origin
	for i in range(21):
		var t:Transform3D=als_mannequin._frame(f,i)
		skeleton.set_bone_pose_position(i,t.origin+t.basis*data.fit.anchors[i]-root)
		skeleton.set_bone_pose_rotation(i,t.basis.get_rotation_quaternion())
	var light:=DirectionalLight3D.new();vp.add_child(light);light.rotation_degrees=Vector3(-35,-25,0);light.light_energy=1.5
	var env:=WorldEnvironment.new();var e:=Environment.new();e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color.WHITE;e.ambient_light_energy=.7;env.environment=e;vp.add_child(env)
	var camera:=Camera3D.new();vp.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.1;camera.position=Vector3(.25,.1,3);camera.look_at(Vector3(0,-.05,0));camera.current=true
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if DisplayServer.get_name()!="headless":vp.get_texture().get_image().save_png("res://assets/skins/preview_als.png")
	vp.queue_free()
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if ids.is_empty():return
	ticks+=1
	if ticks==60:
		for id in ids:print("ALS_IDLE_STATE ",agents[id].body," owned=",agents[id].als_skin.idle_owned," supported=",recovery.feet_supported(id)," balancing=",runtime.is_balancing(id))
	if ticks==100:
		for id in ids:_active_ragdoll(id,Vector3.BACK)
	if ticks==180:
		for id in ids:
			var data:Dictionary=agents[id].als_skin
			for i in range(21):
				var t:Transform3D=agents[id].nodes[i].transform
				var expected:Vector3=t.origin+t.basis*data.fit.anchors[i]-agents[id].nodes[0].position
				assert(data.skeleton.get_bone_pose_position(i).distance_to(expected)<.0001)
				assert(absf(data.skeleton.get_bone_pose_rotation(i).dot(t.basis.get_rotation_quaternion()))>.9999)
		print("ALS_MODEL_RESULT 7 resized models; all 21 skin bones follow native ragdoll")
		get_tree().quit()
