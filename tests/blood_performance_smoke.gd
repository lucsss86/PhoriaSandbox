extends SceneTree
const FX=preload("res://scripts/impact_fx.gd")
const Flow=preload("res://scripts/wound_surface_flow.gd")
const Damage=preload("res://scripts/voxel_damage.gd")
class Fixture extends Node3D:
	var runtime:Variant=null
	var agents:Dictionary={}
func _initialize()->void:call_deferred("run")
func run()->void:
	var host:=Fixture.new();root.add_child(host)
	var fx=FX.new(host);fx.poly=true;fx.violence_level=2
	for i in range(100):
		fx.emit(Vector3(float(i)*0.7,0.01,0),Vector3.DOWN,1)
		fx.drops.back().v=Vector3.DOWN*2.0
	fx.tick(1.0/60.0)
	assert(fx.drops.size()==100)
	fx.tick(1.0/60.0)
	assert(fx._nearby_pools(Vector3.ZERO).size()<8)
	assert(fx.perf.pool_candidates<500)
	var flow=Flow.new()
	for i in range(12):
		var node:=Node3D.new();host.add_child(node)
		flow._paint(node,Vector3.ZERO,Vector3.FORWARD,Vector3.DOWN*0.04,Vector3.FORWARD)
	flow.tick(0.07,func(_a,_b,_c,_d,_e):pass,true)
	assert(flow.uploaded_meshes==2 and flow.dirty_queue.size()==10)
	for i in range(5):flow.tick(0.07,func(_a,_b,_c,_d,_e):pass,true)
	assert(flow.dirty_queue.is_empty() and flow.marks.size()==12)
	for m in flow.marks:assert(m.mesh.get_ref().mesh.get_surface_count()==1)
	var damage=Damage.new();damage.low_poly=true
	for i in range(2):
		var body:=MeshInstance3D.new();var capsule:=CapsuleMesh.new();capsule.radius=0.10;capsule.height=0.32;body.mesh=capsule;body.material_override=StandardMaterial3D.new();host.add_child(body)
		damage.hit(body,{"name":"fixture","radius":0.10,"half":0.06,"boxed":null},body.to_global(Vector3(0,0,0.10)),Vector3.FORWARD)
		assert(damage.states[body.get_instance_id()].wound.mesh.get_surface_count()>0)
	assert(damage.voxel_templates.size()==1)
	print("BLOOD_OPTIMIZATION_PASS nearby=",fx._nearby_pools(Vector3.ZERO).size()," stains=",flow.marks.size()," cached templates=",damage.voxel_templates.size())
	fx.clear();flow.clear();quit()
