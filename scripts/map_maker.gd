extends RefCounted
## Editable scene objects share Godot prop bodies and native NM collision proxies.
const FOLDER="user://maps/"
const Exchange=preload("res://scripts/map_exchange.gd")
var saved_camera:Dictionary={}
var saved_thumbnail:String=""
const Construction=preload("res://scripts/construction_catalog.gd")
const SHAPES=["Box","Sphere","Cylinder","Ramp","Spike","Damage block","Range target","Sandbox turret","Platform","Taxi","Map block","Wall","Floor","Ceiling","Pillar","Stairs","Doorway","Window wall"]
var host
var panel:VBoxContainer
var standalone:bool=false
var enabled:bool=false
var preview:bool=false
var selected:RigidBody3D
var dragging:bool=false
var drag_offset:Vector3=Vector3.ZERO
var drag_hit:Vector3=Vector3.ZERO
var drag_transform:Transform3D
var drag_dims:Vector3=Vector3.ONE
var drag_picker:OptionButton
var spin_axis:OptionButton
var pins:Dictionary={}
var pin_cooldown:Dictionary={}
var turret_times:Dictionary={}

var outline:MeshInstance3D
var shape_picker:OptionButton
var object_picker:OptionButton
var name_edit:LineEdit
var map_picker:OptionButton
var motion_picker:OptionButton
var step_edit:SpinBox
var size_edit:Array[SpinBox]=[]
var position_edit:Array[SpinBox]=[]
var rotation_edit:Array[SpinBox]=[]
var color_edit:ColorPickerButton
var mass_edit:SpinBox
var seconds_edit:SpinBox
var power_edit:SpinBox
var speed_edit:SpinBox
var info:Label
var updating:bool=false
var weld_source:RigidBody3D
var welds:Array[Dictionary]=[]
var next_id:int=1
var poll:float=0.0
var action_clock:float=0.0
var last_hit:Dictionary={}
var stage_base:String="Room"
var editor_objects:int=0
var feature_resize=preload("res://scripts/anchored_resize.gd").new()
var resizing_feature:=false
func _init(studio)->void:host=studio
func _label(parent:Control,text_value:String)->Label:
	var l:=Label.new();l.text=text_value;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(l);return l
func _btn(parent:Control,text_value:String,action:Callable)->void:
	host._button(parent,text_value,action)
func _number(parent:Control,caption:String,lo:float,hi:float,value:float,step:float)->SpinBox:
	_label(parent,caption);var n:=SpinBox.new();n.min_value=lo;n.max_value=hi;n.step=step;n.value=value;parent.add_child(n);return n
func build(tab:VBoxContainer)->void:
	panel=tab;_label(tab,"MAP MAKER • create / edit / play / save")
	var toggle:=CheckButton.new();toggle.text="Edit objects by clicking / dragging";tab.add_child(toggle);toggle.toggled.connect(set_enabled)
	drag_picker=OptionButton.new();tab.add_child(drag_picker)
	for mode in ["Drag to move","Drag to rotate","Drag face / edge / corner to resize"]:drag_picker.add_item(mode)
	var sim:=CheckButton.new();sim.text="Preview motion / enable hazards during timeline playback";tab.add_child(sim);sim.toggled.connect(func(v:bool):preview=v)
	_label(tab,"Create geometry at camera target or the last picked floor point.")
	shape_picker=OptionButton.new();tab.add_child(shape_picker)
	for shape in SHAPES:shape_picker.add_item(shape)
	_btn(tab,"Create selected geometry",spawn_selected)
	_btn(tab,"Refresh object list",refresh)
	object_picker=OptionButton.new();tab.add_child(object_picker);object_picker.item_selected.connect(func(i:int):select(object_picker.get_item_metadata(i)))
	info=_label(tab,"Select an object to edit")
	var grid:=GridContainer.new();grid.columns=2;tab.add_child(grid)
	step_edit=_number(tab,"Nudge step (metres / 90° rotation multiplier)",0.01,10,0.25,0.01)
	for row in [["X",Vector3.RIGHT],["Y",Vector3.UP],["Z",Vector3.BACK]]:
		var axis:Vector3=row[1]
		_btn(grid,"Move "+str(row[0])+" +",nudge.bind(axis,false));_btn(grid,"Move "+str(row[0])+" −",nudge.bind(-axis,false))
		_btn(grid,"Turn "+str(row[0])+" +",nudge.bind(axis,true));_btn(grid,"Turn "+str(row[0])+" −",nudge.bind(-axis,true))
	for axis in ["X","Y","Z"]:position_edit.append(_number(tab,"Position "+axis,-100,100,0,0.05))
	for axis in ["X","Y","Z"]:rotation_edit.append(_number(tab,"Rotation "+axis+" (°)",-360,360,0,1))
	for axis in ["X","Y","Z"]:size_edit.append(_number(tab,"Size "+axis+" (m)",0.10,30,1,0.05))
	_btn(tab,"Apply position / rotation / size",apply_transform)
	color_edit=ColorPickerButton.new();tab.add_child(color_edit);color_edit.color_changed.connect(set_color)
	mass_edit=_number(tab,"Mass (kg)",0.1,3000,10,0.1);_btn(tab,"Apply mass",func():
		if _valid():
			if Construction.anchored(selected):_note("Map geometry is permanently anchored");return
			selected.mass=clampf(mass_edit.value,0.5,45.0) if bool(selected.get_meta("bounded_prop",false)) else mass_edit.value;_edited())
	_btn(grid,"Freeze",set_frozen.bind(true));_btn(grid,"Unfreeze",set_frozen.bind(false))
	_btn(grid,"Float",set_float.bind(true));_btn(grid,"Gravity",set_float.bind(false))
	_btn(grid,"Duplicate",duplicate_selected);_btn(grid,"Delete",delete_selected)
	_btn(tab,"Weld: mark first object",mark_weld);_btn(tab,"Weld marked to selected",weld_selected);_btn(tab,"Remove selected welds",unweld_selected)
	_label(tab,"Looping object animation / autonomous taxi")
	motion_picker=OptionButton.new();tab.add_child(motion_picker)
	for n in ["None","Ping-pong A ↔ B","Spin on axis","Waypoint taxi"]:motion_picker.add_item(n)
	seconds_edit=_number(tab,"Loop duration (s)",0.25,120,4,0.25)
	spin_axis=OptionButton.new();tab.add_child(spin_axis)
	for axis in ["Spin around Y","Spin around X","Spin around Z"]:spin_axis.add_item(axis)
	speed_edit=_number(tab,"Spin speed (°/s) / taxi speed (m/s)",1,180,30,1)
	_btn(tab,"Capture current transform as A",capture_endpoint.bind("a"));_btn(tab,"Capture current transform as B",capture_endpoint.bind("b"))
	_btn(tab,"Add waypoint at camera target",add_waypoint);_btn(tab,"Clear waypoints",clear_waypoints)
	_btn(tab,"Apply loop / driving settings",apply_motion)
	power_edit=_number(tab,"Sandbox hazard damage per contact",0,50,10,1)
	_btn(tab,"Apply sandbox hazard strength",func():
		if _valid():selected.set_meta("map_power",power_edit.value);_edited())
	_btn(tab,"Release spike-held Homers",release_pins)
	_btn(tab,"Reset range scores",reset_scores)
	host.map_graphics.build(tab,self)
	_label(tab,"Named maps • portable JSON export/import")
	name_edit=LineEdit.new();name_edit.text="My map";name_edit.placeholder_text="Map name";tab.add_child(name_edit)
	map_picker=OptionButton.new();tab.add_child(map_picker);map_picker.item_selected.connect(func(i:int):name_edit.text=map_picker.get_item_text(i))
	_btn(tab,"New blank map",new_map);_btn(tab,"Save named map",save_map);_btn(tab,"Load named map",load_map)
	_btn(tab,"Export map JSON…",export_dialog);_btn(tab,"Import map JSON…",import_dialog)
	_btn(tab,"Refresh saved maps",refresh_maps)
	refresh_maps()
func _valid()->bool:return is_instance_valid(selected) and host.props.has(selected) and (host.animator==null or not host.animator.recording)
func _note(s:String)->void:
	if is_instance_valid(info):info.text=s
	host._set_status(s)
func set_enabled(v:bool)->void:
	enabled=v;dragging=false
	if v:
		if host.session_mode not in [0,3]:host._set_session(0);host._open_named("Map maker")
		host._set_tool("Grab");refresh()
	else:_outline_tick()
func _id(b:RigidBody3D)->String:
	var key:String=str(b.get_meta("map_id",""))
	if key.is_empty():
		var used:Dictionary={}
		for other in host.props:
			if is_instance_valid(other):used[str(other.get_meta("map_id",""))]=true
		key="object_%d"%next_id;next_id+=1
		while used.has(key):key="object_%d"%next_id;next_id+=1
		b.set_meta("map_id",key)
	return key
func _refresh_selected()->void:
	# Animator can select/remove geometry before the Map Editor property controls are built.
	if not _valid() or position_edit.size()!=3 or rotation_edit.size()!=3 or size_edit.size()!=3 or not is_instance_valid(mass_edit):return
	updating=true
	var half:Vector3=selected.get_meta("half",Vector3.ONE*0.5)
	for i in range(3):
		position_edit[i].set_value_no_signal(selected.global_position[i]);rotation_edit[i].set_value_no_signal(selected.rotation_degrees[i]);size_edit[i].set_value_no_signal(half[i]*2)
	mass_edit.set_value_no_signal(selected.mass);power_edit.set_value_no_signal(float(selected.get_meta("map_power",10.0)))
	var m:MeshInstance3D=_mesh(selected)
	if m!=null and m.material_override is StandardMaterial3D:color_edit.color=m.material_override.albedo_color
	var motion:Dictionary=selected.get_meta("map_motion",{})
	motion_picker.select(clampi(int(motion.get("mode",0)),0,3));spin_axis.select(clampi(int(motion.get("axis",0)),0,2));seconds_edit.set_value_no_signal(float(motion.get("seconds",4.0)));speed_edit.set_value_no_signal(float(motion.get("speed",30.0)))
	updating=false
	_note("Selected: %s • %s • %d waypoints"%[str(selected.get_meta("kind","Object")),_id(selected),motion.get("waypoints",[]).size()])
func refresh()->void:
	if not is_instance_valid(object_picker):return
	object_picker.clear()
	for b in host.props:
		if not is_instance_valid(b):continue
		var key:String=_id(b);object_picker.add_item(str(b.get_meta("kind","Object"))+" / "+key);object_picker.set_item_metadata(object_picker.item_count-1,b)
		if b==selected:object_picker.select(object_picker.item_count-1)
	if not _valid() and object_picker.item_count>0:select(object_picker.get_item_metadata(0))
	elif _valid():_refresh_selected()
func select(b:Variant)->void:
	if not is_instance_valid(b) or not b is RigidBody3D or not host.props.has(b):return
	selected=b;_id(b);_refresh_selected();_outline_tick()
func _mesh(b:RigidBody3D)->MeshInstance3D:
	for n in b.get_children():
		if n is MeshInstance3D and not n.is_in_group("showcase_contact_ao"):return n
	return null
func _box_budget(extra:int)->bool:
	var count:int=0 if host.native_static_mesh else host.static_boxes.size()
	for b in host.props:
		if is_instance_valid(b):count+=8 if b.get_meta("kind","")=="Spike" else host._prop_collision_parts(b).size()
	return host.props.size()<host.MAX_PROPS and count+extra<=64
func spawn_selected()->void:
	if host.runtime==null or (host.animator!=null and host.animator.recording):return
	var at:Vector3=host.picked_floor if host.has_floor_point else Vector3(host.target.x,0,host.target.z)
	var b:RigidBody3D=spawn_geometry(shape_picker.get_item_text(shape_picker.selected),at)
	if b!=null:select(b);refresh();_edited()
func spawn_geometry(kind:String,at:Vector3)->RigidBody3D:
	if not _box_budget(Construction.count_for(kind)):_note("Native collision budget reached");return null
	if kind=="Taxi":
		var count:int=host.props.size();host._spawn_taxi(at)
		return host.props.back() if host.props.size()>count else null
	var b:=RigidBody3D.new();b.mass=12;b.freeze=true;b.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC;b.continuous_cd=true
	var mat:=PhysicsMaterial.new();mat.friction=1.0;mat.rough=true;b.physics_material_override=mat
	var dims:Vector3=Construction.dimensions(kind) if Construction.is_structure(kind) else Vector3.ONE
	match kind:
		"Ramp":dims=Vector3(3,0.35,4)
		"Platform":dims=Vector3(4,0.35,4)
		"Spike":dims=Vector3(0.6,1.0,0.6)
		"Range target":dims=Vector3(0.7,1.2,0.15)
		"Sandbox turret":dims=Vector3(0.7,0.8,0.7)
	b.set_meta("kind",kind);b.set_meta("map_geometry",true);b.set_meta("half",dims*0.5);b.set_meta("map_power",10.0);_id(b)
	var c:=CollisionShape3D.new();var mi:=MeshInstance3D.new();b.add_child(c);b.add_child(mi)
	var material:=StandardMaterial3D.new();material.albedo_color=Color(0.35,0.57,0.70) if kind not in ["Spike","Damage block","Sandbox turret"] else Color(0.75,0.25,0.20);mi.material_override=material
	if kind=="Spike":
		material.albedo_color=Color("9299a2");material.metallic=.68;material.roughness=.32
		b.continuous_cd=true
	host.add_child(b);b.global_position=at+Vector3.UP*(dims.y*0.5+0.02);host.props.append(b);_resize(b,dims)
	if kind=="Ramp":b.rotation.x=-0.30
	if kind=="Sandbox turret":
		var head:=Node3D.new();head.name="TurretHead";b.add_child(head);head.position.y=dims.y*0.4
		var visual:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(0.18,0.18,0.55);visual.mesh=box;visual.position.z=-0.28
		var turret_mat:=StandardMaterial3D.new();turret_mat.albedo_color=Color(0.23,0.26,0.29);visual.material_override=turret_mat;head.add_child(visual)
	host._attach_prop_shadow(b)
	return b
func _resize(b:RigidBody3D,dims:Vector3)->void:
	if b is VehicleBody3D:return
	var kind:String=str(b.get_meta("kind","Box"));var c:CollisionShape3D;var m:MeshInstance3D=_mesh(b)
	for child in b.get_children():
		if child is CollisionShape3D:c=child;break
	if c==null or m==null:return
	dims=Vector3(clampf(dims.x,0.1,30),clampf(dims.y,0.1,30),clampf(dims.z,0.1,30))
	if kind!="Spike" and ((Construction.is_structure(kind) and Construction.anchored(b)) or kind in Construction.FURNITURE):
		Construction.rebuild(b,kind,dims,m.material_override)
		if bool(b.get_meta("bounded_prop",false)):b.mass=Construction.mass_for(kind,dims)
		return
	if bool(b.get_meta("bounded_prop",false)):b.mass=Construction.mass_for(kind,dims)
	if kind in ["Sphere","Ball","Wrecking ball","Small ball","Large ball"]:
		var diameter:float=maxf(dims.x,maxf(dims.y,dims.z));dims=Vector3.ONE*diameter
		var sh:=SphereShape3D.new();sh.radius=diameter*0.5;c.shape=sh
		var mesh:=SphereMesh.new();mesh.radius=sh.radius;mesh.height=diameter;mesh.radial_segments=20;mesh.rings=10;m.mesh=mesh
	elif kind in ["Cylinder","Barrel","Traffic barrel","Spike"]:
		var diameter:float=maxf(dims.x,dims.z);dims.x=diameter;dims.z=diameter
		if kind=="Spike":
			b.remove_meta("construction_parts")
			var shape:=ConvexPolygonShape3D.new();var points:=PackedVector3Array([Vector3(0,dims.y*0.5,0)])
			for j in range(12):points.append(Vector3(cos(j*TAU/12)*diameter*0.5,-dims.y*0.5,sin(j*TAU/12)*diameter*0.5))
			shape.points=points;c.shape=shape
		else:
			var shape:=CylinderShape3D.new();shape.radius=diameter*0.5;shape.height=dims.y;c.shape=shape
		var mesh:=CylinderMesh.new();mesh.top_radius=0.0 if kind=="Spike" else diameter*0.5;mesh.bottom_radius=diameter*0.5;mesh.height=dims.y;mesh.radial_segments=20;m.mesh=mesh
	else:
		var shape:=BoxShape3D.new();shape.size=dims;c.shape=shape
		var mesh:=BoxMesh.new();mesh.size=dims;m.mesh=mesh
	b.set_meta("half",dims*0.5)
func _edited()->void:
	if host.skate!=null:host.skate.request_prewarm()
	host.box_cache_count=-1
	if host.runtime!=null:host._sync_boxes()
	if host.animator!=null and host.animator.entered:host.animator._changed()
	_outline_tick()
func nudge(axis:Vector3,rot:bool)->void:
	if not _valid():return
	if rot:selected.rotate(axis,step_edit.value*PI/2)
	else:selected.global_position+=axis*step_edit.value
	selected.sleeping=false;_refresh_selected();_edited()
func apply_transform()->void:
	if not _valid():return
	selected.global_position=Vector3(position_edit[0].value,position_edit[1].value,position_edit[2].value)
	selected.rotation_degrees=Vector3(rotation_edit[0].value,rotation_edit[1].value,rotation_edit[2].value)
	if not selected is VehicleBody3D and str(selected.get_meta("kind",""))!="Gun":_resize(selected,Vector3(size_edit[0].value,size_edit[1].value,size_edit[2].value))
	selected.sleeping=false;_edited();_refresh_selected()
func set_color(value:Color)->void:
	if updating or not _valid():return
	var m:MeshInstance3D=_mesh(selected)
	if m==null:return
	if selected.has_meta("map_surface"):
		var surface:Dictionary=selected.get_meta("map_surface").duplicate(true);surface.tint=value.to_html(false);host.map_graphics.apply_surface(selected,surface);_edited();return
	var mat:=StandardMaterial3D.new();mat.albedo_color=value;m.material_override=mat
	if selected.has_meta("construction_parts"):
		for child in selected.get_children():
			if child is MeshInstance3D and not child.is_in_group("showcase_contact_ao"):child.material_override=mat
	_edited()
func set_frozen(v:bool)->void:
	if _valid():
		if Construction.anchored(selected):selected.freeze=true;selected.set_meta("editor_frozen",true);_note("Map geometry stays anchored");return
		if standalone:selected.set_meta("editor_frozen",v)
		selected.freeze=true if standalone else v;selected.sleeping=false;_edited()
func set_float(v:bool)->void:
	if _valid():
		if Construction.anchored(selected):_note("Map geometry stays anchored");return
		selected.gravity_scale=0.0 if v else 1.0
		if standalone:selected.set_meta("editor_frozen",false)
		selected.freeze=standalone;selected.sleeping=false;_edited()
func pick(from:Vector3,direction:Vector3)->bool:
	if (host.animator!=null and host.animator.recording) or not enabled or not is_instance_valid(host.drawer) or not host.drawer.visible or host.drawer_tabs.current_tab!=host.tab_index.get("Map maker",-1) or host.tool!="Grab":return false
	var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+direction*150.0))
	if hit.is_empty():return true
	var b:Variant=hit["collider"]
	if b is RigidBody3D and host.props.has(b):
		select(b);refresh();dragging=true;selected.freeze=true;host.drag_depth=from.distance_to(hit["position"]);drag_offset=selected.global_position-hit["position"];drag_hit=hit["position"];drag_transform=selected.global_transform;drag_dims=selected.get_meta("half",Vector3.ONE*0.5)*2.0
		resizing_feature=drag_picker.selected==2 and not b is VehicleBody3D and str(b.get_meta("kind",""))!="Gun"
		if resizing_feature:feature_resize.begin(b,hit.position,hit.normal,host.cam,host.cam.unproject_position(hit.position),Vector2.ONE)
	else:host.picked_floor=hit["position"];host.has_floor_point=true
	return true
func drag_to(p:Vector3)->void:
	if not dragging or not _valid():return
	var delta:Vector3=p-drag_hit
	var mode:int=drag_picker.selected
	if mode==0:selected.global_position=p+drag_offset
	elif mode==1:
		var dx:float=delta.dot(host.cam.global_basis.x);var dy:float=delta.dot(host.cam.global_basis.y)
		selected.global_transform=Transform3D(Basis(Vector3.UP,dx*0.8)*Basis(host.cam.global_basis.x.normalized(),dy*0.8)*drag_transform.basis,drag_transform.origin)
	elif not selected is VehicleBody3D and str(selected.get_meta("kind",""))!="Gun":
		if resizing_feature:feature_resize.apply(selected,self,host.cam.unproject_position(p),0.05)
	host.box_cache_count=-1;_outline_tick()
func end_drag()->void:
	if dragging and _valid():_refresh_selected();_edited()
	dragging=false;resizing_feature=false
func _outline_tick()->void:
	var show_line:bool=(host.animator==null or not host.animator.recording) and enabled and _valid() and is_instance_valid(host.drawer) and (standalone or (host.drawer.visible and host.drawer_tabs.current_tab==host.tab_index.get("Map maker",-1)))
	if not show_line:
		if is_instance_valid(outline):outline.hide()
		return
	if not is_instance_valid(outline):
		outline=MeshInstance3D.new();var im:=ImmediateMesh.new();var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color(0.36,0.67,0.98);material.no_depth_test=true
		im.surface_begin(Mesh.PRIMITIVE_LINES,material)
		for axis in range(3):
			for a in [-1.0,1.0]:
				for b in [-1.0,1.0]:
					var v:=Vector3.ZERO;v[(axis+1)%3]=a;v[(axis+2)%3]=b;v[axis]=-1.0;im.surface_add_vertex(v);v[axis]=1.0;im.surface_add_vertex(v)
		im.surface_end();outline.mesh=im;outline.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;host.add_child(outline)
	outline.global_transform=Transform3D(selected.global_basis.scaled(selected.get_meta("half",Vector3.ONE*0.5)+Vector3.ONE*0.025),selected.global_position);outline.show()
func mark_weld()->void:
	if _valid():weld_source=selected;_note("First weld object marked; select another")
func weld_selected()->void:
	if _valid() and is_instance_valid(weld_source) and selected!=weld_source and host.props.has(weld_source):
		_create_weld(weld_source,selected);weld_source=null;_edited();_note("Objects welded with locked six-axis joint")
func _create_weld(a:RigidBody3D,b:RigidBody3D)->void:
	for w in welds:
		if (w["a"]==a and w["b"]==b) or (w["a"]==b and w["b"]==a):return
	var joint:=Generic6DOFJoint3D.new();host.add_child(joint);joint.global_position=(a.global_position+b.global_position)*0.5
	joint.node_a=joint.get_path_to(a);joint.node_b=joint.get_path_to(b);joint.exclude_nodes_from_collision=true
	for axis in ["x","y","z"]:
		joint.set("linear_limit_"+axis+"/enabled",true);joint.set("linear_limit_"+axis+"/lower_distance",0.0);joint.set("linear_limit_"+axis+"/upper_distance",0.0)
		joint.set("angular_limit_"+axis+"/enabled",true);joint.set("angular_limit_"+axis+"/lower_angle",0.0);joint.set("angular_limit_"+axis+"/upper_angle",0.0)
	welds.append({"a":a,"b":b,"joint":joint})
func unweld_selected()->void:
	for i in range(welds.size()-1,-1,-1):
		var w:Dictionary=welds[i]
		if w["a"]==selected or w["b"]==selected:
			if is_instance_valid(w["joint"]):w["joint"].queue_free()
			welds.remove_at(i)
func delete_selected()->void:
	if not _valid():return
	unweld_selected();host._release_all_taxi_holds();release_spike_pins(selected)
	if host.taxi==selected:host.taxi=null;host.taxi_drive=false
	host.props.erase(selected);selected.queue_free();selected=null;refresh();_edited()
func duplicate_selected()->void:
	if not _valid():return
	var row:Dictionary=describe(selected);row.erase("id");var p:Array=row["position"];p[0]+=1.0;row["motion"]={}
	var b:RigidBody3D=restore(row)
	if b!=null:select(b);refresh();_edited()
func _v(v:Vector3)->Array:return [v.x,v.y,v.z]
func _vec(v:Variant,default_value:Vector3=Vector3.ZERO)->Vector3:
	if not v is Array or v.size()!=3:return default_value
	for x in v:
		if not (x is int or x is float) or not is_finite(float(x)):return default_value
	return Vector3(float(v[0]),float(v[1]),float(v[2]))
func _transform(b:Node3D)->Dictionary:return {"position":_v(b.global_position),"rotation":_v(b.rotation_degrees)}
func _decode(t:Dictionary)->Transform3D:
	return Transform3D(Basis.from_euler(_vec(t.get("rotation",[]))*PI/180.0),_vec(t.get("position",[])))
func capture_endpoint(key:String)->void:
	if not _valid():return
	var m:Dictionary=selected.get_meta("map_motion",{});m[key]=_transform(selected);selected.set_meta("map_motion",m);_note("Captured endpoint "+key.to_upper());_edited()
func add_waypoint()->void:
	if not _valid():return
	var m:Dictionary=selected.get_meta("map_motion",{});var points:Array=m.get("waypoints",[])
	if points.size()<32:points.append(_v(Vector3(host.target.x,0.0,host.target.z)))
	m["waypoints"]=points;selected.set_meta("map_motion",m);_refresh_selected();_edited()
func clear_waypoints()->void:
	if _valid():
		var m:Dictionary=selected.get_meta("map_motion",{});m["waypoints"]=[];selected.set_meta("map_motion",m);_refresh_selected();_edited()
func apply_motion()->void:
	if not _valid():return
	var m:Dictionary=selected.get_meta("map_motion",{});var mode:int=motion_picker.selected
	if mode==3 and not selected is VehicleBody3D:_note("Waypoint driving requires a Taxi");return
	if mode==1 and not (m.has("a") and m.has("b")):_note("Capture both A and B first");return
	if mode==3 and m.get("waypoints",[]).size()<2:_note("Add at least two waypoints");return
	if mode==2:m["a"]=_transform(selected)
	selected.remove_meta("map_velocity");selected.remove_meta("map_angular")
	m["mode"]=mode;m["axis"]=spin_axis.selected;m["seconds"]=seconds_edit.value;m["speed"]=speed_edit.value;selected.set_meta("map_motion",m);selected.set_meta("map_elapsed",0.0);selected.set_meta("map_waypoint",0)
	selected.freeze=Construction.anchored(selected) or mode in [1,2];selected.sleeping=false;_edited();_note("Motion settings applied")
func owns_motion(b:Variant)->bool:return is_instance_valid(b) and int(b.get_meta("map_motion",{}).get("mode",0))>0
func reset_motion()->void:
	for b in host.props:
		if is_instance_valid(b):
			b.set_meta("map_elapsed",0.0);b.set_meta("map_waypoint",0);b.remove_meta("map_velocity");b.remove_meta("map_angular")
			var m:Dictionary=b.get_meta("map_motion",{})
			if int(m.get("mode",0)) in [1,2] and m.has("a"):b.global_transform=_decode(m["a"])
func tick(dt:float,advance:bool)->void:
	_outline_tick()
	for i in range(welds.size()-1,-1,-1):
		var w:Dictionary=welds[i]
		if not is_instance_valid(w["a"]) or not is_instance_valid(w["b"]):
			if is_instance_valid(w["joint"]):w["joint"].queue_free()
			welds.remove_at(i)
	if not advance:return
	_tick_pins(dt)
	if enabled and not preview and host.session_mode!=3 and host.drawer.visible and host.drawer_tabs.current_tab==host.tab_index.get("Map maker",-1):return
	action_clock+=dt;poll+=dt
	var hazards:bool=poll>=0.20
	if hazards:poll=0.0
	for b in host.props:
		if not is_instance_valid(b):continue
		var m:Dictionary=b.get_meta("map_motion",{});var mode:int=int(m.get("mode",0))
		var timeline_owned:bool=false
		if host.session_mode==3 and host.animator!=null:
			var key:String=str(b.get_meta("animator_id",""))
			timeline_owned=host.animator.tracks.has(key) and not host.animator.tracks[key]["keys"].is_empty()
		if mode>0 and not timeline_owned and not (dragging and selected==b):
			var elapsed:float=float(b.get_meta("map_elapsed",0.0))+dt;b.set_meta("map_elapsed",elapsed)
			if mode in [1,2] and m.has("a"):
				var old:Transform3D=b.global_transform;var t:Transform3D=_decode(m["a"])
				if mode==1 and m.has("b"):
					var phase:float=fposmod(elapsed/maxf(0.25,float(m.get("seconds",4.0))),1.0);t=t.interpolate_with(_decode(m["b"]),1.0-absf(phase*2.0-1.0))
				else:
					var axis:Vector3=[Vector3.UP,Vector3.RIGHT,Vector3.BACK][clampi(int(m.get("axis",0)),0,2)]
					t.basis=Basis(axis,elapsed*deg_to_rad(float(m.get("speed",30.0))))*t.basis
				b.freeze=true;b.global_transform=t;b.set_meta("map_velocity",(t.origin-old.origin)/maxf(dt,0.001))
				var q:Quaternion=(t.basis.get_rotation_quaternion()*old.basis.get_rotation_quaternion().inverse()).normalized()
				if q.w<0:q=Quaternion(-q.x,-q.y,-q.z,-q.w)
				b.set_meta("map_angular",q.get_axis()*q.get_angle()/maxf(dt,0.001) if absf(q.w)<0.99999 else Vector3.ZERO)
			elif mode==3 and b is VehicleBody3D and not (host.taxi_drive and host.taxi==b):
				var points:Array=m.get("waypoints",[])
				if points.size()>=2:
					var i:int=int(b.get_meta("map_waypoint",0))%points.size();var d:Vector3=_vec(points[i])-b.global_position;d.y=0
					if d.length()<2.5:i=(i+1)%points.size();b.set_meta("map_waypoint",i);d=_vec(points[i])-b.global_position;d.y=0
					var local:Vector3=b.global_basis.inverse()*d.normalized();b.freeze=false;b.drive(Vector2(clampf(-local.x*2.0,-1,1),0.65 if local.z>0.15 else 0.30),clampf(float(m.get("speed",6.0)),2,12),dt,false)
		if (hazards or b.get_meta("kind","")=="Spike") and (host.session_mode!=3 or preview):_hazard(b)
func _hazard(b:RigidBody3D)->void:
	var kind:String=str(b.get_meta("kind",""))
	if kind in ["Mine","Banana peel"]:
		if b.get_meta("revamp_spent",false):return
		for id in host.agents:
			if host.runtime.is_dead(id):continue
			var f:PackedFloat32Array=host.runtime.part_frames(id)
			if f.size()!=147:continue
			for part in [3,6]:
				var foot:=Vector3(f[part*7],f[part*7+2],-f[part*7+1])
				if foot.distance_to(b.global_position)>.28:continue
				if kind=="Mine":
					b.set_meta("revamp_spent",true);host.revamp_explode(b.global_position,3.0,65.0);host.props.erase(b);b.queue_free();return
				if action_clock>=float(b.get_meta("slip_at",0.0)):
					b.set_meta("slip_at",action_clock+2.0);host.runtime.impulse(id,part,foot,Vector3(0,0,5))
		return
	if kind=="Spike":
		_spike_contact(b);return
	if kind not in ["Damage block","Sandbox turret"] or host.injuries==null:return
	var power:float=clampf(float(b.get_meta("map_power",10.0)),0.0,50.0)
	if power<=0.0:return
	var half:Vector3=b.get_meta("half",Vector3.ONE*0.5)
	for id in host.agents:
		if host.runtime.is_dead(id) or host._skate_owns(id):continue
		if host.session_mode==3 and host.animator!=null and not host.animator.live.has(str(host.agents[id].get("animator_id",""))):continue
		var point:Vector3=host.runtime.center(id);var local:Vector3=b.to_local(point);var key:String=_id(b)+"_"+str(id)
		if action_clock<float(last_hit.get(key,0.0)):continue
		if kind=="Sandbox turret":
			if action_clock<float(turret_times.get(_id(b),0.0)):continue
			# Fictional sandbox hit event, limited to nearby targets and unobstructed view.
			var origin:Vector3=b.global_position+Vector3.UP*(half.y+0.15);var d:Vector3=point-origin
			if d.length()>10.0 or d.length()<0.2:continue
			var q:=PhysicsRayQueryParameters3D.create(origin,point);q.exclude=[b.get_rid()]
			if not host.get_world_3d().direct_space_state.intersect_ray(q).is_empty():continue
			var hit:PackedFloat32Array=host.runtime.ray_pick(id,origin,point+d.normalized()*0.8)
			if hit.size()!=4:continue
			var part:int=int(hit[0]);point=Vector3(hit[1],hit[2],hit[3])
			if host.awareness_controller!=null and not host.recovery.shot_locked(id):host.awareness_controller.interrupt(id)
			host.injuries.before_hit(id);host.recovery.shot_interrupt(id)
			var head:Node3D=b.get_node_or_null("TurretHead")
			if is_instance_valid(head) and (head.global_position-point).length_squared()>0.01:head.look_at(point,Vector3.UP)
			if host.sandbox!=null:host.sandbox.play_gun_audio(origin,host.weapon_idx)
			turret_times[_id(b)]=action_clock+1.0
			var hp:float=maxf(0.0,float(host.agents[id]["health"])-power);host.runtime.reaction_shot(id,-1,part,point,d.normalized(),hp,maxf(1.0,power));host.agents[id]["health"]=hp;host.injuries.hit(id,part,point,power);last_hit[key]=action_clock+1.0
		else:
			# Check actual native part positions, not just a root bounding sphere.
			var frames:PackedFloat32Array=host.runtime.part_frames(id)
			if frames.size()!=147:continue
			for part in range(21):
				if host.runtime.is_severed(id,part):continue
				var p:=Vector3(frames[part*7],frames[part*7+2],-frames[part*7+1]);local=b.to_local(p)
				if absf(local.x)<=half.x+0.12 and absf(local.y)<=half.y+0.12 and absf(local.z)<=half.z+0.12:
					host.injuries.hit(id,part,p,power);last_hit[key]=action_clock+0.75
					break

func _pin_key(id:int,part:int)->String:return "%d:%d"%[id,part]
func actor_pinned(id:int)->bool:
	for pin in pins.values():
		if pin.id==id:return true
	return false

func _spike_contact(b:RigidBody3D)->void:
	var half:Vector3=b.get_meta("half",Vector3.ONE*.5)
	var tip:Vector3=b.to_global(Vector3(0,half.y,0))
	var axis:Vector3=b.global_basis.y.normalized()
	var previous:Vector3=b.get_meta("last_tip",tip)
	b.set_meta("last_tip",tip)
	if previous.distance_to(tip)>half.y*2.0:previous=tip
	for id in host.agents:
		if host.taxi_holds.has(id) or host._skate_owns(id):continue
		if host.runtime.center(id).distance_to(b.global_position)>half.y+2.0+previous.distance_to(tip):continue
		var frames:PackedFloat32Array=host.runtime.part_frames(id)
		if frames.size()!=147:continue
		var body_rig:Array=host.agents[id].rig
		var best:Dictionary={};var best_gap:float=INF
		# Continuous tip sweep, plus contact along the full tapered shaft.
		var sweep:PackedFloat32Array=host.runtime.ray_pick(id,previous-axis*minf(.18,half.y*.5),tip+axis*.035)
		for part in range(21):
			var key:String=_pin_key(id,part)
			if pins.has(key) or host.runtime.is_severed(id,part):continue
			var cooldown:String=key+":"+str(b.get_instance_id())
			if action_clock<float(pin_cooldown.get(cooldown,0.0)):continue
			var j:int=part*7
			var center:=Vector3(frames[j],frames[j+2],-frames[j+1])
			var q:Quaternion=host.ZUP*Quaternion(frames[j+3],frames[j+4],frames[j+5],frames[j+6])
			var radius:float=float(body_rig[part].get("radius",.08))
			var length:float=float(body_rig[part].get("half",0.0))
			if body_rig[part].get("boxed")!=null:
				var box:Array=body_rig[part].boxed
				radius=minf(float(box[0]),float(box[2]));length=maxf(0.0,float(box[1])-radius)
			if sweep.size()==4 and int(sweep[0])==part:
				var point:=Vector3(sweep[1],sweep[2],sweep[3])
				best={"part":part,"point":point,"center":center,"q":q,"y":b.to_local(point).y,"extent":radius+length*absf((q*Vector3.UP).dot(axis))}
				best_gap=-100.0;break
			for sample in [-1.0,-.5,0.0,.5,1.0]:
				var at:Vector3=center+q*Vector3(0,length*sample,0)
				var local:Vector3=b.to_local(at)
				var radial:=Vector2(local.x,local.z)
				var r:float=maxf(half.x,half.z)
				var a:=Vector2(0,half.y);var base:=Vector2(r,-half.y)
				var v:=Vector2(radial.length(),local.y)
				var closest:Vector2=a+(base-a)*clampf((v-a).dot(base-a)/(base-a).length_squared(),0.0,1.0)
				var inside:bool=local.y>=-half.y and local.y<=half.y and radial.length()<=r*(half.y-local.y)/(2.0*half.y)
				var gap:float=0.0 if inside else v.distance_to(closest)
				if gap>radius+.035 or gap>=best_gap:continue
				var direction:Vector2=radial.normalized() if radial.length_squared()>0.000001 else Vector2.RIGHT
				var surface:Vector3=b.to_global(Vector3(direction.x*closest.x,closest.y,direction.y*closest.x))
				var point:Vector3=at+(surface-at).limit_length(radius)
				best={"part":part,"point":point,"center":center,"q":q,"y":closest.y,"extent":radius+length*absf((q*Vector3.UP).dot(axis))}
				best_gap=gap
		if best.is_empty():continue
		var part:int=best.part
		var key:String=_pin_key(id,part)
		var anchor:=Vector3(0,clampf(float(best.y),-half.y+.035,half.y),0)
		# Do not let a pointer leash replace this attachment.
		if host.drag_id==id and not host.drag_is_soft:
			host.runtime.release(id,host.drag_part);host.drag_is_soft=true
		if host.runtime.grab(id,part,best.point,b.to_global(anchor))<0:continue
		var power:float=float(b.get_meta("map_power",10.0))
		pins[key]={"id":id,"body":b,"part":part,"anchor":anchor,"local_contact":best.q.inverse()*(best.point-best.center),"extent":best.extent,"slide":0.0}
		if host.injuries!=null:host.injuries.hit(id,part,best.point,power)
		preload("res://scripts/revamp_penetration.gd").update(host,pins[key],id,part,best.point,axis,maxf(.015,half.y-anchor.y),power)

# The locked V4 SDK exposes shared world boxes, not actor/part collision masks.
# Suppress only shaft sections intersecting a latched part; all other native
# colliders and the Godot prop collision remain untouched.
func spike_collision_mask(b:RigidBody3D)->int:
	var half:Vector3=b.get_meta("half",Vector3.ONE*.5)
	var mask:int=0
	for pin in pins.values():
		if pin.body!=b:continue
		var extent:float=maxf(.06,float(pin.extent))+.04
		for i in range(8):
			var y:float=-half.y+2.0*half.y*(float(i)+.5)/8.0
			if absf(y-float(pin.anchor.y))<extent+half.y/8.0:mask|=1<<i
	return mask

func describe(b:RigidBody3D)->Dictionary:
	var row:Dictionary=_transform(b);var mesh:MeshInstance3D=_mesh(b);var color:Color=Color(0.5,0.5,0.5)
	if mesh!=null and mesh.material_override is StandardMaterial3D:color=mesh.material_override.albedo_color
	row.merge({"id":_id(b),"kind":str(b.get_meta("kind","Box")),"geometry":bool(b.get_meta("map_geometry",false)),"size":_v(b.get_meta("half",Vector3.ONE*0.5)*2.0),"mass":b.mass,"frozen":Construction.anchored(b) or bool(b.get_meta("editor_frozen",b.freeze)),"gravity":b.gravity_scale,"color":[color.r,color.g,color.b,color.a],"motion":b.get_meta("map_motion",{}).duplicate(true),"power":float(b.get_meta("map_power",10.0)),"weapon":int(b.get_meta("weapon_index",-1))},true)
	if b.has_meta("map_surface"):row["surface"]=b.get_meta("map_surface").duplicate(true)
	if b.has_meta("vehicle_variant"):row["vehicle_variant"]=str(b.get_meta("vehicle_variant"))
	if b.has_meta("fighter_role"):row["fighter_role"]=str(b.get_meta("fighter_role"))
	return row
func restore(row:Dictionary)->RigidBody3D:
	var kind:String=str(row.get("kind","Box"));var at:Vector3=_vec(row.get("position",[])).clamp(Vector3(-99,-10,-99),Vector3(99,99,99));var b:RigidBody3D
	if not _box_budget(Construction.count_for(kind)):return null
	if bool(row.get("geometry",false)) or (kind in SHAPES and not row.has("geometry")):b=spawn_geometry(kind,at)
	else:
		var count:int=host.props.size()
		if kind=="Gun":host._spawn_weapon(int(row.get("weapon",-1)),at)
		elif kind=="Melee weapon" and str(row.get("fighter_role","")) in ["Fighter","Lancer","Swordsman","Sheriff","Archer","Berserk","Ninja"]:host.sandbox.spawn_melee_pickup(str(row.fighter_role),at)
		elif kind=="Taxi" and str(row.get("vehicle_variant","")) in ["Police cruiser","Civic sedan","Utility wagon","Road sedan","Sport coupe","Off-road SUV"]:host._spawn_prop(str(row.vehicle_variant),at)
		else:host._spawn_prop(kind,at)
		if host.props.size()>count:b=host.props.back()
	if not is_instance_valid(b):return null
	b.global_transform=_decode(row);b.global_position=at;b.freeze=Construction.anchored(b) or bool(row.get("frozen",true));b.gravity_scale=clampf(float(row.get("gravity",1.0)),0.0,2.0);b.mass=clampf(float(row.get("mass",12.0)),0.5,45.0) if bool(b.get_meta("bounded_prop",false)) else clampf(float(row.get("mass",12.0)),0.1,3000.0)
	if kind not in ["Taxi","Gun","Melee weapon","Banana peel","Traffic cone"]:_resize(b,_vec(row.get("size",[]),Vector3.ONE))
	if Construction.anchored(b):b.set_meta("editor_frozen",true);b.freeze=true
	if bool(b.get_meta("bounded_prop",false)):b.mass=clampf(float(row.get("mass",b.mass)),0.5,45.0)
	var rgba:Variant=row.get("color",[]);var mesh:MeshInstance3D=_mesh(b)
	if rgba is Array and rgba.size()==4 and mesh!=null and kind not in ["Taxi","Gun","Melee weapon","Banana peel","Traffic cone"]:
		var material:=StandardMaterial3D.new();material.albedo_color=Color(float(rgba[0]),float(rgba[1]),float(rgba[2]),float(rgba[3]));mesh.material_override=material
		if b.has_meta("construction_parts"):
			for child in b.get_children():
				if child is MeshInstance3D and not child.is_in_group("showcase_contact_ao"):child.material_override=material
	if row.has("surface"):host.map_graphics.apply_surface(b,row.surface)
	var motion:Variant=row.get("motion",{})
	if motion is Dictionary:b.set_meta("map_motion",motion.duplicate(true))
	b.set_meta("map_power",clampf(float(row.get("power",10.0)),0,50))
	if row.has("id"):b.set_meta("map_id",str(row["id"]))
	else:_id(b)
	return b
func _map_data()->Dictionary:
	var objects:Array=[];var links:Array=[]
	for b in host.props:
		if is_instance_valid(b):objects.append(describe(b))
	for w in welds:
		if is_instance_valid(w["a"]) and is_instance_valid(w["b"]):links.append([_id(w["a"]),_id(w["b"])])
	return {"format":"delirium-map","version":1,"name":name_edit.text.strip_edges(),"stage":host.stage,"objects":objects,"welds":links,"next_id":next_id,"camera":Exchange.camera(host),"thumbnail":saved_thumbnail,"graphics":host.map_graphics.config.duplicate(true)}
func _path()->String:
	var safe:String=name_edit.text.strip_edges().validate_filename();return FOLDER+(safe if not safe.is_empty() else "My map")+".dmap.json"
func _write(path:String)->bool:
	if not Exchange.write_json(path,_map_data()):_note("Map save failed");return false
	_note("Map saved: "+ProjectSettings.globalize_path(path));return true
func save_map()->void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	if _write(_path()):refresh_maps()
func refresh_maps()->void:
	if not is_instance_valid(map_picker):return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER));map_picker.clear()
	for f in DirAccess.get_files_at(FOLDER):
		if f.ends_with(".dmap.json"):map_picker.add_item(f.trim_suffix(".dmap.json"))
func new_map()->void:
	if host.runtime==null or (host.animator!=null and host.animator.recording):return
	if host.session_mode not in [0,3]:host._set_session(0)
	host._set_stage("Empty");host.map_graphics._set_config("enabled",true);host._open_named("Map maker");refresh();_note("New blank map")
func load_map()->void:_read(_path())
func _is_vec(v:Variant)->bool:
	if not v is Array or v.size()!=3:return false
	for x in v:
		if not (x is float or x is int) or not is_finite(float(x)):return false
	return true
func _valid_row(row:Variant)->bool:
	if not row is Dictionary:return false
	if not row.get("kind") is String or not row.get("id") is String:return false
	for k in ["mass","gravity","power","weapon"]:
		if row.has(k) and (not (row[k] is int or row[k] is float) or not is_finite(float(row[k]))):return false
	if row.has("color"):
		if not row.color is Array or row.color.size()!=4:return false
		for c in row.color:
			if not (c is int or c is float) or not is_finite(float(c)):return false
	for k in ["position","rotation","size"]:
		if not _is_vec(row.get(k,null)):return false
	if row.has("surface") and not host.map_graphics.valid_surface(row.surface):return false
	var m:Variant=row.get("motion",{})
	if not m is Dictionary:return false
	for k in ["mode","axis","seconds","speed"]:
		if m.has(k) and (not (m[k] is int or m[k] is float) or not is_finite(float(m[k]))):return false
	for k in ["a","b"]:
		if m.has(k) and (not m[k] is Dictionary or not _is_vec(m[k].get("position",null)) or not _is_vec(m[k].get("rotation",null))):return false
	var points:Variant=m.get("waypoints",[])
	if not points is Array or points.size()>32:return false
	for v in points:
		if not _is_vec(v):return false
	return true
func _read(path:String,open_panel:bool=true)->bool:
	if host.animator!=null and host.animator.recording:return false
	if host.runtime==null or not FileAccess.file_exists(path):_note("Map file not found");return false
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:return false
	if f.get_length()>2*1024*1024:f.close();_note("Map file too large");return false
	var data:Variant=JSON.parse_string(f.get_as_text());f.close()
	if not data is Dictionary or data.get("format","")!="delirium-map" or int(data.get("version",0))!=1 or not data.get("objects",null) is Array or data["objects"].size()>host.MAX_PROPS:_note("Invalid or oversized map");return false
	return restore_data(data,open_panel)
func validate_map_data(data:Dictionary)->bool:
	if data.get("format","")!="delirium-map" or data.get("version",0)!=1 or not data.get("objects") is Array or data.objects.size()>host.MAX_PROPS:return false
	if not host.map_graphics.valid_config(data.get("graphics",{})):return false
	if not data.get("stage") is String or data.stage not in host.MainMenu.MAPS:return false
	if not data.get("name","") is String or not data.get("welds",[]) is Array:return false
	if data.get("welds",[]).size()>host.MAX_PROPS*2:return false
	if data.has("next_id") and (not (data.next_id is int or data.next_id is float) or not is_finite(float(data.next_id)) or float(data.next_id)>100000000):return false
	var ids:Dictionary={};var sections:int=0;var taxis:int=0
	for row in data["objects"]:
		if not _valid_row(row):_note("Invalid object record");return false
		var key:String=str(row.get("id",""))
		if key.is_empty() or ids.has(key):_note("Duplicate/missing map object ID");return false
		ids[key]=true;sections+=Construction.count_for(str(row.get("kind","")))
		if row.get("kind","")=="Taxi":taxis+=1
		if not row.get("motion",{}) is Dictionary:_note("Invalid motion record");return false
	if sections>64 or taxis>4:_note("Map exceeds native collision / taxi budget");return false
	return true
func restore_data(data:Dictionary,open_panel:bool=false)->bool:
	if not validate_map_data(data):return false
	if host.session_mode not in [0,3]:host._set_session(0)
	var stage:String=str(data.get("stage","Room"));host._set_stage(stage)
	var created:Dictionary={};next_id=maxi(1,int(data.get("next_id",1)))
	for row in data["objects"]:
		var b:RigidBody3D=restore(row)
		if b!=null:created[str(row["id"])]=b
	var links:Variant=data.get("welds",[])
	if links is Array:
		for link in links:
			if link is Array and link.size()==2 and created.has(str(link[0])) and created.has(str(link[1])):_create_weld(created[str(link[0])],created[str(link[1])])
	host.map_graphics.config=data.get("graphics",{}).duplicate(true);host.map_graphics.apply();host.map_graphics.sync_ui()
	if is_instance_valid(name_edit):name_edit.text=str(data.get("name","My map"))
	saved_camera=data.get("camera",{}) if Exchange.camera_valid(data.get("camera")) else {}
	saved_thumbnail=str(data.get("thumbnail",""))
	if open_panel:host._open_named("Map maker")
	refresh();_edited();_note("Loaded %d/%d objects"%[created.size(),data["objects"].size()])
	return created.size()==data["objects"].size()
func _dialog(save_mode:bool)->void:
	var d:=FileDialog.new();d.access=FileDialog.ACCESS_FILESYSTEM;d.file_mode=FileDialog.FILE_MODE_SAVE_FILE if save_mode else FileDialog.FILE_MODE_OPEN_FILE;d.title="Export map" if save_mode else "Import map";d.filters=PackedStringArray(["*.json ; Delirium map JSON"]);d.current_dir=ProjectSettings.globalize_path(FOLDER)
	if save_mode:d.current_file=name_edit.text.validate_filename()+".dmap.json"
	(panel if standalone else host.ui_root).add_child(d);d.file_selected.connect(func(path:String):
		if save_mode:_write(path if path.ends_with(".json") else path+".json")
		else:_read(path,not standalone)
		d.queue_free())
	d.canceled.connect(d.queue_free);d.popup_centered_ratio(0.85)
func export_dialog()->void:_dialog(true)
func import_dialog()->void:_dialog(false)
func before_map_change()->void:
	release_pins();turret_times.clear()
	selected=null;weld_source=null;dragging=false;last_hit.clear();next_id=1;saved_camera.clear();saved_thumbnail=""
	for w in welds:
		if is_instance_valid(w["joint"]):w["joint"].queue_free()
	welds.clear();_outline_tick()
func scene_links()->Array:
	var links:Array=[]
	for w in welds:
		if is_instance_valid(w["a"]) and is_instance_valid(w["b"]):links.append([_id(w["a"]),_id(w["b"])])
	return links
func restore_links(links:Variant)->void:
	if not links is Array:return
	var ids:Dictionary={}
	for b in host.props:
		if is_instance_valid(b):ids[_id(b)]=b
	for link in links:
		if link is Array and link.size()==2 and ids.has(str(link[0])) and ids.has(str(link[1])):_create_weld(ids[str(link[0])],ids[str(link[1])])
func range_hit(b:Variant)->void:
	if not is_instance_valid(b) or not b is RigidBody3D or str(b.get_meta("kind",""))!="Range target":return
	var hits:int=int(b.get_meta("range_hits",0))+1;b.set_meta("range_hits",hits)
	var mesh:MeshInstance3D=_mesh(b)
	if mesh!=null and mesh.material_override is StandardMaterial3D:
		var mat:StandardMaterial3D=mesh.material_override;mat.emission_enabled=true;mat.emission=Color(0.1,1,0.35);mat.emission_energy_multiplier=0.9
		host.get_tree().create_timer(0.18).timeout.connect(func():
			if is_instance_valid(mat):mat.emission_enabled=false)
	_note("Range target hits: %d"%hits)

func _drop_pin(key:String,cooldown:bool=true)->void:
	if not pins.has(key):return
	var pin:Dictionary=pins[key]
	if host.runtime!=null and host.agents.has(pin.id):host.runtime.release(pin.id,pin.part)
	if cooldown and is_instance_valid(pin.body):
		pin_cooldown[key+":"+str(pin.body.get_instance_id())]=action_clock+.65
	pins.erase(key)

func _tick_pins(dt:float)->void:
	if host.runtime==null:return
	for key in pin_cooldown.keys():
		if action_clock>=float(pin_cooldown[key]):pin_cooldown.erase(key)
	for key in pins.keys():
		var pin:Dictionary=pins[key];var b:Variant=pin.body;var id:int=pin.id;var part:int=pin.part
		if not host.agents.has(id) or not is_instance_valid(b) or not host.props.has(b) or host.runtime.is_severed(id,part):
			_drop_pin(key,false);continue
		var f:PackedFloat32Array=host.runtime.part_frames(id)
		var motion:PackedFloat32Array=host.runtime.part_motion(id)
		if f.size()!=147 or motion.size()!=126:continue
		var j:int=part*7;var k:int=part*6
		var q:Quaternion=host.ZUP*Quaternion(f[j+3],f[j+4],f[j+5],f[j+6])
		var p:=Vector3(f[j],f[j+2],-f[j+1])+q*Vector3(pin.local_contact)
		var half:Vector3=b.get_meta("half",Vector3.ONE*.5)
		var axis:Vector3=b.global_basis.y.normalized()
		var anchor:Vector3=pin.anchor
		var local:Vector3=b.to_local(p)
		var axial_speed:float=(Vector3(motion[k],motion[k+2],-motion[k+1])-b.linear_velocity-b.angular_velocity.cross(p-b.global_position)).dot(axis)
		var pull:float=0.0
		if host.drag_id==id:
			# Pulling any connected part upward transmits drag tension to the grip.
			var dj:int=host.drag_part*7
			if dj>=0 and dj+2<f.size():
				var grabbed:=Vector3(f[dj],f[dj+2],-f[dj+1])
				pull=(host.drag_goal-grabbed).dot(axis)
		var slide:float=float(pin.slide)
		if pull>.07:
			slide=clampf(pull*6.0,.35,3.5)
		elif axial_speed>.8:
			slide=clampf(axial_speed-.6,0.0,3.5)
		else:
			slide=clampf(slide+(-3.5*axis.y-slide*3.0)*dt,-1.5,.6)
			if axial_speed<-.2:slide=minf(slide,maxf(-1.5,axial_speed*.8))
		anchor.y=clampf(anchor.y+slide*dt,-half.y+.035,half.y+.06)
		pin.slide=slide;pin.anchor=anchor
		if anchor.y>=half.y+.04 and (pull>.07 or axial_speed>.8) and local.y>=half.y-.09:
			_drop_pin(key);continue
		host.runtime.move_grab(id,part,b.to_global(anchor))
		if local.distance_to(anchor)>1.1:
			_drop_pin(key);continue
		var tip:Vector3=b.to_global(Vector3(0,half.y,0))
		preload("res://scripts/revamp_penetration.gd").update(host,pin,id,part,p,axis,maxf(0.0,(tip-p).dot(axis)),float(b.get_meta("map_power",10.0)))

func release_actor_pins(id:int)->void:
	for key in pins.keys():
		if pins[key].id==id:_drop_pin(key,false)

func release_spike_pins(b:RigidBody3D)->void:
	for key in pins.keys():
		if pins[key].body==b:_drop_pin(key,false)

func release_pins()->void:
	for key in pins.keys():_drop_pin(key,false)
	pin_cooldown.clear()
func reset_scores()->void:
	for b in host.props:
		if is_instance_valid(b) and b.get_meta("kind","")=="Range target":b.set_meta("range_hits",0)
	_note("Range target scores reset")
