extends Node3D
## Freeze-style render mesh outline for the held target.
var target_key:=""
var highlights:Array[MeshInstance3D]=[]
var material:ShaderMaterial
var endpoint:=Vector3.ZERO
func clear()->void:
	for n in highlights:
		if is_instance_valid(n):
			n.hide();n.queue_free()
	highlights.clear();target_key=""
func _add(node:MeshInstance3D)->void:
	if node.mesh==null:return
	if material==null:
		var shader:=Shader.new()
		shader.code="shader_type spatial; render_mode unshaded,cull_front,blend_mix,depth_draw_never; uniform float opacity=1.0; void vertex(){VERTEX+=NORMAL*0.006;} void fragment(){ALBEDO=vec3(1.0,0.56,0.145);ALPHA=opacity;}"
		material=ShaderMaterial.new();material.shader=shader
	var shell:=MeshInstance3D.new()
	shell.mesh=node.mesh; shell.material_override=material
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.layers=node.layers
	shell.add_to_group("placement_preview")
	node.add_child(shell);highlights.append(shell)
func _collect(node:Node)->void:
	if node.is_in_group("placement_preview"):return
	if node is MeshInstance3D and node.visible and node.mesh!=null:_add(node)
	for child in node.get_children():_collect(child)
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
		if key!=target_key:
			clear();target_key=key
			_collect(body)
		endpoint=body.global_position if client else body.to_global(host.grab_prop_local)
		return endpoint
	if host.agents.has(id) and part>=0 and part<21:
		var a:Dictionary=host.agents[id];var r:Dictionary=a.rig[part];var node:Node3D=a.nodes[part]
		if key!=target_key:
			clear();target_key=key
			_collect(node)
		return node.global_position if client else node.to_global(host.grab_anchor_local)
	clear()
	if not client and host.animal_drag_id>=0:return host._sdk_animal_anchor()
	return host.cam.global_position-host.cam.global_basis.z*host.lan.held_depth if client else host.drag_goal

func _exit_tree()->void:
	clear()
