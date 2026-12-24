extends "res://scripts/drawn_ui.gd"
## Default outline HUD. Preferences can still select the classic HUD.
const SPEEDS=[0.1,0.25,0.5,1.0,1.25,1.5,2.0]
const MAIN_TOOLS=["Grab","Push","Shoot","Spawn","Walk","Remove"]
var layer:Control
var menu_panel:PanelContainer
var fade:ColorRect
var menu_blur:ColorRect
var menu_rows:VBoxContainer
var menu_tabs:Dictionary={}
var menu_category_row:HBoxContainer
var brand_title:Label
var menu_scroll:ScrollContainer
var tab_strip:ScrollContainer
var tab_strip_row:HBoxContainer
var tab_buttons_catalog:Dictionary={}
var content_slot:VBoxContainer
var back_row:HBoxContainer
var page_title:Label
var embedded_page:Control
var drawer_home:Node
var drawer_home_index:=0
var selected_catalog_tab:="Scene"
var settings_page:=""
var graphics_page:="Quality"
var strip_pointer:=-2
var strip_start:=Vector2.ZERO
var strip_scroll_start:=0
var strip_dragged:=false
var strip_candidate:=""
var restyled:Dictionary={}
var spawn_expand_visible:=true
var catalog_theme:Theme
var in_menu_route:=false
var expanded_spawn_skin:=false
var drawer_original_style:StyleBox
var speed_panel:PanelContainer
var speed_rows:VBoxContainer
var exp_controls:Dictionary={}
var exp_tools:Dictionary={}
var menu_open:=false
var tools_open:=true
var speed_open:=false
var category:="Settings"
var slide:=1.0
var rail_tween:Tween
var revamp_buttons:Dictionary={}
var revamp_open:=false
var revamp_slide:=0.0
var revamp_tween:Tween
var menu_tween:Tween
var menu_fraction:=0.0
var enabled_now:=false
var bold_font:Font
var style_queue:Array[Node]=[]
var style_pending:Dictionary={}
var style_worker_running:=false
var style_cursor:int=0
static var shell_cache:Dictionary={}
static var white_cache:Dictionary={}
var tuning_panel:PanelContainer
var tuning_slot:VBoxContainer
var tuning_page:Control
var tuning_home:Node
var tuning_home_index:=0
var tuning_tool:=""
var tuning_title:Label
func enabled()->bool:return host.session_mode!=3 and host.presentation_settings!=null and bool(host.presentation_settings.values.get("experimental_ui",false))
static func outline(active:bool=false,round_button:bool=false,flat:bool=false)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=Color(1,1,1,0.19) if active else Color(0.12,0.15,0.19,0.19 if not flat else 0.0)
	s.set_border_width_all(0 if flat else 1);s.border_color=Color(1,1,1,0.91);s.set_corner_radius_all(100 if round_button else 1);s.content_margin_left=6;s.content_margin_right=6;s.content_margin_top=3;s.content_margin_bottom=3;return s
static func shell(name:String)->Texture2D:
	if name=="fighting":name="pause"
	if not shell_cache.has(name):shell_cache[name]=load("res://assets/ui/experimental_exact/"+name+".png") as Texture2D
	return shell_cache[name]
# Faint white circular analog, as in the supplied reference. Hit geometry is unchanged by movement.
static func draw_round_stick(canvas:CanvasItem,at:Vector2,r:float,v:Vector2,alpha:float=1.0)->void:
	canvas.draw_circle(at,r,Color(1,1,1,.14*alpha),true,-1,true)
	var knob:=at+v.limit_length(1.0)*r*.59
	canvas.draw_circle(knob,r*.23,Color(1,1,1,.32*alpha),true,-1,true)
	# Small four-way white movement glyph; its center tracks the analog vector.
	var tint:=Color(1,1,1,.88*alpha)
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var d:Vector2=dir;var side:=d.orthogonal();var tip:=knob+d*r*.24;var tail:=knob+d*r*.055
		canvas.draw_line(tail,tip-d*r*.07,tint,maxf(1.0,r*.045),true)
		canvas.draw_colored_polygon(PackedVector2Array([tip,tip-d*r*.11+side*r*.075,tip-d*r*.11-side*r*.075]),tint)
static func exact_style(name:String,active:bool=false)->StyleBoxTexture:
	var st:=StyleBoxTexture.new();st.texture=shell(name);st.modulate_color=Color(0.78,0.78,0.78,1.0) if active else Color.WHITE
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:st.set_content_margin(side,0.0)
	return st
static func exact_button(b:Button,name:String)->void:
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:b.add_theme_stylebox_override(state,exact_style(name,state in ["pressed","hover_pressed"]))
	b.rotation=0.0;b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;b.vertical_icon_alignment=VERTICAL_ALIGNMENT_CENTER
# A spatial alpha gradient inside the menu only: solid black on the left,
# soft transparent right edge. No screen-space dimming or text fading.
static func _menu_gradient_style()->StyleBoxTexture:
	var im:=Image.create_empty(256,1,false,Image.FORMAT_RGBA8)
	for x in range(256):
		var u:=float(x)/255.0
		var alpha:=0.64*(1.0-smoothstep(0.58,1.0,u))
		im.set_pixel(x,0,Color(0.0,0.0,0.0,alpha))
	var st:=StyleBoxTexture.new()
	st.texture=ImageTexture.create_from_image(im)
	st.modulate_color=Color(1,1,1,0)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:st.set_content_margin(side,9.0)
	return st
func _skin(b:Button,round_button:bool=false,flat:bool=false)->void:
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:b.add_theme_stylebox_override(state,outline(state in ["pressed","hover_pressed","hover"],round_button,flat))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:b.add_theme_color_override(state,Color.WHITE)
	b.add_theme_font_override("font",bold_font);b.focus_mode=Control.FOCUS_NONE;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
static func white_art(source:Texture2D,crop:bool=true)->Texture2D:
	if source==null:return null
	# Cache immutable imported art only; dynamic ImageTextures must refresh.
	var cacheable:bool=source is CompressedTexture2D
	var key:String=str(source.get_instance_id())+":"+str(crop)
	if cacheable and white_cache.has(key):return white_cache[key].texture
	var im:=source.get_image()
	if im==null or im.is_empty():return source
	im.convert(Image.FORMAT_RGBA8)
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			var c:=im.get_pixel(x,y);im.set_pixel(x,y,Color(1,1,1,c.a))
	if crop:
		var bounds:=im.get_used_rect()
		if bounds.has_area():im=im.get_region(bounds)
	var texture:=ImageTexture.create_from_image(im)
	if cacheable:
		if white_cache.size()>=64:white_cache.erase(white_cache.keys()[0])
		white_cache[key]={"source":source,"texture":texture}
	return texture
func _glyph_texture(art:String)->Texture2D:return white_art(_art(art))
func _exp_button(parent:Control,label:String,art:String,fn:Callable,round_button:bool=false,flat:bool=false,tuning:String="")->Button:
	var b:=Button.new();b.text=label;b.tooltip_text=label;b.custom_minimum_size=Vector2(0,26);parent.add_child(b);_skin(b,round_button,flat);b.add_theme_font_size_override("font_size",13)
	if not art.is_empty():
		b.icon=_glyph_texture(art);b.expand_icon=true;b.text="";b.add_theme_constant_override("icon_max_width",22);b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;b.vertical_icon_alignment=VERTICAL_ALIGNMENT_CENTER
	var press:Dictionary={"active":false,"long":false,"serial":0}
	if not tuning.is_empty():
		b.tooltip_text=label+" — hold for tuning"
		b.button_down.connect(func():
			press.active=true;press.long=false;press.serial=int(press.serial)+1
			var serial:int=int(press.serial)
			host.get_tree().create_timer(long_press_seconds).timeout.connect(func():
				if is_instance_valid(b) and b.is_visible_in_tree() and bool(press.active) and serial==int(press.serial):
					press.long=true;_toggle_tool_tuning(tuning)))
		b.button_up.connect(func():press.active=false)
		b.mouse_exited.connect(func():press.active=false)
	b.pressed.connect(func():
		if bool(press.long):return
		if is_instance_valid(click_audio):click_audio.play()
		_close_tool_tuning();fn.call();refresh())
	return b
func _label(parent:Control,value:String,sz:int)->Label:
	var l:=Label.new();l.text=value;l.add_theme_font_override("font",bold_font);l.add_theme_font_size_override("font_size",sz);l.add_theme_color_override("font_color",Color.WHITE);parent.add_child(l);return l
func build(root:Control)->void:
	super.build(root)
	var f:=SystemFont.new();f.font_names=PackedStringArray(["Noto Sans","Roboto","Arial"]);f.font_weight=700;bold_font=f
	layer=Control.new();layer.name="ExperimentalOutlineHUD";layer.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(layer);layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);layer.hide()
	fade=ColorRect.new();fade.color=Color(0.02,0.025,0.04,0);fade.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(fade);fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);fade.hide()
	menu_blur=ColorRect.new();menu_blur.name="GradientPanelBlur";menu_blur.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(menu_blur)
	var blur_mat:=ShaderMaterial.new();blur_mat.shader=preload("res://assets/ui/experimental_exact/menu_blur.gdshader");blur_mat.set_shader_parameter("scene_source",host.render_image.texture);menu_blur.material=blur_mat;menu_blur.hide()
	menu_panel=PanelContainer.new();layer.add_child(menu_panel);var panel_style:=outline(false,false,true);panel_style.bg_color=Color(0,0,0,0.76);panel_style.set_content_margin_all(12);menu_panel.add_theme_stylebox_override("panel",_menu_gradient_style())
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",6);menu_panel.add_child(col)
	var brand:=HBoxContainer.new();brand.name="CompactBrand";brand.add_theme_constant_override("separation",7);col.add_child(brand)
	var icon:=TextureRect.new();icon.name="BrandIcon";icon.texture=preload("res://assets/ui/phoria-emblem.png");icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.custom_minimum_size=Vector2(29,29);brand.add_child(icon)
	var words:=VBoxContainer.new();words.add_theme_constant_override("separation",0);words.alignment=BoxContainer.ALIGNMENT_CENTER;brand.add_child(words)
	var logo:=TextureRect.new();logo.name="MainMenuWordmark";logo.texture=preload("res://assets/ui/phoria-wordmark.png");logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;logo.custom_minimum_size=Vector2(105,38);words.add_child(logo)
	var divider:=ColorRect.new();divider.name="BrandDivider";divider.color=Color.WHITE;divider.custom_minimum_size=Vector2(1,29);divider.size_flags_vertical=Control.SIZE_SHRINK_CENTER;divider.mouse_filter=Control.MOUSE_FILTER_IGNORE;brand.add_child(divider)
	var title:=_label(brand,"Menu",20);title.name="MenuTitle";brand_title=title;title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var cats:=HBoxContainer.new();menu_category_row=cats;col.add_child(cats)
	for name in ["Settings","Commands","Tabs"]:
		var b:=_exp_button(cats,name,"",_category.bind(name),false,true);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.toggle_mode=true;b.add_theme_font_size_override("font_size",12);b.custom_minimum_size.y=24;menu_tabs[name]=b
	back_row=HBoxContainer.new();col.add_child(back_row)
	var back:=_exp_button(back_row,"‹","",_settings_back);back.name="SettingsBack";back.custom_minimum_size=Vector2(30,27);back.add_theme_font_size_override("font_size",21)
	page_title=_label(back_row,"",14);back_row.hide()
	tab_strip=ScrollContainer.new();tab_strip.name="HorizontalTabCatalog";tab_strip.custom_minimum_size.y=36;tab_strip.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;tab_strip.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER;tab_strip.clip_contents=true;tab_strip.mouse_filter=Control.MOUSE_FILTER_STOP;col.add_child(tab_strip)
	tab_strip_row=HBoxContainer.new();tab_strip_row.mouse_filter=Control.MOUSE_FILTER_IGNORE;tab_strip_row.add_theme_constant_override("separation",5);tab_strip.add_child(tab_strip_row);tab_strip.hide()
	menu_scroll=ScrollContainer.new();menu_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;menu_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;col.add_child(menu_scroll)
	menu_rows=VBoxContainer.new();menu_rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL;menu_scroll.add_child(menu_rows)
	content_slot=VBoxContainer.new();content_slot.name="EmbeddedOriginalTabs";content_slot.size_flags_vertical=Control.SIZE_EXPAND_FILL;content_slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL;content_slot.clip_contents=true;col.add_child(content_slot);content_slot.hide()
	catalog_theme=_catalog_theme()
	exp_controls.Menu=_exp_button(layer,"+","",_toggle_menu);exp_controls.Menu.add_theme_font_size_override("font_size",32)
	exp_controls.Reveal=_exp_button(layer,"⌃","",_toggle_rail);exp_controls.Reveal.add_theme_font_size_override("font_size",28)
	exp_controls.Speed=_exp_button(layer,"1×","",_toggle_speed);exp_controls.Speed.add_theme_font_size_override("font_size",18)
	exp_controls.Camera=_exp_button(layer,"Camera","Camera",_camera)
	exp_controls.Pause=_exp_button(layer,"Pause","",func():
		host.running=not host.running)
	exp_controls.Pause.add_theme_font_size_override("font_size",25)
	exp_controls.Fighting=_exp_button(layer,"Disable fighting","",host.toggle_fighting)
	exp_controls.Fighting.text="";exp_controls.Fighting.toggle_mode=true;exp_controls.Fighting.expand_icon=true
	exp_controls.Fighting.icon=preload("res://assets/ui/polished/fighting.svg")
	for name in MAIN_TOOLS:
		exp_tools[name]=_exp_button(layer,name,name,_tool.bind(name),true,false,{"Grab":"Grab tuning","Shoot":"Gun tuning","Push":"Push tuning"}.get(name,""));exp_tools[name].toggle_mode=true
	for key in exp_controls:exact_button(exp_controls[key],str(key).to_lower())
	for i in range(MAIN_TOOLS.size()):exact_button(exp_tools[MAIN_TOOLS[i]],"rail_"+str(i))
	revamp_buttons["+"]=_exp_button(layer,"+","",_revamp_toggle)
	for name in ["Balloon","Rope","Move","Resize","Explosion"]:
		var b:=_exp_button(layer,name,"",_revamp_select.bind(name),false,false,name+" tuning" if name in ["Explosion","Balloon","Rope"] else "")
		b.text="";b.icon=load("res://assets/ui/revamp/"+name.to_lower()+".svg");b.expand_icon=true;b.toggle_mode=true
		revamp_buttons[name]=b
	speed_panel=PanelContainer.new();layer.add_child(speed_panel);speed_panel.add_theme_stylebox_override("panel",panel_style.duplicate());speed_rows=VBoxContainer.new();speed_panel.add_child(speed_rows)
	for rate in SPEEDS:_exp_button(speed_rows,str(rate)+"×","",_speed.bind(float(rate)),false,true)
	_build_tool_tuning()
	_category("Settings");speed_panel.hide();menu_panel.hide();refresh()
func _camera()->void:
	if host.sandbox!=null and host.sandbox.player_tools.first_person:
		host.sandbox.player_tools.first_person=false;host.sandbox.player_tools.first_person_visual_tick(0.0)
	host._cancel_physical_controls();host.follow=not host.follow;host.free_move=not host.follow
	if host.free_move:host.dock_visible=false
	host._update_layout()
func _speed(rate:float)->void:
	host.speed=rate;speed_open=false;refresh()
func _toggle_speed()->void:
	speed_open=not speed_open;refresh()
func _revamp_select(name:String)->void:
	host._set_tool(name)
func _revamp_toggle()->void:
	revamp_open=not revamp_open
	if revamp_tween!=null and revamp_tween.is_valid():revamp_tween.kill()
	revamp_tween=layer.create_tween();revamp_tween.tween_method(_revamp_progress,revamp_slide,1.0 if revamp_open else 0.0,0.22)
func _revamp_progress(v:float)->void:
	revamp_slide=v;_positions()
func _toggle_rail()->void:
	_close_tool_tuning()
	tools_open=not tools_open
	if rail_tween!=null and rail_tween.is_valid():rail_tween.kill()
	rail_tween=layer.create_tween();rail_tween.tween_method(_rail_progress,slide,1.0 if tools_open else 0.0,0.23).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func _rail_progress(value:float)->void:
	slide=value;_positions()
func _toggle_menu()->void:
	_close_tool_tuning()
	menu_open=not menu_open
	if menu_open:
		host._cancel_physical_controls();host.dock_visible=false;_category(category);host._update_layout()
	else:_restore_drawer();strip_pointer=-2
	if menu_tween!=null and menu_tween.is_valid():menu_tween.kill()
	menu_tween=layer.create_tween();menu_tween.tween_method(_menu_progress,menu_fraction,1.0 if menu_open else 0.0,0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func _menu_progress(v:float)->void:
	menu_fraction=v;_positions();host._update_layout()
func _close_menu()->void:
	_restore_drawer();strip_pointer=-2
	if menu_tween!=null and menu_tween.is_valid():menu_tween.kill()
	menu_open=false;menu_fraction=0.0;_positions();host._update_layout()
func _open_from_menu(name:String)->void:
	if name=="Animator":
		_close_menu();host._toggle_animator();return
	selected_catalog_tab=name;_category("Tabs")
func _command(fn:Callable)->void:
	fn.call();refresh()
func _clear_rows()->void:
	for n in menu_rows.get_children():menu_rows.remove_child(n);n.queue_free()
	menu_scroll.set_deferred("scroll_vertical",0)
func _category(name:String)->void:
	if name!="Tabs":_restore_drawer()
	category=name;settings_page="";strip_pointer=-2
	for c in menu_tabs:menu_tabs[c].set_pressed_no_signal(c==name)
	_clear_rows();back_row.hide();menu_category_row.show();brand_title.text="Menu";tab_strip.visible=name=="Tabs";menu_scroll.show();content_slot.hide()
	if name=="Settings":
		_exp_button(menu_rows,"Graphics","",_settings_subpage.bind("Graphics"),false,true)
		_exp_button(menu_rows,"Music","",_settings_subpage.bind("Music"),false,true)
		_exp_button(menu_rows,"Game Mode","",_settings_subpage.bind("Game Mode"),false,true)
		_exp_button(menu_rows,"Mods","",func():_close_menu();host._open_main_menu();host.frontend._switch_tab("Settings");host.frontend._show_settings_category("Mods"),false,true)
		_exp_button(menu_rows,"Back to main menu","",func():_close_menu();host._open_main_menu(),false,true)
		_exp_button(menu_rows,"Touch layout","",func():_close_menu();host.mobile_hud.begin_edit(),false,true)
	elif name=="Commands":
		_exp_button(menu_rows,"Clean Up Blood","",func():
			if host.impact_fx!=null:host.impact_fx.clear(),false,true)
		_exp_button(menu_rows,"Reset selected","",host._reset_selected,false,true)
		_exp_button(menu_rows,"Remove selected","",host._remove_homer,false,true)
		_exp_button(menu_rows,"Undo","",func():host._undo_spawn(),false,true)
		_exp_button(menu_rows,"Get up","",host._task.bind("rise"),false,true)
		_exp_button(menu_rows,"Stop reactions","",host._task.bind("stop"),false,true)
		for tool in ["Look","Body Parts","Tools"]:_exp_button(menu_rows,tool,"",_menu_tool.bind(tool),false,true)
	else:
		_build_catalog_strip();_select_catalog_tab(selected_catalog_tab)
	for b in menu_rows.get_children():
		if b is Button:b.alignment=HORIZONTAL_ALIGNMENT_LEFT
func _build_catalog_strip()->void:
	if tab_buttons_catalog.size()==host.tab_index.size():return
	for n in tab_strip_row.get_children():tab_strip_row.remove_child(n);n.queue_free()
	tab_buttons_catalog.clear()
	for name in host.tab_index:
		var b:=_exp_button(tab_strip_row,name,"",_select_catalog_tab.bind(name),false,true)
		b.toggle_mode=true;b.custom_minimum_size.y=32;b.add_theme_font_size_override("font_size",12)
		if name=="Network":
			for style in ["font_color","font_hover_color","font_pressed_color"]:b.add_theme_color_override(style,Color(0.74,0.59,1.0))
		# The strip owns gestures. A release after movement never emits a button click.
		b.mouse_filter=Control.MOUSE_FILTER_IGNORE;tab_buttons_catalog[name]=b
func _select_catalog_tab(name:String)->void:
	if not host.tab_index.has(name):return
	selected_catalog_tab=name
	for key in tab_buttons_catalog:tab_buttons_catalog[key].set_pressed_no_signal(key==name)
	_mount_tab(name)
	var b:Button=tab_buttons_catalog.get(name)
	if is_instance_valid(b):tab_strip.call_deferred("ensure_control_visible",b)
func route_tab(index:int)->bool:
	if in_menu_route or not enabled() or not is_instance_valid(content_slot) or host.frontend_active:return false
	var name:String=""
	for key in host.tab_index:
		if host.tab_index[key]==index:name=key;break
	if name.is_empty():return false
	# External shortcuts and original cross-tab links use the same embedded pages.
	if not menu_open:
		menu_open=true;menu_fraction=1.0
		if menu_tween!=null and menu_tween.is_valid():menu_tween.kill()
	selected_catalog_tab=name;_category("Tabs");_positions();host._update_layout();return true
func _mount_tab(name:String)->void:
	if not host.tab_index.has(name):return
	_close_tool_tuning()
	if host.catalog!=null and host.catalog.expanded:host.catalog.set_expanded(false)
	var page:Control=host.drawer_tabs.get_tab_control(host.tab_index[name])
	if drawer_home!=page:
		_restore_drawer()
		# Move only this page's scroll area. Reparenting the complete tab container
		# invalidates themes and layout for every settings page and spawn card.
		embedded_page=page.get_child(0);drawer_home=page;drawer_home_index=embedded_page.get_index()
		embedded_page.reparent(content_slot,false)
		if host.catalog!=null and is_instance_valid(host.catalog.expand_button):
			spawn_expand_visible=host.catalog.expand_button.visible;host.catalog.expand_button.show()
	menu_scroll.hide();content_slot.show();embedded_page.show()
	if host.catalog!=null:host.catalog.set_catalog_skin(true)
	var spawn_page:bool=name=="Spawn" and category=="Tabs"
	menu_category_row.visible=not spawn_page;brand_title.text="Spawn" if spawn_page else "Menu"
	tab_strip.visible=category=="Tabs" and not spawn_page
	if spawn_page:
		back_row.show();page_title.text="Back to tabs"
	in_menu_route=true;host._open_tab(host.tab_index[name]);in_menu_route=false
	host.dock_visible=false;host.drawer.hide()
	_restyle_tree(embedded_page)
	host._update_layout()
func _restore_drawer()->void:
	if not enabled():_restore_styles()
	if is_instance_valid(drawer_home) and is_instance_valid(embedded_page):
		embedded_page.reparent(drawer_home,false);drawer_home.move_child(embedded_page,drawer_home_index)
		if host.catalog!=null and is_instance_valid(host.catalog.expand_button):host.catalog.expand_button.visible=spawn_expand_visible
	drawer_home=null;embedded_page=null
	if host.catalog!=null and not host.catalog.expanded and not enabled():host.catalog.set_catalog_skin(false)
	if is_instance_valid(content_slot):content_slot.hide()
func embedded()->bool:return is_instance_valid(drawer_home)
func _settings_back()->void:
	if category=="Tabs" and selected_catalog_tab=="Spawn":
		selected_catalog_tab="Scene";_category("Tabs")
	else:_category("Settings")
func _settings_subpage(name:String)->void:
	_restore_drawer();_clear_rows();settings_page=name;back_row.show();page_title.text=name;tab_strip.hide();menu_scroll.show()
	if name=="Graphics":_graphics_settings()
	elif name=="Music":_mount_tab("Music")
	elif name=="Game Mode":host._refresh_mode_picker();_mount_tab("Gamemodes")
func _graphics_settings()->void:
	_clear_rows()
	var row:=HBoxContainer.new();menu_rows.add_child(row)
	for name in ["Quality","Style"]:
		var b:=_exp_button(row,name,"",_graphics_section.bind(name),false,true);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.toggle_mode=true;b.set_pressed_no_signal(name==graphics_page)
	if graphics_page=="Style":
		for i in range(host.presentation_settings.style_names().size()):
			var b:=_exp_button(menu_rows,host.presentation_settings.style_names()[i],"",_graphics_style.bind(i),false,true);b.toggle_mode=true;b.set_pressed_no_signal(host.presentation_settings.style_index()==i)
	else:
		# Use the original preference schema and settings object, not a separate configuration.
		for spec in host.presentation_settings.GROUPS.Graphics:_graphics_setting(spec)
		_restyle_tree(menu_rows)
func _graphics_setting(spec:Array)->void:
	var key:String=spec[0];var val:Variant=host.presentation_settings.values.get(key,spec[2])
	if spec.size()==3:
		host._check(menu_rows,str(spec[1]),bool(val),_change_graphics.bind(key));return
	var label:=_label(menu_rows,str(spec[1])+"  "+str(val),13)
	var row:=HBoxContainer.new();menu_rows.add_child(row)
	var slider:=HSlider.new();slider.min_value=float(spec[3]);slider.max_value=float(spec[4]);slider.step=float(spec[5]);slider.value=float(val);slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;slider.custom_minimum_size.y=28;row.add_child(slider)
	var numeric:=SpinBox.new();numeric.min_value=slider.min_value;numeric.max_value=slider.max_value;numeric.step=slider.step;numeric.value=float(val);row.add_child(numeric)
	slider.value_changed.connect(func(v):numeric.set_value_no_signal(v);label.text=str(spec[1])+"  "+str(v);_change_graphics(v,key))
	numeric.value_changed.connect(func(v):slider.set_value_no_signal(v);label.text=str(spec[1])+"  "+str(v);_change_graphics(v,key))
func _change_graphics(value:Variant,key:String)->void:
	host.presentation_settings.values[key]=value
	if key=="fps":Engine.max_fps=int(value)
	elif key=="vsync":DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(value) else DisplayServer.VSYNC_DISABLED)
	else:host.presentation_settings.apply_graphics(host)
	host.presentation_settings.save()
func _graphics_section(name:String)->void:
	graphics_page=name;_graphics_settings()
func _graphics_style(index:int)->void:
	host.presentation_settings.select_style(index);host.presentation_settings.save();host.presentation_settings.apply_graphics(host);_graphics_section("Style")
func _catalog_theme()->Theme:
	var t:=Theme.new();t.default_font=bold_font;t.default_font_size=13
	for type in ["Button","CheckButton","CheckBox","OptionButton","Label","LineEdit","TextEdit","SpinBox","RichTextLabel","TabContainer","PopupMenu"]:
		for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_selected_color","font_outline_color","default_color"]:t.set_color(key,type,Color.WHITE)
		for key in ["normal","hover","pressed","hover_pressed","disabled","focus"]:t.set_stylebox(key,type,outline(key in ["hover","pressed","hover_pressed"],false,true))
	for type in ["HSlider","VSlider"]:
		t.set_stylebox("slider",type,outline(false,false,false));t.set_stylebox("grabber_area",type,outline(true,false,true));t.set_stylebox("grabber_area_highlight",type,outline(true,false,true))
	var popup:=outline(false,false,false);popup.bg_color=Color(.10,.11,.13,.98);t.set_stylebox("panel","PopupMenu",popup)
	return t
func _restyle_tree(node:Node)->void:
	if not is_instance_valid(node) or restyled.has(node) or style_pending.has(node):return
	style_pending[node]=true;style_queue.append(node)
	if not style_worker_running:
		style_worker_running=true;_drain_styles.call_deferred()
func _drain_styles()->void:
	while style_cursor<style_queue.size():
		for i in range(12):
			if style_cursor>=style_queue.size():break
			var node:Variant=style_queue[style_cursor];style_cursor+=1;style_pending.erase(node)
			if is_instance_valid(node) and not node.is_queued_for_deletion() and enabled():
				_style_node(node)
		await host.get_tree().process_frame
	style_queue.clear();style_cursor=0
	for node in restyled.keys():
		if not is_instance_valid(node) or node.is_queued_for_deletion():restyled.erase(node)
	style_worker_running=false
func _style_node(node:Node)->void:
	if not node.child_entered_tree.is_connected(_restyle_tree):node.child_entered_tree.connect(_restyle_tree)
	if node is Control and not restyled.has(node):
		var c:=node as Control;var saved:Dictionary={"theme":c.theme,"min":c.custom_minimum_size,"colors":{},"styles":{},"fonts":{},"sizes":{},"backdrops":{}}
		for internal in c.get_children(true):
			if internal is Control and internal.is_in_group("glass_backdrops"):
				saved.backdrops[internal]=internal.visible;internal.hide()
		c.theme=catalog_theme
		if c is Label:
			saved["wrap"]=c.autowrap_mode;c.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if c is GridContainer:
			saved["columns"]=c.columns
			if not expanded_spawn_skin:c.columns=mini(c.columns,2)
		if c is Button or c is Label or c is RichTextLabel or c is LineEdit:
			for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_selected_color","default_color"]:
				saved.colors[key]=c.get_theme_color(key) if c.has_theme_color_override(key) else null;c.add_theme_color_override(key,Color.WHITE)
			saved.fonts["font"]=c.get_theme_font("font") if c.has_theme_font_override("font") else null;c.add_theme_font_override("font",bold_font)
			saved.sizes["font_size"]=c.get_theme_font_size("font_size") if c.has_theme_font_size_override("font_size") else null;c.add_theme_font_size_override("font_size",13)
		if c is Button and c.has_meta("experimental_mode_title"):
			# Darker mode names, brighter descriptions; preserve the original theme on exit.
			for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:c.add_theme_color_override(key,Color(.79,.81,.83))
			c.add_theme_font_size_override("font_size",14)
		if c is Label and c.has_meta("experimental_mode_description"):
			c.add_theme_font_size_override("font_size",12)
		if c is Button:
			for key in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
				saved.styles[key]=c.get_theme_stylebox(key) if c.has_theme_stylebox_override(key) else null;c.add_theme_stylebox_override(key,outline(key in ["hover","pressed","hover_pressed"],false,true))
			saved["clip_text"]=c.clip_text;c.clip_text=true
			saved["overrun"]=c.text_overrun_behavior;c.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			saved["alignment"]=c.alignment;c.alignment=HORIZONTAL_ALIGNMENT_CENTER if c.has_meta("spawn_preview") or c.has_meta("spawn_tab") else HORIZONTAL_ALIGNMENT_LEFT
			saved["tooltip"]=c.tooltip_text
			if c.tooltip_text.is_empty():c.tooltip_text=c.text
			if c is OptionButton:
				saved["fit_longest"]=c.fit_to_longest_item;c.fit_to_longest_item=false
			var min_x:float=minf(c.custom_minimum_size.x,80)
			if c.get_parent() is HFlowContainer or (expanded_spawn_skin and c.get_parent() is HBoxContainer):
				min_x=clampf(bold_font.get_string_size(c.text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+18,45,250)
			if c.has_meta("spawn_preview"):
				c.custom_minimum_size=Vector2(90,saved.min.y)
				for state in ["normal","hover","pressed","hover_pressed"]:
					var card:=outline(state!="normal",false,false);card.bg_color=Color(.16,.18,.20,.84) if state=="normal" else Color(.29,.31,.33,.92);card.border_color=Color(1,1,1,.12);card.set_corner_radius_all(0);c.add_theme_stylebox_override(state,card)
			elif c.has_meta("spawn_tab"):c.custom_minimum_size=saved.min
			else:c.custom_minimum_size=Vector2(min_x,maxf(26,minf(c.custom_minimum_size.y,40)))
		if c is PanelContainer:
			saved.styles["panel"]=c.get_theme_stylebox("panel") if c.has_theme_stylebox_override("panel") else null;c.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		if c is ScrollContainer:
			saved["horizontal"]=c.horizontal_scroll_mode
			if not c.has_meta("spawn_strip"):c.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED if host.catalog!=null and host.catalog.catalog_skin else ScrollContainer.SCROLL_MODE_AUTO
		restyled[c]=saved
	for child in node.get_children():_restyle_tree(child)
func _restore_styles()->void:
	style_queue.clear();style_cursor=0;style_pending.clear()
	for c in restyled:
		if not is_instance_valid(c):continue
		var saved:Dictionary=restyled[c];c.theme=saved.theme;c.custom_minimum_size=saved.min
		if saved.has("wrap"):c.autowrap_mode=saved.wrap
		if saved.has("columns"):c.columns=saved.columns
		if saved.has("clip_text"):c.clip_text=saved.clip_text
		if saved.has("overrun"):c.text_overrun_behavior=saved.overrun
		if saved.has("alignment"):c.alignment=saved.alignment
		if saved.has("tooltip"):c.tooltip_text=saved.tooltip
		if saved.has("fit_longest"):c.fit_to_longest_item=saved.fit_longest
		for plate in saved.backdrops:
			if is_instance_valid(plate):plate.visible=saved.backdrops[plate] and GlassUI.enabled
		if saved.has("horizontal"):c.horizontal_scroll_mode=saved.horizontal
		for key in saved.colors:
			if saved.colors[key]==null:c.remove_theme_color_override(key)
			else:c.add_theme_color_override(key,saved.colors[key])
		for key in saved.styles:
			if saved.styles[key]==null:c.remove_theme_stylebox_override(key)
			else:c.add_theme_stylebox_override(key,saved.styles[key])
		for key in saved.fonts:
			if saved.fonts[key]==null:c.remove_theme_font_override(key)
			else:c.add_theme_font_override(key,saved.fonts[key])
		for key in saved.sizes:
			if saved.sizes[key]==null:c.remove_theme_font_size_override(key)
			else:c.add_theme_font_size_override(key,saved.sizes[key])
	restyled.clear()
func strip_input(event:InputEvent)->bool:
	if not enabled() or not is_instance_valid(tab_strip) or not tab_strip.is_visible_in_tree():strip_pointer=-2;return false
	var id:int=-2;var pressed:=false;var moving:=false;var pos:=Vector2.ZERO
	if event is InputEventScreenTouch:id=event.index;pressed=event.pressed;pos=event.position
	elif event is InputEventScreenDrag:id=event.index;moving=true;pos=event.position
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:id=-1;pressed=event.pressed;pos=event.position
	elif event is InputEventMouseMotion:id=-1;moving=true;pos=event.position
	else:return false
	if strip_pointer==-2:
		if moving or not pressed or not tab_strip.get_global_rect().has_point(pos):return false
		strip_pointer=id;strip_start=pos;strip_scroll_start=tab_strip.scroll_horizontal;strip_dragged=false;strip_candidate=""
		for name in tab_buttons_catalog:
			if tab_buttons_catalog[name].get_global_rect().has_point(pos):strip_candidate=name;break
		return true
	if id!=strip_pointer:return false
	if moving:
		if pos.distance_to(strip_start)>8:strip_dragged=true
		if strip_dragged:tab_strip.scroll_horizontal=strip_scroll_start-roundi(pos.x-strip_start.x)
		return true
	if not pressed:
		var name:=strip_candidate;var click:=not strip_dragged and pos.distance_to(strip_start)<=8 and tab_strip.get_global_rect().has_point(pos)
		strip_pointer=-2;strip_candidate=""
		if click and not name.is_empty() and tab_buttons_catalog[name].get_global_rect().has_point(pos):_select_catalog_tab(name)
	return true
func _menu_tool(tool:String)->void:
	_close_menu();_tool(tool)
func _place_exp(b:Button,at:Vector2,wh:Vector2,tilt:float=0.0)->void:
	b.position=at;b.size=wh;b.pivot_offset=b.size*0.5;b.rotation=tilt
func menu_width()->float:return minf(layer.size.x*0.43,300.0) if is_instance_valid(layer) else 0.0
func menu_shift()->float:return menu_width()*menu_fraction if enabled_now else 0.0
func _positions()->void:
	if not is_instance_valid(layer):return
	var w:=layer.size.x;var h:=layer.size.y;var d:=clampf(h*0.077,34,54);var gap:=maxf(9,h*0.015);var margin:=gap+3
	var shift:=menu_shift();var pane_w:=menu_width()
	menu_panel.position=Vector2(shift-pane_w,0);menu_panel.size=Vector2(pane_w,h);menu_panel.visible=menu_open or menu_fraction>0.001
	menu_blur.position=menu_panel.position;menu_blur.size=menu_panel.size;menu_blur.visible=menu_panel.visible
	(menu_blur.material as ShaderMaterial).set_shader_parameter("reveal",menu_fraction)
	# Keep the spatial gradient while the panel slides in/out.
	fade.hide();fade.color.a=0.0
	var bg:=menu_panel.get_theme_stylebox("panel") as StyleBoxTexture
	bg.modulate_color=Color(1,1,1,menu_fraction)
	var base:float=clampf(h/720.0,0.55,1.4)*0.85
	var available:float=maxf(1.0,minf(h/((77.0+63.0*MAIN_TOOLS.size())*base),w/(430.0*base)))
	var k:float=base*minf(touch_scale(),available)
	var menu_size:=Vector2(87,81)*k
	_place_exp(exp_controls.Menu,Vector2(shift,0),menu_size)
	exp_controls.Menu.add_theme_font_size_override("font_size",maxi(12,roundi(26*k)))
	var right:=w-77*k
	for key in ["Reveal","Speed","Camera","Pause","Fighting"]:
		var b:Button=exp_controls[key];var wh:Vector2=shell(str(key).to_lower()).get_size()*k
		var x:float={"Reveal":w-77*k,"Speed":w-145*k,"Camera":w-207*k,"Pause":w-273*k,"Fighting":w-339*k}[key]
		_place_exp(b,Vector2(x,0),wh)
		b.add_theme_font_size_override("font_size",maxi(12,roundi(20*k)))
		b.add_theme_constant_override("icon_max_width",maxi(10,roundi(20*k)))
	for i in range(MAIN_TOOLS.size()):
		var b:Button=exp_tools[MAIN_TOOLS[i]];var reveal:float=clampf(slide*1.6-float(i)*0.12,0,1);b.visible=reveal>0.02;b.modulate.a=reveal
		_place_exp(b,Vector2(w-74*k,(77+63*i*reveal)*k),Vector2(74,63)*k)
		b.add_theme_constant_override("icon_max_width",maxi(10,roundi(20*k)))
	var cube:float=44*k
	var idx:int=0
	for name in revamp_buttons:
		var b:Button=revamp_buttons[name]
		b.visible=host.session_mode==0 and slide>0.95 and (idx==0 or revamp_slide>0.02)
		b.modulate.a=1.0 if idx==0 else revamp_slide
		_place_exp(b,Vector2(w-74*k-cube-5*k,(77*k)+idx*(cube+5*k)*revamp_slide),Vector2.ONE*cube)
		idx+=1
	_position_tool_tuning()
	speed_panel.position=Vector2(w-158*k,79*k);speed_panel.size=Vector2(72,0);speed_panel.visible=speed_open
func layout(root:Control,is_hidden:bool)->void:
	if not is_instance_valid(layer):super.layout(root,is_hidden);return
	enabled_now=enabled()
	_sync_expanded_spawn()
	if not enabled_now:
		if menu_tween!=null and menu_tween.is_valid():menu_tween.kill()
		if rail_tween!=null and rail_tween.is_valid():rail_tween.kill()
		slide=1.0 if tools_open else 0.0
		_close_tool_tuning();_restore_drawer();layer.hide();menu_open=false;menu_fraction=0;speed_open=false;super.layout(root,is_hidden or host.session_mode==3);return
	overlay.hide();layer.visible=not is_hidden and not expanded_spawn_skin;rail_width=0.0;header_height=0.0;tab_height=0.0
	if is_hidden:_close_tool_tuning();_restore_drawer();menu_open=false;menu_fraction=0;speed_open=false
	_positions();refresh()
func _sync_expanded_spawn()->void:
	if not is_instance_valid(host.drawer) or host.catalog==null or host.catalog.panel==null:return
	var wanted:bool=enabled() and host.catalog.expanded and host.drawer.visible and host.drawer_tabs.current_tab==host.tab_index.get("Spawn",-1)
	if wanted==expanded_spawn_skin:return
	if wanted:
		_restore_styles();expanded_spawn_skin=true
		drawer_original_style=host.drawer.get_theme_stylebox("panel")
		var dark:=StyleBoxFlat.new();dark.bg_color=Color(.055,.06,.07,.98);dark.set_content_margin_all(12);dark.set_corner_radius_all(0)
		host.drawer.add_theme_stylebox_override("panel",dark);host.catalog.set_catalog_skin(true)
		_restyle_tree(host.drawer_tabs.get_tab_control(host.drawer_tabs.current_tab))
	else:
		_restore_styles();expanded_spawn_skin=false
		if drawer_original_style!=null:host.drawer.add_theme_stylebox_override("panel",drawer_original_style)
		if not embedded() and not enabled():host.catalog.set_catalog_skin(false)
func refresh()->void:
	if (embedded() and enabled() and menu_open) or expanded_spawn_skin:
		var page:Control=embedded_page if embedded() else host.drawer_tabs.get_tab_control(host.drawer_tabs.current_tab)
		if is_instance_valid(page):_restyle_tree(page)
	if not is_instance_valid(layer) or not enabled():super.refresh();return
	if not enabled_now:return
	exp_controls.Menu.text="+";exp_controls.Menu.tooltip_text="Close menu" if menu_open else "Open menu";exp_controls.Reveal.text="⌃" if tools_open else "⌄";exp_controls.Speed.text=str(host.speed)+"×"
	var is_running:bool=host.running
	exp_controls.Pause.text="Ⅱ" if is_running else "▶"
	exp_controls.Camera.tooltip_text="Freecam" if host.free_move else "Follow"
	exp_controls.Pause.tooltip_text="Pause" if is_running else "Resume"
	exp_controls.Fighting.tooltip_text="Enable fighting" if host.fighting_disabled else "Disable fighting"
	exp_controls.Fighting.set_pressed_no_signal(host.fighting_disabled)
	exp_controls.Fighting.icon=preload("res://assets/ui/polished/fighting_off.svg") if host.fighting_disabled else preload("res://assets/ui/polished/fighting.svg")
	speed_panel.visible=speed_open
	for name in exp_tools:exp_tools[name].set_pressed_no_signal(host.tool==name)
	for name in revamp_buttons:
		if name!="+":revamp_buttons[name].set_pressed_no_signal(host.tool==name)
func covers(pos:Vector2)->bool:
	if not enabled():return super.covers(pos)
	if not is_instance_valid(layer) or not layer.is_visible_in_tree():return false
	for b in exp_controls.values()+exp_tools.values()+revamp_buttons.values()+[menu_panel,speed_panel,tuning_panel]:
		if b.is_visible_in_tree() and Rect2(Vector2.ZERO,b.size).has_point(b.get_global_transform_with_canvas().affine_inverse()*pos):return true
	return false

# Borrow the real tuning page: callbacks, weapon choices and values stay shared.
func _position_tool_tuning()->void:
	if not is_instance_valid(tuning_panel) or not tuning_panel.visible:return
	var anchor:Button=revamp_buttons.get(tuning_tool,exp_tools.get(tuning_tool,exp_tools.Grab))
	var width:float=minf(270.0,maxf(170.0,layer.size.x-anchor.size.x-18.0))
	tuning_panel.size=Vector2(width,minf(350.0,layer.size.y-16.0))
	tuning_panel.position=Vector2(maxf(4.0,anchor.position.x-tuning_panel.size.x-8.0),clampf(anchor.position.y,8.0,maxf(8.0,layer.size.y-tuning_panel.size.y-8.0)))
func _build_tool_tuning()->void:
	tuning_panel=PanelContainer.new();tuning_panel.name="CompactToolTuning";layer.add_child(tuning_panel)
	tuning_panel.minimum_size_changed.connect(_position_tool_tuning,CONNECT_DEFERRED)
	var bg:=outline();bg.bg_color=Color(.06,.075,.09,.96);bg.set_content_margin_all(8);tuning_panel.add_theme_stylebox_override("panel",bg)
	var col:=VBoxContainer.new();tuning_panel.add_child(col)
	var header:=HBoxContainer.new();col.add_child(header)
	tuning_title=_label(header,"",14);tuning_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_exp_button(header,"×","",_close_tool_tuning)
	tuning_slot=VBoxContainer.new();tuning_slot.size_flags_vertical=Control.SIZE_EXPAND_FILL;col.add_child(tuning_slot)
	tuning_panel.hide()
func _toggle_tool_tuning(name:String)->void:
	if tuning_panel.visible and tuning_tool=={"Grab tuning":"Grab","Gun tuning":"Shoot","Push tuning":"Push","Balloon tuning":"Balloon","Rope tuning":"Rope","Explosion tuning":"Explosion"}.get(name,"Grab"):
		_close_tool_tuning();return
	_close_tool_tuning();_close_menu();speed_open=false
	tuning_tool={"Grab tuning":"Grab","Gun tuning":"Shoot","Push tuning":"Push","Balloon tuning":"Balloon","Rope tuning":"Rope","Explosion tuning":"Explosion"}.get(name,"Grab")
	_tool(tuning_tool)
	var page:Control=host.drawer_tabs.get_tab_control(host.tab_index[name])
	tuning_page=page.get_child(0);tuning_home=tuning_page.get_parent();tuning_home_index=tuning_page.get_index()
	tuning_page.reparent(tuning_slot,false);tuning_page.show();tuning_page.custom_minimum_size=Vector2.ZERO
	tuning_title.text=name
	tuning_panel.show();_restyle_tree(tuning_page);_positions()
func _close_tool_tuning()->void:
	if is_instance_valid(tuning_home) and is_instance_valid(tuning_page):
		tuning_page.reparent(tuning_home,false);tuning_home.move_child(tuning_page,tuning_home_index)
	tuning_home=null;tuning_page=null;tuning_tool=""
	if is_instance_valid(tuning_panel):tuning_panel.hide()

func tool_tuning_open()->bool:return is_instance_valid(tuning_panel) and tuning_panel.visible
