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
	var g=direct_sandbox
	var p=g.player
	g.equip("Toolgun");await frames(3)
	check(g.viewmodel.screen.visible and g.viewmodel.screen.text!="","tool display")
	g.equip("Physgun");await frames(4)
	check(g.viewmodel.jaws.size()==3,"physgun jaw assembly")
	g.jump_held=true;await frames(3);g.jump_held=false
	check(p.state=="jump","armed ALS takeoff")
	await frames(26)
	check(p.state=="jump" and p.velocity.y<0,"ALS descending jump")
	await frames(10)
	check(p.state=="land","ALS landing")
	await frames(24)
	check(p.grounded and p.state=="idle","idle after landing")
	catalog.choose_team(1)
	var a:int=sandbox.spawn("Fighter",p.global_position+Vector3(0,0,-.92),"Average",1)
	agents[a].revamp_dummy=true
	var fighters=sandbox.brain.Fighters
	check(not fighters.hostile_player(self,a),"same team protection")
	catalog.choose_team(2)
	check(fighters.hostile_player(self,a),"enemy team")
	var attacked:=false
	for i in 240:
		await frames(1)
		attacked=attacked or sandbox.brain.actions.get(a,{}).get("target",0)==-99
		if g.health<200:break
	check(attacked,"opponent selects direct player")
	check(g.health<200,"player takes contact damage")
	catalog.choose_team(1)
	var hp:float=g.health
	await frames(40)
	check(g.health==hp,"changing teams protects player")
	print("RESULT ",failures," failures");get_tree().quit(int(failures>0))
