extends "res://scripts/studio.gd"
var ticks:=0
var actor:=-1
var failed:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failed+=1
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	actor=sandbox.spawn("Homer",Vector3.ZERO,"Average",0)
	running=true;single_step=false;auto_recovery=false
	if is_instance_valid(frontend):frontend.root.hide()
	var row:Array=[{"name":"armsWindmillAdaptive","params":{"amplitude":1.7}}]
	check(runtime.network_program(actor,JSON.stringify([row,row,row,row,row]))==0,"actual message program accepted")
	check(runtime.network_program(actor,"[[{\"name\":\"madeUp\"}],[],[],[],[]]")<0,"reject unknown message")
func _physics_process(dt:float)->void:
	if actor>=0:
		ticks+=1
		if ticks==90:
			var p:Vector3=awareness_controller._p(runtime.part_frames(actor),12)
			check(runtime.grab(actor,12,p,p+Vector3.UP*3.0)>=0,"grab created")
		if ticks==145:runtime.release(actor,12)
	super._physics_process(dt)
	if actor<0:return
	if ticks==75:
		var v:PackedFloat32Array=runtime.parameter_value(actor,"armsWindmillAdaptive","amplitude")
		print("ACTUAL MESSAGE PARAM ",v)
		check(v.size()>0 and absf(v[0]-1.7)<0.01,"authored windmill dispatched by SDK")
	if ticks==120:
		var net:PackedFloat32Array=runtime.network_status(actor)
		print("GRABBED STATE ",net)
		check(net.size()==12 and net[10]>0.5,"grab only sets Yield")
		check(net.size()==12 and (int(net[0])==1 or int(net[0])==2 or int(net[0])==3 or int(net[0])==4),"grab retains physical state classification")
	if ticks==170:
		var net:PackedFloat32Array=runtime.network_status(actor)
		check(net.size()==12 and net[10]<0.5,"release clears yield")
		print("NETWORK PROGRAM/YIELD RESULT ",failed," failures")
		get_tree().quit(1 if failed else 0)
