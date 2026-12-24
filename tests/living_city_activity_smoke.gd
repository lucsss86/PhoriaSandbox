extends "res://scripts/studio.gd"
var failures:=0
var phase:=0
var t:=0.0
var sitter:=-1
var wounded:=-1
var seat_checked:=false
var wound_checked:=false
var seat_geometry:=false
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Living City XXL")
	for id in agents.keys():selected=id;_remove_homer()
	sitter=sandbox.spawn("Smart Civilian",city.benches[0].approach)
	wounded=sandbox.spawn("Smart Civilian",Vector3(0,0,3))
	sandbox.ai_enabled=false
	phase=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if phase==0:return
	t+=dt
	var living=sandbox.brain.living
	if phase==1 and t>1.5:
		sandbox.ai_enabled=true
		living.profiles[sitter].curiosity=0.0
		living.profiles[sitter].next_social=100.0
		living.profiles[sitter].bench=0;living.profiles[sitter].bench_until=100.0
		injuries.hit(wounded,15,runtime.center(wounded),30.0,false)
		# Verify wound is retained separately from the transient highlight.
		check(injuries.lasting_wound(wounded)>0.22,"persistent wound data")
		living.profiles[wounded].curiosity=0.0;living.profiles[wounded].next_social=100.0
		phase=2;t=0.0
	elif phase==2:
		if living.motion.seated_actors.has(sitter) and sandbox.brains[sitter].state=="Sitting on bench":
			seat_checked=true
			var d:Dictionary=living.motion.seated_actors[sitter]
			if float(d.age)>1.0:
				var f:PackedFloat32Array=runtime.part_frames(sitter);var p:Vector3=sandbox.brain._p(f,0);var k:Vector3=sandbox.brain._p(f,2);var a:Vector3=sandbox.brain._p(f,3)
				var seat:Vector3=city.benches[0].seat
				if not seat_geometry:print("SEAT CHECK GEOMETRY ",p," ",k," ",a," ",seat)
				seat_geometry=absf(p.y-seat.y-.13)<.08 and k.z>p.z+.15 and a.y<k.y-.14 and absf(p.x-seat.x)<.15
		if sandbox.brains[wounded].get("wound_motion",false):wound_checked=true
		if t>7.0:
			check(seat_checked,"autonomous bench sitting animation")
			check(seat_geometry,"seated pelvis aligned with seat, knees forward and shins down")
			check(wound_checked,"contextual wound motion after native recovery")
			if living.motion.seated_actors.has(sitter):living.motion.seated_actors[sitter].until=0.0
			phase=3;t=0.0
	elif phase==3 and t>2.0:
		check(not living.motion.seated_actors.has(sitter),"bench stand-up returns ownership")
		check(runtime.part_frames(sitter).size()==147,"native body valid after seat")
		print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
