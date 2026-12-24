extends RefCounted
## The same authored standing cycle as Sandbox Player, retargeted to a real
## native actor. Only muscle targets are sent; no animation teleport or lock.
const Bank=preload("res://scripts/offboard_pose_bank.gd")
const Author=preload("res://scripts/creator_authoring.gd")
const GTA=preload("res://scripts/animated_motion.gd")
const CLIP="NB_STAND_0_CYC"
const DT=1.0/60.0
const MAX_CACHE=16
var bank=Bank.new()
var gta_bank
var cache:Dictionary={}
var order:Array[String]=[]
static func fresh()->Dictionary:
	return {"settle":0.0,"age":0.0,"owned":false,"accepted":0,"weight":0.0,"cooldown":0.0}
static func tuning(d:Dictionary)->Dictionary:
	var values:Dictionary={"enabled":true,"upright":0.75,"strength":0.75,"arms":0.65,"head":0.18}
	for key in d.get("posture_tuning",{}):
		if values.has(key):values[key]=d.posture_tuning[key]
	return values
static func valid_tuning(v:Variant)->bool:
	if not v is Dictionary:return false
	for key in v:
		if key=="enabled":
			if not v[key] is bool:return false
		elif key in ["upright","strength","arms","head"]:
			if not (v[key] is float or v[key] is int) or not is_finite(float(v[key])) or float(v[key])<0 or float(v[key])>1:return false
		else:return false
	return true
static func configure(d:Dictionary,reference:Array,endorphin:bool=false)->Dictionary:
	var state:=fresh();var mode:String=str(d.get("idle_mode","auto"))
	state.posture=tuning(d);state.universal_idle=int(d.get("rig_mapping_version",0))>=7 and bool(state.posture.enabled)
	state.source="gta4" if mode=="gta4" or (mode=="auto" and state.universal_idle) else "player"
	state.endorphin_idle=endorphin and mode=="gta4"
	if arm_profile(d):state.arm_reference=reference
	return state
static func masked(state:Dictionary)->bool:return bool(state.get("endorphin_idle",false)) or bool(state.get("universal_idle",false))
static func finite_packet(f:PackedFloat32Array)->bool:
	if f.size()!=147:return false
	for x in f:
		if not is_finite(x):return false
	for i in range(21):
		var j:int=i*7+3
		var n:float=f[j]*f[j]+f[j+1]*f[j+1]+f[j+2]*f[j+2]+f[j+3]*f[j+3]
		if n<0.8 or n>1.2:return false
	return true
static func p(f:PackedFloat32Array,i:int)->Vector3:return Vector3(f[i*7],f[i*7+1],f[i*7+2])
static func q(f:PackedFloat32Array,i:int)->Quaternion:return Quaternion(f[i*7+3],f[i*7+4],f[i*7+5],f[i*7+6]).normalized()
static func heading(f:PackedFloat32Array)->float:
	var side:=p(f,4)-p(f,1)
	return atan2(side.y,side.x)
static func put(f:PackedFloat32Array,i:int,at:Vector3,rot:Quaternion)->void:
	var j:int=i*7
	f[j]=at.x;f[j+1]=at.y;f[j+2]=at.z;f[j+3]=rot.x;f[j+4]=rot.y;f[j+5]=rot.z;f[j+6]=rot.w
# The legacy paths remain unchanged. Only symmetric adult A-pose imports
# on the newer mapping paths receive the anatomical arm retargeting profile.
static func arm_profile(d:Dictionary)->bool:
	var version:int=int(d.get("rig_mapping_version",0))
	if d.get("bones",[]).size()!=21:return false
	if version>=7:
		for i in range(1,21):
			var delta:Vector3=Author.point(d.bones[i])-Author.point(d.bones[Author.PARENTS[i]])
			if not delta.is_finite() or delta.length()<.005:return false
		return true
	if version not in [5,6]:return false
	if version==6 and d.get("body_template","") not in ["human","slender"]:return false
	var b:Array=d.bones
	var h:float=Author.point(b[12]).y-minf(Author.point(b[3]).y,Author.point(b[6]).y)
	if h<.9:return false
	var shoulder_y:float=(Author.point(b[14]).y+Author.point(b[18]).y)*.5
	if version==5 and absf(shoulder_y-Author.point(b[10]).y)>.045*h:return false
	var left_upper:Vector3=Author.point(b[15])-Author.point(b[14])
	var right_upper:Vector3=Author.point(b[19])-Author.point(b[18])
	if left_upper.x*right_upper.x>=0.0 or absf(left_upper.length()-right_upper.length())>.035*h:return false
	for i in [14,18]:
		var upper:Vector3=Author.point(b[i+1])-Author.point(b[i])
		var fore:Vector3=Author.point(b[i+2])-Author.point(b[i+1])
		if upper.length()<.11*h or fore.length()<.10*h:return false
		if -upper.normalized().y<.35 or -upper.normalized().y>.90:return false
		if absf(upper.normalized().x)<.40:return false
	return true
static func pivot(f:PackedFloat32Array,rig:Array,i:int)->Vector3:
	return p(f,i)+q(f,i)*Author.point(rig[i].anchor)
static func arm_axes(f:PackedFloat32Array,rig:Array)->Basis:
	var up:Vector3=(pivot(f,rig,11)-pivot(f,rig,0)).normalized()
	var side:Vector3=(pivot(f,rig,18)-pivot(f,rig,14)).normalized()
	side=(side-up*side.dot(up)).normalized()
	if up.length_squared()<.9 or side.length_squared()<.9:return Basis.IDENTITY
	return Basis(side,up,side.cross(up).normalized())
static func flare(f:PackedFloat32Array,rig:Array,i:int,axes:Basis)->float:
	var d:Vector3=(pivot(f,rig,i+1)-pivot(f,rig,i)).normalized()
	return atan2(d.dot(axes.x)*(1.0 if i>=18 else -1.0),-d.dot(axes.y))
static func fit_arm_targets(out:PackedFloat32Array,actual:PackedFloat32Array,rig:Array,reference:PackedFloat32Array,reference_rig:Array)->void:
	if reference_rig.size()!=21 or not finite_packet(reference):return
	var axes:=arm_axes(out,rig);var measured:=arm_axes(actual,rig);var ref_axes:=arm_axes(reference,reference_rig)
	for start in [14,18]:
		var side:float=1.0 if start==18 else -1.0
		for i in [start,start+1]:
			var desired:float=flare(reference,reference_rig,i,ref_axes)
			var error:float=wrapf(desired-flare(actual,rig,i,measured),-PI,PI)
			# Small bounded tracking compensation; no forcing the simulated pose.
			desired+=clampf(error*.70,deg_to_rad(-13.0),deg_to_rad(13.0))
			var delta:float=clampf(wrapf(desired-flare(out,rig,i,axes),-PI,PI),deg_to_rad(-24.0),deg_to_rad(24.0))
			var correction:=Quaternion(axes.z,delta*side)
			# Rotate only this arm subtree and reconstruct native joint anchors.
			for j in range(i,start+3):
				var rot:Quaternion=(correction*q(out,j)).normalized()
				var now:=q(actual,j);rot=now.slerp(rot,minf(1.0,deg_to_rad(58.0)/maxf(now.angle_to(rot),.0001))).normalized()
				var parent:int=Author.PARENTS[j]
				var at:Vector3=p(out,parent)+q(out,parent)*Author.point(rig[j].anchor_parent)-rot*Author.point(rig[j].anchor)
				put(out,j,at,rot)
func cycle(rig:Array,source:String="player")->Dictionary:
	if rig.size()!=21:return {}
	# Shape/orientation and anchors determine calibration. Never key by actor id.
	var key:String=(source+JSON.stringify(rig)).sha256_text()
	if cache.has(key):order.erase(key);order.append(key);return cache[key]
	var duration:float=0.0
	var samples:Array[PackedFloat32Array]=[]
	if source=="gta4":
		if gta_bank==null:gta_bank=GTA.new(null,rig,true)
		if not gta_bank.clips.has("idle") or not gta_bank._load_male_asset_rotations():return {}
		duration=float(gta_bank.clips["idle"].duration)
		var count:int=clampi(ceili(duration*30.0),16,120)
		for i in range(count):
			var f:PackedFloat32Array=gta_bank._sample("idle",float(i)/count)
			if not finite_packet(f):return {}
			for j in range(21):
				var v:Array=rig[j].frame.rot
				var neutral:=Quaternion(float(v[0]),float(v[1]),float(v[2]),float(v[3])).normalized()
				var rot:Quaternion=(q(f,j)*gta_bank.male_asset_rotations[j].inverse()*neutral).normalized()
				var at:Vector3=p(f,j) if j==0 else p(f,Author.PARENTS[j])+q(f,Author.PARENTS[j])*Author.point(rig[j].anchor_parent)-rot*Author.point(rig[j].anchor)
				put(f,j,at,rot)
			samples.append(f)
	else:
		if not bank.ready() or not bank.clips.has(CLIP):return {}
		var c:Dictionary=bank.clips[CLIP];duration=float(int(c.frames)-1)/float(c.fps)
		if duration<=0.0:return {}
		var count:int=clampi(ceili(duration*24.0),16,120)
		for i in range(count):
			var f:=bank.retarget(rig,CLIP,duration*float(i)/count,true,Vector3.ZERO,0.0)
			if not finite_packet(f):return {}
			samples.append(f)
	var result:Dictionary={"samples":samples,"duration":duration}
	if order.size()>=MAX_CACHE:cache.erase(order.pop_front())
	cache[key]=result;order.append(key);return result
func target(rig:Array,actual:PackedFloat32Array,time:float,prepared:Dictionary={},reference_rig:Array=[],lean_gain:float=0.0)->PackedFloat32Array:
	if not finite_packet(actual):return PackedFloat32Array()
	var c:Dictionary=prepared if not prepared.is_empty() else cycle(rig)
	if c.is_empty():return PackedFloat32Array()
	var samples:Array=c.samples;var x:float=fposmod(time,float(c.duration))/float(c.duration)*samples.size()
	var i0:int=floori(x);var a:PackedFloat32Array=samples[i0];var b:PackedFloat32Array=samples[(i0+1)%samples.size()]
	var t:float=x-i0
	var side:Vector3=(p(a,4)-p(a,1)).lerp(p(b,4)-p(b,1),t)
	var yaw:=Quaternion(Vector3.BACK,wrapf(heading(actual)-atan2(side.y,side.x),-PI,PI))
	var out:=actual.duplicate()
	var side_actual:=p(actual,4)-p(actual,1);side_actual.z=0.0;side_actual=side_actual.normalized()
	var forward:=Vector3.BACK.cross(side_actual)
	var trunk:=p(actual,11)-p(actual,0)
	var pitch:=atan2(trunk.dot(forward),trunk.z)
	var boost:=clampf((-pitch-deg_to_rad(3.0))*lean_gain,0.0,deg_to_rad(20.0))
	for i in range(21):
		var current:=q(actual,i)
		var goal:Quaternion=(yaw*q(a,i).slerp(q(b,i),t)).normalized()
		if lean_gain>0.0 and i>=7 and side_actual.length_squared()>.9:
			var fraction:float=.5 if i==7 else .8 if i==8 else 1.0
			goal=(Quaternion(-side_actual,boost*fraction)*goal).normalized()
		# The pelvis/legs stay under the native balancer. Torso receives a
		# restrained animation layer; arm motion is allowed a larger range.
		var limit:float=deg_to_rad(18.0 if i<7 else 30.0 if i<13 else 58.0)
		var angle:float=current.angle_to(goal)
		var rot:Quaternion=current.slerp(goal,minf(1.0,limit/maxf(angle,0.0001))).normalized()
		var pos:Vector3=p(actual,0) if i==0 else p(out,Author.PARENTS[i])+q(out,Author.PARENTS[i])*Author.point(rig[i].anchor_parent)-rot*Author.point(rig[i].anchor)
		put(out,i,pos,rot)
	if reference_rig.size()==21 and gta_bank!=null:
		var authored:PackedFloat32Array=gta_bank._sample("idle",fposmod(time,float(c.duration))/float(c.duration))
		fit_arm_targets(out,actual,rig,authored,reference_rig)
	return out
# Endorphin's fitted spine is longer and its rest neck has a rearward bias.
# Correct the actual native muscle targets, not the rendered skeleton.
static func endorphin_upright(out:PackedFloat32Array,actual:PackedFloat32Array,rig:Array,gain:float=1.0,head_follow:float=0.18)->void:
	var side:=p(actual,4)-p(actual,1)
	side.z=0.0
	if side.length_squared()<0.0001:return
	side=side.normalized()
	var forward:=Vector3.BACK.cross(side).normalized()
	var rest_side:=Author.point(rig[4].frame.pos)-Author.point(rig[1].frame.pos)
	var yaw:=Quaternion(Vector3.BACK,wrapf(heading(actual)-atan2(rest_side.y,rest_side.x),-PI,PI))
	var trunk:=pivot(actual,rig,11)-pivot(actual,rig,7)
	var rear_error:float=maxf(0.0,-atan2(trunk.dot(forward),maxf(trunk.z,0.001)))
	var correction:float=clampf(rear_error*0.6,0.0,deg_to_rad(7.0))
	# Pelvis and legs remain native balance-owned; anchor relative targets to
	# the real pelvis so the animation cannot introduce a false spine pitch.
	put(out,0,p(actual,0),q(actual,0))
	for i in range(7,12):
		var axis:=Author.point(rig[i+1].anchor_parent)-Author.point(rig[i].anchor)
		if axis.length_squared()<0.000001:continue
		var goal:=q(out,i)
		var direction:Vector3=(goal*axis).normalized()
		var pitch:float=atan2(direction.dot(forward),maxf(direction.z,0.001))
		var want:float=lerpf(pitch,clampf(pitch,deg_to_rad(1.0)+correction,deg_to_rad(12.0)),clampf(gain,0,1))
		var lateral:float=clampf(direction.dot(side),-0.15,0.15)
		var desired:Vector3=(Vector3.BACK*cos(want)+forward*sin(want)+side*lateral).normalized()
		var corrected:Quaternion=(Quaternion(direction,desired)*goal).normalized()
		put(out,i,p(out,i),corrected)
	# Head orientation follows fitted neutral, with a small authored sway.
	# It is intentionally independent of the backward bias in GTA IV's clip.
	var v:Array=rig[12].frame.rot
	var rest_head:Quaternion=(yaw*Quaternion(float(v[0]),float(v[1]),float(v[2]),float(v[3])).normalized()).normalized()
	var animated_head:=q(out,12)
	var angle:float=rest_head.angle_to(animated_head)
	var head:Quaternion=rest_head.slerp(animated_head,minf(head_follow,deg_to_rad(6.0)/maxf(angle,0.0001))).normalized()
	put(out,12,p(out,12),head)
	# Reconnect the full packet using the fitted native anchors.
	for i in range(1,21):
		var parent:int=Author.PARENTS[i]
		var rot:=q(out,i)
		var at:Vector3=p(out,parent)+q(out,parent)*Author.point(rig[i].anchor_parent)-rot*Author.point(rig[i].anchor)
		put(out,i,at,rot)

static func stop_layer(rt,id:int,state:Dictionary)->void:
	# The masked upper-body layer has its own native target path. Clear it
	# when handing control back; do not clear a newer foreign owner.
	if masked(state) and rt.has_method("stable_combat"):
		rt.stable_pose(id,PackedFloat32Array(),0.0,0.0,0.0)
	Author.stop_idle(rt,id)
func tick(rt,id:int,rig:Array,state:Dictionary,actual:PackedFloat32Array,eligible:bool,busy:bool,dt:float=DT)->bool:
	if not eligible or not finite_packet(actual):
		if state.owned and not busy:stop_layer(rt,id,state)
		if state.owned:state.cooldown=0.30
		state.owned=false;state.settle=0.0;state.weight=0.0;state.age=0.0
		state.cooldown=maxf(0.0,float(state.cooldown)-dt)
		return false
	state.cooldown=maxf(0.0,float(state.cooldown)-dt)
	state.settle=float(state.settle)+dt
	if state.settle<(0.10 if state.get("endorphin_idle",false) else 0.20) or state.cooldown>0.0:return false
	if not state.has("cycle"):
		state.cycle=cycle(rig,str(state.get("source","player")))
		if state.cycle.is_empty():state.erase("cycle");state.cooldown=1.0;return false
	state.age=float(state.age)+dt
	var f:=target(rig,actual,float(state.age),state.cycle,state.get("arm_reference",[]) if state.get("source","player")=="gta4" else [],1.0 if state.get("endorphin_idle",false) else float(state.get("posture",{}).get("upright",0.0)) if state.get("universal_idle",false) else 0.0)
	if not finite_packet(f):
		if state.owned:stop_layer(rt,id,state)
		state.owned=false;state.weight=0.0;state.settle=0.0;state.cooldown=0.5
		return false
	if state.get("endorphin_idle",false):endorphin_upright(f,actual,rig)
	elif state.get("universal_idle",false):endorphin_upright(f,actual,rig,float(state.posture.upright),float(state.posture.head))
	state.weight=move_toward(float(state.weight),1.0,dt/(0.30 if state.get("endorphin_idle",false) else 0.65))
	var w:float=smoothstep(0.0,1.0,float(state.weight))
	var ok:bool=false
	if masked(state) and rt.has_method("stable_combat"):
		var mask:=PackedFloat32Array();mask.resize(21)
		var strength:float=float(state.get("posture",{}).get("strength",1.0)) if state.get("universal_idle",false) else 1.0
		var arms:float=float(state.get("posture",{}).get("arms",.65)) if state.get("universal_idle",false) else .65
		for i in range(7,13):mask[i]=strength*w
		for i in range(13,21):mask[i]=arms*w
		ok=rt.stable_combat(id,f,mask,2,.12)>=0
	else:
		ok=rt.soft_idle(id,f,0.62*w,0.045*w,0.30,0.92)>=0 if rt.has_method("soft_idle") else rt.stable_pose(id,f,0.52*w,0.0,0.25*w)>=0
	if not ok:
		if state.owned:stop_layer(rt,id,state)
		state.weight=0.0;state.settle=0.0;state.cooldown=0.35
	else:state.accepted=int(state.accepted)+1
	state.owned=ok
	return ok
