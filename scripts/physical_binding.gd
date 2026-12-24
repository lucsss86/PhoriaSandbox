extends RefCounted
## Independent visual weights and native physical authoring. All poses remain native.
const Intelligence=preload("res://scripts/rig_intelligence.gd")
const Author=preload("res://scripts/creator_authoring.gd")
const IdleDriver=preload("res://scripts/rig_idle_driver.gd")
const ZUP=Quaternion(Vector3.RIGHT,-PI/2.0)
const DEFAULT=[0.0,0.0,0.0,1.0,1.0]

static func enabled(d:Dictionary)->bool:
	return d.has("physical_binding")

static func fresh()->Dictionary:
	var edits:Array=[]
	for i in range(21):edits.append(DEFAULT.duplicate())
	return {"edits":edits,"joints":[]}

# Optional version-one field; older mods without rotations remain byte-compatible.
static func rotation(d:Dictionary,index:int)->Quaternion:
	var rows:Array=d.get("physical_binding",{}).get("rotations",[])
	return Author.quat(rows[index]) if rows.size()==21 else Quaternion.IDENTITY

static func set_rotation(d:Dictionary,index:int,q:Quaternion)->void:
	var b:Dictionary=d.physical_binding
	if b.get("rotations",[]).size()!=21:
		b.rotations=[]
		for i in range(21):b.rotations.append([0.0,0.0,0.0,1.0])
	var v:Quaternion=q.normalized();b.rotations[index]=[v.x,v.y,v.z,v.w]

static func rotated(d:Dictionary)->bool:
	for q in d.get("physical_binding",{}).get("rotations",[]):
		if absf(float(q[0]))+absf(float(q[1]))+absf(float(q[2]))>0.000001:return true
	return false

static func valid(d:Dictionary)->bool:
	if not enabled(d):return true
	var b:Variant=d.physical_binding
	if not b is Dictionary:return false
	var edits:Variant=b.get("edits",[])
	var joints:Variant=b.get("joints",[])
	if not edits is Array or edits.size()!=21 or not joints is Array or joints.size() not in [0,21]:return false
	for row in edits:
		if not row is Array or row.size()!=5:return false
		for i in range(5):
			if not Author.number(row[i],-0.5 if i<3 else 0.35,0.5 if i<3 else 2.5):return false
	var rotations:Variant=b.get("rotations",[])
	if not rotations is Array or rotations.size() not in [0,21]:return false
	for q in rotations:
		if not q is Array or q.size()!=4:return false
		var norm:float=0.0
		for v in q:
			if not Author.number(v,-1.001,1.001):return false
			norm+=float(v)*float(v)
		if absf(norm-1.0)>0.01:return false
	for p in joints:
		if not p is Array or p.size()!=3:return false
		for x in p:
			if not Author.number(x,-8,8):return false
	for i in range(1,joints.size()):
		if Author.point(joints[i]).distance_to(Author.point(joints[Author.PARENTS[i]]))<0.005:return false
	return true

static func manual(d:Dictionary)->bool:
	if not enabled(d):return false
	if d.get("rig_intelligence",0)==1 or rotated(d) or not d.physical_binding.joints.is_empty() or absf(float(d.get("weight",77))-77)>0.001:return true
	for row in d.physical_binding.edits:
		for i in range(5):
			if absf(float(row[i])-float(DEFAULT[i]))>0.00001:return true
	return false

static func spawn(rt,d:Dictionary,at:Vector3,body:String,seed:int=0,custom:PackedFloat32Array=PackedFloat32Array(),fit:Dictionary={})->int:
	if not enabled(d) or not valid(d):return -1
	if rt.has_method("spawn_bound"):
		var edits:=PackedFloat32Array()
		var joints:=PackedFloat32Array()
		var with_rotation:bool=rotated(d)
		if with_rotation and not rt.has_method("binding_rotation_support"):return -1
		for i in range(21):
			for x in fit.get("collider_edits",d.physical_binding.edits)[i]:edits.append(float(x))
			if with_rotation:
				var q:Quaternion=rotation(d,i)
				edits.append_array(PackedFloat32Array([q.x,q.y,q.z,q.w]))
		var effective:Array=d.physical_binding.joints
		if effective.is_empty() and d.get("rig_intelligence",0)==1 and not d.physical_binding.get("stock_joints",false):
			effective=Intelligence.neutral_joints(d.bones)
			# Only the symmetric A-pose arm profile needs a separate physical
			# resting arm chain. Preserve the original visual bind landmarks and legs.
			if IdleDriver.arm_profile(d):
				for i in [14,18]:
					var shoulder:=Author.point(d.bones[i]);var elbow:=Author.point(d.bones[i+1]);var hand:=Author.point(d.bones[i+2]);var side:=signf(elbow.x-shoulder.x)
					var u:=Vector3(side*.25,-.96,-.06).normalized()*shoulder.distance_to(elbow)
					var l:=Vector3(side*.05,-.94,.32).normalized()*elbow.distance_to(hand)
					effective[i+1]=Author.xyz(shoulder+u);effective[i+2]=Author.xyz(shoulder+u+l)
		for p in effective:joints.append_array(PackedFloat32Array([p[0],-float(p[2]),p[1]]))
		return rt.spawn_bound(at,body,seed,custom,joints,float(d.get("weight",77)),edits)
	# Stock body binding is usable on old bridges; never silently ignore authored edits.
	if manual(d):return -1
	return rt.spawn(at,0.0) if body=="Average" else rt.spawn_body(at,0.0,body,seed,custom)

static func capture_reference(rt,d:Dictionary,rig:Array=[])->Dictionary:
	var id:int=spawn(rt,d,Vector3.ZERO,"Average")
	if id<0:return {}
	var f:PackedFloat32Array=rt.part_frames(id)
	var dims:PackedFloat32Array=rt.body_dimensions(id)
	rt.remove(id)
	if f.size()!=147 or dims.size()!=63:return {}
	return {"frames":f,"dims":dims,"rig":rig}

static func configure(skeleton:Skeleton3D,model:MeshInstance3D,binding_reference:Dictionary,dims:PackedFloat32Array,frames:PackedFloat32Array,d:Dictionary={})->Dictionary:
	if binding_reference.is_empty() or dims.size()!=63 or frames.size()!=147 or skeleton.get_bone_count()!=21:return {}
	if d.get("rig_intelligence",0)==1 and binding_reference.get("rig",[]).size()==21:
		return configure_intelligent(skeleton,model,binding_reference,dims,frames,d)
	var old:PackedFloat32Array=binding_reference.dims
	var rest:PackedFloat32Array=binding_reference.frames
	var skin:=Skin.new()
	var scales:Array[Vector3]=[]
	for i in range(21):
		var t:=Transform3D(Basis(Author.physical_rot(rest,i)),Author.physical_pos(rest,i))
		skeleton.set_bone_rest(i,t)
		skin.add_bind(i,t.affine_inverse())
		var radial:float=dims[i*3+1]/maxf(old[i*3+1],0.0001)
		var axial:float=(dims[i*3+1]+dims[i*3+2])/maxf(old[i*3+1]+old[i*3+2],0.0001)
		scales.append(Vector3(radial,axial,radial))
	model.skin=skin
	var state:Dictionary={"scales":scales}
	drive(skeleton,frames,state)
	return state

static func drive(skeleton:Skeleton3D,frames:PackedFloat32Array,state:Dictionary)->void:
	if frames.size()!=147 or state.is_empty():return
	# Reject an invalid packet atomically rather than poisoning the rendered skin.
	for x in frames:
		if not is_finite(x):return
	for i in range(21):
		var j:int=i*7+3
		var norm:float=frames[j]*frames[j]+frames[j+1]*frames[j+1]+frames[j+2]*frames[j+2]+frames[j+3]*frames[j+3]
		if norm<0.8 or norm>1.2:return
	var origin:=Vector3.ZERO
	if state.has("mesh"):
		origin=Author.physical_pos(frames,0);skeleton.position=origin;state.mesh.position=origin
	for i in range(21):
		skeleton.set_bone_pose_position(i,Author.physical_pos(frames,i)-origin)
		skeleton.set_bone_pose_rotation(i,Author.physical_rot(frames,i))
		skeleton.set_bone_pose_scale(i,state.scales[i])

# Native joint pivots derived from the actual fitted child capsule anchors.
static func own_anchor(rig:Array,dims:PackedFloat32Array,i:int)->Vector3:
	if i==0:return Vector3.ZERO
	var p:Dictionary=rig[i];var half:float=float(p.half)
	var scale:float=dims[i*3+2]/half if half>.0001 else dims[i*3+1]/maxf(.0001,float(p.radius))
	return Author.point(p.anchor)*scale
static func world_pivot(rig:Array,dims:PackedFloat32Array,f:PackedFloat32Array,i:int)->Vector3:
	return Author.physical_pos(f,i)+Author.physical_rot(f,i)*own_anchor(rig,dims,i)
static func axial_map(source:Vector3,target:Vector3,radial:float,ref:Basis)->Basis:
	var src:Vector3=ref*source
	if src.length()<.0001 or target.length()<.0001:return ref.scaled(Vector3.ONE*radial)
	var n:Vector3=src.normalized();var delta:float=target.length()/src.length()-radial
	var stretch:=Basis(Vector3.RIGHT*radial+n*n.x*delta,Vector3.UP*radial+n*n.y*delta,Vector3.BACK*radial+n*n.z*delta)
	return Basis(Quaternion(n,target.normalized()))*stretch*ref
static func pair_map(sx:Vector3,sy:Vector3,tx:Vector3,ty:Vector3,radial:float)->Basis:
	if sx.length()<.0001 or sy.length()<.0001 or tx.length()<.0001 or ty.length()<.0001:return Basis.IDENTITY.scaled(Vector3.ONE*radial)
	var sn:Vector3=sx.normalized();var tn:Vector3=tx.normalized()
	var sz:Vector3=sn.cross(sy).normalized();var tz:Vector3=tn.cross(ty).normalized()
	if sz.length_squared()<.5 or tz.length_squared()<.5:return axial_map(sx,tx,radial,Basis.IDENTITY)
	var s:=Basis(sx,sy,sz);var t:=Basis(tx,ty,tz*radial)
	return t*s.inverse()
static func intelligent_skin(reference:Dictionary,dims:PackedFloat32Array,frames:PackedFloat32Array,d:Dictionary)->Dictionary:
	var rig:Array=reference.rig;var base:PackedFloat32Array=reference.dims;var rest:PackedFloat32Array=reference.frames
	var bones:Array=d.bones;var skin:=Skin.new();var joints:Array[Vector3]=[]
	for i in range(21):joints.append(world_pivot(rig,dims,frames,i))
	for i in range(21):
		var q:Quaternion=Author.physical_rot(frames,i);var inv:=Basis(q.inverse());var center:Vector3=Author.physical_pos(frames,i)
		var src:Vector3=Author.point(bones[i]);var dst:Vector3=inv*(joints[i]-center)
		var radial:float=clampf(dims[i*3+1]/maxf(base[i*3+1],.0001),.2,4.0)
		var ref:=Basis(Author.physical_rot(rest,i).inverse())
		var linear:Basis=ref.scaled(Vector3.ONE*radial);var child:int=Author.NEXT[i]
		if child>=0:
			linear=axial_map(Author.point(bones[child])-src,inv*(joints[child]-joints[i]),radial,ref)
		if i in [16,20]:
			var parent:int=Author.PARENTS[i]
			var source_axis:Vector3=src-Author.point(bones[parent]);var target_axis:Vector3=inv*(joints[i]-joints[parent])
			if source_axis.length()>.0001 and target_axis.length()>.0001:
				linear=Basis(Quaternion((ref*source_axis).normalized(),target_axis.normalized()))*ref.scaled(Vector3.ONE*radial)
		# Hip and shoulder girdles must retain the two side anchors together.
		if i in [0,10]:
			var l:int=1 if i==0 else 13;var r:int=4 if i==0 else 17
			var sm:Vector3=(Author.point(bones[l])+Author.point(bones[r]))*.5;var tm:Vector3=(joints[l]+joints[r])*.5
			linear=pair_map(Author.point(bones[l])-Author.point(bones[r]),Author.point(bones[child])-sm,inv*(joints[l]-joints[r]),inv*(joints[child]-tm),radial)
			src=sm;dst=inv*(tm-center)
			# On extended production skeletons, the chest pivot may be well
			# below the clavicle midpoint. Share the remaining anchor error
			# across the girdle instead of concentrating it in one seam.
			if i==10 and d.get("semantic_rig",false):
				var residual:Vector3=inv*(joints[i]-center)-(linear*(Author.point(bones[i])-src)+dst)
				dst+=residual*.5
		skin.add_bind(i,Transform3D(linear,dst-linear*src))
	return {"skin":skin,"joints":joints}

static func configure_intelligent(skeleton:Skeleton3D,model:MeshInstance3D,reference:Dictionary,dims:PackedFloat32Array,frames:PackedFloat32Array,d:Dictionary)->Dictionary:
	var visual_frames:PackedFloat32Array=reference.get("pose_frames",frames)
	var visual_dims:PackedFloat32Array=reference.get("pose_dims",dims)
	var result:=intelligent_skin(reference,visual_dims,visual_frames,d)
	var skin:Skin=result.skin;var scales:Array[Vector3]=[]
	var shifts:=collider_shifts(reference,frames)
	for i in range(21):
		if d.get("region_fit",false) and reference.has("pose_frames"):
			# Compensate the entire physical rest transform, including manual rotations.
			# This keeps collider edits out of the imported visual bind.
			var q:=Author.physical_rot(frames,i);var pq:=Author.physical_rot(visual_frames,i)
			var delta:=Author.physical_pos(frames,0)-Author.physical_pos(visual_frames,0)
			var correction:=Transform3D(Basis(q.inverse()*pq),q.inverse()*(Author.physical_pos(visual_frames,i)+delta-Author.physical_pos(frames,i)))
			skin.set_bind_pose(i,correction*skin.get_bind_pose(i))
		elif shifts.size()==21:
			var bind:=skin.get_bind_pose(i);bind.origin-=shifts[i];skin.set_bind_pose(i,bind)
		skeleton.set_bone_rest(i,Transform3D(Basis.IDENTITY,Vector3.ZERO));scales.append(Vector3.ONE)
	model.skin=skin;model.custom_aabb=AABB(Vector3.ONE*-4,Vector3.ONE*8)
	var state:Dictionary={"scales":scales,"mesh":model,"joints":result.joints}
	drive(skeleton,frames,state);return state

# Native collider size is independent from visual bind size. Preserve manual edits.
static func can_auto_fit(d:Dictionary)->bool:
	if not enabled(d) or d.get("rig_intelligence",0)!=1 or d.get("auto_collision_fit",true)==false:return false
	if rotated(d) or not d.physical_binding.joints.is_empty() or d.physical_binding.get("stock_joints",false):return false
	for row in d.physical_binding.edits:
		for i in range(5):
			if absf(float(row[i])-float(DEFAULT[i]))>.00001:return false
	return true

static func prepare_reference(rt,d:Dictionary,rig:Array,mesh:Mesh,body:String="Average",seed:int=0,custom:PackedFloat32Array=PackedFloat32Array())->Dictionary:
	var auto:bool=can_auto_fit(d)
	var independent:bool=d.get("region_fit",false) and enabled(d) and d.get("rig_intelligence",0)==1 and rig.size()==21
	var baseline:Dictionary=d
	if independent and not auto:
		baseline=d.duplicate(true)
		baseline.physical_binding.rotations=[]
		for i in range(21):baseline.physical_binding.edits[i]=DEFAULT.duplicate()
	var ref:=capture_reference(rt,baseline,rig)
	if ref.is_empty() or mesh==null or rig.size()!=21 or (not auto and not independent):return ref
	var f:PackedFloat32Array=ref.frames;var dims:PackedFloat32Array=ref.dims
	if body!="Average":
		var id:int=spawn(rt,baseline,Vector3.ZERO,body,seed,custom)
		if id<0:return ref
		f=rt.part_frames(id);dims=rt.body_dimensions(id);rt.remove(id)
	if f.size()!=147 or dims.size()!=63:return ref
	if not auto:
		ref["pose_frames"]=f;ref["pose_dims"]=dims;ref["collider_edits"]=d.physical_binding.edits.duplicate(true)
		return ref
	var result:=intelligent_skin(ref,dims,f,d)
	var report:Dictionary={}
	var edits:Array=mesh_collider_edits(mesh,result.skin,f,dims,rig,report,d.get("region_fit",false))
	if edits.size()==21:
		ref["collider_edits"]=edits;ref["pose_frames"]=f;ref["pose_dims"]=dims;ref["collision_report"]=report
	return ref

static func percentile(values:Array,f:float)->float:
	return float(values[clampi(roundi((values.size()-1)*f),0,values.size()-1)])

static func mesh_collider_edits(mesh:Mesh,skin:Skin,frames:PackedFloat32Array,dims:PackedFloat32Array,rig:Array,report:Dictionary={},anatomical:bool=false)->Array:
	var samples:Array=[];var torso:Array=[];var edits:Array=[]
	for i in range(21):samples.append([]);edits.append(DEFAULT.duplicate())
	var centers:Array[Vector3]=[];var rotations:Array[Quaternion]=[]
	var fitted:int=0;var uncertain:int=0;var refined:int=0;var measured:int=0;var base_out:int=0;var fit_out:int=0
	for i in range(21):centers.append(Author.physical_pos(frames,i));rotations.append(Author.physical_rot(frames,i))
	for si in range(mesh.get_surface_count()):
		var a:Array=mesh.surface_get_arrays(si)
		var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=a[Mesh.ARRAY_BONES];var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
		if weights.size()!=pts.size()*4 or ids.size()!=weights.size():continue
		for j in range(pts.size()):
			var k:int=0
			for n in range(1,4):
				if weights[j*4+n]>weights[j*4+k]:k=n
			if weights[j*4+k]<.50:continue
			var i:int=ids[j*4+k]
			if i<0 or i>=21:continue
			var p:Vector3=skin.get_bind_pose(i)*pts[j]
			if not p.is_finite():continue
			samples[i].append(p)
			if i in [0,7,8,9,10]:torso.append(centers[i]+rotations[i]*p)
	for i in range(21):
		var radius:float=dims[i*3+1];var half:float=dims[i*3+2]
		if radius<.001:continue
		# A spine slice can have no dominant weights (e.g. Endorphin's chest).
		# Collect nearby torso surface samples in that capsule's physical frame.
		if i in [7,8,9,10] and samples[i].size()<16:
			var reach:float=maxf(.045,radius*.65)
			for p:Vector3 in torso:
				if absf(p.y-centers[i].y)<reach:
					var local:Vector3=rotations[i].inverse()*(p-centers[i])
					if absf(local.y)<half+radius+.04:samples[i].append(local)
		if samples[i].size()<12:uncertain+=1;continue
		fitted+=1
		var xs:Array=[];var ys:Array=[];var zs:Array=[]
		for p:Vector3 in samples[i]:xs.append(p.x);ys.append(p.y);zs.append(p.z)
		xs.sort();ys.sort();zs.sort()
		var low:=Vector3(percentile(xs,.03),percentile(ys,.03),percentile(zs,.03));var high:=Vector3(percentile(xs,.97),percentile(ys,.97),percentile(zs,.97))
		# Small bounded centre changes avoid moving the physical joint itself.
		var offset_limit:float=.085 if anatomical and i in [7,8,9,10] else .045
		var offset:Vector3=((low+high)*.5).clamp(Vector3.ONE*-offset_limit,Vector3.ONE*offset_limit)
		if i==0:offset=Vector3.ZERO
		var width:float=1.0;var length:float=1.0
		if rig[i].get("boxed")!=null:
			var box:Vector3=Author.point(rig[i].boxed)*radius/maxf(float(rig[i].radius),.001)
			var extent:Vector3=(high-offset).abs().max((low-offset).abs())+Vector3.ONE*.004
			var wx:float=extent.x/maxf(box.x,.001);var wz:float=extent.z/maxf(box.z,.001)
			# Native boxes share one transverse scale. Fit the aspect compromise,
			# instead of inflating the entire foot to the widest outlying dimension.
			width=clampf(maxf(sqrt(wx*wz),maxf(wx,wz)*(.80 if i in [3,6] else .90)),.65,1.25)
			length=clampf(extent.y/maxf(box.y,.001),.65,1.25)
		else:
			var radial:Array=[]
			for p:Vector3 in samples[i]:radial.append(Vector2(p.x-offset.x,p.z-offset.z).length())
			radial.sort()
			var target:float=percentile(radial,.94)+.004
			width=clampf(target/radius,.50 if anatomical else .65,2.25 if anatomical and i in [7,8,9,10] else (1.65 if anatomical else 1.30))
			var axial:float=maxf(absf(low.y-offset.y),absf(high.y-offset.y))+.004
			if half>.008:length=clampf((axial-radius*width)/half,.35 if anatomical else .70,1.65 if anatomical else 1.25)
		# Preserve clavicle/neck support and avoid shrinking low-confidence tiny samples.
		if i in [11,13,17]:width=maxf(.80,width);length=maxf(.85,length)
		# Avoid shrinking just because two regions are close. For well-sampled
		# long limbs only, try a tighter radius and accept it if the same surface
		# coverage is retained. Keep foot support and axial joint spans intact.
		var box:Vector3=Vector3.ZERO
		if rig[i].get("boxed")!=null:box=Author.point(rig[i].boxed)*radius/maxf(float(rig[i].radius),.001)
		var check_points:Array=samples[i]
		var old_out:int=outside_count(check_points,Vector3.ZERO,radius,half,box,1.0,1.0)
		var new_out:int=outside_count(check_points,offset,radius,half,box,width,length)
		if i in [1,2,4,5,14,15,18,19] and box==Vector3.ZERO and samples[i].size()>=64:
			var candidate:float=maxf(.60,width*.94)
			if candidate<width-.001 and outside_count(check_points,offset,radius,half,box,candidate,length)<=new_out:
				width=candidate;refined+=1
		measured+=check_points.size();base_out+=old_out;fit_out+=outside_count(check_points,offset,radius,half,box,width,length)
		edits[i]=[offset.x,offset.y,offset.z,width,length]
	report.merge({"region_fit":anatomical,"region_samples":samples.map(func(x):return x.size()),"fitted":fitted,"uncertain":uncertain,"refined":refined,"samples":measured,"stock_outside":base_out,"fitted_outside":fit_out,"stock_overlap":overlap_proxy(centers,rotations,dims,rig,[]),"fitted_overlap":overlap_proxy(centers,rotations,dims,rig,edits)},true)
	return edits

# Count actual assigned vertices outside the analytic primitive, with a 4 mm tolerance.
static func outside_count(points:Array,offset:Vector3,radius:float,half:float,box:Vector3,w:float,l:float)->int:
	var outside:int=0
	for point:Vector3 in points:
		var p:Vector3=point-offset
		if box!=Vector3.ZERO:
			var e:=Vector3(box.x*w,box.y*l,box.z*w)+Vector3.ONE*.004
			if absf(p.x)>e.x or absf(p.y)>e.y or absf(p.z)>e.z:outside+=1
		else:
			p.y-=clampf(p.y,-half*l,half*l)
			if p.length()>radius*w+.004:outside+=1
	return outside

# Diagnostic only: non-neighbor capsule-axis overlap, excluding boxes and
# joint-connected pairs. This is not the native contact/filter list.
static func overlap_proxy(centers:Array[Vector3],rotations:Array[Quaternion],dims:PackedFloat32Array,rig:Array,edits:Array)->int:
	var count:int=0
	for i in range(21):
		if rig[i].get("boxed")!=null:continue
		var a:Array=DEFAULT if edits.is_empty() else edits[i]
		var ac:Vector3=centers[i]+rotations[i]*Vector3(a[0],a[1],a[2]);var av:Vector3=rotations[i]*Vector3.UP*dims[i*3+2]*float(a[4])
		for j in range(i+1,21):
			if rig[j].get("boxed")!=null or Author.PARENTS[j]==i:continue
			var b:Array=DEFAULT if edits.is_empty() else edits[j]
			var bc:Vector3=centers[j]+rotations[j]*Vector3(b[0],b[1],b[2]);var bv:Vector3=rotations[j]*Vector3.UP*dims[j*3+2]*float(b[4])
			var closest:=Geometry3D.get_closest_points_between_segments(ac-av,ac+av,bc-bv,bc+bv)
			if closest[0].distance_to(closest[1])+.008<dims[i*3+1]*float(a[3])+dims[j*3+1]*float(b[3]):count+=1
	return count

# Recover the native centre displacement, excluding global spawn/ground translation.
# The visual mesh and joint anchors stay at their original fitted positions.
static func collider_shifts(ref:Dictionary,actual:PackedFloat32Array)->Array[Vector3]:
	var shifts:Array[Vector3]=[]
	if not ref.has("pose_frames") or actual.size()!=147:return shifts
	var f:PackedFloat32Array=ref.pose_frames
	var translation:Vector3=Author.physical_pos(actual,0)-Author.physical_pos(f,0)
	for i in range(21):
		shifts.append(Author.physical_rot(actual,i).inverse()*(Author.physical_pos(actual,i)-Author.physical_pos(f,i)-translation))
	return shifts

