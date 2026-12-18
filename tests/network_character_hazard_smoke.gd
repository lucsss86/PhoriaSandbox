extends "res://scripts/studio.gd"
var ticks:=0
var actor:=-1
var other:=-1
var seen:=false
var braced:=false
var failures:=0
var bypassed:=false
var faded:=false
var stopped:=false
func _ready()->void:
	super._ready()
	frontend_active=false
	call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	actor=sandbox.spawn("Homer",Vector3.ZERO,"Average",0)
	other=sandbox.spawn("Homer",Vector3(0,0,3),"Average",0)
	presentation_settings.values["network_weak_brace"]=true
	auto_hazard=true;sdk_native_hazards=true;hazard_brace=true;extra_flags|=128
	awareness_options["awareness"]=true;awareness_options["native_network"]=true
	running=true;single_step=false;auto_recovery=false
	if is_instance_valid(frontend):frontend.root.hide()
func _physics_process(dt:float)->void:
	if actor>=0:
		ticks+=1
		if ticks==100:
			var delta:Vector3=(runtime.center(actor)-runtime.center(other)).normalized()
			var f:PackedFloat32Array=runtime.part_frames(other)
			for part in [0,7,8,9,10,11,12]:
				var at:Vector3=awareness_controller._p(f,part)
				runtime.impulse(other,part,at,delta*30.0)
		if ticks==140:
			selected=other
			_remove_homer()
			stopped=true
	super._physics_process(dt)
	if actor<0:return
	if ticks>=100 and ticks<140:
		var packet:Dictionary=awareness_controller.character_packet(actor)
		seen=seen or not packet.is_empty()
		var status:PackedFloat32Array=runtime.native_hazard_status(actor)
		braced=braced or (status.size()==8 and status[5]>=3.9)
		if ticks%10==0:print("CHAR SAMPLE ",ticks," delta ",runtime.center(actor).distance_to(runtime.center(other))," packet ",not packet.is_empty()," native ",status)
	if ticks==130:
		sandbox.brain.actions[other]={"target":actor,"kind":"Hug"}
		var f:PackedFloat32Array=runtime.part_frames(actor)
		var filtered:Dictionary=awareness_controller._threat(f,runtime.part_motion(actor),runtime.velocity(actor),awareness_controller.state(actor),actor,true)
		bypassed=filtered.is_empty()
		sandbox.brain.actions.erase(other)
	if stopped and ticks<190:
		var v:PackedFloat32Array=runtime.parameter_value(actor,"braceForImpact","bodyStiffness")
		if v.size()>0 and v[0]>3.0 and v[0]<11.9:faded=true
	if ticks==205:
		var status:PackedFloat32Array=runtime.native_hazard_status(actor)
		var released:bool=status.size()==8 and status[5]<3.9
		print("CHARACTER sensed ",seen," braced ",braced," pair bypass ",bypassed," faded ",faded," released ",released)
		get_tree().quit(0 if seen and braced and bypassed and faded and released else 1)
