extends RefCounted
## Marching tetrahedra over the original persistent damage field.
## Only the local damaged boundary is rebuilt. The original skin stays intact.
const OFFSETS=[Vector3i(0,0,0),Vector3i(1,0,0),Vector3i(1,1,0),Vector3i(0,1,0),Vector3i(0,0,1),Vector3i(1,0,1),Vector3i(1,1,1),Vector3i(0,1,1)]
const TETS=[[0,5,1,6],[0,1,2,6],[0,2,3,6],[0,3,7,6],[0,7,4,6],[0,4,5,6]]
static func _cell(c:Vector3i,n:Vector3i)->int:
	if c.x<0 or c.y<0 or c.z<0 or c.x>=n.x or c.y>=n.y or c.z>=n.z:return -1
	return c.x+n.x*(c.y+n.y*c.z)
static func _triangle(surf:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,outward:Vector3,color:Color)->void:
	var normal:Vector3=(b-a).cross(c-a).normalized()
	if normal.length_squared()<0.01:return
	# Godot uses clockwise front faces.
	if normal.dot(outward)>0.0:
		var swap:Vector3=b;b=c;c=swap
		normal=-normal
	for v in [a,b,c]:
		surf.set_normal(-normal);surf.set_color(color);surf.add_vertex(v)
static func build(state:Dictionary,voxel:float,skin_color:Color)->ArrayMesh:
	var n:Vector3i=state.n;var lo:Vector3=state.lo
	var alive:PackedByteArray=state.alive;var dug:PackedByteArray=state.dug
	var surf:=SurfaceTool.new();surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Restrict traversal to damaged cells without altering the original cavity.
	var low:Vector3i=Vector3i(state.get("damage_min",Vector3i.ZERO))-Vector3i(2,2,2)
	var high:Vector3i=Vector3i(state.get("damage_max",n))+Vector3i(2,2,2)
	for z in range(maxi(-1,low.z),mini(n.z,high.z+1)):
		for y in range(maxi(-1,low.y),mini(n.y,high.y+1)):
			for x in range(maxi(-1,low.x),mini(n.x,high.x+1)):
				var origin:=Vector3i(x,y,z);var ids:Array[int]=[];var solid:Array[bool]=[];var p:Array[Vector3]=[];var count:int=0
				for off in OFFSETS:
					var c:Vector3i=origin+Vector3i(off);var k:int=_cell(c,n);var occupied:bool=k>=0 and alive[k]!=0
					ids.append(k);solid.append(occupied);count+=int(occupied);p.append(lo+(Vector3(c)+Vector3.ONE*0.5)*voxel)
				if count==0 or count==8:continue
				for tet in TETS:
					var ins:Array[int]=[];var outs:Array[int]=[];var wound:bool=false
					for k in tet:
						if solid[k]:ins.append(k)
						else:
							outs.append(k)
							if ids[k]>=0 and dug[ids[k]]!=0:wound=true
					if ins.is_empty() or outs.is_empty() or not wound:continue
					var a:=Vector3.ZERO;var b:=Vector3.ZERO
					for k in ins:a+=p[k]
					for k in outs:b+=p[k]
					var outward:Vector3=(b/float(outs.size())-a/float(ins.size())).normalized()
					var color:Color=skin_color
					if wound:color=Color(0.40,0.035,0.045).lerp(Color(0.63,0.095,0.10),0.5+0.5*sin(float(x*13+y*7+z*3)))
					if ins.size()==1 or outs.size()==1:
						var one:int=ins[0] if ins.size()==1 else outs[0];var rest:Array[int]=outs if ins.size()==1 else ins
						_triangle(surf,(p[one]+p[rest[0]])*0.5,(p[one]+p[rest[1]])*0.5,(p[one]+p[rest[2]])*0.5,outward,color)
					else:
						var q0:Vector3=(p[ins[0]]+p[outs[0]])*0.5;var q1:Vector3=(p[ins[0]]+p[outs[1]])*0.5
						var q2:Vector3=(p[ins[1]]+p[outs[1]])*0.5;var q3:Vector3=(p[ins[1]]+p[outs[0]])*0.5
						_triangle(surf,q0,q1,q2,outward,color);_triangle(surf,q0,q2,q3,outward,color)
	return _finish_cavity(surf.commit(),state,voxel,skin_color)

static func _skin_depth(state:Dictionary,p:Vector3)->float:
	if state.boxed:
		var margin:Vector3=Vector3(state.ext)-p.abs()
		return minf(margin.x,minf(margin.y,margin.z))
	return float(state.radius)-p.distance_to(Vector3.UP*clampf(p.y,-float(state.half),float(state.half)))

static func _finish_cavity(mesh:ArrayMesh,state:Dictionary,voxel:float,skin_color:Color)->ArrayMesh:
	if mesh==null or mesh.get_surface_count()==0:return ArrayMesh.new()
	var data:Array=mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var colors:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var ids:Dictionary={};var unique:Array[Vector3]=[];var neighbors:Array[Dictionary]=[];var mapping:Array[int]=[]
	for p in vertices:
		var key:=Vector3i((p/(voxel*0.25)).round())
		if not ids.has(key):
			ids[key]=unique.size();unique.append(p);neighbors.append({})
		mapping.append(int(ids[key]))
	for i in range(0,mapping.size()-2,3):
		for j in range(3):
			var a:int=mapping[i+j];var b:int=mapping[i+(j+1)%3]
			if a!=b:neighbors[a][b]=true;neighbors[b][a]=true
	var smooth:Array[Vector3]=unique.duplicate()
	for i in range(unique.size()):
		var p:Vector3=unique[i]
		var depth:float=_skin_depth(state,p)
		# Preserve the entrance seam and never modify the authored skin.
		if depth<voxel*0.75 or neighbors[i].is_empty():continue
		var average:=Vector3.ZERO
		for k in neighbors[i]:average+=unique[k]
		average/=float(neighbors[i].size())
		smooth[i]=p+(average-p).limit_length(voxel*0.3)*0.7
	for i in range(vertices.size()):
		vertices[i]=smooth[mapping[i]]
		var d:float=maxf(0.0,_skin_depth(state,vertices[i]))
		var deep:float=smoothstep(0.0,voxel*2.8,d)
		var rim:Color=skin_color.lerp(Color(0.56,0.085,0.095),0.85)
		colors[i]=rim.lerp(Color(0.28,0.018,0.025),deep)
	for i in range(0,vertices.size()-2,3):
		var normal:Vector3=(vertices[i+2]-vertices[i]).cross(vertices[i+1]-vertices[i]).normalized()
		if normal.length_squared()>0.01:
			normals[i]=normal;normals[i+1]=normal;normals[i+2]=normal
	data[Mesh.ARRAY_VERTEX]=vertices;data[Mesh.ARRAY_NORMAL]=normals;data[Mesh.ARRAY_COLOR]=colors
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result

# Reject triangles far from any removed cell before subdividing. This also
# handles coarse box meshes without replacing the complete box surface.
static func _near_damage(state:Dictionary,voxel:float,a:Vector3,b:Vector3,c:Vector3)->bool:
	var lo:Vector3=state.lo;var n:Vector3i=state.n;var dug:PackedByteArray=state.dug
	var low:=Vector3i(((a.min(b).min(c)-lo)/voxel-Vector3.ONE*1.6).floor())
	var high:=Vector3i(((a.max(b).max(c)-lo)/voxel+Vector3.ONE*1.6).floor())
	if state.has("damage_min"):
		low=low.max(Vector3i(state.damage_min));high=high.min(Vector3i(state.damage_max))
		if low.x>high.x or low.y>high.y or low.z>high.z:return false
	for z in range(maxi(0,low.z),mini(n.z-1,high.z)+1):
		for y in range(maxi(0,low.y),mini(n.y-1,high.y)+1):
			for x in range(maxi(0,low.x),mini(n.x-1,high.x)+1):
				if dug[x+n.x*(y+n.y*z)]!=0:return true
	return false
static func _removed(state:Dictionary,voxel:float,p:Vector3,normal:Vector3)->bool:
	for inset in [0.0,0.45,0.95]:
		var k:int=_cell(Vector3i(((p-normal*voxel*inset-Vector3(state.lo))/voxel).floor()),state.n)
		if k>=0 and state.dug[k]!=0:return true
	return false
# Vertex records store position, original/interpolated normal, and UV.
static func _mid(a:Array,b:Array)->Array:
	return [(Vector3(a[0])+Vector3(b[0]))*0.5,(Vector3(a[1])+Vector3(b[1])).normalized(),(Vector2(a[2])+Vector2(b[2]))*0.5]
static func _skin_triangle(surf:SurfaceTool,state:Dictionary,voxel:float,a:Array,b:Array,c:Array,depth:int)->void:
	var p:Vector3=a[0];var q:Vector3=b[0];var r:Vector3=c[0]
	if _near_damage(state,voxel,p,q,r):
		var longest:float=maxf(p.distance_squared_to(q),maxf(q.distance_squared_to(r),r.distance_squared_to(p)))
		if depth<8 and longest>voxel*voxel*0.45:
			var ab:Array=_mid(a,b);var bc:Array=_mid(b,c);var ca:Array=_mid(c,a)
			_skin_triangle(surf,state,voxel,a,ab,ca,depth+1)
			_skin_triangle(surf,state,voxel,ab,b,bc,depth+1)
			_skin_triangle(surf,state,voxel,ca,bc,c,depth+1)
			_skin_triangle(surf,state,voxel,ab,bc,ca,depth+1)
			return
		var normal:Vector3=(Vector3(a[1])+Vector3(b[1])+Vector3(c[1])).normalized()
		if _removed(state,voxel,(p+q+r)/3.0,normal):return
	for vertex in [a,b,c]:
		surf.set_normal(vertex[1]);surf.set_uv(vertex[2]);surf.add_vertex(vertex[0])
static func cut_skin(state:Dictionary,voxel:float)->ArrayMesh:
	var original:Mesh=state.original
	var result:=ArrayMesh.new()
	for surface in range(original.get_surface_count()):
		var arrays:Array=original.surface_get_arrays(surface)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
		var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			for i in range(vertices.size()):indices.append(i)
		var surf:=SurfaceTool.new();surf.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0,indices.size()-2,3):
			var face:Array=[]
			var normal:Vector3=(vertices[indices[i+2]]-vertices[indices[i]]).cross(vertices[indices[i+1]]-vertices[indices[i]]).normalized()
			for k in [indices[i],indices[i+1],indices[i+2]]:
				face.append([vertices[k],normals[k] if normals.size()==vertices.size() else normal,uv[k] if uv.size()==vertices.size() else Vector2.ZERO])
			_skin_triangle(surf,state,voxel,face[0],face[1],face[2],0)
		var built:ArrayMesh=surf.commit()
		if built!=null and built.get_surface_count()>0:
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,built.surface_get_arrays(0))
			result.surface_set_material(result.get_surface_count()-1,original.surface_get_material(surface))
	return result
