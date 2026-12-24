extends "res://scripts/studio.gd"
var failures:int=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("run_test")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func run_test()->void:
	_set_stage("Empty");_set_session(0);running=false
	for id in agents.keys():selected=id;_remove_homer()
	sandbox.ai_enabled=true
	var b=sandbox.brain;var c=b.cortex;var social=c.social;var percep=c.perception
	b.rng.seed=22931
	var hostile_id:int=sandbox.spawn("Smart Terrorist",Vector3(0,0,0))
	var officer:int=sandbox.spawn("Smart Cop",Vector3(0,0,2))
	var other:int=sandbox.spawn("Smart Civilian",Vector3(2,0,0))
	var civilian:int=sandbox.spawn("Smart Civilian",Vector3(1,0,1))
	check(float(b.living.profiles[hostile_id].aggression)>=.96,"high-conflict role temperament")
	check(b._gun(hostile_id,officer,true),"existing native encounter begins")
	check(social.owns_event(hostile_id,officer) and social.active_participant(hostile_id,officer),"own fight recorded immediately")
	b.finish(hostile_id)
	check(social.active_participant(hostile_id,officer),"fight memory survives action transition")
	var m:Dictionary=c.mind(hostile_id)
	c.reply(hostile_id,"Were you involved?")
	check(m.last in c.Language.BANK.own_incident,"participant gives first-person account")
	social.witness(officer,other,runtime.center(officer),false)
	check(not m.has("incident") and not sandbox.brains[hostile_id].has("aid"),"not misclassified as bystander to own fight")
	check(not b.emotions.on_loss(hostile_id,officer,other,runtime.center(officer)),"no accidental mourning own encounter")
	c.danger(hostile_id,{"source":officer,"direct":false,"pressure":.55})
	check(m.danger_key=="","known fight sound not treated as unexplained")
	c.danger(hostile_id,{"source":other,"direct":true,"pressure":.75})
	check(not m.danger_key.is_empty(),"unrelated direct threat still recognized")
	social.shot_pain(civilian,hostile_id,25.0)
	var hurt:Dictionary=c.mind(civilian);var first:String=hurt.last
	check(float(hurt.pain)>.5 and first in c.Language.BANK.pain or first in c.Language.BANK.pain_followup,"expanded immediate pain bank")
	hurt.next_pain_line=c.clock;hurt.speech_at=c.clock;hurt.pain=1.0
	social.update_pain(civilian,hurt)
	# A later pain line is probabilistic; simulate multiple independent elapsed intervals.
	for i in range(8):
		if hurt.last!=first:break
		c.clock+=5.0;hurt.next_pain_line=c.clock;hurt.speech_at=c.clock;social.update_pain(civilian,hurt)
	check(hurt.last!=first and hurt.last in c.Language.BANK.pain_followup,"persistent pain speech varies")
	check(c.Language.classify("What happened?")=="incident" and c.Language.classify("Are you hurt?")=="mood","new contextual question intents")
	check(c.Language.PROMPTS.size()==12 and c.Language.variant_count()>10752,"dialogue expanded without removing categories")
	_spawn_prop("Block",Vector3(.3,1.0,.3))
	var prop:RigidBody3D=props.back()
	var at:Vector3=runtime.center(civilian)
	var normal:Vector3=percep._nearest(prop,at)
	percep._start_sample()
	check(percep._nearest(prop,at).is_equal_approx(normal),"cached nearest geometry matches fresh geometry")
	var eye:Vector3=percep.eye(civilian)
	check(percep.eye(civilian)==eye and percep.sample_poses.size()==1 and percep.sample_geometry.size()==1,"repeated reads share one pose and geometry entry")
	percep._end_sample()
	check(percep.sample_poses.is_empty() and percep.sample_geometry.is_empty(),"cache invalidates at sample boundary")
	var original:Vector3=prop.global_position;prop.global_position+=Vector3(3,0,0)
	check(not percep._nearest(prop,at).is_equal_approx(normal),"moved prop uses fresh transform")
	prop.global_position=original
	# Compare equivalent cached/uncached nearest-point queries in the same process.
	var elapsed:Array=[]
	for mode in [false,true]:
		if mode:percep._start_sample()
		var start:int=Time.get_ticks_usec();var sum:Vector3=Vector3.ZERO
		for i in range(10000):sum+=percep._nearest(prop,at+Vector3(float(i%10)*.01,0,0))
		elapsed.append(Time.get_ticks_usec()-start)
		if mode:percep._end_sample()
		print("GEOMETRY_BENCH ",mode," ",elapsed.back()," us checksum ",sum)
	# Validate gzip codec against exact original bytes; actual exported PCK is tested separately.
	var path:String="res://assets/animations/clips.json"
	var raw:PackedByteArray=FileAccess.get_file_as_bytes(path)
	var zip:PackedByteArray=raw.compress(FileAccess.COMPRESSION_GZIP)
	check(zip.decompress_dynamic(raw.size(),FileAccess.COMPRESSION_GZIP)==raw,"animation compression is byte-identical")
	check(preload("res://scripts/lossless_asset.gd").text(path)==raw.get_string_from_utf8(),"normal editor asset loading preserved")
	running=true
	for i in range(90):await get_tree().physics_frame
	check(runtime.center(civilian).is_finite(),"native simulation still runs")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
