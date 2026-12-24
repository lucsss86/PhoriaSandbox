extends "res://scripts/studio.gd"
class ContactRuntime extends RefCounted:
	var f:=PackedFloat32Array()
	var m:=PackedFloat32Array()
	var touching:bool=true
	func _init()->void:
		f.resize(147);m.resize(126)
		for i in range(21):f[i*7+6]=1.0;f[i*7+2]=0.08
		m[0]=1.0
	func part_frames(_id:int)->PackedFloat32Array:return f
	func part_motion(_id:int)->PackedFloat32Array:return m
	func contact(_id:int,_part:int)->bool:return touching
	func is_fallen(_id:int)->bool:return true
	func is_severed(_id:int,_part:int)->bool:return false
class ContactHost extends Node3D:
	var runtime=ContactRuntime.new()
	var agents:Dictionary={1:{}}
	var drag_id:int=1
var count:int=0
var failed:int=0
func check(ok:bool,label:String)->void:
	count+=1;print("CHECK ",label," ",ok)
	if not ok:failed+=1
func _ready()->void:
	super._ready();call_deferred("verify")
func verify()->void:
	if is_instance_valid(frontend):frontend.root.hide()
	frontend_active=false;_set_session(0);_set_stage("Empty");running=false
	for id in agents.keys():selected=id;_remove_homer()
	var npc:int=sandbox.spawn("Smart Civilian",Vector3.ZERO)
	var fighter:int=sandbox.spawn("Fighter",Vector3(4,0,0))
	var monster:int=monsters.spawn("Distorted Homer",Vector3(8,0,0))
	var target:int=sandbox.spawn("Homer",Vector3(10,0,0))
	check(npc>=0 and fighter>=0 and monster>=0 and target>=0,"native actors created")
	if npc<0 or fighter<0 or monster<0 or target<0:get_tree().quit(1);return
	sandbox.ai_enabled=true;damage_mode=true;impact_fx.poly=true;impact_fx.enabled=true;blood_enabled=true
	var brain=sandbox.brain
	var at:Vector3=brain._p(runtime.part_frames(npc),16)
	injuries.hit(npc,16,at,100.0,true)
	check(runtime.is_severed(npc,16) and sandbox._alive(npc),"live native limb separation")
	injuries.prepare(1.0/60.0)
	var state:Dictionary=injuries.states[npc]
	check(int(state.get("stump",-1))==16 and float(state.get("distress_until",0.0))>injuries.clock,"NPC records new separation")
	check(brain.cortex.minds.has(npc) and not brain.cortex.mind(npc).history.is_empty(),"NPC dialogue history receives reaction")
	check(not brain.cortex.mind(npc).last.is_empty(),"NPC reaction line available for speech bubble")
	var f_at:Vector3=brain._p(runtime.part_frames(fighter),16)
	injuries.hit(fighter,16,f_at,100.0,true)
	check(not injuries.states[fighter].has("distress_until") and float(injuries.states[fighter].bleed_rate)==0.0,"fighter exclusion retained")
	# Exercise native separation mark bridge independently of decision cadence.
	impact_fx.clear();_update_homer(npc);_separation_marks(npc,1<<16,1<<16)
	var cut_sources:Array=impact_fx.wounds.filter(func(w):return bool(w.get("separation",false)))
	check(cut_sources.size()>=2,"both sides register finite emitters")
	if cut_sources.is_empty():get_tree().quit(1);return
	var w:Dictionary=cut_sources[0];w.age=10.0;w.next=0.0
	impact_fx.wound_budget=12;var before:int=impact_fx.drops.size();impact_fx._drips(1.0/60.0)
	check(impact_fx.drops.size()>before,"late separation flow remains active")
	var node:Node3D=w.body.get_ref();var part:int=node.get_meta("flow_index")
	impact_fx.wound_budget=12;before=impact_fx.drops.size();impact_fx.wound_impact(npc,part,node.global_position,Vector3.UP,5.0)
	check(impact_fx.drops.size()>before,"wounded-part impact emits burst")
	before=impact_fx.drops.size();impact_fx.wound_impact(npc,part,node.global_position,Vector3.UP,5.0)
	check(impact_fx.drops.size()==before,"impact cooldown blocks repeat")
	for source in impact_fx.wounds:source.age=29.0 if source.get("separation",false) else source.age
	impact_fx._drips(1.0/60.0)
	check(impact_fx.wounds.filter(func(source):return source.get("separation",false)).is_empty(),"finite flow ends")
	# Existing damage handler is invoked with a synthetic confirmed game contact.
	# This validates dispatch, not autonomous contact frequency.
	var hit:Vector3=brain._p(runtime.part_frames(target),16)
	injuries.hit(target,16,hit,35.0,false)
	brain._melee_contact(target,16,hit,Vector3.RIGHT*60.0,7.0,20.0,monster,1.0)
	check(runtime.is_severed(target,16),"heavy monster contact can separate a weakened limb")
	check(impact_fx.drops.size()<=impact_fx.MAX,"particle cap intact")
	# A real Godot floor with deterministic native-contact data verifies trails.
	var fixture:=ContactHost.new();add_child(fixture)
	var floor_body:=StaticBody3D.new();fixture.add_child(floor_body);floor_body.position=Vector3(100.0,-0.1,0)
	var col:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(4.0,0.2,4.0);col.shape=shape;floor_body.add_child(col)
	var sample:=MeshInstance3D.new();fixture.add_child(sample);sample.position=Vector3(100.0,0.08,0)
	sample.set_meta("flow_actor",1);sample.set_meta("flow_index",0)
	fixture.runtime.f[0]=100.0
	var fx=ImpactFX.new(fixture);fx.poly=true;fx.track_wound(sample,sample.global_position,Vector3.DOWN,{},2.8,true)
	await get_tree().physics_frame;await get_tree().physics_frame
	fx._wound_contacts(0.016);fixture.runtime.f[0]+=0.15;fx._wound_contacts(0.016)
	check(fx.drops.any(func(d):return bool(d.get("drag",false))),"contact trail appears without an existing pool")
	var stamp_total:int=fx.drops.size();fixture.runtime.touching=false;fixture.runtime.f[0]+=0.15;fx._wound_contacts(0.016)
	check(fx.drops.size()==stamp_total,"airborne movement does not stamp floor")
	fx.clear();fixture.queue_free()
	# Inject confirmed contact geometry into the existing native pair-action bridge.
	var victim:int=sandbox.spawn("Smart Civilian",runtime.center(monster)+Vector3(0.65,0,0))
	var mf:PackedFloat32Array=runtime.part_frames(monster);var vf:PackedFloat32Array=runtime.part_frames(victim)
	var a:Dictionary={"kind":"Grapple hold","target":victim,"monster_hold":true,"contact":0.36,"started":false}
	brain.actions[monster]=a;brain.restrained[victim]=monster
	for j in range(3):mf[16*7+j]=vf[16*7+j]
	# A single hand alone cannot complete the attack.
	mf[20*7]+=2.0
	brain._pair_action(monster,victim,a,mf,vf,0.016)
	check(not runtime.is_severed(victim,16) and not runtime.is_severed(victim,20) and float(a.contact)==0.0,"one-handed contact cannot complete grapple")
	if brain.actions.has(monster):
		for part_id in [16,20]:
			for j in range(3):mf[part_id*7+j]=vf[part_id*7+j]
		a.contact=0.36
		brain._pair_action(monster,victim,a,mf,vf,0.016)
	check(runtime.is_severed(victim,16) or runtime.is_severed(victim,20),"confirmed bilateral contact dispatches native separation")
	check(not brain.restrained.has(victim),"grapple releases target on completion")
	print("RESULT ",count-failed,"/",count," checks passed");get_tree().quit(1 if failed else 0)
