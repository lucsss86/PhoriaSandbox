extends "res://scripts/studio.gd"
var ticks:=0
var contact_target:=-1
var hit_seen:=false
var target_hp:=200.0
var player_id:=-1
var failures:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	player_id=sandbox.hero;running=true;single_step=false
	_select_wheel_weapon("Knife")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if player_id<0:return
	ticks+=1
	if ticks==60:
		var f:PackedFloat32Array=runtime.part_frames(player_id)
		var dir:Vector3=offboard_sandbox.punch_view();dir.y=0;dir=dir.normalized()
		var shoulder:Vector3=sandbox.brain._p(f,18)
		var at:Vector3=shoulder+dir*0.75;at.y=0.0
		contact_target=sandbox.spawn("Homer",at);selected=player_id
		print("CONTACT setup shoulder ",shoulder," contact_target ",at," dir ",dir)
	if ticks in [80,115,150]:sandbox.player_attack(false)
	if ticks>80 and ticks<190 and not offboard_sandbox.melee_action.is_empty():
		if bool(offboard_sandbox.melee_action.hit):hit_seen=true
	if ticks==190:
		print("CONTACT health ",agents[contact_target].health," hit ",hit_seen)
		check(hit_seen and agents[contact_target].health<target_hp,"actual moving knife contacted native Homer")
		_select_wheel_weapon("Fists")
		# Idle attack should leave lower-body yaw unchanged even when the camera is turned.
		var before:float=offboard_sandbox.core.yaw;yaw+=1.3
		sandbox.player_attack(false);set_meta("yaw_before",before)
	if ticks==198:
		check(absf(wrapf(offboard_sandbox.core.yaw-float(get_meta("yaw_before")),-PI,PI))<0.15,"idle punch does not spin pelvis")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
