extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,what:String)->void:
	print("CHECK ",what," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func wait_ticks(n:int)->void:
	for i in range(n):await get_tree().physics_frame
func begin()->void:
	_set_stage("Room")
	for id in agents.keys():selected=id;_remove_homer()
	frontend_active=false;running=true
	_sdk_spawn_animal(0,0,Vector3(8,0,0))
	var a:int=sdk_animals.keys()[0]
	check(agents.is_empty() and sdk_animals[a].colliders.size()==26,"animal-only scene / 26 collision capsules")
	var elapsed:float=sim_elapsed
	await wait_ticks(15)
	check(sim_elapsed>elapsed+0.1,"animals continue simulation without Homers")
	var center:Vector3=_sdk_animal_pose(a,0).origin
	var start:Vector3=center+Vector3(0,0,3)
	var ray:Dictionary=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,center))
	check(not ray.is_empty() and ray.collider.get_meta("sdk_animal",-1)==a,"real physics ray hits animal capsule")
	tool="Grab";_pick_pointer(start,(center-start).normalized())
	check(_holding() and animal_drag_id==a,"normal pointer grabs native animal")
	var initial:Vector3=_sdk_animal_pose(a,0).origin
	drag_goal=_sdk_animal_anchor()+Vector3(2,0.8,0)
	await wait_ticks(90)
	var moved:float=_sdk_animal_pose(a,0).origin.distance_to(initial)
	print("grab moved metres ",moved)
	check(moved>0.35,"native animal physically follows grab")
	_end_pointer();check(not _holding(),"release clears animal drag")
	_sdk_clear_animals();await wait_ticks(3)
	_sdk_spawn_animal(0,0,Vector3(8,0,0));a=sdk_animals.keys()[0]
	await wait_ticks(12)
	center=_sdk_animal_pose(a,0).origin
	_spawn_prop("Crate",center+Vector3(0,-0.345,2.2))
	var prop:RigidBody3D=props.back();prop.gravity_scale=0.0;prop.contact_monitor=true;prop.max_contacts_reported=16
	prop.linear_velocity=Vector3(0,0,-5)
	var touched:=false
	var slowed:=false
	for i in range(65):
		await get_tree().physics_frame
		for b in prop.get_colliding_bodies():
			if b.get_meta("sdk_animal",-1)==a:touched=true
		if touched and prop.linear_velocity.z>-3.0:slowed=true
	print("prop contact ",touched," speed ",prop.linear_velocity," animal movement ",_sdk_animal_pose(a,0).origin.distance_to(center))
	check(touched and slowed,"moving rigid prop physically collides with animal proxy")
	check(_sdk_animal_pose(a,0).origin.distance_to(center)>0.1,"prop contact transfers impulse to native animal")
	_sdk_clear_animals();check(sdk_animals.is_empty(),"animal cleanup")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
