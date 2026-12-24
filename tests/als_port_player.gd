extends "res://scripts/studio.gd"
var ticks:=0
var hero:=-1
var failures:=0
var start:=Vector3.ZERO
var max_distance:=0.0
var anchor_error:=0.0
var below_floor:=0.0
var samples_before_shot:=-1
var shot_frames:=0
var profile:String=""
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;printerr("PORT_FAIL ",label)
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");running=false
	if is_instance_valid(frontend):frontend.root.hide()
	profile="ALS" if "--als" in OS.get_cmdline_user_args() else "Wilma" if "--wilma" in OS.get_cmdline_user_args() else "Fred" if "--fred" in OS.get_cmdline_user_args() else "Homer"
	select_character_model(profile);_set_session(5);sandbox.ai_enabled=false;auto_recovery=false
	if "--als-custom" in OS.get_cmdline_user_args():
		profile="ALS";select_character_model(profile)
		selected=sandbox.hero;_remove_homer()
		sandbox.spawn("Hero",Vector3.ZERO,"Custom",0,PackedFloat32Array([1.1,1.3,1.15,1.2,1.1,1.05,90,0]))
		assert(agents[sandbox.hero].body=="Custom")
	hero=sandbox.hero;start=runtime.center(hero);yaw=0;pitch=0;running=true
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero<0:return
	ticks+=1
	var off=offboard_sandbox;var port=off.player_port
	if ticks==40:stick=Vector2(0,1)
	if ticks==100:sandbox.sprint=true
	if ticks==160:sandbox.sprint=false;stick=Vector2.ZERO
	if ticks==200:_select_wheel_weapon("Gun:"+str(sandbox._find_weapon("ak47")));stick=Vector2(1,0)
	if ticks==260:stick=Vector2(0,-1)
	if ticks==320:sandbox.player_tools.crouched=true;stick=Vector2(-1,0)
	if ticks==400:stick=Vector2.ZERO
	if ticks==440:sandbox.player_tools.crouched=false
	if ticks==480:
		check(port.samples>400,"real port movement samples")
		check(off.legacy_movement_steps==0,"old clip adapter never ran")
		check(port.driver.get_node("Model/ALS/Skeleton3D").get_children().filter(func(n):return n is PhysicalBoneSimulator3D).is_empty(),"no competing Godot physical skeleton")
		var f:PackedFloat32Array=runtime.part_frames(hero)
		recovery.shot_interrupt(hero);_release_native_authority(hero);runtime.shot(hero,10,recovery._p(f,10),Vector3.RIGHT,8.0);samples_before_shot=port.samples
	if ticks>480 and ticks<540 and recovery.shot_locked(hero):
		shot_frames+=1;check(port.samples==samples_before_shot,"native shot authority")
	if off.owns(hero) and off.previous_pose.size()==147:
		var f:PackedFloat32Array=off.previous_pose;var rig:Array=agents[hero].rig
		max_distance=maxf(max_distance,runtime.center(hero).distance_to(start))
		for k in range(1,21):
			var p:int=int(rig[k].parent)
			var a:Vector3=recovery._p(f,k)+recovery._q(f,k)*port.mapping.vec(rig[k].anchor)
			var b:Vector3=recovery._p(f,p)+recovery._q(f,p)*port.mapping.vec(rig[k].anchor_parent)
			check(a.is_finite() and b.is_finite(),"finite skeleton")
			anchor_error=maxf(anchor_error,a.distance_to(b))
		for foot in [3,6]:
			var low:float=off.sole(f,foot,rig).y
			if low<below_floor-.005 and port.active:
				print("SOLE_TRACE frame=",ticks," foot=",foot," y=",low," gait=",port.driver.gait," floor=",port.driver.is_on_floor()," goal=",port.mapping.sole_goal(0 if foot==3 else 1,port.driver.global_position)," hip=",recovery._p(f,0))
			below_floor=minf(below_floor,low)
	if ticks==560:
		check(port.failures==0,"controller failures "+port.last_error)
		check(max_distance>4.0,"ALS motor displaced the player")
		check(shot_frames>4,"observed shot ownership")
		check(anchor_error<.0001,"connected rig")
		check(below_floor>-.015,"physical feet do not clip through floor")
		print("ALS_PORT_PLAYER_RESULT ",JSON.stringify({"profile":profile,"failures":failures,"samples":port.samples,"modes":port.modes.keys(),"distance":max_distance,"anchor_error_m":anchor_error,"lowest_sole_y":below_floor,"native_shot_frames":shot_frames,"mean_us":port.sample_total_us/maxi(port.samples,1),"max_us":port.sample_max_us}))
		get_tree().quit(1 if failures else 0)
