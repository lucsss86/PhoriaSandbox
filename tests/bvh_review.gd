extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected
	_set_session(3)
	var a=animator;var k:String=a.target_key
	check(a.entered and not k.is_empty(),"Animator enters")
	a.project_title="PhoriaReview";a.length=.5
	a.tracks[k].keys=[]
	a.playhead=0.0
	var source:PackedFloat32Array=runtime.part_frames(id)
	a.add_pose()
	a.export_bvh(false)
	var path:String="user://animations/exports/PhoriaReview_"+k+".bvh"
	for mode in [false,true]:
		a.tracks[k].keys=[]
		a.playhead=0
		check(a.import_bvh(path,mode),"BVH read "+str(mode))
		if a.tracks[k].keys.is_empty():continue
		var f:PackedFloat32Array=a.tracks[k].keys.back().value
		var error:=0.0
		for i in 21:
			error=maxf(error,recovery._p(source,i).distance_to(recovery._p(f,i)))
			error=maxf(error,recovery._q(source,i).angle_to(recovery._q(f,i)))
		check(error<.002,"round trip "+str(error))
	get_tree().quit(failures)
