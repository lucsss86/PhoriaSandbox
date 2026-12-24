extends RefCounted
## Context, individual temperament, actual physical feedback and local dialogue UI.
const Language=preload("res://scripts/cortex_language.gd")
const Social=preload("res://scripts/cortex_social.gd")
const Arena=preload("res://scripts/team_fighters.gd")
const Perception=preload("res://scripts/cortex_perception.gd")
var perception
var social
var brain
var host
var sandbox
var minds:Dictionary={}
var overlay:Control
var button:Button
var panel:PanelContainer
var transcript:RichTextLabel
var category:OptionButton
var phrases:OptionButton
var entry:LineEdit
var selected:int=-1
var nearby:int=-1
var bubbles:Dictionary={}
var clock:float=0.0
var role_skills:Dictionary={}
var save_at:float=0.0
var learning_dirty:bool=false
const LEARN_FILE="user://cortex_motor_learning.json"
var scan:float=0.0
func _init(owner)->void:
	brain=owner;host=owner.host;sandbox=owner.sandbox;social=Social.new(self);perception=Perception.new(self)
	if FileAccess.file_exists(LEARN_FILE):
		var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(LEARN_FILE))
		if data is Dictionary:role_skills=data
func eligible(id:int)->bool:
	return bool(host.agents.get(id,{}).get("dummy_chat",true)) and id!=sandbox.hero and sandbox.brains.has(id) and sandbox._alive(id) and brain.physical(id) and not host.agents[id].has("lan_guest") and not host._skate_owns(id)
func mind(id:int)->Dictionary:
	if not minds.has(id):
		var p:Dictionary=brain._personality(id)
		var courage:float=float(p.get("courage",0.5));var r:RandomNumberGenerator=brain.rng
		var names:Array=["Alex","Sam","Charlie","Taylor","Jordan","Casey","Jamie","Morgan","Riley","Robin","Drew","Cameron","Avery","Jesse","Frankie","Chris"]
		minds[id]={"name":names[r.randi_range(0,names.size()-1)],"courage":courage,"aggression":float(brain.living.profiles.get(id,{}).get("aggression",r.randf_range(.08,.88))),"patience":r.randf_range(.15,.95),"humor":r.randf(),"resilience":r.randf(),"flight":r.randf(),"facts":{},"trust":0.0,"fear":0.0,"anger":0.0,"hits":0,"memory":[],"history":[],"last":"","topic":"","player_name":"","target":-1,"target_identity":-1,"reaction":"","until":0.0,"speech_at":0.0,"danger_key":"","next_social":clock+r.randf_range(12,30),"skill":{},"request":"","request_until":0.0}
	return minds[id]
func forget(id:int)->void:
	social.forget(id);perception.forget(id);minds.erase(id)
	if bubbles.has(id):bubbles[id].queue_free();bubbles.erase(id)
	if selected==id:close()
	if nearby==id:nearby=-1
func clear()->void:
	social.clear();perception.clear();save_learning();close();minds.clear();nearby=-1
	for node in bubbles.values():node.queue_free()
	bubbles.clear();clock=0.0;scan=0.0;save_at=0.0
	if is_instance_valid(button):button.hide()
func _remember(m:Dictionary,event:String)->void:
	var mem:Array=m.memory;mem.append(event)
	if mem.size()>32:mem.pop_front()
func _history(m:Dictionary,who:String,line:String)->void:
	var h:Array=m.history;h.append([who,line])
	if h.size()>24:h.pop_front()
func arena_fighter(id:int)->bool:
	return Arena.PROFILES.has(str(sandbox.roles.get(id,"")))
func fight_line(id:int,intent:String)->String:
	var lines:Array=["Ready when you are.","Keep your guard up.","I'm here to fight."]
	match intent:
		"hit","tank","fight","cower","flee","insult":lines=["Still standing!","Come on, is that all?","My turn now!","Nice hit. Keep going!"]
		"pursue","threat","panic","sound":lines=["Stay sharp!","Eyes on the opponent!","I'm not backing down."]
		"pain","pain_followup":lines=["That was a heavy hit.","Give me a second.","I'm hurt, but I'm not done."]
		"mood","relief":lines=["I'm ready for another round.","That was a good fight.","I'll catch my breath."]
		"hello":lines=["Ready to spar?","How's your guard?","Looking for a challenge?"]
	var m:Dictionary=mind(id)
	var i:int=brain.rng.randi_range(0,lines.size()-1)
	return str(lines[(i+1)%lines.size()] if lines[i]==m.last else lines[i])
func speak(id:int,intent:String,custom:String="",force:bool=false)->void:
	if not eligible(id):return
	var m:Dictionary=mind(id)
	if intent!="pain" and clock<float(m.get("pain_speech_until",0.0)):return
	if not force and clock<float(m.speech_at):return
	var line:String=custom if not custom.is_empty() else (fight_line(id,intent) if arena_fighter(id) else Language.say(intent,brain.rng,str(m.last),float(m.fear)>.70))
	if line==str(m.last) and not force:return
	m.last=line;m.speech_at=clock+maxf(1.8,float(line.length())*.038);m["bubble_until"]=clock+clampf(2.4+line.length()*.045,3,8)
	_history(m,str(m.name),line)
	if selected==id:_refresh_history()
func hit(id:int,source:int,amount:float)->void:
	if not eligible(id) or not sandbox._alive(source) or source==id or not sandbox.ai_enabled:return
	var m:Dictionary=mind(id);m.hits=int(m.hits)+1;m.target=source;m.target_identity=int(brain.identities.get(source,-1));m.anger=minf(1,float(m.anger)+.30)
	if arena_fighter(id):
		# Arena AI owns its own combat decisions; no generic panic/cower response.
		m.reaction="fight";m.until=clock+3.0;m.topic="fight";m.fear=maxf(0.0,float(m.fear)-.10)
		social.forget(id)
		speak(id,"hit" if amount<35.0 else "pain")
		return
	m.fear=minf(1,float(m.fear)+.12+amount*.009)
	if source==sandbox.hero:m.trust=clampf(float(m.trust)-.22,-1,1)
	_remember(m,"I was hit by "+("you" if source==sandbox.hero else "another NPC"))
	var fight:float=float(m.courage)*.7+float(m.aggression)*.55+float(m.anger)*.3-float(m.fear)*.52
	var cower:float=(1-float(m.courage))*.7+float(m.fear)*.65
	var tank:float=float(m.resilience)*.85+float(m.patience)*.25-amount*.018-float(m.hits)*.055
	var insult:float=float(m.humor)*.60+float(m.courage)*.32+float(m.anger)*.2-float(m.fear)*.35
	var flee:float=float(m.fear)*.48+(1-float(m.patience))*.23+float(m.flight)*.72+float(m.courage)*.12
	var scores:Dictionary={"fight":fight,"cower":cower,"tank":tank,"insult":insult,"flee":flee}
	var best:float=-INF;var choice:String="tank"
	for k in scores:
		var score:float=float(scores[k])+brain.rng.randf_range(-.13,.13)
		if score>best:best=score;choice=k
	m.reaction=choice;m.until=clock+brain.rng.randf_range(3.0,7.0);m.request="";m.topic="hurt";sandbox.brains[id].erase("cortex_prop_request")
	if brain.actions.has(id) and not brain.blocked(id) and str(brain.actions[id].get("kind","")) in ["Wave","Gesture","Nod","Shrug","Disbelief","Reassure","Cross arms"]:brain.finish(id)
	speak(id,"panic" if choice=="flee" else choice, "",clock>=float(m.speech_at) or int(m.hits)==1)
	if selected==id:close()
func danger(id:int,d:Dictionary)->void:
	if not eligible(id) or d.is_empty():return
	var m:Dictionary=mind(id);var direct:bool=bool(d.get("direct",false));var forced:bool=bool(d.get("forced",false));var source:int=int(d.get("source",-1))
	if source==id:return
	if not direct and social.active_participant(id,source):return
	if arena_fighter(id):
		if direct:speak(id,"threat")
		return
	var key:String="%s:%s:%s"%[source,direct,forced]
	if key==m.danger_key:return
	m.danger_key=key;m.fear=maxf(float(m.fear),float(d.get("pressure",.35)));m.topic="danger"
	if direct:
		if source==sandbox.hero:m.trust=maxf(-1,float(m.trust)-.15)
		_remember(m,"Someone threatened me" if source!=sandbox.hero else "You threatened me")
	if direct and not forced and social.active_participant(id,source):
		speak(id,"threat",Language.say("own_incident",brain.rng,str(m.last)),true)
	else:speak(id,"panic" if forced or float(m.fear)>.82 else "threat" if direct else "sound","",forced or direct)
func observe(dt:float)->void:
	clock+=dt;scan+=dt
	if scan<.25:return
	scan=0.0
	if clock>=save_at:
		save_at=clock+20.0;save_learning()
	if not sandbox.ai_enabled:return
	social.tick()
	var local_ids:Array=[]
	for candidate in sandbox.brains:
		if eligible(candidate):local_ids.append(candidate)
	for id in local_ids:
		if not eligible(id):continue
		var m:Dictionary=mind(id);var b:Dictionary=sandbox.brains[id]
		m.fear=maxf(float(b.get("fear",0)),float(m.fear)-.012);m.anger=maxf(0,float(m.anger)-.009)
		var d:Dictionary=b.get("danger_response",{})
		if not d.is_empty() and brain.time<float(d.get("until",0)):danger(id,d)
		elif m.danger_key!="":
			m.danger_key=""
			if float(m.fear)>.6:speak(id,"relief")
		m["sadness"]=maxf(0.0,float(m.get("sadness",0))-.002)
		social.update_pain(id,m)
		if clock>=float(m.next_social) and clock>=float(m.until) and not brain.blocked(id) and not brain.actions.has(id):
			m.next_social=clock+brain.rng.randf_range(18,42)
			var started:bool=false
			var own:Vector3=sandbox.sense_center(id)
			for other in local_ids:
				if other==id:continue
				var at:Vector3=sandbox.sense_center(other)
				if own.distance_squared_to(at)>3.2:continue
				if not sandbox._visible(own,at):continue
				if social.begin(id,other):started=true;break
			if not started:social.alone(id)
	perception.scan()

func decide(id:int,b:Dictionary,p:Vector3)->bool:
	if not minds.has(id):return false
	if social.talking(id) and social._safe(id):b.move=Vector2.ZERO;b.run=false;b.state="Talking to someone";return true
	var m:Dictionary=minds[id]
	if clock<float(m.until) and sandbox._alive(int(m.target)) and int(m.target)!=id and int(brain.identities.get(int(m.target),-2))==int(m.target_identity):
		var foe:int=m.target;var at:Vector3=host.runtime.center(foe);var dist:float=p.distance_to(at)
		if dist>9.0 or not sandbox._visible(p+Vector3.UP*.3,at+Vector3.UP*.3):return false
		b.move=Vector2.ZERO;b.run=false;brain._look(id,at)
		match str(m.reaction):
			"fight":
				b.state="Defending myself"
				if dist>1.35:brain._go(id,b,p,at,dist>2.5)
				else:brain.attack(id,foe,"Punch","",.55+float(m.aggression)*.25)
			"cower":
				b.state="Cowering";brain.gesture(id,"Fear curl",foe)
			"flee":
				b.state="Getting away";brain._go(id,b,p,p+(p-at).normalized()*5.0,true)
			"insult":
				b.state="Angry / insulting";brain.gesture(id,"Disbelief",foe)
			"tank":
				b.state="Standing my ground"
		return true
	if perception.decide(id,b,p):return true
	if clock>=float(m.request_until):m.request="";b.erase("cortex_prop_request")
	if m.request=="":return false
	var hero:int=sandbox.hero
	if m.request in ["follow","distance"] and not sandbox._alive(hero):m.request="";return false
	b.move=Vector2.ZERO;b.run=false
	match str(m.request):
		"follow":
			var at:Vector3=host.runtime.center(hero);b.state="Following"
			if p.distance_to(at)>1.8:brain._go(id,b,p,at,p.distance_to(at)>4.0)
		"distance":
			var at:Vector3=host.runtime.center(hero);b.state="Giving space";brain._go(id,b,p,p+(p-at).normalized()*3,false)
		"stay":b.state="Waiting"
		"lift","push","kick":
			# Existing exploration controller provides physical reach/contact/force and skill feedback.
			var prop:RigidBody3D=null;var best:float=5.0
			for candidate in host.props:
				if not brain.exploration._eligible(candidate):continue
				var half:Vector3=candidate.get_meta("half",Vector3.ONE*.2)
				if m.request=="lift" and (candidate.mass>12.0 or half.length()>=.75):continue
				if m.request=="kick" and (candidate.mass>=5.0 or maxf(half.x,half.z)>=.35 or candidate.global_position.y>=p.y-.35):continue
				var d:float=p.distance_to(candidate.global_position)
				if d<best and sandbox._visible(p+Vector3.UP*.35,candidate.global_position):best=d;prop=candidate
			if not is_instance_valid(prop):speak(id,"refuse","I can't see a movable object nearby.",true);m.request="";return false
			brain.exploration.interests[id]={"prop":prop,"until":brain.time+5.0}
			b["cortex_prop_request"]={"lift":"Lift prop","push":"Push prop","kick":"Kick prop"}[m.request]
			var acted:bool=brain.exploration.decide(id,b,p)
			if brain.actions.has(id):m.request="";b.erase("cortex_prop_request")
			elif not acted:m.request="";b.erase("cortex_prop_request")
			return acted
	return true
func motor_result(id:int,kind:String,success:bool)->void:
	if not eligible(id):return
	var m:Dictionary=mind(id);var skills:Dictionary=m.skill;skills[kind]=lerpf(float(skills.get(kind,.5)),1.0 if success else 0.0,.22)
	_remember(m,"%s: %s"%[kind,"worked" if success else "failed"])
	var role:String=str(sandbox.roles.get(id,"Homer AI"));var shared:Dictionary=role_skills.get(role,{})
	shared[kind]=lerpf(float(shared.get(kind,.5)),float(skills[kind]),.08);role_skills[role]=shared;learning_dirty=true
	if brain.rng.randf()<.55:speak(id,"success" if success else "failure")
func skill(id:int,kind:String)->float:
	var shared:Dictionary=role_skills.get(str(sandbox.roles.get(id,"Homer AI")),{})
	return float(minds.get(id,{}).get("skill",{}).get(kind,shared.get(kind,.5)))
func save_learning()->void:
	if role_skills.is_empty() or not learning_dirty:return
	var f:=FileAccess.open(LEARN_FILE,FileAccess.WRITE)
	if f!=null:
		f.store_string(JSON.stringify(role_skills));learning_dirty=false
func reply(id:int,text:String)->void:
	if not eligible(id):return
	var line:String=text.strip_edges().left(240)
	if line.is_empty():return
	var m:Dictionary=mind(id);var intent:String=Language.classify(line);var prev:String=m.topic;var answer:String="";var response:String=intent;var gesture:String=""
	_history(m,"You",line)
	if arena_fighter(id) and intent in ["hello","friendly","tease","insult","threat","mood","activity","job","comfort","apology","followup","incident"]:
		var reply_intent:String="mood" if intent in ["mood","comfort","apology","incident"] else "hit" if intent in ["insult","threat","tease"] else "hello"
		m.topic="fight"
		speak(id,reply_intent,fight_line(id,reply_intent),true)
		return
	match intent:
		"introduce":
			var lower:String=line.to_lower();var marker:String="my name is " if lower.contains("my name is ") else "call me "
			m.player_name=line.substr(lower.find(marker)+marker.length()).strip_edges().left(32).trim_suffix(".");answer="Nice to meet you, "+str(m.player_name)+". I'm "+str(m.name)+".";gesture="Nod"
		"fact":
			var low:String=line.to_lower();var marker:String="i like " if low.contains("i like ") else "i live in " if low.contains("i live in ") else "remember that "
			var value:String=line.substr(low.find(marker)+marker.length()).strip_edges().left(100).trim_suffix(".")
			m.facts[marker]=value;_remember(m,"You said "+line);answer="Got it. I will remember that."
		"remember":
			if line.to_lower().contains("what do i like") and m.facts.has("i like "):answer="You told me you like "+str(m.facts["i like "])+"."
			elif line.to_lower().contains("where do i live") and m.facts.has("i live in "):answer="You said you live in "+str(m.facts["i live in "])+"."
			elif line.to_lower().contains("name") and not str(m.player_name).is_empty():answer="You told me your name is "+str(m.player_name)+"."
			elif line.to_lower().contains("what did i") and m.history.size()>2:
				for i in range(m.history.size()-2,-1,-1):
					if m.history[i][0]=="You":answer="You said: \""+str(m.history[i][1])+"\".";break
			if answer.is_empty():answer="I remember. "+str(m.memory.back())+"." if not m.memory.is_empty() else "We've been talking. Nothing too unusual so far."
		"name":answer="I'm "+str(m.name)+". Just doing my thing around here.";gesture="Nod"
		"mood":
			answer=Language.say("pain_followup",brain.rng,str(m.last)) if float(m.get("pain",0))>.25 else Language.say("sad",brain.rng,str(m.last)) if float(m.get("sadness",0))>.35 else "I'm still pretty shaken up." if float(m.fear)>.55 else "I'm a little annoyed, to be honest." if float(m.anger)>.4 else Language.say("mood_ok",brain.rng,str(m.last));gesture="Shrug"
		"incident":
			answer=social.account(id);gesture="Gesture"
		"comfort":
			m.trust=minf(1.0,float(m.trust)+.09);answer=Language.say("comfort_reply",brain.rng,str(m.last));gesture="Nod"
		"job":answer="I'm a "+str(brain.living.role(id)).to_lower()+". "+Language.say("job",brain.rng,str(m.last));gesture="Gesture"
		"activity":answer="Right now? "+str(sandbox.brains[id].get("state","Idle")).to_lower()+", mostly.";gesture="Gesture"
		"relationship":answer="I don't really trust you after what happened." if float(m.trust)<-.3 else "You're growing on me." if float(m.trust)>.25 else "We don't know each other that well yet.";gesture="Shrug"
		"followup":
			answer={"hurt":"Because I got hit. Wouldn't you be upset?","danger":"Because that was scary, man.","insult":"Because that was pretty rude.","friendly":"Because you actually seem nice.","activity":"I'm just trying to find something to do.","name":"That's what people call me.","relationship":"It depends on how we treat each other."}.get(prev,"I'm not sure what part you mean. Can you be more specific?")
		"friendly":m.trust=minf(1,float(m.trust)+.08);response="distrust" if float(m.trust)<-.45 else "friendly";gesture="Nod"
		"tease":m.trust=clampf(float(m.trust)+(.03 if float(m.humor)>.55 else -.07),-1,1);response="tease" if float(m.humor)>.35 else "insult";gesture="Shrug"
		"insult":m.trust=maxf(-1,float(m.trust)-.14);m.anger=minf(1,float(m.anger)+.16);_remember(m,"You insulted me");gesture="Disbelief"
		"threat":m.trust=maxf(-1,float(m.trust)-.23);m.fear=minf(1,float(m.fear)+.3);_remember(m,"You threatened me");response="panic" if float(m.fear)>.75 else "threat";gesture="Plead" if float(m.courage)<.45 else "Cross arms"
		"apology":m.trust=minf(1,float(m.trust)+.14);m.anger=maxf(0,float(m.anger)-.16);response="distrust" if float(m.trust)<-.35 else "apology";gesture="Nod"
		"follow","stay","distance","wave","lift","push","kick":
			if (intent in ["follow","distance"] and not sandbox._alive(sandbox.hero)) or float(m.trust)<-.45 or float(m.fear)>.75:response="refuse"
			else:
				response="accept";m.request=intent if intent!="wave" else "";m.request_until=clock+18.0
				if intent=="wave":gesture="Wave"
		"goodbye":m.request="";gesture="Wave"
		"hello":response="distrust" if float(m.trust)<-.4 else "hello";gesture="Wave"
	m.topic=prev if intent=="followup" else intent
	speak(id,response,answer,true)
	if not gesture.is_empty() and sandbox.ai_enabled and not brain.blocked(id) and not brain.actions.has(id):brain.gesture(id,gesture,sandbox.hero)
	if intent=="goodbye":m["chat_until"]=clock+1.0
	else:m["chat_until"]=clock+8.0
func chatting(id:int)->bool:
	return selected==id and minds.has(id) and clock<float(minds[id].get("chat_until",0)) and clock>=float(minds[id].until) and str(minds[id].request)==""
func _light_theme()->Theme:
	var t:=Theme.new()
	var light:=StyleBoxFlat.new();light.bg_color=Color("f6f7fa");light.border_color=Color("aeb6c2");light.set_border_width_all(1);light.set_corner_radius_all(7);light.content_margin_left=9;light.content_margin_right=9;light.content_margin_top=6;light.content_margin_bottom=6
	var hover:StyleBoxFlat=light.duplicate();hover.bg_color=Color("e0e8f3")
	var pressed:StyleBoxFlat=light.duplicate();pressed.bg_color=Color("c9d7e9")
	for kind in ["Button","OptionButton","LineEdit"]:
		for color in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:t.set_color(color,kind,Color.BLACK)
		t.set_color("font_disabled_color",kind,Color("6b7280"))
		for state in ["normal","read_only"]:t.set_stylebox(state,kind,light)
		t.set_stylebox("hover",kind,hover);t.set_stylebox("pressed",kind,pressed);t.set_stylebox("focus",kind,pressed)
		t.set_stylebox("disabled",kind,light)
	t.set_color("font_color","Label",Color.BLACK);t.set_color("default_color","RichTextLabel",Color.BLACK)
	t.set_color("font_placeholder_color","LineEdit",Color("4b5563"));t.set_color("caret_color","LineEdit",Color.BLACK)
	t.set_color("font_selected_color","LineEdit",Color.BLACK);t.set_color("selection_color","LineEdit",Color("bcd0e9"))
	for color in ["font_color","font_hover_color","font_accelerator_color"]:t.set_color(color,"PopupMenu",Color.BLACK)
	t.set_color("font_disabled_color","PopupMenu",Color("6b7280"));t.set_stylebox("panel","PopupMenu",light);t.set_stylebox("hover","PopupMenu",hover)
	t.set_stylebox("panel","PanelContainer",light)
	return t
func _ui()->void:
	if is_instance_valid(overlay) or not is_instance_valid(host.render_image):return
	overlay=Control.new();overlay.name="CortexDialogue";overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE;host.render_image.add_child(overlay);overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);overlay.z_index=10;overlay.theme=_light_theme()
	button=Button.new();button.text="Interact  [E]";button.custom_minimum_size=Vector2(116,38);overlay.add_child(button);button.hide();button.pressed.connect(func():open(nearby))
	panel=PanelContainer.new();panel.custom_minimum_size=Vector2(320,290);overlay.add_child(panel);panel.hide()
	var v:=VBoxContainer.new();panel.add_child(v)
	var top:=HBoxContainer.new();v.add_child(top);var title:=Label.new();title.text="CORTEX  •  Conversation";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top.add_child(title)
	var x:=Button.new();x.text="Close";top.add_child(x);x.pressed.connect(close)
	transcript=RichTextLabel.new();transcript.bbcode_enabled=false;transcript.custom_minimum_size=Vector2(305,145);transcript.scroll_following=true;v.add_child(transcript)
	category=OptionButton.new();category.fit_to_longest_item=false;v.add_child(category)
	for name in Language.PROMPTS:category.add_item(name)
	phrases=OptionButton.new();phrases.fit_to_longest_item=false;v.add_child(phrases);category.item_selected.connect(func(_i):_load_prompts());_load_prompts()
	var send:=Button.new();send.text="Say selected phrase";v.add_child(send);send.pressed.connect(func():if phrases.selected>=0:reply(selected,phrases.get_item_text(phrases.selected)))
	var row:=HBoxContainer.new();v.add_child(row);entry=LineEdit.new();entry.placeholder_text="Type your own message...";entry.max_length=240;entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(entry);entry.text_submitted.connect(_submit)
	var type_send:=Button.new();type_send.text="Send";row.add_child(type_send);type_send.pressed.connect(func():_submit(entry.text))
func _load_prompts()->void:
	phrases.clear()
	for line in Language.PROMPTS[category.get_item_text(category.selected)]:phrases.add_item(line)
func _submit(s:String)->void:
	reply(selected,s);entry.clear()
func _refresh_history()->void:
	if not is_instance_valid(transcript) or not minds.has(selected):return
	var lines:=PackedStringArray()
	for turn in minds[selected].history:lines.append(str(turn[0])+": "+str(turn[1]))
	transcript.text="\n\n".join(lines);transcript.scroll_to_line(maxi(0,transcript.get_line_count()-1))
func open(id:int)->void:
	if not host.agents.get(id,{}).get("dummy_chat",true):return
	if not eligible(id) or not is_instance_valid(panel):return
	selected=id;var m:Dictionary=mind(id);m["chat_until"]=clock+12.0;panel.show();button.hide();host._end_pointer();host.mouse_down=false;host.orbit_mouse=false;sandbox.player_tools.fire_held=false;host.stick=Vector2.ZERO;host.touch_stick=Vector2.ZERO;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if m.history.is_empty():speak(id,"hello","",true)
	_refresh_history()
func close()->void:
	selected=-1
	if is_instance_valid(panel):panel.hide()
	if is_instance_valid(entry):entry.release_focus()
func active()->bool:return is_instance_valid(panel) and panel.visible
func input_passthrough(event:InputEvent)->bool:
	if active():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:close();host.get_viewport().set_input_as_handled()
		return true
	if is_instance_valid(button) and button.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E:open(nearby);host.get_viewport().set_input_as_handled();return true
		if event is InputEventMouseButton or event is InputEventScreenTouch:
			return button.get_global_rect().has_point(event.position)
	return false
func _screen(id:int)->Vector2:
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return Vector2.INF
	var at:Vector3=brain._p(f,12)+Vector3.UP*.32
	if host.cam.is_position_behind(at):return Vector2.INF
	return host.cam.unproject_position(at)*overlay.size/Vector2(host.render_view.size).max(Vector2.ONE)
func ui_tick()->void:
	_ui()
	if not is_instance_valid(overlay):return
	var allowed:bool=not host.frontend_active and not host.ui_hidden and not host.dock_visible and not host._expanded_spawn_active() and not is_instance_valid(host.creator_studio) and host.session_mode not in [3,4] and not (host.lan!=null and (host.lan.ready_for_clients or host.lan.world_ready))
	overlay.visible=allowed
	if not allowed:close();return
	if selected>=0 and not eligible(selected):close()
	panel.position=Vector2(maxf(8,overlay.size.x-panel.size.x-12),maxf(8,(overlay.size.y-panel.size.y)*.5))
	nearby=-1;var best:float=INF;var origin:Vector3=host.runtime.center(sandbox.hero) if sandbox._alive(sandbox.hero) else host.cam.global_position
	var bubble_count:int=0
	for id in sandbox.brains:
		if not eligible(id):
			if bubbles.has(id):bubbles[id].hide()
			continue
		var dist:float=origin.distance_to(host.runtime.center(id));var m:Dictionary=minds.get(id,{})
		var wants_bubble:bool=clock<float(m.get("bubble_until",0)) and dist<18.0 and bubble_count<6
		if dist>=5.0 and not wants_bubble:
			if bubbles.has(id):bubbles[id].hide()
			continue
		var pos:Vector2=_screen(id)
		var visible:bool=pos.is_finite() and Rect2(Vector2.ZERO,overlay.size).has_point(pos)
		if host.agents[id].get("dummy_chat",true) and visible and dist<5.0 and not active() and dist<best and sandbox._visible(origin+Vector3.UP*.2,host.runtime.center(id)+Vector3.UP*.2):nearby=id;best=dist
		if visible and wants_bubble:
			bubble_count+=1
			if not bubbles.has(id):
				var box:=PanelContainer.new();box.mouse_filter=Control.MOUSE_FILTER_IGNORE;overlay.add_child(box)
				var style:=StyleBoxFlat.new();style.bg_color=Color.WHITE;style.border_color=Color("aeb6c2");style.set_border_width_all(1);style.set_corner_radius_all(9);style.content_margin_left=9;style.content_margin_right=9;style.content_margin_top=6;style.content_margin_bottom=6;box.add_theme_stylebox_override("panel",style)
				var label:=Label.new();label.mouse_filter=Control.MOUSE_FILTER_IGNORE;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.custom_minimum_size.x=190;label.add_theme_font_size_override("font_size",14);label.add_theme_color_override("font_color",Color.BLACK);box.add_child(label);bubbles[id]=box
			var bubble:PanelContainer=bubbles[id];var label:Label=bubble.get_child(0)
			if label.text!=str(m.last):
				label.text=str(m.last);bubble.reset_size()
			bubble.position=Vector2(clampf(pos.x-bubble.size.x*.5,0,maxf(0,overlay.size.x-bubble.size.x)),maxf(0,pos.y-bubble.size.y-16));bubble.show()
		elif bubbles.has(id):bubbles[id].hide()
	button.visible=nearby>=0 and not active()
	if button.visible:
		var pos:Vector2=_screen(nearby);button.position=Vector2(clampf(pos.x+23,0,maxf(0,overlay.size.x-button.size.x)),clampf(pos.y,0,maxf(0,overlay.size.y-button.size.y)))
