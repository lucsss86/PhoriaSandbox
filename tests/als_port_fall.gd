extends "res://scripts/studio.gd"
var ticks:=0
var hero:=-1
var native_seen:=false
var samples_at_handoff:=-1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);running=false
	if is_instance_valid(frontend):frontend.root.hide()
	for old in agents.keys():selected=old;_remove_homer()
	_box_static(Vector3(0,3,0),Vector3(4,6,4),_material(Color(.5,.6,.7)),true);_sync_static_mesh()
	_set_session(5);hero=sandbox.hero;sandbox.ai_enabled=false;auto_recovery=false;yaw=0;pitch=0
	var r:Array=agents[hero].rig;var f:=PackedFloat32Array()
	for part in r:
		var p:Vector3=offboard_sandbox.pose_bank._vec(part.frame.pos)+Vector3.BACK*6.02
		var q:Quaternion=offboard_sandbox.pose_bank._q(part.frame.rot)
		recovery._put(f,p,q)
	runtime.task(hero,"stop");runtime.animated(hero,1);recovery._apply(hero,f,PackedFloat32Array(),1.0/60.0)
	var off=offboard_sandbox;off.actor=hero;off.owned=true;off.feet=Vector3(0,6.02,0);off.core.yaw=PI;off.previous_pose=f
	recovery.states[hero]={"kind":"offboard","prev":f}
	running=true
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero<0:return
	ticks+=1
	var port=offboard_sandbox.player_port
	if ticks==45:stick=Vector2(0,1)
	if port.native_handoffs>0 and not native_seen:
		native_seen=true;samples_at_handoff=port.samples;stick=Vector2.ZERO
		assert(not port.active)
		assert(port.driver._collider.disabled and port.driver.collision_mask==0)
		print("PORT_FALL_NATIVE speed=",port.driver.landing_speed," health=",agents[hero].health)
	if ticks==360:
		assert(native_seen,"hard landing did not return to native physics")
		assert(float(agents[hero].health)<200.0,"fall damage was lost")
		assert(offboard_sandbox.legacy_movement_steps==0)
		print("ALS_PORT_FALL_RESULT handoffs=",port.native_handoffs," health=",agents[hero].health," native_physical=",offboard_sandbox.physical_actor)
		get_tree().quit()
