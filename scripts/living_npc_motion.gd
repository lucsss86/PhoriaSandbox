extends RefCounted
## Full-body authored Skate locomotion, with native physical interruption.
const Bank=preload("res://scripts/offboard_pose_bank.gd")
const Core=preload("res://scripts/offboard_core.gd")
var bank=Bank.new()
var states:Dictionary={}
var seated_actors:Dictionary={}
var physical_layers:Dictionary={}
var brain
func _init(owner)->void:brain=owner
func forget(id:int)->void:
	seated_actors.erase(id);states.erase(id);physical_layers.erase(id)
func clear()->void:
	seated_actors.clear();states.clear();physical_layers.clear()
func owns(id:int)->bool:
	return states.has(id) and brain.host.recovery.states.get(id,{}).get("kind","")=="living_walk"
func release(id:int,_clear_targets:bool=true)->void:
	if owns(id):brain.host.recovery.cancel(id)
	if states.has(id):states[id]["owned"]=false
func physical_interrupt(id:int)->void:
	if not owns(id) and not seated_actors.has(id):return
	var h=brain.host
	if seated_actors.has(id):seated_actors.erase(id);h.recovery.cancel(id)
	else:release(id)
	h.recovery.native_reaction_hold[id]=.55
	if brain.sandbox.brains.has(id):brain.sandbox.brains[id]["physical_interruption_until"]=brain.time+.65
func moving_contact(id:int,p:Vector3,velocity:Vector3)->bool:
	var h=brain.host
	for prop in h.props:
		if not is_instance_valid(prop) or prop.freeze:continue
		var delta:Vector3=p-prop.global_position
		if delta.length_squared()>49.0:continue
		var relative:Vector3=prop.linear_velocity+prop.angular_velocity.cross(delta)-velocity
		if relative.length_squared()<.35 or delta.dot(relative)<=0.0:continue
		if prop.has_meta("half"):
			var half:Vector3=prop.get_meta("half")+Vector3(.22,.38,.22)
			var volume:=AABB(-half,half*2.0)
			var local:Vector3=prop.to_local(p)
			if volume.has_point(local) or volume.intersects_segment(local,prop.to_local(p-relative*.18))!=null:return true
		var a:Vector3=p;var b:Vector3=p-relative*.15
		var q:=PhysicsRayQueryParameters3D.create(a,b)
		q.hit_from_inside=true
		if h.get_world_3d().direct_space_state.intersect_ray(q).get("collider")==prop:return true
		for y in [-.38,.38]:
			q.from=a+Vector3.UP*y;q.to=b+Vector3.UP*y
			if h.get_world_3d().direct_space_state.intersect_ray(q).get("collider")==prop:return true
	for other in h.agents:
		if other==id:continue
		var at:Vector3=brain.sandbox.sense_center(other);var delta:Vector3=p-at
		if absf(delta.y)>.75 or delta.length_squared()>1.6:continue
		if owns(other) and h.drag_id!=other:continue
		var relative:Vector3=brain.sandbox.sense_velocity(other)-velocity
		if relative.length_squared()<1.1 or delta.dot(relative)<=0.0:continue
		var eta:float=clampf(delta.dot(relative)/relative.length_squared(),0.0,.20)
		if (delta-relative*eta).length()<.53:return true
	return false
func tick(id:int,b:Dictionary,dt:float,profile:Dictionary)->bool:
	var h=brain.host;var rt=h.runtime;var r=h.recovery
	if brain.blocked(id) or brain.actions.has(id) or brain.emotions.owns(id) or brain.restrained.has(id) or rt.is_severed(id,1) or rt.is_severed(id,4) or h.injuries.mobility(id)<=0.0 or r.action_states.has(id) or h.gta_task_holds.has(id) or float(r.native_reaction_hold.get(id,0.0))>0.0:
		release(id);return false
	var query:Callable=h.player_motion.query
	if not owns(id):
		if r.active(id) or rt.is_fallen(id) or not r.feet_supported(id) or rt.velocity(id).length()>3.0 or float(r.cooldown.get(id,0.0))>0.0:return false
		var actual:PackedFloat32Array=rt.part_frames(id)
		if actual.size()!=147:return false
		var hip:Vector3=brain._p(actual,0)
		var core=Core.new();core.yaw=wrapf(r._body_heading(actual)+PI,-PI,PI);core.sandbox_turn=true
		brain._stop_learned(id);h._release_native_authority(id);rt.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0);rt.task(id,"stop");rt.animated(id,1)
		states[id]={"core":core,"feet":Vector3(hip.x,r._floor(actual),hip.z),"pose":actual,"from":actual,"age":0.0,"clip":"","owned":true}
		r.states[id]={"kind":"living_walk","prev":actual}
	var s:Dictionary=states[id];var core=s.core;var feet:Vector3=s.feet
	var ground:Dictionary=query.call(feet+Vector3.UP*0.3,feet-Vector3.UP*0.35,0.0)
	if ground.is_empty() or ground.normal.y<0.55:
		release(id);return false
	feet.y=ground.position.y
	if moving_contact(id,feet+Vector3.UP*.8,core.velocity):
		physical_interrupt(id);return false
	var heading:float=float(b.get("heading",0.0));var stick:Vector2=b.get("move",Vector2.ZERO)
	var wound:float=h.injuries.lasting_wound(id);var mobility:float=h.injuries.mobility(id)
	var running:bool=bool(b.get("run",false)) and not bool(b.get("run_exhausted",false)) and mobility>0.75
	var direction:Vector3=(Vector3(-sin(heading),0,-cos(heading))*stick.y+Vector3(cos(heading),0,-sin(heading))*stick.x).limit_length(1.0)
	direction*=clampf(float(profile.get("gait",1.0))*mobility*lerpf(1.0,0.70,wound)*(1.0 if running else 0.48),0.0,1.0)
	var wall:Dictionary=query.call(feet+Vector3.UP*0.8,feet+Vector3.UP*0.8+direction.normalized()*0.42,0.16) if direction.length_squared()>0.001 else {}
	var backpedal:bool=stick.y< -0.05
	core.combat_facing=backpedal or (stick.length_squared()<0.01 and brain.time<float(b.get("living_expression_until",0.0)))
	var out:Dictionary=core.step(direction,true,ground.normal,running,false,backpedal,false,wrapf(heading+PI,-PI,PI),wall.get("normal",Vector3.ZERO),feet,query,false,false,dt)
	var next:Vector3=feet+Vector3(out.velocity)*dt
	var support:Dictionary=query.call(next+Vector3.UP*0.32,next-Vector3.UP*0.35,0.0)
	if support.is_empty() or support.normal.y<0.55:
		release(id);return false
	next.y=support.position.y
	if not query.call(feet+Vector3.UP*0.85,next+Vector3.UP*0.85,0.14).is_empty():next=feet
	for other in h.agents:
		if other==id:continue
		var at:Vector3=rt.center(other);var delta:=Vector3(at.x-next.x,0,at.z-next.z)
		if absf(at.y-next.y-0.85)<1.2 and delta.length()<0.43 and (next-feet).dot(delta)>0.0:next=feet;break
	s.feet=next
	var clip:String=out.clip
	var pose:PackedFloat32Array=bank.retarget(h.agents[id].rig,clip,float(out.time),bool(out.loop),next,core.yaw)
	if r._wilma(id) and clip.to_lower().contains("idle") and not r.wilma_idle_clip.is_empty():
		var sample:PackedFloat32Array=r._sample_actor(id,"wilma_idle",fposmod(brain.time+float(id)*0.73,6.4)/6.4)
		pose=r._placed(sample,Vector3(next.x,-next.z,next.y+1.0),Quaternion(Vector3.BACK,r._body_heading(pose)-r._body_heading(sample)))
		clip="wilma_idle"
	if pose.size()!=147:release(id);return false
	pose=r._ground_clip(pose,next.y,id)
	if s.clip!=clip:
		s.from=s.pose;s.age=0.0;s.clip=clip
	s.age+=dt
	if float(s.age)<0.23:
		var old:PackedFloat32Array=s.from.duplicate();var shift:Vector3=r._p(pose,0)-r._p(old,0)
		for k in range(21):r._write(old,k,r._p(old,k)+shift,r._q(old,k))
		pose=h.player_motion.blend(old,pose,smoothstep(0.0,0.23,float(s.age)))
		for k in range(1,21):brain.sandbox.player_tools._reattach(pose,pose,h.agents[id].rig,k,true)
		pose=r._ground_clip(pose,next.y,id)
	pose=expressive_pose(id,pose,b,profile,s,dt)
	if wound>0.22 and float(s.get("expression_weight",0.0))<0.35:
		var part:int=int(h.injuries.states.get(id,{}).get("part",-1))
		if part>=0 and part<21:
			var upper:int=18 if part in [13,14,15,16] else 14
			if h.injuries.usable(id,upper+2):
				var chest:Vector3=brain._p(pose,10);var point:Vector3=brain._p(pose,part)
				var base:PackedFloat32Array=pose.duplicate()
				brain._arm_pose(pose,base,upper,chest.lerp(point,0.7),Vector3.DOWN)
				for k in range(upper,upper+3):brain.sandbox.player_tools._reattach(pose,base,h.agents[id].rig,k,true)
			b["wound_motion"]=true
	else:b.erase("wound_motion")
	if not r._apply(id,pose,s.pose,dt):release(id);return false
	s.pose=pose;r.states[id].prev=pose
	return true

# Procedural layers on authored locomotion; pose rotations are reattached to the same rig.
func expressive_pose(id:int,base:PackedFloat32Array,b:Dictionary,profile:Dictionary,s:Dictionary,dt:float)->PackedFloat32Array:
	var h=brain.host;var r=h.recovery;var rig:Array=h.agents[id].rig
	var requested:String=str(b.get("living_expression","")) if brain.time<float(b.get("living_expression_until",0.0)) else ""
	if str(b.get("state",""))=="Hiding":requested="Hide"
	var current:String=str(s.get("expression",""));var w:float=float(s.get("expression_weight",0.0))
	if requested!=current:
		w=move_toward(w,0.0,dt*6.0)
		if w<0.001:current=requested;s["expression_age"]=0.0
	else:w=move_toward(w,1.0 if current!="" else 0.0,dt*4.5)
	s["expression"]=current;s["expression_weight"]=w;s["expression_age"]=float(s.get("expression_age",0.0))+dt
	if w<=0.001 or current=="":return base
	var t:float=s.expression_age;var out:PackedFloat32Array=base.duplicate()
	var heading:float=r._body_heading(base);var front:=Vector3(-sin(heading),0,-cos(heading));var side:Vector3=(brain._p(base,18)-brain._p(base,14)).normalized()
	var express:float=float(profile.get("expressiveness",0.5));var fear:float=float(b.get("fear",0.0))
	var tremor:=Vector3(sin(t*23.0+id),sin(t*29.0+id),cos(t*19.0+id))*0.018*(0.3+fear)*express
	# A brief bilateral knee flex is applied at low speed; this is not a new physical fall controller.
	var crouch:float=0.0
	if current in ["Tremble","Back away","Hide","Give up","Low profile"]:
		crouch=(0.40 if current=="Hide" or current=="Give up" else .18 if current=="Low profile" else 0.12+0.07*sin(t*12.0))*w
	if crouch>0.0 and not bool(s.get("physical",false)):
		var axis:Vector3=brain._native_vec(front.cross(Vector3.UP).normalized())
		for leg in [1,4]:
			out=h.player_motion.subtree(out,leg,Quaternion(axis,-crouch),rig)
			out=h.player_motion.subtree(out,leg+1,Quaternion(axis,crouch*1.8),rig)
			out=h.player_motion.subtree(out,leg+2,Quaternion(axis,-crouch*0.8),rig)
		out=r._ground_clip(out,float(s.feet.y))
	var head:Vector3=brain._p(out,12);var chest:Vector3=brain._p(out,10)
	var left:Vector3=brain._p(out,16);var right:Vector3=brain._p(out,20)
	var use_left:=true;var use_right:=true
	match current:
		"Hands mouth":left=head+front*.11-side*.06-Vector3.UP*.10;right=head+front*.11+side*.06-Vector3.UP*.10
		"Hands head":left=head-side*.13+Vector3.UP*.06;right=head+side*.13+Vector3.UP*.06
		"Hands up","Back away","Give up":left=head-side*.34+Vector3.UP*.08+front*.10;right=head+side*.34+Vector3.UP*.08+front*.10
		"Tremble":left=chest-side*.16+front*.24;right=chest+side*.16+front*.24
		"Cross arms":left=chest+side*.19+front*.12;right=chest-side*.19+front*.17
		"Hide":left=head-side*.15+front*.13;right=head+side*.15+front*.13
		"Wave","Gesture","Reassure":use_left=false;right=head+side*.24+Vector3.UP*(.04+.10*sin(t*5.0))+front*.11
		"Shock","Shrug":left=chest-side*.28+front*.20;right=chest+side*.28+front*.20
		"Celebrate":left=head-side*.25+Vector3.UP*.17;right=head+side*.25+Vector3.UP*.17
		"Worried":left=chest+front*.19;right=head+front*.10+side*.10-Vector3.UP*.12
		"Shake head","Nod":use_left=false;use_right=false
		_:use_left=false;use_right=false
	var input:PackedFloat32Array=out.duplicate()
	for upper in [14,18]:
		if (upper==14 and not use_left) or (upper==18 and not use_right) or h.runtime.is_severed(id,upper):continue
		var goal:Vector3=left if upper==14 else right
		brain._arm_pose(out,input,upper,goal+tremor,(-side if upper==14 else side)-Vector3.UP)
		for k in range(upper,upper+3):
			var q:Quaternion=r._q(input,k).slerp(r._q(out,k),w)
			r._write(out,k,r._p(out,k),q);brain.sandbox.player_tools._reattach(out,input,rig,k,true)
	if current in ["Shake head","Nod","Shock","Tremble","Hands mouth"]:
		var axis:Vector3=Vector3(0,0,1) if current=="Shake head" else brain._native_vec(side)
		var angle:float=sin(t*7.0)*.20 if current in ["Shake head","Nod"] else sin(t*19.0)*.025
		out=h.player_motion.subtree(out,12,Quaternion(axis,angle*w),rig)
	return out

func begin_seat(id:int,seat:Dictionary)->bool:
	var h=brain.host;var r=h.recovery;var rt=h.runtime
	if owns(id):release(id)
	if seated_actors.has(id) or brain.blocked(id) or not r.feet_supported(id) or h.injuries.lasting_wound(id)>0.18:return false
	var actual:PackedFloat32Array=rt.part_frames(id)
	if actual.size()!=147:return false
	var facing:Vector3=seat.get("facing",Vector3.BACK)
	var yaw:float=atan2(facing.x,facing.z)
	var pose:PackedFloat32Array=bank.retarget(h.agents[id].rig,"NB_STAND_0_CYC",0.0,true,seat.approach,yaw)
	if pose.size()!=147:return false
	var rig:Array=h.agents[id].rig
	# Orient thigh and shin from the actual retargeted axes instead of assuming an axis/sign.
	for leg in [1,4]:
		var thigh:Vector3=(brain._p(pose,leg+1)-brain._p(pose,leg)).normalized()
		pose=h.player_motion.subtree(pose,leg,Quaternion(brain._native_vec(thigh),brain._native_vec((facing-Vector3.UP*.12).normalized())),rig)
		var shin:Vector3=(brain._p(pose,leg+2)-brain._p(pose,leg+1)).normalized()
		pose=h.player_motion.subtree(pose,leg+1,Quaternion(brain._native_vec(shin),brain._native_vec(Vector3.DOWN)),rig)
		# Keep foot orientation from the standing clip.
		var stand:PackedFloat32Array=bank.retarget(rig,"NB_STAND_0_CYC",0.0,true,seat.approach,yaw)
		r._write(pose,leg+2,r._p(pose,leg+2),r._q(stand,leg+2))
		brain.sandbox.player_tools._reattach(pose,stand,rig,leg+2,true)
	var anchor:Vector3=seat.seat+Vector3.UP*.13
	var shift:Vector3=brain._native_vec(anchor)-r._p(pose,0)
	for k in range(21):r._write(pose,k,r._p(pose,k)+shift,r._q(pose,k))
	var base:PackedFloat32Array=pose.duplicate()
	for upper in [14,18]:
		var leg:int=1 if upper==14 else 4
		brain._arm_pose(pose,base,upper,brain._p(base,leg+1)-facing*.10+Vector3.UP*.10,Vector3.DOWN)
		for k in range(upper,upper+3):brain.sandbox.player_tools._reattach(pose,base,rig,k,true)
	brain._stop_learned(id);release(id);rt.walk(id,0.0,0.0,PI);rt.task(id,"stop");rt.animated(id,1)
	r.states[id]={"kind":"living_seat","prev":actual}
	seated_actors[id]={"from":actual,"to":pose,"prev":actual,"age":0.0,"until":brain.time+brain.rng.randf_range(5.0,10.0),"standing":false,"approach":seat.approach,"yaw":yaw}
	return true
func seat_tick(id:int,dt:float)->bool:
	if not seated_actors.has(id):return false
	var h=brain.host;var r=h.recovery;var d:Dictionary=seated_actors[id]
	if moving_contact(id,h.runtime.center(id),Vector3.ZERO):physical_interrupt(id);return false
	if not brain.sandbox._alive(id) or r.states.get(id,{}).get("kind","")!="living_seat" or h.drag_id==id or r.shot_locked(id):
		seated_actors.erase(id)
		if r.states.get(id,{}).get("kind","")=="living_seat":r.cancel(id)
		return false
	var b:Dictionary=brain.sandbox.brains[id];var threat:Dictionary=b.get("living_sound",{})
	if brain.time>=float(d.until) or brain.time<float(threat.get("until",0.0)) or not brain.sandbox.ai_enabled:
		if not d.standing:
			var stand:PackedFloat32Array=bank.retarget(h.agents[id].rig,"NB_STAND_0_CYC",0.0,true,d.approach,float(d.yaw))
			if stand.size()!=147:r.cancel(id);seated_actors.erase(id);return false
			stand=r._ground_clip(stand,float(Vector3(d.approach).y))
			d.standing=true;d.age=0.0;d.from=d.prev;d.to=stand
	d.age+=dt
	var blend:float=smoothstep(0.0,0.85,float(d.age))
	var pose:PackedFloat32Array=d.from.duplicate()
	for k in range(21):r._write(pose,k,r._p(d.from,k).lerp(r._p(d.to,k),blend),r._q(d.from,k).slerp(r._q(d.to,k),blend))
	for k in range(1,21):brain.sandbox.player_tools._reattach(pose,pose,h.agents[id].rig,k,true)
	if not r._apply(id,pose,d.prev,dt):r.cancel(id);seated_actors.erase(id);return false
	d.prev=pose;r.states[id].prev=pose;b.move=Vector2.ZERO;b.run=false;b.state="Standing up" if d.standing else "Sitting on bench"
	if d.standing and blend>=0.999:
		r._fresh(id,pose,PackedFloat32Array(),0.0);r.states.erase(id);seated_actors.erase(id)
		if brain.living.has(id):brain.living.profiles[id].erase("bench");brain.living.profiles[id]["next_bench"]=brain.time+20.0
	return true

# Physical Player-style NPC overlay: native bodyBalance owns all root motion;
# imported pose targets only drive joints, never animation_pose/animated(1).
func clear_physical(id:int,write:bool=true)->void:
	if not physical_layers.has(id):return
	var h=brain.host
	if write and h.agents.has(id) and not brain.blocked(id) and not brain.actions.has(id) and not brain.emotions.owns(id):
		h.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		h.agents[id].erase("crouch_height")
	physical_layers.erase(id)
func physical_tick(id:int,b:Dictionary,dt:float,profile:Dictionary)->void:
	var h=brain.host;var rt=h.runtime
	if brain.blocked(id) or brain.actions.has(id) or brain.emotions.owns(id) or brain.restrained.has(id) or h.recovery.active(id) or float(h.recovery.native_reaction_hold.get(id,0.0))>0.0 or brain.time<float(b.get("physical_interruption_until",0.0)):
		clear_physical(id,false);return
	var f:PackedFloat32Array=rt.part_frames(id)
	if f.size()!=147:return
	if moving_contact(id,rt.center(id),rt.velocity(id)):
		clear_physical(id);h.recovery.native_reaction_hold[id]=.55;b["physical_interruption_until"]=brain.time+.65;rt.walk(id,0.0,0.0,0.0);return
	var s:Dictionary=physical_layers.get(id,{"physical":true,"expression_weight":0.0,"expression":"","expression_age":0.0,"feet":Vector3.ZERO,"phase":0.0,"owned":false})
	physical_layers[id]=s
	var heading:float=float(b.get("heading",h.recovery._body_heading(f)))
	var stick:Vector2=b.get("move",Vector2.ZERO)
	var express:bool=brain.time<float(b.get("living_expression_until",0.0)) or str(b.get("state",""))=="Hiding" or float(s.expression_weight)>0.001
	var wound:float=h.injuries.lasting_wound(id)
	var moving:bool=stick.length()>.12
	var out:PackedFloat32Array=f.duplicate()
	var arm_weight:float=0.0;var leg_weight:float=0.0
	if moving and rt.is_balancing(id):
		# Relative Skate rotations, deliberately low weight: native stepping stays in charge.
		var core=Core.new() if not s.has("core") else s.core
		s["core"]=core
		core.yaw=wrapf(h.recovery._body_heading(f)+PI,-PI,PI)
		var direction:=Vector3(-sin(heading),0,-cos(heading))*stick.y+Vector3(cos(heading),0,-sin(heading))*stick.x
		var floor:Vector3=brain._p(f,0);floor.y=minf(brain._p(f,3).y,brain._p(f,6).y)
		var result:Dictionary=core.step(direction,true,Vector3.UP,bool(b.get("run",false)),false,stick.y<0.0,false,core.yaw,Vector3.ZERO,floor,h.player_motion.query,false,false,dt)
		var pose:PackedFloat32Array=bank.retarget(h.agents[id].rig,result.clip,float(result.time),bool(result.loop),floor,core.yaw)
		if pose.size()==147:
			# Transfer only parent-relative rotations to the real current root.
			for k in range(1,21):
				var parent:int=int(h.agents[id].rig[k].parent)
				if parent<0:continue
				var q:Quaternion=h.recovery._q(out,parent)*h.recovery._q(pose,parent).inverse()*h.recovery._q(pose,k)
				h.recovery._write(out,k,h.recovery._p(out,k),h.recovery._q(f,k).slerp(q.normalized(),.35))
			arm_weight=.28;leg_weight=.16;s["clip"]=result.clip
	if express:
		out=expressive_pose(id,out,b,profile,s,dt)
		arm_weight=maxf(arm_weight,.85*float(s.expression_weight))
		if str(s.expression) in ["Hide","Low profile"] and not moving:
			brain.sandbox.player_tools.crouch_pose(id,out,f,.65*float(s.expression_weight),dt);leg_weight=.26*float(s.expression_weight)
	elif wound>.22:
		var part:int=int(h.injuries.states.get(id,{}).get("part",-1))
		if part>=0 and part<21:
			var upper:int=18 if part in [13,14,15,16] else 14
			if h.injuries.usable(id,upper+2):
				brain._arm_pose(out,f,upper,brain._p(f,10).lerp(brain._p(f,part),.7),Vector3.DOWN);arm_weight=.66;b["wound_motion"]=true
	else:b.erase("wound_motion")
	if not moving and not express and wound<=.22 and h.recovery._wilma(id):
		var idle:PackedFloat32Array=h.recovery.wilma_idle_target(id,f,brain.time+float(id)*0.73)
		if idle.size()==147 and rt.follow_arms(id,idle,.72)>=0:
			s.owned=false # The native hazard layer must remain enabled during idle.
			return
	if arm_weight>0.001 or leg_weight>0.001:
		if express and leg_weight<=.001:
			brain.gesture_drive(id,out,arm_weight)
		elif express:brain.gesture_drive(id,out,arm_weight,leg_weight)
		else:rt.stable_pose(id,out,arm_weight,leg_weight,0.0)
		s.owned=true
	elif bool(s.owned):
		rt.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0);s.owned=false;h.agents[id].erase("crouch_height")
