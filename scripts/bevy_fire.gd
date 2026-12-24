extends RefCounted
## Port of Delirium room fire.rs: Y-up sources, original emission/lifetime equations.
const FlameShader=preload("res://assets/fire/flame.gdshader")
const SmokeShader=preload("res://assets/fire/smoke.gdshader")
const MAX_SOURCES=16
const VOXEL=0.07
const QUAD_UVS=[Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
const QUAD_INDICES=[0,1,2,0,2,3]
const CUBE_FACES=[[Vector3.UP,Vector3.RIGHT,Vector3.BACK,1.0],[-Vector3.UP,Vector3.RIGHT,Vector3.BACK,0.45],[Vector3.RIGHT,Vector3.BACK,Vector3.UP,0.8],[-Vector3.RIGHT,Vector3.BACK,Vector3.UP,0.8],[Vector3.BACK,Vector3.RIGHT,Vector3.UP,0.65],[-Vector3.BACK,Vector3.RIGHT,Vector3.UP,0.65]]
var host
var pits:Dictionary={}
var burning:Dictionary={}
var owed:Dictionary={}
var particles:Array=[]
var rng:=RandomNumberGenerator.new()
var next_id:=0
var damage_per_second:=25.0
var duration:=6.0
var radius:=1.2
var smoke:=true
var voxel:=true
var spills:Array=[]
var spill_debt:=0.0
var flame_mesh:MeshInstance3D
var smoke_mesh:MeshInstance3D
var flame_mat:ShaderMaterial
var smoke_mat:ShaderMaterial
var clock:=0.0
var last_render:=-1.0
var scan:=0.0
var sources:Array=[]
func _init(studio)->void:
	host=studio
	rng.seed=2654435769
	flame_mat=ShaderMaterial.new();flame_mat.shader=FlameShader
	smoke_mat=ShaderMaterial.new();smoke_mat.shader=SmokeShader;smoke_mat.render_priority=1
	flame_mesh=_mesh(flame_mat);smoke_mesh=_mesh(smoke_mat)
func _mesh(mat:ShaderMaterial)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(n);n.hide();return n
func add(at:Vector3)->void:
	if pits.size()>=MAX_SOURCES:host._set_status("Fire source limit reached");return
	var n:=OmniLight3D.new();n.light_color=Color(1.0,0.40,0.09);n.light_energy=1.1;n.omni_range=3.0;n.shadow_enabled=false
	host.add_child(n);n.position=at+Vector3.UP*0.4
	pits[next_id]={"at":at,"r":radius,"light":n,"age":0.0};next_id+=1
func active(id:int)->bool:return burning.has(id)
func _prepare(id:int)->void:
	host._gta_task_cancel(id);host._release_taxi_hold(id)
	if host.sandbox!=null:
		var brain=host.sandbox.brain
		brain.finish(id);brain._stop_learned(id)
		for other in brain.actions.keys():
			if int(brain.actions[other].get("target",-1))==id:brain.finish(other)
		host.sandbox.pending.erase(id)
	if host.awareness_controller!=null:host.awareness_controller.interrupt(id)
	host._release_native_authority(id);host.recovery.interrupt_action(id);host.recovery.cancel(id)
	host._clear_native_follow(id);host.runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0);host.freefall_actors.erase(id)
	host.runtime.walk(id,0.0,0.0,host.yaw);host.runtime.animated(id,0)
func ignite(id:int,already_native:bool=false)->void:
	if not host.agents.has(id) or burning.has(id) or host.runtime.is_dead(id) or host.recovery.frozen.has(id):return
	_prepare(id)
	var hp:float=float(host.agents[id]["health"])
	if not already_native or not host.runtime.is_burning(id):
		if host.runtime.start_fire(id,hp)<0:return
	burning[id]={"left":duration,"damage_clock":0.0}
	if host.sandbox!=null:
		var brain=host.sandbox.brain
		brain.voice.speak(id,"pain",4);brain.remember(id,"Caught fire",-1,"fear",1.0,host.runtime.center(id))
		if host.sandbox.brains.has(id):
			var b:Dictionary=host.sandbox.brains[id];b["fear"]=1.0;b["state"]="Burning";b["pain_until"]=brain.time+duration
func extinguish(id:int,steam:bool=true)->void:
	if not host.agents.has(id):burning.erase(id);return
	if not active(id) and not host.runtime.is_burning(id):return
	host.runtime.update_fire(id,0,float(host.agents[id]["health"]));burning.erase(id)
	if steam:
		var at:Vector3=host.runtime.center(id)
		for i in range(6):_particle(at,Vector3(rng.randf_range(-0.3,0.3),rng.randf_range(0.5,1.2),rng.randf_range(-0.3,0.3)),rng.randf_range(1.2,2.2),rng.randf_range(0.15,0.3),1.5,1.0)
func forget(id:int)->void:burning.erase(id)
func clear()->void:
	for id in burning.keys():extinguish(id,false)
	for pit in pits.values():
		if is_instance_valid(pit["light"]):pit["light"].queue_free()
	pits.clear();spills.clear();spill_debt=0.0;particles.clear();owed.clear();sources.clear();flame_mesh.hide();smoke_mesh.hide()
func _point(f:PackedFloat32Array,i:int)->Vector3:return Vector3(f[i*7],f[i*7+2],-f[i*7+1])
func gameplay(dt:float)->void:
	scan+=dt
	var check:bool=scan>=0.1
	if check:scan=0.0
	for id in host.agents.keys():
		if host.runtime.is_burning(id) and not active(id) and not host.runtime.is_dead(id):ignite(id,true)
		if check and not pits.is_empty() and not host.runtime.is_dead(id):
			var f:PackedFloat32Array=host.runtime.part_frames(id)
			if f.size()==147:
				for pit in pits.values():
					var at:Vector3=pit["at"]
					var hit:=false
					for k in range(21):
						var p:=_point(f,k);var d:=p-at
						if Vector2(d.x,d.z).length()<float(pit["r"])*1.25 and d.y>=-0.15 and d.y<1.0:hit=true;break
					if hit:
						if active(id):burning[id]["left"]=duration
						else:ignite(id)
						break
		if not active(id):continue
		var b:Dictionary=burning[id];b["left"]=float(b["left"])-dt;b["damage_clock"]=float(b["damage_clock"])+dt
		if not host.runtime.is_burning(id):burning.erase(id);continue
		if float(b["left"])<=0.0:extinguish(id,false);continue
		if float(b["damage_clock"])>=0.5:
			var unlimited:bool=host.infinite_health and (host.sandbox==null or not host.sandbox.brain.physical(id))
			var hp:float=200.0 if unlimited else maxf(0.0,float(host.agents[id]["health"])-damage_per_second*float(b["damage_clock"]))
			b["damage_clock"]=0.0;host.agents[id]["health"]=hp
			host.runtime.update_fire(id,1,hp)
			if hp<=0.0:host.runtime.set_dead(id,1)
	# Native SDK handles actor-to-actor contact ignition; world sources are handled above.
func _particle(at:Vector3,v:Vector3,life:float,size:float,kind:float,k:float)->void:
	particles.append({"at":at,"v":v,"age":0.0,"life":life,"size":size,"seed":rng.randf(),"kind":kind,"k":k})
func _source(key:String,at:Vector3,r:float,k:float)->void:sources.append({"key":key,"at":at,"r":r,"k":k})
func step(dt:float)->void:
	sources.clear();clock+=dt
	for id in pits.keys():
		var p:Dictionary=pits[id];p["age"]=float(p["age"])+dt
		if float(p["age"])>=8.0:
			if is_instance_valid(p["light"]):p["light"].queue_free()
			pits.erase(id);continue
		var k:float=clampf((8.0-float(p["age"]))/2.0,0.0,1.0)
		_source("pit%d"%id,p["at"],p["r"],k)
		if is_instance_valid(p["light"]):p["light"].light_energy=(1.0+0.3*sin(clock*19.0+id))*k
	var live_spills:Array=[]
	for spill in spills:
		spill["age"]=float(spill["age"])+dt
		if float(spill["age"])<3.0:
			_source("spill%d"%int(spill["id"]),spill["at"],0.1,0.6*(1.0-float(spill["age"])/3.0));live_spills.append(spill)
	spills=live_spills
	spill_debt+=dt*3.0*burning.size()
	while spill_debt>=1.0 and not burning.is_empty():
		spill_debt-=1.0
		var actor:int=burning.keys()[rng.randi_range(0,burning.size()-1)]
		if not host.agents.has(actor):continue
		var frames:PackedFloat32Array=host.runtime.part_frames(actor)
		if frames.size()!=147:continue
		var point:Vector3=_point(frames,rng.randi_range(0,20))
		var low:float=INF
		for k in range(21):low=minf(low,_point(frames,k).y)
		point.y=low-0.05;point+=Vector3(rng.randf_range(-0.25,0.25),0,rng.randf_range(-0.25,0.25))
		spills.append({"at":point,"age":0.0,"id":next_id});next_id+=1
	if burning.is_empty():spill_debt=0.0
	for id in burning:
		if not host.agents.has(id):continue
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		if f.size()!=147:continue
		var actor_rig:Array=host.agents[id].get("rig",host.rig)
		var intensity:float=0.7*minf(float(burning[id]["left"])/2.0,1.0)
		for k in range(21):
			if not host.runtime.is_severed(id,k):
				var r:float=0.12*float(actor_rig[k]["radius"])/maxf(float(host.rig[k]["radius"]),0.001)
				_source("h%d_%d"%[id,k],_point(f,k),r,intensity)
	var live:Dictionary={}
	for s in sources:
		var key:String=s["key"];var r:float=s["r"];var k:float=s["k"];var at:Vector3=s["at"]
		var debt:float=float(owed.get(key,0.0))+(12.0+40.0*r*r)*(5.0 if voxel else 1.0)*k*dt
		while debt>=1.0:
			debt-=1.0
			var a:float=rng.randf()*TAU;var d:float=r*sqrt(rng.randf());var p:Vector3=at+Vector3(cos(a)*d,-0.03,sin(a)*d)
			var size:float=(0.18+0.35*minf(r,1.0))*(1.0-0.6*d/maxf(r,0.001))*rng.randf_range(0.6,1.3)*(0.5+0.5*k)
			_particle(p,Vector3(rng.randf_range(-0.15,0.15),rng.randf_range(0.8,1.4),rng.randf_range(-0.15,0.15)),rng.randf_range(0.45,0.85),size,0.0,k)
			if rng.randf()<0.1:_particle(p+Vector3.UP*size*0.5,Vector3(rng.randf_range(-0.5,0.5),rng.randf_range(1.5,3.0),rng.randf_range(-0.5,0.5)),rng.randf_range(1.0,2.0),0.03,0.5,1.0)
			if smoke and rng.randf()<0.12:_particle(p+Vector3.UP*size*1.2,Vector3(rng.randf_range(-0.1,0.1),rng.randf_range(0.6,1.0),rng.randf_range(-0.1,0.1)),rng.randf_range(2.5,4.0),size*1.2,1.0,k)
		live[key]=debt
	owed=live
	var limit:int=(750 if voxel else 1000) if OS.has_feature("mobile") else 4000
	var kept:Array=[]
	for p in particles:
		p["age"]=float(p["age"])+dt
		if float(p["age"])>=float(p["life"]):continue
		if float(p["kind"])==0.5:p["v"]=(p["v"]+Vector3(rng.randf_range(-1.0,1.0),rng.randf_range(-0.3,0.6),rng.randf_range(-1.0,1.0))*4.0*dt)*(1.0-0.6*dt)
		p["at"]+=p["v"]*dt;kept.append(p)
	particles=kept if kept.size()<=limit else kept.slice(kept.size()-limit)
func _quad(mesh:SurfaceTool,at:Vector3,x:Vector3,y:Vector3,w:float,h:float,c:Color,shade:float=-1.0)->void:
	for i in QUAD_INDICES:
		var uv:Vector2=QUAD_UVS[i];mesh.set_color(c);mesh.set_uv(uv if shade<0.0 else Vector2(shade,0.0));mesh.add_vertex(at+x*(uv.x-0.5)*w+y*uv.y*h)
func _cube(mesh:SurfaceTool,at:Vector3,s:float,c:Color)->void:
	for face in CUBE_FACES:
		var n:Vector3=face[0];var x:Vector3=face[1];var y:Vector3=face[2];_quad(mesh,at+n*s*0.5-y*s*0.5,x,y,s,s,c,face[3])
func render()->void:
	if host.cam==null:return
	if particles.is_empty() and sources.is_empty():
		flame_mesh.hide();smoke_mesh.hide();return
	if OS.has_feature("mobile") and clock-last_render<0.032:return
	last_render=clock
	var f:=SurfaceTool.new();f.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m:=SurfaceTool.new();m.begin(Mesh.PRIMITIVE_TRIANGLES)
	var eye:Vector3=host.cam.global_position;var right:Vector3=host.cam.global_basis.x;var up:Vector3=host.cam.global_basis.y
	var nf:=0;var ns:=0
	flame_mat.set_shader_parameter("voxel",voxel)
	if not voxel:
		for j in range(sources.size()):
			var s:Dictionary=sources[j];var r:float=s["r"];var k:float=s["k"];var at:Vector3=s["at"]
			var side:=Vector3.UP.cross(eye-at).normalized()
			if side.length_squared()<0.01:side=right
			var count:int=mini(1+int(r*2.5),5)
			for i in range(count):
				var off:float=((i+0.5)/count*2.0-1.0)*r*0.75;var w:float=(2.0*r/count*1.8+0.3)*(0.6+0.4*k)*(1.0-0.35*absf(off)/maxf(r,0.001))
				_quad(f,at+side*off-Vector3.UP*0.03,side,Vector3.UP,w,w*1.4,Color(0.0,fposmod(j*0.137+i*0.311,1.0),0.25/1.5,k));nf+=1
	# Back-to-front smoke ordering, additive flame order is immaterial.
	var sorted:Array=particles.duplicate()
	# Preserve the exact comparator and ordering, calculate the distance once.
	for p in sorted:p["_render_distance_squared"]=eye.distance_squared_to(p["at"])
	sorted.sort_custom(func(a,b):return float(a["_render_distance_squared"])>float(b["_render_distance_squared"]))
	for p in sorted:
		var t:float=float(p["age"])/float(p["life"]);var kind:float=p["kind"];var s:float=p["size"];var at:Vector3=p["at"];var c:=Color(t,p["seed"],kind/1.5,p["k"])
		if kind>=1.0:
			s*=1.0+2.5*t;_quad(m,at-up*s*0.5,right,up,s,s,c);ns+=1
		elif voxel:
			var sz:float=maxf(1.0,roundf(s*0.8*(1.0-t)/VOXEL))*VOXEL if kind<0.1 else VOXEL*0.5
			_cube(f,at.snapped(Vector3.ONE*VOXEL)+Vector3.UP*sz*0.5,sz,c);nf+=1
		elif kind<0.1:
			s*=sqrt(1.0-t)*minf(t/0.08,1.0);var side:=Vector3.UP.cross(eye-at).normalized()
			if side.length_squared()<0.01:side=right
			_quad(f,at,side,Vector3.UP,s,s*1.9,c);nf+=1
		else:_quad(f,at-up*s*0.5,right,up,s,s,c);nf+=1
	flame_mesh.visible=nf>0;smoke_mesh.visible=ns>0
	if nf>0:flame_mesh.mesh=f.commit()
	if ns>0:smoke_mesh.mesh=m.commit()
