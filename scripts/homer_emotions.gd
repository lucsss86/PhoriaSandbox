extends RefCounted
## Fictional social behavior, layered over the existing native physical actors.
## Deliberately no scripted invulnerability or ray redirection.
var brain
var host
var sandbox
var owned:Dictionary={}
var claimed:Dictionary={}
var aid_claims:Dictionary={}
var aim_victim:int=-1
var last_aim_contact:float=-100.0
var aim_identity:int=-1
var current_aim_victim:int=-1
var aim_check_at:float=0.0
var next_player_aim:float=0.0
func _init(owner)->void:
	brain=owner;host=owner.host;sandbox=owner.sandbox
func clear()->void:
	owned.clear();claimed.clear();aid_claims.clear();aim_victim=-1;current_aim_victim=-1;aim_identity=-1;last_aim_contact=-100.0;aim_check_at=0.0;next_player_aim=0.0
func release(id:int)->void:
	if owned.has(id):
		if host.agents.has(id) and not host.runtime.is_dead(id) and not host.recovery.shot_locked(id) and not host.runtime.task_running(id) and not host.freefall_actors.has(id) and not host._awareness_busy(id):
			host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
			host.agents[id].erase("crouch_height")
		owned.erase(id)
	for victim in claimed.keys():
		if claimed[victim]==id:claimed.erase(victim)
	for victim in aid_claims.keys():
		if aid_claims[victim]==id:aid_claims.erase(victim)
func forget(id:int)->void:
	release(id);claimed.erase(id);aid_claims.erase(id)
func owns(id:int)->bool:return owned.has(id)
func on_loss(id:int,victim:int,source:int,at:Vector3)->bool:
	if not sandbox.brains.has(id) or brain.cortex.social.owns_event(id,victim) or brain.hostile(id,victim):return false
	var temperament:Dictionary=brain._personality(id)
	var bond:float=brain.relation(id,victim)
	var empathy:float=float(temperament["empathy"])
	if empathy+maxf(0.0,bond)*0.65<0.73 or float(temperament["courage"])<0.24:return false
	var b:Dictionary=sandbox.brains[id]
	if int(b.get("grief",{}).get("victim",-1))==victim and int(b.grief.get("identity",-2))==int(brain.identities.get(victim,-1)):
		b.erase("witness");return true
	b.erase("aid");release(id)
	b["grief"]={"victim":victim,"identity":brain.identities.get(victim,-1),"source":source,"phase":"Approach","until":brain.time+brain.rng.randf_range(12.0,20.0),"started":brain.time,"voice_at":brain.time,"drag":empathy>0.76 and float(temperament["courage"])>0.58,"denial":empathy+maxf(0.0,bond)*.65>1.0,"denial_done":false}
	b["sadness"]=maxf(float(b.get("sadness",0.0)),0.85);b["move"]=Vector2.ZERO
	b.erase("witness")
	var seen:Dictionary=b.get("seen_bodies",{});seen[victim]=brain.identities.get(victim,-1);b["seen_bodies"]=seen
	return true
func on_aim(shooter:int,victim:int)->void:
	brain.threats.aim(victim,shooter)
	if not brain.witness_reactions or not sandbox._alive(victim) or not sandbox._alive(shooter):return
	var origin:Vector3=host.runtime.center(shooter);var person:Vector3=host.runtime.center(victim)
	var dir:Vector3=person-origin;dir.y=0.0
	if dir.length()<1.6:return
	var cover:Vector3=person-dir.normalized()*0.80
	var winner:int=-1;var best:float=0.0
	for id in sandbox.brains:
		if host.agents.get(id,{}).get("revamp_dummy",false) and (int(host.agents[id].get("team",0))!=0 or shooter!=sandbox.hero):continue
		if id in [shooter,victim,sandbox.hero] or not brain.physical(id) or brain.blocked(id) or brain.actions.has(id) or brain.restrained.has(id):continue
		if not brain.host.recovery.feet_supported(id):continue
		var b:Dictionary=sandbox.brains[id]
		if b.has("protect") or brain.time<float(b.get("protect_cooldown",0.0)):continue
		var personality:Dictionary=brain._personality(id);var courage:float=float(personality["courage"]);var empathy:float=float(personality["empathy"])
		var bond:float=brain.relation(id,victim)
		if courage<0.68 or empathy<0.46 or (bond<0.05 and not brain.living.is_officer(id) and empathy<.82) or brain.hostile(id,victim):continue
		var pos:Vector3=host.runtime.center(id);var distance:float=pos.distance_to(cover)
		if distance>2.7 or not sandbox._visible(pos+Vector3.UP*0.25,cover+Vector3.UP*0.25):continue
		var score:float=courage+empathy*0.65+bond*0.55-distance*0.26
		if score>best:best=score;winner=id
	if winner<0 or brain.rng.randf()>0.72:return
	var selected:Dictionary=sandbox.brains[winner]
	selected["protect"]={"shooter":shooter,"victim":victim,"identity":brain.identities.get(victim,-1),"until":brain.time+2.8,"dive":false,"push":brain.rng.randf()<.45,"pushed":false}
	selected["protect_cooldown"]=brain.time+7.0
	brain.remember(winner,"Attempted to protect companion",victim,"happy",0.50,person)
	brain.voice.speak(winner,"effort",2)
	brain.cortex.speak(winner,"sound","MOVE! Get out of the way!" if selected.protect.push else "Get behind me!",true)
func record_aim_contact(id:int)->void:
	aim_victim=id;aim_identity=brain.identities.get(id,-1);last_aim_contact=brain.time
func observe_player_aim(at:Vector3)->void:
	if brain.time<next_player_aim:return
	next_player_aim=brain.time+0.3
	if not sandbox._alive(sandbox.hero):return
	var victim:int=-1;var best:float=0.75
	for id in sandbox.roles:
		if id==sandbox.hero or not sandbox._alive(id):continue
		var gap:float=host.runtime.center(id).distance_to(at)
		if gap<best:best=gap;victim=id
	if victim!=current_aim_victim:current_aim_victim=victim;aim_check_at=brain.time+0.25
	if victim>=0:
		record_aim_contact(victim)
	if victim>=0 and brain.time>=aim_check_at:
		on_aim(sandbox.hero,victim);aim_check_at=brain.time+2.0
func dragging(id:int)->bool:
	return sandbox.brains.has(id) and str(sandbox.brains[id].get("grief",{}).get("phase",""))=="Drag"
func _finish(id:int,b:Dictionary,key:String)->void:
	b.erase(key);b["move"]=Vector2.ZERO;release(id)
# Discover bodies even when the actual death occurred outside the observer's view.
# Record stable identities so an actor's spawn ID can be reused safely.
func _body_visible(pos:Vector3,victim:int,at:Vector3)->bool:
	var origin:Vector3=pos+Vector3.UP*0.5
	if sandbox._visible(origin,at+Vector3.UP*0.25):return true
	var f:PackedFloat32Array=host.runtime.part_frames(victim)
	if f.size()!=147:return false
	for part in [7,10,12]:
		if host.runtime.is_severed(victim,part):continue
		if sandbox._visible(origin,brain._p(f,part)+Vector3.UP*0.12):return true
	return false
func _discover(id:int,b:Dictionary,pos:Vector3)->void:
	if not brain.witness_reactions or b.has("grief") or b.has("protect") or b.has("aid") or b.has("corpse"):return
	var seen:Dictionary=b.get("seen_bodies",{})
	for old in seen.keys():
		if not host.agents.has(old) or seen[old]!=brain.identities.get(old,-1):seen.erase(old)
	var nearest:int=-1;var distance:float=10.0
	for victim in host.agents:
		if victim==id or sandbox._alive(victim) or seen.has(victim) or brain.cortex.social.owns_event(id,victim):continue
		# Bodies on the floor are easy to miss with a single COM ray. Try chest,
		# head and elevated center samples; still require actual line of sight.
		var at:Vector3=sandbox.sense_center(victim);var gap:float=pos.distance_to(at)
		if gap>=distance or not _body_visible(pos,victim,at):continue
		nearest=victim;distance=gap
	if nearest<0:return
	var at:Vector3=sandbox.sense_center(nearest)
	var source:int=int(sandbox.brains.get(nearest,{}).get("last_attacker",-1))
	seen[nearest]=brain.identities.get(nearest,-1);b["seen_bodies"]=seen
	if on_loss(id,nearest,source,at):return
	var temperament:Dictionary=brain._personality(id)
	var courage:float=float(temperament["courage"]);var empathy:float=float(temperament["empathy"]);var expression:float=float(temperament["expressiveness"])
	var reaction:String="Inspect"
	if brain.hostile(id,nearest):reaction="Guarded"
	elif courage<0.28:reaction="Retreat"
	elif expression>0.66:reaction="Shock"
	elif empathy>0.52:reaction="Call help"
	b["corpse"]={"victim":nearest,"identity":brain.identities.get(nearest,-1),"kind":reaction,"until":brain.time+brain.rng.randf_range(9.0,14.0),"acted":false,"voice_done":false}
	b["fear"]=maxf(float(b.get("fear",0.0)),0.65 if reaction=="Retreat" else 0.30)
	b["sadness"]=maxf(float(b.get("sadness",0.0)),empathy*0.75)
	b.erase("witness")
	brain.remember(id,"Discovered a fallen Homer",nearest,"sad" if empathy>0.5 else "fear",0.65,at)
func _corpse_decide(id:int,b:Dictionary,pos:Vector3)->bool:
	if not b.has("corpse"):return false
	var data:Dictionary=b["corpse"];var victim:int=int(data["victim"])
	if not host.agents.has(victim) or sandbox._alive(victim) or brain.identities.get(victim,-2)!=data["identity"] or brain.time>=float(data["until"]):
		b.erase("corpse");return false
	var at:Vector3=sandbox.sense_center(victim);var flat:=Vector3(pos.x-at.x,0,pos.z-at.z)
	var kind:String=data["kind"]
	brain._look(id,at);b["run"]=false
	if kind=="Retreat":
		b["state"]="Frightened by body"
		if flat.length()<4.5:
			var away:Vector3=flat.normalized() if flat.length()>0.05 else Vector3.BACK
			brain._go(id,b,pos,pos+away*3.0,true);return true
	elif kind=="Inspect" or kind=="Guarded":
		b["state"]="Inspecting fallen Homer" if kind=="Inspect" else "Keeping distance from body"
		if flat.length()>1.35 and kind=="Inspect":
			brain._go(id,b,pos,Vector3(at.x,pos.y,at.z),false);return true
	else:b["state"]="Shocked by body" if kind=="Shock" else "Calling for assistance"
	b["move"]=Vector2.ZERO
	brain._turn_toward(id,at)
	if not bool(data["acted"]):
		if not bool(data.get("voice_done",false)):
			data["voice_done"]=true
			brain.voice.speak(id,"shock" if kind=="Shock" else ("fear" if kind=="Retreat" else "sad"),2)
		var gesture:String="Hands mouth" if kind=="Shock" else ("Call for help" if kind=="Call help" else "Disbelief")
		if kind=="Guarded":gesture="Cross arms"
		brain.gesture(id,gesture)
		if brain.actions.has(id):
			data["acted"]=true;brain.actions[id]["witness_point"]=at
	return true
func _aid_decide(id:int,b:Dictionary,pos:Vector3)->bool:
	if not brain.witness_reactions:return false
	if not b.has("aid"):
		if brain.time<float(b.get("aid_retry",0.0)) or float(b.get("fear",0.0))>0.60:return false
		var temperament:Dictionary=brain._personality(id)
		if not brain.living.is_officer(id) and (float(temperament["empathy"])<0.54 or float(temperament["courage"])<0.25):return false
		var best:int=-1;var distance:float=5.5
		for victim in host.agents:
			if victim==id or brain.identities.get(victim,-2)==int(b.get("aid_checked",-1)) or (not sandbox._alive(victim) and not brain.living.is_officer(id)) or brain.hostile(id,victim) or aid_claims.has(victim):continue
			var hp:float=float(host.agents[victim]["health"])
			if hp>165.0 or (not host.runtime.is_fallen(victim) and sandbox._alive(victim)):continue
			var at:Vector3=sandbox.sense_center(victim);var gap:float=pos.distance_to(at)
			if gap>=distance or not sandbox._visible(pos+Vector3.UP*0.35,at+Vector3.UP*0.25):continue
			best=victim;distance=gap
		if best<0:return false
		b["aid"]={"victim":best,"identity":brain.identities.get(best,-1),"until":brain.time+12.0,"phase":"Approach","started":brain.time,"voice_at":0.0}
	var aid:Dictionary=b["aid"];var victim:int=int(aid["victim"])
	if not host.agents.has(victim) or brain.identities.get(victim,-2)!=aid["identity"] or brain.time>=float(aid["until"]) or (sandbox._alive(victim) and not host.runtime.is_fallen(victim)) or float(b.get("fear",0.0))>0.75:
		b.erase("aid");b["aid_retry"]=brain.time+5.0;release(id);return false
	if aid_claims.has(victim) and aid_claims[victim]!=id:
		b.erase("aid");b["aid_retry"]=brain.time+3.0;release(id);return false
	var at:Vector3=sandbox.sense_center(victim);var flat:=Vector3(at.x-pos.x,0,at.z-pos.z)
	brain._look(id,at);b["run"]=false
	if bool(aid.get("reported",false)) and brain.time-float(aid.started)>4.1:
		b.erase("aid");b["aid_retry"]=brain.time+8.0;b["aid_checked"]=brain.identities.get(victim,-1);release(id);return false
	if flat.length()>(1.20 if aid.phase in ["Pulse check","Comfort"] else .82):
		aid["phase"]="Approach";b["state"]="Approaching injured Homer";brain._go(id,b,pos,Vector3(at.x,pos.y,at.z),false);return true
	b["move"]=Vector2.ZERO
	# Never impose medical animation or forces on the casualty or stop its native tasks.
	if host.runtime.task_running(victim) or host.recovery.shot_locked(victim) or host.runtime.velocity(victim).length()>0.3 or host.freefall_actors.has(victim):
		aid["phase"]="Waiting";b["state"]="Staying beside injured Homer";return true
	if aid["phase"] in ["Approach","Waiting"]:
		aid_claims[victim]=id;aid["started"]=brain.time
		var critical:bool=(brain.living.is_officer(id) or float(host.agents[victim]["health"])<80.0) and not host.runtime.is_severed(victim,10) and not host.runtime.is_severed(victim,12)
		aid["phase"]="Pulse check" if critical else "Comfort"
		brain._turn_toward(id,at);brain.voice.speak(id,"sad",2)
		if brain.cortex.social.companion(id,victim):brain.cortex.speak(id,"sound","Don't die on me, please... I'm here.",true)
		else:brain.cortex.speak(id,"sound","Hey, are you alright?",true)
	aid_claims[victim]=id
	b["state"]="Checking pulse" if aid["phase"]=="Pulse check" else "Helping injured Homer"
	if aid["phase"]=="Pulse check" and brain.time-float(aid.started)>2.0 and not aid.get("reported",false):
		aid["reported"]=true;brain.living.report_assistance(id,victim,at);brain.voice.speak(id,"chat",2);b["state"]="Calling dispatch / assistance"
	if bool(aid.get("reported",false)) and brain.time-float(aid.started)<4.0:b["state"]="Calling dispatch / assistance"
	if brain.time-float(aid["started"])>5.5:
		brain.remember(id,"Tried to help injured Homer",victim,"sad",0.4,at)
		if sandbox.brains.has(victim):
			var peer:Dictionary=sandbox.brains[victim];peer["fear"]=maxf(0.0,float(peer.get("fear",0.0))-0.18)
			brain.remember(victim,"Someone stayed to help",id,"happy",0.35,pos)
		b.erase("aid");b["aid_retry"]=brain.time+8.0;b["aid_checked"]=brain.identities.get(victim,-1);release(id);return false
	return true
func _aid_pose(id:int,dt:float,b:Dictionary)->bool:
	if not b.has("aid"):return false
	var aid:Dictionary=b["aid"];var victim:int=int(aid["victim"])
	if not host.agents.has(victim) or aid_claims.get(victim,-1)!=id or aid["phase"] not in ["Pulse check","Comfort"] or host.runtime.task_running(victim) or host.recovery.shot_locked(victim):return false
	var f:PackedFloat32Array=host.runtime.part_frames(id);var tf:PackedFloat32Array=host.runtime.part_frames(victim)
	if f.size()!=147 or tf.size()!=147:return false
	if host.runtime.is_severed(id,16) or host.runtime.is_severed(id,20):return false
	var target:Vector3=brain._p(tf,10);var side:Vector3=(brain._p(f,18)-brain._p(f,14)).normalized()
	if brain._p(f,10).distance_to(target)>1.7:return false
	var out:PackedFloat32Array=f.duplicate()
	var elapsed:float=brain.time-float(aid["started"]);var blend:float=smoothstep(0.0,0.8,elapsed)
	sandbox.player_tools.crouch_pose(id,out,f,blend*.78,dt)
	# Fictional casualty check animation only. It neither asserts real medical
	# effectiveness nor changes a casualty's health, death state or joint drives.
	var wave:float=0.05
	var offset:float=0.18
	if aid["phase"]=="Pulse check":target=brain._p(tf,11)
	if bool(aid.get("reported",false)) and elapsed<4.0:target=brain._p(f,12)-side*.14-Vector3.UP*.07
	brain._arm_pose(out,f,14,target-side*offset+Vector3.UP*(0.12+wave),-side-Vector3.UP)
	brain._arm_pose(out,f,18,target+side*(.035 if aid["phase"]=="Pulse check" else offset)+Vector3.UP*(.04 if aid["phase"]=="Pulse check" else .12+wave),side-Vector3.UP)
	if brain.gesture_drive(id,out,0.85,0.25*blend,0.0)>=0:owned[id]=true
	return true
# A helper may approach a grieving NPC and gently guide them away. The
# contact is physical and aborts on interruption; it never alters a casualty.
func _comfort_decide(id:int,b:Dictionary,pos:Vector3)->bool:
	if not brain.witness_reactions or b.has("grief") or b.has("aid") or b.has("protect") or float(b.get("fear",0.0))>.70:return false
	var c:Dictionary=b.get("comfort_pull",{})
	if c.is_empty():
		if brain.time<float(b.get("comfort_until",0.0)):return false
		if not (brain.living.is_officer(id) or str(sandbox.roles.get(id,"")) in ["Cop","SWAT","Sheriff"] or float(brain._personality(id).empathy)>.65):return false
		var closest:float=3.0;var peer:int=-1
		for other in sandbox.brains:
			if other==id or not sandbox._alive(other) or brain.hostile(id,other):continue
			if str(sandbox.brains[other].get("grief",{}).get("phase",""))!="Denial":continue
			var at:Vector3=host.runtime.center(other);var d:float=pos.distance_to(at)
			if d<closest and sandbox._visible(pos+Vector3.UP*.25,at+Vector3.UP*.25):peer=other;closest=d
		if peer<0:return false
		c={"peer":peer,"identity":brain.identities.get(peer,-1),"until":brain.time+5.0,"phase":"Approach","started":brain.time};b["comfort_pull"]=c
	var peer:int=int(c.peer)
	if not sandbox._alive(peer) or brain.identities.get(peer,-2)!=c.identity or brain.time>=float(c.until) or str(sandbox.brains[peer].get("grief",{}).get("phase",""))!="Denial":
		b.erase("comfort_pull");b["comfort_until"]=brain.time+6.0;release(id);return false
	var at:Vector3=host.runtime.center(peer);var flat:=Vector3(at.x-pos.x,0,at.z-pos.z)
	brain._look(id,at);b.run=false
	if flat.length()>.85:
		c.phase="Approach";b.state="Approaching grieving companion";brain._go(id,b,pos,Vector3(at.x,pos.y,at.z),false);return true
	b.move=Vector2.ZERO;b.state="Comforting grieving companion"
	if c.phase!="Reach":
		c.phase="Reach";c.started=brain.time;brain._turn_toward(id,at)
		brain.cortex.speak(id,"sound",brain.cortex.Language.say("comfort",brain.rng,str(brain.cortex.mind(id).last)),true)
	return true
func _comfort_pose(id:int,b:Dictionary,dt:float)->bool:
	var c:Dictionary=b.get("comfort_pull",{})
	if c.is_empty() or c.phase!="Reach" or brain.time>=float(c.until):return false
	var peer:int=int(c.peer)
	if not sandbox._alive(peer) or brain.identities.get(peer,-2)!=c.identity or host.runtime.is_severed(id,20) or host.recovery.shot_locked(peer) or host.recovery.frozen.has(peer) or host.drag_id==peer:return false
	var g:Dictionary=sandbox.brains[peer].get("grief",{})
	if g.get("phase","")!="Denial":return false
	var f:PackedFloat32Array=host.runtime.part_frames(id);var tf:PackedFloat32Array=host.runtime.part_frames(peer)
	if f.size()!=147 or tf.size()!=147:return false
	var target:Vector3=brain._p(tf,18);var hand:Vector3=brain._p(f,20)
	if host.runtime.is_severed(peer,18) or target.distance_to(brain._p(f,10))>1.5:return false
	var out:PackedFloat32Array=f.duplicate();var side:Vector3=(brain._p(f,18)-brain._p(f,14)).normalized()
	brain._arm_pose(out,f,18,target,side-Vector3.UP)
	sandbox.player_tools.crouch_pose(id,out,f,.35,dt)
	if brain.gesture_drive(id,out,.85,.25,0.0,false,true)>=0:owned[id]=true
	if hand.distance_to(target)<.20:
		var away:Vector3=brain._p(f,10)-target;away.y=0.0
		var impulse:Vector3=away.normalized()*minf(3.0,away.length()*4.0)
		host.runtime.impulse(peer,18,target,impulse);host.runtime.impulse(id,20,hand,-impulse)
		g.phase="Farewell";g.started=brain.time;g.denial_done=true
		brain.cortex.speak(peer,"sound","I... I don't want to leave them...",true)
		brain.remember(peer,"Someone helped me let go",id,"sad",.55,target)
		b.erase("comfort_pull");b["comfort_until"]=brain.time+6.0;release(id)
	return true
func decide(id:int,b:Dictionary,pos:Vector3)->bool:
	# Decisions run on the existing staggered AI cadence.
	if b.has("protect"):
		var x:Dictionary=b["protect"];var victim:int=int(x["victim"]);var shooter:int=int(x["shooter"])
		if brain.time>float(x["until"]) or not sandbox._alive(victim) or not sandbox._alive(shooter) or brain.identities.get(victim,-2)!=x["identity"]:
			_finish(id,b,"protect");return false
		var person:Vector3=host.runtime.center(victim);var origin:Vector3=host.runtime.center(shooter)
		var dir:Vector3=person-origin;dir.y=0.0
		if dir.length()<1.2:_finish(id,b,"protect");return false
		var goal:Vector3=person-dir.normalized()*0.7;goal.y=pos.y
		brain._look(id,origin);b["state"]="Shielding companion"
		if pos.distance_to(goal)>0.22:
			brain._go(id,b,pos,goal,true)
			var approach:Vector3=sandbox._direction(id,goal)
			if approach.length_squared()>0.1 and pos.distance_to(goal)<0.65:
				b["move"]=Vector2(0,0.35);b["heading"]=atan2(-approach.x,-approach.z)
			# Dive only toward a nearby intercept and only with native foot support.
			if not bool(x["dive"]) and pos.distance_to(goal)>0.85 and pos.distance_to(goal)<1.65 and brain.energy(id)>32.0 and brain.rng.randf()<0.18 and host.recovery.feet_supported(id):
				var direction:Vector3=(goal-pos).normalized()
				if host.runtime.gta_context(id,"dive",pos,direction,0,0.0)>=0:
					x["dive"]=true;brain._spend(id,18.0)
		else:
			b["move"]=Vector2.ZERO;brain._turn_toward(id,origin)
			if not bool(x.get("covered",false)):
				x["covered"]=true;brain.remember(id,"Reached companion shield",victim,"happy",0.65,person)
		return true
	if _comfort_decide(id,b,pos):return true
	_discover(id,b,pos)
	if _corpse_decide(id,b,pos):return true
	if not b.has("grief"):
		if _aid_decide(id,b,pos):return true
		if brain.time<float(b.get("comfort_until",0.0)):return false
		if float(brain._personality(id)["empathy"])>0.64 and float(b.get("fear",0.0))<0.55:
			for other in sandbox.brains:
				if other==id or not sandbox._alive(other) or brain.relation(id,other)<0.12:continue
				var peer:Dictionary=sandbox.brains[other]
				if str(peer.get("grief",{}).get("phase","")) not in ["Mourn","Farewell"]:continue
				var at:Vector3=host.runtime.center(other)
				if pos.distance_to(at)>2.5 or not sandbox._visible(pos+Vector3.UP*0.25,at+Vector3.UP*0.25):continue
				b["state"]="Comforting friend";brain._look(id,at)
				if pos.distance_to(at)>1.0:brain._go(id,b,pos,at,false)
				else:
					b["move"]=Vector2.ZERO;b["comfort_until"]=brain.time+6.0
					brain.gesture(id,"Reassure" if brain.threats.reactions else "Gesture",other);brain.voice.speak(id,"sad",2)
					brain.remember(id,"Comforted grieving friend",other,"sad",0.45,at)
					brain.remember(other,"Friend stayed with me",id,"happy",0.6,pos)
				return true
		return false
	var g:Dictionary=b["grief"];var victim:int=int(g["victim"])
	if not host.agents.has(victim) or brain.identities.get(victim,-2)!=g["identity"] or sandbox._alive(victim) or brain.time>=float(g["until"]):
		_finish(id,b,"grief");return false
	# Immediate danger interrupts mourning, rather than making characters oblivious.
	var source:int=int(g["source"])
	if sandbox._alive(source) and brain.hostile(id,source) and pos.distance_to(host.runtime.center(source))<2.1:
		_finish(id,b,"grief");return false
	var at:Vector3=host.runtime.center(victim);var flat:=Vector3(at.x-pos.x,0,at.z-pos.z)
	brain._look(id,at)
	var phase:String=str(g["phase"])
	if phase=="Approach":
		b["state"]="Checking companion"
		if flat.length()>0.82:
			brain._go(id,b,pos,Vector3(at.x,pos.y,at.z),false);return true
		g["phase"]="Mourn";g["started"]=brain.time;b["move"]=Vector2.ZERO
		brain.voice.speak(id,"sad",3);brain._turn_toward(id,at)
		brain.cortex.speak(id,"sound","No... please, wake up...",true)
	elif phase=="Mourn":
		b["state"]="Crouching beside companion";b["move"]=Vector2.ZERO
		if brain.time>float(g["voice_at"]):
			brain.voice.speak(id,"sad",2);g["voice_at"]=brain.time+brain.rng.randf_range(2.0,4.0)
		if bool(g.get("denial",false)) and not bool(g.get("denial_done",false)) and brain.time-float(g.started)>1.2 and not claimed.has(victim) and not host.runtime.is_severed(victim,10):
			g.phase="Denial";g.started=brain.time;g.denial_done=true;claimed[victim]=id
			brain.cortex.speak(id,"sound","No, no! Don't leave me, please...",true)
			return true
		if bool(g["drag"]) and brain.time-float(g["started"])>4.5 and not claimed.has(victim):
			claimed[victim]=id;g["phase"]="ReachBody";g["started"]=brain.time
			var away:Vector3=pos-at;away.y=0.0
			if away.length()<0.05:away=Vector3.RIGHT
			g["goal"]=pos+away.normalized()*2.2
	elif phase=="Denial":
		b.state="Kneeling beside companion";b.move=Vector2.ZERO;b.run=false
		if brain.time>=float(g.voice_at):
			g.voice_at=brain.time+3.0;brain.cortex.speak(id,"sound","Please... please wake up!",true);brain.voice.speak(id,"sad",3)
		if brain.time-float(g.started)>7.0 or claimed.get(victim,-1)!=id or flat.length()>1.55:
			release(id);g.phase="Farewell";g.started=brain.time
	elif phase=="ReachBody":
		b["state"]="Taking companion's hand";b["move"]=Vector2.ZERO
		if brain.time-float(g["started"])>2.5 or claimed.get(victim,-1)!=id:
			release(id);g["phase"]="Farewell";g["started"]=brain.time
	elif phase=="Drag":
		b["state"]="Moving companion";b["run"]=false
		var goal:Vector3=g["goal"];var towards:Vector3=goal-pos;towards.y=0.0
		var face:Vector3=flat.normalized();b["heading"]=atan2(-face.x,-face.z)
		b["move"]=Vector2(0,-0.45) if sandbox._visible(pos-Vector3.UP*0.2,pos-Vector3.UP*0.2+towards.normalized()*0.7) else Vector2.ZERO
		if towards.length()<0.55 or brain.time-float(g["started"])>4.0 or flat.length()>1.9 or claimed.get(victim,-1)!=id:
			release(id);g["phase"]="Farewell";g["started"]=brain.time;b["move"]=Vector2.ZERO
	elif phase=="Farewell":
		b["state"]="Saying goodbye";b["move"]=Vector2.ZERO
		if brain.time-float(g["started"])>2.5:_finish(id,b,"grief");return false
	return true
func tick(id:int,dt:float)->void:
	if not sandbox.brains.has(id):release(id);return
	var b:Dictionary=sandbox.brains[id];var g:Dictionary=b.get("grief",{})
	if brain.blocked(id) or brain.actions.has(id) or brain.restrained.has(id):release(id);return
	if b.has("protect"):
		var protect:Dictionary=b["protect"]
		if not sandbox._alive(int(protect["shooter"])) or not sandbox._alive(int(protect["victim"])) or brain.time>=float(protect["until"]):release(id);return
		var frame:PackedFloat32Array=host.runtime.part_frames(id)
		if frame.size()!=147 or not host.runtime.is_balancing(id):release(id);return
		var out:PackedFloat32Array=frame.duplicate()
		var chest:Vector3=brain._p(frame,10);var head:Vector3=brain._p(frame,12)
		var side:Vector3=(brain._p(frame,18)-brain._p(frame,14)).normalized()
		var forward:Vector3=host.runtime.center(int(protect["shooter"]))-chest;forward.y=0.0;forward=forward.normalized()
		if forward.length_squared()<0.01:forward=Vector3.FORWARD
		for upper in [14,18]:
			var sign_value:float=-1.0 if upper==14 else 1.0
			brain._arm_pose(out,frame,upper,head+side*sign_value*0.18+forward*0.23-Vector3.UP*0.10,side*sign_value-Vector3.UP)
		# A shove requires a real reachable hand and applies equal/opposite native impulses.
		if bool(protect.get("push",false)) and not bool(protect.get("pushed",false)):
			var victim:int=protect.victim;var target:Vector3=host.runtime.center(victim)
			if chest.distance_to(target)<1.05 and sandbox._visible(chest,target) and not host.recovery.frozen.has(victim) and host.drag_id!=victim:
				var away:Vector3=target-host.runtime.center(int(protect.shooter));away.y=0.0;away=away.normalized()
				brain._arm_pose(out,frame,18,target+Vector3.UP*.10,side-Vector3.UP)
				var hand:Vector3=brain._p(frame,20)
				if hand.distance_to(target+Vector3.UP*.10)<.28 and away.length_squared()>.1:
					var force:Vector3=(away+side*.65).normalized()*8.0
					host.runtime.impulse(victim,10,target,force);host.runtime.impulse(id,20,hand,-force);protect.pushed=true
					brain.cortex.motor_result(id,"Protective shove",true)
		if brain.gesture_drive(id,out,0.92)>=0:owned[id]=true
		return
	var danger:Dictionary=b.get("danger_response",{})
	if bool(danger.get("direct",false)) and brain.time<float(danger.get("until",0.0)):release(id);return
	if _comfort_pose(id,b,dt):return
	if _aid_pose(id,dt,b):return
	if g.is_empty():release(id);return
	var victim:int=int(g["victim"]);var phase:String=str(g["phase"])
	if not host.agents.has(victim) or brain.identities.get(victim,-2)!=g["identity"] or phase=="Approach":release(id);return
	var f:PackedFloat32Array=host.runtime.part_frames(id);var tf:PackedFloat32Array=host.runtime.part_frames(victim)
	if f.size()!=147 or tf.size()!=147:release(id);return
	if host.runtime.is_fallen(id) and (brain._p(f,12)-brain._p(f,0)).normalized().y<0.60:release(id);return
	var out:PackedFloat32Array=f.duplicate();var target:Vector3=brain._p(tf,10)
	var side:Vector3=(brain._p(f,18)-brain._p(f,14)).normalized()
	var dt_phase:float=brain.time-float(g["started"])
	if phase=="Denial":
		if claimed.get(victim,-1)!=id or host.runtime.is_severed(victim,10):release(id);return
		# Fictional expressive animation: lower to a knee and reach/press at the chest.
		# No resuscitation logic, force applied to the body, or health changes.
		var blend:float=smoothstep(0.0,1.2,dt_phase)
		var front:Vector3=target-brain._p(f,0);front.y=0.0;front=front.normalized()
		if front.length_squared()<.1:front=Vector3.FORWARD
		sandbox.player_tools.crouch_pose(id,out,f,blend,dt,true)
		brain.threats._kneel_targets(id,out,f,front,blend)
		var reach:float=.10+.05*sin(dt_phase*3.0)
		brain._arm_pose(out,f,18,target+side*.08+Vector3.UP*reach,side-Vector3.UP)
		brain._arm_pose(out,f,14,target-side*.08+Vector3.UP*reach,-side-Vector3.UP)
		if brain.gesture_drive(id,out,.92,.90*blend,0.0,true,true,.4)>=0:owned[id]=true
		brain._look(id,target);return
	if phase in ["ReachBody","Drag"]:
		if claimed.get(victim,-1)!=id:return
		var hand:Vector3=brain._p(f,20);var part:int=int(g.get("part",-1))
		if part<0:
			var best:float=INF
			for candidate in [14,15,16,18,19,20,10]:
				if host.runtime.is_severed(victim,candidate):continue
				var gap:float=brain._p(tf,candidate).distance_to(hand)
				if gap<best:best=gap;part=candidate
		if part<0 or host.runtime.is_severed(victim,part):release(id);g["phase"]="Farewell";g["started"]=brain.time;return
		var center:Vector3=brain._p(tf,part);var q:Quaternion=host.ZUP*host.recovery._q(tf,part)
		var shape:Dictionary=host.agents[victim]["rig"][part]
		var offset:Vector3=(hand-center).limit_length(float(shape["radius"]))
		if g.has("anchor"):offset=q*Vector3(g["anchor"])
		var point:Vector3=center+offset
		brain._arm_pose(out,f,18,point,side-Vector3.UP)
		if phase=="ReachBody":
			sandbox.player_tools.crouch_pose(id,out,f,1.0,dt)
			if point.distance_to(hand)<0.11:
				g["part"]=part;g["anchor"]=q.inverse()*offset;g["phase"]="Drag";g["started"]=brain.time
			brain.gesture_drive(id,out,0.90,0.35,0.0, false,true)
		else:
			if point.distance_to(hand)>0.58:
				release(id);g["phase"]="Farewell";g["started"]=brain.time;return
			var impulse:Vector3=((hand-point)*900.0+(host.runtime.velocity(id)-host.runtime.velocity(victim))*35.0).limit_length(380.0)*dt
			host.runtime.impulse(victim,part,point,impulse);host.runtime.impulse(id,20,hand,-impulse)
			brain.gesture_drive(id,out,0.90,0.0,0.0,false,true)
	else:
		# A physically driven balanced crouch, with head and hands lowered.
		var blend:float=smoothstep(0.0,0.8,dt_phase)
		sandbox.player_tools.crouch_pose(id,out,f,blend,dt)
		brain._arm_pose(out,f,18,target+side*0.13,side-Vector3.UP)
		brain._arm_pose(out,f,14,target-side*0.13,-side-Vector3.UP)
		brain.gesture_drive(id,out,0.90,0.35*blend,0.0)
		brain._look(id,target)
	owned[id]=true
