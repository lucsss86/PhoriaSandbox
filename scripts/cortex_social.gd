extends RefCounted
## Role-aware social cognition. Native protection, grief and aid retain ownership.
var cortex
var brain
var host
var sandbox
var exchanges:Dictionary={}
var next_scan:float=0.0
const Language=preload("res://scripts/cortex_language.gd")
func _init(owner)->void:
	cortex=owner;brain=owner.brain;host=owner.host;sandbox=owner.sandbox
func clear()->void:
	exchanges.clear();next_scan=0.0
func forget(id:int)->void:
	for a in exchanges.keys():
		if a==id or int(exchanges[a].peer)==id:exchanges.erase(a)
func role(id:int)->String:
	var r:String=str(sandbox.roles.get(id,"Civilian"))
	if cortex.arena_fighter(id):return "fighter"
	if r in ["Cop","SWAT"]:return "officer"
	if r in ["Bandit","Criminal","Terrorist","Bomber"]:return "bandit"
	if r in ["Fighter","Fighter Homer","Berserk","Ninja","Swordsman","Lancer","Archer"]:return "fighter"
	return "civilian"
func record_own(id:int,other:int,kind:String)->void:
	if not cortex.eligible(id) or id==other or not host.agents.has(other):return
	var m:Dictionary=cortex.mind(id);var ledger:Dictionary=m.get("own_events",{});var key:String=str(brain.identities.get(other,-1))
	if ledger.has(key) and str(ledger[key].kind)==kind and cortex.clock-float(ledger[key].at)<1.0:return
	if ledger.size()>=24 and not ledger.has(key):ledger.erase(ledger.keys()[0])
	ledger[key]={"id":other,"kind":kind,"at":cortex.clock};m.own_events=ledger
	cortex._remember(m,"I was involved in an encounter ("+kind+")")
func owns_event(id:int,other:int)->bool:
	if not cortex.minds.has(id) or not host.agents.has(other):return false
	var e:Dictionary=cortex.minds[id].get("own_events",{}).get(str(brain.identities.get(other,-1)),{})
	return not e.is_empty()
func active_participant(id:int,other:int)->bool:
	if other<0:return false
	var a:Dictionary=brain.actions.get(id,{})
	if int(a.get("target",-1))==other and str(a.get("kind","")) in ["Threaten","Gun aim","Punch","Arrest"]:return true
	if not cortex.minds.has(id):return false
	var e:Dictionary=cortex.minds[id].get("own_events",{}).get(str(brain.identities.get(other,-1)),{})
	return not e.is_empty() and cortex.clock-float(e.get("at",-100))<12.0
func account(id:int)->String:
	var m:Dictionary=cortex.mind(id)
	if not m.get("own_events",{}).is_empty():return Language.say("own_incident",brain.rng,str(m.last))
	var event:Dictionary=m.get("incident",{})
	if not event.is_empty():return "I saw someone get hurt." if not bool(event.get("dead",false)) else "I saw someone die. I wish I hadn't."
	if m.has("heard_incident"):return "Someone told me about it, but I didn't see it myself."
	return "I don't know. I wasn't there."
func update_pain(id:int,m:Dictionary)->void:
	var pain:float=maxf(0.0,float(m.get("pain",0.0))-.009)
	m.pain=pain
	if pain<.14 or cortex.clock<float(m.get("next_pain_line",INF)):return
	m.next_pain_line=cortex.clock+brain.rng.randf_range(2.8,5.0)
	if cortex.clock<float(m.speech_at) or brain.rng.randf()>clampf(pain+.28,.3,.95):return
	m.pain_speech_until=cortex.clock+.85
	cortex.speak(id,"pain",Language.say("pain_followup",brain.rng,str(m.last)),true)
	if pain>.45:
		brain.voice.speak(id,"pain",2)
		sandbox.brains[id]["pain_until"]=maxf(float(sandbox.brains[id].get("pain_until",0.0)),brain.time+1.5)
func shot_pain(id:int,source:int,amount:float)->void:
	if not cortex.eligible(id) or amount<=0.0:return
	var m:Dictionary=cortex.mind(id)
	var distress:float=clampf(amount/35.0,.25,1.0)
	m["pain"]=minf(1.0,maxf(float(m.get("pain",0.0)),distress)+distress*.12)
	m["next_pain_line"]=cortex.clock+brain.rng.randf_range(2.4,4.0)
	m.fear=minf(1.0,float(m.fear)+distress*.22)
	m.topic="hurt"
	var repeat:bool=cortex.clock<float(m.get("pain_repeat",0.0))
	m["pain_speech_until"]=cortex.clock+1.5;m["pain_repeat"]=cortex.clock+.35
	cortex._remember(m,"I was shot")
	sandbox.brains[id]["pain_until"]=brain.time+6.0
	forget(id)
	if repeat:return
	var line:String=Language.say("pain",brain.rng,str(m.last),true)
	if float(m.resilience)>.70 and distress<.65:line=Language.say("pain_followup",brain.rng,str(m.last))
	cortex.speak(id,"pain",line,true)
	brain.voice.speak(id,"pain",4)
func companion(id:int,other:int)->bool:
	if not host.agents.has(id) or not host.agents.has(other):return false
	return brain.relation(id,other)>.28 or (int(host.agents[id].get("team",0))!=0 and host.agents[id].get("team",0)==host.agents[other].get("team",0))
func witness(victim:int,source:int,point:Vector3,dead:bool=false)->void:
	if not sandbox.ai_enabled or not brain.witness_reactions:return
	for id in sandbox.brains:
		if id in [victim,source] or not cortex.eligible(id) or cortex.arena_fighter(id) or owns_event(id,victim):continue
		var p:Vector3=host.runtime.center(id)
		if p.distance_squared_to(point)>100.0 or brain.hostile(id,victim) or not sandbox._visible(p+Vector3.UP*.35,point+Vector3.UP*.15):continue
		var m:Dictionary=cortex.mind(id);var key:String="%s:%s"%[brain.identities.get(victim,-1),dead]
		if m.get("witness_key","")==key and cortex.clock<float(m.get("witness_at",0)):continue
		m.witness_key=key;m.witness_at=cortex.clock+4.0
		var known:int=source if sandbox._alive(source) and sandbox._visible(p+Vector3.UP*.35,host.runtime.center(source)+Vector3.UP*.25) else -1
		var personality:Dictionary=brain._personality(id);var empathy:float=float(personality.get("empathy",.5));var courage:float=float(m.courage)
		m["sadness"]=maxf(float(m.get("sadness",0)),empathy*(1.0 if dead else .55));m.fear=maxf(float(m.fear),.68 if dead else .43)
		m["incident"]={"victim":victim,"identity":brain.identities.get(victim,-1),"source":known,"dead":dead,"point":point,"until":cortex.clock+18.0};m.topic="witness"
		cortex._remember(m,"I saw someone get shot" if not dead else "I saw someone fall and die")
		var line:String
		var bonded:bool=companion(id,victim) and not brain.hostile(id,victim)
		match role(id):
			"officer":line="Someone's down! I need assistance!" if dead else "Someone's been hit! Stay back!"
			"bandit":line="Oh, hell. This is getting out of hand." if courage<.55 else "Damn. Keep your head down."
			"fighter":line="Hey! Somebody's hurt!"
			_:line="No... no, please be okay!" if empathy>.65 else ("OH MY GOD!" if courage<.35 else "Somebody help! He's been hit!")
		if bonded and empathy>.38:
			var lines:Array=["No, no... why you?", "Please... don't leave me!", "No! This can't be happening!", "Oh no... please wake up!"] if dead else ["Oh no, no! You okay??", "Don't die on me, please!", "Hey! Stay with me, okay?", "Oh God! Are you hurt?!"]
			line=Language.say("grief" if dead else "concern",brain.rng,str(m.last)) if brain.rng.randf()<.65 else str(lines[brain.rng.randi_range(0,lines.size()-1)])
		cortex.speak(id,"sound",line,true);forget(id)
		var b:Dictionary=sandbox.brains[id]
		if not dead and (empathy>.60 or bonded) and courage>.35 and (role(id)!="bandit" or bonded) and not brain.hostile(id,victim) and not b.has("aid") and not b.has("protect"):
			b["aid"]={"victim":victim,"identity":brain.identities.get(victim,-1),"until":brain.time+12.0,"phase":"Approach","started":brain.time,"voice_at":0.0}
		if dead and (empathy>.65 or bonded) and (role(id)!="bandit" or bonded) and not brain.hostile(id,victim) and not b.has("grief"):
			brain.emotions.on_loss(id,victim,known,point)
func _safe(id:int)->bool:
	return cortex.eligible(id) and not brain.blocked(id) and (not brain.actions.has(id) or str(brain.actions[id].get("kind",""))=="Gesture") and not cortex.chatting(id) and not sandbox.brains[id].has("protect") and not sandbox.brains[id].has("grief") and not sandbox.brains[id].has("aid") and not sandbox.brains[id].has("comfort_pull") and not sandbox.brains[id].has("danger_response") and float(cortex.mind(id).fear)<.72
func _line(id:int,peer:int,topic:String,turn:int)->String:
	var m:Dictionary=cortex.mind(id);var n:Dictionary=cortex.mind(peer)
	if cortex.arena_fighter(id):
		return cortex.fight_line(id,"hello" if turn==0 else "mood")
	if topic=="incident":
		if not m.get("own_events",{}).is_empty() and turn==0:return account(id)
		if turn==0:return _pick(["Did you see what happened? Somebody got hurt.","Hey... did you hear about that incident?","Something happened earlier. Did you see it?"],m)
		if turn==1:
			if m.has("incident"):return _pick(["Yeah, I saw it. I'm still shaken up.","I was there. It happened so fast.","Yeah... I wish I hadn't seen that."],m)
			return _pick(["No. What happened? Is somebody hurt?","Wait, really? I didn't see anything.","Oh... I had no idea. Are they alright?"],m)
		if turn==2:return _pick(["I don't know how they're doing. I hope somebody helped.","I'm not sure. I'm still trying to make sense of it.","I don't know. I really hope they're okay."],m)
		return _pick(["Okay. Take care of yourself.","That's awful... thanks for telling me.","Yeah... let's hope things settle down."],m)
	if topic=="comfort":return Language.say("comfort" if turn%2==0 else "comfort_reply",brain.rng,str(m.last))
	if topic=="role":
		var role_lines:Array=[["Hey, what are you up to?","Everything alright around here?","Busy day?"],["Just getting on with my day.","Not much going on at the moment.","Keeping an eye on things."],["Fair enough. Stay safe, alright?","Got it. Hope the rest of your day goes well.","Yeah, I understand."],["Thanks. See you around.","You too. Take care.","Alright, catch you later."]]
		return _pick(role_lines[turn],m)
	var casual:Array=[["Hey, how's it going?","Oh, hey! Haven't seen you in a bit.","How's your day been?"],["Not too bad. Just taking a walk.","Pretty quiet, actually. How about you?","I'm alright. Just getting some air."],["Yeah, same here. It's nice to have a minute.","I get that. It's been a long day.","Good to hear. I'm just doing my thing."],["Alright, I'll catch you later.","Nice talking to you. See you around.","Yeah, take care!"]]
	if turn==0 and m.get("contacts",{}).has(str(brain.identities.get(peer,-1))):return "Hey, "+str(n.name)+". How've you been?"
	return _pick(casual[turn],m)
func _pick(lines:Array,m:Dictionary)->String:
	var i:int=brain.rng.randi_range(0,lines.size()-1)
	return str(lines[(i+1)%lines.size()]) if str(lines[i])==str(m.last) else str(lines[i])
func begin(id:int,peer:int)->bool:
	if id==peer or not _safe(id) or not _safe(peer) or brain.hostile(id,peer):return false
	if exchanges.has(id) or exchanges.has(peer):return false
	for x in exchanges.values():
		if int(x.peer) in [id,peer]:return false
	var m:Dictionary=cortex.mind(id);var n:Dictionary=cortex.mind(peer)
	var topic:String="incident" if (not m.get("own_events",{}).is_empty() and brain.rng.randf()<.45) or cortex.clock<float(m.get("incident",{}).get("until",0)) else ("comfort" if float(n.get("sadness",0))>.4 else ("role" if role(id)!="civilian" or role(peer)!="civilian" else "casual"))
	exchanges[id]={"peer":peer,"a_identity":brain.identities.get(id,-1),"b_identity":brain.identities.get(peer,-1),"topic":topic,"turn":0,"at":cortex.clock};return true
func tick()->void:
	for id in exchanges.keys():
		var x:Dictionary=exchanges[id];var peer:int=x.peer
		if not _safe(id) or not _safe(peer) or brain.identities.get(id,-2)!=x.a_identity or brain.identities.get(peer,-2)!=x.b_identity or sandbox.sense_center(id).distance_squared_to(sandbox.sense_center(peer))>9.0:
			exchanges.erase(id);continue
		if cortex.clock<float(x.at):continue
		if not sandbox._visible(sandbox.sense_center(id),sandbox.sense_center(peer)):
			exchanges.erase(id);continue
		var turn:int=x.turn;var speaker:int=id if turn%2==0 else peer;var listener:int=peer if speaker==id else id
		var m:Dictionary=cortex.mind(speaker);var n:Dictionary=cortex.mind(listener)
		var line:String=_line(speaker,listener,x.topic,turn);cortex.speak(speaker,"hello",line,true);cortex._history(n,str(m.name),line)
		var contacts:Dictionary=m.get("contacts",{});contacts[str(brain.identities.get(listener,-1))]=str(n.name);m.contacts=contacts
		if x.topic=="incident" and m.has("incident") and not n.has("incident"):
			var report:Dictionary=m.incident.duplicate(true);report.source=-1;n["heard_incident"]=report;cortex._remember(n,str(m.name)+" told me someone was shot")
		brain._look(speaker,host.runtime.center(listener));brain._look(listener,host.runtime.center(speaker))
		if turn==0 or turn==2:brain.gesture(speaker,"Gesture",listener)
		x.turn=turn+1;x.at=cortex.clock+maxf(2.6,line.length()*.055)
		if int(x.turn)>=4:
			exchanges.erase(id);m.next_social=cortex.clock+20;n.next_social=cortex.clock+20
func talking(id:int)->bool:
	if exchanges.has(id):return true
	for x in exchanges.values():
		if int(x.peer)==id:return true
	return false
func alone(id:int)->void:
	var m:Dictionary=cortex.mind(id)
	if not _safe(id) or cortex.clock<float(m.get("next_thought",0)):return
	m.next_thought=cortex.clock+brain.rng.randf_range(25,55)
	if brain.rng.randf()>.45:return
	if cortex.arena_fighter(id):
		cortex.speak(id,"hello",cortex.fight_line(id,"hello"))
		return
	var line:String="Hmm... what should I do now?"
	if float(m.get("sadness",0))>.35:line=Language.say("sad",brain.rng,str(m.last))
	elif float(m.get("pain",0))>.20:line=Language.say("pain_followup",brain.rng,str(m.last))
	elif role(id)=="officer":line="Alright. Back to work."
	elif role(id)=="bandit":line="Man, I need a break."
	elif float(m.fear)>.3:line="Okay... just breathe."
	cortex.speak(id,"hello",line)
