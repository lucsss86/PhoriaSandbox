extends Node
## LAN first release. One host owns the real physics world, guests send bounded
## movement/action requests and receive native pose + prop snapshots. No central
## services, UPnP, public relay, or client-authoritative physics.
const PROTOCOL:=11
var direct_room
var world_commands:Array=[]
var guest_undo:Dictionary={}
var room_mode:=5
var player_views:Dictionary={}
var held_props:Dictionary={}
var local_held:=""
var held_point:=Vector2.ZERO
var held_depth:=3.0
var remote_goals:Dictionary={}
var view_times:Dictionary={}
var social
const MODES=["Character","Sandbox","Spectator"]
var allowed_modes:Array=["Character","Sandbox","Spectator"]
var guest_modes:Dictionary={}
var local_mode:="Character"
var mode_layer:CanvasLayer
var mode_select:OptionButton
var mode_status:Label
var mode_tools:HBoxContainer
var held_actor_positions:Dictionary={}
const InternetDirectory=preload("res://scripts/internet_directory.gd")
var internet
const SkateRules=preload("res://scripts/skate_server_rules.gd")
var skate_rules=SkateRules.new()
var skate_stats:Dictionary={}
var skate_event_seen:=0
var last_stats_at:=-1000
var pending_contact:=false
var pending_contact_at:=0
var contact_count:=0
var stats_label:Label
const DISCOVERY_PORT:=24561
const DEFAULT_PORT:=24560
const MAX_CLIENTS:=3
const SNAPSHOT_INTERVAL:=0.05
var host
var skate_room:=false
var skate_spawn_offset:=0.0
var skate_sequence:=0
var skate_frames:Dictionary={}
var skate_visuals:Dictionary={}
var skate_seen:Dictionary={}
var skate_last_sequence:Dictionary={}
var role:="offline"
var ready_for_clients:=false
var world_ready:=false
var peer:ENetMultiplayerPeer
var room_name:="Phoria:Sandbox"
var port:=DEFAULT_PORT
var status:="Offline"
var guests:Dictionary={}
var remote_inputs:Dictionary={}
var remote_actors:Dictionary={}
var remote_props:Dictionary={}
var prop_descriptors:Dictionary={}
var own_remote_id:=-1
var clock:=0.0
var input_clock:=0.0
var broadcast_clock:=0.0
var listener:PacketPeerUDP
var announcer:PacketPeerUDP
var discovered:Dictionary={}
var last_snapshot:=-1
var serial:=0
var join_clock:=0.0
var latest_pose:Dictionary={}
var pose_from:Dictionary={}
var interpolation:=0.0
func setup(studio)->void:
	host=studio
	direct_room=preload("res://scripts/direct_sandbox_lan.gd").new(self)
	social=preload("res://scripts/server_social.gd").new();social.name="ServerSocial";add_child(social);social.setup(self)
	internet=InternetDirectory.new();add_child(internet);internet.setup(self)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
func is_host()->bool:return role=="host"
func is_client()->bool:return role=="client"
func local_addresses()->String:
	var addresses:Array[String]=[]
	for address in IP.get_local_addresses():
		if address.begins_with("127.") or address.contains(":"):continue
		addresses.append(address)
	return ", ".join(addresses) if not addresses.is_empty() else "No IPv4 address found"
func browse()->void:
	if listener!=null:return
	listener=PacketPeerUDP.new()
	if listener.bind(DISCOVERY_PORT,"0.0.0.0")!=OK:listener.close();listener=null
func host_room(title:String,listen_port:int,mode:int=5)->bool:
	stop(false)
	host._sdk_clear_animals()
	if listen_port<1024 or listen_port>65535 or listen_port==DISCOVERY_PORT:status="Choose a valid UDP port other than 24561";return false
	peer=ENetMultiplayerPeer.new()
	var err:=peer.create_server(listen_port,MAX_CLIENTS,3)
	if err!=OK:peer=null;status="Cannot bind host port (%d)"%err;return false
	multiplayer.multiplayer_peer=peer;role="host";room_name=title.strip_edges().left(40)
	if room_name.is_empty():room_name="Phoria:Sandbox"
	port=listen_port;room_mode=mode;skate_room=mode==4;ready_for_clients=false;status="Starting local server"
	announcer=PacketPeerUDP.new();announcer.set_broadcast_enabled(true);announcer.set_dest_address("255.255.255.255",DISCOVERY_PORT)
	return true
func start_world()->void:
	ready_for_clients=is_host() and not host.frontend_active and ((skate_room and host.session_mode==4 and host.skate.active) or (not skate_room and host.session_mode==room_mode and (room_mode==0 or (room_mode==6 and host.direct_sandbox.enabled) or host.agents.has(host.sandbox.hero))))
	status="Hosting %s · UDP %d · %s"%[room_name,port,local_addresses()] if ready_for_clients else "Could not start selected mode"
	if not ready_for_clients:stop(false);status="Could not start selected mode"
	else:
		if skate_room:skate_rules.add(1)
		if room_mode==0:host.free_move=true;host.follow=false;host._update_layout()
		social.start_host()
func join_room(address:String,remote_port:int)->bool:
	stop(false)
	host._sdk_clear_animals()
	address=address.strip_edges()
	if not address.is_valid_ip_address() or remote_port<1024 or remote_port>65535:status="Enter the host's IP address and valid port";return false
	peer=ENetMultiplayerPeer.new()
	var err:=peer.create_client(address,remote_port,3)
	if err!=OK:peer=null;status="Cannot start ENet client (%d)"%err;return false
	role="client";world_ready=false;join_clock=0.0;port=remote_port;last_snapshot=-1
	multiplayer.multiplayer_peer=peer;status="Connecting to %s:%d…"%[address,remote_port];return true
func _connected()->void:
	if is_client():status="Connected; requesting the host's map";_request_join.rpc_id(1,PROTOCOL,social.username,social.avatar,social.install_id)
func _connection_failed()->void:
	if is_client():stop(false);status="Connection failed. Check network, firewall, host IP and forwarded UDP port."
func _server_disconnected()->void:
	if is_client():stop(true);status="Host disconnected"
func stop(return_to_menu:bool=true)->void:
	if social!=null:social.reset()
	if is_instance_valid(internet):internet.end_public()
	var previous:String=role
	var was_direct:bool=room_mode==6
	if direct_room!=null:direct_room.clear()
	if was_direct and previous=="client" and host.direct_sandbox.enabled:host.direct_sandbox.leave();host.session_mode=0;host.player_mode=false
	var was_skate:bool=skate_room
	world_commands.clear();guest_undo.clear();held_actor_positions.clear();player_views.clear();held_props.clear();remote_goals.clear();view_times.clear();local_held="";room_mode=5
	_clear_skate_visuals();skate_room=false;skate_spawn_offset=0.0;skate_sequence=0;skate_frames.clear();skate_seen.clear();skate_last_sequence.clear()
	skate_rules.reset();skate_stats.clear();skate_event_seen=0;last_stats_at=-1000;pending_contact=false;pending_contact_at=0;contact_count=0
	if is_instance_valid(stats_label):stats_label.get_parent().queue_free();stats_label=null
	role="offline";ready_for_clients=false;world_ready=false
	if peer!=null:peer.close();peer=null
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	if announcer!=null:announcer.close();announcer=null
	if host!=null and host.runtime!=null and not was_skate:
		if previous=="host":
			var saved:int=host.selected
			for id in guests.values():
				if host.agents.has(id):host.selected=id;host._remove_homer()
			if host.agents.has(saved):host.selected=saved
		elif previous=="client":
			if is_instance_valid(host.frontend):host.frontend.launched=false
			host.running=false
			if host.sandbox!=null:host.sandbox.hero=-1
			for id in remote_actors.values():
				if host.agents.has(id):host.selected=id;host._remove_homer()
			for body in remote_props.values():
				if is_instance_valid(body):host.props.erase(body);body.queue_free()
	guest_modes.clear();local_mode="Character";_clear_mode_panel();guests.clear();remote_inputs.clear();remote_actors.clear();remote_props.clear();prop_descriptors.clear();latest_pose.clear();pose_from.clear();own_remote_id=-1;last_snapshot=-1;serial=0
	camera_fingers.clear();movement_finger=-1;right_drag=false
	if host!=null:host.touch_stick=Vector2.ZERO;host.stick=Vector2.ZERO
	status="Offline"
	if return_to_menu and previous!="offline" and host!=null and is_instance_valid(host.frontend):
		host.frontend.show_menu();host.frontend._switch_tab("Multiplayer")
func _peer_disconnected(peer_id:int)->void:
	if not is_host():return
	if direct_room!=null:direct_room.remove(peer_id)
	guest_undo.erase(peer_id);player_views.erase(peer_id);held_props.erase(peer_id);remote_goals.erase(peer_id);view_times.erase(peer_id)
	if skate_room:
		guests.erase(peer_id);skate_rules.remove(peer_id);skate_frames.erase(peer_id);skate_seen.erase(peer_id);skate_last_sequence.erase(peer_id);_remove_skate_visual(peer_id);social.remove_guest(peer_id);return
	if guests.has(peer_id):
		var id:int=guests[peer_id];var saved:int=host.selected
		if host.agents.has(id):host.selected=id;host._remove_homer()
		if host.agents.has(saved):host.selected=saved
	guests.erase(peer_id);remote_inputs.erase(peer_id);guest_modes.erase(peer_id);social.remove_guest(peer_id)
func _spawn_guest(peer_id:int)->int:
	var saved:int=host.selected
	var at:Vector3=host._default_spawn_position(guests.size()+1)
	var id:int=host.sandbox.spawn("LAN guest",at)
	if id>=0:host.agents[id]["lan_guest"]=peer_id;host.agents[id]["health"]=200.0
	if host.agents.has(saved):host.selected=saved
	return id
@rpc("any_peer","call_remote","reliable")
func _request_join(version:int,username:String,avatar:int,install_id:String)->void:
	if not is_host():return
	var sender:=multiplayer.get_remote_sender_id()
	if sender<=1 or guests.has(sender):return
	if version!=PROTOCOL or not ready_for_clients or host.frontend_active or guests.size()>=MAX_CLIENTS or (not skate_room and room_mode not in [0,6] and host.agents.size()>=host.MAX_AGENTS):
		_rejected.rpc_id(sender,"Server is busy, full or uses a different version");return
	var denied:String=social.admission(username,avatar,install_id)
	if not denied.is_empty():_rejected.rpc_id(sender,denied);return
	if skate_room:
		var slot:int=1
		while slot in guests.values():slot+=1
		guests[sender]=slot;skate_rules.add(sender)
		_send_skate_map.rpc_id(sender,str(host.stage),room_name,slot)
		social.add_guest(sender,username,avatar,install_id)
		return
	var id:int=-sender if room_mode in [0,6] else _spawn_guest(sender)
	if room_mode==6 and not direct_room.add(sender):_rejected.rpc_id(sender,"No free animated player slot");return
	if id<0 and room_mode not in [0,6]:_rejected.rpc_id(sender,"No free Homer slot");return
	guests[sender]=id;guest_modes[sender]="Character" if room_mode==6 else allowed_modes[0];remote_inputs[sender]={"move":Vector2.ZERO,"yaw":0.0,"run":false,"at":Time.get_ticks_msec(),"last_action":0,"respawn_at":0}
	_send_map.rpc_id(sender,str(host.stage),id,room_name,allowed_modes,guest_modes[sender],room_mode)
	if room_mode==6:_direct_map_graphics.rpc_id(sender,host.map_graphics.config)
	_send_snapshot(sender)
	social.add_guest(sender,username,avatar,install_id)
@rpc("authority","call_remote","reliable")
func _rejected(reason:String)->void:
	if is_client():stop(false);status=reason.left(150)
@rpc("authority","call_remote","reliable")
func _send_map(stage:String,id:int,title:String,rules:Array,mode:String,game_mode:int)->void:
	if not is_client() or world_ready:return
	# Host owns all geometry. Built-in static geometry is recreated using the
	# same stage; custom objects arrive in the prop snapshot.
	if stage not in host.frontend.MAPS:stage="Room"
	host._set_session(0);host._set_stage(stage)
	for a in host.agents.keys():host.selected=a;host._remove_homer()
	host._clear_props()
	room_mode=game_mode if game_mode in [0,2,5,6] else 5
	host.session_mode=room_mode;host.player_mode=room_mode in [2,5];host.infinite_health=room_mode==0;host.follow=room_mode in [2,5];host.free_move=room_mode==0;host.dock_visible=false
	if room_mode==6:host.direct_sandbox.enter()
	host._refresh_mode_picker();host._set_tool("Grab" if room_mode in [0,6] else "Camera");host._update_layout()
	own_remote_id=id;room_name=title.left(40);world_ready=true
	host.frontend.launched=true;host.frontend.previous_running=false;host.frontend._enter_game();host.frontend.root.hide()
	if room_mode==6:
		host.frontend_input_blocked=false;host.dock_visible=false
		if host.drawn_ui!=null and host.drawn_ui.menu_open:host.drawn_ui._close_menu()
		host._update_layout()
	host.running=false;status="Joined "+room_name;allowed_modes=rules;local_mode=mode
	if room_mode!=6:if_not_playroom_panel()
@rpc("any_peer","call_remote","unreliable_ordered",2)
func _input_packet(move:Vector2,heading:float,run:bool)->void:
	if not is_host() or skate_room or room_mode==6:return
	var sender:=multiplayer.get_remote_sender_id()
	if guest_modes.get(sender)!="Character" or not guests.has(sender) or not move.is_finite() or not is_finite(heading):return
	var row:Dictionary=remote_inputs[sender]
	var now:int=Time.get_ticks_msec()
	if now-int(row["at"])<16:return
	row["move"]=move.limit_length(1.0);row["yaw"]=wrapf(heading,-PI,PI);row["run"]=run;row["at"]=now
@rpc("any_peer","call_remote","reliable")
func _action(kind:String)->void:
	if not is_host() or skate_room or room_mode==6 or host.frontend_active:return
	var sender:=multiplayer.get_remote_sender_id()
	if not guests.has(sender) or guest_modes.get(sender)!="Character":return
	var row:Dictionary=remote_inputs[sender];var now:int=Time.get_ticks_msec()
	if now-int(row.get("last_action",0))<400:return
	row["last_action"]=now;var id:int=guests[sender]
	if not host.agents.has(id):return
	if kind=="respawn":
		if float(host.agents[id]["health"])>0.0 or now-int(row.get("respawn_at",0))<2000:return
		row["respawn_at"]=now;var saved:int=host.selected;host.selected=id;host._remove_homer();guests.erase(sender)
		var replacement:int=_spawn_guest(sender)
		if host.agents.has(saved):host.selected=saved
		if replacement>=0:guests[sender]=replacement;_set_own_actor.rpc_id(sender,replacement);social.refresh_roster()
		return
	if not host.sandbox._alive(id) or host.recovery.shot_locked(id) or host.recovery.rising(id):return
	if kind=="getup":host.recovery.begin(id);return
	match kind:
		"attack":
			var origin:Vector3=host.runtime.center(id);var h:float=row.yaw;var forward:=Vector3(-sin(h),0,-cos(h))
			var armed:bool=host.sandbox.brain._firearm(id)
			var target:=-1;var distance:float=18.0 if armed else 2.2
			for other in host.agents:
				if other==id or not host.sandbox._alive(other):continue
				var at:Vector3=host.runtime.center(other);var offset:Vector3=at-origin
				if offset.length()<distance and offset.normalized().dot(forward)>.35 and host.sandbox._visible(origin,at):target=other;distance=offset.length()
			if armed:
				if target>=0:host.sandbox._attack(id,target,true)
			else:host.sandbox.brain.attack(id,target,"Punch","",.7)
		"pickup":
			var origin:Vector3=host.runtime.center(id);var best:RigidBody3D;var distance:=2.2
			for body in host.props:
				if not is_instance_valid(body) or not body.has_meta("weapon_index") or body.freeze:continue
				var d:float=origin.distance_to(body.global_position)
				if d>=distance:continue
				var query:=PhysicsRayQueryParameters3D.create(origin,body.global_position,1,[body.get_rid()])
				if host.get_world_3d().direct_space_state.intersect_ray(query).is_empty():best=body;distance=d
			if is_instance_valid(best):host.sandbox.equip_pickup(id,best)
		"drop":host.sandbox.drop_held_weapons(id)
		"jump":
			if host.recovery.feet_supported(id):host.runtime.task(id,"jump")
		"active", "limp", "dive":
			if not host._gta_prepare(id):return
			host.runtime.animated(id,0);host.runtime.task(id,"stop");host.runtime.message(id,"stayUpright start=false")
			if kind=="limp":
				host.runtime.message(id,"stopAllBehaviours");host.runtime.message(id,"bodyBalance start=false");host.runtime.task(id,"relax")
			elif kind=="active":
				var heading:float=row["yaw"];host._active_ragdoll(id,Vector3(-sin(heading),0,-cos(heading)))
			else:
				var h:float=row["yaw"];host.runtime.gta_context(id,"dive",host.runtime.center(id),Vector3(-sin(h),0,-cos(h)),0,0.0)
			host.gta_task_holds[id]={"kind":"task","remaining":0.85,"prop":null,"update":0.0}
		"push":
			var p:Vector3=host.runtime.center(id);var h:float=row["yaw"];var direction:=Vector3(-sin(h),0,-cos(h));var best:RigidBody3D;var distance:float=1.8
			for body in host.props:
				if not is_instance_valid(body) or body.freeze:continue
				var offset:Vector3=body.global_position-p
				if offset.length()<distance and offset.normalized().dot(direction)>0.3:best=body;distance=offset.length()
			if is_instance_valid(best):best.apply_central_impulse(direction*minf(best.mass*1.4,90.0))
@rpc("authority","call_remote","reliable")
func _set_own_actor(id:int)->void:
	if is_client():own_remote_id=id
func ask_respawn()->void:
	if is_client() and world_ready:_action.rpc_id(1,"respawn")
func request_action(kind:String)->void:
	if is_client() and world_ready:_action.rpc_id(1,kind)
func drive_guests()->void:
	if not is_host() or not ready_for_clients or skate_room or room_mode==6:return
	var now:=Time.get_ticks_msec()
	for sender in guests.keys():
		var id:int=guests[sender]
		if not host.agents.has(id) or not host.sandbox._alive(id):continue
		var row:Dictionary=remote_inputs.get(sender,{})
		if row.is_empty():continue
		var move:Vector2=row["move"] if guest_modes.get(sender)=="Character" and now-int(row["at"])<500 else Vector2.ZERO
		if host.sandbox.brain.actions.has(id) or host.gta_task_holds.has(id) or host.recovery.rising(id) or host.recovery.shot_locked(id) or host.runtime.is_fallen(id):continue
		if not host.runtime.is_balancing(id) or not host.recovery.feet_supported(id):continue
		host._walk_actor(id,move,float(row["yaw"]),1.0/float(Engine.physics_ticks_per_second),false,bool(row.get("run",false)))
func _make_snapshot()->Dictionary:
	var actors:Array=[];var objects:Array=[]
	for id in host.agents:
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		if f.size()!=147:continue
		var actor:Dictionary=host.agents[id]
		var weapon:int=int(actor.get("held_weapon_index",-1))
		var visual:Variant=actor.get("held_weapon_visual")
		var weapon_pose:Variant=visual.global_transform if is_instance_valid(visual) else null
		actors.append([id,f,float(actor["health"]),str(actor.get("body","Average")),str(actor.get("character_model","Homer")),int(actor.get("team",0)),weapon,weapon_pose])
	for body in host.props:
		if not is_instance_valid(body):continue
		var row:Dictionary=host.map_maker.describe(body)
		# No client-supplied map edits, script strings or physics parameters.
		objects.append(row)
	return {"actors":actors,"objects":objects,"paused":not host.running or host.frontend_active,"views":player_views,"held":held_props,"direct":direct_room.states() if room_mode==6 else {}}
func _send_snapshot(to:int=0)->void:
	if not ready_for_clients:return
	serial+=1;var raw:=var_to_bytes(_make_snapshot())
	var packed:=raw.compress(FileAccess.COMPRESSION_ZSTD)
	if to>0:_snapshot.rpc_id(to,serial,packed,raw.size())
	else:
		for receiver in guests:_snapshot.rpc_id(receiver,serial,packed,raw.size())
@rpc("authority","call_remote","unreliable_ordered",1)
func _snapshot(sequence:int,packed:PackedByteArray,raw_size:int)->void:
	if not is_client() or not world_ready or sequence<=last_snapshot or raw_size<1 or raw_size>1048576 or packed.size()>1048576:return
	var raw:=packed.decompress(raw_size,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=raw_size:return
	var decoded:Variant=bytes_to_var(raw)
	if not decoded is Dictionary:return
	var packet:Dictionary=decoded
	last_snapshot=sequence;join_clock=0.0
	player_views=packet.get("views",{});held_props=packet.get("held",{})
	var actors:Variant=packet.get("actors",[]);var objects:Variant=packet.get("objects",[])
	if not actors is Array or actors.size()>host.MAX_AGENTS or not objects is Array or objects.size()>host.MAX_PROPS:return
	var present:Dictionary={};var new_poses:Dictionary={}
	for row in actors:
		if not row is Array or row.size()!=8 or not row[1] is PackedFloat32Array or row[1].size()!=147:continue
		var remote:int=int(row[0]);var f:PackedFloat32Array=row[1];var finite:=true
		for v in f:
			if not is_finite(v) or absf(v)>10000:finite=false;break
		if not finite:continue
		present[remote]=true
		if not remote_actors.has(remote) or not host.agents.has(remote_actors[remote]):
			var old_model:String=host.selected_model
			var model:String=str(row[4])
			if model in MODELS or model.begins_with("Pauly/"):host.select_character_model(model)
			var body:String=str(row[3]) if str(row[3]) in preload("res://scripts/spawn_catalog.gd").BODIES else "Average"
			var id:int=host.sandbox.spawn("Homer",Vector3(f[0],f[2],-f[1]),body,clampi(int(row[5]),0,8))
			host.select_character_model(old_model)
			if id<0:continue
			remote_actors[remote]=id;host.runtime.animated(id,1)
		var local:int=remote_actors[remote];host.agents[local]["health"]=clampf(float(row[2]),0,200)
		if remote==own_remote_id:host.sandbox.hero=local;host.selected=local
		var weapon:int=int(row[6])
		if weapon>=host.runtime.weapon_count():weapon=-1
		host.agents[local]["lan_weapon"]=weapon
		host.agents[local]["lan_weapon_pose"]=row[7]
		pose_from[local]=host.runtime.part_frames(local);new_poses[local]=f
	for remote in remote_actors.keys():
		if not present.has(remote):
			var local:int=remote_actors[remote]
			if host.agents.has(local):host.selected=local;host._remove_homer()
			remote_actors.erase(remote);pose_from.erase(local)
	if remote_actors.has(own_remote_id):host.selected=remote_actors[own_remote_id]
	latest_pose=new_poses;interpolation=0.0
	var prop_present:Dictionary={}
	for row in objects:
		if not row is Dictionary or not host.map_maker._valid_row(row):continue
		var key:String=str(row.get("id",""))
		if key.is_empty():continue
		prop_present[key]=true
		if not remote_props.has(key) or not is_instance_valid(remote_props[key]):
			var b:RigidBody3D=host.map_maker.restore(row)
			if b==null:continue
			b.freeze=true;remote_props[key]=b
		var body:RigidBody3D=remote_props[key];body.freeze=true
		body.global_transform=host.map_maker._decode(row)
		var dims:Vector3=host.map_maker._vec(row.get("size",[]),Vector3.ONE)
		if body.get_meta("half",Vector3.ZERO)*2.0!=dims and not body is VehicleBody3D and str(row.get("kind")) not in ["Gun","Melee weapon","Banana peel","Traffic cone"]:host.map_maker._resize(body,dims)
	for key in remote_props.keys():
		if not prop_present.has(key):
			var body:RigidBody3D=remote_props[key]
			if is_instance_valid(body):host.props.erase(body);body.queue_free()
			remote_props.erase(key)
	if room_mode==6 and packet.get("direct") is Dictionary:direct_room.accept(packet.direct)
func client_tick(dt:float)->void:
	if not is_client() or not world_ready:return
	input_clock+=dt
	if input_clock>=0.05:
		input_clock=0.0
		var move:Vector2=Vector2(float(PCBindings.down("right"))-float(PCBindings.down("left")),float(PCBindings.down("forward"))-float(PCBindings.down("back")))+host.touch_stick+host.stick
		if local_mode!="Character" or host.frontend_active or host._expanded_spawn_active() or host.drawer.visible or (is_instance_valid(host.player_vitals) and host.player_vitals.death_active):move=Vector2.ZERO
		if room_mode==6:
			var g=host.direct_sandbox
			move=g.network_move()
			_direct_input.rpc_id(1,move,g.yaw,g.pitch,g.touch_run or PCBindings.down("sprint"),g.jump_held or PCBindings.down("jump"),g.touch_crouch or PCBindings.down("crouch"),g.equipped,g.gun_index)
		else:_input_packet.rpc_id(1,move.limit_length(1.0),host.yaw,PCBindings.down("sprint"))
		if not skate_room and is_instance_valid(host.cam):
			var vp:Vector2=Vector2(host.render_view.size)*.5 if room_mode==6 else host._view_point(held_point)
			var goal:Vector3=host.cam.project_ray_origin(vp)+host.cam.project_ray_normal(vp)*held_depth
			_view_packet.rpc_id(1,host.cam.global_transform,"" if host._expanded_spawn_active() or host.drawer.visible else local_held,goal)
	if room_mode==6:direct_room.client_tick(dt)
	interpolation=minf(1.0,interpolation+dt/SNAPSHOT_INTERVAL)
	for local in latest_pose:
		if not host.agents.has(local):continue
		var f:PackedFloat32Array=latest_pose[local];var old:PackedFloat32Array=pose_from.get(local,f)
		if old.size()!=147:old=f
		var state:=PackedFloat32Array()
		for part in range(21):
			var j:int=part*7
			var a:=Vector3(old[j],old[j+1],old[j+2]);var b:=Vector3(f[j],f[j+1],f[j+2]);var p:Vector3=a.lerp(b,interpolation)
			var q0:=Quaternion(old[j+3],old[j+4],old[j+5],old[j+6]).normalized();var q1:=Quaternion(f[j+3],f[j+4],f[j+5],f[j+6]).normalized();var q:Quaternion=q0.slerp(q1,interpolation)
			state.append_array(PackedFloat32Array([p.x,p.y,p.z,q.x,q.y,q.z,q.w,0,0,0,0,0,0]))
		host.runtime.animation_pose(local,state);host._update_homer(local);_update_replica_weapon(local)
func _process(dt:float)->void:
	if host==null:return
	if is_instance_valid(mode_layer):
		var strip:Control=mode_layer.get_child(0)
		strip.reset_size()
		strip.position=Vector2(maxf(8.0,host.ui_root.size.x-strip.size.x-12.0),overlay_top()+44.0)
		mode_layer.visible=overlay_available(strip.get_global_rect()) and (social==null or not is_instance_valid(social.panel) or not social.panel.visible)
	var now:=Time.get_ticks_msec()
	if listener!=null:
		var packets:int=mini(listener.get_available_packet_count(),16)
		for i in range(packets):
			var bytes:PackedByteArray=listener.get_packet();var address:String=listener.get_packet_ip()
			if bytes.size()>512 or not address.is_valid_ip_address():continue
			var data:Variant=JSON.parse_string(bytes.get_string_from_utf8())
			if not data is Dictionary or data.get("magic","")!="DELIRIUM_LAN" or int(data.get("version",0))!=PROTOCOL:continue
			var p:int=int(data.get("port",0))
			if p<1024 or p>65535:continue
			discovered[address+":"+str(p)]={"address":address,"port":p,"name":str(data.get("name","Delirium")).left(40),"players":clampi(int(data.get("players",1)),0,4),"mode":int(data.get("mode",5)),"at":now}
		for key in discovered.keys():
			if now-int(discovered[key]["at"])>5000:discovered.erase(key)
	if is_host() and ready_for_clients:
		broadcast_clock+=dt;clock+=dt
		if room_mode in [0,6] and is_instance_valid(host.cam):player_views[1]=host.cam.global_transform
		if not skate_room:
			if is_instance_valid(host.drag_prop):held_props[1]=str(host.map_maker.describe(host.drag_prop).id)
			else:held_props.erase(1)
			pass # Hold forces run in the physics tick.
		if broadcast_clock>=1.5 and announcer!=null:
			broadcast_clock=0.0;announcer.put_packet(JSON.stringify({"magic":"DELIRIUM_LAN","version":PROTOCOL,"name":room_name,"port":port,"players":guests.size()+1,"mode":room_mode}).to_utf8_buffer())
		if clock>=SNAPSHOT_INTERVAL and (skate_room or not guests.is_empty()):
			clock=0.0
			if skate_room:_skate_host_snapshot()
			else:_send_snapshot()
	elif is_client():
		if skate_room and world_ready:
			input_clock+=dt
			if input_clock>=SNAPSHOT_INTERVAL:
				input_clock=0.0
				var frame:Dictionary=_local_skate_frame()
				if not frame.is_empty():_skate_submit.rpc_id(1,frame)
		join_clock+=dt
		if join_clock>18.0:stop(true);status="Connection timed out"
	if skate_room:
		_render_skate_visuals(dt)
		if pending_contact:
			pending_contact=false
			if Time.get_ticks_msec()-pending_contact_at<1000 and host.skate.active and not host.skate.loading and not host.skate.bailing and not host.skate.engine_wiping:
				host.skate.bail("LAN skater contact")
		_update_skate_stats_label()

var camera_fingers:Dictionary={}
var movement_finger:=-1
var right_drag:=false
func client_event(event:InputEvent)->bool:
	if not is_client() or not world_ready:return false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_Q and can_edit_world():
		open_catalog();return true
	if room_mode==0 or local_mode=="Sandbox":return _playroom_event(event)
	if is_instance_valid(host.player_vitals) and host.player_vitals.death_active:return false
	if event is InputEventKey:
		if event.pressed and not event.echo:
			match PCBindings.resolve("Player Sandbox",event):
				"ragdoll":request_action("limp")
				"active":request_action("active")
				"dive":request_action("dive")
				"jump":request_action("jump")
				"getup":request_action("getup")
				"attack","aim_fire":request_action("attack")
				"ride":request_action("pickup")
				"release":request_action("drop")
				"undo":request_undo()
		return true
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:right_drag=event.pressed
		elif event.pressed and event.button_index==MOUSE_BUTTON_LEFT and host._inside_view(event.position):request_action("attack")
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:host.distance=maxf(1.2,host.distance*0.9)
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:host.distance=minf(25.0,host.distance*1.1)
		return true
	if event is InputEventMouseMotion:
		if right_drag:host._orbit_touch(event.relative)
		return true
	if event is InputEventScreenTouch:
		var i:int=event.index
		if event.pressed:
			if not host.touch_seen:host.touch_seen=true;host._update_layout()
			var action:String=host.mobile_hud.hit(event.position) if is_instance_valid(host.mobile_hud) and host.mobile_hud.visible else ""
			if action=="Move" and movement_finger<0:
				movement_finger=i;host.touch_stick=host.mobile_hud.movement(event.position)
			elif action=="Spawn" and can_edit_world():open_catalog()
			elif action in ["Ragdoll","ActiveRagdoll","Dive","Jump","Attack","PhysFire","Push","Ride","GetUp","Release"]:
				request_action({"Ragdoll":"limp","ActiveRagdoll":"active","Dive":"dive","Jump":"jump","Attack":"attack","PhysFire":"attack","Ride":"pickup","GetUp":"getup","Release":"drop"}.get(action,"push"))
			elif action.is_empty():camera_fingers[i]=event.position
		else:
			if i==movement_finger:
				movement_finger=-1;host.touch_stick=Vector2.ZERO;host.mobile_hud.release_move()
			camera_fingers.erase(i)
		return true
	if event is InputEventScreenDrag:
		if event.index==movement_finger:host.touch_stick=host.mobile_hud.movement(event.position)
		elif camera_fingers.has(event.index):
			var previous:Vector2=camera_fingers[event.index];camera_fingers[event.index]=event.position;host._orbit_touch(event.position-previous)
		return true
	return false

# Skate LAN: each peer runs its own native Session (one worker per device).
# Server relays validated poses and adjudicates swept contacts; native clients
# perform the existing Euphoria bail. There is no shared native physics solver.
@rpc("authority","call_remote","reliable")
func _send_skate_map(stage:String,title:String,slot:int)->void:
	if not is_client() or world_ready:return
	if stage not in host.frontend.MAPS or slot<0 or slot>MAX_CLIENTS:
		stop(false);status="Unsupported Skate LAN map or slot";return
	if not host.skate.can_enter():
		stop(false);status="Native Skate unavailable on this device";return
	host._set_session(0);host._set_stage(stage)
	room_mode=4;skate_room=true;skate_spawn_offset=float(slot)*2.5
	host._set_session(4)
	if not host.skate.active or host.session_mode!=4:
		stop(false);status="Native Skate failed to start";return
	room_name=title.left(40);world_ready=true;join_clock=0.0
	host.frontend.launched=true;host.frontend.previous_running=true
	host.frontend._enter_game();host.frontend.root.hide()
	host.running=true;status="Joined Skate LAN: "+room_name

func _local_skate_frame()->Dictionary:
	if host.frontend_active or host.skate==null or not host.skate.active or host.skate.loading:return {}
	var sk=host.skate
	if not host.agents.has(sk.actor):return {}
	var body:PackedFloat32Array=host.runtime.part_frames(sk.actor)
	if body.size()!=147:return {}
	var board:=PackedFloat32Array()
	if sk.board_nodes.size()==7:
		for mesh in sk.board_nodes:
			if not is_instance_valid(mesh) or not mesh.is_visible_in_tree():board.clear();break
			var t:Transform3D=mesh.global_transform
			var q:Quaternion=t.basis.get_rotation_quaternion()
			board.append_array(PackedFloat32Array([t.origin.x,t.origin.y,t.origin.z,q.x,q.y,q.z,q.w]))
	skate_sequence+=1
	var tick:int=-1
	if host.runtime.has_method("skate_net_tick"):tick=int(host.runtime.skate_net_tick())
	var levels:=PackedInt32Array()
	if sk.meat.actor==sk.actor:
		for i in range(21):levels.append(clampi(sk.meat.visual_level(sk.actor,i),-1,5))
	var report:Dictionary={"total":clampi(sk.combo.total,0,100000000),"best":clampi(sk.combo.best,0,100000000),"hom":clampi(sk.meat.score(),0,10000000) if sk.meat.actor==sk.actor else 0,"injury":levels}
	return {"sequence":skate_sequence,"tick":tick,"body":body,"board":board,"state":str(sk.last_state).left(80),"trick":str(sk.last_trick).left(80),"bail":bool(sk.bailing or sk.engine_wiping),"report":report}

func _valid_skate_transforms(value:Variant,count:int)->bool:
	if not value is PackedFloat32Array or value.size()!=count*7:return false
	for i in range(count):
		var j:int=i*7
		for k in range(7):
			if not is_finite(value[j+k]) or absf(value[j+k])>10000.0:return false
		var q:=Quaternion(value[j+3],value[j+4],value[j+5],value[j+6])
		if q.length_squared()<0.5 or q.length_squared()>1.5:return false
	return true

func _valid_skate_frame(frame:Dictionary)->bool:
	if frame.size()>8 or not frame.get("sequence") is int or not frame.get("tick") is int:return false
	if int(frame["sequence"])<1 or int(frame["tick"])< -1:return false
	if not _valid_skate_transforms(frame.get("body"),21):return false
	var board:Variant=frame.get("board")
	if not board is PackedFloat32Array:return false
	if not board.is_empty() and not _valid_skate_transforms(board,7):return false
	if not frame.get("state") is String or not frame.get("trick") is String or not frame.get("bail") is bool:return false
	if str(frame["state"]).length()>80 or str(frame["trick"]).length()>80:return false
	if frame.has("report"):
		var report:Variant=frame["report"]
		if not report is Dictionary or report.size()!=4:return false
		for key in ["total","best","hom"]:
			if not report.get(key) is int or report[key]<0 or report[key]>(10000000 if key=="hom" else 100000000):return false
		if report["best"]>report["total"]:return false
		var levels:Variant=report.get("injury")
		if not levels is PackedInt32Array or levels.size() not in [0,21]:return false
		for level in levels:
			if level< -1 or level>5:return false
	return true

@rpc("any_peer","call_remote","unreliable_ordered",2)
func _skate_submit(frame:Dictionary)->void:
	if not is_host() or not skate_room or not ready_for_clients:return
	var sender:int=multiplayer.get_remote_sender_id()
	if not guests.has(sender) or not _valid_skate_frame(frame):return
	var now:int=Time.get_ticks_msec()
	if now-int(skate_seen.get(sender,0))<35:return
	if int(frame["sequence"])<=int(skate_last_sequence.get(sender,0)):return
	skate_last_sequence[sender]=frame["sequence"];skate_seen[sender]=now;skate_frames[sender]=frame
	skate_rules.submit(sender,frame,now)
	_accept_skate_pose(sender,frame)

func _skate_host_snapshot()->void:
	var now:int=Time.get_ticks_msec()
	var local:Dictionary=_local_skate_frame()
	if not local.is_empty() and _valid_skate_frame(local):
		skate_frames[1]=local;skate_rules.submit(1,local,now)
	else:skate_frames.erase(1)
	for event in skate_rules.contacts(now):
		for target in [event["a"],event["b"]]:
			if target==1:_apply_contact(event["id"])
			elif guests.has(target):_skate_contact.rpc_id(target,event["id"])
	skate_stats=skate_rules.snapshot(now)
	for sender in guests:
		if now-int(skate_seen.get(sender,now))>2500:
			skate_frames.erase(sender)
			_remove_skate_visual(sender)
	var send_stats:bool=now-last_stats_at>=1000
	if send_stats:last_stats_at=now
	for sender in guests:
		# Snapshot is also a heartbeat while the native assets are loading.
		var rows:Dictionary=skate_frames.duplicate();rows.erase(sender)
		_skate_snapshot.rpc_id(sender,rows)
		if send_stats:_skate_stats_snapshot.rpc_id(sender,skate_stats)

@rpc("authority","call_remote","reliable")
func _skate_contact(event_id:int)->void:
	if is_client() and skate_room and world_ready:_apply_contact(event_id)
func _apply_contact(event_id:int)->void:
	if event_id<=skate_event_seen:return
	skate_event_seen=event_id;contact_count+=1;pending_contact=true;pending_contact_at=Time.get_ticks_msec()

@rpc("authority","call_remote","reliable")
func _skate_stats_snapshot(rows:Dictionary)->void:
	if not is_client() or not skate_room or not world_ready or rows.size()>4:return
	skate_stats=rows

func _update_skate_stats_label()->void:
	if host==null:return
	if not is_instance_valid(stats_label):
		stats_label=Label.new();stats_label.name="SkateRoomScores";stats_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var layer:=CanvasLayer.new();layer.name="SkateServerHUD";layer.layer=8;add_child(layer);layer.add_child(stats_label)
		stats_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT);stats_label.offset_left=-260;stats_label.offset_right=-14;stats_label.offset_top=80;stats_label.add_theme_font_size_override("font_size",15)
		stats_label.add_theme_color_override("font_outline_color",Color.BLACK);stats_label.add_theme_constant_override("outline_size",6)
	stats_label.visible=not host.frontend_active and not skate_stats.is_empty()
	var ids:Array=skate_stats.keys();ids.sort_custom(func(a,b):return int(skate_stats[a]["total"])>int(skate_stats[b]["total"]))
	var lines:=PackedStringArray(["SKATE ROOM"])
	for id in ids:
		var row:Dictionary=skate_stats[id]
		var me:bool=id==multiplayer.get_unique_id()
		var label:String="You" if me else "Skater %d"%id
		lines.append("%s  %d · bails %d"%[label,row["total"],row["bails"]])
		if int(row["hom"])>0:lines.append("  Best Hall of Meat: %d"%row["hom"])
	stats_label.text="\n".join(lines)

@rpc("authority","call_remote","unreliable_ordered",1)
func _skate_snapshot(rows:Dictionary)->void:
	if not is_client() or not skate_room or not world_ready or rows.size()>MAX_CLIENTS:return
	join_clock=0.0
	for peer_id in rows:
		if not peer_id is int or peer_id<=0 or peer_id==multiplayer.get_unique_id():continue
		var frame:Variant=rows[peer_id]
		if not frame is Dictionary or not _valid_skate_frame(frame):continue
		if int(frame["sequence"])<=int(skate_last_sequence.get(peer_id,0)):continue
		skate_last_sequence[peer_id]=frame["sequence"];_accept_skate_pose(peer_id,frame)
	for peer_id in skate_visuals.keys():
		if not rows.has(peer_id):_remove_skate_visual(peer_id)

func _remove_skate_visual(peer_id:int)->void:
	if not skate_visuals.has(peer_id):return
	var node:Node3D=skate_visuals[peer_id]["root"]
	if is_instance_valid(node):node.queue_free()
	skate_visuals.erase(peer_id)

func _clear_skate_visuals()->void:
	for peer_id in skate_visuals.keys():_remove_skate_visual(peer_id)

func _new_skate_visual(peer_id:int)->Dictionary:
	if host.skate==null or not host.agents.has(host.skate.actor):return {}
	var root:=Node3D.new();root.name="LANSkater_%d"%peer_id;host.add_child(root)
	var body:Array[MeshInstance3D]=[];var board:Array[MeshInstance3D]=[]
	for source in host.agents[host.skate.actor]["nodes"]:
		var part:=MeshInstance3D.new();part.mesh=source.mesh
		part.material_override=source.material_override.duplicate() if source.material_override!=null else null
		root.add_child(part);body.append(part)
	for source in host.skate.board_nodes:
		var part:=MeshInstance3D.new();part.mesh=source.mesh;part.material_override=source.material_override
		root.add_child(part);board.append(part)
		part.hide()
	var label:=Label3D.new();label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.font_size=32;label.outline_size=8;label.pixel_size=0.004
	root.add_child(label)
	var colors:Array[Color]=[]
	for part in body:
		colors.append(part.material_override.albedo_color if part.material_override is StandardMaterial3D else Color.WHITE)
	return {"root":root,"body":body,"board":board,"label":label,"target":{},"fresh":true,"colors":colors}

func _accept_skate_pose(peer_id:int,frame:Dictionary)->void:
	if not skate_visuals.has(peer_id):
		var visual:Dictionary=_new_skate_visual(peer_id)
		if visual.is_empty():return
		skate_visuals[peer_id]=visual
	skate_visuals[peer_id]["target"]=frame

func _skate_transform(values:PackedFloat32Array,i:int,z_up:bool)->Transform3D:
	var j:int=i*7
	var p:=Vector3(values[j],values[j+1],values[j+2])
	var q:=Quaternion(values[j+3],values[j+4],values[j+5],values[j+6]).normalized()
	if z_up:
		p=Vector3(p.x,p.z,-p.y);q=Quaternion(Vector3.RIGHT,-PI/2.0)*q
	return Transform3D(Basis(q),p)

func _render_skate_visuals(dt:float)->void:
	if host.frontend_active:return
	for peer_id in skate_visuals:
		var visual:Dictionary=skate_visuals[peer_id];var frame:Dictionary=visual["target"]
		if frame.is_empty():continue
		var alpha:float=1.0 if visual["fresh"] else 1.0-exp(-dt*20.0)
		var body:PackedFloat32Array=frame["body"];var board:PackedFloat32Array=frame["board"]
		var nodes:Array=visual["body"]
		for i in range(mini(nodes.size(),21)):
			var part:MeshInstance3D=nodes[i];var goal:Transform3D=_skate_transform(body,i,true)
			part.global_transform=part.global_transform.interpolate_with(goal,alpha)
			if part.material_override is StandardMaterial3D:
				var levels:PackedInt32Array=skate_stats.get(peer_id,{}).get("injury",PackedInt32Array())
				var level:int=levels[i] if frame["bail"] and levels.size()==21 else -1
				var base:Color=visual["colors"][i]
				part.material_override.albedo_color=base if level<1 else base.lerp(Color(1.0,0.14,0.10) if level>=4 else Color(1.0,0.6,0.5),0.85 if level>=4 else 0.55)
		var boards:Array=visual["board"]
		for i in range(boards.size()):
			var part:MeshInstance3D=boards[i];part.visible=board.size()==49
			if part.visible:part.global_transform=part.global_transform.interpolate_with(_skate_transform(board,i,false),alpha)
		var tag:Label3D=visual["label"]
		if nodes.size()>12:tag.global_position=nodes[12].global_position+Vector3.UP*0.45
		tag.text=social.display_name(peer_id)+(" · Bail" if frame["bail"] else " · "+str(frame["trick"]) if not str(frame["trick"]).is_empty() else "")
		tag.modulate=Color.BLACK if social.is_creator(peer_id) else Color.WHITE
		tag.outline_modulate=Color.WHITE if social.is_creator(peer_id) else Color.BLACK
		visual["fresh"]=false

func set_allowed_modes(rules:Array)->void:
	allowed_modes=[]
	for mode in MODES:
		if mode in rules:allowed_modes.append(mode)
	if allowed_modes.is_empty():allowed_modes=["Character"]
	if room_mode==6 and "Character" not in allowed_modes:allowed_modes.push_front("Character")
@rpc("any_peer","call_remote","reliable")
func _choose_guest_mode(mode:String)->void:
	var sender:=multiplayer.get_remote_sender_id()
	if not is_host() or skate_room or room_mode==6 or not guests.has(sender) or not mode in allowed_modes:return
	guest_modes[sender]=mode
	held_props.erase(sender);remote_goals.erase(sender)
	remote_inputs[sender]["move"]=Vector2.ZERO
	_confirm_guest_mode.rpc_id(sender,mode)
@rpc("authority","call_remote","reliable")
func _confirm_guest_mode(mode:String)->void:
	if not is_client() or not mode in allowed_modes:return
	local_mode=mode;local_held=""
	if mode=="Sandbox" or room_mode==0:
		if host.tool not in ["Grab","Push","Freeze","Unfreeze","Rotate","Remove"]:host._set_tool("Grab")
	else:host._set_tool("Camera")
	_update_mode_panel()
func mode_panel_contains(event:InputEvent)->bool:
	if social!=null and social.contains(event):return true
	if not is_instance_valid(mode_layer) or not mode_layer.visible or mode_layer.get_child_count()==0:return false
	if event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventScreenTouch or event is InputEventScreenDrag:
		return mode_layer.get_child(0).get_global_rect().has_point(event.position)
	return false
func _clear_mode_panel()->void:
	if is_instance_valid(mode_layer):mode_layer.queue_free()
	mode_layer=null
func _build_mode_panel()->void:
	_clear_mode_panel()
	mode_layer=CanvasLayer.new();mode_layer.layer=90;add_child(mode_layer)
	var panel:=VBoxContainer.new();mode_layer.add_child(panel);panel.position=Vector2(12,105)
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	mode_select=OptionButton.new();panel.add_child(mode_select)
	for mode in allowed_modes:mode_select.add_item(mode)
	mode_select.item_selected.connect(func(i):_choose_guest_mode.rpc_id(1,mode_select.get_item_text(i)))
	mode_status=Label.new();panel.add_child(mode_status);mode_status.hide()
	mode_tools=HBoxContainer.new();panel.add_child(mode_tools)
	var button:=Button.new();button.text="Spawn";mode_tools.add_child(button);button.pressed.connect(func():open_catalog())
	var tool_picker:=OptionButton.new();mode_tools.add_child(tool_picker)
	for name in ["Grab","Push","Freeze","Unfreeze","Rotate","Remove"]:tool_picker.add_item(name)
	tool_picker.item_selected.connect(func(i):
		if room_mode!=0 and local_mode!="Sandbox":_choose_guest_mode.rpc_id(1,"Sandbox")
		host._set_tool(tool_picker.get_item_text(i)))
	var undo_button:=Button.new();undo_button.text="Undo";mode_tools.add_child(undo_button);undo_button.pressed.connect(request_undo)
	_update_mode_panel()
func _update_mode_panel()->void:
	if not is_instance_valid(mode_select):return
	mode_select.select(allowed_modes.find(local_mode))
	mode_tools.visible=can_edit_world();mode_status.hide()

func if_not_playroom_panel()->void:
	_build_mode_panel()
	if room_mode==0:
		mode_select.visible=allowed_modes.size()>1;mode_status.hide();mode_tools.visible=can_edit_world()

@rpc("any_peer","call_remote","unreliable_ordered",2)
func _view_packet(view:Transform3D,held:String,goal:Vector3)->void:
	var sender:=multiplayer.get_remote_sender_id()
	if not is_host() or not guests.has(sender) or not _valid_view(sender,view):return
	var now:=Time.get_ticks_msec()
	if now-int(view_times.get(sender,0))<30:return
	view_times[sender]=now
	if not goal.is_finite() or goal.distance_to(view.origin)>16.0:return
	var basis:=view.basis.orthonormalized()
	if not basis.is_finite() or absf(basis.determinant()-1.0)>.01:return
	var clean:=Transform3D(basis,view.origin)
	player_views[sender]=clean
	if held.is_empty() or not _can_edit(sender):held_props.erase(sender);remote_goals.erase(sender);held_actor_positions.erase(sender);return
	if held.length()>100:return
	for other in held_props:
		if other!=sender and held_props[other]==held:return
	if held.begins_with("actor:"):
		var pair:=held.split(":")
		if pair.size()!=3 or not pair[1].is_valid_int() or not pair[2].is_valid_int():return
		var id:=int(pair[1]);var part:=int(pair[2])
		if not host.agents.has(id) or id in guests.values() or (room_mode==6 and host.agents[id].has("lan_guest")) or id==host.sandbox.hero or id==host.drag_id or part<0 or part>=21:return
		var nodes:Array=host.agents[id].nodes
		if part>=nodes.size() or nodes[part].global_position.distance_to(clean.origin)>15.0:return
		for other in held_props:
			if other!=sender and str(held_props[other]).begins_with("actor:"+str(id)+":"):return
		held_props[sender]=held;remote_goals[sender]=goal;return
	for body in host.props:
		if not is_instance_valid(body) or body.freeze or body==host.drag_prop or str(body.get_meta("map_id",""))!=held:continue
		if body.global_position.distance_to(clean.origin)>15.0:break
		if room_mode==6 and held_props.get(sender,"")!=held:
			var query:=PhysicsRayQueryParameters3D.create(clean.origin,body.global_position,1,[body.get_rid()])
			if not host.get_world_3d().direct_space_state.intersect_ray(query).is_empty():break
		held_props[sender]=held;remote_goals[sender]=goal;return
	held_props.erase(sender);remote_goals.erase(sender)

func _drive_held(now:int)->void:
	for sender in remote_goals.keys():
		if not _can_edit(sender) or now-int(view_times.get(sender,0))>500 or not held_props.has(sender):
			remote_goals.erase(sender);held_props.erase(sender);held_actor_positions.erase(sender);continue
		var key:String=held_props[sender]
		if key.begins_with("actor:"):
			var pair:=key.split(":");var id:=int(pair[1]);var part:=int(pair[2])
			if not host.agents.has(id) or host.recovery.frozen.has(id) or id==host.drag_id:continue
			var nodes:Array=host.agents[id].nodes
			if part>=nodes.size():continue
			var position:Vector3=nodes[part].global_position
			var previous:Vector3=held_actor_positions.get(sender,position)
			held_actor_positions[sender]=position
			var rate:float=float(Engine.physics_ticks_per_second)
			var force:Vector3=((Vector3(remote_goals[sender])-position)*90.0-(position-previous)*rate*12.0).limit_length(1600.0 if room_mode==6 else 220.0)
			host.runtime.impulse(id,part,position,force/rate)
			continue
		for body in host.props:
			if not is_instance_valid(body) or body.freeze or body==host.drag_prop or str(body.get_meta("map_id",""))!=held_props[sender]:continue
			var goal:Vector3=remote_goals[sender]
			body.apply_central_force((((goal-body.global_position)*30.0-body.linear_velocity*8.0)*body.mass).limit_length(1600.0 if room_mode==6 else 25.0*body.mass))
			break

func _pick_remote_prop(point:Vector2)->void:
	if not is_instance_valid(host.cam) or not host._inside_view(point):return
	var ray:Vector3=host.cam.project_ray_normal(host._view_point(point))
	var origin:Vector3=host.cam.project_ray_origin(host._view_point(point))
	held_point=point;local_held=""
	var closest:=15.0
	for key in remote_props:
		var body:RigidBody3D=remote_props[key]
		if not is_instance_valid(body):continue
		var offset:=body.global_position-origin
		var d:=offset.dot(ray)
		if d>0.0 and d<closest and (offset-ray*d).length()<maxf(.25,Vector3(body.get_meta("half",Vector3.ONE*.5)).length()):
			closest=d;held_depth=d;local_held=key
	for remote in remote_actors:
		if remote==own_remote_id:continue
		var id:int=remote_actors[remote]
		var hit:PackedFloat32Array=host._actor_ray_pick(id,origin,origin+ray*closest)
		if hit.size()!=4:continue
		var distance:float=origin.distance_to(Vector3(hit[1],hit[2],hit[3]))
		if distance<closest:
			closest=distance;held_depth=distance;local_held="actor:"+str(remote)+":"+str(int(hit[0]))

func _playroom_event(event:InputEvent)->bool:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:right_drag=event.pressed
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:held_depth=clampf(held_depth+.5,.8,15.0)
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:held_depth=clampf(held_depth-.5,.8,15.0)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:_use_world_tool(event.position)
			else:local_held=""
		return true
	if event is InputEventMouseMotion:
		if right_drag:host._orbit_touch(event.relative)
		if not local_held.is_empty():held_point=event.position
		return true
	if event is InputEventScreenTouch:
		if event.pressed:
			var action:String=host.mobile_hud.hit(event.position) if is_instance_valid(host.mobile_hud) else ""
			if action=="Move":movement_finger=event.index;host.touch_stick=host.mobile_hud.movement(event.position)
			elif action=="Spawn" and can_edit_world():open_catalog()
			elif action=="":
				camera_fingers[event.index]=event.position;_use_world_tool(event.position)
		else:
			if event.index==movement_finger:movement_finger=-1;host.touch_stick=Vector2.ZERO;host.mobile_hud.release_move()
			camera_fingers.erase(event.index);local_held=""
		return true
	if event is InputEventScreenDrag:
		if event.index==movement_finger:host.touch_stick=host.mobile_hud.movement(event.position)
		elif camera_fingers.has(event.index):
			if local_held.is_empty():host._orbit_touch(event.relative)
			else:held_point=event.position
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_Q and can_edit_world():open_catalog()
		return true
	return event is InputEventKey

# Sandbox mutations are always performed by the host, never on replica bodies.
const Catalog=preload("res://scripts/spawn_catalog.gd")
const MapMaker=preload("res://scripts/map_maker.gd")
const ConstructionCatalog=preload("res://scripts/construction_catalog.gd")
const ACTOR_ROLES=["Homer","Homer AI","Civilian","Cop","Bandit","Smart Civilian","Smart Bandit","Smart Cop","Smart SWAT","Smart Criminal","Smart Stealth Criminal","Smart Terrorist","Smart Bomber","Fighter","Lancer","Swordsman","Sheriff","Archer","Berserk","Ninja"]
const MODELS=["Homer","Fred","Modern Fred","Wilma","Modern Wilma","ALS","Endorphin"]
const MELEE_ROLES=["Fighter","Lancer","Swordsman","Sheriff","Archer","Berserk","Ninja"]
func overlay_top()->float:
	var y:=8.0
	for control in [host.top_panel,host.mobile_top]:
		if is_instance_valid(control) and control.visible:y=maxf(y,control.get_global_rect().end.y+8.0)
	if host.drawn_ui!=null and host.drawn_ui.enabled():y=maxf(y,float(host.drawn_ui.header_height)+8.0)
	return y
func overlay_available(rect:Rect2)->bool:
	if host.frontend_active or host.ui_hidden or host._expanded_spawn_active() or host.dock_visible:return false
	if host.drawer.visible and host.drawer.get_global_rect().intersects(rect):return false
	if host.drawn_ui!=null and (host.drawn_ui.menu_open or host.drawn_ui.tool_tuning_open()):return false
	return rect.end.x<=host.ui_root.size.x and rect.end.y<=host.ui_root.size.y and rect.position.x>=0
func can_edit_world()->bool:
	return world_ready and local_mode!="Spectator" and "Sandbox" in allowed_modes and not skate_room
func _can_edit(sender:int)->bool:
	return is_host() and ready_for_clients and not skate_room and not host.frontend_active and guests.has(sender) and guest_modes.get(sender)!="Spectator" and "Sandbox" in allowed_modes
func _valid_view(sender:int,view:Transform3D)->bool:
	if not view.is_finite() or view.origin.length()>1000.0:return false
	if absf(view.basis.determinant()-1.0)>0.1:return false
	if room_mode==6:return direct_room.valid_view(sender,view)
	if room_mode!=0:
		var id:int=guests.get(sender,-1)
		if not host.agents.has(id) or host.runtime.center(id).distance_to(view.origin)>26.0:return false
	return true
func _budget(sender:int,key:String,delay:int)->bool:
	if world_commands.size()>=24:return false
	var row:Dictionary=remote_inputs.get(sender,{})
	if row.is_empty():return false
	var now:=Time.get_ticks_msec()
	if now-int(row.get(key,-10000))<delay:return false
	row[key]=now;return true
func open_catalog()->void:
	if not can_edit_world():return
	host._open_named("Spawn")
	if host.catalog!=null and not host.catalog.expanded:host.catalog.set_expanded(true)
func request_spawn(item:Dictionary,at:Vector3,orientation:Basis)->void:
	if not can_edit_world():host._set_status("Sandbox permissions are disabled");return
	if item.get("kind") in ["animal","monster","fire"] or str(item.get("name","")).begins_with("mod_"):
		host._set_status("This item is not synchronized in multiplayer yet");return
	var data:=item.duplicate(true)
	if data.get("kind")=="actor":data["model"]=str(data.get("model",host.selected_model))
	_spawn_request.rpc_id(1,data,at,orientation,host.cam.global_transform)
func _clean_spawn(item:Dictionary)->Dictionary:
	var kind:String=str(item.get("kind",""));var name:String=str(item.get("name",""))
	var data:Dictionary={"kind":kind,"name":name}
	match kind:
		"actor":
			var role_name:String=str(item.get("role",""));var model:String=str(item.get("model","Fred"));var body:String=str(item.get("body","Average"))
			if not role_name in ACTOR_ROLES or (not model in MODELS and not model.begins_with("Pauly/")) or not body in Catalog.BODIES:return {}
			var team:Variant=item.get("team",0)
			if not team is int:return {}
			data.merge({"role":role_name,"model":model,"body":"Average" if body=="Custom" else body,"team":clampi(team,0,8),"custom":PackedFloat32Array()})
		"geometry":
			if not name in MapMaker.SHAPES or name=="Taxi":return {}
			var dimensions:Variant=item.get("dimensions")
			if dimensions is Vector3 and dimensions.is_finite():data["dimensions"]=dimensions.clamp(Vector3.ONE*.1,Vector3.ONE*12)
			var scale:Variant=item.get("scale_factor",1.0)
			if (scale is float or scale is int) and is_finite(float(scale)):data["scale_factor"]=clampf(float(scale),.25,3.0)
		"prop":
			if not name in Catalog.OBJECTS and not name in ConstructionCatalog.FURNITURE and not name in ["Taxi","Police cruiser","Civic sedan","Utility wagon","Road sedan","Sport coupe","Off-road SUV","Mine","Banana peel"]:return {}
		"gun":
			var weapon:Variant=item.get("weapon",-1)
			if not weapon is int or weapon<0 or weapon>=host.runtime.weapon_count():return {}
			data["weapon"]=weapon
		"melee":
			var fighter:String=str(item.get("fighter_role",""))
			if not fighter in MELEE_ROLES:return {}
			data["fighter_role"]=fighter
		_:return {}
	return data
@rpc("any_peer","call_remote","reliable")
func _spawn_request(item:Dictionary,at:Vector3,orientation:Basis,view:Transform3D)->void:
	var sender:=multiplayer.get_remote_sender_id()
	if not _can_edit(sender) or not _valid_view(sender,view) or not at.is_finite() or at.distance_to(view.origin)>100.0 or at.length()>1000.0:return
	if not orientation.is_finite() or absf(orientation.determinant()-1.0)>.1 or not _budget(sender,"last_spawn",300):return
	var clean:=_clean_spawn(item)
	if not clean.is_empty():world_commands.append({"sender":sender,"spawn":clean,"at":at,"basis":orientation.orthonormalized()})
func _use_world_tool(point:Vector2)->void:
	if not can_edit_world() or not host._inside_view(point):return
	if host.tool in ["Grab","Move"]:
		_pick_remote_prop(point);return
	if host.tool in ["Push","Freeze","Unfreeze","Remove","Rotate"]:
		_tool_request.rpc_id(1,str(host.tool),host.cam.global_transform,host.cam.project_ray_normal(host._view_point(point)))
@rpc("any_peer","call_remote","reliable")
func _tool_request(action:String,view:Transform3D,direction:Vector3)->void:
	var sender:=multiplayer.get_remote_sender_id()
	if not _can_edit(sender) or not _valid_view(sender,view) or not direction.is_finite() or direction.length()<.9 or direction.length()>1.1 or not action in ["Push","Freeze","Unfreeze","Remove","Rotate"]:return
	if not _budget(sender,"last_tool",180):return
	world_commands.append({"sender":sender,"tool":action,"view":view,"direction":direction.normalized()})
func request_undo()->void:
	if can_edit_world():_undo_request.rpc_id(1)
@rpc("any_peer","call_remote","reliable")
func _undo_request()->void:
	var sender:=multiplayer.get_remote_sender_id()
	if _can_edit(sender) and _budget(sender,"last_tool",180):world_commands.append({"sender":sender,"undo":true})
func process_world_commands()->void:
	if not is_host() or skate_room:return
	if room_mode==6:direct_room.server_tick(1.0/float(Engine.physics_ticks_per_second))
	_drive_held(Time.get_ticks_msec())
	for i in range(mini(world_commands.size(),4)):
		var command:Dictionary=world_commands.pop_front()
		var sender:int=command.sender
		if command.has("direct_action"):
			if room_mode==6 and guests.has(sender):direct_room.action(sender,command.direct_action)
			continue
		if not _can_edit(sender):continue
		if command.has("undo"):
			var stack:Array=guest_undo.get(sender,[])
			while not stack.is_empty():
				var entry:Array=stack.pop_back()
				if entry[0]=="actor" and host.agents.has(entry[1]) and entry[1] not in guests.values() and entry[1]!=host.sandbox.hero:
					var old:int=host.selected;host.selected=entry[1];host._remove_homer();host.selected=old if host.agents.has(old) else -1;break
				if entry[0]=="prop" and is_instance_valid(entry[1]) and entry[1] in host.props:
					host.props.erase(entry[1]);entry[1].queue_free();host.box_cache_count=-1;break
			continue
		if command.has("spawn"):
			var item:Dictionary=command.spawn
			if item.kind=="actor" and host.agents.size()>=host.MAX_AGENTS:continue
			if item.kind!="actor" and host.props.size()>=host.MAX_PROPS:continue
			var old:int=host.selected
			var before:Array=host.agents.keys();var props_before:int=host.props.size()
			host.catalog._spawn_item(item,command.at,command.basis)
			if not guest_undo.has(sender):guest_undo[sender]=[]
			for id in host.agents:
				if not id in before:guest_undo[sender].append(["actor",id])
			if host.props.size()>props_before:guest_undo[sender].append(["prop",host.props.back()])
			if guest_undo[sender].size()>64:guest_undo[sender].pop_front()
			host.selected=old
		else:_execute_world_tool(command)
func _execute_world_tool(command:Dictionary)->void:
	var view:Transform3D=command.view;var direction:Vector3=command.direction
	var origin:Vector3=view.origin;var end:Vector3=origin+direction*24.0
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,end))
	var best:float=origin.distance_to(hit.position) if not hit.is_empty() else 24.0
	var actor:=-1;var part:=0;var point:=Vector3.ZERO
	for id in host.agents:
		if id==guests.get(command.sender):continue
		var picked:PackedFloat32Array=host._actor_ray_pick(id,origin,end)
		if picked.size()!=4:continue
		var p:=Vector3(picked[1],picked[2],picked[3]);var d:=origin.distance_to(p)
		if d<best:actor=id;part=int(picked[0]);point=p;best=d
	var action:String=command.tool
	if actor>=0:
		if action=="Push":host.runtime.impulse(actor,part,point,direction*30.0)
		elif actor not in guests.values() and actor!=host.sandbox.hero and not (room_mode==6 and host.agents[actor].has("lan_guest")):
			if action=="Freeze":host.recovery.freeze(actor,true)
			elif action=="Unfreeze":host.recovery.freeze(actor,false)
			elif action=="Remove":
				var old:int=host.selected;host.selected=actor;host._remove_homer();host.selected=old if host.agents.has(old) else -1
		return
	if hit.is_empty() or not hit.collider is RigidBody3D or not hit.collider in host.props:return
	var body:RigidBody3D=hit.collider
	if body==host.drag_prop:return
	match action:
		"Push":
			if not body.freeze:body.apply_central_impulse(direction*minf(body.mass*2.0,100.0))
		"Freeze","Unfreeze":
			if not ConstructionCatalog.anchored(body):
				body.freeze=action=="Freeze";body.set_meta("editor_frozen",body.freeze)
				if body.freeze:body.linear_velocity=Vector3.ZERO;body.angular_velocity=Vector3.ZERO
		"Rotate":
			if not ConstructionCatalog.anchored(body):body.global_basis=(Basis(Vector3.UP,PI/12.0)*body.global_basis).orthonormalized()
		"Remove":
			if not ConstructionCatalog.anchored(body):host.props.erase(body);body.queue_free();host.box_cache_count=-1

func _update_replica_weapon(id:int)->void:
	var actor:Dictionary=host.agents[id];var index:int=actor.get("lan_weapon",-1)
	if int(actor.get("lan_visual_weapon",-2))!=index:
		if is_instance_valid(actor.get("lan_gun")):actor.lan_gun.queue_free()
		actor.erase("lan_gun");actor["lan_visual_weapon"]=index
		if index>=0:
			var gun=preload("res://scripts/floating_weapon.gd").new()
			gun.set_model(str(host.runtime.weapon_name(index)));actor.root.add_child(gun);actor["lan_gun"]=gun
	if is_instance_valid(actor.get("lan_gun")):
		var pose:Variant=actor.get("lan_weapon_pose")
		actor.lan_gun.visible=pose is Transform3D and pose.is_finite()
		if actor.lan_gun.visible:actor.lan_gun.global_transform=pose


@rpc("authority","call_remote","reliable")
func _direct_map_graphics(config:Dictionary)->void:
	if is_client() and room_mode==6 and host.map_graphics.valid_config(config):
		host.map_graphics.config=config.duplicate(true);host.map_graphics.apply()
@rpc("any_peer","call_remote","unreliable_ordered",2)
func _direct_input(move:Vector2,yaw:float,pitch:float,run:bool,jump:bool,crouch:bool,item:String,gun:int=-1)->void:
	if is_host() and ready_for_clients and room_mode==6:
		var sender:=multiplayer.get_remote_sender_id()
		if guests.has(sender):direct_room.input(sender,move,yaw,pitch,run,jump,crouch,item,gun)
@rpc("any_peer","call_remote","reliable")
func _direct_action(kind:String)->void:
	if not is_host() or room_mode!=6 or not ready_for_clients or host.frontend_active:return
	var sender:=multiplayer.get_remote_sender_id()
	if guests.has(sender) and kind in ["fire_gun","fire_melee","reload","physical","use","flight"] and _budget(sender,"direct_action",65):
		world_commands.append({"sender":sender,"direct_action":kind})
func direct_action(kind:String)->void:
	if is_client() and world_ready and room_mode==6:_direct_action.rpc_id(1,kind)
func direct_tool(kind:String)->void:
	if is_client() and can_edit_world() and room_mode==6:
		_tool_request.rpc_id(1,kind,host.cam.global_transform,-host.cam.global_basis.z)
