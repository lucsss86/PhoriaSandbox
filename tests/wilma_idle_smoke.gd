extends "res://tests/wilma_alignment_smoke.gd"
func begin()->void:
	if runtime==null:check(false,"native runtime");get_tree().quit(1);return
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
	for id in agents.keys():selected=id;_remove_homer()
	select_character_model("Wilma");var id:int=sandbox.spawn("Homer",Vector3.ZERO)
	if id<0:check(false,"Wilma spawn");get_tree().quit(1);return
	var clip:Dictionary=recovery.wilma_idle_clip
	check(recovery.clips.has("idle") and float(recovery.clips.idle.duration)>0,"shared Homer idle source")
	var first:PackedFloat32Array=recovery._sample_actor(id,"idle",0.0)
	var mid:PackedFloat32Array=recovery._sample_actor(id,"idle",0.43)
	var last:PackedFloat32Array=recovery._sample_actor(id,"idle",1.0)
	check(first.size()==147 and first!=mid and first.size()==last.size(),"moving retargeted Homer clip")
	check(first==recovery._sample_actor(id,"civilian_idle",0.0),"NPC idle uses retargeted Homer clip")
	var maxerr:=0.0
	for i in range(97):maxerr=maxf(maxerr,anchor_error(id,recovery._sample_actor(id,"wilma_idle",float(i)/96.0)))
	check(maxerr<.001,"all 97 poses preserve native pivots")
	var male:PackedFloat32Array=recovery._sample("idle",0.0)
	check(first!=male,"not male pose")
	running=true
	for i in range(180):await get_tree().physics_frame
	check(runtime.is_balancing(id) and not runtime.is_fallen(id),"native balance remains active during idle")
	check(wilma_idle_owned.has(id),"default dummy uses native idle muscle targets")
	var weights:PackedFloat32Array=runtime.stable_weights(id)
	check(weights.size()==21 and weights[14]>0.1 and weights[18]>0.1 and weights[1]<0.01 and weights[4]<0.01,"arm targets active; native stepping retained")
	check(anchor_error(id,runtime.part_frames(id))<.02,"physical idle remains connected")
	runtime.impulse(id,10,runtime.center(id)+Vector3.UP*.35,Vector3(28,0,0))
	for i in range(12):await get_tree().physics_frame
	check(runtime.velocity(id).is_finite(),"physical interruption finite")
	print("RESULT ",checks-failures,"/",checks," passed; ",failures," failures")
	get_tree().quit(1 if failures else 0)
