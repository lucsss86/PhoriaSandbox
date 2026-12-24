extends "res://scripts/studio.gd"
var ticks:=0
var failures:=0
var player_id:=-1
var corpse:=-1
var arm_start:=Vector3.ZERO
var max_arm_motion:=0.0
var attack_seen:=false
var first_move:=""
var next_move:=""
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
	corpse=sandbox.spawn("Homer",Vector3(3,0,0));agents[corpse].health=0.0;runtime.set_dead(corpse,1)
	check(runtime.is_dead(corpse),"native corpse marked dead")
	var f:PackedFloat32Array=runtime.part_frames(corpse)
	var point:Vector3=sandbox.brain._p(f,16)
	injuries.hit(corpse,16,point,100.0,true)
	check(runtime.is_severed(corpse,16),"corpse limb severs through ledger")
	check(runtime.is_dead(corpse) and agents[corpse].health==0.0,"corpse stays dead")
	injuries.hit(corpse,9,sandbox.brain._p(f,9),140.0,true)
	check(not runtime.is_severed(corpse,9) and injuries.health(corpse,9)>0.5,"spine resistance increased")
	_open_weapon_wheel();check(gesture_wheel.weapon_mode and gesture_wheel._weapon_items().size()==6,"six radial categories")
	gesture_wheel._geometry();gesture_wheel._commit(gesture_wheel.global_position+gesture_wheel.hub+Vector2(0,gesture_wheel.outer*0.7))
	check(gesture_wheel.weapon_group=="Guns","actual radial sector selects gun category")
	check(gesture_wheel._weapon_items().size()>=2,"starter gun listed")
	gesture_wheel.weapon_group="Blades";check(gesture_wheel._weapon_items().size()==6,"blade entries")
	gesture_wheel.close_wheel()
	_open_sandbox_touch_editor();check(mobile_hud.editing,"sandbox touch editor opens")
	mobile_hud.edit_selected="Move";var r:float=mobile_hud.radius;mobile_hud._edit_action("Size +")
	check(mobile_hud.radius>r,"editor resizes joystick")
	var original:Vector2=mobile_hud.center
	var press:=InputEventScreenTouch.new();press.index=11;press.pressed=true;press.position=mobile_hud.global_position+original
	mobile_hud.editor_input(press)
	var drag:=InputEventScreenDrag.new();drag.index=11;drag.position=press.position+Vector2(70,-50)
	mobile_hud.editor_input(drag)
	check(mobile_hud.center.distance_to(original)>20.0,"touch editor drag repositions joystick")
	mobile_hud.cancel_editor();check(not mobile_hud.editing and absf(mobile_hud.radius-r)<0.01,"editor cancel restores layout")
	_select_wheel_weapon("Knife");check(session_mode==5 and sandbox.hero==player_id,"knife preserves offboard player")
	check(is_instance_valid(agents[player_id].get("team_weapon")),"knife creates physical body")
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if player_id<0:return
	ticks+=1
	if ticks==60:
		check(offboard_sandbox.owns(player_id),"offboard acquired")
		var f:PackedFloat32Array=runtime.part_frames(player_id);arm_start=sandbox.brain._p(f,20)-sandbox.brain._p(f,18)
		sandbox.player_attack(false)
	if ticks>60 and ticks<125:
		var f:PackedFloat32Array=runtime.part_frames(player_id)
		max_arm_motion=maxf(max_arm_motion,(sandbox.brain._p(f,20)-sandbox.brain._p(f,18)).distance_to(arm_start))
		if not offboard_sandbox.melee_action.is_empty():
			attack_seen=true
			first_move=str(offboard_sandbox.melee_action.move)
	if ticks==125:
		check(attack_seen and first_move=="thrust","knife thrust action observed")
		check(max_arm_motion>0.1,"knife arm visibly changes pose")
		print("ARM motion ",max_arm_motion)
		for role in ["Axe","Katana","Bat"]:
			_select_wheel_weapon(role);var b:RigidBody3D=agents[player_id].get("team_weapon")
			check(is_instance_valid(b) and not b.freeze and b.has_meta("physical_grip") and b.get_meta("fighter_role")==role,role+" physical body")
		check(sandbox.melee_move("Knife",0)=="thrust" and sandbox.melee_move("Knife",2)=="reverse slash" and sandbox.melee_move("Katana",1)=="reverse slash","distinct combo sequences")
		_select_wheel_weapon("Fists");check(sandbox.fighter_loadout=="Fighter" and not agents[player_id].has("team_weapon"),"punch selection releases melee weapon")
		_select_wheel_weapon("Physgun");check(sandbox.equipped=="Physgun","physgun wheel selection")
		_select_wheel_weapon("Toolgun");check(sandbox.equipped=="Toolgun","toolgun wheel selection")
		var firearm:int=sandbox._find_weapon("ak47")
		if firearm<0:firearm=sandbox._find_weapon("pistol")
		_spawn_weapon(firearm,runtime.center(player_id)+Vector3(0.2,0,0))
		var picked:int=sandbox.pickup_player_gun()
		check(picked==firearm and sandbox.owned_guns.has(picked),"nearby gun enters inventory")
		_select_wheel_weapon("Gun:"+str(picked));check(sandbox.equipped=="Gun" and weapon_idx==picked,"owned gun selected")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
