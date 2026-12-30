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
var start_time:=0.0
var water_level:=-INF
var flying:=false
var mantle_age:=0.0
var mantle_length:=0.0
var mantle_from:=Vector3.ZERO
var mantle_to:=Vector3.ZERO
var mantle_clip:="mantle_low"
var jump_clip:="jump"
var jump_was_held:=false
var jump_active:=false
const AIR_DURATION:=2.0*5.35/18.0
var turn_clock:=0.0
var turning:=""
var state:=""
var pose_clock:=0.0
var lean:=Vector3.ZERO
var reaction:=Vector3.ZERO
var relaxed_idle:=false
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
var action_name:=""
var action_age:=0.0
var action_length:=0.0
var action_serial:=0
var left_punch:=false
var action_stance:=""
var aim_offset:=0.0
var aim_pitch:=0.0
var move_blend:=Vector2.ZERO
var turn_step:=0.0
var takeoff_pending:=false
var last_stance:=""
var last_gait:=""
const WORLD_TOOLS=preload("res://scripts/sandbox_tools_visual.gd")
const WEAPON=preload("res://scripts/floating_weapon.gd")
func setup(pose_only:bool=false)->bool:
	collision_layer=1<<7;collision_mask=1
	floor_snap_length=.24;floor_max_angle=deg_to_rad(47);floor_stop_on_slope=true
	shape=CollisionShape3D.new();capsule=CapsuleShape3D.new();capsule.radius=RADIUS;capsule.height=HEIGHT;shape.shape=capsule;shape.position.y=HEIGHT*.5;add_child(shape)
	var host=get_parent()
	if pose_only:
		if not fred.load_bank(host.rig,host.character_profile):return false
		fred.root=Node3D.new()
		add_child(fred.root)
		# Reuse the native actor's renderer. Only joint transforms are needed.
		for i in 21:
			var socket:=MeshInstance3D.new()
			fred.root.add_child(socket)
			fred.nodes.append(socket)
	elif not fred.setup(self,host.rig,host.character_profile):return false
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
func toggle_flight()->void:
	flying=not flying;velocity=Vector3.ZERO;landing=0;mantle_length=0;air_time=0;jump_active=false;takeoff_pending=false
func _step_up(horizontal:Vector3,dt:float)->void:
	if horizontal.length_squared()<.01:return
	var step:=horizontal*dt
	var wall:=KinematicCollision3D.new()
	if not test_move(global_transform,step,wall):return
	if wall.get_normal().y>.45:return
	var raised:=global_transform
	var rise:=Vector3.UP*.34
	if test_move(raised,rise):return
	raised.origin+=rise
	# Probe to the center of the tread, not just the rounded capsule edge.
	var dir:=horizontal.normalized()
	var probe:=dir*maxf(step.length(),RADIUS+.10)
	if test_move(raised,probe):return
	raised.origin+=probe
	var hit:=KinematicCollision3D.new()
	if not test_move(raised,Vector3.DOWN*.40,hit):return
	if hit.get_normal().y<.72:return
	var height:=.34+hit.get_travel().y
	if height<.015 or height>.325:return
	# The longer probe only measures tread height; never teleport its horizontal distance.
	var lifted:=global_transform
	lifted.origin+=Vector3.UP*(height+.015)
	if test_move(global_transform,Vector3.UP*(height+.015)) or test_move(lifted,step):return
	global_position+=Vector3.UP*(height+.015)
var foot_offsets:Dictionary={}
var foot_normals:Dictionary={}
func _leg_anchor(i:int,key:String)->Vector3:
	var a:Variant=fred.rig[i][key]
	return Vector3(a[0],a[1],a[2])
func _leg_ground_adjust(dt:float)->void:
	var space:=get_world_3d().direct_space_state
	var weight:=1.0-exp(-dt*16.0)
	for upper in [1,4]:
		var lower:int=upper+1
		var foot:int=upper+2
		if int(fred.rig[lower].parent)!=upper or int(fred.rig[foot].parent)!=lower:continue
		var a:Node3D=fred.nodes[upper]
		var b:Node3D=fred.nodes[lower]
		var c:Node3D=fred.nodes[foot]
		var hip:Vector3=a.transform*_leg_anchor(upper,"anchor")
		var knee:Vector3=b.transform*_leg_anchor(lower,"anchor")
		var ankle:Vector3=c.transform*_leg_anchor(foot,"anchor")
		var p:Vector3=c.global_position
		var geometry:Dictionary=fred.rig[foot]
		var basis:=c.global_basis
		var extent:float=float(geometry.radius)+absf(basis.y.y)*float(geometry.half)
		if geometry.get("boxed")!=null:
			var box:Array=geometry.boxed
			extent=absf(basis.x.y)*float(box[0])+absf(basis.y.y)*float(box[1])+absf(basis.z.y)*float(box[2])
		var sole:float=p.y-extent
		var stance_weight:float=1.0-smoothstep(.045,.15,sole-global_position.y)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x,sole+.25,p.z),Vector3(p.x,sole-.23,p.z),collision_mask,[get_rid()]))
		var offset:=0.0
		var normal:=Vector3.UP
		if grounded and not crouched and mantle_length<=0 and not flying and not hit.is_empty() and hit.normal.y>.65:
			offset=clampf(hit.position.y+.012-sole,-.12,.18)*stance_weight
			normal=Vector3.UP.lerp(hit.normal,stance_weight)
		var smooth_offset:=lerpf(float(foot_offsets.get(foot,0.0)),offset,weight)
		foot_offsets[foot]=smooth_offset
		var smooth_normal:Vector3=foot_normals.get(foot,Vector3.UP)
		smooth_normal=smooth_normal.lerp(normal,weight).normalized()
		foot_normals[foot]=smooth_normal
		if not grounded or flying or mantle_length>0:continue
		var l1:=hip.distance_to(knee)
		var l2:=knee.distance_to(ankle)
		var goal:=ankle+avatar.global_basis.inverse()*Vector3.UP*smooth_offset
		var delta:=goal-hip
		if minf(l1,l2)<.01 or delta.length()<.01:continue
		var dir:=delta.normalized()
		var d:=clampf(delta.length(),absf(l1-l2)+.001,l1+l2-.001)
		var pole:=knee-hip-dir*(knee-hip).dot(dir)
		if pole.length_squared()<.00001:pole=Vector3.FORWARD-dir*Vector3.FORWARD.dot(dir)
		if pole.length_squared()<.00001:continue
		var along:float=(l1*l1-l2*l2+d*d)/(2.0*d)
		var new_knee:=hip+dir*along+pole.normalized()*sqrt(maxf(0.0,l1*l1-along*along))
		var new_ankle:=hip+dir*d
		var original_foot_basis:=c.transform.basis
		fred.turn_part(upper,Basis(Quaternion((knee-hip).normalized(),(new_knee-hip).normalized())))
		var current_knee:Vector3=b.transform*_leg_anchor(lower,"anchor")
		var current_ankle:Vector3=c.transform*_leg_anchor(foot,"anchor")
		fred.turn_part(lower,Basis(Quaternion((current_ankle-current_knee).normalized(),(new_ankle-current_knee).normalized())))
		var local_normal:=avatar.global_basis.inverse()*smooth_normal
		var tilt:=Quaternion(Vector3.UP,local_normal.normalized())
		var target_basis:=Basis(Quaternion.IDENTITY.slerp(tilt,.65))*original_foot_basis
		fred.turn_part(foot,target_basis*c.transform.basis.inverse())
func _begin_mantle(wish:Vector3)->bool:
	if wish.length_squared()<.04 or not fred.idx.has("als/mantle_high") or not fred.idx.has("als/mantle_low"):return false
	var dir:=wish.normalized()
	var space:=get_world_3d().direct_space_state
	var wall:=space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.42,global_position+Vector3.UP*.42+dir*.86,collision_mask,[get_rid()]))
	if wall.is_empty() or absf(wall.normal.y)>.35:return false
	if wall.collider is RigidBody3D and not wall.collider.freeze:return false
	var over:Vector3=wall.position+dir*(RADIUS+.18)
	var top:=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(over.x,global_position.y+1.95,over.z),Vector3(over.x,global_position.y+.38,over.z),collision_mask,[get_rid()]))
	if top.is_empty() or top.normal.y<.72:return false
	var target:Vector3=top.position+Vector3.UP*.025
	var h:=target.y-global_position.y
	if h<.40 or h>1.9:return false
	var raised:=global_transform
	var lift:=Vector3.UP*(h+.06)
	if test_move(raised,lift):return false
	raised.origin+=lift
	if test_move(raised,Vector3(target.x-raised.origin.x,0,target.z-raised.origin.z)):return false
	mantle_from=global_position;mantle_to=target;mantle_age=0
	mantle_clip="mantle_low" if h<1.05 else "mantle_high"
	mantle_length=fred.duration("als/"+mantle_clip)*.85
	velocity=Vector3.ZERO;landing=0;return true
func _mantle_tick(dt:float)->void:
	mantle_age+=dt
	var u:=clampf(mantle_age/mantle_length,0,1)
	var lift:=smoothstep(0.0,.48,u)
	var across:=smoothstep(.48,.90,u)
	var dest:=mantle_from.lerp(mantle_to,across)
	dest.y=lerpf(mantle_from.y,mantle_to.y+.055,lift)-.055*smoothstep(.90,1.0,u)
	var delta:=dest-global_position
	if test_move(global_transform,delta):
		mantle_length=0;velocity=Vector3.ZERO;return
	global_position=dest
	if u>=1.0:mantle_length=0;velocity=Vector3.ZERO
func motor(dt:float,move:Vector2,jump:bool,sprint:bool,walk:bool,wants_crouch:bool)->void:
	if not direct_ready:return
	desired_move=move.limit_length(1.0)
	crouched=wants_crouch or (crouched and not _can_stand())
	var ht:float=CROUCH_HEIGHT if crouched else HEIGHT
	capsule.height=ht;shape.position.y=ht*.5
	eye_height=move_toward(eye_height,ht-.17,dt*3.8)
	var wish:Vector3=Basis(Vector3.UP,view_yaw)*Vector3(desired_move.x,0,-desired_move.y)
	var speed:float=(WALK if walk else SPRINT if sprint and desired_move.y>.6 else RUN)
	var pressed:=jump and not jump_was_held
	jump_was_held=jump
	if flying:
		var ascent:=float(jump)-float(wants_crouch)
		velocity=velocity.move_toward((wish+Vector3.UP*ascent).limit_length(1.0)*speed,dt*18.0)
		move_and_slide();grounded=false;last_impact=0;animate(dt,sprint,walk);return
	if mantle_length>0:
		_mantle_tick(dt);grounded=false;last_impact=0;animate(dt,sprint,walk);return
	if pressed and is_on_floor() and not crouched and _begin_mantle(wish if wish.length_squared()>.04 else -Basis(Vector3.UP,view_yaw).z):
		grounded=false;animate(dt,sprint,walk);return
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
		var accel:float=lerpf(15.0,27.0,clampf(horizontal.length()/RUN,0,1)) if wish.length_squared()>.001 else 22.0
		horizontal=horizontal.move_toward(target,dt*accel)
		velocity.x=horizontal.x;velocity.z=horizontal.z
		if jump and not crouched:
			jump_clip="jump" if horizontal.length()<.5 else ("jump_walk_" if horizontal.length()<2.6 else "jump_run_")+("left" if gait_clock<.5 else "right")
			velocity.y=5.35;air_time=0;hop_grace=0;takeoff_pending=true;jump_active=true;landing=0
		else:
			velocity.y=-.7;_step_up(horizontal,dt)
	else:
		velocity.y=maxf(-48.0,velocity.y-18.0*dt)
		_approach_air(wish.normalized(),speed*desired_move.length(),dt)
		air_time+=dt
	var depth:=water_level-global_position.y
	if depth>.05:
		var swim:=4.6 if jump else clampf((depth-1.05)*5,-2,3)+1.55
		velocity.y=lerpf(velocity.y,swim,1-exp(-dt*12))
	move_and_slide()
	grounded=is_on_floor()
	last_impact=0
	if grounded and not on_floor:
		hop_grace=.20
		last_impact=maxf(0,-v0.y);landing_heavy=last_impact>8.0
		if last_impact>2.4:landing=.48 if landing_heavy else .22
		air_time=0.0;jump_active=false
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
	if moving_before and not moving and grounded and horizontal.length()>1.7:brake_time=.42
	if moving and not moving_before and grounded:start_time=.6
	if moving:brake_time=0
	else:start_time=0
	moving_before=moving
	lean=lean.lerp((v0-velocity).limit_length(1.0)*.10,1.0-exp(-dt*10.0));reaction=reaction.move_toward(Vector3.ZERO,dt*1.8)
	previous_velocity=v0
	animate(dt,sprint,walk)
func hold_type()->String:
	if not armed:return "free"
	if equipment=="Physgun":return "phys"
	if equipment=="Toolgun":return "gun"
	match WEAPON.resolve_model(weapon_name):
		"smg":return "smg"
		"ak47","sniper","flamethrower":return "rifle"
		"rpg":return "rpg"
		"shotgun":return "shotgun"
		"revolver":return "revolver"
		_:return "gun"
func punch_phase(t:float)->float:
	if t<.2:return .12*smoothstep(0,.2,t)
	if t<.46:return .12+.48*smoothstep(.2,.46,t)
	return .6+.4*smoothstep(.46,1,t)
func trigger_attack(melee:bool)->void:
	left_punch=not left_punch if melee else left_punch
	action_name=("punch_left" if left_punch else "punch") if melee else "shoot"
	action_age=0.0;action_length=.36 if melee else .24
	action_stance=hold_type();action_serial+=1;recoil=1.0
func trigger_reload()->void:
	action_name="reload";action_age=0.0;action_length=1.05;action_stance=hold_type();action_serial+=1;reload=1
func movement_pose(stance:String,gait:String,phase:float,xy:Vector2,age:float)->PackedFloat32Array:
	var idle:PackedFloat32Array=fred.sample(stance+("/crouch_idle" if gait=="crouch" else "/idle"),age)
	# Blend in a nine-point Cartesian movement space, not elapsed seconds on clips
	# of different lengths. The center is the hold-specific idle.
	var x:=clampf(xy.x,-1,1);var y:=clampf(xy.y,-1,1)
	var h:="E" if x>=0 else "W";var v:="N" if y>=0 else "S"
	var a:PackedFloat32Array=fred.sample_phase(stance+"/"+gait+"_"+h,phase)
	var b:PackedFloat32Array=fred.sample_phase(stance+"/"+gait+"_"+v,phase)
	var c:PackedFloat32Array=fred.sample_phase(stance+"/"+gait+"_"+v+h,phase)
	return Motion.blend(Motion.blend(idle,a,absf(x)),Motion.blend(b,c,absf(x)),absf(y))
func als_direction(gait:String,dir:String,phase:float)->PackedFloat32Array:
	if gait=="sprint":
		if dir=="N":return fred.sample_phase("als/sprint_N",phase)
		gait="run"
	if dir in ["E","W"]:
		return Motion.blend(fred.sample_phase("als/"+gait+"_N"+dir,phase),fred.sample_phase("als/"+gait+"_S"+dir,phase),.5)
	return fred.sample_phase("als/"+gait+"_"+dir,phase)
func als_move(stance:String,gait:String,phase:float,xy:Vector2,age:float)->PackedFloat32Array:
	if gait=="crouch" or not fred.idx.has("als/run_N"):return movement_pose(stance,"run" if gait=="sprint" else gait,phase,xy,age)
	var x:=clampf(xy.x,-1,1);var y:=clampf(xy.y,-1,1)
	var h:="E" if x>=0 else "W";var v:="N" if y>=0 else "S"
	var idle:PackedFloat32Array=fred.sample("als/idle" if relaxed_idle and stance=="free" else stance+"/idle",age)
	var lower:=Motion.blend(Motion.blend(idle,als_direction(gait,h,phase),absf(x)),Motion.blend(als_direction(gait,v,phase),als_direction(gait,v+h,phase),absf(x)),absf(y))
	if stance=="gun" and equipment=="Gun" and gait in ["run","sprint"]:
		var carry:=Motion.blend(idle,movement_pose(stance,"run",phase,xy,age),.32)
		lower=fred.action_pose(lower,carry,1.0)
	elif stance!="free":lower=fred.action_pose(lower,movement_pose(stance,"run" if gait=="sprint" else gait,phase,xy,age),1.0)
	return lower
func als_action(stance:String,clip:String,time:float,hold_clip:String)->PackedFloat32Array:
	if not fred.idx.has("als/"+clip):return fred.sample(stance+"/"+hold_clip,time)
	var target:=fred.sample("als/"+clip,time)
	if stance!="free":target=fred.action_pose(target,fred.sample(stance+"/"+hold_clip,time),1.0)
	return target
func animate(dt:float,sprint:bool,walk:bool)->void:
	landing=maxf(0,landing-dt);turn_clock=maxf(0,turn_clock-dt);brake_time=maxf(0,brake_time-dt);start_time=maxf(0,start_time-dt)
	var speed:=Vector2(velocity.x,velocity.z).length()
	var offset:=wrapf(view_yaw-heading,-PI,PI)
	var limit:=deg_to_rad(55 if armed else 65)
	var old_heading:=heading
	if speed>.22 or mantle_length>0:
		heading=rotate_toward(heading,view_yaw,dt*8.0);turn_clock=0
	elif absf(offset)>limit:
		turn_clock=.32
		heading=rotate_toward(heading,view_yaw-signf(offset)*deg_to_rad(14),dt*5.4)
	elif turn_clock>0:
		heading=rotate_toward(heading,view_yaw,dt*4.5)
	var angular_step:=wrapf(heading-old_heading,-PI,PI)
	turn_step=lerpf(turn_step,clampf(angular_step/maxf(dt,.001)/5.4,-1,1),1.0-exp(-dt*12))
	avatar.rotation.y=heading+PI
	var local:Vector3=Basis(Vector3.UP,-heading)*Vector3(velocity.x,0,velocity.z)
	var stance:=hold_type()
	var gait:="crouch" if crouched else "walk" if walk or speed<2.5 else "sprint" if sprint and speed>5.5 else "run"
	var nominal:=1.65 if crouched else 2.4 if gait=="walk" else 7.2 if gait=="sprint" else 5.3
	var move_xy:=Vector2(local.x,-local.z)
	if move_xy.length()>.001:
		move_xy/=maxf(absf(move_xy.x),absf(move_xy.y))
		move_xy*=clampf(speed/nominal,0,1)
	else:move_xy=Vector2.ZERO
	if speed<.16 and turn_clock>0:move_xy=Vector2(turn_step*.30,0)
	move_blend=move_blend.lerp(move_xy,1.0-exp(-dt*14))
	var next:="move" if speed>.16 or turn_clock>0 else "crouch_idle" if crouched else "idle"
	if mantle_length>0:next="mantle"
	elif flying:next="fall"
	elif not grounded:
		next="jump" if jump_active and air_time<=AIR_DURATION+dt else "fall"
	elif landing>0 and not takeoff_pending:next="land"
	elif brake_time>0 and not crouched and speed<2.7:next="stop"
	if takeoff_pending and not grounded:takeoff_pending=false
	if next!=state:state=next;clip_age=0
	clip_age+=dt
	if speed>.12 or turn_clock>0:
		gait_clock=fposmod(gait_clock+dt*clampf(speed/nominal,.32,1.8)/fred.duration("als/"+("run_N" if gait=="run" else "sprint_N" if gait=="sprint" else "walk_N")),1.0)
	var target:PackedFloat32Array
	if next=="move":
		target=als_move(stance,gait,gait_clock,move_blend,clip_age)
		if start_time>0 and sprint and desired_move.y>.6 and not crouched:
			target=Motion.blend(target,als_action(stance,"start",(.6-start_time),"idle"),start_time/.6)
	elif next=="stop":
		target=Motion.blend(fred.sample(stance+"/idle",clip_age),als_action(stance,"stop" if gait_clock<.5 else "stop_right",(.42-brake_time)*2.2,"idle"),brake_time/.42)
	elif next=="mantle":
		target=fred.sample("als/"+mantle_clip,mantle_age/maxf(.001,mantle_length)*fred.duration("als/"+mantle_clip))
	elif next=="jump" or next=="fall" or next=="land":
		var time:=clip_age
		if next=="jump":time=minf(clip_age,fred.duration(stance+"/jump"))
		if next=="land":
			time=clampf(1.0-landing/(.48 if landing_heavy else .22),0,1)*fred.duration(stance+"/land")
		var clip:=jump_clip if next=="jump" else "land_heavy" if next=="land" and landing_heavy else next
		if next=="jump":time=clampf((air_time+dt)/AIR_DURATION,0,1)*fred.duration("als/"+clip)
		if next=="land":time=clampf(1.0-landing/(.48 if landing_heavy else .22),0,1)*fred.duration("als/"+clip)
		target=als_action(stance,clip,time,next)
		# A short hop preserves the gait phase and fades into the next takeoff.
		if next=="land" and speed>.2:
			target=Motion.blend(als_move(stance,gait,gait_clock,move_blend,clip_age),target,clampf(landing/.19,0,1)*.65)
	elif next=="idle" and relaxed_idle and stance=="free":target=fred.sample("als/idle",clip_age)
	else:target=fred.sample(stance+"/"+next,clip_age)
	if stance!=last_stance:
		if action_stance!=stance:action_name=""
		last_stance=stance
	if not action_name.is_empty() and action_length>0:
		var progress:=clampf(action_age/action_length,0,1)
		if action_name.begins_with("punch"):progress=punch_phase(progress)
		var key:=action_stance+"/"+action_name
		var gesture:PackedFloat32Array=fred.sample(key,progress*fred.duration(key))
		var weight:=minf(1.0,minf((action_age+dt)/.045,(action_length-action_age)/.075))
		target=fred.action_pose(target,gesture,clampf(weight,0,1))
		action_age+=dt
		if action_age>=action_length:action_name=""
	var response:=22.0 if not action_name.is_empty() else 14.0
	blend_pose=Motion.blend(blend_pose,target,1.0-exp(-dt*response))
	fred.apply(blend_pose)
	var stride:=minf(speed/RUN,1.0) if next=="move" and not crouched else 0.0
	avatar.rotation.z=lerpf(avatar.rotation.z,.032*sin(gait_clock*TAU)*stride,1-exp(-dt*15))
	var bounce:=sin(gait_clock*TAU*2)*.032*minf(speed/RUN,1.0) if next=="move" and not crouched else 0.0
	avatar.position.y=lerpf(avatar.position.y,bounce,1.0-exp(-dt*22))
	_leg_ground_adjust(dt)
	# Aim is a bounded hierarchy of rotations about actual Fred joints.
	offset=wrapf(view_yaw-heading,-PI,PI)
	aim_offset=lerpf(aim_offset,clampf(offset,-limit,limit),1.0-exp(-dt*18))
	aim_pitch=lerpf(aim_pitch,clampf(view_pitch,deg_to_rad(-60),deg_to_rad(60)),1.0-exp(-dt*18))
	var torso_yaw:=aim_offset*(.82 if armed else .42)
	var torso_pitch:=aim_pitch*(.85 if armed else .20)
	for i in [7,8,9,10]:
		fred.turn_part(i,Basis(Vector3.UP,torso_yaw*.25)*Basis(Vector3.RIGHT,-torso_pitch*.25))
	fred.turn_part(11,Basis(Vector3.UP,aim_offset-torso_yaw)*Basis(Vector3.RIGHT,-(aim_pitch-torso_pitch)*.65))
	fred.turn_part(12,Basis(Vector3.RIGHT,-(aim_pitch-torso_pitch)*.35))
	recoil=move_toward(recoil,0,dt*5);reload=maxf(0,reload-dt)
func pose_for_native(_rig:Array)->PackedFloat32Array:
	return fred.frames_world()

# Local joint edits after the shared motor has sampled the current ALS frame.
func gesture_pose(kind:String,t:float)->void:
	var w:=smoothstep(.0,.28,t)*(1.0-smoothstep(1.21,1.7,t))
	if kind in ["Nod","Shake head"]:
		fred.turn_part(11,Basis(Vector3.RIGHT if kind=="Nod" else Vector3.UP,.31*sin(t*10)*w))
		return
	for upper in [14,18]:
		if upper==14 and kind in ["Wave","Gesture","Hand mouth","Fist bump","Handhold","Wipe tears","Call for help"]:continue
		var side:=1.0 if upper==18 else -1.0
		var reach:=Vector3(side*.38,.12,.8)
		match kind:
			"Wave","Call for help":reach=Vector3(side*.65+.38*sin(t*14),.85,.3)
			"Hands up","Celebrate","Give up","Kneel surrender":reach=Vector3(side*.6,1,.2)
			"Hands head","Disbelief","Worried":reach=Vector3(-side*.32,1,.16)
			"Hand mouth","Hands mouth","Box guard","Wipe tears","Scared trembling":reach=Vector3(-side*.46,.68,.65)
			"Cross arms","Apologize","Exhausted":reach=Vector3(-side,-.24,.38)
			"Shrug","Startled":reach=Vector3(side,.18,.35)
			"Hug","Handhold","Fist bump":reach=Vector3(-side*.24,.1,1)
			"Plead","Reassure","Encourage","Relief":reach=Vector3(-side*.42,.4+.22*sin(t*8),.69)
		for part in [upper,upper+1]:
			var aim:=reach if part==upper+1 else Vector3(side*.45,reach.y-.65,.5)
			var axis:Vector3=fred.nodes[part+1].position-fred.nodes[part].position
			if not axis.is_zero_approx():
				fred.turn_part(part,Basis(Quaternion.IDENTITY.slerp(Quaternion(axis.normalized(),aim.normalized()),w)))
