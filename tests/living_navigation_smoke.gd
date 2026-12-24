extends "res://scripts/studio.gd"
var failures:=0
var phase:=0
var elapsed:=0.0
var citizen:=-1
var origin:=Vector3.ZERO
var goal:=Vector3.ZERO
var car:RigidBody3D
var saw_detour:=false
var passed_obstacle:=false
var reached_goal:=false
var saw_car_reaction:=false
var moving_prop:RigidBody3D
var saw_prop_release:=false
var quiet_id:=-1
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	citizen=sandbox.spawn("Smart Civilian",Vector3(0,0,0))
	sandbox.ai_enabled=false;sandbox.brain.situational_learning=false
	var l=sandbox.brain.living;l.auto_incidents=false
	var pr:Dictionary=l.profiles[citizen];pr.curiosity=0.0;pr.next_social=10000.0;pr.until=10000.0;pr.next_bench=10000.0
	# Frozen crate-style obstruction must not be walked through.
	_box_static(Vector3(0,.8,2.0),Vector3(1.8,1.6,1.0),_material(Color.DARK_GRAY),true)
	goal=Vector3(0,0,5);phase=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if phase==0:return
	elapsed+=dt
	var br=sandbox.brain;var l=br.living;var b:Dictionary=sandbox.brains.get(citizen,{})
	if phase==1 and elapsed>1.0:
		origin=runtime.center(citizen);b.goal=goal;sandbox.ai_enabled=true;phase=2;elapsed=0.0
	elif phase==2:
		var pos:Vector3=runtime.center(citizen)
		if absf(pos.x)>1.0:saw_detour=true
		if pos.z>2.75:passed_obstacle=true
		if Vector2(pos.x,pos.z).distance_to(Vector2(goal.x,goal.z))<.55:reached_goal=true
		if reached_goal or elapsed>8.0:
			check(saw_detour,"pedestrian takes detour around obstacle")
			check(passed_obstacle,"pedestrian gets past obstacle")
			check(reached_goal,"pedestrian reaches original destination")
			print("NAV POSITION ",pos," GOAL ",goal)
			# A real vehicle is placed on a clear course toward the pedestrian.
			_spawn_taxi(Vector3(pos.x+5.0,0,pos.z),true);car=props.back();phase=3;elapsed=0.0
			l.profiles[citizen].until=10000.0;b.goal=pos
	elif phase==3 and elapsed>0.6:
		var p:Vector3=runtime.center(citizen)
		car.global_position=Vector3(p.x+4,car.global_position.y,p.z)
		car.linear_velocity=Vector3(-4,0,0)
		l.profiles[citizen]["traffic_sample"]=0.0
		check(l.traffic_reaction(citizen,b,p),"approaching car recognized")
		check(b.state=="Avoiding moving vehicle" and b.move.length()>0.0,"vehicle reaction requests animated evasive movement")
		phase=4;elapsed=0.0
	elif phase==4:
		if b.state=="Avoiding moving vehicle":saw_car_reaction=true
		if elapsed>0.45:
			check(saw_car_reaction,"vehicle reaction persists through decision ticks")
			car.freeze=true;car.global_position+=Vector3(10,0,0)
			phase=5;elapsed=0.0
	elif phase==5 and elapsed>1.8:
		check(l.motion.owns(citizen),"authored control before contact")
		if l.motion.owns(citizen):
			var part:Vector3=br._p(runtime.part_frames(citizen),10)
			br._melee_contact(citizen,10,part,Vector3(12,0,0),2.0,1.0,-1)
			check(not l.motion.owns(citizen) and not recovery.active(citizen),"contact releases authored pose to same native body")
			check(float(recovery.native_reaction_hold.get(citizen,0.0))>0.0,"native interruption grace period")
		phase=7;elapsed=0.0
	elif phase==7 and elapsed>1.8:
		if l.motion.owns(citizen):
			var at:Vector3=runtime.center(citizen)
			_spawn_prop("Heavy block",Vector3(at.x+1.2,at.y-.38,at.z));moving_prop=props.back()
			moving_prop.gravity_scale=0.0;moving_prop.linear_velocity=Vector3(-6.0,0,0)
			phase=8;elapsed=0.0
		elif elapsed>4.0:
			check(false,"authored body reacquires after impact");phase=8;elapsed=0.0
	elif phase==8:
		if float(b.get("physical_interruption_until",0.0))>br.time:saw_prop_release=true
		if elapsed>.5:
			check(saw_prop_release,"moving prop releases authored NPC to Euphoria")
			_set_stage("Living City XXL");_set_session(0)
			phase=6;elapsed=0.0
	elif phase==6 and elapsed>0.5:
		var planner=sandbox.brain.exploration
		var waypoint:Vector3=planner.city_waypoint(777,Vector3(-20,0,-12),Vector3(-20,0,-34))
		check(planner.city_grid!=null and planner.city_grid.is_point_solid(Vector2i(-10,-12)),"city building blocked on grid")
		var route:Array=planner.city_routes.get(777,{}).get("points",[])
		check(route.size()>3,"cached city-scale route around building")
		var clear:=true
		for cell in route:
			if planner.city_grid.is_point_solid(cell):clear=false
		check(clear and waypoint.is_finite(),"route uses only unblocked grid nodes")
		quiet_id=sandbox.spawn("Smart Stealth Criminal",Vector3(2,0,3))
		check(l.has(quiet_id) and bool(l.profiles[quiet_id].get("quiet_variant",false)),"quiet criminal spawn variant registered")
		var quiet_brain:Dictionary=sandbox.brains[quiet_id];l._go(quiet_id,quiet_brain,runtime.center(quiet_id),Vector3(5,0,3),false,"Exploring")
		check(quiet_brain.state=="Quiet patrol" and quiet_brain.get("living_expression","")=="Low profile","quiet variant uses authored low profile layer")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
