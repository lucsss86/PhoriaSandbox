extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	var ids:Array[int]=[]
	for model in ["Endorphin","ALS"]:
		select_character_model(model);_spawn_homer(Vector3(ids.size()*4,0,0),"Homer")
		if agents.has(selected) and agents[selected].character_model==model:ids.append(selected)
	check(ids.size()==2,"both native model skins spawned")
	if ids.size()!=2:get_tree().quit(1);return
	_set_session(3)
	var a=animator;a.length=4.0;a.timeline.max_value=4.0
	var keys:Array[String]=[]
	for id in ids:
		for k in a.bindings:
			if a.bindings[k].type=="actor" and a.bindings[k].id==id:
				keys.append(k);a.target_key=k;a.seek(0);a.physics_duration.max_value=4.0;a.physics_duration.value=4.0;a._insert("physics","full euphoria");break
	a.seek(0);a.toggle_play()
	var endo_owned:=0;var als_owned:=0
	for i in range(150):
		a.tick(1.0/60.0)
		if agents[ids[0]].player_idle_state.owned:endo_owned+=1
		if agents[ids[1]].als_skin.idle_owned:als_owned+=1
	print("Idle accepted ticks: Endorphin ",endo_owned," ALS ",als_owned)
	check(endo_owned>0,"Endorphin tuned idle used during Full Euphoria")
	check(als_owned>0,"ALS authored idle used during Full Euphoria")
	for id in ids:check(rig_idle_driver.finite_packet(runtime.part_frames(id)),"native simulation finite "+agents[id].character_model)
	a.stop();a.seek(0)
	check(not agents[ids[0]].player_idle_state.owned and not agents[ids[1]].als_skin.idle_owned,"scrub releases both idle owners")
	a.dirty=false;a.save_pending=false;print("RESULT ",failures," failures");get_tree().quit(failures)
