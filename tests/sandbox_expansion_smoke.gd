extends "res://scripts/studio.gd"
var ticks:=0
var failures:=0
var player_id:=-1
var sheriff:=-1
var enemy:=-1
var baseline:=Vector3.ZERO
var flight_start:=Vector3.ZERO
var flight_speed:=0.0
var drop_speed:=0.0
var drop_expected:=0.0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Construct Complex XL")
	check(static_boxes.size()>100,"construct native collision geometry")
	_set_stage("Canal Works XL")
	check(static_boxes.size()>100,"canal native collision geometry")
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	player_id=sandbox.hero;running=true;single_step=false
	sandbox.player_tools.first_person=true
	_sandbox_tool("Grab")
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if player_id<0:return
	ticks+=1
	var off=offboard_sandbox
	if ticks==60:
		check(off.owns(player_id),"player offboard acquired")
		sandbox.player_tools.first_person_visual_tick(dt)
		check(sandbox.player_tools.fp_nodes.size()==6,"physgun six first-person arm parts")
		_sandbox_tool("Complex Mechanisms")
	if ticks==80:
		sandbox.player_tools.first_person_visual_tick(dt)
		check(sandbox.player_tools.fp_nodes.size()==6 and sandbox.equipped=="Toolgun","toolgun uses same arm view")
		_sandbox_tool("Hero melee")
		off.toggle_flight();flight_start=off.feet;stick=Vector2(0,1)
	if ticks==110:
		check(off.flying and off.feet.distance_to(flight_start)>0.3,"flight translates player")
		flight_speed=off.flight_velocity.length();sandbox.sprint=true
	if ticks==160:
		check(off.flight_velocity.length()>flight_speed+1.0,"sprint boosts flight")
		_sandbox_tool("Hero shoot")
	if ticks==180:
		check(off.owns(player_id) and off.aim_direction.length()>0.9,"armed flight holds aim")
		off.toggle_flight();stick=Vector2.ZERO
	if ticks==230:
		_sandbox_tool("Hero melee");sandbox.sprint=true;stick=Vector2(0,1)
	if ticks==280:
		drop_expected=off.core.velocity.length();off.request_active_physical()
	if ticks==281:
		drop_speed=runtime.velocity(player_id).length();print("HANDOFF expected ",drop_expected," actual ",drop_speed)
		check(off.physical_actor==player_id and drop_speed<drop_expected+4.0,"active transition avoids launch")
		off.select_pose("Curl");off.set_pose_held(true)
	if ticks==284:
		check(off.pose_applied,"curl held in native ragdoll")
		print("CURL STABLE ",runtime.stable_status(player_id))
		check(runtime.stable_status(player_id)[4]>0.1,"curl applies actual native muscle weight")
		off.select_pose("T pose")
	if ticks==289:
		check(off.pose_applied and off.pose_reference.size()==147,"T pose builds full joint target")
		print("TPOSE STABLE ",runtime.stable_status(player_id))
		check(runtime.stable_status(player_id)[4]>0.1,"T pose applies actual native muscle weight")
		off.select_pose("Dab")
	if ticks==294:
		check(off.pose_applied and off.pose_reference.size()==147,"dab target")
		off.select_pose("Dive")
	if ticks==299:
		check(off.pose_applied and off.pose_reference.size()==147,"dive target")
		off.select_pose("Skydive")
	if ticks==304:
		check(off.pose_applied and off.pose_reference.size()==147,"skydive target")
		off.select_pose("Open skydive")
	if ticks==309:
		check(off.pose_applied and off.pose_reference.size()==147,"open skydive target")
		off.set_pose_held(false);stick=Vector2.ZERO
	if ticks==312:
		check(not off.pose_applied,"pose release clears override")
		_set_session(0);sandbox.ai_enabled=false
		for id in agents.keys():selected=id;_remove_homer()
		sheriff=sandbox.spawn("Sheriff",Vector3(-3,0,0),"Average",1)
		enemy=sandbox.spawn("Homer",Vector3(-3,0,-4),"Average",2)
	if ticks==372:
		sandbox.brain.reaction_gun_intent[sheriff]={"target":enemy,"next_fire":0.0}
		var f:PackedFloat32Array=runtime.part_frames(sheriff)
		recovery.shot_interrupt(sheriff)
		check(runtime.shot(sheriff,10,sandbox.brain._p(f,10),Vector3(1,0,0),18.0)>=0,"native shot starts")
		sandbox.ai_enabled=true
	if ticks==375:
		check(float(sandbox.brain.reaction_gun_intent.get(sheriff,{}).get("next_fire",0.0))>0.0,"NPC fires during native reaction")
		check(recovery.shot_locked(sheriff),"native reaction remains locked")
	if ticks==380:
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
