extends RefCounted
## Direct-animation players in the existing authoritative ENet world.
## Guests submit inputs only. The server runs collision, damage, ammo and vehicles.
const Avatar=preload("res://scripts/sandbox_avatar.gd")
var lan
var host
var players:Dictionary={}
var visuals:Dictionary={}
var snapshot:Dictionary={}
var local_sequence:=0
var local_vehicle:=""
func _init(owner):
	lan=owner;host=owner.host
func add(peer_id:int)->bool:
	var g=load("res://scripts/sandbox_game.gd").new(host)
	g.player=Avatar.new();host.add_child(g.player);g.player.global_position=host._default_spawn_position(lan.guests.size()+3)
	if not g.player.setup():g.player.queue_free();return false
	g.player.set_third_person(true);g.gun_index=host.sandbox._find_weapon("pistol");g.enabled=true;players[peer_id]=g
	return true
func remove(peer_id:int)->void:
	if players.has(peer_id):
		var g=players[peer_id]
		if is_instance_valid(g.vehicle):g.vehicle.remove_meta("direct_driver");g.vehicle.park()
		if g.ragdoll>=0 and host.agents.has(g.ragdoll):
			var saved:int=host.selected;host.selected=g.ragdoll;host._remove_homer();host.selected=saved if host.agents.has(saved) else -1
		if is_instance_valid(g.player):g.player.queue_free()
		players.erase(peer_id)
	if visuals.has(peer_id):
		if is_instance_valid(visuals[peer_id]):visuals[peer_id].queue_free()
		visuals.erase(peer_id)
func clear()->void:
	for id in players.keys():remove(id)
	for id in visuals.keys():remove(id)
	snapshot.clear();local_vehicle="";local_sequence=0
func get_game(id:int):
	return host.direct_sandbox if id==1 else players.get(id)
func active_games()->Array:
	var result:Array=players.values()
	if host.direct_sandbox.enabled:result.append(host.direct_sandbox)
	return result
func _view(g)->Transform3D:
	return Transform3D(Basis(Vector3.UP,g.yaw)*Basis(Vector3.RIGHT,g.pitch),g.player.global_position+Vector3.UP*g.player.eye_height)
func _state(g)->Dictionary:
	var car:String=str(g.vehicle.get_meta("map_id","")) if is_instance_valid(g.vehicle) else ""
	var row:Dictionary={"p":g.player.global_position,"v":g.player.velocity,"yaw":g.yaw,"pitch":g.pitch,"crouch":g.player.crouched,"ground":g.player.grounded,"air":g.player.air_time,"item":g.equipped,"gun":g.gun_index,"hp":g.health,"mag":g.mag,"reserve":g.reserve,"ragdoll":g.ragdoll,"car":car}
	# Optional compact event; idle snapshots retain the original wire size.
	var code:int=["","punch","punch_left","shoot","reload"].find(g.player.action_name)
	if g.player.flying:row["fly"]=true
	if g.player.mantle_length>0:row["mantle"]=Vector2(g.player.mantle_age,g.player.mantle_length);row["mc"]=g.player.mantle_clip
	if code>0:row["a"]=Vector3i(g.player.action_serial,code,int(g.player.action_age*1000))
	return row
func states()->Dictionary:
	var rows:Dictionary={}
	if host.direct_sandbox.enabled:rows[1]=_state(host.direct_sandbox)
	for id in players:rows[id]=_state(players[id])
	return rows
func valid_view(id:int,view:Transform3D)->bool:
	var g=get_game(id)
	return g!=null and is_instance_valid(g.player) and view.origin.distance_to(g.player.global_position+Vector3.UP*g.player.eye_height)<5.5
func input(id:int,move:Vector2,yaw:float,pitch:float,run:bool,jump:bool,crouch:bool,item:String,gun:int=-1)->void:
	if not players.has(id) or not move.is_finite() or not is_finite(yaw) or not is_finite(pitch) or not item in ["Physgun","Toolgun","Gun","Unarmed"]:return
	var row:Dictionary=lan.remote_inputs[id];var now:=Time.get_ticks_msec()
	if now-int(row.get("direct_at",0))<15:return
	row.merge({"move":move.limit_length(1),"yaw":wrapf(yaw,-PI,PI),"pitch":clampf(pitch,-1.49,1.49),"run":run,"jump":jump,"crouch":crouch,"item":item,"gun":gun,"direct_at":now},true)
func server_tick(dt:float)->void:
	if not host.running:return
	var now:=Time.get_ticks_msec()
	for id in players:
		var g=players[id];var row:Dictionary=lan.remote_inputs.get(id,{})
		if g.death_wait>0:
			g.death_wait=maxf(0,g.death_wait-dt)
			if g.death_wait==0:
				if g.ragdoll>=0 and host.agents.has(g.ragdoll):
					host.selected=g.ragdoll;host._remove_homer()
				g.ragdoll=-1;g.player.show();g.player.shape.disabled=false;g.health=200;g.player.global_position=host._default_spawn_position(3);g.player.velocity=Vector3.ZERO
		if g.ragdoll>=0:
			if host.agents.has(g.ragdoll):
				g.health=minf(g.health,float(host.agents[g.ragdoll]["health"]))
				if g.health<=0 and g.death_wait<=0:g.death_wait=2.0
			g._recover_native(dt);continue
		var fresh:bool=now-int(row.get("direct_at",0))<500
		var move:Vector2=row.get("move",Vector2.ZERO) if fresh else Vector2.ZERO
		g.yaw=float(row.get("yaw",g.yaw));g.pitch=float(row.get("pitch",g.pitch))
		g.equipped=str(row.get("item","Physgun"));g.player.armed=g.equipped!="Unarmed";g.player.equipment=g.equipped
		g.select_gun(int(row.get("gun",g.gun_index)))
		g.next_fire=maxf(0,g.next_fire-dt)
		if g.reload_time>0:
			g.reload_time=maxf(0,g.reload_time-dt)
			if g.reload_time==0:
				var added:int=mini(g.capacity()-g.mag,g.reserve);g.mag+=added;g.reserve-=added
		if is_instance_valid(g.vehicle):
			g.vehicle.drive(move,32.0,dt,fresh and row.get("jump",false));g.player.global_position=g.vehicle.global_position+Vector3.UP*.65;continue
		g.player.view_yaw=g.yaw;g.player.view_pitch=g.pitch
		g.player.motor(dt,move,fresh and row.get("jump",false),fresh and row.get("run",false),false,row.get("crouch",false))
		g.player.show_equipment(g.equipped)
		if g.player.last_impact>8.5:g.damage((g.player.last_impact-8.5)*4.0)
		if g.player.last_impact>13.5 or g.health<=0:g._native_reaction()
		if g.ragdoll>=0 and host.agents.has(g.ragdoll):host.agents[g.ragdoll]["lan_guest"]=id
		if g.player.global_position.y< -25:g.player.global_position=host._default_spawn_position(3);g.player.velocity=Vector3.ZERO
func action(id:int,kind:String)->void:
	if not players.has(id) or not host.running:return
	var g=players[id]
	if g.ragdoll>=0 or g.health<=0:return
	if kind=="flight" and not is_instance_valid(g.vehicle):g.player.toggle_flight();return
	if kind=="physical":g._native_reaction();return
	if kind=="reload":
		if g.reload_time<=0 and g.mag<g.capacity() and g.reserve>0:g.reload_time=1.05;g.player.trigger_reload()
		return
	if kind=="use":
		if is_instance_valid(g.vehicle):
			var pos:Vector3=g.vehicle.global_position+g.vehicle.global_basis.x*1.8
			g.vehicle.remove_meta("direct_driver");g.vehicle.park();g.vehicle=null;g.player.global_position=pos;g.player.shape.disabled=false;g.player.show();return
		var best:=3.2
		for body in host.props:
			if not is_instance_valid(body) or not body.has_method("drive") or body.has_meta("direct_driver") or body.has_meta("npc_driver") or body==host.direct_sandbox.vehicle:continue
			var d:float=body.global_position.distance_to(g.player.global_position)
			if d<best:best=d;g.vehicle=body
		if is_instance_valid(g.vehicle):g.vehicle.set_meta("direct_driver",id);g.vehicle.freeze=false;g.vehicle.sleeping=false;g.player.shape.disabled=true;g.player.hide()
		return
	if kind not in ["fire_gun","fire_melee"] or g.next_fire>0 or g.reload_time>0 or is_instance_valid(g.vehicle):return
	var melee:bool=kind=="fire_melee"
	if g.equipped!=("Unarmed" if melee else "Gun"):return
	if not melee:
		if g.mag<=0:return
		g.mag-=1;g.next_fire=host.sandbox.weapon_interval(g.gun_index)
	else:g.next_fire=.36
	g.player.trigger_attack(melee)
	var view:=_view(g);fire(g,view.origin,-view.basis.z,melee)
func fire(shooter,origin:Vector3,direction:Vector3,melee:bool)->bool:
	var reach:float=2.2 if melee else 50.0
	var end:=origin+direction*reach
	var q:=PhysicsRayQueryParameters3D.create(origin,end,1|128,[shooter.player.get_rid()])
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(q)
	var closest:float=origin.distance_to(hit.position) if not hit.is_empty() else reach
	var actor:=-1;var part:=-1;var point:=Vector3.ZERO
	for id in host.agents:
		if id==shooter.ragdoll:continue
		var picked:PackedFloat32Array=host._actor_ray_pick(id,origin,end)
		if picked.size()!=4:continue
		var at:=Vector3(picked[1],picked[2],picked[3])
		if origin.distance_to(at)<closest:closest=origin.distance_to(at);actor=id;part=int(picked[0]);point=at
	if actor<0 and not hit.is_empty():
		for game in active_games():
			if game!=shooter and hit.collider==game.player:
				game.damage(16.0 if melee else host.sandbox.weapon_damage(shooter.gun_index));return true
	# Local host continues through its existing complete native hit pipeline.
	if shooter==host.direct_sandbox:return false
	if actor>=0:
		if melee:
			host.runtime.melee(actor,point,direction*host.strength,origin)
			host.agents[actor]["health"]=maxf(0,float(host.agents[actor]["health"])-16)
		else:
			var hp:float=float(host.agents[actor]["health"])
			var left:float=host.sandbox.brain.weapon_reaction(actor,shooter.gun_index,part,point,direction,hp,host.shot_force)
			if left>=0:host.agents[actor]["health"]=left
		host.hit_marks[actor]={"point":point,"time":host.face_clock};return true
	if not hit.is_empty() and hit.collider is RigidBody3D and hit.collider in host.props and not hit.collider.freeze:
		hit.collider.apply_impulse(direction*(24.0 if melee else 75.0),hit.position-hit.collider.global_position)
	return true
func accept(rows:Dictionary)->void:
	if rows.size()>4:return
	snapshot=rows
	var self_id:int=lan.multiplayer.get_unique_id()
	var g=host.direct_sandbox
	if not g.enabled:return
	for id in rows:
		var r:Variant=rows[id]
		if not r is Dictionary or not r.get("p") is Vector3 or not r.p.is_finite() or not r.get("v") is Vector3 or not r.v.is_finite():continue
		if id==self_id:
			if g.player.global_position.distance_to(r.p)>2.0:g.player.global_position=r.p;g.player.velocity=r.v
			g.health=clampf(float(r.hp),0,200);
			if int(r.get("gun",-1))==g.gun_index:g.mag=int(r.mag);g.reserve=int(r.reserve)
			local_vehicle=str(r.car)
			g.net_hp=g.health;g.net_mag=g.mag;g.net_reserve=g.reserve
			g.ragdoll=lan.remote_actors.get(int(r.ragdoll),-1)
			g.player.visible=int(r.ragdoll)<0 and local_vehicle.is_empty()
			g.player.shape.disabled=not g.player.visible
			if not g.player.visible:g.player.global_position=r.p
			continue
		if not visuals.has(id):
			var a=Avatar.new();host.add_child(a);a.global_position=r.p
			if not a.setup():a.queue_free();continue
			a.set_third_person(true);a.collision_layer=0;a.collision_mask=0;a.shape.disabled=true;visuals[id]=a
	for id in visuals.keys():
		if not rows.has(id):remove(id)
func client_tick(dt:float)->void:
	var g=host.direct_sandbox
	if not g.enabled:return
	for id in visuals:
		var r:Dictionary=snapshot.get(id,{})
		if r.is_empty():continue
		var a=visuals[id];a.visible=int(r.ragdoll)<0 and str(r.car).is_empty()
		a.global_position=a.global_position.lerp(r.p,minf(1,dt*16));a.velocity=r.v;a.view_yaw=float(r.yaw);a.view_pitch=float(r.pitch);a.crouched=bool(r.crouch);a.grounded=bool(r.ground);a.air_time=float(r.air);a.armed=str(r.item)!="Unarmed";a.equipment=str(r.item)
		var gun:int=int(r.get("gun",-1))
		if gun>=0 and gun<host.runtime.weapon_count():a.weapon_name=str(host.runtime.weapon_name(gun))
		var event:Vector3i=r.get("a",Vector3i(a.action_serial,0,0))
		if event.x!=a.action_serial and event.y in [1,2,3,4]:
			var gesture:String=["","punch","punch_left","shoot","reload"][event.y]
			if gesture=="reload":a.trigger_reload()
			else:a.trigger_attack(gesture!="shoot");a.action_name=gesture
			a.action_serial=event.x;a.action_age=float(event.z)*.001
		a.flying=bool(r.get("fly",false))
		var mantle:Vector2=r.get("mantle",Vector2.ZERO);a.mantle_age=mantle.x;a.mantle_length=mantle.y;a.mantle_clip=str(r.get("mc","mantle_low"))
		if a.visible:a.animate(dt,Vector2(a.velocity.x,a.velocity.z).length()>5.5,false);a.show_equipment(str(r.item))
	var id:int=lan.multiplayer.get_unique_id()
	var r:Dictionary=snapshot.get(id,{})
	if not r.is_empty() and g.player.visible:
		var error:Vector3=r.p-g.player.global_position
		# Allow latency-sized prediction error, then gently close positional drift.
		if error.length()>.45:g.player.global_position+=error.limit_length(dt*2.5)
	var old_vehicle:bool=is_instance_valid(g.vehicle)
	g.vehicle=lan.remote_props.get(local_vehicle)
	if old_vehicle!=is_instance_valid(g.vehicle):host._update_layout()
