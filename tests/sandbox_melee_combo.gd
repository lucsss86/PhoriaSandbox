extends "res://scripts/studio.gd"
var clock_ticks:=0
var failures:=0
var roles_to_test: Array[String]=["Knife","Axe","Katana","Bat"]
var started:Dictionary={}
var max_motion:float=0.0
var start_hand:=Vector3.ZERO
var player_id:=-1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	player_id=sandbox.hero;running=true;single_step=false
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if player_id<0:return
	clock_ticks+=1
	if clock_ticks<60:return
	var index:int=int((clock_ticks-60)/180)
	if index>=roles_to_test.size():print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0);return
	var role:String=roles_to_test[index];var phase:int=(clock_ticks-60)%180
	if phase==0:_select_wheel_weapon(role);started.clear();max_motion=0
	if phase==20:
		var f:PackedFloat32Array=runtime.part_frames(player_id);start_hand=sandbox.brain._p(f,20)-sandbox.brain._p(f,18)
		sandbox.player_attack(false)
	if phase==95:sandbox.player_attack(false)
	if phase>20:
		var f:PackedFloat32Array=runtime.part_frames(player_id)
		max_motion=maxf(max_motion,(sandbox.brain._p(f,20)-sandbox.brain._p(f,18)).distance_to(start_hand))
		if not offboard_sandbox.melee_action.is_empty():started[str(offboard_sandbox.melee_action.move)]=true
	if phase==179:
		check(started.has(sandbox.melee_move(role,0)) and started.has(sandbox.melee_move(role,1)) and sandbox.fighter_attack_count>=2,role+" two attacks execute")
		check(max_motion>0.10,role+" moving arm animation")
		print("MELEE ",role," ",started," motion ",max_motion)
