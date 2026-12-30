extends Control
## Separate viewport: no gameplay camera/input or editor state is mutated.
const Mods=preload("res://scripts/creator_mods.gd")
const Author=preload("res://scripts/creator_authoring.gd")
const Binding=preload("res://scripts/physical_binding.gd")
const Gizmo=preload("res://scripts/creator_transform_gizmo.gd")
const Advanced=preload("res://scripts/advanced_mesh_tools.gd")
var edit_history:Array=[]
var edit_redo:Array=[]
var edit_scale:=Vector3.ONE
var edit_move:=Vector3.ZERO
var edit_rotation:=Vector3.ZERO
var sculpt_strength:=0.015
var sculpt_brush:="Inflate"
var edit_dirty:=false
const Paint=preload("res://scripts/creator_surface_paint.gd")
var binding_gizmo=Gizmo.new()
var paint=Paint.new()
var binding_toolbar: VBoxContainer
var binding_buttons: Dictionary={}
var brush_cursor:=Vector2.INF
var show_vertex_dots:bool=false
var show_painted_surface:bool=true
var binding_rotation_ready:bool=false
var test_bound:Dictionary={}
var collision_report:Dictionary={}
var live_collision_overlay:bool=false
var test_fit:Dictionary={}
var test_preset:String="Average"
var mesh_selection:Dictionary={}
var mesh_surface:int=0
var brush_radius:float=24.0
var last_brush_ms:int=-100
var brush_enabled:bool=true
var brush_erase:bool=false
var brush_through:bool=false
var assignment_strength:float=1.0
var pose_twists:Array=[]
var pose_rotation_override:Array=[]
var ghost_reference:Node3D
var ghost_fitted:Node3D
var ghost_alpha:float=0.28
var show_reference:bool=false
var show_fitted:bool=false
var show_joints:bool=true
var show_bones:bool=true
var test_idle_bind:Dictionary={}
var test_player_idle=Mods.IdleDriver.new()
var test_player_state:Dictionary={}
var test_player_rig:Array=[]
var test_idle_time:float=0.0
var test_idle_owned:bool=false
var test_quality_label:Label
var test_quality_clock:float=0.0
var host
var mods
var kind:String="character"
var data:Dictionary={}
var bytes:=PackedByteArray()
var draft:Dictionary={}
var mode:String="Rig"
var selected:int=0
var yaw:float=0.0
var pitch:float=0.12
var distance:float=3.5
var focus:=Vector3(0,0.85,0)
var viewport:SubViewport
var surface:SubViewportContainer
var stage:Node3D
var camera:Camera3D
var model:MeshInstance3D
var grid_node:MeshInstance3D
var overlay:Control
var list:ItemList
var details:VBoxContainer
var status:Label
var name_field:LineEdit
var picker:FileDialog
var source_importer:RefCounted
var source_dialog:ConfirmationDialog
var source_model_picker:OptionButton
var source_variations:VBoxContainer
var source_groups:Array[OptionButton]=[]
var source_skin:OptionButton
var touch:Dictionary={}
var drag_kind:String=""
var previous:=Vector2.ZERO
var previous_pinch:float=0.0
var mirror:bool=false
var history:Array=[]
var show_mesh:bool=true
var pose_points:Array=[]
var pose_skeleton:Skeleton3D
var test_body:RigidBody3D
var test_runtime
var test_id:int=-1
var test_secondary:Dictionary={}
var test_bind:Array[Quaternion]=[]
var saved_running:bool=true
var saved_mouse:int=0
var last_import_path:String=""
var editing_id:String=""
var catalog_dialog:AcceptDialog
var catalog_list:ItemList
var catalog_edit_button:Button
var catalog_remove_button:Button
var catalog_confirm:ConfirmationDialog

func open(studio,registry,type:String)->void:
	host=studio;mods=registry;kind=type;mode="Rig" if kind=="character" else "Collision"
	saved_running=host.running;saved_mouse=Input.mouse_mode;host.running=false;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	host.add_child(self);set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_STOP
	var layer:=CanvasLayer.new();layer.layer=120;add_child(layer)
	var root:=PanelContainer.new();layer.add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=StyleBoxFlat.new();panel.bg_color=Color("202731");root.add_theme_stylebox_override("panel",panel)
	var theme_dark:=Theme.new();theme_dark.default_font_size=14
	for cls in ["Button","LineEdit","OptionButton","Label","CheckBox","ItemList","SpinBox"]:
		theme_dark.set_color("font_color",cls,Color("e1e8f0"));theme_dark.set_color("font_hover_color",cls,Color.WHITE);theme_dark.set_color("font_pressed_color",cls,Color("bde7ff"))
	root.theme=theme_dark
	var layout:=VBoxContainer.new();root.add_child(layout)
	var bar:=HBoxContainer.new();layout.add_child(bar)
	var title:=Label.new();title.text="PHORIA / "+("CHARACTER STUDIO" if kind=="character" else "OBJECT STUDIO");title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bar.add_child(title)
	_button(bar,"Import Model",_choose_model);_button(bar,"Import Mod",_choose_mod);_button(bar,"Shader Style import",_choose_shader_style);_button(bar,"Catalog",show_catalog);_button(bar,"Close",close)
	var tab_scroll:=ScrollContainer.new();tab_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;layout.add_child(tab_scroll)
	var tabs:=HBoxContainer.new();tab_scroll.add_child(tabs)
	for tab in (["Rig","Mesh Rig","Advanced Editor","Body Binding","Pose","Idle","Auto Rig","Simulate","Export Mod"] if kind=="character" else ["Collision","Properties","Advanced Editor","Simulate","Export Mod"]):_button(tabs,tab,_set_mode.bind(tab))
	var body:=HBoxContainer.new();body.size_flags_vertical=Control.SIZE_EXPAND_FILL;layout.add_child(body)
	var left:=VBoxContainer.new();left.custom_minimum_size.x=126;body.add_child(left)
	var lbl:=Label.new();lbl.text="HIERARCHY" if kind=="character" else "COLLIDERS";left.add_child(lbl)
	binding_toolbar=VBoxContainer.new();left.add_child(binding_toolbar)
	var tools_label:=Label.new();tools_label.text="TRANSFORM";binding_toolbar.add_child(tools_label)
	var group:=ButtonGroup.new()
	for tool in ["Move","Rotate","Resize"]:
		var b:Button=_button(binding_toolbar,tool,_binding_tool.bind(tool))
		b.toggle_mode=true;b.button_group=group;b.button_pressed=tool==binding_gizmo.tool;binding_buttons[tool]=b
	binding_toolbar.hide()
	binding_rotation_ready=host.runtime!=null and host.runtime.has_method("binding_rotation_support")
	binding_buttons["Rotate"].disabled=not binding_rotation_ready
	binding_buttons["Rotate"].tooltip_text="Rotate native collider on local X/Y/Z" if binding_rotation_ready else "Requires matching native rotation SDK and bridge"
	list=ItemList.new();list.size_flags_vertical=Control.SIZE_EXPAND_FILL;left.add_child(list);list.item_selected.connect(_select)
	var middle:=VBoxContainer.new();middle.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_child(middle)
	var views:=HBoxContainer.new();middle.add_child(views)
	for item in ["Front","Back","Left","Right","Top","Bottom","3D"]:_button(views,item,_view.bind(item))
	var frame:=Control.new();frame.size_flags_vertical=Control.SIZE_EXPAND_FILL;middle.add_child(frame)
	surface=SubViewportContainer.new();surface.stretch=true;surface.mouse_filter=Control.MOUSE_FILTER_IGNORE;frame.add_child(surface);surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport=SubViewport.new();viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;viewport.msaa_3d=Viewport.MSAA_DISABLED;surface.add_child(viewport)
	stage=Node3D.new();viewport.add_child(stage)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("151b23");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("bdc9e1");env.environment.ambient_light_energy=0.65;stage.add_child(env)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-45,-40,0);light.light_energy=1.15;stage.add_child(light)
	camera=Camera3D.new();camera.current=true;camera.fov=45;stage.add_child(camera)
	var grid:=ImmediateMesh.new();var gm:=StandardMaterial3D.new();gm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;gm.albedo_color=Color("43515f")
	grid.surface_begin(Mesh.PRIMITIVE_LINES,gm)
	for i in range(-20,21):
		var x:float=i*0.25;grid.surface_add_vertex(Vector3(x,0,-5));grid.surface_add_vertex(Vector3(x,0,5));grid.surface_add_vertex(Vector3(-5,0,x));grid.surface_add_vertex(Vector3(5,0,x))
	grid.surface_end();grid_node=MeshInstance3D.new();grid_node.mesh=grid;stage.add_child(grid_node)
	model=MeshInstance3D.new();model.add_to_group("phoria_mod_visual");stage.add_child(model);paint.setup(stage)
	ghost_reference=Node3D.new();stage.add_child(ghost_reference);ghost_fitted=Node3D.new();stage.add_child(ghost_fitted)
	overlay=Control.new();frame.add_child(overlay);overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);overlay.mouse_filter=Control.MOUSE_FILTER_STOP;overlay.draw.connect(_draw_overlay);overlay.gui_input.connect(_viewport_input);overlay.resized.connect(_viewport_resized)
	overlay.mouse_exited.connect(func():brush_cursor=Vector2.INF;overlay.queue_redraw())
	var scroll:=ScrollContainer.new();scroll.custom_minimum_size.x=185;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;body.add_child(scroll)
	details=VBoxContainer.new();details.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(details)
	status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;status.text=("Import a self-contained GLB or VRM." if kind=="character" else "Import a self-contained GLB.")+" Drag joints or collision corners; drag empty space to orbit. Middle drag / two fingers to pan.";layout.add_child(status)
	picker=FileDialog.new();picker.use_native_dialog=true;picker.access=FileDialog.ACCESS_FILESYSTEM;layer.add_child(picker);picker.file_selected.connect(_file_selected)
	_setup_catalog(layer)
	_refresh();_camera()
func _button(parent:Control,title:String,action:Callable)->Button:
	var b:=Button.new();b.text=title;b.custom_minimum_size.y=32;b.pressed.connect(action);parent.add_child(b);return b
func _text(s:String)->void:status.text=s
func _setup_catalog(layer:CanvasLayer)->void:
	catalog_dialog=AcceptDialog.new();catalog_dialog.title="Saved "+("models" if kind=="character" else "objects");catalog_dialog.ok_button_text="Close";layer.add_child(catalog_dialog)
	var content:=VBoxContainer.new();content.custom_minimum_size=Vector2(280,160);catalog_dialog.add_child(content)
	var hint:=Label.new();hint.text="Select a saved import to edit or remove.";hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;content.add_child(hint)
	catalog_list=ItemList.new();catalog_list.size_flags_vertical=Control.SIZE_EXPAND_FILL;catalog_list.custom_minimum_size.y=100;content.add_child(catalog_list)
	catalog_list.item_selected.connect(func(_index):_catalog_selection())
	catalog_list.item_activated.connect(func(_index):_catalog_edit())
	var actions:=HBoxContainer.new();content.add_child(actions)
	catalog_edit_button=_button(actions,"Edit selected",_catalog_edit)
	catalog_remove_button=_button(actions,"Remove selected",_catalog_remove)
	catalog_confirm=ConfirmationDialog.new();layer.add_child(catalog_confirm)
func show_catalog()->void:
	catalog_list.clear()
	var keys:Array=mods.entries.keys();keys.sort_custom(func(a,b):return str(mods.entries[a].name).naturalnocasecmp_to(str(mods.entries[b].name))<0)
	for id in keys:
		var d:Dictionary=mods.entries[id]
		if d.type!=kind:continue
		var index:int=catalog_list.add_item(str(d.name));catalog_list.set_item_metadata(index,id);catalog_list.set_item_tooltip(index,str(d.name)+" / "+id)
		if id==draft.get("id",host.selected_model):catalog_list.select(index)
	if catalog_list.get_selected_items().is_empty() and catalog_list.item_count>0:catalog_list.select(0)
	_catalog_selection();catalog_dialog.popup_centered_ratio(.75)
func _catalog_id()->String:
	var selection:=catalog_list.get_selected_items()
	return str(catalog_list.get_item_metadata(selection[0])) if not selection.is_empty() else ""
func _catalog_selection()->void:
	var available:bool=mods.entries.has(_catalog_id());catalog_edit_button.disabled=not available;catalog_remove_button.disabled=not available
func _draft_dirty()->bool:
	return not draft.is_empty() and (not mods.entries.has(draft.id) or mods.entries[draft.id]!=draft)
func _catalog_edit()->void:
	var id:=_catalog_id()
	if not mods.entries.has(id):return
	if not _draft_dirty():_open_catalog_entry(id);return
	catalog_dialog.hide()
	catalog_confirm.title="Discard unsaved changes?";catalog_confirm.dialog_text="Opening a saved model replaces the current unsaved draft. Save it first if you want to keep your changes."
	catalog_confirm.ok_button_text="Discard and edit"
	_confirm_catalog(_open_catalog_entry.bind(id))
func _catalog_remove()->void:
	var id:=_catalog_id()
	if not mods.entries.has(id):return
	catalog_dialog.hide();catalog_confirm.title="Remove saved model?"
	catalog_confirm.dialog_text="Remove "+str(mods.entries[id].name)+" from the catalog? Existing actors and exported mods stay unchanged. A recovery copy is kept locally."
	if draft.get("id","")==id and _draft_dirty():catalog_confirm.dialog_text+=" Unsaved edits to this model will be discarded."
	catalog_confirm.ok_button_text="Remove"
	_confirm_catalog(_remove_catalog_entry.bind(id))
func _confirm_catalog(action:Callable)->void:
	# Disconnect any canceled action before installing the next one.
	for connection in catalog_confirm.confirmed.get_connections():catalog_confirm.confirmed.disconnect(connection.callable)
	catalog_confirm.confirmed.connect(func():
		catalog_confirm.hide()
		action.call_deferred(),CONNECT_ONE_SHOT);catalog_confirm.popup_centered()
func _open_catalog_entry(id:String)->bool:
	if not mods.entries.has(id) or mods.entries[id].type!=kind:_text("Saved model unavailable");return false
	var d:Dictionary=mods.entries[id].duplicate(true)
	var buf:=FileAccess.get_file_as_bytes(Mods.ROOT+"/"+id+"/model.glb")
	var v:int=int(d.get("rig_mapping_version",0))
	var imported:Dictionary=mods.load_model(buf,kind,v>=3,v>=4,v>=5,v>=6,v>=7,v>=8)
	if imported.is_empty():_text(mods.error);return false
	if kind=="character" and not Author.weights_match(d,imported):_text("Saved mesh assignments do not match model");return false
	# Do not auto-rig on reopen: retain authored joints, skin overrides, idle and collisions.
	_stop_test();binding_gizmo.finish();collision_report={};data=imported;bytes=buf;draft=d;editing_id=id
	paint.reset();history.clear();pose_points.clear();pose_twists.clear();pose_rotation_override.clear();mesh_selection.clear();mesh_surface=0;selected=0;touch.clear();drag_kind=""
	_clear_ghost(ghost_fitted);show_fitted=false;_reference_ghost()
	var bounds:AABB=data.bounds
	focus=Vector3.UP*.85 if kind=="character" else bounds.get_center();distance=3.5 if kind=="character" else maxf(2.0,bounds.size.length()*2.5)
	grid_node.position.y=0.0 if kind=="character" else bounds.position.y
	model.mesh=mods.make_mesh(data);mode="Rig" if kind=="character" else "Collision"
	catalog_dialog.hide();_update_visibility();_refresh();_camera();_text("Editing saved "+d.name+". Save changes to update the same catalog entry.");return true
func _remove_catalog_entry(id:String)->bool:
	if not mods.remove_mod(id):_text(mods.error);return false
	if host.selected_model==id:host.select_character_model("Homer")
	if draft.get("id","")==id:
		_stop_test();binding_gizmo.finish();draft={};editing_id="";data={};bytes=PackedByteArray();history.clear();pose_points.clear();pose_twists.clear();pose_rotation_override.clear();mesh_selection.clear();paint.reset();touch.clear();drag_kind="";selected=0
		_clear_ghost(ghost_fitted);_clear_ghost(ghost_reference);model.mesh=null;collision_report={};show_fitted=false;mode="Rig" if kind=="character" else "Collision";_refresh();overlay.queue_redraw()
	_text("Removed from catalog. Recovery copy: user://phoria_mod_trash");show_catalog();return true

func _choose_model()->void:
	picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE;picker.filters=PackedStringArray(["*.glb,*.vrm ; Embedded humanoid","*.mdl,*.gma,*.zip ; Source / GMod model"] if kind=="character" else ["*.glb ; Embedded 3D model","*.mdl,*.gma,*.zip ; Source / GMod model"]);picker.title="Import model";picker.set_meta("purpose","model");picker.popup_centered_ratio(0.85)
func _choose_mod()->void:
	picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE;picker.filters=PackedStringArray(["*.phoriamod ; Phoria mod"]);picker.title="Import mod";picker.set_meta("purpose","mod");picker.popup_centered_ratio(0.85)
func _choose_shader_style()->void:
	picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE;picker.filters=PackedStringArray(["*.phoriastyle ; Shader style package","*.gdshader ; Godot shader"]);picker.title="Shader Style import";picker.set_meta("purpose","shader_style");picker.popup_centered_ratio(0.85)
func _choose_export()->void:
	if not _save():return
	picker.file_mode=FileDialog.FILE_MODE_SAVE_FILE;picker.filters=PackedStringArray(["*.phoriamod ; Phoria mod"]);picker.current_file=draft.id+".phoriamod";picker.title="Export mod";picker.set_meta("purpose","export");picker.popup_centered_ratio(0.85)
func _file_selected(path:String)->void:
	match str(picker.get_meta("purpose","model")):
		"model":
			if path.get_extension().to_lower() in ["mdl","gma","zip"]:
				_open_source_model(path);return
			var input_file:=FileAccess.open(path,FileAccess.READ)
			if input_file==null or input_file.get_length()>Mods.MAX_BYTES:_text("Cannot open model or file exceeds 32 MB");return
			input_file.close()
			load_bytes(FileAccess.get_file_as_bytes(path),path.get_file().get_basename())
		"mod":
			var id:String=mods.import_mod(path)
			if id.is_empty():_text(mods.error);return
			if mods.entries[id].type!=kind:_text("Mod installed in its matching catalog. Close this studio to spawn it.");return
			if _open_catalog_entry(id):_text("Mod imported and ready to edit")
		"shader_style":
			var styles=host.presentation_settings.shader_styles
			if styles.import_style(path):_text("Shader style imported. Select it in Graphics > Style.")
			else:_text(styles.error)
		"glb":_text("GLB exported: "+path if Advanced.export_mesh(mods.make_mesh(data),path)==OK else "GLB export failed")
		"export":_text("Mod exported: "+path if mods.export_mod(draft.id,path) else mods.error)
func _open_source_model(path:String)->void:
	source_importer=preload("res://scripts/source_model_import.gd").new()
	if not source_importer.open_file(path):_text(source_importer.error);return
	if is_instance_valid(source_dialog):source_dialog.queue_free()
	source_dialog=ConfirmationDialog.new();source_dialog.title="Source model import";add_child(source_dialog)
	var layout:=VBoxContainer.new();source_dialog.add_child(layout)
	var label:=Label.new();label.text="Model";layout.add_child(label)
	source_model_picker=OptionButton.new();source_model_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL;layout.add_child(source_model_picker)
	for path_name in source_importer.models:source_model_picker.add_item(path_name)
	var scroll:=ScrollContainer.new();scroll.custom_minimum_size=Vector2(420,240);layout.add_child(scroll)
	source_variations=VBoxContainer.new();source_variations.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(source_variations)
	source_model_picker.item_selected.connect(_source_options)
	source_dialog.confirmed.connect(_source_convert)
	source_dialog.canceled.connect(func():source_importer=null)
	_source_options(0);source_dialog.popup_centered()
func _source_options(index:int)->void:
	for child in source_variations.get_children():source_variations.remove_child(child);child.queue_free()
	source_groups.clear();source_skin=null
	var meta:Dictionary=source_importer.metadata(source_importer.models[index])
	source_dialog.get_ok_button().disabled=meta.is_empty()
	if meta.is_empty():
		var error_label:=Label.new();error_label.text=source_importer.error;source_variations.add_child(error_label);return
	for group in meta.bodygroups:
		var row:=HBoxContainer.new();source_variations.add_child(row)
		var label:=Label.new();label.text=group.name;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(label)
		var option:=OptionButton.new();row.add_child(option);source_groups.append(option)
		for choice in group.choices:option.add_item(str(choice) if not str(choice).is_empty() else "Hidden")
	var row:=HBoxContainer.new();source_variations.add_child(row)
	var label:=Label.new();label.text="Skin";label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(label)
	source_skin=OptionButton.new();row.add_child(source_skin)
	for i in int(meta.skins):source_skin.add_item(str(i))
func _source_convert()->void:
	if source_importer==null or source_skin==null:return
	var choices:Array=[]
	for group in source_groups:choices.append(group.selected)
	var path:String=source_importer.models[source_model_picker.selected]
	var result:Dictionary=source_importer.convert(path,choices,source_skin.selected)
	var failure:String=source_importer.error
	source_importer=null
	if result.is_empty():_text(failure);return
	if load_bytes(result.glb,path.get_file().get_basename()):
		_text("Source model imported and fitted. "+" ".join(result.warnings))
func load_bytes(buf:PackedByteArray,display_name:String,extended:bool=true,compat:bool=true,advanced:bool=true,surface_anatomy:bool=true)->bool:
	_stop_test();var imported:Dictionary=mods.load_model(buf,kind,extended,compat,advanced,surface_anatomy)
	if imported.is_empty():_text(mods.error);return false
	edit_history.clear();edit_redo.clear();edit_dirty=false;editing_id="";collision_report={};data=imported;bytes=buf;paint.reset();history.clear();pose_points.clear();pose_twists.clear();mesh_selection.clear();mesh_surface=0;selected=0
	_clear_ghost(ghost_fitted);show_fitted=false;_reference_ghost()
	draft={"id":"mod_"+str(Time.get_ticks_usec())+"_"+str(randi()),"version":1,"type":kind,"name":display_name.substr(0,60)}
	var bounds:AABB=data.bounds
	if kind=="character":
		if extended:
			draft.rig_mapping_version=8 if data.get("universal_rig",false) else 6 if data.get("surface_anatomy",false) else (5 if not Mods.Intelligence.Arch.landmarks(data.hints).is_empty() else (4 if compat else 3))
			draft.semantic_rig=Mods.Intelligence.Arch.landmarks(data.hints).is_empty() and Mods.Intelligence.use_semantic(data.hints) and (not compat or Mods.Intelligence.compatibility_profile(data.hints).is_empty())
		_fit_intelligent();draft.weight=77.0;focus=Vector3(0,bounds.get_center().y,0);distance=maxf(3.5,bounds.size.y*2.0)
	else:
		draft.boxes=[{"center":Mods.arr(bounds.get_center()),"size":Mods.arr(bounds.size.max(Vector3.ONE*0.02))}];draft.mass=12.0;draft.friction=0.8;draft.bounce=0.1;focus=bounds.get_center();distance=maxf(2.0,bounds.size.length()*2.5)
	grid_node.position.y=bounds.position.y if kind=="object" else 0.0
	model.mesh=mods.make_mesh(data);mode="Rig" if kind=="character" else "Collision";_update_visibility();_refresh();_camera();_text("Model imported. Edit the handles, then save or export the mod.");return true
func _set_mode(tab:String)->void:
	_stop_test();binding_gizmo.finish();mode=tab;brush_cursor=Vector2.INF
	paint.invalidate_view()
	if kind=="character" and not draft.is_empty() and mode in ["Pose","Idle"]:
		_build_pose()
		if mode=="Idle" and draft.get("idle",{}).has("a"):_load_idle("a")
	_update_visibility()
	if mode=="Body Binding" and not draft.is_empty() and Binding.enabled(draft):_fit_ghost()
	_refresh();overlay.queue_redraw()
func _refresh()->void:
	if is_instance_valid(binding_toolbar):binding_toolbar.visible=kind=="character" and mode=="Body Binding" and Binding.enabled(draft) and not Binding.can_auto_fit(draft)
	_refresh_paint()
	list.clear()
	for child in details.get_children():details.remove_child(child);child.queue_free()
	var heading:=Label.new();heading.text=mode.to_upper();details.add_child(heading)
	if mode=="Advanced Editor":_advanced_panel();return
	if draft.is_empty():_button(details,"Import model",_choose_model);_button(details,"Open saved model",show_catalog);return
	name_field=LineEdit.new();name_field.text=draft.name;name_field.max_length=60;name_field.text_changed.connect(func(s):draft.name=s);details.add_child(name_field)
	if kind=="character":
		for name in Mods.NAMES:list.add_item(name)
	else:
		for i in range(draft.boxes.size()):list.add_item("Box %d"%(i+1))
	selected=clampi(selected,0,list.item_count-1);list.select(selected)
	if mode=="Export Mod":
		_button(details,"Save changes" if editing_id==draft.get("id","") else "Save to catalog",_save);_button(details,"Export .phoriamod",_choose_export);_button(details,"Import .phoriamod",_choose_mod)
	elif mode=="Body Binding" and kind=="character":
		_body_binding_tools()
	elif mode=="Mesh Rig" and kind=="character":
		_mesh_tools()
	elif mode=="Idle" and kind=="character":
		_idle_tools()
	elif mode=="Auto Rig":
		_toggle("V3.6 learned anatomy (experimental)",draft.get("region_fit",false),_region_fit_toggle);_button(details,"Detect / fit skeleton",_auto_rig);_number("Body mass (kg)",float(draft.get("weight",77)),30,300,_property.bind("weight"));_button(details,"Preview skin weights",_set_mode.bind("Pose"));_button(details,"Audit deformation",_rig_quality);_button(details,"Fit and inspect collisions",_set_mode.bind("Body Binding"));_note("V8 reads VRM assignments, Japanese bone names and limb hierarchy. Uncertain joints need review. Existing saved models change only when re-rigged.")
		for report in data.get("mapping_report",[]):_note("Source mapping: %d named, %d inferred; %d required joints need review." % [report.named,report.inferred.size(),report.missing.size()])
	elif mode=="Simulate":
		_button(details,"Start simulation",_start_test);_button(details,"Push / impulse",_push_test);_button(details,"Reset test",_stop_test);if kind=="character":_toggle("Live fitted collisions",live_collision_overlay,_live_collision_toggle)
		_note("Native Euphoria test for characters; isolated Godot physics for objects.")
		if kind=="character":
			test_quality_label=Label.new();test_quality_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;test_quality_label.text="Preview stopped.";details.add_child(test_quality_label)
	elif kind=="character":
		var check:=CheckBox.new();check.text="Mirror X";check.button_pressed=mirror;check.toggled.connect(func(on):mirror=on);details.add_child(check)
		var p:Vector3=Mods.v((pose_points if _posing() else draft.bones)[selected])
		for i in range(3):_number(["X","Y","Z"][i],p[i],-8,8,_set_axis.bind(i))
		_button(details,"Undo",_undo);_button(details,"Reset pose" if mode=="Pose" else "Auto fit",_reset_pose if mode=="Pose" else _auto_rig)
		_note("Drag a joint in any view. Pose mode moves its descendants and previews skinning.")
	elif mode=="Properties":
		for spec in [["mass",0.1,500.0],["friction",0.0,1.0],["bounce",0.0,1.0]]:_number(str(spec[0]),float(draft[spec[0]]),float(spec[1]),float(spec[2]),_property.bind(str(spec[0])))
	else:
		for i in range(3):_number("Center "+["X","Y","Z"][i],Mods.v(draft.boxes[selected].center)[i],-12,12,_set_axis.bind(i))
		for i in range(3):_number("Size "+["X","Y","Z"][i],Mods.v(draft.boxes[selected].size)[i],0.02,16,_box_size.bind(i))
		_button(details,"+ Collision box",_add_box);_button(details,"Remove box",_remove_box);_button(details,"Fit bounding box",_fit_box);_button(details,"Auto compound (4 boxes)",_auto_compound);_button(details,"Undo",_undo)
		_note("Drag a center or corner. Compound boxes match the native Euphoria obstacle bridge.")
	if kind=="character":_visibility_tools()
	_button(details,"Save changes" if editing_id==draft.get("id","") else "Save to catalog",_save)
	overlay.queue_redraw()
func _note(message:String)->void:
	var l:=Label.new();l.text=message;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.custom_minimum_size.x=160;details.add_child(l)
func _number(title:String,value:float,minv:float,maxv:float,call:Callable)->void:
	var l:=Label.new();l.text=title;details.add_child(l)
	var s:=SpinBox.new();s.min_value=minv;s.max_value=maxv;s.step=0.01;s.value=value;s.value_changed.connect(call);details.add_child(s)
func _select(i:int)->void:selected=i;paint.dirty=true;binding_gizmo.finish();_refresh()
func _record()->void:
	history.append({"draft":draft.duplicate(true),"pose":pose_points.duplicate(true),"twists":pose_twists.duplicate(),"rotations":pose_rotation_override.duplicate(true)});if history.size()>24:history.pop_front()
func _undo()->void:
	if history.is_empty():return
	var h:Dictionary=history.pop_back();paint.dirty=true;draft=h.draft;pose_points=h.pose;pose_twists=h.get("twists",[]);pose_rotation_override=h.get("rotations",[]);_clear_ghost(ghost_fitted);_update_pose();_refresh()
	if mode=="Body Binding" and Binding.enabled(draft):_fit_ghost()
func _property(value:float,key:String)->void:
	draft[key]=value
	if kind=="character" and key=="weight":_clear_ghost(ghost_fitted)
func _body_binding_tools()->void:
	_toggle("Use physical body binding",Binding.enabled(draft),_binding_toggle)
	if not Binding.enabled(draft):
		_note("Legacy fitted mode stays unchanged until enabled.");return
	_toggle("Fit collision volumes to mesh",draft.get("auto_collision_fit",true),_collision_fit_toggle)
	_note("Automatic fitting uses anatomical regions. Turn it off for manual editing, or copy the fitted volumes and adjust them.")
	if not collision_report.is_empty():_note(_collision_summary())
	if Binding.can_auto_fit(draft):_button(details,"Copy fitted volumes for manual editing",_copy_fitted_volumes)
	if not Binding.can_auto_fit(draft):
		var row:Array=draft.physical_binding.edits[selected]
		for i in range(3):_number("Local offset "+["X","Y","Z"][i],float(row[i]),-0.5,0.5,_binding_edit.bind(i))
		_number("Collider width",float(row[3]),0.35,2.5,_binding_edit.bind(3))
		_number("Collider length",float(row[4]),0.35,2.5,_binding_edit.bind(4))
	_button(details,"Use stock Homer joints",_binding_joints.bind(false))
	_button(details,"Copy mesh rig joints to physics",_binding_joints.bind(true))
	_button(details,"Reset selected part",_binding_reset)
	_button(details,"Refresh physical preview",_fit_ghost)
	_button(details,"Undo",_undo)
	var preset:=OptionButton.new()
	var names:Array=["Average","Small","Large","Lanky","Fat","Stocky","Waddler","Guard","Brute","Brawler","Bruiser","Random"]
	for n in names:preset.add_item(n)
	preset.select(maxi(0,names.find(test_preset)))
	preset.item_selected.connect(func(i):test_preset=names[i])
	details.add_child(preset)
	_button(details,"Simulate selected body type",_binding_simulate)
	_note("Select a physical part, then drag the XYZ guides with Move, Rotate or Resize on the left. X/Z resize the round collider width; Y changes its length. Existing centre drag and numeric controls remain available. Mesh weights stay in Mesh Rig.")
func _copy_fitted_volumes()->void:
	if not Binding.can_auto_fit(draft):return
	var rt=ClassDB.instantiate("DeliriumRuntime")
	if rt==null:return
	var path:String={"stock":"res://assets/homer-original.json","mixed":"res://assets/homer-gtaiv.json"}.get(host.character_profile,"res://assets/homer-gta1040.json")
	var numbers:String=FileAccess.get_file_as_string("res://assets/gtaiv/number_profiles/"+host.number_profile+".txt") if host.number_profile!="stock" else ""
	if not rt.initialize_assets(FileAccess.get_file_as_string(path),"","",numbers):return
	var fit:Dictionary=Binding.prepare_reference(rt,draft,host.rig,mods.make_mesh(data,draft.bones,draft))
	if not fit.has("collider_edits"):return
	_record();draft.physical_binding.edits=fit.collider_edits.duplicate(true);draft.auto_collision_fit=false;_fit_ghost();_refresh()
func _collision_fit_toggle(on:bool)->void:
	_record();draft.auto_collision_fit=on;_fit_ghost();_refresh()
func _binding_simulate()->void:
	_set_mode("Simulate");_start_test()
func _binding_toggle(on:bool)->void:
	_record()
	if on:draft.physical_binding=Binding.fresh();draft.auto_collision_fit=false;_fit_ghost()
	else:draft.erase("physical_binding");draft.erase("rig_intelligence");_clear_ghost(ghost_fitted)
	_refresh()
func _binding_edit(value:float,axis:int,record:bool=true)->void:
	if record:_record()
	var row:Array=draft.physical_binding.edits[selected]
	var old:float=float(row[axis]);row[axis]=value
	if ghost_fitted.get_child_count()==21:
		var g:MeshInstance3D=ghost_fitted.get_child(selected)
		if axis<3:
			var delta:=Vector3.ZERO;delta[axis]=value-old;g.position+=_binding_base_rotation(selected)*delta
		elif g.mesh is CapsuleMesh:
			var cap:CapsuleMesh=g.mesh
			var half:float=maxf(0.0,cap.height*0.5-cap.radius)
			var radius:float=cap.radius
			if axis==3:radius*=value/maxf(old,0.001)
			else:half*=value/maxf(old,0.001)
			cap.height=2.0*(half+radius);cap.radius=radius;cap.height=2.0*(half+radius)
		elif g.mesh is BoxMesh:
			var box:BoxMesh=g.mesh
			var ratio:float=value/maxf(old,0.001)
			box.size*=Vector3(ratio,1,ratio) if axis==3 else Vector3(1,ratio,1)
	overlay.queue_redraw()
func _binding_reset()->void:
	_record();draft.physical_binding.edits[selected]=Binding.DEFAULT.duplicate();Binding.set_rotation(draft,selected,Quaternion.IDENTITY);_fit_ghost();_refresh()
func _binding_joints(copy_mesh:bool)->void:
	_record();draft.physical_binding.joints=draft.bones.duplicate(true) if copy_mesh else [];draft.physical_binding.stock_joints=not copy_mesh;_fit_ghost();_refresh()
func _set_axis(value:float,axis:int)->void:
	_record();var p:=_point(selected);p[axis]=value;_move_point(selected,p);overlay.queue_redraw()
func _box_size(value:float,axis:int)->void:
	_record();var s:=Mods.v(draft.boxes[selected].size);s[axis]=value;draft.boxes[selected].size=Mods.arr(s);overlay.queue_redraw()
func _fit_intelligent()->Dictionary:
	var result:Dictionary=Mods.Intelligence.fit(data,Mods.default_bones(data.bounds,data.hints))
	draft.region_fit=draft.get("region_fit",data.get("mapping_report",[]).is_empty() or not data.mapping_report[0].ready)
	draft.bones=preload("res://scripts/rig_region_anatomy.gd").fit_bones(result.bones) if draft.region_fit else result.bones;draft.rig_intelligence=1
	if result.has("body_template"):draft.body_template=result.body_template
	if not draft.has("physical_binding"):draft.physical_binding=Binding.fresh()
	draft.physical_binding.joints=[];draft.physical_binding.stock_joints=false
	return result
func _region_fit_toggle(on:bool)->void:
	_record();draft.region_fit=on;_fit_intelligent();pose_points.clear();_clear_ghost(ghost_fitted);_refresh()
	_text("V3.6 anatomical fitting enabled" if on else "V3.5 anatomical fitting restored")
func _auto_rig()->void:
	if int(draft.get("rig_mapping_version",0))<8:
		var imported:Dictionary=mods.load_model(bytes,"character")
		if imported.is_empty():_text(mods.error);return
		data=imported;draft.rig_mapping_version=8
	_record();var result:Dictionary=_fit_intelligent();pose_points.clear();_clear_ghost(ghost_fitted);_refresh();_text("Rig Intelligence %s: %d vertices, %d named joints, %d fallback landmarks. Review in Pose and Simulate. %s" % ["V9" if int(draft.get("rig_mapping_version",0))>=8 else "V3.6" if draft.region_fit else "V3.5",result.vertices,result.named,result.review,("Body template: "+str(result.body_template)) if result.has("body_template") else ""])
func _rig_quality()->void:
	if data.is_empty() or kind!="character":return
	var mesh: ArrayMesh=mods.make_mesh(data,draft.bones,draft)
	var total:int=0;var flagged:int=0;var refined:int=0
	var centers:=PackedVector3Array()
	for b in draft.bones:centers.append(Mods.v(b))
	for i in range(mesh.get_surface_count()):
		var a:Array=mesh.surface_get_arrays(i)
		var report:Dictionary=Mods.Intelligence.audit(data.surfaces[i],centers,{"ids":a[Mesh.ARRAY_BONES],"weights":a[Mesh.ARRAY_WEIGHTS]})
		total+=report.samples;flagged+=report.stressed
		if data.surfaces[i].get("fit_cache",{}).get("report",{}).get("refined",false):refined+=1
	_text("Deformation audit: %d sampled moving edges; %d >2x strain; %d surfaces refined. %s" % [total,flagged,refined,"No blended moving edges sampled; inspect rigid-part seams in Pose." if total==0 else ("Review flagged deformation in Pose." if flagged>0 else "No large strain in sampled poses.")])
func _fit_box()->void:
	_record();var b:AABB=data.bounds;draft.boxes=[{"center":Mods.arr(b.get_center()),"size":Mods.arr(b.size.max(Vector3.ONE*0.02))}];selected=0;_refresh()
func _auto_compound()->void:
	_record()
	var points:=PackedVector3Array()
	for item in data.surfaces:points.append_array(item.a[Mesh.ARRAY_VERTEX])
	var groups:Array=[points]
	for _pass in range(2):
		var split:Array=[]
		for group in groups:
			var bounds:=AABB(group[0],Vector3.ZERO)
			for p in group:bounds=bounds.expand(p)
			var axis:int=bounds.size.max_axis_index();var cut:float=bounds.get_center()[axis]
			var lo:=PackedVector3Array();var hi:=PackedVector3Array()
			for p in group:
				if p[axis]<cut:lo.append(p)
				else:hi.append(p)
			if lo.is_empty() or hi.is_empty():split.append(group)
			else:split.append(lo);split.append(hi)
		groups=split
	draft.boxes=[]
	for group in groups:
		var bounds:=AABB(group[0],Vector3.ZERO)
		for p in group:bounds=bounds.expand(p)
		draft.boxes.append({"center":Mods.arr(bounds.get_center()),"size":Mods.arr(bounds.size.max(Vector3.ONE*0.02))})
	selected=0;_refresh();_text("Compound collision estimated. Edit the boxes before saving.")
func _add_box()->void:
	if draft.boxes.size()>=8:_text("Maximum eight boxes to limit mobile collision cost");return
	_record();draft.boxes.append({"center":[0,0,0],"size":[0.3,0.3,0.3]});selected=draft.boxes.size()-1;_refresh()
func _remove_box()->void:
	if draft.boxes.size()<=1:return
	_record();draft.boxes.remove_at(selected);selected=mini(selected,draft.boxes.size()-1);_refresh()
func _point(i:int)->Vector3:
	if kind=="character" and mode=="Body Binding" and Binding.enabled(draft) and ghost_fitted.get_child_count()==21:return ghost_fitted.get_child(i).position
	return Mods.v((pose_points if _posing() else draft.bones)[i]) if kind=="character" else Mods.v(draft.boxes[i].center)
func _move_point(i:int,p:Vector3)->void:
	if kind=="object":draft.boxes[i].center=Mods.arr(p);return
	if mode=="Body Binding":
		if not Binding.enabled(draft) or Binding.can_auto_fit(draft) or ghost_fitted.get_child_count()!=21:return
		var ghost:Node3D=ghost_fitted.get_child(i)
		var row:Array=draft.physical_binding.edits[i]
		var base:Quaternion=_binding_base_rotation(i)
		var delta:Vector3=base.inverse()*(p-ghost.position)
		var old:=Vector3(row[0],row[1],row[2])
		var next:Vector3=(old+delta).clamp(Vector3.ONE*-0.5,Vector3.ONE*0.5)
		for axis in range(3):row[axis]=next[axis]
		ghost.position+=base*(next-old)
		return
	if _posing():pose_rotation_override.clear()
	var points:Array=pose_points if _posing() else draft.bones
	if _posing() and i in [3,6,16,20]:
		_pose_ik(i,p);_update_pose();return
	var delta:Vector3=p-Mods.v(points[i]);points[i]=Mods.arr(p)
	if _posing():
		for j in range(i+1,21):
			var parent:int=Mods.PARENTS[j]
			while parent>=0 and parent!=i:parent=Mods.PARENTS[parent]
			if parent==i:points[j]=Mods.arr(Mods.v(points[j])+delta)
	elif mirror and Mods.MIRROR[i]!=i:points[Mods.MIRROR[i]]=Mods.arr(Vector3(-p.x,p.y,p.z))
	if not _posing():_clear_ghost(ghost_fitted)
	_update_pose()
func _pose_ik(end:int,target:Vector3)->void:
	# Analytic two-bone preview IK. Preserve the two segment lengths and previous bend plane.
	var mid:int=Mods.PARENTS[end];var base:int=Mods.PARENTS[mid]
	var a:Vector3=Mods.v(pose_points[base]);var b:Vector3=Mods.v(pose_points[mid]);var c:Vector3=Mods.v(pose_points[end])
	var l1:float=Mods.v(draft.bones[base]).distance_to(Mods.v(draft.bones[mid]));var l2:float=Mods.v(draft.bones[mid]).distance_to(Mods.v(draft.bones[end]))
	if minf(l1,l2)<0.003:return
	var offset:Vector3=target-a;var axis:Vector3=offset.normalized() if offset.length()>0.001 else (c-a).normalized()
	if axis.length_squared()<0.001:axis=Vector3.DOWN
	var length:float=clampf(offset.length(),absf(l1-l2)+0.001,l1+l2-0.001)
	var pole:Vector3=(b-a).slide(axis).normalized()
	if pole.length_squared()<0.001:pole=Vector3.FORWARD.slide(axis).normalized()
	if pole.length_squared()<0.001:pole=Vector3.RIGHT.slide(axis).normalized()
	var along:float=(l1*l1-l2*l2+length*length)/(2.0*length)
	pose_points[mid]=Mods.arr(a+axis*along+pole*sqrt(maxf(0.0,l1*l1-along*along)))
	pose_points[end]=Mods.arr(a+axis*length)
func _build_pose()->void:
	if is_instance_valid(pose_skeleton):pose_skeleton.queue_free()
	pose_points=draft.bones.duplicate(true);pose_rotation_override.clear();pose_twists=[];pose_twists.resize(21);pose_twists.fill(0.0);pose_skeleton=Skeleton3D.new();stage.add_child(pose_skeleton)
	var skin:=Skin.new()
	for i in range(21):
		pose_skeleton.add_bone(Mods.NAMES[i]);pose_skeleton.set_bone_rest(i,Transform3D(Basis.IDENTITY,Mods.v(draft.bones[i])));skin.add_bind(i,Transform3D(Basis.IDENTITY,-Mods.v(draft.bones[i])))
	model.mesh=mods.make_mesh(data,draft.bones,draft);model.skin=skin;model.skeleton=model.get_path_to(pose_skeleton);_update_pose()
func _update_pose()->void:
	if not _posing() or not is_instance_valid(pose_skeleton):return
	var rotations:Array=_pose_rotations()
	for i in range(21):
		pose_skeleton.set_bone_pose_position(i,Mods.v(pose_points[i]));pose_skeleton.set_bone_pose_rotation(i,Author.quat(rotations[i]))
func _reset_pose()->void:pose_points=draft.bones.duplicate(true);pose_rotation_override.clear();pose_twists.fill(0.0);_update_pose();_refresh()
func _clear_pose()->void:
	if is_instance_valid(pose_skeleton):pose_skeleton.queue_free();pose_skeleton=null
	model.skin=null;model.skeleton=NodePath("");model.position=Vector3.ZERO;model.custom_aabb=AABB()
	if not data.is_empty():model.mesh=mods.make_mesh(data)
func _view(which:String)->void:
	match which:
		"Front":yaw=0;pitch=0
		"Back":yaw=PI;pitch=0
		"Left":yaw=-PI/2;pitch=0
		"Right":yaw=PI/2;pitch=0
		"Top":pitch=PI/2-0.001
		"Bottom":pitch=-PI/2+0.001
		"3D":yaw=0.6;pitch=0.24
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE if which=="3D" else Camera3D.PROJECTION_ORTHOGONAL;_camera()
func _camera()->void:
	camera.position=focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*distance;camera.look_at(focus);camera.size=distance*0.82;paint.invalidate_view();overlay.queue_redraw()
func _project(p:Vector3)->Vector2:return camera.unproject_position(p)
func _corners(b:Dictionary)->Array[Vector3]:
	var out:Array[Vector3]=[];var c:=Mods.v(b.center);var h:=Mods.v(b.size)*0.5
	for i in range(8):out.append(c+Vector3(h.x if i&1 else -h.x,h.y if i&2 else -h.y,h.z if i&4 else -h.z))
	return out
func _draw_overlay()->void:
	if draft.is_empty() or mode=="Simulate":return
	if mode=="Advanced Editor":
		_draw_mesh_selection();return
	if kind=="character":
		if mode=="Mesh Rig" and show_vertex_dots:_draw_mesh_selection()
		if mode=="Mesh Rig" and brush_enabled and brush_cursor.is_finite():
			overlay.draw_arc(brush_cursor,brush_radius,0,TAU,40,Color(1,1,1,0.85),1.5,true)
		for i in range(21):
			var p:Vector3=_point(i);var s:=_project(p)
			if i>0 and show_bones:overlay.draw_line(_project(_point(Mods.PARENTS[i])),s,Color("dab767"),2,true)
			if show_joints:overlay.draw_circle(s,7 if i==selected else 4,Color("71d6ff") if i==selected else Color("f3cf80"))
		if _gizmo_available():
			_binding_guides();binding_gizmo.draw(overlay,get_theme_default_font())
	else:
		for j in range(draft.boxes.size()):
			var cs:=_corners(draft.boxes[j]);var color:=Color("6ee7b1") if j==selected else Color("719eaa")
			for i in range(8):
				for bit in [1,2,4]:
					if i&bit==0:overlay.draw_line(_project(cs[i]),_project(cs[i|bit]),color,1.5,true)
				if j==selected:overlay.draw_circle(_project(cs[i]),4,color)
			overlay.draw_circle(_project(_point(j)),6,color)
func _hit(pos:Vector2)->String:
	if draft.is_empty() or mode=="Simulate" or mode=="Export Mod":return "orbit"
	if mode=="Advanced Editor":
		if sculpt_brush=="Select":_brush(pos);return "brush"
		if sculpt_brush!="Orbit":_edit_record();_sculpt_at(pos);return "sculpt"
		return "orbit"
	if mode=="Mesh Rig":
		if brush_enabled:_brush(pos);return "brush"
		return "orbit"
	if _gizmo_available():
		_binding_guides()
		var axis:int=binding_gizmo.hit(pos)
		if axis>=0:
			_record()
			var row:Array=draft.physical_binding.edits[selected]
			var value:float=float(row[axis] if binding_gizmo.tool=="Move" else row[4 if axis==1 else 3])
			binding_gizmo.begin(camera,pos,axis,value,Binding.rotation(draft,selected));overlay.queue_redraw();return "binding_gizmo"
	if kind=="object" and mode=="Collision":
		var cs:=_corners(draft.boxes[selected])
		for i in range(8):
			if _project(cs[i]).distance_to(pos)<11:_record();return "corner:"+str(i)
	var count:int=21 if kind=="character" else draft.boxes.size();var best:float=18;var index:int=-1
	for i in range(count):
		var d:float=_project(_point(i)).distance_to(pos)
		if d<best:best=d;index=i
	if index>=0:
		selected=index;list.select(index);paint.dirty=true;_record();return "joint"
	return "orbit"
func _world_delta(pos:Vector2,old:Vector2,anchor:Vector3)->Vector3:
	var depth:float=(anchor-camera.position).dot(-camera.global_basis.z)
	return camera.project_position(pos,maxf(depth,0.05))-camera.project_position(old,maxf(depth,0.05))
func _drag(pos:Vector2,old:Vector2)->void:
	var delta:Vector2=pos-old
	if drag_kind=="orbit":yaw-=delta.x*0.009;pitch=clampf(pitch+delta.y*0.009,-1.55,1.55);_camera()
	elif drag_kind=="pan":focus-=_world_delta(pos,old,focus);_camera()
	elif drag_kind=="brush":
		brush_cursor=pos
		if Time.get_ticks_msec()-last_brush_ms>=25:_brush(pos)
	elif drag_kind=="sculpt":
		if Time.get_ticks_msec()-last_brush_ms>=40:_sculpt_at(pos)
	elif drag_kind=="binding_gizmo":_drag_binding(pos,old)
	elif drag_kind=="joint":var p:=_point(selected);_move_point(selected,p+_world_delta(pos,old,p));overlay.queue_redraw()
	elif drag_kind.begins_with("corner:"):
		var index:int=int(drag_kind.get_slice(":",1));var cs:=_corners(draft.boxes[selected]);var a:Vector3=cs[index^7];var b:Vector3=cs[index]+_world_delta(pos,old,cs[index]);draft.boxes[selected]={"center":Mods.arr((a+b)*0.5),"size":Mods.arr((a-b).abs().max(Vector3.ONE*0.02))};overlay.queue_redraw()
func _viewport_input(e:InputEvent)->void:
	if e is InputEventMouseButton and e.device!=-1:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:distance=maxf(0.35,distance*0.89);_camera()
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:distance=minf(35,distance*1.12);_camera()
		elif e.pressed:drag_kind=_hit(e.position) if e.button_index==MOUSE_BUTTON_LEFT else ("pan" if e.button_index==MOUSE_BUTTON_MIDDLE else "orbit");previous=e.position
		else:_end_drag()
	elif e is InputEventMouseMotion and e.device!=-1:
		if mode=="Mesh Rig":brush_cursor=e.position;overlay.queue_redraw()
		if not drag_kind.is_empty():_drag(e.position,previous);previous=e.position
	elif e is InputEventScreenTouch:
		if e.pressed:
			touch[e.index]=e.position
			if touch.size()==1:drag_kind=_hit(e.position);previous=e.position
			else:binding_gizmo.finish();drag_kind="pan";previous_pinch=0
		else:
			touch.erase(e.index);previous_pinch=0;_end_drag()
	elif e is InputEventScreenDrag and touch.has(e.index):
		var old:Vector2=touch[e.index];touch[e.index]=e.position
		if touch.size()==1 and not drag_kind.is_empty():_drag(e.position,old)
		elif touch.size()==2:
			var p:Array=touch.values();var gap:float=p[0].distance_to(p[1]);focus-=_world_delta(e.position,old,focus)*0.5
			if previous_pinch>0:distance=clampf(distance*previous_pinch/maxf(gap,1),0.35,35)
			previous_pinch=gap;_camera()
	overlay.accept_event()
func _save()->bool:
	if draft.is_empty():return false
	if edit_dirty:_text("Export edited GLB, then import it as a new mod to refit rig/collision.");return false
	if kind=="character" and not Author.weights_match(draft,data):_text("Mesh assignments do not match model");return false
	var ok:bool=mods.update_mod(draft) if editing_id==draft.id else mods.save_mod(draft,bytes)
	if not ok:_text(mods.error);return false
	editing_id=draft.id;_refresh();_text("Saved to the "+("Models" if kind=="character" else "Objects")+" catalog.");return true
func _start_test()->void:
	_stop_test();_update_visibility();test_quality_clock=0.0
	if kind=="object":
		grid_node.position.y=0.0
		var floor_body:=StaticBody3D.new();floor_body.name="TestFloor";stage.add_child(floor_body);var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(12,.1,12);c.shape=shape;c.position.y=-.05;floor_body.add_child(c)
		test_body=RigidBody3D.new();test_body.mass=float(draft.mass);test_body.position=Vector3.UP*2;stage.add_child(test_body)
		for box in draft.boxes:
			var cs:=CollisionShape3D.new();var b:=BoxShape3D.new();b.size=Mods.v(box.size);cs.shape=b;cs.position=Mods.v(box.center);test_body.add_child(cs)
		var mat:=PhysicsMaterial.new();mat.friction=float(draft.friction);mat.bounce=float(draft.bounce);test_body.physics_material_override=mat
		model.hide();var copy:=MeshInstance3D.new();copy.mesh=model.mesh;test_body.add_child(copy);_text("Object test running in isolated physics world");return
	if not ClassDB.class_exists("DeliriumRuntime"):_text("Native runtime unavailable");return
	# The same fixed 21-body Euphoria rig used by the gameplay actor.
	test_runtime=ClassDB.instantiate("DeliriumRuntime")
	var path:String={"stock":"res://assets/homer-original.json","mixed":"res://assets/homer-gtaiv.json"}.get(host.character_profile,"res://assets/homer-gta1040.json")
	var profile:=FileAccess.get_file_as_string(path)
	var tasks:String=ProjectSettings.globalize_path("user://gta-taskParams.txt") if host.gta_task_profile_active else ""
	var numbers:String=FileAccess.get_file_as_string("res://assets/gtaiv/number_profiles/"+host.number_profile+".txt") if host.number_profile!="stock" else ""
	var exe:String=FileAccess.get_file_as_string("user://gta-exe-path.txt").strip_edges() if FileAccess.file_exists("user://gta-exe-path.txt") else ""
	if not test_runtime.initialize_assets(profile,tasks,exe,numbers):_text("Native simulation initialization failed");test_runtime=null;return
	if Binding.enabled(draft):
		var binding_reference:Dictionary=Binding.prepare_reference(test_runtime,draft,host.rig,mods.make_mesh(data,draft.bones,draft),test_preset)
		test_fit=binding_reference;collision_report=binding_reference.get("collision_report",{})
		if binding_reference.is_empty():_text("Physical edits need the updated SDK and bridge");test_runtime=null;return
		test_id=Binding.spawn(test_runtime,draft,Vector3.ZERO,test_preset,0,PackedFloat32Array(),binding_reference)
		if test_id<0:_text("Bound native spawn failed");test_runtime=null;return
		_build_pose()
		test_bound=Binding.configure(pose_skeleton,model,binding_reference,test_runtime.body_dimensions(test_id),test_runtime.part_frames(test_id),draft)
		if test_bound.is_empty():_stop_test();_text("Physical skin binding failed");return
		_attach_test_secondary()
		test_idle_bind=Author.bind_body_idle(test_runtime,test_id);test_idle_time=0.0
		_prepare_player_idle(binding_reference)
		_live_collision_toggle(live_collision_overlay);_text("Native physical binding running: "+test_preset);return
	if not test_runtime.has_method("spawn_fitted"):_text("Update native bridge for fitted rigs");test_runtime=null;return
	var joints:=Mods.native_joints(draft)
	var warnings:String=test_runtime.rig_validate(joints)
	test_id=test_runtime.spawn_fitted(Vector3.ZERO,joints,float(draft.get("weight",77)))
	if test_id<0:_text("Native fit failed: "+str(test_runtime.last_error()));test_runtime=null;return
	test_idle_bind=Author.bind_idle(test_runtime,test_id,draft.bones);test_idle_time=0.0
	_prepare_player_idle()
	_build_pose()
	if not Mods.apply_native_pose(test_runtime,test_id,pose_skeleton,draft.bones):_text("Native retarget failed");_stop_test();return
	_attach_test_secondary()
	_text("Native fitted Euphoria rig running." if warnings.is_empty() else "Native rig warnings: "+warnings)
func _attach_test_secondary()->void:
	if data.get("secondary",[]).is_empty():return
	model.mesh=mods.make_mesh(data,draft.bones,draft,true)
	test_secondary=Mods.Secondary.attach(pose_skeleton,model,data.secondary)
	if test_secondary.is_empty():model.mesh=mods.make_mesh(data,draft.bones,draft)
func _push_test()->void:
	if is_instance_valid(test_body):test_body.apply_central_impulse(Vector3(2,1,0)*test_body.mass)
	elif test_runtime!=null and test_id>=0:test_runtime.impulse(test_id,10,Vector3(0,1.3,0),Vector3(100,0,0))
func _stop_test()->void:
	if is_instance_valid(test_body):test_body.queue_free();test_body=null
	if is_instance_valid(stage) and stage.has_node("TestFloor"):stage.get_node("TestFloor").queue_free()
	if test_runtime!=null:
		if test_id>=0:test_runtime.remove(test_id)
		test_runtime=null;test_id=-1
	test_fit={};_clear_ghost(ghost_fitted);test_bound={};test_secondary={};test_idle_bind={};test_idle_owned=false;test_idle_time=0.0
	test_player_state={};test_player_rig=[]
	if is_instance_valid(model):model.show();_clear_pose()
	if is_instance_valid(grid_node) and not data.is_empty():grid_node.position.y=data.bounds.position.y if kind=="object" else 0.0
func _prepare_player_idle(binding_ref:Dictionary={})->void:
	var temp:Dictionary={"rig":host.rig.duplicate(true)}
	Mods.fit_actor_definition(temp,test_runtime,test_id,host.rig,binding_ref)
	test_player_rig=temp.rig;test_player_state=Mods.IdleDriver.configure(draft,host.rig,Mods.endorphin_source(data.hints))
	test_runtime.task(test_id,"balance")
func _physics_process(_dt:float)->void:
	if test_runtime==null or test_id<0 or not is_instance_valid(pose_skeleton):return
	test_idle_time+=_dt
	var idle:Dictionary=draft.get("idle",{})
	var idle_mode:String=str(draft.get("idle_mode","auto"))
	if idle_mode in ["auto","player","gta4"] and (idle_mode!="auto" or idle.is_empty()) and not test_player_state.is_empty():
		var f:PackedFloat32Array=test_runtime.part_frames(test_id)
		var busy:bool=test_runtime.task_running(test_id) and not test_runtime.is_balancing(test_id)
		var eligible:bool=not busy and test_runtime.is_balancing(test_id) and not test_runtime.is_fallen(test_id) and test_runtime.velocity(test_id).length()<(0.46 if test_player_state.owned else 0.28) and (test_runtime.contact(test_id,3) or test_runtime.contact(test_id,6))
		if eligible:eligible=Mods.IdleDriver.finite_packet(f) and (Mods.IdleDriver.p(f,12)-Mods.IdleDriver.p(f,0)).normalized().z>0.82
		test_idle_owned=test_player_idle.tick(test_runtime,test_id,test_player_rig,test_player_state,f,eligible,busy,_dt)
	elif idle_mode!="native" and not idle.is_empty():
		if test_runtime.is_balancing(test_id) and not test_runtime.is_fallen(test_id) and test_runtime.velocity(test_id).length()<0.35 and (test_runtime.contact(test_id,3) or test_runtime.contact(test_id,6)):
			var accepted:bool=Author.follow_idle(test_runtime,test_id,draft.bones,idle,test_idle_bind,test_idle_time)
			if not accepted and test_idle_owned:Author.stop_idle(test_runtime,test_id)
			test_idle_owned=accepted
		elif test_idle_owned:
			Author.stop_idle(test_runtime,test_id);test_idle_owned=false
	test_runtime.step()
	test_quality_clock+=_dt
	if test_quality_clock>=.25 and is_instance_valid(test_quality_label):
		test_quality_clock=0.0
		var packet:PackedFloat32Array=test_runtime.part_frames(test_id)
		if not Mods.IdleDriver.finite_packet(packet):test_quality_label.text="Invalid native pose. Stop and review joints and collisions."
		elif test_runtime.is_fallen(test_id):test_quality_label.text="Fallen: reset after an impulse, or review proportions and collisions if this happens at rest."
		else:test_quality_label.text="Native balance active. Idle posture: "+("following" if test_idle_owned else "waiting for stable support")
	if live_collision_overlay:_update_live_collisions()
	if not test_bound.is_empty():Binding.drive(pose_skeleton,test_runtime.part_frames(test_id),test_bound)
	else:Mods.apply_native_pose(test_runtime,test_id,pose_skeleton,draft.bones)
	if not test_secondary.is_empty():Mods.Secondary.tick(pose_skeleton,test_secondary,_dt)
func close()->void:
	_stop_test();host.running=saved_running;host.creator_studio=null;Input.mouse_mode=saved_mouse
	if host.catalog!=null:host.catalog._category("Models" if kind=="character" else "Objects")
	queue_free()

func _posing()->bool:return mode in ["Pose","Idle"]
func _toggle(label:String,enabled:bool,callback:Callable)->void:
	var check:=CheckBox.new();check.text=label;check.button_pressed=enabled;check.toggled.connect(callback);details.add_child(check)
func _mesh_tools()->void:
	var choice:=OptionButton.new();choice.custom_minimum_size.x=140
	for i in range(data.surfaces.size()):choice.add_item(str(i+1)+". "+str(data.surfaces[i].get("name","Mesh")))
	choice.clip_text=true;choice.select(mesh_surface);choice.item_selected.connect(func(i):mesh_surface=i;paint.dirty=true;paint.invalidate_view();_refresh());details.add_child(choice)
	_toggle("Painted surface highlight",show_painted_surface,func(on):show_painted_surface=on;_refresh_paint())
	_toggle("Vertex dots (legacy)",show_vertex_dots,func(on):show_vertex_dots=on;overlay.queue_redraw())
	_toggle("Brush selection",brush_enabled,func(on):brush_enabled=on)
	_toggle("Erase selection",brush_erase,func(on):brush_erase=on)
	_toggle("Select through",brush_through,func(on):brush_through=on)
	_toggle("Mirror assignment X",mirror,func(on):mirror=on)
	_number("Brush radius (px)",brush_radius,5,100,func(x):brush_radius=x)
	_number("Bone influence",assignment_strength,0.05,1.0,func(x):assignment_strength=x)
	_button(details,"Select entire mesh piece",_select_surface)
	_button(details,"Grow connected piece",_select_connected)
	_button(details,"Clear selection",_clear_selection)
	_button(details,"Assign to "+Mods.NAMES[selected],_assign_selection.bind(false))
	_button(details,"Restore auto weights",_assign_selection.bind(true))
	_button(details,"Undo",_undo)
	_button(details,"Preview deformation",_set_mode.bind("Pose"))
	_note("Blue surface = selected area. Gold surface = assigned weight on this bone. Select a bone in the hierarchy, then paint or select a mesh piece. Influence 1 makes it rigid; lower values blend with auto weights. Right drag / disable brush to orbit.")
func _selection_for(surface_index:int)->PackedByteArray:
	var count:int=data.surfaces[surface_index].a[Mesh.ARRAY_VERTEX].size()
	if not mesh_selection.has(surface_index):
		var flags:=PackedByteArray();flags.resize(count);mesh_selection[surface_index]=flags
	return mesh_selection[surface_index]
func _brush(at:Vector2)->void:
	last_brush_ms=Time.get_ticks_msec();brush_cursor=at
	paint.prepare(data,mesh_surface)
	var pts:PackedVector3Array=data.surfaces[mesh_surface].a[Mesh.ARRAY_VERTEX]
	mesh_selection[mesh_surface]=paint.brush(camera,pts,at,brush_radius,_selection_for(mesh_surface),brush_erase,brush_through)
	_refresh_paint();overlay.queue_redraw()
func _select_surface()->void:
	var flags:=_selection_for(mesh_surface);flags.fill(1);mesh_selection[mesh_surface]=flags;paint.dirty=true;_refresh_paint();overlay.queue_redraw()
func _clear_selection()->void:mesh_selection.clear();paint.dirty=true;_refresh_paint();overlay.queue_redraw()
func _select_connected()->void:
	var a:Array=data.surfaces[mesh_surface].a;var flags:=_selection_for(mesh_surface)
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
	if indices.is_empty():_text("Unindexed mesh: use surface or brush selection");return
	# Union-find connects vertices via triangle edges; disconnected UV seams remain separate.
	var parent:=PackedInt32Array();parent.resize(flags.size())
	for i in range(parent.size()):parent[i]=i
	for i in range(0,indices.size()-2,3):
		var root:int=_union_root(parent,indices[i])
		for k in [1,2]:parent[_union_root(parent,indices[i+k])]=root
	var roots:Dictionary={}
	for i in range(flags.size()):
		if flags[i]:roots[_union_root(parent,i)]=true
	if roots.is_empty():_text("Select at least one vertex first");return
	for i in range(flags.size()):
		if roots.has(_union_root(parent,i)):flags[i]=1
	mesh_selection[mesh_surface]=flags;paint.dirty=true;_refresh_paint();overlay.queue_redraw()
func _union_root(parent:PackedInt32Array,i:int)->int:
	while parent[i]!=i:
		parent[i]=parent[parent[i]];i=parent[i]
	return i
func _assign_selection(clear:bool)->void:
	if mesh_selection.is_empty():_text("Select vertices first");return
	_record();var maps:Dictionary=draft.get("mesh_weights",{}).duplicate();var count:int=0
	var reflected:Array[Vector3]=[]
	for s in mesh_selection:
		var pts:PackedVector3Array=data.surfaces[s].a[Mesh.ARRAY_VERTEX];var flags:PackedByteArray=mesh_selection[s];var raw:=Author.raw_weights(draft,s,pts.size())
		for i in range(pts.size()):
			if not flags[i]:continue
			raw[i*2]=255 if clear else selected;raw[i*2+1]=255 if clear else roundi(assignment_strength*255.0);count+=1
			if mirror:reflected.append(Vector3(-pts[i].x,pts[i].y,pts[i].z))
		maps[str(s)]=Marshalls.raw_to_base64(raw)
	if mirror and not reflected.is_empty():
		var cells:Dictionary={}
		for at in reflected:cells[Vector3i((at/0.015).round())]=true
		for s in range(data.surfaces.size()):
			var pts:PackedVector3Array=data.surfaces[s].a[Mesh.ARRAY_VERTEX];var raw:=Author.raw_weights({"mesh_weights":maps},s,pts.size());var changed:=false
			for i in range(pts.size()):
				if cells.has(Vector3i((pts[i]/0.015).round())):
					raw[i*2]=255 if clear else Mods.MIRROR[selected];raw[i*2+1]=255 if clear else roundi(assignment_strength*255.0);changed=true
			if changed:maps[str(s)]=Marshalls.raw_to_base64(raw)
	draft.mesh_weights=maps;paint.dirty=true;_refresh_paint();_text("%d vertices %s"%[count,"restored to auto weights" if clear else "assigned to "+Mods.NAMES[selected]]);overlay.queue_redraw()
func _draw_mesh_selection()->void:
	if mesh_surface>=data.surfaces.size():return
	var pts:PackedVector3Array=data.surfaces[mesh_surface].a[Mesh.ARRAY_VERTEX];var flags:=_selection_for(mesh_surface);var raw:=Author.raw_weights(draft,mesh_surface,pts.size()) if kind=="character" else PackedByteArray()
	var stride:int=maxi(1,ceili(float(pts.size())/2500.0))
	for i in range(0,pts.size(),stride):
		if camera.is_position_behind(pts[i]):continue
		var color:=Color(0.55,0.68,0.8,0.32)
		if not raw.is_empty() and raw[i*2]==selected:color=Color("f3cf80")
		if flags[i]:color=Color("6cd5ff")
		overlay.draw_circle(_project(pts[i]),2.0 if flags[i] or (not raw.is_empty() and raw[i*2]==selected) else 1.0,color)

func _refresh_paint()->void:
	if not is_instance_valid(paint.node):return
	paint.node.visible=mode=="Mesh Rig" and show_painted_surface and show_mesh and not data.is_empty() and not draft.is_empty()
	if not paint.node.visible:return
	paint.prepare(data,mesh_surface)
	if not paint.needs_update():return
	var flags:PackedByteArray=_selection_for(mesh_surface)
	var raw:PackedByteArray=Author.raw_weights(draft,mesh_surface,flags.size()) if paint.dirty else PackedByteArray()
	paint.refresh_colors(flags,raw,selected)

func _viewport_resized()->void:
	paint.invalidate_view();overlay.queue_redraw()

func _binding_tool(tool:String)->void:
	if tool=="Rotate" and not binding_rotation_ready:return
	binding_gizmo.finish();binding_gizmo.tool=tool;overlay.queue_redraw()

func _gizmo_available()->bool:
	return mode=="Body Binding" and Binding.enabled(draft) and not Binding.can_auto_fit(draft) and ghost_fitted.get_child_count()==21

func _binding_base_rotation(i:int)->Quaternion:
	var g:Node3D=ghost_fitted.get_child(i)
	return (g.quaternion*Binding.rotation(draft,i).inverse()).normalized()

func _binding_guides()->void:
	var g:Node3D=ghost_fitted.get_child(selected)
	# Move uses the original offset coordinate system; rotate/resize follow the part.
	var q:Quaternion=_binding_base_rotation(selected) if binding_gizmo.tool=="Move" else g.quaternion
	binding_gizmo.refresh(camera,g.position,q)

func _drag_binding(pos:Vector2,old:Vector2)->void:
	if not _gizmo_available() or binding_gizmo.active<0:return
	var axis:int=binding_gizmo.active
	var g:Node3D=ghost_fitted.get_child(selected)
	match binding_gizmo.tool:
		"Move":
			_binding_edit(clampf(binding_gizmo.start_value+binding_gizmo.linear_delta(camera,pos),-0.5,0.5),axis,false)
		"Resize":
			var slot:int=4 if axis==1 else 3
			var value:float=binding_gizmo.start_value*(1.0+binding_gizmo.linear_delta(camera,pos)/maxf(binding_gizmo.size,0.025))
			_binding_edit(clampf(value,0.35,2.5),slot,false)
		"Rotate":
			if not binding_rotation_ready:return
			var base:Quaternion=_binding_base_rotation(selected)
			var q:Quaternion=binding_gizmo.rotate_delta(camera,pos,old)
			Binding.set_rotation(draft,selected,q);g.quaternion=(base*q).normalized()
	overlay.queue_redraw()

func _end_drag()->void:
	binding_gizmo.finish();drag_kind="";_refresh()
func _set_idle_mode(index:int)->void:
	_record();draft.idle_mode=["auto","player","authored","native","gta4"][index]
	_text("Idle source: "+str(draft.idle_mode))
func _posture_property(value:Variant,key:String)->void:
	_record();draft.posture_tuning=Mods.IdleDriver.tuning(draft);draft.posture_tuning[key]=value
func _idle_tools()->void:
	if int(draft.get("rig_mapping_version",0))>=7:
		var posture:Dictionary=Mods.IdleDriver.tuning(draft)
		_toggle("Adaptive fitted posture",bool(posture.enabled),_posture_property.bind("enabled"))
		for key in ["upright","strength","arms","head"]:
			_number({"upright":"Upright correction","strength":"Torso idle strength","arms":"Arm relaxation","head":"Head animation follow"}[key],float(posture[key]),0,1,_posture_property.bind(key))
	var choice:=OptionButton.new()
	for label in ["Automatic (player / authored)","Sandbox Player idle","Authored pose A / B","Native balance only","GTA IV authored idle"]:choice.add_item(label)
	choice.select(maxi(0,["auto","player","authored","native","gta4"].find(draft.get("idle_mode","auto"))))
	choice.item_selected.connect(_set_idle_mode);details.add_child(choice)
	_note("Automatic fitted posture adapts the standing cycle to your body proportions. Upright, torso, arms and head controls affect native muscle targets; balance and reactions retain control. Restart the preview after tuning.")
	var p:Vector3=Mods.v(pose_points[selected])
	for i in range(3):_number(["X","Y","Z"][i],p[i],-8,8,_set_axis.bind(i))
	_number("Bone twist (degrees)",rad_to_deg(float(pose_twists[selected])),-180,180,_set_twist)
	_button(details,"Save idle pose A",_save_idle.bind("a"));_button(details,"Save loop pose B",_save_idle.bind("b"))
	_button(details,"Load pose A",_load_idle.bind("a"));_button(details,"Load pose B",_load_idle.bind("b"))
	_button(details,"Remove loop pose B",_remove_idle_b);_button(details,"Remove custom idle",_remove_idle)
	var idle:Dictionary=draft.get("idle",{})
	_number("Pose influence",float(idle.get("strength",0.65)),0,1,_idle_property.bind("strength"))
	_number("Muscle tone (soft to firm)",float(idle.get("tone",0.30)),0,1,_idle_property.bind("tone"))
	_number("Idle damping ratio",float(idle.get("damping",0.72)),0.4,1.3,_idle_property.bind("damping"))
	_number("Leg follow (max .25)",float(idle.get("legs",0)),0,0.25,_idle_property.bind("legs"))
	_number("Loop seconds",float(idle.get("duration",3.0)),0.25,20,_idle_property.bind("duration"))
	_button(details,"Reset pose",_reset_pose);_button(details,"Undo",_undo);_button(details,"Test idle in Euphoria",_test_idle)
	_note("Pose A is the default. Optional B loops back to A. Idle is a native muscle target: balance and reactions retain priority. Lower-body strength defaults to zero.")
func _pose_rotations()->Array:
	return pose_rotation_override.duplicate(true) if pose_rotation_override.size()==21 else Author.authored_rotations(draft.bones,pose_points,pose_twists)
func _set_twist(value:float)->void:
	_record();pose_rotation_override.clear();pose_twists[selected]=deg_to_rad(value);_update_pose()
func _ensure_idle()->Dictionary:
	if not draft.has("idle") or draft.idle.is_empty():draft.idle={"a":_pose_rotations(),"strength":0.65,"tone":0.30,"damping":0.72,"legs":0.0,"duration":3.0}
	return draft.idle
func _idle_property(value:float,key:String)->void:_ensure_idle()[key]=value
func _save_idle(key:String)->void:
	_record();_ensure_idle()[key]=_pose_rotations();_text("Saved idle pose "+key.to_upper())
func _load_idle(key:String)->void:
	if not draft.get("idle",{}).has(key):_text("No saved pose "+key.to_upper());return
	pose_rotation_override=draft.idle[key].duplicate(true)
	var q:Array[Quaternion]=[]
	for x in draft.idle[key]:q.append(Author.quat(x))
	var points:=Author.positions(draft.bones,q,Mods.v(draft.bones[0]));pose_points=[]
	for i in range(21):pose_points.append(Mods.arr(points[i]))
	# Reconstruct twist around the desired bone axis so further editing keeps it.
	for i in range(21):
		var swing:=Quaternion(Mods.direction(draft.bones,i),Mods.direction(pose_points,i));var residual:Quaternion=q[i]*swing.inverse();var axis:Vector3=Mods.direction(pose_points,i)
		pose_twists[i]=wrapf(2.0*atan2(Vector3(residual.x,residual.y,residual.z).dot(axis),residual.w),-PI,PI)
	_update_pose();_refresh();overlay.queue_redraw()
func _remove_idle_b()->void:
	_record();if draft.has("idle"):draft.idle.erase("b")
	_text("Idle loop removed")
func _remove_idle()->void:
	_record();draft.erase("idle");_text("Custom idle removed; Automatic mode uses player idle")
func _test_idle()->void:_set_mode("Simulate");_start_test()
func _visibility_tools()->void:
	_toggle("Show model",show_mesh,func(on):show_mesh=on;_update_visibility())
	_toggle("Show bones",show_bones,func(on):show_bones=on;overlay.queue_redraw())
	_toggle("Show joints",show_joints,func(on):show_joints=on;overlay.queue_redraw())
	_toggle("Homer ghost volumes",show_reference,func(on):show_reference=on;_update_visibility())
	_toggle("Fitted ghost volumes",show_fitted,func(on):show_fitted=on;_update_visibility())
	_number("Ghost opacity",ghost_alpha,0.05,0.9,_set_ghost_alpha)
	_button(details,"Refresh fitted volumes",_fit_ghost)
	_note("Blue: original Homer. Green: fitted SDK body. Refresh fitted preview after changing joints. Body Binding displays the physical rest pose and fitted native volumes. Other tabs retain the source rig pose.")
func _update_visibility()->void:
	if is_instance_valid(model):model.visible=show_mesh
	if is_instance_valid(ghost_reference):ghost_reference.visible=show_reference and mode!="Simulate"
	if is_instance_valid(ghost_fitted):ghost_fitted.visible=(show_fitted and mode!="Simulate") or (mode=="Simulate" and live_collision_overlay and test_id>=0)
	_refresh_paint()
func _clear_ghost(root:Node3D)->void:
	if not is_instance_valid(root):return
	for n in root.get_children():root.remove_child(n);n.queue_free()
func _ghost_part(root:Node3D,p:Dictionary,at:Vector3,q:Quaternion,radius:float,half:float,color:Color)->void:
	var m:=MeshInstance3D.new()
	if p.get("boxed")!=null:
		var box:=BoxMesh.new();box.size=Mods.v(p.boxed)*2.0*radius/maxf(float(p.radius),0.001);m.mesh=box
	else:
		var cap:=CapsuleMesh.new();cap.radius=maxf(0.001,radius);cap.height=2.0*(maxf(half,0.0)+cap.radius);cap.radial_segments=10;cap.rings=5;m.mesh=cap
	var mat:=StandardMaterial3D.new();mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color(color,ghost_alpha);m.material_override=mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m);m.position=at;m.quaternion=q
func _ghost_joint(root:Node3D,at:Vector3,color:Color)->void:
	var m:=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=0.018;sphere.height=0.036;sphere.radial_segments=8;sphere.rings=4;m.mesh=sphere
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color=Color(color,ghost_alpha);m.material_override=mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m);m.position=at
func _reference_ghost()->void:
	_clear_ghost(ghost_reference)
	if kind!="character":return
	var d:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/homer-original.json"))
	if not d is Dictionary:return
	for p in d.build:
		var at:Vector3=Mods.ZUP*Mods.v(p.frame.pos);var q:Quaternion=(Mods.ZUP*Author.quat(p.frame.rot)).normalized()
		_ghost_part(ghost_reference,p,at,q,float(p.radius),float(p.half),Color("6abaff"))
		if p.get("parent")!=null:_ghost_joint(ghost_reference,at+q*Mods.v(p.anchor),Color("9be1ff"))
	_update_visibility()
func _fit_ghost()->void:
	if mode=="Simulate":_text("Stop simulation and open Rig to refresh volumes");return
	if not ClassDB.class_exists("DeliriumRuntime"):return
	var rt=ClassDB.instantiate("DeliriumRuntime")
	var path:String={"stock":"res://assets/homer-original.json","mixed":"res://assets/homer-gtaiv.json"}.get(host.character_profile,"res://assets/homer-gta1040.json")
	var profile:=FileAccess.get_file_as_string(path)
	var numbers:String=FileAccess.get_file_as_string("res://assets/gtaiv/number_profiles/"+host.number_profile+".txt") if host.number_profile!="stock" else ""
	if not rt.initialize_assets(profile,"","",numbers):_text("Fitted ghost runtime unavailable");return
	var fit:Dictionary=Binding.prepare_reference(rt,draft,host.rig,mods.make_mesh(data,draft.bones,draft)) if Binding.enabled(draft) else {}
	collision_report=fit.get("collision_report",{})
	var id:int=Binding.spawn(rt,draft,Vector3.ZERO,"Average",0,PackedFloat32Array(),fit) if Binding.enabled(draft) else rt.spawn_fitted(Vector3.ZERO,Mods.native_joints(draft),float(draft.get("weight",77)))
	if id<0:_text("Physical ghost unavailable (check matching SDK/bridge): "+str(rt.last_error()));return
	var dims:PackedFloat32Array=rt.body_dimensions(id);var frames:PackedFloat32Array=rt.part_frames(id)
	var d:Variant=JSON.parse_string(profile);_clear_ghost(ghost_fitted)
	if dims.size()==63 and frames.size()==147:
		for i in range(21):
			_ghost_part(ghost_fitted,d.build[i],Author.physical_pos(frames,i),Author.physical_rot(frames,i),dims[i*3+1],dims[i*3+2],Color("6ee7aa"))
			if fit.has("collider_edits") and d.build[i].get("boxed")!=null:
				var box:BoxMesh=ghost_fitted.get_child(i).mesh;box.size.y*=float(fit.collider_edits[i][4])/maxf(float(fit.collider_edits[i][3]),.001)
	# Body Binding must display the same relaxed native rest pose as the volumes,
	# not the original raised-arm import pose. Other editor tabs remain unchanged.
	if mode=="Body Binding" and not fit.is_empty() and Binding.enabled(draft):
		_build_pose();Binding.configure(pose_skeleton,model,fit,dims,frames,draft)
	rt.remove(id);show_fitted=true;_update_visibility();_refresh();_text("Mesh-fitted native body volumes refreshed" if fit.has("collider_edits") else "Fitted native body volumes refreshed")
func _set_ghost_alpha(value:float)->void:
	ghost_alpha=value
	for root in [ghost_reference,ghost_fitted]:
		for m in root.get_children():
			var c:Color=m.material_override.albedo_color;c.a=value;m.material_override.albedo_color=c

func _collision_summary()->String:
	if collision_report.is_empty():return "No automatic fit report."
	return "Mesh fit: %d/21 sampled parts; %d low-confidence defaults. Surface samples outside: %d → %d / %d. Non-neighbor capsule overlap proxy: %d → %d (not contact count)." % [collision_report.fitted,collision_report.uncertain,collision_report.stock_outside,collision_report.fitted_outside,collision_report.samples,collision_report.stock_overlap,collision_report.fitted_overlap]
func _live_collision_toggle(on:bool)->void:
	live_collision_overlay=on
	_clear_ghost(ghost_fitted)
	if on and test_runtime!=null and test_id>=0 and kind=="character":
		var dims:PackedFloat32Array=test_runtime.body_dimensions(test_id);var frames:PackedFloat32Array=test_runtime.part_frames(test_id)
		if dims.size()==63 and frames.size()==147:
			for i in range(21):
				_ghost_part(ghost_fitted,host.rig[i],Author.physical_pos(frames,i),Author.physical_rot(frames,i),dims[i*3+1],dims[i*3+2],Color("6ee7aa"))
				if test_fit.has("collider_edits") and host.rig[i].get("boxed")!=null:
					var box:BoxMesh=ghost_fitted.get_child(i).mesh;box.size.y*=float(test_fit.collider_edits[i][4])/maxf(float(test_fit.collider_edits[i][3]),.001)
	_update_visibility()
func _update_live_collisions()->void:
	if ghost_fitted.get_child_count()!=21:return
	var frames:PackedFloat32Array=test_runtime.part_frames(test_id)
	if frames.size()!=147 or not Mods.IdleDriver.finite_packet(frames):return
	for i in range(21):
		var n:Node3D=ghost_fitted.get_child(i);n.position=Author.physical_pos(frames,i);n.quaternion=Author.physical_rot(frames,i)

func _advanced_panel()->void:
	_button(details,"Import GLB",_choose_model)
	_button(details,"Use Fred model",_advanced_fred)
	_button(details,"Use selected in-game body",_advanced_stock)
	if data.is_empty():return
	var choice:=OptionButton.new()
	for i in range(data.surfaces.size()):choice.add_item("%d · %s"%[i+1,data.surfaces[i].get("name","Mesh")])
	choice.select(mesh_surface);choice.item_selected.connect(func(i):mesh_surface=i;_refresh());details.add_child(choice)
	var brushes:=OptionButton.new()
	for name in ["Select","Orbit","Inflate","Deflate","Smooth","Flatten","Grab"]:brushes.add_item(name)
	brushes.select(["Select","Orbit","Inflate","Deflate","Smooth","Flatten","Grab"].find(sculpt_brush));brushes.item_selected.connect(func(i):sculpt_brush=brushes.get_item_text(i));details.add_child(brushes)
	_number("Brush radius (px)",brush_radius,5,120,func(v):brush_radius=v)
	_number("Brush strength",sculpt_strength,0.001,0.15,func(v):sculpt_strength=v)
	_toggle("Mirror X",mirror,func(v):mirror=v)
	_button(details,"Select all vertices",_select_surface);_button(details,"Clear selection",_clear_selection)
	for axis in range(3):
		_number("Scale "+["X","Y","Z"][axis],edit_scale[axis],0.05,8,func(v):edit_scale[axis]=v)
		_number("Move "+["X","Y","Z"][axis],edit_move[axis],-5,5,func(v):edit_move[axis]=v)
		_number("Rotate "+["X","Y","Z"][axis],edit_rotation[axis],-180,180,func(v):edit_rotation[axis]=v)
	_button(details,"Apply to selected vertices",_edit_transform)
	var color:=ColorPickerButton.new();color.text="Surface color";var m:Material=data.surfaces[mesh_surface].material
	color.color=m.albedo_color if m is StandardMaterial3D else Color.WHITE
	color.color_changed.connect(_edit_color);details.add_child(color)
	_button(details,"Undo mesh edit",_edit_undo.bind(false));_button(details,"Redo mesh edit",_edit_undo.bind(true))
	_button(details,"Export GLB",_advanced_export)
	_note("Drag to select or sculpt. Right drag or Orbit to rotate. Exported geometry is static; reimport for physical rig fitting. Original game assets remain unchanged.")
func _advanced_fred()->void:
	var packed:=load("res://assets/skins/fred.glb") as PackedScene
	if packed==null:return
	var root:=packed.instantiate();var doc:=GLTFDocument.new();var st:=GLTFState.new()
	if doc.append_from_scene(root,st)==OK:
		var buf:=doc.generate_buffer(st)
		if load_bytes(buf,"Fred editable"): _set_mode("Advanced Editor")
	root.free()
func _advanced_stock()->void:
	if not host.agents.has(host.selected):_text("Select an in-game character before opening the editor.");return
	var root:=Node3D.new()
	var actor:Dictionary=host.agents[host.selected]
	for source in actor.nodes:
		if not is_instance_valid(source) or source.mesh==null:continue
		var copy:=MeshInstance3D.new();copy.name=source.name;copy.mesh=source.mesh;copy.material_override=source.material_override;root.add_child(copy);copy.transform=source.global_transform
		copy.owner=root
	var doc:=GLTFDocument.new();var st:=GLTFState.new()
	if doc.append_from_scene(root,st)==OK:
		if load_bytes(doc.generate_buffer(st),"Editable body"):_set_mode("Advanced Editor")
	root.free()
func _edit_record()->void:
	edit_history.append(data.surfaces.duplicate(true))
	if edit_history.size()>16:edit_history.pop_front()
	edit_redo.clear()
func _edit_rebuild()->void:
	edit_dirty=true;model.mesh=mods.make_mesh(data);paint.reset();overlay.queue_redraw()
func _edit_undo(redo:bool)->void:
	var from:Array=edit_redo if redo else edit_history
	var to:Array=edit_history if redo else edit_redo
	if from.is_empty():return
	to.append(data.surfaces.duplicate(true));data.surfaces=from.pop_back();_edit_rebuild()
func _edit_transform()->void:
	var a:Array=data.surfaces[mesh_surface].a;var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var flags:=_selection_for(mesh_surface)
	var center:=Vector3.ZERO;var count:=0
	for i in range(pts.size()):
		if flags[i]:center+=pts[i];count+=1
	if count==0:_text("Select vertices first");return
	center/=count;_edit_record();var b:=Basis.from_euler(edit_rotation*PI/180.0)
	for i in range(pts.size()):
		if flags[i]:pts[i]=center+b*((pts[i]-center)*edit_scale)+edit_move
	a[Mesh.ARRAY_VERTEX]=pts;Advanced.normals(a);_edit_rebuild()
func _edit_color(c:Color)->void:
	_edit_record();var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=0.85;data.surfaces[mesh_surface].material=m;_edit_rebuild()
func _sculpt_at(pos:Vector2)->void:
	last_brush_ms=Time.get_ticks_msec()
	var a:Array=data.surfaces[mesh_surface].a;var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	if a[Mesh.ARRAY_NORMAL]==null:Advanced.normals(a)
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var affected:=PackedInt32Array();var weights:=PackedFloat32Array();var center:=Vector3.ZERO
	for i in range(pts.size()):
		if camera.is_position_behind(pts[i]):continue
		var d:float=_project(pts[i]).distance_to(pos)
		if d<brush_radius:affected.append(i);weights.append(pow(1.0-d/brush_radius,2.0));center+=pts[i]
	if affected.is_empty():return
	center/=affected.size()
	var ref:=pts.duplicate();var symmetry:Dictionary={}
	if mirror:
		for i in range(ref.size()):symmetry[Vector3i((ref[i]*1000.0).round())]=i
	for j in range(affected.size()):
		var i:int=affected[j];var w:float=weights[j]*sculpt_strength
		match sculpt_brush:
			"Inflate":pts[i]+=n[i]*w
			"Deflate":pts[i]-=n[i]*w
			"Smooth":pts[i]=pts[i].lerp(center,minf(w*3.0,0.5))
			"Flatten":pts[i]-=n[i]*((pts[i]-center).dot(n[i]))*minf(w*5.0,0.5)
			"Grab":pts[i]+=_world_delta(pos,previous,pts[i])*weights[j]
		if mirror:
			var target:=Vector3(-ref[i].x,ref[i].y,ref[i].z)
			var k:int=symmetry.get(Vector3i((target*1000.0).round()),-1)
			if k>=0 and k!=i:
				var delta:Vector3=pts[i]-ref[i];pts[k]=ref[k]+Vector3(-delta.x,delta.y,delta.z)
	a[Mesh.ARRAY_VERTEX]=pts;Advanced.normals(a);_edit_rebuild()
func _advanced_export()->void:
	picker.file_mode=FileDialog.FILE_MODE_SAVE_FILE;picker.filters=PackedStringArray(["*.glb ; glTF binary"]);picker.current_file="EditedModel.glb";picker.set_meta("purpose","glb");picker.popup_centered_ratio(0.85)
