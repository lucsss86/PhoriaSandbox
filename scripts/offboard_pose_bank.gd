extends RefCounted
## Independent port of Offboard-Parkour-Core AnimationBank::sample.
## Raw SQT -> reference composition -> hierarchical FK -> calibrated physical joints.
const STRIDE:int=250
const PART_BONES:Array[int]=[1,21,22,23,17,18,19,2,3,4,5,6,8,13,14,15,16,9,10,11,12]
const CHILD_PART:Array[int]=[-1,2,3,-1,5,6,-1,8,9,10,11,12,-1,14,15,16,-1,18,19,20,-1]
const CONVERT:Quaternion=Quaternion(0.7071067812,0.0,0.0,0.7071067812)
var clips:Dictionary={}
var parents:Array=[]
const CHUNK_FLOATS:int=STRIDE*128
const CACHE_CHUNKS:int=16
var pose_file:FileAccess
var frame_cache:Dictionary={}
var frame_lru:Array[int]=[]
var rest:Array[Transform3D]=[]
var rest_rotations:Array[Quaternion]=[]
var rest_scales:Array[Vector3]=[]
var reference:Array[Transform3D]=[]
var offsets:Array[Quaternion]=[]
var own:Array[Vector3]=[]
var anchor:Array[Vector3]=[]
var rig_parents:Array[int]=[]
var hip_offset:=Vector3.ZERO
var calibrated_rig:Array=[]
func ready()->bool:
	if pose_file!=null and reference.size()==25:return true
	var data:Variant=JSON.parse_string(preload("res://scripts/lossless_asset.gd").text("res://assets/offboard/clips.json"))
	if not data is Dictionary:return false
	clips=data.get("clips",{});parents=data.get("parents",[])
	if parents.size()!=25 or not clips.has("RIG_TPOSE"):return false
	pose_file=FileAccess.open("res://assets/offboard/human_poses.f32",FileAccess.READ)
	frame_cache.clear();frame_lru.clear();reference.clear()
	if pose_file==null:return false
	var bytes:int=pose_file.get_length()
	for name in clips:
		var c:Dictionary=clips[name]
		var offset:int=int(c.offset);var frames:int=int(c.frames)
		if offset<0 or frames<1 or offset%1000!=0 or offset+frames*STRIDE*4>bytes:
			pose_file=null;return false
	rest=sample_raw("RIG_TPOSE",0.0,false)
	rest_rotations.clear();rest_scales.clear()
	for t in rest:rest_rotations.append(t.basis.orthonormalized().get_rotation_quaternion());rest_scales.append(t.basis.get_scale())
	reference=globals(rest)
	if reference.size()!=25:
		pose_file=null;frame_cache.clear();frame_lru.clear();return false
	return true
func _vec(a:Array)->Vector3:return Vector3(float(a[0]),float(a[1]),float(a[2]))
func _q(a:Array)->Quaternion:return Quaternion(float(a[0]),float(a[1]),float(a[2]),float(a[3])).normalized()
func _read_block(at:int)->PackedFloat32Array:
	if pose_file==null or at<0:return PackedFloat32Array()
	@warning_ignore("integer_division")
	var key:int=at/CHUNK_FLOATS
	if frame_cache.has(key):
		if frame_lru.is_empty() or frame_lru.back()!=key:frame_lru.erase(key);frame_lru.append(key)
		return frame_cache[key]
	var offset:int=key*CHUNK_FLOATS*4
	var count:int=mini(CHUNK_FLOATS*4,pose_file.get_length()-offset)
	if count<=0 or count%4!=0:return PackedFloat32Array()
	pose_file.seek(offset)
	var data:PackedFloat32Array=pose_file.get_buffer(count).to_float32_array()
	if data.size()*4!=count:return PackedFloat32Array()
	frame_cache[key]=data;frame_lru.append(key)
	if frame_lru.size()>CACHE_CHUNKS:frame_cache.erase(frame_lru.pop_front())
	return data
func _rotation(data:PackedFloat32Array,at:int)->Quaternion:return Quaternion(data[at+3],data[at+4],data[at+5],data[at+6]).normalized()
func _scale(data:PackedFloat32Array,at:int)->Vector3:return Vector3(data[at],data[at+1],data[at+2])
func _translation(data:PackedFloat32Array,at:int)->Vector3:return Vector3(data[at+7],data[at+8],data[at+9])
func sample_raw(name:String,t:float,loop:bool)->Array[Transform3D]:
	var result:Array[Transform3D]=[]
	if not clips.has(name):return result
	var c:Dictionary=clips[name];var last:int=int(c.frames)-1
	var pos:float=maxf(0.0,t)*float(c.fps)
	pos=fposmod(pos,last) if loop and last>0 else minf(pos,last)
	var first:int=int(c.offset)/4+floori(pos)*STRIDE
	var second:int=int(c.offset)/4+mini(floori(pos)+1,last)*STRIDE
	var fraction:float=fposmod(pos,1.0)
	var a_block:PackedFloat32Array=_read_block(first)
	var b_block:PackedFloat32Array=a_block if second-first==0 or second%CHUNK_FLOATS>=first%CHUNK_FLOATS else _read_block(second)
	var a_offset:int=first%CHUNK_FLOATS;var b_offset:int=second%CHUNK_FLOATS
	if a_block.size()<a_offset+STRIDE or b_block.size()<b_offset+STRIDE:return result
	for i in range(25):
		var a:int=a_offset+i*10;var b:int=b_offset+i*10
		var q:Quaternion=_rotation(a_block,a).slerp(_rotation(b_block,b),fraction).normalized()
		var scale:Vector3=_scale(a_block,a).lerp(_scale(b_block,b),fraction)
		result.append(Transform3D(Basis(q).scaled_local(scale),_translation(a_block,a).lerp(_translation(b_block,b),fraction)))
	return result
func sample_local(name:String,t:float,loop:bool)->Array[Transform3D]:
	var result:Array[Transform3D]=sample_raw(name,t,loop)
	if result.size()!=25:return result
	if name!="RIG_TPOSE" and not name.begins_with("G_BODYTWEAK_NB_"):
		for i in range(1,25):
			# Match AnimationBank::sample exactly: scale is componentwise; translation rotates, not scales.
			var r:Transform3D=rest[i];var d:Transform3D=result[i]
			var rq:Quaternion=rest_rotations[i]
			var dq:Quaternion=d.basis.orthonormalized().get_rotation_quaternion()
			result[i]=Transform3D(Basis((rq*dq).normalized()).scaled_local(rest_scales[i]*d.basis.get_scale()),r.origin+rq*d.origin)
	return result
func globals(local:Array[Transform3D])->Array[Transform3D]:
	var out:Array[Transform3D]=[Transform3D.IDENTITY]
	if local.size()!=25:return []
	for i in range(1,25):
		var par:int=int(parents[i]);var p:Transform3D=out[par];var d:Transform3D=local[i]
		var q:Quaternion=p.basis.orthonormalized().get_rotation_quaternion()
		var lq:Quaternion=d.basis.orthonormalized().get_rotation_quaternion()
		out.append(Transform3D(Basis((q*lq).normalized()).scaled_local(p.basis.get_scale()*d.basis.get_scale()),p.origin+q*(d.origin*p.basis.get_scale())))
	return out
func _calibrate(rig:Array)->bool:
	offsets.clear();own.clear();anchor.clear();rig_parents.clear();calibrated_rig=[]
	if rig.size()!=21 or reference.size()!=25:return false
	# Source faces +Z, with its left on +X. Homer rest faces the opposite way.
	# Match reference side axes with a proper rotation, never a reflection or L/R swap.
	var source_side:Vector3=CONVERT*(reference[17].origin-reference[21].origin)
	var target_side:Vector3=_vec(rig[4]["frame"]["pos"])-_vec(rig[1]["frame"]["pos"])
	var heading:=Quaternion(Vector3(0,0,1),atan2(source_side.y,source_side.x)-atan2(target_side.y,target_side.x))
	for i in range(21):
		var part:Dictionary=rig[i];var par:int=-1 if i==0 else int(part["parent"])
		if i>0 and (par<0 or par>=i):return false
		var src:Quaternion=(CONVERT*reference[PART_BONES[i]].basis.orthonormalized().get_rotation_quaternion()*CONVERT.inverse()).normalized()
		var target:Quaternion=(heading*_q(part["frame"]["rot"])).normalized()
		var child:int=CHILD_PART[i]
		if child>=0:
			var a:Vector3=_vec(rig[child]["anchor_parent"])-_vec(part["anchor"])
			var b:Vector3=CONVERT*(reference[PART_BONES[child]].origin-reference[PART_BONES[i]].origin)
			if a.length_squared()>0.000001 and b.length_squared()>0.000001:
				target=(Quaternion((target*a).normalized(),b.normalized())*target).normalized()
		offsets.append((src.inverse()*target).normalized());own.append(_vec(part["anchor"]));anchor.append(_vec(part["anchor_parent"]));rig_parents.append(par)
	# Preserve target pelvis center offset and source hip height in the reference stance.
	hip_offset=heading*_vec(rig[0]["frame"]["pos"])-CONVERT*reference[1].origin
	calibrated_rig=rig.duplicate(true)
	return true
func retarget(rig:Array,clip:String,t:float,loop:bool,feet:Vector3,yaw:float,gesture:String="",gesture_time:float=0.0,gesture_weight:float=0.0,channel:Dictionary={})->PackedFloat32Array:
	if not ready():return PackedFloat32Array()
	if offsets.size()!=21 or calibrated_rig!=rig:
		if not _calibrate(rig):return PackedFloat32Array()
	var local:Array[Transform3D]=sample_local(clip,t,loop)
	if local.size()!=25:return PackedFloat32Array()
	if not gesture.is_empty() and gesture_weight>0.0:
		var layer:Array[Transform3D]=sample_raw(gesture,gesture_time,gesture.contains("_CYC_"))
		if layer.size()==25:
			for i in range(1,25):
				var a:Transform3D=local[i];var b:Transform3D=layer[i]
				var aq:Quaternion=a.basis.orthonormalized().get_rotation_quaternion()
				var bq:Quaternion=Quaternion.IDENTITY.slerp(b.basis.orthonormalized().get_rotation_quaternion(),gesture_weight).normalized()
				local[i]=Transform3D(Basis((aq*bq).normalized()).scaled_local(a.basis.get_scale()*Vector3.ONE.lerp(b.basis.get_scale(),gesture_weight)),a.origin+aq*(b.origin*gesture_weight))
	# Shove and social channel clips are reference-relative, NOT additive air tweaks.
	# Apply the authored per-bone weights in local space so the legs retain cadence.
	if not channel.is_empty():
		var first:String=channel.a
		var second:String=channel.get("b","")
		var a_pose:Array[Transform3D]=sample_local(first,float(channel.time),bool(channel.loop))
		var b_pose:Array[Transform3D]=[]
		if not second.is_empty():b_pose=sample_local(second,float(channel.time_b),bool(channel.loop))
		var aw:Array=clips.get(first,{}).get("channel_weights",[])
		var bw:Array=clips.get(second,{}).get("channel_weights",[])
		if a_pose.size()==25 and aw.size()==25:
			for i in range(1,25):
				if bool(channel.get("strike",false)) and (i==1 or i>=17):continue
				var target:Transform3D=a_pose[i]
				var w:float=float(aw[i])
				if b_pose.size()==25 and bw.size()==25:
					var m:float=float(channel.mix)
					target=target.interpolate_with(b_pose[i],m);w=lerpf(w,float(bw[i]),m)
				w=clampf(w*float(channel.weight),0.0,1.0)
				if w>0.0:local[i]=local[i].interpolate_with(target,w)
	var pose:Array[Transform3D]=globals(local)
	var heading:=Quaternion(Vector3.UP,yaw)
	var heading_native:Quaternion=(CONVERT*heading*CONVERT.inverse()).normalized()
	var positions:Array[Vector3]=[];var rotations:Array[Quaternion]=[]
	for i in range(21):
		var src:Transform3D=pose[PART_BONES[i]]
		var q:Quaternion=(heading_native*CONVERT*src.basis.orthonormalized().get_rotation_quaternion()*CONVERT.inverse()*offsets[i]).normalized()
		if not q.is_finite():return PackedFloat32Array()
		rotations.append(q)
		if i==0:positions.append(CONVERT*(feet+heading*src.origin)+heading_native*hip_offset)
		else:
			var par:int=rig_parents[i]
			positions.append(positions[par]+rotations[par]*anchor[i]-q*own[i])
	var out:=PackedFloat32Array()
	for i in range(21):
		var p:Vector3=positions[i];var q:Quaternion=rotations[i]
		if not p.is_finite():return PackedFloat32Array()
		out.append_array(PackedFloat32Array([p.x,p.y,p.z,q.x,q.y,q.z,q.w]))
	return out
