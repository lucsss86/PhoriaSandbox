extends "res://scripts/studio.gd"
var failures:=0
var phase:=0
var elapsed:=0.0
var cop_id:=-1
var casualty_id:=-1
var walker_id:=-1
var start_pos:=Vector3.ZERO
var initial_heading:=0.0
var min_angle:=PI
var clip_seen:=false
var check_seen:=false
var crouch_seen:=false
var report_seen:=false
var still_alive:=true
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	walker_id=sandbox.spawn("Smart Civilian",Vector3.ZERO)
	sandbox.ai_enabled=false;sandbox.brain.living.auto_incidents=false;sandbox.brain.situational_learning=false
	var pr:Dictionary=sandbox.brain.living.profiles[walker_id];pr.curiosity=0.0;pr.next_social=10000.;pr.until=10000.
	phase=1;elapsed=0.
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if phase==0:return
	elapsed+=dt
	var br=sandbox.brain;var l=br.living
	if phase==1 and elapsed>1.0:
		start_pos=runtime.center(walker_id);initial_heading=recovery._body_heading(runtime.part_frames(walker_id))
		sandbox.brains[walker_id].goal=start_pos+Vector3(4,0,0);sandbox.ai_enabled=true;phase=2;elapsed=0.
	elif phase==2:
		var f:PackedFloat32Array=runtime.part_frames(walker_id)
		var d:Dictionary=l.motion.physical_layers.get(walker_id,{})
		if str(d.get("clip","")).contains("WALK"):clip_seen=true
		if f.size()==147:min_angle=minf(min_angle,absf(wrapf(-PI/2-recovery._body_heading(f),-PI,PI)))
		if elapsed>4.0:
			print("WALK ",runtime.center(walker_id)-start_pos," min yaw error ",min_angle," initial ",initial_heading)
			check(not l.motion.owns(walker_id),"native body never replaced with authored locomotion")
			check(clip_seen,"Skate locomotion clip contributes muscle targets")
			check(runtime.center(walker_id).distance_to(start_pos)>.4,"physical NPC locomotion")
			check(min_angle<.6,"physical turning toward destination")
			for id in agents.keys():selected=id;_remove_homer()
			cop_id=sandbox.spawn("Smart Cop",Vector3(0,0,0));casualty_id=sandbox.spawn("Homer",Vector3(0,0,-.65))
			sandbox.ai_enabled=false;l.incidents.clear();l.pending.clear();l.assistance_reports.clear()
			l.profiles[cop_id].curiosity=0.0;l.profiles[cop_id].next_social=10000.;l.profiles[cop_id].until=10000.
			phase=3;elapsed=0.
	elif phase==3 and elapsed>.8:
		br.finalize_death(casualty_id);phase=4;elapsed=0.
	elif phase==4 and elapsed>1.0:
		sandbox.ai_enabled=true;phase=5;elapsed=0.
	elif phase==5:
		var b:Dictionary=sandbox.brains[cop_id];var a:Dictionary=b.get("aid",{})
		if int(elapsed*60)%60==0:print("AID DEBUG ",b.state," ",a," fear ",b.get("fear",0.0)," dead ",runtime.is_dead(casualty_id)," task ",runtime.task_running(casualty_id)," p ",runtime.center(cop_id)," corpse ",runtime.center(casualty_id)," hostile ",br.hostile(cop_id,casualty_id)," vis ",sandbox._visible(runtime.center(cop_id)+Vector3.UP*.35,runtime.center(casualty_id)+Vector3.UP*.25))
		if a.get("phase","")=="Pulse check":check_seen=true
		if br.emotions.owns(cop_id) and agents[cop_id].has("crouch_height"):crouch_seen=true
		if l.assistance_reports.size()>0:report_seen=true
		if elapsed>17.0 or (report_seen and a.is_empty()):
			print("AID ",a," state ",b.state," report count ",l.assistance_reports.size())
			check(check_seen,"officer enters casualty pulse-check state")
			check(crouch_seen,"physical crouch muscle overlay active")
			check(report_seen,"assistance sent to dispatch ledger")
			check(runtime.is_dead(casualty_id),"casualty state unchanged")
			check(a.is_empty(),"officer completes casualty check")
			print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
