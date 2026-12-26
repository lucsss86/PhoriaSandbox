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
	for model in ["Fred","Modern Fred"]:
		selected_model=model
		_spawn_homer(Vector3.ZERO,"Homer")
		var id:=selected
		var origin:Vector3=runtime.center(id)
		var prev:PackedFloat32Array=runtime.part_frames(id)
		var max_turn:=0.0
		var max_jump:=0.0
		var flips:=0
		var last:Vector3=Vector3.ZERO
		for tick in 240:
			if tick>=80 and tick<200:runtime.walk(id,0,.8,0)
			if tick>=200:runtime.walk(id,0,0,0)
			_sync_primitive_poses();runtime.step()
			_update_homer(id)
			var now:PackedFloat32Array=runtime.part_frames(id)
			for part in 21:
				max_jump=maxf(max_jump,recovery._p(now,part).distance_to(recovery._p(prev,part)))
				max_turn=maxf(max_turn,recovery._q(prev,part).angle_to(recovery._q(now,part)))
			var step:Vector3=recovery._p(now,10)-recovery._p(prev,10)
			if step.length()>.04 and last.dot(step)<-.0016:flips+=1
			last=step
			prev=now
		print(model," balancing ",runtime.is_balancing(id)," fallen ",runtime.is_fallen(id))
		print(model," distance ",origin.distance_to(runtime.center(id))," jump ",max_jump," turn ",max_turn," flips ",flips)
		check(origin.distance_to(runtime.center(id))>.5 and runtime.is_balancing(id) and max_jump<.2 and max_turn<1.5 and flips==0,model+" walk continuity")
		var plane:=Quaternion(Vector3.RIGHT,.25)
		var residual:=0.0
		for name in ["front","back"]:
			for i in 31:
				var sample:PackedFloat32Array=recovery._rise_sample(id,name,i/30.0)
				var f:PackedFloat32Array=recovery._on_plane(sample,Vector3.ZERO,plane,id)
				residual=maxf(residual,absf(recovery._floor(recovery._placed(f,Vector3.ZERO,plane.inverse()),id)-.012))
		check(residual<.0001,model+" slope clearance math")
		for kind in ["shot","melee"]:
			var entry:PackedFloat32Array=recovery._ground_clip(recovery._rise_sample(id,"back",0),.02,id)
			runtime.task(id,"stop");runtime.animated(id,1)
			recovery._apply(id,entry,entry,.016);recovery._fresh(id,entry,entry,.016)
			for i in 60:_sync_primitive_poses();runtime.step()
			check(recovery.begin(id),model+" begins before "+kind)
			for i in 20:
				recovery.tick(id,1.0/60,false,false,PackedFloat32Array());_sync_primitive_poses();runtime.step()
			check(recovery.rising(id),model+" ordinary movement tolerated")
			if kind=="shot":recovery.shot_interrupt(id)
			else:recovery.melee_interrupt(id)
			check(not recovery.rising(id),model+" "+kind+" interrupts")
			recovery.erase(id)
		_remove_homer()
	get_tree().quit(failures)
