extends RefCounted
## Experimental creatures. Humanoids use real native rigs; spider is a separate
## Godot collision controller with procedural foot placement and a native hit bridge.
const ROLES=["Mutated Homer","Distorted Homer"]
const MAX_SPIDERS=4
var host
var spiders:Dictionary={}
var humanoids:Dictionary={}
var serial:int=0
var rng:=RandomNumberGenerator.new()
var clock:float=0.0
func _init(studio)->void:
	host=studio;rng.randomize()
func spawn(kind:String,at:Vector3)->int:
	if host.lan!=null and (host.lan.ready_for_clients or host.lan.world_ready):
		host._set_status("Monsters are local-only in this build");return -1
	if kind=="Mutant Spider":return spawn_spider(at)
	var custom:PackedFloat32Array
	var ability:String="Heavy"
	if kind=="Mutated Homer":custom=PackedFloat32Array([1.10,1.35,1.27,1.55,1.05,1.10,175,0])
	else:
		ability=["Heavy","Runner","Grappler"][rng.randi_range(0,2)]
		# Keep limbs within the SDK's documented scale range. The topology remains 21.
		custom=PackedFloat32Array([rng.randf_range(.75,1.45),rng.randf_range(.75,1.75),rng.randf_range(.80,1.35),rng.randf_range(.70,1.35),rng.randf_range(.75,1.30),rng.randf_range(.75,1.35),rng.randf_range(70,125),0])
	var id:int=host.sandbox.spawn(kind,at,"Custom",0,custom)
	if id<0:return -1
	humanoids[id]=true
	# Measure the scaled SDK body once so get-up clips reconnect at its real joints.
	if host.agents[id].rig[0].get("model_slot","")!="fitted":host.creator_mods.fit_actor_definition(host.agents[id],host.runtime,id,host.rig)
	host.agents[id]["monster_ability"]=ability
	host.agents[id]["health"]=520.0 if kind=="Mutated Homer" else 280.0
	host.runtime.muscle_strength(id,host.strength_scale*(1.35 if ability=="Heavy" else 1.10))
	host._apply_body_palette(id)
	host._set_status(kind+" / "+ability)
	return id
func _mesh(parent:Node3D,mesh:Mesh,mat:Material,at:Vector3)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;parent.add_child(n);n.position=at;return n
func _ellipsoid(parent:Node3D,mat:Material,at:Vector3,scale_value:Vector3)->void:
	var m:=SphereMesh.new();m.radial_segments=12;m.rings=6
	var n:=_mesh(parent,m,mat,at);n.scale=scale_value
func spawn_spider(at:Vector3)->int:
	if spiders.size()>=MAX_SPIDERS:
		host._set_status("Spider limit reached (4)");return -1
	var id:int=serial;serial+=1
	var body:=CharacterBody3D.new();body.name="MutantSpider_%d"%id;body.collision_layer=1;body.collision_mask=1;body.floor_snap_length=.4
	body.set_meta("monster_spider",id);host.add_child(body);body.global_position=at+Vector3.UP*.65
	var shape:=CollisionShape3D.new();var sphere:=SphereShape3D.new();sphere.radius=.59;shape.shape=sphere;body.add_child(shape)
	var shell:=StandardMaterial3D.new();shell.albedo_color=Color(.19,.25,.17);shell.roughness=.84
	var dark:=StandardMaterial3D.new();dark.albedo_color=Color(.075,.09,.07)
	var eye:=StandardMaterial3D.new();eye.albedo_color=Color(.95,.45,.17);eye.emission_enabled=true;eye.emission=eye.albedo_color
	_ellipsoid(body,shell,Vector3(0,.18,.47),Vector3(1.20,.93,1.55))
	_ellipsoid(body,shell,Vector3(0,.04,-.38),Vector3(.96,.74,.84))
	for x in [-.22,-.075,.075,.22]:_ellipsoid(body,eye,Vector3(x,.20,-.75),Vector3(.115,.115,.115))
	var legs:Array=[];var mesh:=CylinderMesh.new();mesh.top_radius=.045;mesh.bottom_radius=.083;mesh.height=1;mesh.radial_segments=7
	for side in [-1,1]:
		for row in range(4):
			var a:=_mesh(body,mesh,dark,Vector3.ZERO);var b:=_mesh(body,mesh,dark,Vector3.ZERO)
			var hip:=Vector3(side*.37,.06,-.55+row*.31)
			var foot:=Vector3(side*(1.12+.12*sin(float(row)*PI/3.0)), -.64,-1.02+row*.64)
			legs.append({"upper":a,"lower":b,"hip":hip,"home":foot,"foot":body.to_global(foot),"from":body.to_global(foot),"to":body.to_global(foot),"phase":1.0,"side":side,"row":row})
	spiders[id]={"body":body,"legs":legs,"health":300.0,"target":-1,"next_scan":0.0,"attack":0.0,"cooldown":0.0,"style":0,"hit":false,"previous":Vector3.ZERO,"velocity":Vector3.ZERO,"steps":0}
	host.sandbox.undo_stack.append(["spider",id]);host._set_status("Mutant Spider spawned")
	return id
func remove(id:int)->void:
	if not spiders.has(id):return
	var s:Dictionary=spiders[id]
	if s.has("corpse"):
		for part in s.get("parts",[]):
			if is_instance_valid(part):
				if host.drag_prop==part:host._end_pointer()
				host.props.erase(part);part.collision_layer=0;part.collision_mask=0
		s.corpse.queue_free()
	else:
		var body:CharacterBody3D=s.body;body.collision_layer=0;body.queue_free()
	spiders.erase(id)
func clear()->void:
	for id in spiders.keys():remove(id)
	humanoids.clear()
func damage(id:int,amount:float,impulse:Vector3)->void:
	if not spiders.has(id):return
	var s:Dictionary=spiders[id]
	if float(s.health)<=0.0:
		if is_instance_valid(s.body) and impulse.length_squared()>.001:s.body.apply_central_impulse(impulse)
		return
	s.health=maxf(0.0,float(s.health)-amount);s.velocity=(Vector3(s.velocity)+impulse.limit_length(80.0)/45.0).limit_length(3.5)
	if float(s.health)<=0.0:_ragdoll_spider(id,s,impulse)
func _corpse_part(root:Node3D,id:int,at:Transform3D,shape:Shape3D,mass:float,velocity:Vector3)->RigidBody3D:
	var part:=RigidBody3D.new();part.mass=mass;part.collision_layer=1;part.collision_mask=1;part.linear_damp=.20;part.angular_damp=.65
	part.set_meta("monster_spider",id);part.set_meta("kind","Spider corpse")
	root.add_child(part);part.global_transform=at
	var col:=CollisionShape3D.new();col.shape=shape;part.add_child(col);part.linear_velocity=velocity
	return part
func _ragdoll_spider(id:int,s:Dictionary,impulse:Vector3)->void:
	var living:CharacterBody3D=s.body
	var root:=Node3D.new();root.name="SpiderCorpse_%d"%id;host.add_child(root)
	var v:Vector3=living.velocity;v+=impulse.limit_length(90.0)/28.0
	var shape:=CapsuleShape3D.new();shape.radius=.46;shape.height=1.45
	var core:=_corpse_part(root,id,living.global_transform,shape,20.0,v)
	# Align the central capsule along the long axis of the existing shell.
	core.get_child(0).rotation.x=PI*.5
	core.set_meta("half",Vector3(.48,.46,.73));host.props.append(core)
	var parts:Array=[core];var joints:Array=[]
	for child in living.get_children():
		if child is MeshInstance3D:
			var is_leg:=false
			for leg in s.legs:
				if child==leg.upper or child==leg.lower:is_leg=true;break
			if not is_leg:child.reparent(core,true)
	for leg in s.legs:
		var parent:RigidBody3D=core
		var anchor:Vector3=living.to_global(leg.hip)
		for mesh in [leg.upper,leg.lower]:
			var t:Transform3D=mesh.global_transform
			var length:float=maxf(.13,t.basis.y.length());var basis:Basis=t.basis.orthonormalized()
			var capsule:=CapsuleShape3D.new();capsule.radius=.065;capsule.height=maxf(.14,length)
			var part:=_corpse_part(root,id,Transform3D(basis,t.origin),capsule,.50,v)
			mesh.reparent(part,true)
			# Joint frames follow the last live leg pose, avoiding a death-time snap.
			var joint:=ConeTwistJoint3D.new();root.add_child(joint);joint.global_transform=Transform3D(basis,anchor)
			joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN,1.05);joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN,.60)
			joint.node_a=joint.get_path_to(parent);joint.node_b=joint.get_path_to(part)
			joints.append(joint);parts.append(part);parent=part
			anchor=t.origin+basis.y*length*.5
	# Avoid self-collision at the overlapping leg roots; the world still collides.
	for i in range(parts.size()):
		for j in range(i):parts[i].add_collision_exception_with(parts[j])
	living.collision_layer=0;living.collision_mask=0;living.queue_free()
	s.body=core;s.corpse=root;s.parts=parts;s.joints=joints;s.legs=[];s.attack=0.0;s.target=-1
func _segment(node:MeshInstance3D,a:Vector3,b:Vector3)->void:
	var d:=b-a;var length:float=maxf(.02,d.length());var up:=d/length
	var right:=up.cross(Vector3.FORWARD).normalized()
	if right.length_squared()<.01:right=up.cross(Vector3.RIGHT).normalized()
	node.transform=Transform3D(Basis(right,up,right.cross(up)).scaled_local(Vector3(1,length,1)),(a+b)*.5)
func _floor(body:CharacterBody3D,at:Vector3)->Vector3:
	var q:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.0,at-Vector3.UP*1.4,1,[body.get_rid()])
	var h:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position+Vector3.UP*.04 if not h.is_empty() else at
func _nearest(p:Vector3,exclude:int=-1)->int:
	if host.fighting_disabled:return -1
	var found:int=-1;var best:float=22.0*22.0
	for id in host.agents:
		if id==exclude or not host.sandbox._alive(id) or str(host.sandbox.roles.get(id,"")) in ROLES:continue
		var d:float=p.distance_squared_to(host.runtime.center(id))
		if d<best:best=d;found=id
	return found
func tick(dt:float)->void:
	clock+=dt
	for id in spiders:
		var s:Dictionary=spiders[id]
		if float(s.health)<=0.0:continue
		var body:CharacterBody3D=s.body
		if clock>=float(s.next_scan):s.target=_nearest(body.global_position);s.next_scan=clock+.22
		var target:int=s.target;var desired:=Vector3.ZERO
		var at:=body.global_position
		var gap:float=INF
		if not host.fighting_disabled and host.sandbox.ai_enabled and host.sandbox._alive(target):
			at=host.runtime.center(target);var diff:=at-body.global_position;diff.y=0;gap=diff.length()
			if gap>.05:
				var angle:float=atan2(-diff.x,-diff.z);body.rotation.y=lerp_angle(body.rotation.y,angle,1.0-exp(-8.0*dt))
				if gap>1.45 and float(s.attack)<=0.0:desired=diff.normalized()*4.4
			s.cooldown=maxf(0.0,float(s.cooldown)-dt)
			if gap<1.8 and absf(at.y-body.global_position.y)<1.35 and float(s.cooldown)<=0.0 and float(s.attack)<=0.0:
				s.attack=.001;s.style=rng.randi_range(0,2);s.hit=false;s.previous=body.to_global(Vector3(.50,.2,-.65))
		if not host.sandbox.ai_enabled or host.fighting_disabled:s.attack=0.0
		var v:Vector3=s.velocity;v=v.lerp(desired,1.0-exp(-6.0*dt));s.velocity=v
		body.velocity.x=v.x;body.velocity.z=v.z;body.velocity.y=0.0 if body.is_on_floor() else maxf(-12.0,body.velocity.y-9.8*dt)
		body.move_and_slide()
		if float(s.attack)>0.0:
			s.attack=float(s.attack)+dt
			if float(s.attack)>.78:s.attack=0.0;s.cooldown=.62
		for leg in s.legs:
			var hip:Vector3=leg.hip;var home:Vector3=body.to_global(leg.home)+v*.12
			var attacking:bool=float(s.attack)>0.0 and int(leg.row)==0 and (int(s.style)==2 or int(leg.side)==(1 if int(s.style)==0 else -1))
			var foot:Vector3=leg.foot
			if attacking:
				var t:float=float(s.attack);var wind:Vector3=body.to_global(Vector3(float(leg.side)*.8,.65,-.5))
				var reach:Vector3=body.to_global(Vector3(float(leg.side)*.12,.30,-1.95))
				if host.sandbox._alive(target):
					var target_pos:Vector3=host.runtime.center(target)
					var delta:Vector3=target_pos-wind
					reach=wind+(delta+delta.normalized()*.28).limit_length(2.3)
				foot=wind.lerp(reach,smoothstep(.20,.46,t)).lerp(home,smoothstep(.53,.78,t))
				if not bool(s.hit) and t>.23 and t<.60 and host.sandbox._alive(target):
					var prev:Vector3=leg.foot;var ray:=foot-prev
					if ray.length()>.002:
						var end:=foot+ray.normalized()*.17
						var q:=PhysicsRayQueryParameters3D.create(prev,end,1,[body.get_rid()]);var wall:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(q)
						if not wall.is_empty():end=wall.position
						var pick:PackedFloat32Array=host.runtime.ray_pick(target,prev,end)
						if pick.size()==4:
							var point:=Vector3(pick[1],pick[2],pick[3]);var impulse:Vector3=(ray.normalized()+Vector3.UP*.12).normalized()*(55.0 if int(s.style)==2 else 37.0)
							if host.player_motion!=null and host.player_motion.owns(target):host.player_motion.interrupt(target)
							host.sandbox.brain._melee_contact(target,int(pick[0]),point,impulse,ray.length()/maxf(dt,.001),34.0 if int(s.style)==2 else 23.0,-1,.8,"Creature strike");s.hit=true
			else:
				if float(leg.phase)>=1.0 and (foot.distance_to(home)>.44 or absf(foot.y-home.y)>.6) and (posmod(int(floor(clock*6.0)),2)==posmod(int(leg.row)+(0 if int(leg.side)<0 else 1),2) or foot.distance_to(home)>1.0):
					leg.from=foot;leg.to=_floor(body,home);leg.phase=0.0;s.steps=int(s.steps)+1
				if float(leg.phase)<1.0:
					leg.phase=minf(1.0,float(leg.phase)+dt*(5.0+v.length()*.9));var t:float=leg.phase
					foot=Vector3(leg.from).lerp(leg.to,smoothstep(0.0,1.0,t))+Vector3.UP*sin(t*PI)*.27
			leg.foot=foot
			var local:Vector3=body.to_local(foot);var knee:Vector3=hip.lerp(local,.48)+Vector3(float(leg.side)*.32,.48,0)
			_segment(leg.upper,hip,knee);_segment(leg.lower,knee,local)
func relentless(id:int)->bool:
	return humanoids.has(id) and host.sandbox._alive(id)
func bullet_hit(id:int,part:int,point:Vector3,dir:Vector3,amount:float,power:float,source:int)->bool:
	if not relentless(id):return false
	host.runtime.impulse(id,part,point,dir*power*(.30 if host.agents[id].get("monster_ability","")=="Heavy" else .48))
	host.sandbox.brain._damage(id,amount,source,point,false,part,false)
	if host.impact_fx!=null:host.impact_fx.emit(point,-dir,14)
	host._voxel_hit(id,part,point,dir)
	return true
func danger_for(id:int,p:Vector3)->Vector3:
	var best:float=13.0*13.0;var at:=Vector3.INF
	for s in spiders.values():
		if float(s.health)<=0.0:continue
		var q:Vector3=s.body.global_position;var d:float=p.distance_squared_to(q)
		if d<best and host.sandbox._visible(p+Vector3.UP*.4,q+Vector3.UP*.9):best=d;at=q
	for other in humanoids:
		if other==id or not host.sandbox._alive(other):continue
		var q:Vector3=host.runtime.center(other);var d:float=p.distance_squared_to(q)
		if d<best and host.sandbox._visible(p+Vector3.UP*.4,q+Vector3.UP*.4):best=d;at=q
	return at
func decide(brain,id:int,b:Dictionary,p:Vector3,role:String)->bool:
	if role in ROLES:
		var enemy:int=_nearest(p,id)
		if enemy<0:b["move"]=Vector2.ZERO;b["run"]=false;return true
		var q:Vector3=host.runtime.center(enemy);var gap:float=p.distance_to(q);var ability:String=host.agents[id].get("monster_ability","Heavy")
		b["state"]="Monster pursuit";b["target"]=enemy
		if gap>1.25 or not host.sandbox._visible(p+Vector3.UP*.3,q+Vector3.UP*.3):brain._go(id,b,p,q,true);return true
		b["move"]=Vector2.ZERO;b["run"]=false;brain._face_target(id,host.runtime.part_frames(id),q)
		if brain.time>=float(b.get("next_attack",0.0)):
			b["next_attack"]=brain.time+(.55 if ability=="Runner" else 1.0)
			if role=="Distorted Homer" and enemy!=host.sandbox.hero and rng.randf()<(.45 if ability=="Grappler" else .18):
				brain.gesture(id,"Grapple hold",enemy)
				if brain.actions.has(id) and brain.actions[id].kind=="Grapple hold":
					brain.actions[id]["monster_hold"]=true;brain.actions[id]["duration"]=2.4
			elif ability=="Grappler" and enemy!=host.sandbox.hero and rng.randf()<.45:brain.gesture(id,"Tackle",enemy)
			else:brain.attack(id,enemy,"Punch",["Left","Right","Down"][rng.randi_range(0,2)],1.0)
		return true
	if not brain.fear_enabled or (spiders.is_empty() and humanoids.is_empty()):return false
	if role in ["Civilian","Homer AI"] or (brain.living.has(id) and not brain.living.is_officer(id)):
		var at:Vector3=danger_for(id,p)
		if at.is_finite():
			var away:=p-at;away.y=0.0
			if away.length_squared()<.01:away=Vector3.BACK
			b["monster_panic_until"]=brain.time+.65;b["fear"]=1.0;b["state"]="Flee monster";brain._go(id,b,p,p+away.normalized()*8.0,true);return true
	return false
func reaction_fight(brain,id:int,dt:float,enemy_override:int=-1,monster:bool=true)->void:
	if host.fighting_disabled:return
	var b:Dictionary=host.sandbox.brains.get(id,{})
	var p:Vector3=host.runtime.center(id);var enemy:int=_nearest(p,id) if monster else enemy_override
	if enemy<0 or not host.sandbox._alive(enemy):return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return
	var q:Vector3=host.runtime.center(enemy);var dir:Vector3=q-p;dir.y=0.0
	var gap:float=dir.length();dir=dir.normalized()
	b["state"]="Relentless attack" if monster else "Fight";b["target"]=enemy
	if not monster:brain._face_target(id,f,q)
	brain.locomotion.drive(id,Vector2(0.0,clampf(gap-(1.0 if monster else 0.86),0.0,1.0)),atan2(-dir.x,-dir.z),true,f,true)
	if gap>(2.7 if monster else 1.45):return
	var attack_key:String="relentless_attack" if monster else "fighter_reach_attack"
	var a:Dictionary=b.get(attack_key,{})
	if a.is_empty() or float(a.t)>(0.85 if monster else 0.72/brain.strike_pace(id)) or int(a.target)!=enemy:
		var hand:int=16 if rng.randf()<.5 else 20
		if host.runtime.is_severed(id,hand):hand=36-hand
		if host.runtime.is_severed(id,hand):return
		a={"t":0.0,"target":enemy,"hand":hand,"previous":brain._p(f,hand),"hit":false,"power":1.0 if monster else 0.72};b[attack_key]=a
		if not monster:brain.spend_strike(id,9.0)
	a.t=float(a.t)+dt
	var hand:int=a.hand
	if host.runtime.is_severed(id,hand):b.erase(attack_key);return
	var now:Vector3=brain._p(f,hand)
	var target_frame:PackedFloat32Array=host.runtime.part_frames(enemy)
	var target_point:Vector3=q+Vector3.UP*.12
	if not monster and target_frame.size()==147:target_point=brain._p(target_frame,10)
	var goal:Vector3=target_point if float(a.t)>.20 else brain._p(f,hand-2)-dir*.18+Vector3.UP*.1
	var out:PackedFloat32Array=f.duplicate();brain._arm_pose(out,f,hand-2,goal,Vector3.DOWN)
	var weights:=PackedFloat32Array();weights.resize(21)
	for j in range(hand-3,hand+1):weights[j]=1.0 if not host.runtime.is_severed(id,j) else 0.0
	host.runtime.stable_animator(id,out,weights)
	if float(a.t)>.20 and float(a.t)<.65:
		var drive:Vector3=(goal-now).limit_length(.4 if monster else .30)*(18.0 if monster else 12.0)*clampf(dt*60.0,0.0,1.0)
		host.runtime.impulse(id,hand,now,drive);brain._physical_hit(id,a,f)
	a.previous=now
