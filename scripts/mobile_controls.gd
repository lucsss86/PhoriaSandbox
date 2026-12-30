extends Control
## Touch-first HUD. All input ownership stays in studio.gd.
var joystick := Vector2.ZERO
var joystick_only:=false
var experimental_outline:=false
var experimental_art:Dictionary={}
var pressed_actions: Dictionary = {}
var sandbox_mode := false
var offboard_mode := false
var direct_mode:=false
var physical_mode:=false
var stamina:=100.0
var getup_cooldown:float=0.0
var drag_vectors:Dictionary={}
var punch_direction:=""
var punch_last:=Vector2.ZERO
var punch_stamp:=0
var punch_sent:=false
var punch_last_fire:=0
const DRAG_ACTIONS=["PunchStick","LeftHand","RightHand"]
const ART={"Ride":"Taxi","PhysFire":"Grab","Crouch":"Down","Near":"Grab","Far":"Push","Tilt":"Reload","Attack":"Punch","PunchStick":"Punch","LeftHand":"LeftHand","RightHand":"RightHand","BothHands":"Grab","Guard":"Guard","Grab":"Grab","Camera":"Camera","Spawn":"Spawn","Run":"Walk","Throw":"Push","Shoot":"Shoot","Jump":"Jump","Rise":"Jump","Up":"Jump","Down":"Down","Taxi":"Taxi","Brake":"Brake","TaxiGrab":"Grab","Freeze":"Freeze","Unfreeze":"Unfreeze","Reload":"Reload","Rotate":"Reload","Undo":"Undo"}
var artwork:Dictionary={}
var glass
var click_audio:AudioStreamPlayer

# Same normalized position/scale, drag, save/reset/cancel workflow as Skate touch.
const LAYOUT_CONFIG="user://sandbox_touch_layout.cfg"
var layouts:Dictionary={}
var backup_layout:Dictionary={}
var editing:=false
var edit_profile:=""
var edit_selected:=""
var edit_pointer:=-999
var edit_buttons:Dictionary={}
func _profile()->String:
	return ("direct" if direct_mode else "offboard" if offboard_mode else "physical")+":"+("Melee" if melee_weapon else equipped)+(":left" if left_handed else ":right")+(":experimental" if experimental_outline else "")
func load_layout()->void:
	var cfg:=ConfigFile.new()
	if cfg.load(LAYOUT_CONFIG)==OK:layouts=cfg.get_value("touch","profiles",{})
func begin_edit()->void:
	if editing:return
	backup_layout=layouts.duplicate(true);edit_profile=_profile();editing=true;edit_selected="";edit_pointer=-999;reset_controls();_layout()
func cancel_editor()->void:
	if editing:layouts=backup_layout.duplicate(true)
	editing=false;edit_selected="";edit_pointer=-999;_layout()
func _edit_toolbar()->void:
	edit_buttons.clear()
	var labels:Array=["Save","Reset","Cancel","Size -","Size +"]
	var width:float=minf(size.x/5.0,105.0);var start:float=(size.x-width*5.0)*0.5
	for i in range(labels.size()):edit_buttons[labels[i]]=Rect2(start+i*width+2,3,width-4,34)
func _edit_action(action:String)->void:
	match action:
		"Save":
			var cfg:=ConfigFile.new();cfg.set_value("touch","profiles",layouts)
			if cfg.save(LAYOUT_CONFIG)==OK:editing=false;backup_layout.clear();edit_pointer=-999;edit_selected=""
		"Cancel":cancel_editor();return
		"Reset":layouts.erase(edit_profile);edit_selected=""
		"Size -","Size +":
			if edit_selected.is_empty():return
			var data:Array=[center,radius] if edit_selected=="Move" else actions.get(edit_selected,[])
			if data.is_empty():return
			var profile:Dictionary=layouts.get(edit_profile,{})
			var v:Vector3=profile.get(edit_selected,Vector3(data[0].x/maxf(size.x,1),data[0].y/maxf(size.y,1),1))
			v.z=clampf(v.z+(0.12 if action=="Size +" else -0.12),0.55,1.8);profile[edit_selected]=v;layouts[edit_profile]=profile
	_layout()
func editor_input(event:InputEvent)->bool:
	if not editing:return false
	if event is InputEventKey:
		if event.pressed and event.keycode==KEY_ESCAPE:cancel_editor()
		return true
	var id:int=-999;var point:=Vector2.ZERO;var down:=false;var up:=false;var motion:=false
	if event is InputEventScreenTouch:id=event.index;point=event.position;down=event.pressed;up=not event.pressed
	elif event is InputEventScreenDrag:id=event.index;point=event.position;motion=true
	elif event is InputEventMouseButton:
		if event.device==-1:return true
		if event.button_index!=MOUSE_BUTTON_LEFT:return true
		id=-1;point=event.position;down=event.pressed;up=not event.pressed
	elif event is InputEventMouseMotion:
		if event.device==-1:return true
		id=-1;point=event.position;motion=true
	else:return true
	var local:Vector2=point-get_global_rect().position
	if down and edit_pointer==-999:
		_edit_toolbar()
		for action in edit_buttons:
			if edit_buttons[action].has_point(local):_edit_action(action);return true
		edit_selected=hit(point)
		if not edit_selected.is_empty():edit_pointer=id
	elif up and id==edit_pointer:edit_pointer=-999
	elif motion and id==edit_pointer and not edit_selected.is_empty():
		var data:Array=[center,radius] if edit_selected=="Move" else actions.get(edit_selected,[])
		if not data.is_empty():
			var r:float=data[1];var at:Vector2=local.clamp(Vector2(r,r+40.0),size-Vector2.ONE*r)
			var profile:Dictionary=layouts.get(edit_profile,{})
			var v:Vector3=profile.get(edit_selected,Vector3(0,0,1));profile[edit_selected]=Vector3(at.x/maxf(size.x,1),at.y/maxf(size.y,1),v.z);layouts[edit_profile]=profile;_layout()
	return true
func _apply_saved_layout()->void:
	if not sandbox_mode or freecam_mode or taxi_mode:return
	var profile:Dictionary=layouts.get(edit_profile if editing else _profile(),{})
	if profile.has("Move"):
		var v:Vector3=profile.Move;radius=minf(radius*clampf(v.z,0.55,1.8),minf(size.x,size.y)*0.25);center=Vector2(v.x*size.x,v.y*size.y).clamp(Vector2.ONE*radius,size-Vector2.ONE*radius)
	for name in actions:
		if not profile.has(name):continue
		var v:Vector3=profile[name];var r:float=minf(float(actions[name][1])*clampf(v.z,0.55,1.8),minf(size.x,size.y)*0.25)
		actions[name]=[Vector2(v.x*size.x,v.y*size.y).clamp(Vector2.ONE*r,size-Vector2.ONE*r),r]
var freecam_mode:=false
var taxi_mode:=false
var equipped := "Physgun"
var melee_weapon:=false
var weapon_label:="PHYSGUN"
var active_tool := "Grab"
var holding := false
var sprinting := false
var crouching := false
var flying := false
var radius := 70.0
var center := Vector2.ZERO
var actions: Dictionary = {}
var icons: Dictionary = {}
var button_size := 1.0
var effective_button_scale:=1.0
var opacity := 0.72
var left_handed := false
var move_active := false
const INK := Color(0.17,0.23,0.29)
const ICON_PATHS = {
	"Up":"<path d='M12 21V3m-7 7 7-7 7 7'/>",
	"Down":"<path d='M12 3v18m-7-7 7 7 7-7'/>",
	"TaxiGrab":"<path d='M5 13V7a2 2 0 0 1 4 0v5-5a2 2 0 0 1 4 0v6-3a2 2 0 0 1 4 0v5c0 4-2 6-6 6s-6-3-6-8z'/> ",
	"Brake":"<circle cx='12' cy='12' r='9'/><path d='M10 7v10m4-10v10'/>",
	"Taxi":"<path d='M5 17h14M3 12l3-6h12l3 6v6H3zM6 14h2m8 0h2'/>",
	"Attack":"<circle cx='12' cy='12' r='7'/><path d='M12 2v5m0 10v5M2 12h5m10 0h5'/>",
	"Jump":"<path d='M12 21V4m-7 7 7-7 7 7M5 21h14'/>",
	"Run":"<circle cx='15' cy='4' r='2'/><path d='m7 10 5-4 4 6 5 1M12 10l-3 7-6 3m8-7 6 4 1 4'/>",
	"Equip":"<circle cx='12' cy='12' r='9'/><circle cx='12' cy='12' r='3'/><path d='M12 3v6m0 6v6M3 12h6m6 0h6'/>",
	"Freeze":"<path d='M12 2v20M3.3 7l17.4 10M3.3 17 20.7 7M9 4l3 3 3-3M9 20l3-3 3 3'/>",
	"Unfreeze":"<rect x='5' y='11' width='14' height='10' rx='2'/><path d='M8 11V7a4 4 0 0 1 8 0'/>",
	"Spawn":"<path d='M4 7l8-4 8 4v10l-8 4-8-4zM4 7l8 4 8-4m-8 4v10'/><path d='M19 2v5m-2-2h4'/>",
	"Throw":"<path d='M3 12h12m-5-5 5 5-5 5M18 4v16'/>",
	"Rotate":"<path d='M20 8a8 8 0 1 0 0 8m0-14v6h-6'/>",
	"Reload":"<path d='M20 9a8 8 0 1 0-1 9M20 3v6h-6'/>",
	"Grab":"<path d='M7 13V6a2 2 0 0 1 4 0v5-7a2 2 0 0 1 4 0v7-5a2 2 0 0 1 4 0v9c0 4-3 7-7 7h-1c-3 0-5-2-7-5l-1-2a2 2 0 0 1 3-2l1 2'/>",
	"Camera":"<rect x='3' y='6' width='18' height='13' rx='2'/><circle cx='12' cy='12.5' r='4'/><path d='M8 6l2-3h4l2 3'/>",
	"Push":"<path d='M3 12h17m-7-7 7 7-7 7'/>",
	"Shoot":"<circle cx='12' cy='12' r='7'/><path d='M12 2v5m0 10v5M2 12h5m10 0h5'/>",
	"Rise":"<path d='M12 21V4m-7 7 7-7 7 7M5 21h14'/>",
	"Undo":"<path d='M9 5 3 11l6 6M3 11h11a5 5 0 0 1 5 5v3'/>",
	"Gestures":"<circle cx='12' cy='12' r='9'/><path d='M12 3v6m0 6v6M3 12h6m6 0h6'/>",
	"Climb":"<path d='M5 21V3m14 18V3M5 7h14M5 12h14M5 17h14'/>",
	"Ragdoll":"<g transform='rotate(66 12 12)'><path d='M9 4Q9 1 12 1Q15 1 15 4Q15 7 12 7Q9 7 9 4ZM9 8Q7 8 5 12L3 15Q4 17 6 16L9 12L9 16L6 20Q7 22 9 22L12 18L15 22Q18 22 18 20L15 15L15 12L18 16Q20 17 21 15L18 10Q17 8 15 8Z'/></g>" ,
	"PoseWheel":"<circle cx='12' cy='12' r='9'/><path d='M12 3v18M3 12h18'/>",
	"HoldPose":"<circle cx='12' cy='5' r='3'/><path d='M12 8v8m-7-5h14M8 21l4-5 4 5'/>",
	"Flight":"<path d='M12 3l9 14-9-4-9 4z'/>",
	"Layout":"<rect x='4' y='4' width='16' height='16' rx='2'/><path d='M9 12h6m-3-3v6M4 8h3m10 8h3'/>",
	"ActiveRagdoll":"<g transform='rotate(-15 12 12)'><path d='M9 4Q9 1 12 1Q15 1 15 4Q15 7 12 7Q9 7 9 4ZM9 8Q7 8 5 10L2 7Q0 8 1 10L5 14L9 12L9 16L5 20Q6 22 8 22L12 18L15 22Q18 22 19 20L15 15L15 12L19 13L23 8Q22 6 20 8L18 10L15 8Z'/><path d='M2 3L4 4M20 2L18 4'/></g>",
	"Dive":"<g transform='rotate(-25 12 12)' fill='#2b3946' stroke-width='0.55'><ellipse cx='17.2' cy='9' rx='2.5' ry='2.8'/><path d='M3 12.8L9 10.2Q11 8.8 14 9.5L16 11.5Q15 13.5 11 14L4 17Q1 17 2 15L7 12.9L3 14Q1 14 3 12.8Z'/><path d='M13 10L20 10L23 7.8Q24 7.5 24 9L21 12L15 12.5Z'/></g>",
	"GetUp":"<path d='M4 20h16M12 17V4m-5 5 5-5 5 5'/><circle cx='5' cy='15' r='2.2'/><path d='M8 15l5 2 5-3'/>" ,
	"Release":"<path d='M12 3v17m-7-7 7 7 7-7'/>",
}
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	glass=GlassUI.batch(self)
	for key in ICON_PATHS:
		var im:=Image.new()
		var svg:String="<svg xmlns='http://www.w3.org/2000/svg' width='64' height='64' viewBox='0 0 24 24'><g fill='none' stroke='#2b3946' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'>"+ICON_PATHS[key]+"</g></svg>"
		if im.load_svg_from_string(svg)==OK:icons[key]=ImageTexture.create_from_image(im)
	for name in ART:
		artwork[name]=load("res://assets/ui/polished/exact_"+ART[name]+".png")
	click_audio=AudioStreamPlayer.new();click_audio.stream=preload("res://assets/sfx/ui_soft_click.wav");click_audio.volume_db=-20;add_child(click_audio)
	resized.connect(_layout)
	load_layout();_layout()
func _layout()->void:
	var short_side:=minf(size.x,size.y)
	radius=clampf(short_side*0.17,42.0,105.0)
	var margin:=maxf(18.0,short_side*0.045)
	center=Vector2(radius+margin,size.y-radius-margin)
	if experimental_outline and not editing:
		var k:float=clampf(size.y/720.0,0.55,1.4)
		# Animator has a shorter usable viewport; respect its timeline and available height.
		radius=clampf(65*k,30,86)
		center=Vector2(minf(118*k,size.x*.40),size.y-108*k)
	if left_handed:center.x=size.x-center.x
	if direct_mode and not left_handed and not taxi_mode and not freecam_mode:
		center.y=maxf(radius+margin,center.y-clampf(size.y*.145,55,112))
	actions.clear()
	if joystick_only:
		_scale_touch_sets();queue_redraw();return
	var r:=clampf(short_side*0.083,25.0,56.0)
	if experimental_outline and not editing:r*=0.70
	# Keep three rows and both columns inside the viewport even on short screens.
	r=minf(r,maxf(20.0,(size.y-margin*2.0)/7.0))
	var x:=size.x-r-margin
	var y:=size.y-r-margin
	var direction:float=-1.0
	if left_handed:x=r+margin;direction=1.0
	var gap:=r*2.35
	if taxi_mode and not freecam_mode:
		_add("Taxi",Vector2(x,y),r)
		_add("Camera",Vector2(x,y-gap),r)
		_add("Brake",Vector2(x+direction*gap,y),r)
		_add("TaxiGrab",Vector2(x+direction*gap,y-gap),r)
	elif freecam_mode:
		_add("Up",Vector2(x,y-gap),r)
		_add("Down",Vector2(x,y),r)
		_add("Camera",Vector2(x+direction*gap,y),r)
		_add("Freeze",Vector2(x+direction*gap,y-gap),r)
		_add("Taxi",Vector2(x+direction*gap*2.0,y),r)
	elif sandbox_mode and physical_mode and equipped=="Fists" and not melee_weapon:
		# The reserved bottom-left tab stack and side rail remain untouched.
		var pr:float=minf(r*1.45,size.y*0.15)
		var px:float=x+direction*(pr-r)
		var py:float=size.y-pr-margin
		_add("PunchStick",Vector2(px,py),pr)
		var hand_r:float=r*0.83
		var hx:float=px+direction*(pr+hand_r+margin*0.45)
		_add("RightHand",Vector2(hx,py+pr-hand_r),hand_r)
		_add("LeftHand",Vector2(hx+direction*(hand_r*2.0+margin*0.45),py+pr-hand_r),hand_r)


		_add("Equip",Vector2(hx+direction*(hand_r*2.0+margin*0.45),py-pr-r*0.76),r*0.77)
		_add("Run",center+Vector2(0,-radius-r-margin*0.3),r*0.76)
		_add("Jump",center+Vector2(-direction*(radius+r+margin*0.3),0),r*0.76)

		_add("Camera",Vector2(px,py-pr-r*2.65),r*0.70)
	elif sandbox_mode and equipped=="Physgun":
		_add("PhysFire",Vector2(x,y),r*1.08)
		_add("Freeze",Vector2(x,y-gap),r)
		_add("Rotate",Vector2(x,y-gap*2.0),r*0.85)
		_add("Near",Vector2(x+direction*gap,y),r*0.83)
		_add("Far",Vector2(x+direction*gap,y-gap),r*0.83)
		_add("Tilt",Vector2(x+direction*gap,y-gap*2.0),r*0.83)
		_add("Equip",Vector2(x+direction*gap*2.0,y),r*0.83)
		_add("Camera",Vector2(x+direction*gap*2.0,y-gap),r*0.83)
		_add("Run",center+Vector2(0,-radius-r-margin*0.3),r*0.76)
		_add("Jump",center+Vector2(-direction*(radius+r+margin*0.3),0),r*0.76)

	elif sandbox_mode:
		_add("Jump",Vector2(x,y),r)
		_add("Run",Vector2(x+direction*gap,y),r)
		_add("Attack" if equipped!="Physgun" else ("Throw" if holding else "Grab"),Vector2(x,y-gap),r*1.10)
		_add("Equip",Vector2(x+direction*gap,y-gap),r)
		_add("Freeze" if equipped=="Physgun" else "Reload",Vector2(x,y-gap*2.0),r)
		_add("Unfreeze" if equipped=="Physgun" else "Spawn",Vector2(x+direction*gap,y-gap*2.0),r)
		_add("Camera",Vector2(x+direction*gap*2.0,y),r*0.82)

	else:
		pass
	# Physgun rotation is a dedicated contextual action above the joystick.
	if not taxi_mode and not freecam_mode and sandbox_mode and equipped=="Physgun" and not actions.has("PhysFire"):
		var at:=center-Vector2(0,radius+r+margin*0.65)
		if at.y>=r+6:_add("Rotate" if holding else "Undo",at,r*0.86)
	if sandbox_mode and not freecam_mode and not taxi_mode and not (sandbox_mode and (equipped=="Physgun" or (physical_mode and equipped=="Fists" and not melee_weapon))):
		var taxi_at:=Vector2(x+direction*gap*2.0,y-gap*2.0)
		if taxi_at.x>r and taxi_at.x<size.x-r:
			_add("Taxi",taxi_at,r*0.85)
			_add("TaxiGrab",taxi_at+Vector2(0,gap),r*0.85)
	if sandbox_mode and not freecam_mode and not taxi_mode and not actions.has("Taxi"):
		_add("Taxi",Vector2(size.x*0.5,size.y-r-margin),r*0.8)
	if physical_mode and sandbox_mode and not freecam_mode and not taxi_mode:
		_add("Flight",Vector2(size.x*0.5,size.y*0.18),r*0.85)
	if offboard_mode and sandbox_mode and not freecam_mode and not taxi_mode:
		var quick_r: float = minf(clampf(short_side * 0.055, 24.0, 42.0),size.x/22.0)
		if experimental_outline and not editing:quick_r*=0.72
		var quick_gap: float = quick_r * 2.5
		var quick_center: Vector2 = Vector2(size.x * 0.5, quick_r + margin)
		_add("Gestures", quick_center+Vector2(-quick_gap*3.0,quick_gap),quick_r)
		_add("Crouch",quick_center+Vector2(quick_gap*3.0,quick_gap),quick_r)
		_add("Climb", quick_center-Vector2(quick_gap*1.5,0),quick_r)
		_add("Ragdoll",quick_center-Vector2(quick_gap*2.5,0),quick_r)
		_add("Release",quick_center+Vector2(quick_gap*0.5,0),quick_r)
		_add("ActiveRagdoll",quick_center+Vector2(quick_gap*1.5,0),quick_r)
		_add("Dive",quick_center+Vector2(quick_gap*2.5,0),quick_r)
		_add("Ride",quick_center+Vector2(quick_gap*3.5,0),quick_r)


		_add("PoseWheel",quick_center+Vector2(-quick_gap,quick_gap),quick_r)
		_add("HoldPose",quick_center+Vector2(0,quick_gap),quick_r)
		_add("Flight",quick_center+Vector2(quick_gap,quick_gap),quick_r)
		_add("Layout",quick_center+Vector2(quick_gap*2.0,quick_gap),quick_r)
		_add("GetUp",quick_center+Vector2(-quick_gap*2.0,quick_gap),quick_r)
	if direct_mode and sandbox_mode and not freecam_mode and not taxi_mode:
		for action in ["Gestures","Climb","Release","ActiveRagdoll","Dive","PoseWheel","HoldPose","Flight","GetUp","TaxiGrab","Taxi"]:actions.erase(action)
		var quick_r:=minf(r*.72,size.x/23.0)
		var quick_gap:=quick_r*2.6
		var mid:=Vector2(size.x*.5,margin+quick_r)
		for i in 5:_add(["Spawn","Crouch","Flight","Layout","Ride"][i],mid+Vector2((float(i)-2.0)*quick_gap,0),quick_r)
		if equipped=="Physgun" and not actions.has("Undo"):_add("Undo",mid+Vector2(-3.0*quick_gap,0),quick_r)
	if direct_mode and taxi_mode:actions.erase("TaxiGrab")
	if experimental_outline and sandbox_mode and not freecam_mode and not taxi_mode:
		_ergonomic_layout()
	_apply_saved_layout()
	if experimental_outline and freecam_mode and not editing:
		# Freeze + directional object rotation are owned by RotationPad, not jump/lift.
		actions.clear()
	elif experimental_outline and not editing and not sandbox_mode and not taxi_mode:
		actions.erase("Camera")
	_scale_touch_sets()
	queue_redraw()
# Thumb-first layout: major actions in a right-hand arc, movement and traversal
# near the left thumb, rare actions in a small utility cluster. Scale uniformly.
func _ergonomic_layout()->void:
	var k:float=minf(size.y/720.0,size.x/900.0)
	k=clampf(k,0.38,1.5)
	# Reserve both screen-edge rails and the central camera-drag area.
	var w:float=size.x;var h:float=size.y
	radius=65*k
	center=Vector2(118*k,h-108*k)
	if left_handed:center.x=w-center.x
	if direct_mode and not left_handed:center.y=maxf(radius+12,center.y-clampf(size.y*.145,55,112))
	var right:Dictionary={
		"Attack":[105,180,46],"PhysFire":[105,180,46],"PunchStick":[105,180,49],
		"Jump":[110,72,39],"Crouch":[213,94,30],"Equip":[215,248,32],
		"Reload":[106,286,30],"Freeze":[106,286,30],"Unfreeze":[212,343,28],
		"Spawn":[212,343,28],"Rotate":[215,248,31],"Near":[218,180,31],
		"Far":[300,220,29],"Tilt":[300,128,27],
		"RightHand":[218,180,34],"LeftHand":[305,160,32],"Throw":[105,180,46],"Grab":[105,180,46]
	}
	# Physgun and fists retain all contextual actions without sharing a slot.
	if equipped=="Physgun":right["Equip"]=[214,342,29]
	if actions.has("PunchStick"):right["Equip"]=[213,274,29]
	var left:Dictionary={"Run":[230,95,34],"Climb":[112,222,30],"Dive":[207,207,33],"Release":[304,95,27]}
	var utility:Dictionary={"Camera":[112,43,25],"Taxi":[184,43,25],"TaxiGrab":[254,43,25],"Gestures":[112,110,26],"PoseWheel":[184,112,27],"HoldPose":[256,112,25],"Flight":[328,112,25],"Layout":[398,43,24],"Ride":[326,43,25],"Ragdoll":[112,178,28],"ActiveRagdoll":[184,185,28],"GetUp":[256,178,27],"Undo":[398,112,24]}
	# On narrow panels put the utility cluster in the available width instead of squeezing icons.
	for name in actions.keys():
		if direct_mode and name in ["Spawn","Layout","Ride","Undo","Flight"]:continue
		var spec:Array=[];var at:=Vector2.ZERO
		if right.has(name):
			spec=right[name];at=Vector2(w-float(spec[0])*k,h-float(spec[1])*k)
		elif left.has(name):
			spec=left[name];at=Vector2(float(spec[0])*k,h-float(spec[1])*k)
			if direct_mode and not left_handed:at.y-=clampf(size.y*.145,55,112)
		elif utility.has(name):
			spec=utility[name];at=Vector2(float(spec[0])*k,float(spec[1])*k)
		else:continue
		var r:float=float(spec[2])*k
		if left_handed:at.x=w-at.x
		actions[name]=[at.clamp(Vector2.ONE*(r+4),size-Vector2.ONE*(r+4)),r]
# Scale the complete touch groups from their original geometry. This is only
# run on layout changes, never during the input or physics tick.
func _size_group(name:String,at:Vector2)->String:
	if experimental_outline and sandbox_mode and not freecam_mode and not taxi_mode and name in ["Camera","Taxi","TaxiGrab","Gestures","PoseWheel","HoldPose","Flight","Layout","Ride","Ragdoll","ActiveRagdoll","GetUp","Undo"]:
		return "upper_right" if left_handed else "upper_left"
	if absf(at.x-size.x*0.5)<size.x*0.04 and name!="Move":return "middle"
	return "left" if at.x<size.x*0.5 else "right"
func _scaled_layout_fits(items:Array,anchors:Dictionary,factor:float)->bool:
	for i in range(items.size()):
		var a:Array=items[i];var origin:Vector2=anchors[a[3]]
		var at:Vector2=origin+(Vector2(a[1])-origin)*factor
		var r:float=float(a[2])*factor
		if at.x-r<0.0 or at.y-r<0.0 or at.x+r>size.x or at.y+r>size.y:return false
		for j in range(i):
			var b:Array=items[j]
			if a[3]==b[3]:continue
			var limit:float=float(a[2])+float(b[2])
			if Vector2(a[1]).distance_to(Vector2(b[1]))<limit:continue
			var b_origin:Vector2=anchors[b[3]]
			var b_at:Vector2=b_origin+(Vector2(b[1])-b_origin)*factor
			if at.distance_to(b_at)<limit*factor:return false
	return true
func _scale_touch_sets()->void:
	effective_button_scale=1.0
	if editing or is_equal_approx(button_size,1.0) or size.x<=0.0 or size.y<=0.0:return
	var items:Array=[]
	if sandbox_mode or freecam_mode or taxi_mode:items.append(["Move",center,radius,_size_group("Move",center)])
	for name in actions:
		var data:Array=actions[name];items.append([name,data[0],data[1],_size_group(name,data[0])])
	var bounds:Dictionary={}
	for item in items:
		var at:Vector2=item[1];var r:float=item[2];var group:String=item[3]
		var rect:=Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2.0)
		bounds[group]=bounds[group].merge(rect) if bounds.has(group) else rect
	var anchors:Dictionary={}
	for group in bounds:
		var rect:Rect2=bounds[group]
		var x:float=rect.get_center().x if group=="middle" else rect.end.x if group.ends_with("right") else rect.position.x
		var y:float=rect.position.y if group.begins_with("upper") else rect.end.y
		anchors[group]=Vector2(x,y)
	var factor:float=clampf(button_size,0.02,2.0)
	if factor>1.0 and not _scaled_layout_fits(items,anchors,factor):
		var lo:float=1.0;var hi:float=factor
		for i in range(12):
			var mid:float=(lo+hi)*0.5
			if _scaled_layout_fits(items,anchors,mid):lo=mid
			else:hi=mid
		factor=lo
	effective_button_scale=factor
	for item in items:
		var anchor:Vector2=anchors[item[3]]
		var at:Vector2=anchor+(Vector2(item[1])-anchor)*factor
		var r:float=float(item[2])*factor
		if item[0]=="Move":center=at;radius=r
		else:actions[item[0]]=[at,r]
func _add(name:String,at:Vector2,r:float)->void:
	actions[name]=[at,r]
func configure(on:bool)->void:
	sandbox_mode=on
	_layout()
func update_context(item:String,tool:String,held:bool,run:bool,melee:bool=false,label:String="")->void:
	if item==equipped and tool==active_tool and held==holding and run==sprinting and melee==melee_weapon and label==weapon_label:return
	var layout_changed:bool=item!=equipped or tool!=active_tool or held!=holding or melee!=melee_weapon
	equipped=item;active_tool=tool;holding=held;sprinting=run;melee_weapon=melee;weapon_label=label
	if layout_changed:_layout()
	else:queue_redraw()
func hit(screen:Vector2)->String:
	if not is_visible_in_tree() or not get_global_rect().has_point(screen):return ""
	var local:=screen-get_global_rect().position
	for name in actions:
		var a:Array=actions[name]
		var d:Vector2=local-Vector2(a[0]);var half:float=float(a[1])*0.87+3.0*effective_button_scale
		var rotated:Vector2=d.rotated(-GlassUI.tilt(name))
		if d.length()<=float(a[1])+5.0*effective_button_scale or maxf(absf(rotated.x),absf(rotated.y))<=half:return name
	var stick:Vector2=(local-center).rotated(-GlassUI.tilt("Move"))
	if (sandbox_mode or freecam_mode or taxi_mode) and (local.distance_to(center)<=radius+10.0*effective_button_scale or (not experimental_outline and maxf(absf(stick.x),absf(stick.y))<=radius*0.91+4.0*effective_button_scale)):return "Move"
	return ""
func movement(screen:Vector2)->Vector2:
	var v:=((screen-get_global_rect().position-center)/radius).limit_length(1.0)
	joystick=v;move_active=true
	queue_redraw()
	if v.length()<0.10:return Vector2.ZERO
	return Vector2(v.x,-v.y)*clampf((v.length()-0.10)/0.90,0.0,1.0)/v.length()
func release_move()->void:
	joystick=Vector2.ZERO;move_active=false
	queue_redraw()
func set_action(name:String,on:bool)->void:
	if on:
		pressed_actions[name]=true
		if is_instance_valid(click_audio):click_audio.play()
	else:pressed_actions.erase(name)
	queue_redraw()
func reset_controls()->void:
	drag_vectors.clear();pressed_actions.clear();punch_direction="";punch_sent=false;release_move()
func start_drag(name:String,screen:Vector2)->Dictionary:
	set_action(name,true)
	if name=="PunchStick":
		punch_last=screen;punch_stamp=Time.get_ticks_usec();punch_direction="";punch_sent=false;punch_last_fire=0
	drag_vectors[name]=Vector2.ZERO
	return update_drag(name,screen)
func update_drag(name:String,screen:Vector2)->Dictionary:
	if not actions.has(name):return {}
	var a:Array=actions[name];var pos:Vector2=screen-get_global_rect().position
	var v:Vector2=((pos-Vector2(a[0]))/float(a[1])).limit_length(1.0)
	drag_vectors[name]=v;queue_redraw()
	if name!="PunchStick":return {}
	var now:int=Time.get_ticks_usec()
	var elapsed:float=maxf(0.008,float(now-punch_stamp)/1000000.0)
	var speed:float=screen.distance_to(punch_last)/float(a[1])/elapsed
	punch_last=screen;punch_stamp=now
	if v.length()<0.24:
		punch_direction="";return {}
	if v.length()<0.46:return {}
	var dir:String=("Left" if v.x<0 else "Right") if absf(v.x)>absf(v.y) else ("Up" if v.y<0 else "Down")
	if dir==punch_direction or (punch_last_fire>0 and now-punch_last_fire<85000):return {}
	punch_direction=dir;punch_last_fire=now;punch_sent=true
	return {"direction":dir,"power":clampf(speed/9.0,0.15,1.0)}
func end_drag(name:String,canceled:bool)->Dictionary:
	var tap:bool=name=="PunchStick" and actions.has(name) and not punch_sent and not canceled
	drag_vectors.erase(name);set_action(name,false)
	if name=="PunchStick":punch_direction="";punch_sent=false
	return {"direction":"Right","power":0.3} if tap else {}
func _draw_art(name:String,at:Vector2,r:float,selected:bool)->void:
	if experimental_outline:
		var plate:Texture2D=preload("res://assets/ui/experimental_exact/rail_2.png")
		var wh:=Vector2(plate.get_size())*(2*r/float(plate.get_height()))
		draw_texture_rect(plate,Rect2(at-wh*.5,wh),false,Color(0.76,0.76,0.76,opacity) if selected else Color(1,1,1,opacity))
	else:glass.plate(at,r*0.87,Color(0.66,0.84,0.99,opacity*0.82) if selected else Color(1,1,1,opacity*0.56),GlassUI.tilt(name))
	var tex:Texture2D=artwork.get("Shoot" if name=="Attack" and equipped in ["Gun","Toolgun"] else name) as Texture2D
	if tex==null:tex=icons.get(name) as Texture2D
	if tex!=null:
		if experimental_outline:
			var key:=tex.get_instance_id()
			if not experimental_art.has(key):experimental_art[key]=preload("res://scripts/experimental_ui.gd").white_art(tex)
			tex=experimental_art[key]
		var half:float=r*(0.48 if experimental_outline else 0.69)
		draw_texture_rect(tex,Rect2(at-Vector2.ONE*half,Vector2.ONE*half*2.0),false,Color(1,1,1,opacity))
func _draw_stick(at:Vector2,r:float,v:Vector2,active:bool,name:String="")->void:
	if experimental_outline:
		if name.is_empty():
			preload("res://scripts/experimental_ui.gd").draw_round_stick(self,at,r,v,clampf(opacity/0.72,0.0,1.0))
		else:
			draw_circle(at,r,Color(1,1,1,.14*opacity),true,-1,true)
			_draw_art(name,at+v.limit_length(1.0)*r*.59,r*.48,active)
		return
	glass.plate(at,r*0.91,Color(1,1,1,opacity*0.36),GlassUI.tilt("Move" if name.is_empty() else name+"Base"))
	var knob:Vector2=at+v*r*0.67
	if name.is_empty():
		glass.plate(knob,r*0.34,Color(0.77,0.89,0.99,opacity*(0.92 if active else 0.77)),GlassUI.tilt("MoveKnob"))
	else:_draw_art(name,knob,r*0.48,active)
func _draw()->void:
	if not is_instance_valid(glass):return
	glass.set_opacity(opacity)
	glass.begin()
	if sandbox_mode or freecam_mode or taxi_mode:_draw_stick(center,radius,joystick,move_active)
	for name in actions:
		var a:Array=actions[name];var at:Vector2=a[0];var r:float=a[1]
		var active:bool=pressed_actions.has(name) or (name=="Run" and sprinting) or (name=="Crouch" and crouching) or (name=="Flight" and flying)
		if name in DRAG_ACTIONS:
			_draw_stick(at,r,drag_vectors.get(name,Vector2.ZERO),active,name)
			if name=="PunchStick":
				for i in range(4):
					var d:Vector2=Vector2.RIGHT.rotated(i*PI/2)
					var end:Vector2=at+d*r*0.88
					draw_line(end-d*r*0.17,end,Color(1,1,1,opacity*0.7) if experimental_outline else Color(0.25,0.43,0.59,opacity*0.85),2,true)
		else:
			_draw_art(name,at,r,active)
			if name=="GetUp" and getup_cooldown>0.0:draw_arc(at,r*0.89,-PI/2,-PI/2+TAU*clampf(getup_cooldown/5.0,0,1),32,Color(0.22,0.48,0.68,opacity),3.0,true)
			if r>=6.0 and name in ["PhysFire","Near","Far","Tilt","Crouch","Gestures","Climb","Release","Ragdoll","ActiveRagdoll","Dive","Ride","PoseWheel","HoldPose","Flight","Equip","Layout","GetUp"]:
				var text:String={"PhysFire":"HOLD","Near":"NEAR","Far":"FAR","Tilt":"TILT","Crouch":"CROUCH","Gestures":"GESTURES","Climb":"CLIMB","Release":"DROP","Ragdoll":"LIMP","ActiveRagdoll":"ACTIVE","Dive":"DIVE","Ride":"RIDE","PoseWheel":"POSES","HoldPose":"HOLD","Flight":"FLY","Layout":"EDIT","GetUp":str(ceili(getup_cooldown))+"s" if getup_cooldown>0 else "GET UP","Equip":weapon_label if not weapon_label.is_empty() else "WEAPONS"}[name]
				var font:Font=ThemeDB.fallback_font
				var font_size:int=mini(13,int(r*.40))
				var width:float=r*1.96
				while font_size>6 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:font_size-=1
				draw_string(font,at+Vector2(-width*.5,r*(.96 if experimental_outline else .82)),text,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,Color.WHITE if experimental_outline else INK)
	if physical_mode and sandbox_mode and not freecam_mode and not taxi_mode:
		var width:float=radius*1.55;var pos:=center+Vector2(-width*0.5,radius+5)
		draw_rect(Rect2(pos,Vector2(width,4)),Color(0.12,0.12,0.12,0.45))
		draw_rect(Rect2(pos,Vector2(width*clampf(stamina/100.0,0,1),4)),Color(0.38,0.66,0.89,0.85))

	glass.finish()
	if editing:
		var font:Font=ThemeDB.fallback_font
		if not edit_selected.is_empty():
			var data:Array=[center,radius] if edit_selected=="Move" else actions.get(edit_selected,[])
			if not data.is_empty():draw_arc(data[0],float(data[1])+4,0,TAU,48,Color(0.2,0.75,1.0),3,true)
		_edit_toolbar()
		for action in edit_buttons:
			var rect:Rect2=edit_buttons[action];draw_rect(rect,Color(0.91,0.96,1.0,0.95));draw_string(font,rect.position+Vector2(0,23),action,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,14,INK)
		draw_string(font,Vector2(0,53),"Edit touch • Drag controls, select to resize",HORIZONTAL_ALIGNMENT_CENTER,size.x,14,INK)
