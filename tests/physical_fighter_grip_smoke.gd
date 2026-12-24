extends "res://scripts/studio.gd"
var ticks:=0
var failures:=0
var lancer:=-1
var sword:=-1
var ninja:=-1
var start_grip:=Vector3.ZERO
var body:RigidBody3D
var peak_error:=0.0
var swing_seen:=false
var max_weight:=0.0
var player_weapon:RigidBody3D
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,name:String)->void:
	print("CHECK ",name," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Room");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	lancer=sandbox.spawn("Lancer",Vector3(0,0,0),"Average",1)
	sword=sandbox.spawn("Homer",Vector3(-0.12,0,-1.32),"Average",2)
	ninja=sandbox.spawn("Ninja",Vector3(3,0,0),"Average",1)
	body=agents[lancer].team_weapon
	check(not body.freeze and body.collision_layer==8 and body.get_child_count()>=3,"live compound rigid weapon")
	check(is_instance_valid(agents[ninja].team_weapon_left),"dual daggers")
	start_grip=body.global_position
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if lancer<0:return
	ticks+=1
	if ticks<120 and is_instance_valid(body) and body.has_meta("physical_grip"):
		var f:PackedFloat32Array=runtime.part_frames(lancer)
		peak_error=maxf(peak_error,body.global_position.distance_to(sandbox.brain._p(f,20)))
	if ticks==90:
		check(body.has_meta("physical_grip") and body.global_position.distance_to(sandbox.brain._p(runtime.part_frames(lancer),20))<0.30,"physical grip tracks palm")
		print("GRIP peak ",peak_error," current ",body.global_position.distance_to(sandbox.brain._p(runtime.part_frames(lancer),20)))
		sandbox.ai_enabled=true
	if ticks>90 and sandbox.brain.actions.has(lancer):
		swing_seen=true
		var status:PackedFloat32Array=runtime.stable_status(lancer)
		if status.size()==8:max_weight=maxf(max_weight,status[4])
	if ticks==240:
		check(swing_seen,"lancer attack action observed")
		check(max_weight>0.01,"attack muscles survive network lock")
		print("ANIM weight ",max_weight)
		print("BATTLE health ",agents[lancer].health," ",agents[sword].health)
		check(agents[sword].health<200.0,"physical blade contact reduced target health")
		sandbox.ai_enabled=false
		for id in agents.keys():selected=id;_remove_homer()
		_set_session(2);sandbox.equip_fighter("Ninja")
		check(is_instance_valid(agents[sandbox.hero].get("team_weapon_left")),"player ninja loadout")
	if ticks==320:
		sandbox.equip_fighter("Lancer")
		player_weapon=agents[sandbox.hero].get("team_weapon")
		check(is_instance_valid(player_weapon),"player lancer loadout")
	if ticks==390:
		print("PLAYER alive ",sandbox._alive(sandbox.hero)," blocked ",sandbox.brain.blocked(sandbox.hero)," supported ",recovery.feet_supported(sandbox.hero)," balanced ",runtime.is_balancing(sandbox.hero)," fallen ",runtime.is_fallen(sandbox.hero)," equipped ",sandbox.equipped)
		sandbox.player_attack(false)
		check(sandbox.brain.actions.has(sandbox.hero),"standing player attack starts")
	if ticks==450:
		var held:RigidBody3D=player_weapon
		sandbox.drop_held_weapons(sandbox.hero)
		check(is_instance_valid(held) and not held.freeze and held.collision_layer==1 and props.has(held),"dropped weapon stays physical")
		sandbox.equip_fighter("Sheriff")
	if ticks==480:
		var gun:RigidBody3D=agents[sandbox.hero].get("held_weapon_visual")
		check(is_instance_valid(gun) and gun.has_meta("physical_grip") and not gun.freeze,"player sheriff physical firearm")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
