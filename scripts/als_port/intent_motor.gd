extends ALSCharacter
## Collision/query motor and complete animation graph from godot-als 0.3.3.
## It never simulates the character's physical skeleton or applies native poses.
var native_requested:=false
var native_momentum:=Vector3.ZERO
var landing_pending:=false
var landing_speed:=0.0
func request_native_reaction(momentum:Vector3)->void:
	native_requested=true;native_momentum=momentum
func try_impact_ragdoll(impact_speed:float,momentum:Vector3)->bool:
	landing_pending=true;landing_speed=impact_speed
	if impact_speed<=9.0:return false
	request_native_reaction(momentum);return true
func toggle_ragdoll()->void:request_native_reaction(velocity)

func resume_at(at:Vector3,facing:float,momentum:Vector3)->void:
	global_position=at;velocity=momentum;ground_velocity=Vector3.ZERO
	locomotion.model.position=Vector3.ZERO
	traversal.reset();feet.release_anchors();native_requested=false;landing_pending=false
	_collider.disabled=false;collision_mask=1;collision_layer=0
	locomotion.reset_pose(facing);_unarmed_look.reset()
	_landing_brake_time=0.0;_floor_body=null
	rifle.suspend();pistol.suspend();carry_overlay.suspend()
	# Re-establish the motor's floor flags; no displacement or second pose writer.
	apply_floor_snap()

func suspend_intent()->void:
	collision_layer=0;collision_mask=0;_collider.disabled=true
	feet.release_anchors();traversal.reset();velocity=Vector3.ZERO
	_skin.stop()

func drive_intent(dt:float,direction:Vector3,heading:float,pitch:float,crouch:bool,sprint:bool,jump:bool,mantle:bool,aiming:bool,walking:bool=false,keyboard_steering:bool=false)->void:
	view_heading=heading;view_pitch=pitch
	if traversal.action==ALSTraversal.Action.NONE:
		if crouch!=locomotion.crouched and (crouch or _can_stand()):_set_crouched(crouch)
		traversal.poll_air_input(dt,false)
		if not locomotion.crouched:traversal.try_mantle(direction,jump or mantle)
	var wants_sprint:bool=sprint and not aiming and not walking and not locomotion.crouched
	keyboard_steering=keyboard_steering and wants_sprint and direction.length()>.01
	# Preserve ALSPlayer's keyboard sprint-course interpretation; touch/gamepad
	# sticks continue to select a world-space course directly.
	if keyboard_steering:
		var planar:=Vector3(velocity.x,0,velocity.z)
		if _sprint_course.is_zero_approx():_sprint_course=planar.normalized() if planar.length_squared()>.01 else Basis(Vector3.UP,heading)*Vector3.BACK
		elif not is_on_floor() and planar.length_squared()>.01:_sprint_course=planar.normalized()
		var side_input:float=direction.dot(Basis(Vector3.UP,heading-PI)*Vector3.RIGHT)
		_sprint_course=_sprint_course.rotated(Vector3.UP,-side_input*deg_to_rad(120.0)*dt).normalized()
		direction=_sprint_course*direction.length()
	else:_sprint_course=Vector3.ZERO
	_advance_locomotion(dt,direction,walking,wants_sprint,aiming,jump,keyboard_steering)
