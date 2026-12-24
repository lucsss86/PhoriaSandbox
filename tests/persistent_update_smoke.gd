extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
	for id in agents.keys():selected=id;_remove_homer()
	var id:int=sandbox.spawn("Homer",Vector3.ZERO)
	check(body_parts_tool.picker.item_count==21,"21 body part choices")
	var f:PackedFloat32Array=runtime.part_frames(id);var pos:Vector3=sandbox.brain._p(f,14)
	var extra:RigidBody3D=body_parts_tool.attach(id,14,pos+Vector3.RIGHT*.08,Vector3.LEFT)
	check(is_instance_valid(extra),"physical appendage spawned")
	if is_instance_valid(extra):
		var key:int=extra.get_instance_id();var a:Dictionary=body_parts_tool.attached[key]
		check(a.joint is PinJoint3D and not extra.freeze and extra.has_meta("appendage_owner"),"actual dynamic body and pin constraint")
		running=true
		body_parts_tool.tick(1.0/60.0)
		for i in range(15):await get_tree().physics_frame
		check(extra.global_position.distance_to(runtime.center(id))<2.0,"physical attachment stays with actor")
		body_parts_tool.remove_owner(id)
		check(not extra.has_meta("appendage_owner") and body_parts_tool.attached.is_empty(),"detach becomes loose part")
	var loose:RigidBody3D=body_parts_tool.spawn_loose(Vector3(5,0,0));check(is_instance_valid(loose) and loose.has_meta("euphoria_part"),"loose body part")
	running=false
	# A severed hand must survive both handoff paths.
	f=runtime.part_frames(id);pos=sandbox.brain._p(f,16)
	check(runtime.sever(id,16,pos,Vector3.ZERO)>=0 and runtime.is_severed(id,16),"native hand severed")
	f=runtime.part_frames(id);check(recovery._fresh(id,f,PackedFloat32Array(),0.0) and runtime.is_severed(id,16),"fresh handoff preserves severed hand")
	check(recovery._resume_motion(id,f) and runtime.is_severed(id,16),"resume preserves severed hand")
	# Clearance probe inside actual prop.
	_spawn_prop("Heavy block",Vector3(8,0,0));var block:RigidBody3D=props.back();block.freeze=true
	await get_tree().physics_frame
	var blocked_pose:PackedFloat32Array=f.duplicate();blocked_pose[0]=block.global_position.x;blocked_pose[1]=-block.global_position.z;blocked_pose[2]=block.global_position.y
	check(not recovery.recovery_clear(id,blocked_pose),"geometry overlap blocks recovery")
	selected=id;_remove_homer();_clear_props()
	var m:int=monsters.spawn("Mutated Homer",Vector3.ZERO);var target_id:int=sandbox.spawn("Homer",Vector3(0,0,-1.2))
	var hp:float=agents[m].health;var mf:PackedFloat32Array=runtime.part_frames(m)
	check(monsters.bullet_hit(m,10,sandbox.brain._p(mf,10),Vector3.FORWARD,25,10,target_id),"monster shot handled by relentless path")
	check(agents[m].health<hp and not recovery.shot_locked(m),"monster takes damage without shot interruption")
	selected=m;_remove_homer();selected=target_id;_remove_homer()
	id=sandbox.spawn("Homer",Vector3.ZERO);_set_session(3)
	var a=animator;var k:String=a.target_key
	a.length=1.0;a.playhead=0.0;a.add_pose();a.physics_duration.value=1.0;a.add_physics();a.toggle_play()
	for i in range(61):a.tick(1.0/60.0)
	check(a.cache.has(k) and a.cache[k].size()==61,"all 61 simulation frames recorded")
	var original:Dictionary=a.cache[k].duplicate(true)
	a.toggle_play()
	var max_error:float=0.0
	for i in range(60):
		a.tick(1.0/60.0)
		var actual:PackedFloat32Array=runtime.part_frames(id);var recorded:PackedFloat32Array=original[a.last_frame]
		for j in range(actual.size()):max_error=maxf(max_error,absf(actual[j]-recorded[j]))
	check(max_error<.0001,"replayed physical transforms match recording")
	check(a.cache[k]==original,"replay preserves exact recorded frames")
	a.seek(.5);a.part=16;a.add_muscular()
	check(a.cache[k].has(29) and not a.cache[k].has(30) and a.cache[k][29]==original[29],"edit invalidates only suffix")
	a.toggle_play()
	for i in range(61):a.tick(1.0/60.0)
	check(a.cache[k].size()==61 and a.cache[k][29]==original[29],"edited suffix rerecorded with unchanged prefix")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
