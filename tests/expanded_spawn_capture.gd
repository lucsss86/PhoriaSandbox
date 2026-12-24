extends "res://scripts/studio.gd"
var failures:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func click(b:Button)->void:
	var p:=b.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=p;motion.global_position=p;Input.parse_input_event(motion)
	var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;Input.parse_input_event(e)
	await get_tree().process_frame
	var up:=InputEventMouseButton.new();up.position=p;up.global_position=p;up.button_index=MOUSE_BUTTON_LEFT;up.pressed=false;Input.parse_input_event(up)
	await get_tree().process_frame
func begin()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;_set_session(5);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	_open_named("Spawn")
	for i in range(8):await get_tree().process_frame
	await click(catalog.expand_button)
	for i in range(8):await get_tree().process_frame
	check(catalog.expanded,"real mouse click expands")
	await click(catalog.category_bar.get_child(5))
	for i in range(8):await get_tree().process_frame
	check(catalog.category=="Objects","real mouse switches tab")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/mnt/data/Delirium-Expanded-Spawnmenu-Preview.png")
	var count:int=props.size()
	await click(catalog.items[0].button)
	for i in range(8):await get_tree().physics_frame
	check(props.size()==count+1,"real mouse click spawns prop")
	check(not mouse_down and not sandbox.player_tools.fire_held,"click never fires equipped tool")
	await click(catalog.expand_button)
	for i in range(8):await get_tree().process_frame
	check(not catalog.expanded,"real mouse restores compact")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
