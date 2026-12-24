extends RefCounted
## Geometry operations share the original surface's UVs, indices and materials.
static func normals(a:Array)->void:
	var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
	var n:=PackedVector3Array();n.resize(p.size())
	var count:int=idx.size() if not idx.is_empty() else p.size()
	for i in range(0,count-2,3):
		var x:int=idx[i] if not idx.is_empty() else i
		var y:int=idx[i+1] if not idx.is_empty() else i+1
		var z:int=idx[i+2] if not idx.is_empty() else i+2
		var v:Vector3=(p[z]-p[x]).cross(p[y]-p[x])
		n[x]+=v;n[y]+=v;n[z]+=v
	for i in range(n.size()):n[i]=n[i].normalized()
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_TANGENT]=null
static func export_mesh(mesh:Mesh,path:String)->Error:
	var node:=MeshInstance3D.new();node.name="Model";node.mesh=mesh
	var doc:=GLTFDocument.new();var state:=GLTFState.new()
	var err:Error=doc.append_from_scene(node,state)
	if err==OK:err=doc.write_to_filesystem(state,path)
	node.free()
	return err
