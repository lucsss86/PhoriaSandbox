extends VehicleBody3D
## Four-wheel raycast vehicle, with model-specific wheel centres and radius.
## Godot VehicleBody3D model-forward is +Z; original taxi front is +Y in the GLB.
const MODEL_OFFSET := Vector3(0,-0.72,0)
const WHEEL_RADIUS := 0.30308
const REST := 0.22
const WHEELS := [["wheel_lf",Vector3(0.73046,0.30308,1.39690),true],["wheel_rf",Vector3(-0.73326,0.30308,1.39690),true],["wheel_lr",Vector3(0.73046,0.30308,-1.25472),false],["wheel_rr",Vector3(-0.73326,0.30308,-1.25472),false]]
# Local Y-up collision sections: belt/chassis, hood, trunk, cabin and sloped glass.
# Coordinates follow the supplied taxi GLB (model offset -0.72 m).
const COLLISION_PARTS := [
 [Vector3(0,-0.16,0),Vector3(1.74,0.53,4.78),0.0],
 [Vector3(0,0.075,1.61),Vector3(1.46,0.25,1.42),0.0],
 [Vector3(0,0.08,-1.94),Vector3(1.40,0.25,0.96),0.0],
 [Vector3(0,0.36,-0.41),Vector3(1.35,0.50,1.48),0.0],
 [Vector3(0,0.285,0.59),Vector3(1.36,0.24,0.83),0.52]
]
var drive_steer:=0.0
func collision_parts()->Array:
	return COLLISION_PARTS

var wheels:Array[VehicleWheel3D]=[]

func setup(packed:PackedScene)->void:
	mass=1450.0
	continuous_cd=true
	linear_damp=0.08
	angular_damp=0.6
	can_sleep=false
	set_meta("kind","Taxi")
	set_meta("half",Vector3(0.916,0.72,2.5374))
	center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass=Vector3(0,-0.23,0)
	var material:=PhysicsMaterial.new()
	material.friction=0.35
	physics_material_override=material
	for spec in COLLISION_PARTS:
		var collision:=CollisionShape3D.new()
		var shape:=BoxShape3D.new();shape.size=spec[1]
		collision.shape=shape;collision.position=spec[0];collision.rotation.x=float(spec[2])
		add_child(collision)
	var model:Node3D=null
	var model_basis:=Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-PI/2.0)
	if packed!=null:
		model=packed.instantiate() as Node3D
		add_child(model)
		model.transform=Transform3D(model_basis,MODEL_OFFSET)
	else:
		var visual:=MeshInstance3D.new()
		var box:=BoxMesh.new();box.size=Vector3(1.74,0.53,4.78)
		visual.mesh=box;visual.position=Vector3(0,-0.16,0)
		var paint:=StandardMaterial3D.new();paint.albedo_color=Color(1.0,0.74,0.08)
		visual.material_override=paint;add_child(visual)
	for spec in WHEELS:
		var wheel:=VehicleWheel3D.new()
		wheel.name="Suspension_"+str(spec[0])
		var hub:Vector3=spec[1]
		wheel.position=hub+MODEL_OFFSET+Vector3.UP*REST
		wheel.wheel_radius=WHEEL_RADIUS
		wheel.wheel_rest_length=REST
		wheel.suspension_travel=0.16
		wheel.suspension_stiffness=32.0
		wheel.suspension_max_force=9500.0
		wheel.damping_compression=4.4
		wheel.damping_relaxation=3.2
		wheel.wheel_friction_slip=3.0
		wheel.wheel_roll_influence=0.10
		wheel.use_as_steering=bool(spec[2])
		wheel.use_as_traction=not bool(spec[2])
		add_child(wheel)
		wheels.append(wheel)
		var tire:Node3D=null
		if model!=null:tire=model.find_child(str(spec[0]),true,false) as Node3D
		if tire!=null:
			var visual_basis:Basis=global_basis.inverse()*tire.global_basis
			tire.reparent(wheel,false)
			tire.transform=Transform3D(visual_basis,Vector3.ZERO)
		else:
			var tire_mesh:=MeshInstance3D.new()
			var cylinder:=CylinderMesh.new()
			cylinder.top_radius=WHEEL_RADIUS;cylinder.bottom_radius=WHEEL_RADIUS;cylinder.height=0.2227
			tire_mesh.mesh=cylinder;tire_mesh.rotation.z=PI/2.0
			var rubber:=StandardMaterial3D.new();rubber.albedo_color=Color(0.07,0.07,0.07)
			tire_mesh.material_override=rubber;wheel.add_child(tire_mesh)
	park()

func park()->void:
	engine_force=0.0
	brake=35.0
	steering=0.0
	drive_steer=0.0

func drive(input_vector:Vector2,top_speed:float,delta:float,handbrake:bool)->void:
	if freeze:return
	var move:=input_vector.limit_length(1.0)
	var throttle:float=move.y if absf(move.y)>0.08 else 0.0
	var forward_speed:float=linear_velocity.dot(global_basis.z.normalized())
	var cap:float=top_speed if throttle>=0.0 else top_speed*0.40
	var target_speed:float=throttle*cap
	var max_steer:float=lerpf(0.48,0.15,clampf(absf(forward_speed)/maxf(top_speed,1.0),0.0,1.0))
	# Positive right joystick corresponds to -X for a +Z facing model.
	drive_steer=move_toward(drive_steer,-move.x*max_steer,delta*2.5)
	steering=drive_steer
	if handbrake:
		engine_force=0.0;brake=48.0
	elif absf(throttle)<0.01:
		engine_force=0.0;brake=5.0
	elif absf(forward_speed)>0.6 and signf(forward_speed)!=signf(throttle):
		engine_force=0.0;brake=32.0
	else:
		brake=0.0
		var power:float=clampf((target_speed-forward_speed)*1250.0,-4200.0,4200.0)
		# Never apply reverse engine force just to enforce the forward speed limit.
		engine_force=maxf(0.0,power) if throttle>0.0 else minf(0.0,power)
	sleeping=false

## Police variant of the existing physical cruiser; same wheels, mass and collision sections.
func make_police()->void:
	set_meta("police_cruiser",true)
	var paint:=StandardMaterial3D.new();paint.albedo_color=Color(0.09,0.15,0.28);paint.metallic=0.5;paint.roughness=0.35
	for name in ["body002_Bodymat_0","Hood002_Bodymat_0","trunk_door002_Bodymat_0"]:
		var part:MeshInstance3D=find_child(name,true,false) as MeshInstance3D
		if part!=null:part.material_override=paint
	var beacon:Node3D=find_child("TaxiBeacon",true,false) as Node3D
	if beacon!=null:beacon.hide()
	var frame:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(1.10,0.10,0.30);frame.mesh=box;frame.position=Vector3(0,0.67,-0.15);frame.material_override=paint;add_child(frame)
	for side in [-1.0,1.0]:
		var light:=MeshInstance3D.new();var lens:=BoxMesh.new();lens.size=Vector3(0.48,0.13,0.26);light.mesh=lens;light.position=frame.position+Vector3(side*0.27,0.11,0)
		var m:=StandardMaterial3D.new();m.albedo_color=Color(0.90,0.12,0.15) if side<0 else Color(0.12,0.48,1.0);m.emission_enabled=true;m.emission=m.albedo_color;m.emission_energy_multiplier=0.8;light.material_override=m;add_child(light)
		var plate:=MeshInstance3D.new();var stripe:=BoxMesh.new();stripe.size=Vector3(0.025,0.29,1.25);plate.mesh=stripe;plate.position=Vector3(side*0.90,0.02,-0.1);var white:=StandardMaterial3D.new();white.albedo_color=Color(0.87,0.89,0.92);plate.material_override=white;add_child(plate)
		var label:=Label3D.new();label.text="POLICE";label.font_size=36;label.pixel_size=0.005;label.modulate=Color(0.06,0.12,0.24);label.position=plate.position+Vector3(side*0.022,0,0);label.rotation.y=side*PI/2.0;add_child(label)
