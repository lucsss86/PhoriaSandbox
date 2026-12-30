extends RefCounted
## Host decision layer. The native Delirium solver owns all physical actors.
const GripModel=preload("res://scripts/floating_weapon.gd")
const Fighters=preload("res://scripts/team_fighters.gd")
const WaveMotion=preload("res://scripts/homer_wave.gd")
const Locomotion=preload("res://scripts/homer_locomotion.gd")
var locomotion
const Exploration=preload("res://scripts/homer_exploration.gd")
var exploration
const Situations=preload("res://scripts/homer_situations.gd")
const WeaponFX=preload("res://scripts/sandbox_weapon_fx.gd")
var situations
var situational_learning:=true
const Emotions=preload("res://scripts/homer_emotions.gd")
var emotions
const Threats=preload("res://scripts/homer_threats.gd")
var threats
const LivingNPCs=preload("res://scripts/living_npcs.gd")
var living
const Cortex=preload("res://scripts/cortex.gd")
var cortex
var next_decision:Dictionary={}
var turn_sent:Dictionary={}
var turn_point:Dictionary={}
const DECISION_INTERVAL:float=0.18
const TURN_REFRESH:float=0.045
var combat_player_move:=Vector2.ZERO
const Voice=preload("res://scripts/homer_voice.gd")
var voice
var health_seen:Dictionary={}
var cut_seen:Dictionary={}
var dying:Dictionary={}
var fatal_motion:Dictionary={}
var last_fatal_variant:int=-1
const FATAL_DROP=0
const FATAL_STUMBLE=1
const FATAL_CURL=2
const FATAL_STIFF=3
var gaze_until:Dictionary={}
var focus:Dictionary={}
var restrained:Dictionary={}
var throws:Dictionary={}
var host
var sandbox
var rng:=RandomNumberGenerator.new()
var actions:Dictionary={}
var arena_arrows=preload("res://scripts/arena_arrows.gd").new()
var relationships:Dictionary={}
var learned:Dictionary={}
var ground_wait:Dictionary={}
var custom_rise:Dictionary={}
var custom_rise_retry:Dictionary={}
var pointing:Dictionary={}
var looking:Dictionary={}
var walk_net:=""
var time:=0.0
var decision_clock:=0.0
var aggression:=0.65
var social:=true
var fear_enabled:=true
var gun_pickup:=true
var witness_reactions:=true
var bandit_threats:=true
var native_aim:Dictionary={}
var use_learned:=false
var walk_pace:=1.0
var emotional_memory:=true
var memories:Dictionary={}
var identities:Dictionary={}
var next_identity:=1
var turning:Dictionary={}
var combat_skill:Dictionary={}
var queued_combat:Dictionary={}
var death_finalized:Dictionary={}
var stamina:Dictionary={}
var stamina_wait:Dictionary={}
var player_sequence:Array=[]
var manual_vectors:Dictionary={}
var manual_grab:=false
var manual_guard:=false
# Per-victim throttle for exceptional blunt-impact ShotTask requests.
var heavy_contact_until:Dictionary={}
var manual_active:Dictionary={}
var hand_links:Dictionary={}
const PUNCH_DIRS=["Up","Down","Left","Right"]
const STAMINA_MAX=100.0

var player_aiming:Dictionary={}
var player_fire_pending:=false
var player_fire_at:=Vector3.INF
var player_fire_deadline:=0.0
var player_next_fire:=0.0

func register(id:int)->void:
	identities[id]=next_identity;next_identity+=1;memories[id]=[];combat_skill[id]={};stamina[id]=STAMINA_MAX
func remember(id:int,kind:String,other:int,feeling:String,weight:float,point:Vector3)->void:
	if not emotional_memory or not sandbox.brains.has(id) or not physical(id):return
	if not identities.has(id):register(id)
	var who:int=int(identities.get(other,-1))
	var entries:Array=memories[id]
	# Merge repeated events briefly instead of flooding the memory on every simulation step.
	if not entries.is_empty():
		var last:Dictionary=entries.back()
		if last["kind"]==kind and last["who"]==who and time-float(last["time"])<1.25:
			last["weight"]=maxf(float(last["weight"]),weight);last["time"]=time;return
	entries.append({"kind":kind,"who":who,"name":str(sandbox.roles.get(other,"World")),"emotion":feeling,"weight":clampf(weight,0,1),"time":time,"point":point})
	if entries.size()>48:entries.pop_front()
func memory_bias(id:int,other:int)->float:
	if not emotional_memory or not identities.has(other):return 0.0
	var result:=0.0;var who:int=identities[other]
	for event in memories.get(id,[]):
		if int(event["who"])!=who:continue
		var fade:float=exp(-maxf(0.0,time-float(event["time"]))/180.0)
		var sign_value:float=0.35 if event["emotion"]=="happy" else -0.5 if event["emotion"] in ["anger","fear"] else 0.0
		result+=float(event["weight"])*fade*sign_value
	return clampf(result,-0.7,0.6)
func recall(id:int,b:Dictionary)->void:
	if not emotional_memory:
		b["sadness"]=0.0;b["joy"]=0.0;return
	var entries:Array=memories.get(id,[])
	if entries.is_empty():return
	var fear:=0.0;var anger:=0.0;var sadness:=0.0;var joy:=0.0
	for event in entries:
		var v:float=float(event["weight"])*exp(-maxf(0.0,time-float(event["time"]))/85.0)
		match str(event["emotion"]):
			"fear":fear=maxf(fear,v)
			"anger":anger=maxf(anger,v)
			"sad":sadness=maxf(sadness,v)
			"happy":joy=maxf(joy,v)
	b["fear"]=maxf(float(b.get("fear",0.0)),fear*0.58)
	b["anger"]=maxf(float(b.get("anger",0.0)),anger*0.48)
	b["sadness"]=sadness;b["joy"]=joy
func memory_summary(id:int)->String:
	var entries:Array=memories.get(id,[])
	if entries.is_empty():return situations.summary(id)+"\nNo emotional memories yet."
	var lines:=PackedStringArray()
	for i in range(entries.size()-1,maxi(-1,entries.size()-9),-1):
		var e:Dictionary=entries[i]
		lines.append("%s · %s · %s · %ds ago"%[e["kind"],e["name"],e["emotion"],int(time-float(e["time"]))])
	return situations.summary(id)+"\n"+"\n".join(lines)

func _init(studio,controller)->void:
	host=studio;sandbox=controller;rng.randomize();voice=Voice.new(host);locomotion=Locomotion.new(host);emotions=Emotions.new(self);threats=Threats.new(self);exploration=Exploration.new(self);situations=Situations.new(self);living=LivingNPCs.new(self);cortex=Cortex.new(self)
	if FileAccess.file_exists("user://walk.net"):walk_net=ProjectSettings.globalize_path("user://walk.net")
func clear()->void:
	arena_arrows.clear()
	reaction_gun_intent.clear()
	cortex.clear();living.clear();emotions.clear();threats.clear();exploration.clear();situations.clear()
	locomotion.clear();next_decision.clear();turn_sent.clear();turn_point.clear()
	heavy_contact_until.clear();combat_skill.clear();queued_combat.clear();stamina.clear();stamina_wait.clear();player_sequence.clear();manual_vectors.clear();hand_links.clear();manual_active.clear();manual_grab=false;manual_guard=false;player_aiming.clear();player_fire_pending=false;player_fire_at=Vector3.INF;player_next_fire=0.0
	voice.clear();memories.clear();identities.clear();turning.clear();native_aim.clear();health_seen.clear();cut_seen.clear();dying.clear();fatal_motion.clear();death_finalized.clear();throws.clear();gaze_until.clear();focus.clear();restrained.clear();actions.clear();relationships.clear();learned.clear();ground_wait.clear();custom_rise.clear();custom_rise_retry.clear();pointing.clear();looking.clear();time=0.0;decision_clock=0.0
func direct_actor(id:int)->bool:
	return host.recovery.states.get(id,{}).get("kind","")=="npc_direct"
func remove(id:int)->void:
	if direct_actor(id):host.recovery.npc_release(id)
	reaction_gun_intent.erase(id)
	cortex.forget(id);living.forget(id);emotions.forget(id);threats.forget(id);exploration.remove(id);situations.forget(id)
	locomotion.remove(id);next_decision.erase(id);turn_sent.erase(id);turn_point.erase(id)
	heavy_contact_until.erase(id);combat_skill.erase(id);queued_combat.erase(id);stamina.erase(id);stamina_wait.erase(id);manual_active.erase(id);hand_links.erase(id);player_aiming.erase(id)
	voice.remove(id);memories.erase(id);identities.erase(id);turning.erase(id);native_aim.erase(id);health_seen.erase(id);cut_seen.erase(id);dying.erase(id);fatal_motion.erase(id);death_finalized.erase(id);throws.erase(id);gaze_until.erase(id);focus.erase(id);restrained.erase(id);
	for b in sandbox.brains.values():
		for field in ["witness","threat","witness_conflict"]:
			if b.has(field) and id in [int(b[field].get("victim",-1)),int(b[field].get("source",-1)),int(b[field].get("target",-1))]:b.erase(field)
	for k in focus.keys():
		if focus[k]==id:focus.erase(k)
	for k in restrained.keys():
		if restrained[k]==id:
			restrained.erase(k)
			if host.agents.has(k) and not host.recovery.shot_locked(k):host.runtime.follow_mask(k,PackedFloat32Array(),0.0,0.0,0.0)
	actions.erase(id);learned.erase(id);ground_wait.erase(id);custom_rise.erase(id);custom_rise_retry.erase(id);pointing.erase(id);looking.erase(id)
	for key in relationships.keys():
		if key.begins_with(str(id)+":") or key.ends_with(":"+str(id)):relationships.erase(key)
	for other in actions.keys():
		if int(actions[other].get("target",-1))==id:finish(other)
func physical(id:int)->bool:
	return host.agents.get(id,{}).get("animated_npc",false) or living.has(id) or (host.mechanisms!=null and host.mechanisms.chips.has(id) and host.session_mode not in [3,4] and not (host.lan!=null and (host.lan.ready_for_clients or host.lan.world_ready))) or sandbox.roles.get(id,"Homer") in ["Homer AI","Civilian","Cop","Bandit","Sheriff","Controlled Homer","Mutated Homer","Distorted Homer"] or Fighters.PROFILES.has(str(sandbox.roles.get(id,"")))
func blocked(id:int)->bool:
	return not sandbox._alive(id) or host.drag_id==id or host.recovery.frozen.has(id) or host.recovery.shot_locked(id) or host.recovery.rising(id) or host.freefall_actors.has(id) or (host.runtime.task_running(id) and not actions.has(id)) or (id!=sandbox.hero and host.runtime.is_fallen(id) and not host.runtime.is_balancing(id)) or host._awareness_busy(id) or host._native_owns(id) or host.taxi_holds.has(id) or (host.injuries!=null and host.injuries.owns(id))
func _pair(a:int,b:int)->String:return "%d:%d"%[mini(a,b),maxi(a,b)]
func relation(a:int,b:int)->float:
	var key:=_pair(a,b)
	if not relationships.has(key):
		var x:int=host.agents[a].get("team",0);var y:int=host.agents[b].get("team",0)
		var base:float=0.35 if x==y and x!=0 else (-0.45 if x!=y and x!=0 and y!=0 else 0.05)
		relationships[key]=clampf(base+rng.randf_range(-0.45,0.45),-1,1)
	return clampf(float(relationships[key])+memory_bias(a,b),-1.0,1.0)
func hostile(a:int,b:int)->bool:
	if host.fighting_disabled:return false
	if a==b:return false
	var x:String=sandbox.roles.get(a,"");var y:String=sandbox.roles.get(b,"")
	if (x in ["Cop","Sheriff"] and y=="Bandit") or (x=="Bandit" and y in ["Cop","Sheriff"]):return true
	return relation(a,b)<-0.30-(1.0-aggression)*0.6
func _p(f:PackedFloat32Array,i:int)->Vector3:return Vector3(f[i*7],f[i*7+2],-f[i*7+1])
func _v(v:Vector3)->String:return "%.4f,%.4f,%.4f"%[v.x,-v.z,v.y]
func _look(id:int,at:Vector3)->void:
	gaze_until[id]=time+0.45
	if not looking.has(id):host.runtime.message(id,"bodyBalance useHeadLook=false")
	var prefix:String="headLook " if looking.has(id) else "headLook start=true "
	if host.runtime.message(id,prefix+"pos="+_v(at)+" alwaysLook=true alwaysEyesHorizontal=true stiffness=9 damping=1")>=0:looking[id]=true
func _point(id:int,at:Vector3,left:bool=false)->void:
	var prefix:String="pointArm " if pointing.has(id) and bool(pointing[id])==left else "pointArm start=true "
	if host.runtime.message(id,WaveMotion.point_message(at,left,prefix.begins_with("pointArm start=true")))>=0:pointing[id]=left
func finish(id:int)->void:
	if not actions.has(id):return
	var previous:Dictionary=actions[id]
	var kind:String=previous["kind"];actions.erase(id)
	if previous.get("rear_hold",false):
		var other:int=previous.target
		if restrained.get(other,-1)==id:restrained.erase(other)
		for actor in [id,other]:
			if host.agents.has(actor) and not host.recovery.shot_locked(actor) and not host._awareness_busy(actor):
				host.runtime.stable_combat(actor,PackedFloat32Array(),PackedFloat32Array(),2,.35)
	if previous.get("standoff",false):living.end_standoff(id)
	if kind in ["Push prop","Lift prop","Kick prop"]:
		var success:bool=bool(previous.get("contact",false)) and float(previous.get("progress",0.0))>.06
		living.learn(id,kind,1.0 if success else 0.0);cortex.motor_result(id,kind,success)
	if kind=="Gun aim":living.learn(id,"weapon handling",1.0 if previous.get("fired",false) else 0.0)
	if kind in ["Push prop","Lift prop","Kick prop"] and host.agents.has(id):host.agents[id].erase("crouch_height")
	if host.agents.has(id) and (host.recovery.shot_locked(id) or host.runtime.task_running(id) or host.freefall_actors.has(id) or host.runtime.is_dead(id) or (host.runtime.is_fallen(id) and not host.runtime.is_balancing(id))):
		pointing.erase(id);looking.erase(id);native_aim.erase(id)
		for k in restrained.keys():
			if restrained[k]==id:restrained.erase(k)
		return
	if kind in ["Push prop","Lift prop","Kick prop"] and host.agents.has(id):
		host.agents[id].erase("crouch_height")
		host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
	if kind in ["Team swing","Bow draw"] and host.agents.has(id):
		host.runtime.hazard_body(id,PackedFloat32Array(),0.0,0.0,0.0)
		host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
	if kind=="Punch":
		if host.agents.has(id):host.runtime.hazard_body(id,PackedFloat32Array(),0.0,0.0,0.0)
		if host.agents.has(id) and not host.recovery.shot_locked(id) and host.runtime.is_balancing(id):host.runtime.message(id,"setStiffness bodyStiffness=9.0 damping=1.0 mask=ua")
		_learn_move(id,str(previous.get("clip","")),(0.10 if bool(previous.get("guarded",false)) else 1.0) if bool(previous.get("hit",false)) else -0.25)
		_learn_move(id,"direction:"+str(previous.get("direction","Right")),(0.2 if bool(previous.get("guarded",false)) else 1.0) if bool(previous.get("hit",false)) else -0.30)
		if sandbox.brains.has(id):sandbox.brains[id]["next_attack"]=time+lerpf(0.35,0.08,energy(id)/100.0)
		var opponent:int=int(previous.get("target",-1));var chain:int=int(previous.get("chain",0))
		if id!=sandbox.hero and physical(id) and not blocked(id) and sandbox._alive(opponent) and bool(previous.get("hit",false)) and chain<2 and not bool(previous.get("guarded",false)):
			if host.runtime.center(id).distance_to(host.runtime.center(opponent))<1.6:
				var next_dir:String=_direction_choice(id,opponent)
				if next_dir==previous.get("direction",""):next_dir="Left" if next_dir!="Left" else "Right"
				_queue(id,{"target":opponent,"kind":"Punch","direction":next_dir,"power":0.65,"chain":chain+1})
	if kind in ["Gun aim","Threaten"] and host.agents.has(id) and not host.recovery.shot_locked(id):
		host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		host.runtime.walk(id,0.0,0.0,host.yaw)
	if native_aim.has(id):
		native_aim.erase(id)
		if host.agents.has(id):host.runtime.set_attacker(id,PackedFloat32Array(),0)
	if not host.agents.has(id):return
	if kind in ["Push prop","Lift prop","Kick prop","Punch","Box guard","Hands head","Hand mouth","Hands mouth","Cross arms","Suplex","Grapple hold","Arrest"] and not host._awareness_busy(id):host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
	if kind in ["Arrest","Grapple hold","Suplex"]:
		for k in restrained.keys():
			if restrained[k]==id:
				restrained.erase(k)
				if host.agents.has(k) and not host.recovery.shot_locked(k) and not host._awareness_busy(k):host.runtime.follow_mask(k,PackedFloat32Array(),0.0,0.0,0.0)
	if kind in Threats.GESTURES or kind in ["Push prop","Lift prop","Kick prop"]:host.agents[id].erase("crouch_height")
	if host.recovery.shot_locked(id) or host.runtime.is_dead(id):
		pointing.erase(id);looking.erase(id);return
	if kind in ["Wave","Gesture","Handhold","Hug","Fist bump","Box guard","Gun aim","Threaten"]:
		if not host._awareness_busy(id):host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		host.runtime.message(id,"pointArm start=false");pointing.erase(id)
	if kind=="Fear curl":
		host.runtime.message(id,"bodyFoetal start=false")
		if host.runtime.is_balancing(id):host.runtime.message(id,"bodyBalance useHeadLook=false")
	if kind=="Native wave":host.runtime.message(id,"wave start=false")
	if kind in Threats.GESTURES:
		if not host.recovery.shot_locked(id) and not host.recovery.rising(id) and not host._awareness_busy(id) and not host.freefall_actors.has(id):host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
func _stop_learned(id:int)->void:
	if learned.has(id):
		learned.erase(id)
		if host.agents.has(id):host.runtime.learned_walk(id,"",1.0)
func move(id:int,stick:Vector2,heading:float,run:bool)->void:
	if host.agents.get(id,{}).get("animated_npc",false):
		return # The direct NPC tick below is the sole locomotion owner.
	if blocked(id) or actions.has(id):return
	if host.injuries!=null:
		var mobility:float=host.injuries.mobility(id)
		stick*=mobility
		if mobility<0.75:run=false
	if (not host.recovery.feet_supported(id) and not host.runtime.is_balancing(id)) or host.runtime.is_fallen(id) or host.runtime.is_severed(id,1) or host.runtime.is_severed(id,4):
		host.runtime.walk(id,0.0,0.0,heading);return
	var magnitude:float=stick.length()
	if magnitude<0.10:
		if id==sandbox.hero:
			var frame:PackedFloat32Array=host.runtime.part_frames(id)
			if frame.size()==147:heading=host.recovery._body_heading(frame)
		_stop_learned(id);host.runtime.walk(id,0.0,0.0,heading);return
	# Same calibrated walking pace for all physical Homers, including manual hands.
	var gait:float=walk_pace if not run else 1.0
	# Camera-facing player locomotion uses the native physical balancer with separate travel/facing.
	# The forward-only learned owner remains available to AI, but cannot enforce this separation.
	var directional_player:bool=id==sandbox.hero and sandbox.player_tools.active()
	if use_learned and not living.has(id) and not directional_player and not Fighters.PROFILES.has(str(sandbox.roles.get(id,""))) and not walk_net.is_empty() and str(host.agents[id].get("body","Average"))=="Average":
		var cycle:float=0.58 if run else 1.0
		if not learned.has(id) and host.runtime.velocity(id).length()<0.45:
			var ok:int=host.runtime.learned_walk(id,walk_net,cycle)
			if ok>=0:learned[id]=cycle
			else:walk_net="";host._set_status("Walk network rejected; native physical stick fallback")
		# A learned network has its own gait owner. Do not superimpose root impulses.
		if learned.has(id):
			host.runtime.walk(id,stick.x*gait,stick.y*gait,heading);return
	else:_stop_learned(id)
	var wish:Vector3=Vector3(cos(heading),0,-sin(heading))*stick.x+Vector3(-sin(heading),0,-cos(heading))*stick.y
	var frame:PackedFloat32Array=host.runtime.part_frames(id)
	if frame.size()==147 and wish.length_squared()>0.01:
		var desired:float=atan2(-wish.x,-wish.z)
		var angle:float=absf(wrapf(desired-host.recovery._body_heading(frame),-PI,PI))
		if angle>0.14 and id!=sandbox.hero and not emotions.dragging(id) and not (living.has(id) and stick.y<-.05):
			if host.awareness_controller==null or not host.awareness_controller.owns_gaze(id):_turn_toward(id,host.runtime.center(id)+wish.normalized()*2.0)
			# Retain stepping authority; do not stall the legs throughout a turn.
			gait*=lerpf(0.72,1.0,1.0-clampf(angle/PI,0.0,1.0))
		elif turning.has(id):turning[id]=time+0.12
	locomotion.drive(id,stick*gait,heading,run,frame,id!=sandbox.hero and not emotions.dragging(id) and not (living.has(id) and stick.y<-.05))
	if living.has(id) and wish.length_squared()>.01 and frame.size()==147 and not emotions.dragging(id):
		_face_target(id,frame,host.runtime.center(id)+(Vector3(-sin(heading),0,-cos(heading)) if stick.y<-.05 else wish.normalized())*2.0)
func _learn_move(id:int,clip:String,reward:float)->void:
	if clip.is_empty() or not combat_skill.has(id):return
	var table:Dictionary=combat_skill[id]
	var data:Dictionary=table.get(clip,{"uses":0,"score":0.0})
	data["uses"]=int(data["uses"])+1;data["score"]=lerpf(float(data["score"]),reward,0.28);table[clip]=data
func combat_summary(id:int)->String:
	var table:Dictionary=combat_skill.get(id,{})
	if table.is_empty():return "No combat experience yet."
	var lines:=PackedStringArray()
	for clip in table:
		lines.append("%s: %d tries, score %.2f"%[clip,int(table[clip]["uses"]),float(table[clip]["score"])])
	return " | ".join(lines)
func energy(id:int)->float:return float(stamina.get(id,STAMINA_MAX))
func _spend(id:int,cost:float)->bool:
	if energy(id)<cost:return false
	stamina[id]=maxf(0.0,energy(id)-cost);stamina_wait[id]=time+0.48
	return true
# Punches never require a minimum energy budget; exhaustion reduces cadence only.
func strike_pace(id:int)->float:return lerpf(0.48,1.0,clampf(energy(id)/STAMINA_MAX,0.0,1.0))
func spend_strike(id:int,cost:float)->void:
	stamina[id]=maxf(0.0,energy(id)-cost);stamina_wait[id]=time+0.48
func _queue(id:int,command:Dictionary)->void:
	var q:Array=queued_combat.get(id,[])
	if q.size()<3:q.append(command)
	queued_combat[id]=q
func _direction_choice(id:int,target:int)->String:
	var table:Dictionary=combat_skill.get(id,{})
	var best:float=-100.0;var chosen:String="Right"
	for d in PUNCH_DIRS:
		var entry:Dictionary=table.get("direction:"+d,{"score":0.0,"uses":0})
		var v:float=float(entry["score"])+0.4/sqrt(1.0+float(entry["uses"]))+rng.randf_range(-0.18,0.18)
		if actions.has(target) and actions[target]["kind"]=="Box guard" and d=="Down":v+=0.24
		if v>best:best=v;chosen=d
	return chosen
func _choose_clip(id:int,kind:String,direction:String="")->String:
	var choices:Array=["hero_melee_hook_l","hero_melee_hook_r","base_melee_jab","base_melee_cross_r","hero_melee_uppercut_r"]
	if kind=="Slap":choices=["civilian_melee_hook_r","civilian_melee_hook_l"]
	elif kind=="Boxing":choices=["base_melee_jab","base_melee_cross_r","hero_melee_hook_l"]
	if direction=="Left":choices=["hero_melee_hook_l","civilian_melee_jab","bandit_melee_l_hook"]
	elif direction=="Right":choices=["hero_melee_hook_r","base_melee_cross_r","cop_melee_r_cross"]
	elif direction=="Up":choices=["hero_melee_uppercut_r","base_melee_cross_r"]
	elif direction=="Down":choices=["civilian_melee_jab","bandit_melee_jab","base_melee_jab"]
	var table:Dictionary=combat_skill.get(id,{})
	var best:float=-100.0;var chosen:String="hero_melee_hook_r"
	for clip in choices:
		if not host.recovery.clips.has(clip):continue
		var d:Dictionary=table.get(clip,{"uses":0,"score":0.0})
		var value:float=float(d["score"])+0.35/sqrt(1.0+float(d["uses"]))+rng.randf_range(-0.32,0.32)
		if value>best:best=value;chosen=clip
	return chosen
func attack(id:int,target:int,kind:String="Punch",direction:String="",power:float=0.55,chain:int=0)->bool:
	if host.fighting_disabled:return false
	if blocked(id) or restrained.has(id):return false
	power=clampf(power,0.15,1.0)
	if direction.is_empty():direction=_direction_choice(id,target)
	if actions.has(id):
		if id==sandbox.hero and actions[id]["kind"]=="Punch":_queue(id,{"target":target,"kind":kind,"direction":direction,"power":power,"chain":chain})
		return false
	if not host.recovery.active(id) and (host.runtime.is_fallen(id) or not host.recovery.feet_supported(id)):return false
	if target>=0 and not sandbox._alive(target):return false
	var clip:String=_choose_clip(id,kind,direction)
	if not host.recovery.clips.has(clip):return false
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return false
	var hand:int=16 if clip.ends_with("_l") or clip.ends_with("_jab") or clip.contains("_l_hook") else 20
	if host.runtime.is_severed(id,hand) or (host.injuries!=null and not host.injuries.usable(id,hand)):
		hand=36-hand
		clip="hero_melee_hook_l" if hand==16 else "base_melee_cross_r"
		if not host.recovery.clips.has(clip) or host.runtime.is_severed(id,hand) or (host.injuries!=null and not host.injuries.usable(id,hand)):return false
	living.motion.release(id)
	var fatigue_pace:float=strike_pace(id)
	spend_strike(id,8.0+power*8.0)
	_release_manual(id)
	if host.awareness_controller!=null:host.awareness_controller.interrupt(id)
	_stop_learned(id);host._release_native_authority(id);host.recovery.interrupt_action(id);
	if not direct_actor(id):host.recovery.cancel(id);host.runtime.animated(id,0);host.runtime.walk(id,0.0,0.0,host.yaw)
	if target>=0:focus[id]=target
	voice.speak(id,"effort",1)
	var pace:float=host.combat_pace*lerpf(0.85,1.15,power)*fatigue_pace
	var duration:float=clampf(float(host.recovery.clips[clip]["duration"])/pace,0.34,1.35)
	actions[id]={"kind":"Punch","label":kind,"clip":clip,"target":target,"t":0.0,"duration":duration,"hit":false,"hand":hand,"previous":_p(f,hand),"turn_wait":0.0,"support_wait":0.0,"committed":false,"direction":direction,"power":power,"chain":chain,"strafe":rng.randf_range(-0.65,0.65)}
	return true
func _player_target()->int:
	var id:int=sandbox.hero
	if not sandbox._alive(id):return -1
	var p:Vector3=host.runtime.center(id);var best:float=1.85;var chosen:int=-1
	var forward:=Vector3(-sin(host.yaw),0,-cos(host.yaw))
	for other in sandbox.roles:
		if other==id or not sandbox._alive(other):continue
		var at:Vector3=host.runtime.center(other);var gap:Vector3=at-p;gap.y=0.0
		if gap.length()<best and forward.dot(gap.normalized())>0.05 and sandbox._visible(p,at):best=gap.length();chosen=other
	return chosen
func player_direction(command:Dictionary)->void:
	if command.is_empty() or not physical(sandbox.hero) or sandbox.equipped!="Fists" or host.free_move or host.taxi_drive:return
	var id:int=sandbox.hero;var d:String=str(command["direction"]);var power:float=float(command["power"])
	if d not in PUNCH_DIRS or blocked(id):return
	if sandbox.fighter_attack():return
	while not player_sequence.is_empty() and time-float(player_sequence[0]["time"])>1.20:player_sequence.pop_front()
	player_sequence.append({"direction":d,"time":time})
	if player_sequence.size()>3:player_sequence.pop_front()
	var target:int=_player_target()
	if player_sequence.size()==3 and player_sequence[0]["direction"]=="Down" and player_sequence[1]["direction"]=="Up" and d=="Right" and target>=0:
		player_sequence.clear();_queue(id,{"target":target,"kind":"Tackle","direction":d,"power":power,"chain":0});return
	if queued_combat.has(id):_queue(id,{"target":target,"kind":"Punch","direction":d,"power":power,"chain":0})
	else:attack(id,target,"Punch",d,power)
func set_manual(name:String,v:Vector2,on:bool)->void:
	if name=="BothHands":manual_grab=on
	elif name=="Guard":manual_guard=on
	elif on:
		if not manual_vectors.has(name) and host.agents.has(sandbox.hero) and not host.recovery.shot_locked(sandbox.hero) and not host.freefall_actors.has(sandbox.hero) and host.awareness_controller!=null:
			host.awareness_controller.interrupt(sandbox.hero)
		manual_vectors[name]=v.limit_length(1.0)
	else:manual_vectors.erase(name)
func reset_manual()->void:
	manual_vectors.clear();manual_grab=false;manual_guard=false;player_sequence.clear();queued_combat.erase(sandbox.hero);_release_manual(sandbox.hero)
func _release_manual(id:int)->void:
	hand_links.erase(id)
	if not manual_active.has(id):return
	manual_active.erase(id)
	if host.agents.has(id) and not blocked(id) and not actions.has(id):host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
func has_hand_support(id:int)->bool:
	for link in hand_links.get(id,{}).values():
		if is_instance_valid(link.get("world")) or (is_instance_valid(link.get("prop")) and link["prop"].freeze):return true
	return false
func _manual_tick(id:int,dt:float)->void:
	if id!=sandbox.hero or sandbox.equipped!="Fists" or host.free_move or host.taxi_drive or blocked(id) or actions.has(id) or restrained.has(id):
		_release_manual(id);return
	if manual_guard and energy(id)<=0.0:manual_guard=false
	if manual_vectors.is_empty() and not manual_grab and not manual_guard:_release_manual(id);return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:_release_manual(id);return
	manual_active[id]=true
	var heading:float=host.recovery._body_heading(f);var forward:=Vector3(-sin(heading),0,-cos(heading));var right:=Vector3(cos(heading),0,-sin(heading))
	var out:PackedFloat32Array=f.duplicate();var links:Dictionary=hand_links.get(id,{})
	for i in range(2):
		var name:String="LeftHand" if i==0 else "RightHand";var upper:int=14 if i==0 else 18;var hand:int=upper+2
		if host.runtime.is_severed(id,upper) or host.runtime.is_severed(id,hand) or (host.injuries!=null and not host.injuries.usable(id,hand)):links.erase(hand);continue
		var active_hand:bool=manual_vectors.has(name) or manual_grab
		if not active_hand and not manual_guard:links.erase(hand);continue
		var sign_value:float=-1.0 if i==0 else 1.0;var v:Vector2=manual_vectors.get(name,Vector2.ZERO)
		var goal:Vector3=_p(f,upper)+forward*(0.36+0.14*v.length())+right*(sign_value*0.06+v.x*0.32)-Vector3.UP*(0.04+v.y*0.48)
		if manual_guard:goal=_guard_target(f,forward,right,sign_value)
		if active_hand and not manual_guard:
			_hand_grip(id,hand,_p(f,hand),links,dt)
			if links.has(hand):goal=links[hand].get("point",goal)
		else:links.erase(hand)
		_arm_pose(out,f,upper,goal,(-right*sign_value*0.70-Vector3.UP) if manual_guard else (right*sign_value-Vector3.UP))
	hand_links[id]=links
	if links.is_empty() and not host.recovery.feet_supported(id,f) and host.runtime.velocity(id).y< -2.0:
		_release_manual(id);return
	if sandbox.player_tools!=null:sandbox.player_tools.overlay(id,out,f,dt)
	var crouch:bool=sandbox.player_tools!=null and sandbox.player_tools.crouched
	gesture_drive(id,out,0.92,0.68 if crouch else 0.0,0.0,manual_guard or manual_grab or manual_vectors.has("LeftHand"),manual_guard or manual_grab or manual_vectors.has("RightHand"))
	# Pull the centre of mass toward a fixed grip when the stick is raised.
	# The hand spring carries the load; no character position is overwritten.
	if has_hand_support(id) and energy(id)>5.0:
		var lift:float=0.0;var anchor:=Vector3.ZERO;var count:int=0
		for hand in links:
			var link:Dictionary=links[hand]
			if not (is_instance_valid(link.get("world")) or (is_instance_valid(link.get("prop")) and link["prop"].freeze)):continue
			var hand_input:Vector2=manual_vectors.get("LeftHand" if hand==16 else "RightHand",Vector2.ZERO)
			lift=maxf(lift,maxf(0.0,-hand_input.y));anchor+=Vector3(link["point"]);count+=1
		if count>0:
			anchor/=float(count)
			var hip:Vector3=_p(f,0);var delta:Vector3=anchor-hip
			var mass:float=0.0
			for piece in host.agents[id]["rig"]:mass+=float(piece["mass"])
			var velocity:Vector3=host.runtime.velocity(id)
			var force:Vector3=Vector3(delta.x*180.0,0,delta.z*180.0).limit_length(100.0)
			if lift>0.15 and not crouch and delta.y>0.12:
				force.y=clampf(mass*9.8*0.45+mass*lift*5.0-velocity.y*mass*2.0,0.0,mass*9.8*0.9)
				stamina[id]=maxf(0.0,energy(id)-dt*7.0);stamina_wait[id]=time+0.5
			host.runtime.impulse(id,0,hip,force*dt)
	if manual_guard:
		stamina[id]=maxf(0.0,energy(id)-dt*3.0);stamina_wait[id]=time+0.25
func _hand_grip(id:int,hand:int,at:Vector3,links:Dictionary,dt:float)->void:
	# Persistent local anchors, contacted surface points, equal/opposite impulses.
	if not links.has(hand):
		var best:float=0.105;var found:Dictionary={}
		# Probe a hand-sized neighbourhood only, never a remote aim ray.
		for axis in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var query:=PhysicsRayQueryParameters3D.create(at,at+axis*0.105)
			query.hit_from_inside=true
			var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(query)
			if hit.is_empty():continue
			var point:Vector3=hit["position"];var gap:float=point.distance_to(at)
			if gap>=best:continue
			var collider=hit["collider"]
			if collider is RigidBody3D:
				best=gap;found={"prop":collider,"local":collider.to_local(point),"point":point}
			elif collider is StaticBody3D:
				best=gap;found={"world":collider,"local":collider.to_local(point),"point":point}
		for other in sandbox.roles:
			if other==id or not host.agents.has(other) or host.runtime.center(other).distance_to(at)>1.6:continue
			var tf:PackedFloat32Array=host.runtime.part_frames(other)
			if tf.size()!=147:continue
			for part in range(21):
				if host.runtime.is_severed(other,part):continue
				var center:Vector3=_p(tf,part);var shape:Dictionary=host.agents[other]["rig"][part]
				var radius:float=float(shape["radius"]);var q:Quaternion=host.ZUP*host.recovery._q(tf,part)
				var axis:Vector3=q*Vector3.UP;var along:float=clampf((at-center).dot(axis),-float(shape.get("half",0.0)),float(shape.get("half",0.0)))
				var core:Vector3=center+axis*along;var delta:Vector3=at-core
				var point:Vector3=core+delta.normalized()*minf(radius,delta.length());var d:float=point.distance_to(at)
				if d<best:best=d;found={"actor":other,"identity":identities.get(other,-1),"part":part,"local":q.inverse()*(point-center),"point":point}
		if not found.is_empty():links[hand]=found
	if not links.has(hand):return
	var link:Dictionary=links[hand];var prop=link.get("prop");var world=link.get("world");var point:=Vector3.ZERO;var other_velocity:=Vector3.ZERO
	var other:int=int(link.get("actor",-1));var part:int=int(link.get("part",-1))
	if other>=0:
		if not host.agents.has(other) or identities.get(other,-2)!=link["identity"] or host.runtime.is_severed(other,part):links.erase(hand);return
		var tf:PackedFloat32Array=host.runtime.part_frames(other)
		if tf.size()!=147:links.erase(hand);return
		var center:Vector3=_p(tf,part);var q:Quaternion=host.ZUP*host.recovery._q(tf,part);var offset:Vector3=q*Vector3(link["local"])
		point=center+offset
		var target_motion:PackedFloat32Array=host.runtime.part_motion(other)
		if target_motion.size()==126:other_velocity=Vector3(target_motion[part*6],target_motion[part*6+2],-target_motion[part*6+1])+Vector3(target_motion[part*6+3],target_motion[part*6+5],-target_motion[part*6+4]).cross(offset)
	elif is_instance_valid(prop):
		point=prop.to_global(link["local"]);other_velocity=prop.linear_velocity+prop.angular_velocity.cross(point-prop.global_position)
	elif is_instance_valid(world):point=world.to_global(link["local"])
	else:links.erase(hand);return
	link["point"]=point
	var gap:Vector3=point-at
	if gap.length()>0.60:links.erase(hand);return
	var motion:PackedFloat32Array=host.runtime.part_motion(id);var vel:Vector3=Vector3.ZERO
	if motion.size()==126:vel=Vector3(motion[hand*6],motion[hand*6+2],-motion[hand*6+1])
	var grip_health:float=host.injuries.health(id,hand) if host.injuries!=null else 1.0
	var impulse:Vector3=(gap*1800.0+(other_velocity-vel)*65.0).limit_length(650.0*lerpf(0.25,1.0,grip_health))*dt
	host.runtime.impulse(id,hand,at,impulse)
	if other>=0:host.runtime.impulse(other,part,point,-impulse)
	elif is_instance_valid(prop) and not prop.freeze:prop.apply_impulse(-impulse,point-prop.global_position)
func gesture(id:int,kind:String,target:int=-1,player_requested:bool=false)->void:
	if host.fighting_disabled and kind in ["Arrest","Grapple hold","Suplex","Tackle","Grapple","Box guard"]:return
	if not player_requested and (id==sandbox.hero or (target==sandbox.hero and kind in ["Arrest","Grapple hold","Suplex","Tackle","Grapple"] and not (kind=="Arrest" and living.is_officer(id) and threats.surrendering(target)))):return
	if blocked(id) or actions.has(id) or restrained.has(id):return
	if host.agents.get(id,{}).get("animated_npc",false) and (kind in Threats.GESTURES or kind in ["Wave","Gesture","Nod","Shake head","Handhold","Hug","Fist bump","Hands head","Hand mouth","Hands mouth","Cross arms","Box guard"]):
		var pose_state:Dictionary=host.recovery.states.get(id,{})
		if pose_state.get("kind","")=="npc_direct" and not pose_state.has("arms"):
			pose_state.arms=kind
			pose_state.arm_age=0.0
		return
	if host.awareness_controller!=null:host.awareness_controller.interrupt(id)
	if kind in Threats.GESTURES and not threats._safe(id):return
	if kind in ["Arrest","Grapple hold","Suplex","Tackle","Grapple"] and (target<0 or not sandbox._alive(target)):return
	if kind in ["Tackle","Grapple","Suplex","Grapple hold"] and (not host.recovery.feet_supported(id) or host.runtime.center(id).distance_to(host.runtime.center(target))>2.0 or not _spend(id,22.0)):return
	living.motion.release(id)
	_release_manual(id)
	_stop_learned(id);host._release_native_authority(id);host.recovery.interrupt_action(id);host.recovery.cancel(id);host.runtime.animated(id,0);host.runtime.walk(id,0.0,0.0,host.yaw)
	var dur:float=1.7
	if kind=="Box guard":dur=0.40
	if kind in Threats.GESTURES:
		dur=float({"Startled":0.60,"Hands up":3.4,"Kneel surrender":4.0,"Scared trembling":2.5,"Plead":3.0,"Give up":3.8,"Relief":1.8,"Reassure":2.1,"Apologize":1.9,"Shrug":1.6,"Celebrate":1.8,"Wipe tears":2.1,"Call for help":1.8}.get(kind,1.7))
	if kind=="Fear curl":dur=2.6;host.runtime.message(id,"bodyFoetal start=true stiffness=7 dampingFactor=1 mask=fb")
	elif kind in ["Dive","Flip attempt"]:
		var at:Vector3=host.runtime.center(id)
		if host.recovery.feet_supported(id):
			if kind=="Dive":host.runtime.gta_context(id,"dive",at,Vector3(-sin(host.yaw),0,-cos(host.yaw)),0,0.0)
			else:host.runtime.task(id,"jump roll")
		dur=1.0
	elif kind=="Native wave":
		if host.runtime.message(id,"wave start=true")<0:kind="Wave"
	elif kind in ["Arrest","Grapple hold","Suplex"]:
		if target==sandbox.hero and not player_requested:return
		if target<0 or not sandbox._alive(target) or restrained.has(target) or host.recovery.shot_locked(target) or host.drag_id==target:return
		if actions.has(target):finish(target)
		_stop_learned(target);host._release_native_authority(target);host.recovery.interrupt_action(target);host.recovery.cancel(target);host.runtime.animated(target,0)
		restrained[target]=id;focus[id]=target;dur=3.0 if kind=="Arrest" else 1.65/host.combat_pace
	elif kind in ["Tackle","Grapple"]:
		if target<0 or not sandbox._alive(target) or host.recovery.shot_locked(target):return
		if actions.has(target):finish(target)
		host.recovery.interrupt_action(target);host.recovery.cancel(target)
		host._release_native_authority(target)
		# The native hold expires by itself; do not keep a raw target indefinitely.
		if host.runtime.tackle(id,target,0)<0:return
		dur=2.2
	if not player_requested and kind in ["Wave","Gesture","Nod","Shake head","Cross arms","Sad","Shrug","Celebrate","Reassure","Disbelief"]:
		var personality:Dictionary=_personality(id)
		dur*=lerpf(0.85,1.25,float(personality.expressiveness))
	actions[id]={"kind":kind,"target":target,"t":0.0,"duration":dur,"started":false,"contact":0.0,"style":rng.randf_range(0.75,1.25),"gesture_phase":rng.randf_range(0.0,0.6)}
	var tone:String="chat"
	if kind=="Fear curl" or kind in Threats.FEAR_GESTURES:tone="fear"
	elif kind in ["Relief","Celebrate","Reassure"]:tone="happy"
	elif kind in ["Wipe tears","Apologize"]:tone="sad"
	elif kind=="Sad":tone="sad"
	elif kind in ["Arrest","Grapple hold","Suplex","Tackle","Grapple","Box guard"]:tone="effort"
	elif kind in ["Wave","Hug","Fist bump","Handhold"]:tone="happy"
	elif kind in ["Hands head","Hands mouth","Hand mouth"]:tone="shock"
	voice.speak(id,tone,1)
func _fist_overlap(target:int,at:Vector3,radius:float)->PackedFloat32Array:
	if not sandbox._alive(target):return PackedFloat32Array()
	var f:PackedFloat32Array=host.runtime.part_frames(target)
	if f.size()!=147:return PackedFloat32Array()
	var rig:Array=host.agents[target]["rig"]
	var best:float=radius;var result:=PackedFloat32Array()
	for part in range(21):
		if host.runtime.is_severed(target,part):continue
		var center:Vector3=_p(f,part)
		var q:Quaternion=host.ZUP*host.recovery._q(f,part)
		var local:Vector3=q.inverse()*(at-center)
		var nearest:Vector3
		if rig[part].get("boxed")!=null:
			var box:Array=rig[part]["boxed"]
			nearest=Vector3(clampf(local.x,-float(box[0]),float(box[0])),clampf(local.y,-float(box[1]),float(box[1])),clampf(local.z,-float(box[2]),float(box[2])))
		else:
			var half:float=float(rig[part]["half"])
			var axis:=Vector3(0,clampf(local.y,-half,half),0)
			var delta:Vector3=local-axis
			nearest=axis+delta.limit_length(float(rig[part]["radius"]))
		var gap:float=nearest.distance_to(local)
		if gap<=best:
			var point:Vector3=center+q*nearest
			if sandbox._visible(at,point):best=gap;result=PackedFloat32Array([part,point.x,point.y,point.z])
	return result
func _physical_hit(id:int,a:Dictionary,f:PackedFloat32Array)->void:
	if host.fighting_disabled:return
	var target:int=a["target"]
	if bool(a["hit"]):return
	if target<0:
		# Free swings may still hit an in-game actor if the physical fist crosses them.
		var hand_at:Vector3=_p(f,int(a["hand"]))
		for other in sandbox.roles:
			if other!=id and sandbox._alive(other) and host.runtime.center(other).distance_to(hand_at)<1.1:
				var candidate:PackedFloat32Array=host.runtime.ray_pick(other,a["previous"],hand_at)
				if candidate.size()==4:target=other;a["target"]=other;break
	if target<0 or not sandbox._alive(target):return
	if Fighters.PROFILES.has(str(sandbox.roles.get(id,""))) and Fighters.same_team(host,id,target):return
	var hand:int=a["hand"];var now:=_p(f,hand);var prev:Vector3=a["previous"]
	var motion:PackedFloat32Array=host.runtime.part_motion(id)
	var v:Vector3=Vector3.ZERO
	if motion.size()==126:v=Vector3(motion[hand*6],motion[hand*6+2],-motion[hand*6+1])
	var ray:Vector3=now-prev
	var travel:Vector3=ray.normalized() if ray.length_squared()>0.000001 else (host.runtime.center(target)-now).normalized()
	if travel.length_squared()<0.01:travel=Vector3.FORWARD
	var side:Vector3=travel.cross(Vector3.UP).normalized()
	if side.length_squared()<0.01:side=Vector3.RIGHT
	var up:Vector3=side.cross(travel).normalized()
	var radius:float=clampf(float(host.agents[id]["rig"][hand]["radius"]),0.045,0.12)
	var pick:=PackedFloat32Array()
	var nearest:float=INF
	for offset in [Vector3.ZERO,side*radius,-side*radius,up*radius,-up*radius]:
		var a0:Vector3=prev+offset-travel*radius
		var b0:Vector3=now+offset+travel*radius
		var candidate:PackedFloat32Array=host.runtime.ray_pick(target,a0,b0)
		if candidate.size()!=4:continue
		var point:=Vector3(candidate[1],candidate[2],candidate[3])
		var distance:float=a0.distance_to(point)
		if distance<nearest and sandbox._visible(a0,point):nearest=distance;pick=candidate
	if pick.size()!=4:
		pick=_fist_overlap(target,now,radius)
	if pick.size()!=4:return
	var hit:=Vector3(pick[1],pick[2],pick[3])
	if v.length()<0.40:v=travel*maxf(0.40,ray.length()*60.0)
	if not sandbox._visible(prev,hit):return
	a["hit"]=true
	var part:int=int(pick[0]);var power:float=float(a.get("power",0.55))
	var impulse:Vector3=v.normalized()*clampf(v.length()*lerpf(4.5,7.0,power),3.0,62.0)
	var damage:float=clampf(v.length()*lerpf(1.8,2.8,power),3.0,22.0)
	if str(host.agents[id].get("monster_ability",""))=="Heavy":
		impulse*=2.0;damage*=2.3
		if str(a.get("direction",""))=="Down":impulse+=Vector3.DOWN*32.0
	if host.agents[id].has("monster_ability") and host.player_motion!=null and host.player_motion.owns(target):host.player_motion.interrupt(target)
	host.runtime.impulse(id,hand,now,-impulse*0.65)
	a["guarded"]=_melee_contact(target,part,hit,impulse,v.length(),damage,id,power)
	if host.agents.has(target):relationships[_pair(id,target)]=maxf(-1.0,float(relationships.get(_pair(id,target),0.0))-0.45)

func _fighter_punch_resistant(target:int,contact_kind:String)->bool:
	return target!=sandbox.hero and str(sandbox.roles.get(target,""))=="Fighter" and contact_kind=="Punch"

func _melee_contact(target:int,part:int,hit:Vector3,impulse:Vector3,hand_speed:float,damage:float,source:int,power:float=0.55,contact_kind:String="Punch")->bool:
	if host.fighting_disabled:return false
	if not sandbox._alive(target) or part<0 or part>=21 or host.runtime.is_severed(target,part):return false
	var guard:bool=((actions.has(target) and actions[target]["kind"]=="Box guard") or (target==sandbox.hero and manual_guard and manual_active.has(target))) and part in [13,14,15,16,17,18,19,20] and energy(target)>3.0
	if guard:_spend(target,minf(energy(target),4.0+power*5.0))
	# Physical contact always transmits an impulse to the actual hit part. No
	# per-punch melee task, no automatic animation cancellation on a routine hit.
	if living.motion.owns(target) or living.motion.seated_actors.has(target):living.motion.physical_interrupt(target)
	if host.agents.get(target,{}).get("animated_npc",false):host.recovery.npc_release(target)
	# Preserve full original physical impulse; only an actual guard absorbs contact.
	host.runtime.impulse(target,part,hit,impulse*(0.68 if guard else 1.0))
	var trained:bool=Fighters.PROFILES.has(str(sandbox.roles.get(target,"")))
	var fighter_punch:bool=_fighter_punch_resistant(target,contact_kind)
	var hard:bool=not guard and hand_speed>=(6.0 if trained else 4.5) and impulse.length()>=(44.0 if trained else 28.0)
	var severity:float=clampf((impulse.length()-28.0)/34.0,0.0,1.0)
	var in_combat:bool=actions.has(target) and actions[target]["kind"] in ["Punch","Box guard","Team swing"]
	var chance:float=lerpf(0.30,0.92,severity)*(0.70 if in_combat else 1.0)
	# Only Fighter NPCs resist punch-triggered shot reactions, never the impulse.
	var allow_shot:bool=hard and (not fighter_punch or (hand_speed>=7.5 and impulse.length()>=52.0))
	if fighter_punch:chance*=0.55
	var native_busy:bool=host.recovery.shot_locked(target) or host.runtime.task_running(target) or host.freefall_actors.has(target) or host.recovery.rising(target) or host.recovery.frozen.has(target) or host.drag_id==target or host._native_owns(target) or host.taxi_holds.has(target) or (host.injuries!=null and host.injuries.owns(target))
	var reacted:bool=false
	if allow_shot and not host.monsters.relentless(target) and not native_busy and time>=float(heavy_contact_until.get(target,0.0)) and rng.randf()<chance:
		# A rare strong blunt impact may use the original localized shot reaction.
		# This is a reaction-only SDK call: no firearm, audio, weapon damage or voxel hit.
		if host.awareness_controller!=null:host.awareness_controller.interrupt(target)
		if actions.has(target):finish(target)
		_release_manual(target);_stop_learned(target)
		if host.injuries!=null:host.injuries.before_hit(target)
		host.recovery.melee_interrupt(target)
		if host.runtime.shot(target,part,hit,impulse.normalized(),lerpf(12.0,30.0,severity))>=0:
			reacted=true;heavy_contact_until[target]=time+1.25
		else:host.recovery.cancel_melee_interrupt(target)
	_damage(target,damage*(0.22 if guard else 1.0),source,hit,reacted,part,true)
	if host.impact_fx!=null:
		host.impact_fx.emit_blunt(hit,-impulse.normalized(),hand_speed)
		host.impact_fx.wound_impact(target,part,hit,-impulse.normalized(),impulse.length()*0.08)

	if hard and host.damage_mode and host.injuries!=null and host.agents.has(source) and sandbox.roles.get(source,"")=="Distorted Homer" and sandbox._alive(target):
		# Exceptional game attack damage follows the actual registered contact.
		host.injuries.hit(target,part,hit,damage*2.0,true)
	return guard

func blade_contact(target:int,part:int,hit:Vector3,impulse:Vector3,speed:float,damage:float,source:int,move:String,blade:Vector3)->void:
	if host.fighting_disabled:return
	if not host.agents.has(target) or part<0 or part>=21 or host.runtime.is_severed(target,part):return
	var alive:bool=sandbox._alive(target)
	var direction:Vector3=impulse.normalized()
	var piercing:bool=move=="thrust"
	host.runtime.impulse(target,part,hit,impulse)
	if host.blood_enabled and host.impact_fx!=null:host.impact_fx.emit(hit,-direction,8)
	if host.blood_enabled and host.voxel_enabled and host.voxel_damage!=null:
		var node:MeshInstance3D=host.agents[target]["nodes"][part]
		var rig:Array=host.agents[target].get("rig",host.rig)
		var result:Dictionary=host.voxel_damage.hit(node,rig[part],hit,direction,clampf(speed*0.22,0.7,2.4),"pierce" if piercing else "cut",blade)
		if result.has("exit") and host.impact_fx!=null:host.impact_fx.emit(result.exit,direction,5)
	if alive:
		if host.injuries!=null:host.injuries.add_bleeding(target,damage)
		_damage(target,damage,source,hit,true,part,false)
	elif host.injuries!=null:host.injuries.hit(target,part,hit,damage*0.45,true)
	# Existing native separation API, gated by the game's damage option and
	# actual contact near a rig joint, not arbitrary limb removal.
	if not piercing and host.damage_mode and speed>=2.4 and host.agents.has(target):
		var f:PackedFloat32Array=host.runtime.part_frames(target)
		var rig:Array=host.agents[target].get("rig",host.rig)
		if f.size()==147:
			var joint_part:int=-1;var best:float=0.09
			for k in range(1,21):
				if k!=part and int(rig[k].get("parent",-1))!=part:continue
				if host.runtime.is_severed(target,k):continue
				var offset:Array=rig[k].get("anchor",[0,0,0])
				var anchor:Vector3=host.recovery._p(f,k)+host.recovery._q(f,k)*Vector3(offset[0],offset[1],offset[2])
				var dist:float=hit.distance_to(Vector3(anchor.x,anchor.z,-anchor.y))
				if dist<best:best=dist;joint_part=k
			if joint_part>0 and host.injuries!=null:
				var role:String=str(sandbox.fighter_loadout if source==sandbox.hero else sandbox.roles.get(source,""))
				var factor:float=1.65 if role in ["Axe","Berserk"] else 1.35 if role=="Katana" else 1.0
				var amount:float=damage*factor+speed*4.0
				if joint_part in [7,8,9,10,11]:amount*=0.35
				if joint_part==12:amount*=1.25
				host.injuries.hit(target,joint_part,hit,amount,true)
	if alive and host.runtime.is_severed(target,12):fatal_hit(target,hit,true)
	elif sandbox._alive(target) and impulse.length()>22.0 and not host.runtime.is_severed(target,part) and not host.recovery.shot_locked(target) and not host.runtime.task_running(target):
		if actions.has(target):finish(target)
		if host.injuries!=null:host.injuries.before_hit(target)
		host.recovery.melee_interrupt(target)
		if host.runtime.shot(target,part,hit,direction,clampf(impulse.length()*0.55,10.0,28.0))<0:host.recovery.cancel_melee_interrupt(target)

# Preserve the native shot impulse and initial localized response, but keep
# game health and native reaction health separate for a bounded fatal transition.
func weapon_reaction(id:int,weapon:int,part:int,point:Vector3,dir:Vector3,hp:float,force_override:float=0.0,force_fatal:bool=false)->float:
	if force_fatal:
		# Do the death ownership handoff first: otherwise interrupting the
		# previous animated state can overwrite the localized impulse.
		var force:float=force_override if force_override>0.0 else sandbox.weapon_power(weapon)
		if force<=0.0:force=host.shot_force
		if not dir.is_finite() or dir.length_squared()<0.000001:return -1.0
		fatal_hit(id,point,false,part,dir)
		return 0.0 if host.runtime.impulse(id,part,point,dir.normalized()*force)>=0 else -1.0
	if not force_fatal and (weapon<0 or hp>sandbox.weapon_damage(weapon)):
		return host.runtime.reaction_shot(id,weapon,part,point,dir,hp,force_override) if force_override>0.0 else host.runtime.weapon_shot(id,weapon,part,point,dir,hp)
	var damage:float=sandbox.weapon_damage(weapon)
	var reaction_hp:float=clampf(maxf(hp,damage+80.0),1.0,200.0)
	if damage>=reaction_hp or weapon<0:
		var force:float=force_override if force_override>0.0 else sandbox.weapon_power(weapon)
		if force<=0.0:return -1.0
		if host.runtime.impulse(id,part,point,dir.normalized()*force)<0:return -1.0
		return 0.0 if host.runtime.reaction_shot(id,-1,part,point,dir,100.0,force)>=0 else -1.0
	var left:float=host.runtime.reaction_shot(id,weapon,part,point,dir,reaction_hp,force_override) if force_override>0.0 else host.runtime.weapon_shot(id,weapon,part,point,dir,reaction_hp)
	if left<0.0:return left
	return 0.0 if force_fatal else maxf(0.0,hp-maxf(0.0,reaction_hp-left))

func _fatal_part(id:int,f:PackedFloat32Array,point:Vector3)->int:
	var result:int=0;var best:float=INF
	if f.size()!=147:return result
	for k in range(21):
		if host.runtime.is_severed(id,k):continue
		var dist:float=_p(f,k).distance_squared_to(point)
		if dist<best:best=dist;result=k
	return result

func fatal_hit(id:int,point:Vector3,head_lost:bool=false,hit_part:int=-1,direction:Vector3=Vector3.ZERO,variant_override:int=-1)->void:
	if not host.agents.has(id) or death_finalized.has(id):return
	host.agents[id]["health"]=0.0
	if fatal_motion.has(id):
		if head_lost:
			fatal_motion[id]["head_lost"]=true
			finalize_death(id)
		return
	if host.runtime.is_dead(id):finalize_death(id);return
	if actions.has(id):finish(id)
	queued_combat.erase(id);_stop_learned(id);_release_manual(id)
	emotions.release(id);stop_player_aim(id)
	if host.player_motion!=null:host.player_motion.interrupt(id)
	if host.injuries!=null:host.injuries.before_hit(id)
	if host.recovery.frozen.has(id):host.recovery.freeze(id,false)
	host.recovery.interrupt_action(id);host.recovery.cancel(id);host._release_native_authority(id)
	if host.awareness_controller!=null:host.awareness_controller.interrupt(id)
	host.recovery.shot_reactions.erase(id);host.recovery.blunt_reactions.erase(id)
	host.recovery.aim_states.erase(id);host.freefall_actors.erase(id)
	host.runtime.animated(id,0);host.runtime.network_enable(id,0);host.runtime.network_lock(id,0)
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if head_lost or f.size()!=147:finalize_death(id);return
	var part:int=hit_part if hit_part>=0 and hit_part<21 else _fatal_part(id,f,point)
	if host.runtime.is_severed(id,part):part=_fatal_part(id,f,point)
	var supported:bool=host.recovery.feet_supported(id,f) and not host.runtime.is_fallen(id)
	var variants:Array=[FATAL_DROP,FATAL_STIFF,FATAL_STUMBLE,FATAL_CURL] if supported else [FATAL_DROP,FATAL_CURL,FATAL_STIFF]
	# Head hits favor curling; the other variants still occur.
	if part==12:variants.append(FATAL_CURL)
	var variant:int=variant_override if variant_override>=FATAL_DROP and variant_override<=FATAL_STIFF else variants[rng.randi_range(0,variants.size()-1)]
	if variant_override<0 and variant==last_fatal_variant:
		var alternatives:Array[int]=[]
		for choice in variants:
			if choice!=last_fatal_variant:alternatives.append(choice)
		variant=alternatives[rng.randi_range(0,alternatives.size()-1)]
	last_fatal_variant=variant
	if variant==FATAL_DROP:finalize_death(id);return
	var duration:float=0.0;var release_at:float=0.0
	match variant:
		FATAL_STIFF:duration=rng.randf_range(0.75,1.15);release_at=duration*0.40
		FATAL_CURL:duration=rng.randf_range(0.55,0.95);release_at=0.12
		FATAL_STUMBLE:duration=rng.randf_range(0.95,1.55);release_at=duration*0.58
	if not supported:release_at=0.12
	var local:Vector3=host.recovery._q(f,part).inverse()*_native_vec(point-_p(f,part))
	var side:float=1.0 if direction.dot((_p(f,18)-_p(f,14)).normalized())>=0.0 else -1.0
	fatal_motion[id]={"age":0.0,"duration":duration,"release_at":release_at,"variant":variant,"point":point,"part":part,"local":local,"head_lost":false,"pose":f,"phase":"impact","side":side,"supported":supported}
	dying.erase(id)

func _fatal_usable(id:int,upper:int)->bool:
	return not host.runtime.is_severed(id,upper) and not host.runtime.is_severed(id,upper+1) and not host.runtime.is_severed(id,upper+2)

func _fatal_wound(id:int,d:Dictionary,f:PackedFloat32Array)->Vector3:
	var part:int=int(d.part)
	if host.runtime.is_severed(id,part):return _p(f,10)
	var p:Vector3=host.recovery._q(f,part)*Vector3(d.local)
	return _p(f,part)+Vector3(p.x,p.z,-p.y)

func _fatal_fall(id:int,d:Dictionary)->void:
	if d.phase=="fall":return
	d.phase="fall"
	host.runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
	host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
	host.runtime.task(id,"stop");host.runtime.message(id,"bodyBalance start=false");host.runtime.message(id,"stayUpright start=false")
	host.runtime.walk(id,0.0,0.0,0.0)
	# Gravity, the original impact, collisions and native joint limits own the fall.
	host.runtime.task(id,"relax")

func finalize_death(id:int)->void:
	if not host.agents.has(id) or death_finalized.has(id):return
	death_finalized[id]=true
	host.agents[id]["health"]=0.0
	actions.erase(id);queued_combat.erase(id);dying.erase(id);fatal_motion.erase(id)
	for other in restrained.keys():
		if other==id or restrained[other]==id:
			restrained.erase(other)
			if other!=id and host.agents.has(other):host.runtime.follow_mask(other,PackedFloat32Array(),0.0,0.0,0.0)
	_release_manual(id);_stop_learned(id);emotions.release(id);stop_player_aim(id)
	if host.player_motion!=null:host.player_motion.interrupt(id)
	if host.awareness_controller!=null:host.awareness_controller.interrupt(id)
	host.recovery.interrupt_action(id);host.recovery.cancel(id)
	host.recovery.aim_states.erase(id);host.recovery.shot_reactions.erase(id)
	if host.recovery.frozen.has(id):host.recovery.freeze(id,false)
	host._release_native_authority(id);host.freefall_actors.erase(id)
	host.runtime.network_enable(id,0);host.runtime.network_lock(id,1)
	host.runtime.pose_target(id,PackedFloat32Array())
	host.runtime.animated(id,0);host.runtime.walk(id,0.0,0.0,0.0)
	host.runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
	host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
	host.runtime.hazard_body(id,PackedFloat32Array(),0.0,0.0,0.0)
	host.runtime.task(id,"stop");host.runtime.message(id,"stopAllBehaviours")
	host.runtime.message(id,"bodyBalance start=false");host.runtime.message(id,"stayUpright start=false")
	host.runtime.task(id,"relax");host.runtime.set_dead(id,1)
	sandbox.drop_held_weapons(id)
func fatal_tick(dt:float)->void:
	# Zero-health actors never get a new living AI/recovery task.
	for id in host.agents.keys():
		if death_finalized.has(id):
			if host.runtime.is_balancing(id):
				host.runtime.task(id,"stop");host.runtime.task(id,"relax");host.runtime.set_dead(id,1)
			continue
		if host.runtime.is_dead(id):finalize_death(id);continue
		if float(host.agents[id]["health"])<=0.0 and not fatal_motion.has(id):
			var mark:Dictionary=host.hit_marks.get(id,{})
			fatal_hit(id,mark.get("point",host.runtime.center(id)),host.runtime.is_severed(id,12))
	for id in fatal_motion.keys():
		if not host.agents.has(id):fatal_motion.erase(id);continue
		if host.runtime.is_dead(id):finalize_death(id);continue
		host.runtime.network_enable(id,0);host.runtime.network_lock(id,0)
		var d:Dictionary=fatal_motion[id];d.age=float(d.age)+maxf(0.0,dt)
		var age:float=float(d.age);var duration:float=float(d.duration)
		if age>=duration or host.runtime.is_severed(id,12):
			finalize_death(id);continue
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		if f.size()!=147:continue
		var variant:int=int(d.variant)
		var supported:bool=host.recovery.feet_supported(id,f) and not host.runtime.is_fallen(id)
		# Keep the genuine native shot response for a few simulation steps, then
		# select a terminal behavior instead of waiting out the whole shot task.
		if age<0.10:continue
		if d.phase=="impact":
			host.runtime.task(id,"stop")
			if supported and variant!=FATAL_CURL:
				d.phase="hold"
				host.runtime.gta_context(id,"balance weak",Vector3(d.point),Vector3.ZERO,0,0.0)
			else:_fatal_fall(id,d)
		if d.phase=="hold" and (not supported or age>=float(d.release_at)):_fatal_fall(id,d)
		var fade:float=clampf((duration-age)/0.25,0.0,1.0)
		var onset:float=smoothstep(0.10,0.22,age)
		var out:PackedFloat32Array=f.duplicate()
		var weights:=PackedFloat32Array();weights.resize(21)
		var wound:Vector3=_fatal_wound(id,d,f)
		var pelvis:Vector3=_p(f,0);var chest:Vector3=_p(f,10)
		var side:Vector3=(_p(f,18)-_p(f,14)).normalized()
		var strength:float=(0.85 if variant==FATAL_STIFF else 0.70 if variant==FATAL_CURL else 0.53)*fade*onset
		if variant==FATAL_STIFF and d.phase=="fall":strength*=0.72
		var nearest:int=14 if _p(f,16).distance_to(wound)<_p(f,20).distance_to(wound) else 18
		if not _fatal_usable(id,nearest):nearest=18 if nearest==14 else 14
		for upper in [14,18]:
			if not _fatal_usable(id,upper):continue
			if variant==FATAL_STUMBLE and upper!=nearest:continue
			var goal:Vector3=wound+side*(0.055 if upper==18 else -0.055)
			_arm_pose(out,f,upper,goal,side*(1.0 if upper==18 else -1.0)-Vector3.UP*0.4)
			for k in range(upper,upper+3):weights[k]=strength
		if variant==FATAL_CURL:
			# Curl at the joints, not by moving the actor or imposing a trajectory.
			for upper in [1,4]:
				if not _fatal_usable(id,upper):continue
				var goal:Vector3=pelvis.lerp(chest,0.28)+(_p(f,upper+2)-pelvis)*0.30+side*(0.10 if upper==4 else -0.10)
				_arm_pose(out,f,upper,goal,Vector3.UP)
				for k in range(upper,upper+3):weights[k]=0.58*fade*onset
		elif variant==FATAL_STIFF and d.phase=="hold":
			var initial:PackedFloat32Array=d.pose
			for k in range(7,13):
				if host.runtime.is_severed(id,k):continue
				var q:Quaternion=(host.recovery._q(f,0)*host.recovery._q(initial,0).inverse()*host.recovery._q(initial,k)).normalized()
				out[k*7+3]=q.x;out[k*7+4]=q.y;out[k*7+5]=q.z;out[k*7+6]=q.w
				weights[k]=0.62*fade*onset
		if d.phase=="hold":
			var heading:float=host.recovery._body_heading(f)
			if variant==FATAL_STUMBLE:host.runtime.walk(id,float(d.side)*0.14*fade,0.24*fade,heading)
			else:host.runtime.walk(id,0.0,0.0,heading)
			if host.runtime.is_balancing(id):host.runtime.stable_combat(id,out,weights,2,0.65)
			else:_fatal_fall(id,d)
		if d.phase=="fall":host.runtime.stable_animator(id,out,weights)
		if fade<=0.05:host.runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())

func _action_tick(id:int,dt:float)->void:
	if not actions.has(id):return
	if blocked(id) or restrained.has(id):finish(id);return
	var a:Dictionary=actions[id];a["t"]=float(a["t"])+dt
	var t:float=a["t"];var kind:String=a["kind"];var duration:float=a["duration"]
	if t>=duration:finish(id);return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:finish(id);return
	if kind in ["Push prop","Lift prop","Kick prop"]:
		exploration.act(id,a,f,dt);return
	var target:int=a["target"]
	var own:Vector3=host.runtime.center(id);var heading:float=host.recovery._body_heading(f)
	var at:Vector3=a.get("witness_point",own+Vector3(-sin(heading),0,-cos(heading)))
	var tf:=PackedFloat32Array()
	if target>=0:
		if not sandbox._alive(target):finish(id);return
		at=host.runtime.center(target);tf=host.runtime.part_frames(target)
		if own.distance_to(at)>(12.0 if kind in ["Gun aim","Threaten"] else 3.0 if kind=="Punch" else 2.2) and kind not in ["Tackle","Arrest","Grapple"]:finish(id);return
	var dir:=Vector3(at.x-own.x,0,at.z-own.z).normalized()
	if dir.length_squared()<0.01:dir=Vector3(-sin(heading),0,-cos(heading))
	if a.get("rear_hold",false):
		if tf.size()!=147:finish(id);return
		Fighters.Boxing.tick(self,id,a,f,tf,dt);return
	if kind=="Punch":
		# Keep lower-body stepping alive while upper-body strike targets drive the arms.
		var strike_heading:float=atan2(-dir.x,-dir.z) if target>=0 else host.yaw if id==sandbox.hero else heading
		var gap:float=own.distance_to(at)
		var stride:=Vector2(float(a.get("strafe",0.0))*0.52,clampf((gap-0.82)*0.85,-0.30,0.82)) if target>=0 else Vector2.ZERO
		if id==sandbox.hero:stride=combat_player_move.limit_length(1.0)*0.95;strike_heading=host.yaw
		if direct_actor(id):sandbox.brains[id].move=stride
		elif host.recovery.feet_supported(id,f) or host.runtime.is_balancing(id):
			locomotion.drive(id,stride,strike_heading,false,f,false)
			_face_target(id,f,own+Vector3(-sin(strike_heading),0,-cos(strike_heading))*2.0)
		if not bool(a.get("committed",false)) and not host.recovery.feet_supported(id):
			a["support_wait"]=float(a["support_wait"])+dt;a["t"]=maxf(0.0,t-dt)
			if float(a["support_wait"])>0.40:finish(id)
			return
		if target>=0:
			var faced:bool=_face_target(id,f,at)
			if not faced and not bool(a.get("committed",false)) and float(a["turn_wait"])<0.12:
				a["turn_wait"]=float(a["turn_wait"])+dt;a["t"]=maxf(0.0,t-dt);a["previous"]=_p(f,int(a["hand"]))
				return
		if not bool(a.get("committed",false)):
			a["committed"]=true
			host.runtime.message(id,"setStiffness bodyStiffness=17.0 damping=0.7 mask=ua")
		var progress:float=clampf(t/duration,0,1)
		# Accelerate the physical extension, not merely the cooldown.
		var phase:float=lerpf(0.0,0.30,progress/0.30) if progress<0.30 else (lerpf(0.30,0.76,(progress-0.30)/0.24) if progress<0.54 else lerpf(0.76,1.0,(progress-0.54)/0.46))
		var sampled:PackedFloat32Array=host.recovery._sample(a["clip"],phase)
		if host.agents[id].get("animated_npc",false):
			var direct:PackedFloat32Array=host.recovery.npc_sample(host.character_profile,"free/punch_left" if int(a.hand)==16 else "free/punch",phase)
			if direct.size()==147:sampled=direct
		var turn:=Quaternion(Vector3(0,0,1),atan2(-dir.x,-dir.z)-host.recovery._body_heading(sampled))
		var out:PackedFloat32Array=host.recovery._placed(sampled,host.recovery._p(f,0)-turn*host.recovery._p(sampled,0),turn)
		# Relative upper-body angle targets only, no animation_pose or animated flag.
		var blend:float=smoothstep(0.0,0.10,phase)*(1.0-smoothstep(0.87,1.0,phase))
		if tf.size()==147:
			var direction:String=str(a.get("direction","Right"));var side:Vector3=dir.cross(Vector3.UP)
			var zone:Vector3=host.runtime.center(target)+Vector3.UP*(0.24 if direction=="Up" else -0.22 if direction=="Down" else 0.02)
			zone+=side*(-0.12 if direction=="Left" else 0.12 if direction=="Right" else 0.0)
			var aim:float=smoothstep(0.18,0.34,phase)*(1.0-smoothstep(0.66,0.86,phase))
			var upper:int=int(a["hand"])-2;var aimed:PackedFloat32Array=out.duplicate()
			_arm_pose(aimed,out,upper,zone,side*(1.0 if upper==18 else -1.0)-Vector3.UP)
			for k in range(upper,upper+3):
				var q:Quaternion=host.recovery._q(out,k).slerp(host.recovery._q(aimed,k),aim*lerpf(0.85,0.35,clampf(own.distance_to(at)/1.4,0.0,1.0))).normalized()
				out[k*7+3]=q.x;out[k*7+4]=q.y;out[k*7+5]=q.z;out[k*7+6]=q.w
		# Custom-proportion monsters cannot use the stock clip's absolute arm positions.
		# Retarget to the actual live shoulder and elbow lengths, using native muscles.
		var mutant:bool=host.agents[id].has("monster_ability") and tf.size()==147
		var monster_goal:=Vector3.ZERO
		if mutant:
			var hand_id:int=int(a["hand"]);var side:Vector3=dir.cross(Vector3.UP)*(1.0 if hand_id==20 else -1.0)
			var shoulder:Vector3=_p(f,hand_id-2);var wind:Vector3=shoulder-dir*.15+side*.28+Vector3.UP*.12
			var enemy_chest:Vector3=_p(tf,10);var extension:float=smoothstep(.15,.42,phase)
			monster_goal=wind.lerp(enemy_chest+dir*.10,extension)
			if str(a.get("direction",""))=="Down":monster_goal+=Vector3.UP*.30*(1.0-extension)
			out=f.duplicate();_arm_pose(out,f,hand_id-2,monster_goal,side-Vector3.UP)
			gesture_drive(id,out,maxf(blend,.80),0.0,0.0,hand_id==16,hand_id==20)
		else:host.runtime.hazard_body(id,out,blend,blend,blend*0.18)
		# Accelerate the physical hand along the clip's actual strike target, bounded per tick.
		if phase>0.26 and phase<0.78 and not bool(a["hit"]):
			var hand:int=a["hand"];var actual:Vector3=_p(f,hand);var desired:Vector3=monster_goal if mutant else _p(out,hand)
			if tf.size()==147 and not mutant:
				var near_goal:Vector3=_p(tf,10)+Vector3.UP*0.04
				desired=desired.lerp(near_goal,(1.0-smoothstep(0.35,0.95,own.distance_to(at))))
			var delta:Vector3=desired-actual;var velocity:PackedFloat32Array=host.runtime.part_motion(id)
			if velocity.size()==126 and delta.length()>0.015:
				var v:=Vector3(velocity[hand*6],velocity[hand*6+2],-velocity[hand*6+1])
				var wanted:Vector3=(delta*28.0).limit_length(9.0+5.0*float(a["power"]))
				var drive:Vector3=((wanted-v)*(3.6 if mutant else 2.3)).limit_length(15.0 if mutant else 9.0)*minf(dt*60.0,1.0)
				host.runtime.impulse(id,hand,actual,drive)
				host.runtime.impulse(id,10,_p(f,10),-drive*0.40)
		if phase>0.25 and phase<0.85:_physical_hit(id,a,f)
		a["previous"]=_p(f,int(a["hand"]))
	elif kind in ["Gun aim","Threaten"]:
		if kind=="Gun aim" and (sandbox.roles.get(id,"") in ["Cop","Sheriff","SWAT"] or living.is_officer(id)) and threats.surrendering(target):finish(id);return
		if kind=="Threaten" and living.is_officer(id) and str(actions.get(target,{}).get("kind",""))=="Gun aim" and not threats.surrendering(target):
			a.kind="Gun aim";kind="Gun aim"
		if tf.size()!=147 or host.runtime.is_severed(id,20) or (host.injuries!=null and not host.injuries.usable(id,20)):finish(id);return
		_face_target(id,f,at)
		if str(sandbox.roles.get(id,""))=="Sheriff" and _sheriff_reload(id,f,at):
			a.duration=maxf(float(a.duration),t+0.40);return
		var can_see:bool=sandbox._visible(_p(f,12),_p(tf,10))
		a["lost_view"]=maxf(0.0,float(a.get("lost_view",0.0))+(dt if not can_see else -dt*3.0))
		if float(a.lost_view)>(1.55 if kind=="Gun aim" else .55):finish(id);return
		# Locomotion and arm animation share the existing native controller.
		var gap:float=own.distance_to(at)
		var walk_input:=Vector2.ZERO
		if kind=="Gun aim":
			var eye:=_p(f,12)
			if time>=float(a.get("probe_at",0.0)):
				a.probe_at=time+.24
				var right:=Vector3(-dir.z,0,dir.x).normalized()
				var enemy:=_p(tf,10)
				var strafe:=0.0
				for side in [-1.0,1.0]:
					var step:Vector3=right*side*.78
					if not sandbox._visible(own,own+step):continue
					var exposed:bool=sandbox._visible(eye+step,enemy)
					if exposed!=can_see and (not can_see or float(a.get("next_fire",0.0))-time>.22):
						strafe=side*.44;break
				a.strafe=strafe
				a.high=can_see and gap<7.0 and rng.randf()<.34 and sandbox._visible(eye,_p(tf,12))
			walk_input.x=float(a.get("strafe",0.0))
			if gap<2.8 and sandbox._visible(own,own-dir*.7):walk_input.y=-.38
			elif gap>8.0 and can_see:walk_input.y=.32
			elif not can_see and is_zero_approx(walk_input.x):walk_input.x=.28 if id%2==0 else -.28
		if kind=="Threaten" and living.is_officer(id) and can_see:
			if gap>1.65:walk_input.y=clampf((gap-1.5)*.30,.12,.38)
			elif threats.surrendering(target) or (target==sandbox.hero and combat_player_move.length()<.12 and sandbox.equipped!="Gun" and t>1.0):
				finish(id);gesture(id,"Arrest",target,target==sandbox.hero);return
		if direct_actor(id):sandbox.brains[id].move=walk_input
		elif host.recovery.feet_supported(id):locomotion.drive(id,walk_input,atan2(-dir.x,-dir.z),false,f,false)
		else:host.runtime.walk(id,0.0,0.0,host.recovery._body_heading(f))
		var bones:=PackedFloat32Array()
		for bone in [0,8,10,12]:bones.append_array(tf.slice(bone*7,bone*7+3))
		var aim_point:Vector3=_p(tf,12 if a.get("high",false) else 10)
		if not direct_actor(id) and not living.has(id) and not host.agents[id].has("held_weapon_visual"):
			if host.runtime.set_attacker(id,bones,1)>=0:native_aim[id]=true
			else:_point(id,aim_point,false)
		# Smart NPCs use a single physical arm-target controller, not competing aim messages.
		if not direct_actor(id):_apply_gun_pose(id,f,aim_point,sandbox.role_weapon.get(id,-1),float(a["t"]))
		var arm_forward:Vector3=(_p(f,20)-_p(f,19)).normalized()
		a["aim_alignment"]=arm_forward.dot((aim_point-_p(f,20)).normalized())
		var gun:RigidBody3D=host.agents[id].get("held_weapon_visual")
		if is_instance_valid(gun) and gun.has_meta("held_grip"):
			var grip:Transform3D=Fighters.grip_target(host,id,gun,20,f)
			var muzzle:Vector3=grip*Vector3(0,0,-sandbox.weapon_muzzle_distance(int(sandbox.role_weapon.get(id,-1))))
			a["aim_alignment"]=(-grip.basis.z).normalized().dot((aim_point-muzzle).normalized())
			a["aim_raised"]=float(a.aim_alignment)>.90
		else:a["aim_raised"]=_p(f,20).y>_p(f,10).y-.14 and float(a.aim_alignment)>.55
		if bool(a.get("aim_raised",false)) and living.has(id) and sandbox.brains.has(id):
			sandbox.brains[id].state="Officer aiming / challenge" if kind=="Threaten" and living.is_officer(id) else "Armed encounter"
		if bool(a.get("aim_raised",false)) and t>=float(a.get("threat_refresh",0.0)):
			a["threat_refresh"]=t+0.75;threats.aim(target,id)
		if kind=="Threaten":
			if bool(a.get("aim_raised",false)) and not bool(a.get("warned",false)):
				a["warned"]=true;voice.speak(id,"angry",2);_threat_response(target,id)
		elif can_see and time<float(a.get("stagger_until",0.0)):
			_reaction_fire_tick(id,dt)
			a["next_fire"]=maxf(float(a.get("next_fire",0.0)),float(reaction_gun_intent.get(id,{}).get("next_fire",0.0)))
		elif can_see and bool(a.get("aim_raised",false)) and t>(0.14 if str(sandbox.roles.get(id,""))=="Sheriff" else 0.25) and time>=float(a.get("next_fire",0.0)):
			if _fire_gun(id,target,f,tf):
				a["fired"]=true;a["shots"]=int(a.get("shots",0))+1
				var delay:float=sandbox.weapon_interval(int(sandbox.role_weapon.get(id,-1)))
				a["next_fire"]=time+delay*rng.randf_range(1.10,1.65)+(0.35 if int(a.shots)%3==0 else 0.0)
				reaction_gun_intent[id]={"target":target,"next_fire":float(a.next_fire)}
	elif kind in ["Arrest","Suplex","Grapple hold"]:
		_pair_action(id,target,a,f,tf,dt)
	elif kind in ["Tackle","Grapple"]:pass
	elif kind in Threats.GESTURES:
		threats.pose(id,f,a,dir,dt)
	elif kind in ["Hands head","Hand mouth","Hands mouth","Cross arms","Box guard"]:
		if target>=0 or a.has("witness_point"):_face_target(id,f,at)
		_expression_pose(id,f,kind,t,dir)
	elif kind in ["Nod","Shake head"]:
		var offset:Vector3=Vector3.UP*sin(t*8.0*float(a.get("style",1.0)))*0.32 if kind=="Nod" else dir.cross(Vector3.UP)*sin(t*9.0*float(a.get("style",1.0)))*0.55
		_look(id,_p(f,12)+dir*1.1+offset)
	elif kind in ["Wave","Gesture","Handhold","Hug","Fist bump","Box guard"]:
		var chest:=_p(f,10);var side:=dir.cross(Vector3.UP)
		var reach:Vector3=WaveMotion.target(chest,dir,t*float(a.get("style",1.0)))
		if kind=="Gesture":
			var beat:float=t*5.0*float(a.get("style",1.0))+float(a.get("gesture_phase",0.0))
			reach=chest+dir*(0.35+0.10*sin(beat))+side*(0.23+0.12*cos(beat*0.7))+Vector3.UP*(0.12+0.14*sin(beat*1.2))
			if a.has("witness_point"):_look(id,at)
		if kind=="Handhold" and tf.size()==147:reach=_p(tf,16) if id>target else _p(tf,20)
		elif kind=="Fist bump" and tf.size()==147:reach=(_p(tf,20)+_p(f,20))*0.5
		elif kind=="Hug" and tf.size()==147:reach=_p(tf,10)+side*0.20
		elif kind=="Box guard":reach=chest+dir*0.28+Vector3.UP*0.20
		var out:PackedFloat32Array=f.duplicate()
		var left:bool=kind=="Handhold" and id<target
		var upper:int=14 if left else 18
		var body_side:Vector3=(_p(f,18)-_p(f,14)).normalized()
		if kind=="Wave":reach=_p(f,12)+body_side*(0.30+0.10*sin(t*12.0))+Vector3.UP*(0.14+0.08*cos(t*12.0))+dir*0.16
		_arm_pose(out,f,upper,reach,body_side*(-1.0 if left else 1.0)-Vector3.UP)
		if kind=="Hug":_arm_pose(out,f,14,_p(tf,10)-body_side*0.20 if tf.size()==147 else chest-body_side*0.25+dir*0.35,-body_side-Vector3.UP)
		gesture_drive(id,out,0.94*smoothstep(0.0,0.18,t)*(1.0-smoothstep(duration-0.2,duration,t)),0.0,0.0,left or kind=="Hug",not left or kind=="Hug")
		if tf.size()==147:
			_look(id,_p(tf,12))
			if kind in ["Handhold","Hug","Fist bump"] and id<target and actions.has(target) and int(actions[target].get("target",-1))==id:
				_social_contact(id,target,f,tf,kind,dt)
	elif kind=="Sad":_look(id,own+dir*0.6-Vector3.UP*0.55)
	elif kind=="Concern":_look(id,at)
func _social_contact(id:int,target:int,f:PackedFloat32Array,tf:PackedFloat32Array,kind:String,dt:float)->void:
	# A compliant two-body contact only engages after both hands actually meet.
	# Equal/opposite native impulses preserve momentum; no transform pinning.
	var h1:int=16 if kind=="Handhold" else 20
	var h2:int=20 if kind=="Handhold" else (10 if kind=="Hug" else 20)
	var p:=_p(f,h1);var q:=_p(tf,h2);var gap:Vector3=q-p
	if gap.length()>0.22:return
	var motion:PackedFloat32Array=host.runtime.part_motion(id);var other_motion:PackedFloat32Array=host.runtime.part_motion(target)
	if motion.size()!=126 or other_motion.size()!=126:return
	var va:=Vector3(motion[h1*6],motion[h1*6+2],-motion[h1*6+1]);var vb:=Vector3(other_motion[h2*6],other_motion[h2*6+2],-other_motion[h2*6+1])
	var j:Vector3=(gap*110.0+(vb-va)*6.0).limit_length(28.0)*dt
	host.runtime.impulse(id,h1,p,j);host.runtime.impulse(target,h2,q,-j)
var reaction_gun_intent:Dictionary={}
func _reaction_fire_tick(id:int,dt:float)->void:
	if id==sandbox.hero or not sandbox.ai_enabled or not sandbox._alive(id) or not _firearm(id) or host.runtime.is_severed(id,20) or host.runtime.is_severed(id,19) or host.recovery.frozen.has(id) or restrained.has(id) or host.recovery.rising(id):return
	if host.injuries!=null and not host.injuries.usable(id,20):return
	var intent:Dictionary=reaction_gun_intent.get(id,{})
	var a:Dictionary=actions.get(id,{})
	if a.get("kind","")=="Threaten":return
	if a.get("kind","")=="Gun aim":
		intent["target"]=int(a.get("target",-1));intent["next_fire"]=maxf(float(intent.get("next_fire",0.0)),float(a.get("next_fire",0.0)))
	var target:int=int(intent.get("target",-1))
	if not sandbox._alive(target):
		target=-1
		if time>=float(intent.get("search",0.0)):
			var best:float=15.0;var p:Vector3=host.runtime.center(id)
			for other in sandbox.roles:
				if other==id or not sandbox._alive(other) or not (hostile(id,other) or Fighters.enemies(host,id,other)):continue
				var distance:float=p.distance_to(host.runtime.center(other))
				if distance<best:best=distance;target=other
			intent["search"]=time+0.25;intent["target"]=target
	reaction_gun_intent[id]=intent
	if target<0 or not sandbox._alive(target):return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	var tf:PackedFloat32Array=host.runtime.part_frames(target)
	if f.size()!=147 or tf.size()!=147:return
	var hand:Vector3=_p(f,20);var shoulder:Vector3=_p(f,18);var aim:Vector3=_p(tf,10)
	if hand.distance_to(aim)>15.0 or not sandbox._visible(hand,aim):return
	var want:Vector3=(aim-shoulder).normalized()
	var goal:Vector3=shoulder+want*0.48
	var motion:PackedFloat32Array=host.runtime.part_motion(id)
	var v:=Vector3.ZERO
	if motion.size()==126:v=Vector3(motion[120],motion[122],-motion[121])-Vector3(motion[108],motion[110],-motion[109])
	# Weak equal-and-opposite muscular assist; no task stop, pose override or aim ray correction.
	var j:Vector3=((goal-hand)*18.0-v*2.0).limit_length(5.0)*dt
	host.runtime.impulse(id,20,hand,j);host.runtime.impulse(id,18,shoulder,-j)
	if time<float(intent.get("next_fire",0.0)):return
	var weapon:int=int(sandbox.role_weapon.get(id,-1))
	if _shoot_ray(id,weapon,f):
		intent["next_fire"]=time+sandbox.weapon_interval(weapon)*1.4
		reaction_gun_intent[id]=intent
func _firearm(id:int)->bool:
	if id==sandbox.hero:return false
	var weapon:int=int(sandbox.role_weapon.get(id,-1))
	if weapon<0:return false
	var name:String=str(host.runtime.weapon_name(weapon)).to_lower().trim_prefix("weapon_")
	return name in ["pistol","deagle","shotgun","baretta","micro_uzi","mp5","ak47","m4","sniperrifle","m40a1","smg","sniper"]
func _gun(id:int,target:int,threat_only:bool=false)->bool:
	if host.fighting_disabled:return false
	if blocked(id) or actions.has(id) or not _firearm(id) or not sandbox._alive(target) or host.runtime.is_severed(id,20) or (host.injuries!=null and not host.injuries.usable(id,20)):return false
	living.motion.release(id);living.motion.clear_physical(id)
	_stop_learned(id);host.runtime.walk(id,0.0,0.0,host.yaw)
	host._release_native_authority(id);host.recovery.interrupt_action(id);
	if not direct_actor(id):host.recovery.cancel(id);host.runtime.animated(id,0)
	actions[id]={"kind":"Threaten" if threat_only else "Gun aim","target":target,"t":0.0,"duration":rng.randf_range(2.0,4.0),"fired":false,"next_fire":float(reaction_gun_intent.get(id,{}).get("next_fire",0.0)),"shots":0,"lost_view":0.0}
	cortex.social.record_own(id,target,"challenge" if threat_only else "fight")
	if not threat_only:reaction_gun_intent[id]={"target":target,"next_fire":float(actions[id].next_fire)}
	if not living.has(id):emotions.on_aim(id,target)
	if threat_only and not living.is_officer(id):living.witness_event(target,id,host.runtime.center(target),2)
	return true
func _fire_gun(id:int,target:int,f:PackedFloat32Array,tf:PackedFloat32Array)->bool:
	if host.fighting_disabled:return false
	var weapon:int=int(sandbox.role_weapon.get(id,-1))
	if weapon<0 or not sandbox._alive(target):return false
	var origin:Vector3=_p(f,20);var aim:Vector3=(_p(tf,10)-origin).normalized()
	var dir:Vector3=(origin-_p(f,19)).normalized()
	var gun:RigidBody3D=host.agents[id].get("held_weapon_visual")
	if is_instance_valid(gun) and gun.has_meta("held_grip"):
		var grip:Transform3D=Fighters.grip_target(host,id,gun,20,f)
		var muzzle:Vector3=grip*Vector3(0,0,-sandbox.weapon_muzzle_distance(weapon))
		var toward:Vector3=(_p(tf,10)-muzzle).normalized()
		var actual:Vector3=-grip.basis.z.normalized()
		var error:float=actual.angle_to(toward)
		var tolerance:float=atan2(.28,maxf(1.0,muzzle.distance_to(_p(tf,10))))
		if error>maxf(.035,tolerance) and float(actions.get(id,{}).get("t",0.0))<1.6:return false
	elif dir.length_squared()<0.01 or dir.dot(aim)<0.60:return false
	if not sandbox._visible(origin,_p(tf,10)):return false
	if native_aim.has(id):host.runtime.gun_ready(id) # optional native readiness update; physical arm alignment gates shots
	return _shoot_ray(id,weapon,f)
func _armed_light_hit(victim:int,source:int,weapon:int,part:int,point:Vector3,dir:Vector3)->bool:
	# Gameplay-only balanced impact. Existing bodyBalance, arm drives and native
	# contact solver stay live. The full native ShotTask remains the severe path.
	if not living.has(victim) or living.role(victim) not in (living.OFFICERS+living.HOSTILES) or not actions.has(victim):return false
	var a:Dictionary=actions[victim]
	if a.kind not in ["Threaten","Gun aim"] or blocked(victim) or not host.runtime.is_balancing(victim) or host.runtime.is_fallen(victim):return false
	if part<=0 or part==12 or part>=21 or host.injuries==null or not host.injuries.usable(victim,part) or not host.injuries.usable(victim,20):return false
	var name:String=str(host.runtime.weapon_name(weapon)).to_lower()
	var force:float=sandbox.weapon_power(weapon);var damage:float=sandbox.weapon_damage(weapon)
	if name.contains("shotgun") or force<=0.0 or force>50.0 or damage<=0.0 or damage>25.0:return false
	var old:float=float(host.agents[victim].health)
	var local_damage:float=host.injuries.firearm_limb_damage(part,damage,force,weapon)
	if old-damage<55.0 or host.injuries.health(victim,part)*host.injuries.CAPACITY[part]-local_damage<host.injuries.CAPACITY[part]*.30:return false
	host.runtime.impulse(victim,part,point,dir*force)
	host.injuries.firearm_hit(victim,part,point,damage,force,weapon)
	host.agents[victim].health=old-damage;host.hit_marks[victim]={"point":point,"time":host.face_clock}
	sandbox.brains[victim]["last_attacker"]=source;sandbox.brains[victim]["living_last_severe"]=false
	living.profiles[victim]["combat_target"]=source;living.profiles[victim]["combat_until"]=time+12.0
	if sandbox._alive(source):a.target=source;a.kind="Gun aim"
	a["stagger_until"]=time+.30;a.duration=maxf(float(a.duration),float(a.t)+2.0)
	if host.impact_fx!=null:host.impact_fx.emit(point,-dir,10)
	host._voxel_hit(victim,part,point,dir)
	return true
func _shoot_ray(id:int,weapon:int,f:PackedFloat32Array,aim:Vector3=Vector3.ZERO)->bool:
	if weapon<0 or weapon>=host.runtime.weapon_count() or f.size()!=147:return false
	if id==sandbox.hero and not sandbox.consume_round(weapon):return false
	var origin:Vector3=_p(f,20);var dir:Vector3=aim.normalized() if aim.length_squared()>0.01 else (origin-_p(f,19)).normalized()
	if dir.length_squared()<0.01:return false
	if id!=sandbox.hero and str(sandbox.roles.get(id,""))=="Sheriff":
		var state:Dictionary=sandbox.brains.get(id,{})
		if int(state.get("sheriff_rounds",6))<=0:return false
		state["sheriff_rounds"]=int(state.get("sheriff_rounds",6))-1
	var muzzle:Vector3=origin+dir*sandbox.weapon_muzzle_distance(weapon)
	var held:Transform3D=GripModel.grip_transform(str(host.runtime.weapon_name(weapon)),origin,dir)
	muzzle=held*Vector3(0,0,-sandbox.weapon_muzzle_distance(weapon))
	var gun:RigidBody3D=host.agents[id].get("held_weapon_visual") if host.agents.has(id) else null
	if is_instance_valid(gun) and gun.has_meta("held_grip"):
		if aim.length_squared()<=0.01:held=Fighters.grip_target(host,id,gun,20,f)
		gun.global_transform=held
		dir=-held.basis.z.normalized();muzzle=held*Vector3(0,0,-sandbox.weapon_muzzle_distance(weapon))
	# First resolve the short hand-to-muzzle segment, then the full barrel ray.
	# This lets contact shots at feet, props or a nearby wall register as well.
	var reach:float=clampf(float(sandbox._weapon_data(weapon).get("range",40.0)),1.0,1500.0)
	sandbox.shot_feedback(id,muzzle,dir)
	var victim:int=-1;var part:int=-1;var point:=Vector3.ZERO;var wall:Dictionary={}
	for segment in [PackedVector3Array([origin,muzzle]),PackedVector3Array([muzzle,muzzle+dir*reach])]:
		var start:Vector3=segment[0];var end:Vector3=segment[1]
		var query:=PhysicsRayQueryParameters3D.create(start,end,1)
		query.hit_from_inside=true
		if is_instance_valid(gun):query.exclude=[gun.get_rid()]
		wall=host.get_world_3d().direct_space_state.intersect_ray(query)
		var best:float=start.distance_to(end) if wall.is_empty() else start.distance_to(wall.position)
		var ray:Vector3=(end-start).normalized()
		for other in host.agents.keys():
			if other==id:continue
			var pick:PackedFloat32Array=host.runtime.ray_pick(other,start,start+ray*best)
			if pick.size()!=4:continue
			var at:=Vector3(pick[1],pick[2],pick[3]);var gap:float=start.distance_to(at)
			if gap<=best:victim=other;part=int(pick[0]);point=at;best=gap
		if victim>=0 or not wall.is_empty():break
	if id==sandbox.hero:sandbox.brain.threats.missed_player_shot(id,victim)
	if victim<0:
		if not wall.is_empty():
			var collider:Variant=wall.get("collider")
			if is_instance_valid(collider) and collider.has_meta("monster_spider"):
				host.monsters.damage(int(collider.get_meta("monster_spider")),sandbox.weapon_damage(weapon),dir*sandbox.weapon_power(weapon))
			if collider is RigidBody3D and not collider.freeze and not collider.has_meta("monster_spider"):
				cortex.perception.mark(collider,id,"shot")
				_prop_shot(collider,wall.position,dir*sandbox.weapon_power(weapon))
			if collider is RigidBody3D:collider.set_meta("last_weapon_hit",host.face_clock)
			if host.map_maker!=null:host.map_maker.range_hit(collider)
			if host.impact_fx!=null:host.impact_fx.emit_blunt(wall.position,wall.normal,2.0)
		return true
	if not sandbox._alive(victim):
		# Dead bodies remain physical targets; never restart a living shot/balance task.
		host.runtime.impulse(victim,part,point,dir*sandbox.weapon_power(weapon))
		host.hit_marks[victim]={"point":point,"time":host.face_clock}
		if host.impact_fx!=null:host.impact_fx.emit(point,-dir,14)
		host._voxel_hit(victim,part,point,dir)
		if host.injuries!=null:host.injuries.firearm_hit(victim,part,point,sandbox.weapon_damage(weapon),sandbox.weapon_power(weapon),weapon)
		return true
	if host.monsters.relentless(victim) and host.monsters.bullet_hit(victim,part,point,dir,sandbox.weapon_damage(weapon),sandbox.weapon_power(weapon),id):
		cortex.social.record_own(id,victim,"shot");cortex.social.shot_pain(victim,id,sandbox.weapon_damage(weapon));cortex.social.witness(victim,id,point,false);return true
	if _armed_light_hit(victim,id,weapon,part,point,dir):
		cortex.social.record_own(id,victim,"shot");cortex.social.shot_pain(victim,id,sandbox.weapon_damage(weapon));cortex.social.witness(victim,id,point,false);return true
	if actions.has(victim):
		var prior:Dictionary=actions[victim]
		if living.has(victim) and prior.kind in ["Gun aim","Threaten"]:
			living.profiles[victim]["combat_target"]=id;living.profiles[victim]["combat_until"]=time+12.0
		if prior.kind=="Gun aim":reaction_gun_intent[victim]={"target":id,"next_fire":float(prior.get("next_fire",0.0))}
		finish(victim)
	_release_manual(victim);queued_combat.erase(victim)
	host._release_taxi_hold(victim)
	if host.injuries!=null:host.injuries.before_hit(victim)
	host.recovery.shot_interrupt(victim);host._release_native_authority(victim)
	if host.awareness_controller!=null:host.awareness_controller.interrupt(victim)
	if host.recovery.frozen.has(victim):host.recovery.freeze(victim,false)
	var old:float=float(host.agents[victim]["health"])
	var hp:float=-1.0
	hp=weapon_reaction(victim,weapon,part,point,dir,old,0.0,part==12)
	if hp>=0:
		if old>hp:cortex.social.record_own(id,victim,"shot")
		if hp>0.0:cortex.social.shot_pain(victim,id,maxf(0.0,old-hp))
		cortex.social.witness(victim,id,point,hp<=0.0)
		if host.injuries!=null:host.injuries.firearm_hit(victim,part,point,sandbox.weapon_damage(weapon),sandbox.weapon_power(weapon),weapon)
		host.agents[victim]["health"]=0.0 if host.runtime.is_severed(victim,12) else hp;host.hit_marks[victim]={"point":point,"time":host.face_clock}
		if sandbox.brains.has(victim):sandbox.brains[victim]["last_attacker"]=id;sandbox.brains[victim]["living_last_severe"]=true
		if host.impact_fx!=null:host.impact_fx.emit(point,-dir,14)
		host._voxel_hit(victim,part,point,dir)
		if hp<=0.0 or host.runtime.is_severed(victim,12):fatal_hit(victim,point,host.runtime.is_severed(victim,12),part,dir)
	else:host._set_status("Native weapon shot failed: "+str(host.runtime.last_error()))
	return true
func _prop_shot(body:RigidBody3D,point:Vector3,force:Vector3)->void:
	if body.freeze:return
	if body.can_sleep:
		body.can_sleep=false
		var ref:WeakRef=weakref(body)
		host.get_tree().create_timer(0.5).timeout.connect(func():
			var node:Variant=ref.get_ref()
			if is_instance_valid(node):node.can_sleep=true)
	body.sleeping=false
	body.apply_impulse(force,point-body.global_position)
func _apply_gun_pose(id:int,f:PackedFloat32Array,at:Vector3,weapon:int,elapsed:float)->void:
	if f.size()!=147 or host.runtime.is_severed(id,20):return
	var out:PackedFloat32Array=f.duplicate()
	if id==sandbox.hero and not sandbox.reload_state.is_empty():
		var clip:String=str(sandbox.reload_state.clip)
		if host.recovery.clips.has(clip):
			var pose:PackedFloat32Array=host.recovery._sample(clip,sandbox.reload_phase())
			if pose.size()==147:
				var rig:Array=host.agents[id].rig
				for i in range(13,21):
					var par:int=rig[i].parent;var q:Quaternion=host.recovery._q(out,par)*host.recovery._q(pose,par).inverse()*host.recovery._q(pose,i)
					host.recovery._write(out,i,host.recovery._p(out,i),q.normalized());sandbox.player_tools._reattach(out,out,rig,i,true)
				gesture_drive(id,out,host.gun_aim_strength,0.0,0.0,true,true);return
	var shoulder:=_p(f,18);var elbow:=_p(f,19);var hand:=_p(f,20)
	var side:Vector3=(_p(f,18)-_p(f,14)).normalized()
	var forward:Vector3=(at-shoulder).normalized()
	if forward.length_squared()<0.01:return
	var upper_len:float=shoulder.distance_to(elbow);var lower_len:float=elbow.distance_to(hand)
	var elbow_goal:Vector3=shoulder+(forward-Vector3.UP*0.16+side*0.06).normalized()*upper_len
	var gun_dir:Vector3=(at-elbow_goal).normalized()
	var goal:Vector3=elbow_goal+gun_dir*lower_len
	var recoil:float=clampf(sandbox.weapon_fx.pulse(id)/0.15,0.0,1.0)
	goal+=Vector3.UP*recoil*0.035-forward*recoil*0.035
	_arm_pose(out,f,18,goal,elbow_goal-shoulder)
	if elapsed<0.20:host.runtime.message(id,"setStiffness bodyStiffness=14 damping=1 mask=ua")
	var name:String=str(host.runtime.weapon_name(weapon)).to_lower() if weapon>=0 else "pistol"
	var two:bool=str(sandbox.roles.get(id,""))!="Sheriff" and host.gun_two_hands and not host.runtime.is_severed(id,16) and (not (name.contains("pistol") or name.contains("deagle")) or id==sandbox.hero or id%2==0)
	if two:
		_arm_pose(out,f,14,goal+forward*0.06-side*0.035-Vector3.UP*0.055,-side-Vector3.UP)
	# Drive relative joint targets, never set body positions or freeze the solver.
	gesture_drive(id,out,host.gun_aim_strength*smoothstep(0.0,0.16,elapsed)*(0.72 if time<float(actions.get(id,{}).get("stagger_until",0.0)) else 1.0),0.0,0.0,two,true)
	if living.has(id):
		# Supplemental arm target uses a bounded impulse, as in the physical punch controller.
		# No root pin or ray redirection.
		var motion:PackedFloat32Array=host.runtime.part_motion(id)
		if motion.size()==126:
			var v:=Vector3(motion[120],motion[122],-motion[121])
			var j:Vector3=((goal-hand)*18.0-v*1.8).limit_length(2.3)*smoothstep(0.0,.20,elapsed)
			host.runtime.impulse(id,20,hand,j);host.runtime.impulse(id,10,_p(f,10),-j)
	if id!=sandbox.hero or not sandbox.player_tools.active():_look(id,at)
func request_player_fire(screen:Vector2)->void:
	if not sandbox._alive(sandbox.hero) or sandbox.equipped!="Gun" or not sandbox.reload_state.is_empty():return
	if host.weapon_idx<0:return
	if int(sandbox.ammo(host.weapon_idx).mag)<=0:sandbox.reload_weapon();return
	player_fire_pending=true;player_fire_deadline=time+0.65
	player_fire_at=_camera_target(Vector2.INF if sandbox.player_tools.first_person else screen)
func _camera_target(screen:Vector2=Vector2.INF)->Vector3:
	if host.cam==null:return Vector3.ZERO
	var vp:Vector2=host._view_point(screen) if screen.is_finite() and host._inside_view(screen) else Vector2(host.render_view.size)*0.5
	var origin:Vector3=host.cam.project_ray_origin(vp);var ray:Vector3=host.cam.project_ray_normal(vp)
	var best:float=1500.0;var aimed_actor:int=-1
	for other in host.agents.keys():
		if other==sandbox.hero:continue
		var pick:PackedFloat32Array=host.runtime.ray_pick(other,origin,origin+ray*best)
		if pick.size()==4:
			var gap:float=origin.distance_to(Vector3(pick[1],pick[2],pick[3]))
			if gap<best:best=gap;aimed_actor=other
	var wall:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin+ray*best))
	if not wall.is_empty():return wall["position"]
	if sandbox.equipped=="Gun" and aimed_actor>=0 and sandbox._alive(aimed_actor):emotions.record_aim_contact(aimed_actor)
	return origin+ray*best
func stop_player_aim(id:int)->void:
	if not player_aiming.has(id):return
	player_aiming.erase(id);player_fire_pending=false;player_fire_at=Vector3.INF
	if host.agents.has(id) and not host.recovery.shot_locked(id) and not host.runtime.is_dead(id):
		host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		host.runtime.message(id,"pointArm start=false")
		pointing.erase(id)
func player_aim_tick(dt:float,move_input:Vector2)->void:
	var id:int=sandbox.hero
	if sandbox.equipped!="Gun" or not sandbox._alive(id) or host.free_move or host.taxi_drive:
		stop_player_aim(id);return
	if blocked(id) or host.runtime.is_fallen(id) or actions.has(id) or host.runtime.is_severed(id,20):
		stop_player_aim(id);return
	if not player_aiming.has(id):
		if not host.recovery.active(id) and not host.recovery.feet_supported(id):return
		_stop_learned(id);host._release_native_authority(id);host.recovery.interrupt_action(id);host.recovery.cancel(id);host.runtime.animated(id,0)
		host.recovery.aim_states.erase(id);player_aiming[id]=0.0
	player_aiming[id]=float(player_aiming[id])+dt
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return
	var at:Vector3=player_fire_at if player_fire_pending and player_fire_at.is_finite() else _camera_target(Vector2.INF if sandbox.player_tools.first_person else host.pointer)
	if not at.is_finite():return
	emotions.observe_player_aim(at)
	# Real native stick locomotion while armed, original Hero clips return when disarmed.
	var movement:Vector2=move_input.limit_length(1.0)*0.95
	if host.recovery.feet_supported(id):locomotion.drive(id,movement,host.yaw,sandbox.sprint or PCBindings.down("sprint"),f,false)
	else:host.runtime.walk(id,0.0,0.0,host.yaw)
	_point(id,at,false)
	_apply_gun_pose(id,f,at,host.weapon_idx,float(player_aiming[id]))
	if player_fire_pending and time>=player_next_fire:
		var actual:Vector3=(_p(f,20)-_p(f,19)).normalized();var want:Vector3=(at-_p(f,20)).normalized()
		if (float(player_aiming[id])>0.12 and actual.dot(want)>0.80) or time>=player_fire_deadline:
			_shoot_ray(id,host.weapon_idx,f,want);player_fire_pending=false;player_fire_at=Vector3.INF;player_next_fire=time+sandbox.weapon_interval(host.weapon_idx)
func _pickup(id:int)->bool:
	if id==sandbox.hero:return false
	if not gun_pickup or int(sandbox.role_weapon.get(id,-1))>=0 or is_instance_valid(Fighters.weapon_body(host,id,20)):return false
	for prop in host.props.duplicate():
		if is_instance_valid(prop) and (prop.has_meta("weapon_index") or prop.has_meta("fighter_role")) and host.runtime.center(id).distance_to(prop.global_position)<1.1:
			sandbox.role_weapon[id]=int(prop.get_meta("weapon_index",-1));remember(id,"Found weapon",-1,"happy",0.35,prop.global_position);sandbox.equip_pickup(id,prop);return true
	return false
func _near_gun(id:int)->Vector3:
	if id==sandbox.hero:return Vector3.INF
	if not gun_pickup or int(sandbox.role_weapon.get(id,-1))>=0:return Vector3.INF
	var p:Vector3=host.runtime.center(id);var best:float=5.5;var goal:=Vector3.INF
	for prop in host.props:
		if is_instance_valid(prop) and prop.has_meta("weapon_index"):
			var d:float=p.distance_to(prop.global_position)
			if d<best:best=d;goal=prop.global_position
	return goal
# Revamp dummies use sparse ambient decisions, independent of Cortex chat.
func _revamp_ambient(id:int,b:Dictionary,p:Vector3)->void:
	b["target"]=-1;focus.erase(id);b["run"]=false
	if not b.get("spawn_greeted",false) and host.runtime.is_balancing(id):
		b["spawn_greeted"]=true;gesture(id,"Wave");return
	if time<float(b.get("ambient_gaze_until",0.0)):
		_look(id,Vector3(b["ambient_gaze"]));gaze_until[id]=time+0.6
	if b.get("state","")=="Ambient walk" and time<float(b.get("ambient_until",0.0)) and p.distance_to(Vector3(b["goal"]))>0.65:
		_go(id,b,p,b["goal"],false);return
	if b.get("ambient_walk_active",false):
		b["ambient_walk_active"]=false;b["ambient_walk_at"]=time+30.0
	b["move"]=Vector2.ZERO;b["state"]="Idle"
	if not b.has("ambient_walk_at"):b["ambient_walk_at"]=time+(5.0 if host.agents[id].get("animated_npc",false) else 30.0)
	var walk_due:bool=time>=float(b["ambient_walk_at"])
	if walk_due:b["ambient_walk_at"]=time+(8.0 if host.agents[id].get("animated_npc",false) else 30.0)
	if walk_due and rng.randf()<(0.65 if host.agents[id].get("animated_npc",false) else 0.40):
		var angle:float=rng.randf_range(-PI,PI)
		var distance:float=[rng.randf_range(0.8,2.0),rng.randf_range(2.5,4.5),rng.randf_range(5.0,8.0)][rng.randi_range(0,2)]
		var goal:Vector3=p+Vector3(sin(angle),0,cos(angle))*distance
		if sandbox._visible(p+Vector3.UP*0.4,goal+Vector3.UP*0.4):
			b["state"]="Ambient walk";b["ambient_walk_active"]=true;b["ambient_until"]=time+minf(15.0,3.0+distance*2.0);_go(id,b,p,goal,false);return
	if time<float(b.get("ambient_at",0.0)):return
	b["ambient_at"]=time+rng.randf_range(7.0,18.0)
	var roll:float=rng.randf()
	if roll<0.58:
		var at:Vector3=p+Vector3(rng.randf_range(-3,3),0.5,rng.randf_range(-3,3))
		var nearest:float=5.0
		var friend_id:int=-1
		for other in sandbox.brains:
			if other==id or not sandbox._alive(other) or not physical(other) or Fighters.enemies(host,id,other):continue
			var q:Vector3=host.runtime.center(other)
			if p.distance_to(q)<nearest and sandbox._visible(p,q):nearest=p.distance_to(q);at=q+Vector3.UP*.4;friend_id=other
		b["ambient_gaze"]=at;b["ambient_gaze_until"]=time+rng.randf_range(2.0,4.0)
		_look(id,at)
		if friend_id>=0 and rng.randf()<.55:gesture(id,["Wave","Nod","Gesture"][rng.randi_range(0,2)],friend_id)
	elif roll<0.70:
		gesture(id,["Wave","Nod","Shrug","Cross arms","Gesture"][rng.randi_range(0,4)])
	elif roll<0.82:
		voice.speak(id,["chat","happy","effort"][rng.randi_range(0,2)])
	elif roll<0.90:
		for prop in host.props:
			if is_instance_valid(prop) and not prop.freeze and p.distance_to(prop.global_position)<1.2:
				_look(id,prop.global_position);prop.apply_central_impulse((prop.global_position-p).normalized()*minf(prop.mass,8.0));gesture(id,"Gesture");break

func _decide(id:int)->void:
	if not sandbox.brains.has(id) or blocked(id) or actions.has(id):return
	var b:Dictionary=sandbox.brains[id];var p:Vector3=host.runtime.center(id);var role:String=sandbox.roles[id]
	if host.agents.get(id,{}).get("revamp_dummy",false):
		if Fighters.challenge_player(self,id,b,p):return
		var has_enemy:bool=false
		for other in sandbox.roles:
			if sandbox._alive(other) and Fighters.enemies(host,id,other):has_enemy=true;break
		if int(host.agents[id].get("team",0))==0:
			if b.has("protect") and emotions.decide(id,b,p):return
			if threats.decide(id,b,p):return
			if emotions._comfort_decide(id,b,p):return
			emotions._discover(id,b,p)
			if emotions.decide(id,b,p) or _witness_decide(id,b,p):return
			_revamp_ambient(id,b,p);return
		if not has_enemy:_revamp_ambient(id,b,p);return
		_pickup(id)
		Fighters.decide(self,id,b,p,"Sheriff" if _firearm(id) else str(sandbox.roles[id]) if is_instance_valid(Fighters.weapon_body(host,id,20)) and Fighters.PROFILES.has(sandbox.roles[id]) else "Fighter");return
	if host.monsters.decide(self,id,b,p,role):return
	if Fighters.PROFILES.has(role):
		if not Fighters.challenge_player(self,id,b,p):Fighters.decide(self,id,b,p,role)
		return
	b["fear"]=maxf(0.0,float(b.get("fear",0.0))-0.015);b["anger"]=maxf(0.0,float(b.get("anger",0.0))-0.012)
	recall(id,b)
	if float(b.get("arrested_until",0.0))>time:b["state"]="Detained";b["move"]=Vector2.ZERO;return
	# Discover corpses even while an old sound/fear response exists. Live direct
	# threats retain priority; passive fear must not mask a newly found body.
	var danger:Dictionary=b.get("danger_response",{})
	var live_threat:bool=bool(danger.get("direct",false)) and threats._valid_source(danger) and time<float(danger.get("until",0.0))
	if not live_threat:
		if not (living.has(id) and time<float(living.profiles[id].get("combat_until",0.0))) and emotions._comfort_decide(id,b,p):return
		emotions._discover(id,b,p)
		if (b.has("corpse") or b.has("grief") or b.has("aid") or b.has("comfort_pull")) and not (living.has(id) and living.is_officer(id) and time<float(b.get("living_sound",{}).get("until",0.0))):
			b.erase("danger_response")
			if emotions.decide(id,b,p):return
	if host.mechanisms!=null and host.mechanisms.ai_decide(id,self):return
	if bool(danger.get("forced",false)) and live_threat and threats.decide(id,b,p):return
	if not live_threat and cortex.decide(id,b,p):return
	if not live_threat and (danger.is_empty() or time>=float(danger.get("until",0))) and cortex.chatting(id):b.move=Vector2.ZERO;b.run=false;b.state="Talking";return
	if living.decide(id,b,p):return
	if threats.decide(id,b,p):return
	if emotions.decide(id,b,p):return
	if _witness_decide(id,b,p):return
	var enemy:=-1;var friend_id:=-1;var nearest:=9.0;var friendly:=4.0
	for other in sandbox.roles:
		if other==id or not sandbox._alive(other):continue
		var q:Vector3=sandbox.sense_center(other);var d:float=p.distance_to(q)
		if d>9.0 or not sandbox._visible(p+Vector3.UP*0.4,q+Vector3.UP*0.4):continue
		if hostile(id,other):
			if d < nearest*(1.18 if other==int(focus.get(id,-1)) else 1.0):enemy=other;nearest=d
		elif d<friendly and relation(id,other)>0.25:friend_id=other;friendly=d
	_pickup(id)
	var goal:Vector3=b["goal"];var run:=false
	if enemy>=0:
		var q:Vector3=sandbox.sense_center(enemy);b["target"]=enemy;goal=q;focus[id]=enemy
		b["last_seen"]=q;b["alert"]=time+2.5
		if role=="Cop" and threats.surrendering(enemy):
			b["state"]="Detaining surrendering Homer"
			if nearest>1.25:_go(id,b,p,q,false)
			else:
				b["move"]=Vector2.ZERO;b["run"]=false;gesture(id,"Arrest",enemy)
			return
		var frightened:bool=fear_enabled and (role=="Civilian" or float(b["fear"])>0.7)
		if frightened:
			b["state"]="Flee";goal=p+(p-q).normalized()*4.5;run=true
			if nearest<1.4 and rng.randf()<0.09:gesture(id,"Fear curl",enemy);return
		elif nearest<1.4:
			b["state"]="Fight";b["move"]=Vector2(0.20 if id%2==0 else -0.20,clampf((nearest-0.86)*0.7,-0.25,0.55));b["run"]=false
			var ff:PackedFloat32Array=host.runtime.part_frames(id)
			if ff.size()==147:_face_target(id,ff,q)
			if time>=float(b.get("next_attack",0.0)):
				b["next_attack"]=time+rng.randf_range(0.18,0.42)
				if (actions.has(enemy) and actions[enemy]["kind"]=="Punch" and rng.randf()<0.30):gesture(id,"Box guard",enemy)
				elif role=="Cop" and sandbox.roles[enemy]=="Bandit" and rng.randf()<0.45:gesture(id,"Arrest",enemy)
				elif rng.randf()<0.13:gesture(id,["Grapple hold","Suplex","Tackle"][rng.randi_range(0,2)],enemy)
				elif rng.randf()<0.22:gesture(id,"Box guard",enemy)
				else:attack(id,enemy,"Punch",_direction_choice(id,enemy),rng.randf_range(0.40,0.90))
			return
		elif nearest<9.0 and time>=float(b.get("next_attack",0.0)) and _firearm(id):
			b["next_attack"]=time+1.4;b["state"]="Aim";b["move"]=Vector2.ZERO;_gun(id,enemy);return
		else:
			b["state"]="Pursue";run=nearest>2.6 and energy(id)>20.0
			var enemy_v:Vector3=sandbox.sense_velocity(enemy)
			enemy_v.y=0.0
			goal=q+enemy_v.limit_length(4.0)*clampf(nearest/Locomotion.RUN_SPEED*0.30,0.0,0.55)
	elif sandbox._alive(int(b.get("target",-1))) and time<float(b.get("alert",0.0)) and p.distance_to(Vector3(b["last_seen"]))>0.75:
		b["state"]="Investigate";goal=b["last_seen"];run=false
	elif role!="Civilian" and _near_gun(id).is_finite():
		focus.erase(id)
		goal=_near_gun(id);b["state"]="Find pickup"
	elif situational_learning and situations.observe(id,b,p):return
	elif exploration.orient(id,b,p):return
	elif exploration.decide(id,b,p):return
	elif social and friend_id>=0 and time>=float(b["timer"]):
		goal=host.runtime.center(friend_id)
		if friendly<1.6:
			b["timer"]=time+rng.randf_range(4,8);b["move"]=Vector2.ZERO
			var gestures:Array=["Wave","Gesture","Handhold","Hug","Fist bump","Nod","Shake head","Cross arms"]
			if threats.reactions:gestures.append_array(["Reassure","Apologize","Shrug","Celebrate","Disbelief","Encourage","Worried","Exhausted"])
			var kind:String=gestures[rng.randi_range(0,gestures.size()-1)]
			b["state"]=kind;gesture(id,kind,friend_id)
			if friend_id!=sandbox.hero and physical(friend_id) and not actions.has(friend_id) and kind in ["Handhold","Hug","Fist bump"]:gesture(friend_id,kind,id)
			relationships[_pair(id,friend_id)]=minf(1.0,float(relationships.get(_pair(id,friend_id),0.0))+0.10)
			remember(id,kind,friend_id,"happy",0.5,goal);remember(friend_id,kind,id,"happy",0.35,p);return
		b["state"]="Approach friend"
	elif time>=float(b["timer"]) or (p.distance_to(goal)<0.45 and b["state"] in ["Wander","Pursue","Approach friend","Find pickup"]):
		b["timer"]=time+rng.randf_range(2,6)
		var roll:float=rng.randf()
		if roll<0.30:
			goal=p;b["state"]="Idle";_look(id,p+Vector3(rng.randf_range(-2,2),0.5,rng.randf_range(-2,2)))
		elif roll<0.40 and social:
			b["move"]=Vector2.ZERO;b["state"]="Gesture";gesture(id,"Wave");return
		elif roll<0.45 and (float(b["fear"])>0.2 or float(b.get("sadness",0.0))>0.30):
			b["move"]=Vector2.ZERO;b["state"]="Sad";gesture(id,"Wipe tears" if threats.reactions and float(b.get("sadness",0.0))>0.45 else "Sad");return
		else:
			goal=b["home"]+Vector3(rng.randf_range(-5,5),0,rng.randf_range(-5,5));b["state"]="Wander";run=roll>0.89
	_go(id,b,p,goal,run)
func tick(dt:float,player_move:Vector2)->void:
	time+=dt;decision_clock+=dt;combat_player_move=player_move
	sandbox.sense_positions.clear();sandbox.sense_velocities.clear()
	arena_arrows.tick(self,dt)
	_events(dt)
	threats.process_sounds()
	cortex.observe(dt)
	living.housekeeping()
	var decide:bool=decision_clock>=0.18
	if decide:decision_clock=0.0
	for id in sandbox.roles.keys():
		if not sandbox._alive(id):continue
		if host.agents.get(id,{}).get("animated_npc",false):
			var b:Dictionary=sandbox.brains.get(id,{})
			var controlled:bool=actions.get(id,{}).get("kind","") in ["Punch","Team swing","Gun aim","Threaten"]
			var has_action:bool=(actions.has(id) and not controlled) or restrained.has(id) or living.motion.owns(id) or (emotions.owns(id) and not controlled) or host.recovery.action_states.has(id)
			var active_direct:bool=host.recovery.states.get(id,{}).get("kind","")=="npc_direct"
			var disturbed:bool=has_action or host.drag_id==id or host.recovery.frozen.has(id) or host.recovery.shot_locked(id) or host.recovery.rising(id) or host.freefall_actors.has(id) or host._awareness_busy(id) or host.taxi_holds.has(id) or host._native_owns(id) or (host.injuries!=null and host.injuries.owns(id))
			if active_direct and (host.runtime.velocity(id).length()>4.5 or host.runtime.is_fallen(id) or host.recovery.has_cuts(id)):
				disturbed=true
			if active_direct and not disturbed and posmod(Engine.get_physics_frames()+id,4)==0:
				var center:Vector3=host.runtime.center(id)
				for prop in host.props:
					if not is_instance_valid(prop) or prop.freeze:continue
					var delta:Vector3=center-prop.global_position
					var speed:Vector3=prop.linear_velocity
					if speed.length()>1.2 and delta.length()<1.5 and speed.dot(delta)>0.1:
						disturbed=true;break
			if disturbed:
				host.recovery.npc_release(id)
			else:
				var ai:bool=sandbox.ai_enabled and host.agents[id].get("animated_ai",true)
				if ai and decide and active_direct and not actions.has(id):_decide(id)
				if direct_actor(id) and actions.has(id):
					if actions[id].kind=="Team swing":Fighters.swing(self,id,dt)
					elif actions[id].kind in ["Gun aim","Threaten","Punch"]:_action_tick(id,dt)
				if not actions.has(id) or direct_actor(id):
					var input:Vector2=Vector2(b.get("move",Vector2.ZERO)) if ai else Vector2.ZERO
					var owns:bool=host.recovery.npc_pose_tick(id,input,float(b.get("heading",0.0)),dt,host.character_profile,bool(b.get("run",false)),sandbox.roles.get(id,"")=="Fighter",self)
					if owns:continue
				if not actions.has(id) and not ai:continue
		if host.agents.get(id,{}).get("revamp_dummy",false) and physical(id) and sandbox.ai_enabled:
			var ambient:Dictionary=sandbox.brains.get(id,{})
			var falling:bool=host.runtime.is_fallen(id) or host.freefall_actors.has(id)
			if falling and not bool(ambient.get("revamp_falling",false)) and time>=float(ambient.get("revamp_scream_at",0.0)):
				voice.speak(id,"fear",2);ambient["revamp_scream_at"]=time+4.0
			ambient["revamp_falling"]=falling
		if host.player_motion!=null and host.player_motion.holds_physical_pose(id):continue
		var fitted:bool=host.agents.get(id,{}).get("native_fitted",false)
		if fitted and custom_rise.has(id):continue # Studio ticks fitted recovery once, after gameplay owners.
		if not fitted and (custom_rise.has(id) or (host.agents.has(id) and host.monsters.relentless(id) and host.runtime.is_fallen(id))):
			if _custom_body_rise(id,dt):continue
			if host.auto_recovery and host.monsters.relentless(id) and host.runtime.is_fallen(id) and not host.recovery.shot_locked(id) and not host.freefall_actors.has(id):continue
		if living.vehicles.tick(id,dt) or living.motion.seat_tick(id,dt):continue
		if host._skate_owns(id) or fatal_motion.has(id):continue
		if sandbox._alive(id) and (not actions.has(id) or (id!=sandbox.hero and actions[id]["kind"]=="Box guard")) and not (id==sandbox.hero and manual_guard) and time>=float(stamina_wait.get(id,0.0)):
			stamina[id]=minf(STAMINA_MAX,energy(id)+dt*15.0)
		if host.monsters.relentless(id) and sandbox.ai_enabled and blocked(id) and not host.recovery.frozen.has(id) and host.drag_id!=id and not restrained.has(id):
			# Keep reaching/stepping even in externally triggered reaction tasks.
			host.monsters.reaction_fight(self,id,dt)
			continue
		if host.monsters.relentless(id) and sandbox.brains.get(id,{}).has("relentless_attack"):
			sandbox.brains[id].erase("relentless_attack");host.runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
			if actions.has(id) and actions[id].has("hand"):
				var current:PackedFloat32Array=host.runtime.part_frames(id)
				if current.size()==147:actions[id]["previous"]=_p(current,int(actions[id].hand))
		if sandbox.brains.get(id,{}).has("fighter_reach_attack") and (blocked(id) or not sandbox.ai_enabled or actions.has(id) or id==sandbox.hero):
			sandbox.brains[id].erase("fighter_reach_attack")
			host.runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
		if id!=sandbox.hero and blocked(id):_reaction_fire_tick(id,dt)
		if not physical(id) and not actions.has(id) and not restrained.has(id) and not queued_combat.has(id):continue
		if restrained.has(id):
			living.motion.release(id)
			_release_manual(id);emotions.release(id)
			host.runtime.walk(id,0.0,0.0,0.0);continue
		if host.recovery.rising(id):
			# Original animation owns the body until native bodyBalance handoff.
			queued_combat.erase(id)
			if sandbox.brains.has(id):
				sandbox.brains[id]["state"]="Getting up";sandbox.brains[id]["move"]=Vector2.ZERO;sandbox.brains[id]["run"]=false
			continue
		if blocked(id):
			living.motion.clear_physical(id,false)
			living.motion.release(id,false)
			queued_combat.erase(id);_release_manual(id);emotions.release(id)
			if not host.recovery.rising(id):host.runtime.walk(id,0.0,0.0,host.yaw)
			if actions.has(id):
				if actions[id].get("move","")=="kick":Fighters.kick_contact(self,id,actions[id],host.runtime.part_frames(id),dt)
				finish(id)
			# Release stale learned-walk ownership after landing, never during a native reaction.
			if sandbox._alive(id) and host.runtime.is_fallen(id) and not host.runtime.task_running(id) and not host.recovery.shot_locked(id) and not host.freefall_actors.has(id) and not host._awareness_busy(id):
				_stop_learned(id)
				if host.recovery.rising(id):continue
			elif not fitted:ground_wait.erase(id)
			continue
		if id!=sandbox.hero and not Fighters.PROFILES.has(str(sandbox.roles[id])):
			threats.maintain(id)
			if decide and sandbox.ai_enabled and witness_reactions and actions.has(id) and bool(actions[id].get("danger_owned",false)):
				var b:Dictionary=sandbox.brains.get(id,{})
				var danger:Dictionary=b.get("danger_response",{})
				if not b.is_empty() and not (bool(danger.get("direct",false)) and threats._valid_source(danger)):
					emotions._discover(id,b,host.runtime.center(id))
					if b.has("corpse") or b.has("grief"):
						finish(id);b.erase("danger_response");next_decision[id]=time
		if actions.has(id):
			living.motion.clear_physical(id,false)
			living.motion.release(id,false)
			emotions.release(id)
			if actions[id]["kind"]=="Team swing":Fighters.swing(self,id,dt)
			elif actions[id]["kind"]=="Bow draw":Fighters.bow_tick(self,id,dt)
			else:_action_tick(id,dt)
			continue
		if queued_combat.has(id):
			var queue:Array=queued_combat[id]
			if not queue.is_empty():
				var q:Dictionary=queue.pop_front()
				if queue.is_empty():queued_combat.erase(id)
				if q["kind"]=="Tackle":gesture(id,"Tackle",int(q["target"]),id==sandbox.hero)
				else:attack(id,int(q["target"]),str(q["kind"]),str(q["direction"]),float(q["power"]),int(q["chain"]))
			else:queued_combat.erase(id)
			if actions.has(id):continue
		if id==sandbox.hero and sandbox.equipped=="Gun":_release_manual(id);continue
		if not physical(id):continue
		if host.agents[id].get("body","Average")!="Average" and host.runtime.is_fallen(id):
			continue
		if not fitted:ground_wait.erase(id)
		if id==sandbox.hero:
			var pace:float=0.45 if sandbox.player_tools.crouched else 1.0
			move(id,player_move*pace,host.yaw,(sandbox.sprint or PCBindings.down("sprint")) and not sandbox.player_tools.crouched)
			_manual_tick(id,dt)
			if sandbox.equipped=="Fists" and not manual_active.has(id):Fighters.ready_pose(self,id,sandbox.fighter_loadout,host.runtime.part_frames(id))
			continue
		if host.click_walk_id==id:continue # explicit Walk Here owns movement, not autonomous AI
		if not sandbox.ai_enabled or (host.agents[id].get("animated_npc",false) and not host.agents[id].get("animated_ai",true)):
			living.motion.clear_physical(id)
			living.motion.release(id)
			emotions.release(id);_stop_learned(id);host.runtime.walk(id,0.0,0.0,0.0)
			if looking.has(id) and (host.awareness_controller==null or not host.awareness_controller.owns_gaze(id)):
				host.runtime.message(id,"headLook start=false");looking.erase(id);gaze_until.erase(id)
			continue
		if not next_decision.has(id):next_decision[id]=time+float(posmod(id,11))*DECISION_INTERVAL/11.0
		var actor_decide:bool=time>=float(next_decision[id])
		if actor_decide:
			next_decision[id]=time+DECISION_INTERVAL*(1.0 if int(host.actor_lod.get(id,0))==0 else 3.0 if int(host.actor_lod.get(id,0))==1 else 8.0)
			_decide(id)
		if actions.has(id):
			living.motion.clear_physical(id,false)
			living.motion.release(id,false);continue
		var b:Dictionary=sandbox.brains[id]
		var fighter_role:String=str(sandbox.roles[id])
		if not actions.get(id,{}).get("rear_hold",false) and not host.agents.get(id,{}).get("animated_npc",false) and Fighters.uses_reach_combat(host,id,fighter_role) and not (host.agents.get(id,{}).get("revamp_dummy",false) and _firearm(id)):
			var foe:int=int(b.get("target",-1))
			if sandbox._alive(foe) and Fighters.enemies(host,id,foe) and host.runtime.is_balancing(id) and host.recovery.feet_supported(id) and host.runtime.center(id).distance_to(sandbox.sense_center(foe))<=1.45 and sandbox._visible(host.runtime.center(id),sandbox.sense_center(foe)):
				_stop_learned(id)
				host.monsters.reaction_fight(self,id,dt,foe,false)
				continue
		if b.has("fighter_reach_attack"):
			b.erase("fighter_reach_attack");host.runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
		if energy(id)<12.0:b["run_exhausted"]=true
		elif energy(id)>30.0:b["run_exhausted"]=false
		var panic:bool=time<float(b.get("monster_panic_until",0.0))
		var wants_run:bool=bool(b.get("run",false)) and (panic or not bool(b.get("run_exhausted",false)))
		var authored:bool=false
		var social_pose:bool=b.has("protect") or b.has("comfort_pull") or (b.has("grief") and str(b.grief.get("phase","")) not in ["","Approach"]) or (b.has("aid") and str(b.aid.get("phase","")) in ["Pulse check","Comfort"])
		if social_pose:living.motion.release(id)
		if living.has(id):living.motion.release(id)
		if social_pose:living.motion.clear_physical(id,false)
		# Native Euphoria drives normal Smart NPC locomotion. Authored clips are muscle overlays only.
		if time<float(b.get("physical_interruption_until",0.0)):continue
		if not authored and not (bool(b.get("protect",{}).get("dive",false)) and host.runtime.task_running(id) and not host.recovery.feet_supported(id)):
			move(id,Vector2(b["move"])*float(living.profiles.get(id,{}).get("gait",1.0)),float(b["heading"]),wants_run)
		if not authored and not Fighters.PROFILES.has(str(sandbox.roles[id])):emotions.tick(id,dt)
		elif not authored:Fighters.ready_pose(self,id,str(sandbox.roles[id]),host.runtime.part_frames(id))
		if living.has(id) and living.enabled and not social_pose and int(host.actor_lod.get(id,0))<2:
			if Vector2(b.move).length()<.1 and time<float(b.get("living_expression_until",0.0)):_face_target(id,host.runtime.part_frames(id),host.runtime.center(id)+Vector3(-sin(float(b.heading)),0,-cos(float(b.heading)))*2.0)
			if not OS.has_feature("mobile") or int(host.actor_lod.get(id,0))==0:
				living.motion.physical_tick(id,b,dt,living.profiles[id])
			elif posmod(Engine.get_physics_frames()+id,3)==0:
				living.motion.physical_tick(id,b,dt*3.0,living.profiles[id])
		if wants_run and Vector2(b["move"]).length()>0.5:
			stamina[id]=maxf(0.0,energy(id)-dt*10.0);stamina_wait[id]=time+0.35
		if actor_decide and looking.has(id) and not owns_gaze(id) and (host.awareness_controller==null or not host.awareness_controller.owns_gaze(id)):
			host.runtime.message(id,"headLook start=false");looking.erase(id)
		if actor_decide and not host.agents.get(id,{}).get("revamp_dummy",false) and b.get("state","")=="Idle" and rng.randf()<0.035:voice.speak(id,"chat")
		if actor_decide and float(b.get("pain_until",0.0))>time and rng.randf()<0.10:voice.speak(id,"sad",1)
		if actor_decide and b.get("state","")=="Flee" and rng.randf()<0.12:voice.speak(id,"fear",1)
		if actor_decide and b.get("state","") in ["Fight","Pursue"] and rng.randf()<0.12:voice.speak(id,"angry",1)
		if b.get("state","")=="Fight" and sandbox._alive(int(focus.get(id,-1))):
			var frame:PackedFloat32Array=host.runtime.part_frames(id)
			if frame.size()==147:_face_target(id,frame,host.runtime.center(int(focus[id])))

func _rise_stop(id:int,retry:float=1.2)->void:
	if custom_rise.has(id) and host.agents.has(id):
		if custom_rise[id].get("native_muscle",false):host.runtime.pose_target(id,PackedFloat32Array())
		else:host.runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
	custom_rise.erase(id);ground_wait.erase(id);custom_rise_retry[id]=time+retry

func _rise_ground(at:Vector3)->Vector3:
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.40,at-Vector3.UP*2.0,1))
	if hit.is_empty() or Vector3(hit.normal).y<0.55:return Vector3.INF
	return hit.position

func _rise_rest_q(r:Array,k:int)->Quaternion:
	var q:Array=r[k].frame.rot
	return Quaternion(float(q[0]),float(q[1]),float(q[2]),float(q[3])).normalized()

func _rise_write_rotation(out:PackedFloat32Array,k:int,q:Quaternion)->void:
	q=q.normalized()
	out[k*7+3]=q.x;out[k*7+4]=q.y;out[k*7+5]=q.z;out[k*7+6]=q.w

# Imported actors must get up with their own fitted body dimensions, not stock Homer clips.
# Native muscle-rise uses the incoming pose as a physical target, never animation_pose/handoff.
func _fitted_body_rise(id:int,dt:float,manual:bool=false)->bool:
	var rt=host.runtime;var a:Dictionary=host.agents[id];var active:bool=custom_rise.has(id)
	var requested:bool=manual or (active and bool(custom_rise[id].get("manual",false)))
	var blocked_now:bool=not sandbox._alive(id) or host.drag_id==id or host.recovery.frozen.has(id) or host.recovery.active(id) or host.recovery.shot_locked(id) or host.freefall_actors.has(id) or host._native_owns(id) or host._awareness_busy(id) or restrained.has(id) or host._skate_owns(id) or actions.has(id) or manual_active.has(id) or player_aiming.has(id) or living.motion.owns(id) or living.motion.seated_actors.has(id) or living.vehicles.owns(id) or sandbox.player_tools.owns(id) or (host.player_motion!=null and host.player_motion.physical_actor==id and host.player_motion.pose_applied)
	blocked_now=blocked_now or (host.injuries!=null and (host.injuries.mobility(id)<=0.0 or host.injuries.owns(id))) or rt.is_severed(id,1) or rt.is_severed(id,4) or rt.is_severed(id,12)
	if blocked_now or (not host.auto_recovery and not requested):
		if active:_rise_stop(id,0.65)
		ground_wait.erase(id)
		return false
	var f:PackedFloat32Array=rt.part_frames(id)
	var rest:PackedFloat32Array=a.get("custom_stand_frames",PackedFloat32Array())
	if f.size()!=147 or rest.size()!=147:
		if active:_rise_stop(id)
		return false
	var pelvis:Vector3=_p(f,0);var floor:Vector3=_rise_ground(pelvis)
	var up:Vector3=(_p(f,12)-pelvis).normalized();var velocity:Vector3=rt.velocity(id)
	var supported:bool=host.recovery._grounded_for_getup(id,f) or host.recovery.feet_supported(id,f)
	if not active:
		if time<float(custom_rise_retry.get(id,0.0)) and not manual:return false
		if floor==Vector3.INF or not host.recovery._grounded_for_getup(id,f) or up.y>0.60 or velocity.length()>0.75:
			ground_wait.erase(id);return false
		ground_wait[id]=float(ground_wait.get(id,0.0))+dt
		if float(ground_wait[id])<(1.5 if rt.task_running(id) and not rt.is_balancing(id) else 0.65) and not manual:return true
		if manual or int(a.get("custom_recovery_attempts",0))>0:
			# Existing Homer get-up fallback retargeted to this actor's fitted physical dimensions.
			# This runs only after settling, and the normal clip controller checks clearance each frame.
			if host.recovery.begin(id):
				a["custom_recovery_attempts"]=int(a.get("custom_recovery_attempts",0))+1
				ground_wait.erase(id);custom_rise_retry[id]=time+1.0
				return true
		# Unlike the kinematic clip path, floor-overlapping radius probes are not a blocker:
		# the native solver continues enforcing all physical contact constraints.
		host._clear_native_follow(id);rt.stable_pose(id,PackedFloat32Array(),0.0,0.0,0.0)
		rt.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
		rt.task(id,"stop");rt.network_enable(id,0);rt.network_lock(id,0)
		if rt.recover(id,1.35)<0:
			custom_rise_retry[id]=time+0.75;return false
		var rec=host.recovery
		var yaw:float=rec._body_heading(f)-rec._body_heading(rest)
		var turn:=Quaternion(Vector3(0,0,1),yaw)
		var target:PackedFloat32Array=rec._placed(rest,Vector3.ZERO,turn)
		var from:Vector3=rec._p(target,0)
		var to:Vector3=rec._p(f,0)
		for i in range(21):
			target[i*7]+=to.x-from.x;target[i*7+1]+=to.y-from.y
		target=rec._ground_clip(target,floor.y,id)
		custom_rise[id]={"t":0.0,"stable":0.0,"unsupported":0.0,"start":f.duplicate(),"target":target,"manual":requested,"native_muscle":true}
		a["custom_idle_owned"]=false
		a["custom_recovery_attempts"]=int(a.get("custom_recovery_attempts",0))+1
	var state:Dictionary=custom_rise[id]
	state.t=float(state.t)+dt
	state.unsupported=0.0 if supported else float(state.unsupported)+dt
	if floor==Vector3.INF or velocity.length()>3.5 or float(state.unsupported)>0.7:
		_rise_stop(id,0.65);return false
	var rec=host.recovery
	var blend:float=smoothstep(0.0,2.2,float(state.t))
	var start:PackedFloat32Array=state.start;var target:PackedFloat32Array=state.target
	var pose:=PackedFloat32Array()
	for i in range(21):rec._put(pose,rec._p(start,i).lerp(rec._p(target,i),blend),rec._q(start,i).slerp(rec._q(target,i),blend).normalized())
	if rt.pose_target(id,pose)<0:
		_rise_stop(id,0.75);return false
	var desired_height:float=rec._p(target,0).z-floor.y
	var stable:bool=up.y>0.82 and host.recovery.feet_supported(id,f) and pelvis.y-floor.y>desired_height*0.68 and velocity.length()<0.85
	state.stable=float(state.stable)+dt if stable else 0.0
	if float(state.stable)>0.25:
		_rise_stop(id,0.5);rt.network_lock(id,0)
		if rt.task(id,"restore balance")<0:rt.task(id,"balance")
		a["custom_recovery_completions"]=int(a.get("custom_recovery_completions",0))+1
		return true
	if float(state.t)>6.0:
		_rise_stop(id,0.75);rt.task(id,"balance");return false
	return true

func _custom_body_rise(id:int,dt:float,manual:bool=false)->bool:
	if host.agents.get(id,{}).get("native_fitted",false):return _fitted_body_rise(id,dt,manual)
	var active:bool=custom_rise.has(id)
	var monster:bool=host.monsters.relentless(id)
	if monster and host.auto_recovery and host.runtime.is_fallen(id) and host.runtime.task_running(id) and not host.recovery.shot_locked(id) and not host.freefall_actors.has(id) and host.runtime.velocity(id).length()<0.75:
		host.runtime.task(id,"stop")
	if not host.auto_recovery or not sandbox._alive(id) or host.drag_id==id or host.recovery.frozen.has(id) or host.recovery.active(id) or host.recovery.shot_locked(id) or host.runtime.task_running(id) or host.freefall_actors.has(id) or host._native_owns(id) or host._awareness_busy(id) or restrained.has(id) or (host.fire_system!=null and host.fire_system.active(id)):
		if active:_rise_stop(id)
		return false
	if host.injuries!=null and (host.injuries.mobility(id)<=0.0 or host.injuries.owns(id)):
		if active:_rise_stop(id)
		return false
	if not active and time<float(custom_rise_retry.get(id,0.0)):return false
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return false
	var rt=host.runtime
	if rt.is_severed(id,1) or rt.is_severed(id,4) or rt.is_severed(id,12):
		if active:_rise_stop(id)
		return false
	var r:Array=host.agents[id].rig
	var pelvis:Vector3=_p(f,0);var chest:Vector3=_p(f,10)
	var body_up:Vector3=(_p(f,12)-pelvis).normalized()
	var velocity:Vector3=rt.velocity(id)
	var floor:Vector3=_rise_ground(pelvis)
	if floor==Vector3.INF:
		if active:_rise_stop(id)
		return false
	if not active:
		if not rt.is_fallen(id) or not host.recovery._grounded_for_getup(id,f) or velocity.length()>(0.85 if monster else 0.55):
			ground_wait.erase(id);return false
		ground_wait[id]=float(ground_wait.get(id,0.0))+dt
		if float(ground_wait[id])<(0.28 if monster else 0.65):return true
		if not host.recovery.recovery_clear(id,f):return false
		if actions.has(id):finish(id)
		queued_combat.erase(id);_release_manual(id);_stop_learned(id);emotions.release(id)
		if sandbox.brains.has(id):sandbox.brains[id].erase("relentless_attack")
		rt.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
		var side:Vector3=_p(f,4)-_p(f,1);side.y=0.0
		if side.length_squared()<0.01:side=Vector3.RIGHT
		var forward:Vector3=Vector3.UP.cross(side.normalized()).normalized()
		custom_rise[id]={"t":0.0,"phase":0,"phase_t":0.0,"stable":0.0,"forward":forward}
	var state:Dictionary=custom_rise[id]
	state.t=float(state.t)+dt;state.phase_t=float(state.phase_t)+dt
	if float(state.t)>8.0 or velocity.length()>3.5:
		_rise_stop(id,1.8);return false
	var forward:Vector3=state.forward
	var side:Vector3=forward.cross(Vector3.UP).normalized()
	var supports:Array[int]=[]
	for k in [0,2,3,5,6,7,8,9,10,15,16,19,20]:
		if not rt.is_severed(id,k) and host.recovery._supported_part(id,f,k):supports.append(k)
	var feet:bool=host.recovery.feet_supported(id,f)
	var hand_support:bool=16 in supports or 20 in supports or 15 in supports or 19 in supports
	var phase:int=state.phase
	var rest_side:Vector3=Vector3(r[4].frame.pos[0]-r[1].frame.pos[0],r[4].frame.pos[1]-r[1].frame.pos[1],0).normalized()
	var rest_forward:Vector3=Vector3.UP # replaced with native Z-up cross below
	rest_forward=Vector3(0,0,1).cross(rest_side).normalized()
	var face_native:Vector3=host.recovery._q(f,10)*_rise_rest_q(r,10).inverse()*rest_forward
	var face:Vector3=Vector3(face_native.x,face_native.z,-face_native.y)
	if phase==0 and (face.y<-0.48 or body_up.y>0.45):
		state.phase=1;state.phase_t=0.0;phase=1
	if phase==1 and hand_support and (feet or 2 in supports or 5 in supports) and float(state.phase_t)>0.18:
		state.phase=2;state.phase_t=0.0;phase=2
	if phase==2 and body_up.y>0.65 and feet:
		state.phase=3;state.phase_t=0.0;phase=3
	# Advance a stalled distorted rig only while physically supported.
	if monster and phase<2 and not supports.is_empty() and float(state.phase_t)>1.1:
		phase+=1;state.phase=phase;state.phase_t=0.0
	var leg_length:float=maxf(0.25,(_p(f,1).distance_to(_p(f,2))+_p(f,2).distance_to(_p(f,3))+_p(f,4).distance_to(_p(f,5))+_p(f,5).distance_to(_p(f,6)))*0.5)
	var hip_height:float=pelvis.y-floor.y
	var out:PackedFloat32Array=f.duplicate()
	var weights:=PackedFloat32Array();weights.resize(21)
	# Live IK uses actual limb lengths, including randomized distorted proportions.
	for upper in [14,18,1,4]:
		var tip:int=upper+2
		if rt.is_severed(id,upper) or rt.is_severed(id,upper+1) or rt.is_severed(id,tip):continue
		var sign_value:float=-1.0 if upper in [14,1] else 1.0
		var goal:Vector3
		if upper>=14:
			var arm_length:float=_p(f,upper).distance_to(_p(f,upper+1))+_p(f,upper+1).distance_to(_p(f,tip))
			var plant:Vector3=chest+forward*arm_length*0.22+side*sign_value*arm_length*0.32
			var ground:Vector3=_rise_ground(plant)
			if ground==Vector3.INF:ground=floor
			goal=Vector3(plant.x,ground.y+maxf(0.03,float(r[tip].radius)),plant.z)
			if phase==0:goal=chest+side*sign_value*arm_length*0.36+forward*arm_length*0.30-Vector3.UP*arm_length*0.22
			if phase==3:goal=_p(f,upper)+forward*arm_length*0.18+side*sign_value*arm_length*0.14-Vector3.UP*arm_length*0.83
			_arm_pose(out,f,upper,goal,side*sign_value-forward*0.3)
		else:
			var plant:Vector3=pelvis-forward*leg_length*(0.25 if phase<2 else 0.08)+side*sign_value*leg_length*0.18
			var ground:Vector3=_rise_ground(plant)
			if ground==Vector3.INF:ground=floor
			goal=Vector3(plant.x,ground.y+maxf(0.04,float(r[tip].radius)),plant.z)
			if phase==0:goal=pelvis-forward*leg_length*0.30+side*sign_value*leg_length*0.2
			_arm_pose(out,f,upper,goal,forward+side*sign_value*0.15)
		for k in range(upper,upper+3):weights[k]=0.95
	# Retarget the four spine joints to the monster's own rest frame, with
	# progressively less flexion as the chest comes over its planted feet.
	var bend:float=0.28 if phase<2 else 0.16 if phase==2 else 0.04
	var native_side:Vector3=_native_vec(side)
	for k in [7,8,9,10,11,12]:
		if rt.is_severed(id,k):continue
		var parent:int=int(r[k].parent)
		var relative:Quaternion=_rise_rest_q(r,parent).inverse()*_rise_rest_q(r,k)
		var parent_q:Quaternion=host.recovery._q(out,parent)
		var q:Quaternion=Quaternion(native_side,bend*0.25 if k<=10 else -bend*0.12)*parent_q*relative
		_rise_write_rotation(out,k,q);weights[k]=0.82
	if rt.stable_animator(id,out,weights)<0:
		_rise_stop(id);return false
	var mass:float=0.0
	for k in range(21):
		if not rt.is_severed(id,k):mass+=float(r[k].mass)
	if monster and phase>=1 and not supports.is_empty():
		var support_lift:float=clampf((leg_length*0.82-hip_height)*5.0-velocity.y*2.2,0.0,4.5)*mass*dt
		rt.impulse(id,0,pelvis,Vector3.UP*support_lift)
		var chest_goal:Vector3=(Vector3.UP-body_up).limit_length(0.75)*mass*dt*2.2
		rt.impulse(id,10,chest,chest_goal);rt.impulse(id,0,pelvis,-chest_goal)
	# A bounded equal/opposite shoulder couple rolls a grounded supine body.
	if not supports.is_empty() and phase==0:
		var roll_sign:float=1.0 if face.dot(side)>=0.0 else -1.0
		var impulse:Vector3=Vector3.UP*roll_sign*mass*dt*1.8
		rt.impulse(id,14,_p(f,14),impulse);rt.impulse(id,18,_p(f,18),-impulse)
	# A physical support couple pitches the torso up; opposing impulses
	# go through the body, never a transform or an unsupported airborne lift.
	if not supports.is_empty() and phase>=1:
		var desired:Vector3=(forward*0.75+Vector3.UP*(0.65 if phase==1 else 1.5)).normalized() if phase<3 else Vector3.UP
		var correction:Vector3=(desired-body_up).limit_length(0.8)*mass*dt*2.6
		rt.impulse(id,10,chest,correction);rt.impulse(id,0,pelvis,-correction)
	if phase>=2 and (feet or hand_support):
		var target_height:float=leg_length*(0.72 if phase==2 else 0.92)
		var rise:float=clampf((target_height-hip_height)*7.0-velocity.y*1.8,0.0,5.5)*mass*dt
		var planted:Array[int]=[]
		for k in supports:
			if k in [3,6,16,20,2,5]:planted.append(k)
		if not planted.is_empty() and rise>0.0:
			rt.impulse(id,0,pelvis,Vector3.UP*rise)
			for k in planted:rt.impulse(id,k,_p(f,k),Vector3.DOWN*rise/float(planted.size()))
	var stable:bool=body_up.y>0.83 and feet and hip_height>leg_length*0.65 and velocity.length()<0.85
	state.stable=float(state.stable)+dt if stable else 0.0
	if sandbox.brains.has(id):
		sandbox.brains[id].state=["Rolling to front","Planting hands","Pushing up","Finding balance"][phase]
		sandbox.brains[id].move=Vector2.ZERO;sandbox.brains[id].run=false
	if float(state.stable)>0.20:
		_rise_stop(id,0.5)
		rt.task(id,"balance")
		return true
	return true

func set_network(path:String)->void:
	if path.is_empty() or not FileAccess.file_exists(path):host._set_status("No compatible walk.net at that path");return
	# The native loader requires a real filesystem path, not a packed resource.
	if path.begins_with("res://") or path.begins_with("user://"):
		var f:FileAccess=FileAccess.open("user://walk.net",FileAccess.WRITE) if path!="user://walk.net" else null
		if path!="user://walk.net" and f==null:host._set_status("Unable to copy walk network");return
		if f!=null:f.store_buffer(FileAccess.get_file_as_bytes(path));f.close()
		walk_net=ProjectSettings.globalize_path("user://walk.net")
	else:walk_net=path
	use_learned=true
	host._set_status("Walk network configured; native SDK validates it on next supported walk")

func owns_gaze(id:int)->bool:
	return float(gaze_until.get(id,0.0))>time
func _turn_toward(id:int,at:Vector3)->void:
	# Preserve native steering's body turn target even if an independent gaze starts.
	turning[id]=time+0.45
	gaze_until[id]=time+0.45
	var previous:Vector3=turn_point.get(id,Vector3.INF)
	if time<float(turn_sent.get(id,-1.0)) and previous.distance_squared_to(at)<0.09:return
	turn_sent[id]=time+TURN_REFRESH;turn_point[id]=at
	_look(id,at)
	host.runtime.message(id,"bodyBalance useBodyTurn=true bodyTurnTimeout=0.45 useHeadLook=true headLookPos="+_v(at))
func _face_target(id:int,f:PackedFloat32Array,at:Vector3)->bool:
	if f.size()!=147:return false
	var own:=_p(f,0);var d:=at-own;d.y=0.0
	if d.length()<0.05:return true
	var yaw_target:float=atan2(-d.x,-d.z)
	var angle:float=wrapf(yaw_target-host.recovery._body_heading(f),-PI,PI)
	_turn_toward(id,at)
	var arena:bool=id!=sandbox.hero and Fighters.PROFILES.has(str(sandbox.roles.get(id,"")))
	if (living.has(id) or arena) and host.runtime.is_balancing(id) and host.recovery.feet_supported(id,f) and absf(angle)>.10:
		if arena:
			var state:Dictionary=sandbox.brains.get(id,{})
			var frame:int=Engine.get_physics_frames()
			if int(state.get("arena_turn_frame",-1))==frame:return absf(angle)<0.48
			state["arena_turn_frame"]=frame
		# Bounded yaw couple on the pelvis: no net translation, no kinematic transform.
		var axis:Vector3=(_p(f,4)-_p(f,1)).normalized();axis.y=0.0;axis=axis.normalized()
		var tangent:Vector3=Vector3.UP.cross(axis)
		var motion:PackedFloat32Array=host.runtime.part_motion(id)
		var yaw_velocity:float=motion[5] if motion.size()==126 else 0.0
		var gain:float=1.35 if arena else 0.85
		var strength:float=clampf(angle*gain-yaw_velocity*.20,-1.6 if arena else -1.2,1.6 if arena else 1.2)
		var center:Vector3=_p(f,0)
		host.runtime.impulse(id,0,center+axis*.14,tangent*strength)
		host.runtime.impulse(id,0,center-axis*.14,-tangent*strength)
	return absf(angle)<0.48
func _damage(id:int,amount:float,source:int,point:Vector3,interrupt_combo:bool=true,part:int=-1,blunt_only:bool=false)->void:
	if not host.agents.has(id) or not sandbox._alive(id):return
	if amount>0.0 and host.agents[id].get("animated_npc",false):host.recovery.npc_release(id)
	if source>=0 and amount>0.0:
		MusicManager.combat_event();cortex.social.record_own(source,id,"hit")
	if host.injuries!=null:
		if part>=0:host.injuries.hit(id,part,point,amount*0.45,not blunt_only)
		else:host.injuries.blunt(id,point,amount,not blunt_only)
	var hp:float=maxf(0.0,float(host.agents[id]["health"])-maxf(0.0,amount))
	host.agents[id]["health"]=hp;host.hit_marks[id]={"point":point,"time":host.face_clock}
	if sandbox.brains.has(id):
		var b:Dictionary=sandbox.brains[id];b["anger"]=minf(1.0,float(b.get("anger",0.0))+0.35)
		var routine_fighter:bool=blunt_only and amount<35.0 and Fighters.PROFILES.has(str(sandbox.roles.get(id,"")))
		b["fear"]=minf(1.0,float(b.get("fear",0.0))+(0.0 if routine_fighter else 0.25))
		if source>=0 and amount>0.0 and (not Fighters.PROFILES.has(str(sandbox.roles.get(id,""))) or not Fighters.same_team(host,id,source)):
			b["target"]=source;b["last_attacker"]=source;focus[id]=source
	if sandbox.brains.has(id):sandbox.brains[id]["living_last_severe"]=not blunt_only or hp<=0.0
	next_decision[id]=time
	if interrupt_combo:queued_combat.erase(id)
	if hp>0.0 and blunt_only and amount>0.0:cortex.hit(id,source,amount)
	if hp<=0.0:fatal_hit(id,point,host.runtime.is_severed(id,12),part)
func _events(_dt:float)->void:
	for target in throws.keys():
		if not sandbox._alive(target) or time>float(throws[target]["until"]):throws.erase(target);continue
		var grounded:bool=host.recovery.feet_supported(target)
		if not grounded:throws[target]["air"]=true
		var frame:PackedFloat32Array=host.runtime.part_frames(target)
		if bool(throws[target]["air"]) and frame.size()==147 and (grounded or host.recovery._grounded_for_getup(target,frame)):
			_damage(target,12.0,int(throws[target]["source"]),host.runtime.center(target));throws.erase(target)
	for id in turning.keys():
		if time>float(turning[id]):
			turning.erase(id)
			if not blocked(id) and not actions.has(id):
				host.runtime.message(id,"bodyBalance useBodyTurn=false useHeadLook=false headLookPos=0,0,0 headLookInstanceIndex=-1")
	for id in looking.keys():
		if not owns_gaze(id) and not blocked(id):
			var prop_gaze:bool=host._delirium_awareness_active() and host.awareness_controller.owns_gaze(id)
			if not prop_gaze:
				host.runtime.message(id,"headLook start=false")
				if host.runtime.is_balancing(id):host.runtime.message(id,"bodyBalance useHeadLook=false headLookPos=0,0,0 headLookInstanceIndex=-1")
			looking.erase(id)
	for id in sandbox.roles.keys():
		if not host.agents.has(id):continue
		var hp:float=float(host.agents[id]["health"]);var old:float=float(health_seen.get(id,200.0));health_seen[id]=hp
		if host.runtime.is_dead(id):host.agents[id]["health"]=0.0;hp=0.0;health_seen[id]=0.0
		var mask:int=0
		# Poll detached parts only on the decision cadence, not per render frame.
		if decision_clock>=0.18:
			for i in range(1,21):
				if host.runtime.is_severed(id,i):mask|=1<<i
			var added:int=mask & ~int(cut_seen.get(id,0));cut_seen[id]=mask
			if (mask&(1<<12))!=0 and hp>0.0:
				fatal_hit(id,host.runtime.center(id),true);hp=0.0
			if added!=0:
				voice.speak(id,"pain",4)
				if actions.has(id) and (not host.monsters.relentless(id) or host.runtime.is_severed(id,int(actions[id].get("hand",20)))):finish(id)
				if sandbox.brains.has(id) and not host.monsters.relentless(id):
					sandbox.brains[id]["fear"]=1.0;sandbox.brains[id]["state"]="Injured";sandbox.brains[id]["pain_until"]=time+6.0
				remember(id,"Severe injury",int(sandbox.brains.get(id,{}).get("last_attacker",-1)),"fear",1.0,host.runtime.center(id))
				host._separation_marks(id,added,mask)
				_witness(id,false)
		if hp<old:
			var source:int=int(sandbox.brains.get(id,{}).get("last_attacker",-1))
			living.observe_damage(id,source,host.runtime.center(id),old-hp,bool(sandbox.brains.get(id,{}).get("living_last_severe",false)) or hp<=0.0)
			var magnitude:float=clampf((old-hp)/55.0,0.25,1.0)
			remember(id,"Injury",source,"anger" if sandbox.brains.has(id) and float(_personality(id)["courage"])>0.55 else "fear",magnitude,host.runtime.center(id))
			if hp<=0.0:
				voice.speak(id,"death",5);_witness(id,true)
				if not fatal_motion.has(id) and not host.runtime.is_dead(id):fatal_hit(id,host.hit_marks.get(id,{}).get("point",host.runtime.center(id)),host.runtime.is_severed(id,12))
			else:
				var trained:bool=Fighters.PROFILES.has(str(sandbox.roles.get(id,"")))
				voice.speak(id,"effort" if trained and old-hp<35.0 else "pain",1 if trained and old-hp<35.0 else 3);_witness(id,false)
				if sandbox.brains.has(id) and (not trained or old-hp>=35.0 or bool(sandbox.brains[id].get("living_last_severe",false))):sandbox.brains[id]["pain_until"]=time+2.5
				if not host.hit_marks.has(id) or host.face_clock-float(host.hit_marks[id].get("time",0.0))>0.15:host.hit_marks[id]={"point":host.runtime.center(id),"time":host.face_clock}
		if dying.has(id) and not fatal_motion.has(id) and time>=float(dying[id]):fatal_hit(id,host.hit_marks.get(id,{}).get("point",host.runtime.center(id)),host.runtime.is_severed(id,12))
		if sandbox.brains.has(id) and hp<=0.0:sandbox.brains[id]["state"]="Dead"
func _personality(id:int)->Dictionary:
	var b:Dictionary=sandbox.brains[id]
	if not b.has("temperament"):
		b["temperament"]={"courage":rng.randf(),"empathy":rng.randf(),"expressiveness":rng.randf()}
	return b["temperament"]
func _witness(victim:int,dead:bool)->void:
	if not witness_reactions:return
	var at:Vector3=host.runtime.center(victim)
	var source:int=int(sandbox.brains.get(victim,{}).get("last_attacker",-1))
	if dead:cortex.social.witness(victim,source,at,true)
	var witnesses:Array=[]
	for id in sandbox.brains.keys():
		if host.agents.get(id,{}).get("revamp_dummy",false) and int(host.agents[id].get("team",0))!=0:continue
		if id==victim or id==source or id==sandbox.hero or cortex.social.owns_event(id,victim) or hostile(id,victim) or Fighters.PROFILES.has(str(sandbox.roles.get(id,""))) or not physical(id) or blocked(id):continue
		if actions.has(id) and actions[id]["kind"] in ["Punch","Box guard","Gun aim","Threaten","Arrest","Suplex","Grapple hold","Tackle","Grapple"]:continue
		var b:Dictionary=sandbox.brains[id]
		if b.get("state","") in ["Fight","Pursue","Aim","Threatening"] or int(focus.get(id,-1))==victim:continue
		if time<float(b.get("witness_cooldown",0.0)) and not dead:continue
		var own:Vector3=host.runtime.center(id)
		if own.distance_to(at)>7.0 or not sandbox._visible(own+Vector3.UP*0.4,at+Vector3.UP*0.3):continue
		if actions.has(id):finish(id)
		var temperament:Dictionary=_personality(id)
		var courage:float=float(temperament["courage"]);var empathy:float=float(temperament["empathy"])
		var reaction:String="Concern"
		if courage<0.26:reaction="Retreat"
		elif empathy>0.67 and courage>0.38 and not dead:reaction="Help"
		elif float(temperament["expressiveness"])>0.72:reaction="Hands head"
		elif float(temperament["expressiveness"])>0.48:reaction="Hands mouth" if dead else "Hand mouth"
		elif courage>0.55:reaction="Cross arms"
		b["fear"]=minf(1.0,float(b.get("fear",0.0))+(0.50 if dead else 0.18));b["concern_until"]=time+5.0
		b["witness"]={"victim":victim,"point":at,"reaction":reaction,"until":time+5.0,"acted":false}
		remember(id,"Witnessed loss" if dead else "Witnessed injury",victim,"sad" if empathy>0.55 else "fear",0.9 if dead else 0.45,at)
		if source>=0:remember(id,"Saw aggression",source,"fear",0.65 if dead else 0.35,at)
		b["witness_cooldown"]=time+2.0;b["move"]=Vector2.ZERO;b["state"]="Shock"
		if dead:emotions.on_loss(id,victim,source,at)
		voice.speak(id,"shock",2);witnesses.append(id)
	# Fictional sandbox AI: a bandit may intimidate or engage a nearby witness.
	if dead and bandit_threats and not witnesses.is_empty() and sandbox._alive(source) and sandbox.roles.get(source,"")=="Bandit" and _firearm(source):
		var killer:Dictionary=sandbox.brains[source]
		if time>=float(killer.get("witness_conflict_cooldown",0.0)) and rng.randf()<0.60:
			killer["witness_conflict"]={"target":witnesses[rng.randi_range(0,witnesses.size()-1)],"until":time+5.0,"threat":rng.randf()<0.65}
			killer["witness_conflict_cooldown"]=time+8.0
func _threat_response(id:int,source:int)->void:
	threats.aim(id,source)
func _go(id:int,b:Dictionary,p:Vector3,goal:Vector3,run:bool)->void:
	b["goal"]=goal;b["run"]=run
	var d:Vector3=exploration.direction(id,p,goal)
	var distance:float=Vector2(p.x-goal.x,p.z-goal.z).length()
	var throttle:float=clampf((distance-0.35)/1.1,0.0,1.0)
	b["move"]=Vector2(0,throttle) if distance>0.45 and d.length_squared()>0.1 else Vector2.ZERO
	if d.length_squared()>0.1:
		b["heading"]=atan2(-d.x,-d.z)
		exploration.look_ahead(id,b,p)
func _witness_decide(id:int,b:Dictionary,p:Vector3)->bool:
	var conflict:Dictionary=b.get("witness_conflict",{})
	if not conflict.is_empty():
		var target:int=int(conflict["target"])
		b.erase("witness_conflict")
		if time<float(conflict["until"]) and sandbox._alive(target) and sandbox._visible(p,host.runtime.center(target)) and _firearm(id):
			b["state"]="Threatening" if bool(conflict["threat"]) else "Aim";b["move"]=Vector2.ZERO
			if _gun(id,target,bool(conflict["threat"])):return true
	var w:Dictionary=b.get("witness",{})
	if w.is_empty():return false
	if time>=float(w["until"]) or not host.agents.has(int(w["victim"])):b.erase("witness");return false
	var at:Vector3=w["point"];var victim:int=int(w["victim"]);var kind:String=w["reaction"]
	if kind=="Retreat":b["state"]="Retreat";_go(id,b,p,p+(p-at).normalized()*3.0,true);_look(id,at);return true
	if kind=="Help" and sandbox._alive(victim):
		at=host.runtime.center(victim);b["state"]="Helping";_look(id,at)
		if p.distance_to(at)>1.1:_go(id,b,p,at,false);return true
		b["move"]=Vector2.ZERO
		if not bool(w["acted"]):
			w["acted"]=true;gesture(id,"Gesture",victim);voice.speak(id,"sad",2);remember(id,"Helped",victim,"happy",0.4,at);remember(victim,"Comforted",id,"happy",0.65,at)
		return true
	if kind=="Help":kind="Concern"
	b["state"]="Concerned";b["move"]=Vector2.ZERO
	if not bool(w["acted"]):
		w["acted"]=true;gesture(id,kind)
		if actions.has(id):actions[id]["witness_point"]=at
	_look(id,at);return true
func _native_vec(v:Vector3)->Vector3:return Vector3(v.x,-v.z,v.y)
func _arm_pose(out:PackedFloat32Array,f:PackedFloat32Array,upper:int,goal:Vector3,elbow_bias:Vector3)->void:
	var shoulder:=_p(f,upper);var elbow:=_p(f,upper+1);var hand:=_p(f,upper+2)
	var l1:float=maxf(0.04,shoulder.distance_to(elbow));var l2:float=maxf(0.04,elbow.distance_to(hand))
	var d:Vector3=goal-shoulder;var axis:Vector3=d.normalized()
	if axis.length_squared()<0.001:return
	var length:float=clampf(d.length(),absf(l1-l2)+0.015,l1+l2-0.015)
	var a:float=(l1*l1-l2*l2+length*length)/(2.0*length)
	var side:Vector3=(elbow_bias-axis*elbow_bias.dot(axis)).normalized()
	if side.length_squared()<0.001:side=axis.cross(Vector3.UP if absf(axis.y)<0.95 else Vector3.RIGHT).normalized()
	var e:Vector3=shoulder+axis*a+side*sqrt(maxf(0.0,l1*l1-a*a));var h:Vector3=shoulder+axis*length
	var q1:Quaternion=Quaternion(_native_vec((elbow-shoulder).normalized()),_native_vec((e-shoulder).normalized()))*host.recovery._q(f,upper)
	var q2:Quaternion=Quaternion(_native_vec((hand-elbow).normalized()),_native_vec((h-e).normalized()))*host.recovery._q(f,upper+1)
	for k in [upper,upper+1,upper+2]:
		var q:Quaternion=q1 if k==upper else q2 if k==upper+1 else q2*host.recovery._q(f,upper+1).inverse()*host.recovery._q(f,k)
		q=q.normalized();out[k*7+3]=q.x;out[k*7+4]=q.y;out[k*7+5]=q.z;out[k*7+6]=q.w
func gesture_drive(id:int,out:PackedFloat32Array,upper:float,lower:float=0.0,gaze:float=0.0,left:bool=true,right:bool=true,share_override:float=-1.0)->int:
	if direct_actor(id):return 0
	if out.size()!=147 or not host.agents.has(id):return -1
	var weights:=PackedFloat32Array();weights.resize(21)
	if left and upper>0.0:
		for k in range(13,17):weights[k]=upper if not host.runtime.is_severed(id,k) else 0.0
	if right and upper>0.0:
		for k in range(17,21):weights[k]=upper if not host.runtime.is_severed(id,k) else 0.0
	if lower>0.0:
		for k in range(1,7):weights[k]=lower if not host.runtime.is_severed(id,k) else 0.0
	for k in [11,12]:weights[k]=gaze
	# Developer mode uses actual muscle targets; never overrides native shot reactions.
	# Keep all spine/root joints native, and share balance when flexing the legs.
	return host.runtime.stable_combat(id,out,weights,2,share_override if share_override>=0.0 else (0.65 if lower>0.0 else 0.35))
func _guard_target(f:PackedFloat32Array,forward:Vector3,right:Vector3,sign_value:float)->Vector3:
	var chest:Vector3=_p(f,10);var head:Vector3=_p(f,12)
	var half_width:float=clampf(_p(f,14).distance_to(_p(f,18))*0.12,0.045,0.065)
	return Vector3(chest.x,lerpf(chest.y,head.y,0.60),chest.z)+forward*0.25+right*sign_value*half_width
func _expression_pose(id:int,f:PackedFloat32Array,kind:String,t:float,dir:Vector3)->void:
	var out:PackedFloat32Array=f.duplicate();var head:=_p(f,12);var chest:=_p(f,10);var side:Vector3=(_p(f,18)-_p(f,14)).normalized()
	var l:Vector3=head-side*0.13;var r:Vector3=head+side*0.13
	match kind:
		"Hand mouth","Hands mouth":l=head+dir*0.10-side*0.065-Vector3.UP*0.10;r=head+dir*0.10+side*0.065-Vector3.UP*0.10
		"Cross arms":l=chest+side*0.20+dir*0.12;r=chest-side*0.20+dir*0.17
		"Box guard":l=_guard_target(f,dir,side,-1.0);r=_guard_target(f,dir,side,1.0)
	if kind!="Hand mouth" and not host.runtime.is_severed(id,14):_arm_pose(out,f,14,l,(side*0.70 if kind=="Box guard" else -side)-Vector3.UP)
	if not host.runtime.is_severed(id,18):_arm_pose(out,f,18,r,(-side*0.70 if kind=="Box guard" else side)-Vector3.UP)
	gesture_drive(id,out,(0.94 if kind=="Box guard" else 0.92)*smoothstep(0.0,0.12 if kind=="Box guard" else 0.20,t),0.0,0.0,kind!="Hand mouth",true)
func _pair_action(id:int,target:int,a:Dictionary,f:PackedFloat32Array,tf:PackedFloat32Array,dt:float)->void:
	if host.fighting_disabled:finish(id);return
	if tf.size()!=147 or not sandbox._alive(target) or host.recovery.shot_locked(target) or host.drag_id==target or host._awareness_busy(target) or host.runtime.center(id).distance_to(host.runtime.center(target))>1.8:finish(id);return
	var out:PackedFloat32Array=f.duplicate();var at:=_p(tf,10)
	if a["kind"]=="Arrest":
		var target_pose:PackedFloat32Array=tf.duplicate()
		var back:Vector3=(_p(tf,18)-_p(tf,14)).cross(Vector3.UP).normalized()
		var side:Vector3=(_p(tf,18)-_p(tf,14)).normalized()
		var place:Vector3=_p(tf,0)+back*0.14+Vector3.UP*0.10
		_arm_pose(target_pose,tf,14,place-side*0.08,-side)
		_arm_pose(target_pose,tf,18,place+side*0.08,side)
		gesture_drive(target,target_pose,0.85)
	# Game-only compliant wrist / upper-body contact, no transform pinning.
	var touch:int=0;var monster_hold:bool=bool(a.get("monster_hold",false))
	var chest_wrap:bool=a["kind"]=="Suplex" and str(sandbox.roles.get(id,""))=="Fighter"
	var wrap_side:Vector3=(_p(tf,18)-_p(tf,14)).normalized()
	var wrap_forward:Vector3=(at-_p(f,10));wrap_forward.y=0.0;wrap_forward=wrap_forward.normalized()
	if chest_wrap and host.recovery.feet_supported(id,f):
		_face_target(id,f,at)
		var gap:float=host.runtime.center(id).distance_to(host.runtime.center(target))
		if gap>0.64:locomotion.drive(id,Vector2(0.0,clampf((gap-0.64)*0.85,0.0,0.45)),atan2(-wrap_forward.x,-wrap_forward.z),false,f,false)
	if monster_hold:
		var toward:Vector3=host.runtime.center(target)-host.runtime.center(id);toward.y=0.0
		if toward.length()>0.76 and host.recovery.feet_supported(id,f):
			locomotion.drive(id,Vector2(0.0,clampf((toward.length()-0.76)*0.7,0.0,0.6)),atan2(-toward.x,-toward.z),false,f,false)
	for i in range(2):
		var upper:int=14 if i==0 else 18;var hand:int=upper+2;var other:int=16 if i==0 else 20
		if host.runtime.is_severed(id,hand) or host.runtime.is_severed(target,other):continue
		var goal:=_p(tf,other) if a["kind"]=="Arrest" or monster_hold else at+(_p(tf,other)-at)*0.36
		if chest_wrap:
			if host.runtime.is_severed(id,upper) or host.runtime.is_severed(id,hand-1):continue
			goal=at+wrap_side*(0.19 if i==1 else -0.19)+wrap_forward*0.09-Vector3.UP*0.06
		_arm_pose(out,f,upper,goal,Vector3.DOWN)
		var pos:=_p(f,hand);var gap:Vector3=goal-pos
		if (monster_hold or chest_wrap) and gap.length()<0.65 and gap.length()>0.025:
			var reach:Vector3=(gap*28.0).limit_length(12.0)*dt
			host.runtime.impulse(id,hand,pos,reach);host.runtime.impulse(id,upper,_p(f,upper),-reach)
		if gap.length()<0.20:
			touch+=1
			var j:Vector3=(gap*65.0).limit_length(18.0)*dt
			host.runtime.impulse(id,hand,pos,j);host.runtime.impulse(target,10 if chest_wrap else other,goal,-j)
	gesture_drive(id,out,0.92)
	if (monster_hold or chest_wrap) and touch<2:a["contact"]=0.0
	if touch==2:
		a["contact"]=float(a["contact"])+dt
		if a["kind"]=="Arrest" and sandbox.brains.has(target):sandbox.brains[target]["arrested_until"]=time+2.0
		elif monster_hold and not bool(a["started"]) and float(a["contact"])>0.35:
			a["started"]=true
			if host.damage_mode and host.injuries!=null:
				var part:int=16 if rng.randf()<0.5 else 20
				if not host.runtime.is_severed(target,part):host.injuries.hit(target,part,_p(tf,part),host.injuries.CAPACITY[part],true)
			finish(id)
		elif a["kind"]=="Grapple hold" and not bool(a.get("standoff",false)) and not bool(a["started"]) and float(a["contact"])>0.35:a["started"]=true;_damage(target,9.0,id,at)
		elif a["kind"]=="Suplex" and not bool(a["started"]) and float(a["contact"])>0.25:
			a["started"]=true
			var away:Vector3=(host.runtime.center(target)-host.runtime.center(id));away.y=0.0;away=away.normalized()
			if chest_wrap and (not host.recovery.feet_supported(id,f) or host.runtime.is_fallen(id)):
				finish(id);return
			if host.runtime.task(id,"jump roll")<0:
				finish(id);return
			host.runtime.task(target,"catch")
			host.runtime.impulse(target,0,_p(tf,0),Vector3.UP*95.0+away*38.0)
			throws[target]={"source":id,"until":time+2.0,"air":false}
			# Native jump/roll owns the motion until landing; existing get-up
			# logic restores balance. Release our voluntary targets and grip.
			finish(id)

func stop_fighting()->void:
	queued_combat.clear();focus.clear();reaction_gun_intent.clear();manual_guard=false
	for id in actions.keys():
		if str(actions[id].get("kind","")) in ["Punch","Team swing","Gun aim","Threaten","Box guard","Grapple hold","Suplex","Tackle","Grapple","Arrest","Kick"]:finish(id)
	for id in sandbox.brains:
		var b:Dictionary=sandbox.brains[id];b["target"]=-1;b["last_attacker"]=-1
		if b.has("fighter_reach_attack") or b.has("relentless_attack"):
			b.erase("fighter_reach_attack");b.erase("relentless_attack")
			if host.agents.has(id):host.runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
		if str(b.get("state","")) in ["Fight","Pursue","Aim"]:b["state"]="Idle";b["move"]=Vector2.ZERO

# Sheriff retains native pistol gameplay data, but uses its own visual model,
# quick draw and a persistent six-shot game magazine across actions.
func _sheriff_reload(id:int,f:PackedFloat32Array,at:Vector3)->bool:
	var b:Dictionary=sandbox.brains.get(id,{})
	if int(b.get("sheriff_rounds",6))>0:return false
	if not b.has("sheriff_reload_until"):
		b["sheriff_reload_until"]=time+1.15
		b["state"]="Reloading"
	if time>=float(b.sheriff_reload_until):
		b["sheriff_rounds"]=6;b.erase("sheriff_reload_until");b["state"]="Fight";return false
	host.runtime.walk(id,0.0,0.0,host.recovery._body_heading(f))
	var dir:Vector3=(at-_p(f,10)).normalized()
	var side:Vector3=dir.cross(Vector3.UP).normalized()
	var out:PackedFloat32Array=f.duplicate()
	var goal:Vector3=_p(f,10)+dir*0.26+side*0.14-Vector3.UP*0.17
	_arm_pose(out,f,18,goal,side-Vector3.UP)
	if not host.runtime.is_severed(id,16):
		_arm_pose(out,f,14,_p(out,20)+dir*0.09,-side-Vector3.UP)
	gesture_drive(id,out,0.85,0.0,0.0,not host.runtime.is_severed(id,16),true)
	return true

# Dedicated procedural suspension pose; no shared gesture state.
func rope_suspension_pose(id:int,t:float)->void:
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return
	var out:PackedFloat32Array=f.duplicate()
	var side:Vector3=(_p(f,18)-_p(f,14)).normalized()
	var up:Vector3=(_p(f,12)-_p(f,10)).normalized()
	var forward:Vector3=up.cross(side).normalized()
	var neck:Vector3=_p(f,11)
	_arm_pose(out,f,14,neck-side*0.075+forward*0.08,-up-side*0.15)
	_arm_pose(out,f,18,neck+side*0.075+forward*0.08,-up+side*0.15)
	gesture_drive(id,out,0.92*smoothstep(0.0,0.2,t),0.0,0.0,true,true,0.0)
	if t<=0.05:host.runtime.message(id,"pedalLegs start=true pedalLeftLeg=true pedalRightLeg=true radius=0.30 angularSpeed=8.0 legStiffness=10.0 adaptivePedal4Dragging=true")
