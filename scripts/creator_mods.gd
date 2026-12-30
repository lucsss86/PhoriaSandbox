# Originally made by R_4d.
extends RefCounted
## Data-only user mods. Imported files are never loaded as scripts or Godot resources.
const Secondary=preload("res://scripts/rig_secondary_motion.gd")
const Author=preload("res://scripts/creator_authoring.gd")
const Intelligence=preload("res://scripts/rig_intelligence.gd")
const Binding=preload("res://scripts/physical_binding.gd")
const IdleDriver=preload("res://scripts/rig_idle_driver.gd")
const TeamCatalog=preload("res://scripts/spawn_catalog.gd")
const MAX_MANIFEST=512*1024
const ROOT="user://phoria_mods"
const MAX_BYTES=32*1024*1024
const MAX_VERTICES=100000
const ZUP=Quaternion(Vector3.RIGHT,-PI/2.0)
const PARENTS=[-1,0,1,2,0,4,5,0,7,8,9,10,11,10,13,14,15,10,17,18,19]
const NAMES=["Pelvis","L thigh","L calf","L foot","R thigh","R calf","R foot","Spine","Spine 1","Spine 2","Chest","Neck","Head","L clavicle","L upper arm","L forearm","L hand","R clavicle","R upper arm","R forearm","R hand"]
const NEXT=[7,2,3,-1,5,6,-1,8,9,10,11,12,-1,14,15,16,-1,18,19,20,-1]
const MIRROR=[0,4,5,6,1,2,3,7,8,9,10,11,12,17,18,19,20,13,14,15,16]
var entries:Dictionary={}
var cache:Dictionary={}
var error:String=""
func _init()->void:refresh()
static func v(a:Variant)->Vector3:
	if a is Array and a.size()==3:return Vector3(float(a[0]),float(a[1]),float(a[2]))
	return Vector3.ZERO
static func arr(p:Vector3)->Array:return [p.x,p.y,p.z]
static func finite_vec(a:Variant)->bool:
	if not a is Array or a.size()!=3:return false
	for x in a:
		if not (x is float or x is int) or not is_finite(float(x)) or absf(float(x))>100.0:return false
	return true
func refresh()->void:
	entries.clear();DirAccess.make_dir_recursive_absolute(ROOT)
	for id in DirAccess.get_directories_at(ROOT):
		var d:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"/"+id+"/manifest.json"))
		if valid(d) and d.id==id and FileAccess.file_exists(ROOT+"/"+id+"/model.glb"):entries[id]=d
func valid(d:Variant)->bool:
	if not d is Dictionary or d.get("version")!=1 or not d.get("id") is String or not d.get("name") is String:return false
	if d.id.length()>64 or d.id.is_empty() or not d.id.is_valid_identifier() or d.name.strip_edges().is_empty() or d.name.length()>60:return false
	if d.get("type")=="character":
		if not d.get("bones") is Array or d.bones.size()!=21:return false
		for b in d.bones:
			if not finite_vec(b):return false
		if not Author.valid(d) or not Binding.valid(d) or not IdleDriver.valid_tuning(d.get("posture_tuning",{})):return false
		if d.has("auto_collision_fit") and not d.auto_collision_fit is bool:return false
		if d.has("region_fit") and not d.region_fit is bool:return false
		if d.get("idle_mode","auto") not in ["auto","player","authored","native","gta4"]:return false
		var weight:Variant=d.get("weight",77.0)
		if not (weight is float or weight is int) or not is_finite(float(weight)) or weight<30 or weight>300:return false
	elif d.get("type")=="object":
		if not d.get("boxes") is Array or d.boxes.is_empty() or d.boxes.size()>8:return false
		for b in d.boxes:
			if not b is Dictionary or not finite_vec(b.get("center")) or not finite_vec(b.get("size")):return false
			var sz:=v(b.size)
			if minf(sz.x,minf(sz.y,sz.z))<0.02:return false
		if not (d.get("mass") is float or d.get("mass") is int) or not is_finite(float(d.mass)) or d.mass<0.1 or d.mass>500:return false
		if not (d.get("friction") is float or d.get("friction") is int) or not is_finite(float(d.friction)) or d.friction<0 or d.friction>1:return false
		if not (d.get("bounce") is float or d.get("bounce") is int) or not is_finite(float(d.bounce)) or d.bounce<0 or d.bounce>1:return false
	else:return false
	return true
func load_model(bytes:PackedByteArray,kind:String,extended:bool=true,compat:bool=true,advanced:bool=true,surface_anatomy:bool=true,universal:bool=true,humanoid:bool=true)->Dictionary:
	error=""
	if bytes.size()<20 or bytes.size()>MAX_BYTES or bytes.slice(0,4).get_string_from_ascii()!="glTF":error="Use a self-contained GLB, up to 32 MB.";return {}
	# Reject external resources and excessive declarations before calling the importer.
	var length:int=bytes.decode_u32(12)
	if length<=0 or length+20>bytes.size() or length>4*1024*1024:error="Invalid GLB JSON chunk";return {}
	var meta:Variant=JSON.parse_string(bytes.slice(20,20+length).get_string_from_utf8())
	if not meta is Dictionary:error="Invalid GLB metadata";return {}
	for item in meta.get("buffers",[])+meta.get("images",[]):
		if item.has("uri"):error="Embed all buffers and textures in the GLB";return {}
	var total:int=0
	for mesh in meta.get("meshes",[]):
		for primitive in mesh.get("primitives",[]):
			var at:int=int(primitive.get("attributes",{}).get("POSITION",-1))
			if at<0 or at>=meta.get("accessors",[]).size():error="Invalid mesh accessor";return {}
			total+=int(meta.accessors[at].get("count",0))
	if total<=0 or total>MAX_VERTICES:error="Model must contain 1–100,000 vertices";return {}
	var doc:=GLTFDocument.new();var state:=GLTFState.new()
	if doc.append_from_buffer(bytes,"",state)!=OK:error="GLB import failed";return {}
	var root:Node=doc.generate_scene(state)
	if root==null:error="No scene in GLB";return {}
	if humanoid and universal and kind=="character":Intelligence.Human.attach(state,meta)
	var surfaces:Array=[];var hints:Dictionary={};var mapping_reports:Array=[];var secondary:Array=[]
	_collect(root,Transform3D.IDENTITY,surfaces,hints,extended and kind=="character",compat and extended and kind=="character",advanced and compat and extended and kind=="character",universal and kind=="character",mapping_reports,secondary)
	root.free()
	if surfaces.is_empty():error="No triangle mesh found";return {}
	var yaw:float=Intelligence.canonical_yaw(hints,compat) if extended and kind=="character" else 0.0
	if absf(yaw)>.001:
		var rotation:=Basis(Vector3.UP,yaw)
		for surface in surfaces:
			var a:Array=surface.a;var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			for i in range(pts.size()):pts[i]=rotation*pts[i]
			a[Mesh.ARRAY_VERTEX]=pts
			if a[Mesh.ARRAY_NORMAL]!=null:
				var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
				for i in range(normals.size()):normals[i]=rotation*normals[i]
				a[Mesh.ARRAY_NORMAL]=normals
		for key in hints:hints[key]=rotation*hints[key]
	var bounds:=AABB();var first:=true;var actual:int=0
	for surface in surfaces:
		var pts:PackedVector3Array=surface.a[Mesh.ARRAY_VERTEX];actual+=pts.size()
		for p in pts:
			if not p.is_finite():error="Invalid vertex";return {}
			if first:bounds=AABB(p,Vector3.ZERO);first=false
			else:bounds=bounds.expand(p)
	if actual>MAX_VERTICES or bounds.size.length()<0.001:error="Invalid model dimensions or vertex count";return {}
	var normalization_height:float=bounds.size.y
	if universal and kind=="character" and hints.has("rigx_12") and hints.has("rigx_11") and hints.has("rigx_3") and hints.has("rigx_6"):
		var head:Vector3=hints.rigx_12;var neck:Vector3=hints.rigx_11
		var feet:float=minf(Vector3(hints.rigx_3).y,Vector3(hints.rigx_6).y)
		var span:float=head.y-feet
		if span>.001:
			var anatomy_height:float=span*1.065+clampf(head.distance_to(neck)*.8,span*.04,span*.18)
			# Oversized hats/held accessories must not shrink the actual body into the floor.
			if bounds.size.y>anatomy_height*1.18:normalization_height=anatomy_height
	var scale:float=1.75/maxf(normalization_height,0.01) if kind=="character" else 1.0/maxf(1.0,bounds.size.length()/8.0)
	var center:=bounds.get_center();center.y=bounds.position.y if kind=="character" else center.y
	if humanoid and universal and kind=="character" and not mapping_reports.is_empty() and mapping_reports[0].ready:
		var hip_center:Vector3=(hints.rigx_1+hints.rigx_4)*.5
		center.x=hip_center.x
		center.z=hip_center.z
		var ankle_y:float=minf(hints.rigx_3.y,hints.rigx_6.y)
		if ankle_y-center.y>normalization_height*.14:center.y=ankle_y-normalization_height*.055
	for surface in surfaces:
		var a:Array=surface.a;var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for i in range(pts.size()):pts[i]=(pts[i]-center)*scale
		a[Mesh.ARRAY_VERTEX]=pts
	for key in hints:hints[key]=(hints[key]-center)*scale
	Secondary.normalize(secondary,Basis(Vector3.UP,yaw) if absf(yaw)>.001 else Basis.IDENTITY,center,scale)
	var result:Dictionary={"surfaces":surfaces,"bounds":AABB((bounds.position-center)*scale,bounds.size*scale),"hints":hints,"extended_rig":extended and kind=="character","canonical_yaw":yaw,"anatomical_normalization":normalization_height!=bounds.size.y,"universal_rig":universal and kind=="character","compat_mapping":compat and extended and kind=="character"}
	if universal and kind=="character":
		result.mapping_report=mapping_reports;result.secondary=secondary
	result.surface_anatomy=surface_anatomy and advanced and kind=="character" and Intelligence.Surface.eligible(result)
	return result
func _collect(node:Node,parent:Transform3D,out:Array,hints:Dictionary,extended:bool,compat:bool,advanced:bool,universal:bool=false,mapping_reports:Array=[],secondary:Array=[])->void:
	var tr:=parent
	if node is Node3D:tr=parent*node.transform
	if node is Skeleton3D:
		if advanced:
			var report:Dictionary=Intelligence.joint_profile(node) if universal else {}
			var profile:Dictionary=report.mapping if universal else Intelligence.Arch.profile(node)
			# Never combine a secondary hair or clothing armature with the body.
			if universal:
				if mapping_reports.is_empty() or report.missing.size()<mapping_reports[0].missing.size() or (report.missing.size()==mapping_reports[0].missing.size() and profile.size()>mapping_reports[0].named+mapping_reports[0].inferred.size()):
					for i in 21:hints.erase("rigx_"+str(i))
					mapping_reports.clear()
					mapping_reports.append({"named":report.named,"inferred":report.inferred,"missing":report.missing,"ready":report.ready})
				else:profile={}
			for role_id in profile:hints["rigx_"+str(role_id)]=tr*node.get_bone_global_rest(profile[role_id]).origin
		for i in range(node.get_bone_count()):hints[str(node.get_bone_name(i)).to_lower()]=tr*node.get_bone_global_rest(i).origin
	if node is MeshInstance3D and node.mesh!=null:
		for s in range(node.mesh.get_surface_count()):
			if node.mesh.surface_get_primitive_type(s)!=Mesh.PRIMITIVE_TRIANGLES:continue
			var a:Array=node.mesh.surface_get_arrays(s);var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			if pts.is_empty():continue
			var sk:=node.get_node_or_null(node.skeleton) as Skeleton3D
			var architecture:Dictionary=(Intelligence.joint_profile(sk).mapping if universal else Intelligence.Arch.profile(sk)) if advanced and sk!=null else {}
			var baked:bool=not architecture.is_empty() and Intelligence.Arch.bake(node,a,sk,tr)
			if not baked:
				for i in range(pts.size()):pts[i]=tr*pts[i]
				a[Mesh.ARRAY_VERTEX]=pts
			if not baked and a[Mesh.ARRAY_NORMAL]!=null:
				var normal:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var nb:Basis=tr.basis.inverse().transposed()
				for i in range(normal.size()):normal[i]=(nb*normal[i]).normalized()
				a[Mesh.ARRAY_NORMAL]=normal
			var original:Dictionary=Intelligence.original_weights(node,a,extended,compat,architecture)
			var secondary_map:=PackedInt32Array()
			if universal and sk!=null and not original.is_empty() and not architecture.is_empty():
				secondary_map=Secondary.bind_map(node,sk,Secondary.profile(sk,architecture,secondary),original.map)
			a[Mesh.ARRAY_TANGENT]=null;a[Mesh.ARRAY_BONES]=null;a[Mesh.ARRAY_WEIGHTS]=null
			out.append({"a":a,"material":node.get_active_material(s),"name":str(node.name)+" / "+str(s+1),"original":original,"secondary_map":secondary_map,"custom_flags":node.mesh.surface_get_format(s) & ((7 << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (7 << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (7 << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (7 << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT))})
			var node_name:String=str(node.name).to_lower()
			if node_name.begins_with("body_") and node_name.trim_prefix("body_").is_valid_int():
				var part_index:int=int(node_name.trim_prefix("body_"))
				if part_index>=0 and part_index<21:hints["phoria_body_"+str(part_index)]=tr*node.mesh.get_aabb().get_center()
	for child in node.get_children():_collect(child,tr,out,hints,extended,compat,advanced,universal,mapping_reports,secondary)
# Keep source recognition at the importer boundary so older rig-intelligence
# scripts do not cause a parse-time failure in every dependent Studio script.
static func endorphin_source(hints:Dictionary)->bool:
	var found:Dictionary={}
	for key in hints:
		var lower:=str(key).to_lower()
		var suffix:String=lower.get_slice("_",lower.count("_"))
		if not suffix.is_valid_int() or not "_" in lower:continue
		var k:=lower.left(-suffix.length()-1).replace("_","").replace("-","").replace(" ","").replace(".","")
		k=k.get_slice(":",k.count(":"))
		found[k]=true
	for k in ["root","lowerspinejoint","middlespinejoint","upperspinejoint","lowerneckjoint","upperneckjoint","leftshoulderjoint","rightshoulderjoint","lefthipjoint","righthipjoint","leftmidfootjoint","rightmidfootjoint"]:
		if not found.has(k):return false
	return true

static func default_bones(bounds:AABB, hints:Dictionary={}) -> Array:
	# Geometry heuristic for upright bipeds; existing named skeletons refine landmarks.
	var h:float=bounds.size.y;var w:float=maxf(bounds.size.x,0.18);var z:float=bounds.get_center().z
	var coords=[[0,.53],[.10,.42],[.12,.20],[.12,.045],[-.10,.42],[-.12,.20],[-.12,.045],[0,.58],[0,.64],[0,.70],[0,.77],[0,.85],[0,.93],[.12,.79],[.25,.77],[.38,.76],[.47,.75],[-.12,.79],[-.25,.77],[-.38,.76],[-.47,.75]]
	var aliases=["hips","leftupleg","leftleg","leftfoot","rightupleg","rightleg","rightfoot","spine","spine1","spine2","chest","neck","head","leftshoulder","leftarm","leftforearm","lefthand","rightshoulder","rightarm","rightforearm","righthand"]
	var bones:Array=[]
	for i in range(21):
		var p:=Vector3(bounds.get_center().x+float(coords[i][0])*w,bounds.position.y+h*float(coords[i][1]),z)
		for key in hints:
			if key=="phoria_body_"+str(i):p=hints[key];break
			var name:String=str(key).replace("_","").replace(" ","").replace("-","")
			if name.ends_with(aliases[i]) and (i!=7 or not name.ends_with("spine1")):
				p=hints[key];break
		bones.append(arr(p))
	return bones
static func direction(bones:Array,i:int)->Vector3:
	var p:=v(bones[i]);var n:int=NEXT[i];var parent:int=PARENTS[i]
	var d:=v(bones[n])-p if n>=0 else (p-v(bones[parent]) if parent>=0 else Vector3.UP)
	return d.normalized() if d.length_squared()>0.000001 else Vector3.UP
static func _chain(bones:Array,ids:Array)->float:
	var sum:float=0
	for i in range(1,ids.size()):sum+=v(bones[ids[i]]).distance_to(v(bones[ids[i-1]]))
	return sum
static func native_joints(d:Dictionary)->PackedFloat32Array:
	var out:=PackedFloat32Array()
	for b in d.bones:
		var p:=v(b);out.append_array(PackedFloat32Array([p.x,-p.z,p.y]))
	return out
static func apply_native_pose(runtime,id:int,skeleton:Skeleton3D,bones:Array)->bool:
	var f:PackedFloat32Array=runtime.rig_pose(id)
	if f.size()!=87:return false
	var positions:Array[Vector3]=[];var rotations:Array[Quaternion]=[]
	for i in range(21):
		var j:int=i*4;var q:=Quaternion(f[j],f[j+1],f[j+2],f[j+3]).normalized()
		var parent:int=PARENTS[i]
		if parent<0:
			positions.append(Vector3(f[84],f[86],-f[85]));rotations.append((ZUP*q).normalized())
		else:
			positions.append(positions[parent]+rotations[parent]*(v(bones[i])-v(bones[parent])))
			rotations.append((rotations[parent]*q).normalized())
		skeleton.set_bone_pose_position(i,positions[i]);skeleton.set_bone_pose_rotation(i,rotations[i])
	return true
static func physical_sizes(d:Dictionary,reference:Array)->PackedFloat32Array:
	# Adapt limb proportions using the native SDK's supported sized-body API. Preserve
	# its validated joint limits, muscle profiles, and 21-body topology.
	var b:Array=d.bones
	var r:Array=[]
	for p in reference:r.append(arr(ZUP*v(p.frame.pos)))
	var legs:float=(_chain(b,[0,1,2,3])+_chain(b,[0,4,5,6]))/maxf(.01,_chain(r,[0,1,2,3])+_chain(r,[0,4,5,6]))
	var arms:float=(_chain(b,[13,14,15,16])+_chain(b,[17,18,19,20]))/maxf(.01,_chain(r,[13,14,15,16])+_chain(r,[17,18,19,20]))
	var torso:float=_chain(b,[0,7,8,9,10,11])/maxf(.01,_chain(r,[0,7,8,9,10,11]))
	var width:float=v(b[13]).distance_to(v(b[17]))/maxf(.01,v(r[13]).distance_to(v(r[17])))
	return PackedFloat32Array([clampf(legs,.65,1.4),clampf(arms,.65,1.4),clampf(torso,.65,1.4),clampf(width,.7,1.35),1,1,float(d.get("weight",77)),1.75])
func make_mesh(data:Dictionary,bones:Array=[],settings:Dictionary={},with_secondary:bool=false)->ArrayMesh:
	var mesh:=ArrayMesh.new()
	var centers:=PackedVector3Array()
	for bone in bones:centers.append(v(bone))
	for surface_index in range(data.surfaces.size()):
		var surface:Dictionary=data.surfaces[surface_index]
		var a:Array=surface.a.duplicate();var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		if bones.size()==21:
			var bi:=PackedInt32Array();var bw:=PackedFloat32Array();bi.resize(pts.size()*4);bw.resize(pts.size()*4)
			var overrides:=Author.raw_weights(settings,surface_index,pts.size())
			if settings.get("rig_intelligence",0)==1:
				var use_surface:bool=int(settings.get("rig_mapping_version",0))>=6 and data.get("surface_anatomy",false)
				var rig_key:String=str(bones)+str(use_surface)+str(settings.get("body_template",""))+str(settings.get("region_fit",false))
				if surface.get("fit_key","")!=rig_key:
					surface.fit_cache=Intelligence.surface_weights(surface,centers,str(settings.get("body_template",""))) if use_surface else Intelligence.validated_weights(surface,centers);surface.fit_key=rig_key
				var fitted:Dictionary=surface.fit_cache
				bi=fitted.ids.duplicate();bw=fitted.weights.duplicate()
				if settings.get("region_fit",false):
					var region:=preload("res://scripts/rig_region_anatomy.gd").reassign(pts,centers,bi,bw);bi=region.ids;bw=region.weights
				for j in range(pts.size()):
					if overrides[j*2]!=255:Author.override_weights(bi,bw,j,int(overrides[j*2]),float(overrides[j*2+1])/255.0)
			else:
				for j in range(pts.size()):
					var ids:Array[int]=[0,0,0,0];var ds:Array[float]=[INF,INF,INF,INF]
					for i in range(21):
						var d:float=pts[j].distance_squared_to(centers[i])
						for k in range(4):
							if d<ds[k]:ds.insert(k,d);ds.pop_back();ids.insert(k,i);ids.pop_back();break
					var sum:float=0
					for k in range(4):
						var weight:float=1.0/pow(maxf(ds[k],0.0004),1.5);bw[j*4+k]=weight;bi[j*4+k]=ids[k];sum+=weight
					for k in range(4):bw[j*4+k]/=sum
					if overrides[j*2]!=255:Author.override_weights(bi,bw,j,int(overrides[j*2]),float(overrides[j*2+1])/255.0)
			if with_secondary:Secondary.remap(surface,bi,bw,overrides)
			a[Mesh.ARRAY_BONES]=bi;a[Mesh.ARRAY_WEIGHTS]=bw
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},int(surface.get("custom_flags",0)))
		mesh.surface_set_material(mesh.get_surface_count()-1,surface.material)
	return mesh
func save_mod(d:Dictionary,bytes:PackedByteArray)->bool:
	if not valid(d) or bytes.is_empty() or JSON.stringify(d).to_utf8_buffer().size()>MAX_MANIFEST:error="Invalid or oversized mod settings";return false
	var dir:String=ROOT+"/"+d.id
	DirAccess.make_dir_recursive_absolute(dir)
	var f:=FileAccess.open(dir+"/model.glb",FileAccess.WRITE)
	if f==null:error="Cannot write model";return false
	f.store_buffer(bytes);f.close()
	f=FileAccess.open(dir+"/manifest.json",FileAccess.WRITE)
	if f==null:error="Cannot write manifest";return false
	f.store_string(JSON.stringify(d));f.close();entries[d.id]=d.duplicate(true);cache.erase(d.id)
	# Rendered thumbnails are local caches, never part of the mod archive.
	if FileAccess.file_exists(dir+"/preview_v1.png"):DirAccess.remove_absolute(dir+"/preview_v1.png")
	return true
# Catalog edits update only the manifest; the imported GLB is immutable here.
func update_mod(d:Dictionary)->bool:
	if not valid(d) or not entries.has(d.id) or entries[d.id].type!=d.type or JSON.stringify(d).to_utf8_buffer().size()>MAX_MANIFEST:
		error="Invalid catalog edit";return false
	var dir:String=ROOT+"/"+d.id
	if not FileAccess.file_exists(dir+"/model.glb"):
		error="Catalog model file is missing";return false
	var tmp:String=dir+"/manifest.json.tmp"
	var f:=FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:error="Cannot write catalog settings";return false
	f.store_string(JSON.stringify(d));var result:=f.get_error();f.close()
	if result!=OK or DirAccess.rename_absolute(tmp,dir+"/manifest.json")!=OK:
		DirAccess.remove_absolute(tmp);error="Cannot replace catalog settings";return false
	entries[d.id]=d.duplicate(true);cache.erase(d.id)
	if FileAccess.file_exists(dir+"/preview_v1.png"):DirAccess.remove_absolute(dir+"/preview_v1.png")
	return true

# Move the entry outside the scanned catalog, preserving a recoverable local copy.
func remove_mod(id:String)->bool:
	if not entries.has(id) or not id.is_valid_identifier() or id.length()>64:
		error="Catalog entry not found";return false
	var trash:String="user://phoria_mod_trash"
	if DirAccess.make_dir_recursive_absolute(trash)!=OK:
		error="Cannot create model recovery folder";return false
	var dest:String=trash+"/"+id+"_"+str(Time.get_ticks_usec())+"_"+str(randi())
	if DirAccess.rename_absolute(ROOT+"/"+id,dest)!=OK:
		error="Cannot remove catalog entry";return false
	entries.erase(id);cache.erase(id);return true

func export_mod(id:String,path:String)->bool:
	if not entries.has(id):return false
	var pack:=ZIPPacker.new()
	if pack.open(path)!=OK:error="Cannot write mod archive";return false
	var ok:=true
	for name in ["manifest.json","model.glb"]:
		if pack.start_file(name)!=OK:ok=false;break
		if pack.write_file(FileAccess.get_file_as_bytes(ROOT+"/"+id+"/"+name))!=OK:ok=false
		pack.close_file()
	pack.close();return ok
func _archive_ok(path:String)->bool:
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>MAX_BYTES+1024*1024 or file.get_length()<22:return false
	# Validate central-directory declared sizes before ZIPReader allocates entries.
	var bytes:=file.get_buffer(file.get_length());var eocd:int=-1
	for i in range(bytes.size()-22,maxi(-1,bytes.size()-65558),-1):
		if bytes.decode_u32(i)==0x06054b50:eocd=i;break
	if eocd<0 or bytes.decode_u16(eocd+10)!=2:return false
	var at:int=bytes.decode_u32(eocd+16);var seen:Dictionary={}
	for _i in range(2):
		if at<0 or at+46>eocd or bytes.decode_u32(at)!=0x02014b50:return false
		var size:int=bytes.decode_u32(at+24);var n:int=bytes.decode_u16(at+28);var extra:int=bytes.decode_u16(at+30);var comment:int=bytes.decode_u16(at+32)
		if at+46+n+extra+comment>eocd:return false
		var name:String=bytes.slice(at+46,at+46+n).get_string_from_utf8()
		if seen.has(name) or (name!="model.glb" and name!="manifest.json"):return false
		if size<=0 or size>(MAX_BYTES if name=="model.glb" else MAX_MANIFEST):return false
		seen[name]=true;at+=46+n+extra+comment
	return seen.size()==2
func import_mod(path:String)->String:
	if not _archive_ok(path):error="Invalid or oversized mod archive";return ""
	var pack:=ZIPReader.new()
	if pack.open(path)!=OK:error="Cannot open mod archive";return ""
	var files:=pack.get_files()
	if files.size()!=2 or not files.has("manifest.json") or not files.has("model.glb"):pack.close();error="Only manifest.json and model.glb are allowed";return ""
	var d:Variant=JSON.parse_string(pack.read_file("manifest.json").get_string_from_utf8());var bytes:=pack.read_file("model.glb");pack.close()
	if not valid(d):error="Invalid mod manifest";return ""
	var imported:=load_model(bytes,d.type,int(d.get("rig_mapping_version",0))>=3,int(d.get("rig_mapping_version",0))>=4,int(d.get("rig_mapping_version",0))>=5,int(d.get("rig_mapping_version",0))>=6,int(d.get("rig_mapping_version",0))>=7,int(d.get("rig_mapping_version",0))>=8)
	if imported.is_empty():return ""
	if d.type=="character" and not Author.weights_match(d,imported):error="Mesh assignments do not match imported model";return ""
	# Import as a new local entry rather than overwriting the existing mod.
	d.id="mod_"+str(Time.get_ticks_usec())+"_"+str(randi())
	return d.id if save_mod(d,bytes) else ""
func resources(id:String)->Dictionary:
	if cache.has(id):return cache[id]
	if not entries.has(id):return {}
	var d:Dictionary=entries[id];var data:=load_model(FileAccess.get_file_as_bytes(ROOT+"/"+id+"/model.glb"),d.type,int(d.get("rig_mapping_version",0))>=3,int(d.get("rig_mapping_version",0))>=4,int(d.get("rig_mapping_version",0))>=5,int(d.get("rig_mapping_version",0))>=6,int(d.get("rig_mapping_version",0))>=7,int(d.get("rig_mapping_version",0))>=8)
	if data.is_empty():return {}
	if d.type=="character" and not Author.weights_match(d,data):error="Mesh assignments do not match model";return {}
	var res:Dictionary={"mesh":make_mesh(data,d.get("bones",[]),d),"bounds":data.bounds,"endorphin_source":endorphin_source(data.hints)}
	if d.type=="character":
		var skin:=Skin.new()
		for i in range(21):skin.add_bind(i,Transform3D(Basis.IDENTITY,-v(d.bones[i])))
		res.skin=skin
		if not data.get("secondary",[]).is_empty():
			res.secondary=data.secondary
			res.secondary_mesh=make_mesh(data,d.bones,d,true)
	if cache.size()>=(3 if OS.has_feature("mobile") else 6):cache.erase(cache.keys()[0])
	cache[id]=res;return res
# Keep the geometry fit with the already bounded model resource cache. Random
# presets depend on the chosen seed and deliberately bypass this cache.
func collision_reference(rt,key:String,rig:Array,body:String,seed:int,custom:PackedFloat32Array)->Dictionary:
	var res:=resources(key);var d:Dictionary=entries[key]
	if res.is_empty():return {}
	if body=="Random" or not Binding.can_auto_fit(d):return Binding.prepare_reference(rt,d,rig,res.mesh,body,seed,custom)
	var k:String=JSON.stringify([rig,d,body,Array(custom)]).sha256_text()
	var fits:Dictionary=res.get("collision_fits",{})
	if fits.has(k):return fits[k]
	var ref:=Binding.prepare_reference(rt,d,rig,res.mesh,body,seed,custom)
	if not ref.is_empty():
		if fits.size()>=8:fits.erase(fits.keys()[0])
		fits[k]=ref;res.collision_fits=fits
	return ref

func attach_character(host,id:int,key:String,binding_ref:Dictionary={})->bool:
	var res:=resources(key)
	if res.is_empty():return false
	var a:Dictionary=host.agents[id];var skeleton:=Skeleton3D.new();skeleton.name="ImportedSkeleton";a.root.add_child(skeleton)
	var d:Dictionary=entries[key]
	var bind_rot:Array[Quaternion]=[];var reference:Array=[]
	var frames:PackedFloat32Array=host.runtime.part_frames(id)
	if frames.size()!=147:skeleton.queue_free();return false
	for i in range(21):reference.append([frames[i*7],frames[i*7+2],-frames[i*7+1]])
	for i in range(21):
		skeleton.add_bone(NAMES[i]);skeleton.set_bone_rest(i,Transform3D(Basis.IDENTITY,v(d.bones[i])))
		var j:int=i*7;var native:Quaternion=ZUP*Quaternion(frames[j+3],frames[j+4],frames[j+5],frames[j+6]).normalized()
		bind_rot.append(native.inverse()*Quaternion(direction(d.bones,i),direction(reference,i)))
	var mi:=MeshInstance3D.new();mi.name="ImportedModel";mi.mesh=res.mesh;mi.skin=res.skin;mi.add_to_group("phoria_mod_visual");a.root.add_child(mi);mi.skeleton=mi.get_path_to(skeleton)
	# Physics/debug shells remain present for all the existing controllers.
	for node in a.nodes:
		node.set_meta("custom_proxy_layers",node.layers);node.layers=0
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for eye in a.face:eye.queue_free()
	a.face=[];a["custom_model_node"]=mi;a["custom_skeleton"]=skeleton;a["custom_bind_rot"]=bind_rot;a["custom_rig_bones"]=d.bones
	if Binding.enabled(d):
		var state:=Binding.configure(skeleton,mi,binding_ref,host.runtime.body_dimensions(id),frames,d)
		if state.is_empty():return false
		a["physical_binding_state"]=state
	if res.has("secondary_mesh"):
		mi.mesh=res.secondary_mesh
		a["secondary_motion"]=Secondary.attach(skeleton,mi,res.secondary)
		if a.secondary_motion.is_empty():mi.mesh=res.mesh;a.erase("secondary_motion")
	_setup_team_materials(a,mi,d)
	var idle_mode:String=str(d.get("idle_mode","auto"))
	if idle_mode in ["auto","player","gta4"] and (idle_mode!="auto" or d.get("idle",{}).is_empty()):
		a["player_idle_state"]=IdleDriver.configure(d,host.rig,res.get("endorphin_source",false))
	elif idle_mode!="native" and not d.get("idle",{}).is_empty():
		a["custom_idle"]=d.idle.duplicate(true);a["custom_idle_bind"]=Author.bind_body_idle(host.runtime,id) if Binding.enabled(d) else Author.bind_idle(host.runtime,id,d.bones);a["custom_idle_owned"]=false
	return true
# Opt-in per-instance body tint. Never change the shared mesh or unlisted eye materials.
static func _setup_team_materials(a:Dictionary,mi:MeshInstance3D,d:Dictionary)->void:
	if d.get("team_tint_body",false)!=true:return
	var materials:Array=[]
	for i in range(mi.mesh.get_surface_count()):
		var source:=mi.mesh.surface_get_material(i) as StandardMaterial3D
		if source==null or source.resource_name!="Body":continue
		var local:=source.duplicate() as StandardMaterial3D
		mi.set_surface_override_material(i,local)
		materials.append({"material":local,"neutral":source.albedo_color})
	if materials.is_empty():return
	a["team_tint_materials"]=materials
	_sync_team_materials(a)
static func _sync_team_materials(a:Dictionary)->void:
	if not a.has("team_tint_materials"):return
	var team:int=int(a.get("team",0))
	if team==int(a.get("team_tint_last",-999)):return
	a["team_tint_last"]=team
	for item in a.team_tint_materials:
		var color:Color=item.neutral
		if team>0 and team<TeamCatalog.COLORS.size():
			color=TeamCatalog.COLORS[team];color.a=item.neutral.a
		item.material.albedo_color=color
static func fit_actor_definition(a:Dictionary,runtime,id:int,reference:Array,binding_ref:Dictionary={})->void:
	# Store actual fitted rest frames for procedural recovery. Keep native joint ownership intact.
	var f:PackedFloat32Array=runtime.part_frames(id)
	var dims:PackedFloat32Array=runtime.body_dimensions(id)
	if f.size()!=147 or dims.size()!=63:return
	a["custom_stand_frames"]=f.duplicate()
	var fitted:Array=a.rig
	var anchor_dims:PackedFloat32Array=binding_ref.get("pose_dims",dims)
	var shifts:=Binding.collider_shifts(binding_ref,f)
	var root:=Vector3(f[0],f[1],f[2]);var original_root:=v(fitted[0].frame.pos)
	for i in range(21):
		var j:int=i*7;var p:=Vector3(f[j],f[j+1],f[j+2]);var q:=Quaternion(f[j+3],f[j+4],f[j+5],f[j+6]).normalized()
		fitted[i].frame={"pos":arr(p-root+original_root),"rot":[q.x,q.y,q.z,q.w]}
		fitted[i].mass=dims[i*3];fitted[i].radius=dims[i*3+1];fitted[i].half=dims[i*3+2]
		# Native fit scales the child anchor by its axial body scale. Reconnect the parent
		# to the same measured world pivot to keep retargeted animation frames coherent.
		if i>0:
			var parent:int=int(fitted[i].parent);var k:int=parent*7
			var pp:=Vector3(f[k],f[k+1],f[k+2]);var pq:=Quaternion(f[k+3],f[k+4],f[k+5],f[k+6]).normalized()
			var half:float=float(reference[i].half)
			var scale:float=anchor_dims[i*3+2]/half if half>0.0001 else anchor_dims[i*3+1]/maxf(0.001,float(reference[i].radius))
			var anchor:=v(reference[i].anchor)*scale
			if shifts.size()==21:anchor-=shifts[i]
			fitted[i].anchor=arr(anchor);fitted[i].anchor_parent=arr(pq.inverse()*(p+q*anchor-pp))
	fitted[0]["model_slot"]="fitted"
func update_character(a:Dictionary,runtime,id:int,frames:PackedFloat32Array=PackedFloat32Array())->void:
	if not a.has("custom_skeleton"):return
	_sync_team_materials(a)
	var skeleton:Skeleton3D=a.custom_skeleton;var rotations:Array=a.custom_bind_rot
	if a.has("physical_binding_state"):
		Binding.drive(skeleton,frames if not frames.is_empty() else runtime.part_frames(id),a.physical_binding_state);return
	if a.get("native_fitted",false):
		# Never silently leave the skin at its bind pose if a retarget packet is unavailable.
		if apply_native_pose(runtime,id,skeleton,a.custom_rig_bones):return
	for i in range(21):
		var node:Node3D=a.nodes[i]
		skeleton.set_bone_pose_position(i,node.position);skeleton.set_bone_pose_rotation(i,node.quaternion*rotations[i])
func update_secondary(a:Dictionary)->void:
	var state:Dictionary=a.get("secondary_motion",{})
	if state.is_empty() or not is_instance_valid(a.get("custom_skeleton")):return
	var frame:=Engine.get_physics_frames()
	if frame==state.frame:return
	var dt:=clampf(float(frame-state.frame)/float(Engine.physics_ticks_per_second),0.,.066) if state.frame>=0 else 0.
	state.frame=frame
	Secondary.tick(a.custom_skeleton,state,dt)

func spawn_object(host,key:String,at:Vector3)->void:
	if not entries.has(key):return
	var d:Dictionary=entries[key];var res:=resources(key)
	if res.is_empty() or not host._can_add_prop(d.boxes.size()):host._set_status("Custom object unavailable or prop limit reached");return
	var b:=RigidBody3D.new();b.mass=float(d.mass);b.continuous_cd=true
	var mat:=PhysicsMaterial.new();mat.friction=float(d.friction);mat.bounce=float(d.bounce);b.physics_material_override=mat
	var sections:Array=[];var bounds:=AABB();var first:=true
	for box in d.boxes:
		var size:=v(box.size);var center:=v(box.center);var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size;c.shape=shape;c.position=center;b.add_child(c)
		var aabb:=AABB(center-size*0.5,size);bounds=aabb if first else bounds.merge(aabb);first=false;sections.append([size,center])
	var mi:=MeshInstance3D.new();mi.mesh=res.mesh;mi.add_to_group("phoria_mod_visual");b.add_child(mi)
	b.set_meta("half",bounds.size*0.5);b.set_meta("kind","Custom: "+str(d.name));b.set_meta("custom_mod",key);b.set_meta("construction_parts",sections)
	b.position=at-Vector3.UP*bounds.position.y+Vector3.UP*0.02;host.add_child(b);host.props.append(b);host._attach_prop_shadow(b)
	if host.sandbox!=null:host.sandbox.undo_stack.append(["prop",b])
	host._set_status("Spawned "+str(d.name))
