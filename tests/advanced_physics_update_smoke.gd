extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("run_checks")
func run_checks()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	sandbox.ai_enabled=false;running=false
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:=selected
	_spawn_prop("Banana peel",Vector3(2,0,0))
	_spawn_prop("Traffic cone",Vector3(3,0,0))
	check(props.size()==2,"peel and cone spawned")
	check(props[0].get_children().any(func(n):return n is MeshInstance3D and n.mesh is ArrayMesh),"peel modeled mesh")
	check(props[1].get_children().any(func(n):return n is MeshInstance3D and n.mesh is ArrayMesh),"cone modeled mesh")
	_spawn_prop("Civic sedan",Vector3(5,0,0))
	var car=props.back()
	check(car is VehicleBody3D and car.get_meta("vehicle_variant","")=="Civic sedan","new vehicle variant")
	car._crumple(Vector3(0,.075,1.61),.30)
	check(car.total_damage>0.0 and car.collision_parts()[1][1].z<1.42,"impact deforms collision section")
	_set_session(3);var a=animator;var k:String=a.target_key
	for candidate in a.bindings:
		if a.bindings[candidate].type=="actor":k=candidate;break
	a.target_key=k;a._refresh_tracks()
	var packet:PackedFloat32Array=runtime.part_frames(id)
	a.initial[k]=packet
	a.tracks[k].keys=[{"kind":"joint_mode","t":0.0,"part":15,"physical":true,"value":packet},{"kind":"joint_mode","t":0.0,"part":16,"physical":true,"value":packet}]
	check(a.joint_mask(k,0.0)[16]==0.0 and a.joint_mask(k,0.0)[12]==1.0,"independent joint ownership")
	a.length=1.0;a.timeline.max_value=1.0
	a.cache.clear();a.toggle_play()
	for i in range(16):a.tick(1.0/60.0)
	var now:PackedFloat32Array=runtime.part_frames(id)
	check(a.joint_live.has(k),"released joints use live native solver")
	check(recovery._p(packet,0).distance_to(recovery._p(now,0))<.02,"posed root fixed")
	check(recovery._p(packet,16).distance_to(recovery._p(now,16))>.001,"released hand actually moves")
	a.stop();a.tracks[k].keys=[];a.seek(0.0,false)
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		check(a.import_fbx(args[0]),"FBX imported")
		check(a.tracks[k].keys.size()>10,"sampled pose track")
	print("RESULT ",failures," failures")
	get_tree().quit(1 if failures else 0)
