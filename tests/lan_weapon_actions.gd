extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();call_deferred("verify")
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await get_tree().process_frame
	var hosting:=OS.get_cmdline_user_args().has("host")
	lan.social.install_id=("e" if hosting else "f").repeat(32)
	lan.social.username="Host" if hosting else "Guest"
	if hosting:
		frontend.root.hide();frontend_active=false;_set_session(2);_set_stage("Room");running=true
		assert(lan.host_room("Weapon test",24665,2));lan.start_world()
	else:assert(lan.join_room("127.0.0.1",24665))
	var deadline:=Time.get_ticks_msec()+20000
	while not (lan.guests.size()==1 if hosting else lan.world_ready) and Time.get_ticks_msec()<deadline:await get_tree().create_timer(.1).timeout
	if hosting:
		var id:int=lan.guests.values()[0]
		var p:Vector3=runtime.center(id);p.y=0.0
		_spawn_weapon(sandbox._find_weapon("pistol"),p+Vector3.RIGHT*.6)
		while Time.get_ticks_msec()<deadline:
			await get_tree().create_timer(.1).timeout
			if sandbox.role_weapon.get(id,-1)>=0:
				print("PASS host guest weapon pickup")
				while sandbox.role_weapon.get(id,-1)>=0 and Time.get_ticks_msec()<deadline:await get_tree().create_timer(.1).timeout
				assert(sandbox.role_weapon.get(id,-1)<0)
				print("PASS host guest weapon drop")
				await get_tree().create_timer(1.0).timeout;lan.stop(false);get_tree().quit();return
	else:
		while Time.get_ticks_msec()<deadline:
			await get_tree().create_timer(.5).timeout
			if lan.remote_props.size()>0:lan.request_action("pickup")
			var local:int=lan.remote_actors.get(lan.own_remote_id,-1)
			if agents.has(local) and agents[local].get("lan_weapon",-1)>=0:
				print("PASS replica held weapon")
				await get_tree().create_timer(.6).timeout
				lan.request_action("drop")
				await get_tree().create_timer(1.0).timeout
				assert(agents[local].get("lan_weapon",-1)<0)
				print("PASS replica weapon drop")
				lan.stop(false);get_tree().quit();return
	push_error("Weapon test timeout");get_tree().quit(1)
