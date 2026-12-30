extends RefCounted
const Profiles=preload("res://scripts/profile_thumbnail.gd")
const DARK=preload("res://scripts/sandbox_catalog_theme.gd")
const UI=preload("res://scripts/editor_theme.gd")
## Drag ownership lives here, ahead of camera/physgun input. Raycast only on physics ticks.
const BODIES=["Average","Small","Large","Lanky","Fat","Stocky","Waddler","Guard","Brute","Brawler","Bruiser","Random","Custom"]
const OBJECTS=["Ball","Block","Crate","Barrel","Wrecking ball","Heavy block","Ramp","Traffic cone","Small ball","Large ball","Concrete slab","Wood plank","Steel beam","Pillar","Traffic barrel","Vehicle chassis","Robot chassis","Robot limb","Exoskeleton frame","Seat","Tire","Steering wheel prop","Turbine housing","Jet nozzle","Turret mount","Pressure plate","Servo housing","Battery pack","Solar panel"]
const TEAMS=["Neutral","Blue","Red","Green","Yellow","Purple","Orange","Cyan","White"]
const COLORS=[Color(0.45,0.68,0.85),Color(0.12,0.40,0.97),Color(0.93,0.16,0.20),Color(0.18,0.75,0.32),Color(0.98,0.81,0.13),Color(0.65,0.25,0.91),Color(0.98,0.43,0.12),Color(0.10,0.84,0.85),Color(0.9,0.9,0.9)]
var host
var accessories
var panel:VBoxContainer
var listing:VBoxContainer
var items:Array=[]
var category:="Homers"
var addon_tabs:Dictionary={}
var npc_bar:GridContainer
const NPC_TABS={"Homers":"Euphoria Dummy","AI":"Experimental AI","NPCs":"NPC AI","Monsters":"Monsters","Animals":"Animals","Animated":"Animated NPCs"}
var player_team:=0
func choose_team(value:int)->void:
	team=value
	player_team=value
	if host.sandbox!=null and host.agents.has(host.sandbox.hero):
		host.agents[host.sandbox.hero].team=value
		host._apply_body_palette(host.sandbox.hero)
var team:=0
var dummy_ai:=false
var animated_ai:=true
var dummy_chat:=false
var object_group:="Objects"
var body:="Average"
var custom:=PackedFloat32Array([1,1,1,1,1,1,77,0])
var choice:Dictionary={}
var finger:=-2
var screen:=Vector2.ZERO
var dropped:=false
var preview:Node3D
var point:=Vector3.ZERO
var valid:=false
var material:ShaderMaterial
var label:Label
var catalog_title:Label
var expanded:=false
var expand_button:Button
var layout:HBoxContainer
var main_column:VBoxContainer
var item_scroll:ScrollContainer
var compact_extras:VBoxContainer
var category_bar:GridContainer
var item_grid:GridContainer
var tools_panel:VBoxContainer
var tools_scroll:ScrollContainer
var tools_list:VBoxContainer
var tool_search:LineEdit
var active_tool:Label
var last_tool:=""
var solid_theme:Theme
var side_column:VBoxContainer
var search:LineEdit
var tool_options:VBoxContainer
var popup_tween:Tween
var prior_drawer_style:StyleBox
var dark_mode:=false
var catalog_skin:=false
var primary_strip:ScrollContainer
var secondary_strip:ScrollContainer
var primary_row:HBoxContainer
var secondary_row:HBoxContainer
var strip_owner:ScrollContainer
var strip_id:=-2
var strip_start:=Vector2.ZERO
var strip_offset:=0
var strip_moved:=false
var strip_button:Button
var pending_clicks:Array[Dictionary]=[]
var model_preview_queue:Dictionary={}
var model_preview_busy:bool=false
var icon_queue:Array=[]
var icon_busy:=false
var icon_cache:Dictionary={}
const Mechanisms=preload("res://scripts/complex_mechanisms.gd")
func _init(studio)->void:
	host=studio
	accessories=preload("res://scripts/accessories.gd").new(host)
	material=ShaderMaterial.new();material.shader=preload("res://assets/showcase/placement_preview.gdshader")
func build(v:VBoxContainer)->void:
	panel=v;panel.theme=UI.theme()
	solid_theme=UI.theme()
	for cls in ["Button","OptionButton","CheckButton","CheckBox","LineEdit"]:
		for state in ["normal","hover","pressed","hover_pressed","disabled","read_only","focus"]:
			if solid_theme.has_stylebox(state,cls):solid_theme.set_stylebox(state,cls,UI.card(Color(0.78,0.90,1.0) if state in ["pressed","hover_pressed"] else Color(0.96,0.98,1.0),state in ["pressed","hover_pressed"],false,true))
	var header:=HBoxContainer.new();v.add_child(header)
	var title:=Label.new();catalog_title=title;title.text="SPAWN CATALOG";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
	expand_button=host._button(header,"□",_toggle_expanded);expand_button.tooltip_text="Expand spawn menu";expand_button.custom_minimum_size=Vector2(44,44)
	host._button(header,"×",_return_to_world).tooltip_text="Close spawn menu"
	label=host._info(v,"Drag an item into the world and release. Blue = spawn preview.")
	category_bar=GridContainer.new();category_bar.columns=2;v.add_child(category_bar)
	for name in ["NPCs","Models","Fighters","Weapons","Objects","Teams"]:
		var tab:Button=host._button(category_bar,name,_primary.bind(name));tab.toggle_mode=true;tab.add_theme_color_override("font_pressed_color",UI.INK);tab.add_theme_color_override("font_hover_pressed_color",UI.INK)
	npc_bar=GridContainer.new();npc_bar.columns=2;v.add_child(npc_bar)
	for key in NPC_TABS:
		var sub:Button=host._button(npc_bar,NPC_TABS[key],_category.bind(key));sub.toggle_mode=true;sub.set_meta("category",key)
	primary_strip=_make_strip(v,"SpawnCategories")
	primary_row=HBoxContainer.new();primary_row.add_theme_constant_override("separation",5);primary_strip.add_child(primary_row)
	for name in ["NPCs","Models","Fighters","Weapons","Objects","Teams"]:_strip_tab(primary_row,name,_primary.bind(name),name)
	secondary_strip=_make_strip(v,"SpawnSubcategories")
	secondary_row=HBoxContainer.new();secondary_row.add_theme_constant_override("separation",5);secondary_strip.add_child(secondary_row)
	for key in NPC_TABS:_strip_tab(secondary_row,NPC_TABS[key],_category.bind(key),key)
	primary_strip.hide();secondary_strip.hide()
	layout=HBoxContainer.new();layout.size_flags_horizontal=Control.SIZE_EXPAND_FILL;layout.add_theme_constant_override("separation",12);v.add_child(layout)
	main_column=VBoxContainer.new();main_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;layout.add_child(main_column)
	search=LineEdit.new();search.placeholder_text="Search items…";main_column.add_child(search);search.text_changed.connect(_filter_items);search.hide()
	listing=VBoxContainer.new();listing.size_flags_horizontal=Control.SIZE_EXPAND_FILL;main_column.add_child(listing)
	_category("Homers")
func _make_strip(parent:Control,title:String)->ScrollContainer:
	var strip:=ScrollContainer.new();strip.name=title;strip.set_meta("spawn_strip",true)
	strip.custom_minimum_size.y=38;strip.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER;strip.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	strip.size_flags_horizontal=Control.SIZE_EXPAND_FILL;strip.clip_contents=true;parent.add_child(strip);return strip
func _strip_tab(row:HBoxContainer,title:String,callback:Callable,key:String)->void:
	var b:=host._button(row,title,callback) as Button
	b.toggle_mode=true;b.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.set_meta("category",key);b.set_meta("spawn_tab",true)
	b.custom_minimum_size=Vector2(maxf(62,title.length()*8+18),32)
func set_catalog_skin(on:bool)->void:
	if panel==null or dark_mode or catalog_skin==on:return
	catalog_skin=on;catalog_title.text="SPAWN CATALOG" if expanded or not on else "Categories";strip_id=-2;strip_owner=null;strip_button=null
	category_bar.visible=not on;npc_bar.visible=not on and NPC_TABS.has(category)
	primary_strip.visible=on;secondary_strip.visible=on and NPC_TABS.has(category)
	if is_instance_valid(item_grid):item_grid.columns=3 if expanded else 2
func strip_input(event:InputEvent)->bool:
	if not catalog_skin or not is_instance_valid(panel) or not panel.is_visible_in_tree():strip_id=-2;return false
	var id:int=-2;var pos:=Vector2.ZERO;var pressed:=false;var moving:=false
	if event is InputEventScreenTouch:id=event.index;pos=event.position;pressed=event.pressed
	elif event is InputEventScreenDrag:id=event.index;pos=event.position;moving=true
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=-1:id=-1;pos=event.position;pressed=event.pressed
	elif event is InputEventMouseMotion and event.device!=-1:id=-1;pos=event.position;moving=true
	else:return false
	if strip_id==-2:
		if moving or not pressed:return false
		for strip in [primary_strip,secondary_strip]:
			if not strip.is_visible_in_tree() or not strip.get_global_rect().has_point(pos):continue
			strip_owner=strip;strip_id=id;strip_start=pos;strip_offset=strip.scroll_horizontal;strip_moved=false;strip_button=null
			for b in strip.get_child(0).get_children():
				if b is Button and b.get_global_rect().has_point(pos):strip_button=b;break
			return true
		return false
	if id!=strip_id:return false
	if not is_instance_valid(strip_owner):strip_id=-2;return false
	if moving:
		if pos.distance_to(strip_start)>8:strip_moved=true
		if strip_moved:strip_owner.scroll_horizontal=strip_offset-roundi(pos.x-strip_start.x)
	elif not pressed:
		var b:=strip_button;var click:bool=not strip_moved and pos.distance_to(strip_start)<=8 and strip_owner.get_global_rect().has_point(pos)
		strip_id=-2;strip_button=null
		if click and is_instance_valid(b) and b.get_global_rect().has_point(pos):b.pressed.emit()
	return true
func _toggle_expanded()->void:
	if not expanded and host.drawn_ui!=null and host.drawn_ui.embedded() and host.drawn_ui.enabled():
		host.drawn_ui._close_menu()
		host.drawn_ui.in_menu_route=true;host._open_tab(host.tab_index.Spawn);host.drawn_ui.in_menu_route=false
		set_expanded(true)
	elif expanded and catalog_skin:
		set_expanded(false);host._open_named("Spawn")
	else:set_expanded(not expanded)
func set_expanded(on:bool)->void:
	if on and host.drawn_ui!=null and host.drawn_ui.embedded():return
	if expanded==on:return
	cancel();expanded=on
	if on:
		host._cancel_physical_controls();host._end_pointer();host._cancel_click_walk()
		host.mouse_down=false;host.orbit_mouse=false;host.control_touches.clear();host.view_touches.clear();host.move_touch=-1;host.touch_stick=Vector2.ZERO;host.stick=Vector2.ZERO
		if host.mobile_hud!=null:host.mobile_hud.reset_controls()
	dark_mode=on and host.session_mode==6
	panel.theme=DARK.theme() if dark_mode else solid_theme if on else UI.theme()
	if dark_mode:
		prior_drawer_style=host.drawer.get_theme_stylebox("panel")
		host.drawer.add_theme_stylebox_override("panel",DARK.panel())
		if not is_instance_valid(side_column):
			side_column=VBoxContainer.new();side_column.custom_minimum_size.x=138;layout.add_child(side_column);layout.move_child(side_column,0)
		category_bar.reparent(side_column,false);npc_bar.reparent(side_column,false);side_column.show();category_bar.show();primary_strip.hide();secondary_strip.hide()
		category_bar.columns=1;npc_bar.columns=1;search.show();label.hide()
	elif is_instance_valid(side_column):
		category_bar.reparent(panel,false);panel.move_child(category_bar,2)
		npc_bar.reparent(panel,false);panel.move_child(npc_bar,3)
		side_column.hide();search.hide();label.show()
		if prior_drawer_style!=null:host.drawer.add_theme_stylebox_override("panel",prior_drawer_style)
	if is_instance_valid(compact_extras):compact_extras.visible=not on
	if on:
		if not is_instance_valid(item_scroll):
			item_scroll=ScrollContainer.new();item_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;item_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;main_column.add_child(item_scroll)
		listing.reparent(item_scroll,false);item_scroll.show()
	else:
		listing.reparent(main_column,false);item_scroll.hide()
	expand_button.text="▣" if on else "□"
	expand_button.tooltip_text="Restore compact spawn menu" if on else "Expand spawn menu"
	label.text="Click a thumbnail to spawn at the center of your aim. Tools are on the right." if on else "Drag an item into the world and release. Blue = spawn preview."
	category_bar.columns=1 if dark_mode else 4 if on else 2
	if on and not is_instance_valid(tools_panel):_build_tools()
	if is_instance_valid(tools_panel):
		tools_panel.visible=on
		if on:_sync_tool()
	_category(category)
	if dark_mode:DARK.restyle(panel)
	host._update_layout()
func pop_open()->void:
	if not expanded:return
	if is_instance_valid(popup_tween):popup_tween.kill()
	host.drawer.pivot_offset=host.drawer.size*.5
	host.drawer.scale=Vector2.ONE*.94;host.drawer.modulate.a=0.0
	popup_tween=host.drawer.create_tween().set_parallel(true)
	popup_tween.tween_property(host.drawer,"scale",Vector2.ONE,.19).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	popup_tween.tween_property(host.drawer,"modulate:a",1.0,.13)
func _filter_items(query:String)->void:
	for item in items:
		if is_instance_valid(item.button):item.button.visible=query.is_empty() or item.button.text.to_lower().contains(query.to_lower())
func _return_to_world()->void:
	if is_instance_valid(tool_search):tool_search.release_focus()
	if is_instance_valid(search):search.release_focus()
	cancel();host.dock_visible=false
	if is_instance_valid(popup_tween):popup_tween.kill()
	host.drawer.scale=Vector2.ONE;host.drawer.modulate.a=1.0
	if host.drawn_ui!=null and host.drawn_ui.embedded():host.drawn_ui._close_menu()
	host._update_layout()
func update_layout()->void:
	if not expanded or not is_instance_valid(tools_scroll):return
	_sync_tool()
	var available:float=host.drawer.size.x
	category_bar.columns=1 if dark_mode else 6 if available>=1050 else 3
	npc_bar.columns=1 if dark_mode else 5 if available>=1050 else 2
	if is_instance_valid(item_grid):item_grid.columns=(4 if available>=1300 else 3 if available>=980 else 2) if dark_mode else 3 if available>=1050 else 2
	tools_panel.custom_minimum_size.x=clampf(available*0.28,165.0,340.0) if dark_mode else clampf(available*0.23,170.0,290.0)
	if dark_mode:side_column.custom_minimum_size.x=clampf(available*.16,116,200)
	# The outer drawer remains unchanged in compact mode. In expanded mode
	# each pane scrolls separately, with the header and tabs kept in place.
	var pane_height:float=maxf(150.0,host.drawer.size.y-(150.0 if catalog_skin else (195.0 if category_bar.columns==6 else 270.0)))
	item_scroll.custom_minimum_size.y=pane_height
	tools_scroll.custom_minimum_size.y=maxf(72.0,pane_height-(245.0 if dark_mode else 162.0))
func _build_tools()->void:
	tools_panel=VBoxContainer.new();tools_panel.custom_minimum_size.x=230;layout.add_child(tools_panel)
	host._heading(tools_panel,"TOOLS")
	active_tool=host._info(tools_panel,"Selected: "+host.mechanisms.chosen)
	var actions:=HBoxContainer.new();tools_panel.add_child(actions)
	host._button(actions,"Undo",host._undo_spawn);host._button(actions,"Settings",_tool_settings)
	host._button(tools_panel,"Return to world",_return_to_world)
	tool_search=LineEdit.new();tool_search.placeholder_text="Find a tool…";tool_search.add_theme_color_override("font_placeholder_color",Color(0.34,0.42,0.50));tools_panel.add_child(tool_search);tool_search.text_changed.connect(_refresh_tools)
	tools_scroll=ScrollContainer.new();tools_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;tools_scroll.custom_minimum_size.y=320;tools_panel.add_child(tools_scroll)
	tools_list=VBoxContainer.new();tools_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tools_scroll.add_child(tools_list)
	tool_options=VBoxContainer.new();tools_panel.add_child(tool_options)
	host._heading(tool_options,"TOOL SETTINGS")
	host._slider(tool_options,"Strength / value",0,1600,host.mechanisms.strength,func(v):host.mechanisms.strength=v)
	host._slider(tool_options,"Damping / ratio",0,100,host.mechanisms.secondary,func(v):host.mechanisms.secondary=v)
	host._button(tool_options,"Equip selected tool",func():_choose_tool(host.mechanisms.chosen))
	_refresh_tools("")
func _sync_tool()->void:
	if not is_instance_valid(active_tool):return
	if last_tool!=host.mechanisms.chosen:
		last_tool=host.mechanisms.chosen;active_tool.text="Selected: "+last_tool;_refresh_tools(tool_search.text)
func _tool_settings()->void:
	host._open_named("Complex Mechanisms")
func _refresh_tools(query:String)->void:
	last_tool=host.mechanisms.chosen
	for child in tools_list.get_children():tools_list.remove_child(child);child.queue_free()
	var groups:Dictionary={"Constraints":["Weld","Ball socket","Hinge","Slider","Spring","Rope","No collide"],"Construction":["Freeze","Unfreeze","Mass","Gravity","Duplicate prop","Remove prop"],"Mechanics":["Thruster","Wheel assembly","Wheel motor","Gear pair","Angle servo","Piston","Trajectory","Ride seat","Seat steering","Steering wheel","Turbine","Jet engine","Linear servo","Robot joint","Robot controller","Walking turret","Turret","Proximity trap","Exoskeleton","Suspension","Gyroscope","Battery"],"Sensors / wiring":[],"Body parts":["Body part editor"]}
	for name in Mechanisms.TOOLS:
		var found:=false
		for group in groups.values():
			if name in group:found=true;break
		if not found:groups["Sensors / wiring"].append(name)
	for group in groups:
		var names:Array=[]
		for name in groups[group]:
			if query.is_empty() or str(name).to_lower().contains(query.to_lower()):names.append(name)
		if names.is_empty():continue
		host._heading(tools_list,group.to_upper())
		for name in names:
			var button:Button=host._button(tools_list,name,_choose_tool.bind(name));button.toggle_mode=true;button.set_pressed_no_signal(name==host.mechanisms.chosen)
func _choose_tool(name:String)->void:
	if host.lan!=null and host.lan.is_client():
		var action:String={"Freeze":"Freeze","Unfreeze":"Unfreeze","Remove prop":"Remove"}.get(name,"")
		if action.is_empty():host._set_status("This tool is not synchronized yet");return
		if host.session_mode==6:host.direct_sandbox.equip("Toolgun")
		host._set_tool(action);_return_to_world();return
	if name=="Body part editor":host._open_named("Interact");return
	if name not in Mechanisms.TOOLS:return
	host.mechanisms.select_tool(name)
	if host.session_mode==6:host.direct_sandbox.equip("Toolgun");_sync_tool();return
	if host.player_mode:host._sandbox_tool("Complex Mechanisms")
	else:host._set_tool("Complex Mechanisms")
	_sync_tool()
func add_addon_tab(key:String,title:String,builder:Callable)->bool:
	if addon_tabs.has(key) or not is_instance_valid(category_bar):return false
	var tab:Button=host._button(category_bar,title,_category.bind(key));tab.toggle_mode=true;tab.set_meta("addon_key",key)
	_strip_tab(primary_row,title,_category.bind(key),key)
	addon_tabs[key]={"builder":builder,"title":title,"tab":tab,"strip":primary_row.get_child(-1)}
	return true
func remove_addon_tab(key:String)->void:
	if not addon_tabs.has(key):return
	var row:Dictionary=addon_tabs[key]
	if is_instance_valid(row.tab):category_bar.remove_child(row.tab);row.tab.queue_free()
	if is_instance_valid(row.strip):primary_row.remove_child(row.strip);row.strip.queue_free()
	addon_tabs.erase(key)
	if category==key:_category("Homers")
func _primary(name:String)->void:
	_category("Homers" if name=="NPCs" else name)
func _category(name:String)->void:
	cancel();category=name;model_preview_queue.clear()
	if dark_mode:_finish_dark.call_deferred()
	for child in listing.get_children():listing.remove_child(child);child.queue_free()
	items.clear();item_grid=null;host._heading(listing,str(NPC_TABS.get(name,name)).to_upper())
	if expanded and is_instance_valid(item_scroll):item_scroll.scroll_vertical=0
	npc_bar.visible=(dark_mode or not catalog_skin) and NPC_TABS.has(name)
	if is_instance_valid(secondary_strip):secondary_strip.visible=not dark_mode and catalog_skin and NPC_TABS.has(name)
	if is_instance_valid(primary_row):
		for tab in primary_row.get_children():tab.set_pressed_no_signal(tab.get_meta("category")==("NPCs" if NPC_TABS.has(name) else name))
		for tab in secondary_row.get_children():tab.set_pressed_no_signal(tab.get_meta("category")==name)
	for tab in category_bar.get_children():tab.set_pressed_no_signal(tab.get_meta("addon_key",tab.text)==("NPCs" if NPC_TABS.has(name) else name))
	for tab in npc_bar.get_children():tab.set_pressed_no_signal(tab.get_meta("category")==name)
	if addon_tabs.has(name):
		addon_tabs[name].builder.call(listing);return
	match name:
		"Animated":
			var teams:=OptionButton.new()
			for t in TEAMS:teams.add_item(t)
			teams.select(team);listing.add_child(teams)
			teams.item_selected.connect(func(i):choose_team(i);_category("Animated"))
			host._check(listing,"AI",animated_ai,func(on):animated_ai=on;_category("Animated"))
			host._check(listing,"Chat",dummy_chat,func(on):dummy_chat=on;_category("Animated"))
			for b in BODIES:
				_item(b,{"kind":"actor","role":("Homer AI" if team==0 else "Fighter") if animated_ai else "Homer","body":b,"dummy_chat":dummy_chat,"revamp_dummy":true,"animated_npc":true,"animated_ai":animated_ai})
		"Models":
			host._button(listing,"+  Character Studio",host.open_creator_studio.bind("character"))
			host._button(listing,"Manage saved models",_manage_saved.bind("character"))
			host._info(listing,"Select a character for new humanoids. Existing actors are unchanged.")
			var cards:=GridContainer.new();cards.columns=3 if expanded else 2;cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL;listing.add_child(cards);item_grid=cards
			for model in ["Homer","Fred","Wilma"]:
				_model_card(cards,model,model,Profiles.texture("res://assets/skins/preview_"+model.to_lower()+".png"))
			_model_card(cards,"ALS","ALS Mannequin",load("res://assets/skins/preview_als.png"))
			_model_card(cards,"Endorphin","Endorphin",Profiles.texture("res://assets/skins/preview_endorphin.png"))
			for key in host.creator_mods.entries:
				var mod:Dictionary=host.creator_mods.entries[key]
				if mod.type!="character":continue
				var texture:Texture2D=_cached_model_preview(key)
				var button:=_model_card(cards,key,str(mod.name),texture)
				if texture==null:model_preview_queue[key]=button
			if not model_preview_busy and not model_preview_queue.is_empty():_render_model_previews.call_deferred()
			if host.selected_model=="Wilma":
				var eyes:=OptionButton.new();eyes.add_item("Homer eyes");eyes.add_item("Fred eyes");eyes.select(1 if host.wilma_eye_style=="Fred" else 0);listing.add_child(eyes)
				eyes.item_selected.connect(func(i):host.wilma_eye_style="Fred" if i==1 else "Homer")
				host._info(listing,"Wilma · Fred blue · native collision dimensions from Wilma.art")
		"Homers":
			var teams:=OptionButton.new()
			for t in TEAMS:teams.add_item(t)
			teams.select(team);listing.add_child(teams)
			teams.item_selected.connect(func(i):choose_team(i);_category("Homers"))
			host._check(listing,"AI",dummy_ai,func(on):dummy_ai=on;_category("Homers"))
			host._check(listing,"Chat",dummy_chat,func(on):dummy_chat=on;_category("Homers"))
			for b in BODIES:_item(b,{"kind":"actor","role":("Homer AI" if team==0 else "Fighter") if dummy_ai else "Homer","body":b,"dummy_chat":dummy_chat,"revamp_dummy":true})
			for i in range(8):
				var names: Array=["Legs","Arms","Torso","Width","Head","Neck","Weight kg","Height (0 = automatic)"]
				var lower:float=30.0 if i==6 else (0.0 if i==7 else 0.6)
				var upper:float=300.0 if i==6 else (3.0 if i==7 else 1.8)
				host._slider(listing,names[i],lower,upper,custom[i],_custom.bind(i))
		"AI":
			var picker:=OptionButton.new();for_name(picker,BODIES)
			picker.select(BODIES.find(body));listing.add_child(picker)
			picker.item_selected.connect(func(i):body=BODIES[i];_category("AI"))
			for role in ["Homer AI","Civilian","Cop","Bandit"]:_item(role+" / "+body,{"kind":"actor","role":role,"body":body})
			host._check(listing,"Autonomous AI",true,func(on):
				if host.sandbox!=null:host.sandbox.ai_enabled=on)
			host._info(listing,"AI uses native physical walking; an optional compatible walk.net enables learned gait.")
		"NPCs":
			var picker:=OptionButton.new();for_name(picker,BODIES);picker.select(BODIES.find(body));listing.add_child(picker)
			picker.item_selected.connect(func(i):body=BODIES[i];_category("NPCs"))
			for role in ["Civilian","Bandit","Cop","SWAT","Criminal","Stealth Criminal","Terrorist","Bomber"]:_item(role+" / "+body,{"kind":"actor","role":"Smart "+role,"body":body})
			host._info(listing,"Smart NPCs: personal traits, physical gestures, incident reports, adaptive movement. Terrorist / Bomber are fictional scenario roles; no explosive construction.")
			host._check(listing,"Living NPC brain",true,func(on):host.sandbox.brain.living.enabled=on)
			host._check(listing,"Experience learning",true,func(on):host.sandbox.brain.living.learning=on)
			host._check(listing,"Ambient conflicts",true,func(on):host.sandbox.brain.living.auto_incidents=on)
			host._button(listing,"Inspect / edit selected NPC",host._living_personality_editor)
		"Fighters":
			if team==0:team=1
			var teams:=OptionButton.new()
			for i in range(1,TEAMS.size()):teams.add_item(TEAMS[i],i)
			teams.select(team-1);listing.add_child(teams)
			teams.item_selected.connect(func(i):choose_team(i+1);_category("Fighters"))
			for role in ["Fighter","Lancer","Swordsman","Sheriff","Archer","Berserk","Ninja"]:_item(role,{"kind":"actor","role":role,"body":"Average"})
			host._info(listing,"Choose different teams to start a physical battle. Autonomous AI must be enabled.")
		"Weapons":
			for pair in [["Sword","Swordsman"],["Lance","Lancer"],["Battle axe","Berserk"],["Axe","Axe"],["Katana","Katana"],["Bat","Bat"],["Knife","Knife"],["Bow","Archer"]]:
				_item(pair[0],{"kind":"melee","name":pair[0],"fighter_role":pair[1]})
			if host.runtime!=null:
				for i in range(host.runtime.weapon_count()):
					var n:String=str(host.runtime.weapon_name(i))
					if n.to_lower() not in ["unarmed","fist","fists"]:_item(n,{"kind":"gun","weapon":i,"name":n})
		"Objects":
			var groups:=OptionButton.new()
			for group in ["Objects","Geometry","Fun & Misc","Accessories","Vehicles"]:groups.add_item(group)
			groups.select(["Objects","Geometry","Fun & Misc","Accessories","Vehicles"].find(object_group));listing.add_child(groups)
			groups.item_selected.connect(func(i):object_group=groups.get_item_text(i);_category("Objects"))
			if object_group=="Vehicles":
				for vehicle in ["Road sedan","Sport coupe","Off-road SUV","Utility wagon","Police cruiser"]:_item(vehicle,{"kind":"prop","name":vehicle})
				return
			if object_group=="Accessories":
				accessories.build(listing)
				return
			if object_group=="Geometry":
				for shape in ["Map block","Ramp","Platform","Wall","Floor","Ceiling","Pillar","Stairs","Doorway","Window wall","Sphere","Cylinder"]:_item(shape,{"kind":"geometry","name":shape})
				return
			if object_group=="Fun & Misc":
				for height in [.5,1.0,2.0]:_item("Fine spike / "+str(height)+" m",{"kind":"geometry","name":"Spike","dimensions":Vector3(.10,height,.10)})
				for size in [0.5,1.0,2.0]:_item("Spike / "+str(size)+" m",{"kind":"geometry","name":"Spike","scale_factor":size})
				_item("Pole",{"kind":"geometry","name":"Cylinder","dimensions":Vector3(0.18,3.0,0.18)})
				for misc_name in ["Mine","Banana peel"]:_item(misc_name,{"kind":"prop","name":misc_name})
				return
			host._button(listing,"+  Object Studio",host.open_creator_studio.bind("object"))
			host._button(listing,"Manage saved objects",_manage_saved.bind("object"))
			for key in host.creator_mods.entries:
				var mod:Dictionary=host.creator_mods.entries[key]
				if mod.type=="object":_item(str(mod.name),{"kind":"prop","name":key})
			for obj in OBJECTS:_item(obj,{"kind":"prop","name":obj})
			for obj in preload("res://scripts/construction_catalog.gd").FURNITURE:_item(obj,{"kind":"prop","name":obj})
			_item("Fire",{"kind":"fire","name":"Fire"})
		"Animals":
			if host.runtime!=null:
				_item("Horse / Original 0.9.3 RDR2",{"kind":"animal","species":-1,"mode":2})
				for i in range(host.runtime.animal_count()):
					var species:String=host.runtime.animal_name(i)
					_item(species+" / Original RDR2 profile",{"kind":"animal","species":i,"mode":2})
			host._button(listing,"Test physical push on last animal",host._sdk_animal_impulse)
			host._button(listing,"Move last animal toward aim",host._sdk_animal_move_last.bind(true))
			host._button(listing,"Stop last animal",host._sdk_animal_move_last.bind(false))
			host._button(listing,"Apply original standing task",host._sdk_animal_restore_stand)
			host._button(listing,"Clear animals",host._sdk_clear_animals)
			host._info(listing,"Full RDR2 native profile only. Local simulation; capsule visuals.")
		"Monsters":
			for kind in ["Mutant Spider","Mutated Homer","Distorted Homer"]:_item(kind,{"kind":"monster","name":kind})
			host._info(listing,"Experimental creatures. Native humanoid mutants; procedural eight-legged spider.")
		"Teams":
			for i in range(TEAMS.size()):
				var button:Button=host._button(listing,("✓ " if team==i else "")+TEAMS[i],_team.bind(i))
				button.add_theme_color_override("font_color",COLORS[i])
			host._button(listing,"Assign selected Homer",_assign)
			host._info(listing,"New Homers inherit this team. Different teams can become rivals or friends; cops pursue bandits.")
func _finish_dark()->void:
	if not dark_mode or not is_instance_valid(panel):return
	DARK.restyle(panel)
	_filter_items(search.text)
func _model_card(parent:Control,key:String,title:String,texture:Texture2D)->Button:
	var button:=Button.new();button.text=title;button.tooltip_text=title;button.toggle_mode=true;button.button_pressed=host.selected_model==key
	button.icon=texture if texture!=null else load("res://assets/ui/editor/homer.svg")
	button.expand_icon=true;button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;button.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
	button.set_meta("spawn_preview",true);button.custom_minimum_size=Vector2(90,152);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;button.pressed.connect(_select_model.bind(key));parent.add_child(button)
	return button
func _preview_path(key:String)->String:
	return host.creator_mods.ROOT+"/"+key+"/preview_v1.png"
func _cached_model_preview(key:String)->Texture2D:
	var path:=_preview_path(key)
	if not FileAccess.file_exists(path):return null
	var image:=Image.load_from_file(path)
	if image==null or image.is_empty() or image.get_width()!=160 or image.get_height()!=192:return null
	if image.get_format()!=Image.FORMAT_RGBA8:image.convert(Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(image)
func _render_model_previews()->void:
	if model_preview_busy or DisplayServer.get_name()=="headless" or not is_instance_valid(host):return
	model_preview_busy=true
	while not model_preview_queue.is_empty() and is_instance_valid(host) and host.is_inside_tree() and category=="Models":
		var key:String=str(model_preview_queue.keys()[0]);var button:Button=model_preview_queue[key];model_preview_queue.erase(key)
		if not is_instance_valid(button) or not host.creator_mods.entries.has(key):continue
		# Defer the import until after the catalog is visible; one isolated thumbnail at a time.
		await host.get_tree().process_frame
		if not is_instance_valid(host) or not host.is_inside_tree() or not is_instance_valid(button) or category!="Models":continue
		var cached:=_cached_model_preview(key)
		if cached!=null:button.icon=cached;continue
		var draft:Dictionary=host.creator_mods.entries[key].duplicate(true)
		var res:Dictionary=host.creator_mods.resources(key)
		if res.is_empty():continue
		var vp:=SubViewport.new();vp.size=Vector2i(160,192);vp.own_world_3d=true;vp.transparent_bg=true;vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;host.add_child(vp)
		var stage:=Node3D.new();vp.add_child(stage)
		var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(0,0,0,0);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=0.75;stage.add_child(env)
		var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-35,-30,0);light.light_energy=1.1;stage.add_child(light)
		var mi:=MeshInstance3D.new();mi.mesh=res.mesh;mi.skin=res.skin;mi.add_to_group("phoria_mod_visual");stage.add_child(mi)
		var skeleton:=Skeleton3D.new();stage.add_child(skeleton);mi.skeleton=mi.get_path_to(skeleton)
		var rotations:Array[Quaternion]=[];rotations.resize(21);rotations.fill(Quaternion.IDENTITY)
		if not draft.get("idle",{}).is_empty():rotations=host.creator_mods.Author.idle_rotations(draft.idle,0.0)
		var positions:Array[Vector3]=host.creator_mods.Author.positions(draft.bones,rotations,host.creator_mods.v(draft.bones[0]))
		for i in range(21):
			skeleton.add_bone(host.creator_mods.NAMES[i]);skeleton.set_bone_rest(i,Transform3D(Basis.IDENTITY,host.creator_mods.v(draft.bones[i])));skeleton.set_bone_pose_position(i,positions[i]);skeleton.set_bone_pose_rotation(i,rotations[i])
		skeleton.force_update_all_bone_transforms()
		var bounds:AABB=res.bounds;var center:Vector3=bounds.get_center()
		var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=maxf(bounds.size.y*1.18,maxf(bounds.size.x,bounds.size.z)*1.45);stage.add_child(camera);camera.position=center+Vector3(0.18,0.10,3.0);camera.look_at(center);camera.current=true
		vp.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_instance_valid(vp):break
		var image:Image=vp.get_texture().get_image();vp.queue_free()
		if not is_instance_valid(host) or not host.creator_mods.entries.has(key):continue
		if image==null or image.is_empty() or host.creator_mods.entries[key]!=draft:continue
		if image.get_format()!=Image.FORMAT_RGBA8:image.convert(Image.FORMAT_RGBA8)
		image.save_png(_preview_path(key))
		var texture:=ImageTexture.create_from_image(image)
		if is_instance_valid(button):button.icon=texture
		# A category refresh may have replaced the original card during rendering.
		var replacement:Variant=model_preview_queue.get(key)
		if is_instance_valid(replacement):replacement.icon=texture;model_preview_queue.erase(key)
	model_preview_busy=false
func _manage_saved(kind:String)->void:
	host.open_creator_studio(kind)
	if is_instance_valid(host.creator_studio) and host.creator_studio.kind==kind:host.creator_studio.show_catalog()
func _select_model(model:String)->void:
	host.select_character_model(model);_category("Models")
func for_name(picker:OptionButton,names:Array)->void:
	for name in names:picker.add_item(name)
func _custom(value:float,index:int)->void:custom[index]=value
func _team(value:int)->void:choose_team(value);_category("Teams")
func _assign()->void:
	if host.agents.has(host.selected):
		host.agents[host.selected]["team"]=team
		if host.sandbox!=null:host.sandbox.brain.relationships.clear()
		host._apply_body_palette(host.selected)
func _item(name:String,data:Dictionary)->void:
	var parent:Control=listing
	if expanded or catalog_skin:
		if not is_instance_valid(item_grid):
			item_grid=GridContainer.new();item_grid.columns=(3 if host.ui_root.size.x>=1050 else 2) if expanded else 2;item_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;listing.add_child(item_grid)
		parent=item_grid
	var b:=Button.new();b.text=name;b.set_meta("spawn_preview",true);b.custom_minimum_size.y=(100 if dark_mode else 80) if expanded else (74 if catalog_skin else 58)
	var art:String="homer" if data["kind"] in ["actor","monster"] else ("gun" if data["kind"]=="gun" else ("sphere" if "ball" in name.to_lower() else ("ramp" if name=="Ramp" else "box")))
	if data["kind"]=="prop":
		if name in ["Crate","Barrel","Taxi","Police cruiser"]:art={"Crate":"crate","Barrel":"barrel","Taxi":"taxi","Police cruiser":"taxi"}[name]
		elif name in ["Traffic barrel","Pillar","Turbine housing","Jet nozzle","Servo housing"]:art="cylinder"
		elif name in ["Wood plank","Concrete slab","Steel beam"]:art="platform"
		elif name=="Turret mount":art="sandbox_turret"
	b.icon=load("res://assets/ui/editor/"+art+".svg");b.expand_icon=true;b.focus_mode=Control.FOCUS_NONE
	if expanded or catalog_skin:
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP;b.alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width",70 if dark_mode else 48);b.custom_minimum_size.x=104;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;b.tooltip_text=name
		if expanded:b.pressed.connect(_queue_click.bind(data))
	parent.add_child(b);items.append({"button":b,"data":data});_queue_icon(b,data,name)
func _queue_click(data:Dictionary)->void:
	if not expanded or host.runtime==null or host.cam==null or host.render_view==null:return
	if host.lan!=null and host.lan.is_client() and not host.lan.can_edit_world():host._set_status("This room does not allow sandbox tools");return
	if pending_clicks.size()>=8:return
	var center:=Vector2(host.render_view.size)*0.5
	var item:=data.duplicate(true);item["team"]=team;item["custom"]=custom.duplicate()
	pending_clicks.append({"item":item,"origin":host.cam.project_ray_origin(center),"direction":host.cam.project_ray_normal(center)})
func _aim_spawn_point(item:Dictionary,origin:Vector3,direction:Vector3)->Vector3:
	var space:PhysicsDirectSpaceState3D=host.get_world_3d().direct_space_state
	var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin+direction*100.0))
	if not hit.is_empty() and hit["normal"].y>0.35:return hit["position"]
	var at:Vector3=origin+direction*5.0
	if not hit.is_empty():
		var clearance:float=0.75
		if item["kind"]=="prop":
			var size:Vector3=host._catalog_prop_size(str(item.get("name","")));clearance=maxf(size.x,size.z)*0.5+0.15
		at=hit["position"]+hit["normal"]*clearance
	var floor:=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.2,at-Vector3.UP*100.0))
	if not floor.is_empty() and floor["normal"].y>0.35:return floor["position"]
	return at
func _spawn_item(item:Dictionary,at:Vector3,orientation:Basis=Basis.IDENTITY)->void:
	if host.lan!=null and host.lan.is_client():
		host.lan.request_spawn(item,at,orientation);return
	var before:int=host.props.size()
	var old_model:String=host.selected_model
	if item.has("model"):host.select_character_model(str(item.model))
	match item["kind"]:
		"geometry":
			var geometry:RigidBody3D=host.map_maker.spawn_geometry(str(item.name),at)
			if is_instance_valid(geometry):
				geometry.set_meta("playroom_placed",true)
				var dims:Vector3=item.get("dimensions",geometry.get_meta("half",Vector3.ONE*0.5)*2.0*float(item.get("scale_factor",1.0)))
				host.map_maker._resize(geometry,dims)
				geometry.global_position=at+Vector3.UP*(dims.y*0.5+0.02)
				host.box_cache_count=-1
		"actor":
			var id:int=host.sandbox.spawn(item["role"],at,item["body"],item["team"],item["custom"])
			if id>=0 and item.get("revamp_dummy",false):
				host.agents[id]["revamp_dummy"]=true
				if item.get("animated_npc",false):
					host.agents[id]["animated_npc"]=true
					host.agents[id]["animated_ai"]=item.get("animated_ai",true)
				host.agents[id]["dummy_chat"]=item.get("dummy_chat",false)
				if host.agents[id].has("brain_label"):
					host.agents[id]["brain_label"].queue_free();host.agents[id].erase("brain_label")
				for other in host.sandbox.brains:
					if other!=id and host.agents.get(other,{}).get("revamp_dummy",false):
						host.sandbox.brains[other]["ambient_at"]=0.0
			if id>=0 and not orientation.is_equal_approx(Basis.IDENTITY):
				var f:PackedFloat32Array=host.runtime.part_frames(id)
				if f.size()==147:
					var pivot:Vector3=host.recovery._p(f,0);var q:Quaternion=(host.ZUP.inverse()*orientation.get_rotation_quaternion()*host.ZUP).normalized()
					var lowest:float=INF;var rig:Array=host.agents[id].rig
					for i in range(21):
						var rot:Quaternion=(q*host.recovery._q(f,i)).normalized()
						var p:Vector3=pivot+q*(host.recovery._p(f,i)-pivot)
						lowest=minf(lowest,p.z-float(rig[i].radius)-absf((rot*Vector3.UP).z)*float(rig[i].half))
						host.recovery._write(f,i,p,rot)
					for i in range(21):f[i*7+2]+=at.y+0.02-lowest
					host.runtime.handoff(id,host.recovery._state_array(f,PackedFloat32Array(),0.0))
					host.runtime.task(id,"balance")
		"monster":host.monsters.spawn(item["name"],at)
		"animal":host._sdk_spawn_animal(int(item["species"]),int(item["mode"]),at,orientation.get_euler().y)
		"melee":
			host.sandbox.spawn_melee_pickup(str(item.fighter_role),at)
		"gun":
			host._spawn_weapon(int(item["weapon"]),at)
			if host.props.size()>before:
				var gun:RigidBody3D=host.props.back()
				for id in host.agents:
					if host.sandbox._alive(id) and host.sandbox.roles.has(id) and int(host.agents[id].get("team",0))>0 and host.runtime.center(id).distance_to(at)<1.1:
						host.sandbox.role_weapon[id]=int(item.weapon);host.sandbox.equip_pickup(id,gun);break
		"prop":host._spawn_prop(item["name"],at)
		"fire":
			if host.fire_system!=null:host.fire_system.add(at)
	if item.has("model"):host.select_character_model(old_model)
	if host.props.size()>before and not orientation.is_equal_approx(Basis.IDENTITY):
		var p:RigidBody3D=host.props.back();var half:Vector3=p.get_meta("half",Vector3.ONE*0.5)
		var support:float=absf(orientation.x.y)*half.x+absf(orientation.y.y)*half.y+absf(orientation.z.y)*half.z
		p.global_basis=orientation;p.global_position=at+Vector3.UP*(support+0.02)
func _pick(pos:Vector2)->Dictionary:
	if host.session_mode==3 and host.animator!=null and host.animator.workspace!=null:
		var item:Dictionary=host.animator.workspace.pick_spawn_item(pos)
		if not item.is_empty():return item
	if panel==null or not panel.is_visible_in_tree():return {}
	for item in items:
		var b:Button=item["button"]
		if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			# Scroll clipping: a scrolled-away item must not capture touches on other UI.
			var ancestor:Node=b.get_parent()
			while ancestor!=null:
				if ancestor is ScrollContainer and not ancestor.get_global_rect().has_point(pos):return {}
				ancestor=ancestor.get_parent()
			return item["data"].duplicate(true)
	return {}
func input(event:InputEvent)->bool:
	if expanded or host.runtime==null or dropped:return false
	if host.session_mode==3 and host.animator!=null and (host.animator.playing or host.animator.recording):
		if finger!=-2:cancel()
		return false
	if event is InputEventScreenTouch:
		if event.pressed and finger==-2:
			var item:=_pick(event.position)
			if not item.is_empty():_start(item,event.position,event.index);return true
		elif not event.pressed and finger==event.index:
			screen=event.position
			if event.canceled:cancel()
			else:dropped=true
			return true
	elif event is InputEventScreenDrag and finger==event.index:
		screen=event.position;return true
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=-1:
		if event.pressed and finger==-2:
			var item:=_pick(event.position)
			if not item.is_empty():_start(item,event.position,-1);return true
		elif not event.pressed and finger==-1:screen=event.position;dropped=true;return true
	elif event is InputEventMouseMotion and finger==-1:screen=event.position;return true
	return false
func _start(item:Dictionary,pos:Vector2,id:int)->void:
	choice=item;choice["team"]=team;choice["custom"]=custom.duplicate();screen=pos;finger=id;dropped=false;valid=false
	host._end_pointer()
	preview=Node3D.new();host.add_child(preview);preview.hide()
	if item["kind"]=="actor":
		var floor_y:=INF
		var root_pos:Array=host.rig[0]["frame"]["pos"]
		for p in host.rig:
			var a:Array=p["frame"]["pos"];floor_y=minf(floor_y,float(a[2])-float(p["radius"])-float(p["half"]))
		for p in host.rig:
			var a:Array=p["frame"]["pos"];var r:Array=p["frame"]["rot"]
			var mesh:Mesh
			if p.get("boxed")!=null:
				var b:=BoxMesh.new();var h:Array=p["boxed"];b.size=Vector3(h[0],h[1],h[2])*2;mesh=b
			else:
				var c:=CapsuleMesh.new();c.radius=float(p["radius"]);c.height=2*(float(p["half"])+c.radius);c.radial_segments=10;c.rings=5;mesh=c
			var part:=_mesh(mesh,Vector3(float(a[0])-float(root_pos[0]),float(a[2])-floor_y,-(float(a[1])-float(root_pos[1]))))
			part.quaternion=host.ZUP*Quaternion(r[0],r[1],r[2],r[3])
	else:
		var size:Vector3=host._catalog_prop_size(str(item.get("name",""))) if item["kind"]=="prop" else (Vector3(host.fire_system.radius*2.0,0.45,host.fire_system.radius*2.0) if item["kind"]=="fire" and host.fire_system!=null else Vector3(0.12,0.12,0.46))
		if item.kind=="geometry":
			size=preload("res://scripts/construction_catalog.gd").dimensions(str(item.name))
			match str(item.name):
				"Ramp":size=Vector3(3,.35,4)
				"Platform":size=Vector3(4,.35,4)
				"Spike":size=item.get("dimensions",Vector3(.6,1,.6)*float(item.get("scale_factor",1)))
				"Range target":size=Vector3(.7,1.2,.15)
		var shape:Mesh
		if item.get("name","")=="Spike":
			var cone:=CylinderMesh.new();cone.top_radius=0;cone.bottom_radius=size.x*.5;cone.height=size.y;shape=cone
		elif str(item.get("name","")) in ["Ball","Small ball","Large ball","Wrecking ball"]:
			var sphere:=SphereMesh.new();sphere.radius=size.x*0.5;sphere.height=size.y;shape=sphere
		elif str(item.get("name","")) in ["Barrel","Traffic barrel","Fire","Tire","Steering wheel prop","Turbine housing","Jet nozzle"]:
			var cylinder:=CylinderMesh.new();cylinder.top_radius=size.x*0.5;cylinder.bottom_radius=size.x*0.5;cylinder.height=size.y;shape=cylinder
		else:
			var b:=BoxMesh.new();b.size=size;shape=b
		_mesh(shape,Vector3.UP*size.y*0.5)
func _mesh(mesh:Mesh,pos:Vector3)->MeshInstance3D:
	var node:=MeshInstance3D.new();node.mesh=mesh;node.position=pos;node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_to_group("placement_preview");preview.add_child(node);return node
func tick()->void:
	if not pending_clicks.is_empty():
		var request:Dictionary=pending_clicks.pop_front()
		_spawn_item(request["item"],_aim_spawn_point(request["item"],request["origin"],request["direction"]))
	if finger==-2:return
	valid=false
	if host._inside_view(screen):
		var vp:Vector2=host._view_point(screen)
		var origin:Vector3=host.cam.project_ray_origin(vp)
		var direction:Vector3=host.cam.project_ray_normal(vp)
		var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin+direction*100.0))
		if not hit.is_empty() and hit["normal"].y>0.35:
			point=hit["position"];valid=true
		if choice.get("kind","") in ["gun","melee"]:
			var best:float=origin.distance_to(hit.position) if not hit.is_empty() else 100.0
			for actor in host.agents:
				if not host.sandbox._alive(actor) or int(host.agents[actor].get("team",0))==0:continue
				var r:PackedFloat32Array=host.runtime.ray_pick(actor,origin,origin+direction*100.0)
				if r.size()!=4:continue
				var q:=Vector3(r[1],r[2],r[3])
				if origin.distance_to(q)<best:best=origin.distance_to(q);point=host.runtime.center(actor);valid=true

	if is_instance_valid(preview):
		preview.visible=valid
		if valid:preview.global_position=point
	if dropped:
		var item:Dictionary=choice.duplicate(true);var at:=point;var spawn:=valid
		var orientation:Basis=preview.global_basis if is_instance_valid(preview) else Basis.IDENTITY
		cancel()
		if spawn:
			_spawn_item(item,at,orientation)
			if host.session_mode==3 and host.animator!=null:host.animator.workspace.spawn_completed()
func cancel()->void:
	finger=-2;dropped=false;choice={};valid=false;pending_clicks.clear()
	if is_instance_valid(preview):preview.queue_free()
	preview=null

func _queue_icon(button:Button,data:Dictionary,label_text:String)->void:
	if data.kind=="actor":
		var path:String="res://assets/skins/preview_"+("fred" if dark_mode else host.selected_model.to_lower())+".png"
		if ResourceLoader.exists(path):button.icon=Profiles.texture(path);return
	var key:String=JSON.stringify(data)
	if icon_cache.has(key):button.icon=icon_cache[key];return
	icon_queue.append([weakref(button),data.duplicate(true),key,label_text])
	if not icon_busy:_render_icons.call_deferred()
func _render_icons()->void:
	if DisplayServer.get_name()=="headless":icon_queue.clear();return
	if icon_busy:return
	icon_busy=true
	while not icon_queue.is_empty() and is_instance_valid(host):
		var entry:Array=icon_queue.pop_front()
		var b:Button=entry[0].get_ref()
		if not is_instance_valid(b):continue
		var item:Dictionary=entry[1];var key:String=entry[2]
		var path:String="user://catalog_thumbnails_v65/"+key.sha256_text()+".png"
		if FileAccess.file_exists(path):
			var cached:=Image.load_from_file(path)
			if not cached.is_empty():icon_cache[key]=ImageTexture.create_from_image(cached);b.icon=icon_cache[key];continue
		var vp:=SubViewport.new();vp.size=Vector2i(128,128);vp.own_world_3d=true;vp.transparent_bg=true;vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;host.add_child(vp)
		var root:=Node3D.new();vp.add_child(root)
		var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=0.65;root.add_child(env)
		var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-40,-45,0);light.light_energy=1.1;root.add_child(light)
		var size:=Vector3.ONE
		if item.kind=="gun":
			var gun:=preload("res://scripts/floating_weapon.gd").new();root.add_child(gun);gun.set_model(str(item.name));size=Vector3.ONE*0.9
		elif item.kind=="prop" and str(item.name) in ["Road sedan","Sport coupe","Off-road SUV","Utility wagon","Police cruiser","Taxi"]:
			var model:Node3D=preload("res://assets/taxi.glb").instantiate();root.add_child(model);model.transform=Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-PI/2.0),Vector3(0,-.72,0))
			var paint:=StandardMaterial3D.new();paint.albedo_color=Color("#427cab") if str(item.name)=="Road sedan" else Color("#a83829") if str(item.name)=="Sport coupe" else Color("#546d40");paint.metallic=.45;paint.roughness=.32
			for n in model.find_children("*","MeshInstance3D",true,false):
				var nm:String=str(n.name).to_lower()
				if "taxibeacon" in nm or "numberplate" in nm or "badge" in nm:n.hide()
				if "bodymat" in nm:n.material_override=paint
			size=Vector3(1.85,1.5,5)
		elif item.kind=="prop" and host.creator_mods.entries.has(str(item.name)):
			var res:Dictionary=host.creator_mods.resources(str(item.name))
			if not res.is_empty():
				var mesh:=MeshInstance3D.new();mesh.mesh=res.mesh;mesh.add_to_group("phoria_mod_visual");root.add_child(mesh);mesh.position=-res.bounds.get_center();size=res.bounds.size
		else:
			size=host._catalog_prop_size(str(item.get("name","Block"))) if item.kind=="prop" else Vector3.ONE*0.7
			var shape:Mesh
			var name:String=str(item.get("name",""))
			if "ball" in name.to_lower():
				var m:=SphereMesh.new();m.radius=size.x*.5;m.height=size.y;shape=m
			elif name in ["Barrel","Traffic barrel","Tire","Pillar","Turbine housing","Jet nozzle"]:
				var m:=CylinderMesh.new();m.top_radius=size.x*.5;m.bottom_radius=size.x*.5;m.height=size.y;shape=m
			else:
				var m:=BoxMesh.new();m.size=size;shape=m
			var mi:=MeshInstance3D.new();mi.mesh=shape;var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#7f9ec0") if item.kind=="prop" else Color("#ec8954");mat.roughness=0.85;mi.material_override=mat;root.add_child(mi)
		var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=maxf(.3,size.length()*1.2);root.add_child(cam);cam.position=Vector3(3,2,4)*maxf(0.5,size.length());cam.look_at(Vector3.ZERO);cam.current=true
		vp.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_instance_valid(vp):break
		var img:=vp.get_texture().get_image();vp.queue_free()
		if img.is_empty():continue
		img.convert(Image.FORMAT_RGBA8);DirAccess.make_dir_recursive_absolute("user://catalog_thumbnails_v65");img.save_png(path)
		icon_cache[key]=ImageTexture.create_from_image(img)
		if is_instance_valid(b):b.icon=icon_cache[key]
	icon_busy=false
