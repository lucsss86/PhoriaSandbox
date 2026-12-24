extends RefCounted
## Batched local-space surface flow. Meaningful motion interrupts the current
## trail; stationary body parts can start new runoff from the wound.
const STEP=1.0/15.0
const MAX_FLOWS=40
const MOVE_DISTANCE:=0.065
const TURN_ANGLE:=0.20
const MAX_SEGMENTS=384
var flows:Array[Dictionary]=[]
var marks:Array[Dictionary]=[]
var clock:float=0.0
var mark_index:Dictionary={}
var dirty_queue:Array[Dictionary]=[]
var uploaded_meshes:int=0
const FLUSH_BUDGET:=2
var material:StandardMaterial3D
func _init()->void:
	material=StandardMaterial3D.new();material.albedo_color=Color(0.43,0.025,0.035);material.roughness=0.40;material.cull_mode=BaseMaterial3D.CULL_DISABLED
func _project(part:Dictionary,p:Vector3)->Array:
	var r:float=float(part.radius);var h:float=float(part.half)
	if part.get("boxed")!=null:
		var a:Array=part.boxed;var ext:=Vector3(a[0],a[1],a[2]);var q:Vector3=p.clamp(-ext,ext)
		var outside:Vector3=p-q;var n:Vector3=outside.normalized()
		if outside.length_squared()<0.00000001:
			var margin:Vector3=ext-p.abs();var axis:int=margin.min_axis_index();n=Vector3.ZERO;n[axis]=1.0 if p[axis]>=0 else -1.0;q[axis]=ext[axis]*n[axis]
		return [q,n]
	var axis_point:=Vector3(0,clampf(p.y,-h,h),0);var normal:Vector3=(p-axis_point).normalized()
	if normal.length_squared()<0.1:normal=Vector3.FORWARD
	return [axis_point+normal*r,normal]

func _mark_for(node:Node3D)->Dictionary:
	var id:int=node.get_instance_id()
	if mark_index.has(id):return mark_index[id]
	var mesh:=MeshInstance3D.new();mesh.name="SurfaceFlow";mesh.material_override=material;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_child(mesh)
	var mark:Dictionary={"node":weakref(node),"mesh":weakref(mesh),"segments":[],"cells":{},"dirty":false,"id":id,"pose":node.global_transform,"vertices":PackedVector3Array(),"normals":PackedVector3Array()};marks.append(mark);mark_index[id]=mark;return mark
func _paint(node:Node3D,p:Vector3,n:Vector3,q:Vector3,m:Vector3)->void:
	if p.distance_squared_to(q)<0.000001:return
	var mark:Dictionary=_mark_for(node)
	var key:=Vector3i(((p+q)*0.5/0.009).floor())
	if mark.cells.has(key) or mark.segments.size()>=MAX_SEGMENTS:return
	mark.cells[key]=true
	var first:Vector3=p+n*0.002;var last:Vector3=q+m*0.002
	mark.segments.append([first,last,n,m])
	var tangent:Vector3=(last-first).normalized()
	var a:Vector3=tangent.cross(n).normalized()*0.0035
	var b:Vector3=tangent.cross(m).normalized()*0.003
	var vertices:PackedVector3Array=mark.vertices
	var normals:PackedVector3Array=mark.normals
	vertices.append_array(PackedVector3Array([first-a,first+a,last+b,first-a,last+b,last-b]))
	normals.append_array(PackedVector3Array([n,n,m,n,m,m]))
	mark.vertices=vertices;mark.normals=normals
	if not mark.dirty:
		mark.dirty=true;dirty_queue.append(mark)
func _flush(mark:Dictionary)->void:
	var mesh:Variant=mark.mesh.get_ref()
	if not is_instance_valid(mesh) or not mark.dirty:return
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=mark.vertices;arrays[Mesh.ARRAY_NORMAL]=mark.normals
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.mesh=result;mark.dirty=false
	uploaded_meshes+=1
func start(node:Node3D,part:Dictionary,world:Vector3,speed:float=0.28)->void:
	if part.is_empty() or not part.has("radius") or not is_instance_valid(node):return
	var surface:Array=_project(part,node.to_local(world));var p:Vector3=surface[0];var n:Vector3=surface[1]
	# Stagger parcel starts; meaningful movement still interrupts active routes.
	for f in flows:
		if f.source.get_ref()==node and Vector3(f.origin).distance_to(p)<0.025 and float(f.age)<0.28:return
	if flows.size()>=MAX_FLOWS:return
	flows.append({"node":weakref(node),"source":weakref(node),"part":part,"p":p,"normal":n,"origin":p,"age":0.0,"speed":clampf(speed,0.28,0.90),"pose":node.global_transform,"visited":[node.get_instance_id()],"hops":0})
# JSON rigs use null for the root parent; get(key, default) does not replace null.
static func _rig_index(value:Variant)->int:
	if value is int:return value
	if value is float and is_finite(value) and value==floor(value):return int(value)
	return -1
func _transfer(f:Dictionary,node:Node3D,p:Vector3)->bool:
	if not node.has_meta("flow_index") or not is_instance_valid(node.get_parent()) or int(f.hops)>=8:return false
	var idx:int=_rig_index(node.get_meta("flow_index"))
	if idx<0:return false
	var parent_idx:int=_rig_index(f.part.get("parent"))
	var origin:Vector3=node.to_global(p)
	var best:float=INF;var chosen:Node3D=null;var landing:Array=[]
	for other in node.get_parent().get_children():
		if not other is MeshInstance3D or other==node or not other.has_meta("flow_index") or f.visited.has(other.get_instance_id()):continue
		var info:Dictionary=other.get_meta("flow_part",{})
		if info.is_empty():continue
		var j:int=_rig_index(other.get_meta("flow_index"))
		if j<0:continue
		var other_parent:int=_rig_index(info.get("parent"))
		if j!=parent_idx and other_parent!=idx:continue
		if (j==parent_idx and bool(node.get_meta("flow_cut",false))) or (other_parent==idx and bool(other.get_meta("flow_cut",false))):continue
		for step in [0.012,0.030,0.055,0.085]:
			var probe:Vector3=origin+Vector3.DOWN*step
			var projected:Array=_project(info,other.to_local(probe))
			var world:Vector3=other.to_global(projected[0])
			var distance:float=world.distance_to(probe)
			if distance>0.080 or world.y>origin.y+0.003 or world.distance_to(origin)>0.115:continue
			var score:float=distance+step*0.3
			if score<best:best=score;chosen=other;landing=projected
	if not is_instance_valid(chosen):return false
	f.node=weakref(chosen);f.part=chosen.get_meta("flow_part");f.p=landing[0];f.normal=landing[1];f.hops=int(f.hops)+1;f.visited.append(chosen.get_instance_id());f.pose=chosen.global_transform
	return true
static func _moved(node:Node3D,pose:Transform3D)->bool:
	if node.global_position.distance_squared_to(pose.origin)>MOVE_DISTANCE*MOVE_DISTANCE:return true
	var a:Quaternion=node.global_basis.orthonormalized().get_rotation_quaternion()
	var b:Quaternion=pose.basis.orthonormalized().get_rotation_quaternion()
	return a.angle_to(b)>TURN_ANGLE
func _erase_mark(index:int)->void:
	var mark:Dictionary=marks[index]
	var mesh:Variant=mark.mesh.get_ref()
	if is_instance_valid(mesh):mesh.queue_free()
	mark_index.erase(mark.id);mark.dirty=false;marks.remove_at(index)
func tick(dt:float,emit:Callable,enabled:bool)->void:
	if not enabled:return
	clock+=dt
	if clock<STEP:return
	var elapsed:float=minf(clock,0.15);clock=0.0
	for i in range(marks.size()-1,-1,-1):
		var m:Dictionary=marks[i];var part_node:Variant=m.node.get_ref()
		if not is_instance_valid(part_node) or not is_instance_valid(m.mesh.get_ref()):
			_erase_mark(i);continue
		if _moved(part_node,m.pose):_erase_mark(i)
	for i in range(flows.size()-1,-1,-1):
		var f:Dictionary=flows[i];var node:Variant=f.node.get_ref()
		f.age=float(f.age)+elapsed
		if not is_instance_valid(node) or not is_instance_valid(f.source.get_ref()):flows.remove_at(i);continue
		if _moved(node,f.get("pose",node.global_transform)):
			flows.remove_at(i);continue
		var down:Vector3=node.global_basis.inverse()*Vector3.DOWN;var n:Vector3=f.normal;var p:Vector3=f.p
		var speed:float=float(f.speed)
		var tangent:Vector3=down.slide(n)
		if (down.dot(n)>0.32 or tangent.length()<0.4) and _transfer(f,node,p):continue
		if (tangent.length()<0.20 and down.dot(n)>0.65) or float(f.age)>5.0:
			emit.call(node.to_global(p+n*0.005),Vector3.DOWN,1,lerpf(0.36,1.05,clampf((speed-0.28)/0.54,0.0,1.0)),0.10);flows.remove_at(i);continue
		var next:Array=_project(f.part,p+tangent*elapsed*speed)
		var q:Vector3=next[0];var normal:Vector3=next[1]
		if q.distance_to(p)<0.001:
			if float(f.age)>0.42:
				if _transfer(f,node,p):continue
				emit.call(node.to_global(p+n*0.005),Vector3.DOWN,1,0.45,0.09);flows.remove_at(i)
			continue
		_paint(node,p,n,q,normal);f.p=q;f.normal=normal
		if down.dot(normal)>0.38 and _transfer(f,node,q):continue
		if down.dot(normal)>0.62 and float(f.age)>0.28:
			emit.call(node.to_global(q+normal*0.005),Vector3.DOWN,1,lerpf(0.36,1.05,clampf((speed-0.28)/0.54,0.0,1.0)),0.10);flows.remove_at(i)
	uploaded_meshes=0
	var processed:int=0
	while not dirty_queue.is_empty() and processed<FLUSH_BUDGET:
		var mark:Dictionary=dirty_queue.pop_front()
		if not mark.dirty:continue
		_flush(mark);processed+=1
func clear_part(node:Node3D)->void:
	for i in range(flows.size()-1,-1,-1):
		if flows[i].node.get_ref()==node or flows[i].source.get_ref()==node:flows.remove_at(i)
	for i in range(marks.size()-1,-1,-1):
		if marks[i].node.get_ref()==node:
			var mesh:Variant=marks[i].mesh.get_ref()
			if is_instance_valid(mesh):mesh.queue_free()
			mark_index.erase(marks[i].id);marks[i].dirty=false;marks.remove_at(i)
func clear()->void:
	for m in marks:
		var mesh:Variant=m.mesh.get_ref()
		if is_instance_valid(mesh):mesh.queue_free()
	marks.clear();flows.clear();mark_index.clear();dirty_queue.clear()
