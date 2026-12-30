extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();call_deferred("verify")
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await frames(5)
	frontend_active=false;frontend_input_blocked=false;frontend.root.hide()
	_set_stage("Empty");_set_session(6);frontend.previous_running=true;frontend._enter_game();running=true
	await frames(25)
	var origin:Vector3=direct_sandbox.player.global_position
	var id:int=sandbox.spawn("Homer",origin+Vector3(2,0,0),"Average",0)
	agents[id]["animated_npc"]=true;agents[id]["animated_ai"]=false;agents[id]["revamp_dummy"]=true
	await frames(240)
	print("NPC ",id," ",runtime.is_balancing(id)," support ",recovery.feet_supported(id)," stable ",recovery.npc_stable.get(id,-1)," state ",recovery.states.get(id,{}).get("kind",""))
	check(recovery.states.get(id,{}).get("kind","")=="npc_direct","NPC acquires authored idle")
	var motor=recovery.states.get(id,{}).get("controller")
	check(is_instance_valid(motor) and motor.relaxed_idle and motor.fred.idx.has("als/idle"),"ALS unarmed controller")
	sandbox.brain.gesture(id,"Wave",-1,true)
	await frames(30)
	check(recovery.states.get(id,{}).get("arms","")=="Wave","wave retains direct pose")
	recovery.npc_release(id)
	check(not recovery.active(id),"handoff releases native actor")
	var center:Vector3=runtime.center(id)
	runtime.impulse(id,0,center,Vector3(0,80,0))
	await frames(30)
	check(not recovery.active(id),"airborne returns to physics")
	await frames(300)
	print("NPC recovered ",runtime.is_balancing(id)," support ",recovery.feet_supported(id)," stable ",recovery.npc_stable.get(id,-1)," state ",recovery.states.get(id,{}).get("kind",""))
	check(recovery.states.get(id,{}).get("kind","")=="npc_direct","NPC reacquires animation")
	var a:int=sandbox.spawn("Fighter",origin+Vector3(-3,0,0),"Average",1)
	var b:int=sandbox.spawn("Fighter",origin+Vector3(-3,0,-2.7),"Average",2)
	for actor in [a,b]:
		agents[actor]["animated_npc"]=true;agents[actor]["animated_ai"]=true;agents[actor]["revamp_dummy"]=true
	var acted:=false
	var direct_strike:=false
	var pursued:=false
	for i in 420:
		await frames(1)
		pursued=pursued or int(sandbox.brains[a].get("target",-1))==b or int(sandbox.brains[b].get("target",-1))==a
		acted=acted or sandbox.brain.actions.has(a) or sandbox.brain.actions.has(b)
		for actor in [a,b]:
			if sandbox.brain.direct_actor(actor) and sandbox.brain.actions.has(actor):direct_strike=true
	print("TEAM ",sandbox.brains[a].get("state","")," ",sandbox.brains[b].get("state","")," dist ",runtime.center(a).distance_to(runtime.center(b)))
	check(pursued,"animated team AI selects opposing team")
	check(acted,"animated fighters perform existing combat actions")
	check(direct_strike,"controller owns combat")
	print("RESULT ",failures," failures");get_tree().quit(int(failures>0))
