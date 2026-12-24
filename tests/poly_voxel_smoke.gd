extends SceneTree
func _initialize()->void:call_deferred("run")
func _count(dug:PackedByteArray)->int:
	var count:int=0
	for b in dug:count+=int(b!=0)
	return count
func run()->void:
	var root3:=Node3D.new();root.add_child(root3)
	for boxed in [true,false]:
		var mesh:=MeshInstance3D.new();var shape:PrimitiveMesh
		if boxed:
			var box:=BoxMesh.new();box.size=Vector3.ONE*0.24;shape=box
		else:
			var capsule:=CapsuleMesh.new();capsule.radius=0.12;capsule.height=0.48;capsule.radial_segments=12;capsule.rings=6;shape=capsule
		mesh.mesh=shape;mesh.material_override=StandardMaterial3D.new();root3.add_child(mesh)
		var damage=load("res://scripts/voxel_damage.gd").new();damage.low_poly=true
		var rig={"radius":0.12,"half":0.12,"boxed":[0.12,0.12,0.12] if boxed else null,"name":"Test part"}
		damage.hit(mesh,rig,Vector3(0,0,0.12),Vector3.FORWARD,1.0)
		var state:Dictionary=damage.states[mesh.get_instance_id()]
		var count:int=_count(state.dug);var wound:MeshInstance3D=state.wound
		assert(count>0 and mesh.mesh.get_surface_count()==1 and wound.mesh.get_surface_count()==1)
		var a:Array=wound.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for p in vertices:assert(p.z>0.04,"Cavity must not replace the opposite skin")
		var skin:PackedVector3Array=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var far:int=0
		for p in skin:
			if p.z< -0.08:far+=1
		assert(far>0,"Original opposite skin must survive")
		damage.hit(mesh,rig,Vector3(0.07,0,0.10),Vector3.FORWARD,1.0)
		assert(_count(state.dug)>count)
		damage.clear(mesh);assert(mesh.mesh==shape)
		print("LOCAL_POLY_WOUND_PASS boxed=",boxed," far skin vertices=",far," cavity triangles=",vertices.size()/3)
	quit()
