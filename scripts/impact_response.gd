extends RefCounted
## Contact presentation and one health charge per airborne landing. Solver authority is unchanged.
const Sounds=preload("res://scripts/spatial_sfx.gd")
var host
var sounds
var actors:Dictionary={}
var objects:Dictionary={}
var clouds:Array[CPUParticles3D]=[]
var clock:float=0.0
var cloud_cursor:int=0
var mist_ramp:Gradient
var dust_ramp:Gradient
var ray:=PhysicsRayQueryParameters3D.new()
var counts:Dictionary={"body_impacts":0,"object_impacts":0,"landings":0}
func _init(studio)->void:
	host=studio;sounds=Sounds.new(host)
	var material:=StandardMaterial3D.new();material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;material.albedo_texture=preload("res://assets/showcase/impact_smoke.svg");material.vertex_color_use_as_albedo=true
	var quad:=QuadMesh.new();quad.size=Vector2.ONE;quad.material=material
	var ramp:=Gradient.new();ramp.set_color(0,Color(.63,.62,.59,.32));ramp.add_point(.35,Color(.67,.66,.63,.25));ramp.set_color(ramp.get_point_count()-1,Color(.7,.69,.67,0))
	mist_ramp=Gradient.new();mist_ramp.set_color(0,Color(.65,.015,.025,.65));mist_ramp.add_point(.35,Color(.48,.008,.015,.32));mist_ramp.set_color(mist_ramp.get_point_count()-1,Color(.35,0,.01,0))
	dust_ramp=ramp
	var curve:=Curve.new();curve.add_point(Vector2(0,.35));curve.add_point(Vector2(.4,1));curve.add_point(Vector2(1,1.65))
	for i in range(8):
		var puff:=CPUParticles3D.new();puff.amount=12;puff.lifetime=1.05;puff.one_shot=true;puff.explosiveness=.95;puff.emitting=false;puff.mesh=quad;puff.direction=Vector3.UP;puff.spread=75;puff.gravity=Vector3(0,.55,0);puff.initial_velocity_min=.25;puff.initial_velocity_max=.8;puff.damping_min=.8;puff.damping_max=1.4;puff.scale_amount_min=.18;puff.scale_amount_max=.4;puff.scale_amount_curve=curve;puff.color_ramp=ramp;puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;host.add_child(puff);clouds.append(puff)
static func fall_fraction(metres:float)->float:
	# 4 m = 4%, 6 m = 6%; user-defined 1% per extra metre, capped at full health.
	return 0.0 if not is_finite(metres) or metres<4.0 else minf(1.0,metres*.01)
func clear()->void:
	actors.clear();objects.clear();sounds.clear()
	for puff in clouds:puff.emitting=false
func before_step(_dt:float)->void:
	for id in host.agents:
		var pos:Vector3=host.runtime.center(id);var vel:Vector3=host.runtime.velocity(id)
		if not actors.has(id):actors[id]={"peak":pos.y,"air":0.0,"velocity":vel,"cooldown":0.0,"max_health":float(host.agents[id].health),"clearance":pos.y-host.recovery._floor(host.runtime.part_frames(id),id)}
		var state:Dictionary=actors[id];state.velocity=vel;state.max_health=maxf(float(state.max_health),float(host.agents[id].health))
	for prop in host.props:
		if not is_instance_valid(prop):continue
		var key:int=prop.get_instance_id()
		if not objects.has(key):
			objects[key]={"node":prop,"velocity":prop.linear_velocity,"last":-10.0}
			prop.contact_monitor=true;prop.max_contacts_reported=maxi(prop.max_contacts_reported,4)
			prop.body_entered.connect(_object_contact.bind(prop))
		objects[key].velocity=prop.linear_velocity
func _object_contact(_other:Node,prop:RigidBody3D)->void:
	var key:int=prop.get_instance_id()
	if not objects.has(key):return
	var state:Dictionary=objects[key];var speed:float=Vector3(state.velocity).length()
	if speed<1.5 or clock-float(state.last)<.15:return
	state.last=clock;var dir:Vector3=Vector3(state.velocity).normalized();var at:Vector3=prop.global_position
	ray.from=at;ray.to=at+dir*2.0;ray.exclude=[prop.get_rid()];ray.collision_mask=1
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(ray)
	var normal:Vector3=-dir
	if not hit.is_empty():at=hit.position;normal=hit.normal
	var kind:String=str(prop.get_meta("kind","generic")).to_lower();kind="metal" if "metal" in kind or "barrel" in kind or "gun" in kind else "wood" if "wood" in kind or "crate" in kind or "box" in kind else "generic"
	emit_hit(at,normal,kind,speed);counts.object_impacts+=1
func emit_hit(at:Vector3,normal:Vector3,kind:String="body",speed:float=4.0)->void:
	if not at.is_finite():return
	var body:bool=kind=="body"
	sounds.play(kind,at,clampf(-27.0+speed*1.3,-26,-9)+(4.0 if body else 0.0),.94 if body else 1.0)
	if body and (host.impact_fx==null or not host.impact_fx.enabled):return
	var puff:CPUParticles3D=clouds[cloud_cursor];cloud_cursor=(cloud_cursor+1)%clouds.size()
	# Reset each reused emitter so object dust never inherits body mist settings.
	if body:
		puff.color_ramp=mist_ramp;puff.amount=8;puff.lifetime=.28;puff.gravity=Vector3(0,-.6,0);puff.scale_amount_min=.045;puff.scale_amount_max=.12;puff.initial_velocity_min=.18;puff.initial_velocity_max=.55
		if speed>=7.0:host.impact_fx.emit(at,normal,clampi(roundi((speed-5.0)*.6),2,7))
	else:
		puff.color_ramp=_dust_ramp();puff.amount=12;puff.lifetime=1.05;puff.gravity=Vector3(0,.55,0);puff.scale_amount_min=.18;puff.scale_amount_max=.4;puff.initial_velocity_min=.25;puff.initial_velocity_max=.8
	puff.global_position=at+normal*.06;puff.direction=(normal+Vector3.UP*.5).normalized();puff.restart();puff.emitting=true
func _dust_ramp()->Gradient:
	return dust_ramp

func _damage(id:int,height:float,at:Vector3)->void:
	var fraction:float=fall_fraction(height)
	if fraction<=0 or host.runtime.is_dead(id) or float(host.agents[id].health)<=0:return
	# Preserve the existing player invulnerability switch.
	if host.infinite_health and host.sandbox!=null and id==host.sandbox.hero:return
	var loss:float=float(actors[id].max_health)*fraction
	host.agents[id].health=maxf(0,float(host.agents[id].health)-loss);host.hit_marks[id]={"point":at,"time":host.face_clock};counts.landings+=1
	if float(host.agents[id].health)<=0:
		if host.sandbox!=null:host.sandbox.brain.fatal_hit(id,at,false)
		else:host.runtime.set_dead(id,1)
func after_step(dt:float)->void:
	clock+=dt
	for id in actors.keys():
		if not host.agents.has(id):actors.erase(id);continue
		var state:Dictionary=actors[id];var pos:Vector3=host.runtime.center(id);var vel:Vector3=host.runtime.velocity(id);var change:float=(vel-Vector3(state.velocity)).length()
		state.peak=maxf(float(state.peak),pos.y);state.cooldown=maxf(0,float(state.cooldown)-dt)
		if vel.y<-.4 or vel.y>.5:state.air=float(state.air)+dt
		var falling:bool=float(state.air)>.08
		var collision:bool=change>1.8
		# Native contact flags include self contacts. Confirm landings against world
		# geometry only when motion stops or a real velocity discontinuity occurs.
		if not collision and not (falling and vel.y>-.4):
			if not falling and absf(vel.y)<.4:state.peak=pos.y
			continue
		var f:PackedFloat32Array=host.runtime.part_frames(id);var touching:bool=false;var part:int=0
		for candidate in [3,6,0,7,8,9,10,12,16,20]:
			if host.recovery._supported_part(id,f,candidate):touching=true;part=candidate;break
		if not touching:continue
		var at:Vector3=Vector3(f[part*7],f[part*7+2],-f[part*7+1])
		if collision and float(state.cooldown)<=0:
			emit_hit(at,Vector3.UP,"body",minf(18,maxf(change,Vector3(state.velocity).length())));state.cooldown=.18;counts.body_impacts+=1
		if falling:
			var height:float=maxf(0,float(state.peak)-float(state.clearance)-host.recovery._floor(f,id))
			_damage(id,height,at)
		state.air=0.0;state.peak=pos.y
	for key in objects.keys():
		if not is_instance_valid(objects[key].node):objects.erase(key)
