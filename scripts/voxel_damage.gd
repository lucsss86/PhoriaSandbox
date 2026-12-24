extends RefCounted
## Port of Delirium main.rs Voxels::{new,cell,dig,surface,mesh}.
## Local-space 15mm cells; preserve native collisions and smooth capsule skin.
const VOX:=0.015
const HOLE:=0.03
const DIRS: Array[Vector3]=[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
var states:Dictionary={}
var voxel_templates:Dictionary={}
var wound_mat:StandardMaterial3D
var low_poly:bool=false
var fx
func _init()->void:
	wound_mat=StandardMaterial3D.new()
	wound_mat.vertex_color_use_as_albedo=true
	wound_mat.roughness=0.85
	wound_mat.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
	wound_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
func _index(s:Dictionary,p:Vector3)->int:
	var c:=Vector3i(((p-Vector3(s["lo"]))/VOX).floor())
	var n:Vector3i=s["n"]
	if c.x<0 or c.y<0 or c.z<0 or c.x>=n.x or c.y>=n.y or c.z>=n.z:return -1
	return c.x+n.x*(c.y+n.y*c.z)
func _at(s:Dictionary,i:int)->Vector3:
	var n:Vector3i=s["n"]
	@warning_ignore("integer_division")
	var y:int=(i/n.x)%n.y
	@warning_ignore("integer_division")
	var z:int=i/(n.x*n.y)
	return Vector3(s["lo"])+(Vector3(i%n.x,y,z)+Vector3.ONE*0.5)*VOX
func _distance(s:Dictionary,p:Vector3)->float:
	return p.distance_to(Vector3.UP*clampf(p.y,-float(s["half"]),float(s["half"])))
func _inside(s:Dictionary,p:Vector3)->bool:
	if s["boxed"]:
		var h:Vector3=s["ext"]
		return absf(p.x)<=h.x and absf(p.y)<=h.y and absf(p.z)<=h.z
	return _distance(s,p)<=float(s["radius"])
func _core(s:Dictionary,p:Vector3)->bool:
	return float(s["core"])>0.0 and _distance(s,p)<float(s["core"])
func _make(node:MeshInstance3D,part:Dictionary)->Dictionary:
	var r:float=part["radius"];var half:float=part["half"]
	var ext:=Vector3(r,half+r,r)
	var boxed:bool=part.get("boxed")!=null
	if boxed:
		var b:Array=part["boxed"];ext=Vector3(b[0],b[1],b[2])
	var n:=Vector3i((ext*2.0/VOX).ceil())
	n=Vector3i(maxi(1,n.x),maxi(1,n.y),maxi(1,n.z))
	var name:String=part["name"]
	var core:float=0.0 if boxed or name.contains("Spine") or name.contains("Pelvis") or name=="Buttocks" else r*(0.85 if name.contains("Head") else 0.25)
	var s:Dictionary={"n":n,"lo":-Vector3(n)*VOX/2.0,"ext":ext,"radius":r,"half":half,"boxed":boxed,"core":core,"original":node.mesh}
	var cells:=n.x*n.y*n.z
	var alive:=PackedByteArray();alive.resize(cells)
	var skin:=PackedByteArray();skin.resize(cells)
	var dug:=PackedByteArray();dug.resize(cells)
	var cache_key:String=str(n)+"|"+str(ext)+"|"+str(r)+"|"+str(half)+"|"+str(core)+"|"+str(boxed)
	if voxel_templates.has(cache_key):
		alive=voxel_templates[cache_key][0].duplicate()
		skin=voxel_templates[cache_key][1]
	else:
		for i in range(cells):
			var p:=_at(s,i)
			alive[i]=int(_inside(s,p) and not _core(s,p))
			if alive[i]:
				for d in DIRS:
					if not _inside(s,p+d*VOX):skin[i]=1;break
		if voxel_templates.size()<24:voxel_templates[cache_key]=[alive.duplicate(),skin]
	s["alive"]=alive;s["skin"]=skin;s["dug"]=dug
	var wound:=MeshInstance3D.new();wound.material_override=wound_mat;node.add_child(wound);s["wound"]=wound
	return s
func _is_dug(s:Dictionary,p:Vector3)->bool:
	var i:=_index(s,p)
	return i>=0 and s["dug"][i]!=0
func hit(node:MeshInstance3D,part:Dictionary,at:Vector3,direction:Vector3,scale:float=1.0,mode:String="shot",blade:Vector3=Vector3.ZERO)->Dictionary:
	if not is_instance_valid(node):return {}
	var key:=node.get_instance_id()
	if not states.has(key):
		states[key]=_make(node,part)
		var cleanup:=_forget_id.bind(key)
		if not node.tree_exiting.is_connected(cleanup):
			node.tree_exiting.connect(cleanup,CONNECT_ONE_SHOT)
	var s:Dictionary=states[key]
	var local:=node.to_local(at)
	var dir:Vector3=(node.global_basis.inverse()*direction).normalized()
	var hole:float=HOLE*sqrt(clampf(scale,0.25,4.0))
	var reach:float=Vector3(s["lo"]).length()*2.0
	if dir.length_squared()<0.01:return {}
	var t:float=-VOX*2.0
	var changed:=false
	var alive:PackedByteArray=s["alive"];var dug:PackedByteArray=s["dug"]
	var entered:bool=false;var exit_local:=Vector3.ZERO;var has_exit:bool=false
	var tangent:Vector3=(node.global_basis.inverse()*blade).normalized()
	if mode=="cut":
		# A short swept slot in the same voxel field, batched to one mesh rebuild.
		tangent=(tangent-dir*tangent.dot(dir)).normalized()
		if tangent.length_squared()<0.01:tangent=dir.cross(Vector3.UP if absf(dir.y)<0.9 else Vector3.RIGHT).normalized()
		for i in range(alive.size()):
			if alive[i]==0:continue
			var delta:Vector3=_at(s,i)-local
			var depth:float=delta.dot(dir);var along:float=delta.dot(tangent)
			if depth< -hole or depth>hole*2.2 or absf(along)>hole*2.6:continue
			if (delta-dir*depth-tangent*along).length()>hole*0.70:continue
			alive[i]=0;dug[i]=1;changed=true
	else:
		while t<reach:
			var x:Vector3=local+dir*t
			if _inside(s,x):entered=true
			elif entered:
				exit_local=x-dir*VOX*0.5;has_exit=true;break
			if mode=="shot" and _core(s,x):break
			var i:int=_index(s,x)
			if i>=0 and (alive[i]!=0 or (mode=="pierce" and _inside(s,x))):
				var rad:int=ceili(hole/VOX)
				for dz in range(-rad,rad+1):
					for dy in range(-rad,rad+1):
						for dx in range(-rad,rad+1):
							var offset:=Vector3(dx,dy,dz)*VOX
							if offset.length()>hole:continue
							var j:int=_index(s,x+offset)
							if j>=0 and alive[j]!=0:alive[j]=0;dug[j]=1;changed=true
				if mode=="shot":break
			t+=VOX*0.5
	if not changed:return {}
	if fx!=null:fx.track_wound(node,at,-direction,part)
	s["alive"]=alive;s["dug"]=dug
	if low_poly:
		# Bounding box of all damaged cells: skip untouched triangles cheaply.
		var n:Vector3i=s.n
		var low:Vector3i=n;var high:=Vector3i(-1,-1,-1)
		for index in range(dug.size()):
			if dug[index]==0:continue
			@warning_ignore("integer_division")
			var cell:=Vector3i(index%n.x,(index/n.x)%n.y,index/(n.x*n.y))
			low=low.min(cell);high=high.max(cell)
		s["damage_min"]=low;s["damage_max"]=high
		# Keep the authored skin, removing only triangles where persistent damage
		# intersects it. Triangulate the exposed cavity, not the whole limb.
		var remesh=preload("res://scripts/poly_voxel_surface.gd")
		var skin_color:Color=node.material_override.albedo_color if node.material_override is StandardMaterial3D else Color.WHITE
		var cavity:ArrayMesh=remesh.build(s,VOX,skin_color)
		node.mesh=remesh.cut_skin(s,VOX)
		s["wound"].mesh=cavity
		return {"exit":node.to_global(exit_local)} if has_exit and mode=="pierce" else {}
	# The original retains undamaged smooth skin and removes triangles beside dug cells.
	if not s["boxed"]:
		var source:Mesh=s["original"]
		var a:Array=source.surface_get_arrays(0)
		var pos:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			for i in range(pos.size()):indices.append(i)
		var keep:=PackedInt32Array()
		for i in range(0,indices.size()-2,3):
			var c:Vector3=(pos[indices[i]]+pos[indices[i+1]]+pos[indices[i+2]])/3.0
			var inward:Vector3=(Vector3.UP*clampf(c.y,-float(s["half"]),float(s["half"]))-c).normalized()*VOX
			if not _is_dug(s,c) and not _is_dug(s,c+inward):keep.append_array(PackedInt32Array([indices[i],indices[i+1],indices[i+2]]))
		a[Mesh.ARRAY_INDEX]=keep
		var surface:=ArrayMesh.new()
		if not keep.is_empty():surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		node.mesh=surface
	else:
		# Boxes are represented by the actual exposed cell faces, not decals.
		node.mesh=ArrayMesh.new()
	var verts:=PackedVector3Array();var norms:=PackedVector3Array();var colors:=PackedColorArray();var ix:=PackedInt32Array()
	var skin:PackedByteArray=s["skin"]
	var mat:StandardMaterial3D=node.material_override
	for i in range(alive.size()):
		if alive[i]==0:continue
		var x:=_at(s,i)
		if not s["boxed"]:
			var near:=false
			for d in DIRS:
				if _is_dug(s,x+d*VOX):near=true;break
			if not near:continue
		var h:=fposmod(sin(float(i)*12.9898)*43758.545,1.0)
		var c:Color=mat.albedo_color if skin[i]!=0 else (Color8(153,18,23) if h<0.45 else (Color8(115,10,15) if h<0.8 else Color8(184,56,56)))
		c.a=1.0
		for d in DIRS:
			var k:=_index(s,x+d*VOX)
			if k>=0 and alive[k]!=0:continue
			var u:=d.cross(Vector3.UP if absf(d.y)<0.9 else Vector3.RIGHT).normalized();var w:=d.cross(u)
			var base:=verts.size()
			for ab in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				verts.append(x+(d+u*ab.x+w*ab.y)*VOX/2.0);norms.append(d);colors.append(c)
			ix.append_array(PackedInt32Array([base,base+2,base+1,base,base+3,base+2]))
	var m:=ArrayMesh.new();var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=norms;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=ix
	if not ix.is_empty():m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	s["wound"].mesh=m
	return {"exit":node.to_global(exit_local)} if has_exit and mode=="pierce" else {}
func _forget_id(key:int)->void:
	states.erase(key)
func forget(node:MeshInstance3D)->void:
	if is_instance_valid(node):_forget_id(node.get_instance_id())
func clear(node:MeshInstance3D)->void:
	if not is_instance_valid(node):return
	if fx!=null:fx.clear_wound(node)
	var key:=node.get_instance_id()
	if not states.has(key):return
	var s:Dictionary=states[key]
	node.mesh=s["original"]
	if is_instance_valid(s.get("wound")):s["wound"].queue_free()
	_forget_id(key)
