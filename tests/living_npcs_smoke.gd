extends "res://scripts/studio.gd"
var failed:=0
var phase:=0
var t:=0.0
var civilian:=-1
var cop:=-1
var swat:=-1
var bandit:=-1
var origin:=Vector3.ZERO
var moved:=false
var sampled:=false
var authored_ticks:=0
var leg_motion:=false
var prev_leg:=Quaternion.IDENTITY
var leg_sampled:=false
var walk_clip:=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failed+=1
func begin()->void:
	_set_stage("Room");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	civilian=sandbox.spawn("Smart Civilian",Vector3(0,0,0));cop=sandbox.spawn("Smart Cop",Vector3(-3,0,-1));swat=sandbox.spawn("Smart SWAT",Vector3(3,0,-1));bandit=sandbox.spawn("Smart Bandit",Vector3(0,0,-4));sandbox.ai_enabled=false
	var living=sandbox.brain.living
	check(living.profiles.size()==4 and living.is_officer(swat),"opt-in profiles and SWAT role")
	check(living.profiles[civilian].gait!=living.profiles[cop].gait,"individual gait")
	check(sandbox.brain.physical(swat),"new role native actor")
	check(living.motion.bank.ready(),"Skate pose bank loaded")
	phase=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if phase==0:return
	t+=dt
	var living=sandbox.brain.living
	if phase==1 and t>0.8:
		origin=runtime.center(civilian)
		living.profiles[civilian].until=sandbox.brain.time+8.0
		sandbox.brains[civilian].goal=origin+Vector3(0,0,3)
		living.profiles[civilian].next_social=sandbox.brain.time+8.0
		living.profiles[civilian].curiosity=0.0
		sandbox.brain.situational_learning=false
		sandbox.ai_enabled=true;phase=2;t=0
	elif phase==2:
		if living.motion.states.has(civilian) and living.motion.states[civilian].pose.size()==147:sampled=true
		if living.motion.owns(civilian):
			authored_ticks+=1
			if str(living.motion.states[civilian].clip).contains("WALK"):walk_clip=true
			var pose:PackedFloat32Array=runtime.part_frames(civilian)
			var relative:Quaternion=recovery._q(pose,0).inverse()*recovery._q(pose,2)
			if leg_sampled and relative.angle_to(prev_leg)>0.025:leg_motion=true
			prev_leg=relative;leg_sampled=true
		if runtime.center(civilian).distance_to(origin)>0.15:moved=true
		if t>2.0:
			check(sampled,"retargeted physical pose sampled")
			check(moved,"authored root locomotion")
			check(authored_ticks>30,"sustained full-body authored ownership")
			check(leg_motion,"animated knee changes relative to pelvis")
			check(walk_clip,"actual Skate walk clip selected")
			print("AUTHORED TICKS ",authored_ticks)
			recovery.shot_interrupt(civilian)
			check(not living.motion.owns(civilian) and not recovery.active(civilian) and recovery.shot_locked(civilian),"same-body shot handoff")
			var shot_point:Vector3=sandbox.brain._p(runtime.part_frames(civilian),10)
			check(runtime.shot(civilian,10,shot_point,Vector3.BACK,15.0)>=0,"native reaction accepts hit after animation")
			# Recorded in-world gunshot and harm event; no direct synthetic dispatch assignment.
			var point:Vector3=runtime.center(civilian)
			living.hear(runtime.center(bandit),bandit)
			sandbox.brain._damage(civilian,15.0,bandit,point,true,10,false)
			phase=3;t=0
	elif phase==3 and t>2.8:
		check(living.incidents.size()>0,"heard/witnessed event creates report")
		var assigned:=false
		for e in living.incidents:
			if not e.assigned.is_empty():assigned=true
		check(assigned,"officer accepts shared incident")
		check(living.profiles[civilian].skills.has("danger"),"personal experience updated")
		check(living.shared_learning.has("Civilian"),"role-level learning recorded")
		check(not sandbox.brain.living.has(sandbox.spawn("Homer",Vector3(0,0,6))),"legacy Homer remains separate")
		selected=bandit;_remove_homer()
		check(not living.has(bandit),"NPC state cleaned on removal")
		print("RESULT ",failed," failures");get_tree().quit(1 if failed else 0)
