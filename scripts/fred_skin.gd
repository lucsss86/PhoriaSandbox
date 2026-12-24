extends RefCounted
## Visual-only reskin. All native actor bodies, joints, mass and collision stay intact.
const NEUTRAL:=Color("5C78C4")
var host
var enabled:=false
var meshes:Dictionary={}
var eye_meshes:Array=[]
var scaled:Dictionary={}
var toggles:Array[CheckBox]=[]
func _init(studio)->void:host=studio
func add_checkbox(parent:Control)->void:
	var c:=CheckBox.new();c.text="Fred";c.button_pressed=enabled;c.custom_minimum_size.y=32;c.tooltip_text="Use Fred for newly spawned Homers";c.focus_mode=Control.FOCUS_NONE
	parent.add_child(c);toggles.append(c);c.toggled.connect(set_enabled)
func set_enabled(on:bool)->void:
	enabled=on
	for c in toggles.duplicate():
		if is_instance_valid(c):c.set_pressed_no_signal(on)
		else:toggles.erase(c)
func _collect(node:Node)->void:
	if node is MeshInstance3D:
		if str(node.name).begins_with("Body_"):meshes[int(str(node.name).trim_prefix("Body_"))]=node.mesh
		elif str(node.name).begins_with("Eye_"):eye_meshes.append({"mesh":node.mesh,"transform":node.transform})
	for c in node.get_children():_collect(c)
func ready_meshes()->bool:
	if meshes.size()==21 and eye_meshes.size()==2:return true
	var scene:=load("res://assets/skins/fred.glb") as PackedScene
	if scene==null:return false
	var root:=scene.instantiate();meshes.clear();eye_meshes.clear();_collect(root);root.free()
	return meshes.size()==21 and eye_meshes.size()==2
func _size(d:Dictionary)->Vector3:
	if d.get("boxed")!=null:
		var b:Array=d.boxed;return Vector3(b[0],b[1],b[2])*2.0
	return Vector3(float(d.radius),float(d.radius)+float(d.half),float(d.radius))*2.0
func mesh_for(part:int,d:Dictionary)->Mesh:
	if not ready_meshes() or not meshes.has(part):return null
	var m:Mesh=meshes[part];var target:=_size(d);var original:=m.get_aabb().size
	# Keep the supplied head/body silhouette and adapt only dimensions for nonstandard actors.
	var factor:=target/original
	if (factor-Vector3.ONE).length()<.012:return m
	var key:=str(part)+":"+str(target.snapped(Vector3.ONE*.0001))
	if scaled.has(key):return scaled[key]
	var out:=ArrayMesh.new()
	for s in range(m.get_surface_count()):
		var a:Array=m.surface_get_arrays(s);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for i in range(v.size()):v[i]*=factor
		a[Mesh.ARRAY_VERTEX]=v
		if a[Mesh.ARRAY_NORMAL]!=null:
			var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			for i in range(normals.size()):normals[i]=(normals[i]/factor).normalized()
			a[Mesh.ARRAY_NORMAL]=normals
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	if scaled.size()>128:scaled.clear()
	scaled[key]=out;return out
func apply(id:int)->void:
	if not enabled or not ready_meshes() or not host.agents.has(id):return
	var a:Dictionary=host.agents[id];var nodes:Array=a.nodes;var rig:Array=a.rig
	if nodes.size()!=21:return
	a["fred_skin"]=true
	a.root.name="Fred_%d"%id
	for i in range(21):
		var m:Mesh=mesh_for(i,rig[i]);if m!=null:nodes[i].mesh=m
	apply_eyes(id)
func apply_eyes(id:int)->void:
	if not ready_meshes() or not host.agents.has(id):return
	var a:Dictionary=host.agents[id];var nodes:Array=a.nodes;var rig:Array=a.rig
	for n in a.get("face",[]):
		if is_instance_valid(n):n.hide();n.queue_free()
	a["face"]=attach_eyes(nodes[12],rig[12])

# Shared by playable actors and the isolated physical main-menu preview.
func attach_eyes(head:MeshInstance3D,d:Dictionary)->Array[MeshInstance3D]:
	var eyes:Array[MeshInstance3D]=[]
	if not ready_meshes():return eyes
	var r:Array=d.frame.rot
	var q:=Quaternion(r[0],r[1],r[2],r[3]).normalized()
	var up:=Vector3.UP if (q*Vector3.UP).z>=0.0 else Vector3.DOWN
	var ahead:=q.inverse()*Vector3(0,-1,0);ahead=(ahead-up*ahead.dot(up)).normalized()
	var align:=Basis(ahead.cross(up).normalized(),up,-ahead)
	var scale_factor:float=float(d.radius)/0.10039500147104263
	for e in eye_meshes:
		var eye:=MeshInstance3D.new();eye.mesh=e.mesh;eye.material_override=head.material_override
		head.add_child(eye)
		var t:Transform3D=e.transform
		eye.transform=Transform3D(align*t.basis.scaled_local(Vector3.ONE*scale_factor),align*(t.origin*scale_factor))
		eyes.append(eye)
	return eyes
func refresh_eyes(id:int)->void:
	if not host.agents.has(id):return
	var a:Dictionary=host.agents[id];var head:MeshInstance3D=a.nodes[12]
	for eye in a.get("face",[]):
		if is_instance_valid(eye):
			eye.material_override=head.material_override
			eye.visible=head.visible and host._debug_shell_alpha(id)>.02 and (host.face==null or host.face.eyes)
