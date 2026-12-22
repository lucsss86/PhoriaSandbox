extends Node
## LAN first release. One host owns the real physics world, guests send bounded
## movement/action requests and receive native pose + prop snapshots. No central
## services, UPnP, public relay, or client-authoritative physics.
const PROTOCOL:=8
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
	ready_for_clients=is_host() and not host.frontend_active and ((skate_room and host.session_mode==4 and host.skate.active) or (not skate_room and host.session_mode==room_mode and (room_mode==0 or host.agents.has(host.sandbox.hero))))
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
	var was_skate:bool=skate_room
	player_views.clear();held_props.clear();remote_goals.clear();view_times.clear();local_held="";room_mode=5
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
	player_views.erase(peer_id);held_props.erase(peer_id);remote_goals.erase(peer_id);view_times.erase(peer_id)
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
	if version!=PROTOCOL or not ready_for_clients or host.frontend_active or guests.size()>=MAX_CLIENTS or (not skate_room and room_mode!=0 and host.agents.size()>=host.MAX_AGENTS):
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
	var id:int=-sender if room_mode==0 else _spawn_guest(sender)
	if id<0 and room_mode!=0:_rejected.rpc_id(sender,"No free Homer slot");return
	guests[sender]=id;guest_modes[sender]=allowed_modes[0];remote_inputs[sender]={"move":Vector2.ZERO,"yaw":0.0,"run":false,"at":Time.get_ticks_msec(),"last_action":0,"respawn_at":0}
	_send_map.rpc_id(sender,str(host.stage),id,room_name,allowed_modes,guest_modes[sender],room_mode)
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
	room_mode=game_mode if game_mode in [0,2,5] else 5
	host.session_mode=room_mode;host.player_mode=room_mode!=0;host.infinite_health=room_mode==0;host.follow=room_mode!=0;host.free_move=room_mode==0;host.dock_visible=false
	host._refresh_mode_picker();host._set_tool("Grab" if room_mode==0 else "Camera");host._update_layout()
	own_remote_id=id;room_name=title.left(40);world_ready=true
	host.frontend.launched=true;host.frontend.previous_running=false;host.frontend._enter_game();host.frontend.root.hide()
	host.running=false;status="Joined "+room_name;allowed_modes=rules;local_mode=mode;if_not_playroom_panel()
@rpc("any_peer","call_remote","unreliable_ordered",2)
func _input_packet(move:Vector2,heading:float,run:bool)->void:
	if not is_host() or skate_room:return
	var sender:=multiplayer.get_remote_sender_id()
	if guest_modes.get(sender)!="Character" or not guests.has(sender) or not move.is_finite() or not is_finite(heading):return
	var row:Dictionary=remote_inputs[sender]
	var now:int=Time.get_ticks_msec()
	if now-int(row["at"])<16:return
	row["move"]=move.limit_length(1.0);row["yaw"]=wrapf(heading,-PI,PI);row["run"]=run;row["at"]=now
@rpc("any_peer","call_remote","reliable")
func _action(kind:String)->void:
	if not is_host() or skate_room or host.frontend_active:return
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
	match kind:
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
	if not is_host() or not ready_for_clients or skate_room:return
	var now:=Time.get_ticks_msec()
	for sender in guests.keys():
		var id:int=guests[sender]
		if not host.agents.has(id) or not host.sandbox._alive(id):continue
		var row:Dictionary=remote_inputs.get(sender,{})
		if row.is_empty():continue
		var move:Vector2=row["move"] if guest_modes.get(sender)=="Character" and now-int(row["at"])<500 else Vector2.ZERO
		if host.gta_task_holds.has(id) or host.recovery.rising(id) or host.recovery.shot_locked(id) or host.runtime.is_fallen(id):continue
		if not host.runtime.is_balancing(id) or not host.recovery.feet_supported(id):continue
		host.runtime.walk(id,move.x,move.y,float(row["yaw"]))
func _make_snapshot()->Dictionary:
	var actors:Array=[];var objects:Array=[]
	for id in host.agents:
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		if f.size()!=147:continue
		actors.append([id,f,float(host.agents[id]["health"]),str(host.agents[id].get("body","Average")),str(host.agents[id].get("character_model","Homer"))])
	for body in host.props:
		if not is_instance_valid(body):continue
		var row:Dictionary=host.map_maker.describe(body)
		# No client-supplied map edits, script strings or physics parameters.
		objects.append(row)
	return {"actors":actors,"objects":objects,"paused":not host.running or host.frontend_active,"views":player_views,"held":held_props}
func _send_snapshot(to:int=0)->void:
	if not ready_for_clients:return
	serial+=1;var packet:=_make_snapshot()
	if to>0:_snapshot.rpc_id(to,serial,packet)
	else:
		for receiver in guests:_snapshot.rpc_id(receiver,serial,packet)
@rpc("authority","call_remote","unreliable_ordered",1)
func _snapshot(sequence:int,packet:Dictionary)->void:
	if not is_client() or not world_ready or sequence<=last_snapshot:return
	last_snapshot=sequence;join_clock=0.0
	player_views=packet.get("views",{});held_props=packet.get("held",{})
	var actors:Variant=packet.get("actors",[]);var objects:Variant=packet.get("objects",[])
	if not actors is Array or actors.size()>host.MAX_AGENTS or not objects is Array or objects.size()>host.MAX_PROPS:return
	var present:Dictionary={};var new_poses:Dictionary={}
	for row in actors:
		if not row is Array or row.size()!=5 or not row[1] is PackedFloat32Array or row[1].size()!=147:continue
		var remote:int=int(row[0]);var f:PackedFloat32Array=row[1];var finite:=true
		for v in f:
			if not is_finite(v) or absf(v)>10000:finite=false;break
		if not finite:continue
		present[remote]=true
		if not remote_actors.has(remote) or not host.agents.has(remote_actors[remote]):
			var old_model:String=host.selected_model
			var model:String=str(row[4])
			if model in ["Homer","Fred","Modern Fred","Wilma","Modern Wilma","ALS","Endorphin"]:host.select_character_model(model)
			var body:String=str(row[3]) if str(row[3]) in preload("res://scripts/spawn_catalog.gd").BODIES else "Average"
			var id:int=host.sandbox.spawn("Homer",Vector3(f[0],f[2],-f[1]),body)
			host.select_character_model(old_model)
			if id<0:continue
			remote_actors[remote]=id;host.runtime.animated(id,1)
		var local:int=remote_actors[remote];host.agents[local]["health"]=clampf(float(row[2]),0,200)
		if remote==own_remote_id:host.sandbox.hero=local;host.selected=local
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
		if body.get_meta("half",Vector3.ZERO)*2.0!=dims and not body is VehicleBody3D and str(row.get("kind"))!="Gun":host.map_maker._resize(body,dims)
	for key in remote_props.keys():
		if not prop_present.has(key):
			var body:RigidBody3D=remote_props[key]
			if is_instance_valid(body):host.props.erase(body);body.queue_free()
			remote_props.erase(key)
func client_tick(dt:float)->void:
	if not is_client() or not world_ready:return
	input_clock+=dt
	if input_clock>=0.05:
		input_clock=0.0
		var move:Vector2=Vector2(float(PCBindings.down("right"))-float(PCBindings.down("left")),float(PCBindings.down("forward"))-float(PCBindings.down("back")))+host.touch_stick+host.stick
		if local_mode!="Character" or host.frontend_active or (is_instance_valid(host.player_vitals) and host.player_vitals.death_active):move=Vector2.ZERO
		_input_packet.rpc_id(1,move.limit_length(1.0),host.yaw,PCBindings.down("sprint"))
		if room_mode==0 and is_instance_valid(host.cam):
			var vp:Vector2=host._view_point(held_point)
			var goal:Vector3=host.cam.project_ray_origin(vp)+host.cam.project_ray_normal(vp)*held_depth
			_view_packet.rpc_id(1,host.cam.global_transform,local_held,goal)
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
		host.runtime.animation_pose(local,state);host._update_homer(local)
func _process(dt:float)->void:
	if host==null:return
	if is_instance_valid(mode_layer):
		mode_layer.visible=not host.frontend_active and not host._expanded_spawn_active() and (not host.drawer.visible or host.drawer.get_global_rect().end.x<mode_layer.get_child(0).get_global_rect().position.x)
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
		if room_mode==0 and is_instance_valid(host.cam):player_views[1]=host.cam.global_transform
		if not skate_room:
			if is_instance_valid(host.drag_prop):held_props[1]=str(host.map_maker.describe(host.drag_prop).id)
			else:held_props.erase(1)
			if room_mode==0:_drive_held(now)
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
	if room_mode==0:return _playroom_event(event)
	if is_instance_valid(host.player_vitals) and host.player_vitals.death_active:return false
	if event is InputEventKey:
		if event.pressed and not event.echo:
			match PCBindings.resolve("Player Sandbox",event):
				"ragdoll":request_action("limp")
				"active":request_action("active")
				"dive":request_action("dive")
				"jump":request_action("jump")
				"attack","aim_fire":request_action("push")
		return true
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:right_drag=event.pressed
		elif event.pressed and event.button_index==MOUSE_BUTTON_LEFT and host._inside_view(event.position):request_action("push")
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
			elif action in ["Ragdoll","ActiveRagdoll","Dive","Jump","Attack","PhysFire","Push"]:
				request_action({"Ragdoll":"limp","ActiveRagdoll":"active","Dive":"dive","Jump":"jump"}.get(action,"push"))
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
@rpc("any_peer","call_remote","reliable")
func _choose_guest_mode(mode:String)->void:
	var sender:=multiplayer.get_remote_sender_id()
	if not is_host() or skate_room or not guests.has(sender) or not mode in allowed_modes:return
	guest_modes[sender]=mode
	remote_inputs[sender]["move"]=Vector2.ZERO
	_confirm_guest_mode.rpc_id(sender,mode)
@rpc("authority","call_remote","reliable")
func _confirm_guest_mode(mode:String)->void:
	if not is_client() or not mode in allowed_modes:return
	local_mode=mode;_update_mode_panel()
@rpc("any_peer","call_remote","reliable")
func _sandbox_command(kind:String)->void:
	var sender:=multiplayer.get_remote_sender_id()
	if not is_host() or skate_room or not guests.has(sender) or (room_mode!=0 and (guest_modes.get(sender)!="Sandbox" or not "Sandbox" in allowed_modes)) or host.frontend_active:return
	var r:Dictionary=remote_inputs[sender]
	var now:=Time.get_ticks_msec()
	if now-int(r.get("last_spawn",0))<1000:return
	r["last_spawn"]=now
	var id:int=guests[sender]
	if room_mode!=0 and not host.agents.has(id):return
	var at:Vector3
	if room_mode==0:
		if not player_views.has(sender):return
		var camera:Transform3D=player_views[sender];at=camera.origin-camera.basis.z*2.0
	else:
		var center:Vector3=host.runtime.center(id);at=Vector3(center.x,center.z,-center.y)+Vector3(1.4,0.0,0.0)
	var saved:int=host.selected
	if kind=="Fred" and host.agents.size()<host.MAX_AGENTS:
		var old:String=host.selected_model;host.select_character_model("Fred");host.sandbox.spawn("Homer",at);host.select_character_model(old)
	elif kind=="Block" and host.props.size()<host.MAX_PROPS:host._spawn_prop("Block",at)
	if host.agents.has(saved):host.selected=saved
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
	var panel:=HBoxContainer.new();mode_layer.add_child(panel);panel.position=Vector2(12,105)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT);panel.grow_horizontal=Control.GROW_DIRECTION_BEGIN;panel.offset_top=102;panel.offset_right=-12
	mode_select=OptionButton.new();panel.add_child(mode_select)
	for mode in allowed_modes:mode_select.add_item(mode)
	mode_select.item_selected.connect(func(i):_choose_guest_mode.rpc_id(1,mode_select.get_item_text(i)))
	mode_status=Label.new();panel.add_child(mode_status)
	mode_tools=HBoxContainer.new();panel.add_child(mode_tools)
	for kind in ["Fred","Block"]:
		var button:=Button.new();button.text="+ "+kind;mode_tools.add_child(button);button.pressed.connect(func():_sandbox_command.rpc_id(1,kind))
	_update_mode_panel()
func _update_mode_panel()->void:
	if not is_instance_valid(mode_select):return
	mode_select.select(allowed_modes.find(local_mode))
	mode_tools.visible=room_mode==0 or local_mode=="Sandbox";mode_status.text="Mode: "+local_mode

func if_not_playroom_panel()->void:
	_build_mode_panel()
	if room_mode==0:
		mode_select.hide();mode_status.hide();mode_tools.show()

@rpc("any_peer","call_remote","unreliable_ordered",2)
func _view_packet(view:Transform3D,held:String,goal:Vector3)->void:
	var sender:=multiplayer.get_remote_sender_id()
	if not is_host() or room_mode!=0 or not guests.has(sender) or not view.is_finite() or view.origin.length()>10000.0:return
	var now:=Time.get_ticks_msec()
	if now-int(view_times.get(sender,0))<30:return
	view_times[sender]=now
	if not goal.is_finite() or goal.distance_to(view.origin)>16.0:return
	var basis:=view.basis.orthonormalized()
	if not basis.is_finite() or absf(basis.determinant()-1.0)>.01:return
	var clean:=Transform3D(basis,view.origin)
	player_views[sender]=clean
	if held.is_empty():held_props.erase(sender);remote_goals.erase(sender);return
	if held.length()>100:return
	for other in held_props:
		if other!=sender and held_props[other]==held:return
	for body in host.props:
		if not is_instance_valid(body) or body.freeze or body==host.drag_prop or str(body.get_meta("map_id",""))!=held:continue
		if body.global_position.distance_to(clean.origin)>15.0:break
		held_props[sender]=held;remote_goals[sender]=goal;return
	held_props.erase(sender);remote_goals.erase(sender)

func _drive_held(now:int)->void:
	for sender in remote_goals.keys():
		if now-int(view_times.get(sender,0))>500 or not held_props.has(sender):
			remote_goals.erase(sender);held_props.erase(sender);continue
		for body in host.props:
			if not is_instance_valid(body) or body.freeze or body==host.drag_prop or str(body.get_meta("map_id",""))!=held_props[sender]:continue
			var goal:Vector3=remote_goals[sender]
			body.apply_central_force(((goal-body.global_position)*30.0-body.linear_velocity*8.0).limit_length(25.0)*body.mass)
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

func _playroom_event(event:InputEvent)->bool:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:right_drag=event.pressed
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:_pick_remote_prop(event.position)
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
			elif action=="":
				camera_fingers[event.index]=event.position;_pick_remote_prop(event.position)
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
	return event is InputEventKey
