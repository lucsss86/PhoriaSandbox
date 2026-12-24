extends "res://scripts/studio.gd"
var n:=0
var fails:=0
var id:=-1
var enemy:=-1
var start_hp:=200.0
var first_fire_frame:=-1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:fails+=1
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for a in agents.keys():selected=a;_remove_homer()
	_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	id=sandbox.hero;running=true;single_step=false;auto_recovery=false
	_sandbox_tool("Hero shoot")
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if id<0:return
	n+=1
	var off=offboard_sandbox
	if n==45:
		var f:PackedFloat32Array=runtime.part_frames(id)
		var p:Vector3=sandbox.brain._p(f,10);var fw:Vector3=Vector3(-sin(yaw),0,-cos(yaw))
		enemy=sandbox.spawn("Homer",Vector3(p.x,0,p.z)+fw*4.0);start_hp=float(agents[enemy].health);selected=id
	if n==100:
		var f:PackedFloat32Array=runtime.part_frames(id)
		recovery.shot_interrupt(id);_release_native_authority(id);runtime.shot(id,10,sandbox.brain._p(f,10),Vector3.RIGHT,5.0)
	if n>=100 and n<200 and recovery.shot_locked(id) and sandbox._alive(enemy):
		var tf:PackedFloat32Array=runtime.part_frames(enemy)
		if not sandbox.brain.player_fire_pending and n%15==0:
			sandbox.brain.request_player_fire(Vector2.INF);sandbox.brain.player_fire_at=sandbox.brain._p(tf,10)
		if n%10==0:
			var gun:RigidBody3D=agents[id].get("held_weapon_visual")
			if is_instance_valid(gun):print("AIM ERROR ",n," ",(-gun.global_basis.z).angle_to((sandbox.brain._p(tf,10)-gun.global_position).normalized())," hp ",agents[enemy].health," shots ",off.reaction_shots)
		if off.reaction_shots>0 and first_fire_frame<0:first_fire_frame=n
	if n==200:
		check(first_fire_frame>=0,"fire while native reaction active")
		check(float(agents[enemy].health)<start_hp,"actual barrel ray hit target from distance")
		print("AIM RESULT shots ",off.reaction_shots," target health ",agents[enemy].health)
		print("RESULT ",fails," failures");get_tree().quit(1 if fails else 0)
