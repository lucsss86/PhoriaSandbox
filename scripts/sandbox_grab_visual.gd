extends Node3D
## Highlight the actual physics shape, never the render-mesh bounding box.
var target_key:=""
var highlights:Array[MeshInstance3D]=[]
var material:StandardMaterial3D
var endpoint:=Vector3.ZERO
func clear()->void:
	for n in highlights:n.queue_free()
	highlights.clear();target_key=""
func _add(shape:Shape3D)->void:
	if material==null:
		material=StandardMaterial3D.new();material.albedo_color=Color("#ff8e25");material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.no_depth_test=true;material.emission_enabled=true;material.emission=Color("#ff7719");material.emission_energy_multiplier=1.1
	var node:=MeshInstance3D.new();node.mesh=shape.get_debug_mesh();node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_to_group("placement_preview");add_child(node);highlights.append(node)
func update_bound(host,client:bool,holding:bool)->Vector3:
	if not holding:clear();return Vector3.ZERO
	var key:="" ;var body:RigidBody3D;var id:int=-1;var part:int=-1
	if client:
		key=host.lan.local_held
		if key.begins_with("actor:"):
			var fields:=key.split(":");id=host.lan.remote_actors.get(int(fields[1]),-1);part=int(fields[2])
		else:body=host.lan.remote_props.get(key)
	else:
		body=host.drag_prop;id=host.drag_id;part=host.drag_part
		key=str(body.get_instance_id()) if is_instance_valid(body) else str(id)+":"+str(part)
	if is_instance_valid(body):
		var shapes:Array[CollisionShape3D]=[]
		for c in body.get_children():
			if c is CollisionShape3D and c.shape!=null and not c.disabled:shapes.append(c)
		if key!=target_key:
			clear();target_key=key
			for c in shapes:_add(c.shape)
		for i in mini(shapes.size(),highlights.size()):highlights[i].global_transform=shapes[i].global_transform
		endpoint=body.global_position if client else body.to_global(host.grab_prop_local)
		return endpoint
	if host.agents.has(id) and part>=0 and part<21:
		var a:Dictionary=host.agents[id];var r:Dictionary=a.rig[part];var node:Node3D=a.nodes[part]
		if key!=target_key:
			clear();target_key=key
			if r.get("boxed")!=null:
				var shape:=BoxShape3D.new();shape.size=Vector3(r.boxed[0],r.boxed[1],r.boxed[2])*2;_add(shape)
			else:
				var shape:=CapsuleShape3D.new();shape.radius=r.radius;shape.height=(r.radius+r.half)*2;_add(shape)
		highlights[0].global_transform=node.global_transform
		return node.global_position if client else node.to_global(host.grab_anchor_local)
	clear()
	if not client and host.animal_drag_id>=0:return host._sdk_animal_anchor()
	return host.cam.global_position-host.cam.global_basis.z*host.lan.held_depth if client else host.drag_goal
