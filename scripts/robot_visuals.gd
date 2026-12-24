extends RefCounted
## Game-only art: low-poly industrial shells, visible actuators and servo turret.
static func mat(c:Color,metal:float=0.0,glow:bool=false)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.metallic=metal;m.roughness=0.46 if metal>0.0 else 0.8
	if glow:m.emission_enabled=true;m.emission=c;m.emission_energy_multiplier=1.5
	return m
static func box(parent:Node3D,p:Vector3,s:Vector3,m:Material)->MeshInstance3D:
	var n:=MeshInstance3D.new();var shape:=BoxMesh.new();shape.size=s;n.mesh=shape;n.material_override=m;parent.add_child(n);n.position=p;return n
static func cyl(parent:Node3D,p:Vector3,r:float,h:float,m:Material,axis:Vector3=Vector3.UP,r2:float=-1.0)->MeshInstance3D:
	var n:=MeshInstance3D.new();var shape:=CylinderMesh.new();shape.top_radius=r;shape.bottom_radius=r if r2<0 else r2;shape.height=h;shape.radial_segments=12;shape.rings=1;n.mesh=shape;n.material_override=m;parent.add_child(n);n.position=p;n.quaternion=Quaternion(Vector3.UP,axis.normalized());return n
static func dress(body:RigidBody3D,kind:String,base:MeshInstance3D)->void:
	var dark:=mat(Color("222c35"),0.35);var metal:=mat(Color("788996"),0.72);var shell:=mat(Color("425969"),0.38);var orange:=mat(Color("d79b39"),0.2);var lamp:=mat(Color("72e7e5"),0.1,true)
	if kind=="Robot chassis":
		base.material_override=dark
		box(body,Vector3(0,0.12,0),Vector3(0.79,0.26,0.88),shell)
		box(body,Vector3(0,0.27,0.04),Vector3(0.52,0.07,0.55),metal)
		for sign_value in [-1.0,1.0]:
			box(body,Vector3(sign_value*0.425,0.01,0),Vector3(0.10,0.23,0.79),metal)
			for z in [-0.32,0.32]:
				cyl(body,Vector3(sign_value*0.45,-0.08,z),0.13,0.15,dark,Vector3.RIGHT)
				cyl(body,Vector3(sign_value*0.54,-0.08,z),0.073,0.055,metal,Vector3.RIGHT)
			for z in [-0.23,-0.07,0.09,0.25]:box(body,Vector3(sign_value*0.47,0.05,z),Vector3(0.012,0.075,0.07),dark)
			box(body,Vector3(sign_value*0.3,0.12,-0.46),Vector3(0.11,0.065,0.022),lamp)
		box(body,Vector3(0,-0.18,-0.49),Vector3(0.50,0.09,0.10),metal)
		box(body,Vector3(0,0.03,0.48),Vector3(0.35,0.10,0.035),orange)
	elif kind=="Robot limb":
		base.material_override=dark;base.scale=Vector3(0.68,0.86,0.68)
		for side in [-1.0,1.0]:
			box(body,Vector3(side*0.075,0.0,0),Vector3(0.055,0.47,0.13),shell)
			cyl(body,Vector3(side*0.097,0.06,0.065),0.028,0.30,metal)
		for y in [-0.26,0.26]:cyl(body,Vector3(0,y,0),0.095,0.20,metal,Vector3.RIGHT)
		box(body,Vector3(0,-0.30,-0.045),Vector3(0.21,0.065,0.25),dark)
		box(body,Vector3(0,0.10,-0.09),Vector3(0.08,0.12,0.025),orange)
	elif kind=="Turret mount":
		base.material_override=dark
		cyl(body,Vector3(0,0.15,0),0.24,0.12,metal)
		for x in [-0.20,0.20]:box(body,Vector3(x,-0.06,0),Vector3(0.09,0.18,0.63),shell)
static func turret(body:RigidBody3D,module_id:int)->Node3D:
	var dark:=mat(Color("25313a"),0.45);var steel:=mat(Color("7d8c96"),0.8);var shell:=mat(Color("506879"),0.35);var lens:=mat(Color("f5a74d"),0.0,true)
	var pivot:=Node3D.new();pivot.name="Turret_%d"%module_id;body.add_child(pivot)
	var half:Vector3=body.get_meta("half",Vector3.ONE*0.3);pivot.position=Vector3.UP*(half.y+0.13)
	cyl(pivot,Vector3(0,-0.09,0),0.20,0.11,dark);cyl(pivot,Vector3(0,-0.03,0),0.16,0.08,steel)
	var head:=Node3D.new();head.name="AimHead";pivot.add_child(head)
	box(head,Vector3(0,0.06,0.02),Vector3(0.43,0.24,0.38),shell)
	box(head,Vector3(0,0.18,0.06),Vector3(0.30,0.035,0.29),steel)
	for x in [-0.19,0.19]:
		cyl(head,Vector3(x,0.05,0),0.11,0.09,dark,Vector3.RIGHT)
		for z in [0.06,0.12,0.18]:box(head,Vector3(x,0.08,z),Vector3(0.055,0.095,0.024),steel)
	var barrel:=Node3D.new();barrel.name="Barrel";head.add_child(barrel);barrel.position=Vector3(0,0.04,-0.15)
	cyl(barrel,Vector3(0,0,-0.13),0.064,0.27,dark,Vector3.FORWARD)
	cyl(barrel,Vector3(0,0,-0.38),0.034,0.38,steel,Vector3.FORWARD)
	cyl(barrel,Vector3(0,0,-0.56),0.06,0.10,dark,Vector3.FORWARD)
	box(head,Vector3(0.12,0.075,-0.185),Vector3(0.08,0.065,0.04),lens)
	var muzzle:=Marker3D.new();muzzle.name="Muzzle";barrel.add_child(muzzle);muzzle.position=Vector3(0,0,-0.62)
	return pivot
