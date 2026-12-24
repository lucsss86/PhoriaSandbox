extends "res://scripts/studio.gd"
var failures:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("run_test")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func run_test()->void:
	_set_stage("Empty");_set_session(0);running=false
	for id in agents.keys():selected=id;_remove_homer()
	var hero:int=sandbox.spawn("Controlled Homer",Vector3(0,0,0))
	var npc:int=sandbox.spawn("Smart Civilian",Vector3(1.4,0,0))
	var b=sandbox.brain;var c=b.cortex
	check(hero>=0 and npc>=0 and c.eligible(npc) and not c.eligible(hero),"eligible NPC, player excluded")
	c._ui();await get_tree().process_frame
	c.open(npc);check(c.active(),"interaction panel opens")
	check(c.category.item_count==c.Language.PROMPTS.size() and c.category.item_count>=10 and c.phrases.item_count>5,"premade phrase chooser")
	var variations:int=c.Language.variant_count();check(variations>=10000,"unique contextual phrase variants: "+str(variations))
	c.reply(npc,"I like pizza.");c.reply(npc,"What do I like?");check(str(c.mind(npc).last).contains("pizza"),"remembers a personal fact")
	c.reply(npc,"My name is Lucas.");check(c.mind(npc).player_name=="Lucas","remembers player name")
	c.reply(npc,"What is my name?");check(str(c.mind(npc).last).contains("Lucas"),"contextual name recall")
	c.reply(npc,"You're an idiot.");var trust:float=c.mind(npc).trust;check(trust<0,"insults change trust")
	c.reply(npc,"I'm sorry.");check(float(c.mind(npc).trust)>trust,"apology changes trust")
	c.reply(npc,"Why?");check(not str(c.mind(npc).last).is_empty(),"followup reply")
	c.reply(npc,"Follow me.");check(c.mind(npc).request=="follow","command accepted")
	c.close();check(not c.active(),"chat closes")
	# Test representative personalities with the same actual gameplay damage event.
	var found:Dictionary={};var examples:Dictionary={}
	for i in range(30):
		var id:int=sandbox.spawn("Smart Civilian",Vector3(4+float(i%6)*1.5,0,3+float(i/6)*1.5))
		if id<0:continue
		var m:Dictionary=c.mind(id);m.courage=float(i%5)/4.0;m.aggression=float((i*3)%7)/6.0;m.resilience=float((i*5)%11)/10.0;m.humor=float((i*7)%13)/12.0;m.patience=float((i*2)%9)/8.0
		b._damage(id,4.0,hero,runtime.center(id),false,10,true)
		found[m.reaction]=true;examples[m.reaction]=id
	check(found.size()==5,"same punch yields diverse behavior: "+str(found.keys()))
	check(float(agents[npc].health)==200.0,"chat never damages NPC")
	check(float(agents[int(examples.get("tank",npc))].health)<200.0,"tank response does not disable physical damage")
	c.danger(npc,{"direct":true,"source":hero,"pressure":0.6});var first:String=c.mind(npc).last
	c.danger(npc,{"direct":true,"source":hero,"pressure":1.0,"forced":true});check(c.mind(npc).last!=first and str(c.mind(npc).topic)=="danger","threat escalation")
	c.motor_result(npc,"Lift prop",true);check(float(c.mind(npc).skill["Lift prop"])>.5,"motor skill feedback")
	c.motor_result(npc,"Lift prop",false);check(float(c.mind(npc).skill["Lift prop"])<.61,"failed attempts update memory")
	# Witness and role cognition on actual native actors.
	var witness:int=sandbox.spawn("Smart Civilian",Vector3(0,0,2.5))
	var cop:int=sandbox.spawn("Cop",Vector3(1.0,0,2.5))
	var bandit:int=sandbox.spawn("Bandit",Vector3(-1.0,0,2.5))
	check(c.social.role(cop)=="officer" and c.social.role(bandit)=="bandit","role-specific cognition")
	c.social.witness(npc,hero,runtime.center(npc),false)
	check(c.mind(witness).has("incident") and c.mind(cop).has("incident"),"visible witnesses remember shot")
	check(str(c.mind(cop).last).contains("hit"),"officer-specific witness speech")
	check(not c.mind(hero).has("incident"),"player excluded from witness AI")
	var a:int=sandbox.spawn("Smart Civilian",Vector3(-3,0,0))
	var peer:int=sandbox.spawn("Smart Civilian",Vector3(-2,0,0))
	check(c.social.begin(a,peer),"autonomous conversation starts")
	for turn in range(4):
		if b.actions.has(a):b.finish(a)
		if b.actions.has(peer):b.finish(peer)
		c.clock+=5.0;c.social.tick()
	check(c.mind(a).history.size()>=4 and c.mind(peer).history.size()>=4,"four turn conversation stored by both")
	check(c.mind(a).get("contacts",{}).size()>0,"NPC remembers conversation partner")
	# Ensure real scene runs with NPCs and native controllers without script exceptions.
	running=true
	for i in range(90):await get_tree().physics_frame
	check(c.minds.size()>0,"Cortex survives live physics")
	check(c.role_skills.has("Civilian"),"motor skill generalizes to role")
	selected=npc;_remove_homer();check(not c.minds.has(npc),"removed actor memory cleaned")
	# Isolated scene for actual visual and contact perception.
	running=false
	for id in agents.keys():selected=id;_remove_homer()
	c.clear();_clear_props()
	hero=sandbox.spawn("Controlled Homer",Vector3(0,0,2))
	npc=sandbox.spawn("Smart Civilian",Vector3(0,0,0))
	witness=sandbox.spawn("Smart Civilian",Vector3(1,0,0))
	var q=c.perception
	c._ui();check(c.overlay.theme.get_color("font_color","Label")==Color.BLACK and c.overlay.theme.get_color("default_color","RichTextLabel")==Color.BLACK,"black Cortex text")
	sandbox.equipped="Gun";weapon_idx=sandbox._find_weapon("pistol")
	if weapon_idx<0:weapon_idx=0
	sandbox.update_held_weapon(hero)
	var gun:RigidBody3D=agents[hero].get("held_weapon_visual")
	check(is_instance_valid(gun),"real held firearm created")
	if is_instance_valid(gun):
		var source:Vector3=q.eye(hero)-Vector3.UP*.25;var target:Vector3=runtime.center(npc)+Vector3.UP*.20
		gun.global_transform=Transform3D(Basis.looking_at(Vector3.RIGHT),source)
		b.player_aiming.erase(hero);q.scan()
		check(str(c.mind(npc).get("weapon_notice",{}).get("stage",""))=="held","visible carried gun noticed")
		gun.global_transform=Transform3D(Basis.looking_at((target-source).normalized()),source)
		b.player_aiming[hero]=.5
		check(q._aim_victim(hero,gun)==npc,"physical barrel ray resolves target")
		q.scan()
		check(str(c.mind(npc).get("weapon_notice",{}).get("stage",""))=="aimed_at_me","direct weapon notice escalates")
		check(str(c.mind(witness).get("weapon_notice",{}).get("stage",""))=="aimed_at_other","bystander notices aiming at someone")
		var wall:=StaticBody3D.new();var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(5,4,.25);shape.shape=box;wall.add_child(shape);add_child(wall);wall.global_position=Vector3(0,1,1)
		await get_tree().physics_frame;await get_tree().physics_frame
		check(not q.sees(npc,gun.global_position,gun),"wall blocks weapon perception")
		wall.queue_free();await get_tree().process_frame
		b.player_aiming.erase(hero);sandbox.equipped="Physgun";sandbox.update_held_weapon(hero)
	_spawn_prop("Crate",Vector3(0,0,.8));var prop:RigidBody3D=props.back()
	prop.global_position=runtime.center(npc)+Vector3(0,0,.75);prop.freeze=false;prop.sleeping=false
	await get_tree().physics_frame
	q.scan();check(c.mind(npc).has("object_notice"),"near object is noticed")
	q.mark(prop,hero,"throw");check(q.known_source(npc,prop)==hero,"observed handler attribution")
	prop.linear_velocity=Vector3(0,0,-6);q.scan()
	check(bool(c.mind(npc).get("object_notice",{}).get("urgent",false)),"approaching object raises alarm")
	# Test actual native contact and change in part velocity. No synthetic impact call.
	for i in range(40):
		if c.mind(npc).has("object_impact"):break
		prop.global_position+=Vector3(0,0,-.045);prop.linear_velocity=Vector3(0,0,-6)
		_sync_boxes();q.before_step();runtime.step();q.after_step();_bounded_prop_contacts(1.0/60.0)
	check(c.mind(npc).has("object_impact"),"native contact registers actual object impact")
	check(int(c.mind(npc).get("object_impact",{}).get("source",-1))==hero,"native contact retains observed source")
	q.handled.clear();q.last_contacts.clear();q.impact(witness,prop,2.0,runtime.center(witness))
	check(int(c.mind(witness).object_impact.source)==-1,"unwitnessed cause remains unknown")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
