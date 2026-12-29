extends CharacterBody3D
## Direct skeletal locomotion. The native body is created only for a severe
## reaction, never used as the normal player motor or normal visual rig.
const SOURCE=preload("res://addons/godot_als/character/als_character.glb")
const Rig=preload("res://scripts/als_port/physical_rig.gd")
const HEIGHT=1.82
const CROUCH_HEIGHT=1.18
const RADIUS=.32
const WALK=2.4
const RUN=5.3
const SPRINT=7.2
var avatar:Node3D
var skeleton:Skeleton3D
var anim:AnimationPlayer
var tree:AnimationTree
var playback:AnimationNodeStateMachinePlayback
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
var mesh_nodes:Array[MeshInstance3D]=[]
var l_arm:int=-1
var r_arm:int=-1
var head:int=-1
var spines:PackedInt32Array=[]
const AIM=preload("res://addons/godot_als/character/overlays/PistolTwoHanded.res")
var arm_tracks:Array[Vector2i]=[]
var arm_weight:=0.0
var world_equipment:Node3D
var right_hand_index:=-1
const WORLD_TOOLS=preload("res://scripts/sandbox_tools_visual.gd")
const WEAPON=preload("res://scripts/floating_weapon.gd")
func show_equipment(item:String)->void:
	if not third_person or item=="Unarmed" or not visible:
		if is_instance_valid(world_equipment):world_equipment.hide()
		return
	if not is_instance_valid(world_equipment):
		world_equipment=WORLD_TOOLS.new();add_child(world_equipment);world_equipment.setup(true)
	if item=="Gun" and not world_equipment.items.has("Gun"):
		var gun:=WEAPON.new();gun.set_model("pistol");world_equipment.set_firearm(gun)
	world_equipment.equip(item);world_equipment.show()
	if right_hand_index>=0:
		skeleton.force_update_all_bone_transforms()
		var hand:Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(right_hand_index).origin
		var dir:Vector3=-(Basis(Vector3.UP,view_yaw)*Basis(Vector3.RIGHT,view_pitch)).z
		var b:=WEAPON.aim_basis(dir)
		var grip:Vector3=Vector3(0,-.14,.09) if item in ["Physgun","Toolgun"] else WEAPON.grip_points("pistol")[0]
		world_equipment.global_transform=Transform3D(b,hand-b*grip)

func setup()->bool:
	collision_layer=1<<7;collision_mask=1
	floor_snap_length=.24;floor_max_angle=deg_to_rad(47);floor_stop_on_slope=true
	shape=CollisionShape3D.new();capsule=CapsuleShape3D.new();capsule.radius=RADIUS;capsule.height=HEIGHT;shape.shape=capsule;shape.position.y=HEIGHT*.5;add_child(shape)
	avatar=SOURCE.instantiate();avatar.name="DirectAnimatedAvatar";add_child(avatar)
	skeleton=avatar.find_children("*","Skeleton3D",true,false)[0]
	anim=avatar.find_children("*","AnimationPlayer",true,false)[0]
	for m in avatar.find_children("*","MeshInstance3D",true,false):mesh_nodes.append(m)
	right_hand_index=skeleton.find_bone("hand_r");head=skeleton.find_bone("head");l_arm=skeleton.find_bone("upperarm_l");r_arm=skeleton.find_bone("upperarm_r")
	for k in ["spine_01","spine_02","spine_03"]:spines.append(skeleton.find_bone(k))
	var aim_clip:Animation=AIM.get_animation("aim_stand")
	for i in aim_clip.get_track_count():
		if aim_clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D:continue
		var path:=aim_clip.track_get_path(i)
		if path.get_subname_count()==0:continue
		var bone:=skeleton.find_bone(path.get_subname(0))
		var ancestor:=bone
		while ancestor>=0 and ancestor not in [l_arm,r_arm]:ancestor=skeleton.get_bone_parent(ancestor)
		if ancestor>=0:
			arm_tracks.append(Vector2i(bone,i))
	_build_tree()
	set_third_person(false)
	direct_ready=playback!=null
	return direct_ready
func _clip(name:String)->AnimationNodeAnimation:
	var n:=AnimationNodeAnimation.new();n.animation=name;return n
func _space(prefix:String,idle:String)->AnimationNodeBlendSpace2D:
	var b:=AnimationNodeBlendSpace2D.new()
	# Six authored diagonals + forward/back. Lateral directions are continuous
	# interpolations of the two neighboring diagonals, rather than snapped poses.
	var names:Array=["walk","walk_right_forward","walk_right_backward","walk_backward","walk_left_backward","walk_left_forward"]
	if prefix=="run":names=["run_forward","run_right_forward","run_right_backward","run_backward","run_left_backward","run_left_forward"]
	elif prefix=="crouch":names=["crouch_forward","crouch_right_forward","crouch_right_backward","crouch_backward","crouch_left_backward","crouch_left_forward"]
	var points:Array[Vector2]=[Vector2(0,1),Vector2(1,.65),Vector2(1,-.65),Vector2(0,-1),Vector2(-1,-.65),Vector2(-1,.65)]
	b.add_blend_point(_clip(idle),Vector2.ZERO,-1,idle)
	for i in names.size():b.add_blend_point(_clip(names[i]),points[i],-1,names[i])
	b.sync=true
	return b
func _build_tree()->void:
	# Duplicate only the selected clip resources so loop behavior isn't modified
	# globally for the existing Player Sandbox.
	var lib:=AnimationLibrary.new()
	var clips=["idle","walk","walk_right_forward","walk_right_backward","walk_backward","walk_left_backward","walk_left_forward","run_forward","run_right_forward","run_right_backward","run_backward","run_left_backward","run_left_forward","crouch_forward","crouch_right_forward","crouch_right_backward","crouch_backward","crouch_left_backward","crouch_left_forward","crouch_idle","sprint","jump","fall","fall_fast","land_light","land_heavy","stop","turn","turn_right","crouch_rotate_left","crouch_rotate_right"]
	for name in clips:
		if not anim.has_animation(name):continue
		var a:Animation=anim.get_animation(name).duplicate()
		if name.begins_with("walk") or name.begins_with("run") or name.begins_with("crouch_") or name in ["idle","sprint","fall","fall_fast"]:a.loop_mode=Animation.LOOP_LINEAR
		# Root translation remains motor-owned; keep the authored pelvis motion.
		for i in range(a.get_track_count()-1,-1,-1):
			var path:=str(a.track_get_path(i))
			if path.ends_with(":root") and a.track_get_type(i) in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D]:a.remove_track(i)
		lib.add_animation(name,a)
	for k in anim.get_animation_library_list():anim.remove_animation_library(k)
	anim.add_animation_library("",lib)
	var sm:=AnimationNodeStateMachine.new()
	sm.add_node("walk",_space("walk","idle"))
	sm.add_node("run",_space("run","idle"))
	sm.add_node("crouch",_space("crouch","crouch_idle"))
	for name in ["sprint","jump","fall","fall_fast","land_light","land_heavy","stop","turn","turn_right","crouch_rotate_left","crouch_rotate_right"]:sm.add_node(name,_clip(name))
	var nodes:Array=sm.get_node_list()
	for a in nodes:
		if a in ["Start","End"]:continue
		for b in nodes:
			if a==b or b in ["Start","End"]:continue
			var t:=AnimationNodeStateMachineTransition.new();t.xfade_time=.13;t.switch_mode=AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE;sm.add_transition(a,b,t)
	tree=AnimationTree.new();avatar.add_child(tree);tree.anim_player=tree.get_path_to(anim);tree.root_node=NodePath("..");tree.tree_root=sm
	tree.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL;tree.active=true
	playback=tree.get("parameters/playback");playback.start("walk");state="walk";tree.advance(0)
func set_third_person(on:bool)->void:
	third_person=on
	if not on and is_instance_valid(world_equipment):world_equipment.hide()
	for m in mesh_nodes:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
func _can_stand()->bool:
	var q:=PhysicsShapeQueryParameters3D.new();var full:=CapsuleShape3D.new();full.radius=RADIUS*.97;full.height=HEIGHT-.025
	q.shape=full;q.transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*(HEIGHT*.5+.025));q.collision_mask=collision_mask;q.exclude=[get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func _approach_air(wish:Vector3,wish_speed:float,dt:float)->void:
	if wish.length_squared()<.001:return
	var flat:=Vector3(velocity.x,0,velocity.z)
	var add:float=wish_speed-flat.dot(wish)
	if add>0:flat+=wish*minf(add,9.0*wish_speed*dt)
	flat=flat.limit_length(10.8);velocity.x=flat.x;velocity.z=flat.z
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
		var accel:float=27.0 if wish.length_squared()>.001 else 34.0
		horizontal=horizontal.move_toward(target,dt*accel)
		velocity.x=horizontal.x;velocity.z=horizontal.z
		if jump and not crouched:velocity.y=5.35;air_time=0
		else:velocity.y=-.7
	else:
		velocity.y=maxf(-48.0,velocity.y-18.0*dt)
		_approach_air(wish.normalized(),speed*desired_move.length(),dt)
		air_time+=dt
	move_and_slide()
	grounded=is_on_floor()
	last_impact=0
	if grounded and not on_floor:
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
func _play(next:String)->void:
	if state==next:return
	state=next;playback.travel(next)
func animate(dt:float,sprint:bool,walk:bool)->void:
	landing=maxf(0,landing-dt);brake_time=maxf(0,brake_time-dt);turn_clock=maxf(0,turn_clock-dt)
	var speed:=Vector2(velocity.x,velocity.z).length()
	var offset:=wrapf(view_yaw-heading,-PI,PI);var limit:=deg_to_rad(65 if armed else 80)
	if speed>.25:
		heading=rotate_toward(heading,view_yaw,dt*10.0);turn_clock=0.0
	elif absf(offset)>limit:
		if turn_clock<=0:turning=("crouch_rotate_left" if offset>0 else "crouch_rotate_right") if crouched else ("turn" if offset>0 else "turn_right");turn_clock=.36
		heading=rotate_toward(heading,view_yaw,dt*4.5)
	elif turn_clock>0:heading=rotate_toward(heading,view_yaw,dt*4.5)
	avatar.rotation.y=heading+PI
	var local:Vector3=Basis(Vector3.UP,-heading)*Vector3(velocity.x,0,velocity.z)
	var gait:Vector2=Vector2(local.x,-local.z)/maxf(CROUCH_HEIGHT if crouched else WALK if walk else RUN,.1)
	gait=gait.limit_length(1.0)
	for n in ["walk","run","crouch"]:tree.set("parameters/"+n+"/blend_position",gait)
	var next:String="crouch" if crouched else "walk" if walk or speed<2.5 else "run"
	if not grounded:next="jump" if velocity.y>1.2 and air_time<.3 else "fall_fast" if air_time>.85 else "fall"
	elif landing>0:next="land_heavy" if landing_heavy else "land_light"
	elif brake_time>0 and desired_move.length_squared()<.02:next="stop"
	elif turn_clock>0 and speed<.25:next=turning
	elif sprint and not armed and desired_move.y>.6 and speed>5.4:next="sprint"
	_play(next)
	# Tree evaluates the authored skeletal clips directly; no native calls.
	tree.advance(dt)
	offset=wrapf(view_yaw-heading,-PI,PI)
	var torso_yaw:float=clampf(offset,-limit,limit)*(.70 if armed else .32)
	for bone in spines:
		if bone>=0:
			var q:=skeleton.get_bone_pose_rotation(bone)
			skeleton.set_bone_pose_rotation(bone,q*Quaternion(Vector3.UP,torso_yaw/3.0)*Quaternion(Vector3.RIGHT,(-view_pitch*.14 if armed else 0.0)+lean.z+reaction.z))
	if head>=0:
		var q:=skeleton.get_bone_pose_rotation(head);skeleton.set_bone_pose_rotation(head,q*Quaternion(Vector3.UP,offset-torso_yaw)*Quaternion(Vector3.RIGHT,-view_pitch*.54))
	arm_weight=move_toward(arm_weight,float(armed and air_time<1.0),dt*6.0)
	if arm_weight>0:
		var aim_clip:Animation=AIM.get_animation("aim_low" if crouched else "aim_stand")
		var t:=clampf(.5+(view_pitch*.58+recoil*.13-sin(reload*PI)*.85)/PI,0,1)
		for pair in arm_tracks:
			var target:=aim_clip.rotation_track_interpolate(pair.y,t)
			skeleton.set_bone_pose_rotation(pair.x,skeleton.get_bone_pose_rotation(pair.x).slerp(target,arm_weight))
	recoil=move_toward(recoil,0,dt*5);reload=maxf(0.0,reload-dt)
func pose_for_native(rig:Array)->PackedFloat32Array:
	var mapping:=Rig.new()
	if not mapping.bind(skeleton,rig):return PackedFloat32Array()
	skeleton.force_update_all_bone_transforms()
	return mapping.sample()
