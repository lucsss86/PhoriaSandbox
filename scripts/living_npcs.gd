extends RefCounted
## Opt-in NPC layer: bounded incident ledger, individual utility choices, and experience.
## Fictional game events only; all movement, combat and reactions reuse the existing solver.
const Motion=preload("res://scripts/living_npc_motion.gd")
const Vehicles=preload("res://scripts/living_npc_vehicle.gd")
const ROLES=["Civilian","Bandit","Cop","SWAT","Criminal","Terrorist","Bomber"]
const OFFICERS=["Cop","SWAT"]
const HOSTILES=["Bandit","Criminal","Terrorist","Bomber"]
const LEARN_PATH="user://living_homer_learning.json"
var brain
var host
var sandbox
var motion
var vehicles
var profiles:Dictionary={}
var incidents:Array=[]
var pending:Array=[]
var assistance_reports:Array=[]
var standoffs:Dictionary={}
var shared_learning:Dictionary={}
var next_event:=1
var next_housekeeping:=0.0
var next_save:=0.0
var enabled:=true
var auto_incidents:=true
var learning:=true
func _init(owner)->void:
	brain=owner;host=owner.host;sandbox=owner.sandbox;motion=Motion.new(owner);vehicles=Vehicles.new(self)
	if FileAccess.file_exists(LEARN_PATH):
		var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(LEARN_PATH))
		if raw is Dictionary:shared_learning=raw
func has(id:int)->bool:return profiles.has(id)
func register(id:int,role:String)->void:
	var r:RandomNumberGenerator=brain.rng
	var officer:bool=role in OFFICERS
	var aggressive:bool=role in HOSTILES
	var p:Dictionary={"role":role,"courage":clampf(r.randf_range(0.16,0.88)+(0.18 if officer else 0.0),0.05,0.98),"empathy":r.randf_range(0.18,0.94),"expressiveness":r.randf_range(0.22,0.95),"curiosity":r.randf_range(0.15,0.90),"sociability":r.randf_range(0.14,0.90),"aggression":r.randf_range(0.52,0.92) if aggressive else r.randf_range(0.02,0.36),"gait":r.randf_range(0.84,1.12),"skills":{},"goal":"","until":0.0,"next_social":brain.time+r.randf_range(1.5,4.0),"next_mischief":brain.time+r.randf_range(8.0,18.0),"next_perception":brain.time,"last_position":host.runtime.center(id),"last_health":float(host.agents[id].health),"last_sample":brain.time,"stuck":0.0,"incident":-1,"cover":Vector3.INF,"reported":[]}
	if role in ["Terrorist","Bomber"]:
		p.aggression=r.randf_range(.96,1.0);p.courage=r.randf_range(.70,.98)
		p.next_mischief=brain.time+r.randf_range(1.0,3.0)
	elif role=="Criminal":p.next_mischief=brain.time+r.randf_range(16.0,30.0)
	profiles[id]=p
	sandbox.brains[id]["temperament"]={"courage":p.courage,"empathy":p.empathy,"expressiveness":p.expressiveness}
	host.agents[id]["smart_role"]=role
func clear()->void:
	save();vehicles.clear();profiles.clear();incidents.clear();pending.clear();assistance_reports.clear();standoffs.clear();motion.clear();next_event=1;next_housekeeping=0.0;next_save=0.0
func forget(id:int)->void:
	vehicles.forget(id);end_standoff(id);profiles.erase(id);motion.forget(id)
	for captor in standoffs.keys():
		if int(standoffs[captor].victim)==id:end_standoff(captor)
	for e in incidents:
		e.assigned.erase(id)
		if e.suspect==id:e.suspect=-1
	for e in pending:
		if e.witness==id:e.cancel=true
func save()->void:
	if not learning:return
	var f:=FileAccess.open(LEARN_PATH,FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(shared_learning))
func learn(id:int,kind:String,reward:float)->void:
	if not learning or not has(id):return
	var p:Dictionary=profiles[id];var s:Dictionary=p.skills
	s[kind]=clampf(lerpf(float(s.get(kind,0.5)),clampf(reward,0.0,1.0),0.18),0.02,0.98)
	var role:Dictionary=shared_learning.get(p.role,{})
	role[kind]=lerpf(float(role.get(kind,0.5)),float(s[kind]),0.06);shared_learning[p.role]=role
func skill(id:int,kind:String)->float:
	var p:Dictionary=profiles[id]
	return float(p.skills.get(kind,shared_learning.get(p.role,{}).get(kind,0.5)))
func summary(id:int)->String:
	if not has(id):return "Select a Smart NPC."
	var p:Dictionary=profiles[id]
	return "%s · %s\nCourage %.0f%% | Empathy %.0f%% | Curiosity %.0f%%\nGait %.2f · Incident %s\nExperience: %s"%[p.role,sandbox.brains[id].get("state","Idle"),p.courage*100,p.empathy*100,p.curiosity*100,p.gait,str(p.incident),str(p.skills)]
func is_officer(id:int)->bool:return has(id) and profiles[id].role in OFFICERS
func role(id:int)->String:return str(profiles.get(id,{}).get("role",sandbox.roles.get(id,"Homer")))
func _flat(v:Vector3)->Vector3:return Vector3(v.x,0,v.z)
func _visible(a:Vector3,b:Vector3)->bool:return sandbox._visible(a+Vector3.UP*0.25,b+Vector3.UP*0.25)
func _safe_floor(p:Vector3)->bool:
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.2,p-Vector3.UP*1.8))
	return not hit.is_empty() and Vector3(hit.normal).y>0.65
func _report(witness:int,suspect:int,victim:int,point:Vector3,severity:int)->void:
	if not enabled or not point.is_finite():return
	if suspect>=0 and not host.agents.has(suspect):suspect=-1
	for e in incidents:
		if not bool(e.closed) and int(e.suspect)==suspect and Vector3(e.point).distance_to(point)<5.0 and brain.time-float(e.last)<10.0:
			e.severity=maxi(int(e.severity),severity);e.last=brain.time;e.point=point
			if not e.witnesses.has(witness):e.witnesses.append(witness)
			return
	if incidents.size()>=24:incidents.pop_front()
	incidents.append({"id":next_event,"suspect":suspect,"victim":victim,"point":point,"severity":severity,"last":brain.time,"closed":false,"assigned":[],"witnesses":[witness]});next_event+=1
func report_assistance(officer:int,victim:int,point:Vector3)->void:
	# Separate casualty status from the crime assignment queue, so the reporting
	# officer can complete the check and resume their original duties.
	if assistance_reports.size()>=32:assistance_reports.pop_front()
	assistance_reports.append({"reporter":officer,"victim":victim,"point":point,"time":brain.time,"status":"Assistance requested"})
	brain.remember(officer,"Reported casualty to dispatch",victim,"sad",.4,point)
func observe_damage(victim:int,source:int,point:Vector3,amount:float,severe:bool)->void:
	if not enabled or source<0 or not host.agents.has(source) or source==victim:return
	if has(victim) and role(victim) in (OFFICERS+HOSTILES) and brain._firearm(victim):
		profiles[victim]["combat_target"]=source;profiles[victim]["combat_until"]=brain.time+12.0
	if is_officer(source) and role(victim) in HOSTILES:return
	if has(victim):learn(victim,"danger",0.0)
	if has(source):learn(source,"interaction",0.75)
	var level:int=3 if severe else (2 if amount>=12.0 else 1)
	witness_event(victim,source,point,level)
func witness_event(victim:int,source:int,point:Vector3,level:int)->void:
	if not enabled or source<0 or not host.agents.has(source):return
	if has(source) and role(source) in HOSTILES:
		if brain.time>=float(profiles[source].get("own_incident_until",0.0)):profiles[source].erase("encounter_choice")
		profiles[source]["own_incident_until"]=brain.time+25.0
		profiles[source]["own_victim"]=victim
	for id in profiles:
		if id==source or not sandbox._alive(id):continue
		var own:Vector3=host.runtime.center(id)
		if own.distance_squared_to(point)>100.0 or not _visible(own,point):continue
		# The witness may know only the location, not the actor behind an obstruction.
		var known:int=source if _visible(own,host.runtime.center(source)) else -1
		var b:Dictionary=sandbox.brains[id]
		if is_officer(id):_report(id,known,victim,point,level);continue
		if id!=victim and role(id)=="Civilian":
			b["living_sound"]={"point":point,"source":known,"until":brain.time+5.0}
			b["fear"]=maxf(float(b.get("fear",0.0)),0.65 if level>=3 else 0.35)
		if brain.time<float(b.get("living_report_after",0.0)):continue
		if id!=victim and float(profiles[id].empathy)<0.30:continue
		b["living_report_after"]=brain.time+7.0
		if pending.size()<32:pending.append({"witness":id,"suspect":known,"victim":victim,"point":point,"severity":level,"at":brain.time+brain.rng.randf_range(0.9,2.0),"cancel":false})
		b["living_call_until"]=brain.time+2.2
func hear(origin:Vector3,source:int)->void:
	if not enabled:return
	# A shot is an actual gameplay event, even if it misses every actor.
	for officer in profiles:
		if not is_officer(officer) or not sandbox._alive(officer):continue
		var a:Dictionary=brain.actions.get(officer,{})
		if a.get("kind","") in ["Threaten","Gun aim"] and int(a.get("target",-1))==source:
			profiles[officer]["combat_target"]=source;profiles[officer]["combat_until"]=brain.time+12.0
			a.kind="Gun aim";a.duration=maxf(float(a.duration),float(a.t)+4.0)
			_report(officer,source,-1,origin,3)
	for id in profiles:
		if id==source or not sandbox._alive(id):continue
		var p:Vector3=host.runtime.center(id)
		if p.distance_squared_to(origin)>225.0:continue
		if brain.cortex.social.active_participant(id,source):continue
		var visible:bool=_visible(p,origin)
		var b:Dictionary=sandbox.brains[id];b["living_sound"]={"point":origin,"source":source if visible else -1,"until":brain.time+5.0}
		if is_officer(id) and not is_officer(source) and brain.time>=float(b.get("living_sound_report",0.0)):
			b["living_sound_report"]=brain.time+4.0
			var known:int=source if sandbox._alive(source) and visible else -1
			_report(id,known,-1,origin,2)
func begin_standoff(id:int,victim:int)->bool:
	if not has(id) or not sandbox._alive(victim) or standoffs.has(id) or brain.actions.has(id):return false
	if not role(id) in HOSTILES or role(victim)!="Civilian":return false
	brain.gesture(id,"Grapple hold",victim)
	if not brain.actions.has(id) or brain.actions[id].kind!="Grapple hold":return false
	brain.actions[id]["standoff"]=true;brain.actions[id].duration=4.0
	standoffs[id]={"victim":victim,"until":brain.time+4.0}
	sandbox.brains[id].state="Fictional hostage encounter"
	if sandbox.brains.has(victim):
		sandbox.brains[victim]["fear"]=1.0;sandbox.brains[victim].state="Frightened / restrained"
		brain.remember(victim,"Restrained",id,"fear",0.8,host.runtime.center(victim))
	witness_event(victim,id,host.runtime.center(victim),3)
	return true
func end_standoff(id:int)->void:
	if not standoffs.has(id):return
	var victim:int=standoffs[id].victim;standoffs.erase(id)
	if sandbox.brains.has(victim):sandbox.brains[victim].state="Released"
func housekeeping()->void:
	if not enabled or brain.time<next_housekeeping:return
	next_housekeeping=brain.time+0.25
	for id in standoffs.keys():
		if not sandbox._alive(id) or not sandbox._alive(standoffs[id].victim) or not brain.actions.has(id):end_standoff(id)
	for i in range(pending.size()-1,-1,-1):
		var e:Dictionary=pending[i]
		if brain.time<float(e.at):continue
		pending.remove_at(i)
		if e.cancel or not sandbox._alive(e.witness):continue
		_report(e.witness,e.suspect,e.victim,e.point,e.severity)
		learn(e.witness,"report",1.0)
	for i in range(incidents.size()-1,-1,-1):
		var e:Dictionary=incidents[i]
		for id in e.assigned.duplicate():
			if not sandbox._alive(id):e.assigned.erase(id)
		if brain.time-float(e.last)>35.0 or (int(e.suspect)>=0 and (not sandbox._alive(e.suspect) or float(sandbox.brains.get(e.suspect,{}).get("arrested_until",0.0))>brain.time)):e.closed=true
		if bool(e.closed) and brain.time-float(e.last)>40.0:incidents.remove_at(i)
	if brain.time>=next_save:next_save=brain.time+20.0;save()
func _event(id:int,p:Vector3)->Dictionary:
	var best:Dictionary={};var value:float=-INF
	for e in incidents:
		if e.closed or e.suspect==id:continue
		if e.assigned.size()>=2 and not e.assigned.has(id):continue
		var score:float=float(e.severity)*4.0-p.distance_to(e.point)*0.24+(3.0 if e.assigned.has(id) else 0.0)
		if score>value:best=e;value=score
	if not best.is_empty() and not best.assigned.has(id):best.assigned.append(id)
	return best
func _cover(p:Vector3,danger:Vector3)->Vector3:
	# Bounded game-world samples. A location only counts as shelter if a collider occludes it.
	var best:=Vector3.INF;var cost:float=INF;var count:=0
	for prop in host.props:
		if not is_instance_valid(prop):continue
		var at:Vector3=prop.global_position
		if p.distance_squared_to(at)>36.0:continue
		var half:Vector3=prop.get_meta("half",Vector3.ZERO)
		if half.y<0.35 or half.length()>4.0:continue
		count+=1
		if count>8:break
		var away:Vector3=_flat(at-danger).normalized()
		if away.length_squared()<0.01:continue
		var q:Vector3=at+away*(maxf(half.x,half.z)+0.7);q.y=p.y
		if not _safe_floor(q) or _visible(q,danger):continue
		if p.distance_squared_to(q)<cost:cost=p.distance_squared_to(q);best=q
	return best
func _go(id:int,b:Dictionary,p:Vector3,goal:Vector3,run:bool,state:String)->void:
	b.state=state;brain._go(id,b,p,goal,run)
	if bool(profiles[id].get("quiet_variant",false)) and not run and state in ["Exploring","Mingling"]:
		b.state="Quiet patrol";b.move=Vector2(b.move)*.72
		expression(b,"Low profile",.4)
func _stop(b:Dictionary,state:String)->void:b.state=state;b.move=Vector2.ZERO;b.run=false
func _near_person(id:int,p:Vector3,roles:Array=[])->int:
	var found:int=-1;var distance:float=5.0
	for other in sandbox.roles:
		if other==id or not sandbox._alive(other) or (not roles.is_empty() and not role(other) in roles):continue
		var at:Vector3=host.runtime.center(other);var d:float=p.distance_to(at)
		if d<distance and _visible(p,at):distance=d;found=other
	return found
func _update_experience(id:int,b:Dictionary,p:Vector3)->void:
	var pr:Dictionary=profiles[id]
	if brain.time-float(pr.last_sample)<1.0:return
	var moved:float=_flat(p-Vector3(pr.last_position)).length()
	if Vector2(b.move).length()>0.35:
		learn(id,"navigation",clampf(moved/0.6,0.0,1.0));pr.stuck=maxf(0.0,float(pr.stuck)+(1.0 if moved<0.12 else -2.0))
		if float(pr.stuck)>2.0:
			brain.exploration.invalidate(id);b["timer"]=brain.time;pr.stuck=0.0
	else:pr.stuck=0.0
	pr.last_position=p;pr.last_sample=brain.time
func expression(b:Dictionary,kind:String,duration:float)->void:
	b["living_expression"]=kind;b["living_expression_until"]=brain.time+duration
func civilian_reaction(id:int,b:Dictionary,pr:Dictionary,p:Vector3,point:Vector3,direct:bool,source:int)->bool:
	# Short emotional lead-in, then a stable choice. Animation ownership stays with the motion graph.
	if brain.time>=float(pr.get("reaction_until",0.0)):
		pr["reaction_until"]=brain.time+3.2
		pr["reaction_start"]=brain.time
		var courage:float=pr.courage;var fear:float=b.get("fear",0.0)
		var pick:float=brain.rng.randf()
		var kind:String="Hands mouth" if pick<.30 else "Hands head" if pick<.58 else "Shock" if pick<.78 else "Shake head"
		if direct:kind="Hands up" if courage<.55 else "Back away"
		elif courage<.30:kind="Tremble"
		pr["reaction_kind"]=kind
		pr["reaction_choice"]="Give up" if direct and courage<.25 else "Back away" if direct and courage<.70 else "Resist" if direct and courage>.78 and fear<.85 else "Flee"
		expression(b,kind,.85+float(pr.expressiveness)*.55)
	var elapsed:float=brain.time-float(pr.get("reaction_start",brain.time))
	var away:Vector3=_flat(p-point).normalized()
	if away.length_squared()<.01:away=Vector3.BACK
	var choice:String=pr.get("reaction_choice","Flee")
	var look_heading:float=atan2(away.x,away.z)
	if elapsed<.85:
		_stop(b,"Witness / "+str(pr.reaction_kind));b.heading=look_heading
		if str(pr.reaction_kind) in ["Hands up","Back away"]:b.move=Vector2(0,-.30)
		return true
	if choice=="Give up":
		if direct:b["danger_response"]["mode"]="Give up"
		_stop(b,"Giving up");b.heading=look_heading;expression(b,"Give up",.65);return true
	if choice=="Back away" and elapsed<1.8:
		_stop(b,"Backing away");b.heading=look_heading;b.move=Vector2(0,-.48);expression(b,"Back away",.6);return true
	if choice=="Resist" and sandbox._alive(source) and p.distance_to(host.runtime.center(source))<1.45:
		_stop(b,"Defensive resistance");melee_choice(id,source,b);return true
	return false
func traffic_reaction(id:int,b:Dictionary,p:Vector3)->bool:
	var pr:Dictionary=profiles[id]
	if brain.time>=float(pr.get("traffic_sample",0.0)):
		pr["traffic_sample"]=brain.time+0.22+float(posmod(id,5))*.025
		var closest:float=INF;var hazard:Dictionary={}
		for prop in host.props:
			if not is_instance_valid(prop) or not prop is VehicleBody3D or prop.freeze:continue
			var delta:Vector3=_flat(p-prop.global_position);var vel:Vector3=_flat(prop.linear_velocity)
			if absf(p.y-prop.global_position.y)>2.0 or delta.length_squared()>144.0 or vel.length_squared()<.64:continue
			var eta:float=delta.dot(vel)/vel.length_squared()
			if eta<0.0 or eta>1.6:continue
			if (delta-vel*eta).length()>1.8 or eta>=closest:continue
			closest=eta;hazard={"point":prop.global_position,"velocity":vel,"until":brain.time+1.15}
		if not hazard.is_empty():pr["traffic"]=hazard
	var danger:Dictionary=pr.get("traffic",{})
	if brain.time>=float(danger.get("until",0.0)):
		if pr.has("traffic_goal"):b.goal=pr.traffic_goal;pr.erase("traffic_goal")
		return false
	if not pr.has("traffic_goal"):pr["traffic_goal"]=b.goal
	var vel:Vector3=danger.velocity;var at:Vector3=danger.point
	var side:Vector3=vel.normalized().cross(Vector3.UP)
	if _flat(p-at).dot(side)<0.0:side=-side
	var goal:Vector3=p+side*2.2
	if not brain.exploration._safe_step(p,side):goal=p-side*2.2
	b["fear"]=maxf(float(b.get("fear",0.0)),.45)
	_go(id,b,p,goal,true,"Avoiding moving vehicle")
	expression(b,"Shock" if float(pr.courage)>.55 else "Hands up",.65)
	return true
func melee_choice(id:int,target:int,b:Dictionary)->bool:
	if not sandbox._alive(target):return false
	var pr:Dictionary=profiles[id];var roll:float=brain.rng.randf()
	if brain.actions.get(target,{}).get("kind","")=="Punch" and roll<.28:
		brain.gesture(id,"Box guard",target)
	elif roll<.22 and float(pr.aggression)>.55 and brain.time>=float(pr.get("next_grapple",0.0)):
		pr["next_grapple"]=brain.time+4.0
		brain.gesture(id,"Grapple hold" if roll<.14 else "Tackle",target)
	elif roll<.35:
		brain.attack(id,target,"Boxing")
	else:brain.attack(id,target,"Punch")
	if not brain.actions.has(id):brain.attack(id,target,"Punch")
	return brain.actions.has(id)
# Abstract sandbox encounter frequencies, not a separate combat or targeting engine.
static func conflict_profile(role_name:String)->Vector3:
	match role_name:
		"Terrorist","Bomber":return Vector3(1.5,4.0,.95)
		"Criminal":return Vector3(20.0,42.0,.20)
		_:return Vector3(12.0,24.0,.35)
func _role_conflict(id:int,b:Dictionary,p:Vector3)->bool:
	if not auto_incidents or not sandbox.ai_enabled or not brain._firearm(id):return false
	var pr:Dictionary=profiles[id];var r:String=pr.role
	if r not in ["Terrorist","Bomber","Criminal"] or brain.time<float(pr.get("next_role_conflict",0.0)):return false
	if brain.threats.surrendering(id) or b.has("grief") or b.has("protect") or b.has("aid"):return false
	var tune:Vector3=conflict_profile(r)
	pr["next_role_conflict"]=brain.time+brain.rng.randf_range(tune.x,tune.y)
	var other:int=_near_person(id,p,["Cop","SWAT","Sheriff"])
	if other<0 or brain.rng.randf()>tune.z:return false
	var challenge:bool=brain.rng.randf()<(.70 if r=="Criminal" else .20)
	if not brain._gun(id,other,challenge):return false
	_stop(b,"Armed encounter" if not challenge else "Threatening")
	return true
func decide(id:int,b:Dictionary,p:Vector3)->bool:
	if not enabled or not has(id):return false
	var pr:Dictionary=profiles[id];var r:String=pr.role
	_update_experience(id,b,p)
	if brain.time<float(b.get("arrested_until",0.0)):_stop(b,"Detained");return true
	# AI controller chips remain an explicit override in the parent brain.
	var combat_target:int=int(pr.get("combat_target",-1))
	if brain.time<float(pr.get("combat_until",0.0)) and sandbox._alive(combat_target) and brain._firearm(id):
		var at:Vector3=host.runtime.center(combat_target)
		if _visible(p,at) and p.distance_to(at)<12.0:
			_stop(b,"Resuming armed encounter");brain._gun(id,combat_target,is_officer(id) and brain.threats.surrendering(combat_target));return true
	var threat:Dictionary=b.get("danger_response",{})
	var direct:bool=not threat.is_empty() and bool(threat.get("direct",false)) and brain.time<float(threat.get("until",0.0))
	var sound:Dictionary=b.get("living_sound",{})
	var danger:bool=not threat.is_empty() and brain.time<float(threat.get("until",0.0)) or brain.time<float(sound.get("until",0.0))
	var danger_point:Vector3=threat.get("point",sound.get("point",p))
	var source:int=int(threat.get("source",sound.get("source",-1)))
	if direct and sandbox._alive(source) and is_officer(id):
		_stop(b,"Officer responding to threat");b.heading=atan2(p.x-danger_point.x,p.z-danger_point.z)
		if brain._firearm(id):
			if brain._gun(id,source,true):b.state="Officer raising weapon"
		return true
	if direct and sandbox._alive(source) and r in ["Terrorist","Bomber"] and role(source) in ["Cop","SWAT","Sheriff"] and brain._firearm(id) and not bool(threat.get("forced",false)):
		threat.mode="Resist";_stop(b,"Armed encounter");brain._gun(id,source);return true
	if direct and sandbox._alive(source) and r in HOSTILES and not is_officer(source):
		var choice:String=str(pr.get("direct_choice",""))
		if int(pr.get("direct_source",-1))!=source or brain.time>=float(pr.get("direct_until",0.0)):
			choice="Hands up" if not brain._firearm(id) or (r!="Terrorist" and float(pr.courage)<.55) else "Resist"
			pr["direct_choice"]=choice;pr["direct_source"]=source;pr["direct_until"]=brain.time+5.0
		threat.mode=choice;b.heading=atan2(p.x-danger_point.x,p.z-danger_point.z)
		_stop(b,"Surrendering" if choice=="Hands up" else "Armed encounter")
		if choice=="Hands up":expression(b,"Hands up",.8)
		else:brain._gun(id,source,r not in ["Bandit","Terrorist"])
		return true
	if r=="Civilian" and not direct and traffic_reaction(id,b,p):pr.erase("bench");return true
	if danger:pr.erase("bench")
	# A perpetrator knows its own fictional incident; it must not behave as an uninvolved witness.
	if r in HOSTILES and direct and is_officer(source) and brain.time<float(pr.get("own_incident_until",0.0)):
		var mode:String=str(pr.get("encounter_choice",""))
		if mode=="":
			mode="Hands up" if float(pr.courage)<.55 or not brain._firearm(id) else "Resist"
			pr["encounter_choice"]=mode
		threat["mode"]=mode
		if mode=="Hands up":
			_stop(b,"Surrendering");expression(b,"Hands up",.8);b.heading=atan2(p.x-danger_point.x,p.z-danger_point.z);return true
		if sandbox._alive(source) and brain._firearm(id):
			_stop(b,"Armed encounter");brain._gun(id,source);return true
	if direct and not is_officer(id) and r!="Civilian":return false
	if danger and r=="Civilian" and civilian_reaction(id,b,pr,p,danger_point,direct,source):return true
	if not direct and _role_conflict(id,b,p):return true
	if is_officer(id):
		var e:Dictionary=_event(id,p)
		if not e.is_empty():
			pr.incident=e.id;var suspect:int=e.suspect
			if sandbox._alive(suspect) and _visible(p,host.runtime.center(suspect)):
				var at:Vector3=host.runtime.center(suspect);var gap:float=p.distance_to(at)
				e.point=at;e.last=brain.time
				brain.focus[id]=suspect
				if standoffs.has(suspect):
					_stop(b,"Standoff / requesting release");brain._look(id,at)
					if gap<5.0 and brain.time>=float(b.get("living_negotiation",0.0)):
						b["living_negotiation"]=brain.time+2.0;brain.gesture(id,"Gesture",suspect)
					return true
				if gap<1.45 and suspect!=sandbox.hero and (int(e.severity)<3 or brain.threats.surrendering(suspect)):
					_stop(b,"Separating fight / detention");brain.gesture(id,"Arrest",suspect);return true
				if int(e.severity)>=2 and not brain.threats.surrendering(suspect) and gap<10.0 and brain._firearm(id):
					_stop(b,"Officer raising weapon");b.heading=atan2(p.x-at.x,p.z-at.z)
					var armed_action:String=str(brain.actions.get(suspect,{}).get("kind",""))
					brain._gun(id,suspect,armed_action!="Gun aim");return true
				if vehicles.request(id,b,p,at):return true
				if gap>1.5:_go(id,b,p,at,gap>4.0 and not brain.threats.surrendering(suspect),"Approaching surrendered suspect" if brain.threats.surrendering(suspect) else "Responding with team");return true
				_stop(b,"Requesting surrender");brain.gesture(id,"Gesture",suspect);return true
			var point:Vector3=e.point
			if vehicles.request(id,b,p,point):return true
			if _flat(point-p).length()>1.2:_go(id,b,p,point,true,"Investigating report");return true
			_stop(b,"Searching incident area");brain._look(id,p+Vector3(sin(brain.time*1.7),0.3,cos(brain.time*1.7))*2.0)
			if brain.time-float(e.last)>7.0:e.closed=true
			return true
		pr.incident=-1
		if brain.emotions._aid_decide(id,b,p):return true
	elif danger:
		var courage:float=pr.courage;var fear:float=float(b.get("fear",0.0))
		if r in HOSTILES and brain.time<float(pr.get("own_incident_until",0.0)) and not direct and source==int(pr.get("own_victim",-2)):
			_stop(b,"Observing");return true
		# Utility comparison: a consistent disposition plus current fear and injury.
		var flee:float=0.5+fear*0.45-courage*0.3
		var hide:float=0.35+fear*0.35+(1.0-courage)*0.18
		var resist:float=courage*0.82+float(pr.aggression)*0.15-fear*0.25
		if brain.time>=float(pr.get("cover_at",0.0)):
			pr.cover=_cover(p,danger_point);pr["cover_at"]=brain.time+1.5
		if Vector3(pr.cover).is_finite():hide+=0.22+skill(id,"shelter")*0.12
		else:hide=-1.0
		if sandbox._alive(source) and source==int(b.get("last_attacker",-1)) and p.distance_to(host.runtime.center(source))<1.5 and resist>flee and resist>hide:
			_stop(b,"Defensive resistance");melee_choice(id,source,b);return true
		if hide>flee and hide>=resist:
			if _flat(p-Vector3(pr.cover)).length()>0.7:_go(id,b,p,pr.cover,true,"Seeking shelter")
			else:_stop(b,"Hiding");expression(b,"Hide",1.0);learn(id,"shelter",1.0)
			brain._look(id,danger_point);return true
		var away:Vector3=_flat(p-danger_point).normalized()
		if away.length_squared()<0.01:away=Vector3.FORWARD
		_go(id,b,p,p+away*4.0,true,"Fleeing danger");return true
	if b.has("grief") or b.has("corpse") or b.has("protect") or b.has("witness") or b.has("aid"):return false
	if r=="Civilian" and brain.emotions._aid_decide(id,b,p):return true
	if r=="Civilian" and sandbox.equipped=="Gun" and sandbox._alive(sandbox.hero):
		var armed:Vector3=host.runtime.center(sandbox.hero)
		if p.distance_squared_to(armed)<36.0 and _visible(p,armed) and float(pr.courage)<0.64:
			var step:Vector3=_flat(p-armed).normalized()
			if step.length_squared()>0.01:_go(id,b,p,p+step*2.5,false,"Uneasy / walking away");return true
	if brain.time<float(b.get("living_call_until",0.0)):
		_stop(b,"Calling for help");brain.gesture(id,"Call for help");return true
	if r in HOSTILES:
		# Low-stakes game mischief and fictional conflict, not a real-world crime planner.
		if auto_incidents and brain.time>=float(pr.next_mischief):
			var tune:Vector3=conflict_profile(r)
			pr.next_mischief=brain.time+brain.rng.randf_range(tune.x,tune.y)
			var other:int=_near_person(id,p,["Civilian","Homer AI","Homer"])
			if other>=0 and float(pr.aggression)>0.65 and p.distance_to(host.runtime.center(other))<1.4:
				_stop(b,"Argument")
				var roll:float=brain.rng.randf()
				if r in ["Terrorist","Bomber"] and brain._firearm(id) and roll<.75:
					if brain._gun(id,other,true):b.state="Threatening";return true
				if r=="Criminal" and roll>.20:
					brain.gesture(id,"Gesture",other);return true
				if roll<0.10 and begin_standoff(id,other):return true
				if roll<0.22 and r in HOSTILES and brain._firearm(id):
					brain._gun(id,other,true)
					if brain.actions.has(id):b.state="Fictional standoff"
				elif roll<0.45:
					melee_choice(id,other,b);b.state="Argument turned into fight"
				else:brain.gesture(id,"Gesture",other)
				return true
			if brain.exploration.decide(id,b,p):return true
	if r in HOSTILES and not brain._firearm(id) and brain.gun_pickup:
		if brain._pickup(id):learn(id,"pickup",1.0)
		elif brain._near_gun(id).is_finite() and float(pr.curiosity)>0.55:
			_go(id,b,p,brain._near_gun(id),false,"Inspecting pickup");return true
	var attacker:int=int(b.get("last_attacker",-1))
	if r in HOSTILES and sandbox._alive(attacker) and _visible(p,host.runtime.center(attacker)) and p.distance_to(host.runtime.center(attacker))<4.0:
		var at:Vector3=host.runtime.center(attacker)
		if p.distance_to(at)<1.4:_stop(b,"Fighting back");melee_choice(id,attacker,b);return true
		_go(id,b,p,at,false,"Confrontation");return true
	if brain.situational_learning and situations_ready(id,b,p):return true
	if float(pr.curiosity)>0.4 and brain.exploration.decide(id,b,p):return true
	if r=="Civilian" and host.city!=null and not danger:
		if pr.has("bench"):
			var idx:int=int(pr.bench)
			if idx>=host.city.benches.size() or brain.time>float(pr.get("bench_until",0.0)):pr.erase("bench")
			else:
				var seat:Dictionary=host.city.benches[idx]
				if _flat(p-Vector3(seat.approach)).length()>0.65:_go(id,b,p,seat.approach,false,"Walking to bench");return true
				_stop(b,"Resting on bench");motion.begin_seat(id,seat);return true
		elif brain.time>=float(pr.get("next_bench",0.0)):
			pr["next_bench"]=brain.time+brain.rng.randf_range(12.0,25.0)
			var best:float=12.0;var pick:int=-1
			for i in range(host.city.benches.size()):
				var distance:float=p.distance_to(host.city.benches[i].approach)
				if distance<best and not profiles.values().any(func(other):return other.get("bench",-1)==i):best=distance;pick=i
			if pick>=0 and brain.rng.randf()<0.6:pr["bench"]=pick;pr["bench_until"]=brain.time+20.0
	if brain.time>=float(pr.next_social):
		pr.next_social=brain.time+brain.rng.randf_range(3.0,7.0)
		var other:int=_near_person(id,p)
		if other>=0 and float(pr.sociability)>0.35 and p.distance_to(host.runtime.center(other))<1.75:
			var gestures:Array=["Wave","Nod","Gesture","Cross arms","Shrug","Reassure"]
			var kind:String=gestures[brain.rng.randi_range(0,gestures.size()-1)]
			var mood:Dictionary=sandbox.brains.get(other,{})
			if float(mood.get("fear",0.0))>0.4 and float(pr.empathy)>0.5:kind="Reassure"
			elif float(mood.get("sadness",0.0))>0.4 and float(pr.empathy)>0.6:kind="Worried"
			elif float(mood.get("joy",0.0))>0.4:kind="Celebrate"
			_stop(b,kind);expression(b,kind,1.5+float(pr.expressiveness)*.8);b.heading=atan2(p.x-host.runtime.center(other).x,p.z-host.runtime.center(other).z);learn(id,"social",0.8);return true
	if brain.time>=float(pr.until) or _flat(p-Vector3(b.goal)).length()<0.5:
		pr.until=brain.time+brain.rng.randf_range(3.0,8.0)
		if brain.rng.randf()<0.28:b.goal=p
		elif host.city!=null and brain.rng.randf()<0.35:
			var nearby:Array=host.city.destinations.filter(func(at):return p.distance_to(at)<45.0)
			b.goal=nearby[brain.rng.randi_range(0,nearby.size()-1)] if not nearby.is_empty() else p
		else:b.goal=Vector3(b.home)+Vector3(brain.rng.randf_range(-4.5,4.5),0,brain.rng.randf_range(-4.5,4.5))
	if _flat(p-Vector3(b.goal)).length()<0.5:_stop(b,"Idle / observing");return true
	_go(id,b,p,b.goal,false,"Patrolling" if is_officer(id) else "Mingling" if r in HOSTILES and _near_person(id,p)>=0 else "Exploring");return true
func situations_ready(id:int,b:Dictionary,p:Vector3)->bool:return brain.situations.observe(id,b,p)
