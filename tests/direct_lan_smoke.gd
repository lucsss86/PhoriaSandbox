extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();call_deferred("verify")
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await get_tree().process_frame
	var hosting:=OS.get_cmdline_user_args().has("host")
	lan.social.install_id=("a" if hosting else "b").repeat(32);lan.social.username="DirectHost" if hosting else "DirectGuest"
	var args:=OS.get_cmdline_user_args()
	var port:int=int(args[args.find("port")+1]) if args.has("port") else 24666
	if hosting:
		frontend.root.hide();frontend_active=false;frontend_input_blocked=false;_set_stage("Empty");_set_session(6);running=true
		if not lan.host_room("New Sandbox",port,6):push_error(lan.status);get_tree().quit(1);return
		lan.start_world()
	else:
		if not lan.join_room("127.0.0.1",port):push_error(lan.status);get_tree().quit(1);return
	var deadline:=Time.get_ticks_msec()+25000
	while not (lan.guests.size()==1 if hosting else lan.world_ready) and Time.get_ticks_msec()<deadline:await get_tree().create_timer(.1).timeout
	if hosting and not lan.guests.is_empty():
		var guest:int=lan.guests.keys()[0];var g=lan.direct_room.players[guest];var initial:Vector3=g.player.global_position
		var vehicle_seen:=false
		print("HOST spawned direct guest ",initial)
		while Time.get_ticks_msec()<deadline:
			await get_tree().create_timer(.1).timeout
			if not lan.direct_room.players.has(guest):break
			if is_instance_valid(g.vehicle):vehicle_seen=true
			if g.player.global_position.distance_to(initial)>.8 and lan.guest_undo.get(guest,[]).size()>=2 and g.mag<17 and direct_sandbox.health<200 and vehicle_seen and not is_instance_valid(g.vehicle):
				print("PASS host movement, spawn, ammo, player damage and vehicle enter/exit ",g.player.global_position," ",g.mag)
				await get_tree().create_timer(3.0).timeout;lan.stop(false);get_tree().quit();return
	elif not hosting and lan.world_ready and session_mode==6:
		var g=direct_sandbox;frontend_input_blocked=false
		await get_tree().create_timer(.7).timeout
		var initial:Vector3=g.player.global_position
		g.touch_move=Vector2(0,1)
		await get_tree().create_timer(1.0).timeout
		g.touch_move=Vector2.ZERO
		g.equip("Gun")
		await get_tree().create_timer(.2).timeout
		var target:Vector3=lan.direct_room.snapshot[1].p+Vector3.UP*1.5
		var offset:Vector3=target-(g.player.global_position+Vector3.UP*g.player.eye_height)
		g.yaw=atan2(-offset.x,-offset.z);g.pitch=atan2(offset.y,Vector2(offset.x,offset.z).length())
		await get_tree().create_timer(.4).timeout
		g.pending.append("fire")
		lan.request_spawn({"kind":"prop","name":"Traffic cone"},g.player.global_position+Vector3.RIGHT*2,Basis.IDENTITY)
		await get_tree().create_timer(.6).timeout
		lan.request_spawn({"kind":"prop","name":"Road sedan"},g.player.global_position+Vector3.RIGHT*2,Basis.IDENTITY)
		var rode:=false;var left:=false;var last_use:=0
		while Time.get_ticks_msec()<deadline:
			await get_tree().create_timer(.1).timeout
			if not rode and lan.remote_props.size()>=2 and Time.get_ticks_msec()-last_use>700:
				last_use=Time.get_ticks_msec();g.pending.append("use")
			if not rode and is_instance_valid(g.vehicle):rode=true;last_use=Time.get_ticks_msec()
			if rode and not left and is_instance_valid(g.vehicle) and Time.get_ticks_msec()-last_use>700:
				last_use=Time.get_ticks_msec();g.pending.append("use")
			if rode and not is_instance_valid(g.vehicle):left=true
			if rode and left and lan.direct_room.visuals.has(1) and g.player.global_position.distance_to(initial)>.8 and lan.remote_props.size()>=2 and g.mag<17 and float(lan.direct_room.snapshot[1].hp)<200:
				print("PASS client movement, props, ammo, host damage and synchronized vehicle ",g.mag)
				await get_tree().create_timer(1.5).timeout;lan.stop(false);get_tree().quit();return
	push_error("Direct LAN timeout "+lan.status);get_tree().quit(1)
