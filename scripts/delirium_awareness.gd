extends RefCounted
## Delirium-only behavior arbitration. Native messages drive the existing muscles.
## World perception is Y-up; NM message vectors use the SDK's Z-up coordinates.
var host
var runtime
var states:Dictionary={}
var awareness:=true
var native_network:=true
var native_packets:Dictionary={}
# Predictive native stepping is independent of the look / brace switches.
var hazard_avoidance:=true
var airborne_balance:=true
var airborne_balance_delay:=1.0
var compact_reach:=0.34
var compact_spacing:=0.085
var low_curl:=0.30
var balance_restore:=true
# Landing preparation is a native relative-joint follow layer, not animation_pose.
var air_recovery:=true
var air_upright:=0.64
var air_max_impact:=9.5
var air_max_spin:=4.0
var air_pose_strength:=0.42
var air_blend_time:=0.45
var initial_stances:Dictionary={}
var balance_look:=true
var ledge_enabled:=true
var prediction:=0.95
var brace_range:=0.85
var protect_time:=0.18
var observe_time:=0.55
var look_hold:=0.75
var attention_duration:=1.05
var attention_cooldown:=4.0
var arm_response_weight:=0.58
var arm_response_blend:=0.18
var torso_response_weight:=0.36
var hazard_sources:Array=[]
var character_sources:Array=[]
var character_source_counts:Dictionary={}
const THREAT_PARTS := [8,9,12,2,5]
var arm_release_time:=0.42
var hazard_time:=0.0
var look_down:=0.20
var protect_speed:=0.65
var support_margin:=0.22
var protect_head:=true
var look_speed:=0.35
var restore_delay:=1.0
var grab_reach:=0.85
var grab_strength:=600.0
var pedal_radius:=0.30
var pedal_speed:=8.0
var pedal_stiffness:=10.0
var clock:=0.0
func _init(studio)->void:
	host=studio
	runtime=studio.runtime
func erase(id:int)->void:
	states.erase(id)
	initial_stances.erase(id)
	native_packets.erase(id)
func remember_stance(id:int)->void:
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()==host.rig.size()*7:initial_stances[id]=f
func state(id:int)->Dictionary:
	if not states.has(id):states[id]={"support":0.0,"retry":0.0,"look":false,"brace":0.0,"ledge":{},"attempts":0,"air":0.0,"gaze":Vector3.ZERO,"rearm_attempted":false,"rebuilt":false,"hazard_node":null,"hazard_score":0.0,"gaze_hold":0.0,"phase":"idle","brace_owned":false,"last_contact":0.0,"air_pose":false,"air_candidate":0.0,"air_retry":0.0,"air_age":0.0,"air_contact":0.0,"air_impact":INF}
	return states[id]
func busy(id:int)->bool:
	if not states.has(id):return false
	var s:Dictionary=states[id]
	return bool(s.get("avoid_active",false)) or bool(s.get("air_balance_latched",false)) or (host.drag_id==id and float(s.get("upright_time",0.0))>0.0) or bool(s.get("upright_drive",false)) or bool(s["air_pose"]) or float(s["air_candidate"])>0.0 or not s["ledge"].is_empty()
func supported(id:int)->bool:
	return balance_restore and states.has(id) and float(states[id]["support"])>0.0
func _p(f:PackedFloat32Array,i:int)->Vector3:
	return Vector3(f[i*7],f[i*7+2],-f[i*7+1])
func _v(v:Vector3)->String:
	return "%.5f,%.5f,%.5f"%[v.x,-v.z,v.y]
func _msg(id:int,m:String)->bool:
	var result:int=runtime.message(id,m)
	if result<0:
		host._set_status("Awareness message rejected: "+m.get_slice(" ",0)+" / "+str(runtime.last_error()))
	return result>=0
func owns_gaze(id:int)->bool:
	return states.has(id) and bool(states[id].get("look",false))
func _look(id:int,s:Dictionary,p:Vector3,velocity:Vector3,dt:float)->void:
	var old:Vector3=s["gaze"]
	var target:Vector3=old.lerp(p,1.0-exp(-dt*20.0)) if s["look"] else p
	s["gaze_hold"]=look_hold
	# Native BodyBalance normally owns gaze; suppress only its look component,
	# not stepping or turning. No bodyBalance start/stop on attention.
	if runtime.is_balancing(id):_msg(id,"bodyBalance useHeadLook=false")
	var prefix:String="headLook " if s["look"] else "headLook start=true "
	if _msg(id,prefix+"pos="+_v(target)+" vel="+_v(velocity)+" alwaysLook=true alwaysEyesHorizontal=true stiffness=9 damping=1"):
		s["look"]=true;s["gaze"]=target
# Release the stale target as well as HeadLook. Neutral neck motors follow the body
# even on older SDK binaries; do not restart the balance behavior.
func _stop_look(id:int,s:Dictionary,transfer:bool=true)->void:
	if s["look"]:
		if transfer:
			_msg(id,"headLook start=false")
			if runtime.is_balancing(id) and not runtime.is_fallen(id):
				s["gaze_restore_pending"]=not _msg(id,"bodyBalance useHeadLook=false headLookPos=0,0,0 headLookInstanceIndex=-1")
			else:s["gaze_restore_pending"]=true
		else:s["gaze_restore_pending"]=true
	s["look"]=false;s["gaze_hold"]=0.0;s["gaze_release"]=0.0
func _release_protection(id:int,s:Dictionary,release_pose:bool=true)->void:
	if s.get("compact_pose",false):runtime.hazard_body(id,PackedFloat32Array(),0.0,0.0,0.0)
	s["compact_pose"]=false
	if s.get("wall_active",false) and release_pose:runtime.wall_react(id,PackedFloat32Array(),0,0.0)
	s["wall_active"]=false
	s["brace_owned"]=false;s["brace"]=0.0;s["arm_weight"]=0.0;s["spine_weight"]=0.0;s["hazard_node"]=null;s["hazard_score"]=0.0;s["threat_live"]=false;s["contact_gain"]=1.0
func _yield_awareness(id:int,s:Dictionary,foreign_gaze:bool=false)->void:
	native_packets.erase(id)
	_release_avoidance(id,s,not foreign_gaze)
	_release_protection(id,s,not foreign_gaze)
	_stop_look(id,s,not foreign_gaze)
	s["attention_until"]=0.0;s["attention_node"]=null;s["gaze_node"]=null;s["gaze_danger"]=0.0
func _release_ledge(id:int,s:Dictionary)->void:
	if s["ledge"].is_empty():return
	_msg(id,"grab start=false")
	if s["ledge"].get("pedaling",false):_msg(id,"pedalLegs start=false")
	s["ledge"]={};s["retry"]=0.45;s["phase"]="idle"
func interrupt(id:int)->void:
	if not states.has(id):return
	var s:Dictionary=states[id]
	_clear_upright(id,s)
	_clear_air_pose(id,s)
	_release_avoidance(id,s,not host.recovery.shot_locked(id))
	_release_protection(id,s,not host.recovery.shot_locked(id))
	s["attention_until"]=0.0;s["attention_node"]=null;s["gaze_node"]=null;s["gaze_danger"]=0.0
	if host.recovery.shot_locked(id) or runtime.is_dead(id):
		s["ledge"]={};s["look"]=false;s["brace"]=0.0;s["support"]=0.0;s["brace_owned"]=false;s["phase"]="idle"
		return
	_release_ledge(id,s)
	_stop_look(id,s)
	s["brace"]=0.0;s["support"]=0.0;s["retry"]=0.3;s["brace_owned"]=false;s["phase"]="idle"
func _nearest(p:Vector3,t:Transform3D,h:Vector3)->Vector3:
	var l:Vector3=t.affine_inverse()*p
	return t*Vector3(clampf(l.x,-h.x,h.x),clampf(l.y,-h.y,h.y),clampf(l.z,-h.z,h.z))
func _foot_support(id:int,f:PackedFloat32Array,part:int)->bool:
	# Use the actual actor's rotated collision extent, not a fixed 24cm ray.
	return host.recovery._supported_part(id,f,part)
func _surface(p:Vector3,t:Transform3D,h:Vector3)->Vector3:
	return _surface_cached(p,t,h,t.affine_inverse())
func _surface_cached(p:Vector3,t:Transform3D,h:Vector3,inv:Transform3D)->Vector3:
	var local:Vector3=inv*p
	var clamped:Vector3=Vector3(clampf(local.x,-h.x,h.x),clampf(local.y,-h.y,h.y),clampf(local.z,-h.z,h.z))
	if local.is_equal_approx(clamped):
		var gap:Vector3=h-local.abs()
		var axis:int=0 if gap.x<=gap.y and gap.x<=gap.z else (1 if gap.y<=gap.z else 2)
		clamped[axis]=h[axis] if local[axis]>=0.0 else -h[axis]
	return t*clamped
func _impact_time(point:Vector3,velocity:Vector3,half:Vector3)->float:
	# Continuous swept point vs expanded OBB in relative coordinates. Fast props
	# cannot tunnel through the prediction samples. No solver forces are invented.
	var enter:float=0.0;var leave:float=prediction
	for axis in range(3):
		if absf(velocity[axis])<0.0001:
			if absf(point[axis])>half[axis]:return INF
			continue
		var a:float=(-half[axis]-point[axis])/velocity[axis]
		var b:float=(half[axis]-point[axis])/velocity[axis]
		enter=maxf(enter,minf(a,b));leave=minf(leave,maxf(a,b))
		if enter>leave:return INF
	return enter
func _part_velocity(m:PackedFloat32Array,part:int,fallback:Vector3)->Vector3:
	if m.size()<part*6+3:return fallback
	return Vector3(m[part*6],m[part*6+2],-m[part*6+1])
func _scan_sources()->void:
	hazard_sources.clear()
	character_sources.clear()
	character_source_counts.clear()
	var box_index:int=0
	for entry in host.static_boxes:
		if is_instance_valid(entry["node"]):hazard_sources.append({"node":entry["node"],"half":entry["half"],"vel":Vector3.ZERO,"spin":Vector3.ZERO,"mass":0.0,"moving":false,"index":-1 if host.native_static_mesh else box_index})
		if not host.native_static_mesh:box_index+=1
	for prop in host.props:
		if is_instance_valid(prop) and not prop.has_meta("weapon_index"):
			var linear:Vector3=prop.get_meta("map_velocity",prop.linear_velocity) if prop.freeze else prop.linear_velocity
			var angular:Vector3=prop.get_meta("map_angular",prop.angular_velocity) if prop.freeze else prop.angular_velocity
			for section in host._prop_collision_parts(prop):
				if box_index>=64:break
				var local:Transform3D=prop.global_transform.affine_inverse()*section[0]
				hazard_sources.append({"node":prop,"local_transform":local,"half":section[1],"vel":linear+angular.cross(Vector3(section[0].origin)-prop.global_position),"spin":angular,"mass":prop.mass,"moving":true,"index":box_index})
				box_index+=1
	for other in host.agents:
		# An actor can never be its own threat. Avoid all pose/motion FFI for solo play.
		if host.agents.size()<2:break
		var group:int=host._survival_group(other)
		if group<=0:continue
		var actor:Dictionary=host.agents[other]
		var root:Node3D=actor["root"]
		if not is_instance_valid(root):continue
		var f:PackedFloat32Array=runtime.part_frames(other)
		if f.size()!=147:continue
		var motion:PackedFloat32Array=runtime.part_motion(other)
		var vel:Vector3=runtime.velocity(other)
		for part in [0,9,12]:
			var v:Vector3=_part_velocity(motion,part,vel)
			# Stationary allies are hazards when Fred himself is falling toward them.
			var at:Vector3=_p(f,part)
			var half:Vector3=Vector3(0.26,0.30,0.22) if part!=12 else Vector3(0.18,0.22,0.18)
			hazard_sources.append({"node":root,"actor":other,"group":group,"local_transform":root.global_transform.affine_inverse()*Transform3D(Basis.IDENTITY,at),"half":half,"vel":v,"spin":Vector3.ZERO,"mass":60.0,"moving":true,"index":-1})
	for entry in hazard_sources:
		var node:Node3D=entry["node"]
		entry["transform"]=node.global_transform*entry.get("local_transform",Transform3D.IDENTITY)
		entry["radius"]=Vector3(entry["half"]).length()
		var transform:Transform3D=entry["transform"]
		entry["inverse"]=transform.affine_inverse()
		entry["basis_inverse"]=transform.basis.inverse()
		entry["speed"]=Vector3(entry["vel"]).length()
		entry["spin_speed"]=Vector3(entry["spin"]).length()
		entry["mass_factor"]=clampf(sqrt(maxf(float(entry["mass"]),1.0)/30.0),0.60,2.4) if entry["moving"] else 1.0
		if entry.has("actor"):
			character_sources.append(entry)
			var other:int=entry["actor"]
			character_source_counts[other]=int(character_source_counts.get(other,0))+1
func _interaction_pair(id:int,other:int)->bool:
	if id==other:return true
	if host.sandbox==null:return false
	var brain=host.sandbox.brain
	for pair in [[id,other],[other,id]]:
		var a:int=pair[0];var b:int=pair[1]
		if int(brain.actions.get(a,{}).get("target",-1))==b:return true
		var intent:Dictionary=host.sandbox.brains.get(a,{})
		if int(intent.get("target",-1))==b and str(intent.get("state","")) in ["Fight","Monster pursuit","Relentless attack","Hug","Kneel","Grapple","Arrest","Comfort"]:return true
	return false

func _threat(f:PackedFloat32Array,m:PackedFloat32Array,vel:Vector3,s:Dictionary,id:int=-1,characters_only:bool=false)->Dictionary:
	# HazardAwareness / ImpactPredictor / BraceChooser: choose by time, closing speed,
	# body region and continuity; sample the surface rather than aiming at the COM.
	var best:Dictionary={};var best_score:float=0.0
	var chest:Vector3=_p(f,9)
	var speed:float=vel.length()
	var positions:Array[Vector3]=[]
	var velocities:Array[Vector3]=[]
	for part in THREAT_PARTS:
		positions.append(_p(f,part))
		velocities.append(_part_velocity(m,part,vel))
	var sources:Array=character_sources if characters_only else hazard_sources
	var group:int=host._survival_group(id)
	var allowed_pairs:Dictionary={}
	for entry in sources:
		if entry.has("actor"):
			var other:int=entry.actor
			if group<=0 or int(entry.group)!=group or id==other:continue
			if not allowed_pairs.has(other):allowed_pairs[other]=not _interaction_pair(id,other)
			if not allowed_pairs[other]:continue
		if not is_instance_valid(entry["node"]):continue
		var node:Node3D=entry["node"]
		var t:Transform3D=entry["transform"]
		var h:Vector3=entry["half"]
		var ov:Vector3=entry["vel"]
		var spin:Vector3=entry["spin"]
		# Cheap conservative sphere broadphase before OBB sweeps.
		var radius_bound:float=float(entry["radius"])
		var reach:float=radius_bound+1.8+prediction*(float(entry["speed"])+speed+float(entry["spin_speed"])*radius_bound)
		if t.origin.distance_squared_to(chest)>reach*reach:continue
		var inv:Transform3D=entry["inverse"]
		var basis_inv:Basis=entry["basis_inverse"]
		var spin_speed:float=entry["spin_speed"]
		var mass_factor:float=entry["mass_factor"]
		for i in range(THREAT_PARTS.size()):
			var part:int=THREAT_PARTS[i]
			var p:Vector3=positions[i]
			var pv:Vector3=velocities[i]
			var local_p:Vector3=inv*p
			var clamped:Vector3=Vector3(clampf(local_p.x,-h.x,h.x),clampf(local_p.y,-h.y,h.y),clampf(local_p.z,-h.z,h.z))
			if local_p.is_equal_approx(clamped):
				var axis_gap:Vector3=h-local_p.abs()
				var axis:int=0 if axis_gap.x<=axis_gap.y and axis_gap.x<=axis_gap.z else (1 if axis_gap.y<=axis_gap.z else 2)
				clamped[axis]=h[axis] if local_p[axis]>=0.0 else -h[axis]
			var near:Vector3=t*clamped
			var surface_vel:Vector3=ov+spin.cross(near-t.origin)
			var rel:Vector3=surface_vel-pv
			var gap:float=p.distance_to(near)
			var closing:float=(p-near).normalized().dot(rel)
			if closing<0.35 or gap>prediction*rel.length()+1.0:continue
			var radius:float=0.20 if part==12 else (0.17 if part in [2,5] else 0.29)
			var sec:float=_impact_time(local_p,basis_inv*(-rel),h+Vector3.ONE*radius)
			if not is_finite(sec):continue
			var importance:float=maxf(0.06,1.0-sec/maxf(prediction,0.01))*clampf(closing/3.0,0.12,2.0)*(1.35 if part==12 else (0.68 if part in [2,5] else 1.0))*mass_factor
			if is_instance_valid(s["hazard_node"]) and node==s["hazard_node"]:importance*=1.20
			if importance>best_score:
				# Only a new winning threat needs a predicted impact surface.
				var moved:Transform3D=t;moved.origin+=ov*sec
				if spin_speed>0.001:moved.basis=Basis(spin.normalized(),spin_speed*sec)*t.basis
				var moved_inv:Transform3D=moved.affine_inverse()
				var surface:Vector3=_surface_cached(p+pv*sec,moved,h,moved_inv)
				var local:Vector3=moved_inv*surface
				best_score=importance;best={"point":surface,"local":local,"index":entry["index"],"node":node,"look":near,"velocity":surface_vel,"time":sec,"gap":gap,"head":part==12,"closing":closing,"score":importance,"mass":entry["mass"],"moving":entry["moving"],"speed":surface_vel.length(),"part":part,"half":h,"source_center":t.origin}
	return best
func _edge(id:int,f:PackedFloat32Array)->Dictionary:
	var chest:Vector3=_p(f,9);var pelvis:Vector3=_p(f,0)
	var best:Dictionary={};var distance:float=grab_reach
	for entry in host.static_boxes:
		var node:Node3D=entry["node"]
		if not is_instance_valid(node):continue
		var t:Transform3D=node.global_transform
		if t.basis.y.normalized().dot(Vector3.UP)<0.85:continue
		var h:Vector3=entry["half"]
		if t.origin.distance_squared_to(chest)>pow(h.length()+grab_reach+1.0,2.0):continue
		if maxf(h.x,h.z)<0.18:continue
		var corners:Array[Vector3]=[t*Vector3(-h.x,h.y,-h.z),t*Vector3(h.x,h.y,-h.z),t*Vector3(h.x,h.y,h.z),t*Vector3(-h.x,h.y,h.z)]
		for j in range(4):
			var a:Vector3=corners[j];var b:Vector3=corners[(j+1)%4]
			var d:Vector3=b-a
			if d.length()<0.18:continue
			var point:Vector3=a+d*clampf((chest-a).dot(d)/d.length_squared(),0.0,1.0)
			if point.y<pelvis.y+0.16 or point.y>chest.y+0.75:continue
			var tangent:Vector3=d.normalized()
			var normal:Vector3=tangent.cross(Vector3.UP).normalized()
			if normal.dot(point-t.origin)<0.0:normal=-normal
			if normal.dot(chest-point)<-0.08:continue
			# A visible ledge is not automatically reachable by both hands.
			var arm_ok:Array[bool]=[false,false]
			var dist:float=INF
			for side in range(2):
				var shoulder:int=14+side*4
				if runtime.is_severed(id,shoulder) or runtime.is_severed(id,shoulder+1) or runtime.is_severed(id,shoulder+2):continue
				var origin:Vector3=_p(f,shoulder)
				var target:Vector3=a+d*clampf((origin-a).dot(d)/d.length_squared(),0.04,0.96)
				var arm_length:float=origin.distance_to(_p(f,shoulder+1))+_p(f,shoulder+1).distance_to(_p(f,shoulder+2))
				var gap:float=origin.distance_to(target)
				arm_ok[side]=gap<=minf(grab_reach,arm_length*1.12)
				if arm_ok[side]:dist=minf(dist,gap)
			if dist<distance:
				distance=dist;best={"a":a,"b":b,"point":point,"normal":normal,"node":node,"arms":arm_ok}
	return best
func _start_ledge(id:int,s:Dictionary,e:Dictionary)->bool:
	var a:Vector3=e["a"];var b:Vector3=e["b"];var n:Vector3=e["normal"]
	var left_arm:bool=bool(e.get("arms",[true,true])[0]) and not runtime.is_severed(id,14) and not runtime.is_severed(id,15) and not runtime.is_severed(id,16)
	var right_arm:bool=bool(e.get("arms",[true,true])[1]) and not runtime.is_severed(id,18) and not runtime.is_severed(id,19) and not runtime.is_severed(id,20)
	if not left_arm and not right_arm:return false
	var cmd:String="grab start=true linegrab=true surfaceGrab=false useLeft="+str(left_arm).to_lower()+" useRight="+str(right_arm).to_lower()+" dontLetGo=true instanceIndex=-1 pos1="+_v(a)+" pos2="+_v(b)+" pos3="+_v(a)+" pos4="+_v(b)+" normalL="+_v(n)+" normalR="+_v(n)+" grabStrength=%.3f reachDistance=%.3f grabDist=1.0 grabHoldMaxTimer=5.0"%[grab_strength,grab_reach]
	s["attempts"]=int(s["attempts"])+1;s["retry"]=0.45
	if not _msg(id,cmd):return false
	e["age"]=0.0;e["pedaling"]=false;e["contact_time"]=0.0;e["foot_time"]=0.0;e["lost_time"]=0.0;s["ledge"]=e;s["phase"]="hold"
	host.recovery.native_reaction_hold[id]=0.25
	return true
func _ledge_tick(id:int,s:Dictionary,f:PackedFloat32Array,feet:bool,dt:float)->bool:
	var e:Dictionary=s["ledge"]
	if e.is_empty():return false
	e["age"]=float(e["age"])+dt
	e["foot_time"]=float(e["foot_time"])+dt if feet else 0.0
	if not is_instance_valid(e["node"]) or float(e["foot_time"])>0.18 or not ledge_enabled or (runtime.has_method("network_lane_weight") and runtime.network_lane_weight(id,8)==0.0) or float(e["age"])>5.0:
		_release_ledge(id,s);return false
	var a:Vector3=e["a"];var b:Vector3=e["b"];var d:Vector3=b-a
	var grip:int=runtime.grip_mask(id) if runtime.has_method("grip_mask") else -1
	var near_hand:bool=grip>0
	for hand in [16,20] if grip<0 else []:
		if runtime.is_severed(id,hand):continue
		var p:Vector3=_p(f,hand)
		var q:Vector3=a+d*clampf((p-a).dot(d)/d.length_squared(),0.0,1.0)
		if p.distance_to(q)<0.20 and runtime.contact(id,hand):near_hand=true
		# A native grip may be slightly off the collision face; sustained proximity
		# is a fallback because this SDK exposes no grip query.
		elif p.distance_to(q)<0.10 and float(e["age"])>0.30:near_hand=true
	e["contact_time"]=float(e["contact_time"])+dt if near_hand else maxf(0.0,float(e["contact_time"])-dt*2.0)
	if near_hand and not e["pedaling"] and float(e["contact_time"])>0.08:
		e["pedaling"]=_msg(id,"pedalLegs start=true pedalLeftLeg=true pedalRightLeg=true radius=%.3f angularSpeed=%.3f legStiffness=%.3f pedalOffset=0.1 speedAsymmetry=0.05 adaptivePedal4Dragging=true"%[pedal_radius,pedal_speed,pedal_stiffness])
	e["lost_time"]=0.0 if near_hand else float(e["lost_time"])+dt
	if (float(e["lost_time"])>0.65 and float(e["age"])>0.85 and float(e["contact_time"])<=0.0) or _p(f,9).distance_to(e["point"])>grab_reach+0.55:
		_release_ledge(id,s);return false
	host.recovery.native_reaction_hold[id]=0.25
	return true
func _balance_target(f:PackedFloat32Array,vel:Vector3)->Vector3:
	var flat:=Vector3(vel.x,0.0,vel.z)
	if flat.length()<look_speed:
		var side:Vector3=_p(f,4)-_p(f,1)
		flat=Vector3.UP.cross(side)
	if flat.length()<0.01:flat=Vector3.FORWARD
	return _p(f,12)+flat.normalized()*2.5+Vector3.DOWN*look_down
func _rearm_from_live_state(id:int,f:PackedFloat32Array)->bool:
	if runtime.is_dead(id):return false
	for part in range(1,host.rig.size()):
		if runtime.is_severed(id,part):return false
	var motion:PackedFloat32Array=runtime.part_motion(id)
	if motion.size()!=host.rig.size()*6:return false
	var data:=PackedFloat32Array()
	for i in range(host.rig.size()):
		for j in range(7):data.append(f[i*7+j])
		for j in range(6):data.append(motion[i*6+j])
		if not is_finite(data[data.size()-1]):return false
	for value in data:
		if not is_finite(value):return false
	var reference:PackedFloat32Array=initial_stances[id]
	var yaw:float=host.recovery._body_heading(f)-host.recovery._body_heading(reference)
	return runtime.rearm_idle(id,data,yaw)>=0
func _clear_air_pose(id:int,s:Dictionary)->void:
	if s["air_pose"]:
		# Only release the layer that this coordinator acquired. Never keyframe.
		runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		s["air_retry"]=0.35
		s["phase"]="idle"
	s["air_pose"]=false;s["air_candidate"]=0.0;s["air_age"]=0.0;s["air_contact"]=0.0;s["landing_support_time"]=0.0

func _air_landing_speed(f:PackedFloat32Array,vel:Vector3)->float:
	# Estimate vertical impact speed at a walkable surface under the feet.
	# Also sample ahead along travel, to avoid assuming empty space is solid.
	var nearest:float=INF
	for part in [3,6]:
		var foot:Vector3=_p(f,part)
		for ahead in [0.0,0.20]:
			var at:Vector3=foot+Vector3(vel.x,0.0,vel.z)*float(ahead)
			var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.08,at-Vector3.UP*5.0)
			var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				var normal:Vector3=hit["normal"]
				var point:Vector3=hit["position"]
				if normal.y>0.55:nearest=minf(nearest,maxf(0.0,at.y-point.y-0.10))
	if not is_finite(nearest):return INF
	return sqrt(vel.y*vel.y+2.0*9.81*nearest)

func _air_stance(id:int,f:PackedFloat32Array)->PackedFloat32Array:
	# The initial native spawn pose is the reference, not a prerecorded get-up.
	# Keep its joint relationships, aligned to the current horizontal heading
	# and current pelvis. Only relative joint targets are consumed by nm_agent_follow.
	var reference:PackedFloat32Array=initial_stances.get(id,PackedFloat32Array())
	if reference.size()!=f.size():return PackedFloat32Array()
	var motion=host.recovery
	var turn:=Quaternion(Vector3(0,0,1),motion._body_heading(f)-motion._body_heading(reference))
	var origin:Vector3=motion._p(f,0)-turn*motion._p(reference,0)
	return motion._placed(reference,origin,turn)

func _air_recovery_tick(id:int,s:Dictionary,f:PackedFloat32Array,vel:Vector3,up:Vector3,feet:bool,supported_now:bool,dt:float,scan:bool)->bool:
	if (runtime.is_balancing(id) and not runtime.is_fallen(id) and not s["air_pose"]) or not air_recovery or not balance_restore or not initial_stances.has(id) or float(s["brace"])>0.0 or not s["ledge"].is_empty() or runtime.is_severed(id,1) or runtime.is_severed(id,4) or (runtime.task_running(id) and not host.freefall_actors.has(id)):
		_clear_air_pose(id,s);return false
	if not s["air_pose"] and (feet or float(s["air"])<0.06 or float(s["air_retry"])>0.0):
		s["air_candidate"]=0.0;return false
	if scan or (not s["air_pose"] and float(s["air_candidate"])==0.0):
		s["air_impact"]=_air_landing_speed(f,vel)
	var m:PackedFloat32Array=runtime.part_motion(id)
	var spin:float=INF
	if m.size()>=6:spin=Vector3(m[3],m[4],m[5]).length()
	var impact:float=s["air_impact"]
	# With no visible floor, allow preparation near the apex, but never fight a
	# fast freefall. Hysteresis avoids repeated entry/exit at the same angle.
	var gentle:bool=impact<=air_max_impact or (not is_finite(impact) and absf(vel.y)<2.5)
	var eligible:bool=up.y>=air_upright and spin<=air_max_spin and gentle and vel.length()<air_max_impact+2.0
	if not s["air_pose"]:
		# Eligibility is about upright orientation and controllability, not
		# whether the character is rising or descending or flagged as fallen.
		if feet or float(s["air"])<0.06 or float(s["air_retry"])>0.0 or not eligible:
			s["air_candidate"]=0.0;return false
		s["air_candidate"]=float(s["air_candidate"])+dt
		if float(s["air_candidate"])<0.08:return false
		host._clear_native_follow(id)
		_stop_look(id,s)
		# Release the ground balancer while unsupported. Never enter animated
		# mode, a get-up task, keyframe, or an absolute world-space pose drive.
		# Explicitly allow the native step loop to continue for the actor.
		runtime.animated(id,0)
		if runtime.is_balancing(id):
			_msg(id,"bodyBalance start=false")
		# Existing high-fall remains the baseline when already active. Otherwise
		# supply muscle stiffness only, without starting a new fall/get-up task.
		if not host.freefall_actors.has(id):
			_msg(id,"setStiffness bodyStiffness=5.0 damping=1.0 mask=lb")
		host.recovery.still[id]=0.0
		s["air_pose"]=true;s["air_age"]=0.0;s["air_contact"]=0.0
		s["phase"]="airborne balance preparation"
		host._set_status("Airborne recovery: preparing native stance")
	# Do not engage ground balance until the real contact/support test passes.
	if supported_now:
		_clear_air_pose(id,s)
		host.freefall_actors.erase(id);host.freefall_cooldown[id]=0.75
		runtime.task(id,"stop")
		var code:int=-1
		if runtime.is_fallen(id):
			if native_network:code=0 # Native same-body support recovery owns this transition.
			elif _foot_support(id,f,3) and _foot_support(id,f,6):code=0 if _fresh_idle(id,f) else -1
		else:code=runtime.balance_profile(id,_balance_target(f,vel),int(balance_look))
		s["rearm_attempted"]=true;s["retry"]=0.8;s["support"]=0.0
		s["phase"]="landing balance" if code>=0 else "landing balance rejected"
		host.recovery.still[id]=0.0;host.recovery.cooldown[id]=0.8
		host._set_status("Airborne recovery: BodyBalance requested on landing" if code>=0 else "Landing balance rejected: "+str(runtime.last_error()))
		return true
	s["air_contact"]=float(s["air_contact"])+dt if feet else 0.0
	if up.y<air_upright-0.20 or spin>air_max_spin*1.5 or (not feet and not gentle) or float(s["air_contact"])>0.38:
		_clear_air_pose(id,s);return false
	s["air_age"]=float(s["air_age"])+dt
	var goal:PackedFloat32Array=_air_stance(id,f)
	if goal.is_empty():
		_clear_air_pose(id,s);return false
	var x:float=clampf(float(s["air_age"])/maxf(air_blend_time,0.01),0.0,1.0)
	var weight:float=air_pose_strength*x*x*(3.0-2.0*x)
	# Lower body gets priority; arms remain available for native fall protection.
	if runtime.follow_mask(id,goal,0.0,weight,0.0)<0:
		_clear_air_pose(id,s);return false
	s["phase"]="airborne balance preparation" if not feet else "landing support check"
	return true

# Separate upright recovery from the short airborne landing-preparation path.
# The grab tool may hold a fallen actor upright for several seconds. This is
# intentional support: do not require floor contact while the user holds him.
func _clear_upright(id:int,s:Dictionary)->void:
	if s.get("upright_drive",false):
		runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		runtime.reaction_flags(id,host._effective_reaction_flags())
	s["upright_drive"]=false;s["upright_time"]=0.0;s["upright_age"]=0.0;s["upright_release"]=0.0;s["upright_ground"]=0.0
	s["air_balance_time"]=0.0;s["air_balance_latched"]=false;s["air_balance_ground"]=0.0

# New sustained upright-air recovery. Only a native BodyBalance start request;
# no rearm_idle, animated pose, task stop, impulses, or modified gravity.
func _air_balance_tick(id:int,s:Dictionary,f:PackedFloat32Array,dt:float)->bool:
	if not airborne_balance or not balance_restore:
		s["air_balance_time"]=0.0;s["air_balance_latched"]=false;s["air_balance_ground"]=0.0;return false
	var held:bool=host.drag_id==id
	var feet:bool=_foot_support(id,f,3) or _foot_support(id,f,6)
	if feet and not s.get("air_balance_latched",false):
		s["air_balance_time"]=0.0;return false
	if not feet:s["support"]=0.0
	var torso:Vector3=(_p(f,12)-_p(f,0)).normalized()
	var motion:PackedFloat32Array=runtime.part_motion(id)
	var spin:float=Vector3(motion[3],motion[4],motion[5]).length() if motion.size()>=6 else INF
	var vel:Vector3=runtime.velocity(id)
	var recent_hit:bool=host.hit_marks.has(id) and host.face_clock-float(host.hit_marks[id].get("time",0.0))<0.6
	var intact:bool=not runtime.is_severed(id,1) and not runtime.is_severed(id,4) and not runtime.is_severed(id,3) and not runtime.is_severed(id,6)
	var eligible:bool=airborne_balance and balance_restore and intact and not recent_hit and not runtime.task_running(id) and s["ledge"].is_empty() and (host.injuries==null or (not host.injuries.owns(id) and host.injuries.mobility(id)>0.0))
	if not eligible:
		s["air_balance_time"]=0.0;s["air_balance_latched"]=false;s["air_balance_ground"]=0.0
		return false
	if s.get("air_balance_latched",false):
		# On release, give the native dynamic balancer the landing, rather than
		# allowing the host's high-fall dispatcher to replace it immediately.
		if torso.y<0.40 or spin>5.0 or vel.length()>14.0 or (hazard_time-float(s.get("air_balance_requested_at",0.0))>0.22 and not runtime.is_balancing(id)):
			s["air_balance_latched"]=false;s["air_balance_time"]=0.0;s["air_balance_ground"]=0.0;s["air_balance_retry"]=hazard_time+0.75;return false
		s["air_balance_ground"]=float(s.get("air_balance_ground",0.0))+dt if feet and not held else 0.0
		if float(s["air_balance_ground"])>=0.05 and _foot_support(id,f,3) and _foot_support(id,f,6):
			s["air_balance_latched"]=false;s["air_balance_time"]=0.0;s["air_balance_ground"]=0.0;s["retry"]=0.4;return false
		s["phase"]="native airborne balance / landing";return true
	var pelvis:Vector3=_p(f,0)
	var l:Vector3=_p(f,3);var r:Vector3=_p(f,6)
	var mid:Vector3=(l+r)*0.5
	var spread:float=Vector2(l.x-r.x,l.z-r.z).length()*0.5
	var legs_below:bool=pelvis.y-l.y>0.22 and pelvis.y-r.y>0.22 and Vector2(pelvis.x-mid.x,pelvis.z-mid.z).length()<spread+support_margin+0.12
	var stable:bool=torso.y>=0.78 and legs_below and spin<2.0 and Vector2(vel.x,vel.z).length()<2.0 and absf(vel.y)<(2.5 if held else air_max_impact)
	if feet or not stable or hazard_time<float(s.get("air_balance_retry",0.0)):
		s["air_balance_time"]=0.0
		return false
	s["air_balance_time"]=float(s.get("air_balance_time",0.0))+dt
	if float(s["air_balance_time"])<clampf(airborne_balance_delay,1.0,5.0):
		if held:s["phase"]="confirm upright airborne %.1fs"%float(s["air_balance_time"])
		return held
	_clear_air_pose(id,s);_stop_look(id,s)
	# Raw native balance request. Keep the same actor, velocity, contacts and grab.
	if runtime.task(id,"restore balance")>=0:
		s["air_balance_latched"]=true;s["air_balance_ground"]=0.0;s["air_balance_requested_at"]=hazard_time;s["phase"]="native airborne balance restored"
		host.freefall_actors.erase(id);host.freefall_cooldown[id]=0.75
		host.recovery.still[id]=0.0
		return true
	s["air_balance_time"]=0.0
	return held

func _fresh_idle(id:int,f:PackedFloat32Array)->bool:
	if native_network:
		# The same native actor keeps its pose, momentum and identity.
		if host.drag_id==id or not _foot_support(id,f,3) or not _foot_support(id,f,6):return false
		host.freefall_actors.erase(id);host.freefall_cooldown[id]=1.0
		host.recovery.still[id]=0.0;host.recovery.cooldown[id]=1.0
		runtime.network_lock(id,0)
		var started:bool=runtime.task(id,"restore balance")>=0
		return started and runtime.is_balancing(id)
	# Native fallen is latched in the SDK. Reset once, only on supported ground.
	# No leash replacement, raw BodyBalance start before NMBalance, or pose snap.
	if host.drag_id==id or not _foot_support(id,f,3) or not _foot_support(id,f,6):return false
	if not _rearm_from_live_state(id,f):return false
	if host.sandbox!=null:host.sandbox.brain.learned.erase(id)
	host.native_walk_aim.erase(id);host.native_following.erase(id)
	host.freefall_actors.erase(id);host.freefall_cooldown[id]=1.0
	host.recovery.still[id]=0.0;host.recovery.cooldown[id]=1.0
	host.recovery.shot_reactions.erase(id)
	runtime.walk(id,0.0,0.0,host.yaw)
	return true

# Native recovery is not a pose freeze, and does not suppress the balancer's
# own fall decision. Only transition an owned high-fall/preparation controller
# when a real walkable foot contact and a catchable posture coincide.
func _instant_contact_tick(id:int,s:Dictionary,f:PackedFloat32Array,dt:float,left:bool,right:bool)->void:
	if not balance_restore or runtime.is_dead(id):return
	var held:bool=host.drag_id==id
	var pelvis:Vector3=_p(f,0)
	var up:Vector3=(_p(f,12)-pelvis).normalized()
	var feet:bool=left or right
	if not feet or up.y<0.42:
		s["contact_gap"]=float(s.get("contact_gap",0.0))+dt
		if up.y<0.42 or float(s["contact_gap"])>=0.08:s["contact_attempted"]=false
		if not feet:s["contact_airborne"]=true
	else:s["contact_gap"]=0.0
	if held:
		s["contact_from_grab"]=true
		return
	# Clear only the relative leg preparation layer we own. Ground balance
	# must not compete with it on the first landing frame.
	var preparing:bool=bool(s.get("air_pose",false))
	if feet and (preparing or float(s.get("air_candidate",0.0))>0.0):_clear_air_pose(id,s)
	if runtime.is_balancing(id) and not runtime.is_fallen(id):
		s["contact_airborne"]=false;s["contact_from_grab"]=false
		return
	if not feet or up.y<0.58 or not s["ledge"].is_empty() or bool(s.get("contact_attempted",false)):return
	for part in [1,2,4,5,12]:
		if runtime.is_severed(id,part):return
	var motion:PackedFloat32Array=runtime.part_motion(id)
	var spin:float=Vector3(motion[3],motion[4],motion[5]).length() if motion.size()>=6 else INF
	var vel:Vector3=runtime.velocity(id)
	if spin>=5.0 or absf(vel.y)>=7.5 or Vector2(vel.x,vel.z).length()>=4.5:return
	var support_ok:bool=false
	for part in [3,6]:
		if (part==3 and not left) or (part==6 and not right):continue
		var foot:Vector3=_p(f,part)
		if pelvis.y-foot.y>0.28 and Vector2(pelvis.x-foot.x,pelvis.z-foot.z).length()<0.78:support_ok=true
	if not support_ok:return
	var owned_fall:bool=host.freefall_actors.has(id)
	# A new native FallDown/ShotTask/grab is never stopped by this code.
	# Only the host's own high-fall is eligible for explicit task handoff.
	if runtime.task_running(id) and not owned_fall:return
	if owned_fall:
		host.freefall_actors.erase(id);host.freefall_cooldown[id]=0.15
		s["contact_attempted"]=true
		# Restarts the original NMBalance task, stopping host-owned high-fall.
		# If the fallen latch is still set the SDK's contact gate clears it.
		runtime.task(id,"restore balance")
	elif not runtime.is_fallen(id) and (preparing or bool(s.get("contact_airborne",false)) or bool(s.get("contact_from_grab",false))):
		# Non-fallen landings need no SDK flag reset. A previous native owner
		# still has priority; don't restart a deliberate fall in progress.
		var net:PackedFloat32Array=runtime.network_status(id)
		if net.size()==12 and net[10]>0.5 and not preparing and not bool(s.get("contact_from_grab",false)):return
		s["contact_attempted"]=true
		runtime.task(id,"restore balance")
	# Fallen actors are restored by the SDK, once per new contact episode.
	s["contact_airborne"]=false;s["contact_from_grab"]=false
	s["phase"]="native contact recovery"
	host.recovery.still[id]=0.0

func _upright_tick(id:int,s:Dictionary,f:PackedFloat32Array,dt:float)->bool:
	var held:bool=host.drag_id==id
	var drive:bool=s.get("upright_drive",false)
	if not balance_restore or not initial_stances.has(id) or runtime.is_dead(id) or not s["ledge"].is_empty():
		_clear_upright(id,s);return false
	for part in range(1,host.rig.size()):
		if runtime.is_severed(id,part):_clear_upright(id,s);return false
	var pelvis:Vector3=_p(f,0)
	var torso:Vector3=(_p(f,12)-pelvis).normalized()
	var l:Vector3=_p(f,3);var r:Vector3=_p(f,6)
	var reference:PackedFloat32Array=initial_stances[id]
	var ref_height:float=maxf(0.15,_p(reference,0).y-(_p(reference,3).y+_p(reference,6).y)*0.5)
	var vel:Vector3=runtime.velocity(id)
	var motion:PackedFloat32Array=runtime.part_motion(id)
	var spin:float=Vector3(motion[3],motion[4],motion[5]).length() if motion.size()>=6 else INF
	var left:bool=_foot_support(id,f,3);var right:bool=_foot_support(id,f,6)
	var center:Vector3=(l+r)*0.5
	var spread:float=Vector2(l.x-r.x,l.z-r.z).length()*0.5
	var error:float=Vector2(pelvis.x-center.x,pelvis.z-center.z).length()
	var pose_ok:bool=torso.y>=0.70 and pelvis.y-l.y>ref_height*0.26 and pelvis.y-r.y>ref_height*0.26 and pelvis.y-center.y>ref_height*0.48 and error<spread+ref_height*0.68
	var recent_hit:bool=host.hit_marks.has(id) and host.face_clock-float(host.hit_marks[id].get("time",0.0))<0.35
	var stable:bool=pose_ok and spin<2.0 and vel.length()<1.7 and not recent_hit
	var grounded:bool=left and right and pose_ok and absf(vel.y)<0.85 and vel.length()<1.7 and spin<2.0 and error<spread+support_margin+0.06
	if drive:
		s["upright_release"]=0.0 if held else float(s.get("upright_release",0.0))+dt
		s["upright_ground"]=float(s.get("upright_ground",0.0))+dt if not held and grounded else 0.0
		if recent_hit or torso.y<0.52 or spin>4.0 or vel.length()>6.0 or float(s["upright_release"])>2.5:
			_clear_upright(id,s);s["retry"]=1.0;return false
		if grounded and not held:
			_clear_upright(id,s)
			var ok:bool=_fresh_idle(id,f)
			s["retry"]=2.0;s["support"]=0.0
			s["phase"]="idle balance restored" if ok else ("native support recovery pending" if native_network else "balance reset rejected")
			host._set_status(s["phase"]);return true
		s["upright_age"]=float(s.get("upright_age",0.0))+dt
		var goal:PackedFloat32Array=_air_stance(id,f)
		var w:float=smoothstep(0.0,0.65,float(s["upright_age"]))
		# Weak relative leg targets only. No root, spine or world-space force.
		if goal.is_empty() or runtime.follow_mask(id,goal,0.0,w*0.42,0.0)<0:
			_clear_upright(id,s);return false
		s["phase"]="gentle stance preparation";return true
	if not stable or (not held and runtime.task_running(id) and not host.freefall_actors.has(id) and not runtime.is_balancing(id)) or (not held and s["brace_owned"]) or not (held or grounded) or float(s["retry"])>0.0 or (not held and runtime.is_balancing(id) and not runtime.is_fallen(id)):
		s["upright_time"]=0.0;return false
	s["upright_time"]=float(s.get("upright_time",0.0))+dt
	s["phase"]="upright confirmation %.1f / %.1fs"%[s["upright_time"],restore_delay]
	if float(s["upright_time"])+0.00001<maxf(1.0,restore_delay):return true
	_clear_air_pose(id,s);_stop_look(id,s)
	if not held and grounded:
		s["upright_time"]=0.0;s["retry"]=2.0
		var ok:bool=_fresh_idle(id,f)
		s["phase"]="idle balance restored" if ok else ("native support recovery pending" if native_network else "balance reset rejected")
		return true
	# Stay on the SAME native actor during the grab. Disable ground balancer
	# and competing fall/curl reactions temporarily, retaining the active leash.
	runtime.task(id,"stop")
	if runtime.is_balancing(id):_msg(id,"bodyBalance start=false")
	runtime.walk(id,0.0,0.0,host.yaw)
	runtime.reaction_flags(id,host._effective_reaction_flags() & ~(2|4|32))
	_msg(id,"setStiffness bodyStiffness=5.0 damping=1.0 mask=lb")
	s["upright_drive"]=true;s["upright_age"]=0.0;s["upright_release"]=0.0;s["upright_ground"]=0.0
	s["upright_time"]=0.0;s["support"]=0.0;s["phase"]="gentle stance preparation"
	host.freefall_actors.erase(id)
	return true

func _attention(f:PackedFloat32Array,s:Dictionary)->Dictionary:
	# Salience + habituation: an object earns a finite glance. A stationary
	# prop cannot repeatedly steal gaze from native balance.
	var head:Vector3=_p(f,12);var front:Vector3=Vector3.UP.cross(_p(f,4)-_p(f,1)).normalized()
	var best:Dictionary={};var score:float=0.0
	var seen:Dictionary=s.get("seen_props",{})
	var live:Dictionary={}
	for prop in host.props:
		if not is_instance_valid(prop):continue
		var key:int=prop.get_instance_id();live[key]=true
		var point:Vector3=_nearest(head,prop.global_transform,prop.get_meta("half",Vector3.ONE*0.25))
		var gap:Vector3=point-head;var distance:float=gap.length()
		if distance>3.25:seen.erase(key);continue
		if distance<0.08 or distance>3.0:continue
		var speed:float=prop.linear_velocity.length()
		var facing:float=front.dot(Vector3(gap.x,0,gap.z).normalized())
		if facing< -0.30 and speed<0.7:continue
		var old:Dictionary=seen.get(key,{})
		if not old.is_empty():
			# Only meaningful movement/re-entry renews attention, not elapsed time alone.
			var displaced:bool=prop.global_position.distance_to(old["at"])>0.6
			if hazard_time<float(old["until"]) or not displaced:continue
		var importance:float=(1.0-distance/3.0)*(0.28+minf(speed,3.0)*0.4+maxf(facing,0.0)*0.25)
		if importance>score:
			score=importance;best={"node":prop,"point":point,"velocity":prop.linear_velocity}
	for key in seen.keys():
		if not live.has(key):seen.erase(key)
	s["seen_props"]=seen
	return best
func _remember_attention(s:Dictionary,node:Node3D)->void:
	if not is_instance_valid(node):return
	var seen:Dictionary=s.get("seen_props",{})
	seen[node.get_instance_id()]={"at":node.global_position,"until":hazard_time+attention_cooldown}
	s["seen_props"]=seen
func _track_prop(s:Dictionary,f:PackedFloat32Array,node:Variant)->Dictionary:
	if not is_instance_valid(node):return {}
	var half:Vector3=node.get_meta("half",Vector3.ONE*0.25)
	# Static boxes need their registered half extents, not an assumed cube.
	if not node.has_meta("half") and not node is RigidBody3D:
		for entry in host.static_boxes:
			if entry["node"]==node:half=entry["half"];break
	var t:Transform3D=node.global_transform
	var focus:Vector3=_p(f,int(s.get("hazard_part",12))) if node==s.get("hazard_node") else _p(f,12)
	if node is RigidBody3D and node.get_meta("kind","")=="Taxi":
		var best:float=INF
		for section in host._prop_collision_parts(node):
			var distance:float=_surface(focus,section[0],section[1]).distance_squared_to(focus)
			if distance<best:best=distance;t=section[0];half=section[1]
	var point:Vector3=_surface(focus,t,half)
	var velocity:Vector3=Vector3.ZERO
	if node is RigidBody3D:
		var linear:Vector3=node.get_meta("map_velocity",node.linear_velocity) if node.freeze else node.linear_velocity
		var angular:Vector3=node.get_meta("map_angular",node.angular_velocity) if node.freeze else node.angular_velocity
		velocity=linear+angular.cross(point-node.global_position)
	return {"node":node,"point":point,"velocity":velocity,"half":half,"transform":t}
func _protect_body(id:int,s:Dictionary,f:PackedFloat32Array,dt:float)->void:
	var node:Variant=s.get("hazard_node",null)
	if not is_instance_valid(node) or not awareness or not host.auto_hazard or not host.hazard_brace or (host.extra_flags&128)==0 or float(s["brace"])<=0.0:
		_release_protection(id,s);return
	var tracked:Dictionary=_track_prop(s,f,node)
	if tracked.is_empty():_release_protection(id,s);return
	var chest:Vector3=_p(f,10);var head:Vector3=_p(f,12);var point:Vector3=tracked["point"]
	var right:Vector3=(_p(f,18)-_p(f,14)).normalized()
	var horizontal:Vector3=point-chest;horizontal.y=0.0
	var forward:Vector3=horizontal.normalized()
	if forward.length_squared()<0.01:forward=Vector3.UP.cross(right).normalized()
	if forward.length_squared()<0.01:forward=Vector3.FORWARD
	var low:float=clampf((chest.y-point.y-0.12)/0.65,0.0,1.0)
	var high:bool=bool(s.get("hazard_head",false)) and protect_head and low<0.3
	var reach:float=clampf(compact_reach,0.18,0.43)
	var center:Vector3=chest+forward*minf(reach,maxf(0.17,horizontal.length()*0.70))+Vector3.UP*(0.27 if high else lerpf(0.12,-0.18,low))
	if high:center.y=minf(head.y+0.02,center.y)
	# Keep both hands near the chest/face rather than reaching for a distant prop.
	# The native justbrace controller still handles the contact response.
	var side:Vector3=forward.cross(Vector3.UP).normalized()
	if side.dot(right)<0.0:side=-side
	var r:Vector3=center+side*compact_spacing;var l:Vector3=center-side*compact_spacing
	var normal:Vector3=(chest-point).normalized()
	if normal.length_squared()<0.01:normal=-forward
	var hands:int=3
	if runtime.is_severed(id,14) or runtime.is_severed(id,16):hands&=2
	if runtime.is_severed(id,18) or runtime.is_severed(id,20):hands&=1
	if host.injuries!=null:
		if not host.injuries.usable(id,16):hands&=2
		if not host.injuries.usable(id,20):hands&=1
	if hands==0:_release_protection(id,s);return
	var gain:float=clampf(float(s.get("hazard_urgency",0.6)),0.25,1.0)
	var data:=PackedFloat32Array([r.x,-r.z,r.y,l.x,-l.z,l.y,normal.x,-normal.z,normal.y])
	if runtime.wall_react(id,data,hands,gain)<0:_release_protection(id,s);return
	s["wall_active"]=true;s["phase"]="compact native wall protection"
	# Native relative-joint targets: lower/inward elbows and a modest spine
	# curl for low hazards, leaving neck, pelvis and legs to BodyBalance.
	var out:PackedFloat32Array=f.duplicate()
	if host.sandbox!=null:
		if (hands&1)!=0:host.sandbox.brain._arm_pose(out,f,14,l,side*0.38-Vector3.UP)
		if (hands&2)!=0:host.sandbox.brain._arm_pose(out,f,18,r,-side*0.38-Vector3.UP)
	var heading:float=host.recovery._body_heading(f)
	var facing:=Vector3(-sin(heading),0.0,-cos(heading))
	var curl_axis:Vector3=Vector3.UP.cross(facing).normalized()
	var curl:float=low*clampf(low_curl,0.0,0.5)
	var reference:PackedFloat32Array=initial_stances.get(id,PackedFloat32Array())
	# Absolute relative-to-pelvis target, not an accumulating rotation each tick.
	if reference.size()==f.size():
		var base:Quaternion=host.recovery._q(f,0)*host.recovery._q(reference,0).inverse()
		for part in [8,9,10]:
			var q:Quaternion=Quaternion(Vector3(curl_axis.x,-curl_axis.z,curl_axis.y),curl*float(part-7)/3.0)*base*host.recovery._q(reference,part)
			q=q.normalized();out[part*7+3]=q.x;out[part*7+4]=q.y;out[part*7+5]=q.z;out[part*7+6]=q.w
	var release:float=clampf(float(s["brace"])/maxf(arm_release_time,0.01),0.0,1.0)
	var weight:float=move_toward(float(s.get("arm_weight",0.0)),arm_response_weight*0.72*release,dt/maxf(arm_response_blend,0.05))
	s["arm_weight"]=weight
	var spine:float=low*torso_response_weight*release if reference.size()==f.size() else 0.0
	if runtime.hazard_body(id,out,weight if (hands&1)!=0 else 0.0,weight if (hands&2)!=0 else 0.0,spine)>=0:s["compact_pose"]=true

func _release_avoidance(id:int,s:Dictionary,stop_input:bool=true)->void:
	if s.get("avoid_active",false) and stop_input:runtime.walk(id,0.0,0.0,host.yaw)
	s["avoid_active"]=false;s["avoid_until"]=0.0;s["avoid_node"]=null

func _clear_step(p:Vector3,dir:Vector3,distance:float)->bool:
	var space=host.get_world_3d().direct_space_state
	var dest:Vector3=p+dir*distance
	var ray:=PhysicsRayQueryParameters3D.create(p,dest)
	if not space.intersect_ray(ray).is_empty():return false
	var floor_ray:=PhysicsRayQueryParameters3D.create(dest+Vector3.UP*0.15,dest-Vector3.UP*1.45)
	var floor_hit:Dictionary=space.intersect_ray(floor_ray)
	return not floor_hit.is_empty() and Vector3(floor_hit["normal"]).y>0.55

static func avoidance_policy(speed:float,mass:float)->Vector2:
	var mass_factor:float=clampf(sqrt(maxf(mass,1.0)/30.0),0.60,2.4)
	var urgency:float=clampf(speed*mass_factor/9.0,0.0,1.0)
	var fast:bool=speed>=4.0 or (speed>=2.5 and urgency>=0.8)
	var pace:float=lerpf(0.28,0.60,urgency) if not fast else lerpf(0.65,1.0,urgency)
	return Vector2(pace,1.0 if fast else 0.0)

func _avoid_tick(id:int,s:Dictionary,f:PackedFloat32Array,threat:Dictionary,feet:bool,scan:bool)->void:
	if not hazard_avoidance or not awareness or not host.auto_hazard or not feet or not runtime.is_balancing(id) or runtime.is_fallen(id) or (host.injuries!=null and host.injuries.mobility(id)<=0.0):
		_release_avoidance(id,s);return
	if scan:
		if not threat.is_empty() and threat["moving"] and float(threat["speed"])>0.65 and float(threat["closing"])>0.40:
			var p:Vector3=_p(f,0);var velocity:Vector3=threat["velocity"];velocity.y=0.0
			var away:Vector3=p-Vector3(threat["look"]);away.y=0.0
			if away.length_squared()<0.001:away=-velocity
			if away.length_squared()<0.001:
				away=_p(f,4)-_p(f,1);away.y=0.0
			away=away.normalized()
			var speed:float=float(threat["speed"])
			var policy:Vector2=avoidance_policy(speed,float(threat["mass"]))
			var fast:bool=policy.y>0.5
			var pace:float=policy.x
			var distance:float=lerpf(0.35,0.85,pace)
			var direction:Vector3=Vector3.ZERO
			if fast and velocity.length_squared()>0.04:
				var lateral:Vector3=velocity.normalized().cross(Vector3.UP).normalized()
				# Keep the side chosen on a previous scan; otherwise pick the
				# side that increases separation and has a supported escape path.
				var prefer:Vector3=s.get("avoid_dir",away) if s.get("avoid_node")==threat["node"] else away
				if lateral.dot(prefer)<0.0:lateral=-lateral
				for candidate in [lateral,-lateral,away]:
					if Vector3(candidate).length_squared()>0.01 and _clear_step(p,candidate,distance):direction=candidate;break
			elif away.length_squared()>0.01 and _clear_step(p,away,distance):direction=away
			if direction.length_squared()>0.01:
				if not s.get("avoid_active",false) and host.sandbox!=null:host.sandbox.brain._stop_learned(id)
				s["avoid_active"]=true;s["avoid_node"]=threat["node"];s["avoid_dir"]=direction;s["avoid_pace"]=pace;s["avoid_fast"]=fast;s["avoid_until"]=hazard_time+clampf(float(threat["time"])+0.12,0.18,0.55)
			else:_release_avoidance(id,s)
	if not s.get("avoid_active",false):return
	if not is_instance_valid(s.get("avoid_node")) or hazard_time>=float(s["avoid_until"]):_release_avoidance(id,s);return
	var direction:Vector3=s["avoid_dir"]
	var pace:float=float(s["avoid_pace"])*(host.injuries.mobility(id) if host.injuries!=null else 1.0)
	# The native stick controller supplies forces and corrective steps. No position
	# changes or hard root kicks; magnitude follows the moving object's urgency.
	runtime.walk(id,0.0,pace,atan2(-direction.x,-direction.z))
	s["phase"]="hazard sidestep" if s["avoid_fast"] else "hazard backstep"

func _gaze_tick(id:int,s:Dictionary,f:PackedFloat32Array,dt:float,threat:Dictionary,scan:bool)->void:
	var social:bool=host.sandbox!=null and host.sandbox.brain.owns_gaze(id)
	if not awareness or not host.auto_hazard or not host.hazard_look:
		_stop_look(id,s,not social);s["attention_until"]=0.0;return
	var node:Variant=s.get("hazard_node",null)
	if not threat.is_empty() and float(threat["time"])<observe_time:
		s["gaze_node"]=threat["node"];s["gaze_danger"]=hazard_time+look_hold
	# Keep looking throughout protection, including the impact/release tail.
	if s["brace_owned"] and is_instance_valid(node):
		s["gaze_node"]=node;s["gaze_danger"]=hazard_time+look_hold
	var focus:Variant=s.get("gaze_node",null)
	if is_instance_valid(focus) and hazard_time<float(s.get("gaze_danger",0.0)):
		var tracked:Dictionary=_track_prop(s,f,focus)
		if not tracked.is_empty():
			s["gaze_release"]=0.0;_remember_attention(s,focus);_look(id,s,tracked["point"],tracked["velocity"],dt);return
	s["gaze_node"]=null
	if social:
		# Brain already owns the native head motor; don't send a stop over it.
		_stop_look(id,s,false);s["attention_until"]=0.0;return
	if not s["look"] and s.get("gaze_restore_pending",false) and runtime.is_balancing(id) and not runtime.is_fallen(id):
		_msg(id,"headLook start=false")
		s["gaze_restore_pending"]=not _msg(id,"bodyBalance useHeadLook=false headLookPos=0,0,0 headLookInstanceIndex=-1")
	var attention:Variant=s.get("attention_node",null)
	if is_instance_valid(attention) and hazard_time<float(s.get("attention_until",0.0)):
		var tracked:Dictionary=_track_prop(s,f,attention)
		if not tracked.is_empty():s["gaze_release"]=0.0;_look(id,s,tracked["point"],tracked["velocity"],dt);s["phase"]="observe object";return
	if is_instance_valid(attention):_remember_attention(s,attention)
	s["attention_node"]=null
	if scan and not s["look"]:
		var interest:Dictionary=_attention(f,s)
		if not interest.is_empty():
			s["attention_node"]=interest["node"];s["attention_until"]=hazard_time+attention_duration;s["gaze_release"]=0.0
			_remember_attention(s,interest["node"]);_look(id,s,interest["point"],interest["velocity"],dt);s["phase"]="observe object";return
	# Release smoothly toward the natural travel/stance target; then native
	# BodyBalance's own look controller (including stepping) takes full control.
	if s["look"]:
		s["gaze_release"]=float(s.get("gaze_release",0.0))+dt
		if runtime.is_balancing(id) and not runtime.is_fallen(id) and float(s["gaze_release"])<0.22:
			var target:Vector3=_balance_target(f,runtime.velocity(id))
			_look(id,s,target,Vector3.ZERO,dt);s["phase"]="return to balance gaze";return
		_stop_look(id,s);s["phase"]="native balance gaze"
# Stationary surfaces can request arm placement even without closing velocity.
# This is host perception only: the native SDK calculates muscle targets.
func _passive_native_threat(f:PackedFloat32Array)->Dictionary:
	var best:Dictionary={}
	var distance:float=brace_range
	for entry in hazard_sources:
		if entry.has("actor"):continue
		var node:Node3D=entry["node"]
		if not is_instance_valid(node):continue
		var t:Transform3D=entry["transform"]
		var half:Vector3=entry["half"]
		var reach:float=float(entry["radius"])+brace_range+0.55
		if t.origin.distance_squared_to(_p(f,9))>reach*reach:continue
		for part in [9,12,8]:
			var at:Vector3=_p(f,part)
			var point:Vector3=_surface(at,t,half)
			var d:float=at.distance_to(point)
			if d>=distance or absf(point.y-at.y)>0.50:continue
			var normal:Vector3=(at-point).normalized()
			if normal.length_squared()<0.01 or normal.y>0.85:continue
			distance=d
			var velocity:Vector3=entry["vel"]+entry["spin"].cross(point-t.origin)
			best={"node":node,"point":point,"look":point,"velocity":velocity,"mass":entry["mass"],"time":prediction,"gap":d,"part":part,"head":part==12,"closing":0.0,"score":0.0,"moving":entry["moving"],"speed":velocity.length()}
	return best
func _queue_native_hazard(id:int,f:PackedFloat32Array,threat:Dictionary)->void:
	if not awareness or not host.auto_hazard or not host.hazard_brace or (host.extra_flags&128)==0:
		native_packets.erase(id);return
	var candidate:Dictionary=threat
	var active_danger:bool=not candidate.is_empty() and float(candidate["closing"])>=protect_speed and (float(candidate["time"])<=prediction or float(candidate["gap"])<brace_range)
	if not active_danger:candidate=_passive_native_threat(f)
	if candidate.is_empty():
		# Allow a short genuine occlusion without refreshing stale packets.
		# The SDK smooths the remaining arm weight back into native balance.
		return
	var node:Node3D=candidate["node"]
	if not is_instance_valid(node):native_packets.erase(id);return
	var point:Vector3=candidate["point"]
	var normal:Vector3=(_p(f,int(candidate["part"]))-point).normalized()
	if normal.length_squared()<0.001:native_packets.erase(id);return
	var velocity:Vector3=candidate["velocity"]
	var danger:float=clampf(float(candidate["score"]),0.0,1.0) if active_danger else 0.0
	var importance:float=clampf(1.0-float(candidate["gap"])/maxf(brace_range,0.01),0.12,1.0)
	if active_danger:
		var imminence:float=1.0-clampf(float(candidate["time"])/maxf(prediction,0.01),0.0,1.0)
		importance=maxf(importance,clampf(0.30+0.45*imminence+0.25*danger,0.30,1.0))
	var data:=PackedFloat32Array([point.x,-point.z,point.y,normal.x,-normal.z,normal.y,velocity.x,-velocity.z,velocity.y,maxf(1.0,float(candidate["mass"])),maxf(0.0,float(candidate["time"])),danger,importance,0.0])
	# Live perception refreshes the native request. Keep only a short grace
	# period when a surface is briefly lost between scans; no fixed brace timer.
	native_packets[id]={"id":int(node.get_instance_id()&0x7fffffff),"node":node,"data":data,"expires":hazard_time+0.20}
# Weak brace is allowed only while a real closing object/surface is predicted.
# Recheck on the existing perception cadence; never keep a stale brace alive
# simply because the native brace itself reports a task.
func weak_brace_allowed(id:int)->bool:
	var s:Dictionary=state(id)
	if hazard_time>=float(s.get("weak_check_at",0.0)):
		s["weak_check_at"]=hazard_time+0.08
		var f:PackedFloat32Array=runtime.part_frames(id)
		var threat:Dictionary={}
		if f.size()==147 and not hazard_sources.is_empty():
			threat=_threat(f,runtime.part_motion(id),runtime.velocity(id),s,id)
		if not threat.is_empty() and float(threat["closing"])>=0.55 and float(threat["time"])<0.65 and (bool(threat["moving"]) or runtime.velocity(id).length()>0.65):
			s["weak_until"]=hazard_time+0.20
	return hazard_time<float(s.get("weak_until",0.0))
func character_packet(id:int)->Dictionary:
	var s:Dictionary=state(id)
	if hazard_time<float(s.get("character_check",0.0)):
		var cached:Dictionary=s.get("character_packet",{})
		return cached if is_instance_valid(cached.get("node")) else {}
	s["character_check"]=hazard_time+0.08
	s["character_packet"]={}
	# Same snapshot/cadence, no expensive native reads when no other moving actor exists.
	if character_sources.size()<=int(character_source_counts.get(id,0)):return {}
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=147:return {}
	var threat:Dictionary=_threat(f,runtime.part_motion(id),runtime.velocity(id),s,id,true)
	if threat.is_empty() or float(threat.closing)<0.35:return {}
	var point:Vector3=threat.point
	var normal:Vector3=(_p(f,int(threat.part))-point).normalized()
	var v:Vector3=threat.velocity
	var danger:float=clampf(float(threat.score),0.08,1.0)
	var node:Node3D=threat.node
	var packet:Dictionary={"id":int(node.get_instance_id()&0x7fffffff),"node":node,"data":PackedFloat32Array([point.x,-point.z,point.y,normal.x,-normal.z,normal.y,v.x,-v.z,v.y,60.0,float(threat.time),danger,1.0,0.0])}
	s["character_packet"]=packet
	s["weak_until"]=hazard_time+0.22
	return packet

func native_packet(id:int)->Dictionary:
	var packet:Dictionary=native_packets.get(id,{})
	if packet.is_empty() or hazard_time>float(packet["expires"]) or not is_instance_valid(packet.get("node")):return {}
	return packet
func tick(dt:float)->void:
	hazard_time+=dt
	clock+=dt
	var scan:bool=clock>=0.08
	if scan:
		clock=0.0
		if awareness and host.auto_hazard:_scan_sources()
	for id in host.agents:
		if host.player_motion!=null and host.player_motion.holds_physical_pose(id):continue
		if host._skate_owns(id) or (host.sandbox!=null and host.sandbox.brain.fatal_motion.has(id)):continue
		if host.taxi_holds.has(id) or host.gta_task_holds.has(id) or (host.fire_system!=null and host.fire_system.active(id)):
			if states.has(id):
				_clear_upright(id,states[id]);_yield_awareness(id,states[id],true)
			continue
		var s:Dictionary=state(id)
		s["retry"]=maxf(0.0,float(s["retry"])-dt)
		s["air_retry"]=maxf(0.0,float(s["air_retry"])-dt)
		s["brace"]=maxf(0.0,float(s["brace"])-dt)
		s["gaze_hold"]=maxf(0.0,float(s["gaze_hold"])-dt)
		if host._native_owns(id) or host.recovery.shot_locked(id) or host.recovery.frozen.has(id) or runtime.is_dead(id) or host.recovery.active(id) or host.recovery.action_states.has(id) or (host.injuries!=null and host.injuries.owns(id)):
			# Never send a stop message over ShotTask or another owner's animation.
			if host.recovery.shot_locked(id) or runtime.is_dead(id):
				_clear_upright(id,s)
				_clear_air_pose(id,s)
				_yield_awareness(id,s,true)
				s["ledge"]={};s["look"]=false;s["brace"]=0.0;s["brace_owned"]=false;s["phase"]="idle"
			else:interrupt(id)
			s["support"]=0.0;continue
		if host.native_walk_aim.has(id) or host.native_following.has(id) or host.recovery.aim_states.has(id) or (host.sandbox!=null and (host.sandbox.brain.player_aiming.has(id) or host.sandbox.brain.actions.has(id) or host.sandbox.brain.restrained.has(id) or host.sandbox.brain.manual_active.has(id) or host.sandbox.brain.emotions.owns(id) or host.sandbox.player_tools.owns(id))):
			_clear_upright(id,s);_yield_awareness(id,s,true);continue
		var f:PackedFloat32Array=runtime.part_frames(id)
		if f.size()!=host.rig.size()*7:
			_clear_upright(id,s);_yield_awareness(id,s,true);continue
		var left:bool=_foot_support(id,f,3) and not runtime.is_severed(id,3)
		var right:bool=_foot_support(id,f,6) and not runtime.is_severed(id,6)
		if native_network:
			_instant_contact_tick(id,s,f,dt,left,right)
		else:
			if _upright_tick(id,s,f,dt):
				_yield_awareness(id,s);continue
			if _air_balance_tick(id,s,f,dt):
				_yield_awareness(id,s);continue
		if host.drag_id==id:
			_clear_air_pose(id,s);_yield_awareness(id,s);s["support"]=0.0;continue
		var vel:Vector3=runtime.velocity(id)
		var feet:bool=left or right
		var pelvis:Vector3=_p(f,0);var up:Vector3=(_p(f,12)-pelvis).normalized()
		var foot_y:float=maxf(_p(f,3).y if left else -1000.0,_p(f,6).y if right else -1000.0)
		var support_center:Vector3=(_p(f,3)+_p(f,6))*0.5 if left and right else (_p(f,3) if left else _p(f,6))
		var projected:Vector3=pelvis+Vector3(vel.x,0.0,vel.z)*0.12
		var horizontal_error:float=Vector2(projected.x-support_center.x,projected.z-support_center.z).length()
		var spread:float=Vector2(_p(f,3).x-_p(f,6).x,_p(f,3).z-_p(f,6).z).length()*0.5 if left and right else 0.0
		var supported:bool=feet and up.y>0.72 and pelvis.y-foot_y>0.42 and absf(vel.y)<1.1 and vel.length()<2.6 and horizontal_error<spread+support_margin and not runtime.is_severed(id,1) and not runtime.is_severed(id,4)
		if feet:s["air"]=0.0
		else:s["air"]=float(s["air"])+dt
		# Capture a genuine settled native BodyBalance stance, not a get-up clip.
		if scan and left and right and up.y>0.88 and vel.length()<0.18 and runtime.is_balancing(id) and not runtime.is_fallen(id) and not s["air_pose"] and not runtime.task_running(id) and float(s["brace"])<=0.0 and s["ledge"].is_empty():
			initial_stances[id]=f.duplicate()
		if supported:
			s["support"]=float(s["support"])+dt
			if float(s["support"])>0.35:s["attempts"]=0
			if runtime.is_balancing(id) and not runtime.is_fallen(id):
				s["rearm_attempted"]=false;s["rebuilt"]=false
		else:
			s["support"]=0.0
			s["rearm_attempted"]=false;s["rebuilt"]=false
		if _ledge_tick(id,s,f,feet,dt):
			_yield_awareness(id,s,true);continue
		if scan and ledge_enabled and (not runtime.has_method("network_lane_weight") or runtime.network_lane_weight(id,8)!=0.0) and (host.extra_flags&16)==0 and not feet and float(s["air"])>0.10 and vel.y<0.4 and int(s["attempts"])<2 and float(s["retry"])<=0.0 and (not runtime.is_severed(id,14) or not runtime.is_severed(id,18)):
			var e:Dictionary=_edge(id,f)
			if not e.is_empty():
				_release_protection(id,s);_release_avoidance(id,s)
				_clear_air_pose(id,s)
				if host.freefall_actors.has(id):
					host.freefall_actors.erase(id);runtime.task(id,"stop");_msg(id,"stopAllBehaviours")
				if not runtime.task_running(id) and _start_ledge(id,s,e):
					_yield_awareness(id,s,true);continue
		var landing_support:bool=feet and up.y>0.72 and pelvis.y-foot_y>0.32 and absf(vel.y)<2.0 and horizontal_error<spread+support_margin+0.12 and not runtime.is_severed(id,1) and not runtime.is_severed(id,4)
		s["landing_support_time"]=float(s.get("landing_support_time",0.0))+dt if landing_support else 0.0
		if (not native_network or not feet) and _air_recovery_tick(id,s,f,vel,up,feet,supported or (s["air_pose"] and landing_support),dt,scan):
			_yield_awareness(id,s,true);continue
		if host.freefall_actors.has(id) or (runtime.task_running(id) and not runtime.is_balancing(id)) or (runtime.is_fallen(id) and not runtime.is_balancing(id)):
			_yield_awareness(id,s,true);continue
		var threat:Dictionary={}
		if scan:
			threat=_threat(f,runtime.part_motion(id),vel,s,id) if awareness and host.auto_hazard and not hazard_sources.is_empty() else {}
			s["threat_live"]=false
			if native_network:
				if host.sdk_native_hazards:native_packets.erase(id)
				else:_queue_native_hazard(id,f,threat)
			elif not threat.is_empty():
				var imminent:bool=(float(threat["time"])<0.45 or float(threat["gap"])<brace_range or (hazard_avoidance and threat["moving"] and float(threat["speed"])>0.65)) and float(threat["closing"])>minf(protect_speed,0.55)
				if host.hazard_brace and (host.extra_flags&128)!=0 and imminent and runtime.is_balancing(id) and not runtime.is_fallen(id):
					s["hazard_node"]=threat["node"];s["hazard_score"]=threat["score"];s["hazard_part"]=threat["part"]
					s["hazard_head"]=bool(threat["head"]) and float(threat["time"])<protect_time
					s["hazard_urgency"]=clampf(0.50+0.30*float(threat["score"]),0.45,1.0)
					s["threat_live"]=true;s["brace"]=0.7;s["brace_owned"]=true
		# No repeated native brace start, no global stop, no forced balance task.
		if native_network:
			if s["brace_owned"]:_release_protection(id,s)
			if s.get("avoid_active",false):_release_avoidance(id,s)
		else:
			if s["brace_owned"]:_protect_body(id,s,f,dt)
			_avoid_tick(id,s,f,threat,feet,scan)
		_gaze_tick(id,s,f,dt,threat,scan)
