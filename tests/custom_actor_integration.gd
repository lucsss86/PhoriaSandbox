extends "res://scripts/studio.gd"
var failures:int=0
func _ready()->void:
	super._ready();call_deferred("run_test")
func check(ok:bool,msg:String)->void:
	print("CHECK ",msg," ",ok)
	if not ok:failures+=1
func run_test()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false;auto_recovery=true
	for old_id in agents.keys():selected=old_id;_remove_homer()
	var paths:PackedStringArray=OS.get_cmdline_user_args()
	if paths.is_empty():
		var bytes:=FileAccess.get_file_as_bytes("res://assets/skins/fred.glb")
		var data:Dictionary=creator_mods.load_model(bytes,"character")
		var draft:Dictionary={"id":"mod_custom_test","version":1,"type":"character","name":"Test Fred","bones":creator_mods.default_bones(data.bounds,data.hints),"weight":77.0}
		if not creator_mods.save_mod(draft,bytes):get_tree().quit(1);return
		paths.append("user://custom_test.phoriamod");creator_mods.export_mod(draft.id,paths[0])
	for path in paths:
		var key:String=creator_mods.import_mod(path)
		check(not key.is_empty(),"import "+path.get_file())
		if key.is_empty():continue
		select_character_model(key)
		var id:int=sandbox.spawn("Homer",Vector3.ZERO,"Tall")
		check(id>=0 and agents[id].get("native_fitted",false),"non-Average preset uses native fitted actor")
		if id<0:continue
		var a:Dictionary=agents[id]
		check(a.has("custom_skeleton") and runtime.part_frames(id).size()==147 and runtime.rig_pose(id).size()==87,"real 21-body native rig with visual skin")
		check(a.rig[0].get("model_slot")=="fitted","actual fitted frames in controller definition")
		show_bones=false;bone_only=false
		_draw_bones(id,a.nodes)
		var hidden:bool=true
		for n in a.nodes:
			if n.layers!=0:hidden=false
		check(hidden and a.custom_model_node.visible,"proxy hidden with model shown")
		show_bones=true;skeleton_style=0;_draw_bones(id,a.nodes)
		check(a.nodes[0].layers!=0,"debug reveals proxy")
		show_bones=false;_draw_bones(id,a.nodes)
		check(a.nodes[0].layers==0,"debug toggle re-hides proxy")
		var center:Vector3=runtime.center(id)
		var ray:PackedFloat32Array=runtime.ray_pick(id,center+Vector3.FORWARD*3,center-Vector3.FORWARD*3)
		check(not ray.is_empty(),"native actor ray pick")
		running=true
		for frame in range(60):await get_tree().physics_frame
		for round in range(2):
			var attempts:int=int(a.get("custom_recovery_attempts",0))
			var completions:int=int(a.get("custom_recovery_completions",0))
			runtime.task(id,"stop")
			runtime.impulse(id,10,creator_mods.Author.physical_pos(runtime.part_frames(id),10),Vector3(125,0,0))
			var fallen:bool=false;var recovered:bool=false
			for frame in range(1800):
				await get_tree().physics_frame
				var f:PackedFloat32Array=runtime.part_frames(id)
				if f.size()!=147:break
				var up:Vector3=(recovery._p(f,12)-recovery._p(f,0)).normalized()
				if up.z<0.55:fallen=true
				if frame%180==0:print("TRACE ",path.get_file()," ",round," ",frame," up ",up.z," v ",runtime.velocity(id).length()," task ",runtime.task_running(id)," fallen ",runtime.is_fallen(id)," support ",recovery._grounded_for_getup(id,f)," clear ",recovery.recovery_clear(id,f)," busy ",_awareness_busy(id)," wait ",sandbox.brain.ground_wait.get(id,0)," attempt ",a.get("custom_recovery_attempts",0)," active ",sandbox.brain.custom_rise.has(id)," clip ",recovery.rising(id))
				if fallen and up.z>0.83 and recovery.feet_supported(id,f) and runtime.is_balancing(id) and not sandbox.brain.custom_rise.has(id):recovered=true;break
			check(fallen,"fall "+str(round))
			check(int(a.get("custom_recovery_attempts",0))>attempts or recovered,"persistent recovery attempted "+str(round))
			check(recovered,"returned to upright native balance "+str(round))
			print("RECOVERY ",path.get_file()," round ",round," completions ",int(a.get("custom_recovery_completions",0))-completions)
			if not recovered:break
		running=false
		select_character_model("Homer");selected=id;_reset_selected()
		check(agents.has(selected) and agents[selected].get("character_model")==key,"reset retains imported character even after catalog selection changes")
		_remove_homer()
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
