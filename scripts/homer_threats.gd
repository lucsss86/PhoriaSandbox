extends RefCounted
const Fighters=preload("res://scripts/team_fighters.gd")
## Fictional threat perception and emotional reactions. All poses use native physical drives.
const GESTURES=["Startled","Hands up","Kneel surrender","Scared trembling","Plead","Give up","Relief","Reassure","Apologize","Shrug","Celebrate","Wipe tears","Call for help","Disbelief","Encourage","Worried","Exhausted"]
const FEAR_GESTURES=["Startled","Hands up","Kneel surrender","Scared trembling","Plead","Give up","Call for help"]
const MAX_SOUNDS=24
var brain
var host
var sandbox
var sounds:Array=[]
var enabled:bool=true
var hearing:bool=true
var surrender:bool=true
var reactions:bool=true
func _init(owner)->void:
	brain=owner;host=owner.host;sandbox=owner.sandbox
func clear()->void:sounds.clear()
func forget(id:int)->void:
	for b in sandbox.brains.values():
		var r:Dictionary=b.get("danger_response",{})
		if int(r.get("source",-1))==id:
			r["source"]=-1;r["identity"]=-1;r["direct"]=false;r["mode"]="Investigate";r["until"]=minf(float(r["until"]),brain.time+0.8)
	for event in sounds:
		if int(event["source"])==id:event["source"]=-1;event["identity"]=-1
func sound(origin:Vector3,source:int,radius:float)->void:
	if not enabled or not hearing or not brain.fear_enabled or not origin.is_finite():return
	if sounds.size()>=MAX_SOUNDS:sounds.pop_front()
	sounds.append({"point":origin,"source":source,"identity":brain.identities.get(source,-1),"radius":clampf(radius,1.0,42.0)})
func _valid_source(r:Dictionary)->bool:
	var source:int=int(r.get("source",-1))
	return source>=0 and sandbox._alive(source) and brain.identities.get(source,-2)==int(r.get("identity",-1))
func _eligible(id:int)->bool:
	if host.agents.get(id,{}).get("revamp_dummy",false) and int(host.agents[id].get("team",0))!=0:return false
	return sandbox.ai_enabled and id!=sandbox.hero and not Fighters.PROFILES.has(str(sandbox.roles.get(id,""))) and sandbox.brains.has(id) and brain.physical(id) and sandbox._alive(id) and not host._skate_owns(id)
func _safe(id:int)->bool:
	return not brain.blocked(id) and not brain.restrained.has(id) and not host.runtime.is_fallen(id) and (host.recovery.feet_supported(id) or host.runtime.is_balancing(id))
func _combat(id:int)->bool:
	return brain.actions.has(id) and str(brain.actions[id]["kind"]) in ["Punch","Gun aim","Threaten","Arrest","Suplex","Grapple hold","Tackle","Grapple","Dive"]
# Deterministic choice for a given personality and situation; no random reassignment each tick.
static func choose(courage:float,expressive:float,pressure:float,energy:float,direct:bool,known:bool,near:bool,allow_surrender:bool)->String:
	if direct and known:
		if courage>0.72 and energy>24.0 and pressure<0.94:return "Resist"
		if allow_surrender and (courage<0.43 or energy<16.0 or pressure>0.83):
			if pressure>0.88 and (energy<25.0 or courage<0.20):return "Give up"
			if expressive>0.55 and pressure>0.59:return "Plead"
			return "Hands up"
		if near and courage>0.54 and energy>25.0:return "Resist"
		return "Retreat"
	if courage<0.24 and pressure>0.54:return "Scared trembling"
	if pressure>0.48 and courage<0.68:return "Retreat"
	return "Investigate"
func aim(id:int,source:int)->void:
	if host.agents.get(id,{}).get("revamp_dummy",false) and source!=sandbox.hero:return
	if not enabled or not brain.fear_enabled or not _eligible(id) or not sandbox._alive(source) or id==source:return
	var p:Vector3=host.runtime.center(id);var at:Vector3=host.runtime.center(source)
	if p.distance_squared_to(at)>144.0 or not sandbox._visible(p+Vector3.UP*0.4,at+Vector3.UP*0.4):return
	_receive(id,at,source,0.66,true)
func floating_aim(id:int,origin:Vector3)->void:
	if not enabled or not brain.fear_enabled or not _eligible(id):return
	if not host.agents.get(id,{}).get("revamp_dummy",false) or int(host.agents[id].get("team",0))!=0:return
	_receive(id,origin,-1,0.66,false)
	var r:Dictionary=sandbox.brains[id].get("danger_response",{})
	if not r.is_empty():r["mode"]="Hands up" if surrender else "Retreat"
func missed_player_shot(source:int,hit:int)->void:
	if source!=sandbox.hero or not enabled or not surrender or not brain.fear_enabled:return
	var victim:int=brain.emotions.aim_victim
	if victim<0 or victim==hit or not _eligible(victim) or brain.time-brain.emotions.last_aim_contact>1.2:return
	if str(sandbox.roles.get(victim,""))!="Civilian" and not host.agents.get(victim,{}).get("revamp_dummy",false):return
	if brain.emotions.aim_identity!=int(brain.identities.get(victim,-2)):return
	var b:Dictionary=sandbox.brains[victim]
	var at:Vector3=host.runtime.center(source)
	if not sandbox._visible(host.runtime.center(victim)+Vector3.UP*0.25,at+Vector3.UP*0.25):return
	var old:Dictionary=b.get("danger_response",{})
	var mode:String="Kneel surrender" if float(brain._personality(victim).get("courage",0.5))<0.35 else "Hands up"
	b["danger_response"]={"source":source,"identity":brain.identities.get(source,-1),"point":at,"direct":true,"pressure":1.0,"mode":mode,"last":brain.time,"until":brain.time+8.0,"commit":brain.time+8.0,"next_action":brain.time,"forced":true}
	b["fear"]=1.0;b["move"]=Vector2.ZERO;b["run"]=false;b["state"]="Surrendering"
	b.erase("threat");b.erase("protect")
	if brain.actions.has(victim):brain.finish(victim)
	if _start(victim,mode,at,1.0):b["danger_response"]["next_action"]=brain.time+0.6
	brain.next_decision[victim]=brain.time
func process_sounds()->void:
	if sounds.is_empty():return
	var batch:Array=sounds;sounds=[]
	if not enabled or not hearing or not brain.fear_enabled:return
	# One strongest audible event per actor per tick, even for simultaneous shots.
	for id in sandbox.brains:
		if not _eligible(id):continue
		var p:Vector3=host.runtime.center(id);var best:float=0.0;var selected:Dictionary={}
		for event in batch:
			if id==int(event["source"]):continue
			var distance:float=p.distance_to(event["point"]);var radius:float=event["radius"]
			var strength:float=clampf(1.0-distance/radius,0.0,1.0)
			if strength>best:best=strength;selected=event
		if best<0.15:continue
		var point:Vector3=selected["point"]
		var visible:bool=sandbox._visible(p+Vector3.UP*0.4,point+Vector3.UP*0.25)
		if not visible:best*=0.62
		if best<0.12:continue
		var source:int=int(selected["source"]) if visible and _valid_source(selected) else -1
		if brain.cortex.social.active_participant(id,source):continue
		_receive(id,point,source,best*0.58,false)
		if host.agents.get(id,{}).get("revamp_dummy",false):
			var response:Dictionary=sandbox.brains[id].get("danger_response",{})
			if not response.is_empty() and not response.get("direct",false) and best>=0.30:response["mode"]="Retreat"
func _receive(id:int,point:Vector3,source:int,strength:float,direct:bool)->void:
	var b:Dictionary=sandbox.brains[id];var old:Dictionary=b.get("danger_response",{})
	var now:float=brain.time
	var same:bool=not old.is_empty() and now<float(old.get("until",0.0)) and (not direct or (bool(old.get("direct",false)) and source==int(old.get("source",-1))))
	var first:bool=not same
	var previous_mode:String=str(old.get("mode",""))
	if bool(old.get("forced",false)) and now<float(old.get("until",0.0)):
		if direct and source==int(old.get("source",-1)):old["until"]=maxf(float(old["until"]),now+5.0)
		return
	if not direct and same and bool(old.get("direct",false)):
		# An incidental sound must not erase or prolong a known direct aim.
		if source!=int(old.get("source",-1)):return
		point=old["point"];source=int(old["source"]);direct=true
	var pressure:float=clampf(maxf(float(b.get("fear",0.0))*0.65,float(old.get("pressure",0.0))*exp(-maxf(0.0,now-float(old.get("last",now)))/3.0))+strength*(1.0 if first else 0.24),0.0,1.0)
	if same and now-float(old.get("last",0.0))<0.20:
		old["until"]=maxf(float(old["until"]),now+3.0);return
	b["fear"]=maxf(float(b.get("fear",0.0)),pressure);b["concern_until"]=now+4.0
	var temper:Dictionary=brain._personality(id)
	var known:bool=source>=0 and sandbox._alive(source)
	var near:bool=known and host.runtime.center(id).distance_squared_to(host.runtime.center(source))<4.0
	var mode:String=choose(float(temper["courage"]),float(temper["expressiveness"]),pressure,brain.energy(id),direct,known,near,surrender)
	if same and now<float(old.get("commit",0.0)) and not (pressure>0.90 and str(old.get("mode",""))=="Resist"):
		mode=str(old.get("mode",mode))
	# Smart NPCs distinguish their own recorded fictional incident from a witnessed event.
	if direct and brain.living.is_officer(id):mode="Resist"
	if direct and brain.living.has(id) and brain.living.is_officer(source):
		var pr:Dictionary=brain.living.profiles[id]
		if pr.role in brain.living.HOSTILES and now<float(pr.get("own_incident_until",0.0)):
			mode=str(pr.get("encounter_choice",""))
			if mode=="":mode="Hands up" if float(pr.courage)<.55 or not brain._firearm(id) else "Resist"
			pr["encounter_choice"]=mode
	var record:Dictionary=old if same else {}
	record.merge({"source":source,"identity":brain.identities.get(source,-1),"point":point,"direct":direct,"pressure":pressure,"mode":mode,"last":now,"until":now+(5.0 if direct else 3.8)},true)
	if first or mode!=previous_mode:
		record["commit"]=now+1.4
	if first:
		record["startle"]=not direct and reactions and strength>0.16;record["voice_at"]=now;record["next_action"]=now
		if not _combat(id) and brain.actions.has(id) and _safe(id):brain.finish(id)
	if first or now>=float(record.get("memory_at",0.0)):
		brain.remember(id,"Threatened" if direct else "Heard gunfire",source,"fear",maxf(strength,pressure*0.65),point)
		record["memory_at"]=now+2.0
	b["danger_response"]=record
	# Existing witness threat logic is replaced for this event.
	b.erase("threat")
	brain.next_decision[id]=now
func _start(id:int,kind:String,point:Vector3,pressure:float)->bool:
	if not reactions or not _safe(id) or brain.actions.has(id):return false
	brain.emotions.release(id)
	brain.gesture(id,kind)
	if not brain.actions.has(id):return false
	var a:Dictionary=brain.actions[id];a["witness_point"]=point;a["pressure"]=pressure;a["danger_owned"]=true
	return true
func maintain(id:int)->void:
	if not sandbox.brains.has(id):return
	var b:Dictionary=sandbox.brains[id];var r:Dictionary=b.get("danger_response",{})
	if r.is_empty():return
	if not enabled or not brain.fear_enabled or not sandbox.ai_enabled:
		if brain.actions.has(id) and bool(brain.actions[id].get("danger_owned",false)):brain.finish(id)
		b.erase("danger_response");return
	if bool(r.get("direct",false)) and not _valid_source(r):
		r["direct"]=false;r["source"]=-1;r["identity"]=-1;r["mode"]="Investigate";r["until"]=minf(float(r["until"]),brain.time+0.8)
	if brain.time>=float(r["until"]):
		if brain.actions.has(id) and bool(brain.actions[id].get("danger_owned",false)):brain.finish(id)
		b.erase("danger_response");b["move"]=Vector2.ZERO;b["run"]=false
		if _safe(id) and not brain.actions.has(id) and not b.has("protect") and reactions and float(r["pressure"])>0.42:
			brain.remember(id,"Danger passed",-1,"happy",0.30,host.runtime.center(id))
			if brain.living.has(id):brain.living.expression(b,"Relief",1.2)
			else:brain.gesture(id,"Relief")
		return
	if not surrender and str(r["mode"]) in ["Hands up","Kneel surrender","Plead","Give up"]:r["mode"]="Retreat"
	if brain.actions.has(id) and bool(brain.actions[id].get("danger_owned",false)):
		var action:Dictionary=brain.actions[id];var kind:String=action["kind"]
		if _valid_source(r):action["witness_point"]=host.runtime.center(int(r["source"]))
		if not reactions or (kind!="Startled" and kind!="Call for help" and kind!=str(r["mode"]) and float(action["t"])>0.7):
			brain.finish(id);brain.next_decision[id]=brain.time;return
		# Keep hands raised through sustained threats instead of repeatedly restarting the pose.
		if kind==str(r["mode"]) and kind in ["Hands up","Kneel surrender","Plead","Give up","Scared trembling"]:
			action["duration"]=maxf(float(action["duration"]),float(action["t"])+minf(0.6,float(r["until"])-brain.time))
func decide(id:int,b:Dictionary,p:Vector3)->bool:
	var r:Dictionary=b.get("danger_response",{})
	if r.is_empty() or not enabled or not brain.fear_enabled:return false
	if not _safe(id):
		b["move"]=Vector2.ZERO;b["run"]=false;return true
	if b.has("protect") and not bool(r["direct"]):return false
	var point:Vector3=r["point"];var known:bool=_valid_source(r);var source:int=int(r["source"])
	if known:point=host.runtime.center(source)
	var mode:String=r["mode"];var pressure:float=r["pressure"]
	b["move"]=Vector2.ZERO;b["run"]=false
	if bool(r.get("startle",false)):
		r["startle"]=false;b["state"]="Startled by sound"
		if _start(id,"Startled",point,pressure):return true
	if brain.time>=float(r.get("voice_at",0.0)):
		brain.voice.speak(id,"angry" if mode=="Resist" else "fear",2);r["voice_at"]=brain.time+brain.rng.randf_range(1.8,3.2)
	if mode=="Resist" and known and bool(r["direct"]):
		b["state"]="Fighting back";brain.focus[id]=source
		var gap:float=p.distance_to(point)
		if gap<1.5 and sandbox._visible(p+Vector3.UP*0.25,point+Vector3.UP*0.25) and brain.energy(id)>15.0:
			if brain.time>=float(r.get("next_action",0.0)):
				r["next_action"]=brain.time+0.85
				if brain.attack(id,source,"Punch",brain._direction_choice(id,source),0.55):return true
		elif gap<6.0 and brain._firearm(id) and brain.time>=float(r.get("next_action",0.0)):
			r["next_action"]=brain.time+2.0
			if sandbox._visible(p+Vector3.UP*0.3,point+Vector3.UP*0.3) and brain._gun(id,source):return true
		# Unarmed resistance is a defensive guard unless close enough for existing melee.
		brain.gesture(id,"Box guard",source if gap<2.0 else -1);brain._look(id,point);return true
	if mode=="Retreat":
		b["state"]="Retreating from danger"
		var away:Vector3=p-point;away.y=0.0
		if away.length_squared()<0.01:away=Vector3.BACK
		brain._go(id,b,p,p+away.normalized()*4.0,brain.energy(id)>15.0)
		brain._look(id,point)
		if reactions and Vector2(b["move"]).length()<0.1 and brain.time>=float(r.get("next_action",0.0)):
			r["next_action"]=brain.time+2.0;_start(id,"Call for help",point,pressure)
		return true
	if mode=="Investigate":
		b["state"]="Listening for danger";brain._look(id,point)
		return true
	b["state"]=mode
	if brain.time>=float(r.get("next_action",0.0)):
		r["next_action"]=brain.time+0.6
		_start(id,mode,point,pressure)
	return true
func surrendering(id:int)->bool:
	if not sandbox.brains.has(id):return false
	var r:Dictionary=sandbox.brains[id].get("danger_response",{})
	return enabled and surrender and brain.fear_enabled and brain.time<float(r.get("until",0.0)) and str(r.get("mode","")) in ["Hands up","Kneel surrender","Plead","Give up"]
func pose(id:int,f:PackedFloat32Array,a:Dictionary,dir:Vector3,dt:float)->void:
	var kind:String=a["kind"];var t:float=a["t"];var duration:float=a["duration"]
	if not _safe(id) and kind!="Give up":brain.finish(id);return
	if host.runtime.is_fallen(id) and (brain._p(f,12)-brain._p(f,0)).normalized().y<0.60:brain.finish(id);return
	var out:PackedFloat32Array=f.duplicate();var head:Vector3=brain._p(f,12);var chest:Vector3=brain._p(f,10)
	var side:Vector3=(brain._p(f,18)-brain._p(f,14)).normalized()
	var heading:float=host.recovery._body_heading(f);var front:=Vector3(-sin(heading),0,-cos(heading))
	var pressure:float=clampf(float(a.get("pressure",0.65)),0.0,1.0)
	var envelope:float=smoothstep(0.0,0.16,t)*(1.0-smoothstep(duration-0.18,duration,t))
	var tremor:Vector3=Vector3(sin(t*29.0+float(id)),sin(t*34.0+float(id)*0.7),cos(t*23.0))*0.018*pressure
	var l:Vector3=chest-side*0.26+front*0.20;var r:Vector3=chest+side*0.26+front*0.20;var leg:float=0.0
	match kind:
		"Startled":
			l=head-side*0.20+front*0.09;r=head+side*0.20+front*0.09
		"Hands up","Kneel surrender":
			l=head-side*0.30+Vector3.UP*0.20+front*0.12;r=head+side*0.30+Vector3.UP*0.20+front*0.12
			if kind=="Kneel surrender":leg=smoothstep(0.18,1.15,t)*envelope
		"Scared trembling":
			l=chest-side*0.10+front*0.25+Vector3.UP*0.09;r=chest+side*0.10+front*0.25+Vector3.UP*0.09
		"Plead","Give up":
			var lift:float=0.08+sin(t*4.0)*0.055
			l=chest-side*0.085+front*0.34+Vector3.UP*lift;r=chest+side*0.085+front*0.34+Vector3.UP*lift
			if kind=="Give up":leg=smoothstep(0.1,0.8,t)*envelope
		"Relief":
			l=chest-side*0.25+front*0.10-Vector3.UP*0.15;r=chest+front*0.14
		"Reassure":
			l=chest-side*0.23+front*(0.22+sin(t*5.0)*0.05);r=chest+side*0.23+front*0.24
		"Apologize":
			l=chest+front*0.12-side*0.06;r=chest+side*0.22+front*0.22+Vector3.UP*sin(t*4.0)*0.07
		"Shrug":
			l=chest-side*0.38+Vector3.UP*0.10;r=chest+side*0.38+Vector3.UP*0.10
		"Celebrate":
			l=head-side*0.25+Vector3.UP*(0.27+sin(t*6.0)*0.06);r=head+side*0.25+Vector3.UP*(0.27+cos(t*6.0)*0.06)
		"Wipe tears":
			l=head-front*0.02-side*0.10-Vector3.UP*0.04;r=chest+front*0.12+side*0.16
		"Disbelief":
			l=head-side*0.16+front*0.03;r=head+side*0.16+front*0.03
		"Encourage":
			l=chest-side*0.22+front*0.21;r=chest+side*0.24+front*(0.18+0.07*sin(t*7.0))+Vector3.UP*0.20
		"Worried":
			l=head+front*0.11-side*0.09-Vector3.UP*0.10;r=chest+side*0.09+front*0.10
		"Exhausted":
			l=chest-side*0.19-Vector3.UP*0.48+front*0.09;r=chest+side*0.19-Vector3.UP*0.48+front*0.09
		"Call for help":
			l=head-side*0.33+Vector3.UP*(0.18+sin(t*9.0)*0.08);r=head+front*0.12-Vector3.UP*0.12
	if kind in FEAR_GESTURES:l+=tremor;r-=tremor
	for upper in [14,18]:
		if host.runtime.is_severed(id,upper) or host.runtime.is_severed(id,upper+1) or host.runtime.is_severed(id,upper+2):continue
		brain._arm_pose(out,f,upper,l if upper==14 else r,side*(-1.0 if upper==14 else 1.0)-Vector3.UP)
	if leg>0.0 and not host.runtime.is_severed(id,1) and not host.runtime.is_severed(id,4):
		sandbox.player_tools.crouch_pose(id,out,f,leg,dt,kind=="Kneel surrender")
		if kind=="Kneel surrender":_kneel_targets(id,out,f,front,leg)
	else:leg=0.0
	brain.gesture_drive(id,out,0.98*envelope,(0.95 if kind=="Kneel surrender" else 0.78)*leg,0.0,true,true,0.4 if kind=="Kneel surrender" else -1.0)
	if t>=float(a.get("gaze_at",0.0)):
		a["gaze_at"]=t+0.12
		var target:Vector3=head+dir*1.0
		if kind in ["Give up","Wipe tears","Relief","Apologize","Exhausted","Worried"]:target-=Vector3.UP*0.35
		elif kind=="Plead":target+=Vector3.UP*0.10
		brain._look(id,target)

# One knee lowers behind the planted foot; native balance and the physical ground remain active.
# Derive each leg axis from its real joint anchors rather than treating shin centres as knees.
func _kneel_targets(id:int,out:PackedFloat32Array,f:PackedFloat32Array,front:Vector3,blend:float)->void:
	var rig:Array=host.agents[id]["rig"]
	for part in [1,2,4,5]:
		if host.runtime.is_severed(id,part):continue
		var child:int=part+1
		var own:Array=rig[part]["anchor"];var end:Array=rig[child]["anchor_parent"]
		var local_axis:=Vector3(end[0]-own[0],end[1]-own[1],end[2]-own[2]).normalized()
		var q:Quaternion=host.recovery._q(f,part)
		var desired:Vector3=Vector3.DOWN
		match part:
			1:desired=(Vector3.DOWN+front*0.18).normalized()
			2:desired=(-front+Vector3.DOWN*0.12).normalized()
			4:desired=(front*0.85+Vector3.DOWN*0.52).normalized()
			5:desired=(Vector3.DOWN-front*0.06).normalized()
		var target:Quaternion=Quaternion((q*local_axis).normalized(),brain._native_vec(desired).normalized())*q
		target=q.slerp(target.normalized(),blend).normalized()
		var j:int=part*7+3;out[j]=target.x;out[j+1]=target.y;out[j+2]=target.z;out[j+3]=target.w
