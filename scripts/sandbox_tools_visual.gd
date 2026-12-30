extends Node3D
## Original handheld industrial tools; separate camera-local visual layer.
const VM=preload("res://scripts/camera_viewmodel.gd")
var items:Dictionary={}
var world_visual:=false
var sway=VM.new()
var core:MeshInstance3D
var jaws:Array[Node3D]=[]
var screen:Label3D
var mode:="Physgun"
var recoil:=0.0
var reload:=0.0
var beam:MeshInstance3D
var beam_material:StandardMaterial3D
var charge_material:StandardMaterial3D
var halo:MeshInstance3D
var clock:=0.0
var gait_phase:=0.0
var gait_weight:=0.0
var spring_pos:=Vector3.ZERO
var spring_vel:=Vector3.ZERO
var spring_rot:=Vector3.ZERO
var angular_vel:=Vector3.ZERO
var was_grounded:=true
var was_holding:=false
var previous_speed:=0.0
var glow:=0.0
var held_age:=0.0
var beam_outer:MeshInstance3D
var muzzle_anchor:Marker3D
var phys_forearms:Array[MeshInstance3D]=[]
func _mat(c:Color,metal:float=0.0,glow:float=0.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.metallic=metal;m.roughness=.34 if metal>.1 else .67
	if glow>0:m.emission_enabled=true;m.emission=c;m.emission_energy_multiplier=glow
	return m
func _mesh(parent:Node3D,m:Mesh,at:Vector3,mat:Material,rot:Vector3=Vector3.ZERO)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=m;n.position=at;n.rotation=rot;n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.layers=1 if world_visual else VM.VIEW_LAYER;n.add_to_group("placement_preview");parent.add_child(n);return n
func _box(parent:Node3D,at:Vector3,size:Vector3,mat:Material,rot:Vector3=Vector3.ZERO)->MeshInstance3D:
	var m:=BoxMesh.new();m.size=size;return _mesh(parent,m,at,mat,rot)
func _cylinder(parent:Node3D,at:Vector3,r:float,h:float,mat:Material,r2:float=-1,rot:Vector3=Vector3(PI*.5,0,0))->MeshInstance3D:
	var m:=CylinderMesh.new();m.top_radius=r;m.bottom_radius=r if r2<0 else r2;m.height=h;m.radial_segments=16;m.rings=0;return _mesh(parent,m,at,mat,rot)
func _ball(parent:Node3D,at:Vector3,r:float,mat:Material)->MeshInstance3D:
	var m:=SphereMesh.new();m.radius=r;m.height=r*2;m.radial_segments=16;m.rings=8;return _mesh(parent,m,at,mat)
# Octagonal sections with a small shoulder bevel at each end.
func _shell(parent:Node3D,at:Vector3,size:Vector3,mat:Material)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array=[]
	for k in 4:
		var inset:=.005 if k==0 or k==3 else 0.0
		var x:=size.x*.5-inset;var y:=size.y*.5-inset;var c:=minf(x,y)*.34
		var z:float=[-size.z*.5,-size.z*.5+.006,size.z*.5-.006,size.z*.5][k]
		var ring:=PackedVector3Array()
		for v in [Vector2(x-c,y),Vector2(-x+c,y),Vector2(-x,y-c),Vector2(-x,-y+c),Vector2(-x+c,-y),Vector2(x-c,-y),Vector2(x,-y+c),Vector2(x,y-c)]:
			ring.append(Vector3(v.x,v.y,z))
		rings.append(ring)
	for i in 8:
		var j:=(i+1)%8
		for k in 3:
			var a:PackedVector3Array=rings[k];var b:PackedVector3Array=rings[k+1]
			for v in [a[i],b[i],b[j],a[i],b[j],a[j]]:st.add_vertex(v)
		for v in [Vector3(0,0,-size.z*.5),rings[0][i],rings[0][j],Vector3(0,0,size.z*.5),rings[3][j],rings[3][i]]:st.add_vertex(v)
	st.set_smooth_group(-1);st.generate_normals()
	_mesh(parent,st.commit(),at,mat)
func _grip(parent:Node3D,at:Vector3,mat:Material)->void:
	_box(parent,at,Vector3(.075,.19,.08),mat,Vector3(-.25,0,0))
	for i in 5:_box(parent,at+Vector3(0,.058-i*.026,.043),Vector3(.082,.011,.016),mat)
func setup(in_world:bool=false)->void:
	world_visual=in_world
	var white:=_mat(Color("#e3e5e9"),.2);var black:=_mat(Color("#171b20"),.35);var steel:=_mat(Color("#59616a"),.72);var orange:=_mat(Color("#ff8519"),.1,1.8);var rubber:=_mat(Color("#282b30"))
	var enamel:=_mat(Color("c8c5b8"),.28)
	var alloy:=_mat(Color("85909a"),.78)
	var amber:=_mat(Color("df741f"),.32)
	var graphite:=_mat(Color("303841"),.54)
	var phys:=Node3D.new();add_child(phys);items.Physgun=phys
	# Asymmetric two-panel housing, open orange reactor, three hinged jaws.
	_cylinder(phys,Vector3(0,0,-.035),.088,.36,black)
	_cylinder(phys,Vector3(0,0,-.29),.064,.21,black,.074)
	var housing:Node3D=preload("res://assets/sandbox/physgun_housing.glb").instantiate();phys.add_child(housing)
	for n in housing.find_children("*","MeshInstance3D",true,false):
		n.layers=1 if world_visual else VM.VIEW_LAYER;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.add_to_group("placement_preview")
	charge_material=orange.duplicate() as StandardMaterial3D
	core=_ball(phys,Vector3(0,.045,-.13),.079,charge_material)
	var glow_mat:=ShaderMaterial.new();glow_mat.shader=preload("res://assets/ui/physgun_glow.gdshader")
	var glow_plane:=QuadMesh.new();glow_plane.size=Vector2(.37,.37)
	halo=_mesh(phys,glow_plane,core.position,glow_mat);halo.visible=false
	_cylinder(phys,Vector3(0,.126,-.13),.056,.031,black,.072,Vector3.ZERO)
	_cylinder(phys,Vector3(0,0,-.321),.079,.032,steel)
	_cylinder(phys,Vector3(0,0,-.343),.074,.009,amber)
	_cylinder(phys,Vector3(0,0,-.372),.055,.055,graphite)
	_cylinder(phys,Vector3(0,0,-.402),.038,.008,charge_material)
	for i in 3:
		var pivot:=Node3D.new();phys.add_child(pivot);pivot.rotation.z=TAU*i/3.0;pivot.position.z=-.35
		var jaw:=Node3D.new();pivot.add_child(jaw);jaw.position.y=.075;jaws.append(jaw)
		_box(jaw,Vector3(0,.035,-.03),Vector3(.036,.085,.12),black,Vector3(-.36,0,0))
		_box(jaw,Vector3(0,.052,-.114),Vector3(.034,.055,.09),black,Vector3(.45,0,0))
		_cylinder(jaw,Vector3(0,.035,.005),.024,.05,alloy,-1,Vector3(0,0,PI*.5))
		_cylinder(jaw,Vector3(0,.035,.005),.012,.054,black,-1,Vector3(0,0,PI*.5))
		_box(jaw,Vector3(0,.078,-.11),Vector3(.023,.009,.055),amber,Vector3(.45,0,0))
		_box(jaw,Vector3(0,.035,-.153),Vector3(.028,.022,.015),charge_material,Vector3(.45,0,0))
	var tool:=Node3D.new();add_child(tool);items.Toolgun=tool
	_shell(tool,Vector3(0,0,.005),Vector3(.145,.145,.272),graphite)
	_shell(tool,Vector3(0,.012,-.055),Vector3(.155,.15,.178),enamel)
	_shell(tool,Vector3(0,.008,-.178),Vector3(.122,.11,.092),steel)
	_cylinder(tool,Vector3(0,.01,-.253),.049,.076,black)
	_cylinder(tool,Vector3(0,.01,-.289),.052,.019,amber)
	_cylinder(tool,Vector3(0,.01,-.323),.036,.055,alloy,.044)
	_cylinder(tool,Vector3(0,.01,-.353),.029,.009,black)
	_cylinder(tool,Vector3(0,.01,-.359),.014,.005,orange)
	_grip(tool,Vector3(0,-.135,.08),rubber)
	_box(tool,Vector3(0,-.109,-.014),Vector3(.022,.064,.018),steel,Vector3(-.34,0,0))
	_box(tool,Vector3(0,-.148,.004),Vector3(.028,.014,.106),graphite)
	_box(tool,Vector3(0,-.105,-.05),Vector3(.028,.094,.015),graphite,Vector3(.12,0,0))
	var display:=Node3D.new();tool.add_child(display);display.position=Vector3(0,.098,.067);display.rotation.x=-.72
	_shell(display,Vector3.ZERO,Vector3(.154,.095,.04),black)
	_box(display,Vector3(0,0,.021),Vector3(.132,.069,.004),_mat(Color("102b30"),0,.24))
	screen=Label3D.new();screen.text="WELD";screen.font_size=32;screen.pixel_size=.00068;screen.modulate=Color("99f6dc");screen.layers=1 if world_visual else VM.VIEW_LAYER;screen.position=Vector3(0,.003,.025);display.add_child(screen)
	_box(display,Vector3(-.042,-.023,.025),Vector3(.032,.003,.002),orange)
	for side in [-1,1]:
		_box(tool,Vector3(side*.078,.004,-.092),Vector3(.004,.069,.018),amber)
		for j in 3:_box(tool,Vector3(side*.078,.018,-.055+j*.018),Vector3(.005,.045,.008),graphite,Vector3(.32,0,0))
		for z in [-.119,.013]:_cylinder(tool,Vector3(side*.078,-.028,z),.006,.005,steel,-1,Vector3(0,0,PI*.5))
	# Stylized hands/arms are independent of the world avatar and native bodies.
	for root in ([] if world_visual else [phys]):
		_box(root,Vector3(.035,-.19,.15),Vector3(.087,.10,.095),rubber,Vector3(-.25,0,.2))
		phys_forearms.append(_cylinder(root,Vector3(.078,-.25,.36),.054,.36,white,.066,Vector3(1.35,0,-.24)))
		_box(root,Vector3(-.08,-.07,-.08),Vector3(.073,.08,.09),rubber,Vector3(.2,0,-.4))
		phys_forearms.append(_cylinder(root,Vector3(-.18,-.18,.14),.055,.43,white,.065,Vector3(1.12,0,.48)))
	items.Unarmed=Node3D.new();add_child(items.Unarmed)
	if world_visual:return
	muzzle_anchor=Marker3D.new();phys.add_child(muzzle_anchor);muzzle_anchor.position=Vector3(0,0,-.44)
	var tube:=CylinderMesh.new();tube.top_radius=.008;tube.bottom_radius=.008;tube.height=1.0;tube.radial_segments=8;tube.rings=0
	beam_material=_mat(Color("#ffd0a1"),0,2.2);beam_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	beam=_mesh(self,tube,Vector3.ZERO,beam_material);beam.visible=false
	var outer:=CylinderMesh.new();outer.top_radius=.035;outer.bottom_radius=.035;outer.height=1;outer.radial_segments=8;outer.rings=0
	var outer_material:=_mat(Color(1,.42,.06,.15),0,.7);outer_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;outer_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;outer_material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	beam_outer=_mesh(self,outer,Vector3.ZERO,outer_material);beam_outer.visible=false
func update_beam(endpoint:Vector3,held:bool)->void:
	var on:bool=held and mode=="Physgun" and endpoint.is_finite() and visible
	beam.visible=on;beam_outer.visible=on
	if not on:return
	var start:Vector3=muzzle_anchor.global_position
	var span:=endpoint-start;var length:=span.length()
	if length<.01:beam.hide();beam_outer.hide();return
	var y:=span/length;var x:=y.cross(Vector3.FORWARD)
	if x.length_squared()<.01:x=y.cross(Vector3.RIGHT)
	x=x.normalized();var z:=x.cross(y).normalized()
	var t:=Transform3D(Basis(x,y*length,z),start+span*.5)
	beam.global_transform=t;beam_outer.global_transform=t
func equip(value:String)->void:
	mode=value
	for k in items:items[k].visible=k==value
func set_firearm(mesh:Node3D)->void:
	if items.has("Gun"):items.Gun.queue_free()
	items.Gun=mesh;add_child(mesh)
	for n in mesh.find_children("*","GeometryInstance3D",true,false):n.layers=1 if world_visual else VM.VIEW_LAYER;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.add_to_group("placement_preview")
	equip("Gun")
func update_pose(yaw:float,pitch:float,dt:float,speed:float,held:bool,label:String,vertical:float=0.0,grounded:bool=true,impact:float=0.0,crouched:bool=false)->void:
	dt=clampf(dt,0.0,.045);clock+=dt
	held=held and mode=="Physgun"
	var motion:Transform3D=sway.motion(Vector2(yaw,pitch),dt,0.0,mode!="Unarmed",1.0)
	gait_weight=lerpf(gait_weight,clampf(speed/4.8,0,1)*float(grounded),1-exp(-dt*9))
	gait_phase=fposmod(gait_phase+dt*(4.0+speed*1.55),TAU)
	if held and not was_holding:
		spring_vel+=Vector3(-.07,-.12,.83);angular_vel+=Vector3(-1.9,.35,-.36);held_age=0.0
	elif not held and was_holding:
		spring_vel+=Vector3(.03,.07,-.34);angular_vel.x+=.85
	if was_grounded and not grounded:
		spring_vel.y-=.46;angular_vel.x-=.85
	if not was_grounded and grounded:
		spring_vel.y-=clampf(impact*.08,.18,.8);angular_vel.x+=clampf(impact*.18,.45,2.2)
	was_grounded=grounded;was_holding=held;held_age+=dt
	var pace:=clampf(speed/5.3,0,1.5)
	var goal:=Vector3(sin(gait_phase)*.024,-absf(cos(gait_phase))* .034,cos(gait_phase*2)*.012)*gait_weight
	goal.y+=sin(clock*1.65)*.004-(.032 if crouched else 0.0)+clampf(-vertical*.007,-.042,.045)
	goal.z+=clampf((previous_speed-speed)*.014,-.05,.05)+(.018 if held else 0.0)
	previous_speed=speed
	var angle_goal:=Vector3(cos(gait_phase*2)*.038,sin(gait_phase)*.025,-sin(gait_phase)*.036)*gait_weight*maxf(.45,pace)
	angle_goal.x+=clampf(-vertical*.014,-.08,.08)-(.035 if held else 0.0)
	# Damped spring integrates the impulse over time rather than replaying a loop.
	var remaining:=dt
	while remaining>0:
		var step:=minf(remaining,.011);remaining-=step
		spring_vel+=(goal-spring_pos)*step*145.0-spring_vel*step*16.0;spring_pos+=spring_vel*step
		angular_vel+=(angle_goal-spring_rot)*step*125.0-angular_vel*step*15.0;spring_rot+=angular_vel*step
	glow=lerpf(glow,1.0 if held else 0.0,1-exp(-dt*9))
	var twitch:=sin(held_age*17)*sin(held_age*6.1)*.0025*glow
	transform=Transform3D(Basis.IDENTITY,Vector3(.22,-.24,-.49))*motion*Transform3D(Basis.from_euler(spring_rot),spring_pos+Vector3(twitch,0,0))
	recoil=move_toward(recoil,0,dt*4);reload=maxf(0,reload-dt)
	position.z+=recoil*.06;rotation.x+=sin(reload*PI)*-.48
	for jaw in jaws:jaw.rotation.x=lerpf(jaw.rotation.x,.27 if held else -.14,minf(1,dt*12))
	if is_instance_valid(core):
		core.scale=Vector3.ONE*(1.0+glow*(.07+.035*sin(clock*9)))
		charge_material.emission_energy_multiplier=1.8+glow*(3.1+.7*sin(clock*7))
		halo.visible=glow>.015;halo.material_override.set_shader_parameter("charge",glow*(.9+.1*sin(clock*11)))
	if is_instance_valid(screen):screen.text=label.left(13).to_upper();screen.pixel_size=.00048 if label.length()>8 else .00068
