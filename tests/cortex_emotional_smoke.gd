extends "res://scripts/studio.gd"
var failures:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("run_test")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func reset_scene()->void:
	running=false
	for id in agents.keys():selected=id;_remove_homer()
	sandbox.brain.cortex.clear()
func run_test()->void:
	_set_stage("Empty");_set_session(0);reset_scene();sandbox.ai_enabled=true
	var b=sandbox.brain;var c=b.cortex;var living=b.living
	b.rng.seed=20261211
	var t:int=sandbox.spawn("Smart Terrorist",Vector3(0,0,0));var bomber:int=sandbox.spawn("Smart Bomber",Vector3(0,0,2))
	var criminal:int=sandbox.spawn("Smart Criminal",Vector3(-2,0,0));var officer:int=sandbox.spawn("Smart Cop",Vector3(2.5,0,0))
	check(living.has(t) and living.has(bomber) and living.has(criminal) and living.is_officer(officer),"all requested roles registered")
	check(living.conflict_profile("Bomber")==living.conflict_profile("Terrorist") and living.conflict_profile("Criminal").x>living.conflict_profile("Terrorist").y,"aggressive roles have shorter encounter cadence")
	var counts:Dictionary={};var actual:Dictionary={}
	for id in [t,bomber,criminal]:
		counts[id]=0;actual[id]=0
		for i in range(24):
			living.profiles[id]["next_role_conflict"]=b.time
			if living._role_conflict(id,sandbox.brains[id],runtime.center(id)):
				counts[id]+=1
				if b.actions.has(id):
					if b.actions[id].kind=="Gun aim":actual[id]+=1
					b.finish(id)
	check(counts[t]>counts[criminal] and counts[bomber]>counts[criminal],"role encounter rates diverge: "+str(counts))
	check(actual[t]>actual[criminal] and actual[bomber]>actual[criminal],"armed encounter choices differ: "+str(actual))
	living.auto_incidents=false;living.profiles[t]["next_role_conflict"]=b.time
	check(not living._role_conflict(t,sandbox.brains[t],runtime.center(t)),"auto incidents toggle still respected")
	living.auto_incidents=true
	reset_scene()
	var hero:int=sandbox.spawn("Controlled Homer",Vector3(0,0,2))
	var victim:int=sandbox.spawn("Smart Civilian",Vector3(0,0,0),"Average",1)
	var mourner:int=sandbox.spawn("Smart Civilian",Vector3(.75,0,0),"Average",1)
	var helper:int=sandbox.spawn("Smart Cop",Vector3(1.45,0,0),"Average",1)
	b.relationships[b._pair(mourner,victim)]=.9
	b.relationships[b._pair(helper,mourner)]=.5
	b._personality(mourner).empathy=.95;b._personality(mourner).courage=.8
	b._personality(helper).empathy=.95;b._personality(helper).courage=.8
	b._personality(victim).courage=.45
	check(c.social.companion(mourner,victim),"companion relationship recognized")
	# Real gameplay ray, native shot, and synchronously recorded pain.
	sandbox.equipped="Gun";weapon_idx=sandbox._find_weapon("pistol")
	var f:PackedFloat32Array=runtime.part_frames(hero);var vf:PackedFloat32Array=runtime.part_frames(victim)
	var at:Vector3=b._p(vf,10);var aim:Vector3=(at-b._p(f,20)).normalized()
	var fired:bool=b._shoot_ray(hero,weapon_idx,f,aim)
	check(fired and float(agents[victim].health)<200.0,"actual shot hits native actor")
	check(float(c.mind(victim).get("pain",0.0))>0.0 and c.mind(victim).history.size()>0,"pain expressed within confirmed shot call")
	check(c.mind(mourner).has("incident") and c.mind(mourner).last.length()>0,"companion hurt dialogue")
	check(c.mind(victim).get("pain_speech_until",0.0)>c.clock,"pain line temporarily prioritized")
	b.finalize_death(victim)
	c.social.witness(victim,hero,runtime.center(victim),true)
	check(sandbox.brains[mourner].has("grief"),"bonded witness grieves")
	var mb:Dictionary=sandbox.brains[mourner];var hb:Dictionary=sandbox.brains[helper]
	var g:Dictionary=mb.get("grief",{})
	check(bool(g.get("denial",false)),"strong attachment can enter denial")
	if not g.is_empty():
		mb.erase("danger_response");mb.erase("corpse");mb.erase("aid")
		g.phase="Mourn";g.started=b.time-2.0
		b.emotions.decide(mourner,mb,runtime.center(mourner))
		check(g.phase=="Denial","mourning transitions into denial")
		g.started=b.time-1.4
		b.emotions.tick(mourner,1.0/60.0)
		check(b.emotions.owns(mourner),"native stable physical kneeling drive accepts pose")
		hb.erase("grief");hb.erase("aid");hb.erase("corpse");hb.erase("danger_response");hb.fear=0.0
		b.emotions.release(helper)
		check(b.emotions._comfort_decide(helper,hb,runtime.center(helper)),"officer chooses to comfort grieving peer")
		check(hb.has("comfort_pull") and hb.comfort_pull.peer==mourner,"helper records correct grieving NPC")
		if hb.has("comfort_pull"):
			hb.comfort_pull.phase="Reach"
			check(b.emotions._comfort_pose(helper,hb,1.0/60.0),"physical helper reaches toward companion")
		check(not sandbox._alive(victim) and float(agents[victim].health)==0.0,"grief gestures never resurrect casualty")
	# Exercise ordinary native loop without forcing another scenario or touching SDK.
	running=true
	for i in range(90):await get_tree().physics_frame
	check(not sandbox._alive(victim),"native death remains intact after live simulation")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
