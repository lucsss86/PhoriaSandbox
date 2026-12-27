extends "res://scripts/studio.gd"
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func moved(f:PackedFloat32Array,dx:float)->PackedFloat32Array:
	var out:=f.duplicate()
	for i in range(21):out[i*7]+=dx
	return out
func local_rotation(f:PackedFloat32Array,id:int,limb:int)->Quaternion:
	var parent:int=agents[id].rig[limb].parent
	return (recovery._q(f,parent).inverse()*recovery._q(f,limb)).normalized()
func begin()->void:
	_set_stage("Empty");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected
	_set_session(3)
	var a=animator;var k:String=a.target_key
	a.tracks[k].joint_editor=false
	a.set_frame_mode(true);a.set_edit_fps(5)
	a.length=1.2;a.timeline.max_value=a.length;a.duration_input.set_value_no_signal(a.length)
	check(a.edit_fps==5 and a.frame_count()==6,"5 FPS gives six frames in 1.2 seconds")
	check(a.display_frame(.19)==0 and a.display_frame(.20)==1 and a.display_frame(.399)==1,"frame labels use full frame durations")
	var base:PackedFloat32Array=runtime.part_frames(id)
	var dest:PackedFloat32Array=moved(base,0.8)
	var later:PackedFloat32Array=moved(base,3.0)
	var first:Dictionary={"t":0.0,"kind":"pose","value":base,"parts":[0],"stepped":true}
	var physics:Dictionary={"t":0.4,"end":1.0,"kind":"physics","value":dest,"task":"free physics","uid":1}
	var after:Dictionary={"t":1.0,"kind":"pose","value":later,"stepped":true,"parts":[0]}
	a.tracks[k].keys=[first,physics,after];a.initial[k]=base
	a.frame_tween=false
	check(absf(recovery._p(a._sample(k,.2).value,0).x-recovery._p(base,0).x)<.001,"stepped frame holds pose")
	a.set_frame_tween(true);a.preview_pending=false
	check(absf(recovery._p(a._sample(k,.2).value,0).x-recovery._p(base,0).x-.4)<.002,"tween endpoint is physics entry, not future post-physics pose")
	check(a._active_range(k,.4)==physics and a._active_range(k,1.0).is_empty(),"physics range is start-inclusive and end-exclusive")
	a.cache.clear();a.toggle_play()
	for i in range(23):a.tick(1.0/60.0)
	check(a.display_frame(a.playhead)==1,"23 solver steps remain inside second 5 FPS frame")
	a.tick(1.0/60.0)
	check(a.display_frame(a.playhead)==2 and a.live.has(k),"24 solver steps enter third frame and physics range")
	var motion:PackedFloat32Array=runtime.part_motion(id)
	print("Entry velocity ",motion.slice(0,3))
	check(motion.size()==126 and motion[0]>.5,"incoming tween carries positive native momentum")
	a.tick(1.0/60.0)
	check(not a.muscle_owned.has(k),"pre-range pose does not become a persistent physical drive")
	a.stop()
	a.frame_tween=false
	var adjacent:Dictionary={"t":.2,"kind":"pose","value":moved(base,.4),"parts":[0],"stepped":true}
	a.tracks[k].keys=[first,adjacent,physics,after];a.cache.clear()
	a.toggle_play()
	for i in range(24):a.tick(1.0/60.0)
	motion=runtime.part_motion(id)
	check(motion.size()==126 and absf(motion[0]-2.0)<.25,"adjacent stepped frame uses editor-frame delta for handoff velocity")
	a.stop()
	# First muscular key anticipates one edit frame and corrects only its joint at the deadline.
	a._apply(k,base);a.part=16;a._edit_actor(k,base,Vector3.ZERO,Vector3.UP,.65)
	var target:PackedFloat32Array=runtime.part_frames(id)
	a._apply(k,base)
	a.tracks[k].keys=[{"t":0.0,"end":1.0,"kind":"physics","value":base,"task":"free physics","uid":2},{"t":.4,"kind":"muscle","value":target,"parts":[16],"weight":1.0,"muscle_mode":a.MUSCLE_DEVELOPER}]
	a.cache.clear();a.preview_pending=false;a.toggle_play()
	for i in range(15):a.tick(1.0/60.0)
	check(a.muscle_owned.has(k),"first muscle drive starts before its authored frame")
	var before:PackedFloat32Array=runtime.part_frames(id)
	check(local_rotation(before,id,16).angle_to(local_rotation(base,id,16))>.005,"joint moves before deadline")
	for i in range(9):a.tick(1.0/60.0)
	var actual:PackedFloat32Array=runtime.part_frames(id)
	var error:float=local_rotation(actual,id,16).angle_to(local_rotation(target,id,16))
	print("Deadline local rotation error ",error)
	check(error<.025,"full-strength Developer muscle reaches authored local orientation at deadline")
	for i in range(3):a.tick(1.0/60.0)
	check(a.muscle_owned.has(k),"muscle ownership survives deadline")
	a.stop()
	a.tracks[k].keys=[];a.cache.clear();a.seek(.4,false);a.whole_pose.button_pressed=false;a.part=16;a.add_muscular()
	check(a.tracks[k].keys.any(func(row):return row.kind=="physics" and absf(float(row.t)-.2)<.001),"auto-created muscle range starts one frame early")
	a._cancel_preview(true);a.preview_pending=false
	a.set_frame_tween(true);a.preview_pending=false;a.save()
	a.frame_tween=false;a.edit_fps=30;a.load_saved()
	check(a.edit_fps==5 and a.frame_tween and a.tween_button.button_pressed,"FPS and tween persisted in saved animation")
	a.dirty=false;a.save_pending=false
	_set_session(0)
	_spawn_prop("Crate",Vector3(3,1,0));_sync_boxes()
	var prior:PackedFloat32Array=box_cache_mass.duplicate()
	_sync_boxes()
	check(box_cache_mass==prior,"unchanged collision mass packets stay identical")
	var prop:RigidBody3D=props.back()
	prop.mass+=2.0;_sync_boxes()
	check(box_cache_mass!=prior,"changed prop mass invalidates cached mass packet")
	print("RESULT ",checks-failures,"/",checks," failures ",failures)
	get_tree().quit(failures)
