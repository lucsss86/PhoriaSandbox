extends Control
signal chosen(kind: String, airborne: bool)
const POSES=["Curl","T pose","Dab","Dive","Skydive","Open skydive"]
var pose_mode:=false
var weapon_mode:=false
var weapon_group:=""
var weapon_pages:Dictionary={}
var weapon_page:=0
func open_weapons(groups:Dictionary)->void:
	open_wheel(false);weapon_mode=true;weapon_pages=groups;weapon_group="";weapon_page=0;queue_redraw()
func _weapon_items()->Array:
	if weapon_group.is_empty():
		var items:Array=[["Punch","Fists"],["Physgun","Physgun"],["Toolgun","Toolgun"]]
		if weapon_pages.has("Guns"):items.append(["Owned guns","@Guns"])
		if weapon_pages.has("Blades"):items.append(["Blades","@Blades"])
		if weapon_pages.has("Blunt"):items.append(["Blunt","@Blunt"])
		return items
	return weapon_pages.get(weapon_group,[]).slice(weapon_page*PAGE_SIZE,(weapon_page+1)*PAGE_SIZE)
const AIR = ["CANNONBALL", "FLAIL", "JUMPKICK", "SWAN_DIVE", "TORPEDO"]
const AIR_LABELS = ["Curl up", "Flail", "Jump kick", "Swan dive", "Torpedo"]
const GROUND = ["AIRGUITAR", "AIRPLANE", "BOXING", "BRUCE", "CHECKTIME", "CLOTHESLINE", "DEVIL", "DOUBLEGUN", "DUNNO", "FINGERPOINT", "FINGERWAG", "FISTS", "FLEX", "FLIPTABLE", "FONZ", "FREEDOM", "FU", "GETOUTAHERE", "GETOUTTHEWAY", "HANDCUFFS", "PAPER", "PEACE", "PREWIND", "PUMPHIGH", "PUMPLOW", "PUSH", "RAISETHEROOF", "ROCK", "SCISSORS", "SHAKA", "SHRUG", "SKY", "SNAP", "SOULARCH", "SPOCK", "SURFSUP", "SWINGHIGH", "SWINGLOW", "THROWARMS", "THUMBSDOWN", "WAVE", "WHAT", "WINGS", "YARDSALE"]
const GROUND_LABELS = ["Air guitar", "Airplane", "Boxing", "Bruce", "Check time", "Clothesline", "Devil", "Double gun", "Dunno", "Point", "Finger wag", "Fists", "Flex", "Flip table", "Fonz", "Freedom", "Fu", "Get out", "Move aside", "Handcuffs", "Paper", "Peace", "Prewind", "Pump high", "Pump low", "Push", "Raise roof", "Rock", "Scissors", "Shaka", "Shrug", "Sky", "Snap", "Soul arch", "Spock", "Surfs up", "Swing high", "Swing low", "Throw arms", "Thumbs down", "Wave", "What", "Wings", "Yard sale"]
const PAGE_SIZE: int = 6
var ground_page: int = 0
var air_page: bool = true
var catalog_mode:int=0 # 0 standing, 1 alternate standing, 2 moving channels
var hand_index:int=0
const HANDS=["BOTH","LEFT","RIGHT"]
var moving:Array[String]=[]
var moving_labels:Array[String]=[]
func _load_moving()->void:
	if not moving.is_empty():return
	var data:Variant=preload("res://scripts/offboard_emotes.gd").shared_data()
	if not data is Dictionary:return
	var channels:Dictionary=data.get("channels",{})
	for key in channels:
		if not key.begins_with("B_GSTR_") or not key.ends_with("_BOTH_INTO"):continue
		var base:String=key.trim_suffix("_BOTH_INTO")
		if not channels.has(base+"_BOTH_CYC") or not channels.has(base+"_BOTH_OUT"):continue
		moving.append(base);moving_labels.append(base.trim_prefix("B_GSTR_").replace("_"," ").capitalize())
	# Neutral fists and point families have a different source naming order.
	for base in ["G_GSTR_FISTS","G_GSTR_POINT"]:
		if channels.has(base+"_BOTH_N_INTO") and channels.has(base+"_BOTH_N_CYC") and channels.has(base+"_BOTH_N_OUT"):
			moving.append(base);moving_labels.append(base.trim_prefix("G_GSTR_").capitalize())
func _count()->int:
	return moving.size() if catalog_mode==2 else GROUND.size()
func _channel_key(base:String)->String:
	return base+"_"+HANDS[hand_index]+("_N" if base.begins_with("G_GSTR_") else "")
func _header_at(pos:Vector2)->int:
	var local:Vector2=pos-global_position
	if local.y<0.0 or local.y>maxf(30.0,size.y*0.075):return -1
	if local.x< size.x/3.0:return 0
	if local.x< size.x*2.0/3.0:return 1
	return 2

var selected: int = -1
var touch_id: int = -1
var mouse_held: bool = false
var hub: Vector2 = Vector2.ZERO
var outer: float = 180.0
var inner: float = 56.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	var frost:=Panel.new()
	frost.mouse_filter=Control.MOUSE_FILTER_IGNORE;frost.show_behind_parent=true
	frost.add_theme_stylebox_override("panel",preload("res://scripts/editor_theme.gd").card(Color(1,1,1,0.28)))
	add_child(frost,false,Node.INTERNAL_MODE_FRONT);frost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	hide()

func open_wheel(airborne: bool) -> void:
	pose_mode=false;weapon_mode=false
	air_page = airborne
	ground_page = 0
	selected = -1
	touch_id = -1
	mouse_held = false
	show()
	queue_redraw()

func open_poses()->void:
	open_wheel(true);pose_mode=true;queue_redraw()

func close_wheel() -> void:
	hide()
	selected = -1
	touch_id = -1
	mouse_held = false

func _geometry() -> void:
	hub = size * 0.5
	outer = maxf(60.0, minf(size.x, size.y) * 0.40)
	inner = outer * 0.30

func _ground_count() -> int:
	return mini(PAGE_SIZE, _count() - ground_page * PAGE_SIZE)

func _sector(pos: Vector2) -> int:
	_geometry()
	var v: Vector2 = pos - global_position - hub
	if v.length() < inner: return -2
	if v.length() > outer: return -1
	var count: int = _weapon_items().size() if weapon_mode else POSES.size() if pose_mode else (AIR.size() if air_page else _ground_count())
	if count<=0:return -1
	var span: float = TAU / float(count)
	return floori(fposmod(v.angle() + PI * 0.5 + span * 0.5, TAU) / span)

func _commit(pos: Vector2) -> void:
	if weapon_mode:
		var index:int=_sector(pos)
		if index==-2:
			if weapon_group.is_empty():close_wheel()
			elif (weapon_page+1)*PAGE_SIZE<weapon_pages.get(weapon_group,[]).size():weapon_page+=1;queue_redraw()
			else:weapon_group="";weapon_page=0;queue_redraw()
		elif index>=0:
			var key:String=str(_weapon_items()[index][1])
			if key.begins_with("@"):weapon_group=key.substr(1);weapon_page=0;queue_redraw()
			else:close_wheel();chosen.emit("WEAPON_"+key,false)
		else:close_wheel()
		return
	if pose_mode:
		var chosen_index:int=_sector(pos)
		close_wheel()
		if chosen_index>=0:chosen.emit("HOLDPOSE_"+POSES[chosen_index],true)
		return
	var header:int=_header_at(pos)
	if header==0:
		catalog_mode=(catalog_mode+1)%3 if not air_page else 0
		if catalog_mode==2:_load_moving()
		air_page=false;ground_page=0;queue_redraw();return
	if header==1:
		hand_index=(hand_index+1)%HANDS.size();queue_redraw();return
	if header==2:
		close_wheel();chosen.emit("CANCEL",false);return
	var index: int = _sector(pos)
	if index == -2:
		if air_page:
			air_page = false
			ground_page = 0
		elif (ground_page + 1) * PAGE_SIZE >= _count():
			air_page = true
		else:
			ground_page += 1
		selected = -1
		queue_redraw()
		return
	if index >= 0:
		var kind:String=""
		if air_page:kind=AIR[index]
		elif catalog_mode==2:kind="CHANNEL_"+_channel_key(moving[ground_page*PAGE_SIZE+index])
		else:kind=("FEMALE_" if catalog_mode==1 else "")+GROUND[ground_page*PAGE_SIZE+index]
		var airborne: bool = air_page
		close_wheel()
		chosen.emit(kind, airborne)
	else:
		close_wheel()

func consume(event: InputEvent) -> bool:
	if not visible: return false
	if event is InputEventKey:
		if event.pressed and not event.echo and (event.keycode==KEY_ESCAPE or PCBindings.resolve("Player Sandbox",event) in ["weapons","gestures","poses"]): close_wheel()
		return true
	if event is InputEventScreenTouch:
		if event.pressed and touch_id < 0:
			touch_id = event.index
			selected = _sector(event.position)
			queue_redraw()
		elif not event.pressed and event.index == touch_id:
			touch_id = -1
			if event.canceled: close_wheel()
			else: _commit(event.position)
		return true
	if event is InputEventScreenDrag:
		if event.index == touch_id:
			selected = _sector(event.position)
			queue_redraw()
		return true
	if event is InputEventMouseMotion:
		if event.device != -1:
			selected = _sector(event.position)
			queue_redraw()
		return true
	if event is InputEventMouseButton:
		if event.device == -1: return true
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed: close_wheel()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed: mouse_held = true
			elif mouse_held:
				mouse_held = false
				_commit(event.position)
		return true
	return false

func _draw() -> void:
	_geometry()
	var names:Array=moving_labels if catalog_mode==2 else GROUND_LABELS
	var labels:Array=_weapon_items().map(func(item):return item[0]) if weapon_mode else POSES if pose_mode else (AIR_LABELS if air_page else names.slice(ground_page*PAGE_SIZE,ground_page*PAGE_SIZE+_ground_count()))
	var count: int = labels.size()
	var span: float = TAU / float(maxi(1,count))
	var font: Font = ThemeDB.fallback_font
	var font_size: int = clampi(int(outer * 0.085), 13, 22)
	
	var header_height:float=maxf(30.0,size.y*0.075)
	var tabs:Array=["Weapon selector",weapon_group if not weapon_group.is_empty() else "Categories","Tap a segment"] if weapon_mode else ["Select physical pose","Hold Pose to apply","Release to relax"] if pose_mode else ["Style: "+["Standing","Alternate","Moving"][catalog_mode],"Hands: "+HANDS[hand_index],"Stop emote"]
	for j in range(3):
		var width:float=size.x/3.0
		draw_rect(Rect2(j*width+2,2,width-4,header_height-4),Color(1,1,1,0.62))
		draw_string(font,Vector2(j*width,header_height*0.65),tabs[j],HORIZONTAL_ALIGNMENT_CENTER,width,font_size,Color(0.17,0.23,0.29))
	if count==0:return
	for i in range(count):
		var angle: float = -PI * 0.5 + float(i) * span
		var start: float = angle - span * 0.5 + 0.025
		var finish: float = angle + span * 0.5 - 0.025
		var polygon := PackedVector2Array()
		for j in range(25):
			polygon.append(hub + Vector2.RIGHT.rotated(lerpf(start, finish, j / 24.0)) * outer)
		for j in range(24, -1, -1):
			polygon.append(hub + Vector2.RIGHT.rotated(lerpf(start, finish, j / 24.0)) * inner)
		draw_colored_polygon(polygon, Color(0.65, 0.82, 0.96, 0.72) if selected == i else Color(1,1,1,0.50))
		var outline:PackedVector2Array=polygon.duplicate();outline.append(polygon[0]);draw_polyline(outline,Color(1,1,1,0.9),1.5,true)
		var at: Vector2 = hub + Vector2.RIGHT.rotated(angle) * ((outer + inner) * 0.5)
		var width: float = outer * 0.75
		draw_string(font, at + Vector2(-width * 0.5, font_size * 0.3), labels[i], HORIZONTAL_ALIGNMENT_CENTER, width, font_size, Color(0.17,0.23,0.29))
	draw_circle(hub, inner - 3.0, Color(0.65, 0.82, 0.96, 0.72) if selected == -2 else Color(1,1,1,0.50))
	draw_arc(hub,inner-3.0,0,TAU,64,Color(1,1,1,0.9),1.5,true)
	var center_text: String = "WEAPON" if weapon_mode else "POSE" if pose_mode else ("AIR" if air_page else ("MOVE %d" if catalog_mode==2 else "GROUND %d") % (ground_page + 1))
	draw_string(font, hub + Vector2(-inner, 0), center_text, HORIZONTAL_ALIGNMENT_CENTER, inner * 2.0, font_size, Color(0.17,0.23,0.29))
	draw_string(font, hub + Vector2(-inner, font_size), ("Close" if weapon_group.is_empty() else "Next / Back") if weapon_mode else "Close" if pose_mode else "Next page", HORIZONTAL_ALIGNMENT_CENTER, inner * 2.0, maxi(11, font_size - 4), Color(0.27,0.36,0.44))
	draw_string(font, Vector2(0, hub.y + outer + font_size * 1.7), "Select weapon • Outside to close" if weapon_mode else "Hold Pose during active ragdoll • Outside to close" if pose_mode else "Select again to end a moving emote • Outside to close", HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, Color(0.17,0.23,0.29))
