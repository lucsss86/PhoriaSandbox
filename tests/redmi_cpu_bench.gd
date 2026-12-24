extends "res://scripts/studio.gd"
var tick_count:=0
var phase:=0
var samples:Array[float]=[]
var ready_bench:=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin_bench")
func begin_bench()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3(0,0,0));running=true;single_step=false
	var id:int=selected
	var f:PackedFloat32Array=runtime.part_frames(id)
	var start:=Time.get_ticks_usec()
	for i in range(10000):
		var packet:PackedFloat32Array=runtime.part_frames(id)
		if packet!=f:push_error("packet mismatch");get_tree().quit(1);return
	print("PACKET_US ",float(Time.get_ticks_usec()-start)/10000.0)
	ready_bench=true
func _physics_process(dt:float)->void:
	var start:=Time.get_ticks_usec()
	super._physics_process(dt)
	if not ready_bench:return
	var elapsed:=float(Time.get_ticks_usec()-start)/1000.0
	tick_count+=1
	if tick_count>30:samples.append(elapsed)
	if tick_count==180:
		samples.sort();print("CPU phase=",phase," p50=",samples[int(samples.size()/2.0)]," p95=",samples[int(samples.size()*0.95)])
		if phase==1:get_tree().quit();return
		phase=1;tick_count=0;samples.clear()
		for i in range(3):_spawn_homer(Vector3(2+i*2,0,0))
