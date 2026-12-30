extends Node3D

const SURFACE:=1.55
const CYCLE:=1200.0
var host
var sun:DirectionalLight3D
var env:Environment
var saved:Array
var sky_mat:=ShaderMaterial.new()
var ripple:=ShaderMaterial.new()
var lake:MeshInstance3D
var still:Material
var wet:Dictionary={}
var clock:=0.0
var map_sky:Sky
var last_contact:=-10.0
var last_splash:=Vector2.ZERO
var mirror:SubViewport
var eye:Camera3D

func setup(h,plane,level):
	host=h
	set_physics_process(false)
	sun=h.key_light
	env=h.environment
	saved=[env.sky,env.background_mode,sun.rotation,sun.light_color,sun.light_energy,env.ambient_light_color,env.ambient_light_energy]
	var cloud:=NoiseTexture2D.new()
	var noise:=FastNoiseLite.new()
	noise.frequency=.012
	noise.fractal_octaves=5
	cloud.noise=noise
	cloud.seamless=true
	sky_mat.shader=load("res://scripts/vale_sky.gdshader")
	sky_mat.set_shader_parameter("clouds",cloud)
	var sky:=Sky.new()
	map_sky=sky
	sky.sky_material=sky_mat
	sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size=Sky.RADIANCE_SIZE_64
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	lake=plane
	lake.add_to_group("map_authored")
	still=plane.material_override
	ripple.shader=load("res://scripts/vale_water.gdshader")
	var volume:=Area3D.new()
	volume.collision_mask=0x7fffffff
	volume.collision_layer=0
	var box:=BoxShape3D.new()
	box.size=Vector3(20,1.6,23)
	var shape:=CollisionShape3D.new()
	shape.shape=box
	volume.add_child(shape)
	add_child(volume)
	volume.position=Vector3(37,.75,24)
	volume.body_entered.connect(_enter)
	volume.body_exited.connect(_leave)
	if h.stage=="Morning Vale":_garden(level)
	if h.stage=="Morning Vale":_gallery()
	_process(0)

func _gallery():
	mirror=SubViewport.new()
	mirror.size=Vector2i(512,256)
	mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(mirror)
	eye=Camera3D.new()
	eye.cull_mask=1
	mirror.add_child(eye)
	var panel:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(6,3)
	panel.mesh=quad
	panel.layers=2
	panel.position=Vector3(-49.69,1.85,1)
	panel.rotation.y=PI/2
	var glass:=StandardMaterial3D.new()
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture=mirror.get_texture()
	glass.uv1_scale.x=-1
	glass.uv1_offset.x=1
	panel.material_override=glass
	add_child(panel)

func _garden(level):
	var wood=level.material("brick",1.1)
	var trim=level.material("concrete",.42)
	var rng:=RandomNumberGenerator.new()
	rng.seed=713
	var crown:=SphereMesh.new()
	crown.radial_segments=12
	crown.rings=6
	for i in 15:
		var x:float=-46+i*4.4 if i<9 else 13.5
		var z:float=31.0 if i<9 else -10+(i-9)*4.3
		var height:=rng.randf_range(2.8,4.4)
		level.solid(x,height*.5,z,.38,height,.38,wood)
		for j in 4:
			var leaf:=MeshInstance3D.new()
			leaf.mesh=crown
			leaf.material_override=host._material(Color("608444").lerp(Color("aac660"),j*.21))
			leaf.position=Vector3(x+cos(j*2.1),height+j*.46,z+sin(j*2.1))
			leaf.scale=Vector3(3.8,2.5,3.6)
			add_child(leaf)
	for i in 6:
		var x:float=-44+4*i
		for z in [35,40]:level.solid(x,2,z,.42,4,.42,trim)
		level.solid(x,4.1,37.5,.55,.32,6.4,wood)
	for z in [35,36.25,37.5,38.75,40]:level.solid(-34,4.38,z,21,.24,.25,trim)
	level.label_at("MORNING VALE",Vector3(-34,3.55,40.3),0)
	for x in [-41,-34,-27]:
		level.solid(x,.24,36,3,.48,.72,trim)
		level.solid(x,.8,35.7,3,.65,.14,wood)

func _enter(body):
	if not (body is RigidBody3D or body==host.direct_sandbox.player):return
	wet[body]=true
	if body==host.direct_sandbox.player:body.water_level=SURFACE
	set_physics_process(true)
	_splash(body)

func _splash(body):
	var p:Vector3=body.global_position
	last_splash=Vector2(p.x-37,p.z-24)
	last_contact=clock

func _leave(body):
	if is_instance_valid(body) and body==host.direct_sandbox.player:body.water_level=-INF
	if wet.erase(body) and is_instance_valid(body):_splash(body)
	if wet.is_empty():set_physics_process(false)

func _physics_process(dt):
	for body in wet.keys():
		if not is_instance_valid(body):
			wet.erase(body)
			continue
		var depth:float=SURFACE-body.global_position.y
		if body is RigidBody3D:
			if body.freeze or body.sleeping:continue
			var v:Vector3=body.linear_velocity
			var immersion:=clampf(.5+depth*2,0,1)
			body.apply_central_force(body.mass*immersion*(Vector3.UP*18.5-v*3.5))
			body.angular_velocity*=exp(-dt*immersion*2)
			if v.length()>.5 and clock-last_contact>.68:_splash(body)
		elif not body.flying and body.mantle_length<=0 and depth>.05:
			if body.velocity.length()>.65 and clock-last_contact>.65:_splash(body)
	if wet.is_empty():set_physics_process(false)

func _process(dt):
	if env.sky!=map_sky:env.sky=map_sky
	env.background_mode=Environment.BG_SKY
	clock+=dt
	var phase:=TAU*(clock/CYCLE+.29)
	var day:=.5-.5*cos(phase)
	var warmth:=smoothstep(.0,.34,day)
	var tint:=Color("ff9265").lerp(Color("fff6da"),warmth)
	sun.rotation_degrees=Vector3(-7-51*day,78*sin(phase),0)
	sun.light_color=tint
	sun.light_energy=.52+.83*sqrt(day)
	env.ambient_light_color=Color("ffd4ae").lerp(Color("dbeeff"),warmth)
	env.ambient_light_energy=.48+.32*day
	sky_mat.set_shader_parameter("day",day)
	sky_mat.set_shader_parameter("sun_dir",sun.global_basis.z)
	var age:=clock-last_contact
	var active:bool=age<2.6 and host.cam.global_position.distance_to(lake.global_position)<46
	lake.material_override=ripple if active else still
	if active:
		ripple.set_shader_parameter("origin",last_splash)
		ripple.set_shader_parameter("age",age)
	if not is_instance_valid(mirror):return
	var p:Vector3=host.cam.global_position
	var d:=p.x+49.69
	if d>.1 and d<16 and absf(p.z-1)<8 and p.y<4.1 and host.cam.global_basis.z.x>.1:
		eye.global_position=Vector3(-49.69-d,p.y,p.z)
		eye.rotation.y=-PI/2
		eye.set_frustum(3,Vector2(1-p.z,1.85-p.y),d+.025,90)
		mirror.render_target_update_mode=SubViewport.UPDATE_ONCE

func _exit_tree():
	for body in wet:
		if is_instance_valid(body) and body is CharacterBody3D:body.water_level=-INF
	if saved.is_empty() or not is_instance_valid(sun):return
	env.sky=saved[0]
	env.background_mode=saved[1]
	sun.rotation=saved[2]
	sun.light_color=saved[3]
	sun.light_energy=saved[4]
	env.ambient_light_color=saved[5]
	env.ambient_light_energy=saved[6]
