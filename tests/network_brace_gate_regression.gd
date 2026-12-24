extends "res://scripts/studio.gd"
var ticks:=0
var test_id:=-1
var obstacle:RigidBody3D
var observed:=false
var native_seen:=false
var emitted:=false
var released:=false
var failures:=0
var origin:=Vector3.ZERO
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin_test")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin_test()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	test_id=sandbox.spawn("Homer",Vector3.ZERO,"Average",0)
	origin=runtime.center(test_id)
	var weights:=PackedFloat32Array();weights.resize(45);weights.fill(1.0)
	for state in range(5):weights[state*9+3]=0.0;weights[state*9+4]=0.0
	check(runtime.network_layers(test_id,weights)==0,"disable both brace lanes in all states")
	presentation_settings.values["network_weak_brace"]=true
	auto_hazard=true;sdk_native_hazards=true;hazard_brace=true;extra_flags|=128
	awareness_options["awareness"]=true;awareness_options["native_network"]=true
	running=true;single_step=false;auto_recovery=false
	if is_instance_valid(frontend):frontend.root.hide()
func _physics_process(dt:float)->void:
	if test_id>=0:
		ticks+=1
		if ticks==90:
			origin=runtime.center(test_id)
			_spawn_prop("Crate",origin+Vector3(0,0,2.6))
			obstacle=props.back();obstacle.freeze=true
			obstacle.set_meta("map_motion",{"mode":1});obstacle.set_meta("map_velocity",Vector3(0,0,-3.0))
			obstacle.position=origin+Vector3(0,0.25,2.6)
		if ticks>90 and ticks<115:
			obstacle.position=origin+Vector3(0,0.25,2.6-float(ticks-90)*0.05)
		if ticks==115:
			obstacle.set_meta("map_velocity",Vector3.ZERO)
			props.erase(obstacle);obstacle.queue_free()
	super._physics_process(dt)
	if test_id<0:return
	if ticks>=90 and ticks<115:
		observed=observed or awareness_controller.weak_brace_allowed(test_id)
		var s:PackedFloat32Array=runtime.native_hazard_status(test_id)
		if s.size()==8:
			native_seen=native_seen or s[5]>=3.9 or s[6]>=3.9
			if not emitted and (s[5]>=3.9 or s[6]>=3.9):
				emitted=true
				var n:PackedFloat32Array=runtime.network_status(test_id)
				print("NATIVE TRIGGER state=",["Idle","Disturbed","Airborne","Fallen","Get-up"][clampi(int(n[0]),0,4)]," lanes left/right brace=",runtime.network_lane_weight(test_id,3),"/",runtime.network_lane_weight(test_id,4)," actual hazard actuation=",s)
	if ticks==145:
		released=not awareness_controller.weak_brace_allowed(test_id)
		var s:PackedFloat32Array=runtime.native_hazard_status(test_id)
		print("WEAK RELEASE STATUS ",s)
		check(observed,"closing hazard was still detected")
		check(not native_seen,"disabled lanes suppress native weak brace")
		check(released,"weak brace permission expires")
		check(s.size()==8 and s[5]<3.9 and s[6]<3.9,"native weak brace released")
	if ticks==210:
		var f:PackedFloat32Array=runtime.part_frames(test_id)
		check(runtime.is_balancing(test_id) and not runtime.is_fallen(test_id),"native balance after removed hazard")
		check((recovery._p(f,12)-recovery._p(f,0)).normalized().z>0.85,"upright after threat expiry")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
