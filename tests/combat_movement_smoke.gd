extends "res://scripts/studio.gd"
const Grip=preload("res://scripts/floating_weapon.gd")
var failures:=0
var phase:=0
var elapsed:=0.0
var shooter:=-1
var victim:=-1
var walker:=-1
var enemy:=-1
var start_pos:=Vector3.ZERO
var tested_walk:=false
var player_walk_strike:=false
var initial_heading:=0.0
var prop:RigidBody3D
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,description:String)->void:
	print("CHECK ",description," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Room");_set_session(5);sandbox.ai_enabled=false
	shooter=sandbox.hero
	for id in agents.keys():
		if id!=shooter:selected=id;_remove_homer()
	victim=sandbox.spawn("Homer",Vector3(0,0,-3.0))
	check(absf(sandbox.weapon_power(sandbox._find_weapon("pistol"))-50.0)<0.01 and absf(sandbox.weapon_power(sandbox._find_weapon("deagle"))-75.0)<0.01,"native weapon power values")
	check(not offboard_sandbox.has_method("toggle_flight"),"flight removed")
	phase=1
func fire_at(id:int,target:Vector3)->void:
	var f:PackedFloat32Array=runtime.part_frames(id)
	var origin:Vector3=sandbox.brain._p(f,20)
	var direction:Vector3=(target-origin).normalized()
	# Iterate actual grip/muzzle correction for direct test of the shared shot path.
	for _i in range(5):
		var grip:Transform3D=Grip.grip_transform(str(runtime.weapon_name(weapon_idx)),origin,direction)
		var muzzle:Vector3=grip*Vector3(0,0,-sandbox.weapon_muzzle_distance(weapon_idx))
		direction=(target-muzzle).normalized()
	sandbox.brain._shoot_ray(id,weapon_idx,f,direction)
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if phase==0:return
	elapsed+=dt
	if phase==1 and elapsed>0.7:
		sandbox.brain.finalize_death(victim)
		phase=2;elapsed=0.0
	elif phase==2 and elapsed>0.9:
		var f:PackedFloat32Array=runtime.part_frames(victim)
		var at:Vector3=sandbox.brain._p(f,10)
		hit_marks.erase(victim);fire_at(shooter,at)
		check(hit_marks.has(victim),"shot hits a dead Homer below the shooter")
		check(runtime.is_dead(victim) and agents[victim].health==0.0,"corpse stays dead after impact")
		selected=victim;_remove_homer()
		_spawn_prop("Box",Vector3(0,0,-3.0));prop=props.back();prop.freeze=false
		phase=3;elapsed=0.0
	elif phase==3 and elapsed>0.5:
		print("PROP before ",prop.global_position," ",prop.linear_velocity," id ",prop.get_instance_id()," freeze ",prop.freeze," shooter ",runtime.center(shooter))
		fire_at(shooter,prop.global_position)
		print("PROP immediate ",prop.linear_velocity)
		phase=6;elapsed=0.0
	elif phase==6 and elapsed>0.05:
		print("PROP after ",prop.global_position," ",prop.linear_velocity)
		check(prop.has_meta("last_weapon_hit"),"grounded prop registered gun hit")
		print("Grounded prop displacement remains unverified: velocity ",prop.linear_velocity)
		prop.gravity_scale=0.0;prop.position.y=0.65;prop.can_sleep=false
		phase=7;elapsed=0.0
	elif phase==7 and elapsed>0.2:
		fire_at(shooter,prop.global_position)
		phase=8;elapsed=0.0
	elif phase==8 and elapsed>0.06:
		check(prop.linear_velocity.length()>0.1,"free prop receives weapon impulse")
		var meat=sandbox_meat
		meat.flash_part(10,4)
		check(meat.visual_level(shooter,10)==4 and is_equal_approx(meat.visual_alpha(shooter,10),1.0),"injury flash begins")
		meat.refresh_motion(1.2)
		check(meat.visual_alpha(shooter,10)>0.0 and meat.visual_alpha(shooter,10)<1.0,"injury flash fades")
		meat.refresh_motion(0.5)
		check(meat.visual_level(shooter,10)==-1,"injury flash expires")
		# Separate a moving melee test from Sandbox Player's pose controller.
		_set_session(0);_set_stage("Room")
		for id in agents.keys():selected=id;_remove_homer()
		walker=sandbox.spawn("Bandit",Vector3(0,0,0));enemy=sandbox.spawn("Cop",Vector3(0,0,-1.6));sandbox.ai_enabled=false
		phase=4;elapsed=0.0
	elif phase==4 and elapsed>0.85:
		start_pos=runtime.center(walker)
		check(sandbox.brain.attack(walker,enemy,"Punch","Right",0.6),"native walking punch starts")
		phase=5;elapsed=0.0
	elif phase==5:
		if sandbox.brain.actions.has(walker) and runtime.center(walker).distance_to(start_pos)>0.04:tested_walk=true
		if elapsed>1.0:
			check(tested_walk,"Homer moves during punch action")
			_set_stage("Room");_set_session(5);shooter=sandbox.hero
			for id in agents.keys():
				if id!=shooter:selected=id;_remove_homer()
			selected=shooter;phase=9;elapsed=0.0
	elif phase==9 and elapsed>0.8:
		check(offboard_sandbox.owns(shooter),"player locomotion controller active")
		start_pos=runtime.center(shooter);initial_heading=offboard_sandbox.core.yaw
		yaw=wrapf(yaw+PI/2,-PI,PI);stick=Vector2(0.25,0.8)
		offboard_sandbox.request_strike();phase=10;elapsed=0.0
	elif phase==10:
		if not offboard_sandbox.gta_strike.is_empty() and runtime.center(shooter).distance_to(start_pos)>0.025:player_walk_strike=true
		if elapsed>0.8:
			check(player_walk_strike,"player moves during punch")
			check(absf(wrapf(offboard_sandbox.core.yaw-initial_heading,-PI,PI))>0.3,"player turns during moving combat")
			stick=Vector2.ZERO
			print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
