extends RefCounted
# Normal team dummies only. Per-actor state dies with the sandbox brain.
static func eligible(brain,id:int)->bool:
	var actor:Dictionary=brain.host.agents.get(id,{})
	return actor.get("revamp_dummy",false) and not actor.get("animated_npc",false) and brain.sandbox.roles.get(id,"")=="Fighter" and int(actor.get("team",0))>0 and not brain._firearm(id)

static func forward(brain,f:PackedFloat32Array)->Vector3:
	var yaw:float=brain.host.recovery._body_heading(f)
	return Vector3(-sin(yaw),0,-cos(yaw))

static func decide(brain,id:int,b:Dictionary,p:Vector3,enemy:int,at:Vector3,d:float,visible:bool)->bool:
	if not eligible(brain,id):return false
	var now:float=brain.time
	if not b.has("grappler"):b.grappler=brain.rng.randf()<.36
	if not visible or d>3.5:return false
	var tf:PackedFloat32Array=brain.host.runtime.part_frames(enemy)
	if tf.size()!=147:return false
	var facing:=forward(brain,tf)
	var delta:=p-at;delta.y=0
	var rear:=delta.normalized().dot(facing)
	if b.grappler and eligible(brain,enemy) and not brain.restrained.has(enemy) and not brain.blocked(enemy) and now>=float(b.get("hold_retry",0)):
		var distracted:bool=brain.sandbox.brains[enemy].get("target",-1)!=id or brain.actions.has(enemy)
		if rear<-.55 and d<.78 and brain.host.runtime.is_balancing(id) and brain.host.runtime.is_balancing(enemy) and brain.energy(id)>25 and brain.host.recovery.feet_supported(enemy):
			b.hold_retry=now+12
			brain.gesture(id,"Grapple hold",enemy)
			if brain.actions.get(id,{}).get("kind","")=="Grapple hold":
				brain.actions[id].merge({"rear_hold":true,"duration":9.0,"strength":1.0,"escape":brain.rng.randf()<.4,"gap":0.0,"beat":-1,"touch":false},true)
				b.move=Vector2.ZERO;b.state="Holding"
				return true
		elif distracted or rear<-.15:
			if not b.has("flank_until"):b.flank_until=now+2.3
			if now<float(b.flank_until):
				var side:=facing.cross(Vector3.UP)
				var goal:=at-facing*.46
				if rear>-.45:goal+=side*(.85 if delta.dot(side)>0 else -.85)
				brain._go(id,b,p,goal,d>1.6);b.state="Flanking"
				return true
			b.erase("flank_until");b.hold_retry=now+4
	if d>1.35:return false
	b.state="Fight";b.run=false;b.heading=atan2(delta.x,delta.z)
	b.move=Vector2(.14 if id%2 else -.14,clampf((d-.88)*1.5,-.55,.55))
	if d>1.16 or now<float(b.get("next_box",0)):return true
	var n:=int(b.get("combo",0))
	var move:String=["jab","cross","hook","jab","kick"][n%5]
	var hand:=6 if move=="kick" else 16 if move=="jab" else 20
	if brain.Fighters.start_attack(brain,id,enemy,"Fighter",hand,move):
		var action:Dictionary=brain.actions[id]
		if move!="kick":action.duration=clampf(float(action.duration)*.78,.38,.78)/maxf(.6,brain.strike_pace(id))
		b.combo=n+1;b.next_box=now+float(action.duration)+(.32 if n%3==2 else .08)
	return true

static func tick(brain,id:int,a:Dictionary,f:PackedFloat32Array,tf:PackedFloat32Array,dt:float)->void:
	var target:int=a.target
	var h=brain.host
	if not brain.sandbox.ai_enabled or not brain.Fighters.enemies(h,id,target) or brain.blocked(target) or brain.restrained.get(target,-1)!=id or h.runtime.is_fallen(id) or h.runtime.is_fallen(target):
		brain.finish(id);return
	for part in [14,15,16,18,19,20]:
		if h.runtime.is_severed(id,part):brain.finish(id);return
	var front:=forward(brain,tf);var side:=front.cross(Vector3.UP)
	var neck:Vector3=brain._p(tf,11)
	var gap:Vector3=brain._p(f,10)-brain._p(tf,10)
	if gap.length()>.94 or gap.dot(front)>.04:brain.finish(id);return
	var out:=f.duplicate()
	var contacts:=0
	for sign_x in [-1,1]:
		var upper:=14 if sign_x<0 else 18
		var goal:Vector3=neck+front*.105-side*float(sign_x)*.055
		brain._arm_pose(out,f,upper,goal,side*float(sign_x)-Vector3.UP*.25)
		var palm:Vector3=brain._p(f,upper+2)
		var error:=goal-palm
		if error.length()<.24:contacts+=1
		var pull:Vector3=(error*85).limit_length(24)*dt
		h.runtime.impulse(id,upper+2,palm,pull)
		h.runtime.impulse(id,upper,brain._p(f,upper),-pull)
	brain.gesture_drive(id,out,.96)
	if contacts<2:
		a.gap+=dt
		if a.gap>(.27 if a.started else 1.35):brain.finish(id)
		return
	a.started=true;a.gap=0.0;a.contact+=dt
	var bind:Vector3=((gap+front*.36)*55).limit_length(16)*dt
	h.runtime.impulse(id,10,brain._p(f,10),-bind)
	h.runtime.impulse(target,10,brain._p(tf,10),bind)
	var beat:=int(float(a.contact)/.72)
	if beat!=a.beat:a.beat=beat;a.touch=false
	var hand:=16 if beat%2==0 else 20
	var counter:=tf.duplicate()
	var tap:=beat%3==2
	var goal:Vector3=brain._p(f,15 if tap else 10)
	var phase:=fposmod(float(a.contact),.72)/.72
	var extension:=smoothstep(.05,.38,phase)*(1.0-smoothstep(.6,.95,phase))
	var rest:Vector3=brain._p(tf,10)+front*.16+side*(-.21 if hand==16 else .21)
	brain._arm_pose(counter,tf,hand-2,rest.lerp(goal,extension),side*(-1 if hand==16 else 1))
	brain.gesture_drive(target,counter,.85,0,0,hand==16,hand==20)
	var palm:Vector3=brain._p(tf,hand)
	if extension>.6 and not a.touch and palm.distance_to(goal)<.23 and not h.runtime.is_severed(target,hand):
		a.touch=true
		a.strength-=.08 if tap else .22
		if not tap:h.runtime.impulse(id,10,goal,-front*3)
	if a.strength<=0 or (a.escape and a.contact>=3.6):
		brain.finish(id);return
	if a.contact>=7.0:
		var mouth:Vector3=brain._p(tf,12)+front*.105-Vector3.UP*.045
		brain.finish(id)
		brain.fatal_hit(target,mouth,false,11)
		if h.blood_enabled and h.impact_fx!=null:h.impact_fx.emit(mouth,front,10)
