extends RefCounted
## Port of the room's xray_bones geometry: limb rods and knuckles, spine/rib
## rings, pelvis, and a reduced LOD of the original skull.bin mesh.
var cache:Dictionary={}
var skull_data:Array=[]
var bone_mat:StandardMaterial3D
var socket_mat:StandardMaterial3D
var injury_mat:StandardMaterial3D
var white_mat:StandardMaterial3D
var fracture_cache:Dictionary={}
var fade_materials:Dictionary={}
var sphere:SphereMesh
var rod:CylinderMesh
var ring:TorusMesh
func _init()->void:
	var d:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/showcase/skull-lod.json"))
	if d is Array:skull_data=d
	bone_mat=StandardMaterial3D.new();bone_mat.albedo_color=Color(0.90,0.87,0.78);bone_mat.roughness=0.6
	socket_mat=StandardMaterial3D.new();socket_mat.albedo_color=Color(0.04,0.04,0.05);socket_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	injury_mat=bone_mat.duplicate() as StandardMaterial3D;injury_mat.albedo_color=Color(1.0,0.06,0.035)
	injury_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;injury_mat.no_depth_test=true;injury_mat.emission_enabled=true;injury_mat.emission=Color(1.0,0.055,0.025);injury_mat.emission_energy_multiplier=0.35
	white_mat=bone_mat.duplicate() as StandardMaterial3D;white_mat.albedo_color=Color(1,1,1);white_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;white_mat.no_depth_test=true
	set_opacity(1.0)
	sphere=SphereMesh.new();sphere.radius=1.0;sphere.height=2.0;sphere.radial_segments=10;sphere.rings=5
	rod=CylinderMesh.new();rod.top_radius=1.0;rod.bottom_radius=1.0;rod.height=1.0;rod.radial_segments=10;rod.rings=1
	ring=TorusMesh.new();ring.inner_radius=0.9;ring.outer_radius=1.1;ring.rings=16;ring.ring_segments=8
func set_opacity(value:float)->void:
	for mat in [bone_mat,socket_mat]:
		mat.albedo_color.a=clampf(value,0.0,1.0)
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA if value<0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
		# X-ray is visible through the translucent skin, but retains normal depth.
		mat.render_priority=1
	for mat in [injury_mat,white_mat]:
		mat.albedo_color.a=1.0;mat.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED;mat.render_priority=2
func _ball(s:SurfaceTool,p:Vector3,r:float)->void:
	s.append_from(sphere,0,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r),p))
func _rod(s:SurfaceTool,a:Vector3,b:Vector3,r:float)->void:
	var d:Vector3=b-a
	if d.length()<0.0001:return
	var turn:=Basis(Quaternion(Vector3.UP,d.normalized()))
	s.append_from(rod,0,Transform3D(turn*Basis.from_scale(Vector3(r,d.length(),r)),(a+b)*0.5))
func _ring(s:SurfaceTool,p:Vector3,axes:Basis,a:float,b:float)->void:
	s.append_from(ring,0,Transform3D(axes*Basis.from_scale(Vector3(a,minf(a,b),b)),p))
func _reach(p:Dictionary,d:Vector3)->float:
	if p.get("boxed")!=null:
		var e:Array=p["boxed"];return absf(d.x)*float(e[0])+absf(d.y)*float(e[1])+absf(d.z)*float(e[2])
	return absf(d.y)*float(p["half"])+float(p["radius"])
func _skull(which:int,axes:Basis,offset:Vector3,k:float)->ArrayMesh:
	var mesh:=ArrayMesh.new()
	if skull_data.size()!=2:return mesh
	var data:Dictionary=skull_data[which];var v:Array=data["v"];var ids:Array=data["i"]
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,ids.size(),3):
		for j in [0,2,1]:
			var n:int=int(ids[i+j])*3
			st.add_vertex(axes*Vector3(v[n],v[n+1],v[n+2])*k+offset)
	st.index();st.generate_normals();return st.commit()
func _meshes(p:Dictionary)->Array:
	var name:String=str(p["name"]);var r:float=p["radius"];var h:float=p["half"]
	var key:String=name+":"+str(r)+":"+str(h)+":"+str(p.get("boxed"))+":"+str(p.get("bind",p.get("frame")))
	if cache.has(key):return cache[key]
	var q:Array=p.get("bind",p["frame"]["rot"]);var inv:=Quaternion(q[0],q[1],q[2],q[3]).normalized().inverse()
	var up:Vector3=(inv*Vector3.BACK).normalized();var fwd:Vector3=-(inv*Vector3.UP).normalized();var side:Vector3=up.cross(fwd).normalized();fwd=side.cross(up)
	var lat:float=_reach(p,side);var deep:float=_reach(p,fwd);var tall:float=_reach(p,up)
	var axes:=Basis(side,up,side.cross(up));var result:Array=[]
	if name.ends_with("Head") and skull_data.size()==2:
		var k:float=lat*0.85/0.79;var shift:Vector3=up*(tall*0.85-1.1*k)
		var face_axes:=Basis(side,up,fwd)
		result=[_skull(0,face_axes,shift,k),_skull(1,face_axes,shift,k)]
	else:
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if name.ends_with("Neck"):
			_rod(st,-up*tall,up*tall,r*0.25);_ball(st,Vector3.ZERO,r*0.35)
		elif name.contains("Spine"):
			var back:Vector3=-fwd*deep*0.55
			_ball(st,back,r*0.30);_rod(st,back-up*tall*0.6,back+up*tall*0.6,r*0.16)
			if not name.ends_with("Spine") and not name.ends_with("Spine0"):_ring(st,-fwd*deep*0.1,axes,lat*0.8,deep*0.75)
		elif name.ends_with("Pelvis") or name.ends_with("Buttocks"):
			_ring(st,Vector3.ZERO,axes,lat*0.75,deep*0.6);_ball(st,side*lat*0.6,r*0.35);_ball(st,-side*lat*0.6,r*0.35);_ball(st,-fwd*deep*0.5,r*0.3)
		elif p.get("boxed")!=null:
			var e:Array=p["boxed"];var dims:=Vector3(e[0],e[1],e[2]);var axis:int=dims.max_axis_index();var l:=Vector3.ZERO;l[axis]=dims[axis]
			dims[axis]=0.0;var wi:int=dims.max_axis_index();var w:=Vector3.ZERO;w[wi]=dims[wi];var rad:float=w.length()*0.18
			for o in [-0.55,0.0,0.55]:_rod(st,-l*0.8+w*o,l*0.8+w*o,rad)
			_ball(st,l*0.8,rad*2.2);_ball(st,-l*0.8,rad*2.2)
		else:
			var rad:float=r*(0.12 if name.contains("Clavicle") else (0.25 if name.contains("Hand") else 0.2));var k:float=rad*1.7
			_rod(st,-Vector3.UP*h,Vector3.UP*h,rad)
			for y in [-h,h]:
				_ball(st,Vector3(k*0.7,y,0),k);_ball(st,Vector3(-k*0.7,y,0),k)
		result=[st.commit(),null]
	if cache.size()>192:cache.clear()
	cache[key]=result;return result
# Original room broken_bone: split each source triangle at the bone's midpoint,
# separate both halves and bend the positive half by 0.5 rad. This is visual
# fracture geometry; collision joints are deliberately left to native physics.
func _fracture(mesh:Mesh,p:Dictionary)->ArrayMesh:
	var key:int=mesh.get_instance_id()
	if fracture_cache.has(key):return fracture_cache[key]
	var name:String=str(p["name"])
	var along:=Vector3.UP
	if p.get("boxed")!=null:
		var e:Array=p["boxed"];var dimensions:=Vector3(e[0],e[1],e[2]);along=Vector3.ZERO;along[dimensions.max_axis_index()]=1.0
	elif name.contains("Head") or name.contains("Neck") or name.contains("Buttocks") or name.contains("Pelvis") or name.contains("Spine"):
		var q:Array=p.get("bind",p["frame"]["rot"]);along=Quaternion(q[0],q[1],q[2],q[3]).normalized().inverse()*Vector3.BACK
	along=along.normalized()
	var perpendicular:=along.cross(Vector3.RIGHT if absf(along.x)<0.8 else Vector3.FORWARD).normalized()
	var bend:=Quaternion(perpendicular,0.5)
	var gap:float=(float(p["half"])+float(p["radius"]))*0.15
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for surface in range(mesh.get_surface_count()):
		var arrays:Array=mesh.surface_get_arrays(surface)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var norms:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
		var ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if ids.is_empty():
			ids.resize(verts.size())
			for j in range(verts.size()):ids[j]=j
		for j in range(0,ids.size()-2,3):
			var far:bool=(verts[ids[j]]+verts[ids[j+1]]+verts[ids[j+2]]).dot(along)>0.0
			for k in range(j,j+3):
				var ix:int=ids[k]
				if norms.size()==verts.size():st.set_normal(bend*norms[ix] if far else norms[ix])
				st.add_vertex(bend*verts[ix]+along*gap if far else verts[ix]-along*gap)
	st.generate_normals();var result:=st.commit()
	if fracture_cache.size()>192:fracture_cache.clear()
	fracture_cache[key]=result;return result

func _fade_mat(red:bool,alpha:float)->StandardMaterial3D:
	var slot:int=clampi(int(ceil(alpha*20.0)),0,20)
	var key:int=slot+32*int(red)
	if not fade_materials.has(key):
		var mat:StandardMaterial3D=(injury_mat if red else white_mat).duplicate() as StandardMaterial3D
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color.a=float(slot)/20.0
		if red:mat.emission_energy_multiplier*=mat.albedo_color.a
		fade_materials[key]=mat
	return fade_materials[key]
func update(actor:Dictionary,visible:bool,levels:PackedInt32Array=PackedInt32Array(),full:bool=true,alphas:PackedFloat32Array=PackedFloat32Array())->void:
	if not actor.has("bone_skin_root"):
		if not visible:return
		var root:=Node3D.new();actor["root"].add_child(root);actor["bone_skin_root"]=root
		var parts:Array=[]
		for p in actor["rig"]:
			var node:=Node3D.new();root.add_child(node);parts.append(node)
			var meshes:Array=_meshes(p)
			for i in range(meshes.size()):
				if meshes[i]==null:continue
				var m:=MeshInstance3D.new();m.mesh=meshes[i];m.material_override=bone_mat if i==0 else socket_mat
				m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.set_meta("bone_primary",i==0);m.set_meta("normal_mesh",meshes[i]);node.add_child(m)
		actor["bone_skin_parts"]=parts
	actor["bone_skin_root"].visible=visible
	if not visible:return
	for i in range(actor["nodes"].size()):
		var part:Node3D=actor["bone_skin_parts"][i]
		var level:int=levels[i] if i<levels.size() else -1
		part.transform=actor["nodes"][i].transform
		var alpha:float=alphas[i] if i<alphas.size() else 1.0
		part.visible=full or (level>=2 and alpha>0.0)
		if not part.visible:continue
		for child in part.get_children():
			if not child is MeshInstance3D:continue
			var primary:bool=bool(child.get_meta("bone_primary",false))
			var original:Mesh=child.get_meta("normal_mesh")
			child.visible=primary or (full and level<4)
			if not primary:
				child.material_override=socket_mat;continue
			if level>=4:
				child.mesh=_fracture(original,actor["rig"][i]);child.material_override=_fade_mat(true,alpha) if alpha<0.99 and not full else injury_mat
			else:
				child.mesh=original;child.material_override=(_fade_mat(false,alpha) if alpha<0.99 and not full else white_mat) if level>=2 else bone_mat
