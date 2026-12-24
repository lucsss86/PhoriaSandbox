extends "res://scripts/studio.gd"
var n:=0
var fails:=0
var id:=-1
var start_pos:=Vector3.ZERO
var max_travel:=0.0
var lock_frames:=0
var start_foot:=Vector3.ZERO
var max_foot:=0.0
var got_up:=false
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
	_sandbox_tool("Hero shoot")
func segment(f:PackedFloat32Array,a:int,b:int)->Vector3:
	return offboard_sandbox.world(offboard_sandbox.joint(f,b,agents[id].rig)-offboard_sandbox.joint(f,a,agents[id].rig)).normalized()
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if id<0:return
	n+=1
	var off=offboard_sandbox;var f:PackedFloat32Array=runtime.part_frames(id)
	if n==60:
		check(off.owns(id),"offboard active before shot")
		start_pos=runtime.center(id);start_foot=sandbox.brain._p(f,3)
		recovery.shot_interrupt(id);_release_native_authority(id)
		check(runtime.shot(id,10,sandbox.brain._p(f,10),Vector3.RIGHT,8.0)>=0,"native shot")
		stick=Vector2(0,1);sandbox.player_attack(true)
	if n>60 and n<125 and recovery.shot_locked(id):
		lock_frames+=1
		var d:Vector3=runtime.center(id)-start_pos
		max_travel=maxf(max_travel,d.dot(Vector3(-sin(yaw),0,-cos(yaw))))
		max_foot=maxf(max_foot,sandbox.brain._p(f,3).distance_to(start_foot))
		if n%10==0:print("REACTION ",n," balance ",runtime.is_balancing(id)," fallen ",runtime.is_fallen(id)," drive ",off.reaction_drive_ticks," travel ",max_travel," foot ",max_foot)
	if n==125:
		print("REACTION TRACE ",lock_frames," inputs ",off.reaction_drive_ticks," travel ",max_travel," foot ",max_foot," shots ",off.reaction_shots)
		check(lock_frames>4 and off.reaction_drive_ticks>4,"native movement input during shot lock")
		check(max_travel>0.05 and max_foot>0.08,"physical translation and foot movement during reaction")
		check(off.reaction_shots>0,"actual firearm fired during reaction")
		check(not recovery.active(id) or not recovery.shot_locked(id),"no authored locomotion during shot")
		stick=Vector2.ZERO
	if n==180:
		# Use a calibrated rest-pose reference and check the whole dolphin shape.
		off.actor=id;var p:PackedFloat32Array=off.retarget("RIG_TPOSE",0.0,false);p=off._dolphin_reference(p,id)
		for k in [14,18]:
			check(segment(p,k,k+1).dot(Vector3.UP)>.93 and segment(p,k+1,k+2).dot(Vector3.UP)>.93,"dolphin arm straight "+str(k))
		for k in [1,4]:check(segment(p,k,k+1).dot(Vector3.DOWN)>.98 and segment(p,k+1,k+2).dot(Vector3.DOWN)>.98,"dolphin leg straight "+str(k))
		check(off.getup_remaining()==0.0,"initial getup ready")
		mobile_hud.offboard_mode=true;mobile_hud.sandbox_mode=true;mobile_hud._layout();check(mobile_hud.actions.has("GetUp") and mobile_hud.icons.has("Dive"),"getup and dive controls present")
		recovery.shot_reactions.erase(id);off.request_physical(false)
	if n>200 and n<430 and not got_up and recovery._grounded_for_getup(id,f):
		got_up=off.request_getup()
		if got_up:
			check(recovery.rising(id),"manual getup begins recovery")
			check(absf(off.getup_remaining()-5.0)<0.04,"5 second cooldown")
			check(not off.request_getup(),"cooldown rejects repeat")
	if n>180 and n<430 and n%30==0:print("GETUP STATE ",n," physical ",off.physical_actor," fallen ",runtime.is_fallen(id)," ground ",recovery._grounded_for_getup(id,f)," shot ",recovery.shot_locked(id)," body up ",(sandbox.brain._p(f,12)-sandbox.brain._p(f,0)).normalized()," rising ",recovery.rising(id))
	if n==430:
		check(got_up,"getup actually ran on grounded fallen Homer")
	if n==750:
		check(off.getup_remaining()==0.0,"getup cooldown expires")
		print("RESULT ",fails," failures");get_tree().quit(1 if fails else 0)
