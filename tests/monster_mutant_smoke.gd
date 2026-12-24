extends "res://scripts/studio.gd"
var ticks:=0
var m:=-1
var victim:=-1
var start:=Vector3.ZERO
var moved:=0.0
var attacking:=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	m=monsters.spawn("Mutated Homer",Vector3(0,0,0));victim=sandbox.spawn("Homer",Vector3(0,0,-3))
	start=runtime.center(m);running=true;sandbox.ai_enabled=true
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if m<0:return
	ticks+=1
	moved=maxf(moved,runtime.center(m).distance_to(start))
	if sandbox.brain.actions.has(m) and sandbox.brain.actions[m].kind=="Punch":attacking=true
	if ticks==500:
		print("MUTANT movement ",moved," attack ",attacking," victim hp ",agents[victim].health," state ",sandbox.brains[m].state)
		get_tree().quit(0 if moved>.5 and attacking and agents[victim].health<200.0 else 1)
