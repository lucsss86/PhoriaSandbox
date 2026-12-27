extends RefCounted
## Non-physical editor overlays sharing the exact actor geometry.
const ZUP:=Quaternion(Vector3.RIGHT,-PI/2.0)
var host
var root:Node3D
var previous:Array[MeshInstance3D]=[]
var following:Array[MeshInstance3D]=[]
var outline:MeshInstance3D
var links:MeshInstance3D
var points:Array[MeshInstance3D]=[]
var actor_id:=-1
var last_signature:Array=[]
var blue:=_material(Color(0.12,0.45,1.0,0.27))
var red:=_material(Color(1.0,0.15,0.18,0.27))
var gold:=_material(Color(1.0,0.74,0.10,1.0),false)
var phys_mat:=_material(Color("#d51c45"),false)
var joint_mat:=_material(Color(0.07,0.85,0.55,1.0),false)
func _init(studio)->void:
	host=studio
	joint_mat.no_depth_test=true;joint_mat.render_priority=5
	phys_mat.no_depth_test=true;phys_mat.render_priority=5
	gold.no_depth_test=true;gold.render_priority=5
func _material(c:Color,ghost:bool=true)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=c
	if ghost:m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED;m.cull_mode=BaseMaterial3D.CULL_BACK
	return m
func _visual(mesh:Mesh,mat:Material)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(n);return n
func _ensure(id:int)->void:
	if is_instance_valid(root) and actor_id==id:return
	clear();actor_id=id;root=Node3D.new();root.name="AnimatorVisualOverlays";host.add_child(root)
	for source in host.agents[id]["nodes"]:
		previous.append(_visual(source.mesh,blue));following.append(_visual(source.mesh,red))
	var shell:=gold.duplicate() as StandardMaterial3D;shell.cull_mode=BaseMaterial3D.CULL_FRONT
	outline=_visual(null,shell);links=_visual(ImmediateMesh.new(),joint_mat)
	var sphere:=SphereMesh.new();sphere.radius=0.035;sphere.height=0.07;sphere.radial_segments=8;sphere.rings=4
	for i in range(22):points.append(_visual(sphere,joint_mat))
func hide()->void:
	if is_instance_valid(root):root.hide()
func clear()->void:
	if is_instance_valid(root):root.hide();root.queue_free()
	root=null;actor_id=-1;previous.clear();following.clear();points.clear();last_signature.clear()
func _ghost(nodes:Array[MeshInstance3D],f:PackedFloat32Array,current:Array)->void:
	for i in range(nodes.size()):
		var n:=nodes[i];n.visible=f.size()==nodes.size()*7
		if not n.visible:continue
		var j:=i*7
		var pose:=Transform3D(Basis(ZUP*Quaternion(f[j+3],f[j+4],f[j+5],f[j+6]).normalized()),Vector3(f[j],f[j+2],-f[j+1]))
		var live_pose:Transform3D=current[i].global_transform
		# Coincident ghosts add no timing information and can tint the live body.
		n.visible=current[i].visible and (pose.origin.distance_to(live_pose.origin)>0.004 or pose.basis.get_rotation_quaternion().angle_to(live_pose.basis.get_rotation_quaternion())>0.025)
		if n.visible:n.global_transform=pose
func update(id:int,part:int,prev:PackedFloat32Array,next:PackedFloat32Array,mask:PackedFloat32Array=PackedFloat32Array())->void:
	_ensure(id);root.show()
	var actor:Dictionary=host.agents[id];var nodes:Array=actor["nodes"];var rig:Array=actor["rig"]
	var sig:Array=[part,prev,next,mask,actor.get("rendered_frames",PackedFloat32Array())]
	if sig==last_signature:return
	last_signature=sig
	_ghost(previous,prev,nodes);_ghost(following,next,nodes)
	part=clampi(part,0,nodes.size()-1)
	var source:MeshInstance3D=nodes[part];outline.mesh=source.mesh;outline.global_transform=source.global_transform.scaled_local(Vector3.ONE*1.065);outline.visible=source.visible
	var mesh:=links.mesh as ImmediateMesh;mesh.clear_surfaces()
	for p in points:p.hide()
	if mask.size()==21:
		outline.hide()
		for i in range(21):
			var anchor:Array=rig[i].get("anchor",[0,0,0])
			points[i].global_position=nodes[i].to_global(Vector3(anchor[0],anchor[1],anchor[2])) if i>0 else nodes[i].global_position
			points[i].material_override=gold if mask[i]>.5 else phys_mat
			points[i].visible=not host.runtime.is_severed(id,i)
		return
	var chain:Array[Vector3]=[];var k:int=part
	while k>0 and chain.size()<21:
		var a:Array=rig[k].get("anchor",[0,0,0]);var tr:Transform3D=nodes[k].global_transform
		chain.append(tr*Vector3(a[0],a[1],a[2]));k=int(rig[k].get("parent",-1))
	if k==0:chain.append(nodes[0].global_position)
	for i in range(chain.size()):points[i].global_position=chain[i];points[i].material_override=joint_mat;points[i].show()
	if chain.size()>0:
		mesh.surface_begin(Mesh.PRIMITIVE_LINES,joint_mat)
		mesh.surface_add_vertex(root.to_local(source.global_position));mesh.surface_add_vertex(root.to_local(chain[0]))
		for i in range(1,chain.size()):mesh.surface_add_vertex(root.to_local(chain[i-1]));mesh.surface_add_vertex(root.to_local(chain[i]))
		mesh.surface_end()
