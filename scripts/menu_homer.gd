extends Node3D
## Fred on one normal Average native actor. No HomerBrain, animation bank or gameplay AI.
const WaveMotion=preload("res://scripts/homer_wave.gd")
const Face=preload("res://scripts/face.gd")
const FredSkin=preload("res://scripts/fred_skin.gd")
const ModernFred=preload("res://scripts/modern_fred.gd")
var lan=null
var modern_profile
var santa_hat: Node3D
var modern_actor:Dictionary={}
const ZUP=Quaternion(Vector3.RIGHT,-PI/2.0)
var runtime
var actor:int=-1
var native_failed:bool=false
var home:=Vector3.ZERO
var home_heading:float=0.0
var active:bool=false
var return_home:bool=false
var wave_pending:bool=true
var wave_active:bool=false
var wave_time:float=0.0
var settle:float=0.0
var rise_retry:float=0.0
var balance_retry:float=0.0
var turn_retry:float=0.0
var click_cooldown:float=0.0
var pending_ray:Dictionary={}
var rig:Array=[]
var parts:Array[MeshInstance3D]=[]
var features:Array[MeshInstance3D]=[]
var face=Face.new()
var fred_visual:bool=false
var env:Environment
var key:DirectionalLight3D
var fill:DirectionalLight3D
var floor_mat:StandardMaterial3D
var floor_node:MeshInstance3D
var studio_body_material:ShaderMaterial
var studio_ao_material:ShaderMaterial
var blob:MeshInstance3D
var config
var camera:Camera3D
var clock:float=0.0
var wave_enabled:bool=true
var accumulator:float=0.0
func setup(settings,native_runtime,definition:Array,skin=null)->void:
	add_to_group("studio_menu_managed")
	config=settings
	runtime=native_runtime
	rig=definition.duplicate(true)
	if rig.size()!=21:
		var source:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/homer-gta1040.json"))
		if not source is Dictionary:return
		rig=source.get("build",[])
	if rig.size()!=21:return
	env=Environment.new();var world_env:=WorldEnvironment.new();world_env.environment=env;add_child(world_env)
	key=DirectionalLight3D.new();add_child(key)
	fill=DirectionalLight3D.new();add_child(fill)
	floor_mat=StandardMaterial3D.new()
	var floor_mesh:=BoxMesh.new();floor_mesh.size=Vector3(100,0.3,100)
	floor_node=MeshInstance3D.new();floor_node.mesh=floor_mesh;floor_node.position.y=-0.15;floor_node.material_override=floor_mat;add_child(floor_node)
	floor_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow:=PlaneMesh.new();shadow.size=Vector2(1.0,0.75)
	var shadow_mat:=StandardMaterial3D.new();shadow_mat.albedo_texture=preload("res://assets/showcase/contact.png");shadow_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;shadow_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;shadow_mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	blob=MeshInstance3D.new();blob.mesh=shadow;blob.material_override=shadow_mat;blob.position=Vector3(0,0.012,0);blob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(blob)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.9;camera.position=Vector3(0.4,1.32,4.4);add_child(camera);camera.look_at(Vector3(0,0.96,0));camera.current=true
	if skin==null:skin=FredSkin.new(null)
	modern_profile=ModernFred.new(self)
	var modern_ready:bool=modern_profile.ready_meshes()
	if modern_ready:skin=modern_profile
	fred_visual=skin.ready_meshes()
	for i in range(rig.size()):
		var p:Dictionary=rig[i];var m:=MeshInstance3D.new()
		if fred_visual:m.mesh=skin.mesh_for(i,p)
		elif p.get("boxed")!=null:
			var box:=BoxMesh.new();var h:Array=p.boxed;box.size=Vector3(h[0],h[1],h[2])*2.0;m.mesh=box
		else:
			var cap:=CapsuleMesh.new();cap.radius=float(p.radius);cap.height=2.0*(float(p.half)+cap.radius);cap.radial_segments=24;cap.rings=12;m.mesh=cap
		var mat:=StandardMaterial3D.new();var part_name:String=p.name
		mat.albedo_color=FredSkin.NEUTRAL if fred_visual else Color(0.85,0.30,0.25) if part_name.begins_with("Char_L_") else Color(0.30,0.45,0.90) if part_name.begins_with("Char_R_") else Color(0.72,0.72,0.74)
		m.material_override=mat;add_child(m);parts.append(m)
		var r:Array=p.frame.rot;var at:Array=p.frame.pos
		m.transform=Transform3D(Basis(ZUP*Quaternion(r[0],r[1],r[2],r[3]).normalized()),Vector3(at[0],at[2],-at[1]))
	if fred_visual:features=skin.attach_eyes(parts[12],rig[12])
	else:features=face.create(self);face.brows=false
	if modern_ready:
		modern_actor={"nodes":parts,"rig":rig,"face":features}
		modern_profile.fit(modern_actor)
	refresh()
	home_heading=atan2(-camera.position.x,-camera.position.z)
	if runtime!=null:
		var left:Array=rig[1].frame.pos;var right:Array=rig[4].frame.pos
		var rest_heading:float=atan2(float(right[1])-float(left[1]),float(right[0])-float(left[0]))
		if modern_ready:
			actor=modern_profile.spawn_native(Vector3(0,0.015,0),"Average",PackedFloat32Array(),modern_actor)
		if actor<0:actor=int(runtime.spawn(Vector3(0,0.015,0),wrapf(home_heading-rest_heading,-PI,PI)))
		if actor>=0:
			runtime.reaction_flags(actor,0)
			runtime.muscle_strength(actor,1.0)
			home=_flat(runtime.center(actor))
			return_home=true
			_render_native()
		else:push_warning("Menu native spawn failed: "+str(runtime.last_error()))
	# Unsupported native platform: honest static rig, never substitute clip playback.
	if actor<0:_render_face()
	set_menu_active(false)
func frame_preview(aspect:float)->void:
	if camera==null:return
	camera.h_offset=camera.size*aspect*0.265;camera.v_offset=0.35
func refresh()->void:
	_update_santa_hat()
	if env==null:return
	config.lighting(env,key,fill,floor_mat)
	for node in parts:config.material(node.material_override)
	if config.is_soft_studio():
		if studio_body_material==null:
			studio_body_material=ShaderMaterial.new();studio_body_material.shader=preload("res://assets/showcase/soft_studio_overhead.gdshader")
			studio_ao_material=ShaderMaterial.new();studio_ao_material.shader=preload("res://assets/showcase/studio_receiver_ao.gdshader")
		for node in parts:node.material_overlay=studio_body_material
		for node in features:
			if is_instance_valid(node):node.material_overlay=studio_body_material
		floor_node.material_overlay=studio_ao_material if bool(config.graphics_value("ssao")) else null
		config.configure_studio_ao(studio_ao_material)
	else:
		for node in parts:node.material_overlay=null
		for node in features:
			if is_instance_valid(node):node.material_overlay=null
		floor_node.material_overlay=null
	blob.visible=bool(config.graphics_value("contact")) and bool(config.graphics_value("shadows")) and not config.is_soft_studio()
	blob.material_override.albedo_color=Color(1,1,1,float(config.graphics_value("contact_opacity")))
	var previous:bool=wave_enabled
	wave_enabled=bool(config.values.homer_animation)
	if wave_enabled and not previous:wave_pending=true
	if not wave_enabled:
		_stop_wave();wave_pending=false
func native_available()->bool:
	return runtime!=null and actor>=0 and not native_failed
func set_menu_active(on:bool)->void:
	active=on
	accumulator=0.0;pending_ray.clear()
	set_physics_process(on and native_available())
func _flat(v:Vector3)->Vector3:return Vector3(v.x,0.0,v.z)
func _p(f:PackedFloat32Array,i:int)->Vector3:return Vector3(f[i*7],f[i*7+2],-f[i*7+1])
func _heading(f:PackedFloat32Array)->float:
	var side:Vector3=_p(f,4)-_p(f,1)
	return atan2(-side.z,side.x)
func interact(pixel:Vector2)->void:
	if not active or not native_available() or click_cooldown>0.0 or not pending_ray.is_empty():return
	pending_ray={"origin":camera.project_ray_origin(pixel),"direction":camera.project_ray_normal(pixel)}
func _stop_wave()->void:
	if wave_active and native_available():runtime.message(actor,"pointArm start=false")
	wave_active=false;wave_time=0.0
func _handle_push()->void:
	if pending_ray.is_empty():return
	var origin:Vector3=pending_ray.origin;var direction:Vector3=pending_ray.direction
	pending_ray.clear()
	var hit:PackedFloat32Array=runtime.ray_pick(actor,origin,origin+direction*12.0)
	if hit.size()!=4 or click_cooldown>0.0:return
	# Push on the actual clicked body part. No selection of an arbitrary torso point.
	var at:=Vector3(hit[1],hit[2],hit[3]);var dir:Vector3=_flat(direction).normalized()
	if dir.length_squared()<0.01:return
	var offset:Vector3=_flat(runtime.center(actor))-home
	if offset.length()>0.85 and dir.dot(offset)>0.0:return
	# Physical impulse, capped to keep the presentation area usable. Touch/mouse duplicates debounce.
	var impulse:Vector3=(dir+Vector3.DOWN*0.08).normalized()*24.0
	_stop_wave();wave_pending=false
	runtime.walk(actor,0.0,0.0,home_heading)
	runtime.message(actor,"bodyBalance useBodyTurn=false")
	if runtime.impulse(actor,int(hit[0]),at,impulse)>=0:
		click_cooldown=0.32;return_home=true;settle=0.0
func _control(dt:float,f:PackedFloat32Array)->void:
	var center:Vector3=runtime.center(actor)
	var flat_velocity:Vector3=_flat(runtime.velocity(actor))
	var up:Vector3=(_p(f,12)-_p(f,0)).normalized()
	var supported:bool=runtime.contact(actor,3) or runtime.contact(actor,6)
	var stable:bool=supported and up.y>0.80 and not runtime.is_fallen(actor)
	var balancing:bool=runtime.is_balancing(actor)
	if not stable or not balancing:
		if wave_active:wave_pending=wave_enabled
		_stop_wave()
		runtime.walk(actor,0.0,0.0,home_heading)
		settle=0.0
		# Only native muscle recovery, never animated get-up or a teleport.
		if stable and not balancing and balance_retry<=0.0:
			runtime.message(actor,"bodyBalance start=true");balance_retry=1.0
		elif up.y<0.55 and rise_retry<=0.0 and runtime.is_resting(actor) and runtime.should_get_up(actor,0.9):
			runtime.task(actor,"rise");rise_retry=4.0;return_home=true
		return
	var error:Vector3=home-_flat(center)
	if error.length()>0.26:return_home=true
	if return_home:
		_stop_wave()
		if click_cooldown>0.0 or flat_velocity.length()>1.10:
			runtime.walk(actor,0.0,0.0,home_heading);settle=0.0;return
		if error.length()>0.14:
			# Slow approach, braking by removing the native stick before reaching home.
			var aim:Vector3=error-flat_velocity*0.22
			if aim.dot(error)<=0.0:runtime.walk(actor,0.0,0.0,home_heading);return
			var heading:float=atan2(-aim.x,-aim.z)
			var turn:float=absf(wrapf(heading-_heading(f),-PI,PI))
			var amount:float=clampf(aim.length()*1.0,0.13,0.55)
			if turn>0.75:amount=maxf(0.12,amount*0.55)
			runtime.walk(actor,0.0,amount,heading);settle=0.0;return
		runtime.walk(actor,0.0,0.0,home_heading)
		if flat_velocity.length()<0.20:settle+=dt
		else:settle=0.0
		if settle<0.30:return
		# Face the original camera direction with the same native body-turn message as in gameplay.
		if absf(wrapf(home_heading-_heading(f),-PI,PI))>0.30:
			if turn_retry<=0.0:
				var at:Vector3=center+Vector3(-sin(home_heading),0,-cos(home_heading))*2.0
				runtime.message(actor,"bodyBalance useBodyTurn=true bodyTurnTimeout=0.45 useHeadLook=true headLookPos="+WaveMotion.native_vector(at));turn_retry=0.18
			return
		runtime.message(actor,"bodyBalance useBodyTurn=false useHeadLook=false headLookPos=0,0,0 headLookInstanceIndex=-1")
		return_home=false;wave_pending=wave_enabled;settle=0.0
	if wave_active and flat_velocity.length()>=0.25:
		_stop_wave();wave_pending=wave_enabled
	if wave_enabled and (wave_pending or wave_active) and flat_velocity.length()<0.25:
		wave_time+=dt
		if wave_time>=1.7:
			_stop_wave();wave_pending=false;return
		var direction:=Vector3(-sin(_heading(f)),0,-cos(_heading(f)))
		var at:Vector3=WaveMotion.target(_p(f,10),direction,wave_time)
		if runtime.message(actor,WaveMotion.point_message(at,false,not wave_active))>=0:
			wave_active=true;wave_pending=false
		else:
			_stop_wave();wave_pending=false
func _physics_process(delta:float)->void:
	if not active or not native_available():return
	accumulator=minf(accumulator+delta,3.0/60.0)
	while accumulator>=1.0/60.0-0.00001:
		var dt:float=1.0/60.0
		clock+=dt;click_cooldown=maxf(0.0,click_cooldown-dt);rise_retry=maxf(0.0,rise_retry-dt);balance_retry=maxf(0.0,balance_retry-dt);turn_retry=maxf(0.0,turn_retry-dt)
		var f:PackedFloat32Array=runtime.part_frames(actor)
		if f.size()!=147:_stop_wave();native_failed=true;set_physics_process(false);return
		_handle_push();_control(dt,f)
		runtime.network_enable(actor,1)
		runtime.network_lock(actor,int(wave_active))
		if runtime.step()<0:
			push_warning("Menu native step failed: "+str(runtime.last_error()));native_failed=true;set_physics_process(false);return
		accumulator-=dt
	_render_native()
func _render_native()->void:
	var f:PackedFloat32Array=runtime.part_frames(actor)
	if f.size()!=147:return
	for i in range(21):
		var j:int=i*7;var q:=Quaternion(f[j+3],f[j+4],f[j+5],f[j+6]).normalized()
		parts[i].transform=Transform3D(Basis(ZUP*q),_p(f,i))
	if not modern_actor.is_empty():modern_profile.pose(modern_actor,actor)
	var center:Vector3=parts[0].position
	blob.position=Vector3(center.x,0.012,center.z)
	_render_face()
func _render_face()->void:
	if parts.size()!=21 or fred_visual:return
	face.update(features,parts[12].transform,rig[12],float(rig[12].radius),Vector3.ZERO,false,clock,0.0,Vector3.ZERO,false,0.0,Vector4(0,0,0,0.25))

func _update_santa_hat()->void:
	if parts.size() != 21: return
	if not is_instance_valid(santa_hat):
		santa_hat = Node3D.new()
		parts[12].add_child(santa_hat)
		var bounds: AABB = parts[12].mesh.get_aabb()
		var r: float = maxf(bounds.size.x,bounds.size.z)*0.57
		santa_hat.position = Vector3(bounds.get_center().x,bounds.end.y-r*0.10,bounds.get_center().z)
		var cone := CylinderMesh.new()
		cone.bottom_radius = r
		cone.top_radius = r*0.04
		cone.height = r*1.9
		_hat_piece(cone,Color(0.85,0.035,0.06),Vector3.UP*r*0.95)
		var brim := CylinderMesh.new()
		brim.top_radius = r*1.08
		brim.bottom_radius = r*1.08
		brim.height = r*0.28
		_hat_piece(brim,Color.WHITE,Vector3.ZERO)
		var pom := SphereMesh.new()
		pom.radius = r*0.23
		pom.height = r*0.46
		_hat_piece(pom,Color.WHITE,Vector3.UP*r*1.9)
	santa_hat.visible = bool(config.values.get("christmas_theme",true))
func _hat_piece(mesh: Mesh, color: Color, at: Vector3)->void:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	piece.material_override = mat
	santa_hat.add_child(piece)
	piece.position = at
