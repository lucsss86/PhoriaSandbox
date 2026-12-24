extends SceneTree
const Damage=preload("res://scripts/voxel_damage.gd")
const Flow=preload("res://scripts/wound_surface_flow.gd")
const FX=preload("res://scripts/impact_fx.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var host:=Node3D.new();root.add_child(host)
	var damage=Damage.new();damage.low_poly=true
	for boxed in [false,true]:
		var node:=MeshInstance3D.new();host.add_child(node);node.material_override=StandardMaterial3D.new()
		var part:Dictionary={"name":"fixture","radius":0.10,"half":0.06,"boxed":null}
		if boxed:
			var box:=BoxMesh.new();box.size=Vector3(0.20,0.32,0.20);node.mesh=box;part.boxed=[0.10,0.16,0.10]
		else:
			var capsule:=CapsuleMesh.new();capsule.radius=0.10;capsule.height=0.32;node.mesh=capsule
		damage.hit(node,part,Vector3(0,0,0.10),Vector3.FORWARD)
		var state:Dictionary=damage.states[node.get_instance_id()]
		var cavity:ArrayMesh=state.wound.mesh
		assert(cavity.get_surface_count()==1)
		var outer:float=-INF;var inner:float=INF
		for surface in range(cavity.get_surface_count()):
			var vertices:PackedVector3Array=cavity.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for p in vertices:outer=maxf(outer,p.z);inner=minf(inner,p.z)
		assert(outer-inner>0.015)
		print("CAVITY ",boxed," depth=",outer-inner," surfaces=",cavity.get_surface_count())
		damage.clear(node);node.queue_free()
	var flow=Flow.new();var limb:=MeshInstance3D.new();host.add_child(limb)
	var part:Dictionary={"name":"fixture","radius":0.10,"half":0.06,"boxed":null}
	flow.start(limb,part,Vector3(0.10,0,0),0.3)
	flow._paint(limb,Vector3(0.10,0,0),Vector3.RIGHT,Vector3(0.10,-0.03,0),Vector3.RIGHT)
	assert(flow.marks.size()==1)
	limb.rotation.z=0.6
	flow.tick(0.07,func(_a,_b,_c,_d,_e):pass,true)
	assert(flow.marks.is_empty() and flow.flows.is_empty())
	flow.start(limb,part,limb.to_global(Vector3(0.10,0,0)),0.3)
	assert(flow.flows.size()==1)
	assert(is_equal_approx(FX.JET_LENGTH_MAX,0.24) and is_equal_approx(FX.wound_profile(60).z,0.65))
	print("ORIGINAL_CAVITY_AND_INTERRUPTED_FLOW_PASS")
	flow.clear();quit()
