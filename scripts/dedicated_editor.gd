extends CanvasLayer
## A separate editor frontend over the actual native map world; never runs gameplay while editing.
const UI=preload("res://scripts/editor_theme.gd")
const Exchange=preload("res://scripts/map_exchange.gd")
const FlyPad=preload("res://scripts/editor_fly_pad.gd")
const OutlineUI=preload("res://scripts/experimental_ui.gd")
var outline_rail:PanelContainer
var outline_header:PanelContainer
var outline_props:PanelContainer
var outline_bottom:PanelContainer
var outline_buttons:Array[Button]=[]
var outline_original:Dictionary={}
var outline_toggle:Button
var outline_active:=false
var outline_open:=true
var outline_tween:Tween
var fly_pad
const PALETTE=[Color(0.48,0.70,0.87),Color(0.75,0.80,0.85),Color(0.66,0.80,0.74),Color(0.90,0.76,0.55),Color(0.66,0.65,0.84)]
var host
var menu
var maker
var root:Control
var view:TextureRect
var input_zone:Control
var name_field:LineEdit
var status:Label
var inspect:VBoxContainer
var picker:OptionButton
var category_cards:HBoxContainer
var active:bool=false
var testing:bool=false
var test_data:Dictionary={}
var test_button:Button
var mode:int=0
var tool:String="Move"
var snap:bool=true
var snap_size:float=0.25
var locked:bool=false
var pending:Array=[]
var drag:bool=false
var orbit:bool=false # look in place; no pivot orbit
var fly_held:Dictionary={}
var fly_speed:=8.0
var pointer_id:int=-1
var start_pos:Vector2
var last_pos:Vector2
var initial_position:Vector3
var initial_rotation:Vector3
var initial_size:Vector3
var depth:float=5.0
var anchor:Vector3=Vector3.ZERO
var drag_axis:int=-1
var axis_screen:Vector2=Vector2.ZERO
var axis_scale:float=1.0
var undo_stack:Array[Dictionary]=[]
var redo_stack:Array[Dictionary]=[]
var updating:bool=false
var axis_values:Array[SpinBox]=[]
var grid_before:bool=false
var saved_name:String=""
var dirty:bool=false
var gizmo:MeshInstance3D
var feature_resize=preload("res://scripts/anchored_resize.gd").new()
var resizing_feature:=false
var rotate_pad
var placement_cards:Array[Button]=[]
var place_finger:int=-2
var place_kind:String=""
var place_screen:=Vector2.ZERO
var place_start:=Vector2.ZERO
var place_release:bool=false
var place_preview:Node3D
var place_valid:bool=false
var place_at:=Vector3.ZERO
var placement_material:StandardMaterial3D
var rotation_history:bool=false
var export_busy:=false
var classic_theme:Theme
var experimental_theme:Theme
var editor_glass:Array[ColorRect]=[]
func setup(studio,frontend)->void:
	host=studio;menu=frontend;maker=host.map_maker;layer=101
	root=Control.new();classic_theme=UI.theme();root.theme=classic_theme;add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.hide()
	view=TextureRect.new();view.texture=host.render_view.get_texture();view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;view.stretch_mode=TextureRect.STRETCH_SCALE;view.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(view);view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GlassUI.capture(root,view)
	input_zone=Control.new();root.add_child(input_zone);input_zone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);input_zone.gui_input.connect(_view_input)
	var header:=_panel(root,Vector4(0,0,1,0),Vector4(12,10,-12,68));outline_header=header;var h:=HBoxContainer.new();header.add_child(h)
	var title:=Label.new();title.text="DELIRIUM  /  MAP EDITOR";title.add_theme_font_size_override("font_size",18);h.add_child(title)
	name_field=LineEdit.new();name_field.placeholder_text="Map name";name_field.size_flags_horizontal=Control.SIZE_EXPAND_FILL;h.add_child(name_field);name_field.text_changed.connect(func(v):maker.name_edit.text=v;dirty=true)
	_btn(h,"Save",_save);_btn(h,"Export",_export_dialog);_btn(h,"Play / Test",_test);_btn(h,"Maps",_exit_request)
	var rail:=_panel(root,Vector4(0,0,0,1),Vector4(12,82,76,-184));outline_rail=rail;var tools:=VBoxContainer.new();rail.add_child(tools)
	for entry in ["Select","Move","Rotate","Scale","Freecam","Lock","Undo","Redo","Delete"]:
		var b:=_btn(tools,"",_tool.bind(entry));b.icon=load("res://assets/ui/editor/tool_"+entry.to_lower()+".svg");b.expand_icon=true;b.tooltip_text=entry;b.custom_minimum_size=Vector2(44,44);UI.tool_style(b);GlassUI.tool_button(b,entry);outline_buttons.append(b)
	var right:=_panel(root,Vector4(1,0,1,1),Vector4(-250,82,-12,-12));outline_props=right;right.grow_horizontal=Control.GROW_DIRECTION_BEGIN;var rv:=VBoxContainer.new();right.add_child(rv);_label(rv,"PROPERTIES",18)
	status=_label(rv,"Select or add a block",13);status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var sc:=ScrollContainer.new();sc.size_flags_vertical=Control.SIZE_EXPAND_FILL;sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;rv.add_child(sc)
	inspect=VBoxContainer.new();inspect.size_flags_horizontal=Control.SIZE_EXPAND_FILL;sc.add_child(inspect)
	var toggle:=CheckButton.new();toggle.text="Grid snap";toggle.button_pressed=true;inspect.add_child(toggle);toggle.toggled.connect(func(v):snap=v)
	var step:=SpinBox.new();step.min_value=0.05;step.max_value=5;step.step=0.05;step.value=snap_size;step.prefix="Step ";inspect.add_child(step);step.value_changed.connect(func(v):snap_size=v)
	for label in ["Position (m)","Rotation (°)","Dimensions (m)"]:
		_label(inspect,label,14)
		for ax in ["X","Y","Z"]:
			var n:=SpinBox.new();n.min_value=0.1 if axis_values.size()>=6 else -360;n.max_value=30 if axis_values.size()>=6 else 360;n.step=0.05 if axis_values.size()<3 or axis_values.size()>=6 else 1;n.prefix=ax+" ";n.value=1 if axis_values.size()>=6 else 0;inspect.add_child(n);axis_values.append(n)
	_btn(inspect,"Apply transform",_apply)
	var zoom:=HBoxContainer.new();inspect.add_child(zoom);_btn(zoom,"Fly +",_zoom.bind(0.8));_btn(zoom,"Fly −",_zoom.bind(1.25))
	_label(inspect,"FREECAM • configurable PC movement",14)
	for row in [["Forward","Back"],["Left","Right"],["Down","Up"]]:
		var fly_row:=HBoxContainer.new();inspect.add_child(fly_row)
		for action in row:
			var b:=Button.new();b.text=str(action);b.focus_mode=Control.FOCUS_NONE;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.custom_minimum_size.y=40;fly_row.add_child(b)
			b.button_down.connect(_fly_hold.bind(str(action),true));b.button_up.connect(_fly_hold.bind(str(action),false))
	var colors:=HBoxContainer.new();inspect.add_child(colors)
	for c in PALETTE:
		var b:=_btn(colors,"",_color.bind(c));b.custom_minimum_size=Vector2(30,32);b.add_theme_stylebox_override("normal",UI.card(c,false,false,true))
	_btn(inspect,"Duplicate",_duplicate);_btn(inspect,"Freeze / dynamic",_toggle_frozen);_btn(inspect,"Materials & lighting",_advanced)
	var bottom:=_panel(root,Vector4(0,1,1,1),Vector4(90,-172,-264,-12));outline_bottom=bottom;var bv:=VBoxContainer.new();bottom.add_child(bv)
	var tabs:=HBoxContainer.new();bv.add_child(tabs)
	for cat in ["Blocks","Furniture","Props","Entities","Sources"]:_btn(tabs,cat,_category.bind(cat))
	var scroll:=ScrollContainer.new();scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;bv.add_child(scroll)
	category_cards=HBoxContainer.new();scroll.add_child(category_cards);_category("Blocks")
	test_button=Button.new();test_button.text="RETURN TO EDITOR";test_button.theme=UI.theme();test_button.custom_minimum_size=Vector2(190,44);add_child(test_button);test_button.position=Vector2(90,12);test_button.pressed.connect(_return_test);test_button.hide()
	fly_pad=FlyPad.new();root.add_child(fly_pad);fly_pad.size=Vector2(181,130)
	rotate_pad=preload("res://scripts/rotation_pad.gd").new();root.add_child(rotate_pad)
	placement_material=StandardMaterial3D.new();placement_material.albedo_color=Color(0.25,0.62,0.93,0.52);placement_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	outline_toggle=_btn(root,"⌃",_toggle_outline_tools);outline_toggle.custom_minimum_size=Vector2(44,44);outline_toggle.size=Vector2(44,44);outline_toggle.hide()
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:outline_toggle.add_theme_stylebox_override(state,OutlineUI.exact_style("reveal",state in ["pressed","hover_pressed"]))
	outline_toggle.add_theme_color_override("font_color",Color.WHITE);outline_toggle.add_theme_font_size_override("font_size",24);outline_toggle.rotation=0.0;outline_toggle.pivot_offset=Vector2(22,22)
	root.resized.connect(_resize);set_physics_process(false)
func _panel(parent:Control,a:Vector4,o:Vector4)->PanelContainer:
	var p:=PanelContainer.new();parent.add_child(p);p.anchor_left=a.x;p.anchor_top=a.y;p.anchor_right=a.z;p.anchor_bottom=a.w;p.offset_left=o.x;p.offset_top=o.y;p.offset_right=o.z;p.offset_bottom=o.w;return p
func _btn(parent:Control,title:String,action:Callable)->Button:
	var b:=Button.new();b.text=title;b.custom_minimum_size.y=40;b.focus_mode=Control.FOCUS_NONE;parent.add_child(b);b.pressed.connect(action);return b
func _label(parent:Control,t:String,sz:int)->Label:
	var l:=Label.new();l.text=t;l.add_theme_font_size_override("font_size",sz);parent.add_child(l);return l
func ensure_maker()->bool:
	if maker==null or host.runtime==null:return false
	if maker.panel==null:maker.build(host.map_panel)
	return true
func open_map(saved:String="")->void:
	if not ensure_maker():menu.selected_label.text="Native map editor unavailable";return
	host._set_session(0);maker.standalone=true;maker.enabled=true;host._set_stage("Empty")
	if not saved.is_empty():
		if not maker._read(maker.FOLDER+saved+".dmap.json",false):maker.standalone=false;maker.enabled=false;menu.selected_label.text="Could not load map";return
	else:
		var idx:=1;var proposed:="My map"
		while FileAccess.file_exists(maker.FOLDER+proposed+".dmap.json"):
			idx+=1;proposed="My map %d"%idx
		maker.name_edit.text=proposed
		host.map_graphics._set_config("enabled",true)
	saved_name=saved;undo_stack.clear();redo_stack.clear();dirty=saved.is_empty();_show()
func _show()->void:
	active=true;testing=false;test_button.hide();maker.enabled=true;maker.standalone=true;host.frontend_active=true;host.frontend_input_blocked=false;host.running=false;host._cancel_physical_controls();host.hud.hide();menu.root.hide();menu.hero.set_menu_active(false);menu.hero_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	host.render_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;grid_before=host.grid_visual.visible;host.grid_visual.visible=not host.map_graphics.values().enabled;host.target=Vector3(0,0.7,0);host.yaw=0.72;host.pitch=0.54;host.distance=12.0;host._update_camera()
	Exchange.restore_camera(host,{"camera":maker.saved_camera});name_field.text=maker.name_edit.text;root.show();host.has_floor_point=false;_freeze();_resize();_sync();set_physics_process(true)
func _freeze()->void:
	for b in host.props:
		if is_instance_valid(b):
			if not b.has_meta("editor_frozen"):b.set_meta("editor_frozen",b.freeze)
			b.freeze=true
func _toggle_outline_tools()->void:
	outline_open=not outline_open;outline_toggle.text="⌃" if outline_open else "⌄"
	if outline_tween!=null and outline_tween.is_valid():outline_tween.kill()
	outline_rail.show();outline_tween=root.create_tween();outline_tween.tween_property(outline_rail,"modulate:a",1.0 if outline_open else 0.0,0.22)
	if not outline_open:outline_tween.tween_callback(outline_rail.hide)
func _apply_outline()->void:
	var on:bool=bool(host.presentation_settings.values.get("experimental_ui",false))
	if on!=outline_active:
		outline_active=on
		_apply_editor_skin(on)
		for b in outline_buttons:
			if on:
				var st:Dictionary={"art":b.icon,"max":b.get_theme_constant("icon_max_width"),"min":b.custom_minimum_size}
				for state in ["normal","hover","pressed","hover_pressed","disabled"]:
					st[state]=b.get_theme_stylebox(state);b.add_theme_stylebox_override(state,OutlineUI.exact_style("rail_2",state in ["pressed","hover_pressed"]))
				outline_original[b]=st;b.icon=OutlineUI.white_art(b.icon);b.add_theme_constant_override("icon_max_width",17);b.custom_minimum_size=Vector2(35,35);b.rotation=0.0
				if b.has_node("FrostedBackdrop"):b.get_node("FrostedBackdrop").hide()
			else:
				for state in ["normal","hover","pressed","hover_pressed","disabled"]:b.add_theme_stylebox_override(state,outline_original[b][state])
				b.custom_minimum_size=outline_original[b].min;b.icon=outline_original[b].art;b.add_theme_constant_override("icon_max_width",outline_original[b].max);GlassUI.tool_button(b,b.tooltip_text)
				if b.has_node("FrostedBackdrop"):b.get_node("FrostedBackdrop").visible=GlassUI.enabled
		if on:
			outline_rail.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
			outline_rail.anchor_left=1;outline_rail.anchor_right=1;outline_rail.offset_left=-51;outline_rail.offset_right=-12
			outline_props.offset_left=-356;outline_props.offset_right=-72;outline_bottom.offset_left=12;outline_bottom.offset_right=-370;outline_header.offset_right=-70
		else:
			outline_rail.remove_theme_stylebox_override("panel");outline_rail.anchor_left=0;outline_rail.anchor_right=0;outline_rail.offset_left=12;outline_rail.offset_right=76
			outline_props.offset_left=-250;outline_props.offset_right=-12;outline_bottom.offset_left=90;outline_bottom.offset_right=-264;outline_header.offset_right=-12;outline_rail.modulate.a=1;outline_rail.show();outline_open=true
		outline_toggle.visible=on;fly_pad.experimental_outline=on;fly_pad.queue_redraw();rotate_pad.configure_exact(on,0.70 if on else 1.0,false)
	if on:
		outline_toggle.custom_minimum_size=Vector2(35,35);outline_toggle.size=Vector2(35,35);outline_toggle.add_theme_font_size_override("font_size",19);outline_toggle.position=Vector2(root.size.x-49,12)
		outline_rail.offset_top=68
func _resize()->void:
	if active:
		_apply_outline()
		host.render_view.size=Vector2i(view.size*host.render_scale).max(Vector2i(2,2))
		# Above the bottom catalogue and to the right of the left tool rail.
		var available:float=maxf(0.55,minf(1.0,minf((root.size.x-350.0)/230.0,(root.size.y-260.0)/150.0)))
		fly_pad.scale=Vector2.ONE*available*(0.80 if outline_active else 1.0)
		fly_pad.position=Vector2(18 if outline_active else 88,maxf(78,root.size.y-180.0-130.0*available))
		if is_instance_valid(rotate_pad):
			rotate_pad.scale=Vector2.ONE*available
			rotate_pad.position=Vector2(maxf(80,root.size.x-(332 if outline_active else 270)-rotate_pad.size.x*available),maxf(82,root.size.y-180-rotate_pad.size.y*available))
func _category(cat:String)->void:
	_cancel_placement();placement_cards.clear()
	for c in category_cards.get_children():category_cards.remove_child(c);c.queue_free()
	var names:Array={"Blocks":["Map block","Wall","Floor","Ceiling","Pillar","Stairs","Doorway","Window wall","Ramp","Platform","Sphere","Cylinder"],"Furniture":preload("res://scripts/construction_catalog.gd").FURNITURE,"Props":["Block","Heavy block","Crate","Barrel","Ball","Taxi"],"Entities":["Range target","Sandbox turret"],"Sources":["Damage block","Spike"]}[cat]
	for kind in names:
		var b:=_btn(category_cards,kind,_spawn.bind(kind));b.custom_minimum_size=Vector2(108,66);var icon_path:String="res://assets/ui/editor/"+str(kind).to_lower().replace(" ","_")+".svg";b.icon=load(icon_path) if ResourceLoader.exists(icon_path) else (load("res://assets/ui/editor/box.svg") if ResourceLoader.exists("res://assets/ui/editor/box.svg") else null);b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP;b.expand_icon=true
		b.set_meta("place_kind",kind);placement_cards.append(b)
		b.tooltip_text="Drag into the world or tap to place: "+str(kind)
func _fly_hold(action:String,on:bool)->void:
	if on:fly_held[action]=true
	else:fly_held.erase(action)
func _zoom(factor:float)->void:
	fly_speed=clampf(fly_speed/factor,1.0,40.0)
	status.text="Freecam speed: %.1f m/s"%fly_speed
func _camera_target()->void:
	host.target=host.cam.global_position-host.cam.global_basis.z*host.distance
func _fly_tick(dt:float)->void:
	var typing:bool=root.get_viewport().gui_get_focus_owner() is LineEdit
	var x:float=float(fly_held.has("Right"))-float(fly_held.has("Left"))
	var z:float=float(fly_held.has("Forward"))-float(fly_held.has("Back"))
	var y:float=float(fly_held.has("Up"))-float(fly_held.has("Down"))
	if is_instance_valid(fly_pad):
		x+=fly_pad.axis.x;z+=fly_pad.axis.y;y+=fly_pad.lift
	if not typing:
		x+=float(PCBindings.down("right"))-float(PCBindings.down("left"))
		z+=float(PCBindings.down("forward"))-float(PCBindings.down("back"))
		y+=float(PCBindings.down("up"))-float(PCBindings.down("down"))
	var travel:Vector3=(host.cam.global_basis.x*x-host.cam.global_basis.z*z+Vector3.UP*y).limit_length(1.0)
	if travel.length_squared()>0.00001:
		host.cam.global_position+=travel*fly_speed*dt*(2.5 if PCBindings.down("sprint") else 1.0);_camera_target()
func _snapshot()->Dictionary:
	var data:Dictionary=maker._map_data().duplicate(true);data.thumbnail="";return data
func _history()->void:
	undo_stack.append(_snapshot())
	if undo_stack.size()>24:undo_stack.pop_front()
	redo_stack.clear();dirty=true
func _restore(data:Dictionary)->void:
	maker.restore_data(data,false);name_field.text=maker.name_edit.text;_freeze();_sync();dirty=true
func _tool(t:String)->void:
	match t:
		"Undo":
			if not undo_stack.is_empty():redo_stack.append(_snapshot());_restore(undo_stack.pop_back())
		"Redo":
			if not redo_stack.is_empty():undo_stack.append(_snapshot());_restore(redo_stack.pop_back())
		"Delete":
			if maker._valid():_history();maker.delete_selected();_sync()
		"Lock":locked=not locked;_sync()
		_:tool=t;_sync()
func _spawn(kind:String)->void:
	var p:Vector3=host.picked_floor if host.has_floor_point else Vector3(host.target.x,0,host.target.z)
	if snap:p=p.snapped(Vector3.ONE*snap_size)
	if not host.has_floor_point and maker._valid():
		var half:Vector3=maker.selected.get_meta("half",Vector3.ONE*0.5);p=maker.selected.global_position+Vector3.RIGHT*(half.x+1.0);p.y=0
	_spawn_at(kind,p,Basis.IDENTITY)
func _spawn_at(kind:String,p:Vector3,orientation:Basis)->void:
	_history()
	var b:RigidBody3D
	if kind in maker.SHAPES:b=maker.spawn_geometry(kind,p)
	else:
		var n:int=host.props.size();host._spawn_prop(kind,p)
		if host.props.size()>n:b=host.props.back()
	if is_instance_valid(b):
		var half:Vector3=b.get_meta("half",Vector3.ONE*0.5)
		var basis:Basis=orientation*b.global_basis
		var height:float=absf(basis.x.y)*half.x+absf(basis.y.y)*half.y+absf(basis.z.y)*half.z
		b.global_basis=basis.orthonormalized();b.global_position=p+Vector3.UP*(height+0.02)
		maker.select(b);maker.set_color(PALETTE[(host.props.size()-1)%PALETTE.size()]);maker.refresh();maker._edited()
	_freeze();_sync()
func _sync()->void:
	status.text=tool+(" • Locked" if locked else "")+("\n"+str(maker.selected.get_meta("kind","Object")) if maker._valid() else "\nNo selection")
	if maker._valid():
		var b:RigidBody3D=maker.selected;var d:Vector3=b.get_meta("half",Vector3.ONE*0.5)*2.0
		for i in range(3):axis_values[i].set_value_no_signal(b.global_position[i]);axis_values[i+3].set_value_no_signal(b.rotation_degrees[i]);axis_values[i+6].set_value_no_signal(d[i])
	maker._outline_tick();_gizmo()
func _apply()->void:
	if not maker._valid() or locked:return
	_history()
	for i in range(3):maker.position_edit[i].value=axis_values[i].value;maker.rotation_edit[i].value=axis_values[i+3].value;maker.size_edit[i].value=axis_values[i+6].value
	maker.apply_transform();_sync()
func _color(c:Color)->void:
	if maker._valid():_history();maker.set_color(c);_sync()
func _duplicate()->void:
	if maker._valid():_history();maker.duplicate_selected();_freeze();_sync()
func _toggle_frozen()->void:
	if maker._valid():_history();maker.set_frozen(not bool(maker.selected.get_meta("editor_frozen",true)));_sync()
func _gizmo()->void:
	if not maker._valid() or tool=="Scale":
		if is_instance_valid(gizmo):gizmo.hide()
		return
	if not is_instance_valid(gizmo):
		gizmo=MeshInstance3D.new();var im:=ImmediateMesh.new()
		for i in range(3):
			var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.no_depth_test=true;mat.albedo_color=[Color(0.80,0.42,0.42),Color(0.35,0.72,0.50),Color(0.31,0.57,0.91)][i]
			var axis:=Vector3.ZERO;axis[i]=1.0;var side:=Vector3.ZERO;side[(i+1)%3]=0.12
			im.surface_begin(Mesh.PRIMITIVE_LINES,mat);im.surface_add_vertex(Vector3.ZERO);im.surface_add_vertex(axis);im.surface_add_vertex(axis);im.surface_add_vertex(axis*0.76+side);im.surface_add_vertex(axis);im.surface_add_vertex(axis*0.76-side);im.surface_end()
		gizmo.mesh=im;gizmo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;host.add_child(gizmo)
	var half:Vector3=maker.selected.get_meta("half",Vector3.ONE)
	gizmo.global_position=maker.selected.global_position;gizmo.scale=Vector3.ONE*maxf(1.0,half.length()*1.35);gizmo.show()
func _ray(p:Vector2)->Array:
	var v:Vector2=p/view.size.max(Vector2.ONE)*Vector2(host.render_view.size)
	return [host.cam.project_ray_origin(v),host.cam.project_ray_normal(v)]
func _cancel_placement()->void:
	place_finger=-2;place_kind="";place_release=false;place_valid=false
	if is_instance_valid(place_preview):place_preview.queue_free()
	place_preview=null
func _begin_placement(kind:String,p:Vector2,id:int)->void:
	place_kind=kind;place_start=p;place_screen=p;place_finger=id;place_release=false;place_valid=false
	place_preview=Node3D.new();host.add_child(place_preview);place_preview.hide()
	var catalog=preload("res://scripts/construction_catalog.gd")
	var dims:Vector3=catalog.dimensions(kind) if catalog.is_structure(kind) or catalog.is_dynamic(kind) else host._catalog_prop_size(kind)
	for spec in catalog.sections(kind,dims):
		var visual:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=spec[0];visual.mesh=mesh;visual.material_override=placement_material;visual.position=spec[1]+Vector3.UP*dims.y*0.5;visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;place_preview.add_child(visual)
func _card_at(p:Vector2)->String:
	for b in placement_cards:
		if not is_instance_valid(b) or not b.is_visible_in_tree() or not b.get_global_rect().has_point(p):continue
		var parent:Node=b.get_parent()
		while parent!=null:
			if parent is ScrollContainer and not parent.get_global_rect().has_point(p):return ""
			parent=parent.get_parent()
		return str(b.get_meta("place_kind",""))
	return ""
func _placement_event(e:InputEvent)->bool:
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=-1):
		var id:int=e.index if e is InputEventScreenTouch else -1
		if e.pressed and place_finger==-2:
			var kind:String=_card_at(e.position)
			if not kind.is_empty():_begin_placement(kind,e.position,id);return true
		elif not e.pressed and place_finger==id:
			place_screen=e.position
			if e is InputEventScreenTouch and e.canceled:_cancel_placement()
			else:place_release=true
			return true
	if (e is InputEventScreenDrag and place_finger==e.index) or (e is InputEventMouseMotion and e.device!=-1 and place_finger==-1):
		place_screen=e.position;return true
	return false
func _placement_tick(dt:float)->void:
	var axis:Vector3=rotate_pad.world_axis(host.cam)
	if is_instance_valid(place_preview):
		if axis.length_squared()>0.001:place_preview.global_rotate(axis.normalized(),axis.length()*dt*2.1)
		var local:Vector2=view.get_global_transform_with_canvas().affine_inverse()*place_screen
		var valid_screen:bool=local.x>(12 if outline_active else 80) and local.x<outline_props.position.x and local.y>70 and local.y<view.size.y-172
		place_valid=false
		if valid_screen:
			var ray:Array=_ray(local);var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ray[0],ray[0]+ray[1]*180.0))
			if not hit.is_empty() and Vector3(hit.normal).y>0.35:
				place_at=Vector3(hit.position)
				if snap:place_at=place_at.snapped(Vector3.ONE*snap_size)
				place_preview.global_position=place_at;place_valid=true
		place_preview.visible=place_valid
		if place_release:
			var kind:String=place_kind;var at:Vector3=place_at;var orientation:Basis=place_preview.global_basis;var ok:bool=place_valid;var tap:bool=place_start.distance_to(place_screen)<10.0
			_cancel_placement()
			if ok:_spawn_at(kind,at,orientation)
			elif tap:_spawn(kind)
		rotation_history=false
	elif maker._valid() and not locked and axis.length_squared()>0.001:
		if not rotation_history:_history();rotation_history=true
		maker.selected.global_rotate(axis.normalized(),axis.length()*dt*2.1);_sync();maker._edited()
	else:rotation_history=false
func _input(e:InputEvent)->void:
	if not active or export_busy:return
	if is_instance_valid(rotate_pad) and rotate_pad.consume(e):get_viewport().set_input_as_handled();return
	if _placement_event(e):get_viewport().set_input_as_handled();return
	if is_instance_valid(fly_pad) and fly_pad.consume(e):get_viewport().set_input_as_handled()
func _view_input(e:InputEvent)->void:
	if not active or export_busy:return
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:host.cam.global_position+=-host.cam.global_basis.z*(1.2 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1.2);_camera_target()
		elif e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and e.device!=-1:pending.append(["down" if e.pressed else "up",e.position,e.button_index==MOUSE_BUTTON_RIGHT])
	elif e is InputEventMouseMotion and e.device!=-1:pending.append(["move",e.position,false])
	elif e is InputEventScreenTouch:
		if e.pressed and pointer_id==-1:pointer_id=e.index;pending.append(["down",e.position,tool=="Freecam" or (is_instance_valid(fly_pad) and fly_pad.move_id>=0)])
		elif not e.pressed and pointer_id==e.index:pointer_id=-1;pending.append(["up",e.position,false])
	elif e is InputEventScreenDrag and pointer_id==e.index:pending.append(["move",e.position,false])
	input_zone.accept_event()
func _physics_process(_dt:float)->void:
	if not active or export_busy:return
	_fly_tick(_dt)
	_placement_tick(_dt)
	host._prop_ao_tick(_dt)
	for event in pending:
		var p:Vector2=event[1]
		match event[0]:
			"down":_down(p,event[2])
			"move":_move(p)
			"up":
				if drag:maker._edited();_sync()
				drag=false;orbit=false;resizing_feature=false
	pending.clear()
func _down(p:Vector2,right:bool)->void:
	start_pos=p;last_pos=p;orbit=right or tool=="Freecam"
	if orbit:return
	drag_axis=-1;resizing_feature=false
	# Axis handles are tested in screen space before the underlying object ray.
	if tool in ["Move","Rotate"] and maker._valid() and not locked and is_instance_valid(gizmo) and gizmo.visible:
		var centre:Vector2=host.cam.unproject_position(gizmo.global_position)*view.size/Vector2(host.render_view.size)
		var best:float=18.0
		for i in range(3):
			var axis:=Vector3.ZERO;axis[i]=gizmo.scale.x
			var tip:Vector2=host.cam.unproject_position(gizmo.global_position+axis)*view.size/Vector2(host.render_view.size)
			var d:float=p.distance_to(tip)
			if d<best and tip.distance_to(centre)>8:
				best=d;drag_axis=i;axis_screen=(tip-centre).normalized();axis_scale=gizmo.scale.x/tip.distance_to(centre)
		if drag_axis>=0:
			var selected_body:RigidBody3D=maker.selected
			_history();drag=true;initial_position=selected_body.global_position;initial_rotation=selected_body.rotation_degrees;initial_size=selected_body.get_meta("half",Vector3.ONE*0.5)*2.0;return
	var ray:=_ray(p);var origin:Vector3=ray[0];var dir:Vector3=ray[1]
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin+dir*180.0))
	if hit.is_empty():return
	var b:Variant=hit.collider
	if b is RigidBody3D and host.props.has(b):
		maker.select(b);_sync()
		if tool=="Select" or locked:return
		_history();drag=true;initial_position=b.global_position;initial_rotation=b.rotation_degrees;initial_size=b.get_meta("half",Vector3.ONE*0.5)*2.0;depth=origin.distance_to(hit.position);anchor=origin+dir*depth
		if tool=="Scale" and not b is VehicleBody3D and str(b.get_meta("kind",""))!="Gun":
			feature_resize.begin(b,hit.position,hit.normal,host.cam,p,view.size/Vector2(host.render_view.size));resizing_feature=true;status.text="Scale • "+feature_resize.label()+" • opposite side fixed"
	else:host.picked_floor=hit.position;host.has_floor_point=true;maker.selected=null;_sync()
func _move(p:Vector2)->void:
	var delta:=p-last_pos;last_pos=p
	if orbit:
		host.yaw-=delta.x*0.008;host.pitch=clampf(host.pitch+delta.y*0.008,-1.45,1.45)
		var forward:=Vector3(-sin(host.yaw)*cos(host.pitch),-sin(host.pitch),-cos(host.yaw)*cos(host.pitch))
		host.cam.look_at(host.cam.global_position+forward,Vector3.UP);_camera_target();return
	if not drag or not maker._valid():return
	var b:RigidBody3D=maker.selected;var displacement:=p-start_pos
	if resizing_feature:
		feature_resize.apply(b,maker,p,snap_size if snap else 0.0);_sync();status.text="Scale • "+feature_resize.label()+" • opposite side fixed";return
	if drag_axis>=0:
		var amount:float=displacement.dot(axis_screen)*axis_scale
		match tool:
			"Move":
				var pos:=initial_position;pos[drag_axis]+=amount
				if snap:pos[drag_axis]=snappedf(pos[drag_axis],snap_size)
				b.global_position=pos
			"Rotate":
				var rot:=initial_rotation;rot[drag_axis]+=displacement.dot(axis_screen)
				if snap:rot[drag_axis]=snappedf(rot[drag_axis],15.0)
				b.rotation_degrees=rot
			"Scale":
				var dims:=initial_size;dims[drag_axis]=clampf(dims[drag_axis]+amount,0.1,30.0)
				if snap:dims[drag_axis]=clampf(snappedf(dims[drag_axis],snap_size),0.1,30.0)
				if not b is VehicleBody3D and str(b.get_meta("kind",""))!="Gun":maker._resize(b,dims)
		_sync();return
	match tool:
		"Move":
			var ray:=_ray(p);var at:Vector3=initial_position+(ray[0]+ray[1]*depth-anchor);b.global_position=at.snapped(Vector3.ONE*snap_size) if snap else at
		"Rotate":
			var rot:=initial_rotation+Vector3(displacement.y*0.5,displacement.x*0.5,0);b.rotation_degrees=rot.snapped(Vector3.ONE*15) if snap else rot
		"Scale":
			var dims:Vector3=(initial_size*exp(displacement.x*0.008)).clamp(Vector3.ONE*0.1,Vector3.ONE*30)
			if not b is VehicleBody3D and str(b.get_meta("kind",""))!="Gun":maker._resize(b,dims.snapped(Vector3.ONE*snap_size).clamp(Vector3.ONE*0.1,Vector3.ONE*30) if snap else dims)
	_sync()
func _save()->bool:
	var safe:=name_field.text.strip_edges().validate_filename()
	if safe.is_empty():status.text="Enter a map name";return false
	if safe!=saved_name and FileAccess.file_exists(maker.FOLDER+safe+".dmap.json"):
		status.text="Name already exists. Choose another name.";return false
	maker.name_edit.text=safe;maker.saved_thumbnail=Exchange.preview(host) if DisplayServer.get_name()!="headless" else maker.saved_thumbnail;DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(maker.FOLDER))
	if not maker._write(maker._path()):status.text="Save failed";return false
	saved_name=safe;dirty=false;status.text="Saved • "+safe;return true
func _apply_editor_skin(on:bool)->void:
	if experimental_theme==null:
		experimental_theme=menu.dark_catalog_theme.duplicate(true) as Theme
		for cls in ["PanelContainer","Panel"]:
			var panel_style:=StyleBoxFlat.new();panel_style.bg_color=Color(0.035,0.035,0.045,0.70);panel_style.border_color=Color(0.7,0.7,0.72,0.25);panel_style.set_border_width_all(1);panel_style.set_content_margin_all(8)
			experimental_theme.set_stylebox("panel",cls,panel_style)
		for region in [outline_header,outline_props,outline_bottom]:
			var plate:=ColorRect.new();plate.mouse_filter=Control.MOUSE_FILTER_IGNORE;plate.show_behind_parent=true
			var mat:=ShaderMaterial.new();mat.shader=preload("res://assets/ui/glass/backdrop.gdshader");mat.set_shader_parameter("corner",0.0);mat.set_shader_parameter("blur_px",10.0);plate.material=mat
			region.add_child(plate,false,Node.INTERNAL_MODE_FRONT);plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);plate.resized.connect(func():mat.set_shader_parameter("dimensions",plate.size.max(Vector2.ONE)));editor_glass.append(plate)
	root.theme=experimental_theme if on else classic_theme
	for spin in axis_values+[inspect.get_child(1)]:
		if spin is SpinBox:
			var edit:LineEdit=spin.get_line_edit()
			for key in ["normal","read_only","focus"]:
				if on:edit.add_theme_stylebox_override(key,experimental_theme.get_stylebox(key,"LineEdit"))
				else:edit.remove_theme_stylebox_override(key)
			if on:edit.add_theme_color_override("font_color",Color.WHITE)
			else:edit.remove_theme_color_override("font_color")
	for plate in editor_glass:plate.visible=on and GlassUI.enabled
	_refresh_editor_glass(root,on)
	_refresh_editor_glass.call_deferred(root,on)
func _refresh_editor_glass(node:Node,on:bool)->void:
	var glass:=node.get_node_or_null("FrostedBackdrop")
	if glass!=null:glass.visible=not on and GlassUI.enabled
	for child in node.get_children():_refresh_editor_glass(child,on)
func _export_dialog()->void:
	if export_busy or not active:return
	var safe:=name_field.text.strip_edges().validate_filename()
	if safe.is_empty():status.text="Enter a map name";return
	export_busy=true;_cancel_placement();maker.name_edit.text=safe
	var pose:=Exchange.camera(host)
	var was_visible:bool=is_instance_valid(gizmo) and gizmo.visible
	if is_instance_valid(gizmo):gizmo.hide()
	if DisplayServer.get_name()!="headless":
		await get_tree().process_frame;await RenderingServer.frame_post_draw
	var data:Dictionary=maker._map_data();data.camera=pose;data.thumbnail=Exchange.preview(host)
	if is_instance_valid(gizmo):gizmo.visible=was_visible
	var dialog:=FileDialog.new();dialog.title="Export portable map";dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE;dialog.filters=PackedStringArray(["*.phoriamap ; Phoria map"]);dialog.current_dir=ProjectSettings.globalize_path("user://");dialog.current_file=safe+Exchange.EXT
	root.add_child(dialog);dialog.file_selected.connect(func(path:String):
		status.text="Exported • "+safe if Exchange.export_map(path,data) else "Map export failed";export_busy=false;dialog.queue_free())
	dialog.canceled.connect(func():export_busy=false;dialog.queue_free());dialog.popup_centered_ratio(0.85)
func _test()->void:
	if not _save():return
	test_data=_snapshot();mode=menu.launch_mode;_hide_editor()
	if not maker.restore_data(test_data,false):
		_show();status.text="Map could not be restored for test";return
	host.presentation_settings.apply(host);host._set_session(mode);menu.launched=true;menu.previous_running=true;menu._enter_game();testing=true;test_button.show()
func _hide_editor()->void:
	_cancel_placement()
	if is_instance_valid(rotate_pad):rotate_pad.clear()
	active=false;set_physics_process(false);root.hide();maker.enabled=false;maker.standalone=false;maker._outline_tick()
	if is_instance_valid(gizmo):gizmo.hide()
	host.grid_visual.visible=grid_before;drag=false;orbit=false;pending.clear();pointer_id=-1;fly_held.clear();fly_pad.clear()
func _return_test()->void:
	if not testing:return
	host._set_session(0);var restored:bool=maker.restore_data(test_data,false);dirty=false;_show()
	if not restored:status.text="Some objects could not be restored from the test snapshot."
func _exit_request()->void:
	if dirty:
		var d:=ConfirmationDialog.new();d.title="Leave map editor?";d.dialog_text="Unsaved changes will be discarded.";d.ok_button_text="Discard";root.add_child(d);d.confirmed.connect(func():d.queue_free();_exit());d.canceled.connect(d.queue_free);d.popup_centered();return
	_exit()
func _exit()->void:
	_hide_editor();host._set_stage("Empty");menu.froze_props.clear();menu.launched=false;host.frontend_active=false;menu.show_menu()
	if not saved_name.is_empty() and FileAccess.file_exists(maker.FOLDER+saved_name+".dmap.json"):menu._select_map("Custom: "+saved_name)
func _advanced()->void:
	host.map_graphics.sync_ui()
	_history()
	# Reuse the original editor fields, including motion, welds and JSON export/import.
	var win:=Window.new();win.title="Advanced map tools";win.size=Vector2i(400,540);win.transient=true;win.exclusive=true;add_child(win)
	var scroll:=ScrollContainer.new();win.add_child(scroll);scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var old:Node=maker.panel.get_parent();maker.panel.reparent(scroll,false);maker.panel.show()
	win.close_requested.connect(func():maker.panel.reparent(old,false);win.queue_free();name_field.text=maker.name_edit.text;_freeze();_sync());win.popup_centered()
