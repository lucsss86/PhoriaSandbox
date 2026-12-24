extends "res://scripts/studio.gd"
var failures:=0
var checks:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,message:String)->void:
	checks+=1;print("CHECK ",message," ",ok)
	if not ok:failures+=1
func key(code:int,on:bool=true,shift:bool=false)->InputEventKey:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=on;e.shift_pressed=shift;return e
func begin()->void:
	PCBindings.reset_all()
	check(PCBindings.bindings.size()>=60,"all control actions registered")
	var no_conflicts:=true
	for a in PCBindings.bindings:
		if not PCBindings.conflict(a,PCBindings.bindings[a]).is_empty() or PCBindings.reserved(PCBindings.bindings[a]):no_conflicts=false
	check(no_conflicts,"defaults unique in each context, no function keys")
	check(PCBindings.resolve("Player Sandbox",key(KEY_F))=="getup","F getup")
	check(PCBindings.resolve("Player Sandbox",key(KEY_TAB))=="weapons","Tab weapon wheel")
	check(PCBindings.resolve("Player Sandbox",key(KEY_V,true,true))=="curl","Shift V chord takes priority")
	check(PCBindings.resolve("Player Sandbox",key(KEY_SPACE,true,true))=="jump","jump works while sprinting")
	check(not PCBindings.set_binding("getup",KEY_W).is_empty(),"reject shared movement conflict")
	check(not PCBindings.set_binding("getup",KEY_F10).is_empty(),"reject function keys")
	check(PCBindings.set_binding("getup",KEY_H).is_empty(),"rebind F to H")
	PCBindings.bindings=PCBindings.defaults.duplicate();PCBindings.load_saved()
	check(PCBindings.resolve("Player Sandbox",key(KEY_H))=="getup" and PCBindings.resolve("Player Sandbox",key(KEY_F)).is_empty(),"binding saved and old key disabled")
	check(PCBindings.set_binding("forward",KEY_UP).is_empty(),"movement can rebind")
	if DisplayServer.get_name()!="headless":
		var win:String=str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))
		var helper:String=ProjectSettings.globalize_path("res://tests/pc_x11_key.py")
		OS.execute("python3",[helper,win,"Up","1"])
		await get_tree().create_timer(.18).timeout
		check(PCBindings.movement().y==1.0,"new forward key changes real physical movement input")
		OS.execute("python3",[helper,win,"Up","0"])
		OS.execute("python3",[helper,win,"w","1"])
		await get_tree().create_timer(.18).timeout
		check(PCBindings.movement().y==0.0,"old forward key no longer moves")
		OS.execute("python3",[helper,win,"w","0"])
	else:check(PCBindings.bindings["forward"]==KEY_UP,"polled movement uses saved binding")
	PCBindings.reset_all()
	check(PCBindings.resolve("Skate 3",key(KEY_Q))=="skate_kick" and PCBindings.resolve("Player Sandbox",key(KEY_Q))=="spawn","mode-specific keys")
	# Actual menu with real controller and settings category.
	frontend=MainMenu.new();add_child(frontend);frontend.setup(self,presentation_settings)
	frontend._switch_tab("Settings");frontend._show_settings_category("PC Bindings")
	await get_tree().process_frame
	var panel=frontend.settings_rows.get_child(0)
	check(panel.buttons.has("getup") and panel.buttons.has("skate_jump"),"main menu shows configurable bindings")
	panel.buttons["getup"].pressed.emit();panel._input(key(KEY_H));check(PCBindings.bindings["getup"]==KEY_H and panel.capture_action.is_empty(),"UI captures and saves key")
	panel.buttons["getup"].pressed.emit();panel._input(key(KEY_W));check(panel.capture_action=="getup" and PCBindings.bindings["getup"]==KEY_H,"UI rejects conflicting key")
	panel._input(key(KEY_ESCAPE));check(panel.capture_action.is_empty(),"Esc cancels capture")
	panel.buttons["getup"].pressed.emit();panel._input(key(KEY_SHIFT));panel._input(key(KEY_H,true,true));check(PCBindings.bindings["getup"]==(KEY_H|KEY_MASK_SHIFT),"UI captures modifier chord")
	PCBindings.reset_all();panel.refresh();check(panel.buttons["getup"].text=="F","reset defaults updates UI")
	if DisplayServer.get_name()!="headless":
		await get_tree().process_frame;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/mnt/data/Delirium-PC-Bindings-Preview.png")
	print("RESULT ",checks-failures,"/",checks," checks passed");get_tree().quit(1 if failures else 0)
