extends "res://scripts/studio.gd"
var n:=0
var fails:=0
var id:=-1
var best_arms:=-1.0
var best_legs:=-1.0
var best_both:=-1.0
var best_pitch:=0.0
var held_frames:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:fails+=1
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for a in agents.keys():selected=a;_remove_homer()
	_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	id=sandbox.hero;running=true;single_step=false;auto_recovery=false
	_sandbox_tool("Hero melee")
func segment(f:PackedFloat32Array,a:int,b:int)->Vector3:
	return offboard_sandbox.world(offboard_sandbox.joint(f,b,agents[id].rig)-offboard_sandbox.joint(f,a,agents[id].rig)).normalized()
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if id<0:return
	n+=1
	var off=offboard_sandbox;var f:PackedFloat32Array=runtime.part_frames(id)
	if n==60:stick=Vector2(0,1);sandbox.sprint=true
	if n==130:
		check(off.owns(id),"native dive from offboard sprint")
		off.select_pose("Dive");off.set_pose_held(true);off.request_physical(true)
	if n>130 and n<205 and off.pose_applied:
		held_frames+=1
		var axis:Vector3=(sandbox.brain._p(f,10)-sandbox.brain._p(f,0)).normalized()
		var arms:float=1.0;var legs:float=1.0
		for k in [14,18]:arms=minf(arms,minf(segment(f,k,k+1).dot(axis),segment(f,k+1,k+2).dot(axis)))
		for k in [1,4]:legs=minf(legs,minf(segment(f,k,k+1).dot(-axis),segment(f,k+1,k+2).dot(-axis)))
		best_arms=maxf(best_arms,arms);best_legs=maxf(best_legs,legs);best_both=maxf(best_both,minf(arms,legs));best_pitch=maxf(best_pitch,absf(axis.dot(Vector3.FORWARD)))
		if n%10==0:print("ANGLES ",segment(f,14,15).dot(axis)," ",segment(f,15,16).dot(axis)," ",segment(f,18,19).dot(axis)," ",segment(f,19,20).dot(axis)," TARGET ",segment(off.pose_reference,14,15)," ",segment(off.pose_reference,15,16));print("DOLPHIN ",n," arms ",arms," legs ",legs," axis ",axis," stable ",runtime.stable_status(id))
	if n==205:
		print("DOLPHIN TRACE frames ",held_frames," arms ",best_arms," legs ",best_legs," simultaneous ",best_both," pitch ",best_pitch)
		check(off.last_native_dive_result>=0,"native dive accepted")
		check(held_frames>10,"pose applied during physical dive")
		check(best_arms>0.65,"physical arms reach above head")
		check(best_legs>0.8,"physical legs straighten")
		check(best_both>0.55,"simultaneous straight dolphin shape")
		off.set_pose_held(false);stick=Vector2.ZERO
	if n==210:
		check(not off.pose_applied,"release returns control")
		print("RESULT ",fails," failures");get_tree().quit(1 if fails else 0)
