extends "res://scripts/studio.gd"
var samples:Array=[]
var ticks:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Construct Complex XL");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	for entry in [["bunker roof",Vector3(-37,5.2,-12),4.7],["pond floor",Vector3(37,2.1,26),0.0],["upper building roof",Vector3(35,13.4,-22),12.9],["slope",Vector3(-20,3.6,-13),1.8]]:
		var id:int=sandbox.spawn("Homer",entry[1]);runtime.task(id,"relax");samples.append([id,entry[0],entry[2]])
	running=true;single_step=false
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if samples.is_empty():return
	ticks+=1
	if ticks<180:return
	var failures:=0
	for entry in samples:
		var center:Vector3=runtime.center(entry[0]);var ok:bool=center.y>=entry[2]-0.3 and center.y<entry[2]+2.5
		print("CHECK native ",entry[1]," center ",center," ",ok)
		if not ok:failures+=1
	print("NATIVE CONTACT FAILURES ",failures);get_tree().quit(1 if failures else 0)
