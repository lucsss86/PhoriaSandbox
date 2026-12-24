extends "res://scripts/studio.gd"
var tick_count:=0
var failures:=0
var player_id:=-1
var neutral:PackedFloat32Array
var stand:PackedFloat32Array
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	player_id=sandbox.hero;running=true;single_step=false
	_sandbox_tool("Hero melee")
func segment(f:PackedFloat32Array,a:int,b:int)->Vector3:
	var off=offboard_sandbox;var r:Array=agents[player_id].rig
	return off.world(off.joint(f,b,r)-off.joint(f,a,r)).normalized()
func forward_check(label:String)->void:
	var off=offboard_sandbox;var f:PackedFloat32Array=runtime.part_frames(player_id)
	var travel:Vector3=off.core.horizontal(off.flight_velocity).normalized()
	var torso:Vector3=segment(f,7,10)
	var arm_dir:Vector3=segment(f,18,19)
	var leg_dir:Vector3=segment(f,4,5)
	var head_delta:Quaternion=recovery._q(f,12)*recovery._q(neutral,12).inverse()
	var torso_delta:Quaternion=recovery._q(f,10)*recovery._q(neutral,10).inverse()
	print("POSE ",label," torso ",torso.dot(travel)," arm ",arm_dir.dot(travel)," leg ",leg_dir.dot(travel)," head ",head_delta.get_angle()," torso angle ",torso_delta.get_angle())
	check(torso.dot(travel)>0.08,label+" torso leans toward travel")
	check(arm_dir.dot(travel)<-0.12,label+" arm trails movement")
	check(leg_dir.dot(travel)<-0.10,label+" leg trails movement")
	check(recovery._q(f,12).angle_to(recovery._q(neutral,12))>recovery._q(f,10).angle_to(recovery._q(neutral,10))+0.04,label+" head leans more")
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if player_id<0:return
	tick_count+=1
	var off=offboard_sandbox
	if tick_count==60:
		check(off.owns(player_id),"player owns pose");stand=runtime.part_frames(player_id);off.toggle_flight()
	if tick_count==90:
		neutral=runtime.part_frames(player_id)
		check(off.flying and neutral.size()==147,"native hover pose")
		check(segment(neutral,1,2).dot(Vector3.DOWN)>0.98 and segment(neutral,2,3).dot(Vector3.DOWN)>0.98,"straight hover legs")
		check(segment(neutral,14,15).dot(Vector3.DOWN)>0.94,"arms lowered from reference T pose")
		check(recovery._q(neutral,14).angle_to(recovery._q(stand,14))>0.05,"hover differs from idle")
		stick=Vector2(0,1)
	if tick_count==135:
		forward_check("forward");stick=Vector2(1,0)
	if tick_count==180:
		forward_check("strafe");stick=Vector2(0,-1)
	if tick_count==225:
		forward_check("backward");stick=Vector2.ZERO;control_touches[987]="Jump"
	if tick_count==270:
		var f:PackedFloat32Array=runtime.part_frames(player_id)
		check(off.flight_velocity.y>4.0,"vertical flight")
		check(recovery._q(f,18).angle_to(recovery._q(neutral,18))>0.05,"climbing moves arm")
		check(recovery._q(f,12).angle_to(recovery._q(neutral,12))>0.05,"climbing moves head")
		control_touches.clear();stick=Vector2(0,1);sandbox.sprint=true;_sandbox_tool("Hero shoot")
	if tick_count==315:
		check(off.flight_velocity.length()>10.0 and off.owns(player_id),"armed sprint flight")
		check(off.aim_direction.length()>0.9,"gun grip aim maintained")
		_sandbox_tool("Grab")
	if tick_count==335:
		check(off.flying and sandbox.equipped=="Physgun","physgun flight")
		_sandbox_tool("Complex Mechanisms")
	if tick_count==355:
		check(off.flying and sandbox.equipped=="Toolgun","toolgun flight")
		off.toggle_flight();stick=Vector2.ZERO
	if tick_count==365:
		check(not off.flying,"flight exits")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
