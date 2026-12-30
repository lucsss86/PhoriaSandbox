extends RefCounted
const Boxing=preload("res://scripts/dummy_boxing.gd")
const LOCAL_PLAYER=-99
static func hostile_player(host,id:int)->bool:
	if host.session_mode!=6 or host.fighting_disabled or host.catalog==null or not host.sandbox.ai_enabled:return false
	var game=host.direct_sandbox
	if game==null or not game.enabled or game.health<=0 or game.ragdoll>=0 or is_instance_valid(game.vehicle):return false
	var team:int=host.agents.get(id,{}).get("team",0)
	return team>0 and host.catalog.player_team>0 and team!=host.catalog.player_team and is_instance_valid(game.player)
static func player_center(host)->Vector3:
	var p=host.direct_sandbox.player
	return p.global_position+Vector3.UP*p.capsule.height*.58
static func challenge_player(brain,id:int,b:Dictionary,p:Vector3)->bool:
	var host=brain.host
	if not hostile_player(host,id) or brain._firearm(id) or brain.sandbox.roles.get(id,"")!="Fighter":return false
	var at:=player_center(host)
	var d:=p.distance_to(at)
	if d>24 or not brain.sandbox._visible(p,at):return false
	for other in host.agents:
		if brain.sandbox._alive(other) and enemies(host,id,other) and p.distance_to(brain.sandbox.sense_center(other))<d:return false
	b.target=LOCAL_PLAYER
	brain.focus.erase(id)
	if d>.86:
		b.state="Pursue";brain._go(id,b,p,at,d>2);b.move.y=maxf(.48,b.move.y);return true
	b.state="Fight";b.heading=atan2(p.x-at.x,p.z-at.z);b.run=false
	b.move=Vector2(0,clampf((d-.77)*1.5,-.5,.45))
	if brain.time>=float(b.get("next_attack",0)):
		var left:=int(b.get("fighter_attacks",0))%2==0
		start_attack(brain,id,LOCAL_PLAYER,"Fighter",16 if left else 20,"jab" if left else "hook")
	return true
static func player_contact(brain,id:int,a:Dictionary,previous:Vector3,palm:Vector3)->void:
	var host=brain.host
	if a.hit or not hostile_player(host,id):return
	var player=host.direct_sandbox.player
	var bottom:Vector3=player.global_position+Vector3.UP*player.capsule.radius
	var top:Vector3=player.global_position+Vector3.UP*(player.capsule.height-player.capsule.radius)
	var hit:=segment_contact(previous,palm,bottom,top)
	if hit.distance>player.capsule.radius+.095 or not brain.sandbox._visible(host.runtime.center(id),hit.point):return
	a.hit=true
	host.direct_sandbox.damage(13.0 if a.move=="hook" else 9.0)
	player.velocity+=(player.global_position-host.runtime.center(id)).slide(Vector3.UP).normalized()*1.2
static var authored_combat:Dictionary={}
## Team arena characters. Decisions and joint targets only: the existing native
## Euphoria actor owns balance, movement, hits, falling and recovery.
const PROFILES={
	"Fighter":{"reach":1.35,"duration":0.60,"damage":9.0,"power":0.72,"length":0.0,"run":false},
	"Lancer":{"reach":2.55,"duration":0.95,"damage":20.0,"power":0.82,"length":1.55,"run":false},
	"Swordsman":{"reach":1.85,"duration":0.72,"damage":17.0,"power":0.76,"length":0.78,"run":false},
	"Archer":{"reach":11.0,"duration":1.10,"damage":16.0,"power":0.60,"length":0.0,"run":true},
	"Sheriff":{"reach":9.0,"duration":1.0,"damage":0.0,"power":0.0,"length":0.0,"run":false},
	"Berserk":{"reach":1.95,"duration":0.84,"damage":25.0,"power":1.0,"length":0.88,"run":true},
	"Ninja":{"reach":1.55,"duration":0.46,"damage":11.0,"power":0.62,"length":0.45,"run":true},
	"Knife":{"reach":1.45,"duration":0.42,"damage":12.0,"power":0.65,"length":0.31,"run":true},
	"Axe":{"reach":1.95,"duration":0.88,"damage":30.0,"power":1.0,"length":0.85,"run":false},
	"Katana":{"reach":2.05,"duration":0.54,"damage":22.0,"power":0.85,"length":0.94,"run":true},
	"Bat":{"reach":1.9,"duration":0.68,"damage":20.0,"power":0.88,"length":0.79,"run":false}
}
static func same_team(host,a:int,b:int)->bool:
	if not host.agents.has(a) or not host.agents.has(b):return false
	var x:int=host.agents[a].get("team",0);var y:int=host.agents[b].get("team",0)
	return x>0 and x==y
static func enemies(host,a:int,b:int)->bool:
	if host.fighting_disabled:return false
	if a==b or not host.agents.has(a) or not host.agents.has(b) or same_team(host,a,b):return false
	var x:int=host.agents[a].get("team",0);var y:int=host.agents[b].get("team",0)
	if (host.agents[a].get("revamp_dummy",false) or host.agents[b].get("revamp_dummy",false)) and (x==0 or y==0):return false
	if int(host.sandbox.brains.get(a,{}).get("last_attacker",-1))==b:return true
	return (a==host.sandbox.hero or b==host.sandbox.hero) and host.sandbox.fighter_loadout!="Fighter" or (x>0 and y>0 and x!=y)
static func uses_reach_combat(host,id:int,role:String)->bool:
	return role=="Fighter" or (role not in ["Sheriff","Archer"] and PROFILES.has(role) and not is_instance_valid(weapon_body(host,id,20)) and not is_instance_valid(weapon_body(host,id,16)))
static func piece(parent:Node3D,size:Vector3,at:Vector3,color:Color)->void:
	var node:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=size;node.mesh=box
	var mat:=StandardMaterial3D.new();mat.albedo_color=color;mat.roughness=0.72;node.material_override=mat
	parent.add_child(node);node.position=at
	# Shape specifications are shared by the weapon body, not just visuals.
	var specs:Array=parent.get_meta("weapon_shapes",[]);specs.append([size,at]);parent.set_meta("weapon_shapes",specs)
static func decorate(host,id:int,role:String)->void:
	if role in ["Fighter","Sheriff"]:return
	var a:Dictionary=host.agents[id];var root:=Node3D.new()
	var half:=Vector3(0.09,0.60 if role=="Archer" else 0.06,1.04 if role=="Lancer" else 0.49 if role in ["Berserk","Axe","Bat","Katana"] else 0.44 if role=="Swordsman" else 0.25)
	a["team_weapon"]=host.sandbox.create_held_body(a["root"],root,half,1.5 if role in ["Berserk","Axe"] else 0.45 if role=="Knife" else 0.8)
	var steel:=Color(0.52,0.59,0.64);var handle:=Color(0.25,0.18,0.12)
	match role:
		"Archer":
			piece(root,Vector3(0.045,0.25,0.055),Vector3.ZERO,handle)
			for sign_value in [-1.0,1.0]:
				for i in range(1,5):
					var v:float=float(i)/4.0
					piece(root,Vector3(0.035,0.13,0.05),Vector3(0,sign_value*(0.10+v*0.43),v*v*0.16),handle)
			piece(root,Vector3(0.009,1.02,0.009),Vector3(0,0,0.16),Color(0.79,0.72,0.59))
		"Lancer":
			piece(root,Vector3(0.045,0.045,2.02),Vector3(0,0,-0.43),handle)
			piece(root,Vector3(0.075,0.035,0.27),Vector3(0,0,-1.43),steel)
		"Swordsman":
			piece(root,Vector3(0.05,0.05,0.24),Vector3(0,0,0.04),handle)
			piece(root,Vector3(0.25,0.05,0.045),Vector3(0,0,-0.09),steel)
			piece(root,Vector3(0.085,0.022,0.70),Vector3(0,0,-0.43),steel)
		"Knife":
			piece(root,Vector3(0.04,0.04,0.16),Vector3(0,0,0.04),handle)
			piece(root,Vector3(0.055,0.018,0.27),Vector3(0,0,-0.175),steel)
		"Katana":
			piece(root,Vector3(0.045,0.045,0.25),Vector3(0,0,0.03),handle)
			piece(root,Vector3(0.13,0.035,0.06),Vector3(0,0,-0.1),steel)
			piece(root,Vector3(0.045,0.018,0.80),Vector3(0.02,0,-0.52),steel)
		"Bat":
			piece(root,Vector3(0.045,0.045,0.28),Vector3(0,0,0.01),handle)
			piece(root,Vector3(0.085,0.085,0.66),Vector3(0,0,-0.46),Color(0.66,0.45,0.25))
		"Berserk","Axe":
			piece(root,Vector3(0.065,0.065,0.90),Vector3(0,0,-0.29),handle)
			piece(root,Vector3(0.32,0.10,0.27),Vector3(0,0,-0.745),steel)
		"Ninja":
			piece(root,Vector3(0.035,0.04,0.17),Vector3(0,0,0.025),handle)
			piece(root,Vector3(0.055,0.018,0.40),Vector3(0,0,-0.25),steel)
			var left:=Node3D.new();a["team_weapon_left"]=host.sandbox.create_held_body(a["root"],left,Vector3(0.05,0.04,0.25),0.4)
			piece(left,Vector3(0.035,0.04,0.17),Vector3(0,0,0.025),handle)
			piece(left,Vector3(0.055,0.018,0.40),Vector3(0,0,-0.25),steel)
	for key in ["team_weapon","team_weapon_left"]:
		var body:RigidBody3D=a.get(key)
		if not is_instance_valid(body):continue
		body.set_meta("fighter_role",role)
		body.set_meta("fighter_slot",key)
		var visual:Node3D=body.get_child(1)
		# Replace the coarse centered box by collision shapes at the actual mesh offsets.
		for child in body.get_children():
			if child is CollisionShape3D:body.remove_child(child);child.queue_free()
		body.set_meta("weapon_shapes",visual.get_meta("weapon_shapes",[]))
		for spec in visual.get_meta("weapon_shapes",[]):
			var shape:=BoxShape3D.new();shape.size=spec[0]
			var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col);col.position=spec[1]
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		if f.size()==147:activate_grip(host,id,body,16 if key=="team_weapon_left" else 20,f)

# Held weapons are collisionless, hand-following bodies. Physics resumes only on drop.
static func activate_grip(host,id:int,body:RigidBody3D,hand:int,f:PackedFloat32Array)->void:
	clear_attachment(body)
	body.top_level=true
	body.freeze=true;body.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC
	body.collision_layer=0;body.collision_mask=0
	body.linear_velocity=Vector3.ZERO;body.angular_velocity=Vector3.ZERO
	body.set_meta("held_grip",true);body.set_meta("grip_owner",id)
	body.global_transform=grip_target(host,id,body,hand,f)

static func clear_attachment(body:RigidBody3D)->void:
	for key in ["palm_joint","palm_anchor"]:
		if not body.has_meta(key):continue
		var n:Variant=body.get_meta(key)
		if is_instance_valid(n):
			if n is Joint3D:n.node_a=NodePath();n.node_b=NodePath()
			n.queue_free()
		body.remove_meta(key)

static func grip_target(host,id:int,body:RigidBody3D,hand:int,f:PackedFloat32Array)->Transform3D:
	var brain=host.sandbox.brain
	var at:Vector3=brain._p(f,hand)
	if body.has_meta("weapon_index"):
		var dir:Vector3=(at-brain._p(f,hand-1)).normalized()
		# Use the same direct hand attachment transform for the model and muzzle.
		var desired:Vector3=Vector3.ZERO
		var aim_point:=Vector3.INF
		var off=host.player_motion
		if id==host.sandbox.hero and off!=null and off.owns(id):
			var model_name:String=str(host.runtime.weapon_name(int(body.get_meta("weapon_index"))))
			return preload("res://scripts/floating_weapon.gd").grip_transform(model_name,at,off.aim_direction)
		elif id==host.sandbox.hero and off!=null and host.session_mode==5 and host.recovery.shot_locked(id) and off.reaction_aim.is_finite():
			aim_point=off.reaction_aim;desired=(aim_point-at).normalized()
		elif not brain.blocked(id) and not host.runtime.is_fallen(id):
			var action:Dictionary=brain.actions.get(id,{})
			var enemy:int=int(action.get("target",-1))
			if action.get("kind","") in ["Gun aim","Threaten"] and host.sandbox._alive(enemy):
				var tf:PackedFloat32Array=host.runtime.part_frames(enemy)
				if tf.size()==147:aim_point=brain._p(tf,10);desired=(aim_point-at).normalized()
			elif id==host.sandbox.hero and brain.player_aiming.has(id):
				var aim:Vector3=brain.player_fire_at if brain.player_fire_at.is_finite() else brain._camera_target(Vector2.INF if host.sandbox.player_tools.first_person else host.pointer)
				if aim.is_finite():aim_point=aim;desired=(aim-at).normalized()
		var name:String=str(host.runtime.weapon_name(int(body.get_meta("weapon_index"))))
		if desired.length_squared()>.01:
			# Correct grip-to-muzzle parallax without a dynamic constraint.
			var angle:float=dir.angle_to(desired) if dir.length_squared()>.01 else 0.0
			if angle<1.55:
				dir=desired
				if aim_point.is_finite():
					for i in range(2):
						var target:Transform3D=preload("res://scripts/floating_weapon.gd").grip_transform(name,at,dir)
						dir=(aim_point-target*Vector3(0,0,-host.sandbox.weapon_muzzle_distance(int(body.get_meta("weapon_index"))))).normalized()
		if dir.length_squared()<0.01:dir=Vector3.FORWARD
		return preload("res://scripts/floating_weapon.gd").grip_transform(name,at,dir)
	var role:String=str(body.get_meta("fighter_role",""))
	var d:Vector3=hand_direction(brain,f,hand,role)
	if d.length_squared()<0.01:d=Vector3.FORWARD
	# The hand's local transverse axis fixes blade roll; do not use enemy-facing world-up.
	var q:Quaternion=host.recovery._q(f,hand)
	var raw:Vector3=q*Vector3.RIGHT
	var side:=Vector3(raw.x,raw.z,-raw.y)
	side=(side-d*side.dot(d)).normalized()
	if side.length_squared()<0.01:side=d.cross(Vector3.UP if absf(d.y)<0.95 else Vector3.RIGHT).normalized()
	var basis:=Basis(side,(-d).cross(side).normalized(),-d)
	# Model-local handle centers: anchor the handle, not the weapon mesh origin.
	if role=="Archer":
		# Bow limbs are local Y; keep the bow upright around the shot axis.
		var up:Vector3=(Vector3.UP-d*d.dot(Vector3.UP)).normalized()
		if up.length_squared()>0.01:basis=Basis(d.cross(up).normalized(),up,-d)
	var handle_z:float=float({"Lancer":0.0,"Swordsman":0.04,"Knife":0.04,"Katana":0.03,"Bat":0.01,"Berserk":0.075,"Axe":0.075,"Ninja":0.025}.get(role,0.0))
	return Transform3D(basis,at-basis*Vector3(0,0,handle_z))

static func grip_step(host,id:int,body:RigidBody3D,hand:int,f:PackedFloat32Array,_motion:PackedFloat32Array,_dt:float)->bool:
	if not is_instance_valid(body) or not body.has_meta("held_grip"):return false
	if host.runtime.is_severed(id,hand) or (host.injuries!=null and not host.injuries.usable(id,hand)):
		host.sandbox.release_weapon(id,body,hand);return false
	body.global_transform=grip_target(host,id,body,hand,f)
	return true

static func weapon_body(host,id:int,hand:int)->RigidBody3D:
	if not host.agents.has(id):return null
	var body:RigidBody3D=host.agents[id].get("team_weapon_left" if hand==16 else "team_weapon")
	return body if is_instance_valid(body) and body.has_meta("held_grip") else null

static func strike_segment(brain,id:int,f:PackedFloat32Array,hand:int,length:float)->PackedVector3Array:
	var palm:Vector3=brain._p(f,hand)
	var body:RigidBody3D=weapon_body(brain.host,id,hand) if length>0.0 else null
	if is_instance_valid(body):
		# Actual blade, not a synthetic extension of the palm. Polearm shaft starts at the grip.
		var tip:float={"Lancer":1.565,"Swordsman":0.78,"Berserk":0.88,"Ninja":0.45}.get(str(body.get_meta("fighter_role")),length)
		var held:Transform3D=grip_target(brain.host,id,body,hand,f)
		return PackedVector3Array([held.origin,held*Vector3(0,0,-tip)])
	return PackedVector3Array([palm,palm+hand_direction(brain,f,hand)*length])

# Local mesh dimensions from decorate(): no synthetic palm-to-tip cutting.
static func cutting_span(role:String)->Vector2:
	match role:
		"Swordsman":return Vector2(0.08/0.78,1.0)
		"Lancer":return Vector2(1.295/1.565,1.0)
	return Vector2(0.0,1.0)
static func contact_velocity(seg:PackedVector3Array,previous:PackedVector3Array,point:Vector3,dt:float)->Vector3:
	var span:Vector3=seg[1]-seg[0]
	var t:float=clampf((point-seg[0]).dot(span)/maxf(span.length_squared(),0.00001),0.0,1.0)
	return (seg[0].lerp(seg[1],t)-previous[0].lerp(previous[1],t))/maxf(dt,0.001)
static func blade_sweeps(seg:PackedVector3Array,previous:PackedVector3Array,role:String)->Array[PackedVector3Array]:
	var rays:Array[PackedVector3Array]=[]
	var span:Vector2=cutting_span(role)
	if role not in ["Swordsman","Lancer"]:
		for k in range(8):
			var t:float=float(k)/7.0
			rays.append(PackedVector3Array([previous[0].lerp(previous[1],t),seg[0].lerp(seg[1],t)]))
		rays.append(seg)
		return rays
	# Sweep each blade location, then sample the full span during rotation.
	var travel:float=maxf(previous[0].distance_to(seg[0]),previous[1].distance_to(seg[1]))
	var samples:int=clampi(ceili(seg[0].distance_to(seg[1])*(span.y-span.x)/0.07)+1,3,24)
	var slices:int=clampi(ceili(travel/0.07)+1,2,10)
	for i in range(samples):
		var t:float=lerpf(span.x,span.y,float(i)/float(samples-1))
		rays.append(PackedVector3Array([previous[0].lerp(previous[1],t),seg[0].lerp(seg[1],t)]))
	for i in range(slices):
		var t:float=float(i+1)/float(slices)
		var a:Vector3=previous[0].lerp(seg[0],t);var b:Vector3=previous[1].lerp(seg[1],t)
		rays.append(PackedVector3Array([a.lerp(b,span.x),a.lerp(b,span.y)]))
	return rays

static func ready_pose(brain,id:int,role:String,f:PackedFloat32Array)->void:
	if role=="Fighter" and f.size()==147 and Boxing.eligible(brain,id):
		var b:Dictionary=brain.sandbox.brains[id]
		var foe:int=b.get("target",-1)
		if foe==LOCAL_PLAYER and hostile_player(brain.host,id):
			brain._expression_pose(id,f,"Box guard",.15,Boxing.forward(brain,f))
		elif brain.sandbox._alive(foe) and enemies(brain.host,id,foe) and brain.host.runtime.is_balancing(id):
			var dir:Vector3=brain.host.runtime.center(foe)-brain.host.runtime.center(id)
			dir.y=0
			if dir.length()<3.5 and dir.length()>.01:
				brain._expression_pose(id,f,"Box guard",.15,dir.normalized())
		return
	if f.size()!=147 or role in ["Fighter","Sheriff"] or not brain.host.runtime.is_balancing(id) or brain.blocked(id):return
	var body:RigidBody3D=weapon_body(brain.host,id,20)
	if not is_instance_valid(body):return
	var heading:float=brain.host.recovery._body_heading(f)
	var dir:=Vector3(-sin(heading),0,-cos(heading));var side:=dir.cross(Vector3.UP)
	var out:PackedFloat32Array=f.duplicate()
	var goal:Vector3=brain._p(f,18)+dir*0.27+side*0.03-Vector3.UP*0.19
	brain._arm_pose(out,f,18,goal,side-Vector3.UP)
	var blade:Vector3=(dir+Vector3.UP*float({"Lancer":0.10,"Swordsman":0.70,"Archer":0.0,"Berserk":0.35,"Ninja":0.25}.get(role,0.4))).normalized()
	align_hand(brain,out,20,blade,role)
	if role=="Lancer" and id!=brain.sandbox.hero and not brain.host.runtime.is_severed(id,16):
		brain._arm_pose(out,f,14,brain._p(out,20)+blade*0.30,-side-Vector3.UP)
		align_hand(brain,out,16,blade,role)
	elif role=="Ninja" and is_instance_valid(weapon_body(brain.host,id,16)):
		brain._arm_pose(out,f,14,brain._p(f,14)+dir*0.25-Vector3.UP*0.17,-side-Vector3.UP);align_hand(brain,out,16,blade,role)
	brain.gesture_drive(id,out,0.78,0.0,0.0,(role=="Lancer" and id!=brain.sandbox.hero) or (role=="Ninja" and is_instance_valid(weapon_body(brain.host,id,16))),true)

static func align_hand(brain,out:PackedFloat32Array,hand:int,blade:Vector3,role:String="")->void:
	var current:Vector3=hand_direction(brain,out,hand,role)
	if current.length_squared()<0.01 or blade.length_squared()<0.01:return
	var q:Quaternion=Quaternion(brain._native_vec(current),brain._native_vec(blade.normalized()))*brain.host.recovery._q(out,hand)
	brain.host.recovery._write(out,hand,brain.host.recovery._p(out,hand),q.normalized())

static func hand_direction(brain,f:PackedFloat32Array,hand:int,role:String="")->Vector3:
	# Align weapon with the actual local hand axis rather than the enemy direction.
	var axis:Vector3=Vector3.FORWARD if role in ["Swordsman","Lancer","Archer"] else Vector3.BACK
	var v:Vector3=brain.host.recovery._q(f,hand)*axis
	return Vector3(v.x,v.z,-v.y).normalized()
static func visual(host,id:int)->void:
	if not host.agents.has(id):return
	var a:Dictionary=host.agents[id]
	if not a.has("team_weapon") and not a.has("team_weapon_left") and not a.has("held_weapon_visual"):return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return
	for key in ["team_weapon","team_weapon_left","held_weapon_visual"]:
		var body:RigidBody3D=a.get(key)
		if is_instance_valid(body) and body.has_meta("held_grip"):
			body.global_transform=grip_target(host,id,body,16 if key=="team_weapon_left" else 20,f)

static func tick_grips(host,dt:float)->void:
	for id in host.agents:
		var a:Dictionary=host.agents[id]
		if not a.has("team_weapon") and not a.has("team_weapon_left") and not (is_instance_valid(a.get("held_weapon_visual")) and a.held_weapon_visual.has_meta("held_grip")):continue
		if not host.sandbox._alive(id):host.sandbox.drop_held_weapons(id);continue
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		if f.size()!=147:continue
		var motion:=PackedFloat32Array()
		for key in ["team_weapon","team_weapon_left","held_weapon_visual"]:
			var body:RigidBody3D=a.get(key)
			if not is_instance_valid(body) or not body.has_meta("held_grip"):continue
			if not grip_step(host,id,body,16 if key=="team_weapon_left" else 20,f,motion,dt):
				a.erase(key)
				if key=="held_weapon_visual":
					a["held_weapon_index"]=-1;host.sandbox.role_weapon.erase(id)
					if id==host.sandbox.hero:
						host.sandbox.fighter_loadout="Fighter";host._sandbox_tool("Hero melee")

static func decide(brain,id:int,b:Dictionary,p:Vector3,role:String)->void:
	var host=brain.host;var sandbox=brain.sandbox;var profile:Dictionary=PROFILES[role]
	var enemy:int=int(b.get("last_attacker",-1));var best:float=INF
	if sandbox._alive(enemy) and enemies(host,id,enemy):
		best=p.distance_to(sandbox.sense_center(enemy))
	else:
		enemy=-1
		for other in host.agents:
			if not sandbox._alive(other) or not enemies(host,id,other):continue
			var d:float=p.distance_to(sandbox.sense_center(other))
			if d<best:best=d;enemy=other
	if enemy<0:
		if host.agents[id].get("revamp_dummy",false):brain._revamp_ambient(id,b,p);return
		b["state"]="Idle";b["target"]=-1;b["move"]=Vector2.ZERO;b["run"]=false;brain.focus.erase(id);return
	var at:Vector3=sandbox.sense_center(enemy);b["target"]=enemy;brain.focus[id]=enemy
	if brain.time>=float(b.get("fight_line_at",0.0)):
		brain.cortex.speak(id,"fight" if best<=float(profile.reach) else "pursue")
		b["fight_line_at"]=brain.time+brain.rng.randf_range(5.0,9.0)
	if role not in ["Fighter","Sheriff"] and not is_instance_valid(weapon_body(host,id,20)) and not is_instance_valid(weapon_body(host,id,16)):role="Fighter";profile=PROFILES[role]
	var visible:bool=sandbox._visible(p+Vector3.UP*0.25,at+Vector3.UP*0.25)
	if role=="Fighter" and Boxing.decide(brain,id,b,p,enemy,at,best,visible):return
	if role!="Sheriff" and best>maxf(1.6,float(profile.reach)*0.88) and try_hop(brain,id,b,p,at):return
	if best>float(profile.reach) or not visible:
		b["state"]="Pursue";brain._go(id,b,p,at,best>float(profile.reach)+0.20);return
	b["state"]="Fight";b["move"]=Vector2(0.20 if id%2==0 else -0.20,clampf((best-float(profile.reach)*0.76)*0.85,-0.4,0.35));b["run"]=false
	b["heading"]=atan2(p.x-at.x,p.z-at.z)
	if role in ["Archer","Sheriff"]:
		var preferred:float=5.5 if role=="Archer" else 4.0
		b["move"]=Vector2(0.22 if id%2==0 else -0.22,clampf((best-preferred)*0.25,-0.60,0.35))
	if role=="Fighter" and host.agents[id].get("animated_npc",false):
		var incoming:Dictionary=brain.actions.get(enemy,{})
		if incoming.get("kind","") in ["Punch","Team swing"] and incoming.get("move","")!="guard" and best<1.3 and not brain.actions.has(id):
			b["move"]=Vector2(.35 if id%2==0 else -.35,-.70)
			b["next_special"]=maxf(float(b.get("next_special",0.0)),brain.time+.24)
			return
		if brain.actions.has(id) or brain.time<float(b.get("next_special",0.0)):return
		var count:int=int(b.get("authored_strikes",0))
		var started:bool=false
		if count%5==4 and best<1.25:started=start_attack(brain,id,enemy,role,6 if id%2==0 else 3,"kick")
		if not started:started=brain.attack(id,enemy,"Boxing","Left" if count%2==0 else "Right",.65 if count%3 else .85)
		if started:
			b["authored_strikes"]=count+1
			b["next_special"]=brain.time+float(brain.actions[id].duration)+.30
		return
	if role=="Fighter":
		# Keep the original reach punches and mix in authored physical strikes
		# at natural attack boundaries rather than interrupting an active punch.
		var punch:Dictionary=b.get("fighter_reach_attack",{})
		if not b.has("next_special"):b["next_special"]=brain.time+.65
		if brain.actions.has(id) or brain.time<float(b.get("next_special",0.0)):return
		if not punch.is_empty() and float(punch.get("t",0.0))<0.56:return
		var incoming:Dictionary=brain.actions.get(enemy,{})
		var special:String=""
		var count:int=int(b.get("authored_strikes",0))
		if incoming.get("kind","") in ["Punch","Team swing"] and incoming.get("move","")!="guard" and brain.rng.randf()<.25:
			special="guard"
		elif best<.78 and count>0 and count%8==0 and enemy!=sandbox.hero and not brain.restrained.has(enemy):
			brain.gesture(id,"Suplex",enemy)
			if brain.actions.has(id):
				b.erase("fighter_reach_attack");b["next_special"]=brain.time+4.0;return
			special="headbutt"
		elif best<1.25:
			# Deterministic rotation guarantees a kick and all four supplied
			# striking clips get a chance instead of almost always jabbing.
			special=["kick","jab","hook","cross","hook"][count%5]
		if special.is_empty():return
		var striking_part:int=12 if special=="headbutt" else 6 if special=="kick" else 16 if (special=="jab" or (special=="hook" and count%5==2)) else 20
		if start_attack(brain,id,enemy,role,striking_part,special):
			b.erase("fighter_reach_attack")
			b["authored_strikes"]=count+1 if special!="guard" else count
			b["next_special"]=brain.time+float(brain.actions[id].duration)+.38
			brain.voice.speak(id,"effort",1)
		return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147 or brain.time<float(b.get("next_attack",0.0)):return
	brain._face_target(id,f,at)
	if role=="Archer":
		if best>2.0 and start_bow(brain,id,enemy):b["next_attack"]=brain.time+1.65
		elif best<=2.0:brain._go(id,b,p,p+(p-at).normalized()*3.0,true)
		return
	if role=="Sheriff":
		if brain._gun(id,enemy):b["next_attack"]=brain.time+0.50
		return
	var hand:int=16 if role in ["Ninja","Fighter"] and brain.rng.randf()<0.5 else 20
	var move:String="thrust" if role in ["Lancer","Knife"] else "overhead" if role in ["Berserk","Axe"] else "slash"
	if role=="Lancer" and int(b.get("fighter_attacks",0))>0 and brain.rng.randf()<0.22:move="spear sweep"
	if role=="Fighter":move="hook" if brain.rng.randf()<0.45 else "jab"
	elif role in ["Swordsman","Ninja"]:
		var roll:float=brain.rng.randf()
		if roll<0.30:move="thrust"
		elif roll<0.52:move="reverse slash"
		elif roll<0.68:move="low slash"
		elif role=="Swordsman" and roll<0.86:move="chop"
	elif role=="Berserk" and brain.rng.randf()<0.30:move="low slash"
	var incoming:Dictionary=brain.actions.get(enemy,{})
	var counter:bool=brain.time<float(b.get("fighter_counter_until",0.0))
	if counter:
		move="thrust" if role=="Lancer" else "jab" if role=="Fighter" else "reverse slash"
	elif (incoming.get("kind","") in ["Team swing","Punch"] and incoming.get("move","")!="guard" or sandbox.brains.get(enemy,{}).has("fighter_reach_attack")) and brain.rng.randf()<(0.68 if role=="Swordsman" else 0.42):move="guard"
	elif role in ["Fighter","Ninja","Berserk","Swordsman"] and best<1.25 and brain.rng.randf()<0.32:move="kick";hand=6 if brain.rng.randf()<0.5 else 3
	if role=="Swordsman" and best<1.25 and brain.time<float(b.get("sword_followup_until",0.0)):
		move="kick";hand=6 if brain.rng.randf()<0.5 else 3
		b.erase("sword_followup_until")
	if role not in ["Fighter","Sheriff"] and move!="kick" and not is_instance_valid(weapon_body(host,id,hand)):
		hand=20 if is_instance_valid(weapon_body(host,id,20)) else 16
	if start_attack(brain,id,enemy,role,hand,move):b.erase("fighter_counter_until")

static func _authored()->Dictionary:
	if authored_combat.is_empty():
		var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/animations/physical-combat-channels.json"))
		if data is Dictionary:authored_combat=data
	return authored_combat
static func _authored_limb(name:String,phase:float,channel:int)->Vector3:
	var clip:Dictionary=_authored().get(name,{})
	if clip.is_empty():return Vector3.ZERO
	var samples:Array=clip.samples;var x:float=clampf(phase,0,1)*(samples.size()-1)
	var i:int=floori(x);var j:int=mini(i+1,samples.size()-1)
	var a:Array=samples[i][channel];var b:Array=samples[j][channel]
	return Vector3(a[0],a[1],a[2]).lerp(Vector3(b[0],b[1],b[2]),x-i)
static func start_attack(brain,id:int,enemy:int,role:String,hand:int,move:String)->bool:
	if brain.host.fighting_disabled:return false
	var host=brain.host;var b:Dictionary=brain.sandbox.brains.get(id,{})
	if enemy==LOCAL_PLAYER:
		if not hostile_player(host,id):return false
	elif id!=brain.sandbox.hero and (not brain.sandbox._alive(enemy) or not enemies(host,id,enemy)):return false
	if brain.blocked(id) or brain.actions.has(id) or host.runtime.is_fallen(id) or not host.runtime.is_balancing(id) or host.runtime.is_severed(id,hand) or not host.recovery.feet_supported(id):return false
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return false
	if move=="kick" and not host.recovery._supported_part(id,f,3 if hand==6 else 6):
		if host.recovery._supported_part(id,f,hand):hand=3 if hand==6 else 6
		else:return false
	var profile:Dictionary=PROFILES[role]
	if role not in ["Fighter","Sheriff"] and move!="kick" and not is_instance_valid(weapon_body(host,id,hand)):return false
	var fatigue:float=brain.strike_pace(id)
	brain.spend_strike(id,5.0 if move=="guard" else 9.0)
	brain._stop_learned(id);host._release_native_authority(id);host.recovery.cancel(id);host.runtime.animated(id,0);host.runtime.walk(id,0.0,0.0,host.yaw)
	var length:float=0.0 if move=="kick" or role=="Fighter" else float(profile.length)
	var seg:=strike_segment(brain,id,f,hand,length);var palm:Vector3=seg[0];var tip:Vector3=seg[1]
	var duration:float=(0.56 if move=="guard" else 0.72 if move=="kick" else float(profile.duration)*(0.78 if length>0.0 else 1.0)*(1.08 if move in ["reverse slash","spear sweep"] else 0.92 if move=="low slash" else 1.0))/fatigue
	var source_clip:=""
	if move=="kick":source_clip="Mma Kick"
	elif move=="jab":source_clip="Lead Jab"
	elif move=="hook":source_clip="Hook" if hand==20 else "Hook (1)"
	elif move in ["cross","punch"]:source_clip="Jab Cross"
	if _authored().has(source_clip):duration=float(_authored()[source_clip].duration)
	var torso:Array[Quaternion]=[]
	var rig:Array=host.agents[id].rig
	for part in [7,8,9,10]:
		var parent:int=int(rig[part].parent)
		torso.append(host.recovery._q(f,parent).inverse()*host.recovery._q(f,part))
	brain.actions[id]={"kind":"Team swing","target":enemy,"t":0.0,"duration":duration,"role":role,"hand":hand,"move":move,"length":length,"previous":tip,"previous_hand":palm,"hit":false,"torso_reference":torso,"source_clip":source_clip}
	b["next_attack"]=brain.time+duration+(0.06 if length>0.0 else 0.10)
	b["fighter_attacks"]=int(b.get("fighter_attacks",0))+1
	return true

# Closest points on segments, including zero-length fists. Sample the swept
# blade at three time slices; all contacts are compliant solver impulses.
static func segment_contact(a:Vector3,b:Vector3,c:Vector3,d:Vector3)->Dictionary:
	var u:Vector3=b-a;var v:Vector3=d-c;var w:Vector3=a-c
	var aa:float=u.dot(u);var bb:float=u.dot(v);var cc:float=v.dot(v);var dd:float=u.dot(w);var ee:float=v.dot(w)
	var den:float=aa*cc-bb*bb
	var candidates:Array[Vector2]=[Vector2(0.0,clampf(ee/cc,0.0,1.0) if cc>0.000001 else 0.0),Vector2(1.0,clampf((bb+ee)/cc,0.0,1.0) if cc>0.000001 else 0.0),Vector2(clampf(-dd/aa,0.0,1.0) if aa>0.000001 else 0.0,0.0),Vector2(clampf((bb-dd)/aa,0.0,1.0) if aa>0.000001 else 0.0,1.0)]
	if den>0.000001:
		var t:float=(bb*ee-cc*dd)/den;var q:float=(aa*ee-bb*dd)/den
		if t>=0.0 and t<=1.0 and q>=0.0 and q<=1.0:candidates.append(Vector2(t,q))
	var best:float=INF;var point:=Vector3.ZERO
	for pair in candidates:
		var x:Vector3=a+u*pair.x;var y:Vector3=c+v*pair.y
		var gap:float=x.distance_squared_to(y)
		if gap<best:best=gap;point=(x+y)*0.5
	return {"distance":sqrt(best),"point":point}

static func clash(brain,id:int,a:Dictionary,palm:Vector3,tip:Vector3,velocity:Vector3)->bool:
	var host=brain.host
	var enemy:int=int(a.target)
	if not brain.actions.has(enemy) or not brain.sandbox._alive(enemy):return false
	var other:Dictionary=brain.actions[enemy]
	if other.get("kind","")!="Team swing" and other.get("kind","")!="Box guard":return false
	if bool(other.get("hit",false)):return false
	var f:PackedFloat32Array=host.runtime.part_frames(enemy)
	if f.size()!=147:return false
	var defending:bool=other.get("move","")=="guard" or other.get("kind","")=="Box guard"
	var parts:Array=[15,16,19,20] if defending else [int(other.get("hand",20))]
	for part in parts:
		if host.runtime.is_severed(enemy,part):continue
		var length:float=float(other.get("length",0.0)) if part==int(other.get("hand",20)) else 0.0
		var seg:=strike_segment(brain,enemy,f,part,length);var c:Vector3=seg[0];var d:Vector3=seg[1]
		for t in [0.0,0.5,1.0]:
			var c0:Vector3=other.get("previous_hand",c) if part==int(other.get("hand",20)) else c
			var d0:Vector3=other.get("previous",d) if part==int(other.get("hand",20)) else d
			var hit:Dictionary=segment_contact(Vector3(a.previous_hand).lerp(palm,t),Vector3(a.previous).lerp(tip,t),c0.lerp(c,t),d0.lerp(d,t))
			if float(hit.distance)>(0.15 if length<=0.0 or float(a.length)<=0.0 else 0.085):continue
			if not brain.sandbox._visible(palm,hit.point):continue
			var j:Vector3=velocity.normalized()*clampf(velocity.length()*3.1,3.0,23.0)
			host.runtime.impulse(enemy,part,c,j);host.runtime.impulse(id,int(a.hand),palm,-j)
			a["hit"]=true;other["hit"]=true
			if defending and brain.sandbox.brains.has(enemy):
				brain.sandbox.brains[enemy]["fighter_counter_until"]=brain.time+0.8
			a["t"]=maxf(float(a.t),float(a.duration)*0.72)
			other["t"]=maxf(float(other.t),float(other.duration)*0.72)
			if host.impact_fx!=null:host.impact_fx.emit_blunt(hit.point,-velocity.normalized(),velocity.length())
			return true
	return false

static func leg_pose(brain,out:PackedFloat32Array,f:PackedFloat32Array,foot:int,goal:Vector3)->void:
	# Same two-link joint solver as the arm chain, with a knee-forward bend.
	var upper:int=foot-2
	brain._arm_pose(out,f,upper,goal,Vector3.UP+(goal-brain._p(f,upper)).normalized())

# Rotate a chain in the native Z-up frame, preserving the local transforms of
# descendants. No position is written into the actual physics bodies.
static func rotate_chain(brain,id:int,pose:PackedFloat32Array,part:int,q:Quaternion)->void:
	if absf(q.w)>0.999999:return
	var rig:Array=brain.host.agents[id].rig
	var r=brain.host.recovery
	var pivot:Vector3=r._p(pose,part)
	for j in range(part,21):
		var parent:int=j
		while parent>part:parent=int(rig[parent].parent)
		if parent!=part:continue
		r._write(pose,j,pivot+q*(r._p(pose,j)-pivot),(q*r._q(pose,j)).normalized())

static func combat_pose(brain,id:int,out:PackedFloat32Array,f:PackedFloat32Array,hand:int,move:String,weight:float,supported:bool,one_handed:bool=false)->void:
	var rt=brain.host.runtime
	var weights:=PackedFloat32Array();weights.resize(21)
	# Arms and clavicles are always available to the voluntary pose layer.
	for i in range(13,21):
		var striking:bool=(hand==20 and i>=17) or (hand==16 and i<=16) or move=="kick"
		weights[i]=weight*(1.0 if striking else 0.0 if one_handed else 0.72)
	for i in range(7,11):weights[i]=weight
	weights[11]=weight*(0.85 if move=="headbutt" else 0.30);weights[12]=weight*(0.85 if move=="headbutt" else 0.22)
	var up:Vector3=(brain._p(f,12)-brain._p(f,0)).normalized()
	var safe:bool=supported and up.y>0.80 and rt.is_balancing(id) and not rt.is_fallen(id)
	if move=="kick":safe=safe and brain.host.recovery._supported_part(id,f,6 if hand==3 else 3)
	var mode:int=(1 if move=="guard" else 2) if safe else 0
	var share:float=0.60 if move=="kick" else 0.68
	# Only the swinging leg may receive a voluntary kick target. Stance leg
	# stays entirely native; a lost stance drops back to Adaptive mode.
	if move=="kick":
		for i in range(hand-2,hand+1):weights[i]=weight
	if move=="kick" and weight<.005:
		rt.stable_animator(id,PackedFloat32Array(),PackedFloat32Array());return
	if move=="kick":
		# Leave the posture and stance recovery to Euphoria. A full torso
		# override while the swing leg is lifting fights the balancer.
		for i in range(7,13):weights[i]=0.0
		for i in range(13,21):weights[i]*=.22
		# The normal balanced combat layer can suppress leg weights; selected
		# swing-leg motors need the explicit physical animator layer.
		rt.stable_animator(id,out,weights)
	elif rt.stable_combat(id,out,weights,mode,share)<0:
		rt.stable_animator(id,out,weights)

# Sample the actual foot capsule/box, not a zero-width centre ray. A
# solver contact can stop the centre from ever entering the target capsule.
static func kick_contact(brain,id:int,a:Dictionary,f:PackedFloat32Array,dt:float)->void:
	if a.get("move","")!="kick" or a.get("hit",false) or f.size()!=147:return
	var phase:float=float(a.t)/float(a.duration)
	if phase<.20 or phase>.88:return
	var host=brain.host;var target:int=a.target;var foot:int=a.hand
	if not brain.sandbox._alive(target) or not enemies(host,id,target):return
	var center:Vector3=brain._p(f,foot);var old:Vector3=a.previous
	var velocity:Vector3=(center-old)/maxf(dt,.001)
	if velocity.length()<.35:return
	var def:Dictionary=host.agents[id].rig[foot]
	var radius:float=clampf(float(def.radius),.04,.13)
	var half:float=float(def.half)
	var axis:Vector3=(host.ZUP*host.recovery._q(f,foot))*Vector3.UP
	if def.get("boxed")!=null:
		var dims:Array=def.boxed
		radius=clampf(minf(float(dims[0]),float(dims[2])),.045,.13)
		half=float(dims[1])
	for offset in [Vector3.ZERO,axis*half,-axis*half]:
		for t in [0.0,.5,1.0]:
			var at:Vector3=old.lerp(center,t)+offset
			var pick:PackedFloat32Array=brain._fist_overlap(target,at,radius+.025)
			if pick.size()!=4:continue
			var hit:=Vector3(pick[1],pick[2],pick[3]);var power:float=float(PROFILES[a.role].power)
			var impulse:Vector3=velocity.normalized()*clampf(velocity.length()*5.5*power,4.0,65.0)
			a.hit=true;a["kick_hit_phase"]=phase
			brain._melee_contact(target,int(pick[0]),hit,impulse,velocity.length(),float(PROFILES[a.role].damage)*1.25,id,power,"kick")
			host.runtime.impulse(id,foot,center,-impulse*.32)
			return

static func swing(brain,id:int,dt:float)->void:
	if brain.host.fighting_disabled:brain.finish(id);return
	var host=brain.host;var sandbox=brain.sandbox;var a:Dictionary=brain.actions[id];var target:int=a.target
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	kick_contact(brain,id,a,f,dt)
	if brain.blocked(id) or (not hostile_player(host,id) if target==LOCAL_PLAYER else id!=sandbox.hero and (not sandbox._alive(target) or not enemies(host,id,target))):brain.finish(id);return
	if f.size()!=147:brain.finish(id);return
	a.t=float(a.t)+dt
	var phase:float=float(a.t)/float(a.duration)
	if phase>=1.0:brain.finish(id);return
	var role:String=a.role;var profile:Dictionary=PROFILES[role];var hand:int=a.hand;var move:String=a.move
	if a.get("source_clip","")=="Jab Cross":
		var new_hand:int=16 if phase<.26 else 20
		if hand!=new_hand:
			hand=new_hand;a.hand=hand;a.hit=false;a.previous=brain._p(f,hand);a.previous_hand=a.previous
	if host.runtime.is_severed(id,hand):brain.finish(id);return
	var own:Vector3=sandbox.sense_center(id);var target_at:Vector3=player_center(host) if target==LOCAL_PLAYER else sandbox.sense_center(target) if sandbox._alive(target) else own+Vector3(-sin(host.yaw),0,-cos(host.yaw))*2.0
	var dir:Vector3=(target_at-own);dir.y=0.0;dir=dir.normalized()
	if dir.length_squared()<0.01:
		var heading:float=host.recovery._body_heading(f)
		dir=Vector3(-sin(heading),0,-cos(heading))
	# The original reach controller already has a multi-ray physical
	# fist sweep. Use it for FBX punches too (especially a switching-hand
	# jab-cross), without inventing hits at the authored target.
	if role=="Fighter" and move in ["jab","hook","cross","punch"] and phase>.12 and phase<.88 and not a.hit and brain._p(f,hand).distance_to(Vector3(a.previous))>.005:
		if target!=LOCAL_PLAYER:brain._physical_hit(id,a,f)
	var side:Vector3=dir.cross(Vector3.UP)*(1.0 if hand in [20,6] else -1.0)
	var supported:bool=host.recovery.feet_supported(id,f)
	if id!=sandbox.hero and supported and phase<0.25:brain._face_target(id,f,target_at)
	# Keep native corrective stepping available instead of stopping the entire
	# lower body throughout the attack. No forward impulse or root teleport.
	if move!="kick" and supported and phase<0.26:
		var stride:=Vector2.ZERO
		if id==sandbox.hero:stride=brain.combat_player_move.limit_length(1.0)*0.45
		elif sandbox._alive(target):stride.y=clampf((own.distance_to(target_at)-float(profile.reach)*0.80)*0.8,0.0,0.38)
		host.runtime.walk(id,stride.x,stride.y,atan2(-dir.x,-dir.z))
	elif phase>=0.26 and not bool(a.get("footwork_released",false)):
		host.runtime.walk(id,0.0,0.0,atan2(-dir.x,-dir.z));a["footwork_released"]=true
	# A short sword contact recovery keeps the blade near the actual contact
	# instead of teleporting the held mesh. The bounded native pair drive
	# breaks on separation, death, loss of grip or recovery.
	if a.has("blade_bind"):
		var link:Dictionary=a.blade_bind
		var other:int=int(link.target);var part_id:int=int(link.part)
		var held:RigidBody3D=weapon_body(host,id,hand)
		if not sandbox._alive(other) or not is_instance_valid(held) or host.runtime.is_severed(other,part_id) or phase>0.86 or brain.time>float(link.until):
			a.erase("blade_bind")
		else:
			var node:Node3D=host.agents[other].nodes[part_id]
			var contact:Vector3=node.to_global(link.local)
			var weapon_pose:Transform3D=grip_target(host,id,held,hand,f)
			var blade_at:Vector3=weapon_pose*Vector3(link.blade_local)
			var delta:Vector3=contact-blade_at
			if delta.length_squared()>0.16:a.erase("blade_bind")
			else:
				var correction:Vector3=(delta*10.0).limit_length(1.5)*minf(1.0,dt*60.0)
				host.runtime.impulse(id,hand,brain._p(f,hand),correction)
				host.runtime.impulse(other,part_id,contact,-correction)
	var out:PackedFloat32Array=f.duplicate()
	# Counter-rotate into a wind-up, then turn the torso through the strike.
	# Keep the root and stance joints out of the animation mask.
	var coil:float=smoothstep(0.0,0.20,phase);var drive:float=smoothstep(0.20,0.54,phase);var reset:float=smoothstep(0.68,1.0,phase)
	var sign_value:float=1.0 if hand in [20,6] else -1.0
	var yaw_twist:float=lerpf(-0.52,0.72,drive)*coil*(1.0-reset)*sign_value if move in ["slash","reverse slash","low slash","spear sweep","hook","jab"] else lerpf(-0.20,0.34,drive)*coil*(1.0-reset)*sign_value
	if move=="reverse slash":yaw_twist*=-1.0
	var lean:float=lerpf(-0.22,0.35,drive)*coil*(1.0-reset) if move in ["thrust","overhead","chop","kick","headbutt"] else 0.14*coil*(1.0-reset)
	if move=="guard":yaw_twist=0.0;lean=0.035*coil
	var r=host.recovery
	var rig:Array=host.agents[id].rig
	var twist_q:=Quaternion(Vector3.BACK,yaw_twist*0.25)
	var lean_q:=Quaternion(brain._native_vec(dir.cross(Vector3.UP)),lean*0.25)
	for part in [7,8,9,10]:
		var parent:int=int(rig[part].parent)
		var actual:Quaternion=r._q(out,part)
		# An attack-local reference prevents adding the twist to the last tick's
		# already-rotated pose forever. The native parent still moves freely.
		var reference:Quaternion=r._q(out,parent)*a.torso_reference[part-7]
		var desired:Quaternion=(lean_q*twist_q*actual.slerp(reference,0.55)).normalized()
		rotate_chain(brain,id,out,part,(desired*actual.inverse()).normalized())
	var shoulder:Vector3=brain._p(out,10 if move=="headbutt" else hand-2)
	var wind:float=smoothstep(0.0,0.20,phase);var strike:float=smoothstep(0.20,0.54,phase);var relax:float=smoothstep(0.68,1.0,phase)
	var goal:Vector3;var blade:Vector3
	match move:
		"thrust":
			goal=shoulder+dir*lerpf(0.10,0.52,strike)-side*0.12-Vector3.UP*0.13
			blade=dir+Vector3.UP*0.03
		"spear sweep":
			goal=shoulder+side*lerpf(0.32,-0.29,strike)+dir*(0.15+0.18*sin(strike*PI))-Vector3.UP*0.16
			blade=(side.lerp(-side,strike)+dir*0.80+Vector3.UP*0.04).normalized()
		"reverse slash":
			goal=shoulder+side*lerpf(-0.36,0.46,strike)+dir*(0.28+0.22*sin(strike*PI))+Vector3.UP*0.06
			blade=(-side.lerp(-side,strike)+dir*0.62).normalized()
		"low slash":
			goal=shoulder+side*lerpf(0.40,-0.28,strike)+dir*(0.27+0.21*sin(strike*PI))-Vector3.UP*0.29
			blade=(side.lerp(-side,strike)+dir*0.70-Vector3.UP*0.15).normalized()
		"overhead","chop":
			goal=shoulder+Vector3.UP*lerpf(0.52,-0.20,strike)+dir*lerpf(-0.12,0.47,strike)
			blade=(Vector3.UP.lerp(dir-Vector3.UP*0.25,strike)).normalized()
		"kick":
			goal=shoulder+dir*lerpf(0.12,0.72,strike)+Vector3.UP*lerpf(-0.40,-0.08,strike)
			var v:Vector3=_authored_limb(str(a.get("source_clip","")),phase,1)
			if v.length_squared()>.01:
				var leg:float=brain._p(f,hand-2).distance_to(brain._p(f,hand-1))+brain._p(f,hand-1).distance_to(brain._p(f,hand))
				# The authored MMA kick extends laterally in source space.
				# Rotate that extension towards the opponent; retain the lift,
				# chamber, extension and retract timing from the FBX.
				var extension:float=Vector2(v.x,v.z).length()
				goal=shoulder+dir*clampf(extension,.06,.98)*leg+Vector3.UP*clampf(v.y,-.95,.45)*leg+side*.045
				# Aim the authored swing at the actual near knee/shin, not the
				# empty gap between the opponent's legs. Clamp to leg length.
				if sandbox._alive(target):
					var foe:PackedFloat32Array=host.runtime.part_frames(target)
					if foe.size()==147:
						var left:Vector3=brain._p(foe,2);var right:Vector3=brain._p(foe,5)
						var contact:Vector3=left if left.distance_to(shoulder)<right.distance_to(shoulder) else right
						var aim_weight:float=smoothstep(.23,.44,phase)*(1.0-smoothstep(.62,.82,phase))
						goal=goal.lerp(shoulder+(contact-shoulder).limit_length(leg*.99),aim_weight*.85)
			blade=dir
		"headbutt":
			goal=brain._p(out,12)
			blade=dir
		"jab":
			goal=shoulder+dir*lerpf(0.14,0.58,strike)+Vector3.UP*0.07-side*0.06
			blade=dir
		"guard":
			goal=shoulder+dir*0.30+Vector3.UP*0.18-side*0.14
			blade=(Vector3.UP+side*0.40).normalized()
		_:
			goal=shoulder+side*lerpf(0.45,-0.35,strike)+dir*(0.24+0.24*sin(strike*PI))-Vector3.UP*0.08
			blade=(side.lerp(-side,strike)+dir*0.65).normalized()
	if move in ["jab","hook"] and sandbox._alive(target):
		# Compress the strike arc at point-blank range instead of reaching through the opponent.
		var enemy_frame:PackedFloat32Array=host.runtime.part_frames(target)
		if enemy_frame.size()==147:
			var close:float=1.0-smoothstep(0.45,1.15,own.distance_to(target_at))
			goal=goal.lerp(brain._p(enemy_frame,10),close*strike*0.80)
	if move in ["jab","hook","cross","punch"] and not str(a.get("source_clip","")).is_empty():
		var channel:int=2 if hand==16 else 3
		var v:Vector3=_authored_limb(a.source_clip,phase,channel)
		if v.length_squared()>.01:
			var arm:float=brain._p(f,hand-2).distance_to(brain._p(f,hand-1))+brain._p(f,hand-1).distance_to(brain._p(f,hand))
			goal=shoulder+(Vector3.UP.cross(dir)*v.x+Vector3.UP*v.y+dir*v.z)*arm
			if sandbox._alive(target):
				var foe:PackedFloat32Array=host.runtime.part_frames(target)
				if foe.size()==147:
					var contact:Vector3=brain._p(foe,10)
					goal=goal.lerp(shoulder+(contact-shoulder).limit_length(arm),smoothstep(.10,.35,phase)*(1.0-smoothstep(.62,.85,phase))*(.78 if move=="cross" else .48))
	if target==LOCAL_PLAYER:
		var chest:Vector3=target_at+Vector3.UP*.22
		goal=goal.lerp(shoulder+(chest-shoulder).limit_length(.68),.90*smoothstep(.1,.32,phase)*(1.0-smoothstep(.62,.84,phase)))
	goal=brain._p(f,hand).lerp(goal,wind*(1.0-relax))
	var base:PackedFloat32Array=out.duplicate()
	if move=="kick":leg_pose(brain,out,base,hand,goal)
	elif move=="headbutt":
		var nod:=Quaternion(brain._native_vec(dir.cross(Vector3.UP)),lerpf(-0.12,0.42,strike)*wind*(1.0-relax))
		rotate_chain(brain,id,out,11,nod)
	else:brain._arm_pose(out,base,hand-2,goal,side-Vector3.UP)
	var one_handed:bool=float(a.length)>0.0 and (role!="Lancer" or id==sandbox.hero)
	if not one_handed and (move=="guard" or move=="kick" or role=="Fighter" or float(a.length)>0.0):
		for upper in [14,18]:
			if upper+2==hand or host.runtime.is_severed(id,upper+2):continue
			var support_goal:Vector3=brain._guard_target(base,dir,dir.cross(Vector3.UP),-1.0 if upper==14 else 1.0)
			if float(a.length)>0.0 and move!="guard":support_goal+=side*lerpf(-0.10,0.10,strike)*wind-Vector3.UP*0.07*strike
			brain._arm_pose(out,base,upper,support_goal,-Vector3.UP)
	if move not in ["kick","headbutt"]:align_hand(brain,out,hand,blade,role)
	if role=="Lancer" and id!=sandbox.hero and hand==20 and move!="kick" and not host.runtime.is_severed(id,16):
		var support:Vector3=brain._p(out,20)+blade.normalized()*(0.30 if role=="Lancer" else -0.12)
		brain._arm_pose(out,base,14,support,-side-Vector3.UP)
		align_hand(brain,out,16,blade,role)
	# Native upper-body motor targets and natural contact/reaction ownership.
	var motor_weight:float=wind*(1.0-relax)
	if move=="kick" and a.hit:
		motor_weight*=1.0-smoothstep(float(a.get("kick_hit_phase",phase)),float(a.get("kick_hit_phase",phase))+.10,phase)
	combat_pose(brain,id,out,f,hand,move,motor_weight,supported,one_handed)
	if float(a.length)>0.0 and not is_instance_valid(weapon_body(host,id,hand)):brain.finish(id);return
	# Live reach drive, as in the distorted-Homer controller. The blade's
	# own swept geometry still decides contact; no target-directed fake hit.
	if (one_handed or role=="Lancer" or (role=="Fighter" and move in ["jab","hook","cross","punch"])) and move!="guard" and phase>(.10 if move=="cross" else .20) and phase<0.70 and supported:
		var palm_now:Vector3=brain._p(f,hand)
		var reach_drive:Vector3=(goal-palm_now).limit_length(0.32)*(18.0 if move=="cross" else 12.0)*wind
		host.runtime.impulse(id,hand,palm_now,reach_drive*clampf(dt*60.0,0.0,1.0))
	# A kick is a real swing leg, not a punch translated to a foot.
	# Native balance strongly resists lifting a planted foot. Shift weight
	# towards the stance leg and apply bounded, damped physical impulses
	# to the swing foot until the authored retraction, never teleporting it.
	if move=="kick" and phase>.10 and phase<.77 and not a.hit:
		var stance:int=3 if hand==6 else 6
		var now:Vector3=brain._p(f,hand)
		var motion:PackedFloat32Array=host.runtime.part_motion(id)
		var vel:=Vector3.ZERO
		if motion.size()==126:vel=Vector3(motion[hand*6],motion[hand*6+2],-motion[hand*6+1])
		var lift:float=smoothstep(.10,.30,phase)*(1.0-smoothstep(.60,.77,phase))
		var live_goal:Vector3=goal
		live_goal.y=maxf(live_goal.y,brain._p(f,stance).y+.58*lift)
		var error:Vector3=live_goal-now
		var horizontal:Vector3=(error*36.0-vel*3.0);horizontal.y=0.0
		var impulse:Vector3=horizontal.limit_length(13.0*smoothstep(.18,.44,phase))+Vector3.UP*clampf(error.y*70.0-vel.y*4.0,-10.0,20.0)
		impulse*=clampf(dt*60.0,0.0,1.0)
		host.runtime.impulse(id,hand,now,impulse)
		# Equal/opposite internal leg drive reduces whole-body launch. The
		# stance foot transmits its share into the ground, allowing balance.
		var pelvis_now:Vector3=brain._p(f,0)
		host.runtime.impulse(id,0,pelvis_now,Vector3(-impulse.x*.12,-maxf(0.0,impulse.y)*.20,-impulse.z*.12))
		if host.recovery._supported_part(id,f,stance):
			host.runtime.impulse(id,stance,brain._p(f,stance),Vector3(0,-maxf(0.0,impulse.y)*.50,0))
		if supported and phase<.4:
			var pelvis:Vector3=brain._p(f,0);var shift:Vector3=brain._p(f,stance)-pelvis;shift.y=0
			host.runtime.impulse(id,0,pelvis,shift.limit_length(.12)*3.0*clampf(dt*60.0,0.0,1.0))
	var seg:=strike_segment(brain,id,f,hand,float(a.length));var palm:Vector3=seg[0];var tip:Vector3=seg[1]
	var previous:Vector3=a.previous;var old_palm:Vector3=a.previous_hand
	if target==LOCAL_PLAYER:
		if phase>.17 and phase<.82:player_contact(brain,id,a,old_palm,palm)
		a.previous=tip;a.previous_hand=palm
		return
	var velocity:Vector3=(tip-previous)/maxf(dt,0.001)
	var held_body:RigidBody3D=weapon_body(host,id,hand) if float(a.length)>0.0 else null
	
	if move!="guard" and phase>0.20 and phase<0.90 and not bool(a.hit) and (maxf(velocity.length(),(palm-old_palm).length()/maxf(dt,0.001))>0.35 or (float(a.length)<=0.0 and move!="headbutt")):
		if clash(brain,id,a,palm,tip,velocity):
			a.previous=tip;a.previous_hand=palm;return
		# Test the actual moving blade at multiple points; nearest world obstacle
		# clips each sweep before native actor ray tests. One impact per swing.
		var victim:int=-1;var part:int=-1;var impact:=Vector3.ZERO;var best:float=INF
		var candidates:Array[int]=[]
		var reach:float=float(a.length)+1.8
		# Shared perception snapshot and one candidate pass per swing tick, not per ray.
		for other in host.agents:
			if other==id or not host.agents.has(other) or same_team(host,id,other):continue
			if not sandbox._alive(other) and (id!=sandbox.hero or float(a.length)<=0.0 or role=="Bat"):continue
			if sandbox._alive(other) and not enemies(host,id,other):continue
			if sandbox.sense_center(other).distance_squared_to(palm)>reach*reach:continue
			candidates.append(other)
		var rays:Array[PackedVector3Array]=[]
		if is_instance_valid(held_body):
			rays=blade_sweeps(seg,PackedVector3Array([old_palm,previous]),role)
		else:rays.append(PackedVector3Array([old_palm,palm]))
		var query:=PhysicsRayQueryParameters3D.new();query.collision_mask=1
		var space:PhysicsDirectSpaceState3D=host.get_world_3d().direct_space_state
		for ray in rays:
			var from:Vector3=ray[0];var to:Vector3=ray[1]
			var travel:Vector3=to-from
			if travel.length_squared()<0.00001:continue
			to+=travel.normalized()*(0.09 if float(a.length)<=0.0 else 0.015)
			query.from=from;query.to=to
			var wall:Dictionary=space.intersect_ray(query)
			if not wall.is_empty():to=wall["position"]
			for other in candidates:
				var hit:PackedFloat32Array=host.runtime.ray_pick(other,from,to)
				if hit.size()!=4:continue
				var at:=Vector3(hit[1],hit[2],hit[3]);var dist:float=from.distance_to(at)
				if is_instance_valid(held_body) and contact_velocity(seg,PackedVector3Array([old_palm,previous]),at,dt).length()<0.35:continue
				if dist<best:best=dist;victim=other;part=int(hit[0]);impact=at
		if victim<0 and float(a.length)<=0.0 and sandbox._alive(target):
			var overlap:PackedFloat32Array=brain._fist_overlap(target,palm,0.10)
			if overlap.size()==4:
				victim=target;part=int(overlap[0]);impact=Vector3(overlap[1],overlap[2],overlap[3])
		if victim>=0:
			if is_instance_valid(held_body):
				velocity=contact_velocity(seg,PackedVector3Array([old_palm,previous]),impact,dt)
				if velocity.length()<0.35:a.previous=tip;a.previous_hand=palm;return
			if velocity.length()<0.40:velocity=dir*0.40
			a.hit=true
			if move=="kick":a["kick_hit_phase"]=phase
			var impulse:Vector3=velocity.normalized()*clampf(velocity.length()*4.5*float(profile.power)*(1.12 if move=="chop" else 1.0),5.0,65.0)
			if float(a.length)>0.0:
				var along:float=(impact-palm).dot((tip-palm).normalized())
				var sharp:bool=role!="Bat" and along>float({"Lancer":1.27,"Swordsman":0.08,"Berserk":0.58,"Axe":0.58,"Ninja":0.08,"Knife":0.05,"Katana":0.10}.get(role,0.12))
				if sharp:
					brain.blade_contact(victim,part,impact,impulse,velocity.length(),float(profile.damage)*(clampf(velocity.length()/3.0,0.25,1.6) if role in ["Swordsman","Lancer"] else 1.0),id,move,(tip-palm).normalized())
					if role=="Swordsman" and move=="thrust" and sandbox._alive(victim) and not host.runtime.is_severed(victim,part):
						var node:Node3D=host.agents[victim].nodes[part]
						a["blade_bind"]={"target":victim,"part":part,"local":node.to_local(impact),"blade_local":grip_target(host,id,held_body,hand,f).affine_inverse()*impact,"until":brain.time+0.22}
						if id!=sandbox.hero:sandbox.brains[id]["sword_followup_until"]=brain.time+1.0
				else:brain._melee_contact(victim,part,impact,impulse,velocity.length(),float(profile.damage)*0.45,id,float(profile.power),"Weapon blunt")
			else:brain._melee_contact(victim,part,impact,impulse,velocity.length(),float(profile.damage)*(1.25 if move=="kick" else 1.0),id,float(profile.power),"Punch" if move in ["punch","jab","hook","uppercut","cross"] else move)
			host.runtime.impulse(id,hand,brain._p(f,hand),-impulse*0.32)
	a.previous=tip;a.previous_hand=palm

# Arena NPC traversal. Only use the native jump on a low obstacle with a clear
# upper corridor and a reachable landing surface. No root teleport.
static func try_hop(brain,id:int,b:Dictionary,p:Vector3,goal:Vector3)->bool:
	var host=brain.host
	if brain.time<float(b.get("next_hop",0.0)) or brain.blocked(id) or brain.actions.has(id) or not host.runtime.is_balancing(id) or not host.recovery.feet_supported(id):return false
	b["next_hop"]=brain.time+0.35
	var dir:Vector3=goal-p;dir.y=0.0
	if dir.length_squared()<0.5:return false
	dir=dir.normalized()
	var space:PhysicsDirectSpaceState3D=host.get_world_3d().direct_space_state
	var floor_hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.2,p-Vector3.UP*2.0,1))
	if floor_hit.is_empty():return false
	var floor_pos:Vector3=floor_hit.position
	var near:Vector3=floor_pos+Vector3.UP*0.28
	var low:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(near,near+dir*1.15,1))
	if low.is_empty():return false
	var high:Vector3=floor_pos+Vector3.UP*1.15
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(high,high+dir*1.6,1)).is_empty():return false
	var land:Vector3=floor_pos+dir*1.35
	var surface:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(land+Vector3.UP*1.1,land-Vector3.UP*0.35,1))
	if surface.is_empty() or Vector3(surface.normal).y<0.60:return false
	b["next_hop"]=brain.time+2.1
	b["state"]="Vault approach";b["heading"]=atan2(-dir.x,-dir.z);b["move"]=Vector2(0,1)
	brain._stop_learned(id);host._release_native_authority(id);host.recovery.interrupt_action(id);host.recovery.cancel(id)
	host.runtime.walk(id,0.0,1.0,float(b.heading))
	host.runtime.task(id,"jump")
	return true

static func start_bow(brain,id:int,enemy:int)->bool:
	var host=brain.host
	if brain.blocked(id) or brain.actions.has(id) or not brain.sandbox._alive(enemy) or not host.runtime.is_balancing(id) or not host.recovery.feet_supported(id):return false
	if not is_instance_valid(weapon_body(host,id,20)) or host.runtime.is_severed(id,16):return false
	brain._stop_learned(id);host._release_native_authority(id);host.recovery.cancel(id);host.runtime.animated(id,0)
	brain.actions[id]={"kind":"Bow draw","target":enemy,"t":0.0,"duration":1.25,"released":false}
	return true

static func bow_tick(brain,id:int,dt:float)->void:
	var host=brain.host;var a:Dictionary=brain.actions[id];var target:int=int(a.target)
	if host.fighting_disabled or not brain.sandbox._alive(target) or not enemies(host,id,target) or not is_instance_valid(weapon_body(host,id,20)) or host.runtime.is_severed(id,16):
		brain.finish(id);return
	a.t=float(a.t)+dt
	if float(a.t)>=float(a.duration):brain.finish(id);return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	var tf:PackedFloat32Array=host.runtime.part_frames(target)
	if f.size()!=147 or tf.size()!=147:brain.finish(id);return
	var aim:Vector3=brain._p(tf,10)
	var own:Vector3=brain._p(f,10)
	var dir:Vector3=(aim-own).normalized()
	if dir.length_squared()<0.01:brain.finish(id);return
	brain._face_target(id,f,aim)
	host.runtime.walk(id,0.0,0.0,atan2(-dir.x,-dir.z))
	var side:Vector3=dir.cross(Vector3.UP).normalized()
	var draw:float=smoothstep(0.1,0.65,float(a.t))
	var out:PackedFloat32Array=f.duplicate()
	var bow_hand:Vector3=brain._p(f,18)+dir*0.47+Vector3.UP*0.04
	brain._arm_pose(out,f,18,bow_hand,side-Vector3.UP)
	align_hand(brain,out,20,dir,"Archer")
	var string_hand:Vector3=brain._p(out,20)-dir*lerpf(0.12,0.43,draw)
	if bool(a.released):string_hand-=dir*0.10
	brain._arm_pose(out,f,14,string_hand,-side)
	brain.gesture_drive(id,out,0.90,0.0,0.0,true,true)
	if float(a.t)>=0.73 and not bool(a.released):
		a.released=true
		var origin:Vector3=brain._p(f,20)
		if brain.sandbox._visible(origin,aim):
			brain.arena_arrows.launch(host,id,origin,aim)

static func pickup_model(role:String)->Node3D:
	var root:=Node3D.new()
	var steel:=Color(0.52,0.59,0.64);var handle:=Color(0.25,0.18,0.12)
	match role:
		"Archer":
			piece(root,Vector3(0.045,0.25,0.055),Vector3.ZERO,handle)
			for sign_value in [-1.0,1.0]:
				for i in range(1,5):
					var v:float=float(i)/4.0
					piece(root,Vector3(0.035,0.13,0.05),Vector3(0,sign_value*(0.10+v*0.43),v*v*0.16),handle)
			piece(root,Vector3(0.009,1.02,0.009),Vector3(0,0,0.16),Color(0.79,0.72,0.59))
		"Lancer":
			piece(root,Vector3(0.045,0.045,2.02),Vector3(0,0,-0.43),handle)
			piece(root,Vector3(0.075,0.035,0.27),Vector3(0,0,-1.43),steel)
		"Swordsman":
			piece(root,Vector3(0.05,0.05,0.24),Vector3(0,0,0.04),handle)
			piece(root,Vector3(0.25,0.05,0.045),Vector3(0,0,-0.09),steel)
			piece(root,Vector3(0.085,0.022,0.70),Vector3(0,0,-0.43),steel)
		"Knife":
			piece(root,Vector3(0.04,0.04,0.16),Vector3(0,0,0.04),handle)
			piece(root,Vector3(0.055,0.018,0.27),Vector3(0,0,-0.175),steel)
		"Katana":
			piece(root,Vector3(0.045,0.045,0.25),Vector3(0,0,0.03),handle)
			piece(root,Vector3(0.13,0.035,0.06),Vector3(0,0,-0.1),steel)
			piece(root,Vector3(0.045,0.018,0.80),Vector3(0.02,0,-0.52),steel)
		"Bat":
			piece(root,Vector3(0.045,0.045,0.28),Vector3(0,0,0.01),handle)
			piece(root,Vector3(0.085,0.085,0.66),Vector3(0,0,-0.46),Color(0.66,0.45,0.25))
		"Berserk","Axe":
			piece(root,Vector3(0.065,0.065,0.90),Vector3(0,0,-0.29),handle)
			piece(root,Vector3(0.32,0.10,0.27),Vector3(0,0,-0.745),steel)
		"Ninja":
			piece(root,Vector3(0.035,0.04,0.17),Vector3(0,0,0.025),handle)
			piece(root,Vector3(0.055,0.018,0.40),Vector3(0,0,-0.25),steel)
	return root
