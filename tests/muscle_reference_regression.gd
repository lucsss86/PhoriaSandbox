extends SceneTree
var failed:=false
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failed=true
func _initialize()->void:run.call_deferred()
func run()->void:
	var h=load("res://main.tscn").instantiate();root.add_child(h)
	for i in range(8):await process_frame
	h.set_process(false);h.set_physics_process(false);h.show_bones=true;h.skeleton_style=1;h.debug_opacities[1]=.4;h.debug_body_opacities[1]=0
	h._refresh_debug_views()
	var id:int=h.agents.keys()[0];var actor:Dictionary=h.agents[id];var bones:Node3D=h.bone_meshes[id]
	for i in range(actor.nodes.size()):
		var group:Node3D=bones.get_child(i+1);var segment:MeshInstance3D=group.get_child(2)
		var binding:Dictionary=group.get_meta("muscle_binding")
		if binding.mesh==null:continue
		check(segment.mesh is ArrayMesh,"authored extruded mesh "+str(i))
		var body:Node3D=actor.nodes[i];var saved:Transform3D=body.transform
		for angle in [-PI,-PI+.00001,-.00001,0.0,.00001,PI-.00001,PI]:
			body.transform=Transform3D(Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,.3),saved.origin)
			h.ReferenceMuscles.update(group,body,actor.rig[i],actor.rig)
			var relative:Transform3D=body.transform.affine_inverse()*segment.transform
			check(relative.is_equal_approx(binding.local),"body-local orientation stays fixed %d @ %.5f"%[i,angle])
		body.transform=saved
	for i in [0,1,2,7,8,9,10,11,12,14,15,16]:
		var group:Node3D=bones.get_child(i+1)
		for mesh in group.get_children():
			if mesh is MeshInstance3D:check(is_equal_approx(mesh.material_override.albedo_color.a,.4),"overlay opacity "+str(i))
	for detail in actor.face:check(not detail.visible,"zero-opacity body hides facial features")
	h.show_bones=false;h._refresh_debug_views();check(not bones.visible,"turning debug view off hides shapes")
	print("MUSCLE RESULT ","FAIL" if failed else "PASS");quit(1 if failed else 0)
