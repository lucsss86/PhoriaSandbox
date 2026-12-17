extends RefCounted
## Real Skate 3 Session only; no procedural skate substitute.
const NAMES=["HIPS","SPINE","NECK","HEAD","LEFTSHOULDER","LEFTARM","LEFTFOREARM","LEFTHAND","RIGHTSHOULDER","RIGHTARM","RIGHTFOREARM","RIGHTHAND","LEFTUPLEG","LEFTLEG","LEFTFOOT","LEFTTOEBASE","RIGHTUPLEG","RIGHTLEG","RIGHTFOOT","RIGHTTOEBASE","SPINE1","SPINE2","LEFTTOE","RIGHTTOE"]
const LINKS=[[7,11,1,2],[11,12,2,3],[13,14,4,5],[14,15,5,6],[15,16,6,7],[17,18,8,9],[18,19,9,10],[19,20,10,11],[1,2,12,13],[2,3,13,14],[4,5,16,17],[5,6,17,18]]
var host
var actor:=-1
var active:=false
var loading:=false
var bailing:=false
var engine_bails:=false
var native_camera:=true
var manual_fingers:Dictionary={}
var manual_mouse:=false
var packet:=PackedFloat32Array()
var previous:=PackedFloat32Array()
var previous_role:="Homer"
var board_root:Node3D
var board_nodes:Array[MeshInstance3D]=[]
var loose:RigidBody3D
var hud:PanelContainer
var controls:GridContainer
var touch_hud
var left_touch:=-1
var right_touch:=-1
var left_axis:=Vector2.ZERO
var right_axis:=Vector2.ZERO
const Park=preload("res://scripts/skate_park.gd")
const TouchHUD=preload("res://scripts/skate_touch.gd")
const RetailHUD=preload("res://scripts/skate_original_hud.gd")
const ComboScore=preload("res://scripts/skate_combo.gd")
var combo=ComboScore.new()
var score_step_dt:float=0.0
var original_hud
var status:Label
var info:Label
var buttons:Dictionary={}
var down:Dictionary={}
const GESTURE_BITS={"Gesture Up":1,"Gesture Down":2,"Gesture Left":4,"Gesture Right":8}
var gesture_queue:Array[int]=[]
var gesture_release_pending:=false
func queue_gesture(action:String)->void:
	if GESTURE_BITS.has(action) and gesture_queue.size()<8:gesture_queue.append(int(GESTURE_BITS[action]))
func _accept_gesture_step()->void:
	if gesture_release_pending:gesture_release_pending=false
	elif not gesture_queue.is_empty():
		gesture_queue.pop_front();gesture_release_pending=true
var flick:=Vector2.ZERO
var flick_time:=0.0
var mouse_stick:=Vector2.ZERO
var touch_actions:Dictionary={}
var history:Array[Vector3]=[]
var history_spin:Array[Vector3]=[]
var post_rejoin:=false
var dt_pending:=0.0
var step_off:=0.0
var bail_delay:=0.0
var saved_fov:=55.0
var last_state:=""
var last_message:=""
var asset_error:=""
var last_trick:=""
var last_pose_time:=0.0
var start_center:=Vector3.ZERO
var auto_rejoin:=true
const HallOfMeat=preload("res://scripts/hall_of_meat.gd")
var meat
var engine_wiping:=false
var asset_thread:Thread
var asset_root_cache:=""
var opening_pending:=false
var keep_warm:=false
var warm_stage:=""
var open_started_ms:=0
var waiting_notice_ms:=0
var load_panel:PanelContainer
var load_bar:ProgressBar
var load_detail:Label
var load_eta:Label
var asset_lock:=Mutex.new()
var asset_total:=0
var asset_done:=0
var asset_started_ms:=0
var asset_bytes_total:=0
var asset_bytes_done:=0
var native_history:Dictionary={}
var warm_loading:=false
var remount_loading:=false
var last_ui_ms:=0
var warm_geometry:=""
var warm_pending:bool=false
var warm_signature:int=0
var background_enabled:bool=false
var prewarm_requested:bool=false
var prewarm_after_ms:int=0
var preload_status:String="Not started"
var preload_label:Label
var observed_geometry:int=0
var observed_stage:String=""
var next_geometry_check_ms:int=0
func _init(studio)->void:
	host=studio
	meat=HallOfMeat.new(host)
func owns(id:int)->bool:return active and not bailing and actor==id and host.agents.has(id)
func prepare_loading()->void:
	if background_enabled or host.runtime==null:return
	background_enabled=host.runtime.skate_ready()
	if not background_enabled:
		preload_status="Native Skate library unavailable on this platform";return
	var cfg:=ConfigFile.new()
	if cfg.load("user://skate-load-times.cfg")==OK and cfg.has_section("native"):
		for key in cfg.get_section_keys("native"):native_history[key]=float(cfg.get_value("native",key,0.0))
	if keep_warm:prewarm_assets();request_prewarm()
func _label(value:String)->void:
	last_message=value
	if is_instance_valid(status):status.text=value
	if is_instance_valid(info):info.text=value
	host._set_status(value)
func build(tab:VBoxContainer,root:Control)->void:
	host._heading(tab,"SKATE 3 • NATIVE SESSION")
	host._info(tab,"Original OnBoard / OffBoard animations, gameplay graphs, physics parameters and input. W push, S brake, A/D steer, Space ollie, Q/E flips, R step off/on, F/X grab/board, Shift/Ctrl triggers. J exit; remount with R after recovery. The Bail button invokes Delirium Euphoria.")
	host._button(tab,"Play Skate 3",host._set_session.bind(4))
	host._button(tab,"Choose gamemode",host._switch_mode)
	host._button(tab,"Return to Playroom",host._set_session.bind(0))
	host._button(tab,"Mount / step off",toggle_mount)
	host._button(tab,"Bail into Euphoria",bail.bind("manual"))
	host._check(tab,"Use Skate 3 wipeouts",engine_bails,func(v):engine_bails=v)
	host._check(tab,"Original skating camera (off = mouse/touch camera)",native_camera,set_native_camera)
	host._check(tab,"Auto rejoin after Euphoria recovery",auto_rejoin,func(v):auto_rejoin=v)
	info=host._info(tab,"Native Skate library installed for Android ARM64. Touch: left analog move/steer, right analog Flick-it, context-sensitive buttons.")
	hud=PanelContainer.new();hud.mouse_filter=Control.MOUSE_FILTER_STOP;root.add_child(hud);hud.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	var column:=VBoxContainer.new();hud.add_child(column)
	status=Label.new();status.text="Skate 3";status.clip_text=true;status.custom_minimum_size.x=220;column.add_child(status)
	touch_hud=TouchHUD.new();touch_hud.mode=self;root.add_child(touch_hud);touch_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);touch_hud.hide()
	hud.hide()
	preload_label=host._info(tab,"Background Skate: not started")
	host._check(tab,"Automatically preload Skate in each map (uses RAM)",keep_warm,func(v):
		keep_warm=v
		if not v and not active:
			invalidate_session();preload_status="Background preload disabled"
		elif v and host.session_mode!=5:prewarm_assets();request_prewarm())
	load_panel=PanelContainer.new();root.add_child(load_panel);load_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER);load_panel.offset_left=-170;load_panel.offset_right=170;load_panel.offset_top=-62;load_panel.offset_bottom=62
	var load_column:=VBoxContainer.new();load_panel.add_child(load_column)
	var title:=Label.new();title.text="SKATE 3 / LOADING";load_column.add_child(title)
	load_detail=Label.new();load_column.add_child(load_detail)
	load_bar=ProgressBar.new();load_bar.custom_minimum_size=Vector2(320,18);load_column.add_child(load_bar)
	load_eta=Label.new();load_column.add_child(load_eta);load_panel.hide()
	meat.build(tab,root)
	original_hud=RetailHUD.new();original_hud.mode=self;root.add_child(original_hud);original_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);original_hud.z_index=1;original_hud.hide()
	touch_hud.z_index=2
	host._button(tab,"Edit Skate touch layout",_open_touch_editor)
func _open_touch_editor()->void:
	if not active or loading:return
	host.dock_visible=false;host._update_layout()
	touch_hud.visible=true;reset_touch();touch_hud.begin_edit()
func layout()->void:
	if is_instance_valid(load_panel):load_panel.visible=host.session_mode==4 and active and loading
	if not is_instance_valid(hud):return
	var shown:bool=host.session_mode==4 and not host.ui_hidden and not host.dock_visible
	var mobile:bool=OS.has_feature("mobile") or host.touch_seen
	if not shown:manual_fingers.clear();manual_mouse=false
	hud.visible=false # No simplified gameplay status overlay.
	meat.layout(false) # Original artwork renderer owns the scoring view.
	if is_instance_valid(original_hud):original_hud.visible=shown and active and not loading
	hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM if mobile else Control.PRESET_BOTTOM_RIGHT)
	hud.offset_right=140 if mobile else -10;hud.offset_left=-140 if mobile else -280;hud.offset_bottom=-15;hud.offset_top=-53
	if is_instance_valid(touch_hud):
		touch_hud.visible=shown and active and not loading and not host.free_move and (touch_hud.gesture_menu or (mobile and host.mobile_controls_enabled))
		if not touch_hud.visible:
			touch_hud.cancel_editor()
			# Closing a desktop gesture overlay must not drop a queued native tap.
			if not shown or not active or loading or host.free_move:reset_touch()
		touch_hud.queue_redraw()
func covers(pos:Vector2)->bool:
	return (is_instance_valid(hud) and hud.visible and hud.get_global_rect().has_point(pos)) or (is_instance_valid(touch_hud) and touch_hud.visible and not touch_hud.hit(pos).is_empty())
func reset_touch()->void:
	down.clear();touch_actions.clear();left_touch=-1;right_touch=-1;left_axis=Vector2.ZERO;right_axis=Vector2.ZERO
	gesture_queue.clear();gesture_release_pending=false
	manual_fingers.clear();manual_mouse=false
	if is_instance_valid(touch_hud):touch_hud.queue_redraw()
func input_touch(event:InputEvent)->bool:
	if not active or not is_instance_valid(touch_hud):return false
	if touch_hud.editor_input(event):return true
	if event is InputEventScreenTouch:
		var id:int=event.index
		if not event.pressed:
			if not touch_actions.has(id):return touch_hud.visible and touch_hud.gesture_menu
			var a:String=touch_actions[id];touch_actions.erase(id)
			if id==left_touch:left_touch=-1;left_axis=Vector2.ZERO
			if id==right_touch:right_touch=-1;right_axis=Vector2.ZERO
			if a not in touch_actions.values():_hold(a,false)
			touch_hud.queue_redraw();return true
		if not touch_hud.visible:return false
		var action:String=touch_hud.hit(event.position)
		if action.is_empty():
			if touch_hud.gesture_menu:touch_hud.close_gestures();return true
			return false
		if action=="Move" and left_touch>=0:return true
		if action=="Flick" and right_touch>=0:return true
		touch_actions[id]=action
		match action:
			"Move":left_touch=id;left_axis=touch_hud.axis(action,event.position)
			"Flick":right_touch=id;right_axis=touch_hud.axis(action,event.position)
			"Ollie","Kickflip","Heelflip":_flick(action)
			"Off / on":toggle_mount()
			"Bail":bail("manual")
			"Layout":reset_touch();touch_hud.begin_edit()
			"Gestures":
				if touch_hud.gesture_menu:touch_hud.close_gestures()
				else:reset_touch();touch_hud.toggle_gestures()
			"Gesture Up","Gesture Down","Gesture Left","Gesture Right":queue_gesture(action)
			_:_hold(action,true)
		touch_hud.queue_redraw();return true
	if event is InputEventScreenDrag and touch_hud.visible and touch_hud.gesture_menu:return true
	if event is InputEventScreenDrag and touch_actions.has(event.index):
		if event.index==left_touch:left_axis=touch_hud.axis("Move",event.position)
		if event.index==right_touch:right_axis=touch_hud.axis("Flick",event.position)
		touch_hud.queue_redraw();return true
	return false
func _hold(a:String,v:bool)->void:
	if v:down[a]=true
	else:down.erase(a)
func _flick(a:String)->void:
	flick={"Ollie":Vector2(0,1),"Kickflip":Vector2(-0.7,0.7),"Heelflip":Vector2(0.7,0.7)}.get(a,Vector2(0,1));flick_time=0.0
func _key(action:String,a:String="")->bool:return (not host.free_move and PCBindings.down(action)) or down.has(a)
func prewarm_assets()->void:
	if not asset_root_cache.is_empty() or asset_thread!=null:return
	asset_lock.lock();asset_total=0;asset_done=0;asset_bytes_done=0;asset_bytes_total=0;asset_started_ms=Time.get_ticks_msec();asset_lock.unlock()
	asset_thread=Thread.new()
	if asset_thread.start(_prepare_asset_root)!=OK:
		asset_thread=null
		# Safe fallback for platforms that cannot start threads.
		var result:Dictionary=_prepare_asset_root()
		asset_root_cache=str(result.get("root",""));asset_error=str(result.get("error",""))
func join_asset_worker()->void:
	if asset_thread==null:return
	var result:Variant=asset_thread.wait_to_finish()
	asset_thread=null
	if result is Dictionary:
		asset_root_cache=str(result.get("root",""));asset_error=str(result.get("error",""))
func _collect_assets()->bool:
	if asset_thread!=null and asset_thread.is_alive():return false
	join_asset_worker()
	return true
func _asset_advance(n:int)->void:
	asset_lock.lock();asset_done+=1;asset_bytes_done+=n;asset_lock.unlock()
func _asset_snapshot()->Array:
	asset_lock.lock()
	var result:Array=[asset_done,asset_total,asset_bytes_done,asset_bytes_total,asset_started_ms]
	asset_lock.unlock();return result
# The manifest describes the exact Git tree. Older unpacked copies may
# retain CRLF in these text-only formats. Validate their normalized byte
# length without relaxing the checks for native binary animation assets.
func _asset_text_format(name:String)->bool:
	return name.get_extension().to_lower() in ["xml","shk","cfg","pat","lua"]
func _asset_bytes_valid(name:String,bytes:PackedByteArray,expected:int)->bool:
	if bytes.size()==expected:return true
	if bytes.size()<expected or not _asset_text_format(name):return false
	var normalized:int=bytes.size()
	for i in range(bytes.size()-1):
		if bytes[i]==13 and bytes[i+1]==10:normalized-=1
	return normalized==expected
func _asset_file_valid(path:String,name:String,expected:int)->bool:
	var check:=FileAccess.open(path,FileAccess.READ)
	if check==null:return false
	var length:int=check.get_length()
	var valid:bool=length==expected
	if not valid and length>expected and _asset_text_format(name):
		valid=_asset_bytes_valid(name,check.get_buffer(length),expected)
	check.close()
	return valid
func _prepare_asset_root()->Dictionary:
	# No scene tree or native objects touched on this thread. Editor data is read in place;
	# exported APK data is extracted only when missing or the wrong length.
	var root:="user://skate3-092/"
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/skate3/files.json"))
	if not parsed is Dictionary:return {"error":"Missing or invalid files.json"}
	var total_bytes:int=0
	for value in parsed.values():total_bytes+=int(value)
	asset_lock.lock();asset_total=parsed.size();asset_bytes_total=total_bytes;asset_lock.unlock()
	var source:String=ProjectSettings.globalize_path("res://assets/skate3/")
	var direct:bool=OS.has_feature("editor") and DirAccess.dir_exists_absolute(source)
	for rel in parsed:
		var name:String=str(rel)
		if name.contains("..") or name.begins_with("/"):return {"error":"Invalid asset path: "+name}
		var expected:int=int(parsed[rel])
		var dst:String=source.path_join(name) if direct else root+name
		if FileAccess.file_exists(dst) and _asset_file_valid(dst,name,expected):
			_asset_advance(expected);continue
		if direct:return {"error":"Missing or invalid unpacked asset: "+name+" (expected "+str(expected)+" normalized bytes)"}
		var bundled:String="res://assets/skate3/"+name
		if not FileAccess.file_exists(bundled):return {"error":"Missing bundled asset: "+name}
		var bytes:=FileAccess.get_file_as_bytes(bundled)
		if not _asset_bytes_valid(name,bytes,expected):return {"error":"Invalid bundled asset: "+name+" (expected "+str(expected)+" normalized bytes, got "+str(bytes.size())+")"}
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dst.get_base_dir()))!=OK:return {"error":"Cannot create asset folder: "+dst.get_base_dir()}
		var f:=FileAccess.open(dst,FileAccess.WRITE)
		if f==null:return {"error":"Cannot write asset: "+name}
		f.store_buffer(bytes);f.close()
		if not _asset_file_valid(dst,name,expected):return {"error":"Asset extraction verification failed: "+name}
		_asset_advance(expected)
	return {"root":source if direct else ProjectSettings.globalize_path(root),"error":""}
func _append_tri(out:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3)->void:
	for p in [a,b,c]:out.append_array(PackedFloat32Array([p.x,p.y,p.z]))
func _bake_prop(prop:Variant)->bool:
	if not is_instance_valid(prop) or not prop.has_meta("half") or prop.get_meta("kind","")=="Taxi":return false
	# Script-driven props remain moving contacts; don't rebuild their baked mesh each tick.
	if int(prop.get_meta("map_motion",{}).get("mode",0))!=0:return false
	# The main menu temporarily freezes everything; preserve the actual map flag.
	if host.frontend_active and is_instance_valid(host.frontend) and host.frontend.froze_props.has(prop):return bool(host.frontend.froze_props[prop])
	return prop.freeze
func _geometry_signature()->int:
	var data:Array=[host.stage,host.floor_extent]
	for e in host.static_boxes:
		if is_instance_valid(e["node"]) and not e["node"].has_meta("skate_floor_extension"):
			data.append([e["node"].global_transform,e["half"]])
	for prop in host.props:
		if _bake_prop(prop):
			for section in host._prop_collision_parts(prop):data.append(section)
	return hash(data)
func _geometry()->Array:
	var tri:=PackedFloat32Array();var rails:=PackedFloat32Array()
	# A tessellated floor provides the same continuous baseplate for the Skate solver.
	var extent:int=maxi(Park.HALF if host.stage==Park.NAME else 0,roundi(host.floor_extent*0.5))
	var cell:int=40 if host.floor_extent>=400.0 else (16 if host.stage==Park.NAME or host.floor_extent>=200.0 else 8)
	for x in range(-extent,extent,cell):
		for z in range(-extent,extent,cell):
			var a:=Vector3(x,0,z);var b:=Vector3(mini(x+cell,extent),0,z);var c:=Vector3(b.x,0,mini(z+cell,extent));var d:=Vector3(x,0,c.z)
			_append_tri(tri,a,c,b);_append_tri(tri,a,d,c)
	var faces:Array=[[0,2,1,0,3,2],[4,5,6,4,6,7],[0,1,5,0,5,4],[3,7,6,3,6,2],[0,4,7,0,7,3],[1,2,6,1,6,5]]
	var boxes:Array=host.static_boxes.duplicate()
	for prop in host.props:
		if _bake_prop(prop):
			for section in host._prop_collision_parts(prop):boxes.append({"node":prop,"half":section[1],"transform":section[0]})
	for e in boxes:
		if not is_instance_valid(e["node"]) or e["node"].has_meta("skate_floor_extension"):continue
		var h:Vector3=e["half"];var t:Transform3D=e.get("transform",e["node"].global_transform)
		var p:Array=[Vector3(-h.x,-h.y,-h.z),Vector3(h.x,-h.y,-h.z),Vector3(h.x,h.y,-h.z),Vector3(-h.x,h.y,-h.z),Vector3(-h.x,-h.y,h.z),Vector3(h.x,-h.y,h.z),Vector3(h.x,h.y,h.z),Vector3(-h.x,h.y,h.z)]
		for f in faces:
			for k in [0,3]:_append_tri(tri,t*p[f[k]],t*p[f[k+1]],t*p[f[k+2]])
	return [tri,rails]
func _geometry_key(geo:Array)->String:
	return str(hash(geo[0]))+":"+str(hash(geo[1]))
func _feet()->Vector3:
	var f:PackedFloat32Array=host.runtime.part_frames(actor);var p:Vector3=host.runtime.center(actor)
	if f.size()==147:
		var l:Vector3=host.recovery._p(f,3);var r:Vector3=host.recovery._p(f,6);var m:Vector3=(l+r)*0.5;p=Vector3(m.x,m.z,-m.y)
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.65,p-Vector3.UP*1.3))
	return Vector3(hit["position"])+Vector3.UP*0.10 if not hit.is_empty() else p
func _heading()->float:
	var f:PackedFloat32Array=host.runtime.part_frames(actor)
	if f.size()!=147:return 0.0
	var side:Vector3=host.recovery._p(f,4)-host.recovery._p(f,1)
	var front:=Vector3(0,0,1).cross(side).normalized()
	return atan2(front.y,front.x)+PI/2.0
func can_enter()->bool:
	return host.runtime!=null and host.runtime.skate_ready()
func invalidate_session()->void:
	warm_stage="";warm_geometry="";warm_pending=false;warm_signature=0;prewarm_requested=false
	if host.runtime!=null:host.runtime.skate_close()
func request_prewarm()->void:
	if host.session_mode==5 or not keep_warm:return
	prewarm_requested=true;prewarm_after_ms=Time.get_ticks_msec()+600
func background_tick()->void:
	if host.session_mode==5:return
	# Runs in the main menu and other modes. The Rust Session constructor is on
	# its own worker. Never spawn a gameplay actor or step an inactive session.
	if is_instance_valid(preload_label):preload_label.text="Background Skate: "+preload_status
	if not background_enabled or not keep_warm or active or host.runtime==null:return
	var now:int=Time.get_ticks_msec()
	if now>=next_geometry_check_ms:
		next_geometry_check_ms=now+1000
		var signature:int=_geometry_signature()
		if observed_stage!=host.stage or signature!=observed_geometry:
			observed_stage=host.stage;observed_geometry=signature;request_prewarm()
	if not _collect_assets():
		preload_status="Preparing Skate assets";return
	if asset_root_cache.is_empty():
		preload_status="Asset setup failed: "+asset_error;return
	if warm_pending:
		var f:PackedFloat32Array=host.runtime.skate_poll()
		if f.size()==1 and f[0]<0:
			var message:String=str(host.runtime.last_error());var changed:bool=warm_stage!=host.stage or warm_signature!=_geometry_signature()
			invalidate_session();preload_status="Preload failed: "+message
			if changed:request_prewarm()
			return
		if f.size()!=206:
			# Avoid concurrent heavy initializations when browsing maps rapidly.
			if warm_stage!=host.stage:preload_status="Finishing previous warm-up; next: "+host.stage
			return
		warm_pending=false;preload_status="Native Skate warm: "+warm_stage
	if not prewarm_requested or now<prewarm_after_ms:return
	prewarm_requested=false
	var geo:Array=_geometry();var key:String=_geometry_key(geo)
	if warm_stage==host.stage and warm_geometry==key:return
	invalidate_session()
	# Room geometry is exactly what is already loaded in the host, not a park
	# selected on the user's behalf. On enter the real actor is remounted.
	if host.runtime.skate_open(asset_root_cache,geo[0],geo[1],host._default_spawn_position()+Vector3.UP*0.1,0.0):
		warm_stage=host.stage;warm_geometry=key;warm_signature=_geometry_signature();warm_pending=true;preload_status="Warming native Skate: "+warm_stage
	else:preload_status="Native preload unavailable: "+str(host.runtime.last_error())
func enter()->bool:
	combo.reset_session();score_step_dt=0.0
	if is_instance_valid(original_hud):original_hud.prepare_assets();original_hud.reset_session()
	if host.runtime==null or not host.runtime.skate_ready():
		_label("Skate 3 assets converted; native Skate library must be built before playing.");return false
	var at:Vector3=host._default_spawn_position()
	if host.lan!=null and host.lan.skate_room:at.x=host.lan.skate_spawn_offset
	for id in host.agents:
		if host.runtime.center(id).distance_to(at)<1.8:at.x+=1.8
	actor=host.sandbox.spawn("Skater",at,"Average")
	if actor<0:
		_label("Skate 3 needs a free player slot.");return false
	host.agents[actor]["player_owned"]=true
	prewarm_assets();opening_pending=true;open_started_ms=Time.get_ticks_msec();warm_loading=false
	previous_role=host.agents[actor].get("role","Homer");host.agents[actor]["role"]="Skater";host.sandbox.roles[actor]="Skater"
	host._release_native_authority(actor);host.recovery.interrupt_action(actor);host.recovery.cancel(actor);host._clear_native_follow(actor)
	host.runtime.walk(actor,0.0,0.0,0.0);host.runtime.animated(actor,1)
	meat.clear();engine_wiping=false
	active=true;loading=true;bailing=false;packet.clear();previous.clear();dt_pending=0.0;last_pose_time=0.0;history.clear();history_spin.clear();saved_fov=host.cam.fov;host.free_move=false;host.follow=true;host.selected=actor
	_make_board();_label("Preparing native Skate assets…");return true
func _open_engine()->bool:
	if asset_root_cache.is_empty():
		host._skate_failed("Skate asset setup failed: "+asset_error);return false
	# If the correct preloaded worker is still busy, poll it without rebuilding
	# all the map triangles on each physics frame.
	if warm_pending and warm_stage==host.stage and warm_signature==_geometry_signature():
		var waiting:PackedFloat32Array=host.runtime.skate_poll()
		if waiting.is_empty():return false
		if waiting.size()==1 and waiting[0]<0:invalidate_session()
		else:warm_pending=false
	var geo:=_geometry();var key:=_geometry_key(geo);var at:=_feet();start_center=at
	observed_stage=host.stage;observed_geometry=_geometry_signature()
	if warm_stage==host.stage and warm_geometry==key:
		var drain:PackedFloat32Array=host.runtime.skate_poll()
		var reused:int=-1 if drain.size()==1 and drain[0]<0 else host.runtime.skate_mount(at,_heading())
		if reused==0:return false
		if reused>0:
			warm_stage="";warm_pending=false;prewarm_requested=false;opening_pending=false;warm_loading=true;preload_status="Native session in use: "+host.stage;return true
	invalidate_session();warm_geometry=key;warm_loading=false
	if not host.runtime.skate_open(asset_root_cache,geo[0],geo[1],at,_heading()):
		host._skate_failed("Skate startup failed: "+str(host.runtime.last_error()));return false
	opening_pending=false;preload_status="Native session in use: "+host.stage;return true
func _make_board()->void:
	if is_instance_valid(board_root):board_root.queue_free()
	board_root=Node3D.new();board_root.name="NativeSkateboard";host.add_child(board_root);board_nodes.clear()
	for i in range(7):
		var m:=MeshInstance3D.new();var material:=StandardMaterial3D.new();material.roughness=0.88
		if i<4:
			var wheel:=CylinderMesh.new();wheel.top_radius=0.027;wheel.bottom_radius=0.027;wheel.height=0.024;wheel.radial_segments=12;m.mesh=wheel;material.albedo_color=Color(0.89,0.86,0.72)
		else:
			var box:=BoxMesh.new();box.size=Vector3(0.19,0.037,0.075) if i<6 else Vector3(0.20,0.022,0.80);m.mesh=box;material.albedo_color=Color(0.27,0.28,0.30) if i<6 else Color(0.14,0.12,0.16)
		m.material_override=material;board_root.add_child(m);board_nodes.append(m)
	board_root.hide()
func _v(f:PackedFloat32Array,o:int)->Vector3:return Vector3(f[o],f[o+1],f[o+2])
func _n(p:Vector3)->Vector3:return Vector3(p.x,-p.z,p.y)
func _bone(i:int)->Vector3:
	var p:=_v(packet,8+i*3)
	return _n(p) if p.is_finite() and p.length_squared()<1.0e8 else Vector3.INF
func _joint(f:PackedFloat32Array,i:int,r:Array)->Vector3:
	var p:Vector3=host.recovery._p(f,i)
	var a:Array=r[i].get("anchor",[0,0,0])
	return p+host.recovery._q(f,i)*Vector3(a[0],a[1],a[2]) if i>0 else p
func _desc(r:Array,i:int,root:int)->bool:
	while i>=0:
		if i==root:return true
		if i==0:break
		i=int(r[i].get("parent",-1))
	return false
func _turn_subtree(f:PackedFloat32Array,part:int,next:int,d:Vector3,r:Array)->PackedFloat32Array:
	var pivot:=_joint(f,part,r);var old:=_joint(f,next,r)-pivot
	if not d.is_finite() or d.length()<0.001 or old.length()<0.001:return f
	var q:=Quaternion(old.normalized(),d.normalized());var out:=PackedFloat32Array()
	for i in range(21):
		var pos:Vector3=host.recovery._p(f,i);var rot:Quaternion=host.recovery._q(f,i)
		if _desc(r,i,part):pos=pivot+q*(pos-pivot);rot=(q*rot).normalized()
		host.recovery._put(out,pos,rot)
	return out
func _retarget()->PackedFloat32Array:
	var hips:=_bone(0);var side:=_bone(16)-_bone(12)
	if not hips.is_finite() or not side.is_finite() or side.length()<0.001 or not host.recovery.clips.has("idle"):return PackedFloat32Array()
	var rest:PackedFloat32Array=host.recovery._sample("idle",0.0)
	var rest_side:Vector3=host.recovery._p(rest,4)-host.recovery._p(rest,1)
	var turn:=Quaternion(Vector3(0,0,1),atan2(side.y,side.x)-atan2(rest_side.y,rest_side.x))
	var f:PackedFloat32Array=host.recovery._placed(rest,hips-turn*host.recovery._p(rest,0),turn);var r:Array=host.agents[actor]["rig"]
	for e in LINKS:
		var a:=_bone(e[2]);var b:=_bone(e[3])
		if a.is_finite() and b.is_finite():f=_turn_subtree(f,e[0],e[1],b-a,r)
	var l:=_bone(14);var rr:=_bone(18)
	if l.is_finite() and rr.is_finite():
		var correction:Vector3=(l+rr-_joint(f,3,r)-_joint(f,6,r))*0.5
		for i in range(21):
			var o:int=i*7;f[o]+=correction.x;f[o+1]+=correction.y;f[o+2]+=correction.z
	return f
func _board_pose()->void:
	if not is_instance_valid(board_root) or packet.size()!=206:return
	var p:Array[Vector3]=[]
	for i in range(7):p.append(_v(packet,80+i*16+12))
	for pos in p:
		if not pos.is_finite():return
	var along:Vector3=(p[4]-p[5]).normalized()
	var across:Vector3=p[1]-p[0];across=(across-along*across.dot(along)).normalized()
	if along.length_squared()<0.5 or across.length_squared()<0.5:return
	var up:Vector3=along.cross(across).normalized()
	var frame:=Basis(across,up,along).orthonormalized();var wheels:=Basis(along,across,up).orthonormalized()
	board_root.show()
	for i in range(7):
		board_nodes[i].show();board_nodes[i].global_transform=Transform3D(wheels if i<4 else frame,p[i])
func _controls(dt:float)->Array:
	if is_instance_valid(touch_hud) and touch_hud.editing:return [0,0,0,0,0,0,0]
	var foot:bool=packet.size()==206 and packet[0]>0.5
	var push:=_key("forward","Push");var brake:=_key("back","Brake")
	var steer:float=float(_key("right","Right"))-float(_key("left","Left"))
	var move_y:float=float(push)-float(brake);var shift:=_key("sprint","RT");var ctrl:=_key("skate_brake","LT")
	var bit:int=0
	if _key("skate_mount") or step_off>0.0:bit|=0x8000
	if _key("skate_lb","LB"):bit|=0x100
	if _key("skate_rb","RB"):bit|=0x200
	if _key("skate_ls"):bit|=0x40
	if _key("skate_rs"):bit|=0x80
	if not gesture_release_pending and not gesture_queue.is_empty():bit|=gesture_queue[0]
	var right:=right_axis if right_touch>=0 else mouse_stick
	if left_touch>=0:
		steer=left_axis.x
		if foot:move_y=left_axis.y
	if flick!=Vector2.ZERO:
		right=Vector2(0,-1) if flick_time<0.12 else flick;flick_time+=dt
		if flick_time>=0.22:flick=Vector2.ZERO
	step_off=maxf(0.0,step_off-dt)
	var rt:int=255 if shift else 0
	if foot:
		shift=shift or down.has("Run");ctrl=ctrl or down.has("Drop")
		if shift:bit|=0x1000
		if _key("skate_jump","Jump") or flick!=Vector2.ZERO:bit|=0x4000
		rt=255 if (_key("skate_grab","Board") or down.has("Throw")) else 0
	else:
		if push:bit|=0x1000
		if brake:bit|=0x2000
		if _key("skate_grab","Grab"):bit|=0x4000
		move_y=0.0
	var lx:int=int(steer*32767);var ly:int=int(move_y*32767);var rx:int=int(right.x*32767);var ry:int=int(right.y*32767)
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty():
		var p:int=pads[0]
		for pair in [[JOY_BUTTON_A,0x1000],[JOY_BUTTON_B,0x2000],[JOY_BUTTON_X,0x4000],[JOY_BUTTON_Y,0x8000],[JOY_BUTTON_LEFT_SHOULDER,0x100],[JOY_BUTTON_RIGHT_SHOULDER,0x200],[JOY_BUTTON_LEFT_STICK,0x40],[JOY_BUTTON_RIGHT_STICK,0x80],[JOY_BUTTON_DPAD_UP,1],[JOY_BUTTON_DPAD_DOWN,2],[JOY_BUTTON_DPAD_LEFT,4],[JOY_BUTTON_DPAD_RIGHT,8]]:
			if Input.is_joy_button_pressed(p,pair[0]):bit|=pair[1]
		var l:=Vector2(Input.get_joy_axis(p,JOY_AXIS_LEFT_X),-Input.get_joy_axis(p,JOY_AXIS_LEFT_Y));var rr:=Vector2(Input.get_joy_axis(p,JOY_AXIS_RIGHT_X),-Input.get_joy_axis(p,JOY_AXIS_RIGHT_Y))
		if l.length()>0.15:lx=int(l.x*32767);ly=int(l.y*32767)
		if rr.length()>0.15:rx=int(rr.x*32767);ry=int(rr.y*32767)
		rt=maxi(rt,int(clampf(Input.get_joy_axis(p,JOY_AXIS_TRIGGER_RIGHT),0,1)*255));ctrl=ctrl or Input.get_joy_axis(p,JOY_AXIS_TRIGGER_LEFT)>0.1
	return [bit,255 if ctrl else 0,rt,lx,ly,rx,ry]
func key(event:InputEventKey)->bool:
	if not active:return false
	var a:String=PCBindings.resolve("Skate 3",event)
	if a=="skate_gmenu":
		if event.pressed and not event.echo and not loading and not host.free_move and is_instance_valid(touch_hud):
			if touch_hud.gesture_menu:touch_hud.close_gestures()
			else:reset_touch();touch_hud.toggle_gestures();layout()
		return true
	if a in ["skate_gup","skate_gdown","skate_gleft","skate_gright"]:
		if event.pressed and not event.echo and not host.free_move and not loading:queue_gesture({"skate_gup":"Gesture Up","skate_gdown":"Gesture Down","skate_gleft":"Gesture Left","skate_gright":"Gesture Right"}[a])
		return true
	if a=="skate_toggle" and event.pressed and not event.echo:
		host._toggle_skate();return true
	if a=="skate_mount":
		if event.pressed and not event.echo and bailing:toggle_mount()
		return true
	if a in ["skate_jump","skate_kick","skate_heel"]:
		if event.pressed and not event.echo and not bailing and not host.free_move and (packet.is_empty() or packet[0]<0.5):_flick({"skate_jump":"Ollie","skate_kick":"Kickflip","skate_heel":"Heelflip"}[a])
		return true
	return not a.is_empty()
func set_native_camera(on:bool)->void:
	native_camera=on;manual_fingers.clear();manual_mouse=false
	if not on and is_instance_valid(host.cam):
		var back:Vector3=host.cam.global_basis.z.normalized()
		host.yaw=atan2(back.x,back.z);host.pitch=asin(clampf(back.y,-1.0,1.0))
		if active and host.agents.has(actor):
			host.follow=true
			host.target=host.runtime.center(actor)
			host.distance=clampf(host.cam.global_position.distance_to(host.target),1.2,25.0)
func manual_camera_input(event:InputEvent)->bool:
	if not active or loading or native_camera or host.free_move:
		manual_fingers.clear();manual_mouse=false;return false
	if event is InputEventScreenTouch:
		if event.pressed:
			if not host._inside_view(event.position):return false
			manual_fingers[event.index]=event.position;return true
		return manual_fingers.erase(event.index)
	if event is InputEventScreenDrag and manual_fingers.has(event.index):
		var old:Vector2=manual_fingers[event.index];manual_fingers[event.index]=event.position
		if manual_fingers.size()==1:host._orbit_touch(event.position-old)
		elif manual_fingers.size()==2:
			for other in manual_fingers:
				if other!=event.index:
					var at:Vector2=manual_fingers[other];host._touch_zoom(old.distance_to(at),event.position.distance_to(at));break
		return true
	if event is InputEventMouseButton and event.device!=-1:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if event.pressed and host._inside_view(event.position):manual_mouse=true;return true
			if not event.pressed and manual_mouse:manual_mouse=false;return true
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and host._inside_view(event.position):
			host.distance=clampf(host.distance+(-0.4 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.4),1.2,25.0);return true
	if event is InputEventMouseMotion and manual_mouse:
		host._orbit_touch(event.relative);return true
	return false
func mouse_motion(event:InputEventMouseMotion)->void:
	if active and not bailing and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):mouse_stick=(mouse_stick+event.relative*Vector2(0.04,-0.04)).limit_length(1.0)
func toggle_mount()->void:
	if not active or loading:return
	if bailing:
		if not host.agents.has(actor):return
		if host.runtime.is_fallen(actor) or not host.recovery.feet_supported(actor):_label("Get upright before remounting.");return
		if host.runtime.skate_mount(_feet(),_heading())>0:
			meat.finish()
			bailing=false;loading=true;warm_loading=true;open_started_ms=Time.get_ticks_msec();previous.clear();history.clear();history_spin.clear();host.recovery.cancel(actor);host.runtime.animated(actor,1)
			if is_instance_valid(loose):
				for m in board_nodes:m.reparent(board_root,true)
				loose.queue_free();loose=null
			_label("Remounting…");layout()
	else:step_off=0.3
func _handoff(as_bail:bool)->void:
	if not host.agents.has(actor):return
	var f:PackedFloat32Array=host.runtime.part_frames(actor);var states:PackedFloat32Array=host.recovery._state_array(f,previous,1.0/60.0)
	if states.size()==273 and packet.size()==206:
		var v:=_n(_v(packet,2));var w:=_n(_v(packet,5));var center:Vector3=host.recovery._p(f,0)
		if as_bail:
			for k in range(history.size()):
				if history[k].length_squared()>v.length_squared():v=history[k];w=history_spin[k]
		for i in range(21):
			var lin:Vector3=(v+w.cross(host.recovery._p(f,i)-center)).limit_length(22.0);var spin:=w.limit_length(30.0);var o:int=i*13
			for k in range(3):states[o+7+k]=lin[k];states[o+10+k]=spin[k]
	if host.recovery.has_cuts(actor) or states.size()!=273 or host.runtime.handoff(actor,states)<0:host.runtime.animated(actor,0)
	if as_bail:
		var center:Vector3=host.runtime.center(actor);var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center,center-Vector3.UP*1.3))
		host.runtime.task(actor,"highfall" if hit.is_empty() or last_state.contains("Air") else "catch")
	else:host.runtime.task(actor,"balance")
func bail(reason:String)->void:
	if not active or bailing:return
	if packet.is_empty():_label("Skate is still loading. Wait for the first native pose or choose another mode.");return
	var entry_speed:float=_v(packet,2).length()
	for v in history:entry_speed=maxf(entry_speed,v.length())
	combo.fail();_handoff(true);meat.start(actor,entry_speed,false);engine_wiping=false;bailing=true;loading=false;dt_pending=0.0;bail_delay=0.7
	if is_instance_valid(board_root) and board_root.visible:
		loose=RigidBody3D.new();loose.name="LooseSkateboard";loose.mass=2.2;host.add_child(loose);loose.global_transform=board_nodes[6].global_transform
		var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(0.22,0.055,0.80);shape.shape=box;loose.add_child(shape)
		for m in board_nodes:
			var t:Transform3D=m.global_transform;m.reparent(loose,true);m.global_transform=t
		loose.linear_velocity=_v(packet,2);loose.angular_velocity=_v(packet,5).limit_length(20.0);board_root.hide()
	_label("Euphoria bail: "+reason)
func tick(dt:float)->void:
	if not active:return
	if not host.agents.has(actor):
		host._skate_failed("Skate actor removed. Choose Skate 3 to start again.");return
	if opening_pending:
		if not _collect_assets():return
		if not _open_engine():return
	if bailing:
		combo.age_result(dt)
		# A native Step may still be outstanding when the manual bail happens.
		# Drain its result so skate_mount cannot remain stuck in the busy state.
		var pending:PackedFloat32Array=host.runtime.skate_poll()
		if pending.size()==1 and pending[0]<0:
			host._skate_failed("Skate runtime after bail: "+str(host.runtime.last_error()));return
		bail_delay=maxf(0.0,bail_delay-dt)
		if bail_delay<=0.0 and auto_rejoin and (meat.actor<0 or meat.done>=0.0) and not host.runtime.is_fallen(actor) and host.recovery.feet_supported(actor) and not host.recovery.rising(actor):
			post_rejoin=true;toggle_mount()
		return
	var f:PackedFloat32Array=host.runtime.skate_poll()
	if f.size()==1 and f[0]<0:
		var message:String=str(host.runtime.last_error());host._skate_failed("Skate runtime: "+message);return
	if f.size()==206:
		var first_pose:bool=loading
		var prior_packet:PackedFloat32Array=packet
		packet=f;loading=false
		if post_rejoin:step_off=0.3;post_rejoin=false
		var v_now:=_n(_v(packet,2));var w_now:=_n(_v(packet,5));history.append(v_now);history_spin.append(w_now)
		if history.size()>8:history.pop_front();history_spin.pop_front()
		last_state=str(host.runtime.skate_info(0));last_trick=str(host.runtime.skate_info(1));var pose:=_retarget()
		if pose.size()!=147:host._skate_failed("Skate skeleton retarget failed (missing native hips/thighs or idle pose).");return
		if not host.recovery._apply(actor,pose,previous,maxf(last_pose_time,1.0/60.0)):host._skate_failed("Skate pose rejected by native Delirium: "+str(host.runtime.last_error()));return
		if first_pose:
			combo.seed(last_state,last_trick)
			_record_load_time()
			host._mode_notice("Skate 3 ready • native pose received")
			layout()
		previous=pose
		var pose_dt:float=maxf(last_pose_time,1.0/60.0)
		last_pose_time=0.0;_board_pose()
		if engine_bails:
			var wiping:bool=packet[1]>0.5
			if wiping and not engine_wiping:
				combo.fail()
				var entry_speed:float=v_now.length()
				for v in history:entry_speed=maxf(entry_speed,v.length())
				meat.start(actor,entry_speed,true)
			elif engine_wiping and not wiping:meat.finish()
			if wiping and engine_wiping:meat.sample(pose_dt,true)
			engine_wiping=wiping
		if packet[1]>0.5 and not engine_bails:bail("wipeout");return
		# Rust owns the baked geometry. Check moving Godot props against the
		# actual native hip sweep, without adding a second floor solver.
		if not first_pose and prior_packet.size()==206:
			var before:Vector3=_v(prior_packet,8);var after:Vector3=_v(packet,8)
			if before.distance_squared_to(after)>0.0001 and before.distance_squared_to(after)<9.0:
				var contact:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(before,after))
				if not contact.is_empty() and contact["collider"] is RigidBody3D and not contact["collider"].freeze:
					bail("moving obstacle");return
		# Match the original room's high-speed wall bailout; moving props are Godot-side contacts.
		var fast:=0.0;var travel:=Vector3.ZERO
		for vv in history:
			var planar:=Vector3(vv.x,0,-vv.y)
			if planar.length()>fast:fast=planar.length();travel=planar.normalized()
		if packet[0]<0.5 and fast>1.5 and travel.length_squared()>0.5:
			var feet:Vector3=_v(packet,8)+Vector3.DOWN*0.55
			var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(feet,feet+travel*clampf(fast*0.07,0.18,0.9)))
			if not hit.is_empty() and absf(Vector3(hit["normal"]).y)<0.6 and (hit["collider"] is RigidBody3D or (not engine_bails and fast>4.0 and Vector2(v_now.x,v_now.y).length()<1.0)):
				bail("hit an obstacle");return
		if _bone(0).is_finite() and maxf(absf(packet[8]),absf(packet[10]))>maxf(float(Park.HALF if host.stage==Park.NAME else 0),host.floor_extent*0.5)-1.0:bail("map edge");return
		if not first_pose:
			combo.sample(last_state,last_trick,packet[0]>0.5,packet[1]>0.5,score_step_dt,Vector2(packet[2],packet[4]).length())
		if is_instance_valid(touch_hud):touch_hud.queue_redraw()
		if is_instance_valid(status):status.text=last_state+" • "+last_trick
		if is_instance_valid(info):info.text=last_state+" • "+last_trick
	last_pose_time+=dt;dt_pending=minf(dt_pending+dt,0.12)
	var c:=_controls(dt)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):mouse_stick=Vector2.ZERO
	else:mouse_stick*=exp(-dt*12.0)
	if not loading:
		var result:int=host.runtime.skate_step(dt_pending,c[0],c[1],c[2],c[3],c[4],c[5],c[6])
		if result>0:score_step_dt=dt_pending;dt_pending=0.0;_accept_gesture_step()
		elif result<0:host._skate_failed("Skate native step failed: "+str(host.runtime.last_error()))
func post_physics(dt:float)->void:
	if active and meat.actor>=0 and (not meat.engine or meat.done>=0.0):meat.sample(dt,false)
func _load_key()->String:
	return ("warm" if warm_loading else "cold")+"_"+host.stage
func _record_load_time()->void:
	var elapsed:float=maxf(0.001,float(Time.get_ticks_msec()-open_started_ms)/1000.0)
	var key:String=_load_key();var old:float=float(native_history.get(key,elapsed))
	native_history[key]=lerpf(old,elapsed,0.35)
	var cfg:=ConfigFile.new()
	for k in native_history:cfg.set_value("native",k,native_history[k])
	cfg.save("user://skate-load-times.cfg")
func ui_tick()->void:
	if not active:
		if is_instance_valid(original_hud):original_hud.hide()
		if is_instance_valid(load_panel):load_panel.hide()
		return
	var now:int=Time.get_ticks_msec()
	if now-last_ui_ms<100:return
	last_ui_ms=now
	if is_instance_valid(original_hud) and original_hud.visible:original_hud.queue_redraw()
	if not is_instance_valid(load_panel):return
	load_panel.visible=loading and host.session_mode==4
	if not loading:return
	var elapsed:float=float(now-open_started_ms)/1000.0
	if opening_pending:
		var a:Array=_asset_snapshot();var count:int=int(a[0]);var total:int=int(a[1])
		var fraction:float=float(count)/maxf(float(total),1.0)
		var file_elapsed:float=maxf(0.001,float(now-int(a[4]))/1000.0)
		var eta:float=file_elapsed*(1.0-fraction)/maxf(fraction,0.0001)
		load_bar.indeterminate=total==0;load_bar.show_percentage=total>0;load_bar.value=fraction*100.0
		load_detail.text="Assets · %d/%d files · %.1f/%.1f MB"%[count,total,float(a[2])/1000000.0,float(a[3])/1000000.0] if total>0 else "Reading asset manifest…"
		load_eta.text=("Files: ~%.1f s left · native engine next"%eta) if count>0 and total>0 else "Measuring file throughput…"
	else:
		var estimate:float=float(native_history.get(_load_key(),0.0))
		load_detail.text="Restoring native session" if warm_loading else "Loading native animations, graphs and world"
		# The installed ABI only returns the first pose, not internal substage counts.
		# Use measured previous load time when available; don't invent first-run progress.
		load_bar.indeterminate=estimate<=0.0 or elapsed>=estimate
		load_bar.show_percentage=not load_bar.indeterminate
		if not load_bar.indeterminate:load_bar.value=minf(99.0,100.0*elapsed/estimate)
		load_eta.text="~%.1f s left · based on previous load"%maxf(0.0,estimate-elapsed) if estimate>elapsed else ("%.1f s · engine still initializing"%elapsed if estimate>0.0 else "%.1f s · measuring first native load"%elapsed)
func camera_tick()->bool:
	if active and not bailing and not loading and native_camera and not host.free_move and packet.size()==206 and packet[192]>0.5:
		var at:=_v(packet,193);var ahead:=_v(packet,202);var up:=_v(packet,199)
		if at.is_finite() and ahead.is_finite() and up.is_finite() and ahead.length()>0.1 and up.length()>0.1 and absf(ahead.normalized().dot(up.normalized()))<0.99:
			host.cam.global_position=at;host.cam.look_at(at+ahead,up);host.cam.fov=clampf(packet[205],25.0,100.0)
			return true
	if active:host.cam.fov=saved_fov
	return false
func leave(remove_player:bool=true)->void:
	manual_fingers.clear();manual_mouse=false
	combo.reset_session();score_step_dt=0.0
	var old_actor:int=actor
	if is_instance_valid(original_hud):original_hud.hide();original_hud.reset_session()
	if is_instance_valid(touch_hud):touch_hud.cancel_editor()
	meat.clear();engine_wiping=false
	if active and not bailing and host.agents.has(actor):_handoff(false)
	if keep_warm and active and not loading and packet.size()==206:
		warm_stage=host.stage;warm_pending=false;preload_status="Native Skate warm: "+warm_stage
	else:invalidate_session()
	opening_pending=false
	if host.agents.has(actor):host.agents[actor]["role"]=previous_role;host.sandbox.roles[actor]=previous_role
	if is_instance_valid(board_root):board_root.queue_free()
	if is_instance_valid(loose):loose.queue_free()
	if active and is_instance_valid(host.cam):host.cam.fov=saved_fov
	reset_touch();board_root=null;loose=null;board_nodes.clear();active=false;bailing=false;loading=false;actor=-1;packet.clear();previous.clear();down.clear();touch_actions.clear();history.clear();history_spin.clear();post_rejoin=false;flick=Vector2.ZERO

	request_prewarm()
	if remove_player and host.agents.has(old_actor):
		host.selected=old_actor;host._remove_homer()
