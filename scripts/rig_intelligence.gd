extends RefCounted
## Offline, deterministic anatomical fitting. No external model or network required.
const Human=preload("res://scripts/humanoid_import.gd")
const JointMapper=preload("res://scripts/rig_joint_mapper.gd")
const Surface=preload("res://scripts/rig_surface_anatomy.gd")
const Arch=preload("res://scripts/rig_architectures.gd")
const Compat=preload("res://scripts/rig_compatibility.gd")
const P=[-1,0,1,2,0,4,5,0,7,8,9,10,11,10,13,14,15,10,17,18,19]
const N=[7,2,3,-1,5,6,-1,8,9,10,11,12,-1,14,15,16,-1,18,19,20,-1]
const ALIASES=[ ["pelvis","hips","hip"],["thighl","leftupleg","leftthigh","lthigh"],["calfl","leftleg","leftlowerleg","lcalf","leftshin"],["footl","leftfoot","lfoot"],["thighr","rightupleg","rightthigh","rthigh"],["calfr","rightleg","rightlowerleg","rcalf","rightshin"],["footr","rightfoot","rfoot"],["spine","spine01"],["spine1"],["spine2","spine02"],["chest","upperchest","spine03"],["neck","neck01"],["head"],["claviclel","leftshoulder","leftclavicle"],["upperarml","leftarm","leftupperarm"],["lowerarml","leftforearm","leftlowerarm"],["handl","lefthand"],["clavicler","rightshoulder","rightclavicle"],["upperarmr","rightarm","rightupperarm"],["lowerarmr","rightforearm","rightlowerarm"],["handr","righthand"] ]
static func xyz(p:Vector3)->Array:return [p.x,p.y,p.z]
static func point(a:Array)->Vector3:return Vector3(float(a[0]),float(a[1]),float(a[2]))
static func clean(s:String)->String:
	return s.to_lower().replace("_","").replace("-","").replace(" ","").replace(".","").get_slice(":",s.count(":"))
const ENDORPHIN_ROLES={"root":0,"lowerspinejoint":7,"middlespinejoint":8,"upperspinejoint":9,"lowerneckjoint":11,"upperneckjoint":12,"headendjoint":12,"leftclaviclejoint":13,"leftshoulderjoint":14,"leftelbowjoint":15,"leftforearmtwistjoint":15,"leftwristjoint":16,"leftfingersjoint":16,"leftfingersendjoint":16,"rightclaviclejoint":17,"rightshoulderjoint":18,"rightelbowjoint":19,"rightforearmtwistjoint":19,"rightwristjoint":20,"rightfingersjoint":20,"rightfingersendjoint":20,"lefthipjoint":1,"leftkneejoint":2,"leftanklejoint":3,"leftmidfootjoint":3,"lefttoesjoint":3,"lefttoesendjoint":3,"righthipjoint":4,"rightkneejoint":5,"rightanklejoint":6,"rightmidfootjoint":6,"righttoesjoint":6,"righttoesendjoint":6}
static func endorphin_name(name:String)->String:
	var lower:=name.to_lower()
	var suffix:String=lower.get_slice("_",lower.count("_"))
	return clean(lower.left(-suffix.length()-1)) if suffix.is_valid_int() and "_" in lower else ""
# Recognize the original Endorphin hierarchy, not a filename or character name.
static func endorphin_source(hints:Dictionary)->bool:
	var found:Dictionary={}
	for key in hints:
		var k:=endorphin_name(str(key))
		if ENDORPHIN_ROLES.has(k):found[k]=true
	for k in ["root","lowerspinejoint","middlespinejoint","upperspinejoint","lowerneckjoint","upperneckjoint","leftshoulderjoint","rightshoulderjoint","lefthipjoint","righthipjoint","leftmidfootjoint","rightmidfootjoint"]:
		if not found.has(k):return false
	return true
static func legacy_role(name:String)->int:
	var ek:=endorphin_name(name)
	if ENDORPHIN_ROLES.has(ek):return ENDORPHIN_ROLES[ek]
	var k:String=clean(name)
	if k.begins_with("ik") or k.begins_with("vb"):return -1
	if "twist" in k:
		for i in [1,2,4,5,14,15,18,19]:
			var alias:String=ALIASES[i][0]
			if k.begins_with(alias.left(-1)) and k.ends_with(alias.right(1)):return i
	for i in range(21):
		for a in ALIASES[i]:
			if k==a or (k.begins_with("mixamorig") and k.ends_with(a)):return i
	return -1
# Extended production-rig recognition. Auxiliary joints may transfer skin
# influence but may never replace primary anatomical landmarks.
static func semantic_role(name:String,aux:bool=false)->int:
	if not aux and JointMapper.auxiliary(name):return -1
	var k:=name.to_lower().get_slice(":",name.count(":")).replace("-","_").replace(".","_").replace(" ","_")
	var t:=k.split("_",false)
	if t.is_empty():return -1
	var side:int=-1
	if t[0] in ["l","left"] or t[-1] in ["l","left"]:side=0
	elif t[0] in ["r","right"] or t[-1] in ["r","right"]:side=1
	elif "l" in t or "left" in t:side=0
	elif "r" in t or "right" in t:side=1
	var c:=clean(k)
	if "end" in t or "ik" in t or "reference" in t or "ctrl" in t or "socket" in t:return -1
	if "face" in c or "jaw" in c or "eyelid" in c or "brow" in c or "cheek" in c or "lip" in c:return 12 if aux else -1
	if side>=0:
		var arm:int=13+side*4;var leg:int=1+side*3
		if "finger" in c or "thumb" in c or "pinky" in c or "weapon" in c:return arm+3 if aux else -1
		if "wristroll" in c or "forearmtwist" in c:return arm+2 if aux else -1
		if "biceproll" in c or "upperarmtwist" in c:return arm+1 if aux else -1
		if "shinroll" in c or "calftwist" in c:return leg+1 if aux else -1
		if "legroll" in c or "thightwist" in c:return leg if aux else -1
		if "misc" in c or "roll" in c or "twist" in c:return -1
		if "clav" in c or "collar" in c:return arm
		if "upperarm" in c or "shoulder" in c or "arm" in t:return arm+1
		if "forearm" in c or "lowerarm" in c or "elbow" in c:return arm+2
		if "hand" in c or "wrist" in c:return arm+3
		if "thigh" in c or "upleg" in c or "upperleg" in c or "hip" in c:return leg
		if "knee" in c or "calf" in c or "shin" in c or "lowerleg" in c:return leg+1
		if "toe" in c:return leg+2 if aux else -1
		if "ankle" in c or "foot" in c:return leg+2
		return -1
	if "hips" in c or "pelvis" in c:return 0
	if "spine" in t and not "lumbar" in c and not "thoracic" in c:
		var index:int=t.find("spine")
		if index+1<t.size() and t[index+1].is_valid_int():return 7+clampi(int(t[index+1]),0,3)
		return 7
	if "lumbar01" in c:return 7
	if "lumbar02" in c:return 8
	if "thoracic01" in c:return 9
	if "thoracic02" in c or "chest" in c:return 10
	if "neck02" in c:return 11 if aux else -1
	if "neck" in c:return 11
	if "head" in c:return 12
	return -1
static func role(name:String)->int:
	var old:=legacy_role(name)
	return old if old>=0 else semantic_role(name)
static func semantic_landmarks(hints:Dictionary)->Dictionary:
	var out:Dictionary={}
	for k in hints:
		var i:=semantic_role(k)
		if i>=0 and legacy_role(k)<0 and not out.has(i):out[i]=hints[k]
	return out
static func use_semantic(hints:Dictionary)->bool:
	var legacy:Dictionary={}
	for k in hints:
		var i:=legacy_role(k)
		if i>=0:legacy[i]=true
	var extra:=semantic_landmarks(hints)
	return legacy.size()<15 and extra.size()>=4
static func compatibility_profile(hints:Dictionary)->Dictionary:
	# Protect all established V3 mappings, including the production Deadpool path.
	if use_semantic(hints):
		var existing:=semantic_landmarks(hints)
		for k in hints:
			var i:=legacy_role(k)
			if i>=0:existing[i]=hints[k]
		if Compat.complete(existing):return {}
	var legacy:Dictionary={}
	for k in hints:
		var i:=legacy_role(k)
		if i>=0:legacy[i]=true
	if legacy.size()>=15:return {}
	var n:=Compat.landmarks(hints)
	return n if Compat.complete(n) else {}
static func canonical_yaw(hints:Dictionary,compat:bool=false)->float:
	var n:=Arch.landmarks(hints) if compat else {}
	if n.is_empty():n=compatibility_profile(hints) if compat else {}
	if n.is_empty():
		if not use_semantic(hints):return 0.0
		n=semantic_landmarks(hints)
	if not n.has(1) or not n.has(4) or not n.has(14) or not n.has(18):return 0.0
	var hips:Vector3=n[1]-n[4];var shoulders:Vector3=n[14]-n[18]
	hips.y=0;shoulders.y=0
	if hips.length()<.0001 or shoulders.length()<.0001:return 0.0
	if hips.normalized().dot(shoulders.normalized())<.8:return 0.0
	var lateral:Vector3=hips.normalized()+shoulders.normalized()
	return atan2(lateral.z,lateral.x)
static func source_part(sk:Skeleton3D,bone:int,extended:bool=true,profile:bool=false)->int:
	while bone>=0:
		var i:int=Compat.role(sk.get_bone_name(bone),true) if profile else legacy_role(sk.get_bone_name(bone))
		if i<0 and extended and not profile:i=semantic_role(sk.get_bone_name(bone),true)
		if i>=0:return i
		bone=sk.get_bone_parent(bone)
	return -1
static func original_weights(node:MeshInstance3D,a:Array,extended:bool=true,compat:bool=false,architecture:Dictionary={})->Dictionary:
	if node.skin==null or a[Mesh.ARRAY_BONES]==null or a[Mesh.ARRAY_WEIGHTS]==null:return {}
	var sk:=node.get_node_or_null(node.skeleton) as Skeleton3D
	if sk==null:return {}
	var names:Dictionary={}
	for i in range(sk.get_bone_count()):names[str(sk.get_bone_name(i))]=true
	var profile:bool=compat and not compatibility_profile(names).is_empty()
	extended=extended and use_semantic(names)
	var reverse:Dictionary={}
	for role_id in architecture:reverse[architecture[role_id]]=role_id
	var map:=PackedInt32Array()
	for i in range(node.skin.get_bind_count()):
		var b:int=node.skin.get_bind_bone(i)
		if b<0:b=sk.find_bone(node.skin.get_bind_name(i))
		map.append(Arch.part(sk,b,reverse) if not architecture.is_empty() else source_part(sk,b,extended,profile))
	return {"map":map,"ids":a[Mesh.ARRAY_BONES],"weights":a[Mesh.ARRAY_WEIGHTS]}
static func fit(data:Dictionary,seed:Array)->Dictionary:
	if data.get("surface_anatomy",false):
		var surface_result:Dictionary=Surface.fit(data,seed)
		if data.get("universal_rig",false):surface_result.review=21
		return surface_result
	var b:Array=seed.duplicate(true);var named:Dictionary={}
	for k in data.hints:
		var i:int=legacy_role(k)
		var ek:=endorphin_name(k)
		if i>=0 and not "twist" in k and not ek in ["headendjoint","leftfingersjoint","leftfingersendjoint","rightfingersjoint","rightfingersendjoint","leftmidfootjoint","lefttoesjoint","lefttoesendjoint","rightmidfootjoint","righttoesjoint","righttoesendjoint"]:named[i]=data.hints[k]
	for k in data.hints:
		if endorphin_name(k)=="lowerspinejoint" and named.has(9) and named.has(11):
			named[10]=Vector3(named[9]).lerp(named[11],0.55);break
	if data.get("extended_rig",false) and use_semantic(data.hints):
		var extra:=semantic_landmarks(data.hints)
		for i in extra:
			if not named.has(i):named[i]=extra[i]
	var profile:=compatibility_profile(data.hints) if data.get("compat_mapping",false) else {}
	var arch:=Arch.landmarks(data.hints)
	if not arch.is_empty():profile=arch
	if data.get("universal_rig",false):
		for i in range(21):
			if data.hints.has("rigx_"+str(i)):profile[i]=data.hints["rigx_"+str(i)]
	if not profile.is_empty():named=profile
	var bounds:AABB=data.bounds;var h:float=bounds.size.y;var cx:float=bounds.get_center().x
	# Source scene roots are sometimes elevated control pivots rather than hips.
	if data.get("universal_rig",false) and named.has(0) and named.has(1) and named.has(4):
		var hips:Vector3=(Vector3(named[1])+Vector3(named[4]))*.5
		if absf(Vector3(named[0]).y-hips.y)>h*.07:named[0]=hips

	# Fit horizontal cross sections from real vertices, not the global arm span.
	var pts:=PackedVector3Array()
	for s in data.surfaces:
		if not str(s.get("name","")).to_lower().begins_with("eye_"):pts.append_array(s.a[Mesh.ARRAY_VERTEX])
	if pts.is_empty():
		for s in data.surfaces:pts.append_array(s.a[Mesh.ARRAY_VERTEX])
	var sx:float=1.0
	if named.has(14) and named.has(18):sx=signf(named[14].x-named[18].x)
	# Shoulder width comes from the torso, not the entire T-pose arm span.
	if not named.has(14) and not data.hints.has("phoria_body_14"):
		var half:float=0.0
		for p in pts:
			if p.y>bounds.position.y+h*.60 and p.y<bounds.position.y+h*.69 and absf(p.x-cx)<h*.19:half=maxf(half,absf(p.x-cx))
		var shoulder:float=clampf(half*1.05,h*.065,h*.16)
		for side in [1.0,-1.0]:
			var first:int=13 if side>0 else 17
			var reach:float=bounds.end.x-cx if side>0 else cx-bounds.position.x
			var wrist:float=maxf(shoulder+h*.09,reach-h*.045)
			for k in range(4):
				var p:Vector3=point(b[first+k]);p.x=cx+side*float([shoulder*.36,shoulder,lerpf(shoulder,wrist,.5),wrist][k]);b[first+k]=xyz(p)
	# Core landmarks use a central anatomical strip; hands and feet use side-specific samples.
	for i in range(21):
		if named.has(i):b[i]=xyz(named[i]);continue
		if data.hints.has("phoria_body_"+str(i)):
			b[i]=xyz(data.hints["phoria_body_"+str(i)]);continue
		var target:Vector3=point(b[i]);var sum:=Vector3.ZERO;var count:int=0
		var central:bool=i in [0,7,8,9,10,11,12]
		var side:float=sx if i in [1,2,3,13,14,15,16] else -sx
		for p in pts:
			if central:
				if absf(p.y-target.y)>h*.045 or absf(p.x-cx)>h*.12:continue
			elif i in [1,2,3,4,5,6]:
				if absf(p.y-target.y)>h*.055 or (p.x-cx)*side<h*.015:continue
			else:
				var distance:float=absf(p.x-target.x)
				if distance>h*.055 or p.y<bounds.position.y+h*.45 or (p.x-cx)*side<h*.035:continue
			sum+=p;count+=1
		if count>0:
			var center:Vector3=sum/count
			if central:target.x=center.x;target.z=center.z
			elif i in [1,2,3,4,5,6]:target.x=center.x;target.z=center.z
			else:target.y=center.y;target.z=center.z
			b[i]=xyz(target)
	# Wide unrigged T/A-poses: use distal-arm cross sections as the shoulder
	# height signal. Torso samples at the shoulder x otherwise bias it down.
	if named.is_empty() and not data.hints.has("phoria_body_0") and bounds.size.x>h*.78:
		for start in [14,18]:
			var side:float=1.0 if start==14 else -1.0
			var elbow:Vector3=point(b[start+1]);var wrist:Vector3=point(b[start+2])
			if absf(elbow.x-cx)<h*.18 or absf(elbow.y-wrist.y)>h*.12:continue
			var shoulder:Vector3=point(b[start]);shoulder.y=elbow.y+(elbow.y-wrist.y)*.35;shoulder.z=elbow.z; b[start]=xyz(shoulder)
			var clavicle:Vector3=point(b[start-1]);clavicle.y=shoulder.y;clavicle.z=lerpf(shoulder.z,point(b[10]).z,.5);b[start-1]=xyz(clavicle)
			# A physical hip pivot is near the pelvis, not the thigh center.
			var hip:int=1 if side>0 else 4
			var hp:Vector3=point(b[hip]);hp.y=point(b[0]).y+.005;hp.z=point(b[0]).z;b[hip]=xyz(hp)
			var knee:Vector3=point(b[hip+1]);knee.y=lerpf(hp.y,point(b[hip+2]).y,.50);b[hip+1]=xyz(knee)
	# Interpolate missing torso joints between named pelvis/chest/neck (ALS has fewer spine bones).
	if profile.is_empty() and named.has(0) and named.has(10) and not named.has(8):
		var lo:Vector3=named[0];var hi:Vector3=named[10]
		for i in [7,8,9]:b[i]=xyz(lo.lerp(hi,float(i-6)/4.0))
	# Named disjoint body meshes store centers, not pivots; estimate pivots at shared boundaries.
	if data.hints.has("phoria_body_0"):
		for i in range(1,21):
			if data.hints.has("phoria_body_"+str(i)) and data.hints.has("phoria_body_"+str(P[i])):
				b[i]=xyz(Vector3(data.hints["phoria_body_"+str(P[i])]).lerp(data.hints["phoria_body_"+str(i)],0.5))
	if not profile.is_empty() and Compat.complete(named):Compat.fill_missing_core(named,b)
	var issues:Array=[]
	for i in range(1,21):
		if point(b[i]).distance_to(point(b[P[i]]))<.008:issues.append(i);b[i]=seed[i]
	var missing:int=0
	for report in data.get("mapping_report",[]):missing+=report.missing.size()
	return {"bones":b,"named":named.size(),"vertices":pts.size(),"review":issues.size()+missing,"mapping_report":data.get("mapping_report",[])}
static func segment_distance(p:Vector3,a:Vector3,b:Vector3)->float:
	var d:Vector3=b-a
	return p.distance_squared_to(a+d*clampf((p-a).dot(d)/maxf(d.length_squared(),.0000001),0,1))
static func weights_for(surface:Dictionary,centers:PackedVector3Array)->Dictionary:
	var pts:PackedVector3Array=surface.a[Mesh.ARRAY_VERTEX];var ids:=PackedInt32Array();var weights:=PackedFloat32Array();ids.resize(pts.size()*4);weights.resize(pts.size()*4)
	var src:Dictionary=surface.get("original",{});var stride:int=0
	if not src.is_empty():stride=src.ids.size()/maxi(1,pts.size())
	var mesh_name:String=surface.get("name","").to_lower().get_slice(" / ",0)
	var rigid:int=-1
	if mesh_name.begins_with("body_") and mesh_name.trim_prefix("body_").is_valid_int():rigid=int(mesh_name.trim_prefix("body_"))
	if mesh_name.begins_with("eye_"):rigid=12
	var ends:=PackedVector3Array()
	for i in range(21):
		var end:Vector3=centers[N[i]] if N[i]>=0 else centers[i]+(centers[i]-centers[P[i]])*.4
		ends.append(end)
	for j in range(pts.size()):
		var values:Dictionary={}
		if rigid>=0 and rigid<21:values[rigid]=1.0
		elif stride in [4,8] and src.weights.size()==src.ids.size():
			for k in range(stride):
				var at:int=j*stride+k;var raw:int=src.ids[at]
				if raw<0 or raw>=src.map.size():continue
				var part:int=src.map[raw];var w:float=src.weights[at]
				if part>=0 and w>0 and is_finite(w):values[part]=float(values.get(part,0.0))+w
		# Source rig contamination: discard a limb influence on a clearly remote core vertex.
		if rigid<0 and not values.is_empty():
			var core_dist:float=INF
			for i in [0,7,8,9,10,11,12]:core_dist=minf(core_dist,segment_distance(pts[j],centers[i],ends[i]))
			for part in values.keys():
				if part not in [14,15,16,18,19,20]:continue
				var limb_dist:float=segment_distance(pts[j],centers[part],ends[part])
				if core_dist<.035 and limb_dist>maxf(.035,core_dist*7.0) and absf(pts[j].x-centers[10].x)<.13:values.erase(part)
		if values.is_empty():
			var best:int=0;var dist:float=INF;var ds:=PackedFloat32Array()
			for i in range(21):
				var d:float=segment_distance(pts[j],centers[i],ends[i]);ds.append(d)
				if d<dist:dist=d;best=i
			# Only anatomically adjacent influences are allowed; remote arms cannot pull the torso.
			for i in range(21):
				if i!=best and P[i]!=best and P[best]!=i:continue
				var joint:Vector3=centers[i] if P[i]==best else centers[best]
				if i!=best and pts[j].distance_to(joint)>.13:continue
				values[i]=1.0/pow(maxf(ds[i],.00015),2.0)
		var keys:Array=values.keys();keys.sort_custom(func(a,b):return values[a]>values[b]);var total:float=0.0
		for k in range(mini(4,keys.size())):total+=float(values[keys[k]])
		for k in range(4):
			ids[j*4+k]=int(keys[k]) if k<keys.size() else int(keys[0]);weights[j*4+k]=float(values[keys[k]])/maxf(total,.000001) if k<keys.size() else 0.0
	return {"ids":ids,"weights":weights}

# Independent deterministic deformation audit: rotate real joint subtrees and
# measure sampled mesh-edge extension/compression in the blended skin.
static func affected(part:int,joint:int)->bool:
	while part>=0:
		if part==joint:return true
		part=P[part]
	return false
static func triangles(a:Array)->PackedInt32Array:
	if a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty():return a[Mesh.ARRAY_INDEX]
	var out:=PackedInt32Array();out.resize(a[Mesh.ARRAY_VERTEX].size())
	for i in range(out.size()):out[i]=i
	return out
static func audit(surface:Dictionary,centers:PackedVector3Array,skin:Dictionary)->Dictionary:
	var pts:PackedVector3Array=surface.a[Mesh.ARRAY_VERTEX];var tri:=triangles(surface.a)
	var ids:PackedInt32Array=skin.ids;var w:PackedFloat32Array=skin.weights
	var total:float=0.0;var samples:int=0;var stressed:int=0;var peak:float=1.0
	var stride:int=maxi(1,ceili(float(tri.size()/3)/400.0))
	for joint in [2,5,14,15,18,19,9]:
		var influence:=PackedFloat32Array();influence.resize(21)
		for part in range(21):influence[part]=1.0 if affected(part,joint) else 0.0
		var axis:=Vector3.RIGHT if joint in [2,5] else Vector3.BACK
		var q:=Quaternion(axis,deg_to_rad(40.0 if joint in [14,18,9] else 65.0))
		var pivot:Vector3=centers[joint]
		for n in range(0,tri.size()-2,3*stride):
			for k in range(3):
				var i:int=tri[n+k];var j:int=tri[n+(k+1)%3]
				var length:float=pts[i].distance_to(pts[j])
				if length<.00005:continue
				var wi:float=0.0;var wj:float=0.0
				for slot in range(4):
					wi+=w[i*4+slot]*influence[ids[i*4+slot]];wj+=w[j*4+slot]*influence[ids[j*4+slot]]
				if absf(wi-wj)<.0001 and (wi<.0001 or wi>.9999):continue
				var a:Vector3=pts[i].lerp(pivot+q*(pts[i]-pivot),wi);var b:Vector3=pts[j].lerp(pivot+q*(pts[j]-pivot),wj)
				var ratio:float=a.distance_to(b)/length;var distortion:float=maxf(ratio,1.0/maxf(ratio,.03))
				peak=maxf(peak,distortion);samples+=1
				if distortion>2.0:stressed+=1
				total+=minf(20.0,maxf(0.0,distortion-1.35))
	return {"score":total/maxi(1,samples),"stressed":stressed,"samples":samples,"peak":peak}

static func smooth_candidate(surface:Dictionary,base:Dictionary)->Dictionary:
	var pts:PackedVector3Array=surface.a[Mesh.ARRAY_VERTEX];var tri:=triangles(surface.a)
	var ids:PackedInt32Array=base.ids;var weights:PackedFloat32Array=base.weights
	var next_ids:PackedInt32Array=ids.duplicate();var next_weights:PackedFloat32Array=weights.duplicate()
	# Weld coincident UV/normal seams for analysis without changing geometry.
	var groups:Dictionary={};var keys:=PackedInt32Array();var verts:Array=[];keys.resize(pts.size())
	for i in range(pts.size()):
		var key:Vector3i=Vector3i((pts[i]*10000.0).round())
		if not groups.has(key):groups[key]=verts.size();verts.append([])
		var g:int=groups[key];keys[i]=g;verts[g].append(i)
	var adjacent:Array=[]
	for i in range(verts.size()):adjacent.append({})
	for n in range(0,tri.size()-2,3):
		for k in range(3):
			var a:int=keys[tri[n+k]];var b:int=keys[tri[n+(k+1)%3]]
			if a!=b:adjacent[a][b]=true;adjacent[b][a]=true
	for g in range(verts.size()):
		var first:int=verts[g][0];var primary:int=ids[first*4];var values:Dictionary={}
		for k in range(4):values[ids[first*4+k]]=float(values.get(ids[first*4+k],0.0))+weights[first*4+k]*.72
		var eligible:Array=[]
		for other in adjacent[g]:
			var v:int=verts[other][0];var part:int=ids[v*4]
			if part==primary or P[part]==primary or P[primary]==part:eligible.append(v)
		if eligible.is_empty():continue
		for v in eligible:
			for k in range(4):
				var part:int=ids[v*4+k]
				if part!=primary and P[part]!=primary and P[primary]!=part:continue
				values[part]=float(values.get(part,0.0))+weights[v*4+k]*.28/eligible.size()
		var ranked:Array=values.keys();ranked.sort_custom(func(a,b):return values[a]>values[b]);var sum:float=0.0
		for k in range(mini(4,ranked.size())):sum+=float(values[ranked[k]])
		for v in verts[g]:
			for k in range(4):
				next_ids[v*4+k]=int(ranked[k]) if k<ranked.size() else int(ranked[0]);next_weights[v*4+k]=float(values[ranked[k]])/maxf(sum,.00001) if k<ranked.size() else 0.0
	return {"ids":next_ids,"weights":next_weights}

# Compare only surface-connected candidates. The audit samples the same source
# triangle indices; severe-edge count takes priority over mean moving-edge strain.
static func surface_weights(surface:Dictionary,centers:PackedVector3Array,profile:String)->Dictionary:
	var best:=Surface.weights(surface,centers,profile)
	var report:=audit(surface,centers,best);var refined:bool=false
	if report.samples>0 and (report.stressed>0 or report.score>.001):
		for pair in [[1.5,2],[2.0,2]]:
			var candidate:=Surface.weights(surface,centers,profile,float(pair[0]),int(pair[1]))
			var test:=audit(surface,centers,candidate)
			if test.stressed<report.stressed or (test.stressed==report.stressed and test.score<report.score and test.peak<=report.peak*1.05):
				best=candidate;report=test;refined=true
	best.report=report;best.report.refined=refined
	return best

static func validated_weights(surface:Dictionary,centers:PackedVector3Array)->Dictionary:
	var base:=weights_for(surface,centers)
	var report:=audit(surface,centers,base);var selected:bool=false
	var name:String=surface.get("name","").to_lower()
	if surface.get("original",{}).is_empty() and not name.begins_with("body_") and not name.begins_with("eye_") and report.stressed>0:
		var candidate:=smooth_candidate(surface,base);var test:=audit(surface,centers,candidate)
		if test.score<report.score and test.stressed<=report.stressed:base=candidate;report=test;selected=true
	base.report=report;base.report.refined=selected;return base

# A wide T-pose is an authoring pose, not a stable native standing pose.
# Keep the source mesh and weights untouched; lower the physical arm chain.
static func neutral_joints(bones:Array)->Array:
	var result:Array=bones.duplicate(true)
	var wide:bool=false
	for start in [14,18]:
		var shoulder:=point(bones[start]);var elbow:=point(bones[start+1]);var wrist:=point(bones[start+2])
		var upper:=elbow-shoulder;var lower:=wrist-elbow
		if upper.length()<.08 or upper.normalized().y<-.60:continue
		var side:float=signf(upper.x)
		if absf(side)<.5:continue
		wide=true
		# Anatomical relaxed stance, with a slight elbow bend like the native
		# player. Preserve segment lengths, not the raised authoring pose.
		var u:=Vector3(side*.42,-.90,-.06).normalized()*upper.length()
		var l:=Vector3(side*.16,-.90,.36).normalized()*lower.length()
		result[start+1]=xyz(shoulder+u);result[start+2]=xyz(shoulder+u+l)
	if wide:
		# Avoid a narrow, locked-knee stance on unrigged T-pose meshes.
		for start in [1,4]:
			var hip:=point(result[start]);var knee:=point(bones[start+1]);var ankle:=point(bones[start+2]);var side:float=signf(hip.x-point(result[0]).x)
			var u:=Vector3(side*.13,-.98,.13).normalized()*hip.distance_to(knee)
			var l:=Vector3(side*.06,-.98,-.13).normalized()*knee.distance_to(ankle)
			result[start+1]=xyz(hip+u);result[start+2]=xyz(hip+u+l)
	return result

static func joint_profile(sk:Skeleton3D)->Dictionary:
	if sk.has_meta("rig_v7_profile"):return sk.get_meta("rig_v7_profile")
	var known:Dictionary=sk.get_meta("human_roles",{}).duplicate()
	if known.is_empty():known=Arch.profile(sk)
	if not Arch.complete(known):
		for i in range(sk.get_bone_count()):
			var name:String=str(sk.get_bone_name(i))
			if JointMapper.auxiliary(name) or i in known.values():continue
			var r:int=Human.role(name)
			if r<0 and (":" in name or name.get_slice("_",name.count("_")).begins_with("0")):r=JointMapper.named_role(name)
			if r<0:r=legacy_role(name)
			if r<0:r=JointMapper.named_role(name)
			if r<0:r=Compat.role(name)
			if r<0:r=semantic_role(name)
			if r>=0 and not known.has(r):known[r]=i
	# A distinct waist and unnumbered spine represent successive torso
	# pivots, not two candidates for the same role.
	if known.has(7) and not known.has(8):
		var waist_name:=str(sk.get_bone_name(known[7])).to_lower()
		if waist_name.begins_with("waist"):
			for i in sk.get_bone_count():
				var name:=str(sk.get_bone_name(i)).to_lower()
				if i in known.values() or JointMapper.auxiliary(name):continue
				if (name=="spine" or (name.begins_with("spine_") and name.substr(6).is_valid_int())) and JointMapper.ancestor(sk,i,known[7]):
					known[8]=i;break
	var bridges:=Human.bridge(sk,known,JointMapper)
	var result:=JointMapper.resolve(sk,known)
	result.named-=bridges.size()
	result.inferred.append_array(bridges)
	sk.set_meta("rig_v7_profile",result);return result
