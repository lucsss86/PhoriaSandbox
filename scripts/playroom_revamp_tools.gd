extends RefCounted
var lift:=25.0
var rope_reacting:Dictionary={}
var slack:=1.15
var rigid:=false
var links:Array[Dictionary]=[]
var start:Dictionary={}
var resize_body:RigidBody3D
var resize_driver=preload("res://scripts/anchored_resize.gd").new()
var finish_pending:=false
var resize_gizmo:MeshInstance3D
var rope_preview:MeshInstance3D
var anchor_id:=-1
var anchor_height:=0.0
var anchor_heading:=0.0
func holding()->bool:return not start.is_empty() or is_instance_valid(resize_body)
func endpoint(h,hit:Dictionary,id:int,part:int,point:Vector3,closest:float)->Dictionary:
	if id>=0 and (hit.is_empty() or closest<h.cam.global_position.distance_to(hit.position)):
		var f:PackedFloat32Array=h.runtime.part_frames(id)
		if f.size()!=147:return {}
		var q:Quaternion=h.ZUP*h.recovery._q(f,part)
		var p:Vector3=h.ZUP*h.recovery._p(f,part)
		return {"id":id,"part":part,"local":q.inverse()*(point-p)}
	if hit.is_empty():return {}
	var body:Node3D=hit.collider
	if body is RigidBody3D:return {"body":body,"local":body.to_local(hit.position)}
	return {"world":hit.position}
func position(h,e:Dictionary)->Vector3:
	if e.has("world"):return e.world
	if e.has("body"):
		return e.body.to_global(e.local) if is_instance_valid(e.body) else Vector3.INF
	if not h.agents.has(e.id) or h.runtime.is_severed(e.id,e.part):return Vector3.INF
	var f:PackedFloat32Array=h.runtime.part_frames(e.id)
	if f.size()!=147:return Vector3.INF
	return h.ZUP*h.recovery._p(f,e.part)+(h.ZUP*h.recovery._q(f,e.part))*Vector3(e.local)
func impulse(h,e:Dictionary,at:Vector3,j:Vector3)->void:
	if e.has("id"):h.runtime.impulse(e.id,e.part,at,j)
	elif e.has("body") and is_instance_valid(e.body) and not e.body.freeze:e.body.apply_impulse(j,at-e.body.global_position)
func delete_balloon(h,origin:Vector3,dir:Vector3,limit:float)->bool:
	for i in range(links.size()-1,-1,-1):
		var l:Dictionary=links[i]
		if not l.balloon:continue
		var a:Vector3=position(h,l.a)
		if not a.is_finite():continue
		var b:Vector3=a+Vector3.UP*.65
		var depth:float=(b-origin).dot(dir)
		if depth>0.0 and depth<limit and b.distance_to(origin+dir*depth)<.25:
			l.node.queue_free()
			if is_instance_valid(l.get("string")):l.string.queue_free()
			links.remove_at(i)
			return true
	return false
func pick(h,_from:Vector3,_dir:Vector3,hit:Dictionary,id:int,part:int,point:Vector3,closest:float)->void:
	if h.tool=="Rope":
		for i in range(links.size()-1,-1,-1):
			var l:Dictionary=links[i]
			if bool(l.balloon)!=(h.tool=="Balloon"):continue
			var a:Vector3=position(h,l.a)
			var b:Vector3=a+Vector3.UP*.65 if l.balloon else position(h,l.b)
			if not a.is_finite() or not b.is_finite():continue
			for k in range(1,10):
				var q:Vector3=a.lerp(b,k/9.0)
				var depth:float=(q-_from).dot(_dir)
				if depth>0 and depth<closest+.3 and q.distance_to(_from+_dir*depth)<(.23 if l.balloon else .07):
					l.node.queue_free()
					if is_instance_valid(l.get("string")):l.string.queue_free()
					links.remove_at(i);return
	var e:Dictionary=endpoint(h,hit,id,part,point,closest)
	if e.is_empty():return
	if h.tool=="Resize":
		if not e.has("body") or not h.props.has(e.body):return
		resize_body=e.body
		if not is_instance_valid(resize_gizmo):
			resize_gizmo=_line_node(h,Color(.25,.85,1.0))
		_draw_resize()
		resize_driver.begin(resize_body,hit.position,hit.normal,h.cam,h.pointer,Vector2.ONE)
		return
	if h.tool=="Rope":
		start=e
		if not is_instance_valid(rope_preview):rope_preview=_line_node(h,Color(.9,.9,.9))
		return
	if links.size()>=64:return
	var mesh:=SphereMesh.new();mesh.radius=.22;mesh.height=.58
	var node:=MeshInstance3D.new();node.mesh=mesh;h.add_child(node)
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.9,.28,.18);mat.roughness=.24;node.material_override=mat
	var knot:=MeshInstance3D.new();var knot_mesh:=CylinderMesh.new();knot_mesh.top_radius=.012;knot_mesh.bottom_radius=.035;knot_mesh.height=.055;knot.mesh=knot_mesh;knot.material_override=mat;node.add_child(knot);knot.position.y=-.30
	links.append({"a":e,"node":node,"string":_line_node(h,Color(.8,.8,.8)),"balloon":true,"lift":lift})
func drag(h)->void:
	if is_instance_valid(resize_body):resize_driver.apply(resize_body,h.map_maker,h.pointer,0.0);h.box_cache_count=-1;_draw_resize()
func end(_h)->void:
	if not start.is_empty():finish_pending=true
	resize_body=null
	if is_instance_valid(resize_gizmo):resize_gizmo.queue_free();resize_gizmo=null
func clear()->void:
	for l in links:
		if is_instance_valid(l.node):l.node.queue_free()
		if is_instance_valid(l.get("string")):l.string.queue_free()
	if is_instance_valid(resize_gizmo):resize_gizmo.queue_free();resize_gizmo=null
	if is_instance_valid(rope_preview):rope_preview.queue_free();rope_preview=null
	links.clear();start.clear();resize_body=null;finish_pending=false;anchor_id=-1
func tick(h,dt:float)->void:
	if h.runtime==null:return
	if is_instance_valid(rope_preview) and not start.is_empty():
		var a:Vector3=position(h,start)
		var vp:Vector2=h._view_point(h.pointer)
		var o:Vector3=h.cam.project_ray_origin(vp)
		var d:Vector3=h.cam.project_ray_normal(vp)
		if a.is_finite():_line(rope_preview,a,o+d*maxf(.1,o.distance_to(a)))
	if finish_pending:
		if is_instance_valid(rope_preview):rope_preview.queue_free();rope_preview=null
		finish_pending=false
		if not start.is_empty() and h.cam!=null and links.size()<64:
			var vp:Vector2=h._view_point(h.pointer);var o:Vector3=h.cam.project_ray_origin(vp);var d:Vector3=h.cam.project_ray_normal(vp)
			var hit:Dictionary=h.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o,o+d*50.0))
			var closest:=50.0;var id:=-1;var part:=-1;var point:=Vector3.ZERO
			for actor in h.agents:
				var r:PackedFloat32Array=h.runtime.ray_pick(actor,o,o+d*50.0)
				if r.size()!=4:continue
				var q:=Vector3(r[1],r[2],r[3]);var dist:=o.distance_to(q)
				if dist<closest:closest=dist;id=actor;part=int(r[0]);point=q
			var e:Dictionary=endpoint(h,hit,id,part,point,closest)
			if not e.is_empty():
				var a:Vector3=position(h,start);var b:Vector3=position(h,e)
				if a.is_finite() and b.is_finite() and a.distance_to(b)>.08:
					var node:=MeshInstance3D.new();node.mesh=ImmediateMesh.new();h.add_child(node)
					links.append({"a":start.duplicate(),"b":e,"node":node,"balloon":false,"length":a.distance_to(b)*(1.0 if rigid else slack),"rigid":rigid})
		start.clear()
	var active_reactions:Dictionary={}
	for i in range(links.size()-1,-1,-1):
		var l:Dictionary=links[i];var a:Vector3=position(h,l.a)
		var b:Vector3=a+Vector3.UP*.65 if l.balloon else position(h,l.b)
		if not a.is_finite() or not b.is_finite():
			l.node.queue_free()
			if is_instance_valid(l.get("string")):l.string.queue_free()
			links.remove_at(i);continue
		if l.balloon:
			l.node.global_position=b
			_line(l.string,a,b-Vector3.UP*.33)
			if h.running:impulse(h,l.a,a,Vector3.UP*float(l.lift)*dt)
			continue
		var delta:Vector3=b-a;var length:float=delta.length();var error:float=length-float(l.length)
		if h.running and length>.001 and (error>0 or l.rigid):
			var axis:Vector3=delta.normalized()
			var relative:float=(_endpoint_velocity(h,l.b)-_endpoint_velocity(h,l.a)).dot(axis)
			var inv_mass:float=_inverse_mass(h,l.a)+_inverse_mass(h,l.b)
			var j:Vector3=axis*_rope_impulse(error,relative,inv_mass,dt,bool(l.rigid))
			impulse(h,l.a,a,j);impulse(h,l.b,b,-j)
		if h.running and error>0.0:
			_rope_reaction(h,l.a,active_reactions)
			_rope_reaction(h,l.b,active_reactions)
		var m:ImmediateMesh=l.node.mesh;m.clear_surfaces();m.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for k in range(9):
			var t:float=k/8.0;m.surface_add_vertex(a.lerp(b,t)-Vector3.UP*sin(t*PI)*maxf(0.0,-error)*.5)
		m.surface_end()
	for old_id in rope_reacting:
		if not active_reactions.has(old_id) and h.agents.has(old_id):
			h.runtime.stable_combat(old_id,PackedFloat32Array(),PackedFloat32Array(),2,0.0)
			h.runtime.message(old_id,"pedalLegs start=false")
	rope_reacting=active_reactions

func _rope_reaction(h,e:Dictionary,active:Dictionary)->void:
	if not e.has("id") or not h.agents.has(e.id):return
	var id:int=e.id
	var rig:Array=h.agents[id]["rig"]
	if int(e.part)<0 or int(e.part)>=rig.size():return
	if not str(rig[e.part].get("name", "")).to_lower().contains("neck"):return
	if h.runtime.is_dead(id) or active.has(id):return
	active[id]=float(rope_reacting.get(id,0.0))+h.get_physics_process_delta_time()
	if h.sandbox!=null:
		h.sandbox.brain.rope_suspension_pose(id,float(active[id]))

# Velocity constraint with bounded positional correction; slack rope never pushes.
func _rope_impulse(error:float,relative:float,inv_mass:float,dt:float,is_rigid:bool)->float:
	if inv_mass<=0.0 or dt<=0.0:return 0.0
	var bias:float=clampf(error*0.22/dt,-3.0,3.0)
	var correction:float=(relative+bias)/inv_mass
	return clampf(correction,-12.0/inv_mass if is_rigid else 0.0,12.0/inv_mass)
func _inverse_mass(h,e:Dictionary)->float:
	if e.has("body") and is_instance_valid(e.body) and not e.body.freeze:return 1.0/maxf(0.1,e.body.mass)
	if e.has("id") and h.agents.has(e.id):
		var rig:Array=h.agents[e.id]["rig"]
		if int(e.part)<rig.size():
			var total:float=0.0
			for spec in rig:total+=float(spec.get("mass",1.0))
			return 1.0/maxf(0.1,total)
	return 0.0

func _endpoint_velocity(h,e:Dictionary)->Vector3:
	if e.has("body") and is_instance_valid(e.body):return e.body.linear_velocity
	if e.has("id"):
		var m:PackedFloat32Array=h.runtime.part_motion(e.id)
		var k:int=int(e.part)*6
		if m.size()>=k+3:return Vector3(m[k],m[k+2],-m[k+1])
	return Vector3.ZERO

var flying:=false
var jump_speed:=0.0
var jump_time:=0.0
var flight_goal:=Vector3.ZERO
func anchor(h,dt:float,move:Vector2,vertical:float)->void:
	if not flying:
		anchor_id=-1
		return
	var id:int=h.sandbox.hero if h.sandbox!=null else -1
	if not h.agents.has(id) or h.free_move or h.taxi_drive or h.runtime.is_dead(id) or h.sandbox.brain.blocked(id) or h.sandbox.brain.actions.has(id) or h.sandbox.brain.manual_active.has(id):
		anchor_id=-1;flying=false;jump_time=0.0;return
	if not flying and jump_time<=0.0 and (h.runtime.is_fallen(id) or not h.runtime.is_balancing(id)):
		anchor_id=-1;return
	var f:PackedFloat32Array=h.runtime.part_frames(id)
	if f.size()!=147:return
	var part:=0
	var p:Vector3=h.ZUP*h.recovery._p(f,part)
	var q:Quaternion=h.ZUP*h.recovery._q(f,part)
	if anchor_id!=id:
		anchor_id=id;anchor_height=p.y;anchor_heading=h.yaw;flight_goal=p
	var direction:=Vector3(-sin(h.yaw),0,-cos(h.yaw))*move.y+Vector3(cos(h.yaw),0,-sin(h.yaw))*move.x
	var crouched:bool=h.sandbox.player_tools.crouched
	var camera_side:Vector3=h.cam.global_basis.x
	var desired:float=atan2(-camera_side.z,camera_side.x)
	var turn:float=wrapf(desired-h.recovery._body_heading(f),-PI,PI)
	if not flying and jump_time<=0.0 and move.length()<0.1 and absf(turn)<0.01 and not crouched:
		anchor_height=p.y;flight_goal=p;return
	var goal:Vector3=p+direction*dt*(1.0 if crouched else 2.0)
	if flying:
		flight_goal+=(direction+Vector3.UP*vertical)*dt*3.0;goal=flight_goal
	elif jump_time>0.0:
		goal.y=p.y+jump_speed*dt;jump_speed-=9.8*dt;jump_time=maxf(0.0,jump_time-dt)
	else:
		goal.y=move_toward(p.y,anchor_height-(0.22 if crouched else 0.0),dt*0.6)
	var yaw_step:float=clampf(turn,-dt*2.5,dt*2.5)
	anchor_heading+=yaw_step
	q=Quaternion(Vector3.UP,yaw_step)*q
	var previous:PackedFloat32Array=f.duplicate()
	h.recovery._write(f,part,Vector3(goal.x,-goal.z,goal.y),h.ZUP.inverse()*q)
	var mask:=PackedFloat32Array();mask.resize(21);mask[part]=1.0
	h.runtime.part_pose(id,h.recovery._state_array(f,previous,dt),mask)

func _line_node(h,color:Color)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=color
	n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;h.add_child(n);return n
func _line(n:MeshInstance3D,a:Vector3,b:Vector3)->void:
	var m:ImmediateMesh=n.mesh;m.clear_surfaces();m.surface_begin(Mesh.PRIMITIVE_LINES);m.surface_add_vertex(a);m.surface_add_vertex(b);m.surface_end()
func _draw_resize()->void:
	if not is_instance_valid(resize_body) or not is_instance_valid(resize_gizmo):return
	var half:Vector3=resize_body.get_meta("half",Vector3.ONE*.5)
	var m:ImmediateMesh=resize_gizmo.mesh;m.clear_surfaces();m.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(8):
		var a:=Vector3(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)*half
		for bit in [1,2,4]:
			if i&bit:continue
			var b:=a;b[int(log(float(bit))/log(2.0))]*=-1
			m.surface_add_vertex(resize_body.to_global(a));m.surface_add_vertex(resize_body.to_global(b))
	m.surface_end()
