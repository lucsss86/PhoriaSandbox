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
	var a:int=sandbox.spawn("Fighter",origin+Vector3(-3,0,0),"Average",1)
	var b:int=sandbox.spawn("Fighter",origin+Vector3(-3,0,-1.45),"Average",2)
	for actor in [a,b]:
		agents[actor].revamp_dummy=true
		sandbox.brains[actor].grappler=false
	var brain=sandbox.brain
	var boxing=brain.Fighters.Boxing
	var tf:PackedFloat32Array=runtime.part_frames(b)
	var f:PackedFloat32Array=runtime.part_frames(a)
	var front:Vector3=boxing.forward(brain,tf)
	var neck:Vector3=brain._p(tf,11)
	var center:Vector3=brain._p(tf,10)
	for part in [10,16,20]:
		var pos:Vector3=center-front*.36 if part==10 else neck+front*.10
		recovery._write(f,part,Vector3(pos.x,-pos.z,pos.y),recovery._q(f,part))
	var hold:Dictionary={"kind":"Grapple hold","rear_hold":true,"target":b,"started":false,"contact":0.0,"gap":0.0,"beat":-1,"touch":false,"strength":1.0,"escape":false}
	brain.actions[a]=hold;brain.restrained[b]=a
	boxing.tick(brain,a,hold,f,tf,.016)
	check(hold.contact>0,"two hand contact advances clock")
	var away:Vector3=neck+Vector3.UP
	recovery._write(f,16,Vector3(away.x,-away.z,away.y),recovery._q(f,16))
	boxing.tick(brain,a,hold,f,tf,.30)
	check(not brain.restrained.has(b) and not brain.actions.has(a),"broken grip releases both actors")
	var near:Vector3=neck+front*.10
	recovery._write(f,16,Vector3(near.x,-near.z,near.y),recovery._q(f,16))
	hold.merge({"contact":3.59,"escape":true,"gap":0.0},true)
	brain.actions[a]=hold;brain.restrained[b]=a
	boxing.tick(brain,a,hold,f,tf,.02)
	check(not brain.restrained.has(b) and sandbox._alive(b),"escape branch releases defender alive")
	var strikes:=0
	for i in 300:
		await frames(1)
		for actor in [a,b]:
			var action:Dictionary=sandbox.brain.actions.get(actor,{})
			if action.get("source_clip","") in ["Lead Jab","Hook","Jab Cross"] and action.t<.017:strikes+=1
	check(strikes>0,"normal dummies throw authored strikes")
	check(not sandbox.brains[a].has("fighter_reach_attack"),"no competing reach punch")
	agents[a].animated_npc=true
	check(not sandbox.brain.Fighters.Boxing.eligible(sandbox.brain,a),"animated category excluded")
	agents[a].animated_npc=false
	var c:int=sandbox.spawn("Fighter",origin+Vector3(4,0,0),"Average",1)
	var d:int=sandbox.spawn("Fighter",origin+Vector3(4,0,-1),"Average",2)
	agents[c].revamp_dummy=true;agents[d].revamp_dummy=true
	hold.merge({"target":d,"contact":6.96,"escape":false,"strength":1.0,"gap":0.0},true)
	brain.actions[c]=hold;brain.restrained[d]=c
	boxing.tick(brain,c,hold,f,tf,.02)
	check(sandbox._alive(d),"no early finish")
	boxing.tick(brain,c,hold,f,tf,.03)
	check(not sandbox._alive(d) and not brain.restrained.has(d),"seven second finish releases defender")
	print("RESULT ",failures," failures");get_tree().quit(int(failures>0))
