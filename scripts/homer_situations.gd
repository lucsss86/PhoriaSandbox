extends RefCounted
## Bounded, per-Homer experience learning; role familiarity persists between sessions.
## This module requests existing behavior actions, never takes native solver ownership.
var brain
var host
var sandbox
var experience:Dictionary={}
var shared:Dictionary={}
var next_save:float=0.0
const PATH="user://homer_experience_v1.cfg"
func _init(owner)->void:
	brain=owner;host=owner.host;sandbox=owner.sandbox
	var config:=ConfigFile.new()
	if config.load(PATH)==OK:
		var saved:Variant=config.get_value("learning","roles",{})
		if saved is Dictionary:shared=saved
func save()->void:
	var config:=ConfigFile.new();config.set_value("learning","roles",shared);config.save(PATH)
func clear()->void:
	save();experience.clear();next_save=0.0
func forget(id:int)->void:experience.erase(id)
func _data(id:int)->Dictionary:
	if not experience.has(id):experience[id]={"known":{},"next":0.0,"social_at":0.0,"last_health":200.0,"last_kind":"","last_at":-100.0,"partner":-1,"repeat":0}
	return experience[id]
func _classify(kind:String)->String:
	if kind in ["Turret","Walking turret","Proximity trap","Pressure trap"] or kind.to_lower().contains("trap") or kind.to_lower().contains("turret"):return "Defense"
	if kind in ["Ride seat","Seat steering","Steering wheel","Wheel assembly","Wheel motor","Suspension"]:return "Vehicle"
	if kind in ["Robot joint","Robot controller","Linear servo","Exoskeleton"]:return "Robot"
	if kind in ["Jet","Turbine","Jet engine","Thruster","Piston","Gear pair","Angle servo","Trajectory"]:return "Motion"
	return "Other"
func _learn(id:int,category:String,unpleasant:bool)->Dictionary:
	var d:Dictionary=_data(id);var role:String=sandbox.roles.get(id,"Homer AI")
	var by_role:Dictionary=shared.get(role,{})
	var prior:Dictionary=by_role.get(category,{})
	var k:Dictionary=d.known.get(category,{"visits":0,"risk":clampf(float(prior.get("risk",0.15)),0.0,1.0)})
	k.visits=mini(int(k.visits)+1,1000);k.risk=lerpf(float(k.risk),1.0 if unpleasant else 0.0,0.24 if unpleasant else 0.065)
	d.known[category]=k
	by_role[category]={"risk":lerpf(float(prior.get("risk",0.15)),float(k.risk),0.16),"visits":mini(int(prior.get("visits",0))+1,100000)};shared[role]=by_role
	return k
func observe(id:int,b:Dictionary,p:Vector3)->bool:
	var d:Dictionary=_data(id)
	if brain.time<float(d.next):
		return brain.time<float(d.get("hold_until",0.0)) and str(b.get("state","")).begins_with("Avoiding moving")
	d.next=brain.time+0.65+float(posmod(id,5))*0.09
	if brain.time>next_save:next_save=brain.time+25.0;save()
	var hp:float=float(host.agents[id].get("health",200.0));var hurt:bool=hp<float(d.last_health)-0.5;d.last_health=hp
	if hurt and brain.time-float(d.last_at)<3.0 and not str(d.last_kind).is_empty():
		_learn(id,str(d.last_kind),true)
		brain.remember(id,"Unpleasant machine encounter",-1,"fear",0.55,p)
	if host.mechanisms==null:return false
	var nearest:Dictionary={};var gap:float=6.0
	for mid in host.mechanisms.modules:
		var m:Dictionary=host.mechanisms.modules[mid];var body:Variant=m.get("body")
		if not is_instance_valid(body) or not body is RigidBody3D:continue
		var category:String=_classify(str(m.get("kind","")))
		if category=="Other":continue
		var at:Vector3=body.global_position;var distance:float=p.distance_to(at)
		if distance>=gap:continue
		var origin:Vector3=p+Vector3.UP*0.45
		var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,at))
		if not hit.is_empty() and hit.get("collider")!=body:continue
		gap=distance;nearest={"category":category,"point":at,"moving":body.linear_velocity.length()+body.angular_velocity.length()*0.25>0.65,"active":absf(float(m.get("out",0.0)))>0.1}
	if nearest.is_empty():
		# Recognize a visible player doing something unusual without reading controls or inputs.
		if host.player_motion!=null and sandbox._alive(sandbox.hero) and sandbox.hero!=id:
			var hero_point:Vector3=sandbox.sense_center(sandbox.hero)
			var activity:String=""
			if is_instance_valid(host.mechanisms.advanced.seat_body()):activity="Riding"
			if not activity.is_empty() and p.distance_to(hero_point)<9.0 and sandbox._visible(p+Vector3.UP*0.4,hero_point) and brain.time>=float(d.social_at):
				var record:Dictionary=_learn(id,activity,false)
				if int(record.visits)<=3:
					d.social_at=brain.time+8.0;b["state"]="Watching "+activity.to_lower();b["move"]=Vector2.ZERO;b["run"]=false
					brain._look(id,hero_point);brain.gesture(id,"Wave")
					if brain.actions.has(id):brain.actions[id]["witness_point"]=hero_point
					brain.remember(id,"Observed "+activity.to_lower(),sandbox.hero,"happy",0.35,hero_point);return true
		return _social(id,b,p,d)
	var category:String=nearest.category;var at:Vector3=nearest.point;var moving:bool=nearest.moving or nearest.active
	var known:Dictionary=d.known.get(category,{"visits":0,"risk":0.15})
	var novel:bool=int(known.visits)<3
	if category!=d.last_kind or brain.time-float(d.last_at)>6.0:
		known=_learn(id,category,false);d.last_kind=category;d.last_at=brain.time
		if novel:
			brain.remember(id,"Discovered "+category.to_lower()+" mechanism",-1,"happy" if not moving else "fear",0.25,at)
			b["joy"]=maxf(float(b.get("joy",0.0)),0.25 if not moving else 0.0)
	var caution:float=clampf(float(known.risk)+(0.55 if category=="Defense" and moving else 0.0)+(0.30 if moving else 0.0),0.0,1.0)
	var temperament:Dictionary=brain._personality(id)
	if caution>0.48 and gap<3.8:
		b["fear"]=maxf(float(b.get("fear",0.0)),caution*0.72);b["state"]="Avoiding moving "+category.to_lower();d["hold_until"]=brain.time+0.75
		brain._look(id,at)
		var away:Vector3=p-at;away.y=0.0
		if away.length_squared()>0.01:brain._go(id,b,p,p+away.normalized()*3.2,caution>0.75)
		return true
	if novel and gap<5.0 and brain.time>=float(d.social_at) and float(temperament.expressiveness)>0.28:
		d.social_at=brain.time+7.0;brain._look(id,at);b["state"]="Curious about "+category.to_lower()
		if gap>2.3 and not moving:brain._go(id,b,p,p.lerp(at,0.45),false)
		else:
			b["move"]=Vector2.ZERO;b["run"]=false;brain.gesture(id,"Disbelief" if moving else "Gesture")
			if brain.actions.has(id):brain.actions[id]["witness_point"]=at
		return true
	return _social(id,b,p,d)
func _social(id:int,b:Dictionary,p:Vector3,d:Dictionary)->bool:
	if not brain.social or brain.time<float(d.social_at):return false
	var partner:int=-1;var closest:float=2.0
	for other in sandbox.brains:
		if other==id or not sandbox._alive(other) or brain.hostile(id,other):continue
		var point:Vector3=sandbox.sense_center(other);var gap:float=p.distance_to(point)
		if gap<closest and sandbox._visible(p+Vector3.UP*0.35,point+Vector3.UP*0.35):partner=other;closest=gap
	if partner<0:return false
	var other:Dictionary=sandbox.brains[partner]
	var response:String="Nod"
	if float(other.get("fear",0.0))>0.48 or float(other.get("sadness",0.0))>0.5:response="Reassure"
	elif float(other.get("joy",0.0))>0.4:response="Celebrate"
	elif brain.actions.has(partner) and str(brain.actions[partner].kind) in ["Wave","Native wave","Gesture","Nod"]:response="Wave"
	elif int(d.partner)!=partner:response="Wave"
	else:response=["Gesture","Nod","Shrug","Cross arms"][posmod(int(d.repeat),4)]
	d.repeat=int(d.repeat)+1;d.partner=partner;d.social_at=brain.time+brain.rng.randf_range(6.0,12.0)
	b["state"]="Social: "+response;b["move"]=Vector2.ZERO;b["run"]=false
	brain.gesture(id,response,partner)
	if not brain.actions.has(id):return false
	brain.remember(id,"Social response: "+response,partner,"happy",0.32,sandbox.sense_center(partner))
	var key:String=brain._pair(id,partner);brain.relationships[key]=clampf(float(brain.relationships.get(key,0.0))+0.035,-1.0,1.0)
	return true
func summary(id:int)->String:
	var d:Dictionary=experience.get(id,{});var lines:=PackedStringArray()
	for category in d.get("known",{}):
		var k:Dictionary=d.known[category];lines.append("%s: %d encounters · caution %d%%"%[category,int(k.visits),roundi(float(k.risk)*100.0)])
	return "\n".join(lines) if not lines.is_empty() else "No machine experience yet."
