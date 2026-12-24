extends SceneTree
var failed:=false
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failed=true
func _initialize()->void:run.call_deferred()
func run()->void:
	var preferences=load("res://scripts/presentation_settings.gd").new(false)
	preferences.reset()
	check(preferences.values.experimental_ui,"outline UI fresh default")
	var host=load("res://main.tscn").instantiate();root.add_child(host)
	for i in range(12):await process_frame
	host.presentation_settings.values.experimental_ui=true;host.frontend_active=false;host._update_layout()
	var ui=host.drawn_ui
	check(ui.enabled(),"outline UI active")
	for name in ["Spawn","Scene","Grab tuning","Gun tuning","Spawn","Scene"]:
		var start:=Time.get_ticks_usec();ui.route_tab(host.tab_index[name])
		var elapsed:int=Time.get_ticks_usec()-start
		print("OPEN ",name," ",elapsed," us")
		await process_frame
	ui._close_menu();await process_frame
	var grab:Button=ui.exp_tools.Grab
	grab.button_down.emit();await create_timer(.55).timeout;grab.button_up.emit();grab.pressed.emit()
	check(ui.tool_tuning_open() and host.tool=="Grab","holding grab opens compact tuning without an extra click action")
	check(ui.covers(ui.tuning_panel.get_global_rect().get_center()),"tool tuning consumes world pointer input")
	ui._close_tool_tuning()
	ui.route_tab(host.tab_index.Spawn);await process_frame
	host.catalog._toggle_expanded();await process_frame
	check(host.catalog.expanded and not ui.embedded(),"spawn can expand after borrowing its page")
	host.catalog._toggle_expanded();await process_frame
	check(not host.catalog.expanded and ui.embedded(),"expanded spawn returns to compact menu")
	var count:int=ui.tab_strip_row.get_child_count()
	ui._build_catalog_strip()
	check(count==ui.tab_strip_row.get_child_count(),"tab strip reused")
	for name in ["Graphics","Music","Game Mode","Graphics"]:
		ui._settings_subpage(name);await process_frame
	for name in ["Grab tuning","Gun tuning"]:
		var page:Control=host.drawer_tabs.get_tab_control(host.tab_index[name]);var original:Node=page.get_child(0)
		ui._toggle_tool_tuning(name);await process_frame
		check(ui.tuning_panel.visible and ui.tuning_page==original and original.get_parent()==ui.tuning_slot,name+" compact original controls")
		for i in range(45):await process_frame
		var rail:Button=ui.exp_tools["Grab" if name=="Grab tuning" else "Shoot"]
		check(ui.tuning_panel.size.x<=271 and ui.tuning_panel.get_global_rect().end.x<=rail.get_global_rect().position.x-5,name+" remains compact beside the tool")
		ui._close_tool_tuning()
		check(original.get_parent()==page,name+" restored")
	ui._open_from_menu("Spawn")
	for i in range(50):await process_frame
	var start:=Time.get_ticks_usec()
	for i in range(100):ui.refresh()
	print("100 HUD refreshes ",Time.get_ticks_usec()-start," us")
	ui._close_menu();host.presentation_settings.values.experimental_ui=false;host._update_layout();await process_frame
	check(ui.restyled.is_empty(),"classic UI styles restored")
	print("REGRESSION RESULT ","FAIL" if failed else "PASS")
	quit(1 if failed else 0)
