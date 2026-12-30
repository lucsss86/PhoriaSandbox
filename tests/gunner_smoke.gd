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
	var id:int=sandbox.spawn("Sheriff",origin+Vector3(3,0,0),"Average",1)
	var other:int=sandbox.spawn("Homer",origin+Vector3(3,0,-5),"Average",2)
	agents[id].animated_npc=true;agents[id].animated_ai=false;agents[id].revamp_dummy=true
	await frames(210)
	check(sandbox.brain.direct_actor(id),"gunner owns motor")
	check(sandbox.brain._gun(id,other),"aim starts")
	var fired:=false
	for i in 90:
		await frames(1)
		if sandbox.brain.direct_actor(id) and sandbox.brain.actions.get(id,{}).get("shots",0)>0:fired=true
	check(fired,"gun fired in direct pose")
	print("RESULT ",failures)
	get_tree().quit(int(failures>0))
