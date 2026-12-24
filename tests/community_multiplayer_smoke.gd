extends "res://scripts/studio.gd"
# Run two processes: host / client, with distinct local user dirs if possible.
func _ready()->void:
	super._ready()
	call_deferred("verify")
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await get_tree().process_frame
	var args:=OS.get_cmdline_user_args()
	var hosting:=args.has("host")
	var mode:=2 if args.has("physical") else 0
	lan.social.install_id=("a" if hosting else "b").repeat(32)
	lan.social.username="Host" if hosting else "Guest"
	if hosting:
		frontend.root.hide();frontend_active=false
		_set_session(mode)
		_set_stage("Room")
		running=true
		if not lan.host_room("Test",24660,mode):push_error("host failed");get_tree().quit(1);return
		lan.start_world()
		if not lan.ready_for_clients:push_error("world not ready");get_tree().quit(1);return
	else:
		if not lan.join_room("127.0.0.1",24660):push_error("join failed");get_tree().quit(1);return
	var end:=Time.get_ticks_msec()+12000
	while Time.get_ticks_msec()<end:
		await get_tree().create_timer(.15).timeout
		if hosting and lan.guests.size()==1 and lan.social.markers.size()==1 and (mode==2 or lan.player_views.size()==2):
			assert(not lan.social.markers.has(1))
			print("PASS host mode ",mode);await get_tree().create_timer(2.0).timeout;lan.stop(false);get_tree().quit();return
		if not hosting and lan.world_ready and lan.room_mode==mode and lan.social.markers.size()==1:
			assert(not lan.social.markers.has(multiplayer.get_unique_id()))
			print("PASS client mode ",mode);await get_tree().create_timer(2.0).timeout;lan.stop(false);get_tree().quit();return
	push_error("Connection or remote marker missing: "+str(lan.status));get_tree().quit(1)
