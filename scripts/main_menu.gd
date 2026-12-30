extends CanvasLayer
## Frontend controller. Gameplay world and existing UI are suspended behind this layer.
const Exchange=preload("res://scripts/map_exchange.gd")
const Editor=preload("res://scripts/dedicated_editor.gd")
var editor
const MenuFred=preload("res://scripts/menu_homer.gd")
const MAPS:Array[String]=["Room","Empty","Showcase plaza","Industrial yard","Tower and stairs","Large city block","Training campus","Metro district XL","Freight terminal XL","Adventure campus XL","Stairs","High ledge","Low wall","Railing","Street","Wall","Ledge","Obstacle course","Ramp","Delirium Skate District","Skate park geometry","Sky towers XL","Mega ramps XL","Ramp complex XL","Living City XXL","Radical Skate Park XL","Construct Complex XL","Canal Works XL"]+preload("res://scripts/playroom_maps.gd").NAMES+["Morning Vale","Sunbreak Ridge"]
const AWARENESS_RANGES={"air_upright": [0.35, 0.95], "air_max_impact": [3.0, 15.0], "air_max_spin": [1.0, 9.0], "air_pose_strength": [0.1, 1.0], "air_blend_time": [0.08, 0.7], "prediction": [0.2, 1.3], "brace_range": [0.35, 1.4], "compact_reach": [0.18, 0.43], "compact_spacing": [0.045, 0.15], "low_curl": [0.0, 0.5], "protect_time": [0.08, 0.4], "observe_time": [0.2, 1.2], "protect_speed": [0.4, 4.0], "look_hold": [0.0, 1.5], "attention_duration": [0.3, 2.5], "attention_cooldown": [1.0, 10.0], "arm_response_weight": [0.15, 0.85], "torso_response_weight": [0.0, 0.55], "arm_response_blend": [0.05, 0.5], "arm_release_time": [0.1, 0.6], "look_down": [0.0, 0.7], "support_margin": [0.1, 0.5], "restore_delay": [3.0, 8.0], "airborne_balance_delay": [2.0, 5.0], "look_speed": [0.1, 1.5], "grab_reach": [0.4, 1.1], "grab_strength": [80.0, 1000.0], "pedal_radius": [0.08, 0.5], "pedal_speed": [1.0, 12.0], "pedal_stiffness": [3.0, 16.0]}
var host
var settings
var root:Control
var panel:VBoxContainer
var content:VBoxContainer
var tabs:HFlowContainer
var brand:Control
var wordmark:TextureRect
var wordmark_home:Vector2
var icon:TextureRect
var icon_home:Vector2
var hero_view:SubViewport
var hero_image:TextureRect
var hero
var overlay:ColorRect
var overlay_stack:VBoxContainer
var mode:OptionButton
var selected_label:Label
var resume_button:Button
var launch_button:Button
var active_tab:String="Maps"
var lan_status:Label
var lan_name:LineEdit
var lan_address:LineEdit
var lan_port:SpinBox
var lan_results:VBoxContainer
var lan_list_stamp:=""
var internet_results:VBoxContainer
var internet_status:Label
var internet_url:LineEdit
var internet_public:CheckBox
var internet_filter:LineEdit
var internet_stamp:=""
var lan_launching:=false
var settings_category_buttons:Dictionary={}
var graphics_page:String="Lighting"
var mods_panel
var settings_scroll:ScrollContainer
var settings_rows:VBoxContainer
var cards:Dictionary={}
var menu_buttons:Dictionary={}
var launch_map:String="Room"
var launch_mode:int=0
var addon_modes:Dictionary={}
var animation_launch_path:String=""
var animation_export:String=""
var launched:bool=false
var busy:bool=false
var elapsed:float=0.0
var intro_done:bool=false
var ui_theme:Theme
var dark_catalog_theme:Theme
var catalog_backdrop:ColorRect
var catalog_dark:bool=false
var save_pending:bool=false
var save_clock:float=0.0
var previous_running:bool=true
var froze_props:Dictionary={}
const INK=Color(0.15,0.19,0.23)
const ACCENT=Color(0.48,0.74,0.96)
func setup(studio,config)->void:
	host=studio;settings=config;layer=100
	launch_map=str(settings.values.map);if_not_map()
	launch_mode=clampi(int(settings.values.mode),0,6)
	if launch_mode==1:launch_mode=5
	ui_theme=_theme()
	root=Control.new();root.theme=ui_theme;add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg:=ColorRect.new();bg.name="Background";bg.color=settings.background();root.add_child(bg);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left:=Control.new();root.add_child(left);left.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);left.anchor_right=0.47;left.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hero_view=SubViewport.new();hero_view.own_world_3d=true;hero_view.size=Vector2i(512,536);hero_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(hero_view)
	hero=MenuFred.new();hero_view.add_child(hero)
	hero.setup(settings,host.menu_runtime,host.rig,host.fred_skin)
	hero_image=TextureRect.new();hero_image.texture=hero_view.get_texture();hero_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;hero_image.stretch_mode=TextureRect.STRETCH_SCALE;root.add_child(hero_image);root.move_child(hero_image,1)
	hero_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hero_image.mouse_filter=Control.MOUSE_FILTER_IGNORE;settings.apply_filter(hero_image)
	GlassUI.capture(root,hero_image)
	var hit_zone:=Control.new();left.add_child(hit_zone);hit_zone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hit_zone.anchor_top=0.26;hit_zone.anchor_bottom=0.95;hit_zone.mouse_filter=Control.MOUSE_FILTER_STOP
	hit_zone.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;hit_zone.gui_input.connect(_hero_input.bind(hit_zone));hero_image.resized.connect(_resize_homer)
	brand=Control.new();left.add_child(brand);brand.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE);brand.offset_left=24;brand.offset_right=-15;brand.offset_top=38;brand.offset_bottom=186;brand.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var row:=HBoxContainer.new();row.alignment=BoxContainer.ALIGNMENT_CENTER;row.add_theme_constant_override("separation",8);brand.add_child(row);row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var icon_slot:=Control.new();icon_slot.custom_minimum_size=Vector2(100,125);row.add_child(icon_slot)
	icon=TextureRect.new();icon.texture=preload("res://assets/ui/phoria-emblem.png");icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;icon_slot.add_child(icon);icon.size=Vector2(100,125);icon.position=Vector2.ZERO;icon_home=icon.position
	_add_brand_shadow(icon,preload("res://assets/ui/phoria-emblem-shadow.png"))
	var words:=VBoxContainer.new();words.alignment=BoxContainer.ALIGNMENT_CENTER;row.add_child(words)
	var logo:=TextureRect.new();logo.texture=preload("res://assets/ui/phoria-wordmark.png");logo.custom_minimum_size=Vector2(365,133);logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;var word_slot:=Control.new();word_slot.custom_minimum_size=Vector2(365,133);words.add_child(word_slot);word_slot.add_child(logo);logo.size=word_slot.custom_minimum_size;wordmark=logo;wordmark_home=logo.position
	_add_brand_shadow(wordmark,preload("res://assets/ui/phoria-wordmark-shadow.png"))
	var hint:=Label.new();hint.text="Tap Fred to push" if hero.native_available() else "Native physics unavailable";hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;hint.add_theme_color_override("font_color",Color(0.40,0.45,0.51));left.add_child(hint);hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);hint.offset_top=-36;hint.offset_bottom=-12
	panel=VBoxContainer.new();panel.add_theme_constant_override("separation",12);root.add_child(panel);panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);panel.anchor_left=0.49;panel.offset_left=0;panel.offset_right=-32;panel.offset_top=46;panel.offset_bottom=-30
	_build_catalog_skin()
	tabs=HFlowContainer.new();tabs.add_theme_constant_override("h_separation",4);tabs.add_theme_constant_override("v_separation",4);panel.add_child(tabs)
	for name in ["Maps","Animator","Multiplayer","Workshop","Settings","Credits","Updates"]:
		var button:=_button(tabs,name.to_upper(),_switch_tab.bind(name));button.toggle_mode=true;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;menu_buttons[name]=button
	var line:=HSeparator.new();panel.add_child(line)
	content=VBoxContainer.new();content.size_flags_vertical=Control.SIZE_EXPAND_FILL;content.add_theme_constant_override("separation",10);panel.add_child(content)
	_build_overlay();editor=Editor.new();host.add_child(editor);editor.setup(host,self);_switch_tab("Maps");show_menu(true)
	root.resized.connect(_responsive);_responsive();_resize_homer()
func _add_brand_shadow(art:TextureRect,texture:Texture2D)->void:
	# Child inherits the existing entrance position, visibility and alpha.
	var shadow:=TextureRect.new();shadow.name="SoftBrandShadow";shadow.texture=texture
	shadow.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;shadow.stretch_mode=art.stretch_mode
	shadow.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;shadow.mouse_filter=Control.MOUSE_FILTER_IGNORE
	shadow.show_behind_parent=true;art.add_child(shadow)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shadow.offset_top=3.0;shadow.offset_bottom=3.0;shadow.self_modulate.a=.25
func if_not_map()->void:
	if launch_map not in MAPS and not (launch_map.begins_with("Custom: ") and FileAccess.file_exists("user://maps/"+launch_map.trim_prefix("Custom: ")+".dmap.json")):launch_map="Room"
func _style(c:Color,selected:bool=false)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=Color(0.78,0.90,1.0,0.68) if selected else Color(1,1,1,0.65);s.set_corner_radius_all(7);s.set_border_width_all(1);s.border_color=Color(0.75,0.84,0.91,0.96);s.set_meta("glass_blur",16.0)
	if selected:s.border_color=ACCENT;s.set_border_width_all(3)
	s.content_margin_left=10;s.content_margin_right=10;s.content_margin_top=8;s.content_margin_bottom=8
	s.shadow_color=Color(0.13,0.18,0.27,0.14);s.shadow_size=3;s.shadow_offset=Vector2(0,2)
	return s
func _theme()->Theme:
	var t:=Theme.new();t.default_font_size=18
	for cls in ["Label","Button","OptionButton","CheckButton","TabContainer","LineEdit"]:
		for key in ["font_color","font_hover_color","font_pressed_color","font_selected_color","font_focus_color"]:t.set_color(key,cls,INK)
		t.set_color("font_disabled_color",cls,Color(0.49,0.52,0.56))
	for cls in ["Button","OptionButton","CheckButton"]:
		t.set_stylebox("normal",cls,_style(Color(0.93,0.95,0.97)));t.set_stylebox("hover",cls,_style(Color(0.89,0.94,1.0)));t.set_stylebox("pressed",cls,_style(Color(0.82,0.91,1.0),true));t.set_stylebox("hover_pressed",cls,_style(Color(0.82,0.91,1.0),true));t.set_stylebox("focus",cls,StyleBoxEmpty.new());t.set_stylebox("disabled",cls,_style(Color(0.86,0.88,0.90)))
	t.set_stylebox("panel","TabContainer",_style(Color(0.95,0.96,0.98)))
	for name in ["tab_selected","tab_hovered","tab_unselected","tab_disabled"]:t.set_stylebox(name,"TabContainer",_style(Color(0.83,0.91,1.0) if name=="tab_selected" else Color(0.91,0.93,0.95)))
	t.set_stylebox("slider","HSlider",_style(Color(0.80,0.84,0.89)));t.set_stylebox("grabber_area","HSlider",_style(ACCENT,true));t.set_stylebox("grabber_area_highlight","HSlider",_style(ACCENT,true))
	return t
func _build_catalog_skin()->void:
	# Same original panel, anchors, spacing, cards and actions. Only skin changes.
	dark_catalog_theme=ui_theme.duplicate(true) as Theme
	for cls in ["Label","Button","OptionButton","CheckButton","TabContainer","LineEdit","MenuButton","PopupMenu","CheckBox"]:
		for key in ["font_color","font_hover_color","font_pressed_color","font_selected_color","font_focus_color","font_unselected_color"]:
			dark_catalog_theme.set_color(key,cls,Color(0.96,0.96,0.96))
		dark_catalog_theme.set_color("font_disabled_color",cls,Color(0.55,0.55,0.57))
	for cls in ["Button","OptionButton","CheckButton","TabContainer","HSlider","LineEdit","MenuButton","PopupMenu","CheckBox","PanelContainer","Panel"]:
		var keys:Array=dark_catalog_theme.get_stylebox_list(cls)
		if cls in ["LineEdit","MenuButton"]:keys=["normal","hover","pressed","focus","read_only","disabled"]
		elif cls in ["PopupMenu","PanelContainer","Panel"]:keys=["panel","hover"]
		elif cls=="CheckBox":keys=["normal","hover","pressed","hover_pressed","disabled"]
		for key in keys:
			var original:StyleBox=dark_catalog_theme.get_stylebox(key,cls)
			if original is StyleBoxEmpty:continue
			var style:StyleBoxFlat=original.duplicate() as StyleBoxFlat if original is StyleBoxFlat else StyleBoxFlat.new()
			if style.has_meta("glass_blur"):style.remove_meta("glass_blur")
			style.set_corner_radius_all(1);style.shadow_size=0
			style.bg_color=Color(0.14,0.14,0.16,0.62)
			if key in ["pressed","hover_pressed","tab_selected","grabber_area","grabber_area_highlight"]:style.bg_color=Color(0.40,0.43,0.46,0.72)
			elif key in ["hover","tab_hovered"]:style.bg_color=Color(0.28,0.28,0.30,0.70)
			style.border_color=Color(0.8,0.8,0.82,0.25)
			dark_catalog_theme.set_stylebox(key,cls,style)
	catalog_backdrop=ColorRect.new();catalog_backdrop.name="ExperimentalCatalogGradient";catalog_backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(catalog_backdrop);root.move_child(catalog_backdrop,panel.get_index())
	catalog_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);catalog_backdrop.anchor_left=0.42
	var material:=ShaderMaterial.new();material.shader=preload("res://assets/ui/experimental_exact/frontend_catalog.gdshader");material.set_shader_parameter("scene_source",hero_view.get_texture());catalog_backdrop.material=material
	_apply_catalog_skin()
func _refresh_catalog_glass(node:Node)->void:
	# The experimental panel has one background shader, not overlapping blur per card.
	if node is Control:
		var glass:Node=node.get_node_or_null("FrostedBackdrop")
		if is_instance_valid(glass):glass.visible=not catalog_dark and GlassUI.enabled
		elif not catalog_dark and (node is Button or node is PanelContainer or node is Panel or node is TabContainer or node is LineEdit):GlassUI._attach(node)
	for child in node.get_children():_refresh_catalog_glass(child)
var catalog_skin_stamp:int=-1
func _apply_catalog_skin(force:bool=false)->void:
	if not is_instance_valid(catalog_backdrop):return
	var dark:bool=bool(settings.values.get("experimental_ui",false))
	var stamp:int=int(dark)*2+int(GlassUI.enabled)
	if not force and stamp==catalog_skin_stamp:return
	catalog_skin_stamp=stamp;catalog_dark=dark
	panel.theme=dark_catalog_theme if catalog_dark else null
	catalog_backdrop.visible=catalog_dark
	catalog_backdrop.material.set_shader_parameter("blur_enabled",GlassUI.enabled)
	_refresh_catalog_glass(panel)
	_refresh_catalog_glass.call_deferred(panel)
func _button(parent:Control,title:String,action:Callable)->Button:
	var b:=Button.new();b.text=title;b.custom_minimum_size.y=42;b.focus_mode=Control.FOCUS_NONE;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;parent.add_child(b);b.pressed.connect(action);return b
func _label(parent:Control,title:String,sz:int=18)->Label:
	var l:=Label.new();l.text=title;l.add_theme_font_size_override("font_size",sz);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(l);return l
func _scroll(parent:Control)->VBoxContainer:
	var sc:=ScrollContainer.new();sc.size_flags_vertical=Control.SIZE_EXPAND_FILL;sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;sc.scroll_deadzone=12;parent.add_child(sc)
	var v:=VBoxContainer.new();v.size_flags_horizontal=Control.SIZE_EXPAND_FILL;v.add_theme_constant_override("separation",10);sc.add_child(v);return v
var workshop
func _workshop()->void:
	if host.lan==null:_label(content,"Multiplayer runtime unavailable");return
	if not is_instance_valid(workshop):
		workshop=preload("res://scripts/workshop_panel.gd").new();add_child(workshop);workshop.setup(self)
	workshop.build(content)
func _switch_tab(tab:String)->void:
	active_tab=tab
	for key in menu_buttons:menu_buttons[key].set_pressed_no_signal(key==tab)
	for child in content.get_children():content.remove_child(child);child.queue_free()
	match tab:
		"Maps":_maps()
		"Animator":_animation_gallery()
		"Multiplayer":_servers()
		"Workshop":_workshop()
		"Settings":_settings()
		"Credits":_credits()
		"Updates":_updates()
	_apply_catalog_skin(true)
func _maps()->void:
	mode=OptionButton.new();mode.custom_minimum_size.y=44;content.add_child(mode)
	for i in range(host.SESSION_NAMES.size()):
		if i!=1:mode.add_item(host.SESSION_NAMES[i].to_upper(),i)
	addon_modes.clear()
	for addon_id in host.phoria_addons.live:
		var api=host.phoria_addons.live[addon_id].api
		for title in api.gamemodes:
			var mode_id:int=100+addon_modes.size()
			addon_modes[mode_id]=api.gamemodes[title];mode.add_item(title,mode_id)
	if mode.get_item_index(launch_mode)<0:launch_mode=0
	mode.select(mode.get_item_index(launch_mode));mode.item_selected.connect(func(i):launch_mode=mode.get_item_id(i);settings.values.mode=launch_mode if launch_mode<100 else 0;settings.save())
	var holder:=_scroll(content);var grid:=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",11);grid.add_theme_constant_override("v_separation",11);holder.add_child(grid);cards.clear()
	var names:Array[String]=[]
	names.assign(MAPS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://maps/"))
	for f in DirAccess.get_files_at("user://maps/"):
		if f.ends_with(".dmap.json"):names.append("Custom: "+f.trim_suffix(".dmap.json"))
	var new_card:=_button(grid,"＋\nNEW MAP",func():editor.open_map());new_card.custom_minimum_size=Vector2(90,120);new_card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in range(names.size()):
		var name:String=names[i];var card:=Button.new();card.custom_minimum_size=Vector2(90,120);card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;card.toggle_mode=true;card.focus_mode=Control.FOCUS_NONE;card.tooltip_text=("Playroom" if name=="Room" else name)+("\n"+str(preload("res://scripts/playroom_maps.gd").DESCRIPTIONS[name]) if name in preload("res://scripts/playroom_maps.gd").NAMES else "");grid.add_child(card)
		var preview:=TextureRect.new();var preview_path:String="res://assets/ui/map_previews/%02d.svg"%i if i<MAPS.size() else "";if name=="Morning Vale":preview_path="res://assets/ui/vale.svg"
		if name=="Sunbreak Ridge":preview_path="res://assets/ui/ridge.svg"
		preview.texture=Exchange.texture_for(name.trim_prefix("Custom: ")) if name.begins_with("Custom: ") else (load(preview_path) if ResourceLoader.exists(preview_path) else null);preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;preview.mouse_filter=Control.MOUSE_FILTER_IGNORE;card.add_child(preview);preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);preview.offset_left=6;preview.offset_top=6;preview.offset_right=-6;preview.offset_bottom=-35
		var caption:=Label.new();caption.text="Playroom" if name=="Room" else name.trim_prefix("Custom: ");caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;caption.add_theme_font_size_override("font_size",14);caption.clip_text=true;caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;caption.mouse_filter=Control.MOUSE_FILTER_IGNORE;card.add_child(caption);caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);caption.offset_top=-33;caption.offset_bottom=-4
		var marker:=ColorRect.new();marker.color=ACCENT;marker.mouse_filter=Control.MOUSE_FILTER_IGNORE;card.add_child(marker);marker.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT);marker.offset_left=-30;marker.offset_top=-5;marker.offset_right=-5;marker.offset_bottom=-1;marker.name="SelectedMark"
		cards[name]=card;card.pressed.connect(_select_map.bind(name))
	selected_label=_label(content,"",16)
	
	var actions:=HBoxContainer.new();content.add_child(actions)
	launch_button=_button(actions,"PLAY",_launch);launch_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(actions,"Edit map",func():
		if launch_map.begins_with("Custom: "):editor.open_map(launch_map.trim_prefix("Custom: "))
		else:selected_label.text="Choose a saved custom map or New Map.")
	resume_button=_button(actions,"Resume",_resume);resume_button.visible=launched
	_select_map(launch_map)
func _select_map(name:String)->void:
	launch_map=name;settings.values.map=name;settings.save()
	for key in cards:
		cards[key].set_pressed_no_signal(key==name);cards[key].get_node("SelectedMark").visible=key==name
	if is_instance_valid(selected_label):selected_label.text=("Playroom" if name=="Room" else name)+"  •  Select mode, then Play"
func _settings()->void:
	# Use an explicit single-page layout. Nested TabContainer pages could end up
	# with an invisible or zero-height scroll area on small screens.
	settings_category_buttons.clear()
	var categories:=HFlowContainer.new()
	categories.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	categories.add_theme_constant_override("h_separation",6)
	categories.add_theme_constant_override("v_separation",6)
	content.add_child(categories)
	for group in settings.GROUPS.keys()+["PC Bindings","Music","Mods"]:
		var name:String=str(group)
		var button:=_button(categories,name,_show_settings_category.bind(name))
		button.toggle_mode=true
		settings_category_buttons[name]=button
	settings_scroll=ScrollContainer.new()
	settings_scroll.name="SettingsScroll"
	settings_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	settings_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	settings_scroll.custom_minimum_size.y=100.0
	settings_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	settings_scroll.follow_focus=true
	settings_scroll.scroll_deadzone=12
	content.add_child(settings_scroll)
	settings_rows=VBoxContainer.new()
	settings_rows.name="SettingsRows"
	settings_rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	settings_rows.add_theme_constant_override("separation",10)
	settings_scroll.add_child(settings_rows)
	_show_settings_category("Graphics")
	_button(content,"Reset preferences to defaults",func():settings.reset();settings.select_style(settings.STUDIO_STYLE);launch_map=str(settings.values.map);launch_mode=int(settings.values.mode);settings.save();_apply_preferences();_switch_tab("Settings"))
	if launched:_button(content,"Resume game",_resume)
func _show_settings_category(group:String)->void:
	if not is_instance_valid(settings_rows) or (group not in ["Music","PC Bindings","Mods"] and not settings.GROUPS.has(group)):return
	for name in settings_category_buttons:
		settings_category_buttons[name].set_pressed_no_signal(name==group)
	for child in settings_rows.get_children():
		settings_rows.remove_child(child)
		child.queue_free()
	if group=="Mods":
		if mods_panel==null:mods_panel=preload("res://scripts/mods_panel.gd").new(self)
		mods_panel.build(settings_rows);settings_scroll.set_deferred("scroll_vertical",0);return
	if group=="PC Bindings":
		var panel=preload("res://scripts/pc_binding_panel.gd").new();settings_rows.add_child(panel);panel.setup();settings_scroll.set_deferred("scroll_vertical",0);return
	if group=="Music":
		var music=preload("res://scripts/music_panel.gd").new()
		settings_rows.add_child(music);music.setup()
		settings_scroll.set_deferred("scroll_vertical",0)
		return
	_label(settings_rows,group,22)
	if group=="Graphics":
		var pages:=HBoxContainer.new();settings_rows.add_child(pages)
		for page in ["Lighting","Style"]:
			var tab:=_button(pages,page,_graphics_page.bind(page));tab.toggle_mode=true;tab.set_pressed_no_signal(page==graphics_page);tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if graphics_page=="Style":
			_build_graphics_styles();settings_scroll.set_deferred("scroll_vertical",0);return
		_label(settings_rows,"Basic lighting can be customized here. The Playroom presets supply their own lighting and shadow values; quality and performance controls remain available.",15)
	for spec in settings.GROUPS[group]:
		_setting(settings_rows,spec)
	if group=="Reactions":
		_label(settings_rows,"Enhanced awareness / recovery",21)
		for key in host.awareness_options:
			var val:Variant=host.awareness_options[key];var stored:String="awareness_"+key
			if not settings.values.has(stored):settings.values[stored]=val
			if val is bool:_setting(settings_rows,[stored,key.replace("_"," ").capitalize(),val])
			else:
				var n:float=float(val);var limits:Array=AWARENESS_RANGES.get(key,[0.0,maxf(1.0,n*3.0)]);_setting(settings_rows,[stored,key.replace("_"," ").capitalize(),n,limits[0],limits[1],0.01 if n<20.0 else 1.0])
	if group=="Physics":
		_label(settings_rows,"Native parameter inspectors and per-actor tuning remain available in the in-game Physics and Parameters tabs.",15)
	settings_scroll.set_deferred("scroll_vertical",0)
func _import_map_dialog()->void:
	if not editor.ensure_maker():return
	var d:=FileDialog.new();d.title="Import map";d.access=FileDialog.ACCESS_FILESYSTEM;d.file_mode=FileDialog.FILE_MODE_OPEN_FILE;d.filters=PackedStringArray(["*.phoriamap ; Phoria map"]);d.current_dir=ProjectSettings.globalize_path("user://")
	root.add_child(d);d.file_selected.connect(func(path:String):
		var result:=Exchange.import_map(path,host.map_maker)
		if result.ok:
			_switch_tab("Maps");_select_map(result.name.insert(0,"Custom: "));selected_label.text=result.message
		else:
			var notice:=AcceptDialog.new();notice.dialog_text=result.message;root.add_child(notice);notice.confirmed.connect(notice.queue_free);notice.canceled.connect(notice.queue_free);notice.popup_centered()
		d.queue_free())
	d.canceled.connect(d.queue_free);d.popup_centered_ratio(0.85)
func _graphics_page(page:String)->void:
	graphics_page=page;_show_settings_category("Graphics")
func _choose_graphics_style(index:int)->void:
	settings.select_style(index);settings.save();_apply_preferences();_show_settings_category("Graphics")
func _build_graphics_styles()->void:
	var descriptions=["Default sandbox lighting and customizable graphics.","Original 0.9.3 atmosphere, sun direction and lighting.","Soft cool-blue shadows, warm daylight, muted contrast and a lightweight color filter.","White floor and sky, soft overhead body shading and optional geometry-only SSAO."]
	for i in range(settings.style_names().size()):
		var row:=_button(settings_rows,str(settings.style_names()[i]),_choose_graphics_style.bind(i))
		row.toggle_mode=true;row.set_pressed_no_signal(settings.style_index()==i)
		_label(settings_rows,descriptions[i] if i<descriptions.size() else "Imported shader style.",14)
	_label(settings_rows,"All white-preview baseplate maps share orange and gray geometry in every style. Detailed maps keep their authored materials.",14)
func _setting(parent:Control,spec:Array)->void:
	var key:String=spec[0];var val:Variant=settings.values.get(key,spec[2])
	if key=="violence_level":
		var levels:Array[String]=["0 - Off","2 - Mist only","3 - Full"]
		var index:int=clampi(int(val),0,2)
		var current:=_label(parent,"Violence level: "+levels[index],18)
		var slider:=HSlider.new()
		slider.min_value=0;slider.max_value=2;slider.step=1;slider.tick_count=3;slider.ticks_on_borders=true;slider.value=index
		slider.custom_minimum_size.y=36;parent.add_child(slider)
		var legends:=HBoxContainer.new();parent.add_child(legends)
		for caption in levels:
			var label:=_label(legends,caption,14);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(func(v):current.text="Violence level: "+levels[int(v)];_change(key,v))
		return
	if key=="morpheme_mode":
		_label(parent,"Native physics ownership",18)
		var picker:=OptionButton.new();parent.add_child(picker)
		for name in ["Full Delirium","Hybrid Delirium → Morpheme","Hybrid Morpheme → Delirium","Full Morpheme (experimental)"]:picker.add_item(name)
		picker.select(clampi(int(val),0,3));picker.item_selected.connect(func(i):_change(key,float(i)));return
	if key=="extra_flags":
		_label(parent,"Native reaction flags",18)
		var names:Array[String]=["Adaptive windmill","Curl after fall","Curl reaction","Look at impact","Ledge grab","Smart fall","Dodge","Wall response","Arms out brace"]
		for i in range(names.size()):
			var box:=CheckButton.new();box.text=names[i];box.button_pressed=(int(val)&(1<<i))!=0;parent.add_child(box);box.toggled.connect(_native_flag.bind(i))
		return
	if spec.size()==3:
		var box:=CheckButton.new();box.text=str(spec[1]);box.button_pressed=bool(val);box.custom_minimum_size.y=39;parent.add_child(box);box.toggled.connect(func(on):_change(key,on));return
	var row:=HBoxContainer.new();parent.add_child(row)
	var title:=_label(row,str(spec[1]),16);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var numeric:=SpinBox.new();numeric.min_value=float(spec[3]);numeric.max_value=float(spec[4]);numeric.step=float(spec[5]);numeric.value=float(val);numeric.custom_minimum_size.x=100;row.add_child(numeric)
	var slider:=HSlider.new();slider.min_value=numeric.min_value;slider.max_value=numeric.max_value;slider.step=numeric.step;slider.value=numeric.value;slider.custom_minimum_size.y=28;parent.add_child(slider)
	slider.value_changed.connect(func(v):numeric.set_value_no_signal(v);_change(key,v));numeric.value_changed.connect(func(v):slider.set_value_no_signal(v);_change(key,v))
func _native_flag(on:bool,index:int)->void:
	var flags:int=int(settings.values.extra_flags)
	if on:flags|=1<<index
	else:flags&=~(1<<index)
	_change("extra_flags",float(flags))
func _change(key:String,value:Variant)->void:
	settings.values[key]=value;save_pending=true;save_clock=0.0;_apply_preferences()
func _apply_preferences()->void:
	settings.apply(host);_apply_catalog_skin();hero.refresh();settings.apply_filter(hero_image);root.get_node("Background").color=settings.background();hero_view.msaa_3d=Viewport.MSAA_4X if bool(settings.graphics_value("msaa")) else Viewport.MSAA_DISABLED
func _credits()->void:
	var v:=_scroll(content);_label(v,"PHORIA:SANDBOX",32);_label(v,"Original Delirium project — PVCPC\nIndependent Godot sandbox adaptation\nNative physics and animation research\nEuphorica — inspiration for the Modern Fred character model.\nSkate 3 and GTA IV are separate original works. This project is not endorsed by their publishers.",19);_label(v,"Engine: Godot 4\nThird-party licenses and source notes are included in the project archive.",17)
	if launched:_button(content,"Resume game",_resume)
func _updates()->void:
	var v:=_scroll(content);_label(v,"Playroom Revamp",28);_label(v,"Expanded geometry and fun objects, secondary physics tools, balloons, ropes, precise move, resize and explosions. Dummy teams, independent AI and chat, ambient social behavior and civilian fear reactions. Experimental physical spine anchor. Euphoria Studio default.",19);_label(v,"3.8.0 — The community update!!",28);_label(v,"New Workshop, Playroom and Physical Homer multiplayer, directional player avatars, grab outlines and a reworked server browser.",19);_label(v,"Presentation rework",22);_label(v,"New branded intro and map transitions\nNative physical menu Fred (AI disabled)\nShared studio lighting and pale floor\nPersistent graphics, controls, physics and reaction preferences\nExisting Sandbox Player, combat, emotes and native gameplay retained",19)
	_label(v,"Previous: Weapon aim & physical contact\nOffboard emotes, selection-space reconstruction, walking polish and AI recovery.",17)
	if launched:_button(content,"Resume game",_resume)
func _build_overlay()->void:
	overlay=ColorRect.new();overlay.color=Color.BLACK;root.add_child(overlay);overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);overlay.hide()
	var c:=CenterContainer.new();overlay.add_child(c);c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_stack=VBoxContainer.new();c.add_child(overlay_stack)
	var t:=TextureRect.new();t.texture=preload("res://assets/ui/phoria-emblem.png");t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;t.custom_minimum_size=Vector2(80,80);overlay_stack.add_child(t)
	var label:=_label(overlay_stack,"LOADING",18);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.add_theme_color_override("font_color",Color.WHITE);label.name="LoadingText"
func show_menu(initial:bool=false)->void:
	if is_instance_valid(editor) and editor.testing:editor._return_test();return
	if not initial and (busy or root.visible):return
	previous_running=host.running;host.running=false;host.frontend_active=true
	host._cancel_physical_controls();host.hud.hide();host.render_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	froze_props.clear()
	for p in host.props:
		if is_instance_valid(p):froze_props[p]=p.freeze;p.freeze=true
	if is_instance_valid(host.taxi) and not froze_props.has(host.taxi):froze_props[host.taxi]=host.taxi.freeze;host.taxi.freeze=true
	root.show();hero_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;hero.set_menu_active(true)
	if initial:_apply_preferences()
	if not initial:_switch_tab("Maps");return
	# Keep the loaded menu opaque under the boot cover. Only animate the branding.
	root.modulate.a=1.0
	if bool(settings.values.menu_animation):
		icon.modulate.a=0.0;wordmark.modulate.a=0.0
		# Wait for boot overlay to finish before the logo animation starts.
		while get_tree().root.has_meta("phoria_boot_cover"):
			await get_tree().process_frame
		icon.position=icon_home-Vector2(0,30)
		var t:=create_tween().set_parallel(true)
		t.tween_property(icon,"modulate:a",1.0,0.45)
		t.tween_property(icon,"position",icon_home,0.60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await t.finished
		wordmark.position=wordmark_home-Vector2(0,24)
		var w:=create_tween().set_parallel(true)
		w.tween_property(wordmark,"modulate:a",1.0,0.46)
		w.tween_property(wordmark,"position",wordmark_home,0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await w.finished
	intro_done=true
func _launch()->void:
	if busy:return
	if host.lan!=null and host.lan.role!="offline" and not lan_launching:host.lan.stop(false)
	settings.save();save_pending=false
	if host.runtime==null or host.sandbox==null:
		selected_label.text="Native Delirium runtime unavailable on this device. See the startup log.";return
	busy=true;host.frontend_input_blocked=true;overlay.show();overlay.modulate.a=0.0;overlay_stack.get_node("LoadingText").text=("Playroom" if launch_map=="Room" else launch_map).to_upper()
	var fade:=create_tween();fade.tween_property(overlay,"modulate:a",1.0,0.16);await fade.finished
	await get_tree().process_frame
	host._set_session(0)
	if launch_map.begins_with("Custom: "):
		if not editor.ensure_maker() or not host.map_maker._read("user://maps/"+launch_map.trim_prefix("Custom: ")+".dmap.json",false):
			overlay.hide();busy=false;host.frontend_input_blocked=false;selected_label.text="Unable to load custom map.";return
	else:host._set_stage(launch_map)
	settings.apply(host);host._set_session(launch_mode if launch_mode<100 else 0)
	if addon_modes.has(launch_mode) and addon_modes[launch_mode].is_valid():addon_modes[launch_mode].call(host)
	if launch_mode==3 and active_tab=="Animator":
		if animation_launch_path.is_empty():host.animator.new_project();host.animator.enter()
		else:host.animator.project_path=animation_launch_path;host.animator.load_saved()
		if animation_export=="mp4":host.animator.start_export()
		elif animation_export=="bvh":host.animator.export_bvh()
		animation_export=""
	launched=true;previous_running=true;_enter_game()
	# Keep the overlay on screen until the first rendered map frame exists.
	root.show();for_menu_children(false)
	await get_tree().process_frame
	var out:=create_tween();out.tween_property(overlay,"modulate:a",0.0,0.25);await out.finished
	overlay.hide();root.hide();for_menu_children(true);busy=false;host.frontend_input_blocked=false
func for_menu_children(on:bool)->void:
	for child in root.get_children():
		if child!=overlay:child.visible=on
func _resume()->void:
	if busy or not launched:return
	settings.save();save_pending=false
	_enter_game();root.hide()
func _enter_game()->void:
	for prop in froze_props:
		if is_instance_valid(prop):prop.freeze=bool(froze_props[prop])
	froze_props.clear();hero.set_menu_active(false);hero_view.render_target_update_mode=SubViewport.UPDATE_DISABLED;host.frontend_active=false;host.hud.show();host.render_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;host.running=previous_running and host.session_mode!=3;host._update_layout()
func _hero_input(event:InputEvent,zone:Control)->void:
	if busy or not root.visible:return
	if (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		# GUI input coordinates are local to hit_zone, while the camera projects the full texture.
		var image_point:Vector2=hero_image.get_global_transform_with_canvas().affine_inverse()*(zone.get_global_transform_with_canvas()*event.position)
		if hero_image.size.x>0.0 and hero_image.size.y>0.0:
			var pixel:Vector2=image_point/hero_image.size*Vector2(hero_view.size)
			hero.interact(pixel)
		zone.accept_event()
func _resize_homer()->void:
	if not is_instance_valid(hero_image):return
	var desired:=Vector2i(hero_image.size*(0.70 if OS.has_feature("mobile") else 0.90)).max(Vector2i(2,2));hero_view.size=desired
	if is_instance_valid(hero):hero.frame_preview(float(desired.x)/float(desired.y))
func _responsive()->void:
	if root.size.x<980:ui_theme.default_font_size=15;panel.offset_right=-16
	else:ui_theme.default_font_size=18;panel.offset_right=-32
	if dark_catalog_theme!=null:dark_catalog_theme.default_font_size=ui_theme.default_font_size
func _process(dt:float)->void:
	if is_instance_valid(panel):
		if snow_cap_material==null:
			snow_cap_material=ShaderMaterial.new()
			var shader:=Shader.new()
			shader.code="shader_type canvas_item; void fragment(){float x=UV.x;float n=sin(x*39.0)+0.4*sin(x*91.0);float top=0.12+0.05*n;float bottom=0.68+0.11*n;float a=smoothstep(top-0.05,top+0.05,UV.y)*(1.0-smoothstep(bottom-0.05,bottom+0.05,UV.y));a*=smoothstep(0.0,0.04,x)*(1.0-smoothstep(0.96,1.0,x));vec3 c=mix(vec3(1.0),vec3(0.75,0.84,0.91),smoothstep(0.42,0.82,UV.y));COLOR=vec4(c,a);}"
			snow_cap_material.shader=shader
		snow_refresh-=dt
		if snow_refresh<=0.0:
			snow_refresh=0.25
			_catalog_snow(panel,catalog_dark and bool(settings.values.get("christmas_theme",true)))
	if host!=null and host.lan!=null and is_instance_valid(host.lan.internet):
		host.lan.internet.browser_open=active_tab=="Multiplayer" and is_instance_valid(root) and root.visible
	if active_tab=="Multiplayer" and is_instance_valid(lan_status) and host.lan!=null:
		lan_status.text=host.lan.status
		_refresh_lan_list()
		_refresh_internet_list()
	if save_pending:
		save_clock+=dt
		if save_clock>=0.35:settings.save();save_pending=false
	if not is_instance_valid(root) or not root.visible:return
	elapsed+=dt
	if intro_done and is_instance_valid(icon):icon.position=icon_home

var server_mode_checks:Dictionary={}
func _servers()->void:
	var v:=_scroll(content)
	_label(v,"MULTIPLAYER",26)
	if host.lan==null:_label(v,"Native runtime unavailable",16);return
	host.lan.browse()
	host.lan.internet.refresh()
	lan_status=_label(v,host.lan.status,14)
	selected_label=lan_status
	var actions:=HBoxContainer.new();v.add_child(actions)
	_button(actions,"Create server",func():_switch_tab("Multiplayer");_show_host_room())
	_button(actions,"Refresh",func():host.lan.internet.refresh();host.lan.browse();lan_list_stamp="";_refresh_lan_list())
	var tabs:=TabContainer.new();tabs.custom_minimum_size.y=260;tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL;v.add_child(tabs)
	var online:=VBoxContainer.new();online.name="Internet";tabs.add_child(online)
	internet_status=_label(online,host.lan.internet.directory_status,14)
	internet_filter=LineEdit.new();internet_filter.placeholder_text="Search servers";online.add_child(internet_filter)
	internet_results=_scroll(online);internet_stamp="";_refresh_internet_list()
	var local:=VBoxContainer.new();local.name="LAN";tabs.add_child(local)
	lan_results=_scroll(local);lan_list_stamp=""
	var direct:=VBoxContainer.new();direct.name="Direct connect";tabs.add_child(direct)
	lan_address=LineEdit.new();lan_address.placeholder_text="Server IP address";direct.add_child(lan_address)
	lan_port=SpinBox.new();lan_port.min_value=1024;lan_port.max_value=65535;lan_port.value=24560;lan_port.prefix="Port  ";direct.add_child(lan_port)
	_button(direct,"Connect",func():host.lan.join_room(lan_address.text,int(lan_port.value)))
	_refresh_lan_list()
	var profile:=VBoxContainer.new();profile.name="Profile";tabs.add_child(profile)
	host.lan.social.profile_controls(profile)
	var advanced:=VBoxContainer.new();advanced.name="Advanced";tabs.add_child(advanced)
	internet_url=LineEdit.new();internet_url.placeholder_text="HTTPS room directory URL";internet_url.text=host.lan.internet.endpoint;advanced.add_child(internet_url)
	_button(advanced,"Save directory",_configure_directory)
	_button(v,"Leave / stop server",func():host.lan.stop(false);lan_status.text=host.lan.status)
	if launched:_button(v,"Resume",_resume)

func _show_host_room()->void:
	for child in content.get_children():content.remove_child(child);child.queue_free()
	var v:=_scroll(content)
	_button(v,"Back to server browser",func():_switch_tab("Multiplayer"))
	_label(v,"CREATE SERVER",26)
	lan_status=_label(v,host.lan.status,14)
	selected_label=lan_status
	_label(v,"Server name",16)
	lan_name=LineEdit.new();lan_name.text="Phoria:Sandbox";lan_name.max_length=40;v.add_child(lan_name)
	_label(v,"Game mode",16)
	var game_mode:=OptionButton.new();game_mode.custom_minimum_size.y=44;game_mode.add_item("Sandbox",6);game_mode.add_item("Sandbox Player Mode",5);game_mode.add_item("Playroom",0);game_mode.add_item("Physical Homer",2);game_mode.add_item("Skate 3",4);v.add_child(game_mode)
	_label(v,"Map",16)
	var map_picker:=OptionButton.new();map_picker.custom_minimum_size.y=44;v.add_child(map_picker)
	for map_name in MAPS:
		map_picker.add_item(str(map_name))
		if str(map_name)==launch_map:map_picker.select(map_picker.item_count-1)
	_label(v,"Visibility",16)
	internet_public=CheckBox.new();internet_public.text="Public internet server";v.add_child(internet_public)
	_label(v,"Off: LAN only. Public rooms require a reachable UDP port.",13)
	_label(v,"Allowed guest modes",16)
	server_mode_checks.clear()
	for guest_mode in host.lan.MODES:
		var check:=CheckBox.new();check.text=guest_mode;check.button_pressed=true;v.add_child(check);server_mode_checks[guest_mode]=check
	var advanced:=VBoxContainer.new();v.add_child(advanced);advanced.hide()
	_button(v,"Advanced hosting settings",func():advanced.visible=not advanced.visible)
	lan_port=SpinBox.new();lan_port.min_value=1024;lan_port.max_value=65535;lan_port.value=24560;lan_port.prefix="UDP port  ";advanced.add_child(lan_port)
	_label(advanced,"Hosting address: "+host.lan.local_addresses(),14)
	_label(v,"Maximum players: 4",14)
	_button(v,"Start server",func():
		if map_picker.selected>=0:launch_map=map_picker.get_item_text(map_picker.selected)
		_host_lan(game_mode.get_selected_id())
	)
	_apply_catalog_skin(true)

func _configure_directory()->void:
	if host.lan.internet.configure(internet_url.text):host.lan.internet.refresh()
	_refresh_internet_list()
func _refresh_internet_list()->void:
	if not is_instance_valid(internet_results) or not is_instance_valid(internet_status) or host.lan==null:return
	var directory=host.lan.internet
	internet_status.text=directory.directory_status+" · "+directory.publish_status
	var query:String=internet_filter.text.strip_edges().to_lower()
	var fingerprint:=PackedStringArray([query])
	for key in directory.rooms.keys():fingerprint.append(str(key)+JSON.stringify(directory.rooms[key]))
	fingerprint.sort();var stamp:String="|".join(fingerprint)
	if stamp==internet_stamp and internet_results.get_child_count()>0:return
	internet_stamp=stamp
	for c in internet_results.get_children():internet_results.remove_child(c);c.queue_free()
	var shown:int=0
	for key in directory.rooms:
		var d:Dictionary=directory.rooms[key]
		var address:String=d["address"];var p:int=d["port"]
		var title:String="%s · %s (%s) · %s · %s · %d/4"%[d["name"],d["region"],d["country"],host.SESSION_NAMES[int(d["mode"])],d["map"],d["players"]]
		if not query.is_empty() and not title.to_lower().contains(query):continue
		var row:=HBoxContainer.new();internet_results.add_child(row)
		var label:=_label(row,title,14);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var b:=_button(row,"Join",func():host.lan.join_room(address,p))
		b.disabled=int(d["players"])>=4
		shown+=1
	if shown==0:_label(internet_results,"No matching internet rooms. Refresh to check again.",13)
func _refresh_lan_list()->void:
	if not is_instance_valid(lan_results) or host.lan==null:return
	var fingerprint:=PackedStringArray()
	for key in host.lan.discovered.keys():
		var d:Dictionary=host.lan.discovered[key];fingerprint.append(str(key)+str(d["name"])+str(d["players"])+str(d.get("mode",5)))
	fingerprint.sort();var stamp:String="|".join(fingerprint)
	if stamp==lan_list_stamp and lan_results.get_child_count()>0:return
	lan_list_stamp=stamp
	for c in lan_results.get_children():lan_results.remove_child(c);c.queue_free()
	if host.lan.discovered.is_empty():_label(lan_results,"No broadcasts seen yet. Direct IP still works.",13)
	for key in host.lan.discovered:
		var d:Dictionary=host.lan.discovered[key]
		var address:String=d["address"];var p:int=d["port"]
		var row:=HBoxContainer.new();lan_results.add_child(row)
		var label:=_label(row,"%s · %s · %d/4"%[d["name"],host.SESSION_NAMES[clampi(int(d.get("mode",5)),0,6)],d["players"]],14);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var b:=_button(row,"Join",func():lan_address.text=address;lan_port.value=p;host.lan.join_room(address,p));b.disabled=int(d["players"])>=4
func _host_lan(mode:int=5)->void:
	if busy or host.lan==null:return
	if mode==4 and launch_map not in MAPS:
		lan_status.text="Skate LAN requires a built-in map";return
	if mode==4 and not host.skate.can_enter():
		lan_status.text="Native Skate unavailable on this device";return
	var publish:bool=is_instance_valid(internet_public) and internet_public.button_pressed
	if publish and host.lan.internet.endpoint.is_empty():
		host.lan.status="Save a directory URL before public hosting";return
	var rules:Array=[]
	for name in server_mode_checks:
		if is_instance_valid(server_mode_checks[name]) and server_mode_checks[name].button_pressed:rules.append(name)
	if rules.is_empty() and mode==5:lan_status.text="Enable at least one mode";return
	if not host.lan.host_room(lan_name.text,int(lan_port.value),mode):
		lan_status.text=host.lan.status;return
	host.lan.set_allowed_modes(rules)
	if publish and not host.lan.internet.begin_public():
		host.lan.stop(false);host.lan.status="Could not start public listing";return
	lan_launching=true;launch_mode=mode
	await _launch()
	lan_launching=false
	host.lan.start_world();host._set_status(host.lan.status)

func _animation_gallery()->void:
	_label(content,"ANIMATION PROJECTS",23)
	var holder:=_scroll(content);var grid:=GridContainer.new();grid.columns=3;holder.add_child(grid)
	var new_card:=_button(grid,"＋\nNEW ANIMATION",_open_animation.bind("",""));new_card.custom_minimum_size=Vector2(146,126)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://animations"))
	var paths:Array[String]=[]
	for f in DirAccess.get_files_at("user://animations"):
		if f.ends_with(".dat"):paths.append("user://animations/"+f)
	if FileAccess.file_exists("user://delirium-animation-v1.dat"):paths.append("user://delirium-animation-v1.dat")
	for path in paths:
		var file:=FileAccess.open(path,FileAccess.READ)
		if file==null:continue
		var data:Variant=file.get_var(false);file.close()
		if not data is Dictionary:continue
		var animation_title:String=str(data.get("title","Legacy animation"));var card:=VBoxContainer.new();grid.add_child(card);card.custom_minimum_size=Vector2(146,126)
		var preview:=_button(card,"",_open_animation.bind(path,""));preview.custom_minimum_size=Vector2(146,90)
		if FileAccess.file_exists(path+".png"):
			var img:=Image.load_from_file(path+".png")
			if img!=null and not img.is_empty():
				if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
				preview.icon=ImageTexture.create_from_image(img);preview.expand_icon=true
			else:preview.text="Animation"
		else:preview.text="Animation"
		var row:=HBoxContainer.new();card.add_child(row);var text:=Label.new();text.text=animation_title;text.tooltip_text=animation_title;text.add_theme_font_size_override("font_size",14);text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;text.clip_text=true;text.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(text)
		var more:=MenuButton.new();more.text="⋮";row.add_child(more);var menu:PopupMenu=more.get_popup();menu.add_item("Export MP4",0);menu.add_item("Export BVH (Blender)",1);menu.add_item("Delete project",2);menu.id_pressed.connect(_animation_action.bind(path))
	selected_label=_label(content,"Choose a project or create a new animation.",15)
func _animation_action(id:int,path:String)->void:
	if id==0:_open_animation(path,"mp4")
	elif id==1:_open_animation(path,"bvh")
	else:
		var dialog:=ConfirmationDialog.new();dialog.dialog_text="Delete this saved animation?";root.add_child(dialog);dialog.confirmed.connect(func():DirAccess.remove_absolute(ProjectSettings.globalize_path(path));DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".png"));_switch_tab("Animator"));dialog.popup_centered()
func _open_animation(path:String,export_kind:String)->void:
	animation_launch_path=path;animation_export=export_kind;launch_mode=3;_launch()

# Individual snow caps follow the catalog controls, never the branding or screen.
var snow_cap_material:ShaderMaterial
var snow_refresh:float=0.0
func _catalog_snow(node:Node,enabled:bool)->void:
	if node is ColorRect and node.name=="ChristmasSnowCap":return
	if node is Button or node is PanelContainer or node is Panel:
		var cap:ColorRect=node.get_node_or_null("ChristmasSnowCap") as ColorRect
		if enabled and cap==null:
			cap=ColorRect.new()
			cap.name="ChristmasSnowCap"
			cap.mouse_filter=Control.MOUSE_FILTER_IGNORE
			cap.material=snow_cap_material
			node.add_child(cap)
			cap.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			cap.offset_left=2.0;cap.offset_right=-2.0
			cap.offset_top=-4.0;cap.offset_bottom=7.0
		if cap!=null:cap.visible=enabled
	for child in node.get_children():_catalog_snow(child,enabled)
