extends "res://scripts/studio.gd"
const Combat=preload("res://scripts/team_fighters.gd")
var ticks:=0
var failures:=0
var sword:=-1
var kicker:=-1
var guard:=-1
var test_target:=-1
var armed:bool=false
var torso_peak:=0.0
var kicking_peak:=0.0
var stance_peak:=0.0
var guard_peak:=0.0
var dev_seen:=false
var priority_seen:=false
var sword_arm_peak:=0.0
var after_shot:=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Room");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	sword=sandbox.spawn("Swordsman",Vector3(-3,0,0),"Average",1)
	kicker=sandbox.spawn("Fighter",Vector3(0,0,0),"Average",1)
	guard=sandbox.spawn("Swordsman",Vector3(3,0,0),"Average",1)
	test_target=sandbox.spawn("Homer",Vector3(0,0,-4),"Average",2)
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if test_target<0:return
	ticks+=1
	if ticks==90:
		check(Combat.start_attack(sandbox.brain,sword,test_target,"Swordsman",20,"reverse slash"),"reverse slash starts")
		check(Combat.start_attack(sandbox.brain,kicker,test_target,"Fighter",6,"kick"),"kick starts")
		check(Combat.start_attack(sandbox.brain,guard,test_target,"Swordsman",20,"guard"),"guard starts")
		armed=true
	if armed and ticks<112:
		var s:PackedFloat32Array=runtime.stable_status(sword)
		var sw:PackedFloat32Array=runtime.stable_weights(sword)
		var kw:PackedFloat32Array=runtime.stable_weights(kicker)
		var gs:PackedFloat32Array=runtime.stable_status(guard)
		if s.size()==8:dev_seen=dev_seen or (s[1]==2.0 and s[3]>0.0)
		if sw.size()==21:
			for i in range(7,11):torso_peak=maxf(torso_peak,sw[i])
			for i in range(17,21):sword_arm_peak=maxf(sword_arm_peak,sw[i])
		if kw.size()==21:
			for i in [4,5,6]:kicking_peak=maxf(kicking_peak,kw[i])
			for i in [1,2,3]:stance_peak=maxf(stance_peak,kw[i])
		if gs.size()==8:
			priority_seen=priority_seen or gs[1]==1.0
			if gs[1]==1.0:guard_peak=maxf(guard_peak,gs[4])
	if ticks==111:
		check(dev_seen and sword_arm_peak>0.1,"Developer mode drives arm")
		check(torso_peak>0.01,"Developer mode drives spine")
		check(kicking_peak>0.01,"kick drives swing leg through PSAnimateStable")
		check(stance_peak<0.0001,"stance leg has no animation override")
		check(priority_seen and guard_peak>0.0,"BalancerPriority guard mode drives muscles")
		print("WEIGHTS spine ",torso_peak," swing_leg ",kicking_peak," stance ",stance_peak," guard ",guard_peak)
		var f:PackedFloat32Array=runtime.part_frames(sword)
		var at:Vector3=sandbox.brain._p(f,10)
		check(runtime.shot(sword,10,at,Vector3(1,0,0),20.0)>=0,"native reaction requested mid-animation")
	if ticks>111 and ticks<=118:
		var s:PackedFloat32Array=runtime.stable_status(sword)
		if s.size()==8 and s[4]<0.001:after_shot=true
	if ticks==118:
		check(after_shot,"native reaction suppresses voluntary animation")
	if ticks==160:
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
