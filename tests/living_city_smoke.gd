extends "res://scripts/studio.gd"
var failures:=0
var elapsed:=0.0
var ready_test:=false
var test_id:=-1
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Living City XXL")
	check(city!=null and floor_extent==400.0,"city map 400m extent")
	check(native_static_mesh,"city native mesh installed")
	check(static_boxes.size()>64,"city collision mesh exceeds old box count")
	check(city.benches.size()==8,"bench locations")
	for id in agents.keys():selected=id;_remove_homer()
	sandbox.ai_enabled=false
	for i in range(24):
		var id:int=sandbox.spawn("Smart Civilian",Vector3(-16.0+float(i%8)*4,0,8+float(i/8)*4))
		if i==0:test_id=id
	check(agents.size()==24,"24 simultaneous native Homers")
	var far_id:int=sandbox.spawn("Smart Civilian",Vector3(0,0,150))
	selected=test_id;lod_next=0.0;_update_actor_lod()
	check(actor_lod.get(far_id,0)==2 and not agents[far_id].root.visible,"far actor render LOD")
	check(injuries.weapon_damage(20,100)>injuries.weapon_damage(20,40),"stronger native weapon increases local injury")
	ready_test=true
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if not ready_test:return
	elapsed+=dt
	if elapsed>1.0:
		check(running and runtime.part_frames(test_id).size()==147,"native simulation remains valid above 8")
		check(runtime.center(test_id).is_finite(),"valid native actor position")
		print("CITY ACTORS ",agents.size()," STATIC ",static_boxes.size()," PHYSICS MS ",live_ms)
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
