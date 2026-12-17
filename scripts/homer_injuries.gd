extends RefCounted
## Host injury ledger + opt-in native muscle targets. Never starts/stops ShotTask,
## swaps agents, sets animation transforms, or issues recovery during a native task.
const CAPACITY: Array[float] = [160.0,100.0,80.0,55.0,100.0,80.0,55.0,390.0,390.0,390.0,390.0,85.0,80.0,95.0,80.0,65.0,45.0,95.0,80.0,65.0,45.0]
const Fighters=preload("res://scripts/team_fighters.gd")
const PARENT: Array[int]=[-1,0,1,2,0,4,5,0,7,8,9,10,11,10,13,14,15,10,17,18,19]
var host
var states:Dictionary={}
var pulses:Dictionary={}
var clock:float=0.0
var enabled:bool=true
var dismemberment_enabled:bool=true
func _init(studio)->void:host=studio
func register(id:int)->void:
	states[id]={"hp":PackedFloat32Array(CAPACITY),"cuts":0,"pending":{},"pain":0.0,"point":Vector3.ZERO,"part":-1,"local":Vector3.ZERO,"settled":0.0,"phase":"","elapsed":0.0,"phase_at":0.0,"retry":0.0,"poll":0.0,"fatal":false,"relaxed":false,"guarded":true,"last_vy":0.0,"last_land":-10.0,"bleed_rate":0.0,"bleed_total":0.0}
func forget(id:int)->void:
	states.erase(id);pulses.erase(id)
func health(id:int,part:int)->float:
	if not states.has(id) or part<0 or part>=CAPACITY.size():return 1.0
	return clampf(float(states[id]["hp"][part])/CAPACITY[part],0.0,1.0)
func pain(id:int)->float:return float(states.get(id,{}).get("pain",0.0))
func usable(id:int,part:int)->bool:
	if part<0 or part>=PARENT.size():return false
	var cursor:int=part
	while cursor>=0:
		if health(id,cursor)<=0.12:return false
		cursor=PARENT[cursor]
	return part==0 or not host.runtime.is_severed(id,part)
func mobility(id:int)->float:
	var left:float=minf(health(id,1),minf(health(id,2),health(id,3)))
	var right:float=minf(health(id,4),minf(health(id,5),health(id,6)))
	if left<=0.12 or right<=0.12 or not usable(id,3) or not usable(id,6):return 0.0
	return lerpf(0.40,1.0,minf(left,right))
func owns(id:int)->bool:
	return states.has(id) and str(states[id]["phase"]) in ["Pain curl","Muscle rise","Wound guard","Separation distress","Injured crawl"]
func _native_busy(id:int)->bool:
	return host.runtime.task_running(id) or host.recovery.shot_locked(id) or host.freefall_actors.has(id) or host._awareness_busy(id) or host._native_owns(id) or host.recovery.frozen.has(id) or host.drag_id==id or host.recovery.rising(id) or host.recovery.active(id) or host.recovery.action_states.has(id) or float(host.recovery.native_reaction_hold.get(id,0.0))>0.0
func _ai(id:int)->bool:
	return host.sandbox!=null and host.sandbox.ai_enabled and id!=host.sandbox.hero and host.sandbox.brain.physical(id)
func uses_animated_rise(id:int)->bool:
	# Average rigs can use the existing original Delirium clips. Damaged or
	# custom rigs retain the native muscle recovery route instead of forcing a clip.
	if not host.agents.has(id) or (host.agents[id].get("body","Average")!="Average" and not host.monsters.humanoids.has(id)) or mobility(id)<0.82:return false
	for part in [0,1,2,3,4,5,6,7,8,9,10,11,12]:
		if not usable(id,part):return false
	return host.recovery.clips.has("front") and host.recovery.clips.has("back")
func _other_owner(id:int)->bool:
	if host.sandbox==null:return false
	var b=host.sandbox.brain
	return b.actions.has(id) or b.restrained.has(id) or b.manual_active.has(id) or b.player_aiming.has(id) or b.emotions.owns(id) or host.sandbox.player_tools.owns(id) or b.learned.has(id)
func _stop_crawl(id:int,s:Dictionary)->void:
	if not bool(s.get("crawl_active",false)):return
	host.runtime.message(id,"learnedCrawl start=false")
	s["crawl_active"]=false;s["phase"]="";s["settled"]=0.0

func _crawl_tick(id:int,s:Dictionary,dt:float)->bool:
	# Only incapacitating gunshot leg injuries; never steal a shot/freefall,
	# drag or external animation owner. Use the original Delirium motor.
	var wanted:bool=enabled and _ai(id) and host.auto_recovery and not host.monsters.relentless(id) and bool(s.get("leg_shot",false)) and mobility(id)<=0.0 and not host.runtime.is_dead(id) and float(host.agents[id]["health"])>0.0 and (usable(id,16) or usable(id,20))
	if not wanted or _native_busy(id) or _other_owner(id) or clock<float(s["retry"]):
		_stop_crawl(id,s)
		s["crawl_settled"]=0.0
		return false
	if bool(s.get("crawl_active",false)):
		_label(id,"Injured / crawling")
		return true
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147 or not host.recovery._grounded_for_getup(id,f) or host.runtime.velocity(id).length()>0.6 or host.runtime.is_balancing(id):
		s["crawl_settled"]=0.0;return false
	s["crawl_settled"]=float(s.get("crawl_settled",0.0))+dt
	if float(s["crawl_settled"])<0.8:return false
	if host.runtime.message(id,"learnedCrawl start=true speed=0.8")<0:
		s["retry"]=clock+2.0;return false
	s["crawl_active"]=true;s["phase"]="Injured crawl";s["phase_at"]=clock
	_label(id,"Injured / crawling")
	return true

func before_hit(id:int)->void:
	if states.has(id):_stop_crawl(id,states[id])
	# Release only our own pulse, before a new native injury task starts.
	if pulses.has(id) and not _native_busy(id):
		host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		pulses.erase(id)
	if states.has(id):
		states[id]["phase"]="";states[id]["settled"]=0.0;states[id]["retry"]=clock+1.0
# Local limb-health tuning, in game units only. Use authored weapon stats,
# not body HP loss (which is capped by remaining health).
func weapon_damage(amount:float,power:float)->float:
	return maxf(0.0,amount)*lerpf(0.7,1.35,clampf((power-12.0)/88.0,0.0,1.0))
func firearm_limb_damage(part:int,damage:float,power:float,weapon:int=-1)->float:
	if part<0 or part>=CAPACITY.size() or not is_finite(damage) or not is_finite(power):return 0.0
	var name:String=str(host.runtime.weapon_name(weapon)).to_lower().trim_prefix("weapon_") if weapon>=0 and weapon<host.runtime.weapon_count() else ""
	return profile_damage(part,damage,power,name)
static func profile_damage(part:int,damage:float,power:float,name:String)->float:
	if part<0 or part>=CAPACITY.size() or not is_finite(damage) or not is_finite(power):return 0.0
	var cap:float=CAPACITY[part]
	var raw:float=maxf(0.0,damage)*lerpf(0.7,1.35,clampf((power-12.0)/88.0,0.0,1.0))
	var fraction:float=raw/cap
	match name:
		"pistol","baretta","deagle":
			fraction=minf(fraction*.78,0.40)
		"smg","micro_uzi","mp5":
			fraction=minf(fraction*.86,0.35)
		"rifle","ak47","m4":
			fraction=minf(fraction,0.48)
		"sniperrifle","m40a1":
			fraction=minf(fraction*1.2,0.75)
		"shotgun":
			# Shotgun's authored force is low in this SDK. Use its independent
			# gameplay profile so two standard hits can exhaust a limb.
			fraction=clampf(0.55*maxf(0.0,damage)/20.0*sqrt(maxf(0.0,power)/15.0),0.0,0.85)
		_:
			fraction=minf(fraction,1.0)
	if part in [0,7,8,9,10]:fraction*=0.42
	if part==12:fraction=minf(fraction,0.48)
	return cap*fraction
func firearm_hit(id:int,part:int,point:Vector3,damage:float,power:float,weapon:int=-1)->void:
	var amount:float=firearm_limb_damage(part,damage,power,weapon)
	add_bleeding(id,amount)
	hit(id,part,point,amount,true)
	if part>=1 and part<=6 and states.has(id):states[id]["leg_shot"]=true;states[id]["crawl_settled"]=0.0
func can_bleed_out(id:int)->bool:
	if host.sandbox==null or not host.agents.has(id) or id==host.sandbox.hero:return false
	var role:String=str(host.sandbox.roles.get(id,"Homer"))
	if Fighters.PROFILES.has(role) or role in ["Hero","Controlled Homer","Mutated Homer","Distorted Homer"] or host.monsters.relentless(id):return false
	return host.sandbox.brain.living.has(id) or role in ["Homer AI","Civilian","Cop","Bandit","SWAT","Criminal","Terrorist","Bomber"]
func add_bleeding(id:int,amount:float)->void:
	if not can_bleed_out(id) or not is_finite(amount) or amount<=0.0 or not host.sandbox._alive(id):return
	if not states.has(id):register(id)
	var s:Dictionary=states[id]
	# Abstract health-per-second gameplay units. Minor injuries settle; repeated
	# severe injuries accumulate. Independent of decorative blood particles.
	s["bleed_rate"]=minf(12.0,float(s.get("bleed_rate",0.0))+clampf(amount*0.10,0.1,7.0))
func _bleed_tick(id:int,s:Dictionary,dt:float)->void:
	if not can_bleed_out(id) or not host.sandbox._alive(id):
		s["bleed_rate"]=0.0;return
	var rate:float=float(s.get("bleed_rate",0.0))
	if rate<=0.0:return
	var loss:float=minf(float(host.agents[id]["health"]),rate*dt)
	host.agents[id]["health"]=maxf(0.0,float(host.agents[id]["health"])-loss)
	s["bleed_total"]=float(s.get("bleed_total",0.0))+loss
	if rate<2.0:s["bleed_rate"]=maxf(0.0,rate-dt*0.12)
	if float(host.agents[id]["health"])<=0.0:
		s["bleed_rate"]=0.0
		host.sandbox.brain.finalize_death(id)
func lasting_wound(id:int)->float:
	if not states.has(id):return 0.0
	var s:Dictionary=states[id]
	var part:int=int(s.part)
	return maxf(pain(id),1.0-health(id,part)) if part>=0 else pain(id)
func hit(id:int,part:int,point:Vector3,amount:float,allow_cut:bool=true)->void:
	if not host.agents.has(id) or part<0 or part>=CAPACITY.size() or not is_finite(amount) or amount<=0.0:return
	if not states.has(id):register(id)
	if part>0 and host.runtime.is_severed(id,part):return
	var s:Dictionary=states[id];var hp:PackedFloat32Array=s["hp"]
	hp[part]=maxf(0.0 if allow_cut else minf(1.0,hp[part]),hp[part]-amount);s["hp"]=hp
	s["pain"]=clampf(float(s["pain"])+amount/CAPACITY[part]*0.85,0.0,1.0)
	s["part"]=part;s["point"]=point;s["settled"]=0.0;s["guarded"]=false
	var node:Node3D=host.agents[id]["nodes"][part]
	s["local"]=node.to_local(point)
	if allow_cut and hp[part]<=0.0:
		if part==0:
			s["fatal"]=true;host.agents[id]["health"]=0.0
			if host.sandbox!=null:host.sandbox.brain.fatal_hit(id,point,false,part)
			else:host.runtime.set_dead(id,1)
		elif dismemberment_enabled:
			s["pending"][part]=true
			_pending_cut(id,s)
	if host.sandbox!=null and host.sandbox.brains.has(id):
		var b:Dictionary=host.sandbox.brains[id]
		b["pain_until"]=maxf(float(b.get("pain_until",0.0)),host.sandbox.brain.time+2.0+float(s["pain"])*4.0)
func blunt(id:int,point:Vector3,amount:float,allow_cut:bool=true)->void:
	if not host.agents.has(id):return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return
	var part:int=0;var best:float=INF
	for i in range(21):
		if host.runtime.is_severed(id,i):continue
		var p:=Vector3(f[i*7],f[i*7+2],-f[i*7+1]);var d:float=p.distance_squared_to(point)
		if d<best:best=d;part=i
	hit(id,part,point,amount*0.45,allow_cut)
func _sync_cuts(id:int,s:Dictionary)->void:
	var mask:int=0;var hp:PackedFloat32Array=s["hp"]
	for i in range(1,21):
		if host.runtime.is_severed(id,i):mask|=1<<i;hp[i]=0.0;s["pending"].erase(i)
	var added:int=mask & ~int(s.get("cuts",0))
	s["hp"]=hp;s["cuts"]=mask
	if added!=0 and (mask&(1<<12))==0:
		add_bleeding(id,45.0)
		if can_bleed_out(id) and host.sandbox._alive(id):
			for part in range(1,21):
				if (added&(1<<part))==0 or (mask&(1<<PARENT[part]))!=0:continue
				s["stump"]=part;break
			s["distress_until"]=clock+12.0;s["distress_next"]=clock;s["distress_line"]=0
			s["pain"]=1.0;s["guarded"]=false
	if (mask&(1<<12))!=0:
		s["fatal"]=true;host.agents[id]["health"]=0.0
		if not host.runtime.is_dead(id):
			if host.sandbox!=null:host.sandbox.brain.fatal_hit(id,host.runtime.center(id),true)
			else:host.runtime.set_dead(id,1)
	if host.runtime.is_dead(id):s["relaxed"]=true;return
	if host.sandbox!=null and host.sandbox.brain.fatal_motion.has(id):return
	if bool(s["fatal"]) and not bool(s["relaxed"]) and not _native_busy(id):
		# Never terminate an in-flight injury task to mark a fatal separation.
		host.runtime.task(id,"relax");s["relaxed"]=true
func _pending_cut(id:int,s:Dictionary)->void:
	if not dismemberment_enabled:
		s["pending"].clear();return
	if not host.damage_mode:return
	var pending:Dictionary=s["pending"]
	if pending.is_empty():return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return
	# Parent first. Native severing detaches descendants immediately; never stop ShotTask.
	var keys:Array=pending.keys();keys.sort()
	for key in keys:
		var part:int=int(key)
		if host.runtime.is_severed(id,part):pending.erase(part);continue
		var point:=Vector3(f[part*7],f[part*7+2],-f[part*7+1])
		if host.runtime.sever(id,part,point,Vector3.ZERO)>=0:
			pending.erase(part);_sync_cuts(id,s)
			# A severed grasp must not leave a live tool attached to a detached limb.
			if host.drag_id==id and host.runtime.is_severed(id,host.drag_part):host._end_pointer()
func _label(id:int,name:String)->void:
	if host.sandbox.brains.has(id):
		var b:Dictionary=host.sandbox.brains[id];b["state"]=name;b["move"]=Vector2.ZERO;b["run"]=false
func _landing(id:int,s:Dictionary)->void:
	var vy:float=host.runtime.velocity(id).y
	var prior:float=float(s["last_vy"]);s["last_vy"]=vy
	if host._skate_owns(id) or host.runtime.is_dead(id) or host.drag_id==id or host.recovery.active(id) or host.recovery.frozen.has(id):return
	if prior>=-5.0 or vy< -2.0 or clock-float(s["last_land"])<1.2:return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return
	var part:int=-1
	for i in [3,6,0,7,8,9,10,12,16,20]:
		if usable(id,i) and host.recovery._supported_part(id,f,i):part=i;break
	if part<0:return
	s["last_land"]=clock
	var point:=Vector3(f[part*7],f[part*7+2],-f[part*7+1])
	hit(id,part,point,clampf((-prior-5.0)*5.0,0.0,50.0),false)
func prepare(dt:float)->void:
	clock+=dt
	for id in host.agents:
		if not states.has(id):register(id)
		var s:Dictionary=states[id]
		s["pain"]=maxf(0.0,float(s["pain"])-dt*0.035)
		_bleed_tick(id,s,dt)
		_landing(id,s)
		if clock>=float(s["poll"]):
			s["poll"]=clock+0.20;_sync_cuts(id,s)
		if not s["pending"].is_empty():_pending_cut(id,s)
		if _crawl_tick(id,s,dt):continue
		if clock<float(s.get("distress_until",0.0)) and can_bleed_out(id) and host.sandbox._alive(id) and host.sandbox.ai_enabled:
			var brain=host.sandbox.brain
			if clock>=float(s.get("distress_next",0.0)):
				var lines:Array=["Ah! Please, stop!", "It hurts! Help me!", "Please... make it stop...", "Ah... I need help..."]
				var line:int=int(s.get("distress_line",0))
				if brain.cortex.eligible(id):
					brain.cortex.mind(id)["pain_speech_until"]=brain.cortex.clock+3.5
					brain.cortex.speak(id,"pain",lines[mini(line,lines.size()-1)],true)
				s["distress_line"]=line+1;s["distress_next"]=clock+3.6
			if enabled and not _native_busy(id):
				if brain.actions.has(id):brain.finish(id)
				brain.emotions.release(id);brain._stop_learned(id)
				if not _other_owner(id):
					s["phase"]="Separation distress";_label(id,"Severe injury / guarding");continue
		if s["phase"]=="Separation distress":s["phase"]="";s["settled"]=0.0
		if host.monsters.relentless(id) or not enabled or not _ai(id) or host.runtime.is_dead(id) or float(host.agents[id]["health"])<=0.0 or _native_busy(id) or _other_owner(id):
			s["phase"]="";s["settled"]=0.0;continue
		if clock<float(s["retry"]):continue
		if str(s["phase"])=="" and (pain(id)<=0.30 or bool(s["guarded"])) and host.runtime.is_balancing(id) and not host.runtime.is_fallen(id):
			s["settled"]=0.0;continue
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		if f.size()!=147:continue
		var grounded:bool=host.recovery._grounded_for_getup(id,f)
		var phase:String=s["phase"]
		# Uninjured/lightly injured AI must not get stuck in the muscle-only rise
		# waiting for should_get_up. Let the ordinary animated recovery own it.
		if grounded and uses_animated_rise(id) and (pain(id)<=0.30 or bool(s["guarded"])):
			if phase!="Pain curl":
				s["phase"]="";s["settled"]=0.0;continue
		if phase!="" and clock-float(s["phase_at"])>5.0:
			s["phase"]="";s["retry"]=clock+2.0;continue
		if phase=="Muscle rise":
			if host.recovery.feet_supported(id,f) and (host.recovery._p(f,12)-host.recovery._p(f,0)).normalized().z>0.80 and host.runtime.velocity(id).length()<0.8:
				if not host.runtime.is_balancing(id):host.runtime.message(id,"bodyBalance start=true")
				s["phase"]="";s["retry"]=clock+2.0;_label(id,"Recovered");continue
			if float(s["elapsed"])>3.8 or mobility(id)<=0.0:
				s["phase"]="";s["retry"]=clock+2.5;continue
			_label(id,"Pushing up in pain");continue
		if phase=="Wound guard":
			if not host.runtime.is_balancing(id) or not host.recovery.feet_supported(id,f) or float(s["elapsed"])>1.2:
				s["phase"]="";s["retry"]=clock+1.0;continue
			_label(id,"Holding wound");continue
		if not grounded or host.runtime.velocity(id).length()>0.42:
			s["phase"]="";s["settled"]=0.0
			if pain(id)>0.32 and not bool(s["guarded"]) and host.runtime.is_balancing(id) and host.recovery.feet_supported(id,f) and host.runtime.velocity(id).length()<0.6 and not host.runtime.is_fallen(id):
				s["phase"]="Wound guard";s["elapsed"]=0.0;s["phase_at"]=clock;s["guarded"]=true;_label(id,"Holding wound")
			continue
		if phase=="Pain curl":
			if float(s["elapsed"])<=0.8+pain(id)*0.7:
				_label(id,"Protecting wound");continue
			s["phase"]="";s["settled"]=0.0;s["guarded"]=true;s["retry"]=clock+0.4;continue
		s["settled"]=float(s["settled"])+dt
		# The SDK readiness query excludes its own timed curl and requires rest.
		if float(s["settled"])<0.9 or not host.runtime.should_get_up(id,0.9):
			if mobility(id)<=0.0 and float(s["settled"])>4.5 and pain(id)>0.25 and not host.runtime.is_balancing(id):
				_label(id,"Injured on ground")
				# Legless actors cannot pass should_get_up. Wait longer than the
				# native timed curl, then allow one gentle upper-body pain pose only.
				if not bool(s["guarded"]) and host.runtime.is_resting(id):
					s["phase"]="Pain curl";s["elapsed"]=0.0;s["phase_at"]=clock
			continue
		if phase=="":
			s["phase"]="Pain curl" if pain(id)>0.30 and not bool(s["guarded"]) else "Muscle rise";s["elapsed"]=0.0;s["phase_at"]=clock
		if s["phase"]=="Muscle rise" and (not host.auto_recovery or mobility(id)<=0.0):
			s["phase"]="";s["retry"]=clock+1.5;continue
		_label(id,"Protecting wound" if s["phase"]=="Pain curl" else "Pushing up in pain")
func before_step(dt:float)->void:
	for id in states:
		if pulses.has(id) or not owns(id) or not host.agents.has(id) or _native_busy(id) or _other_owner(id) or host.runtime.is_dead(id):continue
		var s:Dictionary=states[id]
		if s["phase"]=="Injured crawl":continue
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		if f.size()!=147:continue
		var out:PackedFloat32Array=f.duplicate()
		var weight:float=0.0;var lower:float=0.0
		if s["phase"] in ["Pain curl","Wound guard","Separation distress"]:
			var brain=host.sandbox.brain
			var chest:Vector3=brain._p(f,10);var pelvis:Vector3=brain._p(f,0)
			var side:Vector3=(brain._p(f,18)-brain._p(f,14)).normalized()
			var target:Vector3=chest.lerp(pelvis,0.35)
			var part:int=int(s["part"])
			if part>=0 and usable(id,part):
				var node:Node3D=host.agents[id]["nodes"][part];target=node.to_global(s["local"])
			if s["phase"]=="Separation distress":
				var cut:int=int(s.get("stump",-1))
				if cut>0 and cut<PARENT.size() and usable(id,PARENT[cut]):
					var parent:int=PARENT[cut];var rig:Array=host.agents[id]["rig"]
					var offset:Array=rig[cut].get("anchor_parent",[0,0,0])
					var node:Node3D=host.agents[id]["nodes"][parent]
					target=node.to_global(Vector3(offset[0],offset[1],offset[2]))
					target+=side*sin(clock*7.0)*0.025
			for upper in [14,18]:
				if usable(id,upper) and usable(id,upper+2):brain._arm_pose(out,f,upper,target+side*(0.07 if upper==18 else -0.07),side*(1.0 if upper==18 else -1.0))
			if s["phase"]=="Pain curl" or (s["phase"]=="Separation distress" and host.runtime.is_fallen(id)):
				for upper in [1,4]:
					if usable(id,upper) and usable(id,upper+2):brain._arm_pose(out,f,upper,pelvis+(brain._p(f,upper+2)-pelvis)*(0.42+0.07*sin(clock*6.0+upper)),Vector3.UP)
				lower=0.32*mobility(id)
			weight=0.56 if s["phase"]=="Separation distress" else 0.45
		else:
			# Original get-up animation supplies joint targets ONLY; native solver
			# retains contacts, mass, gravity, and muscle limits. Never repositions body.
			var r=host.recovery
			if not s.has("rise_clip") or float(s["elapsed"])==0.0:
				var best:float=INF;var chosen:String="";var chosen_turn:=Quaternion.IDENTITY
				for name in ["front","back"]:
					if not r.clips.has(name):continue
					var first:PackedFloat32Array=r._sample(name,0.0)
					if first.size()!=147:continue
					var q:=Quaternion(Vector3(0,0,1),r._yaw(r._q(f,7))-r._yaw(r._q(first,7)))
					var cost:float=(q*r._q(first,7)).angle_to(r._q(f,7))
					if cost<best:best=cost;chosen=name;chosen_turn=q
				if chosen.is_empty():s["phase"]="";continue
				s["rise_clip"]=chosen;s["rise_turn"]=chosen_turn
			var clip_name:String=s["rise_clip"];var duration:float=maxf(0.5,float(r.clips[clip_name]["duration"]))
			var sample:PackedFloat32Array=r._sample(clip_name,clampf(float(s["elapsed"])/(duration*1.4),0.0,1.0))
			if sample.size()!=147:continue
			var turn:Quaternion=s["rise_turn"]
			for i in range(21):
				if not usable(id,i):continue
				var q:Quaternion=(turn*r._q(sample,i)).normalized();var w:float=0.65 if i in [1,2,3,4,5,6,14,15,16,18,19,20] else 0.38
				q=r._q(f,i).slerp(q,w).normalized()
				out[i*7+3]=q.x;out[i*7+4]=q.y;out[i*7+5]=q.z;out[i*7+6]=q.w
			# In the low first part of the rise, guide usable arms toward actual
			# walkable support. Native contacts supply all ground reaction force.
			if float(s["elapsed"])<duration*0.55 and host.get_world_3d()!=null:
				var brain=host.sandbox.brain
				var space=host.get_world_3d().direct_space_state
				var side:Vector3=(brain._p(f,18)-brain._p(f,14)).normalized()
				for upper in [14,18]:
					if not usable(id,upper+2):continue
					var shoulder:Vector3=brain._p(f,upper)
					var hand:Vector3=brain._p(f,upper+2)
					var probe:Vector3=shoulder+side*(0.12 if upper==18 else -0.12)
					if r._supported_part(id,f,upper+2):probe=hand
					var query:=PhysicsRayQueryParameters3D.create(probe+Vector3.UP*0.12,probe-Vector3.UP*0.9)
					var support:Dictionary=space.intersect_ray(query)
					if support.is_empty() or Vector3(support["normal"]).y<0.6:continue
					var goal:Vector3=Vector3(support["position"])+Vector3.UP*0.065
					if shoulder.distance_to(goal)>0.72:continue
					brain._arm_pose(out,f,upper,goal,side*(1.0 if upper==18 else -1.0)+Vector3.UP*0.25)
			weight=0.68;lower=0.75*mobility(id)
		if host.runtime.follow_mask(id,out,weight,lower,0.0)>=0:
			pulses[id]=true;s["elapsed"]=float(s["elapsed"])+dt
func after_step()->void:
	for id in pulses.keys():
		if not host.agents.has(id):pulses.erase(id);continue
		# If the native solver took over during this step, leave its task alone.
		if _native_busy(id):continue
		if _other_owner(id):
			pulses.erase(id);continue
		host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		pulses.erase(id)

func summary(id:int)->String:
	if not states.has(id):return "No injury record"
	var labels:=PackedStringArray()
	for i in range(21):
		var value:float=health(id,i)
		if value<0.999:labels.append("%s %d%%"%[str(host.agents[id]["rig"][i]["name"]).trim_prefix("Char_"),roundi(value*100.0)])
	return "Limb health: "+("all intact" if labels.is_empty() else ", ".join(labels))
