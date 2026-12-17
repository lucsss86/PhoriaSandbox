extends RefCounted
## Small game-vehicle controller. One NPC per cruiser, short unobstructed trips only.
## The car remains a VehicleBody3D; the seated actor retains its original native identity.
var living
var host
var brain
var drivers:Dictionary={}
func _init(owner)->void:living=owner;brain=owner.brain;host=owner.host
func owns(id:int)->bool:return drivers.has(id)
func clear()->void:
	for id in drivers.keys():leave(id,false)
func forget(id:int)->void:leave(id,false)
func _car_available(car)->bool:
	return is_instance_valid(car) and car is VehicleBody3D and car.has_meta("police_cruiser") and not car.freeze and not car.has_meta("npc_driver") and (not host.taxi_drive or car!=host.taxi)
func candidate(p:Vector3)->RigidBody3D:
	var car:RigidBody3D=null;var best:float=7.0
	for obj in host.props:
		if not _car_available(obj):continue
		var distance:float=p.distance_to(obj.global_position)
		if distance<best:car=obj;best=distance
	return car
func door(car:RigidBody3D)->Vector3:
	var at:Vector3=car.to_global(Vector3(-1.50,0.0,0.45))
	return at
func _clear_path(car:RigidBody3D,goal:Vector3)->bool:
	var a:Vector3=car.global_position+Vector3.UP*0.45
	var b:Vector3=Vector3(goal.x,a.y,goal.z)
	var q:=PhysicsRayQueryParameters3D.create(a,b,0xffffffff,[car.get_rid()])
	return host.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func request(id:int,b:Dictionary,p:Vector3,goal:Vector3)->bool:
	if p.distance_to(goal)<8.0 or brain.time<float(living.profiles[id].get("next_drive",0.0)):return false
	var car:RigidBody3D=candidate(p)
	if car==null or not _clear_path(car,goal):return false
	var at:Vector3=door(car)
	if p.distance_to(at)>1.3:
		living._go(id,b,p,at,false,"Approaching cruiser");return true
	return enter(id,car,goal)
func enter(id:int,car:RigidBody3D,goal:Vector3)->bool:
	if not _car_available(car) or brain.blocked(id) or brain.actions.has(id) or not host.recovery.feet_supported(id):return false
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return false
	living.motion.release(id)
	brain._stop_learned(id);host._release_native_authority(id);host.recovery.cancel(id)
	host.runtime.walk(id,0.0,0.0,0.0);host.runtime.task(id,"stop");host.runtime.animated(id,1)
	host.recovery.states[id]={"kind":"living_drive","prev":f}
	drivers[id]={"car":car,"goal":goal,"prev":f,"started":brain.time,"last":car.global_position,"progress_at":brain.time,"age":0.0}
	car.set_meta("npc_driver",id);car.park()
	return true
func leave(id:int,place:bool=true)->void:
	if not drivers.has(id):return
	var d:Dictionary=drivers[id];drivers.erase(id)
	var car=d.car
	if is_instance_valid(car):car.park();car.remove_meta("npc_driver")
	if living.has(id):living.profiles[id]["next_drive"]=brain.time+12.0
	if not host.agents.has(id):return
	var rt=host.runtime;var r=host.recovery
	if r.states.get(id,{}).get("kind","")!="living_drive":return
	if place and is_instance_valid(car) and not rt.is_dead(id) and not r.shot_locked(id):
		var at:Vector3=door(car)+car.global_basis.x*-0.45
		var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*2.0,at-Vector3.UP*3.0,0xffffffff,[car.get_rid()])
		var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and Vector3(hit.normal).y>0.65:
			var yaw:float=atan2(car.global_basis.z.x,car.global_basis.z.z)
			var pose:PackedFloat32Array=living.motion.bank.retarget(host.agents[id].rig,"NB_STAND_0_CYC",0.0,true,hit.position,yaw)
			if pose.size()==147:
				r._fresh(id,pose,PackedFloat32Array(),0.0);r.states.erase(id);return
	r.cancel(id)
func _pose(id:int,car:RigidBody3D,d:Dictionary,dt:float)->bool:
	var r=host.recovery;var rig:Array=host.agents[id].rig
	var anchor:Vector3=car.to_global(Vector3(-0.38,0.37,0.42))
	var facing:Vector3=car.global_basis.z.normalized()
	var yaw:float=atan2(facing.x,facing.z)
	var pose:PackedFloat32Array=living.motion.bank.retarget(rig,"NB_STAND_0_CYC",0.0,true,anchor-Vector3.UP*0.9,yaw)
	if pose.size()!=147:return false
	var side:Vector3=facing.cross(Vector3.UP).normalized();var axis:Vector3=brain._native_vec(side)
	for leg in [1,4]:
		pose=host.player_motion.subtree(pose,leg,Quaternion(axis,PI*0.45),rig)
		pose=host.player_motion.subtree(pose,leg+1,Quaternion(axis,-PI*0.45),rig)
	var shift:Vector3=brain._native_vec(anchor)-r._p(pose,0)
	for i in range(21):r._write(pose,i,r._p(pose,i)+shift,r._q(pose,i))
	for upper in [14,18]:
		brain._arm_pose(pose,pose,upper,anchor+facing*0.52+Vector3.UP*0.40+side*(-0.15 if upper==14 else 0.15),Vector3.DOWN)
	if not r._apply(id,pose,d.prev,dt):return false
	d.prev=pose;r.states[id].prev=pose;return true
func tick(id:int,dt:float)->bool:
	if not drivers.has(id):return false
	var d:Dictionary=drivers[id];var car=d.car
	if not is_instance_valid(car) or not sandbox_alive(id) or host.recovery.states.get(id,{}).get("kind","")!="living_drive" or host.drag_id==id or host.recovery.shot_locked(id) or host.drag_prop==car or (host.taxi_drive and host.taxi==car) or not brain.sandbox.ai_enabled or not living.enabled:
		leave(id,false);return false
	d.age+=dt
	var goal:Vector3=d.goal;var delta:Vector3=goal-car.global_position;delta.y=0.0
	var forward:Vector3=car.global_basis.z;forward.y=0.0;forward=forward.normalized()
	var reached:bool=delta.length()<4.5 or d.age>12.0
	if brain.time-float(d.progress_at)>2.5:
		reached=reached or car.global_position.distance_to(d.last)<0.5;d.last=car.global_position;d.progress_at=brain.time
	if not _clear_path(car,goal) or car.global_basis.y.dot(Vector3.UP)<0.7:reached=true
	var b:Dictionary=brain.sandbox.brains[id];b.move=Vector2.ZERO;b.run=false;b.state="Driving cruiser"
	if reached:d["parking"]=true
	if d.get("parking",false):
		car.park()
		if car.linear_velocity.length()<1.0 or d.age>15.0:leave(id,true);return true
	else:
		var angle:float=forward.signed_angle_to(delta.normalized(),Vector3.UP)
		car.drive(Vector2(clampf(angle*1.8,-1.0,1.0),0.55 if absf(angle)<1.0 else 0.20),7.0,dt,false)
	if not _pose(id,car,d,dt):leave(id,false)
	return true
func sandbox_alive(id:int)->bool:return brain.sandbox._alive(id)
