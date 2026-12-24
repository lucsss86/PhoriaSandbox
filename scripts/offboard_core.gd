extends RefCounted
## Board-free Godot port of the supplied C++ Offboard core. Host feet and sweep are authoritative.
const DT:float=1.0/60.0
const MotionGraph=preload("res://scripts/offboard_motion_graph.gd")
var graph=MotionGraph.new()
var air_refresh:=0.0
var air_progress:=0.0
var air_from_run:=false
var air_landing_possible:=false
var landing_into_run:=false
var blend_override:float=-1.0
var curves:Dictionary={}
var clips:Dictionary={}
var velocity:=Vector3.ZERO
var slide:=Vector3.ZERO
var yaw:=0.0
var turn:=0.0
var speed:=0.0
var phase:=0.0
var clock:=0.0
var air_time:=0.0
var sprint_time:=0.0
var grace:=0.0
var mode:="Stand"
var previous:="Stand"
var transition:=""
var transition_time:=0.0
var ledge:Dictionary={}
var catch_start:=Vector3.ZERO
var climb_time:=0.0
var cooldown:=0.0
var reach:=0.0
var centered:=false
var jump_clip:="JNB_STAND_0_TO_BIG_GRND_0"
var land_clip:="NB_LAND_BIG_GRND_0_INTO_STAND"
var jump_land:Dictionary={}
var predicted_air:=0.85
var air_anim_time:=0.0
var landing_time:=0.0
var ground_thin:=false
var surface_stairs:=false
var stairs_down:=false
var stop_from:=""
var stop_phase:=0.0
var transition_target:="Stand"
var ground_graph:Dictionary={}
var stand_intent_time:=0.0
var jump_height:=0.9
var jump_scalar:=0.8
func _init()->void:
	var t=JSON.parse_string(FileAccess.get_file_as_string("res://assets/offboard/tuning.json"))
	if t is Dictionary:curves=t
	var b=JSON.parse_string(FileAccess.get_file_as_string("res://assets/offboard/index.json"))
	if b is Dictionary:clips=b.get("clips",{})
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/offboard/jump_land_map.json"))
	if m is Dictionary:jump_land=m
	var g:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/offboard/ground_graph.json"))
	if g is Dictionary:ground_graph=g
	if curves.has("jump_height"):jump_height=float(curves["jump_height"]["values"][0])
	if curves.has("jump_scalar"):jump_scalar=float(curves["jump_scalar"]["values"][0])
func curve(name:String,x:float)->float:
	var v:Array=curves[name]["values"]
	var n:int=(v.size()-4)/2
	if x<v[4]:return float(v[4+n])
	for i in range(1,n):
		if x<float(v[4+i]):
			var a:float=v[3+i];var b:float=v[4+i]
			return lerpf(float(v[3+n+i]),float(v[4+n+i]),(x-a)/(b-a)) if b>a else float(v[4+n+i])
	return float(v[-1])
func horizontal(v:Vector3)->Vector3:return Vector3(v.x,0,v.z)
func duration(name:String)->float:
	var c:Dictionary=clips.get(name,{})
	return maxf(0.001,float(c.get("frames",2)-1)/float(c.get("fps",60)))
func travel(name:String)->float:
	var a:Array=clips.get(name,{}).get("loop_translation",[0,0,0]);return Vector2(a[0],a[2]).length()
func gait()->String:
	var w:float=travel("NB_WALK_FWD_CYC")/duration("NB_WALK_FWD_CYC")
	var r:float=travel("NB_RUN_FWD_CYC")/duration("NB_RUN_FWD_CYC")
	var s:float=travel("NB_SPRINT_FWD_CYC")/duration("NB_SPRINT_FWD_CYC")
	return "Stand" if speed<=0.01 else "Walk" if speed<=(w+r)*0.5 else "Run" if speed<=(r+s)*0.5 else "Sprint"
func predict_air(feet:Vector3,query:Callable)->Dictionary:
	var probe:Vector3=feet;var v:Vector3=velocity;var elapsed:=0.0
	for i in range(75):
		var h:float=DT*2.0
		var next:Vector3=probe+v*h+Vector3.DOWN*4.9*h*h
		v.y-=9.8*h;elapsed+=h
		if horizontal(next-probe).length_squared()>0.000001:
			var wall:Dictionary=query.call(probe+Vector3.UP*0.8,next+Vector3.UP*0.8,0.0)
			if not wall.is_empty() and absf(wall.normal.y)<0.5:
				return {"found":false,"wall":true,"time":maxf(0.05,elapsed),"delta":probe-feet}
		if v.y<0.0:
			var hit:Dictionary=query.call(probe+Vector3.UP*0.015,next-Vector3.UP*0.015,0.0)
			if not hit.is_empty() and hit.normal.y>0.5:
				return {"found":true,"wall":false,"time":maxf(0.05,elapsed),"delta":hit.position-feet}
		probe=next
	return {"found":false,"wall":false,"time":elapsed,"delta":probe-feet}
func choose_air(prediction:Dictionary,moving:bool)->String:
	# SS_NB_JUMP_* type-11 source weights and candidate vectors, not guessed height bins.
	if not prediction.found:return "JNB_STAND_0_TO_BIG_GRND_0"
	var delta:Vector3=prediction.delta
	delta=delta.rotated(Vector3.UP,-yaw).limit_length(2.0)
	var inputs:Dictionary={"CADENCESTARTPERCENT":phase,"ANIMTIME":prediction.time,"ANIMTRANSX":delta.x,"ANIMTRANSY":delta.y,"ANIMTRANSZ":delta.z}
	var selected:String=graph.select("SS_NB_JUMP_RUN_INTO" if moving else "SS_NB_JUMP_STAND_0_INTO",inputs)
	return selected if clips.has(selected) else "JNB_RUN_FWD_0_TO_BIG_FWD_25" if moving else "JNB_STAND_0_TO_BIG_GRND_0"
func begin_air(feet:Vector3,query:Callable,moving:bool)->void:
	mode="Air";air_time=0.0;air_anim_time=0.0;air_progress=0.0;air_refresh=0.18;transition="";stop_from=""
	var prediction:Dictionary=predict_air(feet,query)
	predicted_air=maxf(0.05,prediction.time)
	air_landing_possible=prediction.found;air_from_run=moving and prediction.found
	jump_clip=choose_air(prediction,moving)
	land_clip=str(jump_land.get(jump_clip,"NB_LAND_BIG_GRND_0_INTO_STAND"))
	previous="Stand"
func begin_land()->void:
	mode="Land";landing_time=0.0;velocity.y=0.0;transition=""
	landing_into_run=land_clip.ends_with("INTO_RUN_FWD")
	if ground_thin and not landing_into_run and clips.has("NB_LAND_THIN_INTO_STAND_0_THIN"):land_clip="NB_LAND_THIN_INTO_STAND_0_THIN"
	if not clips.has(land_clip):land_clip="NB_LAND_BIG_GRND_0_INTO_STAND"
func finish_transition(clip:String)->void:
	phase=fposmod(graph.attr(clip,"CADENCEENDPERCENT",1.0,phase),1.0)
func landing_output()->Dictionary:
	return {"clip":land_clip,"time":landing_time,"loop":false}
var sandbox_turn:=false
var combat_facing:=false
var aim_pivot_active:bool=false
func step(direction:Vector3,grounded:bool,normal:Vector3,sprint:bool,jump:bool,reverse:bool,armed:bool,view_yaw:float,wall:Vector3,feet:Vector3,query:Callable,climb:bool,release:bool,step_dt:float=DT)->Dictionary:
	blend_override=-1.0
	clock+=step_dt;cooldown=maxf(0,cooldown-step_dt)
	var f:=Vector3(sin(yaw),0,cos(yaw));var mag:float=minf(1,direction.length());var d:Vector3=direction.normalized() if mag>0.001 else f
	if not ledge.is_empty():
		if release or armed or not clear_ledge(query,ledge):
			ledge.clear();velocity=Vector3.ZERO;reach=0.0;begin_air(feet,query,false);cooldown=0.3
		else:
			climb_time+=step_dt
			var anchor:Vector3=ledge.anchor;var forward:Vector3=ledge.forward
			var landing:Vector3=ledge.landing;var palms:Array=ledge.palms
			var hang:Vector3=anchor-forward*0.40-Vector3.UP*1.60
			var support:Dictionary=query.call(hang+Vector3.UP*0.45,hang-Vector3.UP*0.10,0.0)
			if not support.is_empty() and Vector3(support.normal).y>0.65:hang.y=maxf(hang.y,float(support.position.y)+0.015)
			var target:=hang;var weight:=1.0
			var stage:String=mode;var progress:float=0.0;var elapsed:float=climb_time
			yaw=atan2(forward.x,forward.z)
			match stage:
				"Catch":
					var time:float=clampf(0.25+catch_start.distance_to(hang)*0.19,0.30,0.58)
					progress=clampf(climb_time/time,0.0,1.0)
					target=catch_start.lerp(hang,smoothstep(0.0,1.0,progress))
					weight=smoothstep(0.0,0.58,progress)
					if progress>=1.0:mode="Hang";climb_time=0.0
				"Hang":
					progress=1.0
					if climb or jump:mode="Mantle";climb_time=0.0
				"Mantle":
					progress=clampf(climb_time/1.22,0.0,1.0)
					# Load the arms, raise the body outside the edge, then shift over the top.
					var raised:Vector3=anchor-forward*0.40+Vector3.UP*0.015
					target=hang.lerp(raised,smoothstep(0.03,0.62,progress))
					target=target.lerp(landing,smoothstep(0.62,0.98,progress))
					weight=1.0-smoothstep(0.62,0.88,progress)
					if progress>=1.0:mode="Settle";climb_time=0.0
				"Settle":
					progress=clampf(climb_time/0.34,0.0,1.0)
					target=landing;weight=0.0
					if progress>=1.0:mode="Stand";ledge.clear();cooldown=0.3;previous="Stand";transition="";speed=0.0
			velocity=Vector3.ZERO
			# The host uses a dedicated full-body parkour pose layer, not a frozen jump.
			return {"mode":stage,"velocity":velocity,"clip":"NB_STAND_0_CYC","time":0.0,"loop":false,"root":target,"palms":palms,"hand_weight":weight,"attached":true,"parkour_phase":progress,"parkour_age":elapsed,"parkour_anchor":anchor,"parkour_forward":forward,"parkour_landing":landing}
	stand_intent_time=stand_intent_time+step_dt if mag>0.01 else 0.0
	var face:Vector3=-d if reverse else d
	var a:float=f.signed_angle_to(face,Vector3.UP)
	var n:float=1-absf(a)/PI
	var steering:float=curve("stick_turn",n)*mag*signf(a)
	var magnitude:float=curve("stick_move",n)*mag
	if armed or combat_facing:magnitude=mag
	grace=0.3 if sprint else grace-step_dt
	sprint_time=clampf(sprint_time+(step_dt if grace>0 else -step_dt),0,4)
	var blend:float=curve("sprint_blend",sprint_time) if grace>0 and not reverse else 0.0
	var desired:float=lerpf(curve("normal",magnitude),curve("sprint",magnitude),blend)
	if reverse:desired=minf(desired,3.0)
	var down:Vector3=Vector3.DOWN-normal*Vector3.DOWN.dot(normal)
	var accel:Vector3=(down*9.8*curve("slide_slope",clampf(-down.y,0,1))*curve("slide_speed",velocity.dot(-down.normalized()))).limit_length(5)
	slide=slide.lerp(accel,1.0-pow(0.95,step_dt/DT))
	if accel.length_squared()<0.01:slide*=pow(0.9,step_dt/DT)
	if wall.length_squared()>0.1 and desired>0:
		var opposite:Vector3=-wall;var angle:float=opposite.signed_angle_to(d,Vector3.UP);var front:float=opposite.signed_angle_to(f,Vector3.UP)
		centered=absf(angle)<deg_to_rad(55 if centered else 25)
		if absf(front)<PI*0.5:
			var correction:float=clampf(-front/PI if centered else (-front*2/PI+(-1 if angle<=0 else 1))*0.5,-1,1)
			if steering*correction<0 or absf(correction)>absf(steering):steering=correction
			if centered:desired=0
	else:
		centered=false
		if not armed and slide.length_squared()>0.01:
			var slide_dir:Vector3=(slide-normal*slide.dot(normal)).normalized()
			var face_dir:Vector3=(f-normal*f.dot(normal)).normalized()
			var sl:float=slide_dir.signed_angle_to(face_dir,normal)
			var sign_value:float=1.0 if sl>=0 else -1.0
			desired*=1-absf(steering)
			if steering*sign_value>0:steering*=clampf((PI/4-sl*sign_value)/(PI/4),0,1)
			steering=clampf(steering-curve("slide_steering",absf(sl)/PI)*sign_value,-1,1)
			if absf(sl)<PI/2:desired+=slide.length()
	var projected:Vector3=(f-normal*f.dot(normal)).normalized()
	var slope:float=rad_to_deg(asin(clampf(projected.y,-1,1)))
	if mode!="Air" and not grounded:begin_air(feet,query,horizontal(velocity).length()>=3.0)
	if mode!="Air" and jump and grounded:
		var planar:Vector3=velocity-normal*velocity.dot(normal)
		planar+=f*maxf(0,-planar.dot(f))
		if planar.length_squared()<1:planar=(planar+direction).limit_length(1)
		velocity=(planar*jump_scalar+normal*maxf(0,normal.y*sqrt(jump_height*19.6))).rotated(normal,clampf(clampf(curve("turn",speed)*steering*PI/180,turn-1.7453293,turn+1.7453293)*0.4,-0.2617994,0.2617994));begin_air(feet,query,horizontal(planar).length()>=3.0)
	if mode=="Air":
		if grounded and not jump and velocity.y<=0:
			begin_land()
		else:
			velocity.y-=9.8*step_dt;air_time+=step_dt;air_refresh-=step_dt
			# MatchAirTime: refresh trajectory on a bounded cadence, never rewind the playback.
			if air_refresh<=0.0:
				var prediction:Dictionary=predict_air(feet,query)
				if prediction.found:
					predicted_air=air_time+prediction.time;air_landing_possible=true
				air_refresh=0.18
				if air_from_run and horizontal(velocity).dot(f)<0.0:
					air_from_run=false;jump_clip=choose_air(prediction,false);land_clip=str(jump_land.get(jump_clip,"NB_LAND_BIG_GRND_0_INTO_STAND"));blend_override=0.1
			air_progress=maxf(air_progress,clampf(air_time/maxf(0.05,predicted_air),0.0,1.0))
			air_anim_time=duration(jump_clip)*air_progress
	if mode!="Air":
		var target:Vector3=projected*desired*curve("slope_scalar",slope)
		if armed or combat_facing:
			var requested:float=atan2(face.x,face.z)
			var limited:float=view_yaw+clampf(wrapf(requested-view_yaw,-PI,PI),-PI/4,PI/4)
			if armed and sandbox_turn:
				var aim_error:float=wrapf(view_yaw-yaw,-PI,PI)
				if absf(aim_error)>deg_to_rad(40.0):aim_pivot_active=true
				elif absf(aim_error)<deg_to_rad(14.0):aim_pivot_active=false
				if aim_pivot_active:
					var body_delta:float=aim_error-signf(aim_error)*deg_to_rad(12.0)
					yaw=wrapf(yaw+clampf(body_delta,-step_dt*3.5,step_dt*3.5),-PI,PI)
			else:
				aim_pivot_active=false
				yaw=lerp_angle(yaw,limited if mag>0.01 else (yaw if combat_facing else view_yaw),1.0-pow(0.68 if sandbox_turn else 0.85,step_dt/DT))
			target=d*desired*curve("slope_scalar",slope) if mag>0.01 else Vector3.ZERO
		else:
			aim_pivot_active=false
			var delta:float=deg_to_rad(curve("turn_delta",speed))*step_dt/DT
			turn+=clampf(deg_to_rad(curve("turn",speed))*steering-turn,-delta,delta)
			if mag>0.01 and wall.length_squared()<0.1 and slide.length()<0.7:
				var wanted:float=atan2(face.x,face.z)
				var error:float=wrapf(wanted-yaw,-PI,PI)
				yaw=wrapf(yaw+clampf(error,-step_dt*(9.0 if sandbox_turn else 5.5),step_dt*(9.0 if sandbox_turn else 5.5)),-PI,PI)
				var heading:=Vector3(sin(yaw),0,cos(yaw))
				var slope_direction:Vector3=(heading-normal*heading.dot(normal)).normalized()
				target=slope_direction*desired*curve("slope_scalar",slope)
			else:yaw=wrapf(yaw+turn*step_dt,-PI,PI)
		velocity=velocity.move_toward(target,12.0*step_dt)
		if wall.length_squared()>0.1 and velocity.dot(wall)<0:velocity-=wall*velocity.dot(wall)
		speed=velocity.length()
		if mode=="Land":
			landing_time+=step_dt
			var progress:float=clampf(landing_time/duration(land_clip),0.0,1.0)
			# Original IntoStand / IntoRun CanBranch rules and WillExpire(0.1).
			if not landing_into_run and ground_thin and landing_time<=0.2 and land_clip!="NB_LAND_THIN_INTO_STAND_0_THIN":
				land_clip="NB_LAND_THIN_INTO_STAND_0_THIN";landing_time=progress*duration(land_clip)
			if duration(land_clip)-landing_time<=0.1 or graph.branch(land_clip,progress) and (mag<=0.01 if landing_into_run else mag>0.2):
				finish_transition(land_clip);mode=gait();previous=mode;blend_override=0.1
		else:mode=gait()
	var out:Dictionary={"mode":mode,"velocity":velocity,"attached":false,"palms":[],"hand_weight":0.0}
	if not armed and cooldown<=0 and (mag>0.2 or climb) and (mode=="Air" or climb):
		var found:Dictionary=find_ledge(query,feet,d)
		if not found.is_empty():
			var sep:Vector3=found.anchor-feet;var dist:float=horizontal(sep).length()
			var valid:bool=sep.y>0.35 and sep.y<2.75 and dist<2.7 and d.dot(found.forward)>0.65 and sep.dot(found.forward)>0.0 and velocity.dot(found.forward)>=-0.3
			reach=lerpf(reach,smoothstep(0,1,(2.6-dist)/1.8) if valid else 0.0,1-exp(-step_dt/0.1))
			out.palms=found.palms;out.hand_weight=reach*0.75
			if valid and (mode=="Air" and reach>=0.9 and dist<0.8 and sep.y<2.0 or climb and dist<0.85):ledge=found;catch_start=feet;mode="Catch";climb_time=0
		else:reach*=exp(-step_dt/0.1)
	else:reach*=exp(-step_dt/0.1)
	var clip:="NB_STAND_0_CYC";var t:=clock;var loop:=true
	if mode in ["Air","Catch"]:
		clip=jump_clip;t=air_anim_time;loop=false;transition="";previous="Stand"
	elif mode=="Land":
		clip=land_clip;t=minf(landing_time,duration(land_clip));loop=false;transition=""
	else:
		if mag<=0.01 and stop_from.is_empty() and (transition.is_empty() or transition_target!="Stand") and previous in ["Walk","Run","Sprint"]:
			stop_from=previous;stop_phase=phase
		elif mag>0.2:stop_from=""
		if mode!="Stand":
			var prefix:String="NB_"+mode.to_upper()+"_FWD"
			clip=prefix+"_CYC"
			var slope_class:="Flat"
			if surface_stairs:slope_class=("StairDn" if stairs_down else "StairUp")+("Steep" if absf(slope)>30 else "Shallow")
			elif absf(slope)>=7.5:slope_class=("RampDn" if slope<0 else "RampUp")+("Steep" if absf(slope)>30 else "Shallow")
			var candidate:String=str(ground_graph.get("thin",{}).get(mode,clip)) if ground_thin else str(ground_graph.get("cycles",{}).get(mode+"_"+slope_class,clip))
			if clips.has(candidate):clip=candidate
			phase=fposmod(phase+speed/maxf(travel(clip),0.01)*step_dt,1.0);t=(1.0-phase if reverse else phase)*duration(clip)
		else:
			phase=0
			if ground_thin:clip="NB_STAND_0_THIN_CYC"
		# Enter IntoStand on released intent rather than waiting until velocity is zero.
		if mag<=0.01 and not reverse and transition_target!="Stand" and not transition.is_empty():transition=""
		if mag<=0.01 and not reverse and transition.is_empty() and not stop_from.is_empty():
			var family:Dictionary=ground_graph.get("stops",{}).get(stop_from,{})
			var selection:String=str(family.get("NORM_ANIM",""))
			if ground_thin:selection=str(family.get("THIN_ANIM",selection))
			elif stop_from in ["Walk","Run"]:
				var blocked:bool=wall.length_squared()>0.1
				var definition:Dictionary=graph.spaces.get(selection,{})
				for candidate in definition.get("candidates",[]):
					var dist:float=maxf(0.25,travel(candidate.clip))
					if not query.call(feet+Vector3.UP*0.8,feet+Vector3.UP*0.8+f*dist,0.16).is_empty():blocked=true
				if blocked:selection=str(family.get("ABRUPT_ANIM",selection))
			transition=graph.select(selection,{"CADENCESTARTPERCENT":stop_phase});transition_target="Stand";transition_time=0.0;stop_from=""
		elif previous=="Stand" and mode!="Stand" and stand_intent_time>=0.06 and mag>0.01:
			transition_target="Sprint" if sprint and mag>0.5 else "Run" if mag>0.5 else "Walk"
			transition=str(ground_graph.get("starts",{}).get(transition_target,{}).get("Thin" if ground_thin else "Normal",""));transition_time=0.0
		if previous!="Stand" or stand_intent_time>=0.06 or mode=="Stand":previous=mode
		# OutOfStand permits early walk->run->sprint switches in the authored 0.2 s window.
		if not transition.is_empty() and transition_target!="Stand" and transition_time<=0.2:
			var wanted:String="Sprint" if sprint and mag>0.5 else "Run" if mag>0.5 else "Walk"
			if wanted!=transition_target and (wanted=="Sprint" or transition_target=="Walk" and wanted=="Run"):
				var next_start:String=str(ground_graph.get("starts",{}).get(wanted,{}).get("Thin" if ground_thin else "Normal",""))
				if clips.has(next_start):transition=next_start;transition_target=wanted;transition_time=0.0
		if transition_target=="Stand" and mag>0.2:
			if clips.has(transition) and duration(transition)-transition_time<=0.5:
				transition_target="Sprint" if sprint and mag>0.5 else "Run" if mag>0.5 else "Walk"
				transition=str(ground_graph.get("starts",{}).get(transition_target,{}).get("Thin" if ground_thin else "Normal",""));transition_time=0.0
			else:transition=""
		if transition_target!="Stand" and mag<=0.01:transition=""
		if not reverse and clips.has(transition) and transition_time<duration(transition)-(0.0 if transition_target=="Stand" else 0.1):
			clip=transition;t=transition_time;transition_time+=step_dt;loop=false
		else:
			if clips.has(transition):
				finish_transition(transition);blend_override=0.1
				if transition_target=="Stand" and mag<=0.01:velocity=Vector3.ZERO;speed=0.0;mode="Stand";previous="Stand";clip="NB_STAND_0_THIN_CYC" if ground_thin else "NB_STAND_0_CYC";t=clock;out.velocity=velocity
			transition=""
	# Apply the decoded horizontal trajectory for bare-handed starts, stops and landings.
	# Godot remains the collision authority; never apply authored vertical trajectory twice.
	if not armed and not loop and mode not in ["Air","Catch"] and graph.trajectories.has(clip):
		var delta:Vector3=graph.root_delta(clip,t,step_dt).rotated(Vector3.UP,yaw)
		var authored:Vector3=(delta/maxf(step_dt,0.0001)).limit_length(10.0)
		if wall.length_squared()>0.1 and authored.dot(wall)<0.0:authored-=wall*authored.dot(wall)
		velocity=authored;speed=velocity.length();out.velocity=velocity
	out.clip=clip;out.time=t;out.loop=loop;out.mode=mode;out.blend_override=blend_override
	return out
func clear_ledge(q:Callable,l:Dictionary)->bool:
	var forward:Vector3=l.forward;var side:Vector3=Vector3.UP.cross(forward)
	for offset in [Vector3.ZERO,side*0.25,-side*0.25,forward*0.25,-forward*0.25]:
		var p:Vector3=l.landing+offset;var g:Dictionary=q.call(p+Vector3.UP*0.15,p-Vector3.UP*0.15,0.0)
		if g.is_empty() or absf(g.position.y-l.landing.y)>0.06 or g.normal.y<0.95:return false
		if not q.call(p+Vector3.UP*0.35,p+Vector3.UP*1.55,0.25).is_empty():return false
	return q.call(l.anchor+Vector3.UP*0.65-forward*0.32,l.landing+Vector3.UP*0.65,0.22).is_empty()
func find_ledge(q:Callable,feet:Vector3,d:Vector3,low_vault:bool=false)->Dictionary:
	var wall:Dictionary={}
	# Chest-first, then lower/higher rays. This permits low obstacles and taller ledges.
	for height in [1.15,0.65,1.65]:
		var chest:Vector3=feet+Vector3.UP*float(height)
		var candidate:Dictionary=q.call(chest,chest+d*2.6,0.0)
		if not candidate.is_empty() and absf(candidate.normal.y)<=0.2 and candidate.normal.dot(d)<=-0.65:
			wall=candidate;break
	if wall.is_empty():return {}
	var f:Vector3=-horizontal(wall.normal).normalized();var side:=Vector3.UP.cross(f);var probe:Vector3=wall.position+f*0.12
	var top:Dictionary=q.call(Vector3(probe.x,feet.y+2.75,probe.z),Vector3(probe.x,feet.y+0.35,probe.z),0.0)
	if top.is_empty() or top.normal.y<0.95:return {}
	var anchor:=Vector3(wall.position.x,top.position.y+0.025,wall.position.z)+f*0.055
	var landing:=Vector3(wall.position.x,top.position.y+0.015,wall.position.z)+f*0.62
	var palms:Array[Vector3]=[]
	for sign_value in [1,-1]:
		var p:Vector3=wall.position+f*0.08+side*0.3*sign_value;p.y=top.position.y
		var hit:Dictionary=q.call(p+Vector3.UP*0.15,p-Vector3.UP*0.15,0.0)
		if hit.is_empty() or hit.normal.y<0.95 or absf(hit.position.y-top.position.y)>0.06:return {}
		palms.append(hit.position+hit.normal*0.005)
	var l:Dictionary={"anchor":anchor,"landing":landing,"forward":f,"palms":palms}
	if not clear_ledge(q,l):return {}
	var outside:Vector3=anchor-f*0.32
	var bottom:Vector3=outside-Vector3.UP*1.25
	if low_vault:bottom.y=maxf(bottom.y,feet.y+0.23)
	if not q.call(bottom,outside+Vector3.UP*0.55,0.20).is_empty():return {}
	return l
