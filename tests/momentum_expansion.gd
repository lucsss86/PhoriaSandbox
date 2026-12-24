extends "res://scripts/studio.gd"
var tick_n:=0
var case_n:=0
var failures:=0
var v_before:=0.0
var dive_origin:=Vector3.ZERO
var native_ticks:=0
var cases:=[ [0,false],[0,true],[1,false],[1,true],[2,false],[2,true] ]
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	reset_case()
func reset_case()->void:
	_set_session(0);_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	running=true;single_step=false;tick_n=0;native_ticks=0
	sandbox.sprint=bool(cases[case_n][1]);stick=Vector2(0,1 if sandbox.sprint else 0.35)
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if sandbox==null or sandbox.hero<0:return
	tick_n+=1
	var off=offboard_sandbox
	if tick_n==110:
		v_before=off.core.velocity.length()
		if not off.owns(sandbox.hero):failures+=1;print("FAIL actor not animated")
		off.physical_requested=int(cases[case_n][0])
	if tick_n>=111 and int(cases[case_n][0])==1:
		if runtime.native_jumping(sandbox.hero):
			native_ticks+=1
			if off.physical_actor!=sandbox.hero:failures+=1;print("FAIL dive lost native ownership")
	if tick_n==111:
		dive_origin=recovery._p(runtime.part_frames(sandbox.hero),0)
		var after:float=runtime.velocity(sandbox.hero).length()
		var ok:bool=off.physical_actor==sandbox.hero and v_before>0.5 and after<v_before+3.0 and after>v_before*0.45
		print("MOMENTUM ",cases[case_n]," before=",v_before," after=",after," pass=",ok)
		if not ok:failures+=1
		if cases[case_n][0]==1:
			print("NATIVE DIVE return ",off.last_native_dive_result)
			if off.last_native_dive_result<=0:failures+=1
	if tick_n==182:
		if int(cases[case_n][0])==1:
			var travel:float=recovery._p(runtime.part_frames(sandbox.hero),0).distance_to(dive_origin)
			print("DIVE FLIGHT native_ticks=",native_ticks," travel=",travel)
			if native_ticks<4 or travel<0.15:failures+=1
		case_n+=1
		if case_n==cases.size():print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0);return
		call_deferred("reset_case")
