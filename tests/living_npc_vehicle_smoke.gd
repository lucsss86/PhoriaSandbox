extends "res://scripts/studio.gd"
var phase:=0
var t:=0.0
var failures:=0
var cop:=-1
var cruiser:RigidBody3D
var origin:=Vector3.ZERO
var seat_seen:=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Empty");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_prop("Police cruiser",Vector3(0,0,0));cruiser=props.back()
	cop=sandbox.spawn("Smart Cop",Vector3(-1.8,0,0.45));sandbox.ai_enabled=false
	check(cruiser.has_meta("police_cruiser") and cruiser.wheels.size()==4,"police cruiser has real vehicle wheels")
	phase=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if phase==0:return
	t+=dt
	var l=sandbox.brain.living
	if phase==1 and t>1.0:
		origin=cruiser.global_position;sandbox.ai_enabled=true
		var goal:Vector3=origin+Vector3(0,0,14)
		l._report(cop,-1,-1,goal,1)
		check(l.vehicles.enter(cop,cruiser,goal),"officer enters original native actor into seat")
		phase=2;t=0
	elif phase==2:
		if l.vehicles.owns(cop) and cruiser.has_meta("npc_driver") and runtime.center(cop).distance_to(cruiser.global_position)<2.0:seat_seen=true
		if t>6.0:
			print("CRUISER ",origin," -> ",cruiser.global_position," seat ",seat_seen," owner ",l.vehicles.owns(cop))
			check(seat_seen,"native actor tracks seat")
			check(cruiser.global_position.distance_to(origin)>1.0,"physical cruiser moved")
			if l.vehicles.owns(cop):l.vehicles.leave(cop,true)
			check(not l.vehicles.owns(cop) and not cruiser.has_meta("npc_driver"),"seat releases driver")
			check(sandbox._alive(cop),"same NPC identity survives exit")
			print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
