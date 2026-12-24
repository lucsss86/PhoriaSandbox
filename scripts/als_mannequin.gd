extends RefCounted
## One shared ALS mesh; native bodies drive the skin with per-body bind calibration.
const Rig=preload("res://scripts/als_port/physical_rig.gd")
const SOURCE="res://addons/godot_als/character/als_character.glb"
const IDLE_RATE:=30.0
var host_ref:WeakRef
var host:
	get:return host_ref.get_ref()
var cache:Dictionary={}
var source_root:Node
var source:Skeleton3D
var model:MeshInstance3D
var idle:Animation
var remapped:ArrayMesh
var fp_mesh:ArrayMesh
var authored_rig:Array=[]
var authored_joints:=PackedFloat32Array()
var authored_edits:=PackedFloat32Array()
func _init(h):host_ref=weakref(h)
func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(source_root):source_root.free()
func _find(n:Node,kind:String):
	if n.is_class(kind):return n
	for c in n.get_children():
		var found=_find(c,kind)
		if found!=null:return found
	return null
func _ensure_source()->bool:
	if is_instance_valid(source_root):return source!=null and model!=null and idle!=null
	source_root=load(SOURCE).instantiate()
	source_root.name="ALSSharedSource"
	source_root.process_mode=Node.PROCESS_MODE_DISABLED
	source_root.hide()
	host.add_child(source_root)
	source=_find(source_root,"Skeleton3D");model=_find(source_root,"MeshInstance3D")
	var player:AnimationPlayer=_find(source_root,"AnimationPlayer")
	if source==null or model==null or player==null or not player.has_animation("idle"):return false
	idle=player.get_animation("idle")
	return true
func _arr(v:Vector3)->Array:return [v.x,v.y,v.z]
func _frame(f:PackedFloat32Array,i:int)->Transform3D:
	var j:int=i*7
	return Transform3D(Basis(Rig.AXIS.inverse()*Rig.quat([f[j+3],f[j+4],f[j+5],f[j+6]])),Vector3(f[j],f[j+2],-f[j+1]))
func _fit_rig(a:Dictionary,frames:PackedFloat32Array)->void:
	# Resized SDK actors expose actual center frames and dimensions, but the
	# studio's copied joint anchors previously remained at Average size.
	var reference:Array=authored_rig;var r:Array=a.rig
	var root:=Vector3(frames[0],frames[1],frames[2]);var origin:=Rig.vec(reference[0].frame.pos)
	for i in range(21):
		var j:int=i*7;var p:=Vector3(frames[j],frames[j+1],frames[j+2]);var q:=Rig.quat([frames[j+3],frames[j+4],frames[j+5],frames[j+6]])
		r[i].frame={"pos":_arr(p-root+origin),"rot":[q.x,q.y,q.z,q.w]}
		if i==0:continue
		var parent:int=r[i].parent;var k:int=parent*7
		var pp:=Vector3(frames[k],frames[k+1],frames[k+2]);var pq:=Rig.quat([frames[k+3],frames[k+4],frames[k+5],frames[k+6]])
		var base:Dictionary=reference[i];var scale:float=float(r[i].half)/float(base.half) if float(base.half)>.0001 else float(r[i].radius)/maxf(.001,float(base.radius))
		var anchor:=Rig.vec(base.anchor)*scale
		r[i].anchor=_arr(anchor);r[i].anchor_parent=_arr(pq.inverse()*(p+q*anchor-pp))
# Fit the existing native SDK build to ALS anatomical joints, not a wider skin.
func _prepare_native()->bool:
	if not authored_joints.is_empty():return true
	if not _ensure_source():return false
	var mapping=Rig.new()
	if not mapping.bind(source,host.rig):return false
	var root:Vector3=Rig.rest_joint(host.rig,0)
	var joints:=PackedFloat32Array();var edits:=PackedFloat32Array()
	for i in range(21):
		var p:Vector3=Rig.rest_joint(host.rig,i)
		if i>0:p=root+Rig.native(mapping.source_rest[i].origin-mapping.source_rest[0].origin)
		joints.append_array(PackedFloat32Array([p.x,p.y,p.z]))
		edits.append_array(PackedFloat32Array([0,0,0,1,1]))
	# Fit a more upright native shoulder girdle. Preserve height, width,
	# and the original hip/leg landmarks; spread the correction along the spine.
	for i in [7,8,9,10,11,12,13,14,15,16,17,18,19,20]:
		var fraction:float=clampf((joints[i*3+2]-joints[0*3+2])/.58,0.0,1.0) if i<13 else 1.0
		joints[i*3+1]+=(0.050 if i<13 else .065)*fraction
	# The imported ALS mesh is authored in an A-pose. Fit the physical
	# arm chain in its actual relaxed resting shape, keeping the original
	# visual landmarks and segment lengths for skin calibration.
	for upper in [14,18]:
		var shoulder:=Vector3(joints[upper*3],joints[upper*3+1],joints[upper*3+2])
		var elbow:=Vector3(joints[(upper+1)*3],joints[(upper+1)*3+1],joints[(upper+1)*3+2])
		var wrist:=Vector3(joints[(upper+2)*3],joints[(upper+2)*3+1],joints[(upper+2)*3+2])
		var lateral:float=signf(elbow.x-shoulder.x)
		var new_elbow:=shoulder+Vector3(lateral*.18,-.25,-1.0).normalized()*shoulder.distance_to(elbow)
		var new_wrist:=new_elbow+Vector3(lateral*.08,-.35,-1.0).normalized()*elbow.distance_to(wrist)
		for j in range(3):
			joints[(upper+1)*3+j]=new_elbow[j]
			joints[(upper+2)*3+j]=new_wrist[j]
	if not host.runtime.has_method("spawn_bound"):return false
	# Cache a real fitted Average body once; resized bodies use the same base.
	var id:int=host.runtime.spawn_bound(Vector3.ZERO,"Average",0,PackedFloat32Array(),joints,77.0,edits)
	if id<0:return false
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	var dims:PackedFloat32Array=host.runtime.body_dimensions(id)
	host.runtime.remove(id)
	if f.size()!=147 or dims.size()!=63:return false
	var r:Array=host.rig.duplicate(true)
	var shift:=Vector3(f[0],f[1],f[2])-root
	for i in range(21):
		var j:int=i*7;var p:=Vector3(f[j],f[j+1],f[j+2]);var q:=Rig.quat([f[j+3],f[j+4],f[j+5],f[j+6]])
		var part:Dictionary=r[i];var ratio:float=dims[i*3+1]/maxf(.001,float(part.radius))
		part.mass=dims[i*3];part.radius=dims[i*3+1];part.half=dims[i*3+2]
		part.frame={"pos":_arr(p),"rot":[q.x,q.y,q.z,q.w]}
		if part.get("boxed")!=null:part.boxed=_arr(Rig.vec(part.boxed)*ratio)
		if i==0:continue
		var k:int=int(part.parent)*7;var pp:=Vector3(f[k],f[k+1],f[k+2]);var pq:=Rig.quat([f[k+3],f[k+4],f[k+5],f[k+6]])
		var pivot:=Vector3(joints[i*3],joints[i*3+1],joints[i*3+2])+shift
		part.anchor=_arr(q.inverse()*(pivot-p));part.anchor_parent=_arr(pq.inverse()*(pivot-pp))
	authored_rig=r;authored_joints=joints;authored_edits=edits
	return true
func spawn_native(pos:Vector3,body:String,custom:PackedFloat32Array)->int:
	if not _prepare_native():return -1
	return host.runtime.spawn_bound(pos,body,randi(),custom,authored_joints,77.0,authored_edits)
func _bone_part(i:int)->int:
	while i>=0:
		var name:String=source.get_bone_name(i)
		var part:int=Rig.NAMES.find(name)
		if name=="spine_01":part=7
		if name=="spine_02":part=9
		if name=="spine_03":part=10
		# Twist bones can be siblings rather than children of their limb.
		for limb in ["thigh","calf","upperarm","lowerarm"]:
			if name.begins_with(limb+"_twist"):
				part=Rig.NAMES.find(limb+"_"+name.get_slice("_",name.get_slice_count("_")-1))
		if part>=0:return part
		i=source.get_bone_parent(i)
	return 0
func _shared_mesh()->ArrayMesh:
	if remapped!=null:return remapped
	var out:=ArrayMesh.new();var binds:=PackedInt32Array()
	for i in range(model.skin.get_bind_count()):
		var bone:int=model.skin.get_bind_bone(i)
		if bone<0:bone=source.find_bone(model.skin.get_bind_name(i))
		binds.append(_bone_part(bone))
	# Combine only matching indexed triangle surfaces, keeping every attribute
	# and vertex weight. Incompatible or unindexed surfaces remain separate.
	var groups:Array[Dictionary]=[]
	for surface in range(model.mesh.get_surface_count()):
		var arrays:Array=model.mesh.surface_get_arrays(surface)
		var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
		for i in range(bones.size()):bones[i]=binds[bones[i]]
		arrays[Mesh.ARRAY_BONES]=bones
		var format:int=model.mesh.surface_get_format(surface)
		var flags:int=format&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var material:Material=model.mesh.surface_get_material(surface)
		var indexed:bool=arrays[Mesh.ARRAY_INDEX]!=null and not arrays[Mesh.ARRAY_INDEX].is_empty()
		var group_index:int=-1
		if indexed and model.mesh.get_blend_shape_count()==0:
			for g in range(groups.size()):
				if groups[g].indexed and groups[g].format==format and groups[g].material==material:
					group_index=g;break
		if group_index<0:
			groups.append({"arrays":arrays,"format":format,"flags":flags,"material":material,"indexed":indexed})
			continue
		var dst:Array=groups[group_index].arrays
		var offset:int=dst[Mesh.ARRAY_VERTEX].size()
		for slot in range(Mesh.ARRAY_MAX):
			if arrays[slot]==null:continue
			if slot==Mesh.ARRAY_INDEX:
				var indices:PackedInt32Array=arrays[slot]
				for k in range(indices.size()):indices[k]+=offset
				dst[slot].append_array(indices)
			else:dst[slot].append_array(arrays[slot])
		groups[group_index].arrays=dst
	for group in groups:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,group.arrays,[],{},group.flags)
		out.surface_set_material(out.get_surface_count()-1,group.material)
	remapped=out;return out
# Use the authored forearm/hand triangles for the local first-person view.
# The full-body mesh stays available to other cameras and casts its own shadows.
func first_person_mesh()->ArrayMesh:
	if fp_mesh!=null:return fp_mesh
	var original:ArrayMesh=_shared_mesh();fp_mesh=ArrayMesh.new()
	for surface in range(original.get_surface_count()):
		var a:Array=original.surface_get_arrays(surface)
		var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var bones:PackedInt32Array=a[Mesh.ARRAY_BONES];var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
		var count:int=a[Mesh.ARRAY_VERTEX].size()
		if count==0 or ids.is_empty() or bones.is_empty():continue
		var influences:int=bones.size()/count
		var keep:=PackedByteArray();keep.resize(count)
		for v in range(count):
			var weight:=0.0
			for k in range(influences):
				var at:int=v*influences+k
				if bones[at] in [15,16,19,20]:weight+=weights[at]
			keep[v]=1 if weight>.50 else 0
		var indices:=PackedInt32Array()
		for k in range(0,ids.size(),3):
			if keep[ids[k]] and keep[ids[k+1]] and keep[ids[k+2]]:indices.append(ids[k]);indices.append(ids[k+1]);indices.append(ids[k+2])
		if indices.is_empty():continue
		# Compact the subset rather than duplicating all full-body vertex buffers.
		var remap:=PackedInt32Array();remap.resize(count);remap.fill(-1)
		var used:=PackedInt32Array()
		for k in range(indices.size()):
			var old:int=indices[k]
			if remap[old]<0:remap[old]=used.size();used.append(old)
			indices[k]=remap[old]
		for slot in range(Mesh.ARRAY_INDEX):
			if a[slot]==null or a[slot].is_empty():continue
			var stride:int=a[slot].size()/count
			var compact:Variant=a[slot].duplicate();compact.resize(used.size()*stride)
			for v in range(used.size()):
				for k in range(stride):compact[v*stride+k]=a[slot][used[v]*stride+k]
			a[slot]=compact
		a[Mesh.ARRAY_INDEX]=indices
		fp_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},original.surface_get_format(surface)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		fp_mesh.surface_set_material(fp_mesh.get_surface_count()-1,original.surface_get_material(surface))
	return fp_mesh
func _sample_idle(t:float,tracks:Array)->void:
	for i in range(source.get_bone_count()):source.reset_bone_pose(i)
	for item in tracks:
		var i:int=item[0];var track:int=item[1]
		match idle.track_get_type(track):
			Animation.TYPE_ROTATION_3D:source.set_bone_pose_rotation(i,idle.rotation_track_interpolate(track,t))
			Animation.TYPE_POSITION_3D:source.set_bone_pose_position(i,idle.position_track_interpolate(track,t))
			Animation.TYPE_SCALE_3D:source.set_bone_pose_scale(i,idle.scale_track_interpolate(track,t))
	source.force_update_all_bone_transforms()
# Match the hip midpoints and direction with a rigid bind at default size.
# Only deliberately resized body presets may scale this anatomical width.
func _pelvis_bind(mapping,r:Array,reference:Transform3D,radial:float)->Transform3D:
	var inv:=reference.affine_inverse()
	var left:Vector3=inv*mapping.source_rest[1].origin
	var right:Vector3=inv*mapping.source_rest[4].origin
	var l:=Rig.vec(r[1].anchor_parent);var rr:=Rig.vec(r[4].anchor_parent)
	var mid:Vector3=(left+right)*.5;var dst_mid:Vector3=(l+rr)*.5
	var x:Vector3=left-right;var dx:Vector3=l-rr
	if x.length_squared()<.00000001 or dx.length_squared()<.00000001:return inv
	var width:float=dx.length()/x.length()
	# Uniform width at average size (1:1), rather than a sheared pelvis.
	var correction:=Basis(Quaternion(x.normalized(),dx.normalized())).scaled(Vector3.ONE*width)
	return Transform3D(correction,dst_mid-correction*mid)*inv
# Exact endpoint fit for hip->knee and knee->ankle. Native anchor axes need
# not coincide with capsule Y, especially after custom body resizing.
func _leg_bind(mapping,r:Array,i:int,reference:Transform3D,radial:float)->Transform3D:
	var inv:=reference.affine_inverse()
	var child:int=Rig.CHILD[i]
	var src:Vector3=inv*mapping.source_rest[child].origin
	var dst:Vector3=Rig.vec(r[child].anchor_parent)-Rig.vec(r[i].anchor)
	if src.length_squared()<.00000001 or dst.length_squared()<.00000001:return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*radial),Vector3.ZERO)*inv
	var axis:=src.normalized();var stretch:=dst.length()/src.length()-radial
	var scale:=Basis(Vector3.RIGHT*radial+axis*axis.x*stretch,Vector3.UP*radial+axis*axis.y*stretch,Vector3.BACK*radial+axis*axis.z*stretch)
	var correction:=Basis(Quaternion(axis,dst.normalized()))*scale
	return Transform3D(correction,Vector3.ZERO)*inv
func _calibrate(r:Array)->Dictionary:
	var mapping=Rig.new()
	if not mapping.bind(source,r):return {}
	var skin:=Skin.new();var sizes:Array[Vector3]=[];var local_anchors:Array[Vector3]=[]
	for i in range(21):
		var src:Transform3D=mapping.source_rest[i]
		var q:Quaternion=(Rig.AXIS.inverse()*Rig.nq(src.basis.get_rotation_quaternion())*mapping.offsets[i]).normalized()
		var reference:=Transform3D(Basis(q),src.origin)
		var base:Dictionary=authored_rig[i];var target:Dictionary=r[i]
		var radial:float=float(target.radius)/maxf(.001,float(base.radius))
		var axial:float=(float(target.half)+float(target.radius))/maxf(.001,float(base.half)+float(base.radius))
		var child:int=Rig.CHILD[i]
		if child>=0 and i in [1,2,4,5,13,14,15,17,18,19]:
			# Actual hip-knee/ankle and shoulder-elbow/wrist spans, not capsule bounds.
			axial=(mapping.anchors[child]-mapping.own[i]).length()/maxf(.001,src.origin.distance_to(mapping.source_rest[child].origin))
		var size:=Vector3(radial,axial,radial)
		if target.get("boxed")!=null:size=Rig.vec(target.boxed)/Rig.vec(base.boxed)
		var bind_pose:=reference.affine_inverse()
		if i==0:
			bind_pose=_pelvis_bind(mapping,r,reference,radial)
			size=Vector3.ONE
		elif i in [1,2,4,5,7,8,9,10,11,13,14,15,17,18,19]:
			bind_pose=_leg_bind(mapping,r,i,reference,radial)
			size=Vector3.ONE
		sizes.append(size);local_anchors.append(Rig.vec(target.anchor) if i>0 else Vector3.ZERO)
		skin.add_bind(i,bind_pose)
	# Sample the exact imported A_Als_Idle clip once per body geometry. No hidden
	# AnimationTree, Skeleton3D or motor per NPC, and no per-frame mesh baking.
	var tracks:Array=[]
	for track in range(idle.get_track_count()):
		if idle.track_get_type(track) not in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D,Animation.TYPE_SCALE_3D]:continue
		var path:NodePath=idle.track_get_path(track)
		if path.get_subname_count()!=1:continue
		var bone:int=source.find_bone(path.get_subname(0))
		if bone>=0:tracks.append([bone,track])
	var samples:Array[PackedFloat32Array]=[]
	var headings:=PackedFloat64Array()
	var sample_rotations:Array[Array]=[]
	var count:int=maxi(2,ceili(idle.length*IDLE_RATE))
	for n in range(count):
		_sample_idle(float(n)*idle.length/count,tracks)
		var f:PackedFloat32Array=mapping.sample().duplicate()
		if f.size()!=147:return {}
		samples.append(f)
		headings.append(host.recovery._body_heading(f))
		var qs:Array[Quaternion]=[]
		for i in range(21):qs.append(host.recovery._q(f,i))
		sample_rotations.append(qs)
	for i in range(source.get_bone_count()):source.reset_bone_pose(i)
	source.force_update_all_bone_transforms()
	var neutral:PackedFloat32Array=mapping.sample().duplicate()
	var neutral_rotations:Array[Quaternion]=[]
	for i in range(21):neutral_rotations.append(host.recovery._q(neutral,i))
	return {"neutral_rotations":neutral_rotations,"neutral_heading":host.recovery._body_heading(neutral),"skin":skin,"sizes":sizes,"anchors":local_anchors,"idle":samples,"headings":headings,"rotations":sample_rotations,"parents":mapping.parents,"parent_anchors":mapping.anchors,"own_anchors":mapping.own,"duration":idle.length,"source_asset":idle.get_meta("source_asset","")}
func attach(id:int)->bool:
	var a:Dictionary=host.agents[id]
	var frames:PackedFloat32Array=host.runtime.part_frames(id)
	if frames.size()!=147 or not _ensure_source():return false
	if a.body!="Average":_fit_rig(a,frames)
	# Round native float noise and exclude mass: same shape shares skin and idle.
	var shape:=PackedFloat32Array()
	for p in a.rig:
		for v in [float(p.radius),float(p.half)]+p.anchor+p.anchor_parent+p.frame.rot+p.get("boxed",[]):shape.append(snappedf(float(v),.00001))
	var key:String=str(shape)
	if not cache.has(key):
		var data:Dictionary=_calibrate(a.rig)
		if data.is_empty():return false
		if cache.size()>=24:cache.erase(cache.keys()[0])
		cache[key]=data
	var fit:Dictionary=cache[key]
	var skeleton:=Skeleton3D.new();skeleton.name="ALSNativeSkin";a.root.add_child(skeleton)
	for i in range(21):skeleton.add_bone("native_"+str(i));skeleton.set_bone_pose_scale(i,fit.sizes[i])
	var mesh:=MeshInstance3D.new();mesh.name="ALSMannequin";mesh.mesh=_shared_mesh();mesh.skin=fit.skin;a.root.add_child(mesh);mesh.skeleton=mesh.get_path_to(skeleton)
	# Bounds follow the pelvis instead of the spawn point; generous enough for
	# stretched poses and physical falls, avoiding distant actor disappearance.
	var radius:float=2.0*maxf(1.0,float(a.rig[1].half)/maxf(.001,float(host.rig[1].half)))
	mesh.custom_aabb=AABB(Vector3.ONE*-radius,Vector3.ONE*radius*2.0)
	for node in a.nodes:node.set_meta("custom_proxy_layers",node.layers);node.layers=0;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for eye in a.face:eye.queue_free()
	a.face=[];a["als_skin"]={"skeleton":skeleton,"fit":fit,"mesh":mesh,"idle_owned":false}
	return true
func update(a:Dictionary)->void:
	var data:Dictionary=a.als_skin;var fit:Dictionary=data.fit
	var pelvis:Vector3=a.nodes[0].position
	data.skeleton.position=pelvis;data.mesh.position=pelvis
	for i in range(21):
		var t:Transform3D=a.nodes[i].transform
		data.skeleton.set_bone_pose_position(i,t.origin+t.basis*fit.anchors[i]-pelvis)
		data.skeleton.set_bone_pose_rotation(i,t.basis.get_rotation_quaternion())
	data.mesh.visible=a.nodes[0].visible
func idle_target(id:int,time:float,actual:PackedFloat32Array=PackedFloat32Array())->PackedFloat32Array:
	var a:Dictionary=host.agents[id];var fit:Dictionary=a.als_skin.fit
	var samples:Array=fit.idle;var phase:float=fposmod(time,fit.duration)/fit.duration*samples.size()
	var first:int=floori(phase);var alpha:float=phase-first
	var second:int=(first+1)%samples.size()
	var f:PackedFloat32Array=samples[first];var next:PackedFloat32Array=samples[second]
	if actual.is_empty():actual=host.runtime.part_frames(id)
	if actual.size()!=147:return PackedFloat32Array()
	var recovery=host.recovery
	var heading:float=recovery._body_heading(actual)
	var turn:=Quaternion(Vector3.BACK,heading-float(fit.headings[first]))
	var origin:Vector3=recovery._p(actual,0)-turn*recovery._p(f,0).lerp(recovery._p(next,0),alpha)
	var out:=PackedFloat32Array();out.resize(147)
	var neutral_turn:=Quaternion(Vector3.BACK,heading-float(fit.neutral_heading))
	# Side is the fitted left-to-right hip axis; native Z is up.
	var side:=Vector3(cos(heading),sin(heading),0)
	var forward:=Vector3(-side.y,side.x,0)
	for i in range(21):
		var q:Quaternion=(turn*fit.rotations[first][i].slerp(fit.rotations[second][i],alpha)).normalized()
		# Keep breathing from the authored idle but reduce upper-spine rounding.
		if i in [7,8,9,10,11,12]:
			q=q.slerp((neutral_turn*fit.neutral_rotations[i]).normalized(),.85)
			if i<12:
				var axis:Vector3=fit.parent_anchors[i+1]-fit.own_anchors[i]
				if axis.length_squared()>.000001:
					var d:Vector3=(q*axis).normalized()
					# Upright upper body: retain a small natural spinal curve.
					var want:float=0.025 if i<10 else -0.055
					var aim:Vector3=(Vector3.BACK+forward*want+side*clampf(d.dot(side),-.035,.035)).normalized()
					q=(Quaternion(d,aim)*q).normalized()
		# Swing the fitted native segment axis, not the rendered skin. Clavicles
		# stay broad and the arms rest closer to the sides, with slight elbow flex.
		if i in [13,14,15,17,18,19]:
			var child:int=Rig.CHILD[i]
			var axis:Vector3=fit.parent_anchors[child]-fit.own_anchors[i]
			var lateral:Vector3=side*(-1.0 if i<17 else 1.0)
			var aim:Vector3
			if i in [13,17]:aim=lateral*.98-forward*.04-Vector3.BACK*.07
			elif i in [14,18]:aim=lateral*.16+forward*0.23-Vector3.BACK
			else:aim=lateral*.045+forward*0.38-Vector3.BACK
			if axis.length_squared()>.000001:
				q=(Quaternion((q*axis).normalized(),aim.normalized())*q).normalized()
		if i in [16,20]:
			var parent:int=fit.parents[i]
			var old_parent:Quaternion=(turn*fit.rotations[first][parent].slerp(fit.rotations[second][parent],alpha)).normalized()
			q=(recovery._q(out,parent)*old_parent.inverse()*q).normalized()
		var p:Vector3
		if i==0:p=origin+turn*recovery._p(f,0).lerp(recovery._p(next,0),alpha)
		else:
			var parent:int=fit.parents[i]
			p=recovery._p(out,parent)+recovery._q(out,parent)*fit.parent_anchors[i]-q*fit.own_anchors[i]
		recovery._write(out,i,p,q)
	return out
func idle_tick(id:int,eligible:bool,foreign:bool,time:float,actual:PackedFloat32Array=PackedFloat32Array())->void:
	var d:Dictionary=host.agents[id].als_skin
	if eligible:
		# Stable pose has a 180ms hold. Sample at 30Hz while idle only.
		if d.get("idle_owned",false) and absf(time-float(d.get("sample_time",-1.0)))<.032:return
		d.sample_time=time
		var f:PackedFloat32Array=idle_target(id,time,actual)
		if f.size()==147:
			# Low-priority muscle target: native balance, hazards and reactions win.
			if host.runtime.has_method("stable_combat"):
				var weights:=PackedFloat32Array();weights.resize(21)
				for i in range(7,21):weights[i]=.78 if i<13 else .88
				d.idle_owned=host.runtime.stable_combat(id,f,weights,2,.18)>=0
			elif host.runtime.has_method("soft_idle"):d.idle_owned=host.runtime.soft_idle(id,f,.98,.23,.78,.90)>=0
			else:d.idle_owned=host.runtime.stable_pose(id,f,.85,.23,.55)>=0
	elif d.idle_owned:
		if not foreign:host.creator_mods.Author.stop_idle(host.runtime,id)
		d.idle_owned=false
