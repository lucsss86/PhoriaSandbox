extends RefCounted
## Mobile raster adaptation of Playroom's BloodPix pool: original count/size/lifetimes.
## Native ragdoll remains unchanged. This does not implement Bevy's voxel surface removal.
const MAX := 400
const LIFE := 6.0
const POOL_LIFE := 40.0
const POLY_POOL_LIFE := 180.0
const MAX_WOUNDS := 48
const CUT_FLOW_TIME := 28.0
const WOUND_FX_BUDGET := 12
var wound_budget:int=WOUND_FX_BUDGET
var contact_clock:float=0.0
const JET_DURATION := 0.62
const RUNOFF_DURATION := 5.0
const JET_LENGTH_MAX := 0.24
const SIZE := 0.035
const SPLAT := 0.3
# Experimental: nominal 35 mm droplet produces a ~55 mm mark at normal incidence.
const POLY_SPREAD := 0.055
const POLY_MAX_VOLUME := 18.0
var owner:Node3D
var surface_flow=preload("res://scripts/wound_surface_flow.gd").new()
var recycled:Array[MeshInstance3D]=[]
const POOL_CELL:=0.5
var pool_grid:Dictionary={}
var ray_params:=PhysicsRayQueryParameters3D.new()
var phase:int=0
var perf:Dictionary={"rays":0,"pool_candidates":0,"active_particles":0,"settled_particles":0}
func _ray(space:PhysicsDirectSpaceState3D,a:Vector3,b:Vector3)->Dictionary:
	ray_params.from=a;ray_params.to=b
	perf.rays=int(perf.rays)+1
	return space.intersect_ray(ray_params)
func _pool_cell(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/POOL_CELL),floori(p.z/POOL_CELL))
func _index_pool(d:Dictionary)->void:
	var key:Vector2i=_pool_cell(d.node.position)
	if not pool_grid.has(key):pool_grid[key]=[]
	pool_grid[key].append(d)
func _unindex_pool(d:Dictionary)->void:
	if not bool(d.get("landed",false)) or not bool(d.get("poly",false)) or bool(d.get("trail",false)) or Vector3(d.get("normal",Vector3.UP)).y<=0.65:return
	var key:Vector2i=_pool_cell(d.node.position)
	if pool_grid.has(key):
		pool_grid[key].erase(d)
		if pool_grid[key].is_empty():pool_grid.erase(key)
func _rebuild_pool_grid()->void:
	pool_grid.clear()
	for d in drops:
		if bool(d.landed) and bool(d.get("poly",false)) and not bool(d.get("trail",false)) and Vector3(d.get("normal",Vector3.UP)).y>0.65:
			_index_pool(d)
func _nearby_pools(p:Vector3)->Array:
	var key:Vector2i=_pool_cell(p);var result:Array=[]
	for z in range(-1,2):
		for x in range(-1,2):
			var k:Vector2i=key+Vector2i(x,z)
			if pool_grid.has(k):result.append_array(pool_grid[k])
	return result
func _move_pool(d:Dictionary,at:Vector3)->void:
	var old:Vector2i=_pool_cell(d.node.position)
	d.node.position=at
	if _pool_cell(at)!=old:
		if pool_grid.has(old):
			pool_grid[old].erase(d)
			if pool_grid[old].is_empty():pool_grid.erase(old)
		_index_pool(d)
func _evict_oldest()->void:
	var victim:int=0
	for i in range(drops.size()):
		if bool(drops[i].landed) and float(drops[i].age)>1.0:
			victim=i;break
	var old:Dictionary=drops[victim];old["retired"]=true
	_unindex_pool(old);_recycle(old.node);drops.remove_at(victim)
func _acquire()->MeshInstance3D:
	var node:MeshInstance3D
	if recycled.is_empty():node=MeshInstance3D.new();owner.add_child(node)
	else:node=recycled.pop_back()
	node.transform=Transform3D.IDENTITY;node.show();return node
func _recycle(node:MeshInstance3D)->void:
	node.hide()
	if recycled.size()<96:recycled.append(node)
	else:node.queue_free()
# Game-effect envelope: a brief long stream, rapid runoff, persistent drips.
static func wound_profile(age:float)->Vector4:
	var t:float=maxf(0.0,age)
	var pressure:float=pow(maxf(0.0,1.0-t/JET_DURATION),2.2)
	var runoff:float=1.0-smoothstep(JET_DURATION,RUNOFF_DURATION,t)
	var slow:float=smoothstep(RUNOFF_DURATION,55.0,t)
	return Vector4(pressure,lerpf(0.28,0.82,runoff),lerpf(0.24,0.65,slow),lerpf(0.09,0.16,runoff))
func _surface_drip(at:Vector3,dir:Vector3,count:int,speed:float=0.20,volume:float=0.06)->void:
	if violence_level!=2 or not enabled or count<=0:return
	emit(at,dir,count)
	for k in range(maxi(0,drops.size()-count),drops.size()):
		var d:Dictionary=drops[k];d.v=Vector3.DOWN*speed;d.volume=minf(float(d.volume),volume);d.node.scale=Vector3.ONE*pow(float(d.volume),1.0/3.0)
func _jet_visual(d:Dictionary,velocity:Vector3)->void:
	var node:MeshInstance3D=d.node
	var diameter:float=pow(float(d.volume),1.0/3.0)
	var length:float=lerpf(SIZE*diameter,float(d.get("stream_length",SIZE*diameter)),1.0-smoothstep(0.06,0.22,float(d.age)))
	var stretch:float=maxf(1.0,length/maxf(0.001,SIZE*diameter))
	var axis:Vector3=velocity.normalized()
	if axis.length_squared()<0.01:axis=Vector3.DOWN
	# A stretched low-poly parcel follows velocity; its volume stays unchanged.
	node.basis=Basis(Quaternion(Vector3.UP,axis))
	node.scale=Vector3(diameter/sqrt(stretch),diameter*stretch,diameter/sqrt(stretch))
var enabled:=true
var violence_level:int=2
var mist_material:StandardMaterial3D
func set_violence_level(level:int)->void:
	level=clampi(level,0,2)
	if violence_level==level:return
	violence_level=level
	clear()
func _emit_mist(at:Vector3,dir:Vector3,count:int)->void:
	if mist_material==null:
		mist_material=StandardMaterial3D.new()
		mist_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mist_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mist_material.albedo_color=Color(0.68,0.04,0.05,0.22)
	for i in range(clampi(count,0,8)):
		if drops.size()>=MAX:_evict_oldest()
		var node:=_acquire()
		node.mesh=poly_mesh;node.material_override=mist_material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position=at;node.scale=Vector3.ONE*2.0
		var v:Vector3=dir.normalized()*randf_range(0.1,0.45)+Vector3(randf_range(-0.4,0.4),randf_range(0.05,0.5),randf_range(-0.4,0.4))
		drops.append({"node":node,"v":v,"age":0.0,"landed":false,"mist":true})

var pools:=true
var poly:bool=false
var poly_mesh:SphereMesh
var poly_splats:Array[ArrayMesh]=[]
var wounds:Array[Dictionary]=[]
var tracks:Dictionary={}
var track_clock:float=0.0
var drops:Array[Dictionary]=[]
var mesh:BoxMesh
var shades:Array[StandardMaterial3D]=[]
var splats:Array[ArrayMesh]=[]
var pool_material:StandardMaterial3D
func _init(root:Node3D)->void:
	owner=root
	mesh=BoxMesh.new();mesh.size=Vector3.ONE*SIZE
	poly_mesh=SphereMesh.new();poly_mesh.radius=SIZE*0.48;poly_mesh.height=SIZE;poly_mesh.radial_segments=6;poly_mesh.rings=3
	pool_material=StandardMaterial3D.new();pool_material.vertex_color_use_as_albedo=true;pool_material.roughness=0.25;pool_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	for c in [Color(0.75,0.02,0.03),Color(0.55,0.0,0.02),Color(0.95,0.12,0.08)]:
		var m:=StandardMaterial3D.new();m.albedo_color=c;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;shades.append(m)
func emit(at:Vector3,dir:Vector3,count:int)->void:
	if not enabled or violence_level==0:return
	if violence_level==1:_emit_mist(at,dir,count);return
	for i in range(count):
		if drops.size()>=MAX:
			_evict_oldest()
		var node:=_acquire();node.mesh=poly_mesh if poly else mesh;node.material_override=shades[i%3];node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.position=at
		var v:=dir.normalized()*randf_range(0.4,2.4)+Vector3(randf_range(-1,1),randf_range(0.3,1.5),randf_range(-1,1))
		var volume:float=1.0
		if poly:
			v=dir.normalized()*randf_range(0.8,3.2)+Vector3(randf_range(-0.5,0.5),randf_range(0.2,1.2),randf_range(-0.5,0.5))
			var diameter:float=randf_range(0.24,0.80)
			node.scale=Vector3.ONE*diameter
			volume=diameter*diameter*diameter
		drops.append({"node":node,"v":v,"age":0.0,"landed":false,"poly":poly,"volume":volume})
var blunt_nodes:Array[Node3D]=[]
func emit_blunt(at:Vector3,normal:Vector3,speed:float)->void:
	if not is_instance_valid(owner):return
	while blunt_nodes.size()>0 and not is_instance_valid(blunt_nodes[0]):blunt_nodes.pop_front()
	if blunt_nodes.size()>=16:
		var old:Node3D=blunt_nodes.pop_front()
		if is_instance_valid(old):old.queue_free()
	var root:=Node3D.new();owner.add_child(root);root.global_position=at;blunt_nodes.append(root)
	var n:Vector3=normal.normalized() if normal.length_squared()>0.01 else Vector3.UP
	var axis:Vector3=n.cross(Vector3.UP).normalized()
	if axis.length_squared()<0.01:axis=Vector3.RIGHT
	var other:Vector3=n.cross(axis).normalized()
	var power:float=clampf(speed/7.0,0.35,1.0)
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color(0.91,0.88,0.78);mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var flash:=MeshInstance3D.new();var ball:=SphereMesh.new();ball.radius=0.045;ball.height=0.09;ball.radial_segments=8;ball.rings=4;flash.mesh=ball;flash.material_override=mat;flash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(flash)
	var tween:Tween=root.create_tween().set_parallel(true)
	tween.tween_property(flash,"scale",Vector3.ONE*(1.5+power),0.12)
	for i in range(6):
		var spark:=MeshInstance3D.new();var cube:=BoxMesh.new();cube.size=Vector3(0.018,0.018,0.06);spark.mesh=cube;spark.material_override=mat;spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(spark)
		var angle:float=TAU*float(i)/6.0
		var d:Vector3=(n*0.45+axis*cos(angle)+other*sin(angle)).normalized()
		spark.look_at(spark.global_position+d,Vector3.RIGHT if absf(d.dot(Vector3.UP))>0.98 else Vector3.UP)
		tween.tween_property(spark,"position",d*(0.13+0.23*power),0.18)
		tween.tween_property(spark,"scale",Vector3.ONE*0.15,0.18)
	tween.tween_property(mat,"albedo_color:a",0.0,0.18)
	tween.chain().tween_callback(root.queue_free)
func track_wound(node:Node3D,point:Vector3,direction:Vector3,part:Dictionary={},strength:float=1.0,separation:bool=false)->void:
	if violence_level!=2 or not poly or not enabled or not is_instance_valid(node):return
	var effect:float=maxf(strength,1.8 if str(part.get("name","")).to_lower().contains("neck") else 1.0)
	surface_flow.start(node,part,point,wound_profile(0.0).y)
	var duration:float=JET_DURATION*sqrt(effect)
	var local:Vector3=node.to_local(point)
	for w in wounds:
		if w.body.get_ref()==node and Vector3(w.local).distance_to(local)<0.035:
			w.jet=duration;w.duration=duration;w.power=maxf(effect,float(w.get("power",1.0)));w.age=0.0;w.next=0.0;w.flow_next=0.0;w["separation"]=separation or bool(w.get("separation",false));return
	if wounds.size()>=MAX_WOUNDS:wounds.pop_front()
	wounds.append({"body":weakref(node),"local":local,"dir":node.global_basis.inverse()*direction.normalized(),"age":0.0,"next":0.0,"jet":duration,"duration":duration,"power":effect,"part":part,"flow_next":0.08,"separation":separation,"contact":false,"speed":0.0,"last_stamp":Vector3.INF,"impact_at":0.0})
func clear_wound(node:Node3D)->void:
	for i in range(wounds.size()-1,-1,-1):
		if wounds[i].body.get_ref()==node:wounds.remove_at(i)
	surface_flow.clear_part(node)
func _drips(dt:float)->void:
	var sources:Array=wounds.duplicate()
	if sources.size()>1:
		var offset:int=phase%sources.size()
		sources=sources.slice(offset)+sources.slice(0,offset)
	for w in sources:
		var node:Variant=w.body.get_ref()
		w.age=float(w.age)+dt;w.next=float(w.next)-dt;w.flow_next=float(w.flow_next)-dt
		if not is_instance_valid(node):wounds.erase(w);continue
		# Toggling effects does not destroy a persistent wound source.
		if not poly or not enabled:continue
		if bool(w.get("separation",false)) and float(w.age)>=CUT_FLOW_TIME:
			wounds.erase(w);continue
		var power:float=float(w.get("power",1.0))
		var duration:float=float(w.get("duration",JET_DURATION))
		var age:float=float(w.age)
		var profile:Vector4=wound_profile(age)
		profile.x=pow(maxf(0.0,1.0-age/duration),1.8)
		if w.flow_next<=0.0:
			w.flow_next=lerpf(0.14,0.45,smoothstep(JET_DURATION,RUNOFF_DURATION,age))
			if age>RUNOFF_DURATION:w.flow_next=lerpf(0.45,0.78,smoothstep(RUNOFF_DURATION,35.0,age))
			surface_flow.start(node,w.part,node.to_global(w.local),profile.y)
		w.jet=maxf(0.0,duration-age)
		if w.next<=0.0 and wound_budget>0:
			var at:Vector3=node.to_global(w.local)
			var direction:Vector3=(node.global_basis*Vector3(w.dir)).normalized()
			if direction.length_squared()<0.01:direction=Vector3.DOWN
			if float(w.jet)>0.0:
				w.next=lerpf(0.075,0.028,profile.x)
				var count:int=mini(wound_budget,clampi(ceili(lerpf(1.0,3.0,profile.x)*sqrt(power)),1,7));wound_budget-=count
				var length:float=lerpf(0.024,JET_LENGTH_MAX*sqrt(power),profile.x)
				emit(at+direction*(length*0.42),direction,count)
				for k in range(maxi(0,drops.size()-count),drops.size()):
					var jet:Dictionary=drops[k]
					jet.v=direction*lerpf(0.65,4.2*sqrt(power),profile.x)+Vector3.DOWN*(1.0-profile.x)*0.45+Vector3(randf_range(-0.10,0.10),randf_range(-0.10,0.10),randf_range(-0.10,0.10))
					jet.volume=clampf(float(jet.volume)*sqrt(power),0.045,1.5)
					jet["jet"]=true;jet["stream_length"]=length
					_jet_visual(jet,jet.v)
			else:
				var runoff:float=1.0-smoothstep(JET_DURATION,RUNOFF_DURATION,float(w.age))
				w.next=lerpf(profile.z,0.10,runoff)+randf()*lerpf(0.12,0.025,runoff)
				if bool(w.get("separation",false)):
					# Finite visual source, independent of the NPC health ledger.
					var fade:float=1.0-smoothstep(5.0,CUT_FLOW_TIME,age)
					w.next=lerpf(0.20,0.065,fade)
					var count:int=mini(wound_budget,2 if fade>0.35 else 1);wound_budget-=count
					_surface_drip(at+Vector3.DOWN*0.018,direction,count,lerpf(0.45,1.2,fade),lerpf(0.08,0.22,fade))
				elif w.part.is_empty():
					wound_budget-=1;_surface_drip(at+Vector3.DOWN*0.018,Vector3.DOWN,1,lerpf(0.36,1.05,runoff),profile.w)
				# A live route produces droplets at its exit without bypassing connected surfaces.
func _ensure_poly_splats()->void:
	if not poly_splats.is_empty():return
	for i in range(8):poly_splats.append(_poly_splat(i))
func _poly_splat(seed:int)->ArrayMesh:
	var rng:=RandomNumberGenerator.new();rng.seed=seed*2654435761+4321
	var surf:=SurfaceTool.new();surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim:Array[Vector3]=[]
	for i in range(14):
		var angle:float=TAU*float(i)/14.0;var rad:float=rng.randf_range(0.26,0.49)
		rim.append(Vector3(cos(angle)*rad,0,sin(angle)*rad))
	for i in range(rim.size()):
		surf.set_normal(Vector3.UP);surf.set_color(Color(0.34,0.018,0.025));surf.add_vertex(Vector3(0,0.009,0))
		for p in [rim[i],rim[(i+1)%rim.size()]]:
			surf.set_normal(Vector3.UP);surf.set_color(Color(0.53,0.025,0.035));surf.add_vertex(p)
	return surf.commit()
# Volume-conserving area scaling with impact-aligned elongation. The mark's
# local -Z is the downstream axis, local +Y the contacted surface normal.
static func _impact_shape(velocity:Vector3,normal:Vector3,volume:float,jet:bool=false)->Vector3:
	var tangent:Vector3=velocity.slide(normal)
	var normal_speed:float=absf(velocity.dot(normal))
	var spread:float=clampf(0.85+0.11*normal_speed,0.85,1.5)
	var stretch:float=clampf(1.0+tangent.length()*(0.55 if jet else 0.32),1.0,4.0 if jet else 2.8)
	var diameter:float=POLY_SPREAD*sqrt(maxf(0.001,volume))*spread
	return Vector3(diameter/sqrt(stretch),1.0,diameter*sqrt(stretch))
static func _impact_basis(velocity:Vector3,normal:Vector3)->Basis:
	var forward:Vector3=velocity.slide(normal).normalized()
	if forward.length_squared()<0.001:
		forward=Vector3.FORWARD.slide(normal).normalized()
		if forward.length_squared()<0.001:forward=Vector3.RIGHT.slide(normal).normalized()
	return Basis(forward.cross(normal).normalized(),normal,-forward).orthonormalized()
func _pool_extent(d:Dictionary)->float:
	var shape:Vector3=d.get("shape",Vector3(POLY_SPREAD,1,POLY_SPREAD))
	return maxf(shape.x,shape.z)*0.49
func _stamp(at:Vector3,normal:Vector3,heading:Vector3,dragging:bool)->void:
	if drops.size()>=MAX:
		_evict_oldest()
	_ensure_poly_splats()
	var node:=_acquire();node.mesh=poly_splats[randi()%8];node.material_override=pool_material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.global_position=at+normal*0.004
	node.global_basis=_impact_basis(heading.rotated(normal,randf_range(-0.20,0.20)) if dragging else heading,normal)
	# Unequal width/length and a small lateral offset avoid repeated mirrored tracks.
	if dragging:node.global_position+=heading.normalized().cross(normal)*randf_range(-0.006,0.006)
	var shape:=Vector3(randf_range(0.012,0.023),1.0,randf_range(0.035,0.075)) if dragging else Vector3(0.035,1.0,0.065)
	node.scale=shape
	drops.append({"node":node,"v":Vector3.ZERO,"age":0.0,"landed":true,"poly":true,"volume":0.10 if dragging else 0.18,"normal":normal,"trail":true,"drag":dragging,"shape":shape})
func _tracks(dt:float)->void:
	if not poly or not enabled or not pools:tracks.clear();return
	track_clock+=dt
	if track_clock<0.15:return
	track_clock=0.0
	if pool_grid.is_empty() and tracks.is_empty():return
	var host:Variant=owner;var runtime:Variant=host.get("runtime");var agents:Variant=host.get("agents")
	if runtime==null or not agents is Dictionary:return
	var active:Dictionary={};var stamps:int=0
	for id in agents:
		var f:PackedFloat32Array=runtime.part_frames(id)
		if f.size()!=147:continue
		for part in [3,6]:
			if part==0 and not runtime.is_fallen(id):continue
			if runtime.is_severed(id,part) or not runtime.contact(id,part):continue
			var p:=Vector3(f[part*7],f[part*7+2],-f[part*7+1])
			var key:String=str(id)+":"+str(part);var tr:Dictionary=tracks.get(key,{"charge":0.0,"last":p})
			for d in _nearby_pools(p):
				if bool(d.get("retired",false)) or not is_instance_valid(d.node):continue
				var gap:Vector3=d.node.global_position-p;gap.y=0
				if gap.length()<_pool_extent(d)+0.025 and absf(d.node.global_position.y-p.y)<0.35:
					tr.charge=1.0;break
			var move:Vector3=p-Vector3(tr.last);move.y=0
			if float(tr.charge)>0.05 and move.length()>(0.15 if part==0 else 0.24) and stamps<8:
				var hit:=owner.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.10,p-Vector3.UP*0.4))
				if not hit.is_empty() and Vector3(hit.normal).y>0.65:
					_stamp(hit.position,hit.normal,move,part==0);stamps+=1
					tr.charge=float(tr.charge)*0.67;tr.last=p
			if float(tr.charge)>0.05:active[key]=tr
	tracks=active
# Reuse native contact and velocity queries; never infer impacts from camera motion.
func wound_impact(id:int,part:int,point:Vector3,direction:Vector3,strength:float)->void:
	if not poly or not enabled or wound_budget<=0:return
	for w in wounds:
		var node:Variant=w.body.get_ref()
		if not is_instance_valid(node) or int(node.get_meta("flow_actor",-1))!=id or int(node.get_meta("flow_index",-1))!=part:continue
		if float(w.get("impact_at",0.0))>contact_clock or strength<1.0:continue
		var count:int=mini(wound_budget,clampi(roundi(strength),1,6));wound_budget-=count
		w["impact_at"]=contact_clock+0.18
		emit(point,direction,count)
		break
func _wound_contacts(dt:float)->void:
	contact_clock+=dt
	if not poly or not enabled or wounds.is_empty():return
	var rt:Variant=owner.get("runtime");var agents:Variant=owner.get("agents")
	if rt==null or not agents is Dictionary:return
	var frames:Dictionary={};var motion:Dictionary={};var stamp_count:int=0
	for w in wounds:
		var node:Variant=w.body.get_ref()
		if not is_instance_valid(node):continue
		var id:int=int(node.get_meta("flow_actor",-1));var part:int=int(node.get_meta("flow_index",-1))
		if not agents.has(id) or part<0 or part>=21:continue
		if not frames.has(id):frames[id]=rt.part_frames(id);motion[id]=rt.part_motion(id)
		var f:PackedFloat32Array=frames[id];var m:PackedFloat32Array=motion[id]
		if f.size()!=147 or m.size()!=126:continue
		var velocity:=Vector3(m[part*6],m[part*6+2],-m[part*6+1]);var speed:float=velocity.length()
		var touching:bool=rt.contact(id,part)
		var pos:=Vector3(f[part*7],f[part*7+2],-f[part*7+1])
		var q:=Quaternion(Vector3.RIGHT,-PI*0.5)*Quaternion(f[part*7+3],f[part*7+4],f[part*7+5],f[part*7+6]).normalized()
		var point:Vector3=pos+q*Vector3(w.local)
		var prior:float=float(w.get("speed",0.0))
		if touching and (not bool(w.get("contact",false)) or prior-speed>1.5):
			wound_impact(id,part,point,Vector3.UP,maxf(prior-speed,prior*0.45))
		w["contact"]=touching;w["speed"]=speed
		# A supported torso must never smear from an unwounded or raised limb.
		if not pools or not touching or stamp_count>=2 or speed<0.22 or contact_clock<float(w.get("smear_at",0.0)):
			if not touching:w["last_stamp"]=Vector3.INF
			continue
		var hit:Dictionary=_ray(owner.get_world_3d().direct_space_state,point+Vector3.UP*0.025,point-Vector3.UP*0.065)
		if hit.is_empty() or Vector3(hit.normal).y<0.65 or point.distance_to(Vector3(hit.position))>0.075:
			w["last_stamp"]=Vector3.INF;continue
		var floor_point:Vector3=hit.position
		var last:Vector3=w.get("last_stamp",Vector3.INF)
		if not last.is_finite():w["last_stamp"]=floor_point;continue
		var move:Vector3=floor_point-last;move.y=0.0
		if move.length()>0.8:w["last_stamp"]=floor_point;continue
		if move.length()<float(w.get("smear_spacing",0.14)):continue
		_stamp(floor_point,hit.normal,move,true);stamp_count+=1
		w["last_stamp"]=floor_point;w["smear_spacing"]=randf_range(0.12,0.23);w["smear_at"]=contact_clock+randf_range(0.14,0.26)

func tick(dt:float)->void:
	perf.rays=0;perf.pool_candidates=0;perf.active_particles=0;perf.settled_particles=0
	phase+=1
	wound_budget=WOUND_FX_BUDGET
	_wound_contacts(dt)
	_drips(dt)
	surface_flow.tick(dt,_surface_drip,poly and enabled)
	if drops.is_empty():
		pool_grid.clear();_tracks(dt);return
	var space:PhysicsDirectSpaceState3D=owner.get_world_3d().direct_space_state
	# Grid entries change only when marks land, move, merge or are retired.
	for i in range(drops.size()-1,-1,-1):
		var d:Dictionary=drops[i]
		var node:MeshInstance3D=d["node"]
		d["age"]=float(d["age"])+dt
		if bool(d.get("mist",false)):
			if not enabled or violence_level!=1 or float(d.age)>0.28:
				_recycle(node);drops.remove_at(i);continue
			node.position+=Vector3(d.v)*dt
			node.scale=Vector3.ONE*lerpf(2.0,5.0,clampf(float(d.age)/0.28,0.0,1.0))
			continue
		var landed:bool=d["landed"]
		var life:float=(POLY_POOL_LIFE if bool(d.get("poly",false)) else POOL_LIFE) if landed and pools else LIFE
		if float(d["age"])>life or not enabled or (landed and not pools):
			d["retired"]=true;_unindex_pool(d);_recycle(node);drops.remove_at(i);continue
		if not landed:
			perf.active_particles=int(perf.active_particles)+1
			var step:float=dt+float(d.get("pending_dt",0.0))
			if bool(d.get("poly",false)) and not bool(d.get("jet",false)) and Vector3(d.v).length_squared()<9.0 and node.position.y>0.10 and posmod(phase+node.get_instance_id(),2)==0 and step<dt*1.5:
				d.pending_dt=step;continue
			d.pending_dt=0.0
			var v:Vector3=d["v"]+Vector3.DOWN*9.81*step
			var next:Vector3=node.position+v*step
			var hit:Dictionary=_ray(space,node.position,next)
			if not hit.is_empty() or next.y<=0.003:
				if not pools:
					_recycle(node);drops.remove_at(i);continue
				var at:Vector3=hit.get("position",Vector3(next.x,0.003,next.z))
				var normal:Vector3=hit.get("normal",Vector3.UP)
				if normal.length_squared()<0.0001:normal=Vector3.UP
				normal=normal.normalized()
				node.position=at+normal*0.003
				node.quaternion=Quaternion(Vector3.UP,normal)
				if bool(d.get("poly",false)):
					_ensure_poly_splats();node.mesh=poly_splats[i%8]
					d["normal"]=normal
					var shape:Vector3=_impact_shape(v,normal,float(d.volume),bool(d.get("jet",false)))
					d["shape"]=shape
					node.global_basis=_impact_basis(v,normal)
					node.scale=Vector3(shape.x*0.75,0.15,shape.z*0.75)
					# A directional impact deposits liquid slightly downstream.
					var downstream:Vector3=v.slide(normal).normalized()
					var shift:Vector3=downstream*shape.z*0.16
					if shift.length_squared()>0.0000001:
						var probe:Dictionary=_ray(space,at+shift+normal*0.02,at+shift-normal*0.025)
						if not probe.is_empty() and Vector3(probe.normal).dot(normal)>0.95:node.position=probe.position+normal*0.003
					if normal.y>0.65:
						for other in _nearby_pools(node.position):
							perf.pool_candidates=int(perf.pool_candidates)+1
							if bool(other.get("retired",false)) or other==d:continue
							var target:MeshInstance3D=other.node
							if not is_instance_valid(target) or Vector3(other.get("normal",Vector3.UP)).dot(normal)<0.95:continue
							var gap:Vector3=node.position-target.position
							if absf(gap.dot(normal))>0.008:continue
							var limit:float=(_pool_extent(other)+_pool_extent(d))*0.68
							if gap.length()>limit:continue
							var previous:float=float(other.volume);var incoming:float=float(d.volume)
							if previous+incoming>POLY_MAX_VOLUME:continue
							other.volume=previous+incoming
							var old_shape:Vector3=other.shape
							var growth:float=sqrt((previous+incoming)/maxf(previous,0.001))
							other.shape=Vector3(old_shape.x*growth,1.0,old_shape.z*growth)
							_move_pool(other,target.position.lerp(node.position,incoming/(previous+incoming)))
							other.age=minf(float(other.age),2.0);other["scale_dirty"]=true
							d["retired"]=true;_recycle(node);drops.remove_at(i);break
						if not node.visible:continue
				else:
					if splats.is_empty():
						for variant_index in range(8):splats.append(_pixel_splat(variant_index))
					node.mesh=splats[i%8]
				node.material_override=pool_material
				d["landed"]=true;d["v"]=Vector3.ZERO;d["age"]=0.0
				if bool(d.get("poly",false)) and normal.y>0.65:_index_pool(d)
			else:
				node.position=next;d["v"]=v
				if bool(d.get("jet",false)) and d.has("stream_length"):_jet_visual(d,v)
		else:
			perf.settled_particles=int(perf.settled_particles)+1
			if bool(d.get("poly",false)) and float(d.age)>=1.0 and life-float(d.age)>1.0 and not bool(d.get("scale_dirty",false)):continue
			d["scale_dirty"]=false
			if bool(d.get("poly",false)):
				var shape:Vector3=d.get("shape",Vector3(POLY_SPREAD,1,POLY_SPREAD))
				var settle:float=lerpf(0.75,1.0,smoothstep(0.0,0.24,float(d.age)))
				var fade:float=clampf(life-float(d.age),0.05,1.0)
				var target_scale:=Vector3(shape.x*settle*fade,0.15,shape.z*settle*fade)
				if not node.scale.is_equal_approx(target_scale):node.scale=target_scale
				if not bool(d.get("trail",false)):
					var normal:Vector3=d.get("normal",Vector3.UP)
					# Downhill movement projected along the contacted face, with a new
					# collision query before a mark can cross an edge.
					var downhill:Vector3=Vector3.DOWN-normal*Vector3.DOWN.dot(normal)
					if downhill.length_squared()>0.20 and float(d.age)<1.0:
						var next:Vector3=node.position+downhill*dt*0.08
						var surface:Dictionary=_ray(space,next+normal*0.025,next-normal*0.035)
						if not surface.is_empty():
							if normal.y>0.65:_move_pool(d,surface.position+normal*0.004)
							else:node.position=surface.position+normal*0.004
			else:
				var spread:=0.35+0.65*(1.0-pow(1.0-clampf((float(d["age"])-0.3)/1.2,0,1),2.0))
				var k:=SPLAT*spread*(0.35 if not pools else 1.0)*clampf(life-float(d["age"]),0.05,1)*sqrt(float(d.get("volume",1.0)))
				var scale_now:=Vector3(k,k,k)
				if node.scale!=scale_now:node.scale=scale_now
	_tracks(dt)
func clear()->void:
	for d in drops:_recycle(d["node"])
	surface_flow.clear()
	drops.clear();wounds.clear();tracks.clear();pool_grid.clear()

# Same 12-pixel stepped splat idea as Delirium's splat_mesh. The original
# deterministic organic profile and discrete depth levels are retained here.
func _pixel_splat(seed:int)->ArrayMesh:
	var rng:=RandomNumberGenerator.new();rng.seed=seed*2654435761+12345
	var n:=12
	var waves:Array[Vector3]=[];var spikes:Array[Vector3]=[]
	for k in range(3):waves.append(Vector3(2+k*2+floor(rng.randf()*2),0.08/(1+k*0.5)*(0.5+rng.randf()),rng.randf()*TAU))
	for k in range(3+rng.randi_range(0,3)):spikes.append(Vector3(rng.randf()*TAU,0.08+rng.randf()*0.15,0.12+rng.randf()*0.12))
	var depths:=PackedInt32Array();depths.resize(n*n)
	for y in range(n):
		for x in range(n):
			var c:Vector2=(Vector2(x,y)+Vector2.ONE*0.5)/n-Vector2.ONE*0.5
			var angle:=c.angle();var w:=0.0;var sp:=0.0
			for v in waves:w+=v.y*sin(v.x*angle+v.z)
			for v in spikes:sp+=v.y*exp(-pow(absf(wrapf(angle-v.x,-PI,PI))/v.z,2))
			if c.length()<minf(0.46,0.24*(1+w)+sp):depths[y*n+x]=4
	for level in range(1,4):
		var old:=depths.duplicate()
		for y in range(n):
			for x in range(n):
				if old[y*n+x]<=level:continue
				var neighbors: Array[Vector2i] = [
					Vector2i(1, 0), Vector2i(-1, 0),
					Vector2i(0, 1), Vector2i(0, -1)
				]
				for d in neighbors:
					var q: Vector2i = Vector2i(x, y) + d
					if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n or old[q.y*n+q.x] < level:
						depths[y*n+x] = level
						break
	var tool:=SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shades2: Array[Color]=[Color8(40,0,2),Color8(125,3,9),Color8(104,0,6),Color8(86,0,5)]
	for y in range(n):
		for x in range(n):
			var d:int=depths[y*n+x]
			if d==0:continue
			var a:=Vector3(float(x)/n-0.5,d*0.005,float(y)/n-0.5)
			var b:=a+Vector3(1.0/n,0,0);var c:=a+Vector3(1.0/n,0,1.0/n);var e:=a+Vector3(0,0,1.0/n)
			for v in [a,b,c,a,c,e]:tool.set_normal(Vector3.UP);tool.set_color(shades2[d-1]);tool.add_vertex(v)
	return tool.commit()
