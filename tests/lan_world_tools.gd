extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();call_deferred("verify")
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await get_tree().process_frame
	var hosting:=OS.get_cmdline_user_args().has("host")
	lan.social.install_id=("c" if hosting else "d").repeat(32)
	lan.social.username="Host" if hosting else "Guest"
	if hosting:
		frontend.root.hide();frontend_active=false;_set_session(0);_set_stage("Room");running=true
		assert(lan.host_room("World tools",24663,0));lan.start_world()
	else:assert(lan.join_room("127.0.0.1",24663))
	var deadline:=Time.get_ticks_msec()+16000
	while not (lan.guests.size()==1 if hosting else lan.world_ready) and Time.get_ticks_msec()<deadline:await get_tree().create_timer(.1).timeout
	if hosting:
		while Time.get_ticks_msec()<deadline:
			await get_tree().create_timer(.15).timeout
			if lan.guests.is_empty():continue
			var guest:int=lan.guests.keys()[0]
			if lan.guest_undo.get(guest,[]).size()>=3:
				assert(props.any(func(p):return is_instance_valid(p) and p.get_meta("kind","")=="Banana peel"))
				assert(props.any(func(p):return is_instance_valid(p) and p.get_meta("kind","")=="Traffic cone"))
				assert(agents.values().any(func(a):return a.get("character_model","")=="Wilma"))
				print("PASS authoritative catalog: actor, banana, cone")
				while not lan.guest_undo.get(guest,[]).is_empty() and lan.guest_undo[guest].size()>=3 and Time.get_ticks_msec()<deadline:await get_tree().create_timer(.1).timeout
				assert(lan.guest_undo[guest].size()==2)
				print("PASS guest-specific undo")
				await get_tree().create_timer(2).timeout;lan.stop(false);get_tree().quit();return
	else:
		assert(lan.world_ready)
		await get_tree().create_timer(.5).timeout
		var at:Vector3=cam.global_position-cam.global_basis.z*3.0;at.y=0.0
		lan.request_spawn({"kind":"prop","name":"Banana peel"},at,Basis.IDENTITY)
		await get_tree().create_timer(.45).timeout
		lan.request_spawn({"kind":"prop","name":"Traffic cone"},at+Vector3.RIGHT,Basis.IDENTITY)
		await get_tree().create_timer(.45).timeout
		lan.request_spawn({"kind":"actor","role":"Homer","body":"Average","model":"Wilma","team":0},at+Vector3.RIGHT*2,Basis.IDENTITY)
		while Time.get_ticks_msec()<deadline:
			await get_tree().create_timer(.15).timeout
			if lan.remote_props.size()>=2 and agents.values().any(func(a):return a.get("character_model","")=="Wilma"):
				print("PASS client receives modeled props and Wilma")
				lan.request_undo();await get_tree().create_timer(1.2).timeout
				assert(not agents.values().any(func(a):return a.get("character_model","")=="Wilma"))
				print("PASS undo snapshot")
				lan.stop(false);get_tree().quit();return
	push_error("World tools timeout");get_tree().quit(1)
