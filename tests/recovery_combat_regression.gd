extends "res://scripts/studio.gd"
var ticks:=0
var hero_id:=-1
var npc_id:=-1
var fighter_id:=-1
var failures:=0
var requested:Dictionary={}
var finished:Dictionary={}
var failed_rises:Dictionary={}
var start_samples:=0
var fighter_checked:=false
var weak_checked:=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin_test")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin_test()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	hero_id=sandbox.hero
	npc_id=sandbox.spawn("Homer",Vector3(5,0,0),"Average",0)
	fighter_id=sandbox.spawn("Fighter",Vector3(-5,0,0),"Average",2)
	running=true;single_step=false;auto_recovery=false
func place_fallen(id:int)->void:
	if id==hero_id:
		player_motion.interrupt(id);player_motion.physical_actor=id;player_motion.physical_elapsed=0.0
	runtime.task(id,"stop");runtime.native_hazard(id,0,0);runtime.network_lock(id,0)
	var center:Vector3=runtime.center(id)
	var f:PackedFloat32Array=recovery._ground_clip(recovery._placed(recovery._sample_actor(id,"front" if id==hero_id else "back",0.0),Vector3(center.x,-center.z,0.0),Quaternion.IDENTITY),-0.008,id)
	runtime.handoff(id,recovery._handoff_state(id,f,PackedFloat32Array(),0.0))
	runtime.task(id,"relax")
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero_id<0:return
	ticks+=1
	if ticks==60:
		start_samples=player_motion.player_port.samples
		place_fallen(hero_id);place_fallen(npc_id)
	if ticks>70 and ticks<250:
		for id in [hero_id,npc_id]:
			if requested.has(id):continue
			var f:PackedFloat32Array=runtime.part_frames(id)
			if not recovery._grounded_for_getup(id,f):continue
			var started:bool=player_motion.request_getup() if id==hero_id else recovery.begin(id)
			if started:
				requested[id]=ticks;print("RISE START ",id," ",ticks)
				check(recovery.states[id].clip=="back","back clip used for both orientations")
	for id in [hero_id,npc_id]:
		if recovery.completed_rise.has(id) and not finished.has(id):finished[id]=ticks;print("RISE COMPLETE ",id," ",ticks)
		if requested.has(id) and not recovery.rising(id) and not finished.has(id) and not failed_rises.has(id):failed_rises[id]=ticks;print("RISE ABORT ",id," ",ticks)
	if ticks in [200,260,320,400]:
		for id in [hero_id,npc_id]:
			var f:PackedFloat32Array=runtime.part_frames(id)
			print("STATE ",ticks," id ",id," up ",(recovery._p(f,12)-recovery._p(f,0)).normalized().z," balance ",runtime.is_balancing(id)," fallen ",runtime.is_fallen(id)," feet ",recovery.feet_supported(id,f)," active ",recovery.active(id)," v ",runtime.velocity(id))
	if ticks==300:
		sandbox.ai_enabled=true
		var brain=sandbox.brain
		var fear:float=float(sandbox.brains[fighter_id].get("fear",0.0))
		var hp:float=float(agents[fighter_id].health)
		var f:PackedFloat32Array=runtime.part_frames(fighter_id)
		brain._melee_contact(fighter_id,10,brain._p(f,10),Vector3(15,0,0),3.0,5.0,hero_id,0.5)
		check(float(agents[fighter_id].health)<hp,"fighter damage retained")
		check(not recovery.shot_locked(fighter_id),"light punch no native shot lock")
		check(float(sandbox.brains[fighter_id].get("fear",0.0))<=fear+0.001,"no fear increase for routine punch")
		check(brain.cortex.mind(fighter_id).reaction=="fight","fighter response stays combat oriented")
		brain.cortex.reply(fighter_id,"hello")
		var line:String=brain.cortex.mind(fighter_id).last
		check(line in ["Ready to spar?","How's your guard?","Looking for a challenge?"],"fighter direct chat")
		sandbox.ai_enabled=false
	if ticks==1140:
		check(finished.has(hero_id),"player completed full get-up clip")
		check(finished.has(npc_id),"NPC completed full get-up clip")
		check(player_motion.player_port.active and player_motion.player_port.samples>start_samples+30,"ALS resumed after clip")
		check(runtime.is_balancing(npc_id) and not runtime.is_fallen(npc_id),"NPC native balance restored")
		print("RESULT ",failures," failures")
		get_tree().quit(1 if failures else 0)
