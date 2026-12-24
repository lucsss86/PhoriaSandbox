extends "res://scripts/studio.gd"
var ticks:=0
var m:=-1
var victim:=-1
var attacks:=0
var hits:=0
var preserved:=0
var damage_from_monster:=0
var active_shots:=0
var before_hp:=520.0
var victim_hp:=200.0
var reaction_frames:=0
var failed:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	m=monsters.spawn("Mutated Homer",Vector3.ZERO);victim=sandbox.spawn("Homer",Vector3(0,0,-1.8))
	running=true;sandbox.ai_enabled=true
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failed+=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if m<0:return
	ticks+=1
	if agents[victim].health<victim_hp and int(sandbox.brains[victim].get("last_attacker",-1))==m:damage_from_monster+=1
	victim_hp=agents[victim].health
	if sandbox.brain.actions.has(m) and sandbox.brain.actions[m].kind=="Punch":
		attacks+=1
		if bool(sandbox.brain.actions[m].hit):hits+=1
		if active_shots<5 and ticks%10==0:
			var f:PackedFloat32Array=runtime.part_frames(m)
			var p:Vector3=sandbox.brain._p(f,10)
			# Use real studio shot path, with ray aimed along chest axis from beside mutant.
			tool="Shoot";weapon_idx=sandbox._find_weapon("pistol")
			_pick_pointer(p+Vector3.RIGHT*1.8,Vector3.LEFT)
			if agents[m].health<before_hp:
				active_shots+=1;before_hp=agents[m].health
				if sandbox.brain.actions.has(m) and sandbox.brain.actions[m].kind=="Punch" and not recovery.shot_locked(m):preserved+=1
	if ticks==430:
		check(active_shots>0,"real tool shots hit during active monster punches")
		check(agents[m].health<520.0 and agents[m].health>0.0,"monster health decreases but remains alive")
		check(attacks>15 and preserved==active_shots,"monster keeps attack action through each successful shot")
		check(damage_from_monster>0 and agents[victim].health<200.0,"monster lands damage")
		if agents[m].health>0.0:
			var f:PackedFloat32Array=runtime.part_frames(m);recovery.shot_interrupt(m);runtime.shot(m,10,sandbox.brain._p(f,10),Vector3.RIGHT,5.0)
	if ticks>430 and recovery.shot_locked(m) and sandbox.brains[m].state=="Relentless attack":reaction_frames+=1
	if ticks==520:
		check(reaction_frames>0,"monster keeps attack intent during native shot task")
		print("TRACE shots ",active_shots," attack frames ",attacks," contacts ",hits," reaction frames ",reaction_frames," hp ",agents[m].health," victim ",agents[victim].health)
		print("RESULT ",failed," failures");get_tree().quit(1 if failed else 0)
