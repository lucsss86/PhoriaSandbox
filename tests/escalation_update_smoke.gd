extends "res://scripts/studio.gd"
var failures:=0
var elapsed:=0.0
var phase:=0
var officer:=-1
var subject:=-1
var hero_id:=-1
var initial_gap:=0.0
var aim_seen:=false
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room");_set_session(5)
	hero_id=sandbox.hero
	for id in agents.keys():
		if id!=hero_id:selected=id;_remove_homer()
	officer=sandbox.spawn("Smart Cop",Vector3(0,0,-3.5))
	sandbox.ai_enabled=false;sandbox.brain.living.auto_incidents=false
	selected=hero_id;_set_tool("Hero shoot");phase=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if phase==0:return
	elapsed+=dt
	var br=sandbox.brain;var l=br.living
	if phase==1 and elapsed>1.0 and (not br.blocked(officer) or elapsed>8.0):
		initial_gap=runtime.center(officer).distance_to(runtime.center(hero_id))
		check(br._gun(officer,hero_id,true),"officer starts actual challenge")
		if br.actions.has(officer):br.actions[officer].duration=5.0
		phase=2;elapsed=0.0
	elif phase==2:
		var a:Dictionary=br.actions.get(officer,{})
		if bool(a.get("aim_raised",false)):aim_seen=true
		if (aim_seen and elapsed>1.5 and a.get("kind","")=="Threaten") or elapsed>4.5:
			check(aim_seen,"physical weapon raised")
			check(runtime.center(officer).distance_to(runtime.center(hero_id))<initial_gap-.15,"officer approaches while aiming")
			# Shoot away from the officer; the real ray shot event, not a fake damage record.
			var f:PackedFloat32Array=runtime.part_frames(hero_id)
			check(br._shoot_ray(hero_id,sandbox._find_weapon("pistol"),f,Vector3.UP),"player shot emitted")
			check(br.actions.get(officer,{}).get("kind","")=="Gun aim","existing challenge escalated by missed shot")
			check(int(l.profiles[officer].get("combat_target",-1))==hero_id,"officer retains hostile target")
			# Exercise native lock and simulated injury ledger notification independently.
			br.finish(officer);recovery.shot_interrupt(officer)
			l.observe_damage(officer,hero_id,runtime.center(officer),8.0,false)
			check(recovery.shot_locked(officer) and int(l.profiles[officer].get("combat_target",-1))==hero_id,"combat intent survives reaction lock")
			phase=3;elapsed=0.0
	elif phase==3 and elapsed>.8 and (not br.blocked(officer) or elapsed>8.0):
		check(not recovery.shot_locked(officer),"native lock settles normally")
		br._decide(officer)
		check(br.actions.get(officer,{}).get("target",-1)==hero_id,"officer reacquires target after recovery")
		var before:float=float(agents[officer].health)
		var impact:Vector3=br._p(runtime.part_frames(officer),10)
		check(br._armed_light_hit(officer,hero_id,sandbox._find_weapon("pistol"),10,impact,Vector3.FORWARD),"balanced light impact accepted")
		check(float(agents[officer].health)<before and br.actions.has(officer) and not recovery.shot_locked(officer),"light impact retains live aiming action and health damage")
		br.finish(officer)
		for id in agents.keys():
			if id!=hero_id:selected=id;_remove_homer()
		subject=sandbox.spawn("Smart Bandit",Vector3(0,0,-3.0));l.profiles[subject].courage=.9
		phase=4;elapsed=0.0
	elif phase==4 and elapsed>.9 and (not br.blocked(subject) or elapsed>8.0):
		sandbox.ai_enabled=true;br.threats.aim(subject,hero_id);sandbox.ai_enabled=false
		br._decide(subject)
		check(br.actions.get(subject,{}).get("kind","")=="Gun aim","armed high-courage bandit chooses active firing")
		selected=subject;_remove_homer()
		subject=sandbox.spawn("Smart Terrorist",Vector3(0,0,-3.0));l.profiles[subject].courage=.2
		phase=5;elapsed=0.0
	elif phase==5 and elapsed>.9 and (not br.blocked(subject) or elapsed>8.0):
		sandbox.ai_enabled=true;br.threats.aim(subject,hero_id);sandbox.ai_enabled=false
		br._decide(subject)
		check(br.actions.get(subject,{}).get("kind","")=="Gun aim","aggressive role chooses active firing")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0);phase=0
