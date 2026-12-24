extends "res://scripts/studio.gd"
var t:float=0.0
var hero_id:int=-1
var start:Vector3
var test_phase:int=0
var failed:int=0
var turret_id:int=0
var walker_id:int=0
var victim:int=-1
var robot:RigidBody3D
var max_alt:float=0.0
var initial_side:Vector3
var gun_requested:bool=false
var gun_attempted:bool=false
var gun_fire_before:float=0.0
var lock_id:int=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failed+=1
func begin()->void:
	_set_stage("Room");_set_session(5);hero_id=sandbox.hero
	selected=hero_id;yaw=0.0;pitch=-0.22
	test_phase=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero_id<0:return
	t+=dt
	if test_phase==1 and t>0.25:
		check(not offboard_sandbox.has_method("toggle_flight"),"player flight removed")
		check(offboard_sandbox.has_method("request_physical"),"native ragdoll retained")
		_set_session(0);_set_stage("Room")
		for id in agents.keys():selected=id;_remove_homer()
		_spawn_prop("Turret mount",Vector3(0,0,0));robot=props.back();robot.freeze=true
		mechanisms.strength=45;mechanisms.secondary=15
		turret_id=mechanisms._create("Turret",robot,null,robot.global_position,robot.global_position)
		mechanisms.modules[turret_id].on=true;mechanisms.modules[turret_id].interval=0.35
		mechanisms.strength=0;lock_id=mechanisms._create("Constant",null,null,Vector3.ZERO,Vector3.ZERO)
		mechanisms.modules[turret_id].b=lock_id
		victim=sandbox.spawn("Homer",Vector3(0,0,-4.0));selected=victim
		test_phase=5;t=0
	elif test_phase==5 and t>0.8:
		check(int(mechanisms.modules[turret_id].get("shots",0))==0,"wire B holds fire")
		mechanisms.modules[lock_id].value=1.0;test_phase=2;t=0
	elif test_phase==2 and t>2.5:
		var m:Dictionary=mechanisms.modules[turret_id]
		print("TURRET shots ",m.get("shots",0)," hits ",m.get("hits",0)," target hp ",agents[victim].health)
		check(int(m.get("shots",0))>0,"fixed turret fired")
		check(int(m.get("hits",0))>0,"native hit")
		check(agents[victim].health<200.0,"native damage")
		mechanisms.modules[turret_id].on=false
		selected=victim;_remove_homer()
		victim=sandbox.spawn("Homer",Vector3(3,0,-4.0));selected=victim
		mechanisms.strength=45;mechanisms.secondary=15
		_spawn_prop("Robot chassis",Vector3(3,0,0));var walker:RigidBody3D=props.back()
		walker_id=mechanisms._create("Walking turret",walker,null,walker.global_position,walker.global_position)
		mechanisms.modules[walker_id].on=true;mechanisms.modules[walker_id].interval=0.35
		check(mechanisms.modules[walker_id].walk_joints.size()==4,"walker joints")
		test_phase=3;t=0
	elif test_phase==3 and t>3.0:
		var m:Dictionary=mechanisms.modules[walker_id]
		print("WALKER shots ",m.get("shots",0)," hits ",m.get("hits",0))
		check(int(m.get("shots",0))>0,"walking turret fired")
		check(int(m.get("hits",0))>0,"walking turret native hit")
		print("RESULT ",failed," failures");get_tree().quit(1 if failed else 0)
