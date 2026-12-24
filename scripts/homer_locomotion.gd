extends RefCounted
## Shared physical locomotion: original player combat-walk calibration.
const WALK_SPEED:float=2.35
const RUN_SPEED:float=3.75
const WALK_ACCEL:float=1.15
const RUN_ACCEL:float=2.8
const TURN_RATE:float=25.0
# Native playerctl::frame uses 127 quantized stick units * kv(118) * mass.
# kv(118) is 0.02 in our shipped number profiles. Keep the original solver;
# issue its player movement force separately from its travel-directed gaze/turn message.
const PLAYER_PUSH_PER_UNIT:float=0.02
const PLAYER_MAX_PUSH:float=127.0*PLAYER_PUSH_PER_UNIT
var host
var masses:Dictionary={}
func _init(studio)->void:host=studio
func remove(id:int)->void:masses.erase(id)
func clear()->void:masses.clear()
static func target_speed(run:bool)->float:return RUN_SPEED if run else WALK_SPEED
static func turn_scale(angle:float)->float:return lerpf(0.48,1.0,1.0-clampf(angle/PI,0.0,1.0))
func drive(id:int,stick:Vector2,heading:float,run:bool,frame:PackedFloat32Array,align_travel:bool=true)->void:
	var input:Vector2=(stick*1.18).limit_length(1.0)
	if input.length()<0.10:
		host.runtime.walk(id,0.0,0.0,heading);return
	var wish:Vector3=Vector3(cos(heading),0,-sin(heading))*input.x+Vector3(-sin(heading),0,-cos(heading))*input.y
	var forward:Vector3=wish.normalized()
	var camera_player:bool=not align_travel and host.sandbox!=null and id==host.sandbox.hero and host.sandbox.player_tools.active()
	if camera_player:
		# The SDK stick update emits useBodyTurn=true toward the TRAVEL vector every native tick.
		# Disable it only here; preserving signed native force and independent movement-facing.
		host.runtime.walk(id,0.0,0.0,heading)
		_drive_camera_player(id,input,heading,run,frame)
		return
	if align_travel:host.runtime.walk(id,0.0,input.length(),atan2(-wish.x,-wish.z))
	else:host.runtime.walk(id,input.x,input.y,heading)
	# Only support an upright, grounded native balancer; no teleport or pose override.
	if frame.size()!=147 or not host.runtime.is_balancing(id) or not host.recovery.feet_supported(id,frame):return
	var hip:=Vector3(frame[0],frame[2],-frame[1])
	var head:=Vector3(frame[84],frame[86],-frame[85])
	var up:Vector3=(head-hip).normalized()
	var velocity:Vector3=host.runtime.velocity(id)
	var flat:=Vector3(velocity.x,0,velocity.z)
	var along:float=flat.dot(forward)
	var sideways:float=(flat-forward*along).length()
	if up.y<=0.87 or absf(velocity.y)>=0.55 or sideways>=0.65 or along< -0.10:return
	var target_heading:float=atan2(-wish.x,-wish.z) if align_travel else heading
	var angle:float=absf(wrapf(target_heading-host.recovery._body_heading(frame),-PI,PI))
	var speed:float=target_speed(run)*input.length()
	var panic:bool=host.sandbox.brain.time<float(host.sandbox.brains.get(id,{}).get("monster_panic_until",0.0))
	var faster:bool=run and (panic or host.agents[id].get("monster_ability","")=="Runner")
	if faster:speed*=1.48
	elif run and host.sandbox!=null and id!=host.sandbox.hero and host.sandbox.brains.get(id,{}).get("state","")=="Pursue":speed*=1.12
	# Avoid adding speed during sharp direction reversals. Native steps handle the turn.
	if angle>0.55:speed*=turn_scale(angle)
	if not masses.has(id):
		var mass:float=0.0
		for piece in host.agents[id]["rig"]:mass+=float(piece["mass"])
		masses[id]=mass
	var acceleration:float=clampf((speed-along)*(2.2 if run else 1.6),0.0,5.2 if faster else RUN_ACCEL if run else WALK_ACCEL)
	if acceleration>0.0:host.runtime.impulse(id,0,hip,forward*minf(float(masses[id])*acceleration/60.0,6.5 if faster else 4.0 if run else 1.8))

func _drive_camera_player(id:int,input:Vector2,heading:float,run:bool,frame:PackedFloat32Array)->void:
	if frame.size()!=147 or not host.runtime.is_balancing(id) or not host.recovery.feet_supported(id,frame):return
	var hip:=Vector3(frame[0],frame[2],-frame[1])
	var head:=Vector3(frame[84],frame[86],-frame[85])
	var velocity:Vector3=host.runtime.velocity(id)
	if (head-hip).normalized().y<=0.78 or absf(velocity.y)>0.85:return
	var q:=Vector2(float(int(clampf(input.x,-1.0,1.0)*127.0)),float(int(clampf(input.y,-1.0,1.0)*127.0)))
	var force_direction:Vector3=Vector3(cos(heading),0,-sin(heading))*q.x+Vector3(-sin(heading),0,-cos(heading))*q.y
	if force_direction.length_squared()<1.0:return
	var direction:Vector3=force_direction.normalized()
	var flat:=Vector3(velocity.x,0.0,velocity.z)
	var along:float=flat.dot(direction)
	var facing:float=host.sandbox.player_tools.facing_reference(id,frame)
	var turn_error:float=absf(wrapf(heading-facing,-PI,PI))
	var speed:float=target_speed(run)*input.length()
	if turn_error>0.55:speed*=turn_scale(turn_error)
	if not masses.has(id):
		var mass:float=0.0
		for piece in host.agents[id]["rig"]:mass+=float(piece["mass"])
		masses[id]=mass
	var base_accel:float=minf(force_direction.length()*PLAYER_PUSH_PER_UNIT,PLAYER_MAX_PUSH)
	# The native force is now speed-gated: no positive push above the requested speed.
	# Bounded lateral damping helps the native corrective steps reverse smoothly.
	var accel:float=minf(maxf(0.0,(speed-along)*3.5),base_accel+(RUN_ACCEL if run else WALK_ACCEL))
	var side_velocity:Vector3=flat-direction*along
	var correction:Vector3=(-side_velocity*1.25).limit_length(0.85)
	var impulse:Vector3=(direction*accel+correction)*float(masses[id])/60.0
	if impulse.length_squared()>0.000001:
		host.sandbox.player_tools.movement_impulse_actor=id
		host.runtime.impulse(id,0,hip,impulse.limit_length(8.0 if run else 5.0))
