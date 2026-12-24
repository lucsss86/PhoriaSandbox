extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();call_deferred("test")
func test()->void:
	await get_tree().physics_frame
	_set_stage("Room");_set_session(0);running=false
	var b:RigidBody3D=map_maker.spawn_geometry("Map block",Vector3(2,0,0))
	print("REVAMP geometry ",is_instance_valid(b))
	if is_instance_valid(b):
		var e:Dictionary={"body":b,"local":Vector3.ZERO}
		print("REVAMP endpoint ",revamp_tools.position(self,e).is_finite())
		map_maker._resize(b,Vector3(1,2,1))
		print("REVAMP resize ",b.get_meta("half"))
	var id:int=sandbox.spawn("Fighter",Vector3.ZERO)
	print("REVAMP actor ",id," pose method ",runtime.has_method("part_pose"))
	get_tree().quit()
