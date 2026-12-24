extends RefCounted
## Incoming pose targets are applied by Delirium's native muscle controller.
## This is not a Godot ragdoll, kinematic teleport, or an animation of the mesh alone.
var runtime
var rig:Array
var states:Dictionary={}
var down:Dictionary={}
var cooldown:Dictionary={}
var assistance:float=1.35
const DT := 1.0/60.0
func _init(engine,definition:Array) -> void:
	runtime=engine
	rig=definition
func active(id:int) -> bool:
	return states.has(id)
func erase(id:int) -> void:
	states.erase(id);down.erase(id);cooldown.erase(id)
func cancel(id:int) -> void:
	if states.has(id):
		runtime.pose_target(id,PackedFloat32Array())
		runtime.task(id,"balance")
		states.erase(id)
	down[id]=0.0
	cooldown[id]=0.65
func _v(v:Array) -> Vector3:
	return Vector3(float(v[0]),float(v[1]),float(v[2]))
func _q(v:Array) -> Quaternion:
	return Quaternion(float(v[0]),float(v[1]),float(v[2]),float(v[3])).normalized()
func _pos(f:PackedFloat32Array,i:int) -> Vector3:
	return Vector3(f[i*7],f[i*7+1],f[i*7+2])
func _rot(f:PackedFloat32Array,i:int) -> Quaternion:
	return Quaternion(f[i*7+3],f[i*7+4],f[i*7+5],f[i*7+6]).normalized()
func _append(out:PackedFloat32Array,p:Vector3,q:Quaternion) -> void:
	out.append_array(PackedFloat32Array([p.x,p.y,p.z,q.x,q.y,q.z,q.w]))
func _blend(a:PackedFloat32Array,b:PackedFloat32Array,t:float) -> PackedFloat32Array:
	var result:=PackedFloat32Array()
	for i in range(rig.size()):
		_append(result,_pos(a,i).lerp(_pos(b,i),t),_rot(a,i).slerp(_rot(b,i),t).normalized())
	return result
func _smooth(x:float)->float:
	x=clampf(x,0,1)
	return x*x*(3-2*x)
func begin(id:int) -> bool:
	if runtime.is_dead(id):return false
	if states.has(id):return true
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=rig.size()*7:return false
	# Keep the existing horizontal position and projected facing. No reset/spawn.
	var rest_q:=_q(rig[0]["frame"]["rot"])
	var direction:Vector3=(_rot(f,0)*rest_q.inverse())*Vector3(0,1,0)
	var yaw:float=atan2(-direction.x,direction.y) if Vector2(direction.x,direction.y).length()>0.15 else 0.0
	var root:=_pos(f,0)
	var floor_height:float=0.0
	# If both feet are on a raised support, preserve the support height.
	if runtime.contact(id,3) and runtime.contact(id,6):floor_height=maxf(0.0,minf(_pos(f,3).z,_pos(f,6).z)-0.038)
	var crouch:=_goal(root,yaw,0.72,floor_height)
	var upright:=_goal(root,yaw,0.0,floor_height)
	if runtime.recover(id,assistance)<0:return false
	runtime.pose_target(id,f)
	states[id]={"time":0.0,"stable":0.0,"start":f,"crouch":crouch,"stand":upright,"floor":floor_height}
	return true
func _goal(root:Vector3,yaw:float,bend:float,ground:float) -> PackedFloat32Array:
	var positions:Array[Vector3]=[]
	var rotations:Array[Quaternion]=[]
	var turn:=Quaternion(Vector3(0,0,1),yaw)
	for i in range(rig.size()):
		var part:Dictionary=rig[i]
		var rot:=turn*_q(part["frame"]["rot"])
		# Crouch by bending both legs, torso and arms, with world X as pitch axis.
		var angle:float=0.0
		if i in [1,4]:angle=-bend
		elif i in [2,5]:angle=bend*0.85
		elif i in [7,8,9,10]:angle=-bend*0.24
		elif i in [14,18]:angle=-bend*0.52
		elif i in [15,19]:angle=-bend*0.76
		rot=(turn*Quaternion(Vector3.RIGHT,angle)*turn.inverse()*rot).normalized()
		rotations.append(rot)
		if i==0:positions.append(Vector3(root.x,root.y,0.0))
		else:
			var parent:int=int(part["parent"])
			positions.append(positions[parent]+rotations[parent]*_v(part["anchor_parent"])-rot*_v(part["anchor"]))
	var feet:float=minf(positions[3].z-0.038,positions[6].z-0.038)
	var lift:float=ground-feet+0.025
	var output:=PackedFloat32Array()
	for i in range(rig.size()):_append(output,positions[i]+Vector3(0,0,lift),rotations[i])
	return output
func tick(id:int,dt:float,automatic:bool,held:bool,override:PackedFloat32Array)->String:
	cooldown[id]=maxf(0.0,float(cooldown.get(id,0.0))-dt)
	if held or runtime.is_dead(id):
		if active(id):cancel(id)
		return ""
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=rig.size()*7:return ""
	var body_up:Vector3=(_pos(f,12)-_pos(f,0)).normalized()
	var low:bool=body_up.z<0.56 or _pos(f,0).z<0.48
	var velocity:Vector3=runtime.velocity(id)
	if not active(id):
		if not automatic or float(cooldown[id])>0:return ""
		if (runtime.is_fallen(id) or low) and velocity.length()<0.85:
			down[id]=float(down.get(id,0.0))+dt
		else:down[id]=0.0
		if float(down[id])>0.85 and begin(id):return "Get-up: physical muscle recovery"
		return ""
	var st:Dictionary=states[id]
	st["time"]=float(st["time"])+dt
	var t:float=st["time"]
	var goal:PackedFloat32Array
	if override.size()==f.size():goal=override
	elif t<1.35:goal=_blend(st["start"],st["crouch"],_smooth(t/1.35))
	else:goal=_blend(st["crouch"],st["stand"],_smooth((t-1.35)/1.45))
	runtime.pose_target(id,goal)
	var planted:bool=runtime.contact(id,3) or runtime.contact(id,6)
	var stable:bool=body_up.z>0.88 and _pos(f,0).z>float(st["floor"])+0.70 and planted and velocity.length()<0.85
	st["stable"]=float(st["stable"])+dt if stable else 0.0
	if t>1.0 and float(st["stable"])>0.28:
		runtime.pose_target(id,PackedFloat32Array());runtime.task(id,"balance")
		states.erase(id);down[id]=0.0;cooldown[id]=1.5
		return "Get-up complete • native bodyBalance restored"
	if t>6.0:
		cancel(id);cooldown[id]=2.0
		return "Recovery attempt ended; will retry when settled"
	return ""
