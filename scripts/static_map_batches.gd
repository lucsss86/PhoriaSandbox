extends Node3D
## Spatial rendering batches for the opaque, immutable Playroom boxes.
## Source nodes and both physics collision representations remain intact.
const GRID=preload("res://assets/showcase/playroom_grid.gdshader")
const CELL_SIZE=32.0
var sources:Array[MeshInstance3D]=[]
var source_count:int=0
func clear()->void:
	for source in sources:
		if is_instance_valid(source):source.show()
	sources.clear();source_count=0
	for child in get_children():
		remove_child(child);child.free()
func rebuild(host)->void:
	clear()
	if host.stage!="Room" and host.stage not in host.PlayroomMaps.NAMES:return
	var groups:Dictionary={}
	for body in host.scene_nodes:
		if not is_instance_valid(body) or not body is StaticBody3D:continue
		for child in body.get_children():
			if not child is MeshInstance3D or not child.visible or not child.mesh is BoxMesh:continue
			var mat:Material=child.material_override
			if not mat is ShaderMaterial or mat.shader!=GRID:continue
			var cell:Vector3i=Vector3i((child.global_position/ CELL_SIZE).floor())
			var key:String=str(mat.get_instance_id())+":"+str(cell)+":"+str(child.cast_shadow)+":"+str(child.layers)
			if not groups.has(key):groups[key]=[]
			groups[key].append(child)
	var unit:=BoxMesh.new();unit.size=Vector3.ONE
	for items in groups.values():
		if items.size()<2:continue
		var first:MeshInstance3D=items[0]
		var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.mesh=unit;multi.instance_count=items.size()
		var batch:=MultiMeshInstance3D.new();batch.multimesh=multi;batch.material_override=first.material_override;batch.cast_shadow=first.cast_shadow;batch.layers=first.layers
		add_child(batch)
		for i in range(items.size()):
			var source:MeshInstance3D=items[i]
			var xf:Transform3D=global_transform.affine_inverse()*source.global_transform
			xf.basis=xf.basis.scaled_local(source.mesh.size)
			multi.set_instance_transform(i,xf)
			sources.append(source);source.hide();source_count+=1
