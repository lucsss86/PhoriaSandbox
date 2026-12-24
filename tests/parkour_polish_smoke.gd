extends "res://scripts/studio.gd"
const Grip=preload("res://scripts/floating_weapon.gd")
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");frontend_active=false;running=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_clear_props();_set_session(5);free_move=false;follow=false;sandbox.ai_enabled=false;auto_recovery=false
	var id:int=sandbox.hero;var off=offboard_sandbox
	assert(id>=0 and agents.has(id));running=true
	yaw=0.0;pitch=0.0
	for i in range(45):await get_tree().physics_frame
	assert(off.owns(id))
	var r:Array=agents[id].rig
	var base:PackedFloat32Array=off.retarget(off.core.jump_clip,0.15,false)
	for mode in ["Air","Land"]:
		var p:PackedFloat32Array=off._authored_pose(base.duplicate(),{"mode":mode,"attached":false},false,Vector3.FORWARD,1.0/60.0,false,true,4.0)
		assert(p==base,"Ordinary jump/land must remain Skate 3")
	print("SKATE_JUMP_LAND_PASS")
	for name in ["pistol","deagle","mp5","ak47","shotgun","sniperrifle"]:
		var index:int=sandbox._find_weapon(name)
		if index<0:continue
		_select_wheel_weapon("Gun:"+str(index))
		for i in range(22):await get_tree().physics_frame
		var f:PackedFloat32Array=runtime.part_frames(id);assert(f.size()==147)
		var body:Variant=agents[id].get("held_weapon_visual");assert(is_instance_valid(body),name)
		var held:Transform3D=preload("res://scripts/team_fighters.gd").grip_target(self,id,body,20,f)
		var model:String=str(runtime.weapon_name(index));var main:Vector3=held*Vector3(Grip.grip_points(model)[0]);var support:Vector3=held*Vector3(Grip.grip_points(model)[1]);var right:Vector3=off.world(recovery._p(f,20));var left:Vector3=off.world(recovery._p(f,16))
		var gap:float=main.distance_to(right);var support_gap:float=support.distance_to(left)
		assert(gap<0.001,name);assert((-held.basis.z).dot(off.aim_direction)>0.999,name)
		print("GUN_GRIP ",model," main ",gap," support ",support_gap)
		if Grip.resolve_model(model) not in ["pistol","deagle","taser"]:assert(support_gap<0.17,"Long gun support grip: "+model)
	_select_wheel_weapon("Fists")
	running=false;impact_fx.clear();impact_fx.poly=true;impact_fx.enabled=true;impact_fx.pools=true
	var body_node:=MeshInstance3D.new();var capsule:=CapsuleMesh.new();capsule.radius=0.10;capsule.height=0.32;body_node.mesh=capsule;add_child(body_node);body_node.position=Vector3(5,0.22,0);body_node.rotation.z=PI*0.5
	# This static horizontal body fixture represents a settled ragdoll part.
	var part:Dictionary={"radius":0.10,"half":0.06,"name":"fixture","boxed":null}
	impact_fx.track_wound(body_node,body_node.to_global(Vector3(0.10,0,0)),Vector3.UP,part)
	var early:float=0.0;var late:float=0.0
	for i in range(3600):
		impact_fx.tick(1.0/60.0)
		if i==599:early=_total_pool()
	late=_total_pool()
	print("PERSISTENT_DRIP age ",impact_fx.wounds[0].age," volume early ",early," late ",late," pools ",impact_fx.drops.size())
	assert(impact_fx.wounds.size()==1 and impact_fx.wounds[0].age>59.0 and late>early+0.15)
	impact_fx.clear_wound(body_node);assert(impact_fx.wounds.is_empty());assert(impact_fx.surface_flow.flows.is_empty())
	body_node.queue_free();print("PERSISTENT_DRIP_PASS")
	get_tree().quit()
func _total_pool()->float:
	var total:float=0.0
	for d in impact_fx.drops:
		if bool(d.landed):total+=float(d.volume)
	return total
