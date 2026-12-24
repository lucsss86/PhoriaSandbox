extends RefCounted
## Data-only authoring helpers. Native Delirium remains the simulation owner.
const PARENTS=[-1,0,1,2,0,4,5,0,7,8,9,10,11,10,13,14,15,10,17,18,19]
const NEXT=[7,2,3,-1,5,6,-1,8,9,10,11,12,-1,14,15,16,-1,18,19,20,-1]
const ZUP=Quaternion(Vector3.RIGHT,-PI/2.0)
const MAX_VERTICES=100000
static func point(v:Array)->Vector3:return Vector3(float(v[0]),float(v[1]),float(v[2]))
static func xyz(p:Vector3)->Array:return [p.x,p.y,p.z]
static func number(v:Variant,lo:float,hi:float)->bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi
static func valid(d:Dictionary)->bool:
	var maps:Variant=d.get("mesh_weights",{})
	if not maps is Dictionary or maps.size()>MAX_VERTICES:return false
	var total:int=0
	for key in maps:
		if not key is String or not key.is_valid_int() or int(key)<0 or int(key)>=MAX_VERTICES:return false
		var s:Variant=maps[key]
		if not s is String or s.length()>270000:return false
		var raw:=Marshalls.base64_to_raw(s)
		if raw.size()%2!=0 or raw.is_empty():return false
		total+=raw.size()/2
		if total>MAX_VERTICES:return false
		for i in range(0,raw.size(),2):
			if raw[i]!=255 and raw[i]>20:return false
	var idle:Variant=d.get("idle",{})
	if not idle is Dictionary:return false
	if idle.is_empty():return true
	if not number(idle.get("tone",0.30),0,1) or not number(idle.get("damping",0.72),0.4,1.3):return false
	if not number(idle.get("strength",0.65),0,1) or not number(idle.get("legs",0.0),0,0.25) or not number(idle.get("duration",3.0),0.25,20):return false
	for key in ["a","b"]:
		if not idle.has(key):
			if key=="a":return false
			continue
		var pose:Variant=idle[key]
		if not pose is Array or pose.size()!=21:return false
		for q in pose:
			if not q is Array or q.size()!=4:return false
			var norm:float=0.0
			for x in q:
				if not number(x,-1.001,1.001):return false
				norm+=float(x)*float(x)
			if norm<0.98 or norm>1.02:return false
	return true
static func raw_weights(d:Dictionary,surface:int,count:int)->PackedByteArray:
	var raw:=Marshalls.base64_to_raw(str(d.get("mesh_weights",{}).get(str(surface),"")))
	if raw.size()!=count*2:
		raw.resize(count*2);raw.fill(255)
	return raw
static func weights_match(d:Dictionary,data:Dictionary)->bool:
	for k in d.get("mesh_weights",{}):
		var s:int=int(k)
		if s<0 or s>=data.surfaces.size():return false
		var count:int=data.surfaces[s].a[Mesh.ARRAY_VERTEX].size()
		if Marshalls.base64_to_raw(d.mesh_weights[k]).size()!=count*2:return false
	return true
static func override_weights(ids:PackedInt32Array,weights:PackedFloat32Array,index:int,bone:int,amount:float)->void:
	if bone>20 or amount<=0:return
	var base:int=index*4;var values:Dictionary={bone:amount}
	for k in range(4):
		var b:int=ids[base+k]
		values[b]=float(values.get(b,0.0))+weights[base+k]*(1.0-amount)
	var keys:Array=values.keys();keys.sort_custom(func(a,b):return values[a]>values[b])
	# Keep the explicitly assigned bone even when it is below the automatic top four.
	if keys.find(bone)>3:keys.erase(bone);keys.insert(3,bone)
	var sum:float=0.0
	for k in range(mini(4,keys.size())):sum+=float(values[keys[k]])
	for k in range(4):
		ids[base+k]=int(keys[k]) if k<keys.size() else bone
		weights[base+k]=float(values[keys[k]])/maxf(sum,0.00001) if k<keys.size() else 0.0
static func direction(bones:Array,i:int)->Vector3:
	var p:=point(bones[i]);var n:int=NEXT[i];var parent:int=PARENTS[i]
	var d:=point(bones[n])-p if n>=0 else (p-point(bones[parent]) if parent>=0 else Vector3.UP)
	return d.normalized() if d.length_squared()>0.000001 else Vector3.UP
static func authored_rotations(bones:Array,pose:Array,twists:Array=[])->Array:
	var out:Array=[]
	for i in range(21):
		var q:=Quaternion(direction(bones,i),direction(pose,i))
		if twists.size()==21:q=(Quaternion(direction(pose,i),float(twists[i]))*q).normalized()
		out.append([q.x,q.y,q.z,q.w])
	return out
static func quat(q:Array)->Quaternion:return Quaternion(float(q[0]),float(q[1]),float(q[2]),float(q[3])).normalized()
static func idle_rotations(idle:Dictionary,time:float)->Array[Quaternion]:
	var out:Array[Quaternion]=[]
	var t:float=(1.0-cos(TAU*fposmod(time,float(idle.get("duration",3.0)))/float(idle.get("duration",3.0))))*0.5
	for i in range(21):
		var q:=quat(idle.a[i])
		if idle.has("b"):q=q.slerp(quat(idle.b[i]),t).normalized()
		out.append(q)
	return out
static func positions(bones:Array,rotations:Array[Quaternion],root:Vector3)->Array[Vector3]:
	var out:Array[Vector3]=[root]
	for i in range(1,21):
		var p:int=PARENTS[i]
		out.append(out[p]+rotations[p]*(point(bones[i])-point(bones[p])))
	return out
static func physical_pos(frames:PackedFloat32Array,i:int)->Vector3:return ZUP*Vector3(frames[i*7],frames[i*7+1],frames[i*7+2])
static func physical_rot(frames:PackedFloat32Array,i:int)->Quaternion:return (ZUP*Quaternion(frames[i*7+3],frames[i*7+4],frames[i*7+5],frames[i*7+6])).normalized()
static func bind_idle(runtime,id:int,bones:Array)->Dictionary:
	var f:PackedFloat32Array=runtime.part_frames(id);var r:PackedFloat32Array=runtime.rig_pose(id)
	if f.size()!=147 or r.size()!=87:return {}
	var q:Array[Quaternion]=[]
	for i in range(21):
		var local:=Quaternion(r[i*4],r[i*4+1],r[i*4+2],r[i*4+3]).normalized()
		q.append((ZUP*local).normalized() if i==0 else (q[PARENTS[i]]*local).normalized())
	var p:=positions(bones,q,ZUP*Vector3(r[84],r[85],r[86]));var offsets:Array[Vector3]=[];var rotations:Array[Quaternion]=[]
	for i in range(21):
		offsets.append(q[i].inverse()*(physical_pos(f,i)-p[i]));rotations.append((q[i].inverse()*physical_rot(f,i)).normalized())
	return {"offsets":offsets,"rotations":rotations,"pelvis":physical_rot(f,0)}
static func bind_body_idle(runtime,id:int)->Dictionary:
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=147:return {}
	return {"body_rest":f,"pelvis":physical_rot(f,0)}
static func target(runtime,id:int,bones:Array,idle:Dictionary,bind:Dictionary,time:float)->PackedFloat32Array:
	if idle.is_empty() or bind.is_empty():return PackedFloat32Array()
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=147:return PackedFloat32Array()
	var facing:Vector3=(physical_rot(f,0)*bind.pelvis.inverse())*Vector3.FORWARD
	var yaw:=Quaternion(Vector3.UP,atan2(-facing.x,-facing.z)) if Vector2(facing.x,facing.z).length()>0.1 else Quaternion.IDENTITY
	var q:=idle_rotations(idle,time)
	for i in range(21):q[i]=(yaw*q[i]).normalized()
	if bind.has("body_rest"):
		var rest:PackedFloat32Array=bind.body_rest
		var result:=PackedFloat32Array()
		for i in range(21):
			# PSAnimate consumes orientations; positions remain native and are not teleported.
			var r:Quaternion=ZUP.inverse()*q[i]*physical_rot(rest,i)
			result.append_array(PackedFloat32Array([f[i*7],f[i*7+1],f[i*7+2],r.x,r.y,r.z,r.w]))
		return result
	var root:Vector3=physical_pos(f,0)-q[0]*bind.offsets[0]
	var p:=positions(bones,q,root);var out:=PackedFloat32Array();var inv:=ZUP.inverse()
	for i in range(21):
		var at:Vector3=inv*(p[i]+q[i]*bind.offsets[i]);var rot:Quaternion=(inv*q[i]*bind.rotations[i]).normalized()
		out.append_array(PackedFloat32Array([at.x,at.y,at.z,rot.x,rot.y,rot.z,rot.w]))
	return out
static func follow_idle(runtime,id:int,bones:Array,idle:Dictionary,bind:Dictionary,time:float)->bool:
	var frames:=target(runtime,id,bones,idle,bind,time)
	if frames.size()!=147:return false
	# PSAnimate stable yields to native reactions. Lower body is optional and capped.
	var u:float=float(idle.get("strength",0.65));var l:float=float(idle.get("legs",0.0))
	if runtime.has_method("soft_idle"):
		return runtime.soft_idle(id,frames,u,l,float(idle.get("tone",0.30)),float(idle.get("damping",0.72)))>=0
	return runtime.stable_pose(id,frames,u,l,u*0.7)>=0
static func stop_idle(runtime,id:int)->void:
	if runtime.has_method("soft_idle"):runtime.soft_idle(id,PackedFloat32Array(),0.0,0.0,0.0,0.72)
	else:runtime.stable_pose(id,PackedFloat32Array(),0.0,0.0,0.0)
