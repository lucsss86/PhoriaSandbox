extends "res://tests/shot_player_control.gd"
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if n>60 and n<125 and recovery.shot_locked(id):
		var port=offboard_sandbox.player_port
		check(not port.active,"port suspended during native shot")
		if is_instance_valid(port.driver):check(port.driver.collision_mask==0 and port.driver._collider.disabled,"query motor inactive during native reaction")
	if n==720:
		var port=offboard_sandbox.player_port
		check(port.active and port.samples>100,"supplied ALS controller resumed after native getup")
		check(offboard_sandbox.legacy_movement_steps==0,"old adapter unused after getup")
		print("ALS_PORT_RECOVERY_RESULT active=",port.active," samples=",port.samples," old_samples=",offboard_sandbox.legacy_movement_steps)
