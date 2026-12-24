extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0)
	for actor in agents.keys():selected=actor;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer")
	var id:int=selected;_set_session(3)
	var a=animator;var k:String=a.target_key;var r:Array=agents[id].rig
	var f:PackedFloat32Array=runtime.part_frames(id)
	var tip:int=16;var grab:Vector3=recovery._p(f,tip);var goal:Vector3=grab+Vector3(.15,.18,.20)
	var result:Dictionary=a.Puppeteer.solve(r,f,tip,grab,goal)
	var pose:PackedFloat32Array=result.pose
	print("IK error ",result.error," before ",grab.distance_to(goal)," parts ",result.parts)
	check(result.error<grab.distance_to(goal)*.6,"hand follows target")
	check(recovery._p(pose,0).distance_to(recovery._p(f,0))<.00001,"pelvis stays fixed")
	check(recovery._p(pose,3)==recovery._p(f,3) and recovery._p(pose,6)==recovery._p(f,6),"feet remain planted for arm drag")
	var gap:float=0.0;var limits:bool=true
	for j in result.parts:
		var par:int=r[j].parent;var x:Vector3=recovery._p(pose,j)+recovery._q(pose,j)*a.Puppeteer.v(r[j].anchor)
		var y:Vector3=recovery._p(pose,par)+recovery._q(pose,par)*a.Puppeteer.v(r[j].anchor_parent)
		gap=maxf(gap,x.distance_to(y))
		var local:Quaternion=recovery._q(pose,par).inverse()*recovery._q(pose,j)
		# Only directly adjusted joints are clamped; existing untouched child rotation stays authored.
		var previous:Quaternion=recovery._q(f,par).inverse()*recovery._q(f,j)
		if previous.angle_to(local)>.001 and a.Puppeteer.clamp_local(r,j,local).angle_to(local)>.002:limits=false
	print("IK anchor gap ",gap)
	check(gap<.001,"joint anchors coincide")
	check(limits,"edited joint orientations satisfy cone limits")
	# Independently exercise both leg chains and their lower-leg segments.
	for leg_tip in [2,3,5,6]:
		var foot_start:Vector3=recovery._p(f,leg_tip)
		var foot_goal:Vector3=foot_start+Vector3(.08,.12,.10)
		var leg:Dictionary=a.Puppeteer.solve(r,f,leg_tip,foot_start,foot_goal)
		var leg_pose:PackedFloat32Array=leg.pose
		print("LEG ",leg_tip," target error ",leg.error," parts ",leg.parts)
		check(leg.error<foot_start.distance_to(foot_goal)*.7,"leg part %d follows target"%leg_tip)
		var other:int=6 if leg_tip<4 else 3
		check(recovery._p(leg_pose,other).distance_to(recovery._p(f,other))<.00001,"opposite foot planted %d"%leg_tip)
		var leg_gap:float=0.0
		for j in leg.parts:
			var par:int=r[j].parent
			var x:Vector3=recovery._p(leg_pose,j)+recovery._q(leg_pose,j)*a.Puppeteer.v(r[j].anchor)
			var y:Vector3=recovery._p(leg_pose,par)+recovery._q(leg_pose,par)*a.Puppeteer.v(r[j].anchor_parent)
			leg_gap=maxf(leg_gap,x.distance_to(y))
		check(leg_gap<.001,"leg anchors coincide %d"%leg_tip)
	var far:Dictionary=a.Puppeteer.solve(r,f,tip,grab,grab+Vector3(100,100,100))
	check(is_finite(far.error) and far.error>100,"unreachable goal cannot stretch bones")
	a.part=tip;a.drag_start=f;a.drag_point=Vector3(grab.x,grab.z,-grab.y);a._puppet(Vector3(goal.x,goal.z,-goal.y));a.add_pose()
	check(a.tracks[k].keys[0].parts.has(15),"changed parent joints recorded in pose key")
	a.seek(0);a.physics_duration.value=2.5;a._insert("physics","full euphoria")
	a.playhead=.25;a.physics_duration.value=.5;a._insert("reaction","full euphoria","headLook start=true")
	a._insert("reaction","full euphoria","armsWindmillAdaptive start=true")
	check(a.tracks[k].keys.size()==4,"multiple same-time reactions preserved")
	check(a._active_range(k,.3).kind=="physics","Full Euphoria remains underlying range")
	check(a.workspace.native_catalog.size()==runtime.behavior_count(),"all native catalog names exposed")
	print("CATALOG ",a.workspace.native_catalog.size()," entries ",a.workspace.behavior.item_count)
	a.seek(0);a.toggle_play()
	for i in range(22):a.tick(1.0/60.0)
	check(a.active_task.get(k)=="full euphoria","full euphoria active")
	check(a.reaction_live.get(k,{}).size()==2,"both overlapping reactions dispatched")
	print("NETWORK ",runtime.network_status(id)," HAZARD ",runtime.native_hazard_status(id))
	check(runtime.network_status(id).size()==12,"native network active status available")
	for i in range(30):a.tick(1.0/60.0)
	check(a.reaction_live.get(k,{}).is_empty(),"reaction duration expires")
	check(a.active_task.get(k)=="full euphoria","baseline survives expired reaction")
	check(a.behavior_errors.is_empty(),"native commands accepted")
	a.stop();a.seek(0);a.toggle_play();for i in range(22):a.tick(1.0/60.0)
	check(a.reaction_live.get(k,{}).size()==2,"replay executes reactions again")
	a.stop();a.seek(0)
	# Test impact as an event within a running Full Euphoria range.
	a.playhead=.9;a.physics_duration.value=.3
	var at:Vector3=agents[id].nodes[9].global_position
	a.event_data={"type":"shot","part":9,"point":at,"local_point":Vector3.ZERO,"direction":Vector3.RIGHT,"strength":80.0};a._insert("reaction","full euphoria");a.event_data.clear()
	a.seek(0);a.toggle_play()
	for i in range(60):a.tick(1.0/60.0)
	check(a.behavior_errors.is_empty(),"native shot reaction accepted at scheduled frame")
	check(a.reaction_live.get(k,{}).size()==1,"shot event entered live range")
	a.stop();a.seek(0)
	# Check the actual inspector path and SDK metadata, not just direct calls.
	var w=a.workspace;var catalog_index:int=-1
	for i in range(w.behavior.item_count):
		if w.behavior.get_item_text(i)=="headLook":catalog_index=i;break
	if catalog_index>=0:
		w.behavior.select(catalog_index);w._select_behavior(catalog_index)
	check(catalog_index>=0 and w.parameter_picker.item_count>0,"native parameter inspector populated")
	if w.parameter_picker.selected>=0:
		w.parameter_value.text="1";w._set_parameter()
		check(w.behavior_params.text.contains("=1"),"parameter edit serialized")
	a.dirty=false;a.save_pending=false
	print("RESULT ",failures," failures");get_tree().quit(failures)
