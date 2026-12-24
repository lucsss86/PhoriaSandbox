extends RefCounted
## Additional in-game actuators. Numeric wires are evaluated by ComplexMechanisms.
const TOOLS=["Ride seat","Seat steering","Steering wheel","Turbine","Jet engine","Linear servo","Robot joint","Robot controller","Walking turret","Turret","Proximity trap","Exoskeleton","Suspension","Gyroscope","Altitude sensor","Contact sensor","Battery","Invert","Clamp"]
const TWO_BODY=["Steering wheel","Robot joint","Linear servo","Suspension"]
const ACTIVE=["Steering wheel","Turbine","Jet engine","Linear servo","Robot joint","Robot controller","Walking turret","Turret","Proximity trap","Exoskeleton","Gyroscope"]
var host
var owner
var seat_id:int=0
var control_drive:float=0.0
var control_steer:float=0.0
func _init(studio,mechanisms)->void:
	host=studio;owner=mechanisms
func seat_body()->RigidBody3D:
	if not owner.modules.has(seat_id):return null
	var m:Dictionary=owner.modules[seat_id]
	return m.body if m.kind=="Ride seat" and is_instance_valid(m.body) else null
func _connected_to_seat(body:RigidBody3D)->bool:
	var base:RigidBody3D=seat_body()
	if not is_instance_valid(base):return false
	var seen:Array=[base];var cursor:int=0
	while cursor<seen.size() and seen.size()<=64:
		var current:RigidBody3D=seen[cursor];cursor+=1
		if current==body:return true
		for id in owner.modules:
			var m:Dictionary=owner.modules[id]
			if m.kind not in ["Weld","Hinge","Slider","Ball socket","Steering wheel","Robot joint","Suspension","Linear servo"]:continue
			var next:RigidBody3D=m.other if m.body==current else (m.body if m.other==current else null)
			if is_instance_valid(next) and not seen.has(next):seen.append(next)
	return false
func assemble_walker(body:RigidBody3D,m:Dictionary)->void:
	if not host._can_add_prop(4) or owner.modules.size()>owner.MAX_MODULES-4:
		owner._status("Not enough space for four articulated legs; attach Robot joints manually");return
	var joints:Array[int]=[]
	var prior_axis:Vector3=owner.axis;var prior_strength:float=owner.strength;var prior_extra:float=owner.secondary
	body.global_position+=Vector3.UP*0.72
	for i in range(4):
		var x:float=-0.45 if i%2==0 else 0.45
		var z:float=-0.33 if i<2 else 0.33
		var anchor:Vector3=body.to_global(Vector3(x,-0.08,z))
		var count:int=host.props.size();host._spawn_prop("Robot limb",anchor-Vector3.UP*0.65)
		if host.props.size()==count:continue
		var leg:RigidBody3D=host.props.back();leg.global_position=anchor-Vector3.UP*0.32
		owner.axis=Vector3.RIGHT;owner.strength=38.0;owner.secondary=25.0
		var id:int=owner._create("Robot joint",body,leg,anchor,anchor)
		if id>0:joints.append(id);owner.modules[id].gait_owner=m.get("id",0);owner.modules[id].gait_phase=0.0 if i in [0,3] else PI
	owner.axis=prior_axis;owner.strength=prior_strength;owner.secondary=prior_extra
	m.walk_joints=joints
func leave_seat()->void:
	seat_id=0;control_drive=0.0;control_steer=0.0
func ride()->void:
	if seat_id!=0:leave_seat();owner._status("Exited seat");return
	if host.session_mode!=5 or not host.sandbox._alive(host.sandbox.hero):return
	if host.lan!=null and (host.lan.ready_for_clients or host.lan.world_ready):return
	var p:Vector3=host.runtime.center(host.sandbox.hero);var nearest:float=3.0
	for id in owner.modules:
		var m:Dictionary=owner.modules[id]
		if m.kind!="Ride seat" or not is_instance_valid(m.body):continue
		var d:float=p.distance_to(m.body.to_global(m.p))
		if d<nearest:nearest=d;seat_id=id
	if seat_id==0:owner._status("Install a Ride seat on a prop and stand within 3 m");return
	owner._status("Seated — joystick/WASD drive and steer; Ride exits")
func _nearest(m:Dictionary,body:RigidBody3D,range_limit:float)->Dictionary:
	if host.runtime==null or host.sandbox==null:return {}
	var found:Dictionary={};var origin:Vector3=body.global_position;var best:float=range_limit
	if is_instance_valid(m.get("turret_visual")):origin=m.turret_visual.global_position
	for id in host.agents:
		if not host.sandbox._alive(id) or id==int(m.get("actor",-1)):continue
		if id==host.sandbox.hero and not bool(m.get("target_player",false)):continue
		var target:Vector3=host.runtime.center(id);var distance:float=origin.distance_to(target)
		if distance>=best or distance<0.15:continue
		var query:=PhysicsRayQueryParameters3D.create(origin,target);query.exclude=_turret_exclusions(m,body)
		var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and origin.distance_to(hit.position)<distance-0.2:continue
		best=distance;found={"id":id,"point":target,"distance":distance}
	return found
func _turret_exclusions(m:Dictionary,body:RigidBody3D)->Array[RID]:
	var result:Array[RID]=[body.get_rid()]
	for leg_id in m.get("walk_joints",[]):
		if owner.modules.has(leg_id):
			var leg:RigidBody3D=owner.modules[leg_id].other
			if is_instance_valid(leg):result.append(leg.get_rid())
	return result
func _aim_and_fire(m:Dictionary,body:RigidBody3D,t:Dictionary,allowed:bool,force:float,dt:float)->void:
	var pivot:Node3D=m.get("turret_visual")
	if not is_instance_valid(pivot):return
	var head:Node3D=pivot.get_node("AimHead")
	var barrel:Node3D=head.get_node("Barrel")
	var marker:Marker3D=barrel.get_node("Muzzle")
	barrel.position.z=move_toward(barrel.position.z,-0.15,dt*0.75)
	if t.is_empty():return
	var local:Vector3=body.global_basis.orthonormalized().inverse()*(Vector3(t.point)-pivot.global_position)
	pivot.rotation.y=lerp_angle(pivot.rotation.y,atan2(-local.x,-local.z),minf(dt*9.0,1.0))
	var aim_local:Vector3=pivot.global_basis.orthonormalized().inverse()*(Vector3(t.point)-head.global_position)
	head.rotation.x=lerp_angle(head.rotation.x,clampf(atan2(aim_local.y,Vector2(aim_local.x,aim_local.z).length()),-1.15,1.15),minf(dt*9.0,1.0))
	var origin:Vector3=marker.global_position;var direction:Vector3=-marker.global_basis.z.normalized()
	if not allowed or float(m.cooldown)>0.0 or direction.dot((Vector3(t.point)-origin).normalized())<0.995:return
	var query:=PhysicsRayQueryParameters3D.create(head.global_position,origin);query.exclude=_turret_exclusions(m,body)
	if not host.get_world_3d().direct_space_state.intersect_ray(query).is_empty():return
	var distance:float=clampf(absf(float(m.extra)),0.5,40.0)+0.6
	query=PhysicsRayQueryParameters3D.create(origin,origin+direction*distance);query.exclude=_turret_exclusions(m,body)
	var wall:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(query)
	if not wall.is_empty():distance=origin.distance_to(wall.position)
	var victim:int=-1;var part:int=-1;var point:Vector3=origin+direction*distance
	for id in host.agents:
		if not host.sandbox._alive(id):continue
		var pick:PackedFloat32Array=host.runtime.ray_pick(id,origin,origin+direction*distance)
		if pick.size()!=4:continue
		var at:=Vector3(pick[1],pick[2],pick[3]);var gap:float=origin.distance_to(at)
		if gap<distance:victim=id;part=int(pick[0]);point=at;distance=gap
	# Cosmetic effects originate from the actual animated barrel. Native shot reactions own the target.
	host.sandbox.weapon_fx.flash(-1000-int(m.id),origin,direction,"M4")
	var weapon:int=host.sandbox._find_weapon("m4")
	if weapon<0:weapon=host.sandbox._find_weapon("pistol")
	host.sandbox.play_gun_audio(origin,weapon,-1);MusicManager.combat_event()
	_tracer(origin,point)
	barrel.position.z=-0.085
	body.apply_impulse(-direction*minf(force*0.025,2.5),origin-body.global_position)
	m.cooldown=maxf(0.2,absf(float(m.get("interval",0.8))));m.flash=0.12;m.shots=int(m.get("shots",0))+1
	if victim<0:
		if not wall.is_empty() and host.impact_fx!=null:host.impact_fx.emit(point,wall.normal,5)
		return
	if victim==host.sandbox.hero and not bool(m.get("target_player",false)):return
	var brain=host.sandbox.brain
	if brain.actions.has(victim):brain.finish(victim)
	brain._release_manual(victim);brain.queued_combat.erase(victim)
	host._release_taxi_hold(victim);host._release_native_authority(victim)
	if host.injuries!=null:host.injuries.before_hit(victim)
	host.recovery.shot_interrupt(victim)
	if host.awareness_controller!=null:host.awareness_controller.interrupt(victim)
	if host.recovery.frozen.has(victim):host.recovery.freeze(victim,false)
	var old:float=float(host.agents[victim].health)
	var hp:float=host.runtime.reaction_shot(victim,weapon,part,point,direction,old,clampf(force,1.0,80.0)) if weapon>=0 else -1.0
	if hp<0.0:return
	host.agents[victim].health=hp;host.hit_marks[victim]={"point":point,"time":host.face_clock};m.hits=int(m.get("hits",0))+1
	if host.injuries!=null:host.injuries.hit(victim,part,point,maxf(0.0,old-hp),part!=12)
	if host.impact_fx!=null:host.impact_fx.emit(point,-direction,9)
	if hp<=0.0:brain.dying[victim]=brain.time+0.45
func _tracer(start:Vector3,end:Vector3)->void:
	var gap:float=start.distance_to(end)
	if gap<0.03:return
	var node:=MeshInstance3D.new();var mesh:=CylinderMesh.new();mesh.top_radius=0.012;mesh.bottom_radius=0.012;mesh.height=gap;mesh.radial_segments=5;mesh.rings=1;node.mesh=mesh
	var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color(1.0,0.78,0.31);node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(node);node.global_position=(start+end)*0.5;node.quaternion=Quaternion(Vector3.UP,(end-start).normalized());node.get_tree().create_timer(0.07).timeout.connect(node.queue_free)
func _impact(m:Dictionary,body:RigidBody3D,target:Dictionary,force:float)->void:
	var id:int=target.id;var point:Vector3=target.point;var direction:Vector3=(point-body.global_position).normalized()
	host.sandbox.brain.living.motion.physical_interrupt(id)
	host.runtime.impulse(id,9,point,direction*clampf(force,1.0,80.0))
	host.sandbox.brain._damage(id,clampf(force*0.10,0.0,18.0),-1,point,true,9,true)
	m["cooldown"]=maxf(0.2,absf(float(m.get("interval",0.8))))
	m["flash"]=0.12
func tick_module(m:Dictionary,a:float,b:float,input:float,dt:float)->void:
	var body:RigidBody3D=m.body;var other:RigidBody3D=m.other
	var v:float=float(m.value);var extra:float=float(m.extra)
	var kind:String=m.kind
	if kind=="Invert":m.out=-a;return
	if kind=="Clamp":m.out=clampf(a,-absf(v),absf(v));return
	if not is_instance_valid(body):return
	var direction:Vector3=body.global_basis.orthonormalized()*Vector3(m.axis)
	var limit:float=clampf(absf(v),0.0,20000.0)
	var enabled:bool=absf(input)>0.001
	m.cooldown=maxf(0.0,float(m.get("cooldown",0.0))-dt)
	m.flash=maxf(0.0,float(m.get("flash",0.0))-dt)
	match kind:
		"Ride seat","Seat steering":
			m.out=(control_drive if kind=="Ride seat" else control_steer) if seat_id!=0 and _connected_to_seat(body) else 0.0
		"Steering wheel","Robot joint":
			if not is_instance_valid(other):return
			var joint:HingeJoint3D=m.joint as HingeJoint3D
			if not is_instance_valid(joint):return
			var ref:Vector3=Vector3.FORWARD if absf(Vector3(m.axis).dot(Vector3.RIGHT))>0.8 else Vector3.RIGHT
			var angle:float=rad_to_deg((body.global_basis*ref).signed_angle_to(other.global_basis*ref,direction))
			var seated_control:bool=seat_id!=0 and _connected_to_seat(body)
			var gait_owner:int=int(m.get("gait_owner",0))
			var gait_active:bool=owner.modules.has(gait_owner) and float(owner.modules[gait_owner].out)>0.5
			var command:float=input if kind=="Robot joint" else (a if int(m.a)!=0 else (control_steer if seated_control else input))
			if gait_active and int(m.a)==0:command=sin(owner.clock*5.5+float(m.gait_phase))
			var target_angle:float=clampf(command* v,-160.0,160.0)
			joint.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR,enabled or gait_active or (kind=="Steering wheel" and seated_control))
			joint.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY,clampf(deg_to_rad(target_angle-angle)*6.0,-12,12))
			joint.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE,clampf(absf(extra),0.1,100.0));m.out=angle
		"Turbine","Jet engine":
			var throttle:float=clampf(input,-1.0,1.0)
			m.mem=move_toward(float(m.mem),throttle,dt*maxf(0.1,absf(extra)))
			body.apply_force(direction*limit*float(m.mem),body.global_basis*Vector3(m.p));m.out=m.mem
			var rotor:Node3D=body.get_node_or_null("TurbineRotor") as Node3D
			if is_instance_valid(rotor):rotor.rotate_y(float(m.mem)*dt*25.0)
		"Linear servo","Suspension":
			if not is_instance_valid(other):return
			var pa:Vector3=body.to_global(m.p);var pb:Vector3=other.to_global(m.q);var difference:Vector3=pb-pa
			var dist:float=difference.length()
			if dist<0.001:return
			var n:Vector3=difference/dist
			var goal:float=maxf(0.05,float(m.rest)+(clampf(input,-1,1)*extra if kind=="Linear servo" else 0.0))
			var force:float=clampf((dist-goal)*limit+(other.linear_velocity-body.linear_velocity).dot(n)*maxf(1.0,absf(extra)),-15000,15000)
			if enabled or kind=="Suspension":body.apply_force(n*force,pa-body.global_position);other.apply_force(-n*force,pb-other.global_position)
			m.out=dist
		"Gyroscope":
			if enabled:body.apply_torque((body.global_basis.y.cross(Vector3.UP)*limit-body.angular_velocity*absf(extra)).limit_length(5000))
			m.out=rad_to_deg(body.global_basis.y.angle_to(Vector3.UP))
		"Altitude sensor":m.out=body.global_position.y
		"Contact sensor":
			body.contact_monitor=true;body.max_contacts_reported=4;m.out=float(body.get_contact_count()>0)
		"Battery":
			if float(m.mem)<=0.0 and not m.get("battery_initialized",false):m.mem=clampf(absf(v),1,10000);m.battery_initialized=true
			m.mem=maxf(0.0,float(m.mem)-absf(a)*dt);m.out=float(m.mem>0.0)
		"Robot controller":
			var t:Dictionary=_nearest(m,body,clampf(absf(extra),1,50))
			var distance:float=t.get("distance",1000.0)
			m.out=owner._eval(m,a,b,dt,body.linear_velocity.length(),distance,100.0,0.0,0.0,float(not t.is_empty())) if enabled else 0.0
		"Turret","Walking turret","Proximity trap":
			if not enabled:
				m.out=0.0
				if kind!="Proximity trap":_aim_and_fire(m,body,{},false,limit,dt)
				return
			var t:Dictionary=_nearest(m,body,clampf(absf(extra),0.5,40.0));m.out=float(not t.is_empty())
			if t.is_empty():
				if kind!="Proximity trap":_aim_and_fire(m,body,t,false,limit,dt)
				return
			var displacement:Vector3=t.point-body.global_position
			var flat:Vector3=Vector3(displacement.x,0,displacement.z)
			if kind=="Walking turret" and flat.length()>2.4:
				var ray:=PhysicsRayQueryParameters3D.create(body.global_position,body.global_position-Vector3.UP*1.5);ray.exclude=[body.get_rid()]
				if not host.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					body.apply_central_force((flat.normalized()*body.mass*4.0-Vector3(body.linear_velocity.x,0,body.linear_velocity.z)*body.mass*2.0).limit_length(4000))
					body.apply_torque((body.global_basis.y.cross(Vector3.UP)*body.mass*8.0-body.angular_velocity*body.mass*2.0).limit_length(2000))
			if kind=="Walking turret" and flat.length()>0.1:
				var forward:Vector3=-body.global_basis.z;forward.y=0
				body.apply_torque(Vector3.UP*clampf(forward.normalized().signed_angle_to(flat.normalized(),Vector3.UP)*body.mass*5.0,-1500,1500))
			if kind=="Proximity trap":
				if float(m.cooldown)<=0.0:_impact(m,body,t,limit)
			else:_aim_and_fire(m,body,t,int(m.b)==0 or b>0.0,limit,dt)
		"Exoskeleton":
			var actor:int=int(m.actor)
			if not enabled or not host.sandbox._alive(actor):m.out=0.0;return
			var f:PackedFloat32Array=host.runtime.part_frames(actor)
			if f.size()!=147:return
			var back:Vector3=Quaternion(Vector3.RIGHT,-PI/2.0)*host.recovery._q(f,9)*Vector3.BACK
			var p:Vector3=host.runtime.center(actor)+Vector3.UP*0.25+back*0.38
			var error:Vector3=p-body.global_position
			body.apply_central_force((error*body.mass*20.0-body.linear_velocity*body.mass*6.0+Vector3.UP*body.mass*9.8).limit_length(limit));m.out=error.length()
			# Assist physical walking only; never fight native falling, shot or animated controllers.
			if host.runtime.is_balancing(actor) and not host.runtime.is_fallen(actor) and not host.recovery.active(actor) and not host.recovery.shot_locked(actor) and not host._awareness_busy(actor) and error.length()<0.45:
				var velocity:Vector3=host.runtime.velocity(actor);velocity.y=0.0
				if velocity.length()>0.2:host.runtime.impulse(actor,0,host.runtime.center(actor),velocity.normalized()*minf(limit*0.02,35.0)*dt)
