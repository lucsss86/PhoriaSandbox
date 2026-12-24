extends "res://scripts/studio.gd"
var stage_idx:=0
var elapsed:=0.0
var phase:=0
var subject_id:=-1
var hero_id:=-1
var failures:=0
var observed:=false
var pose_seen:=false
var best_alignment:=-1.0
var role_names=["Smart Civilian","Smart Cop","Smart Criminal"]
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room");_set_session(5)
	hero_id=sandbox.hero
	for id in agents.keys():
		if id!=hero_id:selected=id;_remove_homer()
	subject_id=sandbox.spawn(role_names[stage_idx],Vector3(0,0,-3.0))
	sandbox.ai_enabled=false
	var br=sandbox.brain;var l=br.living
	l.auto_incidents=false;br.situational_learning=false;l.incidents.clear();l.pending.clear()
	var pr:Dictionary=l.profiles[subject_id];pr.curiosity=0.0;pr.next_social=10000.;pr.until=10000.;pr.courage=.15 if stage_idx==0 else .88
	sandbox.brains[subject_id].temperament.courage=pr.courage
	sandbox.brains[subject_id].goal=runtime.center(subject_id)
	if stage_idx==2:sandbox.role_weapon[subject_id]=sandbox._find_weapon("pistol")
	selected=hero_id;_set_tool("Hero shoot");phase=1;elapsed=0.;observed=false;pose_seen=false;best_alignment=-1.
func _physics_process(dt:float)->void:
	if phase==2 and agents.has(subject_id) and agents.has(hero_id):
		cam.global_position=runtime.center(hero_id)+Vector3(.65,.45,1.0)
		cam.look_at(runtime.center(subject_id),Vector3.UP)
	super._physics_process(dt)
	if phase==0:return
	elapsed+=dt
	var br=sandbox.brain;var l=br.living
	if phase==1 and elapsed>.85:
		sandbox.ai_enabled=true;phase=2;elapsed=0.
	elif phase==2:
		# Exercise the same observation endpoint called by the camera/muzzle controller.
		# Point to the live subject_id each sample; no fabricated threat record or action.
		# The regular game camera aim path emits the observation.
		if int(elapsed*60)%60==0:print("AIM DEBUG ",br._camera_target(Vector2.INF)," actual ",runtime.center(subject_id)," observer ",br.emotions.aim_victim)
		var b:Dictionary=sandbox.brains[subject_id];var a:Dictionary=br.actions.get(subject_id,{})
		var f:PackedFloat32Array=runtime.part_frames(subject_id)
		if bool(b.get("danger_response",{}).get("direct",false)):observed=true
		if stage_idx==0:
			if b.get("state","") in ["Giving up","Backing away","Witness / Hands up"] and f.size()==147 and (br._p(f,20).y>br._p(f,10).y or br._p(f,16).y>br._p(f,10).y):pose_seen=true
		else:
			if a.get("target",-1)==hero_id and a.get("kind","") in ["Threaten","Gun aim"]:
				best_alignment=maxf(best_alignment,float(a.get("aim_alignment",-1.0)))
				if bool(a.get("aim_raised",false)):pose_seen=true
		if elapsed>4.5:
			print("ROLE ",role_names[stage_idx]," state=",b.state," choice=",l.profiles[subject_id].get("direct_choice","")," align=",best_alignment)
			check(observed,role_names[stage_idx]+" perceived direct aim")
			check(pose_seen,role_names[stage_idx]+" actual raised arm response")
			check(not l.motion.owns(subject_id),role_names[stage_idx]+" native body ownership")
			stage_idx+=1
			if stage_idx>=role_names.size():print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0);phase=0
			else:begin()
