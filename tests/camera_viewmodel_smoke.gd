extends "res://scripts/studio.gd"
var failures:int=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	_set_session(5);frontend_active=false
	weapon_idx=sandbox._find_weapon("pistol");_sandbox_tool("Hero shoot")
	gun_two_hands=true;running=true;single_step=false
	sandbox.player_tools.first_person=true;pitch=0.0;follow=true
	for i in range(90):await get_tree().physics_frame
	await get_tree().process_frame
	var tools=sandbox.player_tools
	check(offboard_sandbox.owns(sandbox.hero),"authored player pose acquired")
	check(is_instance_valid(tools.fp_root) and tools.fp_root.get_parent()==cam and tools.fp_root.visible,"camera-local rig active")
	check(is_instance_valid(tools.fp_arms) and is_instance_valid(tools.fp_armed_skeleton) or tools.fp_nodes.size()==6,"independent copied arms")
	check(is_instance_valid(tools.fp_armed_weapon) and tools.fp_armed_weapon.visible,"local firearm copy active")
	if is_instance_valid(tools.fp_root):
		var copy_root:Node3D=tools.fp_root
		var old_mask:int=tools.fp_camera_mask
		var physical:PackedFloat32Array=runtime.part_frames(sandbox.hero)
		var previous:PackedFloat32Array=offboard_sandbox.previous_pose
		var reference:Basis=offboard_sandbox.viewmodel_basis
		var vm=preload("res://scripts/camera_viewmodel.gd")
		var shifted:PackedFloat32Array=previous.duplicate()
		for part in range(21):
			shifted[part*7]+=10.0;shifted[part*7+1]-=7.0;shifted[part*7+2]+=3.0
		var projected:Vector3=vm.projection(previous,true,reference,1.0)*vm.part(previous,20).origin
		var shifted_projected:Vector3=vm.projection(shifted,true,reference,1.0)*vm.part(shifted,20).origin
		check(projected.distance_to(shifted_projected)<0.00001,"world translation cancels out")
		print("LOCAL HAND ",projected)
		tools.first_person_visual_tick(0.016)
		var revision:int=tools.fp_pose_revision
		tools.first_person_visual_tick(0.016)
		check(physical==runtime.part_frames(sandbox.hero),"presentation tick does not change physical pose")
		check(tools.fp_pose_revision==revision,"render frame reuses last authored pose")
		var yaw0:float=yaw;yaw+=0.1
		tools.first_person_visual_tick(0.016)
		check(tools.fp_motion.sway.length()>0.001,"look sway reacts")
		yaw=yaw0
		_sandbox_tool("Hero melee")
		for i in range(15):await get_tree().physics_frame
		await get_tree().process_frame
		check(tools.fp_root==copy_root and tools.fp_root.visible,"fists reuse local rig")
		check(not is_instance_valid(tools.fp_armed_weapon) or not tools.fp_armed_weapon.visible,"old firearm hidden")
		tools.first_person=false;tools.first_person_visual_tick(0.0)
		check(tools.fp_root==null and cam.cull_mask==old_mask,"third person restores camera mask")
		tools.first_person=true;tools.first_person_visual_tick(0.016)
		check(is_instance_valid(tools.fp_root) and tools.fp_root!=copy_root,"reentry recreates viewmodel")
	print("RESULT ",failures," failures")
	get_tree().quit(1 if failures else 0)
