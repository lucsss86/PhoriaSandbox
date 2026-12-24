extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room");frontend_active=false;running=false
	print("MASS_ABI ",_native_mass_supported())
	if not _native_mass_supported():get_tree().quit(2);return
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO)
	_spawn_prop("Block",Vector3(0.65,0.5,0))
	var p:RigidBody3D=props.back();p.gravity_scale=0.0
	p.global_position=Vector3(0.65,0.85,0);p.linear_velocity=Vector3(-3,0,0)
	var peak:float=0.0
	for i in range(40):
		await get_tree().physics_frame
		_sync_boxes();runtime.step()
		var f:PackedFloat32Array=runtime.box_impulses(box_owners.size())
		for j in range(0,f.size(),6):peak=maxf(peak,Vector3(f[j],f[j+1],f[j+2]).length())
		_apply_native_box_impulses()
	print("NATIVE_CONTACT_IMPULSE ",peak," prop velocity ",p.linear_velocity)
	_sdk_spawn_animal(0,2,Vector3(4,0,0))
	print("ANIMAL_SPAWN ",sdk_animals.size())
	var moved:float=0.0
	if not sdk_animals.is_empty():
		var animal:int=sdk_animals.keys()[0]
		var a:Vector3=_sdk_animal_pose(animal,0).origin
		runtime.animal_move(animal,Vector3(1,0,0))
		for i in range(60):runtime.step()
		_sdk_update_animals()
		moved=a.distance_to(_sdk_animal_pose(animal,0).origin)
		print("ANIMAL_MOVEMENT ",moved)
	get_tree().quit(0 if peak>0.001 and moved>0.1 else 1)
