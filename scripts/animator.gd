extends RefCounted
## Scene timeline. Native pose keys freeze actors without replacing their solver;
## physics keys hand the interpolated state/velocity back to Delirium.
const SAVE_PATH="user://delirium-animation-v1.dat"
const FRAME_RATE=60.0
const Overlay=preload("res://scripts/animator_overlay.gd")
var overlay
var onion_previous:CheckBox
var onion_next:CheckBox
var muscle_weight:SpinBox
const MUSCLE_ADAPTIVE=0
const MUSCLE_BALANCER=1
const MUSCLE_DEVELOPER=2
const MUSCLE_NAMES=["Adaptive","Balancer Priority","Developer"]
const MUSCLE_SHORT=["Adaptive","Balance","Dev"]
# Preserve the existing editor behavior and old timeline keys.
var muscle_mode:int=MUSCLE_DEVELOPER
var muscle_buttons:Array[Button]=[]
var muscle_owned:Dictionary={}
var muscle_error:=""
const TASKS=["free physics","balance","relax","catch","brace","highfall","fall","roll","fire","jump","jump roll","pose","rise","swim","dry"]
var host
var panel:PanelContainer
var lanes:Control
var use_cinematic:=true
var frozen_actor_before:Dictionary={}
var timeline:HSlider
var status:Label
var track_picker:OptionButton
var part_picker:OptionButton
var reaction_picker:OptionButton
var message_edit:LineEdit
var gizmo_picker:OptionButton
var key_view:ItemList
var time_label:Label
var duration_input:SpinBox
var play_button:Button
var camera_follow:CheckBox
var step_input:SpinBox
var tracks:Dictionary={}
var bindings:Dictionary={}
var cameras:Dictionary={}
var next_id:=1
var target_key:=""
var part:=0
var dragging:=false
var drag_origin:=Vector3.ZERO
var drag_start:Variant
var drag_point:=Vector3.ZERO
var playing:=false
var entered:=false
var playhead:=0.0
var length:=10.0
var owed:=0.0
var live:Dictionary={}
var cache:Dictionary={}
var replaying_prefix:=false
var initial:Dictionary={}
var frozen_before:Dictionary={}
var prior_running:=true
var prior_follow:=true
var prior_free_move:=false
var updating:=false
var save_pending:=false
var save_delay:=0.0
var last_status:=""
var camera_key:=""
var preview_camera:=false
var pose_mode:=0
var last_frame:=0
var dirty:=false
var edited_parts:Dictionary={}
var end_hold:Dictionary={}
var video
var video_fps:OptionButton
var physics_duration:SpinBox
var whole_pose:CheckBox
var physics_serial:=0
var recording:bool=false
var record_due:bool=false
var record_frame:int=0
var record_count:int=0
var record_fps:int=30
var record_old_cap:int=60
var record_old_steps:int=8
var record_path:String=""
var record_name:LineEdit
var record_camera:Transform3D

func _init(studio)->void:
	host=studio
	if host!=null:overlay=Overlay.new(host)

func _btn(parent:Control,text_value:String,action:Callable)->Button:
	var b:=Button.new();b.text=text_value;b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size.y=32;parent.add_child(b);b.pressed.connect(action);return b
func _muscle_button(parent:Control)->Button:
	var b:=Button.new()
	b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size.y=32;parent.add_child(b)
	muscle_buttons.append(b)
	var menu:=PopupMenu.new();menu.name="MuscleModeMenu";b.add_child(menu)
	for i in range(MUSCLE_NAMES.size()):menu.add_radio_check_item(MUSCLE_NAMES[i],i)
	menu.id_pressed.connect(_set_muscle_mode)
	var hold:=Timer.new();hold.one_shot=true;hold.wait_time=0.45;b.add_child(hold)
	b.button_down.connect(func():
		b.set_meta("muscle_held",false)
		hold.start())
	b.button_up.connect(func():hold.stop())
	hold.timeout.connect(func():
		if not b.button_pressed or recording:return
		b.set_meta("muscle_held",true)
		for i in range(menu.item_count):menu.set_item_checked(i,menu.get_item_id(i)==muscle_mode)
		menu.popup(Rect2i(Vector2i(b.get_screen_position()+Vector2(0,b.size.y)),Vector2i(maxi(160,ceili(b.size.x)),0))))
	b.pressed.connect(func():
		if not bool(b.get_meta("muscle_held",false)):add_muscular())
	_refresh_muscle_buttons()
	return b
func _refresh_muscle_buttons()->void:
	for b in muscle_buttons:
		if not is_instance_valid(b):continue
		b.text="+ Muscle · "+MUSCLE_SHORT[muscle_mode]
		b.tooltip_text="Tap to add a muscle key; hold for PSAnimateStable modes. Current: "+MUSCLE_NAMES[muscle_mode]
func _set_muscle_mode(mode:int)->void:
	if mode<0 or mode>=MUSCLE_NAMES.size() or recording:return
	muscle_mode=mode
	_refresh_muscle_buttons()
	_note("Muscle mode: "+MUSCLE_NAMES[mode]+(" • use a Balance physics range" if mode!=MUSCLE_DEVELOPER else " • full joint control"))
static func _muscle_policy(key:Dictionary)->int:
	return clampi(int(key.get("muscle_mode",MUSCLE_DEVELOPER)),MUSCLE_ADAPTIVE,MUSCLE_DEVELOPER)
func _label(parent:Control,value:String)->Label:
	var l:=Label.new();l.text=value;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(l);return l
func build(tab:VBoxContainer,root:Control)->void:
	_label(tab,"ANIMATOR • Pose / native physics / camera")
	_label(tab,"Select a Homer, prop or camera in the scene. Drag poses with Grab; choose a part and move or rotate it manually. Physics keys release the object into the native simulation.")
	track_picker=OptionButton.new();tab.add_child(track_picker);track_picker.item_selected.connect(_select_track)
	part_picker=OptionButton.new();tab.add_child(part_picker);part_picker.item_selected.connect(func(i:int):part=part_picker.get_item_id(i);_update_overlay())
	gizmo_picker=OptionButton.new();tab.add_child(gizmo_picker)
	for label_text in ["Drag pose (joint rotation)","Move whole object", "Move selected subtree", "Rotate selected subtree"]:gizmo_picker.add_item(label_text)
	gizmo_picker.item_selected.connect(func(i:int):pose_mode=i)
	onion_previous=CheckBox.new();onion_previous.text="Blue onion skin • previous pose key";onion_previous.button_pressed=true;tab.add_child(onion_previous)
	onion_next=CheckBox.new();onion_next.text="Red onion skin • next pose key";onion_next.button_pressed=true;tab.add_child(onion_next)
	onion_previous.toggled.connect(_onion_changed)
	onion_next.toggled.connect(_onion_changed)
	var grid:=GridContainer.new();grid.columns=2;tab.add_child(grid)
	step_input=SpinBox.new();step_input.min_value=0.01;step_input.max_value=1.0;step_input.step=0.01;step_input.value=0.1;tab.add_child(step_input)
	_label(tab,"Move step (m); rotation step = value × 90°")
	for pair in [["X−",Vector3.LEFT],["X+",Vector3.RIGHT],["Y−",Vector3.DOWN],["Y+",Vector3.UP],["Z−",Vector3.FORWARD],["Z+",Vector3.BACK]]:
		_btn(grid,"Move "+pair[0],_manual.bind(pair[1],false))
	for pair in [["X−",Vector3.LEFT],["X+",Vector3.RIGHT],["Y−",Vector3.DOWN],["Y+",Vector3.UP],["Z−",Vector3.FORWARD],["Z+",Vector3.BACK]]:
		_btn(grid,"Rotate "+pair[0],_manual.bind(pair[1],true))
	whole_pose=CheckBox.new();whole_pose.text="Record whole Homer (otherwise edited parts)";tab.add_child(whole_pose)
	_btn(tab,"Add pose key",add_pose)
	_muscle_button(tab)
	muscle_weight=SpinBox.new();muscle_weight.min_value=0.0;muscle_weight.max_value=1.0;muscle_weight.step=0.05;muscle_weight.value=1.0;tab.add_child(muscle_weight)
	_label(tab,"Hold Muscle to choose Adaptive, Balancer Priority or Developer. Balanced modes use a Balance physics range; only selected joints are driven.")
	_label(tab,"Physics ranges: drag either orange edge to resize; pose diamonds may overlap.")
	physics_duration=SpinBox.new();physics_duration.min_value=0.05;physics_duration.max_value=120;physics_duration.step=0.05;physics_duration.value=2.0;tab.add_child(physics_duration)
	reaction_picker=OptionButton.new();tab.add_child(reaction_picker)
	for task in TASKS:reaction_picker.add_item(task)
	_btn(tab,"Add physics key",add_physics)
	message_edit=LineEdit.new();message_edit.placeholder_text="Native message, e.g. bodyBalance start=true";tab.add_child(message_edit)
	_btn(tab,"Add native reaction key",add_reaction)
	_btn(tab,"Add camera",add_camera)
	_btn(tab,"Capture editor camera pose",capture_camera)
	camera_follow=CheckBox.new();camera_follow.text="Use cinematic camera on playback";camera_follow.button_pressed=true;tab.add_child(camera_follow);camera_follow.toggled.connect(func(v:bool):use_cinematic=v)
	var preview:=CheckBox.new();preview.text="Preview cinematic camera while editing";tab.add_child(preview);preview.toggled.connect(func(v:bool):preview_camera=v)
	_btn(tab,"Spawn menu",func():host._open_named("Spawn"))
	record_name=LineEdit.new();record_name.placeholder_text="Video filename";record_name.text="animation";tab.add_child(record_name)
	video_fps=OptionButton.new();video_fps.add_item("30 FPS",30);video_fps.add_item("60 FPS",60);tab.add_child(video_fps)
	_btn(tab,"Export full timeline as MP4",start_export)
	_btn(tab,"Cancel video export",cancel_export)
	_btn(tab,"Copy last MP4 to another folder…",copy_video_dialog)
	_label(tab,"MP4/MJPEG, video only. Captures the 3D view from zero to the timeline duration. H.264 conversion tool included.")
	_btn(tab,"Re-record all physics",func():stop();_changed();_note("Physics recording cleared"))
	_btn(tab,"Save animation",save)
	_btn(tab,"Load saved scene & animation",load_saved)
	_label(tab,"Keys (selected track)")
	key_view=ItemList.new();key_view.custom_minimum_size.y=115;tab.add_child(key_view);key_view.item_selected.connect(func(i:int):seek(float(key_view.get_item_metadata(i))))
	_btn(tab,"Delete selected key",delete_key)
	_btn(tab,"Return to Playroom",func():host._set_session(0))
	panel=PanelContainer.new();panel.mouse_filter=Control.MOUSE_FILTER_STOP;root.add_child(panel)
	panel.add_theme_stylebox_override("panel",preload("res://scripts/editor_theme.gd").card(Color(1,1,1,0.65)))
	var v:=VBoxContainer.new();panel.add_child(v)
	var row:=HBoxContainer.new();v.add_child(row)
	_btn(row,"|◀",func():seek(0.0));play_button=_btn(row,"▶",toggle_play);_btn(row,"■",stop)
	_btn(row,"+ Pose",add_pose);_muscle_button(row);_btn(row,"+ Physics",add_physics);_btn(row,"+ Camera",add_camera);_btn(row,"Capture",capture_camera)
	time_label=Label.new();row.add_child(time_label);time_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	duration_input=SpinBox.new();duration_input.min_value=1;duration_input.max_value=120;duration_input.step=0.1;duration_input.value=length;row.add_child(duration_input);duration_input.value_changed.connect(func(val:float):
		if recording:duration_input.set_value_no_signal(length);return
		length=val;timeline.max_value=length;_changed())
	timeline=HSlider.new();timeline.min_value=0;timeline.max_value=length;timeline.step=1.0/FRAME_RATE;timeline.custom_minimum_size.y=30;v.add_child(timeline)
	timeline.value_changed.connect(func(val:float):
		if not updating:seek(val))
	lanes=preload("res://scripts/animator_lanes.gd").new();lanes.animator=self;v.add_child(lanes)
	status=_label(v,"Timeline ready");status.add_theme_font_size_override("font_size",11)
	panel.hide()
func layout()->void:
	if not is_instance_valid(panel):return
	panel.visible=entered and not host.ui_hidden
	if not panel.visible:return
	var w:float=host.ui_root.size.x;var h:float=host.ui_root.size.y
	var left:float=maxf(w*0.32,host.drawer.get_global_rect().end.x+8 if host.drawer.visible else w*0.14)
	# The expanded tab picker and timeline cannot consume the same bottom region.
	if host.drawn_ui!=null and host.drawn_ui.expanded:
		var columns:int=ceili(float(host.drawn_ui.tab_buttons.size())/4.0)
		left=maxf(left,(147.0+104.0*maxi(columns-2,0)+100.0)*host.drawn_ui.art_scale+8.0)
	left=minf(left,maxf(0.0,w-300.0))
	panel.position=Vector2(left,maxf(36.0,h-190));panel.size=Vector2(maxf(w-left-8,240.0),182)
func _onion_changed(_enabled:bool)->void:
	if entered:dirty=true;save_pending=true;save_delay=0.5
	_update_overlay()
func _neighbor_pose(k:String,t:float,previous:bool)->Dictionary:
	var result:Dictionary={}
	if not tracks.has(k):return result
	for key in tracks[k]["keys"]:
		if not _is_pose(key):continue
		var time:float=float(key["t"])
		if previous and time<t-0.00001:result=key
		elif not previous and time>t+0.00001:return key
	return result
func _update_overlay()->void:
	if overlay==null:return
	if not entered or playing or recording or host.ui_hidden or not bindings.has(target_key) or bindings[target_key]["type"]!="actor":overlay.hide();return
	var id:int=int(bindings[target_key]["id"])
	if not host.agents.has(id):overlay.hide();return
	var prev:Dictionary=_neighbor_pose(target_key,playhead,true) if onion_previous.button_pressed else {}
	var next:Dictionary=_neighbor_pose(target_key,playhead,false) if onion_next.button_pressed else {}
	overlay.update(id,part,prev.get("value",PackedFloat32Array()),next.get("value",PackedFloat32Array()))
func covers(p:Vector2)->bool:return is_instance_valid(panel) and panel.visible and panel.get_global_rect().has_point(p)
func _note(value:String)->void:
	last_status=value
	if is_instance_valid(status):status.text=value
func _invalidate_from(t:float)->void:
	var frame:int=roundi(t*FRAME_RATE)
	for k in cache:
		for i in cache[k].keys():
			if int(i)>=frame:cache[k].erase(i)
func _cached_frame(frame:int)->bool:
	if bindings.is_empty():return false
	for k in bindings:
		if not cache.has(k) or not cache[k].has(frame):return false
	return true
func _record_frame(frame:int)->void:
	for k in bindings:
		if not cache.has(k):cache[k]={}
		cache[k][frame]=_capture(k)
func _replay_frame(frame:int)->void:
	for k in bindings:
		var value:Variant=cache[k][frame]
		_apply(k,value)
		if frame>0 and _active_range(k,float(frame-1)/FRAME_RATE).size()>0 and _active_range(k,float(frame)/FRAME_RATE).is_empty():
			end_hold[k]={"t":float(frame)/FRAME_RATE,"kind":"pose","value":value}
func _changed(from_time:float=0.0)->void:
	dirty=true;_invalidate_from(from_time);save_pending=true;save_delay=0.5;_refresh_keys();_update_overlay()
func _id()->String:
	var k:String="track_%d"%next_id;next_id+=1;return k
func _register_all()->void:
	var active:Dictionary={}
	for id in host.agents:
		var actor:Dictionary=host.agents[id];var k:String=str(actor.get("animator_id",""))
		if k.is_empty():k=_id();actor["animator_id"]=k
		active[k]={"type":"actor","id":id}
		if not tracks.has(k):tracks[k]={"name":"Homer %d"%id,"type":"actor","keys":[]}
	for b in host.props:
		if not is_instance_valid(b):continue
		var k:String=str(b.get_meta("animator_id",""))
		if k.is_empty():k=_id();b.set_meta("animator_id",k)
		active[k]={"type":"prop","node":b}
		if not tracks.has(k):tracks[k]={"name":str(b.get_meta("kind","Prop")),"type":"prop","keys":[]}
	for k in cameras:
		if is_instance_valid(cameras[k]):active[k]={"type":"camera","node":cameras[k]}
	for k in active:
		if not bindings.has(k):
			bindings[k]=active[k]
			if not initial.has(k):initial[k]=_capture(k)
			if active[k]["type"]=="actor":
				var id:int=active[k]["id"];frozen_actor_before[k]=host.recovery.frozen.has(id);_freeze_actor(id)
			if active[k]["type"]=="prop":
				var b:RigidBody3D=active[k]["node"];frozen_before[k]=b.freeze;b.freeze=true
	for k in bindings.keys():
		if not active.has(k):bindings.erase(k);initial.erase(k);live.erase(k);tracks.erase(k);cache.erase(k)
	bindings=active
	if not bindings.has(target_key):target_key=str(bindings.keys()[0]) if not bindings.is_empty() else ""
func _freeze_actor(id:int)->void:
	if not host.agents.has(id):return
	if host.awareness_controller!=null:host.awareness_controller.interrupt(id)
	host._release_taxi_hold(id);host._release_native_authority(id);host._gta_task_cancel(id)
	host.recovery.interrupt_action(id);host.recovery.cancel(id)
	if host.sandbox!=null and host.sandbox.brain.actions.has(id):host.sandbox.brain.finish(id)
	host.recovery.frozen.erase(id);host.recovery.shot_reactions.erase(id)
	host.runtime.walk(id,0.0,0.0,host.yaw);host.runtime.task(id,"stop");host._clear_native_follow(id)
	host.runtime.animated(id,1)
	host.runtime.network_enable(id,0);host.runtime.network_lock(id,0)
func enter()->void:
	if host.runtime==null:return
	if not entered:
		prior_running=host.running;prior_follow=host.follow;prior_free_move=host.free_move
	entered=true;playing=false;host.running=false;host.taxi_drive=false;host.free_move=true;host.follow=false
	bindings.clear();live.clear();frozen_before.clear();frozen_actor_before.clear()
	_register_all();_refresh_tracks();layout();_note("Pose editing • add keys at the playhead")
func leave()->void:
	if not entered:return
	if recording:cancel_export()
	stop()
	if dirty or save_pending:save()
	for k in bindings:
		var b:Dictionary=bindings[k]
		if b["type"]=="actor" and host.agents.has(int(b["id"])):
			var id:int=b["id"]
			if bool(frozen_actor_before.get(k,false)):host.recovery.frozen[id]=host.runtime.part_frames(id);host.runtime.animated(id,1)
			else:
				host.runtime.animated(id,0)
				if not host.runtime.is_dead(id):host.runtime.task(id,"balance" if not host.runtime.is_fallen(id) else "relax")
		elif b["type"]=="prop" and is_instance_valid(b["node"]):b["node"].freeze=bool(b["node"].get_meta("map_geometry",false)) or bool(frozen_before.get(k,false))
	entered=false;dragging=false;preview_camera=false;panel.hide();
	if overlay!=null:overlay.clear()
	host.running=prior_running;host.follow=prior_follow;host.free_move=prior_free_move
	for n in cameras.values():
		if is_instance_valid(n):n.hide()
func before_map_change()->void:
	if recording:cancel_export()
	edited_parts.clear()
	if entered and (dirty or save_pending):save()
	_release_all_muscles()
	if overlay!=null:overlay.clear()
	playing=false;dragging=false;live.clear();tracks.clear();bindings.clear();cache.clear();initial.clear();frozen_before.clear()
	for n in cameras.values():
		if is_instance_valid(n):n.queue_free()
	cameras.clear();camera_key="";target_key="";playhead=0.0;save_pending=false;next_id=1
func _capture(k:String)->Variant:
	if not bindings.has(k):return null
	var b:Dictionary=bindings[k]
	if b["type"]=="actor":return host.runtime.part_frames(int(b["id"]))
	return b["node"].global_transform if is_instance_valid(b["node"]) else Transform3D.IDENTITY
func _capture_state(k:String)->Variant:
	return _capture(k)
func _refresh_tracks()->void:
	if not is_instance_valid(track_picker):return
	track_picker.clear()
	for k in bindings:
		track_picker.add_item(str(tracks[k]["name"]));track_picker.set_item_metadata(track_picker.item_count-1,k)
		if k==target_key:track_picker.select(track_picker.item_count-1)
	if bindings.has(target_key):_select_track(track_picker.selected)
	else:_refresh_keys()
func _select_track(index:int)->void:
	if index<0 or index>=track_picker.item_count:return
	var new_key:String=str(track_picker.get_item_metadata(index))
	if new_key!=target_key:part=0
	target_key=new_key;part_picker.clear()
	var b:Dictionary=bindings[target_key]
	if b["type"]=="actor":
		var id:int=b["id"];host.selected=id
		for i in range(host.agents[id]["rig"].size()):part_picker.add_item(str(host.agents[id]["rig"][i]["name"]),i)
	else:part_picker.add_item("Whole object",0)
	part=clampi(part,0,maxi(0,part_picker.item_count-1));part_picker.select(part)
	_refresh_keys();_update_overlay()
func _refresh_keys()->void:
	if not is_instance_valid(key_view):return
	if is_instance_valid(lanes):lanes.queue_redraw()
	key_view.clear()
	if tracks.has(target_key):
		for k in tracks[target_key]["keys"]:
			key_view.add_item("%05.2fs   %s"%[float(k["t"]),("muscle · "+MUSCLE_NAMES[_muscle_policy(k)] if k["kind"]=="muscle" else str(k["kind"]))+(" → %.2fs / %s"%[_range_end(target_key,k),str(k.get("task",""))] if _is_range(k) else " / %d parts"%k.get("parts",range(21)).size())]);key_view.set_item_metadata(key_view.item_count-1,float(k["t"]))
func _is_range(key:Dictionary)->bool:return str(key.get("kind","")) in ["physics","reaction"]
func _is_pose(key:Dictionary)->bool:return str(key.get("kind","")) in ["pose","muscle"]
func _insert(kind:String,task:String="",message:String="")->void:
	if not entered or recording:return
	_register_all()
	if not bindings.has(target_key):return
	stop()
	var value:Variant=_capture(target_key)
	if value==null:return
	var keys:Array=tracks[target_key]["keys"]
	var prior_parts:Array=[]
	for i in range(keys.size()-1,-1,-1):
		if absf(float(keys[i]["t"])-playhead)<0.008 and str(keys[i]["kind"])==kind:
			if kind in ["pose","muscle"]:prior_parts=keys[i].get("parts",range(21)).duplicate()
	var row:Dictionary={"t":playhead,"kind":kind,"value":value,"task":task,"message":message}
	if kind in ["pose","muscle"] and bindings[target_key]["type"]=="actor":
		var parts:Array=edited_parts.get(target_key,[]).duplicate()
		if whole_pose.button_pressed:
			parts.clear()
			for j in range(21):parts.append(j)
		elif parts.is_empty():parts.append(part)
		for j in prior_parts:
			if not parts.has(j):parts.append(j)
		if kind=="muscle":
			parts.erase(0)
			if parts.is_empty():_note("Select a joint, not the root, for a muscular pose");return
			row["weight"]=muscle_weight.value if is_instance_valid(muscle_weight) else 1.0
			row["muscle_mode"]=muscle_mode
		row["parts"]=parts;edited_parts.erase(target_key)
	elif kind!="pose":
		row["end"]=minf(length,playhead+physics_duration.value)
		if row["end"]<=playhead:_note("Move playhead before the end of the timeline");return
		physics_serial+=1
		row["uid"]=physics_serial
	for i in range(keys.size()-1,-1,-1):
		if absf(float(keys[i]["t"])-playhead)<0.008 and str(keys[i]["kind"])==kind:keys.remove_at(i)
	keys.append(row);keys.sort_custom(func(a,b):return float(a["t"])<float(b["t"]))
	_changed(playhead);_note("%s key at %.2fs"%[MUSCLE_NAMES[muscle_mode]+" muscle" if kind=="muscle" else kind,playhead])
func add_pose()->void:_insert("pose")
func add_muscular()->void:
	if not bindings.has(target_key) or bindings[target_key]["type"]!="actor":_note("Muscular poses require a Homer track");return
	if _active_range(target_key,playhead).is_empty():_note("Place muscular keys inside an orange Physics range");return
	if part==0 and not whole_pose.button_pressed and not edited_parts.has(target_key):_note("Choose a joint or record whole Homer");return
	_insert("muscle")
func add_physics()->void:
	if bindings.has(target_key) and bindings[target_key]["type"]=="camera":_note("Cameras use pose keys only");return
	_insert("physics",TASKS[maxi(0,reaction_picker.selected)])
func add_reaction()->void:
	if not bindings.has(target_key) or bindings[target_key]["type"]!="actor":return
	if message_edit.text.strip_edges().is_empty():_note("Enter a native behavior message first");return
	_insert("reaction","",message_edit.text.strip_edges())
func delete_key()->void:
	if recording:return
	if not tracks.has(target_key):return
	var indices:PackedInt32Array=key_view.get_selected_items()
	if indices.is_empty():return
	var removed:Dictionary=tracks[target_key]["keys"][indices[0]]
	tracks[target_key]["keys"].remove_at(indices[0]);_changed(float(removed["t"]))
func _camera_node(k:String,t:Transform3D)->Node3D:
	var node:=Node3D.new();node.name="Cinematic_"+k;host.add_child(node);node.global_transform=t
	var m:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(0.18,0.14,0.23);m.mesh=box
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(0.25,0.75,0.9,0.8);mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.material_override=mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_child(m)
	var lens:=MeshInstance3D.new();var cone:=CylinderMesh.new();cone.top_radius=0.04;cone.bottom_radius=0.08;cone.height=0.15;lens.mesh=cone;lens.rotation.x=PI/2;lens.position.z=-0.18;lens.material_override=mat;node.add_child(lens)
	return node
func add_camera()->void:
	if not entered or recording:return
	var k:String=_id();var t:Transform3D=host.cam.global_transform
	cameras[k]=_camera_node(k,t);tracks[k]={"name":"Camera %d"%cameras.size(),"type":"camera","keys":[]};target_key=k;camera_key=k
	_register_all();_refresh_tracks();add_pose()
func capture_camera()->void:
	if recording:return
	if not cameras.has(target_key):_note("Select a cinematic camera first");return
	cameras[target_key].global_transform=host.cam.global_transform;camera_key=target_key;add_pose()
func _interpolate(k:String,a:Variant,b:Variant,t:float)->Variant:
	if a is Transform3D and b is Transform3D:return a.interpolate_with(b,t)
	if not a is PackedFloat32Array or not b is PackedFloat32Array or a.size()!=147 or b.size()!=147:return a
	var f:=PackedFloat32Array()
	var id:int=bindings[k]["id"];var r:Array=host.agents[id]["rig"]
	for i in range(21):
		var pa:Vector3=host.recovery._p(a,i);var pb:Vector3=host.recovery._p(b,i)
		var qa:Quaternion=host.recovery._q(a,i);var qb:Quaternion=host.recovery._q(b,i)
		if i>0:
			var parent:int=r[i]["parent"]
			var a_parent:Quaternion=host.recovery._q(a,parent);var b_parent:Quaternion=host.recovery._q(b,parent)
			pa=a_parent.inverse()*(pa-host.recovery._p(a,parent));pb=b_parent.inverse()*(pb-host.recovery._p(b,parent))
			qa=(a_parent.inverse()*qa).normalized();qb=(b_parent.inverse()*qb).normalized()
			var parent_q:Quaternion=host.recovery._q(f,parent)
			host.recovery._put(f,host.recovery._p(f,parent)+parent_q*pa.lerp(pb,t),(parent_q*qa.slerp(qb,t)).normalized())
		else:host.recovery._put(f,pa.lerp(pb,t),qa.slerp(qb,t).normalized())
	return f
func _range_end(k:String,key:Dictionary)->float:
	if key.has("end"):return minf(length,maxf(float(key["t"]),float(key["end"])))
	# Legacy files: range used to end at the next key.
	for next in tracks[k]["keys"]:
		if float(next["t"])>float(key["t"])+0.00001:return float(next["t"])
	return length
func resize_range(k:String,key:Dictionary,edge:int,t:float)->void:
	if recording or not tracks.has(k) or float(key["t"])>=length:return
	var step:float=1.0/FRAME_RATE
	t=snappedf(clampf(t,0.0,length),step)
	var end:float=_range_end(k,key)
	var changed_at:float=minf(t,float(key["t"]) if edge==0 else end)
	if edge==0:key["t"]=clampf(t,0.0,maxf(0.0,end-step));key["end"]=end
	else:key["end"]=clampf(t,float(key["t"])+step,length)
	tracks[k]["keys"].sort_custom(func(a,b):return float(a["t"])<float(b["t"]))
	_changed(changed_at);_note("Physics %.2f–%.2fs"%[float(key["t"]),float(key["end"])])
func _active_range(k:String,t:float)->Dictionary:
	var result:Dictionary={}
	for key in tracks[k]["keys"]:
		if _is_range(key) and float(key["t"])<=t+0.00001 and t<_range_end(k,key)-0.00001:result=key
	return result
func _sample(k:String,t:float)->Dictionary:
	var physics:Dictionary=_active_range(k,t)
	if not physics.is_empty():return physics
	var a:Dictionary={"t":0.0,"kind":"pose","value":initial.get(k,_capture(k))}
	if end_hold.has(k) and float(end_hold[k]["t"])<=t:a=end_hold[k]
	for b in tracks[k]["keys"]:
		if b["kind"]!="pose" or float(b["t"])<float(a["t"])-0.00001:continue
		if float(b["t"])>t+0.00001:
			var r:float=clampf((t-float(a["t"]))/maxf(0.00001,float(b["t"])-float(a["t"])),0,1)
			return {"kind":"pose","value":_interpolate(k,a["value"],b["value"],r),"t":t}
		a=b
	return a
func _hybrid(k:String,t:float,range_key:Dictionary,muscular:bool=false)->void:
	if bindings[k]["type"]!="actor":return
	var start:float=float(range_key["t"]);var finish:float=_range_end(k,range_key)
	var pose_keys:Array=[];var registered:Dictionary={}
	for key in tracks[k]["keys"]:
		if not _is_pose(key) or float(key["t"])<start-0.00001 or float(key["t"])>finish+0.00001:continue
		pose_keys.append(key)
		if float(key["t"])<=t+0.00001:
			for i in key.get("parts",range(21)):
				if i>=0 and i<21:registered[int(i)]=true
	if registered.is_empty():
		if muscular:_release_muscle(k)
		return
	var id:int=bindings[k]["id"]
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147:return
	var out:PackedFloat32Array=f.duplicate()
	var mask:=PackedFloat32Array();mask.resize(21)
	var rig_data:Array=host.agents[id]["rig"]
	var part_ids:Array=registered.keys();part_ids.sort()
	# Native PSAnimateStable selects one policy per actor, not per joint.
	var active_mode:int=MUSCLE_DEVELOPER
	var mode_time:float=-1.0
	for i in part_ids:
		if host.runtime.is_severed(id,i) or (muscular and i==0):continue
		var previous:Dictionary={};var following:Dictionary={}
		for key in pose_keys:
			if not key.get("parts",range(21)).has(i):continue
			if float(key["t"])<=t+0.00001:
				if previous.is_empty() or float(key["t"])>float(previous["t"])+0.00001 or key["kind"]=="muscle":previous=key
			elif following.is_empty():following=key
		if previous.is_empty() or (previous["kind"]=="muscle")!=muscular:continue
		if not following.is_empty() and following["kind"]!=previous["kind"]:following={}

		var a:PackedFloat32Array=previous["value"]
		var b:PackedFloat32Array=following.get("value",a)
		var weight:float=0.0 if following.is_empty() else clampf((t-float(previous["t"]))/maxf(float(following["t"])-float(previous["t"]),0.00001),0.0,1.0)
		var pa:Vector3=host.recovery._p(a,i);var pb:Vector3=host.recovery._p(b,i)
		var qa:Quaternion=host.recovery._q(a,i);var qb:Quaternion=host.recovery._q(b,i)
		if i>0:
			var parent:int=rig_data[i]["parent"]
			var aq:Quaternion=host.recovery._q(a,parent);var bq:Quaternion=host.recovery._q(b,parent)
			pa=aq.inverse()*(pa-host.recovery._p(a,parent));pb=bq.inverse()*(pb-host.recovery._p(b,parent))
			qa=aq.inverse()*qa;qb=bq.inverse()*qb
			var pq:Quaternion=host.recovery._q(out,parent)
			pa=host.recovery._p(out,parent)+pq*pa;pb=host.recovery._p(out,parent)+pq*pb
			qa=pq*qa;qb=pq*qb
		var pos:Vector3=pa.lerp(pb,weight);var rot:Quaternion=qa.slerp(qb,weight).normalized()
		for j in range(3):out[i*7+j]=pos[j]
		out[i*7+3]=rot.x;out[i*7+4]=rot.y;out[i*7+5]=rot.z;out[i*7+6]=rot.w
		mask[i]=lerpf(float(previous.get("weight",1.0)),float(following.get("weight",previous.get("weight",1.0))),weight) if muscular else 1.0
		if muscular and mask[i]>0.0 and float(previous["t"])>=mode_time:
			mode_time=float(previous["t"]);active_mode=_muscle_policy(previous)
	if muscular:
		var active:bool=false
		for w in mask:
			if w>0.0:active=true;break
		if active and not host.runtime.is_dead(id):
			# Balanced policies yield while native balance is inactive, including falls.
			if active_mode!=MUSCLE_DEVELOPER and (not host.runtime.is_balancing(id) or host.runtime.is_fallen(id)):
				_release_muscle(k);return
			var rc:int=host.runtime.stable_animator(id,out,mask) if active_mode==MUSCLE_DEVELOPER else host.runtime.stable_combat(id,out,mask,active_mode,1.0)
			if rc>=0:muscle_owned[k]=id
			else:
				_release_muscle(k)
				if muscle_error.is_empty():muscle_error="Muscular key rejected by native SDK (%d)"%rc;_note(muscle_error)
		else:_release_muscle(k)
	elif mask.has(1.0):host.runtime.part_pose(id,host.recovery._state_array(out,f,1.0/FRAME_RATE),mask)
func _release_muscle(k:String)->void:
	if muscle_owned.has(k):
		var id:int=muscle_owned[k]
		if host.agents.has(id):host.runtime.stable_animator(id,PackedFloat32Array(),PackedFloat32Array())
		muscle_owned.erase(k)
func _release_all_muscles()->void:
	for k in muscle_owned.keys():_release_muscle(k)
func _apply(k:String,value:Variant,prev:Variant=null,dt:float=0.0)->void:
	if value==null or not bindings.has(k):return
	var b:Dictionary=bindings[k]
	if b["type"]=="actor":
		if not value is PackedFloat32Array or value.size()!=147:return
		var id:int=b["id"]
		if not host.agents.has(id):return
		host.runtime.animated(id,1)
		host.recovery._apply(id,value,prev if prev is PackedFloat32Array else PackedFloat32Array(),dt)
	elif is_instance_valid(b["node"]) and value is Transform3D:
		var node:Node3D=b["node"]
		if node is RigidBody3D:node.freeze=true
		node.global_transform=value
func _physics_start(k:String,key:Dictionary,prev:Variant)->void:
	var b:Dictionary=bindings[k]
	if b["type"]=="actor":
		var id:int=b["id"];var f:PackedFloat32Array=key["value"]
		if host.fire_system!=null:host.fire_system.forget(id)
		if f.size()!=147:return
		var states:PackedFloat32Array=host.recovery._state_array(f,prev if prev is PackedFloat32Array else PackedFloat32Array(),1.0/FRAME_RATE)
		# Fresh native actor on authored physics boundary, never while live grab is active.
		var intact:bool=not host.runtime.is_dead(id)
		for j in range(1,21):
			if host.runtime.is_severed(id,j):intact=false
		if not intact or host.runtime.handoff(id,states)<0:host.runtime.animated(id,0)
		_release_muscle(k)
		host.runtime.network_enable(id,0);host.runtime.network_lock(id,0)
		host.runtime.task(id,"stop")
		var task:String=str(key.get("task",""))
		if task=="free physics":host.runtime.task(id,"relax")
		elif task=="fire" and host.fire_system!=null:host.fire_system.ignite(id)
		elif not task.is_empty():host.runtime.task(id,task)
		if not str(key.get("message","")).is_empty():host.runtime.message(id,str(key["message"]))
	elif b["type"]=="prop" and is_instance_valid(b["node"]):
		var p:RigidBody3D=b["node"]
		if bool(p.get_meta("map_geometry",false)):p.freeze=true;return
		p.freeze=false;p.sleeping=false
		if prev is Transform3D:
			p.linear_velocity=((p.global_position-prev.origin)*FRAME_RATE).limit_length(20.0)
			var q:Quaternion=(p.global_transform.basis.get_rotation_quaternion()*prev.basis.get_rotation_quaternion().inverse()).normalized()
			if q.w<0.0:q=Quaternion(-q.x,-q.y,-q.z,-q.w)
			p.angular_velocity=(q.get_axis()*q.get_angle()*FRAME_RATE).limit_length(15.0) if absf(q.w)<0.99999 else Vector3.ZERO
	live[k]=float(key["t"])
func seek(t:float)->void:
	if not entered or recording:return
	_release_all_muscles()
	playing=false;play_button.text="▶";playhead=clampf(t,0,length);owed=0;live.clear();end_hold.clear();dragging=false
	_register_all()
	var frame:int=roundi(playhead*FRAME_RATE)
	for k in bindings:
		if cache.has(k):
			for key in tracks[k]["keys"]:
				if not _is_range(key):continue
				var end:float=_range_end(k,key)
				if end<=playhead:
					var f:int=roundi(end*FRAME_RATE)-1;var cached:Variant=cache[k].get(f,cache[k].get(f-1,null))
					if cached!=null:end_hold[k]={"t":end,"kind":"pose","value":cached}
		var sample:Dictionary=_sample(k,playhead);var value:Variant=sample["value"]
		if cache.has(k) and cache[k].has(frame):
			value=cache[k][frame]
		elif (sample["kind"]!="pose" or _loop_owned(k)) and cache.has(k):
			var frames:Dictionary=cache[k];value=frames.get(frame,frames.get(frame-1,frames.get(frame-2,value)))
		_apply(k,value)
		if sample["kind"]!="pose" and not cache.has(k):
			# An uncached scrub is an editing preview, not a physics simulation.
			_hybrid(k,playhead,sample)
			var exact:Dictionary={}
			for key in tracks[k]["keys"]:
				if key["kind"]=="muscle" and absf(float(key["t"])-playhead)<0.008:exact=key
			if not exact.is_empty():_apply(k,exact["value"])
	for id in host.agents:host._update_homer(id)
	_update_time();_update_overlay();_note("Scrub %.2fs • physics preview uses recorded samples"%playhead)
func _update_time()->void:
	if not is_instance_valid(timeline):return
	updating=true;timeline.set_value_no_signal(playhead);updating=false;time_label.text="%.2f / %.2fs"%[playhead,length];play_button.text="Ⅱ" if playing else "▶"
	if is_instance_valid(lanes):lanes.queue_redraw()
func toggle_play()->void:
	if not entered or recording:return
	if playing:stop();return
	# Physics is evaluated forward from zero so no skipped reaction events.
	seek(0.0);end_hold.clear();playing=true;owed=0.0;last_frame=0;muscle_error="";replaying_prefix=_cached_frame(0);_update_overlay()
	if host.map_maker!=null:host.map_maker.reset_motion()
	for k in bindings:
		if replaying_prefix:continue
		var sample:Dictionary=_sample(k,0.0)
		if sample["kind"]!="pose":
			_apply(k,sample["value"]);_physics_start(k,sample,sample["value"])
			if not cache.has(k):cache[k]={}
			cache[k][0]=_capture(k)
			_hybrid(k,0.0,sample)
	if not replaying_prefix:_record_frame(0)
	for id in host.agents:host._update_homer(id)
	_update_time();_note("Playing recorded physics" if replaying_prefix else "Playing / recording native physics")
func stop(reset_play:bool=true)->void:
	if not entered:return
	if recording:cancel_export();return
	var was_playing:bool=playing
	playing=false;live.clear();owed=0.0;_release_all_muscles()
	if host.map_maker!=null:host.map_maker.release_pins()
	if was_playing:dirty=true;save_pending=true;save_delay=0.5
	for k in bindings:
		if reset_play:_apply(k,_capture(k))
	_update_time();_update_overlay()
func _loop_owned(k:String)->bool:
	return bindings[k]["type"]=="prop" and tracks[k]["keys"].is_empty() and host.map_maker!=null and host.map_maker.owns_motion(bindings[k]["node"])
func tick(dt:float)->void:
	if not entered:return
	if recording and record_due:return
	if host.map_maker!=null and not playing:host.map_maker.tick(dt,false)
	var old_keys:Array=bindings.keys();_register_all()
	if recording and old_keys!=bindings.keys():_finish_export(false);return
	if old_keys!=bindings.keys():_refresh_tracks();_changed()
	if save_pending:
		save_delay-=dt
		if save_delay<=0.0 and not playing:save()
	if playing:
		# Native world fixed 60 Hz; Godot props step on the host physics clock.
		owed=minf(owed+dt,0.05)
		while owed>=1.0/FRAME_RATE-0.000001 and playing:
			var old_time:float=playhead;playhead=minf(length,playhead+1.0/FRAME_RATE);last_frame=roundi(playhead*FRAME_RATE)
			if _cached_frame(last_frame):
				_replay_frame(last_frame);replaying_prefix=true;owed-=1.0/FRAME_RATE
				if recording and last_frame>=record_frame*int(FRAME_RATE/record_fps):record_due=true;break
				if playhead>=length-0.0001:stop();_note("Recorded physics replay finished");break
				continue
			if replaying_prefix:
				# The edited suffix starts from the recorded boundary, with reconstructed velocities.
				for k in bindings:
					var range_key:Dictionary=_active_range(k,playhead)
					if range_key.is_empty() or absf(float(range_key["t"])-playhead)<0.00001:continue
					var boundary:Dictionary=range_key.duplicate(true);boundary["value"]=_capture(k)
					var prior:Variant=cache.get(k,{}).get(last_frame-2,boundary["value"])
					_physics_start(k,boundary,prior)
				replaying_prefix=false
			if host.map_maker!=null:host.map_maker.tick(1.0/FRAME_RATE,true)
			for k in bindings:
				if _loop_owned(k):continue
				var prev:Variant=_capture(k)
				if live.has(k) and _active_range(k,playhead).is_empty():
					end_hold[k]={"t":playhead,"kind":"pose","value":prev}
				var sample:Dictionary=_sample(k,playhead)
				if sample["kind"]!="pose":
					if not live.has(k) or absf(float(live[k])-float(sample["t"]))>0.001:
						if sample["kind"]=="reaction" and live.has(k) and bindings[k]["type"]=="actor":
							host.runtime.message(int(bindings[k]["id"]),str(sample["message"]));live[k]=float(sample["t"])
						else:_apply(k,sample["value"],prev,1.0/FRAME_RATE);_physics_start(k,sample,prev)
				else:
					live.erase(k);_release_muscle(k);_apply(k,sample["value"],prev,1.0/FRAME_RATE)
			for k in live:
				var range_key:Dictionary=_active_range(k,playhead)
				if not range_key.is_empty():
					_hybrid(k,playhead,range_key)
					_hybrid(k,playhead,range_key,true)
			host._sync_boxes();host.runtime.step()
			for k in live:
				var range_key:Dictionary=_active_range(k,playhead)
				if not range_key.is_empty():_hybrid(k,playhead,range_key)
			if host.fire_system!=null:host.fire_system.step(1.0/FRAME_RATE)
			_record_frame(last_frame)
			owed-=1.0/FRAME_RATE
			if recording and last_frame>=record_frame*int(FRAME_RATE/record_fps):record_due=true;break
			if playhead>=length-0.0001 or playhead<=old_time:stop();dirty=true;save_pending=true;save_delay=0.5;_note("Playback finished • physics samples cached");break
		if host.fire_system!=null:host.fire_system.render()
		_update_time()
	else:host._sync_boxes()
	for id in host.agents:host._update_homer(id)
	_update_overlay()
func camera_tick()->void:
	if not entered:return
	var cinema:bool=preview_camera or recording or (playing and use_cinematic)
	for k in cameras:
		cameras[k].visible=not recording and not (cinema and k==camera_key)
	if cinema and cameras.has(camera_key):host.cam.global_transform=cameras[camera_key].global_transform
	elif recording:host.cam.global_transform=record_camera
func _native(v:Vector3)->Vector3:return Vector3(v.x,-v.z,v.y)
func _descendant(r:Array,i:int,root:int)->bool:
	var x:int=i
	while x>=0:
		if x==root:return true
		if x==0:break
		x=int(r[x].get("parent",-1))
	return false
func _edit_actor(k:String,base:PackedFloat32Array,move:Vector3,axis:Vector3,angle:float,whole:bool=false)->void:
	var id:int=bindings[k]["id"]
	if base.size()!=147:return
	var moved:Array=edited_parts.get(k,[])
	if whole:
		for j in range(21):
			if not moved.has(j):moved.append(j)
	elif not moved.has(part):moved.append(part)
	edited_parts[k]=moved
	var r:Array=host.agents[id]["rig"];var root:int=0 if whole else clampi(part,0,20)
	var pivot:Vector3=host.recovery._p(base,root)
	if root>0:
		var a:Array=r[root].get("anchor",[0,0,0]);pivot+=host.recovery._q(base,root)*Vector3(a[0],a[1],a[2])
	var turn:=Quaternion(_native(axis).normalized(),angle) if axis.length_squared()>0.0001 else Quaternion.IDENTITY
	var out:=PackedFloat32Array()
	for i in range(21):
		var p:Vector3=host.recovery._p(base,i);var q:Quaternion=host.recovery._q(base,i)
		if _descendant(r,i,root):p=pivot+turn*(p-pivot)+_native(move);q=(turn*q).normalized()
		host.recovery._put(out,p,q)
	_apply(k,out);host._update_homer(id);_update_overlay()
func _manual(axis:Vector3,rotate:bool)->void:
	if recording or not entered or not bindings.has(target_key):return
	stop();var val:Variant=_capture(target_key)
	var amount:float=step_input.value
	if val is PackedFloat32Array:_edit_actor(target_key,val,Vector3.ZERO if rotate else axis*amount,axis if rotate else Vector3.ZERO,amount*PI/2.0 if rotate else 0.0,pose_mode==1)
	elif val is Transform3D:
		if rotate:val.basis=Basis(axis,amount*PI/2.0)*val.basis
		else:val.origin+=axis*amount
		_apply(target_key,val)
	dirty=true;save_pending=true;save_delay=0.5;_note("Pose changed • add a pose key to record")
func pick(from:Vector3,dir:Vector3)->bool:
	if recording:return true
	if not entered or host.tool in ["Remove","Place","Blast","Shoot","Push"]:return false
	if playing:stop()
	_register_all()
	var best:float=50.0;var picked:="";var point:=Vector3.ZERO;var picked_part:=0
	for k in bindings:
		var b:Dictionary=bindings[k]
		if b["type"]=="actor":
			var hit:PackedFloat32Array=host.runtime.ray_pick(int(b["id"]),from,from+dir*50.0)
			if hit.size()!=4:continue
			var p:=Vector3(hit[1],hit[2],hit[3]);var d:float=from.distance_to(p)
			if d<best:best=d;picked=k;point=p;picked_part=int(hit[0])
		elif b["type"]=="camera":
			var p:Vector3=b["node"].global_position;var d:float=(p-from).dot(dir)
			if d>0.25 and d<best and (from+dir*d).distance_to(p)<0.25:best=d;picked=k;point=p
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+dir*50.0))
	if not hit.is_empty() and from.distance_to(hit["position"])<best:
		for k in bindings:
			if bindings[k].get("node")==hit["collider"]:picked=k;point=hit["position"];best=from.distance_to(point);break
	if picked.is_empty():return true
	target_key=picked;_refresh_tracks();part=picked_part;part_picker.select(clampi(part,0,part_picker.item_count-1))
	_update_overlay()
	if cameras.has(picked):camera_key=picked
	if host.tool=="Grab":
		dragging=true;drag_start=_capture(picked);drag_point=point;drag_origin=point;host.drag_depth=best
	return true
func drag_to(p:Vector3)->void:
	if not dragging or not bindings.has(target_key):return
	var delta:Vector3=(p-drag_origin).limit_length(12.0)
	if drag_start is Transform3D:
		var t:Transform3D=drag_start;t.origin+=delta;_apply(target_key,t);return
	if not drag_start is PackedFloat32Array:return
	if pose_mode in [1,2] or part==0:_edit_actor(target_key,drag_start,delta,Vector3.ZERO,0.0,pose_mode==1);return
	var id:int=bindings[target_key]["id"];var r:Array=host.agents[id]["rig"]
	# Rotate the selected subtree around its actual native joint anchor.
	var a:Array=r[part].get("anchor",[0,0,0]);var pivot:Vector3=host.recovery._p(drag_start,part)+host.recovery._q(drag_start,part)*Vector3(a[0],a[1],a[2])
	var origin:Vector3=Vector3(pivot.x,pivot.z,-pivot.y)
	var u:Vector3=(drag_point-origin).normalized();var v:Vector3=(p-origin).normalized()
	var axis:Vector3=u.cross(v)
	if axis.length_squared()>0.000001:_edit_actor(target_key,drag_start,Vector3.ZERO,axis.normalized(),u.angle_to(v))
func end_drag()->void:
	if dragging:
		dirty=true;save_pending=true;save_delay=0.5;_note("Pose edited • add pose key")
	dragging=false;drag_start=null
func save()->void:
	if not entered or recording:return
	_register_all();var objects:Array=[]
	for k in bindings:
		var b:Dictionary=bindings[k];var row:Dictionary={"key":k,"type":b["type"],"value":_capture(k)}
		if b["type"]=="actor":
			var id:int=b["id"];var a:Dictionary=host.agents[id]
			row["body"]=a.get("body","Average");row["role"]=a.get("role","Homer");row["health"]=a.get("health",200.0);row["team"]=a.get("team",0);row["custom"]=a.get("custom",PackedFloat32Array())
		elif b["type"]=="prop":
			row["kind"]=b["node"].get_meta("kind","Crate");row["weapon_index"]=b["node"].get_meta("weapon_index",-1)
			if host.map_maker!=null:row["map_object"]=host.map_maker.describe(b["node"])
		objects.append(row)
	var file:=FileAccess.open(SAVE_PATH+".tmp",FileAccess.WRITE)
	if file==null:_note("Could not write animation file");return
	file.store_var({"version":2,"map":host.stage,"length":length,"next_id":next_id,"tracks":tracks,"initial":initial,"objects":objects,"camera":camera_key,"cache":cache,"map_welds":host.map_maker.scene_links() if host.map_maker!=null else [],"onion_previous":onion_previous.button_pressed,"onion_next":onion_next.button_pressed,"muscle_mode":muscle_mode},false);file.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_PATH+".tmp"),ProjectSettings.globalize_path(SAVE_PATH))!=OK:_note("Animation save could not be finalized");return
	save_pending=false;dirty=false;_note("Saved persistent animation to user data")
func load_saved()->void:
	if recording:return
	if not entered or not FileAccess.file_exists(SAVE_PATH):_note("No saved animation");return
	var file:=FileAccess.open(SAVE_PATH,FileAccess.READ)
	if file==null:return
	var data:Variant=file.get_var(false);file.close()
	if not data is Dictionary or data.get("version") not in [1,2] or not data.get("objects") is Array or not data.get("tracks") is Dictionary:_note("Invalid animation file");return
	_release_all_muscles()
	if overlay!=null:overlay.clear()
	playing=false;dragging=false;live.clear();cache.clear();bindings.clear();tracks.clear();initial.clear();frozen_before.clear();frozen_actor_before.clear()
	for n in cameras.values():
		if is_instance_valid(n):n.queue_free()
	cameras.clear();host.loading_animator_scene=true
	if host.map_maker!=null:host.map_maker.before_map_change()
	host._clear_props()
	for id in host.agents.keys():host.selected=id;host._remove_homer()
	host.sandbox.clear();host._set_stage(str(data.get("map","Room")))
	next_id=int(data.get("next_id",1));tracks=data["tracks"].duplicate(true);edited_parts.clear()
	for row in data["objects"]:
		var k:String=str(row["key"]);var val:Variant=row["value"]
		if row["type"]=="actor" and val is PackedFloat32Array and val.size()==147:
			var id:int=host.sandbox.spawn(str(row.get("role","Homer")),Vector3.ZERO,str(row.get("body","Average")),int(row.get("team",0)),row.get("custom",PackedFloat32Array()))
			if id>=0:
				host.agents[id]["animator_id"]=k
				host.agents[id]["health"]=clampf(float(row.get("health",200.0)),0.0,200.0)
		elif row["type"]=="prop" and val is Transform3D:
			var count:int=host.props.size()
			if row.has("map_object") and host.map_maker!=null:host.map_maker.restore(row["map_object"])
			elif str(row.get("kind",""))=="Gun":host._spawn_weapon(int(row.get("weapon_index",-1)),val.origin)
			else:host._spawn_prop(str(row.get("kind","Crate")),val.origin)
			if host.props.size()>count:host.props.back().set_meta("animator_id",k)
		elif row["type"]=="camera" and val is Transform3D:cameras[k]=_camera_node(k,val)
	host.loading_animator_scene=false
	if host.map_maker!=null:host.map_maker.restore_links(data.get("map_welds",[]))
	_register_all()
	for row in data["objects"]:
		if bindings.has(str(row["key"])):_apply(str(row["key"]),row["value"])
	initial=data.get("initial",{}).duplicate(true);cache=data.get("cache",{}).duplicate(true);length=clampf(float(data.get("length",10)),1,120);timeline.max_value=length;duration_input.set_value_no_signal(length);camera_key=str(data.get("camera",""));playhead=0.0
	onion_previous.set_pressed_no_signal(bool(data.get("onion_previous",true)));onion_next.set_pressed_no_signal(bool(data.get("onion_next",true)))
	muscle_mode=_muscle_policy(data);_refresh_muscle_buttons()
	_refresh_tracks();_update_time();save_pending=false;dirty=false;_note("Restored scene and animation keys")

func start_export()->void:
	if not entered or recording:return
	if not is_instance_valid(host.render_view):_note("Render viewport unavailable");return
	var clean:String=record_name.text.strip_edges().validate_filename()
	if clean.is_empty():clean="animation"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://videos"))
	record_path="user://videos/"+clean+".mp4"
	var serial:int=1
	while FileAccess.file_exists(record_path):
		record_path="user://videos/"+clean+"_%d.mp4"%serial;serial+=1
	var writer_script:Script=load("res://scripts/mp4_writer.gd")
	if writer_script==null or not writer_script.can_instantiate():_note("MP4 writer could not load");return
	video=writer_script.new()
	record_fps=video_fps.get_selected_id();record_count=ceili(length*record_fps-0.000001);record_frame=0
	if not video.begin(record_path,host.render_view.size,record_fps):_note("Could not start video file");return
	if playing:stop()
	toggle_play()
	record_camera=host.cam.global_transform
	recording=true;_update_overlay();record_due=true;record_old_cap=Engine.max_fps;record_old_steps=Engine.max_physics_steps_per_frame
	# Never catch up multiple physics steps between two rendered export frames.
	Engine.max_fps=60;Engine.max_physics_steps_per_frame=1
	if host.map_maker!=null:host.map_maker._outline_tick()
	camera_tick()
	RenderingServer.frame_post_draw.connect(_capture_video_frame)
	_note("Exporting %d frames • %d FPS"%[record_count,record_fps])
func _capture_video_frame()->void:
	if not recording or not record_due:return
	var image:Image=host.render_view.get_texture().get_image()
	if image==null or image.is_empty() or not video.frame(image):
		_finish_export(false);return
	record_frame+=1;record_due=false
	if record_frame>=record_count:_finish_export(true)
	elif record_frame%record_fps==0:_note("Exporting %d / %d frames"%[record_frame,record_count])
func cancel_export()->void:
	if recording:_finish_export(false)
func _finish_export(ok:bool)->void:
	recording=false;record_due=false;Engine.max_fps=record_old_cap;Engine.max_physics_steps_per_frame=record_old_steps
	if RenderingServer.frame_post_draw.is_connected(_capture_video_frame):RenderingServer.frame_post_draw.disconnect(_capture_video_frame)
	var success:bool=video.finish() if ok else false
	if not ok:video.abort()
	video=null;stop()
	host._resize_render()
	if success:_note("MP4 saved: "+ProjectSettings.globalize_path(record_path))
	else:_note("Video export canceled or failed")

func copy_video_dialog()->void:
	if recording or record_path.is_empty() or not FileAccess.file_exists(record_path):_note("Export an MP4 first");return
	var dialog:=FileDialog.new();dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE;dialog.filters=PackedStringArray(["*.mp4 ; MP4 video"]);dialog.current_file=record_path.get_file();dialog.title="Copy exported video"
	host.ui_root.add_child(dialog)
	dialog.file_selected.connect(func(path:String):
		var destination:String=path if path.ends_with(".mp4") else path+".mp4"
		var result:int=DirAccess.copy_absolute(ProjectSettings.globalize_path(record_path),destination)
		_note("Video copied: "+destination if result==OK else "Copy failed: destination not writable")
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(0.85)
