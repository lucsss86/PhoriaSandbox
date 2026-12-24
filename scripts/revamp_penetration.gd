extends RefCounted

# Reuse the existing wound, voxel and injury systems. State belongs to each attachment.
static func update(host, state:Dictionary, id:int, part:int, entry:Vector3, direction:Vector3, depth:float, amount:float)->void:
	if not host.agents.has(id) or part<0 or part>=21 or direction.length_squared()<0.001:return
	var node:MeshInstance3D=host.agents[id].nodes[part]
	var rig:Array=host.agents[id].get("rig",host.rig)
	var dir:Vector3=direction.normalized()
	if not state.has("wound_entry"):
		state.wound_entry=node.to_local(entry)
		state.wound_dir=node.global_basis.inverse()*dir
		if host.injuries!=null:host.injuries.add_bleeding(id,amount)
		if host.blood_enabled and host.impact_fx!=null:
			host._voxel_hit(id,part,entry,dir)
			host.impact_fx.emit(entry,-dir,5)
			host.impact_fx.track_wound(node,entry,-dir,rig[part])
	if state.get("wound_exit",false):return
	entry=node.to_global(state.wound_entry)
	dir=(node.global_basis*Vector3(state.wound_dir)).normalized()
	# Reverse native ray confirms the far surface of the same body part.
	var hit:PackedFloat32Array=host.runtime.ray_pick(id,entry+dir*(depth+0.04),entry+dir*0.005)
	if hit.size()!=4 or int(hit[0])!=part:return
	var exit_point:=Vector3(hit[1],hit[2],hit[3])
	var distance:float=(exit_point-entry).dot(dir)
	if distance<0.025 or distance>depth:return
	state.wound_exit=true
	if host.injuries!=null:host.injuries.add_bleeding(id,amount*0.5)
	if host.blood_enabled:
		if host.voxel_enabled and host.voxel_damage!=null:host.voxel_damage.hit(node,rig[part],entry,dir,0.8,"pierce")
		if host.impact_fx!=null:
			host.impact_fx.emit(exit_point,dir,5)
			host.impact_fx.track_wound(node,exit_point,dir,rig[part])
