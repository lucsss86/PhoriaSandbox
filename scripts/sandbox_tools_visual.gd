extends Node3D
## Original handheld industrial tools; separate camera-local visual layer.
const VM=preload("res://scripts/camera_viewmodel.gd")
var items:Dictionary={}
var sway=VM.new()
var core:MeshInstance3D
var jaws:Array[Node3D]=[]
var screen:Label3D
var mode:="Physgun"
var recoil:=0.0
var reload:=0.0
var beam:MeshInstance3D
var beam_material:StandardMaterial3D
func _mat(c:Color,metal:float=0.0,glow:float=0.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.metallic=metal;m.roughness=.34 if metal>.1 else .67
	if glow>0:m.emission_enabled=true;m.emission=c;m.emission_energy_multiplier=glow
	return m
func _mesh(parent:Node3D,m:Mesh,at:Vector3,mat:Material,rot:Vector3=Vector3.ZERO)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=m;n.position=at;n.rotation=rot;n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.layers=VM.VIEW_LAYER;n.add_to_group("placement_preview");parent.add_child(n);return n
func _box(parent:Node3D,at:Vector3,size:Vector3,mat:Material,rot:Vector3=Vector3.ZERO)->MeshInstance3D:
	var m:=BoxMesh.new();m.size=size;return _mesh(parent,m,at,mat,rot)
func _cylinder(parent:Node3D,at:Vector3,r:float,h:float,mat:Material,r2:float=-1,rot:Vector3=Vector3(PI*.5,0,0))->MeshInstance3D:
	var m:=CylinderMesh.new();m.top_radius=r;m.bottom_radius=r if r2<0 else r2;m.height=h;m.radial_segments=16;m.rings=0;return _mesh(parent,m,at,mat,rot)
func _ball(parent:Node3D,at:Vector3,r:float,mat:Material)->MeshInstance3D:
	var m:=SphereMesh.new();m.radius=r;m.height=r*2;m.radial_segments=16;m.rings=8;return _mesh(parent,m,at,mat)
func _grip(parent:Node3D,at:Vector3,mat:Material)->void:
	_box(parent,at,Vector3(.075,.19,.08),mat,Vector3(-.25,0,0))
	for i in 5:_box(parent,at+Vector3(0,.058-i*.026,.043),Vector3(.082,.011,.016),mat)
func setup()->void:
	var white:=_mat(Color("#e3e5e9"),.2);var black:=_mat(Color("#171b20"),.35);var steel:=_mat(Color("#59616a"),.72);var orange:=_mat(Color("#ff8519"),.1,1.8);var rubber:=_mat(Color("#282b30"))
	var phys:=Node3D.new();add_child(phys);items.Physgun=phys
	# Asymmetric two-panel housing, open orange reactor, three hinged jaws.
	_cylinder(phys,Vector3(0,0,-.035),.088,.36,black)
	_cylinder(phys,Vector3(0,0,-.29),.064,.21,black,.074)
	for side in [-1,1]:
		_box(phys,Vector3(side*.102,-.006,.015),Vector3(.065,.18,.24),white,Vector3(0,0,side*.18))
		_box(phys,Vector3(side*.082,-.058,.13),Vector3(.085,.06,.14),white,Vector3(.15,0,side*.15))
		_box(phys,Vector3(side*.14,-.002,.015),Vector3(.014,.028,.13),steel)
	core=_ball(phys,Vector3(0,.045,-.13),.079,orange)
	_cylinder(phys,Vector3(0,.126,-.13),.056,.031,black,.072,Vector3.ZERO)
	_box(phys,Vector3(0,.114,-.035),Vector3(.092,.045,.12),black)
	for i in 3:
		var pivot:=Node3D.new();phys.add_child(pivot);pivot.rotation.z=TAU*i/3.0;pivot.position.z=-.35
		var jaw:=Node3D.new();pivot.add_child(jaw);jaw.position.y=.075;jaws.append(jaw)
		_box(jaw,Vector3(0,.035,-.03),Vector3(.036,.085,.12),black,Vector3(-.36,0,0))
		_box(jaw,Vector3(0,.052,-.114),Vector3(.034,.055,.09),black,Vector3(.45,0,0))
		_ball(jaw,Vector3(0,.035,.018),.026,steel)
	_grip(phys,Vector3(0,-.14,.09),rubber)
	var tool:=Node3D.new();add_child(tool);items.Toolgun=tool
	_box(tool,Vector3(0,0,0),Vector3(.152,.16,.29),white)
	_box(tool,Vector3(0,.04,-.16),Vector3(.125,.12,.20),steel)
	_cylinder(tool,Vector3(0,.04,-.30),.045,.17,black)
	_cylinder(tool,Vector3(0,.04,-.39),.057,.028,orange)
	_box(tool,Vector3(0,.115,.05),Vector3(.152,.035,.19),black,Vector3(-.24,0,0))
	_box(tool,Vector3(0,.138,.06),Vector3(.12,.01,.13),_mat(Color("#16404c"),0,.2),Vector3(-.24,0,0))
	screen=Label3D.new();screen.text="WELD";screen.font_size=19;screen.pixel_size=.0017;screen.modulate=Color("#8df3ee");screen.layers=VM.VIEW_LAYER;screen.rotation.x=-PI*.39;screen.position=Vector3(0,.147,.06);tool.add_child(screen)
	_grip(tool,Vector3(0,-.135,.08),rubber)
	for side in [-1,1]:
		_box(tool,Vector3(side*.08,-.01,-.035),Vector3(.018,.07,.125),black)
		for j in 4:_box(tool,Vector3(side*.09,.01-j*.014,-.04),Vector3(.01,.006,.085),orange)
	# Stylized hands/arms are independent of the world avatar and native bodies.
	for root in [phys,tool]:
		_box(root,Vector3(.035,-.19,.15),Vector3(.087,.10,.095),rubber,Vector3(-.25,0,.2))
		_cylinder(root,Vector3(.078,-.25,.36),.054,.36,white,.066,Vector3(1.35,0,-.24))
		_box(root,Vector3(-.08,-.07,-.08),Vector3(.073,.08,.09),rubber,Vector3(.2,0,-.4))
		_cylinder(root,Vector3(-.18,-.18,.14),.055,.43,white,.065,Vector3(1.12,0,.48))
	items.Unarmed=Node3D.new();add_child(items.Unarmed)
func equip(value:String)->void:
	mode=value
	for k in items:items[k].visible=k==value
func set_firearm(mesh:Node3D)->void:
	if items.has("Gun"):items.Gun.queue_free()
	items.Gun=mesh;add_child(mesh)
	for n in mesh.find_children("*","GeometryInstance3D",true,false):n.layers=VM.VIEW_LAYER;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.add_to_group("placement_preview")
	equip("Gun")
func update_pose(yaw:float,pitch:float,dt:float,speed:float,held:bool,label:String)->void:
	var motion:Transform3D=sway.motion(Vector2(yaw,pitch),dt,speed,mode!="Unarmed",1.0)
	transform=Transform3D(Basis.IDENTITY,Vector3(.22,-.24,-.49))*motion
	recoil=move_toward(recoil,0,dt*4);reload=maxf(0,reload-dt)
	position.z+=recoil*.06
	rotation.x+=sin(reload*PI)*-.48
	for jaw in jaws:jaw.rotation.x=lerpf(jaw.rotation.x,.27 if held else -.14,minf(1,dt*12))
	if is_instance_valid(core):core.scale=Vector3.ONE*(1.0+.06*sin(Time.get_ticks_msec()*.012) if held else 1.0)
	if is_instance_valid(screen):screen.text=label.left(13).to_upper()
