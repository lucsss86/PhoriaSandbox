extends RefCounted
## Board-free adapter for original Shove and gesture channel data.
static var cached_data:Dictionary={}
var data:Dictionary={}
var bank
var action:Dictionary={}
var queued_angle:float=-1.0
var ready_requested:bool=false
var ready_time:float=0.0
var gesture_base:String=""
var gesture_phase:String=""
var gesture_time:float=0.0
var gesture_stop:bool=false
static func shared_data()->Dictionary:
	if cached_data.is_empty():
		var source:Variant=JSON.parse_string(preload("res://scripts/lossless_asset.gd").text("res://assets/offboard/combat_emotes.json"))
		if source is Dictionary:cached_data=source
	return cached_data
func _init(pose_bank)->void:
	bank=pose_bank;data=shared_data()
func reset()->void:
	action.clear();queued_angle=-1.0;ready_requested=false;ready_time=0.0;gesture_base="";gesture_phase="";gesture_time=0.0;gesture_stop=false
func duration(clip:String)->float:
	var c:Dictionary=bank.clips.get(clip,{})
	return maxf(0.001,float(c.get("frames",2)-1)/float(c.get("fps",60)))
func angular_distance(a:float,b:float)->float:
	return absf(wrapf(a-b,-180.0,180.0))
func select_strike(angle:float)->Dictionary:
	var space:Dictionary=data.get("spaces",{}).get("SHOVE_OFFB_SEL_SPACE",{})
	var selected:String="";var best:float=INF
	for c in space.get("candidates",[]):
		var cost:float=angular_distance(angle,float(c.values[0]))
		if cost<best:best=cost;selected=c.tree
	var children:Array=data.get("trees",{}).get(selected,[])
	if children.is_empty():return {}
	# Bracket within the authored directional family. Across 0/360 use signed relative offsets.
	var nearest_low:String="";var nearest_high:String="";var low:float=-INF;var high:float=INF
	for child in children:
		var degrees:float=float(data.clips[child].attributes.SHOVEDIRECTION.value)
		var delta:float=wrapf(degrees-angle,-180.0,180.0)
		if delta<=0.0 and delta>low:low=delta;nearest_low=child
		if delta>=0.0 and delta<high:high=delta;nearest_high=child
	if nearest_low.is_empty():nearest_low=nearest_high;low=high
	if nearest_high.is_empty():nearest_high=nearest_low;high=low
	if nearest_low.is_empty():return {}
	var mix:float=clampf(-low/(high-low),0.0,1.0) if high-low>0.0001 else 0.0
	var primary:String=nearest_low if mix<0.5 else nearest_high
	return {"a":nearest_low,"b":nearest_high,"mix":mix,"duration":lerpf(duration(nearest_low),duration(nearest_high),mix),"family":selected,"contact_end":float(data.clips[primary].attributes.SHOVING.start),"t":0.0,"hit":false}
func strike(angle:float)->void:
	queued_angle=fposmod(angle,360.0)
func finish_contact()->void:
	if action.is_empty():return
	# Leave a brief recovery envelope instead of hard-cutting the strike pose.
	action["contact_fade"]=0.10
func toggle_ready()->void:
	ready_requested=not ready_requested
func request_channel(base:String)->bool:
	if not bank.clips.has(base+"_INTO") or not bank.clips.has(base+"_CYC") or not bank.clips.has(base+"_OUT"):return false
	if gesture_base==base and not gesture_stop:
		gesture_stop=true;return true
	gesture_base=base;gesture_phase="INTO";gesture_time=0.0;gesture_stop=false
	return true
func stop_channel()->void:
	gesture_stop=true
func tick(dt:float,allowed:bool,moving:bool)->Dictionary:
	if not allowed:
		reset();return {}
	if action.is_empty() and queued_angle>=0.0:
		action=select_strike(queued_angle);queued_angle=-1.0;gesture_base="";gesture_phase="";gesture_time=0.0;ready_time=0.0
	if not action.is_empty():
		var t:float=float(action.t)
		var dur:float=float(action.duration)
		if t>=dur:
			action.clear();return {}
		var phase:float=clampf(t/dur,0.0,1.0)
		var weight:float=minf(t/0.1,(dur-t)/0.1)
		var result:Dictionary={"a":action.a,"b":action.b,"mix":action.mix,"time":phase*duration(action.a),"time_b":phase*duration(action.b),"weight":clampf(weight,0,1),"loop":false,"strike":true,"phase":phase,"contact":phase<=maxf(float(action.contact_end),0.48),"family":action.family}
		if action.has("contact_fade"):
			var remaining:float=float(action.contact_fade)
			result.weight=float(result.weight)*clampf(remaining/0.10,0.0,1.0)
			result.contact=false
			action.contact_fade=remaining-dt
			if remaining<=0.0:action.clear();return {}
		action.t=t+dt
		return result
	if not gesture_base.is_empty():
		if gesture_stop and gesture_phase!="OUT":gesture_phase="OUT";gesture_time=0.0
		var clip:String=gesture_base+"_"+gesture_phase
		var t:float=gesture_time;var dur:float=duration(clip)
		var weight:float=1.0
		if gesture_phase=="INTO":weight=clampf(t/0.1,0.0,1.0)
		elif gesture_phase=="OUT":weight=clampf((dur-t)/0.1,0.0,1.0)
		var result:Dictionary={"a":clip,"b":"","mix":0.0,"time":t,"time_b":0.0,"weight":weight,"loop":gesture_phase=="CYC","strike":false}
		gesture_time+=dt
		if gesture_time>=dur:
			if gesture_phase=="INTO":gesture_phase="CYC";gesture_time=0.0
			elif gesture_phase=="CYC":gesture_time=fposmod(gesture_time,dur)
			else:gesture_base="";gesture_phase="";gesture_time=0.0;gesture_stop=false
		return result
	ready_time=move_toward(ready_time,0.2 if ready_requested else 0.0,dt)
	if ready_time>0.0:
		var clip:String="NB_STAND_HI_READYPOSE" if moving else "NB_STAND_READYPOSE"
		return {"a":clip,"b":"","mix":0.0,"time":ready_time,"time_b":0.0,"weight":ready_time/0.2,"loop":true,"strike":false}
	return {}
