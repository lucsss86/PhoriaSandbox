extends RefCounted
## Executes the supplied ALSCharacter motor, AnimationTree, IK, overlays and traversal.
## The existing Phoria owner remains the ONLY caller of native animation_pose.
const SOURCE_SCENE_PATH="res://addons/godot_als/player/als_character.tscn"
static var source_scene:PackedScene
const Motor=preload("res://scripts/als_port/intent_motor.gd")
const NativeReactions=preload("res://scripts/als_port/native_reactions.gd")
const Rig=preload("res://scripts/als_port/physical_rig.gd")
const Actions=preload("res://scripts/als_port/legacy_actions.gd")
var actions=Actions.new()
var owner_ref:WeakRef
var off:
	get:return owner_ref.get_ref()
var driver
var mapping=Rig.new()
var active:=false
var walk_requested:=false
var actor:=-1
var samples:=0
var failures:=0
var native_handoffs:=0
var mantle_frames:=0
var entry_age:=0.0
var entry_pose:=PackedFloat32Array()
var last_error:=""
var cached_weapon_index:=-999
var cached_pistol:=false
var foot_ray:=PhysicsRayQueryParameters3D.new()
var modes:Dictionary={}
var sample_total_us:=0
var sample_max_us:=0
# The authored ALS skin is the visible character while ALS owns an ordinary pose.
# Other models, native actions, debug and first-person retain the existing renderer.
var direct_visual_actor:=-1
var direct_visual_frames:=0
var direct_visual_transitions:=0
var direct_pose_actor:=-1
var direct_pose_frames:=0

# Fred/Homer/Wilma and bound skins use the SAME accepted 21-body pose
# as native animation. The ALS mannequin can also use its authored mesh.
func render_pose(id:int)->PackedFloat32Array:
	if direct_pose_actor!=id or not active or actor!=id or not off.owns(id):return PackedFloat32Array()
	var h=off.host
	if h.recovery.shot_locked(id) or h.recovery.rising(id) or h.runtime.is_dead(id) or h.recovery.has_cuts(id) or h.drag_id==id:return PackedFloat32Array()
	if h.freefall_actors.has(id) or h.recovery.frozen.has(id):return PackedFloat32Array()
	var pose:PackedFloat32Array=h.recovery.states[id].get("als_render_pose",PackedFloat32Array())
	if pose.size()==147:direct_pose_frames+=1
	return pose


func _set_direct_visual(id:int, enabled:bool)->void:
	var h=off.host
	if direct_visual_actor>=0 and (not enabled or direct_visual_actor!=id):
		if h.agents.has(direct_visual_actor):
			var previous:Dictionary=h.agents[direct_visual_actor]
			previous.erase("als_direct_visual")
			# Force native skin refresh even if the physics packet did not change.
			previous["als_direct_refresh"]=true
			if previous.has("als_skin"):
				h.als_mannequin.update(previous)
				previous.als_skin.mesh.visible=not h._xray_actor(direct_visual_actor)
		direct_visual_actor=-1
		direct_visual_transitions+=1
	if enabled and h.agents.has(id) and is_instance_valid(driver):
		if direct_visual_actor!=id:
			direct_visual_actor=id
			direct_visual_transitions+=1
			h.agents[id]["als_direct_visual"]=true
			h.agents[id].als_skin.mesh.hide()
		if not driver.visible:driver.show()
		direct_visual_frames+=1
	elif is_instance_valid(driver) and driver.visible:
		driver._skin.stop()
		driver.hide()

func _direct_eligible(id:int, armed:bool, traversing:bool, action_pending:bool)->bool:
	var h=off.host
	if armed or traversing or action_pending or entry_age<.22:return false
	if h.sandbox.player_tools.first_person or h.show_bones or h._xray_actor(id):return false
	if not h.agents.has(id):return false
	var a:Dictionary=h.agents[id]
	# Only the original, unscaled ALS mesh is a direct match for the ALS rig.
	if a.get("character_model","")!="ALS" or a.get("body","")!="Average" or not a.has("als_skin"):return false
	if h.sandbox.fighter_loadout!="Fighter":return false
	# PlayerMotion has already rejected cuts, death and native reaction ownership
	# before it calls this tick. Avoid a second 20-part native severance scan.
	if driver.rifle.visible or driver.pistol.visible or driver.carry_overlay.visible:return false
	return true


func _init(owner)->void:owner_ref=weakref(owner)
func ensure()->bool:
	if is_instance_valid(driver):return true
	if source_scene==null:source_scene=load(SOURCE_SCENE_PATH)
	if source_scene==null:last_error="ALS source scene unavailable";return false
	driver=source_scene.instantiate()
	if driver==null:last_error="ALS source scene unavailable";return false
	driver.set_script(Motor)
	driver.get_node("Ragdoll").set_script(NativeReactions)
	driver.name="PlayerALSIntent";driver.visible=false
	driver.collision_layer=0;driver.collision_mask=1
	driver.position=off.feet
	off.host.add_child(driver)
	driver.traversal.roll_on_hard_landing=false
	return driver.is_node_ready() and driver.feet.skeleton.get_bone_count()>0

func suspend()->void:
	direct_pose_actor=-1
	_set_direct_visual(direct_visual_actor,false)
	active=false;actor=-1
	if is_instance_valid(driver):driver.suspend_intent()
func leave()->void:
	suspend()
	if is_instance_valid(driver):driver.queue_free()
	driver=null;mapping=Rig.new()

func _overlay()->int:
	var h=off.host
	if h.sandbox.equipped not in ["Gun","Physgun","Toolgun"]:return ALSCharacter.Overlay.DEFAULT
	if h.sandbox.equipped=="Gun" and h.weapon_idx>=0:
		if cached_weapon_index!=h.weapon_idx:
			cached_weapon_index=h.weapon_idx
			cached_pistol=off.GripModel.resolve_model(str(h.runtime.weapon_name(h.weapon_idx))) in ["pistol","deagle","taser"]
		if cached_pistol:return ALSCharacter.Overlay.PISTOL_TWO_HANDED if h.gun_two_hands else ALSCharacter.Overlay.PISTOL_ONE_HANDED
	return ALSCharacter.Overlay.RIFLE

func _resume()->bool:
	if not ensure():return false
	var h=off.host
	if not mapping.bind(driver.feet.skeleton,h.agents[off.actor].rig):last_error=mapping.last_error;return false
	driver.resume_at(off.feet,off.core.yaw,off.core.velocity)
	actor=off.actor;active=true;entry_age=0.0;entry_pose=off.previous_pose.duplicate()
	return true

func _mirror(delta:float,old_feet:Vector3)->void:
	off.core.velocity=driver.velocity
	var proposed:Vector3=driver.locomotion.model.global_position
	var corrected:Vector3=off._actor_slide(old_feet,proposed,delta)
	if corrected.distance_squared_to(proposed)>.0000001:
		driver.global_position+=corrected-proposed
		driver.velocity=off.core.velocity
	off.feet=corrected
	off.core.velocity=(off.feet-old_feet)/maxf(delta,.0001)
	off.core.speed=Vector2(off.core.velocity.x,off.core.velocity.z).length()
	off.core.yaw=driver.locomotion.heading;off.core.phase=driver.locomotion.phase
	var air:bool=not driver.is_on_floor()
	off.core.air_time=off.core.air_time+delta if air else 0.0
	off.core.mode="Mantle" if driver.traversal.action==ALSTraversal.Action.MANTLE else "Air" if air else "Sprint" if driver.gait=="Sprint" else "Run" if driver.gait=="Run" else "Walk" if driver.gait in ["Walk","Crouch walk"] else "Stand"

func _apply_pose(f:PackedFloat32Array,dt:float,armed:bool,traversing:bool,from_als:bool=false)->bool:
	var h=off.host;var id:int=off.actor;var rig:Array=h.agents[id].rig
	entry_age+=dt
	# Capture action ownership before these channels consume their requests.
	var action_pending:bool=not off.gesture.is_empty() or not off.gta_strike.is_empty() or off.gta_queued or not off.melee_action.is_empty() or off.melee_queued or not off.emotes.action.is_empty() or off.emotes.queued_angle>=0.0 or off.emotes.ready_requested or off.emotes.ready_time>0.0 or not off.emotes.gesture_base.is_empty()
	# ALS owns takeoff immediately, even on the first frame after acquisition.
	# The ground-entry blend previously kept the old pelvis height and pose
	# during the first 0.22 s of a jump, leaving the visible feet near the floor.
	if from_als and not driver.is_on_floor():
		entry_age=maxf(entry_age,.22)
	if entry_age<.22 and entry_pose.size()==147:
		var shifted:PackedFloat32Array=entry_pose.duplicate()
		var shift:Vector3=h.recovery._p(f,0)-h.recovery._p(shifted,0);shift.z=0.0
		for i in range(21):h.recovery._write(shifted,i,h.recovery._p(shifted,i)+shift,h.recovery._q(shifted,i))
		f=off.blend(shifted,f,smoothstep(0.0,.22,entry_age))
		for i in range(1,21):h.sandbox.player_tools._reattach(f,f,rig,i,true)
	f=actions.apply(off,f,dt,armed,traversing)
	# ALSFootPlacement has already solved normal grounded locomotion before
	# mapping.sample(). Do not solve both legs or trace the same ground again.
	# Preserve the authored airborne pose. Only correct a mapped sole that
	# would otherwise penetrate a real floor during the last descent ticks.
	# Never pin the airborne feet to the ground or move the pelvis.
	if from_als and not driver.is_on_floor() and not traversing and not actions.full_body and driver.velocity.y<0.0:
		for upper in [1,4]:
			var sole:Vector3=off.sole(f,upper+2,rig)
			if sole.y>driver.global_position.y+.08:continue
			foot_ray.from=sole+Vector3.UP*.35;foot_ray.to=sole-Vector3.UP*.04;foot_ray.collision_mask=1
			var support:Dictionary=h.get_world_3d().direct_space_state.intersect_ray(foot_ray)
			if support.is_empty() or Vector3(support.normal).y<.65:continue
			var height:float=Vector3(support.position).y+.012
			if sole.y<height:
				var goal:=Vector3(sole.x,height,sole.z)
				f=off.leg_ik(f,upper,goal,support.normal,1.0,rig)
	if traversing and driver.traversal.action==ALSTraversal.Action.MANTLE:
		var t:float=driver.traversal._time
		var high:bool=driver.traversal._two_handed
		var contact:float=smoothstep(.45,.60,t) if high else smoothstep(.18,.32,t)
		var release:float=smoothstep(1.27,1.60,t) if high else smoothstep(.76,.92,t)
		var weight:float=contact*(1.0-release)
		for side in range(2 if high else 1):
			var upper:int=14 if side==0 else 18
			var goal:Vector3=mapping.palm_goal(side)
			var existing:Vector3=off.world(h.recovery._p(f,upper+2))
			var bias:Vector3=off.world(off.joint(f,upper+1,rig)-off.joint(f,upper,rig))
			f=off.grip_arm(f,upper,existing.lerp(goal,weight),mapping.hand_axis(side),bias)
	if armed and not traversing:
		# Source overlays own the shoulders/upper body; adapt the final hand grip
		# to the actual physical Phoria weapon and its camera/muzzle parallax.
		f=off.aim_weapon_pose(f,off.world(h.recovery._p(f,20)))
	f=off.gta_punch_tick(f,dt,not armed and not traversing and h.sandbox.fighter_loadout=="Fighter" and driver.is_on_floor())
	f=off.melee_pose_tick(f,dt,not armed and not traversing and driver.is_on_floor())
	if not h.recovery._apply(id,f,off.previous_pose,dt):last_error="Native physical animation rejected pose";off.interrupt(id);return false
	off.previous_pose=f;h.recovery.states[id]["prev"]=f
	direct_pose_actor=id if from_als else -1
	_set_direct_visual(id,from_als and _direct_eligible(id,armed,traversing,action_pending))
	off.viewmodel_revision+=1
	if is_instance_valid(h.cam):off.viewmodel_basis=h.cam.global_basis
	off.fire_delay=maxf(0.0,off.fire_delay-dt)
	var brain=h.sandbox.brain
	if armed and h.sandbox.equipped=="Gun" and brain.player_fire_pending and off.fire_delay<=0.0 and not traversing:
		if not h.runtime.is_severed(id,20) and not h.runtime.is_severed(id,19):brain._shoot_ray(id,h.weapon_idx,f,off.weapon_direction(f))
		brain.player_fire_pending=false;brain.player_fire_at=Vector3.INF;off.fire_delay=h.sandbox.weapon_interval(h.weapon_idx)
	return true

func _custom_parkour(direction:Vector3,armed:bool,dt:float)->bool:
	# Phoria vault/wall-run are explicit extensions. Ordinary movement and ALS
	# mantling never call the old Core.step movement/animation selection loop.
	var h=off.host
	if driver.traversal.action!=ALSTraversal.Action.NONE or off.climb_requested:return false
	var grounded:bool=driver.is_on_floor() if active else off.core.mode!="Air"
	var result:Dictionary=off._special_parkour(direction,grounded,armed,off.jump_requested,dt)
	if result.is_empty():return false
	var was_air:bool=off.core.mode=="Air"
	var old:Vector3=off.feet
	off.core.mode=result.mode
	off.feet=result.get("root",old+Vector3(result.velocity)*dt)
	off.core.velocity=result.velocity
	_set_direct_visual(direct_visual_actor,false)
	direct_pose_actor=-1
	active=false;driver.suspend_intent()
	var f:PackedFloat32Array=off.retarget(str(result.clip),float(result.time),bool(result.loop))
	if f.size()!=147:return false
	f=off._authored_pose(f,result,armed,direction,dt,grounded,was_air,0.0)
	off.jump_requested=false;off.climb_requested=false;off.release_requested=false
	_apply_pose(f,dt,armed,true)
	return true

func tick(move:Vector2,dt:float)->bool:
	var start:int=Time.get_ticks_usec()
	var h=off.host;var id:int=off.actor
	if h.session_mode!=5 or not off.owns(id) or off.flying or off.special_pose or h.recovery.shot_locked(id) or h.recovery.rising(id):suspend();return false
	if not active and not off.parkour_special.is_empty() and is_instance_valid(driver):
		var custom_direction:Vector3=(Vector3(-sin(h.yaw),0,-cos(h.yaw))*move.y+Vector3(cos(h.yaw),0,-sin(h.yaw))*move.x).limit_length(1.0)
		if _custom_parkour(custom_direction,h.sandbox.equipped in ["Gun","Physgun","Toolgun"],dt):return true
	if not active and not _resume():failures+=1;return false
	if actor!=id:suspend();return false
	var forward:=Vector3(-sin(h.yaw),0,-cos(h.yaw));var right:=Vector3(cos(h.yaw),0,-sin(h.yaw))
	var direction:Vector3=(forward*move.y+right*move.x).limit_length(1.0)
	var armed:bool=h.sandbox.equipped in ["Gun","Physgun","Toolgun"]
	if _custom_parkour(direction,armed,dt):return true
	if off.release_requested and driver.traversal.action!=ALSTraversal.Action.NONE:
		off.release_requested=false;off._begin_physical(id,2);suspend();native_handoffs+=1;return true
	var old_feet:Vector3=off.feet
	off.age+=dt
	driver.select_overlay(_overlay())
	driver.drive_intent(dt,direction,wrapf(h.yaw+PI,-PI,PI),-h.pitch,h.sandbox.player_tools.crouched,h.sandbox.sprint or PCBindings.down("sprint"),off.jump_requested,off.climb_requested,armed,walk_requested or PCBindings.down("walk"),PCBindings.down("forward") and move.y>.01 and move.is_normalized())
	off.jump_requested=false;off.climb_requested=false;off.release_requested=false
	h.sandbox.player_tools.crouched=driver.locomotion.crouched
	for i in range(driver.get_slide_collision_count()):
		var collision:KinematicCollision3D=driver.get_slide_collision(i)
		var body:Variant=collision.get_collider()
		if body is RigidBody3D and not body.freeze and not bool(body.get_meta("map_geometry",false)):
			var approach:float=maxf(0.0,-direction.dot(collision.get_normal())*driver._gait_speed(false,h.sandbox.sprint))
			var mass:float=(65.0*body.mass)/(65.0+body.mass)
			body.apply_impulse(-collision.get_normal()*minf(approach*mass*.28,body.mass*.35),collision.get_position()-body.global_position)
	_mirror(dt,old_feet)
	if driver.landing_pending:
		driver.landing_pending=false
		if driver.landing_speed>6.5:
			h.agents[id]["health"]=maxf(0.0,float(h.agents[id]["health"])-(driver.landing_speed-6.5)*8.0)
			if not h.sandbox._alive(id):h.runtime.set_dead(id,1);off.interrupt(id);suspend();return true
	if driver.native_requested:
		off.core.velocity=driver.native_momentum
		off._begin_physical(id,2);suspend();native_handoffs+=1;return true
	# The mapper reuses its output buffer. Each accepted frame must own a
	# snapshot so previous-pose velocity and renderer change detection cannot
	# alias the next sample (which otherwise leaves the visible mesh frozen).
	var f:PackedFloat32Array=mapping.sample().duplicate()
	if f.size()!=147:last_error=mapping.last_error;failures+=1;suspend();return false
	var traversing:bool=driver.traversal.action!=ALSTraversal.Action.NONE
	if not _apply_pose(f,dt,armed,traversing,true):failures+=1;suspend();return true
	modes[driver.gait]=true
	if traversing:mantle_frames+=int(driver.traversal.action==ALSTraversal.Action.MANTLE)
	samples+=1;last_error=""
	var elapsed:int=Time.get_ticks_usec()-start;sample_total_us+=elapsed;sample_max_us=maxi(sample_max_us,elapsed)
	return true
