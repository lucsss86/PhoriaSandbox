extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func key(code:Key)->void:
	var e:=InputEventKey.new();e.keycode=code;e.pressed=true;_input(e)
func motion(delta:Vector2)->void:
	var e:=InputEventMouseMotion.new();e.position=render_image.get_global_rect().get_center();e.relative=delta;_input(e)
func button(on:bool)->void:
	var e:=InputEventMouseButton.new();e.position=render_image.get_global_rect().get_center();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=on;_input(e)
func begin()->void:
	_set_stage("Empty");_set_session(0);_set_session(5);frontend_active=false;frontend_input_blocked=false;running=false;dock_visible=false;_update_layout()
	await get_tree().process_frame;_sync_sandbox_mouse()
	check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and _wants_mouse_capture(),"default captured mouse")
	var y:float=yaw;motion(Vector2(23,0));check(absf(y-yaw)>.02,"mouse motion turns without click")
	key(KEY_F2);check(sandbox_free_cursor and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"F2 releases cursor")
	y=yaw;motion(Vector2(23,0));check(is_equal_approx(yaw,y),"free cursor motion does not rotate")
	button(true);motion(Vector2(23,0));check(sandbox_drag_look and absf(y-yaw)>.02,"left drag rotates in free cursor mode")
	button(false);check(not sandbox_drag_look,"release ends left drag")
	key(KEY_F2);check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"F2 recaptures cursor")
	_open_named("Spawn");_sync_sandbox_mouse();check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"menu releases cursor")
	dock_visible=false;_update_layout();_sync_sandbox_mouse();check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"closing menu recaptures")
	key(KEY_TAB);_sync_sandbox_mouse();check(gesture_wheel.visible and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"Tab wheel releases mouse")
	gesture_wheel.close_wheel();_sync_sandbox_mouse()
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
