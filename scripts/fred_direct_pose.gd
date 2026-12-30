extends RefCounted
## Direct 21-part authored Fred motion. Source SMDs are converted once offline.
const VM=preload("res://scripts/camera_viewmodel.gd")
const SKIN=preload("res://scripts/fred_skin.gd")
const ZUP=Quaternion(Vector3.RIGHT,-PI/2.0)
static var banks:Dictionary={}
var nodes:Array[MeshInstance3D]=[]
var rig:Array=[]
var root:Node3D
var pose:PackedFloat32Array
var idx:Dictionary
var data:PackedFloat32Array
func load_bank(parts:Array,profile:String)->bool:
	rig=parts
	var key:String={"stock":"original","mixed":"gtaiv"}.get(profile,"gta1040")
	if not banks.has(key):
		var base:="res://assets/animations/fred_sandbox/"+key
		var index:Variant=JSON.parse_string(FileAccess.get_file_as_string(base+".json"))
		if not index is Dictionary:return false
		var raw:=FileAccess.get_file_as_bytes(base+".bin").decompress_dynamic(12000000,FileAccess.COMPRESSION_DEFLATE)
		if raw.is_empty():return false
		var decoded:=PackedFloat32Array();decoded.resize(raw.size()/2)
		for i in decoded.size():decoded[i]=float(raw.decode_s16(i*2))/(4096.0 if i%7<3 else 32767.0)
		# Append the offline ALS bank without altering the existing weapon bank.
		var als_base:="res://assets/animations/fred_sandbox/als_"+key
		var als_index:Variant=JSON.parse_string(FileAccess.get_file_as_string(als_base+".json"))
		var als_raw:=FileAccess.get_file_as_bytes(als_base+".bin").decompress_dynamic(12000000,FileAccess.COMPRESSION_DEFLATE)
		if als_index is Dictionary and not als_raw.is_empty():
			var offset:=decoded.size()
			for clip_name in als_index:
				var clip:Dictionary=als_index[clip_name]
				clip.offset=int(clip.offset)+offset;index[clip_name]=clip
			decoded.resize(offset+als_raw.size()/2)
			for i in als_raw.size()/2:decoded[offset+i]=float(als_raw.decode_s16(i*2))/(4096.0 if i%7<3 else 32767.0)
		var rest:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/animations/fred_sandbox/rest_"+key+".json"))
		index["als/idle"]={"offset":decoded.size(),"count":int(rest[1].size()/21),"loop":true,"fps":rest[0]}
		for row in rest[1]:
			for k in 7:decoded.append(float(row[k])/(4096.0 if k<3 else 32767.0))
		banks[key]=[index,decoded]
	idx=banks[key][0];data=banks[key][1]
	return true
func setup(parent:Node3D,parts:Array,profile:String)->bool:
	if not load_bank(parts,profile):return false
	root=Node3D.new();root.name="FredDirect";parent.add_child(root)
	var skin=SKIN.new(null)
	if not skin.ready_meshes():return false
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("5c78c4");mat.roughness=.78
	for i in 21:
		var m:=MeshInstance3D.new();m.name="FredPart_%02d"%i;m.mesh=skin.mesh_for(i,rig[i]);m.material_override=mat;root.add_child(m);nodes.append(m)
	skin.attach_eyes(nodes[12],rig[12])
	pose=sample("free/idle",0.0);apply(pose)
	return true
func sample(name:String,time:float)->PackedFloat32Array:
	var clip:Dictionary=idx.get(name,idx["free/idle"])
	var count:int=clip.count
	var frame:float=time*float(clip.fps)
	frame=fposmod(frame,float(maxi(1,count-1))) if clip.loop else clampf(frame,0,count-1)
	var a:int=int(clip.offset)+floori(frame)*147
	var b:int=int(clip.offset)+mini(floori(frame)+1,count-1)*147
	return blend(data.slice(a,a+147),data.slice(b,b+147),frame-floorf(frame))
func duration(name:String)->float:
	var clip:Dictionary=idx.get(name,idx["free/idle"])
	return float(maxi(1,int(clip.count)-1))/float(clip.fps)
func sample_phase(name:String,phase:float)->PackedFloat32Array:
	return sample(name,fposmod(phase,1.0)*duration(name))
func joint_rotation(f:PackedFloat32Array,i:int)->Quaternion:
	var j:=i*7
	return Quaternion(f[j+3],f[j+4],f[j+5],f[j+6]).normalized()
## Retain the locomotion root and legs. Compose a gesture in parent-relative
## joint space directly on the same Fred body so the joint anchors remain intact.
func action_pose(base:PackedFloat32Array,gesture:PackedFloat32Array,weight:float)->PackedFloat32Array:
	var result:=base.duplicate()
	for i in range(7,21):
		var parent:=int(rig[i].parent)
		var q0:=joint_rotation(base,parent).inverse()*joint_rotation(base,i)
		var q1:=joint_rotation(gesture,parent).inverse()*joint_rotation(gesture,i)
		var amount:=weight*(0.35 if i<13 else 1.0)
		var q:=joint_rotation(result,parent)*q0.slerp(q1,amount)
		var j:=i*7
		result[j+3]=q.x;result[j+4]=q.y;result[j+5]=q.z;result[j+6]=q.w
	return result
static func blend(a:PackedFloat32Array,b:PackedFloat32Array,t:float)->PackedFloat32Array:
	if a.size()!=147:return b
	var result:=PackedFloat32Array();result.resize(147)
	for i in 21:
		var j:=i*7
		for k in 3:result[j+k]=lerpf(a[j+k],b[j+k],t)
		var q:=Quaternion(a[j+3],a[j+4],a[j+5],a[j+6]).normalized().slerp(Quaternion(b[j+3],b[j+4],b[j+5],b[j+6]).normalized(),t)
		result[j+3]=q.x;result[j+4]=q.y;result[j+5]=q.z;result[j+6]=q.w
	return result
func apply(f:PackedFloat32Array)->void:
	pose=f
	for i in 21:
		var t:=VM.part(f,i)
		if i>0:
			var r:Dictionary=rig[i]
			var a:=Vector3(r.anchor[0],r.anchor[1],r.anchor[2]);var b:=Vector3(r.anchor_parent[0],r.anchor_parent[1],r.anchor_parent[2])
			t.origin=nodes[int(r.parent)].transform*b-t.basis*a
		nodes[i].transform=t
func turn_part(i:int,rotation_basis:Basis)->void:
	var pivot:Vector3=nodes[i].transform*Vector3(rig[i].anchor[0],rig[i].anchor[1],rig[i].anchor[2])
	for j in 21:
		var p:int=j
		while p>i and rig[p].parent!=null:p=int(rig[p].parent)
		if p!=i:continue
		var tr:=nodes[j].transform
		nodes[j].transform=Transform3D(rotation_basis*tr.basis,pivot+rotation_basis*(tr.origin-pivot))
func frames_world()->PackedFloat32Array:
	var result:=PackedFloat32Array();result.resize(147)
	for i in 21:
		var t:Transform3D=nodes[i].global_transform
		var p:=t.origin;var q:=ZUP.inverse()*t.basis.orthonormalized().get_rotation_quaternion();var j:=i*7
		result[j]=p.x;result[j+1]=-p.z;result[j+2]=p.y;result[j+3]=q.x;result[j+4]=q.y;result[j+5]=q.z;result[j+6]=q.w
	return result
