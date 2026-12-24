extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	check(runtime.core_version()==903,"native core 0.9.3")
	for species in range(-1,7):
		_sdk_spawn_animal(species,2,Vector3(5,0,0))
		check(sdk_animals.size()==1,"upstream fixture spawn %d"%species)
		if sdk_animals.size()==1:
			var a:int=sdk_animals.keys()[0]
			var f:PackedFloat32Array=runtime.animal_frames(a)
			check(f.size()>140 and f.size()==sdk_animals[a].nodes.size()*7,"native geometry and visual frames %d"%species)
			check(runtime.animal_move(a,Vector3(1,0,0))==0,"movement accepted %d"%species)
			for j in range(60):runtime.step()
			_sdk_update_animals()
			f=runtime.animal_frames(a)
			var good:=true
			for v in f:
				if not is_finite(v):good=false
			check(good and not f.is_empty(),"finite simulation %d"%species)
			check(runtime.animal_move(a,Vector3.ZERO)==0,"stop accepted %d"%species)
			print("TASK ",runtime.animal_upstream_task(a,"stand"))
		_sdk_clear_animals()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected
	var row:=PackedFloat32Array([-1,0,0,0,1,0,0,0,0,0,0,1,0,0,0,0,0,0,1,0,0,0,1,10,2,20,1])
	var out:PackedFloat32Array=runtime.appendage_drives(id,row)
	check(out.size()==5 and absf(out[0])+absf(out[1])+absf(out[2])<0.00001,"appendage zero torque at rest")
	row[8]=sin(0.25);row[11]=cos(0.25)
	out=runtime.appendage_drives(id,row)
	check(out.size()==5 and out[0]<0.0,"appendage responds to angular displacement")
	row[26]=0.0;out=runtime.appendage_drives(id,row)
	check(out.size()==5 and absf(out[0])<0.00001,"appendage release zero torque")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
