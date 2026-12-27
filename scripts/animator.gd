# Originally made by R_4d.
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
const TASKS=["free physics","balance","relax","catch","brace","highfall","fall","roll","fire","jump","jump roll","pose","rise","swim","dry","freefall","brace weak","highfall weak","restore balance","stop"]
const GTA_TASKS=["balance targeted","balance aggressive","balance weak","balance melee","flinch standard","flinch melee","flinch passive","near miss","dive","script","tase","sit","car door"]
const Puppeteer=preload("res://scripts/animator_puppeteer.gd")
var reaction_live:Dictionary={}
const Directed=preload("res://scripts/animator_directed.gd")
var directed
var behavior_errors:Dictionary={}
var active_task:Dictionary={}
var host
const Workspace=preload("res://scripts/animator_workspace.gd")
var workspace
var project_path:String=SAVE_PATH
var project_title:String="Untitled animation"
var frame_mode:=false
var frame_tools:HBoxContainer
var frame_duration:SpinBox
var frame_edit_kind:="pose"
var frame_mode_buttons:Dictionary={}
var preview_baking:=false
var preview_pending:=false
var preview_delay:=0.0
var preview_target:=0.0
var muscle_drag_value:=PackedFloat32Array()
var muscle_drag_mask:=PackedFloat32Array()
var muscle_drag_track:=""
var muscle_drag_started:=false
var insert_value_override:Variant=null
var muscle_range_start_override:Variant=null
var timeline_modes:OptionButton
var timeline_fps:OptionButton
const EDIT_RATES=[5,6,10,12,15,24,25,30,48,60,120]
var edit_fps:=30
var frame_tween:=false
var tween_button:CheckButton
var playback_behavior_project:=false
# Frozen poses need one update to settle their velocity, not 60 identical native calls per second.
var held_pose_packets:Dictionary={}
var settled_pose_tracks:Dictionary={}
var undo_stack:Array=[]
var redo_stack:Array=[]
var tool_name:="Pose"
var joint_live:Dictionary={}
var trajectory_drag:Dictionary={}
var joint_paint:=""
var freecam_enabled:=false
var selected_key_track:=""
var selected_key:Dictionary={}
var delete_buttons:Array[Button]=[]
var removed_static:Array=[]
var export_result:=""
var export_error:=""
var export_gallery_uri:=""
var event_data:Dictionary={}
var use_live_physics:=false
var panel:PanelContainer
var lanes:Control
var use_cinematic:=false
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
var lights:Dictionary={}
var scene_lighting=preload("res://scripts/animator_cinematic.gd").new()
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
	if host!=null:overlay=Overlay.new(host);directed=Directed.new(self)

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
		if not bool(b.get_meta("muscle_held",false)):
			if frame_mode:select_frame_tool("muscle")
			else:add_muscular())
	_refresh_muscle_buttons()
	return b
func _refresh_muscle_buttons()->void:
	for b in muscle_buttons:
		if not is_instance_valid(b):continue
		b.text=("Muscle · " if frame_mode else "+ Muscle · ")+MUSCLE_SHORT[muscle_mode]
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
	_btn(tab,"Add pose key",add_pose).hide()
	_muscle_button(tab).hide()
	muscle_weight=SpinBox.new();muscle_weight.min_value=0.0;muscle_weight.max_value=1.0;muscle_weight.step=0.05;muscle_weight.value=1.0;tab.add_child(muscle_weight);muscle_weight.hide()
	_label(tab,"POSE / PHYS: select a joint dot to change ownership. Edits record automatically.")
	_label(tab,"Physics ranges: drag either orange edge to resize; pose diamonds may overlap.")
	physics_duration=SpinBox.new();physics_duration.min_value=0.05;physics_duration.max_value=120;physics_duration.step=0.05;physics_duration.value=2.0;tab.add_child(physics_duration)
	reaction_picker=OptionButton.new();tab.add_child(reaction_picker)
	for task in TASKS:reaction_picker.add_item(task)
	reaction_picker.select(1)
	_btn(tab,"Add physics key",add_physics).hide()
	message_edit=LineEdit.new();message_edit.placeholder_text="Native message, e.g. bodyBalance start=true";tab.add_child(message_edit)
	_btn(tab,"Add native reaction key",add_reaction)
	_btn(tab,"Add camera",add_camera)
	_btn(tab,"Capture editor camera pose",capture_camera)
	camera_follow=CheckBox.new();camera_follow.text="Use cinematic camera on playback";camera_follow.button_pressed=false;tab.add_child(camera_follow);camera_follow.toggled.connect(func(v:bool):use_cinematic=v)
	var preview:=CheckBox.new();preview.text="Preview cinematic camera while editing";tab.add_child(preview);preview.toggled.connect(func(v:bool):preview_camera=v)
	_btn(tab,"Spawn menu",func():host._open_named("Spawn"))
	record_name=LineEdit.new();record_name.placeholder_text="Video filename";record_name.text="animation";tab.add_child(record_name)
	video_fps=OptionButton.new();video_fps.add_item("30 FPS",30);video_fps.add_item("60 FPS",60);tab.add_child(video_fps)
	_btn(tab,"Export full timeline as MP4",start_export)
	_btn(tab,"Cancel video export",cancel_export)
	_btn(tab,"Copy last MP4 to another folder…",copy_video_dialog)
	_label(tab,"MP4/H.264, video only. Captures the cinematic view from zero to timeline duration.")
	_btn(tab,"Re-record all physics",func():stop();_changed();_note("Physics recording cleared"))
	_btn(tab,"Save animation",save)
	_btn(tab,"Load saved scene & animation",load_saved)
	_label(tab,"Keys (selected track)")
	key_view=ItemList.new();key_view.custom_minimum_size.y=115;tab.add_child(key_view);key_view.item_selected.connect(func(i:int):select_timeline_key(target_key,i,true))
	register_delete_button(_btn(tab,"Delete selected key",delete_key))
	_btn(tab,"Return to Playroom",func():host._set_session(0))
	panel=PanelContainer.new();panel.mouse_filter=Control.MOUSE_FILTER_STOP;root.add_child(panel)
	panel.add_theme_stylebox_override("panel",Workspace.style(Color("303c4d")))
	panel.theme=Workspace.dark_theme()
	var v:=VBoxContainer.new();panel.add_child(v)
	var top:=HBoxContainer.new();v.add_child(top)
	_btn(top,"↶",undo);_btn(top,"↷",redo)
	var modes:=OptionButton.new();modes.add_item("Keys timeline",0);modes.add_item("Frames timeline",1);top.add_child(modes);timeline_modes=modes
	var fps:=OptionButton.new();for_fps(fps);top.add_child(fps);fps.hide();timeline_fps=fps
	modes.item_selected.connect(func(i:int):
		if recording:return
		stop();set_frame_mode(i==1);_changed())
	fps.item_selected.connect(func(_i:int):set_edit_fps(fps.get_selected_id()))
	tween_button=CheckButton.new();tween_button.text="Tween";tween_button.tooltip_text="Interpolate frame pose keys; physics always runs at 60 Hz";top.add_child(tween_button);tween_button.hide()
	tween_button.toggled.connect(set_frame_tween)
	var row:=HBoxContainer.new();v.add_child(row)
	_btn(row,"|◀",func():seek(0.0));play_button=_btn(row,"▶",toggle_play);_btn(row,"■",stop)
	_btn(row,"Pose",func():
		if frame_mode:select_frame_tool("pose")
		else:add_pose()).hide()
	_muscle_button(row).hide()
	_btn(row,"Physics",func():
		if frame_mode:select_frame_tool("physics")
		else:add_physics()).hide()
	_btn(row,"Behavior",func():
		if frame_mode:select_frame_tool("behavior")
		else:choose_tool("Behavior"))
	_btn(row,"Camera",func():
		if frame_mode:select_frame_tool("camera")
		else:add_camera())
	_btn(row,"Capture view",capture_camera);register_delete_button(_btn(top,"Delete key",delete_key))
	time_label=Label.new();row.add_child(time_label);time_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	duration_input=SpinBox.new();duration_input.min_value=1;duration_input.max_value=120;duration_input.step=0.1;duration_input.value=length;row.add_child(duration_input);duration_input.value_changed.connect(func(val:float):
		if recording:duration_input.set_value_no_signal(length);return
		length=val;timeline.max_value=length;_changed())
	frame_tools=HBoxContainer.new();v.add_child(frame_tools);frame_tools.hide()
	_btn(frame_tools,"‹ Frame",func():seek(playhead-1.0/edit_fps))
	_btn(frame_tools,"Frame ›",func():seek(playhead+1.0/edit_fps))
	_btn(frame_tools,"+ Frame",insert_frame)
	_btn(frame_tools,"− Frame",delete_frame)
	var duration_label:=Label.new();duration_label.text="Range frames";frame_tools.add_child(duration_label)
	frame_duration=SpinBox.new();frame_duration.min_value=1;frame_duration.max_value=14400;frame_duration.step=1;frame_duration.value=30;frame_tools.add_child(frame_duration)
	_btn(frame_tools,"Add physics range",func():
		physics_duration.value=frame_duration.value/edit_fps
		add_physics()).hide()
	timeline=HSlider.new();timeline.min_value=0;timeline.max_value=length;timeline.step=1.0/FRAME_RATE;timeline.custom_minimum_size.y=30;v.add_child(timeline)
	timeline.value_changed.connect(func(val:float):
		if not updating:seek(val))
	lanes=preload("res://scripts/animator_lanes.gd").new();lanes.animator=self;v.add_child(lanes)
	status=_label(v,"Timeline ready");status.add_theme_font_size_override("font_size",11)
	panel.hide()
	scene_lighting.setup(self)
	workspace=Workspace.new();workspace.setup(self,root)
func layout()->void:
	if not is_instance_valid(panel):return
	panel.visible=entered and not host.ui_hidden
	if not panel.visible:
		if workspace!=null:workspace.hide_all()
		return
	var w:float=host.ui_root.size.x;var h:float=host.ui_root.size.y
	var panel_height:float=224.0 if frame_mode else 198.0
	panel.position=Vector2(8,maxf(36.0,h-panel_height-8));panel.size=Vector2(w-16,panel_height)
	if workspace!=null:workspace.layout()
func set_edit_fps(value:int)->void:
	if recording or not EDIT_RATES.has(value) or edit_fps==value:
		if is_instance_valid(timeline_fps):timeline_fps.select(EDIT_RATES.find(edit_fps))
		return
	_cancel_preview(true);stop()
	var old_rate:int=edit_fps
	var duration_seconds:float=frame_duration.value/old_rate
	edit_fps=value
	set_frame_mode(frame_mode)
	frame_duration.set_value_no_signal(maxf(1.0,roundf(duration_seconds*edit_fps)))
	if workspace!=null:workspace.edit_rate_changed(old_rate)
	_changed()
	seek(playhead)
func set_frame_tween(enabled:bool)->void:
	if recording:
		tween_button.set_pressed_no_signal(frame_tween);return
	if frame_tween==enabled:return
	_cancel_preview(true);stop();frame_tween=enabled
	tween_button.set_pressed_no_signal(enabled)
	_changed();seek(playhead)
func _pose_tweens(key:Dictionary)->bool:
	if key.get("auto_pose",false):return true
	return frame_tween if frame_mode else not bool(key.get("stepped",false))
func display_frame(t:float)->int:
	# A frame occupies [n/FPS,(n+1)/FPS), not the nearest half frame.
	return clampi(floori(t*edit_fps+0.00001),0,frame_count()-1)
func set_frame_mode(on:bool)->void:
	frame_mode=on;timeline_modes.select(1 if on else 0);timeline_fps.visible=on
	if is_instance_valid(tween_button):
		tween_button.visible=on;tween_button.set_pressed_no_signal(frame_tween)
	for i in range(timeline_fps.item_count):
		if timeline_fps.get_item_id(i)==edit_fps:timeline_fps.select(i);break
	timeline.step=1.0/edit_fps if on else 1.0/FRAME_RATE
	duration_input.min_value=1.0/edit_fps if on else 1.0
	duration_input.step=1.0/edit_fps if on else 0.1
	duration_input.set_value_no_signal(length)
	physics_duration.min_value=1.0/edit_fps if on else 0.05
	physics_duration.step=1.0/edit_fps if on else 0.05
	frame_tools.visible=on
	timeline.visible=not on
	if on:
		playhead=clampf(snappedf(playhead,1.0/edit_fps),0.0,frame_last_time())
		frame_duration.max_value=120*edit_fps
	if workspace!=null:workspace.refresh_tools()
	_refresh_muscle_buttons();layout();_update_time();dirty=true
func frame_count()->int:
	return maxi(1,ceili(length*edit_fps-0.0001))
func frame_last_time()->float:
	return float(frame_count()-1)/edit_fps
func select_frame_tool(kind:String)->void:
	if recording:return
	_cancel_preview(true)
	frame_edit_kind=kind
	match kind:
		"pose","muscle":choose_tool("Pose")
		"physics":
			physics_duration.value=frame_duration.value/edit_fps
			add_physics()
		"behavior":
			choose_tool("Behavior")
		"camera":
			add_camera()
			choose_tool("Move")
	_note("Frame %d · %s editing"%[roundi(playhead*edit_fps)+1,kind.capitalize()])
func insert_frame()->void:
	if recording or not entered or not frame_mode:return
	_cancel_preview(true);stop()
	var step:float=1.0/edit_fps
	if length+step>120.0:return
	remember()
	var at:float=minf(length,playhead+step)
	for track in tracks.values():
		for row in track.keys:
			if float(row.t)>=at-0.00001:
				row.t=float(row.t)+step
				if row.has("end"):row.end=float(row.end)+step
			elif row.has("end") and float(row.end)>at+0.00001:row.end=float(row.end)+step
	length+=step;timeline.max_value=length;duration_input.set_value_no_signal(length)
	clear_key_selection();_changed(at);seek(at)
func delete_frame()->void:
	if recording or not entered or not frame_mode or frame_count()<=1:return
	_cancel_preview(true);stop();remember()
	var step:float=1.0/edit_fps
	var at:float=clampf(snappedf(playhead,step),0.0,frame_last_time())
	for track in tracks.values():
		var keys:Array=track.keys
		for i in range(keys.size()-1,-1,-1):
			var row:Dictionary=keys[i];var t:float=float(row.t)
			if t>=at-0.00001 and t<at+step-0.00001:
				if row.has("end") and float(row.end)>at+step+0.00001:
					row.t=at;row.end=float(row.end)-step
				else:keys.remove_at(i)
			elif t>=at+step-0.00001:
				row.t=t-step
				if row.has("end"):row.end=float(row.end)-step
			elif row.has("end") and float(row.end)>at:
				row.end=maxf(at,float(row.end)-step)
				if float(row.end)<=t+0.00001:keys.remove_at(i)
	length=maxf(step,length-step);timeline.max_value=length;duration_input.set_value_no_signal(length)
	clear_key_selection();_changed(at);seek(minf(at,frame_last_time()))
func for_fps(picker:OptionButton)->void:
	for fps in EDIT_RATES:picker.add_item("%d FPS"%fps,fps)
	picker.select(EDIT_RATES.find(30))
func _history_poses()->Dictionary:
	var out:Dictionary={}
	for k in bindings:out[k]=_capture(k)
	return out
func remember()->void:
	undo_stack.append({"tracks":tracks.duplicate(true),"length":length,"time":playhead,"initial":initial.duplicate(true),"poses":_history_poses()})
	if undo_stack.size()>40:undo_stack.pop_front()
	redo_stack.clear()
func _restore_history(source:Array,dest:Array)->void:
	if source.is_empty() or recording:return
	stop();dest.append({"tracks":tracks.duplicate(true),"length":length,"time":playhead,"initial":initial.duplicate(true),"poses":_history_poses()})
	clear_key_selection();var state:Dictionary=source.pop_back();tracks=state.tracks;length=state.length;initial=state.initial;duration_input.set_value_no_signal(length);timeline.max_value=length;_changed();seek(state.time)
	for k in state.get("poses",{}):
		if bindings.has(k):_apply(k,state.poses[k])
func undo()->void:_restore_history(undo_stack,redo_stack)
func redo()->void:_restore_history(redo_stack,undo_stack)
var pointer_empty:=false
func choose_tool(value:String)->void:
	joint_paint=""
	if value=="Camera":
		freecam_enabled=not freecam_enabled;host.free_move=freecam_enabled;host.follow=false
		if freecam_enabled:preview_camera=false
		else:
			host.touch_stick=Vector2.ZERO
			if host.move_touch>=0:host.control_touches.erase(host.move_touch);host.move_touch=-1
			if host.animator_mouse_stick:host.animator_mouse_stick=false;host.mouse_down=false
			if host.mobile_hud!=null:host.mobile_hud.release_move()
	else:
		tool_name=value;pose_mode=0
		# The camera toggle is independent of tool ownership. Never reset its joystick here.
		host._set_tool("Grab");host.free_move=freecam_enabled;host.follow=false
	host._update_layout()
	if workspace!=null:workspace.refresh_tools()
func new_project()->void:
	project_title="Untitled animation";project_path="user://animations/"+str(Time.get_unix_time_from_system()).replace(".","_")+".dat"
	undo_stack.clear();redo_stack.clear();tracks.clear();initial.clear();bindings.clear();cache.clear();removed_static.clear();clear_key_selection();next_id=1;dirty=true
	for id in host.agents:host.agents[id].erase("animator_id")
	for prop in host.props:
		if is_instance_valid(prop) and prop.has_meta("animator_id"):prop.remove_meta("animator_id")
	for n in cameras.values():
		if is_instance_valid(n):n.queue_free()
	cameras.clear();scene_lighting.clear();camera_key="";target_key=""
	frame_tween=true;length=10.0;playhead=0.0;set_frame_mode(false);duration_input.set_value_no_signal(length);timeline.max_value=length
	if workspace!=null:workspace.title_edit.text=project_title
func _onion_changed(_enabled:bool)->void:
	if entered:dirty=true;save_pending=true;save_delay=0.5
	_update_overlay()
func _neighbor_pose(k:String,t:float,previous:bool)->Dictionary:
	var result:Dictionary={}
	if not tracks.has(k):return result
	for key in tracks[k]["keys"]:
		if key.kind not in ["pose","muscle"]:continue
		var time:float=float(key["t"])
		if previous and time<t-0.00001:result=key
		elif not previous and time>t+0.00001:return key
	return result
func _update_overlay()->void:
	if overlay==null:return
	if not entered or playing or recording or preview_camera or host.ui_hidden or not bindings.has(target_key) or bindings[target_key]["type"]!="actor":overlay.hide();return
	var id:int=int(bindings[target_key]["id"])
	if not host.agents.has(id):overlay.hide();return
	var prev:Dictionary=_neighbor_pose(target_key,playhead,true) if onion_previous.button_pressed else {}
	var next:Dictionary=_neighbor_pose(target_key,playhead,false) if onion_next.button_pressed else {}
	overlay.update(id,part,prev.get("value",PackedFloat32Array()),next.get("value",PackedFloat32Array()),joint_mask(target_key,playhead) if _joint_editor(target_key) else PackedFloat32Array())
func covers(p:Vector2)->bool:return (is_instance_valid(panel) and panel.visible and panel.get_global_rect().has_point(p)) or (workspace!=null and workspace.covers(p))
func _note(value:String)->void:
	last_status=value
	if is_instance_valid(status):status.text=value
func _invalidate_from(t:float)->void:
	# Changes to endpoints also alter their incoming interpolation/muscle lead-in.
	var affected:float=t
	if t>0.0:
		for track in tracks.values():
			var prior:float=0.0
			for row in track["keys"]:
				var at:float=float(row.t)
				if at>=t-0.00001:break
				if _is_pose(row):prior=at
			affected=minf(affected,prior)
			for row in track["keys"]:
				if _is_range(row) and float(row.t)<t and float(row.get("end",length))>=t-0.00001:affected=minf(affected,float(row.t))
	var frame:int=0 if _behavior_project() else floori(affected*FRAME_RATE)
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
	dirty=true;_invalidate_from(from_time);save_pending=true;save_delay=0.5;_refresh_keys();_update_overlay();_request_preview()
func _id()->String:
	var k:String="track_%d"%next_id;next_id+=1;return k
func _register_all()->void:
	var active:Dictionary={}
	for id in host.agents:
		var actor:Dictionary=host.agents[id];var k:String=str(actor.get("animator_id",""))
		if k.is_empty():k=_id();actor["animator_id"]=k
		active[k]={"type":"actor","id":id}
		if not tracks.has(k):tracks[k]={"name":"%s %d"%[actor.get("character_model","Homer"),id],"type":"actor","keys":[],"joint_editor":true}
	for b in host.props:
		if not is_instance_valid(b):continue
		var k:String=str(b.get_meta("animator_id",""))
		if k.is_empty():k=_id();b.set_meta("animator_id",k)
		active[k]={"type":"prop","node":b}
		if not tracks.has(k):tracks[k]={"name":str(b.get_meta("kind","Prop")),"type":"prop","keys":[]}
	for k in cameras:
		if is_instance_valid(cameras[k]):active[k]={"type":"camera","node":cameras[k]}
	for k in lights:
		if is_instance_valid(lights[k]):active[k]={"type":"light","node":lights[k]}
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
	_reset_model_idle(id)
	host.runtime.animated(id,1)
	host.runtime.native_hazard(id,0,0);host.runtime.network_enable(id,0);host.runtime.network_lock(id,0)
func enter()->void:
	if host.runtime==null:return
	if not entered:
		if project_path==SAVE_PATH:new_project()
		prior_running=host.running;prior_follow=host.follow;prior_free_move=host.free_move
	entered=true;playing=false;host.running=false;host.taxi_drive=false;host.free_move=false;host.follow=false;tool_name="Pose";freecam_enabled=false;clear_key_selection();export_result="";export_error="";export_gallery_uri=""
	if workspace!=null:workspace.refresh_tools()
	bindings.clear();live.clear();frozen_before.clear();frozen_actor_before.clear()
	scene_lighting.enter();_register_all();_refresh_tracks();layout();_note("Pose editing • add keys at the playhead")
func leave()->void:
	if not entered:return
	_release_drag_muscle();_cancel_preview(true);preview_pending=false
	if recording:cancel_export()
	stop()
	if dirty or save_pending:save()
	for k in bindings:
		var b:Dictionary=bindings[k]
		if b["type"]=="actor" and host.agents.has(int(b["id"])):
			var id:int=b["id"]
			if bool(frozen_actor_before.get(k,false)):host.recovery.frozen[id]=host.runtime.part_frames(id);host.runtime.animated(id,1)
			else:
				host.runtime.animated(id,0);host.runtime.reaction_flags(id,host._effective_reaction_flags())
				if not host.runtime.is_dead(id):host.runtime.task(id,"balance" if not host.runtime.is_fallen(id) else "relax")
		elif b["type"]=="prop" and is_instance_valid(b["node"]):b["node"].freeze=bool(b["node"].get_meta("map_geometry",false)) or bool(frozen_before.get(k,false))
	entered=false;dragging=false;preview_camera=false;freecam_enabled=false;panel.hide();scene_lighting.leave();
	if workspace!=null:workspace.hide_all()
	if overlay!=null:overlay.clear()
	host.running=prior_running;host.follow=prior_follow;host.free_move=prior_free_move
	for n in cameras.values():
		if is_instance_valid(n):n.hide()
func before_map_change()->void:
	_cancel_preview(false);preview_pending=false
	if recording:cancel_export()
	edited_parts.clear()
	if entered and (dirty or save_pending):save()
	_release_all_muscles()
	if overlay!=null:overlay.clear()
	playing=false;dragging=false;live.clear();tracks.clear();bindings.clear();cache.clear();initial.clear();frozen_before.clear();undo_stack.clear();redo_stack.clear()
	for n in cameras.values():
		if is_instance_valid(n):n.queue_free()
	cameras.clear();scene_lighting.clear();camera_key="";target_key="";playhead=0.0;save_pending=false;next_id=1;removed_static.clear();clear_key_selection()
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
	if new_key!=target_key:part=0;clear_key_selection()
	if cameras.has(new_key):camera_key=new_key
	target_key=new_key;part_picker.clear()
	var b:Dictionary=bindings[target_key]
	if b["type"]=="actor":
		var id:int=b["id"];host.selected=id
		for i in range(host.agents[id]["rig"].size()):part_picker.add_item(str(host.agents[id]["rig"][i]["name"]),i)
	else:part_picker.add_item("Whole object",0)
	part=clampi(part,0,maxi(0,part_picker.item_count-1));part_picker.select(part)
	_refresh_keys();_update_overlay()
func range_label(key:Dictionary)->String:
	if key.kind=="reaction":
		var event:Dictionary=key.get("event",{})
		if event.get("type","")=="phys_trajectory":return "Phys trajectory"
		if event.get("type","")=="gta":return "GTA: "+str(event.task)
		var directed_index:int=Directed.TYPES.find(event.get("type",""))
		if directed_index>=0:return Directed.NAMES[directed_index]
		if not event.is_empty():return str(event.get("type","reaction")).capitalize()
		return str(key.get("message","reaction")).get_slice(" ",0)
	return "Full Euphoria" if key.get("task","")=="full euphoria" else str(key.get("task","Physics"))
func _refresh_keys()->void:
	if not is_instance_valid(key_view):return
	if is_instance_valid(lanes):lanes.queue_redraw()
	key_view.clear()
	if tracks.has(target_key):
		for k in tracks[target_key]["keys"]:
			key_view.add_item("%05.2fs   %s"%[float(k["t"]),("muscle · "+MUSCLE_NAMES[_muscle_policy(k)] if k["kind"]=="muscle" else str(k["kind"]))+(" → %.2fs / %s"%[_range_end(target_key,k),range_label(k)] if _is_range(k) else (" / %d parts"%k.get("parts",range(21)).size() if tracks[target_key]["type"]=="actor" else ""))]);key_view.set_item_metadata(key_view.item_count-1,float(k["t"]))
	var i:int=selected_key_index()
	if i>=0 and selected_key_track==target_key:key_view.select(i)
	_refresh_delete_buttons()
func selected_key_index()->int:
	if selected_key.is_empty() or not tracks.has(selected_key_track):return -1
	var keys:Array=tracks[selected_key_track]["keys"]
	for i in range(keys.size()):
		if is_same(keys[i],selected_key):return i
	return -1
func register_delete_button(b:Button)->void:
	if not is_instance_valid(b):return
	if not delete_buttons.has(b):delete_buttons.append(b)
	_refresh_delete_buttons()
func _refresh_delete_buttons()->void:
	var valid:bool=selected_key_index()>=0 and not recording
	for i in range(delete_buttons.size()-1,-1,-1):
		var b:Button=delete_buttons[i]
		if not is_instance_valid(b):delete_buttons.remove_at(i)
		else:b.disabled=not valid
func clear_key_selection()->void:
	selected_key_track="";selected_key={}
	if is_instance_valid(key_view):key_view.deselect_all()
	_refresh_delete_buttons()
	if is_instance_valid(lanes):lanes.queue_redraw()
func select_timeline_key(k:String,i:int,scrub:bool=true)->void:
	if recording or not tracks.has(k) or i<0 or i>=tracks[k]["keys"].size():return
	if target_key!=k:target_key=k;_refresh_tracks()
	selected_key_track=k;selected_key=tracks[k]["keys"][i]
	if scrub:seek(float(selected_key["t"]))
	if Directed.TYPES.has(selected_key.get("event",{}).get("type","")):
		directed.quick_mode=true;directed.load_selected();tool_name="Behavior";workspace.refresh_tools()
	_refresh_keys();_note("Selected %s at %.2fs • Delete key removes this item"%[range_label(selected_key) if _is_range(selected_key) else selected_key.kind,float(selected_key.t)])
func _is_range(key:Dictionary)->bool:return str(key.get("kind","")) in ["physics","reaction"]
func _is_pose(key:Dictionary)->bool:return str(key.get("kind","")) in ["pose","muscle","joint_mode"]
func _insert(kind:String,task:String="",message:String="")->void:
	if not entered or recording:return
	_register_all()
	if not bindings.has(target_key):return
	if bindings[target_key]["type"] in ["camera","light"] and kind!="pose":_note("Cameras and lamps use transform keys only");return
	stop()
	var value:Variant=insert_value_override if insert_value_override!=null else _capture(target_key)
	if value==null:return
	remember()
	if frame_mode:playhead=clampf(snappedf(playhead,1.0/edit_fps),0.0,frame_last_time())
	var keys:Array=tracks[target_key]["keys"]
	var prior_parts:Array=[]
	for i in range(keys.size()-1,-1,-1):
		if absf(float(keys[i]["t"])-playhead)<0.008 and str(keys[i]["kind"])==kind:
			if kind in ["pose","muscle"]:prior_parts=keys[i].get("parts",range(21)).duplicate()
	var row:Dictionary={"t":playhead,"kind":kind,"value":value,"task":task,"message":message,"stepped":frame_mode}
	if kind=="pose" and _joint_editor(target_key):
		row.auto_pose=true;row.stepped=false
		var authored:Variant=_sample_pose(target_key,playhead).value
		var mask:=joint_mask(target_key,playhead)
		if authored is PackedFloat32Array and value is PackedFloat32Array:
			value=value.duplicate()
			for j in 21:
				if mask[j]<.5:
					for n in 7:value[j*7+n]=authored[j*7+n]
			row.value=value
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
			if frame_mode and _active_range(target_key,playhead).is_empty():
				var range_start:float=maxf(0.0,playhead-1.0/edit_fps)
				for existing in keys:
					if _is_range(existing) and _range_end(target_key,existing)<=playhead+0.00001:range_start=maxf(range_start,_range_end(target_key,existing))
				var start_value:Variant=muscle_range_start_override if muscle_range_start_override!=null else initial.get(target_key,value)
				if range_start<playhead-0.00001:
					start_value=_sample_pose(target_key,range_start)["value"]
				var finish:float=minf(120.0,playhead+maxf(1.0,frame_duration.value)/edit_fps)
				if finish>length:
					length=finish;timeline.max_value=length;duration_input.set_value_no_signal(length)
				physics_serial+=1
				keys.append({"t":range_start,"end":finish,"kind":"physics","value":start_value,"task":"balance" if muscle_mode!=MUSCLE_DEVELOPER else "full euphoria","message":"","uid":physics_serial})
		row["parts"]=parts;edited_parts.erase(target_key)
	elif kind!="pose":
		var duration:float=physics_duration.value
		if frame_mode:
			duration=maxf(1.0,roundf(duration*edit_fps))/edit_fps
			if playhead+duration>length:
				length=minf(120.0,playhead+duration);timeline.max_value=length;duration_input.set_value_no_signal(length)
		row["end"]=minf(length,playhead+duration)
		if not event_data.is_empty():row["event"]=event_data.duplicate(true)
		if row["end"]<=playhead:_note("Move playhead before the end of the timeline");return
		physics_serial+=1
		row["uid"]=physics_serial
	for i in range(keys.size()-1,-1,-1):
		if absf(float(keys[i]["t"])-playhead)<0.008 and str(keys[i]["kind"])==kind and kind!="reaction":keys.remove_at(i)
	keys.append(row);keys.sort_custom(func(a,b):return float(a["t"])<float(b["t"]))
	selected_key_track=target_key;selected_key=row
	_changed(playhead);_note("%s key at %.2fs"%[MUSCLE_NAMES[muscle_mode]+" muscle" if kind=="muscle" else kind,playhead])
func add_pose()->void:_insert("pose")
func add_muscular()->void:
	if not bindings.has(target_key) or bindings[target_key]["type"]!="actor":_note("Muscular poses require a Homer track");return
	if not frame_mode and _active_range(target_key,playhead).is_empty():_note("Place muscular keys inside an orange Physics range");return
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
	var index:int=selected_key_index()
	if index<0:_note("Select a key, frame or behavior in the timeline first");return
	var k:String=selected_key_track;var removed:Dictionary=selected_key
	stop();remember();tracks[k]["keys"].remove_at(index);clear_key_selection()
	_changed(0.0 if _is_range(removed) else float(removed["t"]));seek(playhead)
	_note("Deleted %s at %.2fs"%[range_label(removed) if _is_range(removed) else removed.kind,float(removed.t)])
func _camera_node(k:String,t:Transform3D)->Node3D:
	var node:=Node3D.new();node.name="Cinematic_"+k;host.add_child(node);node.global_transform=t
	var m:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(0.18,0.14,0.23);m.mesh=box
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(0.25,0.75,0.9,0.8);mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.material_override=mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_child(m)
	var lens:=MeshInstance3D.new();var cone:=CylinderMesh.new();cone.top_radius=0.04;cone.bottom_radius=0.08;cone.height=0.15;lens.mesh=cone;lens.rotation.x=PI/2;lens.position.z=-0.18;lens.material_override=mat;node.add_child(lens)
	var frustum:=MeshInstance3D.new();var lines:=ImmediateMesh.new();lines.surface_begin(Mesh.PRIMITIVE_LINES,mat)
	for corner in [Vector3(-.42,-.24,-.8),Vector3(.42,-.24,-.8),Vector3(.42,.24,-.8),Vector3(-.42,.24,-.8)]:
		lines.surface_add_vertex(Vector3.ZERO);lines.surface_add_vertex(corner)
	var corners: Array[Vector3]=[Vector3(-.42,-.24,-.8),Vector3(.42,-.24,-.8),Vector3(.42,.24,-.8),Vector3(-.42,.24,-.8)]
	for i in range(4):lines.surface_add_vertex(corners[i]);lines.surface_add_vertex(corners[(i+1)%4])
	lines.surface_end();frustum.mesh=lines;frustum.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_child(frustum)
	return node
func add_camera()->void:
	if not entered or recording:return
	if cameras.has(camera_key):
		target_key=camera_key;_refresh_tracks();add_pose();_note("Cinematic camera key at %.2fs"%playhead);return
	var k:String=_id();var t:Transform3D=host.cam.global_transform
	cameras[k]=_camera_node(k,t);tracks[k]={"name":"Cinematic Camera","type":"camera","keys":[]};target_key=k;camera_key=k
	_register_all();_refresh_tracks();add_pose()
func capture_camera()->void:
	if recording:return
	if not cameras.has(camera_key):add_camera();return
	if preview_camera or (playing and use_cinematic and tool_name!="Camera"):_note("Exit cinematic preview to capture the editor view");return
	target_key=camera_key;_refresh_tracks();cameras[target_key].global_transform=host.cam.global_transform;add_pose()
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
	var step:float=1.0/edit_fps if frame_mode else 1.0/FRAME_RATE
	t=snappedf(clampf(t,0.0,length),step)
	var end:float=_range_end(k,key)
	var changed_at:float=minf(t,float(key["t"]) if edge==0 else end)
	if edge==0:key["t"]=clampf(t,0.0,maxf(0.0,end-step));key["end"]=end
	else:key["end"]=clampf(t,float(key["t"])+step,length)
	tracks[k]["keys"].sort_custom(func(a,b):return float(a["t"])<float(b["t"]))
	_changed(changed_at);_note("Range: %d frames"%roundi((float(key.end)-float(key.t))*edit_fps) if frame_mode else "Physics %.2f–%.2fs"%[float(key["t"]),float(key["end"])])
func _active_range(k:String,t:float)->Dictionary:
	var result:Dictionary={};var reaction:Dictionary={}
	for key in tracks[k]["keys"]:
		if float(key["t"])>t+0.00001:break
		if _is_range(key) and t<_range_end(k,key)-0.00001:
			if key["kind"]=="physics":result=key
			elif reaction.is_empty():reaction=key
	return reaction if result.is_empty() else result
func _behavior_project()->bool:
	for track in tracks.values():
		for row in track["keys"]:
			if row.kind=="joint_mode" or row.kind=="reaction" or row.get("task","")=="full euphoria":return true
	return false
func _report_behavior(k:String,uid:Variant,rc:int,action:String)->void:
	if rc>=0:return
	var key:=k+":"+str(uid)+":"+action
	if behavior_errors.has(key):return
	behavior_errors[key]=str(host.runtime.last_error());_note(action+" rejected: "+str(host.runtime.last_error()));print("ANIMATOR BEHAVIOR REJECTED ",key," ",behavior_errors[key])
# Keep the same fitted standing targets as Playroom, without running its AI.
# Native balance/reaction controllers retain authority; authored timeline keys win.
func _reset_model_idle(id:int,clear_native:bool=true)->void:
	if not host.agents.has(id):return
	var a:Dictionary=host.agents[id]
	if a.get("native_endorphin",false) and a.has("player_idle_state"):
		var state:Dictionary=a.player_idle_state
		if clear_native and state.get("owned",false):host.rig_idle_driver.stop_layer(host.runtime,id,state)
		for field in ["settle","age","weight","cooldown"]:state[field]=0.0
		state.owned=false
	if a.has("als_skin"):
		if clear_native and a.als_skin.idle_owned:host.runtime.stable_pose(id,PackedFloat32Array(),0.0,0.0,0.0)
		a.als_skin.idle_owned=false
func _model_idle_tick(k:String,t:float,range_key:Dictionary)->void:
	if bindings[k].type!="actor":return
	var id:int=bindings[k].id;var a:Dictionary=host.agents[id]
	if not a.get("native_endorphin",false) and not a.has("als_skin"):return
	var task:String=active_task.get(k,"")
	var busy:bool=task not in ["full euphoria","balance",""] or not reaction_live.get(k,{}).is_empty() or muscle_owned.has(k) or host.runtime.is_dead(id) or (host.fire_system!=null and host.fire_system.active(id))
	for row in tracks[k].keys:
		if _is_pose(row) and float(row.t)>=float(range_key.t)-.00001 and float(row.t)<=t+.00001:busy=true;break
	if busy:
		# The native short timeout handles transfer to a new behavior or muscle owner.
		_reset_model_idle(id,false);return
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	var eligible:bool=host.rig_idle_driver.finite_packet(f) and host.runtime.is_balancing(id) and not host.runtime.is_fallen(id) and not host.recovery.has_cuts(id) and host.runtime.velocity(id).length()<.46
	if eligible:eligible=(host.recovery._p(f,12)-host.recovery._p(f,0)).normalized().z>.82 and host.recovery.feet_supported(id,f)
	if a.get("native_endorphin",false):
		host.rig_idle_driver.tick(host.runtime,id,a.rig,a.player_idle_state,f,eligible,not eligible,1.0/FRAME_RATE)
	elif a.has("als_skin"):
		host.als_mannequin.idle_tick(id,eligible,not eligible,t+float(id)*.73,f)
func _set_physics_task(k:String,task:String)->void:
	if bindings[k].type!="actor":return
	var id:int=bindings[k].id
	if host.runtime.is_dead(id):return
	_reset_model_idle(id)
	if task=="full euphoria" or task.is_empty():
		host.runtime.reaction_flags(id,511)
		host.runtime.network_enable(id,1);host.runtime.network_lock(id,0);host.runtime.native_hazard(id,1,1)
		_report_behavior(k,task,host.runtime.task(id,"balance"),"Full Euphoria")
	else:
		host.runtime.native_hazard(id,0,0);host.runtime.network_enable(id,0);host.runtime.network_lock(id,0)
		var native_task: String="relax" if task=="free physics" else task
		if task=="fire" and host.fire_system!=null:host.fire_system.ignite(id)
		else:_report_behavior(k,task,host.runtime.task(id,native_task),task)
	active_task[k]=task
func _dispatch_reaction(k:String,row:Dictionary)->void:
	var id:int=bindings[k].id;var ev:Dictionary=row.get("event",{});var rc:int=0
	_reset_model_idle(id)
	var typ:String=ev.get("type","");var msg:String=row.get("message","")
	if typ=="phys_trajectory":return
	if typ=="impulse":rc=directed.impulse(id,ev)
	elif typ in ["walk_direction","drag_direction"]:return
	elif typ=="shot":
		var at:Vector3=ev.point
		if ev.has("local_point"):
			var f:PackedFloat32Array=host.runtime.part_frames(id);var j:int=ev.part
			var n:Vector3=host.recovery._p(f,j)+host.recovery._q(f,j)*ev.local_point;at=Vector3(n.x,n.z,-n.y)
		rc=host.runtime.shot(id,int(ev.part),at,ev.direction,float(ev.strength))
	elif typ=="sever":rc=host.runtime.sever(id,int(ev.part),ev.point,Vector3.ZERO)
	elif typ=="gta":
		var index:int=int(ev.get("index",0))
		if ev.task=="car door":
			var target:Dictionary=bindings.get(ev.get("target_track",""),{})
			if target.is_empty() or not is_instance_valid(target.get("node")):_report_behavior(k,row.get("uid",row.t),-1,"Missing taxi target");return
			index=host._taxi_box_index(target.node)
			if index<0:_report_behavior(k,row.get("uid",row.t),-1,"Taxi outside native collision budget");return
		rc=host.runtime.gta_context(id,str(ev.task),ev.point,ev.direction,index,float(ev.get("value",1.0)))
	elif not msg.is_empty():rc=host.runtime.message(id,msg)
	_report_behavior(k,row.get("uid",row.t),rc,typ if not typ.is_empty() else msg)
func _reaction_tick(k:String,t:float)->void:
	if bindings[k].type=="prop":
		var old_rows:Dictionary=reaction_live.get(k,{});var rows:Dictionary={}
		for row in tracks[k]["keys"]:
			if row.kind!="reaction" or float(row.t)>t+.00001 or t>=_range_end(k,row)-.00001:continue
			var uid:Variant=row.get("uid",str(row.t));rows[uid]=row
			if not old_rows.has(uid):directed.dispatch_prop(k,row)
		reaction_live[k]=rows;directed.tick_prop(k,rows,t);return
	if bindings[k].type!="actor":return
	var id:int=bindings[k].id;var old:Dictionary=reaction_live.get(k,{});var now:Dictionary={}
	for row in tracks[k]["keys"]:
		if row.kind!="reaction" or float(row.t)>t+.00001 or t>=_range_end(k,row)-.00001:continue
		var uid:Variant=row.get("uid",str(row.t)+str(row.get("message","")));now[uid]=row
	for uid in old:
		if now.has(uid):continue
		var msg:String=old[uid].get("message","");var name:String=msg.get_slice(" ",0)
		if not name.is_empty() and msg.contains("start=true"):
			var same:=false
			for row in now.values():
				if str(row.get("message","")).get_slice(" ",0)==name:same=true;break
			if not same:_report_behavior(k,uid,host.runtime.message(id,name+" start=false"),name+" stop")
		if old[uid].get("event",{}).get("task","")=="tase":host.runtime.gta_context(id,"tase",Vector3.ZERO,Vector3.ZERO,0,0.0)
	for uid in now:
		if not old.has(uid):_dispatch_reaction(k,now[uid])
	reaction_live[k]=now
	directed.tick(k,id,now,t)
func _sample(k:String,t:float)->Dictionary:
	var physics:Dictionary=_active_range(k,t)
	if not physics.is_empty():return physics
	return _sample_pose(k,t)
func _sample_pose(k:String,t:float)->Dictionary:
	var base:Variant=initial[k] if initial.has(k) else _capture(k)
	var a:Dictionary={"t":0.0,"kind":"pose","value":base,"stepped":frame_mode,"auto_pose":_joint_editor(k)}
	var authored:=false
	if end_hold.has(k) and float(end_hold[k]["t"])<=t:a=end_hold[k]
	for b in tracks[k]["keys"]:
		var at:float=float(b["t"])
		if at<float(a["t"])-0.00001:continue
		if _is_range(b):
			if _joint_editor(k):continue
			# Don't interpolate towards a pose on the other side of a physical interval.
			# The captured range entry is the endpoint of any incoming authored tween.
			if at>t+0.00001:
				if not authored or not _pose_tweens(a):return a
				var ratio:float=clampf((t-float(a.t))/maxf(0.00001,at-float(a.t)),0.0,1.0)
				return {"kind":"pose","value":_interpolate(k,a.value,b.value,ratio),"t":t}
			continue
		if b["kind"]!="pose":continue
		if at>t+0.00001:
			if not _pose_tweens(a):return a
			var r:float=clampf((t-float(a["t"]))/maxf(0.00001,at-float(a["t"])),0,1)
			return {"kind":"pose","value":_interpolate(k,a["value"],b["value"],r),"t":t}
		a=b;authored=true
	return a
func _entry_motion(k:String,key:Dictionary,previous:Variant,previous_time:float)->Dictionary:
	# A tween uses the last real simulation sample. Adjacent stepped frames
	# represent authored displacement over one editor frame, not a 60 Hz teleport.
	var start:float=float(key.t)
	var dt:float=maxf(0.00001,start-previous_time)
	var prior:Dictionary={}
	for row in tracks[k]["keys"]:
		if float(row.t)>=start-0.00001:break
		if _is_range(row):prior={}
		elif row.kind=="pose":prior=row
	if not prior.is_empty():
		if _pose_tweens(prior):return {"value":previous,"dt":dt}
		var gap:float=start-float(prior.t)
		if frame_mode and gap>0.00001 and gap<=1.0/edit_fps+0.00001:return {"value":prior.value,"dt":gap}
	# No incoming authored motion: a placement must not launch the ragdoll.
	return {"value":key.value,"dt":1.0/FRAME_RATE}
func _hybrid(k:String,t:float,range_key:Dictionary,muscular:bool=false,deadline:bool=false)->void:
	if bindings[k]["type"]!="actor":return
	var start:float=float(range_key["t"]);var finish:float=_range_end(k,range_key)
	var pose_keys:Array=[];var registered:Dictionary={}
	var lead:float=1.0/edit_fps if frame_mode else 1.0/FRAME_RATE
	for key in tracks[k]["keys"]:
		if float(key["t"])>finish+0.00001:break
		if not _is_pose(key) or float(key["t"])<start-0.00001:continue
		if deadline and (key.kind!="muscle" or float(key.t)>t+0.00001 or float(key.t)<=t-1.0/FRAME_RATE+0.00001):continue
		pose_keys.append(key)
		if (float(key["t"])<=t+0.00001 or (muscular and key.kind=="muscle" and float(key.t)<=t+lead+0.00001)):
			for i in key.get("parts",range(21)):
				if i>=0 and i<21:registered[int(i)]=true
	if registered.is_empty():
		if muscular and not deadline:_release_muscle(k)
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
		if deadline:
			# Only an exact full-weight Developer deadline may correct residual
			# pose error. Other policies continue to yield to physical balance.
			if previous.is_empty() or previous.kind!="muscle" or _muscle_policy(previous)!=MUSCLE_DEVELOPER or float(previous.get("weight",1.0))<0.999:continue
			if float(previous.t)<=t-1.0/FRAME_RATE+0.00001:continue
			following={}
		elif muscular and not following.is_empty() and not following.has("hold") and following.kind=="muscle" and float(following.t)<=t+lead+0.00001 and (previous.is_empty() or previous.kind!="muscle"):
			# First muscle key begins driving before the authored frame, using
			# the range's initial pose (or preceding authored pose) as its source.
			var source:Dictionary=previous if not previous.is_empty() else {"t":maxf(start,float(following.t)-lead),"value":range_key.value}
			previous={"kind":"muscle","t":float(source.t),"value":source.value,"weight":following.get("weight",1.0),"muscle_mode":_muscle_policy(following)}
		if previous.is_empty() or (previous["kind"]=="muscle")!=muscular:continue
		if not following.is_empty() and following["kind"]!=previous["kind"]:following={}
		var release_weight:float=1.0
		if muscular and previous.has("hold"):
			var span:=float(previous.hold)
			if t>=float(previous.t)+span-.000001:continue
			if not following.is_empty() and float(following.t)>float(previous.t)+span+.00001:following={}
		elif muscular and not deadline and frame_mode:
			var age:float=maxf(0.0,t-float(previous.t))
			var continuous:bool=not following.is_empty() and float(following.t)-float(previous.t)<=lead+0.00001
			if not continuous:
				# A lone key controls its authored frame, then relinquishes the joint
				# across the next frame. Subsequent non-adjacent keys do not hold it.
				release_weight=clampf(2.0-age/maxf(lead,0.00001),0.0,1.0)
				if release_weight<=0.0:continue
				following={}

		var a:PackedFloat32Array=previous["value"]
		var b:PackedFloat32Array=following.get("value",a)
		var target_time:float=minf(t+lead,float(following.t)) if muscular and not following.is_empty() else t
		var weight:float=0.0 if following.is_empty() or (not muscular and not _pose_tweens(previous)) else clampf((target_time-float(previous["t"]))/maxf(float(following["t"])-float(previous["t"]),0.00001),0.0,1.0)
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
		if muscular:mask[i]*=release_weight
		if muscular and mask[i]>0.0 and float(previous["t"])>=mode_time:
			mode_time=float(previous["t"]);active_mode=_muscle_policy(previous)
	if deadline:
		if mask.has(1.0) and not host.runtime.is_dead(id):
			# Correct only authored full-strength Developer joints, keeping the
			# native linear/angular momentum rather than injecting snap velocity.
			var state:PackedFloat32Array=host.recovery._state_array(out,PackedFloat32Array(),0.0)
			var motion:PackedFloat32Array=host.runtime.part_motion(id)
			if motion.size()==126:
				for i in range(21):
					if mask[i]>0.0:
						for j in range(6):state[i*13+7+j]=motion[i*6+j]
				host.runtime.part_pose(id,state,mask)
		return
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
		_reset_model_idle(id)
		host.runtime.animated(id,1)
		host.runtime.native_hazard(id,0,0);host.runtime.network_enable(id,0)
		host.recovery._apply(id,value,prev if prev is PackedFloat32Array else PackedFloat32Array(),dt)
	elif is_instance_valid(b["node"]) and value is Transform3D:
		var node:Node3D=b["node"]
		if node is RigidBody3D:node.freeze=true
		node.global_transform=value
func _physics_start(k:String,key:Dictionary,prev:Variant,dt:float=1.0/FRAME_RATE)->void:
	var b:Dictionary=bindings[k]
	if b["type"]=="actor":
		var id:int=b["id"];var f:PackedFloat32Array=key["value"]
		if host.fire_system!=null:host.fire_system.forget(id)
		if f.size()!=147:return
		var states:PackedFloat32Array=host.recovery._handoff_state(id,f,prev if prev is PackedFloat32Array else PackedFloat32Array(),dt)
		_release_muscle(k)
		if host.runtime.handoff(id,states)<0:
			host.runtime.animated(id,0);_report_behavior(k,key.get("uid",key.t),-1,"Physics handoff")
		host.runtime.native_hazard(id,0,0);host.runtime.network_enable(id,0);host.runtime.network_lock(id,0)
		host.runtime.task(id,"stop")
		_set_physics_task(k,"full euphoria" if key.kind=="reaction" else str(key.get("task","")))
		_reaction_tick(k,float(key.t))
	elif b["type"]=="prop" and is_instance_valid(b["node"]):
		var p:RigidBody3D=b["node"]
		if bool(p.get_meta("map_geometry",false)):p.freeze=true;return
		p.freeze=false;p.sleeping=false
		if prev is Transform3D:
			p.linear_velocity=((p.global_position-prev.origin)/maxf(0.00001,dt)).limit_length(20.0)
			var q:Quaternion=(p.global_transform.basis.get_rotation_quaternion()*prev.basis.get_rotation_quaternion().inverse()).normalized()
			if q.w<0.0:q=Quaternion(-q.x,-q.y,-q.z,-q.w)
			p.angular_velocity=(q.get_axis()*q.get_angle()/maxf(0.00001,dt)).limit_length(15.0) if absf(q.w)<0.99999 else Vector3.ZERO
	live[k]=float(key["t"])
	if b.type=="prop":_reaction_tick(k,float(key.t))
func seek(t:float,request_preview:bool=true)->void:
	if not entered or recording:return
	_cancel_preview(false)
	directed.release_all();_release_all_muscles()
	if frame_mode:t=clampf(snappedf(t,1.0/edit_fps),0.0,frame_last_time())
	reaction_live.clear();active_task.clear();joint_live.clear();playing=false;play_button.text="▶";playhead=clampf(t,0,length);owed=0;live.clear();end_hold.clear();dragging=false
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
		var sample:Dictionary=_sample_pose(k,playhead) if _joint_editor(k) else _sample(k,playhead);var value:Variant=sample["value"]
		if cache.has(k) and cache[k].has(frame):
			value=cache[k][frame]
		elif (sample["kind"]!="pose" or _loop_owned(k)) and cache.has(k):
			var frames:Dictionary=cache[k];value=frames.get(frame,frames.get(frame-1,frames.get(frame-2,value)))
		if bindings[k].type=="actor" and frame==0 and value is PackedFloat32Array:
			var id:int=bindings[k].id;var broken:bool=host.runtime.is_dead(id)
			for j in range(1,21):
				if host.runtime.is_severed(id,j):broken=true
			if broken:host.runtime.handoff(id,host.recovery._state_array(value,PackedFloat32Array(),1.0/FRAME_RATE))
		_apply(k,value)
		if sample["kind"]!="pose" and not cache.has(k):
			# An uncached scrub is an editing preview, not a physics simulation.
			_hybrid(k,playhead,sample)
			var exact:Dictionary={}
			for key in tracks[k]["keys"]:
				if key["kind"]=="muscle" and absf(float(key["t"])-playhead)<0.008:exact=key
			if not exact.is_empty():_apply(k,exact["value"])
	for id in host.agents:host._update_homer(id)
	_update_time();_update_overlay()
	if frame_mode and is_instance_valid(lanes):lanes.show_frame(display_frame(playhead))
	if request_preview and not _cached_frame(frame):_request_preview()
	_note("Frame %d"%[roundi(playhead*edit_fps)+1] if frame_mode else "Scrub %.2fs • physics preview uses recorded samples"%playhead)
func _update_time()->void:
	if not is_instance_valid(timeline):return
	updating=true;timeline.set_value_no_signal(playhead);updating=false;time_label.text=("Frame %d / %d · %d FPS"%[display_frame(preview_target if preview_baking else playhead)+1,frame_count(),edit_fps] if frame_mode else "%.2f / %.2fs"%[playhead,length]);play_button.text="Ⅱ" if playing else "▶"
	if is_instance_valid(lanes):
		if frame_mode and (playing or preview_baking):lanes.show_frame(display_frame(preview_target if preview_baking else playhead))
		lanes.queue_redraw()
func _has_physics()->bool:
	for track in tracks.values():
		for row in track.keys:
			if _is_range(row) or row.kind=="joint_mode":return true
	return false
func _request_preview()->void:
	if not frame_mode or not entered or recording or playing or not _has_physics():return
	preview_pending=true;preview_delay=0.12
func _cancel_preview(restore:bool=true)->void:
	if not preview_baking:return
	var at:float=preview_target
	preview_baking=false
	stop(false)
	if restore:seek(at,false)
func _finish_preview()->void:
	var at:float=preview_target
	preview_baking=false
	stop(false);seek(at,false)
	dirty=true;save_pending=true;save_delay=0.5
	_note("Frame %d · physical preview cached"%[roundi(at*edit_fps)+1])
func toggle_play()->void:
	if not entered or recording:return
	if playing:stop();return
	_cancel_preview(true);preview_pending=false
	_begin_evaluation(false)
func _begin_evaluation(auto_preview:bool)->void:
	# Evaluate forward through the real native world, never a kinematic substitute.
	var at:float=playhead
	seek(0.0,false);end_hold.clear();playing=not auto_preview;preview_baking=auto_preview;preview_target=at;owed=0.0;last_frame=0;muscle_error="";playback_behavior_project=_behavior_project();replaying_prefix=_cached_frame(0) and not playback_behavior_project;held_pose_packets.clear();settled_pose_tracks.clear();behavior_errors.clear();_update_overlay()
	if playback_behavior_project:cache.clear()
	if host.map_maker!=null:host.map_maker.reset_motion()
	for k in bindings:
		if replaying_prefix:continue
		if _joint_editor(k):
			_joint_tick(k,0.0,false);continue
		var sample:Dictionary=_sample(k,0.0)
		if sample["kind"]!="pose":
			_apply(k,sample["value"]);_physics_start(k,sample,sample["value"])
			if not cache.has(k):cache[k]={}
			cache[k][0]=_capture(k)
			_hybrid(k,0.0,sample)
			_hybrid(k,0.0,sample,true,true)
	if not replaying_prefix:_record_frame(0)
	for id in host.agents:host._update_homer(id)
	_update_time();_note("Recalculating physical preview…" if auto_preview else "Playing recorded physics" if replaying_prefix else "Playing / recording native physics")
func stop(reset_play:bool=true)->void:
	if not entered:return
	if preview_baking:_cancel_preview(true);return
	if recording:cancel_export();return
	var was_playing:bool=playing
	directed.release_all();playing=false;live.clear();joint_live.clear();reaction_live.clear();active_task.clear();owed=0.0;_release_all_muscles()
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
	if host.map_maker!=null and not playing and not preview_baking:host.map_maker.tick(dt,false)
	var old_keys:Array=bindings.keys();_register_all()
	if recording and old_keys!=bindings.keys():_finish_export(false);return
	if old_keys!=bindings.keys():undo_stack.clear();redo_stack.clear();_refresh_tracks();_changed()
	if save_pending:
		save_delay-=dt
		if save_delay<=0.0 and not playing and not preview_baking and not dragging:save()
	if preview_pending and not playing and not preview_baking and not dragging and (not is_instance_valid(lanes) or lanes.resize_key.is_empty()):
		preview_delay-=dt
		if preview_delay<=0.0:
			preview_pending=false
			_begin_evaluation(true)
	if playing or preview_baking:
		# Native actors can bake several fixed steps per frame; dynamic Godot
		# props remain on the actual host clock so their contacts are not skipped.
		var multiplier:float=1.0
		if preview_baking:
			multiplier=8.0
			for b in bindings.values():
				if b.type=="prop":multiplier=1.0;break
		owed=minf(owed+dt*multiplier,maxf(0.05,multiplier/FRAME_RATE))
		while owed>=1.0/FRAME_RATE-0.000001 and (playing or preview_baking):
			var old_time:float=playhead;playhead=minf(length,playhead+1.0/FRAME_RATE);last_frame=roundi(playhead*FRAME_RATE)
			if not playback_behavior_project and _cached_frame(last_frame):
				_replay_frame(last_frame);replaying_prefix=true;owed-=1.0/FRAME_RATE
				if recording and last_frame>=record_frame*int(FRAME_RATE/record_fps):record_due=true;break
				if playhead>=length-0.0001:
					if preview_baking:_finish_preview()
					elif not recording:stop();_note("Recorded physics replay finished")
					break
				continue
			if replaying_prefix:
				# The edited suffix starts from the recorded boundary, with reconstructed velocities.
				for k in bindings:
					var range_key:Dictionary=_active_range(k,playhead)
					if range_key.is_empty() or absf(float(range_key["t"])-playhead)<0.00001:continue
					var boundary:Dictionary=range_key.duplicate(true);boundary["value"]=_capture(k)
					var prior:Variant=cache.get(k,{}).get(last_frame-1,boundary["value"])
					_physics_start(k,boundary,prior)
				replaying_prefix=false
			if host.map_maker!=null:host.map_maker.tick(1.0/FRAME_RATE,true)
			var active_ranges:Dictionary={}
			for k in bindings:
				if _loop_owned(k):continue
				if _joint_editor(k):
					_joint_tick(k,playhead,false);continue
				var prev:Variant=_capture(k)
				var range_key:Dictionary=_active_range(k,playhead)
				if not range_key.is_empty():active_ranges[k]=range_key
				if live.has(k) and range_key.is_empty():
					end_hold[k]={"t":playhead,"kind":"pose","value":prev}
				var sample:Dictionary=_sample_pose(k,playhead) if range_key.is_empty() else range_key
				if sample["kind"]!="pose":
					if not live.has(k):
						held_pose_packets.erase(k);settled_pose_tracks.erase(k)
						var entry:Dictionary=_entry_motion(k,sample,prev,old_time)
						_apply(k,sample["value"],entry.value,entry.dt);_physics_start(k,sample,entry.value,entry.dt)
					else:
						var task:String="full euphoria" if sample.kind=="reaction" else str(sample.get("task",""))
						if active_task.get(k,"")!=task:_set_physics_task(k,task)
						live[k]=float(sample.t)
					_reaction_tick(k,playhead)
				else:
					if live.has(k):_reaction_tick(k,playhead)
					live.erase(k);active_task.erase(k);reaction_live.erase(k);_release_muscle(k)
					var value:Variant=sample.value
					if not settled_pose_tracks.has(k) or held_pose_packets.get(k)!=value or prev!=value:
						var repeated:bool=held_pose_packets.has(k) and held_pose_packets[k]==value and prev==value
						_apply(k,value,prev,1.0/FRAME_RATE)
						held_pose_packets[k]=value
						if repeated:settled_pose_tracks[k]=true
						else:settled_pose_tracks.erase(k)
			for k in live:
				var range_key:Dictionary=active_ranges.get(k,{})
				if not range_key.is_empty():
					_hybrid(k,playhead,range_key)
					_hybrid(k,playhead,range_key,true)
					_model_idle_tick(k,playhead,range_key)
			host._sync_boxes();host._sync_primitive_poses();host.runtime.step()
			for k in bindings:
				if _joint_editor(k):_joint_tick(k,playhead,true)
			for k in live:
				var range_key:Dictionary=active_ranges.get(k,{})
				if not range_key.is_empty():
					_hybrid(k,playhead,range_key)
					_hybrid(k,playhead,range_key,true,true)
			if host.fire_system!=null:host.fire_system.step(1.0/FRAME_RATE)
			_record_frame(last_frame)
			owed-=1.0/FRAME_RATE
			if recording and last_frame>=record_frame*int(FRAME_RATE/record_fps):record_due=true;break
			if playhead>=length-0.0001 or playhead<=old_time:
				if preview_baking:_finish_preview()
				else:stop();dirty=true;save_pending=true;save_delay=0.5;_note("Playback finished • physics samples cached")
				break
		if host.fire_system!=null:host.fire_system.render()
		_update_time()
	elif dragging and muscle_drag_started:_tick_drag_muscle()
	else:host._sync_boxes()
	for id in host.agents:host._update_homer(id)
	_update_overlay()
func camera_tick()->void:
	if not entered:return
	var cinema:bool=recording or (not freecam_enabled and (preview_camera or (playing and use_cinematic)))
	for k in cameras:
		cameras[k].visible=not cinema
	scene_lighting.update_markers(not cinema)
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
	_apply_editor_pose(k,out);host._update_homer(id);_update_overlay()
func _apply_editor_pose(k:String,out:PackedFloat32Array)->void:
	if _joint_editor(k) or not frame_mode or frame_edit_kind!="muscle" or not dragging:
		_apply(k,out);return
	if not bindings.has(k) or bindings[k].type!="actor" or out.size()!=147:return
	var id:int=bindings[k].id
	if not muscle_drag_started:
		if not drag_start is PackedFloat32Array:return
		_physics_start(k,{"value":drag_start,"t":playhead,"kind":"physics","task":"balance" if muscle_mode!=MUSCLE_DEVELOPER else "full euphoria"},drag_start)
		muscle_drag_started=true;muscle_drag_track=k
	muscle_drag_value=out.duplicate()
	muscle_drag_mask.resize(21);muscle_drag_mask.fill(0.0)
	for j in edited_parts.get(k,[]):
		if j>0 and j<21:muscle_drag_mask[j]=muscle_weight.value
func _tick_drag_muscle()->void:
	if not muscle_drag_started or not bindings.has(muscle_drag_track):return
	var id:int=bindings[muscle_drag_track].id
	var rc:int=host.runtime.stable_animator(id,muscle_drag_value,muscle_drag_mask) if muscle_mode==MUSCLE_DEVELOPER else host.runtime.stable_combat(id,muscle_drag_value,muscle_drag_mask,muscle_mode,1.0)
	if rc>=0:
		muscle_owned[muscle_drag_track]=id
		host._sync_boxes();host._sync_primitive_poses();host.runtime.step()
	else:_note("Native muscle preview rejected (%d)"%rc)
func _release_drag_muscle()->void:
	if muscle_drag_started:_release_muscle(muscle_drag_track)
	muscle_drag_started=false;muscle_drag_track="";muscle_drag_value=PackedFloat32Array();muscle_drag_mask=PackedFloat32Array()
func _manual(axis:Vector3,rotate:bool)->void:
	if recording or not entered or not bindings.has(target_key):return
	stop();remember();var val:Variant=_capture(target_key)
	var amount:float=step_input.value
	if val is PackedFloat32Array:_edit_actor(target_key,val,Vector3.ZERO if rotate else axis*amount,axis if rotate else Vector3.ZERO,amount*PI/2.0 if rotate else 0.0,pose_mode==1)
	elif val is Transform3D:
		if rotate:val.basis=Basis(axis,amount*PI/2.0)*val.basis
		else:val.origin+=axis*amount
		_apply(target_key,val)
	if _joint_editor(target_key):add_pose()
	elif frame_mode:
		if frame_edit_kind=="muscle" and val is PackedFloat32Array:add_muscular()
		else:add_pose()
	else:dirty=true;save_pending=true;save_delay=0.5;_note("Pose changed • add a pose key to record")
func pick(from:Vector3,dir:Vector3)->bool:
	pointer_empty=false
	if recording:return true
	if not entered or host.tool in ["Remove","Place","Blast","Shoot","Push"]:return false
	_cancel_preview(true)
	if playing:pointer_empty=true;return true
	_register_all()
	if joint_paint!="" and _pick_joint_dot(from,dir):return true
	if _try_trajectory_handle(from,dir):return true
	if directed!=null and directed.try_handle(from,dir):return true
	if workspace!=null and workspace.try_gizmo(from,dir):return true
	var best:float=50.0;var picked:="";var point:=Vector3.ZERO;var picked_part:=0
	for k in bindings:
		var b:Dictionary=bindings[k]
		if b["type"]=="actor":
			var hit:PackedFloat32Array=host.runtime.ray_pick(int(b["id"]),from,from+dir*50.0)
			if hit.size()!=4:continue
			var p:=Vector3(hit[1],hit[2],hit[3]);var d:float=from.distance_to(p)
			if d<best:best=d;picked=k;point=p;picked_part=int(hit[0])
		elif b["type"] in ["camera","light"]:
			if not b["node"].visible or preview_camera:continue
			var p:Vector3=b["node"].global_position;var d:float=(p-from).dot(dir)
			if d>0.25 and d<best and (from+dir*d).distance_to(p)<0.25:best=d;picked=k;point=p
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+dir*50.0))
	if not hit.is_empty() and from.distance_to(hit["position"])<best:
		for k in bindings:
			if bindings[k].get("node")==hit["collider"]:picked=k;point=hit["position"];best=from.distance_to(point);break
	if tool_name=="Remove":
		if not hit.is_empty() and from.distance_to(hit.position)<best and not hit.collider in host.props:
			if hit.collider.has_meta("sdk_animal"):
				host._sdk_remove_animal(int(hit.collider.get_meta("sdk_animal")));_note("Animal removed");return true
			if hit.collider.has_meta("monster_spider"):
				host.monsters.remove(int(hit.collider.get_meta("monster_spider")));_note("Monster removed");return true
			if hit.collider is StaticBody3D:
				remove_static(hit.collider);return true
		if not picked.is_empty():remove_track(picked)
		else:pointer_empty=true
		return true
	if picked.is_empty():pointer_empty=true;return true
	if target_key!=picked:clear_key_selection()
	target_key=picked;_refresh_tracks();part=picked_part;part_picker.select(clampi(part,0,part_picker.item_count-1))
	_update_overlay()
	if cameras.has(picked):camera_key=picked
	if tool_name=="Behavior":workspace.pick_behavior(point,dir);return true
	if tool_name=="Dismember":
		if bindings[picked]["type"]=="actor" and part>0:
			event_data={"type":"sever","part":part,"point":point};_insert("reaction","full euphoria");event_data.clear()
		return true
	if tool_name in ["Move","Rotate"]:return true
	if host.tool=="Grab":
		remember();dragging=true;drag_start=_capture(picked);drag_point=point;drag_origin=point;host.drag_depth=best
	return true
func remove_track(k:String)->void:
	if recording or playing or not bindings.has(k):return
	var b:Dictionary=bindings[k];var label:String=str(tracks[k].name)
	_release_muscle(k);clear_key_selection();stop()
	if b.type=="actor":host.selected=int(b.id);host._remove_homer()
	elif b.type=="prop":
		if host.map_maker!=null:host.map_maker.select(b.node);host.map_maker.delete_selected()
		else:host.props.erase(b.node);b.node.queue_free();host._sync_boxes()
	elif b.type=="camera":
		b.node.hide();b.node.queue_free();cameras.erase(k)
		if camera_key==k:camera_key=str(cameras.keys()[0]) if not cameras.is_empty() else "";preview_camera=false
	elif b.type=="light":b.node.hide();b.node.queue_free();lights.erase(k)
	_register_all();undo_stack.clear();redo_stack.clear();_refresh_tracks();_changed();_note("Removed "+label)
func remove_static(node:Node3D)->void:
	if not is_instance_valid(node) or node==host.floor_visual.get_parent() or node.has_meta("skate_floor_extension"):
		_note("Baseplate is protected");return
	var index:int=host.scene_nodes.find(node)
	if index<0:_note("This surface is not editable scene geometry");return
	# Built-in native mesh is immutable while actors exist. Persist the removal and rebuild
	# the project (including native colliders) before restoring actors, props and keys.
	var original_id:int=int(node.get_meta("animator_static_id",index))
	if removed_static.has(original_id):return
	removed_static.append(original_id);dirty=true;var t:float=playhead;var camera_on:bool=freecam_enabled
	save();if_save_failed_remove_static(original_id,t,camera_on)
func if_save_failed_remove_static(original_id:int,t:float,camera_on:bool)->void:
	if dirty:removed_static.erase(original_id);_note("Could not save scene removal");return
	load_saved();seek(t);freecam_enabled=camera_on;host.free_move=camera_on;host._update_layout();workspace.refresh_tools();_note("Map geometry removed • native collision rebuilt")
func apply_static_removals()->void:
	for i in range(host.scene_nodes.size()):
		var n:Node3D=host.scene_nodes[i];n.set_meta("animator_static_id",i)
	for i in range(host.scene_nodes.size()-1,-1,-1):
		var n:Node3D=host.scene_nodes[i]
		if not removed_static.has(i) or n==host.floor_visual.get_parent() or n.has_meta("skate_floor_extension"):continue
		for j in range(host.static_boxes.size()-1,-1,-1):
			if host.static_boxes[j].node==n:host.static_boxes.remove_at(j)
		host.scene_nodes.remove_at(i);n.hide();n.collision_layer=0;n.collision_mask=0;n.queue_free()
	if not removed_static.is_empty():host._sync_static_mesh();host._sync_boxes()
func drag_to(p:Vector3)->void:
	if not dragging or not bindings.has(target_key):return
	if not trajectory_drag.is_empty():
		if trajectory_drag.has("row"):
			trajectory_drag.row.event.points[trajectory_drag.index]=p
		else:trajectory_drag.tip=p
		return
	if directed.drag_pointer(p):return
	if workspace!=null and workspace.drag_gizmo(p):return
	var delta:Vector3=(p-drag_origin).limit_length(12.0)
	if drag_start is Transform3D:
		var t:Transform3D=drag_start;t.origin+=delta;_apply(target_key,t);return
	if not drag_start is PackedFloat32Array:return
	if tool_name=="Puppeteer" and part>0:
		_puppet(p);return
	if pose_mode in [1,2] or part==0:_edit_actor(target_key,drag_start,delta,Vector3.ZERO,0.0,pose_mode==1);return
	var id:int=bindings[target_key]["id"];var r:Array=host.agents[id]["rig"]
	# Rotate the selected subtree around its actual native joint anchor.
	var a:Array=r[part].get("anchor",[0,0,0]);var pivot:Vector3=host.recovery._p(drag_start,part)+host.recovery._q(drag_start,part)*Vector3(a[0],a[1],a[2])
	var origin:Vector3=Vector3(pivot.x,pivot.z,-pivot.y)
	var u:Vector3=(drag_point-origin).normalized();var v:Vector3=(p-origin).normalized()
	var axis:Vector3=u.cross(v)
	if axis.length_squared()>0.000001:_edit_actor(target_key,drag_start,Vector3.ZERO,axis.normalized(),u.angle_to(v))
func _puppet(p:Vector3)->void:
	var id:int=bindings[target_key]["id"];var rig:Array=host.agents[id]["rig"]
	var blocked:Array=[]
	for j in range(1,rig.size()):
		if host.runtime.is_severed(id,j):blocked.append(j)
	var result:Dictionary=Puppeteer.solve(rig,drag_start,part,_native(drag_point),_native(p),blocked)
	var parts:Array=edited_parts.get(target_key,[])
	for j in result.parts:
		if not parts.has(j):parts.append(j)
	edited_parts[target_key]=parts;_apply_editor_pose(target_key,result.pose);host._update_homer(id);_update_overlay()
func end_drag()->void:
	if not trajectory_drag.is_empty():
		var st:=trajectory_drag;trajectory_drag={}
		dragging=false
		if st.has("row"):_changed(float(st.row.t))
		else:
			var points:Array=[st.origin,st.tip]
			event_data={"type":"phys_trajectory","part":st.part,"points":points,"force":320.0,"speed":1.0}
			physics_duration.value=workspace.duration.value/edit_fps if frame_mode else workspace.duration.value
			_insert("reaction","free physics");event_data.clear()
		return
	if directed!=null and directed.end_pointer():return
	if workspace!=null:workspace.finish_gizmo()
	if dragging:
		if _joint_editor(target_key) and _capture(target_key)!=drag_start:
			dragging=false;add_pose()
		elif frame_mode and bindings.has(target_key) and (not muscle_drag_value.is_empty() or _capture(target_key)!=drag_start):
			var k:String=target_key
			var kind:String="muscle" if frame_edit_kind=="muscle" and bindings[k].type=="actor" else "pose"
			if kind=="muscle" and not muscle_drag_value.is_empty():
				insert_value_override=muscle_drag_value.duplicate()
				muscle_range_start_override=drag_start
				_release_drag_muscle()
			dragging=false
			if kind=="muscle":add_muscular()
			else:add_pose()
			insert_value_override=null;muscle_range_start_override=null
		else:dirty=true;save_pending=true;save_delay=0.5;_note("Pose edited • add pose key")
	dragging=false;drag_start=null
func save()->void:
	if not entered or recording:return
	_register_all();var objects:Array=[]
	for k in bindings:
		var b:Dictionary=bindings[k];var row:Dictionary={"key":k,"type":b["type"],"value":_capture(k)}
		if b["type"]=="actor":
			var id:int=b["id"];var a:Dictionary=host.agents[id]
			row["model"]=a.get("character_model","Homer");row["body"]=a.get("body","Average");row["role"]=a.get("role","Homer");row["health"]=a.get("health",200.0);row["team"]=a.get("team",0);row["custom"]=a.get("custom",PackedFloat32Array())
		elif b["type"]=="prop":
			row["kind"]=b["node"].get_meta("kind","Crate");row["weapon_index"]=b["node"].get_meta("weapon_index",-1)
			if host.map_maker!=null:row["map_object"]=host.map_maker.describe(b["node"])
		if b["type"]=="light":row["lighting"]=scene_lighting.properties(k)
		objects.append(row)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://animations"))
	var file:=FileAccess.open(project_path+".tmp",FileAccess.WRITE)
	if file==null:_note("Could not write animation file");return
	file.store_var({"version":3,"removed_static":removed_static,"sky":scene_lighting.sky_settings,"title":project_title,"editor_camera":host.cam.global_transform,"camera_target":host.target,"camera_yaw":host.yaw,"camera_pitch":host.pitch,"camera_distance":host.distance,"frame_mode":frame_mode,"edit_fps":edit_fps,"frame_tween":frame_tween,"evaluation_revision":3,"map":host.stage,"length":length,"next_id":next_id,"tracks":tracks,"initial":initial,"objects":objects,"camera":camera_key,"cache":cache,"map_welds":host.map_maker.scene_links() if host.map_maker!=null else [],"onion_previous":onion_previous.button_pressed,"onion_next":onion_next.button_pressed,"muscle_mode":muscle_mode},false);file.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(project_path+".tmp"),ProjectSettings.globalize_path(project_path))!=OK:_note("Animation save could not be finalized");return
	save_pending=false;dirty=false;_note("Saved "+project_title)
	if workspace!=null:workspace.capture_thumbnail()
func load_saved(stage_override:String="")->void:
	if recording:return
	if not entered or not FileAccess.file_exists(project_path):_note("No saved animation");return
	var file:=FileAccess.open(project_path,FileAccess.READ)
	if file==null:return
	var data:Variant=file.get_var(false);file.close()
	if not data is Dictionary or data.get("version") not in [1,2,3] or not data.get("objects") is Array or not data.get("tracks") is Dictionary:_note("Invalid animation file");return
	_release_all_muscles()
	if overlay!=null:overlay.clear()
	playing=false;dragging=false;live.clear();cache.clear();bindings.clear();tracks.clear();initial.clear();frozen_before.clear();frozen_actor_before.clear();undo_stack.clear();redo_stack.clear()
	for n in cameras.values():
		if is_instance_valid(n):n.queue_free()
	cameras.clear();scene_lighting.clear();host.loading_animator_scene=true
	if host.map_maker!=null:host.map_maker.before_map_change()
	host._clear_props()
	for id in host.agents.keys():host.selected=id;host._remove_homer()
	host.sandbox.clear()
	if stage_override.begins_with("Custom: ") and is_instance_valid(host.frontend) and host.frontend.editor.ensure_maker():
		if not host.map_maker._read("user://maps/"+stage_override.trim_prefix("Custom: ")+".dmap.json",false):host._set_stage(str(data.get("map","Room")))
	else:host._set_stage(stage_override if not stage_override.is_empty() else str(data.get("map","Room")))
	removed_static=data.get("removed_static",[]).duplicate() if stage_override.is_empty() else []
	apply_static_removals();clear_key_selection()
	next_id=int(data.get("next_id",1));tracks=data["tracks"].duplicate(true);edited_parts.clear()
	physics_serial=0
	for track in tracks.values():
		for row in track["keys"]:physics_serial=maxi(physics_serial,int(row.get("uid",0)))
	for row in data["objects"]:
		var k:String=str(row["key"]);var val:Variant=row["value"]
		if row["type"]=="actor" and val is PackedFloat32Array and val.size()==147:
			var old_model:String=host.selected_model;host.select_character_model(str(row.get("model","Homer")))
			var id:int=host.sandbox.spawn(str(row.get("role","Homer")),Vector3.ZERO,str(row.get("body","Average")),int(row.get("team",0)),row.get("custom",PackedFloat32Array()))
			host.select_character_model(old_model)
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
		elif row["type"]=="light" and val is Transform3D:scene_lighting.make_lamp(k,val,row.get("lighting",{}))
	host.loading_animator_scene=false
	scene_lighting.set_sky(data.get("sky",{}));scene_lighting.enter()
	if host.map_maker!=null:host.map_maker.restore_links(data.get("map_welds",[]))
	_register_all()
	for row in data["objects"]:
		if bindings.has(str(row["key"])):_apply(str(row["key"]),row["value"])
	initial=data.get("initial",{}).duplicate(true);cache=data.get("cache",{}).duplicate(true) if int(data.get("evaluation_revision",0))==3 else {};length=clampf(float(data.get("length",10)),1.0/120.0,120.0);timeline.max_value=length;duration_input.set_value_no_signal(length);camera_key=str(data.get("camera",""));playhead=0.0
	onion_previous.set_pressed_no_signal(bool(data.get("onion_previous",true)));onion_next.set_pressed_no_signal(bool(data.get("onion_next",true)))
	muscle_mode=_muscle_policy(data);_refresh_muscle_buttons()
	project_title=str(data.get("title","Saved animation"));edit_fps=int(data.get("edit_fps",30));_validate_edit_rate();frame_tween=bool(data.get("frame_tween",false));set_frame_mode(bool(data.get("frame_mode",false)))
	if workspace!=null:workspace.title_edit.text=project_title
	if data.has("editor_camera"):
		host.target=data.get("camera_target",host.target);host.yaw=float(data.get("camera_yaw",host.yaw));host.pitch=float(data.get("camera_pitch",host.pitch));host.distance=float(data.get("camera_distance",host.distance));host.cam.global_transform=data.editor_camera
	_refresh_tracks();_update_time();save_pending=false;dirty=false;_note("Restored scene and animation keys")

func _validate_edit_rate()->void:
	if not EDIT_RATES.has(edit_fps):edit_fps=30

func start_export()->void:
	if not entered or recording:return
	if not is_instance_valid(host.render_view):_note("Render viewport unavailable");return
	var clean:String=project_title.strip_edges().validate_filename()
	if clean.is_empty():clean="animation"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://videos"))
	record_path="user://videos/"+clean+".mp4"
	var serial:int=1
	while FileAccess.file_exists(record_path):
		record_path="user://videos/"+clean+"_%d.mp4"%serial;serial+=1
	var writer_script:Script=load("res://scripts/compatible_video_writer.gd")
	if writer_script==null or not writer_script.can_instantiate():_note("MP4 writer could not load");return
	video=writer_script.new()
	record_fps=video_fps.get_selected_id();record_count=ceili(length*record_fps-0.000001);record_frame=0
	export_result="";export_error="";export_gallery_uri=""
	if not video.begin(record_path,host.render_view.size,record_fps):
		export_result="failed";export_error=video.error;video.abort();_note(export_error);video=null;return
	if playing:stop()
	toggle_play()
	record_camera=host.cam.global_transform
	recording=true;export_result="rendering";_refresh_delete_buttons();_update_overlay();record_due=true;record_old_cap=Engine.max_fps;record_old_steps=Engine.max_physics_steps_per_frame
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
	export_error=video.error;export_result="saved" if success else ("failed" if ok or not export_error.is_empty() else "canceled")
	video=null;stop();_refresh_delete_buttons()
	host._resize_render()
	if success:_note("MP4 saved: "+ProjectSettings.globalize_path(record_path));copy_video_dialog.call_deferred()
	else:_note(export_error if not export_error.is_empty() else "Video export canceled")

func muscle_seconds()->float:
	if workspace!=null and is_instance_valid(workspace.duration):
		return maxf(1.0/edit_fps,workspace.duration.value/edit_fps) if frame_mode else workspace.duration.value
	return frame_duration.value/edit_fps if frame_mode else physics_duration.value

func animation_menu()->void:
	var menu:=PopupMenu.new()
	host.ui_root.add_child(menu)
	for label in ["Export actor BVH","Import BVH as pose","Import BVH as muscle targets","Apply Duration to selected muscle key","Save last MP4…","Import FBX animation…"]:menu.add_item(label)
	menu.index_pressed.connect(func(index:int):
		match index:
			0:export_bvh()
			1,2:choose_bvh(index==2)
			3:
				if selected_key.get("kind","")!="muscle" or playing or recording:_note("Select a muscle key while stopped");return
				remember();selected_key.hold=muscle_seconds();_changed(float(selected_key.t));_note("Muscle duration %.3f s"%float(selected_key.hold))
			4:copy_video_dialog()
			5:choose_fbx()
	)
	menu.popup_hide.connect(menu.queue_free)
	menu.popup_centered()

func copy_video_dialog()->void:
	if recording or record_path.is_empty() or not FileAccess.file_exists(record_path):_note("Export an MP4 first");return
	_save_copy(record_path)

func _save_copy(source:String)->void:
	var ext:=source.get_extension()
	var dialog:=FileDialog.new()
	dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE
	dialog.use_native_dialog=true;dialog.filters=PackedStringArray(["*."+ext+" ; "+ext.to_upper()])
	dialog.current_file=source.get_file();dialog.title="Save "+ext.to_upper()
	host.ui_root.add_child(dialog)
	dialog.file_selected.connect(func(path:String):
		var destination:String=path if path.to_lower().ends_with("."+ext) or path.begins_with("content://") else path+"."+ext
		if destination!=ProjectSettings.globalize_path(source):
			var input:=FileAccess.open(source,FileAccess.READ)
			var output:=FileAccess.open(destination,FileAccess.WRITE) if input!=null else null
			var ok:=output!=null
			while ok and input.get_position()<input.get_length():
				var block:=input.get_buffer(mini(262144,input.get_length()-input.get_position()))
				ok=not block.is_empty() and output.store_buffer(block)
			if output!=null:output.close()
			_note("Saved "+destination if ok else "Copy failed. Original kept at "+source)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.85)

func choose_bvh(muscles:bool)->void:
	if recording or playing or not bindings.has(target_key) or bindings[target_key].type!="actor":_note("Stop playback and select an actor");return
	var dialog:=FileDialog.new();dialog.use_native_dialog=true;dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;dialog.filters=PackedStringArray(["*.bvh ; Phoria BVH"])
	host.ui_root.add_child(dialog)
	dialog.file_selected.connect(func(path:String):
		dialog.queue_free()
		if not import_bvh(path,muscles):_note("Choose a Phoria 21-part BVH and a free interval under 120 seconds"))
	dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.85)

func import_bvh(path:String,muscles:bool)->bool:
	if recording or playing or not bindings.has(target_key) or bindings[target_key].type!="actor":return false
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>32000000:return false
	var k:=target_key
	var local:Array=host.agents[bindings[k].id].rig
	var order:Array[int]=[]
	var header:=_bvh_joint(local,order,0,0)
	var text:=file.get_as_text().replace("\r","")
	var prefix:="HIERARCHY\n"+header+"MOTION\n"
	if not text.begins_with(prefix):return false
	var lines:=text.substr(prefix.length()).split("\n",false)
	if lines.size()<3:return false
	var count:=lines[0].trim_prefix("Frames: ").to_int()
	var dt:=lines[1].trim_prefix("Frame Time: ").to_float()
	var finish:=playhead+count*dt
	if count<1 or count!=lines.size()-2 or dt<.004 or not is_finite(dt) or finish>120.01+dt:return false
	finish=minf(finish,120)
	var keys:Array=tracks[k]["keys"]
	for row in keys:
		if float(row.t)<finish and (float(row.t)>=playhead or (_is_range(row) and _range_end(k,row)>playhead)):return false
	var incoming:Array=[]
	var basis:=Basis(Vector3.RIGHT,PI/2)
	for frame in count:
		var cols:=lines[frame+2].split(" ",false)
		if cols.size()!=126:return false
		var packet:=PackedFloat32Array();packet.resize(147)
		var j:=0
		for part_id in order:
			var numbers:=PackedFloat32Array()
			for n in 6:
				if not cols[j].is_valid_float() or not is_finite(cols[j].to_float()) or absf(cols[j].to_float())>10000:return false
				numbers.append(cols[j].to_float());j+=1
			var pos:=basis*Vector3(numbers[0],numbers[1],numbers[2])
			var e:=Vector3(numbers[4],numbers[5],numbers[3])*PI/180.0
			var q:Quaternion=(basis*Basis.from_euler(e,EULER_ORDER_ZXY)*basis.inverse()).get_rotation_quaternion()
			if part_id>0:
				var parent:int=local[part_id].parent
				var pq:Quaternion=host.recovery._q(packet,parent)
				pos=host.recovery._p(packet,parent)+pq*pos;q=(pq*q).normalized()
			host.recovery._write(packet,part_id,pos,q)
		incoming.append({"t":playhead+frame*dt,"kind":"muscle" if muscles else "pose","value":packet,"parts":range(1 if muscles else 0,21),"hold":dt,"weight":muscle_weight.value,"muscle_mode":muscle_mode,"stepped":false})
	remember()
	if muscles:
		physics_serial+=1
		keys.append({"kind":"physics","t":playhead,"end":finish,"task":"full euphoria","value":_capture(k),"uid":physics_serial,"message":""})
	keys.append_array(incoming);keys.sort_custom(func(a,b):return float(a.t)<float(b.t))
	length=maxf(length,finish);timeline.max_value=length;duration_input.set_value_no_signal(length)
	_changed(playhead);seek(playhead);_note("Imported %d frames"%count)
	return true

func publish_video(share:bool=false)->void:
	if recording or export_result!="saved" or not FileAccess.file_exists(record_path):return
	if OS.get_name()!="Android":
		if share:OS.shell_open(ProjectSettings.globalize_path(record_path))
		else:copy_video_dialog()
		return
	var publisher=load("res://scripts/android_video_writer.gd").new()
	if export_gallery_uri.is_empty():export_gallery_uri=publisher.publish(record_path)
	if export_gallery_uri.is_empty():_note(publisher.error);export_error=publisher.error;return
	if share:publisher.share(export_gallery_uri)
	_note("Video saved to Movies/Delirium")
# Motion-only export: native part transforms converted to Godot/Blender Y-up BVH.
func _bvh_joint(rig:Array,indices:Array[int],i:int,depth:int)->String:
	indices.append(i)
	var indent:String="  ".repeat(depth);var name:String=str(rig[i].get("name","Part%d"%i)).replace(" ","_")
	var out:String=indent+("ROOT " if i==0 else "JOINT ")+name+"\n"+indent+"{\n"+indent+"  OFFSET 0 0 0\n"+indent+"  CHANNELS 6 Xposition Yposition Zposition Zrotation Xrotation Yrotation\n"
	var child_count:int=0
	for j in range(1,rig.size()):
		if int(rig[j]["parent"])==i:out+=_bvh_joint(rig,indices,j,depth+1);child_count+=1
	if child_count==0:out+=indent+"  End Site\n"+indent+"  {\n"+indent+"    OFFSET 0 0.03 0\n"+indent+"  }\n"
	return out+indent+"}\n"
func export_bvh(show_dialog:bool=true)->void:
	if recording or playing:_note("Stop playback before animation export");return
	var cinematic_path:String=scene_lighting.export_camera()
	if not bindings.has(target_key) or bindings[target_key]["type"]!="actor":
		_note("Cinematic glTF exported: "+cinematic_path if not cinematic_path.is_empty() else "Select an actor or add a cinematic camera");return
	var k:String=target_key;var rig:Array=host.agents[bindings[k]["id"]]["rig"]
	var order:Array[int]=[];var hierarchy:String=_bvh_joint(rig,order,0,0)
	var count:int=ceili(length*edit_fps)+1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://animations/exports"))
	var path:String="user://animations/exports/"+project_title.validate_filename()+"_"+k+".bvh"
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:_note("BVH export failed");return
	file.store_string("HIERARCHY\n"+hierarchy+"MOTION\nFrames: %d\nFrame Time: %.9f\n"%[count,1.0/edit_fps])
	var conversion:=Basis(Vector3.RIGHT,-PI/2)
	var fallback:Variant=initial.get(k,_capture(k))
	for frame in range(count):
		var t:float=minf(length,float(frame)/edit_fps);var sample:Dictionary=_sample(k,t)
		var f:Variant=cache.get(k,{}).get(roundi(t*FRAME_RATE),sample.get("value",fallback))
		if not f is PackedFloat32Array or f.size()!=147:f=fallback
		var values:=PackedStringArray()
		for i in order:
			var pos:Vector3=host.recovery._p(f,i);var q:Quaternion=host.recovery._q(f,i)
			if i>0:
				var parent:int=rig[i]["parent"];var parent_q:Quaternion=host.recovery._q(f,parent);pos=parent_q.inverse()*(pos-host.recovery._p(f,parent));q=(parent_q.inverse()*q).normalized()
			pos=conversion*pos;var e:Vector3=(conversion*Basis(q)*conversion.inverse()).get_euler(EULER_ORDER_ZXY)*180.0/PI
			for n in [pos.x,pos.y,pos.z,e.z,e.x,e.y]:values.append("%.6f"%n)
		file.store_line(" ".join(values))
	file.close();_note("BVH exported: "+ProjectSettings.globalize_path(path)+( " + cinematic glTF" if not cinematic_path.is_empty() else ""))
	if show_dialog:_save_copy(path)

# Per-joint ownership uses the existing native part-state clamp for authored
# points and leaves all released bodies in the real native simulation.
func _joint_editor(k:String)->bool:
	return tracks.has(k) and bool(tracks[k].get("joint_editor",false)) and tracks[k].type=="actor"
func joint_mask(k:String,t:float)->PackedFloat32Array:
	var mask:=PackedFloat32Array();mask.resize(21);mask.fill(1.0)
	if not tracks.has(k):return mask
	for row in tracks[k].keys:
		if float(row.t)>t+.00001:break
		if row.kind=="joint_mode":mask[int(row.part)]=0.0 if row.get("physical",false) else 1.0
	return mask
func set_joint_tool(value:String)->void:
	choose_tool("Pose");joint_paint=value
	_note("Tap a joint dot: "+value)
func _dot_world(k:String,index:int)->Vector3:
	var id:int=bindings[k].id;var actor:Dictionary=host.agents[id]
	var node:Node3D=actor.nodes[index]
	var anchor:Array=actor.rig[index].get("anchor",[0,0,0])
	return node.to_global(Vector3(anchor[0],anchor[1],anchor[2])) if index>0 else node.global_position
func _pick_joint_dot(from:Vector3,dir:Vector3)->bool:
	var best:=INF;var picked:="";var index:=-1
	for k in bindings:
		if bindings[k].type!="actor":continue
		for i in 21:
			var point:=_dot_world(k,i);var depth:float=(point-from).dot(dir)
			if depth<.1:continue
			var distance:float=(from+dir*depth).distance_to(point)
			if distance<maxf(.045,depth*.009) and distance<best:
				best=distance;picked=k;index=i
	if picked.is_empty():return false
	target_key=picked;part=index;_refresh_tracks()
	if joint_paint=="TRAJECTORY":
		if joint_mask(picked,playhead)[index]>.5:_note("Release this joint with PHYS first");return true
		var point:=_dot_world(picked,index)
		trajectory_drag={"part":index,"origin":point,"tip":point};dragging=true;host.drag_depth=from.distance_to(point)
		return true
	remember();tracks[picked]["joint_editor"]=true
	var keys:Array=tracks[picked].keys
	for i in range(keys.size()-1,-1,-1):
		if keys[i].kind=="joint_mode" and int(keys[i].part)==index and absf(float(keys[i].t)-playhead)<.008:keys.remove_at(i)
	keys.append({"kind":"joint_mode","t":playhead,"part":index,"physical":joint_paint=="PHYS","value":_capture(picked),"task":"","message":""})
	keys.sort_custom(func(a,b):return float(a.t)<float(b.t))
	if joint_paint=="POSE":add_pose()
	_changed(playhead);_note("Joint %d: %s"%[index,joint_paint]);return true
func _joint_tick(k:String,t:float,after:bool)->void:
	var id:int=bindings[k].id
	var mask:=joint_mask(k,t);var target:PackedFloat32Array=_sample_pose(k,t).value
	if target.size()!=147:return
	if not mask.has(0.0):
		if not after:
			if joint_live.has(k):
				host.runtime.task(id,"stop");host.runtime.animated(id,1);joint_live.erase(k);reaction_live.erase(k);active_task.erase(k)
			_apply(k,target)
		return
	var current:PackedFloat32Array=host.runtime.part_frames(id)
	if current.size()!=147:return
	if not after:
		if not joint_live.has(k):
			host.runtime.handoff(id,host.recovery._handoff_state(id,current,PackedFloat32Array(),0.0))
			host.runtime.native_hazard(id,0,0);host.runtime.network_enable(id,0);host.runtime.network_lock(id,0)
			host.runtime.task(id,"relax");joint_live[k]=current
		var range_row:=_active_range(k,t)
		var task:String="free physics" if range_row.is_empty() else str(range_row.get("task","stop"))
		if range_row.get("event",{}).get("type","")=="phys_trajectory":task="free physics"
		if active_task.get(k,"")!=task:_set_physics_task(k,task)
		_reaction_tick(k,t)
		_trajectory_tick(k,t,current,mask)
	# When every joint is released, no hard-state writes are needed;
	# the intact native constraint solver owns the entire ragdoll.
	if not mask.has(1.0):
		if after:joint_live[k]=current
		return
	var prev:PackedFloat32Array=joint_live.get(k,target)
	# A native part_pose is a hard body-state write, not a joint constraint.
	# Solve the intact skeleton before committing any fixed point. Released
	# joints keep their simulated rotation and velocity; connected descendants
	# follow their parent's joint anchor instead of being teleported apart.
	var connected:PackedFloat32Array=current.duplicate()
	var rig_data:Array=host.agents[id].rig
	var correction:=mask.duplicate()
	for i in range(21):
		if host.runtime.is_severed(id,i):
			correction[i]=0.0;continue
		var rotation:Quaternion=host.recovery._q(target,i) if mask[i]>.5 else host.recovery._q(current,i)
		var pos:Vector3=host.recovery._p(target,i) if mask[i]>.5 else host.recovery._p(current,i)
		if i>0:
			var parent:int=int(rig_data[i].parent)
			var pa:Array=rig_data[i].anchor_parent;var ca:Array=rig_data[i].anchor
			pos=host.recovery._p(connected,parent)+host.recovery._q(connected,parent)*Vector3(pa[0],pa[1],pa[2])-rotation*Vector3(ca[0],ca[1],ca[2])
			if pos.distance_to(host.recovery._p(current,i))>.002:correction[i]=1.0
		host.recovery._write(connected,i,pos,rotation)
	var packet:PackedFloat32Array=host.recovery._state_array(connected,prev,1.0/FRAME_RATE)
	var motion:PackedFloat32Array=host.runtime.part_motion(id)
	if motion.size()==126:
		for i in range(21):
			if mask[i]<.5:
				for j in range(6):packet[i*13+7+j]=motion[i*6+j]
	host.runtime.part_pose(id,packet,correction)
	if after:joint_live[k]=connected
func _trajectory_tick(k:String,t:float,f:PackedFloat32Array,mask:PackedFloat32Array)->void:
	var id:int=bindings[k].id
	var motion:PackedFloat32Array=host.runtime.part_motion(id)
	for row in tracks[k].keys:
		var ev:Dictionary=row.get("event",{})
		if ev.get("type","")!="phys_trajectory" or t<float(row.t) or t>=_range_end(k,row):continue
		var index:int=ev.part
		if mask[index]>.5 or host.runtime.is_severed(id,index):continue
		var points:Array=ev.points
		if points.size()<2:continue
		var u:float=clampf((t-float(row.t))/maxf(.01,_range_end(k,row)-float(row.t))*float(ev.speed),0,1)*(points.size()-1)
		var j:int=mini(floori(u),points.size()-2)
		var goal:Vector3=Vector3(points[j]).cubic_interpolate(Vector3(points[j+1]),Vector3(points[maxi(0,j-1)]),Vector3(points[mini(points.size()-1,j+2)]),u-j)
		var n:Vector3=host.recovery._p(f,index);var at:=Vector3(n.x,n.z,-n.y)
		var velocity:=Vector3.ZERO
		if motion.size()==126:velocity=Vector3(motion[index*6],motion[index*6+2],-motion[index*6+1])
		var force:=((goal-at)*float(ev.force)-velocity*18.0).limit_length(float(ev.force))
		host.runtime.impulse(id,index,at,force/FRAME_RATE)
func _try_trajectory_handle(from:Vector3,dir:Vector3)->bool:
	if selected_key.get("event",{}).get("type","")!="phys_trajectory":return false
	var points:Array=selected_key.event.points
	for i in range(1,points.size()):
		var p:Vector3=points[i];var d:float=(p-from).dot(dir)
		if d>0 and (from+dir*d).distance_to(p)<maxf(.06,d*.012):
			remember();trajectory_drag={"row":selected_key,"index":i};dragging=true;host.drag_depth=d;return true
	return false

func choose_fbx()->void:
	if playing or recording or not bindings.has(target_key) or bindings[target_key].type!="actor":_note("Select an actor while stopped");return
	var dialog:=FileDialog.new();host.ui_root.add_child(dialog)
	dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;dialog.filters=PackedStringArray(["*.fbx ; FBX animation"])
	dialog.file_selected.connect(func(path:String):
		if not import_fbx(path):_note("FBX import failed: use a Mixamo-compatible rig and an empty timeline interval")
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.8)
func import_fbx(path:String)->bool:
	if playing or recording or not bindings.has(target_key) or bindings[target_key].type!="actor":return false
	var k:=target_key;var id:int=bindings[k].id
	var clip:Dictionary=preload("res://scripts/fbx_motion.gd").read(host,path,host.agents[id].rig,_capture(k))
	if clip.is_empty():return false
	var finish:float=playhead+float(clip.duration)
	if finish>120.0:return false
	for row in tracks[k].keys:
		if float(row.t)>=playhead and float(row.t)<=finish:return false
	remember();tracks[k].joint_editor=true
	for frame in clip.frames:
		tracks[k].keys.append({"t":playhead+float(frame.t),"kind":"pose","value":frame.value,"parts":range(21),"auto_pose":true,"stepped":false,"task":"","message":""})
	tracks[k].keys.sort_custom(func(a,b):return float(a.t)<float(b.t))
	length=maxf(length,finish);duration_input.set_value_no_signal(length);timeline.max_value=length
	_changed(playhead);seek(playhead);_note("Imported FBX • %.3f seconds"%float(clip.duration));return true
