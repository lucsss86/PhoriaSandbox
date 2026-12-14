extends RefCounted
## Visual awareness and confirmed native contact events. No new native API or extra forces.
var cortex
var brain
var host
var sandbox
var handled:Dictionary={}
var pending:Array=[]
var last_contacts:Dictionary={}
var sample_poses:Dictionary={}
var sample_geometry:Dictionary={}
var sampling:bool=false
func _start_sample()->void:
	sampling=true;sample_poses.clear();sample_geometry.clear()
func _end_sample()->void:
	sampling=false;sample_poses.clear();sample_geometry.clear()
func _pose(id:int)->PackedFloat32Array:
	if not sampling:return host.runtime.part_frames(id)
	if not sample_poses.has(id):sample_poses[id]=host.runtime.part_frames(id)
	return sample_poses[id]
func _geometry(prop:RigidBody3D)->Array:
	var key:int=prop.get_instance_id()
	if sampling and sample_geometry.has(key):return sample_geometry[key]
	var out:Array=[]
	for section in host._prop_collision_parts(prop):
		var t:Transform3D=section[0];out.append([t,section[1],t.affine_inverse()])
	if sampling:sample_geometry[key]=out
	return out
const CONTACT_PARTS=[0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20]
func _init(owner)->void:
	cortex=owner;brain=owner.brain;host=owner.host;sandbox=owner.sandbox
func clear()->void:
	handled.clear();pending.clear();last_contacts.clear();_end_sample()
func forget(id:int)->void:
	for key in handled.keys():
		var r:Dictionary=handled[key]
		if int(r.source)==id:handled.erase(key)
		else:r.witnesses.erase(id)
	last_contacts.erase(id)
func eye(id:int)->Vector3:
	var f:PackedFloat32Array=_pose(id)
	return brain._p(f,12) if f.size()==147 else host.runtime.center(id)+Vector3.UP*.45
func sees(id:int,point:Vector3,prop:RigidBody3D=null)->bool:
	var f:PackedFloat32Array=_pose(id)
	if f.size()!=147:return false
	var origin:Vector3=brain._p(f,12);var delta:Vector3=point-origin
	if delta.length_squared()>144.0:return false
	if delta.length_squared()<.0001:return true
	var side:Vector3=brain._p(f,18)-brain._p(f,14);side.y=0.0
	var forward:Vector3=Vector3.UP.cross(side).normalized()
	# Wide peripheral field; close physical hazards can be noticed from any direction.
	if delta.length_squared()>1.5625 and forward.length_squared()>.1 and forward.dot(delta.normalized())<-.30:return false
	var q:=PhysicsRayQueryParameters3D.create(origin,point,1)
	if is_instance_valid(prop):q.exclude=[prop.get_rid()]
	return host.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _identity(id:int)->int:return int(brain.identities.get(id,-1))
func _source_name(id:int)->String:
	return "you" if id==sandbox.hero else str(cortex.mind(id).name) if cortex.eligible(id) else "the other person"
func mark(prop:RigidBody3D,source:int,kind:String)->void:
	if not sandbox.ai_enabled or not is_instance_valid(prop) or not sandbox._alive(source):return
	var key:int=prop.get_instance_id();var old:Dictionary=handled.get(key,{})
	var same:bool=int(old.get("source",-1))==source and int(old.get("identity",-2))==_identity(source) and str(old.get("kind",""))==kind and cortex.clock<float(old.get("until",0))
	var witnesses:Dictionary=old.get("witnesses",{}) if same else {}
	var record:Dictionary={"node":weakref(prop),"source":source,"identity":_identity(source),"kind":kind,"until":cortex.clock+5.0,"witnesses":witnesses,"sample":float(old.get("sample",-100)) if same else -100.0}
	if cortex.clock>=float(record.sample)+.25:
		record.sample=cortex.clock
		var actor:Vector3=eye(source)
		for id in sandbox.brains:
			if id==source or not cortex.eligible(id):continue
			if sees(id,actor) and sees(id,prop.global_position,prop):witnesses[id]=_identity(id)
	handled[key]=record
func known_source(id:int,prop:RigidBody3D)->int:
	var r:Dictionary=handled.get(prop.get_instance_id(),{})
	var source:int=int(r.get("source",-1))
	if cortex.clock>=float(r.get("until",0)) or not sandbox._alive(source) or _identity(source)!=int(r.get("identity",-2)):return -1
	if int(r.get("witnesses",{}).get(id,-2))!=_identity(id):return -1
	return source
func _gun(id:int)->RigidBody3D:
	if not sandbox._alive(id):return null
	if id==sandbox.hero:
		if sandbox.equipped!="Gun":return null
	elif not brain._firearm(id):return null
	var gun:Variant=host.agents[id].get("held_weapon_visual")
	return gun as RigidBody3D if is_instance_valid(gun) else null
func _aim_victim(source:int,gun:RigidBody3D)->int:
	if source==sandbox.hero:
		if not brain.player_aiming.has(source):return -1
	elif str(brain.actions.get(source,{}).get("kind","")) not in ["Gun aim","Threaten"]:return -1
	# Use the physical held weapon's current barrel direction, not omniscient AI intent.
	var origin:Vector3=gun.global_position;var ray:Vector3=-gun.global_basis.z.normalized()
	var q:=PhysicsRayQueryParameters3D.create(origin,origin+ray*14.0,1);q.exclude=[gun.get_rid()]
	var wall:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(q)
	var best:float=14.0 if wall.is_empty() else origin.distance_to(wall.position);var victim:int=-1
	for id in sandbox.roles:
		if id==source or not sandbox._alive(id):continue
		if host.runtime.center(id).distance_squared_to(origin)>225.0:continue
		var hit:PackedFloat32Array=host.runtime.ray_pick(id,origin,origin+ray*best)
		if hit.size()!=4:continue
		var gap:float=origin.distance_to(Vector3(hit[1],hit[2],hit[3]))
		if gap<best:best=gap;victim=id
	return victim
func weapon_notice(id:int,source:int,victim:int)->void:
	if id==source or not cortex.eligible(id):return
	var m:Dictionary=cortex.mind(id);var role:String=cortex.social.role(id)
	var stage:String="aimed_at_me" if victim==id else "aimed_at_other" if victim>=0 else "held"
	var key:String="%s:%s:%s"%[_identity(source),stage,_identity(victim)]
	var old:Dictionary=m.get("weapon_notice",{})
	if old.get("key","")==key and cortex.clock<float(old.get("until",0)):
		old.until=cortex.clock+3.0;old.seen=cortex.clock;m.fear=maxf(float(m.fear),float(old.get("pressure",.18)));return
	# Suppress aim/hold flicker from momentary physical barrel movement.
	if stage=="held" and old.get("stage","")!="held" and int(old.get("source",-1))==source and cortex.clock-float(old.get("seen",-100))<.55:return
	var courage:float=float(m.courage);var known_police:bool=brain.living.is_officer(source) and not brain.hostile(id,source)
	var pressure:float=.16+(1.0-courage)*.23 if stage=="held" else .40+(1.0-courage)*.35 if stage=="aimed_at_other" else .68+(1.0-courage)*.28
	if stage=="held" and known_police:pressure*=.40
	m.fear=maxf(float(m.fear),pressure);m.topic="danger"
	m["weapon_notice"]={"key":key,"source":source,"identity":_identity(source),"victim":victim,"stage":stage,"until":cortex.clock+3.0,"seen":cortex.clock,"pressure":pressure}
	cortex._remember(m,"I saw "+_source_name(source)+(" holding a gun" if stage=="held" else " pointing a gun at me" if victim==id else " pointing a gun at someone"))
	if stage=="held" and known_police and (role=="officer" or courage>.45):return
	var lines:Array
	# A participant recognizes an ongoing encounter, not an inexplicable event.
	if cortex.social.active_participant(id,source) and stage!="held":
		if stage=="aimed_at_me":
			cortex.speak(id,"threat","I know. I'm still here.",true)
			brain.threats.aim(id,source)
		return
	if victim>=0 and cortex.social.active_participant(id,victim) and stage=="aimed_at_other":return
	if stage=="held":
		lines=["Hey... is that a gun?","Uh, why are you carrying that?","Okay... I'll give you some space.","Easy, man. I don't want trouble."] if role!="officer" else ["Keep that weapon lowered.","Sir, be careful with that firearm."]
	elif stage=="aimed_at_other":
		lines=["WATCH OUT! He's pointing a gun at you!","Whoa! Don't point that at them!","Oh God... somebody do something!","Hey! Put that thing down!"] if role!="officer" else ["Weapon pointed at a person! Put it down!","Everyone, stay back! Lower your weapon!"]
	else:lines=["Whoa, dude... let's not do this.","P-please, don't point that at me!","Hey! Lower that thing, alright?","I don't want any trouble!"] if role!="officer" else ["Lower your weapon. Now.","Don't point that at me."]
	cortex.social.forget(id)
	cortex.speak(id,"threat",str(lines[brain.rng.randi_range(0,lines.size()-1)]),stage!="held")
	if not brain.blocked(id) and not brain.actions.has(id):brain._look(id,eye(source))
	if stage=="aimed_at_me":brain.threats.aim(id,source)
	if stage=="aimed_at_other" and not brain.blocked(id) and not brain.actions.has(id):brain.gesture(id,"Startled" if courage<.45 else "Worried",source)
func _velocity(prop:RigidBody3D)->Vector3:
	return prop.get_meta("map_velocity",Vector3.ZERO) if prop.freeze else prop.linear_velocity
func _nearest(prop:RigidBody3D,at:Vector3)->Vector3:
	var best:float=INF;var point:Vector3=prop.global_position
	for section in _geometry(prop):
		var t:Transform3D=section[0];var half:Vector3=section[1];var local:Vector3=section[2]*at
		var p:Vector3=t*local.clamp(-half,half);var d:float=p.distance_squared_to(at)
		if d<best:best=d;point=p
	return point
func object_notice(id:int,prop:RigidBody3D,point:Vector3,urgent:bool)->void:
	var m:Dictionary=cortex.mind(id);var key:int=prop.get_instance_id();var old:Dictionary=m.get("object_notice",{})
	if int(old.get("key",-1))==key and bool(old.get("urgent",false))==urgent and cortex.clock<float(old.get("until",0)):
		old.point=point;return
	m["object_notice"]={"key":key,"urgent":urgent,"point":point,"until":cortex.clock+2.5}
	if urgent:
		m.fear=maxf(float(m.fear),.35+(1-float(m.courage))*.35);cortex.social.forget(id)
		cortex._remember(m,"A moving object came close to me")
		cortex.speak(id,"sound","Whoa! Watch that thing!" if float(m.courage)>.5 else "AH! Get that away from me!")
	if not brain.blocked(id) and not brain.actions.has(id):brain._look(id,point)
func scan()->void:
	if not sandbox.ai_enabled:return
	_start_sample()
	for key in handled.keys():
		var r:Dictionary=handled[key]
		if cortex.clock>=float(r.until) or not is_instance_valid(r.node.get_ref()):handled.erase(key)
	var armed:Array=[]
	for source in sandbox.roles:
		var gun:RigidBody3D=_gun(source)
		if is_instance_valid(gun):armed.append([source,gun,_aim_victim(source,gun)])
	for id in sandbox.brains:
		if not cortex.eligible(id):continue
		var p:Vector3=host.runtime.center(id);var chosen:Array=[];var score:float=-INF
		for info in armed:
			var source:int=info[0];var gun:RigidBody3D=info[1];var victim:int=info[2]
			if source==id or p.distance_squared_to(gun.global_position)>100.0 or not sees(id,gun.global_position,gun):continue
			if victim>=0 and victim!=id and not sees(id,eye(victim)):victim=-1
			var s:float=(3.0 if victim==id else 2.0 if victim>=0 else 1.0)-p.distance_to(gun.global_position)*.04
			if s>score:score=s;chosen=[source,victim]
		if not chosen.is_empty():weapon_notice(id,chosen[0],chosen[1])
		var best:float=INF;var picked:RigidBody3D=null;var at:=Vector3.ZERO;var urgent:bool=false
		var actor_velocity:Vector3=host.runtime.velocity(id)
		for prop in host.props:
			if not is_instance_valid(prop) or not prop.has_meta("half") or prop.has_meta("held_grip"):continue
			var half:Vector3=prop.get_meta("half");var bound:float=half.length()+2.8
			if p.distance_squared_to(prop.global_position)>bound*bound:continue
			var v:Vector3=_velocity(prop)-actor_velocity;var near:Vector3=_nearest(prop,p);var gap:float=p.distance_to(near)
			var closing:bool=v.length_squared()>.5 and (p-near).dot(v)>0.0
			var risk:bool=closing and gap<1.6+minf(v.length()*.22,1.4)
			if gap>.8 and not risk:continue
			if not sees(id,near,prop):continue
			var s:float=gap-(2.0 if risk else 0.0)
			if s<best:best=s;picked=prop;at=near;urgent=risk
		if is_instance_valid(picked):object_notice(id,picked,at,urgent)
	_end_sample()
func decide(id:int,b:Dictionary,p:Vector3)->bool:
	var m:Dictionary=cortex.mind(id);var w:Dictionary=m.get("weapon_notice",{});var o:Dictionary=m.get("object_notice",{})
	if b.has("protect") or b.has("aid") or b.has("grief") or b.has("danger_response") or brain.blocked(id) or brain.actions.has(id):return false
	if bool(o.get("urgent",false)) and cortex.clock<float(o.get("until",0)) and host.runtime.is_balancing(id):
		var away:Vector3=p-Vector3(o.point);away.y=0.0
		if away.length_squared()>.015 and away.length()<2.5:
			b.state="Avoiding moving object";brain._go(id,b,p,p+away.normalized()*1.8,true);return true
	if cortex.clock>=float(w.get("until",0)) or str(w.get("stage",""))=="aimed_at_me":return false
	var source:int=int(w.get("source",-1))
	if not sandbox._alive(source) or _identity(source)!=int(w.get("identity",-2)) or cortex.social.role(id)!="civilian" or float(m.courage)>.65:return false
	var pos:Vector3=host.runtime.center(source);var away:Vector3=p-pos;away.y=0.0
	if away.length_squared()>.02 and away.length()<4.0:
		b.state="Keeping away from weapon";brain._go(id,b,p,p+away.normalized()*3.0,str(w.stage)=="aimed_at_other");return true
	return false
func before_step()->void:
	pending.clear()
	if not sandbox.ai_enabled:return
	var moving:Array=[]
	for prop in host.props:
		if not is_instance_valid(prop) or not prop.has_meta("half") or prop.has_meta("held_grip"):continue
		var velocity:Vector3=_velocity(prop)
		if velocity.length_squared()<=.64:continue
		var reach:float=Vector3(prop.get_meta("half")).length()+1.6
		# All actors read the same pre-step snapshot: reuse the broad-phase inputs.
		moving.append({"prop":prop,"position":prop.global_position,"reach_squared":reach*reach,"velocity":velocity})
	if moving.is_empty():return
	_start_sample()
	for id in sandbox.brains:
		if not cortex.eligible(id):continue
		var p:Vector3=host.runtime.center(id);var nearby:Array=[]
		for entry in moving:
			if p.distance_squared_to(entry.position)<float(entry.reach_squared):nearby.append(entry)
		if nearby.is_empty():continue
		var f:PackedFloat32Array=_pose(id);var motion:PackedFloat32Array=host.runtime.part_motion(id)
		if f.size()!=147 or motion.size()!=126:continue
		var best:Dictionary={};var best_score:float=0.0
		var severed:=PackedInt32Array();severed.resize(21);severed.fill(-1)
		var recent:Dictionary=last_contacts.get(id,{})
		for entry in nearby:
			var prop:RigidBody3D=entry.prop
			var key:int=prop.get_instance_id()
			if cortex.clock<float(recent.get(key,0)):continue
			var pv:Vector3=entry.velocity
			for part in CONTACT_PARTS:
				if severed[part]<0:severed[part]=int(host.runtime.is_severed(id,part))
				if severed[part]!=0:continue
				var at:Vector3=brain._p(f,part);var point:Vector3=_nearest(prop,at);var delta:Vector3=at-point;var gap:float=delta.length()
				var radius:float=clampf(float(host.agents[id].rig[part].get("radius",.08)),.035,.25)
				if gap>radius+.16:continue
				var v:=Vector3(motion[part*6],motion[part*6+2],-motion[part*6+1]);var normal:Vector3=delta.normalized() if gap>.005 else (at-prop.global_position).normalized()
				var closing:float=(pv-v).dot(normal)
				if closing<.8:continue
				var score:float=closing/(.15+gap)
				if score>best_score:best_score=score;best={"id":id,"part":part,"prop":prop,"velocity":v,"normal":normal,"closing":closing,"point":point}
		if not best.is_empty():pending.append(best)
	_end_sample()
func after_step()->void:
	for r in pending:
		var id:int=r.id;var part:int=r.part;var prop:RigidBody3D=r.prop
		if not cortex.eligible(id) or not is_instance_valid(prop) or not host.runtime.contact(id,part):continue
		var motion:PackedFloat32Array=host.runtime.part_motion(id)
		if motion.size()!=126:continue
		var v:=Vector3(motion[part*6],motion[part*6+2],-motion[part*6+1]);var change:float=(v-Vector3(r.velocity)).dot(Vector3(r.normal))
		if change<.35:continue
		impact(id,prop,float(r.closing),r.point)
	pending.clear()
func impact(id:int,prop:RigidBody3D,speed:float,point:Vector3)->void:
	if not cortex.eligible(id) or not is_instance_valid(prop):return
	var key:int=prop.get_instance_id();var recent:Dictionary=last_contacts.get(id,{})
	if cortex.clock<float(recent.get(key,0)):return
	for k in recent.keys():
		if cortex.clock>=float(recent[k]):recent.erase(k)
	recent[key]=cortex.clock+1.8;last_contacts[id]=recent
	var m:Dictionary=cortex.mind(id);var source:int=known_source(id,prop)
	if source==id:source=-1
	m["object_impact"]={"source":source,"identity":_identity(source),"point":point,"speed":speed,"at":cortex.clock};m.topic="hurt"
	cortex._remember(m,"I was hit by an object"+(" moved by "+_source_name(source) if source>=0 else "; I didn't see who moved it"))
	cortex.social.forget(id)
	if source>=0:
		cortex.hit(id,source,clampf(speed*.8,1.0,9.0))
		cortex.speak(id,"hurt","OW! "+("You moved that thing! It hit me!" if source==sandbox.hero else "Hey! "+_source_name(source)+", watch what you're doing!"),true)
	else:
		m.fear=minf(1.0,float(m.fear)+.20);cortex.speak(id,"hurt","OW! What the hell hit me?!",true)
	if not brain.blocked(id) and not brain.actions.has(id):brain._look(id,point)
