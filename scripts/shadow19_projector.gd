extends Node3D
## Geometry-only overhead silhouette compositor. It has its own World3D and never
## changes scene lights, actor materials, or physics. One 256px mask, two 6-tap passes.
const RESOLUTION := 256
const WIDTH := 9.0
const SHRINK := 0.90
const BLUR_SHADER = preload("res://assets/showcase/shadow19_blur.gdshader")
const RECEIVER_SHADER = preload("res://assets/showcase/shadow19_projection.gdshader")
var host
var enabled := false
var scan_clock := 0.0
var mask_view: SubViewport
var blur_x: SubViewport
var blur_y: SubViewport
var mask_camera: Camera3D
var receiver: MeshInstance3D
var receiver_material: ShaderMaterial
var mask_material: StandardMaterial3D
var entries: Dictionary = {}
var candidates: Array[MeshInstance3D] = []
var center := Vector2.ZERO

func _viewport() -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(RESOLUTION, RESOLUTION)
	v.transparent_bg = false
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	v.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	return v

func _blur_pass(v: SubViewport, source: SubViewport, direction: Vector2) -> void:
	var rect := ColorRect.new()
	rect.size = Vector2(RESOLUTION, RESOLUTION)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = BLUR_SHADER
	material.set_shader_parameter("axis", direction)
	material.set_shader_parameter("mask_texture", source.get_texture())
	rect.material = material
	v.add_child(rect)

func setup(studio) -> void:
	host = studio
	# Nested viewports render the source before each dependent blur pass.
	blur_y = _viewport(); blur_y.disable_3d = true; add_child(blur_y)
	blur_x = _viewport(); blur_x.disable_3d = true; blur_y.add_child(blur_x)
	mask_view = _viewport(); mask_view.own_world_3d = true; blur_x.add_child(mask_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_energy = 0.0
	mask_view.add_child(env)
	mask_camera = Camera3D.new()
	mask_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	mask_camera.size = WIDTH
	mask_camera.near = 0.02
	mask_camera.far = 10.05
	mask_view.add_child(mask_camera)
	mask_camera.current = true
	mask_material = StandardMaterial3D.new()
	mask_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mask_material.albedo_color = Color.WHITE
	mask_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blur_pass(blur_x, mask_view, Vector2.RIGHT)
	_blur_pass(blur_y, blur_x, Vector2.DOWN)
	receiver = MeshInstance3D.new(); receiver.name = "Shadow19GroundProjection"
	var plane := PlaneMesh.new(); plane.size = Vector2(WIDTH, WIDTH); receiver.mesh = plane
	receiver_material = ShaderMaterial.new(); receiver_material.shader = RECEIVER_SHADER
	receiver_material.render_priority = 80
	receiver_material.set_shader_parameter("shadow_mask", blur_y.get_texture())
	receiver.material_override = receiver_material
	receiver.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	receiver.add_to_group("shadow19_internal")
	add_child(receiver)
	receiver.hide(); set_process(false)

func set_enabled(on: bool) -> void:
	if enabled == on: return
	enabled = on
	scan_clock = 0.0
	set_process(on)
	if not on:
		_set_active(false)
		_clear_entries()
		candidates.clear()

func _set_active(on: bool) -> void:
	receiver.visible = on
	for v in [mask_view, blur_x, blur_y]:
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

func _clear_entries() -> void:
	for entry in entries.values():
		if is_instance_valid(entry.root): entry.root.queue_free()
	entries.clear()

func _collect(root: Node, found: Dictionary) -> void:
	if not is_instance_valid(root): return
	if root.is_in_group("showcase_contact_ao") or root.is_in_group("placement_preview") or root.is_in_group("shadow19_internal"): return
	if root is MeshInstance3D and root.mesh != null and root.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		found[root.get_instance_id()] = root
	for child in root.get_children(): _collect(child, found)

func _scan() -> void:
	var found := {}
	for actor in host.agents.values(): _collect(actor.get("root"), found)
	for prop in host.props: _collect(prop, found)
	# Static map geometry uses original meshes, including those hidden by batching.
	for item in host.static_boxes: _collect(item.get("node"), found)
	candidates.clear()
	for source in found.values(): candidates.append(source)
	for id in entries.keys():
		if not found.has(id):
			entries[id].root.queue_free(); entries.erase(id)

func _visible_source(source: MeshInstance3D) -> bool:
	if source.is_visible_in_tree(): return true
	var batches = host.static_map_batches
	return is_instance_valid(batches) and bool(batches.source_visibility.get(source.get_instance_id(), false))

func _source_skeleton(source: MeshInstance3D) -> Skeleton3D:
	if source.skin == null or source.skeleton.is_empty(): return null
	return source.get_node_or_null(source.skeleton) as Skeleton3D

func _create_entry(source: MeshInstance3D) -> Dictionary:
	var root := Node3D.new(); root.add_to_group("shadow19_internal"); mask_view.add_child(root)
	var proxy := MeshInstance3D.new(); proxy.mesh = source.mesh; proxy.material_override = mask_material
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proxy.add_to_group("shadow19_internal"); root.add_child(proxy)
	var original := _source_skeleton(source)
	var skeleton: Skeleton3D
	if original != null:
		skeleton = Skeleton3D.new(); root.add_child(skeleton)
		for i in original.get_bone_count():
			skeleton.add_bone(original.get_bone_name(i))
			if original.get_bone_parent(i) >= 0: skeleton.set_bone_parent(i, original.get_bone_parent(i))
			skeleton.set_bone_rest(i, original.get_bone_rest(i))
		proxy.skin = source.skin
		proxy.skeleton = proxy.get_path_to(skeleton)
	return {"root":root, "proxy":proxy, "skeleton":skeleton, "original":original}

func _update_entry(source: MeshInstance3D, entry: Dictionary) -> void:
	var world_center: Vector3 = source.global_transform * source.mesh.get_aabb().get_center()
	var shrink_basis := Basis.from_scale(Vector3(SHRINK, 1.0, SHRINK))
	entry.root.transform = Transform3D(shrink_basis, world_center - shrink_basis * world_center)
	entry.proxy.transform = source.global_transform
	if entry.proxy.mesh != source.mesh: entry.proxy.mesh = source.mesh
	if is_instance_valid(entry.skeleton) and is_instance_valid(entry.original):
		var sk: Skeleton3D = entry.skeleton
		var original: Skeleton3D = entry.original
		sk.transform = original.global_transform
		for i in original.get_bone_count():
			sk.set_bone_pose_position(i, original.get_bone_pose_position(i))
			sk.set_bone_pose_rotation(i, original.get_bone_pose_rotation(i))
			sk.set_bone_pose_scale(i, original.get_bone_pose_scale(i))

func _process(delta: float) -> void:
	if not is_instance_valid(host) or not is_instance_valid(host.floor_visual): return
	var floor_mesh: MeshInstance3D = host.floor_visual
	if not floor_mesh.is_visible_in_tree() or host.frontend_active or is_instance_valid(host.creator_studio):
		_set_active(false); return
	# Project onto the map's flat base, not on floating geometry or outside its extent.
	var bounds: AABB = floor_mesh.global_transform * floor_mesh.mesh.get_aabb()
	var floor_y := bounds.end.y
	if floor_mesh.global_basis.y.normalized().dot(Vector3.UP) < 0.99:
		_set_active(false); return
	var focus: Vector3 = host.target
	var pixel := WIDTH / float(RESOLUTION)
	center = Vector2(focus.x, focus.z).snapped(Vector2(pixel, pixel))
	mask_camera.position = Vector3(center.x, floor_y + 10.0, center.y)
	mask_camera.rotation_degrees = Vector3(-90, 0, 0)
	receiver.global_position = Vector3(center.x, floor_y + 0.012, center.y)
	receiver_material.set_shader_parameter("projection_center", center)
	receiver_material.set_shader_parameter("floor_min", Vector2(bounds.position.x, bounds.position.z))
	receiver_material.set_shader_parameter("floor_max", Vector2(bounds.end.x, bounds.end.z))
	scan_clock -= delta
	if scan_clock <= 0.0:
		_scan(); scan_clock = 0.12
	var active_ids := {}
	for source in candidates:
		if not is_instance_valid(source) or source.mesh == null or not _visible_source(source): continue
		var aabb: AABB = source.global_transform * source.mesh.get_aabb()
		if aabb.end.x < center.x - WIDTH * 0.5 or aabb.position.x > center.x + WIDTH * 0.5 or aabb.end.z < center.y - WIDTH * 0.5 or aabb.position.z > center.y + WIDTH * 0.5: continue
		if aabb.end.y <= floor_y or aabb.position.y >= floor_y + 10.0: continue
		var id := source.get_instance_id()
		active_ids[id] = true
		if not entries.has(id): entries[id] = _create_entry(source)
		var entry: Dictionary = entries[id]
		entry.root.visible = true
		_update_entry(source, entry)
	for id in entries.keys():
		if not active_ids.has(id):
			entries[id].root.queue_free(); entries.erase(id)
	_set_active(not active_ids.is_empty())
