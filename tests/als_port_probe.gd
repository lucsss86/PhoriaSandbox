extends "res://scripts/studio.gd"
const Motor=preload("res://scripts/als_port/intent_motor.gd")
const Native=preload("res://scripts/als_port/native_reactions.gd")
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(5);running=false
	var p=preload("res://addons/godot_als/player/als_character.tscn").instantiate()
	p.set_script(Motor);p.get_node("Ragdoll").set_script(Native)
	p.collision_layer=0;p.collision_mask=1;p.visible=false
	add_child(p)
	var rig:Array=agents[sandbox.hero].rig
	print("SOURCE ",p.feet.skeleton.get_bone_count()," clips=",p.locomotion.player.get_animation_list().size())
	for name in ["pelvis","spine_01","spine_02","spine_03","neck_01","head","thigh_l","thigh_r","foot_l","ball_l"]:
		print("REST ",name," ",p.feet.skeleton.get_bone_global_rest(p.feet.skeleton.find_bone(name)))
	for i in [0,1,3,4,6,7,8,9,10,11,12,13,17]:print("TARGET ",i," ",rig[i])
	p.resume_at(Vector3.ZERO,PI,Vector3.ZERO)
	for i in range(120):
		p.drive_intent(1.0/60.0,Vector3.FORWARD,PI,0,false,false,false,false,false)
		await get_tree().physics_frame
	print("SOURCE_MOTOR ",p.global_position," speed=",p.ground_velocity," gait=",p.gait," floor=",p.is_on_floor())
	assert(p.global_position.z< -3.0)
	assert(p.get_node("Model/ALS/Skeleton3D").find_child("PhysicalBoneSimulator3D",true,false)==null)
	get_tree().quit()
