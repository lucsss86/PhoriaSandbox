extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	set_physics_process(false)
	selected_model="Modern Fred"
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:=selected
	var spike:RigidBody3D=map_maker.spawn_geometry("Spike",Vector3(4,0,0))
	map_maker._resize(spike,Vector3(.1,1,.1))
	check(_prop_collision_parts(spike).size()==8,"fine spike sections")
	var platform:RigidBody3D=map_maker.spawn_geometry("Platform",Vector3(8,1,0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var fx=preload("res://scripts/impact_fx.gd").new(self)
	fx.violence_level=2;fx.poly=true
	var start:=platform.global_position+Vector3.UP*(float(platform.get_meta("half").y)+.015)
	fx.emit(start,Vector3.DOWN,1)
	fx.drops[0].v=Vector3.DOWN*5
	fx.tick(.016)
	if fx.drops[0].has("surface"):
		var node:Node3D=fx.drops[0].node
		var ref:Vector3=platform.to_local(node.global_position)
		platform.position.x+=1.5;platform.rotation.z=.32;fx.tick(.016)
		check(platform.to_local(node.global_position).distance_to(ref)<.0001,"moving decal")
	else:check(false,"moving decal carrier")
	fx.clear()
	var arrow=preload("res://scripts/arena_arrows.gd").new()
	var chest:Node3D=agents[id].nodes[10]
	var p:Vector3=chest.to_global(chest.mesh.get_aabb().get_center())
	fighting_disabled=false
	_spawn_homer(Vector3(0,0,-3),"Homer")
	arrow.launch(self,selected,p+Vector3.FORWARD*.65,p)
	if not arrow.live.is_empty():arrow.live[0].team=11;agents[id].team=11
	for step in 5:arrow.tick(sandbox.brain,.016)
	check(arrow.attached.size()==1,"arrow hit")
	if arrow.attached.size()==1:
		var shaft:Node3D=arrow.attached[0].node
		var before:=shaft.global_position
		shaft.get_parent().position.x+=.25
		check(shaft.global_position.distance_to(before+Vector3.RIGHT*.25)<.0001,"arrow tracks limb")
	arrow.clear()
	get_tree().quit(failures)
