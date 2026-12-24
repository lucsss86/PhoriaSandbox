extends "res://scripts/studio.gd"
var failures:=0
var t:=0.0
var phase:=0
var officer:=-1
var suspect:=-1
var witness:=-1
var victim:=-1
var saw_challenge:=false
var saw_resist:=false
var saw_expression:=false
var saw_shots:=false
var saw_surrender:=false
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	officer=sandbox.spawn("Smart Cop",Vector3(-2,0,-2));suspect=sandbox.spawn("Smart Bandit",Vector3(2,0,-2));witness=sandbox.spawn("Smart Civilian",Vector3(0,0,1));victim=sandbox.spawn("Smart Civilian",Vector3(2,0,1))
	var living=sandbox.brain.living
	living.auto_incidents=false;sandbox.ai_enabled=false;sandbox.brain.situational_learning=false
	for id in living.profiles:
		var pr:Dictionary=living.profiles[id];pr.curiosity=0.0;pr.next_social=10000.0;pr.until=10000.0
		sandbox.brains[id].goal=runtime.center(id)
	living.profiles[suspect].courage=.95;living.profiles[witness].courage=.15;living.profiles[witness].expressiveness=.9
	phase=1
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if phase==0:return
	t+=dt
	var br=sandbox.brain;var l=br.living
	if phase==1 and t>1.0:
		l.witness_event(victim,suspect,runtime.center(victim),3)
		check(float(l.profiles[suspect].get("own_incident_until",0.0))>br.time,"actor records its own incident")
		sandbox.ai_enabled=true;phase=2;t=0.0
	elif phase==2:
		var a:Dictionary=br.actions.get(officer,{})
		if a.get("kind","")=="Threaten" and a.get("target",-1)==suspect:saw_challenge=true
		if l.profiles[suspect].get("encounter_choice","")=="Resist":saw_resist=true
		if not l.motion.owns(witness) and float(l.motion.physical_layers.get(witness,{}).get("expression_weight",0.0))>.4:saw_expression=true
		if int(a.get("shots",0))>0 or int(br.actions.get(suspect,{}).get("shots",0))>0:saw_shots=true
		if t>5.5:
			check(saw_challenge,"officer challenges known suspect before firing")
			check(saw_resist,"suspect recognizes officer encounter")
			check(saw_expression,"witness expression layered over native balance")
			print("FIRING OBSERVED ",saw_shots," HEALTH ",agents[officer].health," ",agents[suspect].health)
			for id in agents.keys():selected=id;_remove_homer()
			officer=sandbox.spawn("Smart Cop",Vector3(-2,0,-2));suspect=sandbox.spawn("Smart Bandit",Vector3(2,0,-2));victim=sandbox.spawn("Smart Civilian",Vector3(2,0,1))
			sandbox.ai_enabled=false;l.incidents.clear();l.pending.clear();l.profiles[suspect].courage=.1
			for id in l.profiles:
				l.profiles[id].curiosity=0.0;l.profiles[id].next_social=10000.0;l.profiles[id].until=10000.0;sandbox.brains[id].goal=runtime.center(id)
			phase=3;t=0
	elif phase==3 and t>1.0:
		l.witness_event(victim,suspect,runtime.center(victim),3);sandbox.ai_enabled=true;phase=4;t=0
	elif phase==4:
		if l.profiles[suspect].get("encounter_choice","")=="Hands up" and br.threats.surrendering(suspect):saw_surrender=true
		if t>4.5:
			print("SURRENDER DEBUG ",l.profiles[suspect].get("encounter_choice","")," ",sandbox.brains[suspect].get("danger_response",{})," ",sandbox.brains[officer].state)
			check(saw_surrender,"low courage suspect chooses surrender")
			print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
