extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("run_checks")
func run_checks()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	sandbox.ai_enabled=false;running=false
	for actor in agents.keys():selected=actor;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected
	var f:PackedFloat32Array=runtime.part_frames(id)
	var head:=Vector3(f[84],f[86],-f[85])
	var b:RigidBody3D=map_maker.spawn_geometry("Spike",Vector3(0,0,0))
	b.global_position=head-Vector3.UP*.62
	_sync_boxes()
	check(_prop_collision_parts(b).size()==8,"initial full collision")
	map_maker._spike_contact(b)
	check(not map_maker.pins.is_empty(),"stationary contact attaches")
	if not map_maker.pins.is_empty():
		var key:String=map_maker.pins.keys()[0]
		var pin:Dictionary=map_maker.pins[key]
		var count:int=_prop_collision_parts(b).size()
		check(count<8 and count>0,"localized collision gap")
		_sync_boxes()
		check(prop_box_packets[b.get_instance_id()].data.size()==count*13,"native packet invalidates")
		var y:float=pin.anchor.y
		for i in range(12):map_maker._tick_pins(1.0/60.0)
		check(pin.anchor.y<y,"gravity moves grip toward base")
		drag_id=id;drag_part=int(pin.part);drag_is_soft=true
		drag_goal=head+Vector3.UP*2
		# Use live native stepping while applying the upward pull.
		for i in range(120):
			if not map_maker.pins.has(key):break
			_step_homer_grab(1.0/60.0)
			map_maker._tick_pins(1.0/60.0)
			_sync_boxes();runtime.step()
		check(not map_maker.pins.has(key),"upward pull releases")
		_end_pointer()
	map_maker.release_pins();_sync_boxes()
	check(_prop_collision_parts(b).size()==8,"collision restored")
	check(prop_box_packets[b.get_instance_id()].data.size()==104,"native packet restored")
	print("RESULT ",failures," failures")
	get_tree().quit(failures)
