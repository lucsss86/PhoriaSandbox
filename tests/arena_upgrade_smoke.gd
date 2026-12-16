extends "res://scripts/studio.gd"
const Combat=preload("res://scripts/team_fighters.gd")
var ticks:int=0
var failures:int=0
var archer:int=-1
var sheriff:int=-1
var sword:int=-1
var fighter:int=-1
var test_foe:int=-1
var arrow_seen:bool=false
var arrow_retired:bool=false
var jumper:int=-1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Showcase plaza");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	archer=sandbox.spawn("Archer",Vector3(-4,0,0),"Average",1)
	sheriff=sandbox.spawn("Sheriff",Vector3(4,0,0),"Average",1)
	sword=sandbox.spawn("Swordsman",Vector3(-1,0,0),"Average",1)
	fighter=sandbox.spawn("Fighter",Vector3(1,0,0),"Average",1)
	test_foe=sandbox.spawn("Homer",Vector3(0,0,-5),"Average",2)
	jumper=sandbox.spawn("Fighter",Vector3(0,0,4),"Average",1)
	_box_static(Vector3(0,0.20,3.1),Vector3(1.0,0.4,0.65),_material(Color.GRAY),true)
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if test_foe<0:return
	ticks+=1
	var brain=sandbox.brain
	if ticks==90:
		check(Combat.try_hop(brain,jumper,sandbox.brains[jumper],runtime.center(jumper),Vector3(0,1,0)),"Native hop requested at low obstacle")
		check(Combat.PROFILES.has("Archer") and brain.physical(archer),"Archer registered")
		check(is_instance_valid(Combat.weapon_body(self,archer,20)),"Archer holds bow")
		check(is_instance_valid(agents[sheriff].get("role_hat")),"Sheriff hat")
		var gun:RigidBody3D=agents[sheriff].get("held_weapon_visual")
		check(is_instance_valid(gun) and gun.get_child(1).model=="revolver","Sheriff revolver visual")
		check(Combat.start_bow(brain,archer,test_foe),"Bow draw starts")
		check(Combat.start_attack(brain,sword,test_foe,"Swordsman",20,"chop"),"Sword chop starts")
		check(Combat.start_attack(brain,fighter,test_foe,"Fighter",6,"kick"),"Fighter kick starts")
		var f:PackedFloat32Array=runtime.part_frames(sheriff)
		sandbox.brains[sheriff]["sheriff_rounds"]=0
		check(brain._sheriff_reload(sheriff,f,runtime.center(test_foe)),"Sheriff reload gates fire")
		sandbox.brains[sheriff]["sheriff_reload_until"]=brain.time-0.01
		check(not brain._sheriff_reload(sheriff,f,runtime.center(test_foe)) and int(sandbox.brains[sheriff].sheriff_rounds)==6,"Reload restores rounds")
		sandbox.brains[sheriff]["sheriff_rounds"]=0
		check(not brain._shoot_ray(sheriff,int(sandbox.role_weapon[sheriff]),f),"Empty Sheriff cannot fire")
	if ticks>90 and ticks<250:
		if not brain.arena_arrows.live.is_empty():arrow_seen=true
		if arrow_seen and brain.arena_arrows.live.is_empty():arrow_retired=true
	if ticks==250:
		check(arrow_seen,"Arrow launched by draw")
		check(arrow_retired,"Arrow retired on contact or expiry")
		check(not brain.actions.has(archer),"Bow action cleaned up")
		check(brain.arena_arrows.live.size()<=brain.arena_arrows.LIMIT,"Projectile cap")
		print("RESULT ",failures," failures")
		get_tree().quit(1 if failures else 0)
