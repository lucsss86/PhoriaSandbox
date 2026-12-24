extends RefCounted
## Full 30 Hz FBX bone rotations, calibrated to the current physical rig.
const CONVERT=Quaternion(Vector3.RIGHT,PI*0.5)
const MIRROR=[0,4,5,6,1,2,3,7,8,9,10,11,12,17,18,19,20,13,14,15,16]
const CHILD=[-1,2,3,-1,5,6,-1,8,9,10,11,12,-1,14,15,16,-1,18,19,20,-1]
var meta:Dictionary={}
var raw:PackedByteArray
var bind:Array[Quaternion]=[]
var rig_cache:Array=[]
var hip_height:float=0.94
func ready()->bool:
	if not raw.is_empty():return true
	var v:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/animations/parkour-authored.json"))
	if not v is Dictionary:return false
	meta=v;raw=FileAccess.get_file_as_bytes("res://assets/animations/parkour-authored.dat")
	return not raw.is_empty()
func duration(name:String)->float:
	if not ready():return 0.0
	return float(meta.clips.get(name,{}).get("duration",0.0))
func _v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func _q(a:Array)->Quaternion:return Quaternion(a[0],a[1],a[2],a[3]).normalized()
func _calibrate(rig:Array)->void:
	bind.clear();rig_cache=rig.duplicate(true)
	var target_side:Vector3=_v(rig[1].frame.pos)-_v(rig[4].frame.pos)
	var heading:=Quaternion(Vector3.BACK,-atan2(target_side.y,target_side.x))
	hip_height=float(rig[0].frame.pos[2])
	for i in range(21):
		var target:Quaternion=(heading*_q(rig[i].frame.rot)).normalized()
		var child:int=CHILD[i]
		if child>=0:
			var a:Vector3=_v(rig[child].anchor_parent)-_v(rig[i].anchor)
			var b:Vector3=CONVERT*_v(meta.reference_directions[i])
			if a.length_squared()>0.00001 and b.length_squared()>0.00001:target=(Quaternion((target*a).normalized(),b.normalized())*target).normalized()
		bind.append(target)
func _rotation(at:int)->Quaternion:
	return Quaternion(raw.decode_s16(at)/32767.0,raw.decode_s16(at+2)/32767.0,raw.decode_s16(at+4)/32767.0,raw.decode_s16(at+6)/32767.0).normalized()
func pose(rig:Array,name:String,phase:float,feet:Vector3,yaw:float,loop:bool=false,mirror:bool=false,root_height:bool=true)->PackedFloat32Array:
	if not ready() or not meta.clips.has(name) or rig.size()!=21:return PackedFloat32Array()
	if rig_cache!=rig or bind.size()!=21:_calibrate(rig)
	var c:Dictionary=meta.clips[name];var last:int=int(c.frames)-1
	var frame:float=(fposmod(phase,1.0) if loop else clampf(phase,0.0,1.0))*last
	var a:int=int(c.offset)+floori(frame)*170;var b:int=int(c.offset)+mini(last,floori(frame)+1)*170
	if a<0 or b+170>raw.size():return PackedFloat32Array()
	var t:float=fposmod(frame,1.0);var heading:=Quaternion(Vector3.BACK,yaw)
	var rotations:Array[Quaternion]=[];var positions:Array[Vector3]=[];var out:=PackedFloat32Array()
	for i in range(21):
		var source:int=MIRROR[i] if mirror else i
		var rotation:Quaternion=_rotation(a+source*8).slerp(_rotation(b+source*8),t)
		if mirror:rotation=Quaternion(rotation.x,-rotation.y,-rotation.z,rotation.w)
		var q:Quaternion=(heading*CONVERT*rotation*CONVERT.inverse()*bind[i]).normalized()
		rotations.append(q)
		var p:Vector3
		if i==0:
			var height:float=lerpf(raw.decode_s16(a+168)/4096.0,raw.decode_s16(b+168)/4096.0,t)
			p=CONVERT*feet+Vector3.BACK*(hip_height+(clampf(height,-0.45,0.45) if root_height else 0.0))
		else:
			var par:int=rig[i].parent;p=positions[par]+rotations[par]*_v(rig[i].anchor_parent)-q*_v(rig[i].anchor)
		positions.append(p);out.append_array(PackedFloat32Array([p.x,p.y,p.z,q.x,q.y,q.z,q.w]))
	return out
