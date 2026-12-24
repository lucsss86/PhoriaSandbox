extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");running=false
	if is_instance_valid(frontend):frontend.root.hide()
	select_character_model("ALS");_set_session(5);sandbox.ai_enabled=false
	frontend_active=false;frontend_input_blocked=false;touch_seen=true;mobile_controls_enabled=true;dock_visible=false
	_update_layout();await get_tree().process_frame
	assert(mobile_hud.visible and mobile_hud.offboard_mode)
	var start:Vector2=mobile_hud.get_global_rect().position+mobile_hud.center
	assert(mobile_hud.hit(start)=="Move")
	var touch:=InputEventScreenTouch.new();touch.index=8;touch.pressed=true;touch.position=start
	_input(touch)
	assert(move_touch==8)
	var drag:=InputEventScreenDrag.new();drag.index=8;drag.position=start-Vector2(0,mobile_hud.radius*.8)
	_input(drag);assert(touch_stick.y>.6)
	var hero:int=sandbox.hero;var position:Vector3=runtime.center(hero);running=true
	for i in range(90):await get_tree().physics_frame
	assert(offboard_sandbox.player_port.samples>40)
	assert(runtime.center(hero).distance_to(position)>.3)
	touch.pressed=false;touch.position=drag.position;_input(touch)
	assert(move_touch==-1 and touch_stick==Vector2.ZERO)
	mobile_hud.begin_edit();assert(mobile_hud.editing);mobile_hud.cancel_editor();assert(not mobile_hud.editing)
	print("ALS_TOUCH_OPT_RESULT touch joystick, locomotion, release, layout edit passed")
	get_tree().quit()
