extends Control
## Dedicated animation chrome; existing Animator remains simulation and key owner.
const UI=preload("res://scripts/editor_theme.gd")
const Gizmo=preload("res://scripts/creator_transform_gizmo.gd")
const MAPS=["Room","Empty","Showcase plaza","Industrial yard","Tower and stairs","Large city block","Training campus","Metro district XL","Freight terminal XL","Adventure campus XL","Stairs","High ledge","Low wall","Railing","Street","Wall","Ledge","Obstacle course","Ramp","Delirium Skate District","Skate park geometry","Sky towers XL","Mega ramps XL","Ramp complex XL","Living City XXL","Radical Skate Park XL","Construct Complex XL","Canal Works XL"]+preload("res://scripts/playroom_maps.gd").NAMES
var a
var host
var setup_complete:=false
var workspace_delete_button:Button
var legacy_delete_control:=false
var header:PanelContainer
var lamp_panel:PanelContainer
var sky_panel:PanelContainer
var lamp_kind:OptionButton
var lamp_energy:SpinBox
var lamp_color:ColorPickerButton
var lamp_range:SpinBox
var lamp_angle:SpinBox
var lamp_shadow:CheckBox
var sky_top:ColorPickerButton
var sky_horizon:ColorPickerButton
var sky_bottom:ColorPickerButton
var light_selection:=""
var sky_open:=false
var preview_button:Button
var export_panel:PanelContainer
var export_title:Label
var export_detail:Label
var export_progress:ProgressBar
var export_cancel:Button
var export_save:Button
var export_share:Button
var export_close:Button
var joint_tools:VBoxContainer
var trajectory_panel:PopupPanel
var rail:PanelContainer
var tools:VBoxContainer
var toggle:Button
var spawn:PanelContainer
var shelf:PanelContainer
var shelf_items:HBoxContainer
var spawn_category:String="Homers"
var spawn_tabs:Dictionary={}
var npc_tabs:Dictionary={}
var shelf_npc:HBoxContainer
var shelf_settings:HBoxContainer
var shelf_drag_items:Array=[]
var shelf_open:=false
var title_edit:LineEdit
var scene:OptionButton
var inspector:PanelContainer
var behavior:OptionButton
var strength:SpinBox
var duration:SpinBox
var duration_label:Label
var duration_is_frames:=false
var shot_direction:LineEdit
var behavior_params:LineEdit
var parameter_picker:OptionButton
var parameter_value:LineEdit
var native_catalog:Dictionary={}
var context_selected:=false
var context_pending:=false
var context_button:Button
var context_track:=""
var buttons:Dictionary={}
var tool_slots:Dictionary={}
var gizmo=Gizmo.new()
var rail_hidden:=false
var action_toggle:Button
var action_toolbar:PanelContainer
var action_open:=false
var picked_point:=Vector3.ZERO
var picked_dir:=Vector3.FORWARD
var picked_part:=0
var ledge_pending:=false
var thumbnail_pending:=false
var loaded_behaviors:=false
var shot_target_key:=""
var ledge_selected:=false
var target_label:Label
var visual_skin_active:=false
var visual_skin_initialized:=false
var visual_theme:Theme
var original_styles:Dictionary={}
var original_art:Dictionary={}
var skin_blurs:Dictionary={}
var original_theme:Theme
var original_timeline_theme:Theme
const SKIN_BACKDROP=preload("res://assets/ui/glass/backdrop.gdshader")
static func sharp_style(color:Color,selected:bool=false)->StyleBoxFlat:
	var s:=style(color);s.set_corner_radius_all(0);s.border_color=Color(0.8,0.82,0.85,0.35 if selected else 0.14);return s
func _create_visual_theme()->Theme:
	var t:=dark_theme()
	for cls in ["Button","OptionButton","LineEdit","SpinBox","CheckBox","CheckButton"]:
		for state in ["normal","hover","pressed","hover_pressed","read_only","disabled"]:
			var active:bool=state in ["pressed","hover_pressed"]
			t.set_stylebox(state,cls,sharp_style(Color(.23,.25,.27,.84) if active else Color(.10,.11,.12,.68),active))
		t.set_stylebox("focus",cls,StyleBoxEmpty.new())
	for cls in ["PanelContainer","Panel","PopupMenu"]:t.set_stylebox("panel",cls,sharp_style(Color(.035,.04,.05,.78) if cls!="PopupMenu" else Color(.045,.05,.06,.98)))
	t.set_stylebox("slider","HSlider",sharp_style(Color(.10,.11,.12,.85)))
	t.set_stylebox("grabber_area","HSlider",sharp_style(Color(.54,.58,.62,.65)))
	return t
func _add_skin_blur(p:Control)->void:
	var blur:=ColorRect.new();blur.name="AnimatorVisualBlur";blur.mouse_filter=Control.MOUSE_FILTER_IGNORE;blur.show_behind_parent=true
	var mat:=ShaderMaterial.new();mat.shader=SKIN_BACKDROP;mat.set_shader_parameter("corner",0.0);mat.set_shader_parameter("blur_px",12.0);blur.material=mat
	p.add_child(blur,false,Node.INTERNAL_MODE_FRONT);blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.resized.connect(func():mat.set_shader_parameter("dimensions",p.size));mat.set_shader_parameter("dimensions",p.size);skin_blurs[p]=blur
func update_visual_skin()->void:
	if not setup_complete or not is_instance_valid(a.panel) or not is_instance_valid(header):return
	var wanted:bool=a.entered and host.presentation_settings!=null and bool(host.presentation_settings.values.get("experimental_ui",false))
	if not visual_skin_initialized:
		original_theme=theme;original_timeline_theme=a.panel.theme;visual_theme=_create_visual_theme()
		for p in [header,spawn,shelf,inspector,lamp_panel,sky_panel,export_panel,a.panel]:
			original_styles[p]={"panel":p.get_theme_stylebox("panel") if p.has_theme_stylebox_override("panel") else null}
		for b in buttons.values()+[toggle]:
			original_styles[b]={}
			for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:original_styles[b][state]=b.get_theme_stylebox(state) if b.has_theme_stylebox_override(state) else null
			var art:TextureRect=b.get_node_or_null("Artwork")
			if art!=null:original_art[b]=art.texture
		visual_skin_initialized=true
	if wanted==visual_skin_active:return
	visual_skin_active=wanted;theme=visual_theme if wanted else original_theme;a.panel.theme=visual_theme if wanted else original_timeline_theme
	for p in original_styles:
		if not is_instance_valid(p):continue
		for state in original_styles[p]:
			if wanted:
				var selected:bool=state in ["pressed","hover_pressed"]
				var color:=Color(.035,.04,.05,.76) if p is PanelContainer else (Color(.28,.30,.33,.85) if selected else Color(.07,.08,.09,.68))
				p.add_theme_stylebox_override(state,StyleBoxEmpty.new() if state=="focus" else sharp_style(color,selected))
			else:
				var previous=original_styles[p][state]
				if previous==null:p.remove_theme_stylebox_override(state)
				else:p.add_theme_stylebox_override(state,previous)
		if p is PanelContainer:
			if wanted and not skin_blurs.has(p):_add_skin_blur(p)
			if skin_blurs.has(p):skin_blurs[p].visible=wanted and GlassUI.enabled
		else:
			for child in p.get_children(true):
				if child.is_in_group("glass_backdrops"):child.visible=not wanted and GlassUI.enabled
			if original_art.has(p):
				var art:TextureRect=p.get_node("Artwork")
				art.texture=host.drawn_ui.white_art(original_art[p],false) if wanted else original_art[p]
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:toggle.add_theme_color_override(key,Color.WHITE if wanted else UI.INK)
static func style(color:Color)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=color;s.set_corner_radius_all(7);s.set_border_width_all(1);s.border_color=Color("526984");s.content_margin_left=7;s.content_margin_right=7;s.content_margin_top=4;s.content_margin_bottom=4;return s
static func dark_theme()->Theme:
	var t:=Theme.new();t.default_font_size=14
	for cls in ["Button","OptionButton","Label","LineEdit","SpinBox","PopupMenu","CheckBox"]:
		for c in ["font_color","font_hover_color","font_pressed_color","font_selected_color","font_focus_color"]:t.set_color(c,cls,Color("e8f0fa"))
	for cls in ["Button","OptionButton","LineEdit"]:
		for state in ["normal","hover","pressed","hover_pressed","focus","read_only"]:t.set_stylebox(state,cls,style(Color("54769b") if state in ["pressed","hover_pressed"] else Color("253345")))
	t.set_stylebox("panel","PanelContainer",style(Color("303c4d")));t.set_stylebox("panel","PopupMenu",style(Color("303c4d")));return t
func button(parent:Control,label:String,fn:Callable,icon_path:String="")->Button:
	var b:=Button.new();b.text=label;b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size.y=32;parent.add_child(b);b.pressed.connect(fn)
	if not icon_path.is_empty():b.icon=load(icon_path);b.expand_icon=true
	return b
func panel()->PanelContainer:
	var p:=PanelContainer.new();add_child(p);p.mouse_filter=Control.MOUSE_FILTER_STOP;return p
func setup(anim,root:Control)->void:
	if setup_complete:return
	a=anim;host=a.host;hide();root.add_child(self);set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_IGNORE;theme=dark_theme()
	header=panel();var h:=HBoxContainer.new();header.add_child(h)
	button(h,"‹ Menu",func():
		if a.playing:a.stop()
		a.save();host._open_main_menu();host.frontend._switch_tab("Animator"))
	var lab:=Label.new();lab.text="ANIMATOR  /  SCENE";h.add_child(lab)
	scene=OptionButton.new();h.add_child(scene)
	for m in MAPS:
		scene.add_item("Playroom" if m=="Room" else m);scene.set_item_metadata(scene.item_count-1,m)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://maps/"))
	for f in DirAccess.get_files_at("user://maps/"):
		if f.ends_with(".dmap.json"):scene.add_item("Custom: "+f.trim_suffix(".dmap.json"))
	scene.item_selected.connect(change_scene)
	var space:=Control.new();space.size_flags_horizontal=Control.SIZE_EXPAND_FILL;h.add_child(space)
	title_edit=LineEdit.new();title_edit.text=a.project_title;title_edit.custom_minimum_size.x=190;h.add_child(title_edit);title_edit.text_changed.connect(func(v:String):a.project_title=v;a.dirty=true)
	joint_tools=VBoxContainer.new();add_child(joint_tools)
	for label in ["POSE","PHYS","TRAJECTORY"]:
		var cube:=button(joint_tools,label,a.set_joint_tool.bind(label));cube.custom_minimum_size=Vector2(76,47);UI.tool_style(cube)
	button(h,"Sky",toggle_sky);button(h,"▣ Save",a.save);button(h,"MP4",a.start_export);button(h,"Animation",a.animation_menu)
	rail=panel();rail.add_theme_stylebox_override("panel",StyleBoxEmpty.new());var v:=VBoxContainer.new();v.add_theme_constant_override("separation",8);rail.add_child(v);tools=VBoxContainer.new();tools.add_theme_constant_override("separation",8);v.add_child(tools)
	for spec in [["Pose","res://assets/ui/polished/exact_Grab.png"],["Puppeteer","res://assets/ui/editor/tool_puppet.svg"],["Move","res://assets/ui/editor/tool_move.svg"],["Rotate","res://assets/ui/editor/tool_rotate.svg"],["Behavior","res://assets/ui/editor/tool_euphoria.png"],["Dismember","res://assets/ui/editor/tool_knife.svg"],["Camera","res://assets/ui/editor/tool_freecam.svg"],["Lamp","res://assets/ui/editor/tool_lamp.svg"],["Remove","res://assets/ui/editor/tool_delete.svg"]]:
		var slot:=Control.new();slot.mouse_filter=Control.MOUSE_FILTER_IGNORE;slot.custom_minimum_size=Vector2(55,48);tools.add_child(slot);tool_slots[spec[0]]=slot
		var b:=button(slot,"",a.choose_tool.bind(spec[0]));b.tooltip_text=spec[0];b.custom_minimum_size=Vector2.ZERO;b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);b.toggle_mode=true;buttons[spec[0]]=b
		UI.tool_style(b);GlassUI.tool_button(b,"Grab" if spec[0]=="Pose" else spec[0]);b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		var tex:=TextureRect.new();tex.name="Artwork";tex.texture=load(spec[1]);tex.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;tex.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;tex.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(tex);tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);tex.offset_left=5;tex.offset_right=-5;tex.offset_top=5;tex.offset_bottom=-5
	action_toggle=button(self,"▸",func():action_open=not action_open;action_toggle.text="◂" if action_open else "▸";layout());action_toggle.tooltip_text="Drag / Push / Walk keys";action_toggle.custom_minimum_size=Vector2(24,30)
	action_toolbar=panel();var action_rows:=VBoxContainer.new();action_toolbar.add_child(action_rows)
	for spec in [[2,"Grab"],[0,"Push"],[1,"Walk"]]:
		var action_button:=button(action_rows,"",func():pass);action_button.custom_minimum_size=Vector2(48,46);action_button.tooltip_text="Drag key — hold to tune" if spec[1]=="Grab" else str(spec[1])+" key — hold to tune";UI.tool_style(action_button)
		var art:=TextureRect.new();art.texture=load("res://assets/ui/polished/exact_"+str(spec[1])+".png");art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;art.mouse_filter=Control.MOUSE_FILTER_IGNORE;action_button.add_child(art);art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);art.offset_left=6;art.offset_right=-6;art.offset_top=6;art.offset_bottom=-6
		action_button.button_down.connect(a.directed.begin_hold.bind(int(spec[0])));action_button.button_up.connect(a.directed.end_hold)
	var toggle_slot:=Control.new();toggle_slot.custom_minimum_size=Vector2(55,28);toggle_slot.mouse_filter=Control.MOUSE_FILTER_IGNORE;v.add_child(toggle_slot)
	toggle=button(toggle_slot,"−",func():rail_hidden=not rail_hidden;tools.visible=not rail_hidden;toggle.text="+" if rail_hidden else "−";layout());toggle.tooltip_text="Hide / show toolbar";toggle.custom_minimum_size=Vector2.ZERO;toggle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);UI.tool_style(toggle);GlassUI.tool_button(toggle,"Animator collapse");
	for color in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:toggle.add_theme_color_override(color,UI.INK)
	spawn=panel();var row:=HBoxContainer.new();spawn.add_child(row)
	button(row,"Spawnmenu ▲",toggle_shelf);preview_button=button(row,"Shot preview",toggle_camera_preview);preview_button.toggle_mode=true;button(row,"Properties",func():
		if host.drawer.visible and host.drawer_tabs.current_tab==host.tab_index.get("Animator",-1):host.dock_visible=false;host._update_layout()
		else:host._open_named("Animator"));workspace_delete_button=button(row,"Delete key",_delete_workspace_key);workspace_delete_button.disabled=true
	if a.has_method("register_delete_button"):a.register_delete_button(workspace_delete_button)
	else:
		legacy_delete_control=true
		_refresh_legacy_delete_control()
	shelf=panel();var sv:=VBoxContainer.new();shelf.add_child(sv);var catrow:=HBoxContainer.new();sv.add_child(catrow)
	for cat in ["NPCs","Models","Fighters","Guns","Objects","Teams","Geometry"]:
		var tab:=button(catrow,cat,select_spawn_category.bind("Homers" if cat=="NPCs" else cat));tab.toggle_mode=true;tab.custom_minimum_size.y=26;spawn_tabs[cat]=tab
	button(catrow,"×",toggle_shelf)
	shelf_npc=HBoxContainer.new();sv.add_child(shelf_npc)
	for key in host.catalog.NPC_TABS:
		var tab:=button(shelf_npc,host.catalog.NPC_TABS[key],select_spawn_category.bind(key));tab.toggle_mode=true;tab.custom_minimum_size.y=24;npc_tabs[key]=tab
	shelf_settings=HBoxContainer.new();sv.add_child(shelf_settings)
	var scroll:=ScrollContainer.new();scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;sv.add_child(scroll);shelf_items=HBoxContainer.new();scroll.add_child(shelf_items);shelf.hide()
	inspector=panel();var iv:=VBoxContainer.new();inspector.add_child(iv)
	var l:=Label.new();l.text="EUPHORIA BEHAVIORS";iv.add_child(l)
	behavior=OptionButton.new();iv.add_child(behavior);behavior.custom_minimum_size.x=200
	for label_text in a.Directed.NAMES:behavior.add_item(label_text)
	behavior.add_item("Full Euphoria");behavior.add_item("Shot reaction");behavior.add_item("Ledge grab")
	for task in a.TASKS:behavior.add_item(task)
	for task in a.GTA_TASKS:behavior.add_item("GTA: "+task)
	populate_native_behaviors()
	var sl:=Label.new();sl.text="Strength / force";iv.add_child(sl);strength=SpinBox.new();strength.min_value=0;strength.max_value=1000;strength.value=65;iv.add_child(strength)
	var dl:=Label.new();duration_label=dl;dl.text="Duration (s)";iv.add_child(dl);duration=SpinBox.new();duration.min_value=0.05;duration.max_value=120;duration.step=.05;duration.value=2;iv.add_child(duration)
	shot_direction=LineEdit.new();shot_direction.placeholder_text="Direction X,Y,Z";iv.add_child(shot_direction);shot_direction.hide()
	behavior_params=LineEdit.new();behavior_params.placeholder_text="Native parameters: key=value";iv.add_child(behavior_params);behavior_params.hide()
	parameter_picker=OptionButton.new();iv.add_child(parameter_picker);parameter_picker.hide();parameter_picker.item_selected.connect(_parameter_selected)
	var pr:=HBoxContainer.new();iv.add_child(pr)
	parameter_value=LineEdit.new();parameter_value.placeholder_text="Parameter value";parameter_value.size_flags_horizontal=Control.SIZE_EXPAND_FILL;pr.add_child(parameter_value)
	button(pr,"Set",_set_parameter);pr.hide()
	target_label=Label.new();target_label.text="Select a character in the viewport";target_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;iv.add_child(target_label)
	var ledge_button:=button(iv,"Pick ledge target",func():ledge_pending=true;ledge_selected=false;a._note("Select a surface for ledge grab"));ledge_button.hide()
	context_button=button(iv,"Pick target surface",func():context_pending=true;context_selected=false;a._note("Pick a world target"));context_button.hide()
	a.directed.setup(self,iv)
	behavior.item_selected.connect(func(i:int):
		a.directed.quick_mode=false
		ledge_button.visible=behavior.get_item_text(i)=="Ledge grab";ledge_pending=false;ledge_selected=false;context_pending=false;context_selected=false;context_track=""
		_select_behavior(i))
	button(iv,"Add behavior",add_behavior)
	build_lighting();build_export_panel();setup_complete=true;_select_behavior(0);refresh_tools();hide_all()
func _refresh_legacy_delete_control()->void:
	if not is_instance_valid(workspace_delete_button):return
	var compatible:bool=a.has_method("delete_key") and a.has_method("selected_key_index")
	workspace_delete_button.disabled=not compatible or bool(a.get("recording")) or (int(a.call("selected_key_index"))<0 if compatible else true)
	workspace_delete_button.tooltip_text="Delete the selected timeline key" if compatible else "Update the Animator controller to enable key deletion"
func _delete_workspace_key()->void:
	if legacy_delete_control:_refresh_legacy_delete_control()
	if not is_instance_valid(workspace_delete_button) or workspace_delete_button.disabled:return
	if a.has_method("delete_key"):a.call("delete_key")
func populate_native_behaviors()->void:
	if loaded_behaviors or host.runtime==null:return
	loaded_behaviors=true
	var names:Dictionary={}
	for i in range(behavior.item_count):names[behavior.get_item_text(i).to_lower()]=true
	for i in range(host.runtime.behavior_count()):
		var behavior_name:String=host.runtime.behavior_name(i)
		if not behavior_name.is_empty():
			native_catalog[behavior_name]=i
			if not names.has(behavior_name.to_lower()):behavior.add_item(behavior_name);names[behavior_name.to_lower()]=true
func _select_behavior(i:int)->void:
	var behavior_name:String=behavior.get_item_text(i)
	var is_native:bool=native_catalog.has(behavior_name) and behavior_name not in a.Directed.NAMES+["Full Euphoria","Shot reaction","Ledge grab"] and behavior_name not in a.TASKS
	var is_context:bool=behavior_name.begins_with("GTA: ")
	shot_direction.visible=behavior_name=="Shot reaction" or is_context or behavior_name in a.Directed.NAMES
	shot_direction.text=""
	behavior_params.visible=is_native;behavior_params.text=""
	parameter_picker.visible=is_native;parameter_value.get_parent().visible=is_native
	context_button.visible=is_context
	target_label.text="Pick a body part" if behavior_name=="Shot reaction" else "Pick a ledge surface" if behavior_name=="Ledge grab" else "Select a character in the viewport"
	parameter_picker.clear()
	if is_native:
		var m:int=native_catalog[behavior_name]
		for j in range(host.runtime.parameter_count(m)):
			parameter_picker.add_item(host.runtime.parameter_name(m,j),j)
			if host.runtime.parameter_used(m,j)==0:parameter_picker.set_item_disabled(parameter_picker.item_count-1,true)
		for j in range(parameter_picker.item_count):
			if not parameter_picker.is_item_disabled(j):parameter_picker.select(j);_parameter_selected(j);break
	if is_context:target_label.text="Pick world target; direction defaults to camera"
	a.directed.selection_changed()
	inspector.reset_size();layout()
func _parameter_selected(index:int)->void:
	if index<0:return
	var behavior_name:String=behavior.get_item_text(behavior.selected)
	if not native_catalog.has(behavior_name):return
	var m:int=native_catalog[behavior_name];var j:int=parameter_picker.get_item_id(index)
	parameter_value.tooltip_text=str(host.runtime.parameter_doc(m,j))
	var values:PackedFloat32Array=host.runtime.parameter_default(m,j);var words:PackedStringArray=[]
	for val in values:words.append(str(val))
	parameter_value.text=",".join(words)
func _set_parameter()->void:
	if parameter_picker.selected<0 or parameter_picker.is_item_disabled(parameter_picker.selected):return
	var parameter_name:String=parameter_picker.get_item_text(parameter_picker.selected);var value:String=parameter_value.text.strip_edges()
	if value.is_empty() or value.contains(" ") or value.contains("="):a._note("Use a scalar, boolean or comma-separated vector");return
	var tokens:PackedStringArray=behavior_params.text.split(" ",false);var out:PackedStringArray=[]
	for token in tokens:
		if token.get_slice("=",0)!=parameter_name:out.append(token)
	out.append(parameter_name+"="+value);behavior_params.text=" ".join(out)
func pick_context(from:Vector3,dir:Vector3)->bool:
	if not context_pending:return false
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+dir*50))
	if hit.is_empty():a._note("No target hit; pick again");return true
	picked_point=hit.position;picked_dir=dir;context_track=""
	for k in a.bindings:
		if a.bindings[k].get("node")==hit.collider:context_track=k;break
	context_pending=false;context_selected=true;target_label.text="World target selected";return true
func change_scene(i:int)->void:
	var m:String=str(scene.get_item_metadata(i)) if scene.get_item_metadata(i)!=null else scene.get_item_text(i)
	if m==host.stage:return
	if a.recording:return
	if a.playing:a.stop()
	a.save();a.load_saved(m);a._changed();a.save()
func hide_all()->void:hide()
func layout()->void:
	if not setup_complete:return
	visible=a.entered and not host.ui_hidden
	if not visible:return
	populate_native_behaviors()
	var w:float=size.x;var h:float=size.y
	header.position=Vector2(8,8);header.size=Vector2(w-16,43)
	var timeline_top:float=a.panel.position.y
	var rail_h:float=clampf((timeline_top-62-28-8*tool_slots.size())/float(tool_slots.size()),21,48)
	for slot in tool_slots.values():slot.custom_minimum_size=Vector2(55,rail_h)
	action_toggle.position=Vector2(69,62);action_toggle.size=Vector2(24,30);action_toolbar.position=Vector2(98,62);action_toolbar.size=Vector2(55,0);action_toolbar.visible=action_open and not a.recording and not a.preview_camera
	rail.position=Vector2(10,62);rail.reset_size();rail.size=Vector2(55,0)
	spawn.position=Vector2(maxf(80,w*.5-190),timeline_top-45);spawn.size=Vector2(0,36)
	shelf.reset_size();shelf.size=Vector2(w-98,shelf.size.y);shelf.position=Vector2(82,timeline_top-51-shelf.size.y);shelf.visible=shelf_open
	inspector.size=Vector2(225,0);inspector.position=Vector2(w-inspector.size.x-8,62)
	joint_tools.position=Vector2(w-84,62);joint_tools.visible=not a.recording and not a.preview_camera and a.tool_name not in ["Behavior","Lamp"]
	lamp_panel.size=Vector2(225,0);lamp_panel.position=Vector2(w-lamp_panel.size.x-8,62)
	sky_panel.size=Vector2(225,0);sky_panel.position=Vector2(w-sky_panel.size.x-8,62)
	export_panel.size=Vector2(244,0);export_panel.position=Vector2(w-export_panel.size.x-8,maxf(60,a.panel.position.y-export_panel.size.y-8))
	for i in range(scene.item_count):
		if (str(scene.get_item_metadata(i)) if scene.get_item_metadata(i)!=null else scene.get_item_text(i))==host.stage:scene.select(i);break
func edit_rate_changed(old_rate:int)->void:
	if not setup_complete or not is_instance_valid(duration) or not duration_is_frames:return
	var seconds:float=duration.value/old_rate
	duration.max_value=120.0*a.edit_fps
	duration.set_value_no_signal(maxf(1.0,roundf(seconds*a.edit_fps)))
func refresh_tools()->void:
	if not setup_complete:return
	if is_instance_valid(duration) and duration_is_frames!=a.frame_mode:
		var seconds:float=duration.value/a.edit_fps if duration_is_frames else duration.value
		duration_is_frames=a.frame_mode
		duration_label.text="Duration (frames)" if duration_is_frames else "Duration (s)"
		duration.min_value=1.0 if duration_is_frames else 0.05
		duration.max_value=120.0*a.edit_fps if duration_is_frames else 120.0
		duration.step=1.0 if duration_is_frames else 0.05
		duration.set_value_no_signal(maxf(1.0,roundf(seconds*a.edit_fps)) if duration_is_frames else seconds)
	for k in buttons:buttons[k].set_pressed_no_signal(a.freecam_enabled if k=="Camera" else k==a.tool_name)
	inspector.visible=a.tool_name=="Behavior" and not a.directed.quick_mode
	if lamp_panel!=null:lamp_panel.visible=a.tool_name=="Lamp"
	if sky_panel!=null:sky_panel.visible=sky_open
	if a.tool_name in ["Lamp","Behavior"] and sky_open:sky_open=false;sky_panel.hide()
func covers(p:Vector2)->bool:
	if not setup_complete or not visible:return false
	for n in [header,rail,spawn,inspector,shelf,lamp_panel,sky_panel,export_panel,action_toggle,action_toolbar,joint_tools]:
		if n.is_visible_in_tree() and n.get_global_rect().has_point(p):return true
	return false
func pick_behavior(point:Vector3,dir:Vector3)->void:
	if a.directed.begin_pointer(point,dir):return
	if not a.bindings.has(a.target_key) or a.bindings[a.target_key].type!="actor":return
	shot_target_key=a.target_key;picked_point=point;picked_dir=dir;picked_part=a.part;target_label.text="Selected: "+str(a.part_picker.get_item_text(a.part_picker.selected));shot_direction.text="%.4f,%.4f,%.4f"%[dir.x,dir.y,dir.z];a._note("Behavior target selected: "+str(a.part))
func pick_ledge(from:Vector3,dir:Vector3)->bool:
	if not ledge_pending:return false
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+dir*50))
	if hit.is_empty():a._note("No ledge surface hit; pick again");return true
	ledge_pending=false;picked_point=hit.position;picked_dir=hit.normal;ledge_selected=true;target_label.text="Ledge target selected";a._note("Ledge target selected");return true
func add_behavior()->void:
	if not a.bindings.has(a.target_key) or a.bindings[a.target_key]["type"]!="actor":return
	a.physics_duration.value=duration.value/a.edit_fps if a.frame_mode else duration.value
	var chosen:String=behavior.get_item_text(behavior.selected)
	if chosen in a.Directed.NAMES:a.directed.add()
	elif chosen=="Full Euphoria":a._insert("physics","full euphoria")
	elif chosen=="Shot reaction":
		if shot_target_key!=a.target_key or strength.value<=0:a._note("Pick a body part and positive force first");return
		var components:PackedStringArray=shot_direction.text.split(",")
		var direction:Vector3=picked_dir
		if components.size()==3 and components[0].is_valid_float() and components[1].is_valid_float() and components[2].is_valid_float():
			var candidate:=Vector3(components[0].to_float(),components[1].to_float(),components[2].to_float())
			if candidate.is_finite() and candidate.length_squared()>.0001:direction=candidate.normalized()
		var f:PackedFloat32Array=host.runtime.part_frames(a.bindings[a.target_key].id)
		var local:Vector3=host.recovery._q(f,picked_part).inverse()*(a._native(picked_point)-host.recovery._p(f,picked_part))
		a.event_data={"type":"shot","part":picked_part,"point":picked_point,"local_point":local,"direction":direction,"strength":strength.value};a._insert("reaction","full euphoria");a.event_data.clear()
	elif chosen=="Ledge grab":
		if not ledge_selected:a._note("Pick a ledge target first");return
		var v:Vector3=picked_point;var n:Vector3=picked_dir;var tangent:Vector3=n.cross(Vector3.UP).normalized()
		if tangent.length()<0.01:tangent=Vector3.RIGHT
		var p1:Vector3=v-tangent*.4;var p2:Vector3=v+tangent*.4
		var fmt=func(p:Vector3):return "%.4f,%.4f,%.4f"%[p.x,-p.z,p.y]
		a._insert("reaction","full euphoria","grab start=true linegrab=true surfaceGrab=false useLeft=true useRight=true dontLetGo=true instanceIndex=-1 pos1="+fmt.call(p1)+" pos2="+fmt.call(p2)+" pos3="+fmt.call(p1)+" pos4="+fmt.call(p2)+" normalL="+fmt.call(n)+" normalR="+fmt.call(n)+" grabStrength=%.2f reachDistance=1.0 grabDist=1.0"%maxf(1.0,strength.value))
	elif chosen in a.TASKS:a._insert("physics",chosen)
	elif chosen.begins_with("GTA: "):
		var task:String=chosen.trim_prefix("GTA: ")
		if task=="car door":
			if not context_selected or not a.bindings.has(context_track) or a.bindings[context_track].node.get_meta("kind","")!="Taxi":a._note("Pick a taxi door surface first");return
		if task=="sit" and not context_selected:a._note("Pick the required target first");return
		var point:Vector3=picked_point if context_selected else host.cam.global_position
		var direction:Vector3=picked_dir if context_selected else -host.cam.global_basis.z
		var components:=shot_direction.text.split(",")
		if components.size()==3 and components[0].is_valid_float() and components[1].is_valid_float() and components[2].is_valid_float():
			var candidate:=Vector3(components[0].to_float(),components[1].to_float(),components[2].to_float())
			if candidate.is_finite() and candidate.length_squared()>.0001:direction=candidate.normalized()
		var amount:float=minf(duration.value/a.edit_fps if a.frame_mode else duration.value,15.0 if task=="tase" else 10.0)
		a.event_data={"type":"gta","task":task,"point":point,"direction":direction,"index":0,"target_track":context_track if context_selected else "","value":amount};a._insert("reaction","full euphoria");a.event_data.clear()
	else:a._insert("reaction","full euphoria",chosen+" start=true "+behavior_params.text.strip_edges())
func _process(_dt:float)->void:
	if a.directed!=null:a.directed.ui_tick()
	if visible and (not a.trajectory_drag.is_empty() or a.selected_key.get("event",{}).get("type","")=="phys_trajectory"):queue_redraw()
	if not setup_complete or not visible:return
	if legacy_delete_control:_refresh_legacy_delete_control()
	if a.tool_name=="Lamp" and light_selection!=a.target_key:refresh_lamp()
	preview_button.set_pressed_no_signal(a.preview_camera)
	update_export_panel();queue_redraw()
func _draw()->void:
	if setup_complete and visible:
		a.directed.draw_guide(self)
		var path:Array=[]
		if not a.trajectory_drag.is_empty() and not a.trajectory_drag.has("row"):path=[a.trajectory_drag.origin,a.trajectory_drag.tip]
		elif a.selected_key.get("event",{}).get("type","")=="phys_trajectory":path=a.selected_key.event.points
		if path.size()>1 and not a.playing:
			var ratio:Vector2=host.render_image.size/Vector2(host.render_view.size)
			for i in path.size():
				var pt:Vector2=host.render_image.position+host.cam.unproject_position(path[i])*ratio
				draw_circle(pt,5,Color("#69d9bd"))
				if i>0:draw_line(host.render_image.position+host.cam.unproject_position(path[i-1])*ratio,pt,Color("#69d9bd"),2.0,true)
	if not setup_complete or not visible or a.playing or a.preview_camera or a.tool_name not in ["Move","Rotate"] or not a.bindings.has(a.target_key):return
	var b:Dictionary=a.bindings[a.target_key];var p:Vector3
	if b.type=="actor":p=host.agents[b.id].nodes[a.part].global_position
	else:p=b.node.global_position
	gizmo.tool=a.tool_name;gizmo.refresh(host.cam,p,Quaternion.IDENTITY)
	var ratio:Vector2=host.render_image.size/Vector2(host.render_view.size)
	draw_set_transform(host.render_image.position,0,ratio);gizmo.draw(self,ThemeDB.fallback_font);draw_set_transform(Vector2.ZERO)
func try_gizmo(from:Vector3,dir:Vector3)->bool:
	if pick_context(from,dir) or pick_ledge(from,dir):return true
	if a.tool_name not in ["Move","Rotate"] or not a.bindings.has(a.target_key):return false
	var screen:Vector2=host.cam.unproject_position(from+dir*5);var axis:int=gizmo.hit(screen)
	if axis<0:return false
	a.remember();a.dragging=true;a.drag_start=a._capture(a.target_key);a.drag_origin=gizmo.origin;a.drag_point=gizmo.origin;host.drag_depth=maxf(.1,from.distance_to(gizmo.origin));gizmo.begin(host.cam,screen,axis,0,Quaternion.IDENTITY);return true
func drag_gizmo(p:Vector3)->bool:
	if gizmo.active<0:return false
	var screen:Vector2=host.cam.unproject_position(p);var axis:Vector3=Gizmo.AXES[gizmo.active];var move:=Vector3.ZERO;var angle:=0.0
	if a.tool_name=="Move":move=axis*gizmo.linear_delta(host.cam,screen)
	else:
		var q:Quaternion=gizmo.rotate_delta(host.cam,screen,gizmo.start_mouse);angle=q.get_angle();axis=q.get_axis() if angle>.0001 else axis
	if a.drag_start is PackedFloat32Array:a._edit_actor(a.target_key,a.drag_start,move,axis,angle)
	elif a.drag_start is Transform3D:
		var t:Transform3D=a.drag_start;t.origin+=move;t.basis=Basis(axis,angle)*t.basis;a._apply(a.target_key,t)
	return true
func finish_gizmo()->void:gizmo.finish()
func capture_thumbnail()->void:
	if thumbnail_pending:return
	thumbnail_pending=true
	var path:String=a.project_path+".png"
	await RenderingServer.frame_post_draw
	thumbnail_pending=false
	if not is_instance_valid(host.render_view):return
	var img:Image=host.render_view.get_texture().get_image()
	if img!=null and not img.is_empty():
		if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
		img.resize(320,180,Image.INTERPOLATE_LANCZOS);img.save_png(path)

func toggle_shelf()->void:
	shelf_open=not shelf_open;shelf.visible=shelf_open
	if shelf_open:refresh_shelf();layout.call_deferred()
	else:host.catalog.cancel()
func select_spawn_category(category:String)->void:
	spawn_category=category;refresh_shelf();layout.call_deferred()
func refresh_shelf()->void:
	host.catalog.cancel();shelf_drag_items.clear()
	for c in shelf_items.get_children():shelf_items.remove_child(c);c.queue_free()
	for c in shelf_settings.get_children():shelf_settings.remove_child(c);c.queue_free()
	var category:String=spawn_category
	var npc:bool=host.catalog.NPC_TABS.has(category);shelf_npc.visible=npc
	for key in spawn_tabs:spawn_tabs[key].set_pressed_no_signal(key==("NPCs" if npc else category))
	for key in npc_tabs:npc_tabs[key].set_pressed_no_signal(key==category)
	shelf_settings.visible=category in ["AI","NPCs","Fighters","Teams"]
	if category in ["AI","NPCs"]:
		var body_picker:=OptionButton.new();shelf_settings.add_child(body_picker)
		for body_name in host.catalog.BODIES:body_picker.add_item(body_name)
		body_picker.select(host.catalog.BODIES.find(host.catalog.body));body_picker.item_selected.connect(func(i:int):host.catalog.body=host.catalog.BODIES[i];refresh_shelf())
	if category in ["Fighters","Teams"]:
		if category=="Fighters" and host.catalog.team==0:host.catalog.team=1
		var team_picker:=OptionButton.new();shelf_settings.add_child(team_picker)
		for team_name in host.catalog.TEAMS:team_picker.add_item(team_name)
		team_picker.select(host.catalog.team);team_picker.item_selected.connect(func(i:int):host.catalog.team=i;refresh_shelf())
		if category=="Teams":button(shelf_settings,"Assign selected",host.catalog._assign);return
	if category=="Geometry":
		for kind in host.map_maker.SHAPES:
			var icon_path:String="res://assets/ui/editor/"+str(kind).to_lower().replace(" ","_")+".svg"
			if not ResourceLoader.exists(icon_path):icon_path="res://assets/ui/editor/box.svg"
			add_spawn_card(str(kind),{"kind":"geometry","name":kind},load(icon_path))
		return
	host.catalog._category(category)
	if category=="Models":
		var names:Array=["Homer","Fred","Modern Fred","Wilma","Modern Wilma","ALS","Endorphin"]
		for key in host.Pauly.LABELS:names.append("Pauly/"+key)
		for id in host.creator_mods.entries:
			if host.creator_mods.entries[id].type=="character":names.append(id)
		for model_name in names:
			var path:String="res://assets/skins/preview_"+str(model_name).to_lower().replace(" ","_")+".png"
			if host.Pauly.is_pauly(model_name):path=host.Pauly.DIR+str(model_name).trim_prefix("Pauly/")+".png"
			var tex:Texture2D=load(path) if ResourceLoader.exists(path) else host.catalog._cached_model_preview(model_name)
			if tex==null:tex=load("res://assets/ui/editor/homer.svg")
			var label:String="Pauly · "+str(host.Pauly.LABELS[str(model_name).trim_prefix("Pauly/")]) if host.Pauly.is_pauly(model_name) else str(model_name)
			add_spawn_card(label,{"kind":"actor","role":"Homer","body":"Average","model":model_name},tex)
		return
	for item in host.catalog.items:add_spawn_card(item.button.text,item.data.duplicate(true),item.button.icon)
func add_spawn_card(label:String,data:Dictionary,tex:Texture2D)->void:
	var b:=Button.new();shelf_items.add_child(b);b.text=label;b.icon=tex;b.expand_icon=true;b.focus_mode=Control.FOCUS_NONE
	b.custom_minimum_size=Vector2(112,64);b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;b.tooltip_text="Drag into scene: "+label
	shelf_drag_items.append({"button":b,"data":data})
func pick_spawn_item(pos:Vector2)->Dictionary:
	if not shelf.is_visible_in_tree() or a.playing or a.recording:return {}
	for item in shelf_drag_items:
		var b:Button=item.button
		if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(pos) and b.get_parent().get_parent().get_global_rect().has_point(pos):return item.data.duplicate(true)
	return {}
func spawn_completed()->void:
	host.box_cache_count=-1;host._sync_boxes()
	a.undo_stack.clear();a.redo_stack.clear();a._register_all();a._refresh_tracks();a._changed()

func toggle_camera_preview()->void:
	if not a.cameras.has(a.camera_key):preview_button.set_pressed_no_signal(false);a._note("Add a cinematic camera key first");return
	if a.freecam_enabled:a._note("Turn off Freecam to preview the cinematic shot");return
	a.preview_camera=not a.preview_camera;preview_button.set_pressed_no_signal(a.preview_camera)
func field(parent:Control,title:String)->Label:
	var l:=Label.new();l.text=title;parent.add_child(l);return l
func build_lighting()->void:
	lamp_panel=panel();var v:=VBoxContainer.new();lamp_panel.add_child(v)
	field(v,"SCENE LIGHTING")
	button(v,"+ Place lamp",func():a.scene_lighting.add_lamp();refresh_lamp())
	lamp_kind=OptionButton.new();lamp_kind.add_item("Spotlight");lamp_kind.add_item("Directional sun");v.add_child(lamp_kind)
	lamp_color=ColorPickerButton.new();lamp_color.edit_alpha=false;lamp_color.custom_minimum_size.y=30;lamp_color.color=Color("fff1dc");v.add_child(lamp_color)
	var e:=HBoxContainer.new();v.add_child(e);field(e,"Power");lamp_energy=SpinBox.new();lamp_energy.min_value=0;lamp_energy.max_value=12;lamp_energy.step=.1;lamp_energy.value=2;e.add_child(lamp_energy)
	var rr:=HBoxContainer.new();v.add_child(rr);field(rr,"Range");lamp_range=SpinBox.new();lamp_range.min_value=1;lamp_range.max_value=100;lamp_range.value=18;rr.add_child(lamp_range)
	var ar:=HBoxContainer.new();v.add_child(ar);field(ar,"Angle");lamp_angle=SpinBox.new();lamp_angle.min_value=5;lamp_angle.max_value=85;lamp_angle.value=42;ar.add_child(lamp_angle)
	lamp_shadow=CheckBox.new();lamp_shadow.text="Cast shadows";lamp_shadow.button_pressed=true;v.add_child(lamp_shadow)
	var transforms:=HBoxContainer.new();v.add_child(transforms);button(transforms,"Move",func():a.choose_tool("Move"));button(transforms,"Rotate",func():a.choose_tool("Rotate"))
	button(v,"+ Lamp pose key",func():
		if a.lights.has(a.target_key):a.add_pose())
	lamp_kind.item_selected.connect(func(_i:int):apply_lamp());lamp_color.color_changed.connect(func(_c:Color):apply_lamp());lamp_energy.value_changed.connect(func(_f:float):apply_lamp());lamp_range.value_changed.connect(func(_f:float):apply_lamp());lamp_angle.value_changed.connect(func(_f:float):apply_lamp());lamp_shadow.toggled.connect(func(_b:bool):apply_lamp());lamp_panel.hide()
	sky_panel=panel();var sv:=VBoxContainer.new();sky_panel.add_child(sv);field(sv,"SKYBOX COLORS")
	field(sv,"Zenith");sky_top=ColorPickerButton.new();sky_top.edit_alpha=false;sky_top.custom_minimum_size.y=30;sv.add_child(sky_top)
	field(sv,"Horizon");sky_horizon=ColorPickerButton.new();sky_horizon.edit_alpha=false;sky_horizon.custom_minimum_size.y=30;sv.add_child(sky_horizon)
	field(sv,"Ground / lower sky");sky_bottom=ColorPickerButton.new();sky_bottom.edit_alpha=false;sky_bottom.custom_minimum_size.y=30;sv.add_child(sky_bottom)
	for picker in [sky_top,sky_horizon,sky_bottom]:picker.color_changed.connect(func(_c:Color):apply_sky_colors())
	button(sv,"Reset to map sky",func():a.scene_lighting.set_sky({});a.dirty=true;a.save_pending=true;refresh_sky())
	button(sv,"Close",toggle_sky);sky_panel.hide();refresh_sky()
func refresh_lamp()->void:
	light_selection=a.target_key
	if not a.lights.has(light_selection):return
	var d:Dictionary=a.scene_lighting.properties(light_selection)
	lamp_kind.select(1 if d.directional else 0);lamp_color.color=d.color;lamp_energy.set_value_no_signal(d.energy);lamp_range.set_value_no_signal(d.range);lamp_angle.set_value_no_signal(d.angle);lamp_shadow.set_pressed_no_signal(d.shadows)
func apply_lamp()->void:
	if a.recording or a.playing or not a.lights.has(a.target_key):return
	a.scene_lighting.configure(a.target_key,{"directional":lamp_kind.selected==1,"color":lamp_color.color,"energy":lamp_energy.value,"range":lamp_range.value,"angle":lamp_angle.value,"shadows":lamp_shadow.button_pressed});a.dirty=true;a.save_pending=true;a.save_delay=.5
func refresh_sky()->void:
	var d:Dictionary=a.scene_lighting.sky_settings
	sky_top.color=d.get("top",Color("86add7"));sky_horizon.color=d.get("horizon",Color("dce8f7"));sky_bottom.color=d.get("bottom",Color("738497"))
func toggle_sky()->void:
	sky_open=not sky_open
	if sky_open:
		if a.tool_name in ["Lamp","Behavior"]:a.choose_tool("Pose");sky_open=true
		refresh_sky()
	sky_panel.visible=sky_open
func apply_sky_colors()->void:
	if a.recording:return
	a.scene_lighting.set_sky({"top":sky_top.color,"horizon":sky_horizon.color,"bottom":sky_bottom.color});a.dirty=true;a.save_pending=true;a.save_delay=.5

func build_export_panel()->void:
	export_panel=panel();export_panel.z_index=5
	var v:=VBoxContainer.new();export_panel.add_child(v)
	export_title=Label.new();export_title.text="Rendering animation";v.add_child(export_title)
	export_progress=ProgressBar.new();export_progress.max_value=100;export_progress.custom_minimum_size.y=18;v.add_child(export_progress)
	export_detail=Label.new();export_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;export_detail.custom_minimum_size.x=225;export_detail.add_theme_font_size_override("font_size",11);v.add_child(export_detail)
	var row:=HBoxContainer.new();v.add_child(row)
	export_cancel=button(row,"Cancel",a.cancel_export)
	export_save=button(row,"Save to device",a.publish_video.bind(false))
	export_share=button(row,"Share" if OS.get_name()=="Android" else "Open",a.publish_video.bind(true))
	export_close=button(row,"×",func():a.export_result="";export_panel.hide())
	export_panel.hide()
func update_export_panel()->void:
	if export_panel==null:return
	export_panel.visible=not a.export_result.is_empty()
	if not export_panel.visible:return
	var busy:bool=a.recording;var saved:bool=a.export_result=="saved"
	export_title.text="Rendering animation" if busy else ("MP4 exported" if saved else ("Export canceled" if a.export_result=="canceled" else "Export failed"))
	export_progress.value=100.0*a.record_frame/maxi(1,a.record_count)
	export_progress.visible=busy or saved
	export_detail.text=("Frame %d / %d · %d FPS"%[a.record_frame,a.record_count,a.record_fps]) if busy else (a.record_path.get_file()+(" · saved to Movies" if not a.export_gallery_uri.is_empty() else "") if saved else a.export_error)
	export_cancel.visible=busy;export_save.visible=saved;export_share.visible=saved;export_close.visible=not busy
	export_panel.reset_size();export_panel.position=Vector2(size.x-export_panel.size.x-8,maxf(60,a.panel.position.y-export_panel.size.y-8))


func trajectory_settings(row:Dictionary)->void:
	if is_instance_valid(trajectory_panel):trajectory_panel.queue_free()
	trajectory_panel=PopupPanel.new();add_child(trajectory_panel)
	var v:=VBoxContainer.new();trajectory_panel.add_child(v)
	var ev:Dictionary=row.event
	for spec in [["Sections",1.0,20.0,1.0,float(ev.points.size()-1)],["Speed",.1,4.0,.1,float(ev.speed)],["Force",1.0,2000.0,10.0,float(ev.force)]]:
		var h:=HBoxContainer.new();v.add_child(h);var lab:=Label.new();lab.text=spec[0];h.add_child(lab)
		var sp:=SpinBox.new();sp.min_value=spec[1];sp.max_value=spec[2];sp.step=spec[3];sp.value=spec[4];h.add_child(sp)
		var key:String=spec[0]
		sp.value_changed.connect(func(value:float):
			a.remember()
			if key=="Sections":
				var old:Array=ev.points.duplicate();var points:Array=[]
				for i in range(roundi(value)+1):
					var t:float=float(i)/value*(old.size()-1);var j:int=mini(floori(t),old.size()-2)
					points.append(Vector3(old[j]).lerp(old[j+1],t-j))
				ev.points=points
			elif key=="Speed":ev.speed=value
			else:ev.force=value
			a._changed(float(row.t)))
	button(v,"Done",trajectory_panel.hide)
	trajectory_panel.popup_centered(Vector2i(250,180))
