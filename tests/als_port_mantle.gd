extends "res://scripts/studio.gd"
var hero:=-1
var ticks:=0
var entered:=false
var high:bool=false
var completed:=false
var peak:=0.0
var failures:=0
var source_frames:=0
var top_height:=0.8
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;printerr("PORT_MANTLE_FAIL ",label)
func begin()->void:
	_set_stage("Empty");_set_session(0);running=false
	for old in agents.keys():selected=old;_remove_homer()
	if is_instance_valid(frontend):frontend.root.hide()
	high="--high" in OS.get_cmdline_user_args();top_height=1.65 if high else .8
	_box_static(Vector3(0,top_height*.5,-1.3),Vector3(2,top_height,1.6),_material(Color(.5,.6,.7)),true);_sync_static_mesh()
	_set_session(5);hero=sandbox.hero;sandbox.ai_enabled=false;auto_recovery=false;yaw=0;pitch=0;running=true
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero<0:return
	ticks+=1
	var off=offboard_sandbox;var p=off.player_port
	if ticks>=45 and ticks<80:off.request_climb();stick=Vector2(0,1)
	elif ticks>=80:stick=Vector2.ZERO
	if is_instance_valid(p.driver):
		if p.driver.traversal.action==ALSTraversal.Action.MANTLE:
			entered=true;source_frames+=1
			if source_frames==1:print("MANTLE_ENTRY band=",p.driver.traversal.band," height=",p.driver.traversal.mantle_height)
		if entered and p.driver.is_on_floor() and p.driver.global_position.y>top_height-.1:completed=true
		peak=maxf(peak,p.driver.locomotion.model.global_position.y)
	if ticks==360:
		check(entered,"actual ALSTraversal entered")
		check(completed,"actual ALS mantle completed onto top")
		check(p.failures==0,"native targets accepted")
		check(off.legacy_movement_steps==0,"old adapter was not sampled")
		print("ALS_PORT_MANTLE_RESULT ",JSON.stringify({"high":high,"failures":failures,"entered":entered,"completed":completed,"frames":source_frames,"peak":peak,"feet":str(off.feet),"modes":p.modes.keys()}))
		get_tree().quit(1 if failures else 0)
