extends "res://scripts/studio.gd"
var failures:int=0
func _ready()->void:
	super._ready()
	call_deferred("run_test")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func run_test()->void:
	frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	_set_stage("Empty")
	_set_session(0)
	running=false
	sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	var fighter:int=sandbox.spawn("Fighter",Vector3(-5,0,0),"Average",2)
	var normal:int=sandbox.spawn("Homer",Vector3(5,0,0),"Average",0)
	var sheriff:int=sandbox.spawn("Sheriff",Vector3(10,0,0),"Average",3)
	var brain=sandbox.brain
	check(fighter>=0 and normal>=0 and sheriff>=0,"actors spawned")
	if failures>0:get_tree().quit(1);return
	check(brain._fighter_punch_resistant(fighter,"Punch"),"Fighter punch reaction policy enabled")
	check(not brain._fighter_punch_resistant(normal,"Punch"),"ordinary NPC excluded")
	check(not brain._fighter_punch_resistant(sheriff,"Punch"),"Sheriff excluded")
	check(not brain._fighter_punch_resistant(fighter,"kick"),"kick excluded")
	check(not brain._fighter_punch_resistant(fighter,"Weapon blunt"),"weapon excluded")
	check(not brain._fighter_punch_resistant(fighter,"Arrow"),"arrow excluded")
	var old_hero:int=sandbox.hero
	sandbox.hero=fighter
	check(not brain._fighter_punch_resistant(fighter,"Punch"),"player excluded")
	sandbox.hero=old_hero
	var motion:Array=[]
	for id in [fighter,normal]:runtime.task(id,"relax")
	for i in range(4):runtime.step()
	var before_motions:Dictionary={}
	for id in [fighter,normal]:
		var f:PackedFloat32Array=runtime.part_frames(id)
		before_motions[id]=runtime.part_motion(id)
		var hp:float=agents[id].health
		brain._melee_contact(id,10,brain._p(f,10),Vector3(30,0,0),4.0,5.0,-1,0.5,"Punch")
		check(float(agents[id].health)==hp-5.0,"full punch damage "+str(id))
		check(not recovery.shot_locked(id),"routine punch no shot lock "+str(id))
	for i in range(4):print("STEP ",runtime.step())
	for id in [fighter,normal]:
		var before:PackedFloat32Array=before_motions[id]
		var after:PackedFloat32Array=runtime.part_motion(id)
		if before.size()==126 and after.size()==126:
			motion.append(Vector3(after[60]-before[60],after[61]-before[61],after[62]-before[62]).length())
	print("CONTACT_DELTA ",motion)
	check(motion.size()==2 and motion[0]>0.001 and absf(motion[0]-motion[1])<0.20,"identical full impulse for Fighter and Homer")
	print("RESULT ",failures," failures")
	get_tree().quit(1 if failures else 0)
