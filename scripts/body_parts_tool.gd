extends RefCounted
## Host-owned physical appendages driven by the native SDK, without changing its 21-part ABI.
const ZUP:=Quaternion(Vector3.RIGHT,-PI/2.0)
var host
const GROUPS={100:[14,15,16],101:[18,19,20],102:[1,2,3],103:[4,5,6],104:[11,12],105:[0,7,8,9,10,11,12],106:[0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20],107:[13,14,15,16],108:[17,18,19,20]}
const GROUP_NAMES={100:"Full left arm",101:"Full right arm",102:"Full left leg",103:"Full right leg",104:"Neck + head",105:"Full torso + head",106:"Full articulated body",107:"Left arm + shoulder",108:"Right arm + shoulder"}
var part_index:int=16
var attached:Dictionary={}
var picker:OptionButton
func _init(studio)->void:host=studio
func build(parent:Control)->void:
	host._heading(parent,"PHYSICAL BODY PARTS")
	picker=OptionButton.new();parent.add_child(picker)
	picker.item_selected.connect(func(i:int):part_index=picker.get_item_id(i))
	host._button(parent,"Attach body part to aim",func():host._set_tool("Attach Body Part");host.dock_visible=false;host._update_layout())
	host._button(parent,"Spawn loose body part",func():host._set_tool("Spawn Body Part");host.dock_visible=false;host._update_layout())
	host._info(parent,"Choose individual parts or complete articulated limbs and bodies. Aim at any original or added part to stack another. Native-root attachments use SDK muscles; additional joints use local muscular drives. Remove or undo to detach.")
func populate()->void:
	if not is_instance_valid(picker):return
	picker.clear()
	for id in GROUPS:picker.add_item(GROUP_NAMES[id],id)
	picker.add_separator("Individual native body parts")
	for i in range(host.rig.size()):picker.add_item(str(host.rig[i]["name"]),i)
	var idx:int=picker.get_item_index(part_index)
	if idx>=0:picker.select(idx)
func clear()->void:
	for key in attached.keys():_detach(key)
func _body(part:int,at:Transform3D,source:int=-1)->RigidBody3D:
	if not host._can_add_prop() or part<0 or part>=host.rig.size():return null
	var r:Dictionary=host.agents[source].rig[part] if host.agents.has(source) else host.rig[part]
	var b:=RigidBody3D.new();var radius:float=float(r.radius);var half:float=float(r.half)
	b.mass=clampf(float(r.get("mass",2.0)),.3,12.0);b.continuous_cd=true;b.linear_damp=0.7;b.angular_damp=2.0
	var c:=CollisionShape3D.new();var mi:=MeshInstance3D.new()
	var size:=Vector3(radius,half+radius,radius)*2.0
	if r.get("boxed")!=null:
		var h:Array=r.boxed;size=Vector3(h[0],h[1],h[2])*2.0
		var shape:=BoxShape3D.new();shape.size=size;c.shape=shape
		var mesh:=BoxMesh.new();mesh.size=size;mi.mesh=mesh
	else:
		var shape:=CapsuleShape3D.new();shape.radius=radius;shape.height=size.y;c.shape=shape
		var mesh:=CapsuleMesh.new();mesh.radius=radius;mesh.height=size.y;mesh.radial_segments=16;mesh.rings=8;mi.mesh=mesh
	mi.material_override=host.agents[source].nodes[part].material_override.duplicate() if host.agents.has(source) else host.material_body.duplicate()
	b.set_meta("kind","Body part: "+str(r.name));b.set_meta("half",size*.5);b.set_meta("euphoria_part",part)
	host.add_child(b);b.global_transform=at;b.add_child(c);b.add_child(mi)
	host.props.append(b);host.sandbox.undo_stack.append(["prop",b]);return b
func _parts()->Array:
	return GROUPS.get(part_index,[part_index])
func _rest(r:Array,i:int)->Transform3D:
	var frame:Dictionary=r[i].frame
	var p:Array=frame.pos;var q:Array=frame.rot
	return Transform3D(Basis(ZUP*Quaternion(q[0],q[1],q[2],q[3]).normalized()),Vector3(p[0],p[2],-p[1]))
func _anchor(r:Array,i:int)->Vector3:
	var a:Array=r[i].get("anchor",[0,0,0])
	return Vector3(a[0],a[1],a[2])
func _room(parts:Array)->bool:
	if parts.is_empty() or host.props.size()+parts.size()>host.MAX_PROPS or attached.size()+parts.size()>64 or not host._can_add_prop(parts.size()):
		host._set_status("Not enough room for this body-part preset");return false
	return true
func _connect(body:RigidBody3D,parent_body:PhysicsBody3D,point:Vector3,owner:int,part:int,proxy:AnimatableBody3D=null,local:Vector3=Vector3.ZERO)->void:
	var pin:=PinJoint3D.new();host.add_child(pin);pin.global_position=point
	pin.node_a=pin.get_path_to(parent_body);pin.node_b=pin.get_path_to(body);pin.exclude_nodes_from_collision=true
	var neutral:Quaternion=(parent_body.global_basis.get_rotation_quaternion().inverse()*body.global_basis.get_rotation_quaternion()).normalized()
	attached[body.get_instance_id()]={"body":body,"owner":owner,"parent":part,"local":local,"proxy":proxy,"joint":pin,"parent_body":parent_body,"neutral":neutral,"reaction":(neutral*Quaternion(Vector3.RIGHT,.45)).normalized()}
	if owner>=0:body.set_meta("appendage_owner",owner)
func _build_group(parts:Array,root_pose:Transform3D,owner:int=-1,source:int=-1)->RigidBody3D:
	var r:Array=host.agents[source].rig if host.agents.has(source) else host.rig
	var root_part:int=int(parts[0]);var root_rest:=_rest(r,root_part)
	var created:Dictionary={}
	for item in parts:
		var i:int=int(item)
		var body:=_body(i,root_pose*root_rest.affine_inverse()*_rest(r,i),source)
		if not is_instance_valid(body):
			for previous in created.values():_detach(previous.get_instance_id());host.props.erase(previous);previous.queue_free()
			return null
		created[i]=body
		if owner>=0:body.set_meta("appendage_owner",owner)
		if i==root_part:continue
		var par:int=int(r[i].parent)
		var parent_body:RigidBody3D=created.get(par,created[root_part])
		_connect(body,parent_body,body.to_global(_anchor(r,i)),owner,-1)
	var group:Array=created.values()
	for body in group:body.set_meta("body_part_group",group)
	return created.get(root_part)
func spawn_loose(at:Vector3)->RigidBody3D:
	var parts:=_parts()
	if not _room(parts):return null
	var r:Array=host.rig;var root:int=int(parts[0]);var tr:=_rest(r,root)
	var low:float=INF
	for item in parts:
		var i:int=int(item);var x:=_rest(r,i);var spec:Dictionary=r[i]
		var ext:float=float(spec.radius)+absf(x.basis.y.y)*float(spec.half)
		if spec.get("boxed")!=null:
			var box:Array=spec.boxed
			ext=absf(x.basis.x.y)*float(box[0])+absf(x.basis.y.y)*float(box[1])+absf(x.basis.z.y)*float(box[2])
		low=minf(low,x.origin.y-ext)
	tr.origin=at+Vector3.UP*(tr.origin.y-low+0.04)
	return _build_group(parts,tr)
func _pose(f:PackedFloat32Array,part:int)->Transform3D:
	var j:int=part*7
	return Transform3D(Basis(ZUP*Quaternion(f[j+3],f[j+4],f[j+5],f[j+6]).normalized()),Vector3(f[j],f[j+2],-f[j+1]))
func _root_pose(parts:Array,r:Array,point:Vector3,outward:Vector3)->Transform3D:
	var root:int=int(parts[0]);var rest:=_rest(r,root)
	var axis:Vector3=-_anchor(r,root)
	if axis.length_squared()<0.0001:
		axis=Vector3.UP
		if parts.size()>1:
			var next:=_rest(r,int(parts[1]))
			axis=rest.basis.inverse()*(next.origin-rest.origin)
	if axis.length_squared()<0.0001:axis=Vector3.UP
	var basis:=Basis(Quaternion((rest.basis*axis).normalized(),outward.normalized()))*rest.basis
	var local_anchor:=_anchor(r,root)
	if local_anchor.length_squared()<0.0001:
		var spec:Dictionary=r[root]
		var extent:float=float(spec.half)+float(spec.radius)
		if spec.get("boxed")!=null:extent=float(spec.boxed[1])
		local_anchor=-axis.normalized()*extent
	return Transform3D(basis,point-basis*local_anchor)
func attach(id:int,parent_part:int,point:Vector3,ray:Vector3)->RigidBody3D:
	if not host.agents.has(id) or parent_part<0 or parent_part>=21 or host.runtime.is_severed(id,parent_part):return null
	var parts:=_parts()
	if not _room(parts):return null
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return null
	var parent:=_pose(f,parent_part);var local:=parent.affine_inverse()*point
	var outward:Vector3=(point-parent.origin).normalized()
	if outward.length_squared()<.1:outward=-ray.normalized()
	if outward.length_squared()<.1:outward=Vector3.RIGHT
	var r:Array=host.agents[id].rig
	var body:=_build_group(parts,_root_pose(parts,r,point,outward),id,id)
	if body==null:return null
	var proxy:=AnimatableBody3D.new();proxy.collision_layer=0;proxy.collision_mask=0;proxy.sync_to_physics=false;host.add_child(proxy);proxy.global_transform=Transform3D(parent.basis,point)
	_connect(body,proxy,point,id,parent_part,proxy,local)
	host._set_status("Attached "+str(parts.size())+" body part(s)")
	return body
func attach_to_body(parent:RigidBody3D,point:Vector3,ray:Vector3)->RigidBody3D:
	if not is_instance_valid(parent) or not parent.has_meta("euphoria_part"):return null
	var parts:=_parts()
	if not _room(parts):return null
	var owner:int=int(parent.get_meta("appendage_owner",-1))
	var source:int=owner if host.agents.has(owner) else -1
	var r:Array=host.agents[source].rig if source>=0 else host.rig
	var outward:Vector3=(point-parent.global_position).normalized()
	if outward.length_squared()<.1:outward=-ray.normalized()
	if outward.length_squared()<.1:outward=Vector3.RIGHT
	var body:=_build_group(parts,_root_pose(parts,r,point,outward),source,source)
	if body==null:return null
	_connect(body,parent,point,source,-1)
	host._set_status("Stacked "+str(parts.size())+" body part(s)")
	return body
func _detach(key:int)->void:
	if not attached.has(key):return
	var a:Dictionary=attached[key];attached.erase(key)
	if is_instance_valid(a.joint):a.joint.node_a=NodePath();a.joint.node_b=NodePath();a.joint.queue_free()
	if is_instance_valid(a.proxy):a.proxy.queue_free()
	if is_instance_valid(a.body):
		a.body.remove_meta("appendage_owner")
		# A detached chain remains articulated but is now an ordinary physical prop.
		for child_key in attached.keys():
			var child:Dictionary=attached[child_key]
			if child.get("parent_body")==a.body:
				child.owner=-1
				if is_instance_valid(child.body):child.body.remove_meta("appendage_owner")
				_release_descendants(child.body)
func _release_descendants(parent:RigidBody3D)->void:
	for key in attached.keys():
		var a:Dictionary=attached[key]
		if a.get("parent_body")!=parent:continue
		a.owner=-1
		if is_instance_valid(a.body):a.body.remove_meta("appendage_owner");_release_descendants(a.body)
func remove_owner(id:int)->void:
	for key in attached.keys():
		if attached.has(key) and int(attached[key].owner)==id and int(attached[key].parent)>=0:_detach(key)
func _append_q(row:PackedFloat32Array,q:Quaternion)->void:row.append_array(PackedFloat32Array([q.x,q.y,q.z,q.w]))
func _append_v(row:PackedFloat32Array,v:Vector3)->void:row.append_array(PackedFloat32Array([v.x,v.y,v.z]))
func tick(_dt:float)->void:
	for key in attached.keys():
		if not attached.has(key):continue
		var a:Dictionary=attached[key];var id:int=a.owner;var part:int=a.parent
		if not is_instance_valid(a.body) or a.body.is_queued_for_deletion() or not is_instance_valid(a.parent_body) or a.parent_body.is_queued_for_deletion():_detach(key);continue
		var body:RigidBody3D=a.body
		if part<0:
			# Stacked and grouped parts have genuine dynamic joints. Apply equal/opposite
			# bounded angular drives in the parent's current frame, never teleport.
			if body.freeze or not host.running:continue
			var parent_body:RigidBody3D=a.parent_body
			var target:Quaternion=(parent_body.global_basis.get_rotation_quaternion()*a.neutral).normalized()
			var error:Quaternion=(target*body.global_basis.get_rotation_quaternion().inverse()).normalized()
			if error.w<0.0:error=-error
			var axis:=Vector3.ZERO
			if absf(error.w)<0.99999:axis=error.get_axis()*error.get_angle()
			var torque:Vector3=(axis*10.0-(body.angular_velocity-parent_body.angular_velocity)*4.0).limit_length(12.0)
			body.apply_torque(torque)
			if not parent_body.freeze:parent_body.apply_torque(-torque)
			continue
		if not host.agents.has(id) or host.runtime.is_severed(id,part):_detach(key);continue
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		if f.size()!=147:continue
		var parent:=_pose(f,part);var goal:=Transform3D(parent.basis,parent*a.local)
		if a.proxy.global_position.distance_to(goal.origin)>1.2:
			_detach(key);continue
		a.proxy.global_transform=a.proxy.global_transform.interpolate_with(goal,clampf(_dt*45.0,0.0,1.0))
		if body.freeze or not host.running:continue
		body.linear_velocity=body.linear_velocity.limit_length(12.0);body.angular_velocity=body.angular_velocity.limit_length(14.0)
		var row:=PackedFloat32Array([float(part),0,0,0,1,0,0,0])
		_append_q(row,ZUP.inverse()*body.global_basis.get_rotation_quaternion());_append_v(row,ZUP.inverse()*body.angular_velocity)
		_append_q(row,a.neutral);_append_q(row,a.reaction);row.append_array(PackedFloat32Array([10,4,12,1]))
		var out:PackedFloat32Array=host.runtime.appendage_drives(id,row)
		if out.size()==5 and out[4]<2.0:body.apply_torque(ZUP*Vector3(out[0],out[1],out[2]))
