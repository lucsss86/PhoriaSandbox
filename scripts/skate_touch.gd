extends Control
## Independent multitouch analog sticks. No input capture outside the visible controls.
var mode
var glass
const INK=Color(0.17,0.23,0.29,0.94)
const BASE=Color(0.94,0.96,0.98,0.78)
const EDGE=Color(0.45,0.65,0.82,0.85)
var regions:Dictionary={}
var move_center:=Vector2.ZERO
var flick_center:=Vector2.ZERO
var radius:=64.0
var button_radius:=25.0
const CONFIG="user://skate-touch-layout.cfg"
var profiles:Dictionary={"board":{},"foot":{}}
var backup:Dictionary={}
var editing:=false
var edit_profile:="board"
var selected_control:=""
var edit_pointer:=-999
var gesture_menu:=false
var gesture_mouse:=""
var menu_regions:Dictionary={}
func _profile()->String:
	if editing:return edit_profile
	return "foot" if mode!=null and mode.packet.size()==206 and mode.packet[0]>0.5 else "board"
func _load_layout()->void:
	var cfg:=ConfigFile.new()
	if cfg.load(CONFIG)!=OK:return
	for key in profiles:
		var saved:Variant=cfg.get_value("layout",key,{})
		if saved is Dictionary:profiles[key]=saved
func begin_edit()->void:
	if editing:return
	backup=profiles.duplicate(true);edit_profile=_profile();editing=true;gesture_menu=false;selected_control="";edit_pointer=-999;queue_redraw()
func cancel_editor()->void:
	if editing:profiles=backup.duplicate(true)
	editing=false;edit_pointer=-999;selected_control="";gesture_menu=false;gesture_mouse="";queue_redraw()
func _save_layout()->void:
	var cfg:=ConfigFile.new()
	for key in profiles:cfg.set_value("layout",key,profiles[key])
	if cfg.save(CONFIG)==OK:editing=false;backup.clear();selected_control="";edit_pointer=-999
	queue_redraw()
func toggle_gestures()->void:
	gesture_menu=not gesture_menu;queue_redraw()
func close_gestures()->void:
	gesture_menu=false;gesture_mouse="";queue_redraw()
	if mode!=null:mode.layout()
func _edit_buttons()->void:
	menu_regions.clear()
	var keys:Array=["Save","Reset","Cancel","Board/Foot","Size −","Size +"]
	var w:float=minf(112.0,(size.x-20.0)/float(keys.size()));var x:float=(size.x-w*keys.size())*0.5
	for i in range(keys.size()):menu_regions[keys[i]]=Rect2(x+i*w+2,8,w-4,38)
func _edit_action(action:String)->void:
	match action:
		"Save":_save_layout()
		"Reset":profiles[edit_profile]={};selected_control=""
		"Cancel":cancel_editor()
		"Board/Foot":edit_profile="foot" if edit_profile=="board" else "board";selected_control=""
		"Size −","Size +":
			if regions.has(selected_control):
				var data:Array=regions[selected_control];var center:Vector2=data[0];var old:Vector3=profiles[edit_profile].get(selected_control,Vector3(center.x/maxf(size.x,1.0),center.y/maxf(size.y,1.0),1.0))
				old.z=clampf(old.z+(0.12 if action=="Size +" else -0.12),0.55,1.8);profiles[edit_profile][selected_control]=old
	queue_redraw()
func editor_input(event:InputEvent)->bool:
	if not visible:return false
	var touch:bool=event is InputEventScreenTouch
	var mouse:bool=event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=-1
	if not editing:
		# Desktop can operate the utility menu; ordinary skating mouse input remains untouched.
		if mouse:
			if not event.pressed and not gesture_mouse.is_empty():mode._hold(gesture_mouse,false);gesture_mouse="";queue_redraw();return true
			if event.pressed:
				var a:String=hit(event.position)
				if a=="Layout":mode.reset_touch();begin_edit();return true
				if a=="Gestures":
					if gesture_menu:close_gestures()
					else:mode.reset_touch();toggle_gestures()
					return true
				if a.begins_with("Gesture "):gesture_mouse=a;mode.queue_gesture(a);queue_redraw();return true
				if gesture_menu:close_gestures();return true
		return false
	if event is InputEventKey:
		if event.pressed and event.keycode==KEY_ESCAPE:cancel_editor()
		return true
	var move:bool=event is InputEventScreenDrag or (event is InputEventMouseMotion and event.device!=-1)
	if not (touch or mouse or move):return false
	var id:int=event.index if touch or event is InputEventScreenDrag else -100
	var point:Vector2=get_global_transform_with_canvas().affine_inverse()*event.position
	if touch or mouse:
		if event.pressed:
			if edit_pointer!=-999:return true
			_edit_buttons()
			for a in menu_regions:
				if menu_regions[a].has_point(point):_edit_action(str(a));return true
			var action:String=hit(event.position)
			if not action.is_empty():selected_control=action;edit_pointer=id
		elif edit_pointer==id:edit_pointer=-999
	elif move and edit_pointer==id and regions.has(selected_control):
		var r:float=float(regions[selected_control][1]);var center:Vector2=point.clamp(Vector2(r,r+48.0),size-Vector2(r,r));var prev:Vector3=profiles[edit_profile].get(selected_control,Vector3(0,0,1))
		profiles[edit_profile][selected_control]=Vector3(center.x/maxf(size.x,1.0),center.y/maxf(size.y,1.0),prev.z)
	queue_redraw();return true
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	glass=GlassUI.batch(self)
	_load_layout()
	resized.connect(queue_redraw)
func _outline_enabled()->bool:return mode!=null and bool(mode.host.presentation_settings.values.get("experimental_ui",false))
func _layout()->void:
	var short:=minf(size.x,size.y)
	radius=clampf(short*0.108,38.0,82.0)
	button_radius=clampf(short*0.052,24.0,38.0)
	if _outline_enabled() and not editing:
		radius*=0.80;button_radius*=0.72
	var margin:=maxf(15.0,short*0.035)
	move_center=Vector2(margin+radius,size.y-margin-radius)
	flick_center=Vector2(size.x-margin-radius,size.y-margin-radius)
	regions.clear()
	regions["Move"]=[move_center,radius]
	regions["Flick"]=[flick_center,radius]
	var foot:bool=_profile()=="foot"
	var row:=size.y-margin-radius*2.0-button_radius-12.0
	var step:=button_radius*2.25
	var left:Array=["Run","Drop","Throw"] if foot else ["Push","Brake","LT","RT"]
	var right:Array=["Jump","Off / on","Bail"] if foot else ["Ollie","Off / on","Bail"]
	for i in range(left.size()):
		regions[left[i]]=[Vector2(margin+button_radius+i*step,row),button_radius]
	for i in range(right.size()):
		regions[right[i]]=[Vector2(size.x-margin-button_radius-i*step,row),button_radius]
	if not foot:
		regions["Kickflip"]=[Vector2(flick_center.x-radius-button_radius-12,flick_center.y+button_radius),button_radius]
		regions["Heelflip"]=[Vector2(flick_center.x-radius-button_radius-12,flick_center.y-button_radius*1.3),button_radius]
		regions["Grab"]=[Vector2(flick_center.x-radius-button_radius-12,flick_center.y-button_radius*3.55),button_radius]
		regions["LB"]=[Vector2(move_center.x+radius+button_radius+12,move_center.y-button_radius),button_radius]
		regions["RB"]=[Vector2(move_center.x+radius+button_radius+12,move_center.y+button_radius*1.25),button_radius]
	regions["Layout"]=[Vector2(size.x-button_radius-12,button_radius+12),button_radius]
	regions["Gestures"]=[Vector2(size.x-button_radius*3.4-12,button_radius+12),button_radius]
	if _outline_enabled() and not editing:
		regions["Layout"]=[Vector2(size.x*.57,button_radius+16),button_radius]
		regions["Gestures"]=[Vector2(size.x*.48,button_radius+16),button_radius]
	var saved:Dictionary=profiles[_profile()]
	for action in regions:
		var region_data:Array=regions[action]
		if saved.has(action) and saved[action] is Vector3:
			var v:Vector3=saved[action];var r:float=minf(float(region_data[1])*clampf(v.z,0.55,1.8),minf(size.x,size.y)*0.25)
			region_data=[Vector2(v.x*size.x,v.y*size.y).clamp(Vector2.ONE*r,size-Vector2.ONE*r),r];regions[action]=region_data
	if _outline_enabled() and not editing and mode.host.drawn_ui!=null:
		var shift:float=mode.host.drawn_ui.menu_shift()
		for action in regions:
			var d:Array=regions[action]
			if Vector2(d[0]).x<size.x*.45:regions[action]=[Vector2(minf(Vector2(d[0]).x+shift,size.x*.67),Vector2(d[0]).y),d[1]]
	move_center=regions["Move"][0];flick_center=regions["Flick"][0]
	if gesture_menu and not editing:
		# A separate modal layout avoids overlapping the live skating controls.
		regions.clear()
		var c:=size*0.5
		var gr:float=minf(button_radius*1.25,minf(size.x,size.y)/8.0)
		var step_g:float=gr*2.35
		regions["Gestures"]=[c,gr]
		for pair in [["Gesture Up",Vector2.UP],["Gesture Down",Vector2.DOWN],["Gesture Left",Vector2.LEFT],["Gesture Right",Vector2.RIGHT]]:regions[pair[0]]=[c+pair[1]*step_g,gr]
func hit(global_pos:Vector2)->String:
	_layout()
	var p:=get_global_transform_with_canvas().affine_inverse()*global_pos
	for a in regions:
		var data:Array=regions[a]
		var d:Vector2=p-Vector2(data[0]);var local:Vector2=d.rotated(-GlassUI.tilt(str(a)))
		if d.length()<=float(data[1]) or maxf(absf(local.x),absf(local.y))<=float(data[1])*0.88:return str(a)
	return ""
func axis(a:String,global_pos:Vector2)->Vector2:
	_layout()
	var c:Vector2=move_center if a=="Move" else flick_center
	var p:=get_global_transform_with_canvas().affine_inverse()*global_pos
	return ((p-c)/maxf(float(regions[a][1]),1.0)*Vector2(1,-1)).limit_length(1.0)
func _draw()->void:
	if mode==null or not is_instance_valid(glass):return
	glass.begin()
	_layout()
	var font:=ThemeDB.fallback_font
	if gesture_menu and not editing:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.04,0.08,0.13,0.48))
		var title:="GESTURES"
		var tw:float=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		draw_string(font,Vector2((size.x-tw)*0.5,maxf(22.0,size.y*0.5-button_radius*4.6)),title,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color.WHITE)
	for a in regions:
		var data:Array=regions[a];var c:Vector2=data[0];var r:float=data[1]
		var pressed:bool=mode.down.has(a) or a in mode.touch_actions.values()
		if _outline_enabled():
			if a in ["Move","Flick"]:
				pass # Analog base and thumb are drawn together below.
			else:
				draw_texture_rect(preload("res://assets/ui/experimental_exact/rail_2.png"),Rect2(c-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(0.78,0.78,0.78) if pressed else Color.WHITE)
		else:glass.plate(c,r*0.88,Color(0.69,0.84,0.97,0.68) if pressed else Color(1,1,1,0.40),GlassUI.tilt(str(a)))
		var label:String={"Layout":"⚙","Gestures":"Gestures","Gesture Up":"↑","Gesture Down":"↓","Gesture Left":"←","Gesture Right":"→"}.get(a,a)
		if gesture_menu and a=="Gestures":label="Close"
		if editing and a==selected_control:draw_arc(c,r+3,0,TAU,32,Color(0.3,0.8,1.0),3.0,true)
		if a=="Move" or a=="Flick":
			var v:Vector2=mode.left_axis if a=="Move" else mode.right_axis
			if not _outline_enabled():
				for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:draw_line(c+dir*r*0.70,c+dir*r*0.90,EDGE,1.5,true)
			if _outline_enabled():
				preload("res://scripts/experimental_ui.gd").draw_round_stick(self,c,r,v*Vector2(1,-1))
			else:glass.plate(c+v*Vector2(1,-1)*r*0.65,r*0.30,Color(0.78,0.89,0.98,0.60),GlassUI.tilt(str(a)+"Knob"))
			label="STEER / MOVE" if a=="Move" else "FLICK-IT"
			var w:float=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
			draw_string(font,c+Vector2(-w*0.5,r+15),label,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE if _outline_enabled() else INK)
		else:
			var fs:int=13 if a.length()>6 else 15
			var w:float=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
			draw_string(font,c+Vector2(-w*0.5,fs*0.34),label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color.WHITE if _outline_enabled() else INK)

	glass.finish()
	if editing:
		_edit_buttons()
		for a in menu_regions:
			var box:Rect2=menu_regions[a];draw_rect(box,Color(0.04,0.09,0.14,0.95));var fs:=15;var text:String=str(a);var w:float=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
			draw_string(font,box.position+Vector2((box.size.x-w)*0.5,25),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color.WHITE)
		var msg: String="Editing "+edit_profile+" controls • Drag controls, select to resize"
		draw_string(font,Vector2(16,68),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
