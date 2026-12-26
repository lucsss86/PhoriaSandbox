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
	for body in ["Average","Small","Large","Lanky","Fat","Stocky","Waddler","Guard","Brute","Brawler","Bruiser"]:
		for side in ["back","front"]:
			selected_model="Modern Fred"
			_spawn_homer(Vector3.ZERO,"Homer",body)
			var id:=selected
			if body in ["Brawler","Bruiser"]:
				for i in 120:_sync_primitive_poses();runtime.step()
				print("baseline ",body," ",runtime.is_balancing(id)," ",runtime.is_fallen(id))
			if id<0:check(false,body+" spawn");continue
			var entry:PackedFloat32Array=recovery._ground_clip(recovery._rise_sample(id,side,0),.02,id)
			runtime.task(id,"stop")
			runtime.animated(id,1)
			recovery._apply(id,entry,entry,.016)
			recovery._fresh(id,entry,entry,.016)
			for i in 150:
				_sync_primitive_poses();runtime.step()
				if i>=44 and recovery._grounded_for_getup(id,runtime.part_frames(id)):break
			var lay:PackedFloat32Array=runtime.part_frames(id)
			if not recovery._grounded_for_getup(id,lay):
				print("up ",(recovery._p(lay,12)-recovery._p(lay,0)).normalized().z," contacts ",range(21).filter(func(idx):return runtime.contact(id,idx)))
			if not recovery._grounded_for_getup(id,lay) or not recovery.recovery_clear(id,lay):print("lay ",body," ",side," ",recovery._grounded_for_getup(id,lay)," ",recovery.recovery_clear(id,lay))
			var facing:float=(recovery._p(lay,1)-recovery._p(lay,4)).normalized().cross((recovery._p(lay,10)-recovery._p(lay,0)).normalized()).z
			print("facing ",body," ",side," ",facing)
			var actual_side:="" if absf(facing)<.3 else ("back" if facing>0 else "front")
			var began:bool=recovery.begin(id)
			var chosen:String=recovery.states[id].clip if began else "none"
			var status:=""
			if began:
				for i in 250:
					var note:String=recovery.tick(id,1.0/60,false,false,PackedFloat32Array())
					if note!="":status=note
					_sync_primitive_poses();runtime.step()
			check(began and (actual_side=="" or chosen==actual_side) and runtime.is_balancing(id) and not runtime.is_fallen(id),body+" "+side+" -> "+chosen+" "+status)
			_remove_homer()
	get_tree().quit(failures)
