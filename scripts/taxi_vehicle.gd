extends VehicleBody3D
## Four-wheel raycast vehicle, with model-specific wheel centres and radius.
## Godot VehicleBody3D model-forward is +Z; original taxi front is +Y in the GLB.
const Bodywork=preload("res://scripts/vehicle_bodywork.gd")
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
var sections:Array=COLLISION_PARTS.duplicate(true)
var section_nodes:Array[CollisionShape3D]=[]
var damage_cooldown:=0.0
var body_model:Node3D
var total_damage:=0.0
var last_impact_velocity:=Vector3.ZERO
func collision_parts()->Array:
	return sections

var wheels:Array[VehicleWheel3D]=[]

func setup(packed:PackedScene)->void:
	mass=1450.0
	contact_monitor=true;max_contacts_reported=24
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
	for spec in sections:
		var collision:=CollisionShape3D.new()
		var shape:=BoxShape3D.new();shape.size=spec[1]
		collision.shape=shape;collision.position=spec[0];collision.rotation.x=float(spec[2])
		add_child(collision);section_nodes.append(collision)
	var model:Node3D=_create_body("Road sedan");body_model=model
	set_meta("vehicle_variant","Road sedan")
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
		var tire:Node3D=model.find_child(str(spec[0]),true,false) as Node3D
		if tire!=null:
			var visual_basis:Basis=global_basis.inverse()*tire.global_basis
			tire.reparent(wheel,false);tire.transform=Transform3D(visual_basis,Vector3.ZERO);tire.show()
		else:
			var tire_mesh:=MeshInstance3D.new();var cylinder:=CylinderMesh.new();cylinder.top_radius=WHEEL_RADIUS;cylinder.bottom_radius=WHEEL_RADIUS;cylinder.height=.23;cylinder.radial_segments=24
			tire_mesh.mesh=cylinder;tire_mesh.rotation.z=PI/2.0;tire_mesh.material_override=Bodywork.mat(Color("#17191a"),0,.94);tire_mesh.add_to_group("vehicle_color");wheel.add_child(tire_mesh)
	park()

func _create_body(kind:String)->Node3D:
	var model:Node3D=preload("res://assets/taxi.glb").instantiate()
	model.name="VehicleBody";add_child(model);model.transform=Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-PI/2.0),MODEL_OFFSET)
	var paint:=Bodywork.mat(Color("#214e8c") if kind=="Police cruiser" else Color("#a83829") if kind=="Sport coupe" else Color("#546d40") if kind=="Off-road SUV" or kind=="Utility wagon" else Color("#427cab"),.58,.31)
	for n in model.find_children("*","MeshInstance3D",true,false):
		n.add_to_group("vehicle_color")
		var label:String=str(n.name).to_lower()
		if "taxibeacon" in label or "numberplate" in label or "badge" in label or "bullbar" in label:
			n.hide();continue
		for i in n.mesh.get_surface_count():
			var mat:Material=n.get_active_material(i)
			if mat!=null and "bodymat" in str(mat.resource_name).to_lower():n.set_surface_override_material(i,paint)
		if "bodymat" in label:n.material_override=paint
		# Preserve wheelbase/door geometry, customize the upper body silhouette.
		if kind=="Sport coupe" or kind in ["Off-road SUV","Utility wagon"]:
			if n.mesh is ArrayMesh and not label.begins_with("wheel"):
				var original:ArrayMesh=n.mesh
				var shape:=ArrayMesh.new()
				for i in original.get_surface_count():
					var arr:Array=original.surface_get_arrays(i);var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
					for j in verts.size():
						var v:=verts[j];v.z+=maxf(0,v.z-.78)*(-.18 if kind=="Sport coupe" else .18);verts[j]=v
					arr[Mesh.ARRAY_VERTEX]=verts;shape.add_surface_from_arrays(original.surface_get_primitive_type(i),arr)
					if original.surface_get_material(i)!=null:shape.surface_set_material(i,original.surface_get_material(i))
				n.mesh=shape
				for i in shape.get_surface_count():
					var mat:Material=shape.surface_get_material(i)
					if mat!=null and "bodymat" in str(mat.resource_name).to_lower():n.set_surface_override_material(i,paint)
	if kind=="Police cruiser":
		var beacon:=Node3D.new();add_child(beacon);beacon.position=Vector3(0,.77,-.2);beacon.reparent(model,true)
		for side in [-1,1]:
			var lamp:=Bodywork.box(beacon,Vector3(side*.22,0,0),Vector3(.43,.095,.21),Bodywork.mat(Color("#c12a28") if side<0 else Color("#2e76ce"),.3,.3),"EmergencyLight");lamp.add_to_group("vehicle_color")
	return model
func park()->void:
	engine_force=0.0
	brake=35.0
	steering=0.0
	drive_steer=0.0
	for w in wheels:w.engine_force=0.0;w.brake=35.0

var gear:=1
var rpm:=900.0
var engine_peak:=255.0
var ratios:Array[float]=[3.5,2.12,1.48,1.12,.88,.71]
var final_drive:=3.7
var clutch:=0.0
var damage_by_wheel:Array[float]=[0,0,0,0]
var abs_enabled:=false
var traction_enabled:=false
func drive(input_vector:Vector2,top_speed:float,delta:float,handbrake:bool)->void:
	var move:=input_vector.limit_length(1.0)
	var fwd:float=linear_velocity.dot(global_basis.z)
	var reverse:bool=move.y<-.08 and fwd<.6
	control({"steer":move.x,"throttle":absf(move.y) if not (move.y<0 and fwd>.6 or move.y>0 and fwd<-.6) else 0.0,"brake":1.0 if move.y<0 and fwd>.6 or move.y>0 and fwd<-.6 else 0.0,"clutch":0.0,"manual":false,"gear":-1 if reverse else 1,"shift":0},top_speed,delta,handbrake)
func control(input:Dictionary,top_speed:float,dt:float,handbrake:bool)->void:
	if freeze:return
	var v:float=linear_velocity.dot(global_basis.z.normalized())
	var speed:float=absf(v);var throttle:float=clampf(float(input.throttle),0,1);var pedal:float=clampf(float(input.brake),0,1)
	var manual:bool=bool(input.get("manual",false));clutch=clampf(float(input.get("clutch",0)),0,1)
	if manual:
		if int(input.get("gear",-2))>=-1 and clutch>.45:gear=clampi(int(input.gear),-1,6)
		if clutch>.45:gear=clampi(gear+int(input.get("shift",0)),-1,6)
	else:
		if speed<.7:gear=-1 if int(input.get("gear",1))==-1 else maxi(1,gear)
		if gear>0:
			if rpm>5700 and gear<6:gear+=1
			elif rpm<2000 and gear>1:gear-=1
	var ratio:float=ratios[absi(gear)-1] if gear!=0 else 0.0
	var wheel_rpm:float=speed/(TAU*WHEEL_RADIUS)*60.0
	var target_rpm:float=lerpf(maxf(900,wheel_rpm*ratio*final_drive),900+throttle*5600,clutch if gear!=0 else 1.0)
	rpm=lerpf(rpm,clampf(target_rpm,800,6900),minf(dt*9,1))
	var torque:float=engine_peak*(.62+.38*exp(-pow((rpm-3700)/2300.0,2)))*(1.0-total_damage*.82)
	var force:float=torque*ratio*final_drive*.83/WHEEL_RADIUS*throttle*(1.0-clutch)
	if speed>top_speed*(.42 if gear<0 else 1.0) or rpm>6650:force=0
	var steer_cap:float=lerpf(.53,.17,clampf(speed/35.0,0,1))
	drive_steer=move_toward(drive_steer,-float(input.steer)*steer_cap,dt*2.9)
	steering=drive_steer
	engine_force=0;brake=0
	for i in wheels.size():
		var w:VehicleWheel3D=wheels[i]
		var slip:float=w.get_skidinfo()
		w.engine_force=force*signf(gear)*.5*(1.0-damage_by_wheel[i]) if w.use_as_traction and not handbrake and pedal<.05 else 0.0
		if traction_enabled:w.engine_force*=clampf(slip,.35,1)
		w.brake=(pedal*36.0+(48.0 if handbrake and i>=2 else 0.0)+(2.0 if throttle<.02 else 0.0))*(clampf(slip,.25,1) if abs_enabled else 1.0)
		w.wheel_friction_slip=lerpf(2.8,.65,damage_by_wheel[i])
	if throttle>.02 or pedal>.02 or absf(float(input.steer))>.02:sleeping=false

## Police variant of the existing physical cruiser; same wheels, mass and collision sections.
func make_police()->void:
	make_variant("Police cruiser");set_meta("police_cruiser",true)
func make_variant(kind:String)->void:
	if kind=="Taxi" or kind=="Civic sedan":kind="Road sedan"
	set_meta("vehicle_variant",kind)
	if is_instance_valid(body_model):body_model.queue_free()
	body_model=_create_body(kind)
	for n in body_model.find_children("wheel_*","Node3D",true,false):n.hide()
	if kind=="Sport coupe":mass=1330.0;engine_peak=385.0
	elif kind in ["Utility wagon","Off-road SUV"]:mass=1730.0;engine_peak=335.0
	else:mass=1450.0;engine_peak=255.0
	for i in wheels.size():
		wheels[i].use_as_traction=(kind=="Off-road SUV" or i>=2)
		wheels[i].suspension_stiffness=38.0 if kind=="Sport coupe" else 34.0 if kind=="Off-road SUV" else 32.0
		wheels[i].damping_compression=5.2 if kind=="Sport coupe" else 4.4
func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	damage_cooldown=maxf(0.0,damage_cooldown-state.step)
	var previous:Vector3=last_impact_velocity
	last_impact_velocity=state.linear_velocity
	if damage_cooldown>0 or not is_instance_valid(body_model):return
	var peak:=0.0;var hit:=Vector3.ZERO
	for i in state.get_contact_count():
		# Godot's "local" means contact on this body, but position is
		# reported in world space. Deform in vehicle-local coordinates.
		var world_hit:Vector3=state.get_contact_local_position(i)
		var local:Vector3=state.transform.affine_inverse()*world_hit
		var normal:Vector3=state.get_contact_local_normal(i)
		var local_normal:Vector3=state.transform.basis.inverse()*normal
		if local.y<-.30 and absf(local_normal.y)>.65:continue # road/suspension
		var relative:Vector3=previous-state.get_contact_collider_velocity_at_position(i)
		var approach:float=maxf(absf(relative.dot(normal)),absf((previous-state.linear_velocity).dot(normal)))
		var impulse:float=state.get_contact_impulse(i).length()
		# GodotPhysics may report a zero contact impulse for VehicleBody.
		# Actual closing speed and velocity loss provide an independent signal.
		var strength:float=maxf(impulse/350.0,approach)
		if strength>peak:peak=strength;hit=local
	if peak<3.0:return
	damage_cooldown=.20
	_crumple.call_deferred(hit,clampf((peak-2.0)*.065,.10,.85))
func _crumple(hit:Vector3,depth:float)->void:
	if not is_instance_valid(body_model):return
	var direction:Vector3
	if absf(hit.z)/2.5>=absf(hit.x)/.9:direction=Vector3(0,0,-signf(hit.z))
	else:direction=Vector3(-signf(hit.x),0,0)
	if hit.y>.60:direction=Vector3.DOWN
	if direction.length_squared()<.1:return
	total_damage=minf(1.0,total_damage+depth*.75)
	for i in wheels.size():
		if wheels[i].position.distance_to(hit)<.9:damage_by_wheel[i]=minf(1,damage_by_wheel[i]+depth*.6)
	for n in body_model.find_children("*","MeshInstance3D",true,false):
		var mi:=n as MeshInstance3D
		if not mi.mesh is ArrayMesh:continue
		var local_hit:Vector3=mi.to_local(to_global(hit))
		var local_dir:Vector3=(mi.global_basis.inverse()*global_basis*direction).normalized()
		var old:=mi.mesh as ArrayMesh;var replacement:=ArrayMesh.new();var changed:=false
		for i in old.get_surface_count():
			var arrays:=old.surface_get_arrays(i);var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			for j in verts.size():
				var distance:float=verts[j].distance_to(local_hit)
				if distance>1.65:continue
				verts[j]+=local_dir*depth*pow(1.0-distance/1.65,1.2);changed=true
			arrays[Mesh.ARRAY_VERTEX]=verts
			replacement.add_surface_from_arrays(old.surface_get_primitive_type(i),arrays)
			if old.surface_get_material(i)!=null:replacement.surface_set_material(i,old.surface_get_material(i))
		if changed:mi.mesh=replacement
	# Shrink the nearest actual collision section; never alter wheel suspension.
	var nearest:=0;var best:=INF
	for i in range(1,sections.size()):
		var d:float=hit.distance_squared_to(sections[i][0])
		if d<best:best=d;nearest=i
	if best<2.0 and nearest>0:
		var row:Array=sections[nearest];var size:Vector3=row[1]
		var axis:int=1 if absf(direction.y)>.5 else 2 if absf(direction.z)>absf(direction.x) else 0
		size[axis]=maxf(float(COLLISION_PARTS[nearest][1][axis])*.40,size[axis]-depth*.85)
		row[1]=size;row[0]=Vector3(row[0])+direction*depth*.18
		section_nodes[nearest].position=row[0]
		(section_nodes[nearest].shape as BoxShape3D).size=size
	# Move and shorten the main chassis in the damaged direction too.
	# Otherwise its original invisible bumper would block the crushed car.
	if absf(direction.y)<.5:
		var axis:int=2 if absf(direction.z)>.5 else 0
		var main:Array=sections[0];var size:Vector3=main[1]
		var shrink:float=minf(depth*.50,size[axis]-float(COLLISION_PARTS[0][1][axis])*.58)
		if shrink>0:
			size[axis]-=shrink;main[1]=size;main[0]=Vector3(main[0])+direction*shrink*.5
			section_nodes[0].position=main[0]
			(section_nodes[0].shape as BoxShape3D).size=size
