extends Node3D
## Opaque spatial batches retain exact meshes/materials and shadow passes. Godot culls
## each chunk with the live camera projection, including aspect/FOV and flying cameras.
const GRID=preload("res://assets/showcase/playroom_grid.gdshader")
const CELL_SIZE=32.0
const OPTIMIZED_CELL_SIZE=16.0
var sources:Array[MeshInstance3D]=[]
var source_visibility:Dictionary={}
var source_count:int=0
var optimized:=false
var host
var poll:float=0.0
var signature:int=0
var prior_occlusion:bool=false
var captured_viewport:=false
var material_keys:Dictionary={}
var stats:Dictionary={"source_meshes":0,"render_batches":0,"cell_size":32.0}
func clear()->void:
	for source in sources:
		if is_instance_valid(source):source.visible=bool(source_visibility.get(source.get_instance_id(),true))
	sources.clear();source_visibility.clear();source_count=0;material_keys.clear()
	for child in get_children():remove_child(child);child.free()
func _material_key(mat:Material)->String:
	if mat==null:return "none"
	var id:int=mat.get_instance_id()
	if material_keys.has(id):return material_keys[id]
	# Only merge genuinely equivalent standard materials; compare every stored property.
	var value:String=str(id)
	if mat is StandardMaterial3D:
		var rows:PackedStringArray=[]
		for prop in mat.get_property_list():
			if (int(prop.usage)&PROPERTY_USAGE_STORAGE)==0 or str(prop.name).begins_with("resource_"):continue
			rows.append(str(prop.name)+"="+var_to_str(mat.get(prop.name)))
		value="standard:"+";".join(rows).sha256_text()
	material_keys[id]=value;return value
func _state_hash()->int:
	var values:Dictionary=host.presentation_settings.values
	return hash([host.stage,host.scene_nodes.size(),host.session_mode,values.get("optimized_rendering",false),values.get("graphics_style",0),values.get("floor"),values.get("grid"),host.map_maker.enabled if host.map_maker!=null else false])
func _apply_view_flags()->void:
	if host==null or not is_instance_valid(host.render_view):return
	if not captured_viewport:prior_occlusion=host.render_view.use_occlusion_culling;captured_viewport=true
	host.render_view.use_occlusion_culling=prior_occlusion or (optimized and host.session_mode!=3 and not (host.map_maker!=null and host.map_maker.enabled))
func _process(dt:float)->void:
	if host==null:return
	poll-=dt
	if poll>0:return
	poll=.25;_apply_view_flags()
	if _state_hash()!=signature:rebuild(host)
func rebuild(studio)->void:
	host=studio;clear();optimized=bool(host.presentation_settings.values.get("optimized_rendering",false));signature=_state_hash()
	stats={"source_meshes":0,"render_batches":0,"occluders":0,"cell_size":OPTIMIZED_CELL_SIZE if optimized else CELL_SIZE}
	_apply_view_flags()
	# Editing must always address real source nodes, never a stale render proxy.
	if host.session_mode==3 or (host.map_maker!=null and host.map_maker.enabled):return
	if not optimized and host.stage!="Room" and host.stage not in host.PlayroomMaps.NAMES:return
	var groups:Dictionary={};var cell_size:float=OPTIMIZED_CELL_SIZE if optimized else CELL_SIZE
	for body in host.scene_nodes:
		if not is_instance_valid(body) or not body is StaticBody3D or body.get_script()!=null:continue
		for child in body.get_children():
			if not child is MeshInstance3D or not child.visible or not child.mesh is BoxMesh or child.material_overlay!=null:continue
			if child.mesh.flip_faces or child.mesh.subdivide_width!=0 or child.mesh.subdivide_height!=0 or child.mesh.subdivide_depth!=0:continue
			var mat:Material=child.material_override if child.material_override!=null else child.mesh.material
			if mat is StandardMaterial3D and (mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED):continue
			if mat is ShaderMaterial and mat.shader!=GRID:continue
			if not optimized and not (mat is ShaderMaterial and mat.shader==GRID):continue
			if optimized:
				var size:Vector3=child.mesh.size
				if size.min_axis_index()>=0 and minf(size.x,minf(size.y,size.z))>.35 and size.x*size.y+size.x*size.z+size.y*size.z>5:
					var occluder:=BoxOccluder3D.new();occluder.size=size*.998;var instance:=OccluderInstance3D.new();instance.occluder=occluder;add_child(instance);instance.global_transform=child.global_transform;stats.occluders+=1
			var cell:Vector3i=Vector3i((child.global_position/cell_size).floor())
			var key:String=_material_key(mat)+":"+str(cell)+":"+str(child.cast_shadow)+":"+str(child.layers)+":"+str(child.gi_mode)+":"+str(child.extra_cull_margin)
			if not groups.has(key):groups[key]=[]
			groups[key].append(child)
	if optimized:
		var sparse:Dictionary={}
		for key in groups.keys():
			if groups[key].size()!=1:continue
			var source:MeshInstance3D=groups[key][0];var mat:Material=source.material_override if source.material_override!=null else source.mesh.material
			var bucket:String=_material_key(mat)+":"+str(Vector3i((source.global_position/CELL_SIZE).floor()))+":"+str(source.cast_shadow)+":"+str(source.layers)+":"+str(source.gi_mode)+":"+str(source.extra_cull_margin)
			if not sparse.has(bucket):sparse[bucket]=[]
			sparse[bucket].append(source);groups.erase(key)
		for key in sparse:groups["sparse:"+key]=sparse[key]
	var unit:=BoxMesh.new();unit.size=Vector3.ONE
	for items in groups.values():
		if items.size()<2:continue
		var first:MeshInstance3D=items[0];var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.mesh=unit;multi.instance_count=items.size()
		var batch:=MultiMeshInstance3D.new();batch.multimesh=multi;batch.material_override=first.material_override if first.material_override!=null else first.mesh.material;batch.cast_shadow=first.cast_shadow;batch.layers=first.layers;batch.gi_mode=first.gi_mode;batch.extra_cull_margin=first.extra_cull_margin;add_child(batch);stats.render_batches+=1
		for i in range(items.size()):
			var source:MeshInstance3D=items[i];var xf:Transform3D=global_transform.affine_inverse()*source.global_transform;xf.basis=xf.basis.scaled_local(source.mesh.size);multi.set_instance_transform(i,xf);sources.append(source);source_visibility[source.get_instance_id()]=source.visible;source.hide();source_count+=1
	stats.source_meshes=source_count
