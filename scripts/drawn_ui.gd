extends RefCounted
const UI=preload("res://scripts/editor_theme.gd")
## Exact transparent artwork and placement from the user's 1320 x 720 drawing.
var host
var overlay:Control
var rail_buttons:Dictionary={}
var tab_buttons:Dictionary={}
var controls:Dictionary={}
var click_audio:AudioStreamPlayer
var expanded:=false
var hidden:=false
var art_scale:=1.0
var rail_width:=80.0
var header_height:=40.0
var tab_height:=170.0
var long_press_seconds:=0.48
const TOOL_RECTS={"Push":Rect2(0,27,70,69),"Shoot":Rect2(0,96,75,69),"Grab":Rect2(0,165,75,67),"Spawn":Rect2(0,232,75,68),"Walk":Rect2(0,300,75,65),"Look":Rect2(0,365,75,67),"Remove":Rect2(0,433,70,59),"Body Parts":Rect2(0,492,75,59),"Tools":Rect2(0,551,75,59)}
const PRIMARY_TABS=["Scene","Character","Reactions"]
const PRIMARY_Y=[612.0,648.0,684.0]
const PRIMARY_H=34.0
const TAB_Y=[554.0,594.0,632.0,672.0]
const TAB_H=[36.0,36.0,37.0,37.0]
func _init(studio)->void:host=studio
func _art(name:String)->Texture2D:
	if name=="Fighting":return preload("res://assets/ui/polished/fighting.svg")
	if name=="Body Parts":return preload("res://assets/ui/polished/exact_BodyParts.svg")
	if name=="Tools":return preload("res://assets/ui/polished/exact_Tools.svg")
	return load("res://assets/ui/polished/exact_"+name+".png") as Texture2D
func _feedback(b:Button)->void:
	if is_instance_valid(click_audio):
		click_audio.pitch_scale=randf_range(0.94,1.06);click_audio.play()
	b.pivot_offset=b.size*0.5
	if b.has_meta("click_tween"):
		var old:Tween=b.get_meta("click_tween")
		if old!=null and old.is_valid():old.kill()
	var flash:ColorRect=b.get_node("Flash")
	b.scale=Vector2.ONE*0.92;flash.color=Color(1,1,1,0.20)
	var tween:=b.create_tween().set_parallel(true);b.set_meta("click_tween",tween)
	tween.tween_property(b,"scale",Vector2.ONE,0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(flash,"color",Color(1,1,1,0),0.18)
func _button(label:String,art:String,action:Callable,tuning:String="",tab_label:bool=false)->Button:
	var b:=Button.new();b.text="";b.tooltip_text=label+ (" — hold for tuning" if not tuning.is_empty() else "")
	b.focus_mode=Control.FOCUS_NONE;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:b.add_theme_stylebox_override(state,UI.card(Color(0.96,0.97,0.98,0.91) if state not in ["pressed","hover_pressed"] else Color(0.82,0.91,0.99),state in ["pressed","hover_pressed"]))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	overlay.add_child(b)
	var tex:=TextureRect.new();tex.name="Artwork";tex.texture=_art(art);tex.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;tex.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;tex.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(tex);tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);tex.offset_left=5;tex.offset_right=-5;tex.offset_top=5;tex.offset_bottom=-5;tex.visible=not tab_label
	if tab_label:
		var text:=Label.new();text.name="TabName";text.text=label;text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;text.clip_text=true;text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;text.mouse_filter=Control.MOUSE_FILTER_IGNORE;text.add_theme_color_override("font_color",UI.INK);b.add_child(text);text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var flash:=ColorRect.new();flash.name="Flash";flash.color=Color(1,1,1,0);flash.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(flash);flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var press:Dictionary={"active":false,"long":false,"serial":0}
	b.button_down.connect(func():
		_feedback(b);press["active"]=true;press["long"]=false;press["serial"]=int(press["serial"])+1
		if tuning.is_empty():return
		var serial:int=press["serial"]
		host.get_tree().create_timer(long_press_seconds).timeout.connect(func():
			if is_instance_valid(b) and bool(press["active"]) and int(press["serial"])==serial:
				press["long"]=true;_toggle(tuning)))
	b.button_up.connect(func():press["active"]=false)
	b.pressed.connect(func():
		if not bool(press["long"]):action.call()
		refresh())
	return b
func _toggle(name:String)->void:
	if name=="Skate 3":
		host._open_named("Skate 3");refresh();return
	if name=="Animator":
		host._toggle_animator();refresh();return
	if host.dock_visible and host.drawer_tabs.current_tab==host.tab_index.get(name,-1):host._toggle_dock()
	else:host._open_named(name)
	refresh()
func _tool(name:String)->void:
	if name=="Spawn":_toggle("Spawn");return
	if name=="Body Parts":_toggle("Body Parts");return
	if name=="Tools":host._set_tool("Complex Mechanisms");return
	if name=="Shoot":host.floating_aim=true
	host._set_tool(name)
func _more()->void:
	expanded=not expanded;refresh()
	if host.animator!=null:host.animator.layout()
func build(root:Control)->void:
	click_audio=AudioStreamPlayer.new();click_audio.stream=preload("res://assets/sfx/ui_soft_click.wav");click_audio.volume_db=-18;host.add_child(click_audio)
	overlay=Control.new();overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(overlay);overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for name in TOOL_RECTS:
		var tuning:String={"Push":"Push tuning","Shoot":"Gun tuning","Grab":"Grab tuning","Body Parts":"Body Parts","Tools":"Complex Mechanisms"}.get(name,"")
		var label:String={"Walk":"Walk Here","Look":"Look at click","Remove":"Remove clicked","Spawn":"Spawn menu","Shoot":"Gun / shoot"}.get(name,name)
		rail_buttons[name]=_button(label,name,_tool.bind(name),tuning)
		UI.tool_style(rail_buttons[name]);GlassUI.tool_button(rail_buttons[name],name)
	controls["Menu"]=_button("Menu","Menu",_toggle.bind("Quick controls"))
	controls["Pause"]=_button("Pause / resume","Pause",func():
		if host.session_mode==3:host.animator.toggle_play()
		else:host.running=not host.running)
	controls["Fighting"]=_button("Disable fighting","Fighting",host.toggle_fighting)
	controls["Fighting"].toggle_mode=true
	controls["Fighting"].get_node("Artwork").modulate=UI.INK
	controls["Camera"]=_button("Switch camera","Camera",host._toggle_camera)
	controls["Mode"]=_button("Choose gamemode","Mode",host._switch_mode)
	var mode_name:=Button.new()
	mode_name.focus_mode=Control.FOCUS_NONE
	mode_name.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	mode_name.pressed.connect(host._switch_mode)
	overlay.add_child(mode_name);controls["ModeName"]=mode_name
	controls["More"]=_button("More tabs","More",_more)
	host.nav_buttons.clear()
	var i:=0
	for name in host.tab_index.keys():
		var b:=_button(name,"Tab"+str(i%4),_toggle.bind(name),"",true)
		b.toggle_mode=true;tab_buttons[name]=b;host.nav_buttons[name]=b;i+=1
		if name=="Network":
			b.get_node("TabName").add_theme_color_override("font_color",Color(0.43,0.24,0.74))
			b.add_theme_stylebox_override("normal",UI.card(Color(0.89,0.83,0.99,0.98)))
	refresh()
func touch_scale()->float:
	if host.presentation_settings==null:return 1.0
	return clampf(float(host.presentation_settings.values.get("touch_size",50.0))/50.0,0.02,2.0)
func _place(b:Button,rect:Rect2)->void:
	if b.has_meta("glass_tool"):rect=rect.grow(-4.0)
	b.position=rect.position*art_scale;b.size=rect.size*art_scale;b.pivot_offset=b.size*0.5
func layout(root:Control,is_hidden:bool)->void:
	hidden=is_hidden
	# Reference-space placement, scaled together; bottom stack stays anchored to the bottom.
	var base:float=maxf(0.001,minf(root.size.x/1320.0,root.size.y/720.0))
	# Preserve the full classic rail without overlapping its bottom tabs.
	art_scale=base*minf(touch_scale(),maxf(1.0,root.size.y/(720.0*base)))
	rail_width=80.0*art_scale;header_height=40.0*art_scale;tab_height=170.0*art_scale
	overlay.visible=not hidden
	for name in TOOL_RECTS:_place(rail_buttons[name],TOOL_RECTS[name])
	_place(controls["Menu"],Rect2(80,0,94,35));_place(controls["Pause"],Rect2(178,0,37,35))
	_place(controls["Fighting"],Rect2(219,0,36,35));_place(controls["Camera"],Rect2(259,0,36,35));_place(controls["Mode"],Rect2(299,0,36,35))
	var mode_name:Button=controls["ModeName"]
	mode_name.add_theme_font_size_override("font_size",maxi(9,int(15*art_scale)))
	_place(mode_name,Rect2(340,0,155,35))
	var bottom_origin:float=root.size.y/art_scale-720.0
	# Three permanent tabs fit below the Tools rail, even at minimum aspect.
	# Parameters and every other secondary tab live exclusively inside +.
	_place(controls["More"],Rect2(105,PRIMARY_Y[0]+bottom_origin,37,37))
	var extra:=0
	for name in tab_buttons:
		var b:Button=tab_buttons[name]
		var primary:int=PRIMARY_TABS.find(name)
		if primary>=0:
			_place(b,Rect2(0,PRIMARY_Y[primary]+bottom_origin,100,PRIMARY_H))
		else:
			var col:int=floori(float(extra)/4.0);var row:int=extra%4
			_place(b,Rect2(147.0+float(col)*104.0,TAB_Y[row]+bottom_origin,100,TAB_H[row]))
			extra+=1
		var text:Label=b.get_node("TabName");text.add_theme_font_size_override("font_size",maxi(9,int(13*art_scale)))
	if hidden:expanded=false
	refresh()
func refresh()->void:
	if not is_instance_valid(overlay):return
	var active_secondary:String=""
	for name in tab_buttons:
		var b:Button=tab_buttons[name];var active:bool=host.dock_visible and host.drawer_tabs.current_tab==host.tab_index[name]
		b.visible=name in PRIMARY_TABS or expanded
		b.set_pressed_no_signal(active)
		if active and name not in PRIMARY_TABS:active_secondary=name
	controls["More"].tooltip_text=("Close extra tabs" if expanded else "More tabs (+)") + (" • "+active_secondary if not active_secondary.is_empty() else "")
	controls["Pause"].tooltip_text="Pause" if host.running else "Resume"
	controls["Fighting"].set_pressed_no_signal(host.fighting_disabled)
	controls["Fighting"].tooltip_text="Enable fighting" if host.fighting_disabled else "Disable fighting"
	controls["Fighting"].get_node("Artwork").texture=preload("res://assets/ui/polished/fighting_off.svg") if host.fighting_disabled else preload("res://assets/ui/polished/fighting.svg")
	controls["Camera"].tooltip_text="Camera: "+("Free camera" if host.free_move else "First person" if host.sandbox!=null and host.sandbox.player_tools.first_person else "Follow player")
	controls["Mode"].tooltip_text="Choose gamemode: "+host.SESSION_NAMES[host.session_mode]
	controls["ModeName"].text=host.SESSION_NAMES[host.session_mode]+"  ▾"
	# No replacement glyph or permanent selection frame: preserve the reference artwork.
func show_status(_value:String)->void:pass
func covers(pos:Vector2)->bool:
	if not is_instance_valid(overlay) or not overlay.is_visible_in_tree():return false
	for group in [rail_buttons,tab_buttons,controls]:
		for b in group.values():
			if b.is_visible_in_tree() and Rect2(Vector2.ZERO,b.size).has_point(b.get_global_transform_with_canvas().affine_inverse()*pos):return true
	return false
