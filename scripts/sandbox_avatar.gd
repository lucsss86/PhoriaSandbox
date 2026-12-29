extends CharacterBody3D
## Direct skeletal locomotion. The native body is created only for a severe
## reaction, never used as the normal player motor or normal visual rig.
const Motion=preload("res://scripts/fred_direct_pose.gd")
const VM=preload("res://scripts/camera_viewmodel.gd")
const HEIGHT=1.82
const CROUCH_HEIGHT=1.18
const RADIUS=.32
const WALK=2.4
const RUN=5.3
const SPRINT=7.2
var capsule:CapsuleShape3D
var shape:CollisionShape3D
var eye_height:=1.65
var heading:=0.0
var view_yaw:=0.0
var view_pitch:=0.0
var crouched:=false
var grounded:=false
var air_time:=0.0
var landing:=0.0
var landing_heavy:=false
var brake_time:=0.0
var moving_before:=false
var turn_clock:=0.0
var turning:=""
var state:=""
var pose_clock:=0.0
var lean:=Vector3.ZERO
var reaction:=Vector3.ZERO
var armed:=true
var recoil:=0.0
var reload:=0.0
var third_person:=false
var direct_ready:=false
var previous_velocity:=Vector3.ZERO
var last_impact:=0.0
var desired_move:=Vector2.ZERO
var last_face:=0.0
var fred=Motion.new()
var avatar:Node3D
var mesh_nodes:Array[MeshInstance3D]=[]
var world_equipment:Node3D
var weapon_name:="pistol"
var equipment:="Physgun"
var hop_grace:=0.0
var blend_pose:=PackedFloat32Array()
var gait_clock:=0.0
var clip_age:=0.0
const WORLD_TOOLS=preload("res://scripts/sandbox_tools_visual.gd")
const WEAPON=preload("res://scripts/floating_weapon.gd")
func setup()->bool:
	collision_layer=1<<7;collision_mask=1
	floor_snap_length=.24;floor_max_angle=deg_to_rad(47);floor_stop_on_slope=true
	shape=CollisionShape3D.new();capsule=CapsuleShape3D.new();capsule.radius=RADIUS;capsule.height=HEIGHT;shape.shape=capsule;shape.position.y=HEIGHT*.5;add_child(shape)
	var host=get_parent()
	if not fred.setup(self,host.rig,host.character_profile):return false
	avatar=fred.root;mesh_nodes=fred.nodes;avatar.rotation.y=PI
	set_third_person(false);direct_ready=true;return true
func set_third_person(on:bool)->void:
	third_person=on
	if not on and is_instance_valid(world_equipment):world_equipment.hide()
	for m in avatar.find_children("*","MeshInstance3D",true,false):m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
func show_equipment(item:String)->void:
	equipment=item
	if not third_person or item=="Unarmed" or not visible:
		if is_instance_valid(world_equipment):world_equipment.hide()
		return
	if not is_instance_valid(world_equipment):
		world_equipment=WORLD_TOOLS.new();add_child(world_equipment);world_equipment.setup(true)
	if item=="Gun":
		if not world_equipment.items.has("Gun"):
			var gun:=WEAPON.new();gun.set_model(weapon_name);world_equipment.set_firearm(gun)
		elif world_equipment.items.Gun.model!=WEAPON.resolve_model(weapon_name):world_equipment.items.Gun.set_model(weapon_name)
	world_equipment.equip(item);world_equipment.show()
	var hand:Vector3=fred.nodes[20].global_position
	var dir:Vector3=-(Basis(Vector3.UP,view_yaw)*Basis(Vector3.RIGHT,view_pitch)).z
	var b:=WEAPON.aim_basis(dir)
	var grip:Vector3=Vector3(0,-.14,.09) if item in ["Physgun","Toolgun"] else WEAPON.grip_points(weapon_name)[0]
	world_equipment.global_transform=Transform3D(b,hand-b*grip)
func _can_stand()->bool:
	var q:=PhysicsShapeQueryParameters3D.new();var full:=CapsuleShape3D.new();full.radius=RADIUS*.97;full.height=HEIGHT-.025
	q.shape=full;q.transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*(HEIGHT*.5+.025));q.collision_mask=collision_mask;q.exclude=[get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func _approach_air(wish:Vector3,wish_speed:float,dt:float)->void:
	if wish.length_squared()<.001:return
	var flat:=Vector3(velocity.x,0,velocity.z)
	var add:float=wish_speed-flat.dot(wish)
	if add>0:flat+=wish*minf(add,9.0*wish_speed*dt)
	flat=flat.limit_length(14.0);velocity.x=flat.x;velocity.z=flat.z
func motor(dt:float,move:Vector2,jump:bool,sprint:bool,walk:bool,wants_crouch:bool)->void:
	if not direct_ready:return
	desired_move=move.limit_length(1.0)
	crouched=wants_crouch or (crouched and not _can_stand())
	var ht:float=CROUCH_HEIGHT if crouched else HEIGHT
	capsule.height=ht;shape.position.y=ht*.5
	eye_height=move_toward(eye_height,ht-.17,dt*3.8)
	var wish:Vector3=Basis(Vector3.UP,view_yaw)*Vector3(desired_move.x,0,-desired_move.y)
	var speed:float=(WALK if walk else SPRINT if sprint and desired_move.y>.6 and not armed else RUN)
	if crouched:speed=1.65
	var v0:Vector3=velocity;var on_floor:bool=is_on_floor()
	var horizontal:=Vector3(velocity.x,0,velocity.z)
	if on_floor:
		var target:=wish*speed
		if hop_grace>0 and jump and not crouched and wish.length_squared()>.02:
			var carry:float=maxf(horizontal.length(),speed)
			target=wish.normalized()*minf(14.0,carry+0.85)
			horizontal=target
		else:hop_grace=maxf(0,hop_grace-dt)
		var accel:float=27.0 if wish.length_squared()>.001 else 34.0
		horizontal=horizontal.move_toward(target,dt*accel)
		velocity.x=horizontal.x;velocity.z=horizontal.z
		if jump and not crouched:velocity.y=5.35;air_time=0;hop_grace=0
		else:velocity.y=-.7
	else:
		velocity.y=maxf(-48.0,velocity.y-18.0*dt)
		_approach_air(wish.normalized(),speed*desired_move.length(),dt)
		air_time+=dt
	move_and_slide()
	grounded=is_on_floor()
	last_impact=0
	if grounded and not on_floor:
		hop_grace=.20
		last_impact=maxf(0,-v0.y);landing_heavy=last_impact>8.0
		if last_impact>2.4:landing=.48 if landing_heavy else .22
		air_time=0.0
	for i in range(get_slide_collision_count()):
		var c:=get_slide_collision(i)
		var obj:=c.get_collider()
		if obj is RigidBody3D and not obj.freeze:
			var rel:Vector3=obj.linear_velocity-v0
			var closing:float=rel.dot(c.get_normal())
			if closing>3.0:
				last_impact=maxf(last_impact,closing);reaction+=c.get_normal()*minf(closing*.055,.45)
			elif c.get_normal().y<.5:obj.apply_impulse(-c.get_normal()*minf(45.0,horizontal.length()*obj.mass*.22),c.get_position()-obj.global_position)
	var moving:bool=desired_move.length_squared()>.02
	if moving_before and not moving and grounded and horizontal.length()>1.7:brake_time=.25
	moving_before=moving
	lean=lean.lerp((v0-velocity).limit_length(1.0)*.10,1.0-exp(-dt*10.0));reaction=reaction.move_toward(Vector3.ZERO,dt*1.8)
	previous_velocity=v0
	animate(dt,sprint,walk)
func animate(dt:float,sprint:bool,walk:bool)->void:
	landing=maxf(0,landing-dt);turn_clock=maxf(0,turn_clock-dt)
	var speed:=Vector2(velocity.x,velocity.z).length()
	var offset:=wrapf(view_yaw-heading,-PI,PI);var limit:=deg_to_rad(62 if armed else 76)
	if speed>.22:
		heading=rotate_toward(heading,view_yaw,dt*11.0);turn_clock=0
	elif absf(offset)>limit:
		turn_clock=.28
		heading=rotate_toward(heading,view_yaw,dt*5.0)
	elif turn_clock>0:heading=rotate_toward(heading,view_yaw,dt*4.0)
	avatar.rotation.y=heading+PI
	var local:Vector3=Basis(Vector3.UP,-heading)*Vector3(velocity.x,0,velocity.z)
	var stance:="free" if not armed else "phys" if equipment in ["Physgun","Toolgun"] else "gun"
	if stance=="gun":
		var model:String=WEAPON.resolve_model(weapon_name)
		if model in ["smg","ak47","sniper"]:stance="rifle"
		elif model=="shotgun":stance="shotgun"
	var gait:="crouch" if crouched else "walk" if walk or speed<2.5 else "run"
	var next:="move" if speed>.16 or turn_clock>0 else "crouch_idle" if crouched else "idle"
	if not grounded:next="jump" if velocity.y>1.2 and air_time<.35 else "fall"
	elif landing>0:next="land"
	elif speed<.5 and reload>0 and armed:next="reload"
	elif speed<1.5 and recoil>.08:next="shoot" if armed else "punch"
	if next!=state:state=next;clip_age=0
	clip_age+=dt
	gait_clock+=dt*clampf(speed/(1.65 if crouched else 2.4 if gait=="walk" else 5.3),.55,1.8)
	var target:PackedFloat32Array
	if next=="move":
		var directions:=["N","NE","E","SE","S","SW","W","NW"]
		var angle:float=fposmod(atan2(local.x,-local.z) if speed>.16 else signf(offset)*PI*.5,TAU)/(PI*.25)
		var n:=floori(angle)%8
		var f:float=angle-floorf(angle)
		target=Motion.blend(fred.sample(stance+"/"+gait+"_"+directions[n],gait_clock),fred.sample(stance+"/"+gait+"_"+directions[(n+1)%8],gait_clock),f)
		if speed<.3:target=Motion.blend(fred.sample(stance+"/idle",clip_age),target,.58)
	else:target=fred.sample(stance+"/"+next,clip_age)
	blend_pose=Motion.blend(blend_pose,target,1.0-exp(-dt*19))
	fred.apply(blend_pose)
	# Turn neck/head about their own joints, not Euler axes of an unrelated rig.
	offset=wrapf(view_yaw-heading,-PI,PI)
	var torso:float=clampf(offset,-limit,limit)*(.65 if armed else .28)
	fred.turn_part(9,Basis(Vector3.UP,torso)*Basis(Vector3.RIGHT,-view_pitch*.35 if armed else 0.0))
	fred.turn_part(11,Basis(Vector3.UP,clampf(offset-torso,-.9,.9))*Basis(Vector3.RIGHT,-view_pitch*.45))
	fred.turn_part(12,Basis(Vector3.RIGHT,-view_pitch*.30))
	recoil=move_toward(recoil,0,dt*5);reload=maxf(0,reload-dt)
func pose_for_native(_rig:Array)->PackedFloat32Array:
	return fred.frames_world()
