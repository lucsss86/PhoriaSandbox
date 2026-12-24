extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("run_test")
func touch(at:Vector2,on:bool,index:int=5)->void:
	var e:=InputEventScreenTouch.new();e.position=at;e.index=index;e.pressed=on;_input(e)
func drag(at:Vector2,rel:Vector2,index:int=5)->void:
	var e:=InputEventScreenDrag.new();e.position=at;e.index=index;e.relative=rel;_input(e)
func run_test()->void:
	_set_stage("Empty");_set_session(0);frontend_active=false;frontend_input_blocked=false
	if is_instance_valid(frontend):frontend._enter_game();frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_homer(Vector3.ZERO,"Homer");_set_session(3)
	var a=animator;target=Vector3(0,.85,0);yaw=.2;pitch=.10;distance=3.9
	for i in range(4):await get_tree().process_frame
	check(not mobile_hud.visible and not free_move,"normal posing hides joystick")
	var blank:=Vector2(870,170);var y:float=yaw
	touch(blank,true);await get_tree().physics_frame;await get_tree().physics_frame
	drag(blank+Vector2(35,0),Vector2(35,0));touch(blank+Vector2(35,0),false)
	check(absf(yaw-y)>.01,"normal empty touch orbits")
	a.choose_tool("Camera")
	for i in range(4):await get_tree().process_frame
	check(mobile_hud.visible and mobile_hud.joystick_only and mobile_hud.actions.is_empty(),"only original joystick visible")
	var center:Vector2=mobile_hud.get_global_rect().position+mobile_hud.center
	print("HUD ",mobile_hud.get_global_rect()," center ",center," hit ",mobile_hud.hit(center)," covers ",a.covers(center)," timeline ",a.panel.get_global_rect()," rail ",a.workspace.rail.get_global_rect()," spawn ",a.workspace.spawn.get_global_rect())
	check(mobile_hud.hit(center)=="Move" and not a.covers(center),"joystick unobstructed")
	var before:Vector3=target
	touch(center,true);drag(center+Vector2(0,-mobile_hud.radius*.9),Vector2(0,-mobile_hud.radius*.9))
	check(move_touch==5 and touch_stick.length()>.2,"joystick owns touch and produces movement")
	for i in range(10):await get_tree().process_frame
	check(target.distance_to(before)>.01,"joystick flies camera")
	touch(center,false);check(touch_stick==Vector2.ZERO,"joystick release resets input")
	a.length=5;a.add_pose();a.toggle_play()
	y=yaw;touch(blank,true);drag(blank+Vector2(50,0),Vector2(50,0));touch(blank+Vector2(50,0),false)
	check(a.playing and absf(yaw-y)>.01,"camera rotates during playback")
	check(absf(a.workspace.buttons["Pose"].rotation-GlassUI.tilt("Grab"))<.001 and absf(a.workspace.buttons["Move"].rotation)>.001,"Playroom tilt retained after layout")
	if DisplayServer.get_name()!="headless":
		target=Vector3(0,.85,0);yaw=.2;pitch=.10;distance=3.9
		for i in range(4):await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/mnt/data/Animator-Freecam.png")
	a.choose_tool("Camera");check(a.tool_name=="Pose" and not mobile_hud.visible and not free_move,"camera toggle returns to pose")
	check(a.playing,"camera toggle keeps playback")
	a.stop()
	var press:=InputEventMouseButton.new();press.position=blank;press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;_unhandled_input(press)
	await get_tree().physics_frame;await get_tree().physics_frame
	y=yaw;var motion:=InputEventMouseMotion.new();motion.position=blank+Vector2(35,0);motion.relative=Vector2(35,0);_desktop_owned_input(motion)
	press.pressed=false;_desktop_owned_input(press)
	check(absf(yaw-y)>.01,"desktop empty left drag orbits")
	a.stop();a.dirty=false;a.save_pending=false
	print("RESULT ",failures," failures");get_tree().quit(failures)
