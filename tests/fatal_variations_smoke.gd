extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("demo")
func demo()->void:
	_set_stage("Room");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	sandbox.ai_enabled=false
	var b=sandbox.brain
	for variant in [b.FATAL_DROP,b.FATAL_STIFF,b.FATAL_CURL,b.FATAL_STUMBLE]:
		var id:int=sandbox.spawn("Homer",Vector3.ZERO)
		if id<0:check(false,"spawn");continue
		var f:PackedFloat32Array=runtime.part_frames(id)
		b.fatal_hit(id,b._p(f,12),false,12,Vector3.BACK,variant)
		check(float(agents[id].health)==0.0 and not sandbox._alive(id),"gameplay death immediate %d"%variant)
		if variant==b.FATAL_DROP:check(runtime.is_dead(id),"instant limp")
		else:
			check(b.fatal_motion.has(id) and int(b.fatal_motion[id].variant)==variant,"variant queued %d"%variant)
			for n in range(110):await get_tree().physics_frame
			check(runtime.is_dead(id) and not b.fatal_motion.has(id),"bounded native death %d"%variant)
			check(not runtime.is_balancing(id),"no recovery %d"%variant)
		selected=id;_remove_homer()
	print("FATAL VARIANTS failures=",failures);get_tree().quit(failures)
