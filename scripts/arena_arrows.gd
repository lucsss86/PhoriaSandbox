extends RefCounted
## Bounded game-projectile pool. Swept native actor picks and world geometry
## prevent tunneling, wall penetration and friendly damage.
var live:Array[Dictionary]=[]
var attached:Array[Dictionary]=[]
var spare:Array[MeshInstance3D]=[]
var mesh:BoxMesh
var material:StandardMaterial3D
const LIMIT:int=24

func launch(host,source:int,origin:Vector3,target:Vector3)->void:
	if host.fighting_disabled:return
	var delta:Vector3=target-origin
	if delta.length_squared()<0.1:return
	if live.size()>=LIMIT:_retire(0)
	if mesh==null:
		mesh=BoxMesh.new();mesh.size=Vector3(0.018,0.018,0.48)
		material=StandardMaterial3D.new();material.albedo_color=Color(0.64,0.43,0.22)
	var node:MeshInstance3D
	while not spare.is_empty() and not is_instance_valid(spare[-1]):spare.pop_back()
	if spare.is_empty():
		node=MeshInstance3D.new();node.mesh=mesh;node.material_override=material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;host.add_child(node);node.top_level=true
	else:node=spare.pop_back()
	node.global_position=origin;node.show()
	var v:Vector3=delta.normalized()*20.0+Vector3.UP*clampf(delta.length()*0.11,0.0,1.5)
	live.append({"node":node,"source":source,"team":int(host.agents.get(source,{}).get("team",0)),"v":v,"age":0.0,"stage":host.stage})

func _retire(i:int)->void:
	var node:MeshInstance3D=live[i].node
	if is_instance_valid(node):node.hide();spare.append(node)
	live.remove_at(i)

func tick(brain,dt:float)->void:
	var host=brain.host
	for i in range(attached.size()-1,-1,-1):
		var a:Dictionary=attached[i]
		if not is_instance_valid(a.node) or not host.agents.has(a.id) or host.runtime.is_severed(a.id,a.part):
			if is_instance_valid(a.node):a.node.queue_free()
			attached.remove_at(i)
	var space:PhysicsDirectSpaceState3D=host.get_world_3d().direct_space_state
	for i in range(live.size()-1,-1,-1):
		var a:Dictionary=live[i];var node:MeshInstance3D=a.node
		a.age=float(a.age)+dt
		if not is_instance_valid(node) or float(a.age)>2.0 or a.stage!=host.stage or host.fighting_disabled:
			_retire(i);continue
		var source:int=int(a.source)
		if not host.agents.has(source):_retire(i);continue
		var start:Vector3=node.global_position
		var v:Vector3=Vector3(a.v)+Vector3.DOWN*4.0*dt
		var end:Vector3=start+v*dt
		var wall:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1))
		var stop:Vector3=wall.get("position",end)
		var closest:float=start.distance_squared_to(stop)
		var victim:int=-1;var part:int=-1;var point:Vector3=stop
		for other in host.agents:
			if other==source:continue
			if brain.sandbox.sense_center(other).distance_squared_to(start)>9.0:continue
			var hit:PackedFloat32Array=host.runtime.ray_pick(other,start,stop)
			if hit.size()!=4:continue
			var pos:=Vector3(hit[1],hit[2],hit[3])
			var d:float=start.distance_squared_to(pos)
			if d<=closest:closest=d;victim=other;part=int(hit[0]);point=pos
		if victim>=0:
			if brain.sandbox._alive(victim) and (int(a.team)==0 or int(host.agents[victim].get("team",0))!=int(a.team)):
				brain._melee_contact(victim,part,point,v.normalized()*9.0,3.0,16.0,source,0.6,"Arrow")
				preload("res://scripts/revamp_penetration.gd").update(host,a,victim,part,point,v.normalized(),0.24,16.0)
			if host.agents.has(victim) and attached.size()<48:
				var parent:Node3D=host.agents[victim].nodes[part]
				var direction:=v.normalized()
				node.global_position=point-direction*.17
				node.look_at(point,Vector3.RIGHT if absf(direction.y)>.98 else Vector3.UP)
				var impact:=node.global_transform
				node.reparent(parent,false)
				node.top_level=false
				node.global_transform=impact
				attached.append({"node":node,"id":victim,"part":part});live.remove_at(i)
			else:_retire(i)
			continue
		if not wall.is_empty():_retire(i);continue
		a.v=v;node.global_position=end
		if v.length_squared()>0.001:node.look_at(end+v,Vector3.RIGHT if absf(v.normalized().dot(Vector3.UP))>0.98 else Vector3.UP)

func clear()->void:
	for a in attached:
		if is_instance_valid(a.node):a.node.queue_free()
	attached.clear()
	for a in live:
		if is_instance_valid(a.node):a.node.queue_free()
	for node in spare:
		if is_instance_valid(node):node.queue_free()
	live.clear();spare.clear()
