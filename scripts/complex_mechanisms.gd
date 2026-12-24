extends RefCounted
## Godot prop constraints and bounded numeric controller graph. Native Homer reactions remain owned by Delirium.
const Advanced=preload("res://scripts/advanced_mechanisms.gd")
const BASE_TOOLS = ["Weld", "Ball socket", "Hinge", "Slider", "Spring", "Rope", "Thruster", "Wheel assembly", "Wheel motor", "Gear pair", "Angle servo", "Piston", "Trajectory", "Freeze", "Unfreeze", "No collide", "Mass", "Gravity", "Duplicate prop", "Remove prop", "Speed sensor", "Distance sensor", "Angle sensor", "Ray sensor", "Constant", "Switch", "Add", "Multiply", "Compare", "AND", "OR", "NOT", "Timer", "Memory", "Expression chip", "AI controller", "Wire", "Inspect", "Remove module"]
const TOOLS = BASE_TOOLS + Advanced.TOOLS
const VARIABLES = ["a", "b", "time", "dt", "prev", "speed", "distance", "health", "fear", "anger", "near", "signal", "stamina", "mem", "visible", "target_health"]
const MAX_MODULES = 128
var host
var advanced
var target_player_check:CheckBox
var interval_field:SpinBox
var modules:Dictionary={}
var chips:Dictionary={}
var next_id:int=1
var clock:float=0.0
var first:RigidBody3D
var first_point:Vector3
var chosen:String="Weld"
var tool_picker:OptionButton
var strength:float=120.0
var secondary:float=8.0
var axis:Vector3=Vector3.UP
var selected_module:int=0
var panel:VBoxContainer
var listing:Label
var graph:GraphEdit
var toolgun_pulse:float=0.0
var toolgun_hit:Vector3=Vector3.INF
var graph_positions:Dictionary={}
var notice:Label
var module_id:SpinBox
var wire_a:SpinBox
var wire_b:SpinBox
var code:TextEdit
var key_field:LineEdit
var strength_field:SpinBox
var extra_field:SpinBox
var axis_picker:OptionButton
var rest_field:SpinBox
var joint_limit:CheckBox
var lower_limit:SpinBox
var upper_limit:SpinBox
var touch_check:CheckBox
var toggle_check:CheckBox
var touch_bar:HBoxContainer
var visual:MeshInstance3D
var mesh:ImmediateMesh
var mat:StandardMaterial3D
var update_clock:float=0.0
var show_wires:bool=true
var key_down:Dictionary={}
var shoulder_offset:float=0.60
var shoulder_distance:float=2.35
var shoulder_side:float=1.0
func _init(studio)->void:
	host=studio;advanced=Advanced.new(studio,self)
func _status(s:String)->void:
	if is_instance_valid(notice):notice.text=s
	host._set_status(s)
func _num(parent:Control,label:String,min_value:float,max_value:float,initial:float,step:float=1.0)->SpinBox:
	var l:=Label.new();l.text=label;parent.add_child(l)
	var n:=SpinBox.new();n.min_value=min_value;n.max_value=max_value;n.step=step;n.value=initial;n.custom_minimum_size.y=34;parent.add_child(n);return n
func select_tool(name:String)->void:
	if name not in TOOLS:return
	first=null
	chosen=name
	if is_instance_valid(tool_picker):tool_picker.select(TOOLS.find(name))
	_status("Tool: "+chosen)
func build(parent:VBoxContainer)->void:
	panel=parent
	host._heading(parent,"COMPLEX MECHANISMS")
	host._info(parent,"Build on real physics props. Choose a tool, equip the toolgun and aim at the world. Two-object tools use two clicks. Module IDs connect numeric wires. Works locally; multiplayer synchronization is not implemented.")
	var menu:=OptionButton.new();tool_picker=menu;parent.add_child(menu)
	for t in TOOLS:menu.add_item(t)
	menu.item_selected.connect(func(i):select_tool(TOOLS[i]))
	host._button(parent,"Equip toolgun / return to world",func():
		host._sandbox_tool("Complex Mechanisms");host.dock_visible=false;host._update_layout())
	host._button(parent,"Use in Studio (no player)",func():
		if host.session_mode!=0:host._set_session(0)
		host._set_tool("Complex Mechanisms");host.dock_visible=false;host._update_layout())
	strength_field=_num(parent,"Strength / value / target",-10000,10000,strength,0.1);strength_field.value_changed.connect(func(v):strength=v)
	extra_field=_num(parent,"Damping / ratio / period / range",-100,100,secondary,0.1);extra_field.value_changed.connect(func(v):secondary=v)
	axis_picker=OptionButton.new();parent.add_child(axis_picker)
	for s in ["Local Y (up)","Local X (axle)","Local Z (forward)","Local -Y","Local -X","Local -Z"]:axis_picker.add_item(s)
	axis_picker.item_selected.connect(func(i):axis=[Vector3.UP,Vector3.RIGHT,Vector3.BACK,Vector3.DOWN,Vector3.LEFT,Vector3.FORWARD][i])
	host._heading(parent,"VEHICLES / ROBOTICS")
	host._info(parent,"Ride seats use the player joystick. Steering wheel, robot joint, linear servo and suspension select two props. Turbines and jets use local axis and throttle. Robot controller expressions output to any wired part. Walking turret builds four powered leg joints (if prop slots permit). Ride seat output is throttle; Seat steering output is steering. Wire either to other modules. Turrets and walking turrets fire native game shots from a rotating barrel. Input A enables the module; optional input B authorizes fire (0 = hold, positive = fire). Strength sets game shot impulse; range and interval are editable.")
	host._button(parent,"Ride / exit nearest seat",advanced.ride)
	target_player_check=CheckBox.new();target_player_check.text="Defense modules can target player";parent.add_child(target_player_check)
	interval_field=_num(parent,"Defense activation interval (seconds)",0.2,20,0.8,0.1)
	host._button(parent,"Cancel first selection",func():first=null;_status("Selection cleared"))
	host._heading(parent,"WIRE / PROGRAM EDITOR")
	host._info(parent,"Pick an object to install a module or create a free logic node below. Each module has one numeric output and two inputs A/B. Select IDs or drag graph connections. 0 = disconnected. Modules update at physics rate; wires use the previous tick. Motors start off until triggered or wired.")
	module_id=_num(parent,"Selected module ID",0,100000,0);module_id.value_changed.connect(func(v):select(int(v)))
	wire_a=_num(parent,"Input A source ID",0,100000,0)
	wire_b=_num(parent,"Input B source ID",0,100000,0)
	rest_field=_num(parent,"Rest length / piston extension (metres)",0.0,50.0,0.0,0.05)
	joint_limit=CheckBox.new();joint_limit.text="Limit hinge or slider travel";parent.add_child(joint_limit)
	lower_limit=_num(parent,"Lower limit (degrees / metres)",-360.0,360.0,-45.0,0.1)
	upper_limit=_num(parent,"Upper limit (degrees / metres)",-360.0,360.0,45.0,0.1)
	code=TextEdit.new();code.custom_minimum_size.y=105;code.text="a + b";parent.add_child(code)
	host._info(parent,"Numeric expressions: a, b, time, dt, prev, speed, distance, health, fear, anger, near, signal, stamina, mem, visible, target_health. Example: sin(time * 2.0) or int(a > 0). AI code: enter a number or multiline mode = …, pace = …, run = …, range = …, target = …, memory = …. See AI presets below.")
	key_field=LineEdit.new();key_field.placeholder_text="Key (e.g. H)";parent.add_child(key_field)
	touch_check=CheckBox.new();touch_check.text="Show in-game touch trigger";parent.add_child(touch_check)
	toggle_check=CheckBox.new();toggle_check.text="Toggle instead of hold";toggle_check.button_pressed=true;parent.add_child(toggle_check)
	host._button(parent,"Apply selected module settings",apply_selected)
	host._heading(parent,"AI CONTROLLER CHIP EDITOR")
	host._info(parent,"Attach AI controller to a Homer, then choose its module ID. Mode: 0 native, 1 idle, 2 follow, 3 flee, 4 patrol, 5 melee, 6 look, 7 wave, 8 guard, 9 call for help. Target: 0 nearest, 1 player, 2 nearest visible. Pace 0–1, run 0/1, range metres. Memory is a persistent numeric register (mem). Threats and physical reactions have priority.")
	var presets:=OptionButton.new();parent.add_child(presets)
	for name in ["Native AI","Companion / retreat when hurt","Patrol and react","Guard nearby"]:presets.add_item(name)
	presets.item_selected.connect(func(i):
		code.text=["mode = 0", "mode = 3 * int(health < 60) + 2 * int(health >= 60)\ntarget = 1\nrange = 40\nrun = int(distance > 5)\npace = 0.85", "mode = 4 * int(distance > 5) + 6 * int(distance <= 5)\nrange = 7\npace = 0.65\nmemory = mem + dt", "mode = 8 * int(distance < 2) + 4 * int(distance >= 2)\nrange = 8\npace = 0.7"][i])
	host._button(parent,"Apply AI program to selected chip",apply_selected)
	host._button(parent,"Create free logic / expression node",func():
		if chosen in ["Constant","Switch","Add","Multiply","Compare","AND","OR","NOT","Timer","Memory","Expression chip","Invert","Clamp"]:_create(chosen,null,null,Vector3.ZERO,Vector3.ZERO)
		else:_status("Choose a logic tool first"))
	host._button(parent,"Trigger / toggle selected",func():trigger(selected_module,true);trigger(selected_module,false))
	host._button(parent,"Remove selected module",func():remove(selected_module))
	host._button(parent,"Undo last module",func():
		if not modules.is_empty():remove(int(modules.keys().back())))
	host._check(parent,"Show wire links",true,func(on):show_wires=on)
	host._heading(parent,"VISUAL WIRING")
	host._info(parent,"Drag the output on a node to input A or B on another. Click a node to edit its settings. Right-drag or use the graph controls to navigate.")
	graph=GraphEdit.new();graph.custom_minimum_size=Vector2(0,330);graph.right_disconnects=true;parent.add_child(graph)
	graph.connection_request.connect(_graph_connect);graph.disconnection_request.connect(_graph_disconnect)
	graph.node_selected.connect(func(n):select(str(n.name).trim_prefix("M").to_int()))
	listing=Label.new();listing.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(listing)
	notice=Label.new();notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(notice)
	host._heading(parent,"SHOULDER CAMERA")
	host._slider(parent,"Shoulder offset",0.0,1.2,shoulder_offset,func(v):shoulder_offset=v)
	host._slider(parent,"Shoulder distance",1.2,4.0,shoulder_distance,func(v):shoulder_distance=v)
	host._button(parent,"Swap shoulder",func():shoulder_side*=-1.0)
func install_hud()->void:
	var layer:=CanvasLayer.new();layer.layer=85;host.add_child(layer)
	touch_bar=HBoxContainer.new();layer.add_child(touch_bar)
	touch_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP);touch_bar.offset_top=95;touch_bar.offset_bottom=139;touch_bar.alignment=BoxContainer.ALIGNMENT_CENTER
	mesh=ImmediateMesh.new();visual=MeshInstance3D.new();visual.mesh=mesh;host.add_child(visual)
	mat=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color(0.2,0.85,0.95);mat.no_depth_test=true
func refresh_hud()->void:
	if not is_instance_valid(touch_bar):return
	for c in touch_bar.get_children():touch_bar.remove_child(c);c.queue_free()
	var count:int=0
	for id in modules:
		var m:Dictionary=modules[id]
		if not m.touch or count>=8:continue
		if not m.toggle:m.on=false
		var b:=Button.new();b.text="%s #%d"%[m.kind,id];b.custom_minimum_size=Vector2(94,40);b.focus_mode=Control.FOCUS_NONE;touch_bar.add_child(b)
		b.button_down.connect(trigger.bind(id,true));b.button_up.connect(trigger.bind(id,false));count+=1
	touch_bar.reset_size()
	touch_bar.position=Vector2((host.get_viewport().get_visible_rect().size.x-touch_bar.get_combined_minimum_size().x)*0.5,95.0)
	# Keep all other touch controls and the original UI intact.
func trigger(id:int,pressed:bool)->void:
	if not modules.has(id):return
	var m:Dictionary=modules[id]
	if bool(m.toggle):
		if pressed:m.on=not bool(m.on)
	else:m.on=pressed
func select(id:int)->void:
	selected_module=id
	if not modules.has(id):return
	var m:Dictionary=modules[id]
	if is_instance_valid(module_id):module_id.set_value_no_signal(id);strength_field.value=m.value;extra_field.value=m.extra;axis=m.axis;axis_picker.select(maxi(0,[Vector3.UP,Vector3.RIGHT,Vector3.BACK,Vector3.DOWN,Vector3.LEFT,Vector3.FORWARD].find(axis)));wire_a.value=m.a;wire_b.value=m.b;rest_field.value=m.rest;joint_limit.button_pressed=m.limited;lower_limit.value=m.lower;upper_limit.value=m.upper;code.text=m.source;key_field.text=m.key;touch_check.button_pressed=m.touch;toggle_check.button_pressed=m.toggle
	if is_instance_valid(target_player_check):target_player_check.button_pressed=bool(m.get("target_player",false));interval_field.value=float(m.get("interval",0.8))
	_status("Selected #%d %s"%[id,m.kind])
func _compile(source:String)->Expression:
	if source.length()>512 or source.count("(")>32:return null
	# No object references, no arbitrary method calls or resource access. Numeric grammar only.
	var allowed:=RegEx.new();allowed.compile("^[a-zA-Z0-9_ .+*/%<>=!&|(),?:\\-\\n]+$")
	if allowed.search(source)==null:return null
	var identifiers:=RegEx.new();identifiers.compile("[a-zA-Z_][a-zA-Z_0-9]*")
	var names:=VARIABLES+["sin","cos","tan","abs","absf","min","max","clamp","clampf","sqrt","pow","floor","ceil","round","sign","signf","lerp","fmod","int","float","if","else","and","or","not","true","false","PI","TAU"]
	for hit in identifiers.search_all(source):
		if not names.has(hit.get_string()):return null
	var expr:=Expression.new()
	if expr.parse(source,PackedStringArray(VARIABLES))!=OK:return null
	return expr
func _compile_ai(source:String)->Dictionary:
	if source.length()>1800:return {}
	var result:Dictionary={}
	if not source.contains("\n") and source.get_slice("=",0).strip_edges()!="mode":
		var single:Expression=_compile(source)
		return {"mode":single} if single!=null else {}
	for raw in source.split("\n",false):
		var line:String=raw.strip_edges()
		if line.is_empty():continue
		var i:int=line.find("=")
		if i<=0:return {}
		var name:String=line.substr(0,i).strip_edges()
		if name not in ["mode","pace","run","range","target","memory"] or result.has(name):return {}
		var expr:Expression=_compile(line.substr(i+1).strip_edges())
		if expr==null:return {}
		result[name]=expr
	return result if result.has("mode") else {}
func _graph_connect(from:StringName,from_port:int,to:StringName,to_port:int)->void:
	var src:int=str(from).trim_prefix("M").to_int();var dst:int=str(to).trim_prefix("M").to_int()
	if not modules.has(src) or not modules.has(dst) or src==dst or from_port!=0 or to_port not in [0,1]:return
	var field:String="a" if to_port==0 else "b"
	var old:int=int(modules[dst][field])
	if old==src:return
	if old!=0:graph.disconnect_node("M%d"%old,0,to,to_port)
	modules[dst][field]=src;graph.connect_node(from,0,to,to_port);select(dst)
func _graph_disconnect(from:StringName,from_port:int,to:StringName,to_port:int)->void:
	var dst:int=str(to).trim_prefix("M").to_int()
	if modules.has(dst) and int(modules[dst]["a" if to_port==0 else "b"])==str(from).trim_prefix("M").to_int():modules[dst]["a" if to_port==0 else "b"]=0
	graph.disconnect_node(from,from_port,to,to_port);select(dst)
func _rebuild_graph()->void:
	if not is_instance_valid(graph):return
	graph.clear_connections()
	for child in graph.get_children():
		if child is GraphNode:
			graph_positions[str(child.name).trim_prefix("M").to_int()]=child.position_offset
			graph.remove_child(child);child.queue_free()
	var index:int=0
	for id in modules:
		var n:=GraphNode.new();n.name="M%d"%id;n.title="#%d %s"%[id,modules[id].kind];graph.add_child(n)
		n.position_offset=graph_positions.get(id,Vector2(16+(index%2)*220,16+floori(float(index)/2.0)*125));index+=1
		for label in ["A                  Out","B"]:
			var row:=Label.new();row.text=label;n.add_child(row)
		n.set_slot(0,true,0,Color(0.3,0.85,1),true,0,Color(0.3,0.85,1));n.set_slot(1,true,0,Color(0.3,0.85,1),false,0,Color.WHITE)
	for id in modules:
		for port in [0,1]:
			var src:int=int(modules[id]["a" if port==0 else "b"])
			if modules.has(src):graph.connect_node("M%d"%src,0,"M%d"%id,port)
func apply_selected()->void:
	if not modules.has(selected_module):_status("Select an existing module ID");return
	var m:Dictionary=modules[selected_module]
	var a:int=int(wire_a.value);var b:int=int(wire_b.value)
	if a==selected_module or b==selected_module or (a!=0 and not modules.has(a)) or (b!=0 and not modules.has(b)):_status("Invalid input module ID");return
	var expr:Expression=null
	var program:Dictionary={}
	if m.kind in ["Expression chip","Robot controller"]:
		expr=_compile(code.text)
		if expr==null:_status("Expression rejected: use numeric variables/functions only");return
	elif m.kind=="AI controller":
		program=_compile_ai(code.text.strip_edges())
		if program.is_empty():_status("AI program rejected: check assignments and numeric expressions");return
	m.target_player=target_player_check.button_pressed;m.interval=interval_field.value
	m.a=a;m.b=b;m.limited=joint_limit.button_pressed;m.lower=minf(lower_limit.value,upper_limit.value);m.upper=maxf(lower_limit.value,upper_limit.value);m.value=strength;m.extra=secondary;m.rest=rest_field.value;m.axis=axis;m.source=code.text;m.expr=expr;m.program=program;m.key=key_field.text.strip_edges();m.touch=touch_check.button_pressed;m.toggle=toggle_check.button_pressed
	if not m.toggle:m.on=false
	_apply_joint_settings(m)
	refresh_hud();_rebuild_graph();_status("Module #%d updated"%selected_module)
func _create(kind:String,body:RigidBody3D,other:RigidBody3D,p:Vector3,q:Vector3,actor:int=-1)->int:
	if modules.size()>=MAX_MODULES:_status("Mechanism module limit reached");return 0
	var id:int=next_id;next_id+=1
	var source:String="0" if kind=="AI controller" else ("int(distance < 8)" if kind=="Robot controller" else (code.text if is_instance_valid(code) else "a + b"))
	var expr:Expression=_compile(source) if kind in ["Expression chip","AI controller","Robot controller"] else null
	if kind in ["Expression chip","AI controller","Robot controller"] and expr==null:_status("Invalid chip expression");return 0
	var m:Dictionary={"kind":kind,"body":body,"other":other,"has_body":is_instance_valid(body),"has_other":is_instance_valid(other),"p":body.to_local(p) if is_instance_valid(body) else p,"q":other.to_local(q) if is_instance_valid(other) else q,"rest":p.distance_to(q),"limited":false,"lower":-45.0,"upper":45.0,"axis":axis,"value":strength,"extra":secondary,"a":0,"b":0,"out":0.0,"on":kind not in ["Thruster","Wheel motor","Angle servo","Piston","Trajectory","Switch"]+Advanced.ACTIVE,"key":"","touch":false,"toggle":true,"source":source,"expr":expr,"program":{"mode":expr} if kind=="AI controller" else {},"mem":0.0,"actor":actor,"joint":null,"origin":body.global_position if is_instance_valid(body) else p,"basis":body.global_basis.orthonormalized() if is_instance_valid(body) else Basis.IDENTITY}
	if kind=="AI controller":
		if chips.has(actor):remove(int(chips[actor]))
		chips[actor]=id
		var marker:=Label3D.new();marker.text="AI CHIP #%d"%id;marker.font_size=24;marker.pixel_size=0.003;marker.position=Vector3(0,0.25,0);marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED;host.agents[actor]["nodes"][9].add_child(marker);m.joint=marker
	elif kind in ["Weld","Ball socket","Hinge","Slider","Steering wheel","Robot joint"]:
		var j:Joint3D
		match kind:
			"Weld":
				var weld:=Generic6DOFJoint3D.new()
				for dim in [0,1,2]:
					var suffix:String=["x","y","z"][dim]
					weld.call("set_flag_"+suffix,Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT,true);weld.call("set_flag_"+suffix,Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT,true)
					for param in [Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT,Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT,Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT,Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT]:weld.call("set_param_"+suffix,param,0.0)
				j=weld
			"Ball socket":j=PinJoint3D.new()
			"Hinge","Steering wheel","Robot joint":j=HingeJoint3D.new()
			"Slider":j=SliderJoint3D.new()
		host.add_child(j);j.global_position=p
		var world_axis:Vector3=body.global_basis*axis
		if kind in ["Hinge","Steering wheel","Robot joint"]:j.global_basis=Basis(Quaternion(Vector3.BACK,world_axis.normalized()))
		if kind=="Slider":j.global_basis=Basis(Quaternion(Vector3.RIGHT,world_axis.normalized()))
		j.node_a=j.get_path_to(body);j.node_b=j.get_path_to(other);m.joint=j
		_apply_joint_settings(m)
	elif kind=="No collide":body.add_collision_exception_with(other);other.add_collision_exception_with(body)
	m.target_player=false;m.interval=0.8;m.id=id
	modules[id]=m
	if kind in ["Turret","Walking turret"] and is_instance_valid(body):m.turret_visual=preload("res://scripts/robot_visuals.gd").turret(body,id)
	if kind=="Walking turret" and is_instance_valid(body):advanced.assemble_walker(body,m)
	select(id);refresh_hud();_rebuild_graph();return id
func _apply_joint_settings(m:Dictionary)->void:
	if not is_instance_valid(m.joint):return
	if m.joint is HingeJoint3D:
		var hinge:HingeJoint3D=m.joint
		hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT,bool(m.limited))
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER,deg_to_rad(clampf(m.lower,-180,180)))
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER,deg_to_rad(clampf(m.upper,-180,180)))
	elif m.joint is SliderJoint3D:
		var slider:SliderJoint3D=m.joint
		slider.set_param(SliderJoint3D.PARAM_LINEAR_LIMIT_LOWER,clampf(m.lower,-50,50) if m.limited else -50.0)
		slider.set_param(SliderJoint3D.PARAM_LINEAR_LIMIT_UPPER,clampf(m.upper,-50,50) if m.limited else 50.0)
func remove(id:int)->void:
	if not modules.has(id):return
	if advanced.seat_id==id:advanced.leave_seat()
	var m:Dictionary=modules[id]
	if m.kind=="No collide" and is_instance_valid(m.body) and is_instance_valid(m.other):m.body.remove_collision_exception_with(m.other);m.other.remove_collision_exception_with(m.body)
	if is_instance_valid(m.joint):m.joint.queue_free()
	if is_instance_valid(m.get("turret_visual")):m.turret_visual.queue_free()
	if m.kind=="AI controller":chips.erase(int(m.actor))
	if m.kind=="Walking turret":
		for leg_id in m.get("walk_joints",[]):
			if modules.has(leg_id):modules[leg_id].gait_owner=0;modules[leg_id].on=false
	modules.erase(id)
	key_down.erase(id)
	if selected_module==id:selected_module=0
	for k in modules:
		if modules[k].a==id:modules[k].a=0
		if modules[k].b==id:modules[k].b=0
	refresh_hud();_rebuild_graph();_status("Removed module #%d"%id)
func clear_props()->void:
	first=null
	for id in modules.keys():
		if modules[id].has_body or modules[id].has_other:remove(id)
func _body_module(body:RigidBody3D)->int:
	for id in modules.keys().duplicate():
		if is_instance_valid(modules[id].body) and modules[id].body==body:return int(id)
	return 0
func pick(hit:Dictionary,actor:int,actor_distance:float)->void:
	var body:RigidBody3D=hit.get("collider") as RigidBody3D
	var p:Vector3=hit.get("position",Vector3.ZERO)
	if chosen=="AI controller" and body!=null and host.props.has(body) and (actor<0 or actor_distance>host.queued_ray_origin.distance_to(p)):
		_create("Robot controller",body,null,p,p);return
	if chosen=="Exoskeleton":
		if not is_instance_valid(first):
			if body==null or not host.props.has(body):_status("Select a physical exoskeleton frame first");return
			first=body;first_point=body.to_local(p);_status("Aim at Homer to attach frame");return
		if actor<0 or not host.sandbox._alive(actor):_status("Aim at a living Homer");return
		_create(chosen,first,null,first.to_global(first_point),p,actor);first=null;return
	if chosen=="AI controller":
		if actor<0 or actor==host.sandbox.hero or not host.sandbox.roles.has(actor) or (not hit.is_empty() and actor_distance>host.queued_ray_origin.distance_to(p)):_status("Aim at a non-player Homer");return
		_create(chosen,null,null,p,p,actor);return
	if body==null or not host.props.has(body):_status("Aim at a physical prop");return
	if bool(body.get_meta("map_geometry",false)) and chosen not in ["Inspect","Remove module","Wire","Weld","Ball socket","Hinge","Slider","Spring","Rope","No collide","Distance sensor"]:
		_status("Map geometry stays anchored; use Map Maker to edit it");return
	if chosen in ["Inspect","Remove module","Wire"]:
		var id:int=_body_module(body)
		if id==0:_status("No attached module on this prop");return
		if chosen=="Remove module":remove(id)
		elif chosen=="Wire" and modules.has(selected_module) and selected_module!=id:modules[selected_module].a=id;select(selected_module);_rebuild_graph();_status("Input A wired from #%d"%id)
		else:select(id)
		return
	if chosen=="Wheel assembly":
		_spawn_wheel(body,p,hit.get("normal",Vector3.RIGHT));return
	match chosen:
		"Freeze":body.freeze=true;return
		"Unfreeze":body.freeze=false;return
		"Mass":body.mass=clampf(absf(strength),0.5,45.0) if bool(body.get_meta("bounded_prop",false)) else clampf(absf(strength),0.1,1000.0);return
		"Gravity":body.gravity_scale=clampf(strength,-4.0,4.0);return
		"Duplicate prop":host._spawn_prop(str(body.get_meta("kind","Crate")),p+Vector3.UP*0.3);return
		"Remove prop":
			for id in modules.keys():
				if (is_instance_valid(modules[id].body) and modules[id].body==body) or (is_instance_valid(modules[id].other) and modules[id].other==body):remove(id)
			host.props.erase(body);body.queue_free();return
	if chosen in ["Weld","Ball socket","Hinge","Slider","Spring","Rope","Gear pair","Piston","Distance sensor","No collide"]+Advanced.TWO_BODY:
		if not is_instance_valid(first):first=body;first_point=body.to_local(p);_status("First prop selected — aim at second prop");return
		if first==body:_status("Choose a different prop");return
		_create(chosen,first,body,first.to_global(first_point),p);first=null
	else:_create(chosen,body,null,p,p)
func _spawn_wheel(base:RigidBody3D,p:Vector3,normal:Vector3)->void:
	if not host._can_add_prop() or modules.size()>MAX_MODULES-2 or normal.length_squared()<0.5:_status("Prop/module limit reached");return
	var radius:float=clampf(absf(strength)*0.01,0.18,0.8)
	var width:float=radius*0.45
	var wheel:=RigidBody3D.new();wheel.mass=6.0;wheel.continuous_cd=true
	var material:=PhysicsMaterial.new();material.friction=1.5;material.rough=true;wheel.physics_material_override=material
	wheel.set_meta("half",Vector3(radius,width*0.5,radius));wheel.set_meta("kind","Mechanism wheel")
	var collider:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=radius;cylinder.height=width;collider.shape=cylinder;wheel.add_child(collider)
	var model:=MeshInstance3D.new();var mesh_shape:=CylinderMesh.new();mesh_shape.top_radius=radius;mesh_shape.bottom_radius=radius;mesh_shape.height=width;model.mesh=mesh_shape;model.material_override=host._material(Color(0.14,0.16,0.18));wheel.add_child(model)
	host.add_child(wheel);wheel.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,normal.normalized())),p+normal*(width*0.5+0.025))
	host.props.append(wheel);host._attach_prop_shadow(wheel);host.sandbox.undo_stack.append(["prop",wheel])
	var old_axis:Vector3=axis;var old_strength:float=strength;var old_extra:float=secondary
	axis=base.global_basis.orthonormalized().inverse()*normal
	_create("Hinge",base,wheel,p,wheel.global_position)
	axis=Vector3.UP;strength=12.0;secondary=25.0
	_create("Wheel motor",wheel,null,wheel.global_position,wheel.global_position)
	axis=old_axis;strength=old_strength;secondary=old_extra
	select(selected_module)
	_status("Wheel assembly created; select motor and trigger to drive")
func _output(id:int,old:Dictionary)->float:
	return float(old.get(id,0.0))
func _eval(m:Dictionary,a:float,b:float,dt:float,speed:float=0.0,dist:float=0.0,health:float=0.0,fear:float=0.0,anger:float=0.0,near:float=0.0,stamina:float=0.0)->float:
	var expr:Expression=m.expr
	if expr==null:return 0.0
	var result:Variant=expr.execute([a,b,clock,dt,m.out,speed,dist,health,fear,anger,near,float(m.on),stamina,m.mem,0.0,0.0],null,false)
	if expr.has_execute_failed() or not (result is float or result is int or result is bool):return 0.0
	var v:float=float(result)
	return clampf(v,-10000.0,10000.0) if is_finite(v) else 0.0
func tick(dt:float)->void:
	toolgun_pulse=maxf(0.0,toolgun_pulse-dt)
	if not host.running or host.session_mode in [3,4] or (host.lan!=null and (host.lan.ready_for_clients or host.lan.world_ready)):return
	clock+=dt
	var old:Dictionary={}
	for id in modules:old[id]=modules[id].out
	for id in modules.keys():
		var m:Dictionary=modules[id]
		if (m.has_body and not is_instance_valid(m.body)) or (m.has_other and not is_instance_valid(m.other)) or (m.kind in ["AI controller","Exoskeleton"] and not host.agents.has(int(m.actor))):remove(id);continue
		var body:RigidBody3D=m.body;var other:RigidBody3D=m.other
		var a:float=_output(int(m.a),old);var b:float=_output(int(m.b),old)
		var key:int=OS.find_keycode_from_string(str(m.key)) if not str(m.key).is_empty() else 0
		var down:bool=key!=0 and Input.is_key_pressed(key) and not (host.get_viewport().gui_get_focus_owner() is LineEdit or host.get_viewport().gui_get_focus_owner() is TextEdit)
		if down!=bool(key_down.get(id,false)):trigger(id,down);key_down[id]=down
		var input:float=clampf(a if int(m.a)!=0 else float(m.on),-10.0,10.0)
		var local_axis:Vector3=m.axis
		var direction:Vector3=body.global_basis.orthonormalized()*local_axis if is_instance_valid(body) else Vector3.UP
		var v:float=float(m.value);var extra:float=float(m.extra)
		if m.kind in Advanced.TOOLS:
			advanced.tick_module(m,a,b,input,dt);continue
		match str(m.kind):
			"Constant":m.out=v
			"Switch":m.out=float(m.on)
			"Add":m.out=clampf(a+b,-10000,10000)
			"Multiply":m.out=clampf(a*b,-10000,10000)
			"Compare":m.out=float(a>b)
			"AND":m.out=float(a>0.0 and b>0.0)
			"OR":m.out=float(a>0.0 or b>0.0)
			"NOT":m.out=float(a<=0.0)
			"Timer":m.out=float(fmod(clock,maxf(absf(extra),0.1))<maxf(absf(extra),0.1)*0.5)*input
			"Memory":
				if b>0.0:m.out=a
			"Expression chip":m.out=_eval(m,a,b,dt,body.linear_velocity.length() if is_instance_valid(body) else 0.0)
			"Speed sensor":m.out=body.linear_velocity.length()
			"Distance sensor":m.out=body.global_position.distance_to(other.global_position)
			"Angle sensor":
				var reference:Vector3=Vector3.RIGHT if absf(local_axis.dot(Vector3.RIGHT))<0.8 else Vector3.FORWARD
				var initial:Basis=m.basis
				m.out=rad_to_deg((initial*reference).signed_angle_to(body.global_basis*reference,direction))
			"Ray sensor":
				var range_limit:float=clampf(absf(extra),0.1,50.0)
				var start:Vector3=body.to_global(m.p)
				var query:=PhysicsRayQueryParameters3D.create(start,start+direction*range_limit);query.exclude=[body.get_rid()]
				var result:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(query)
				m.out=start.distance_to(result.position) if not result.is_empty() else range_limit
			"Thruster":body.apply_force(direction*clampf(v*input,-20000,20000),body.global_basis*Vector3(m.p));m.out=input
			"Wheel motor":
				if absf(input)>0.001:body.apply_torque(direction*clampf((clampf(v*input,-45,45)-body.angular_velocity.dot(direction))*maxf(absf(extra),1.0),-5000,5000))
				m.out=body.angular_velocity.dot(direction)
			"Angle servo":
				var ref:Vector3=Vector3.RIGHT if absf(local_axis.dot(Vector3.RIGHT))<0.8 else Vector3.FORWARD
				var initial:Basis=m.basis;var start:Vector3=initial*ref;var end:Vector3=body.global_basis*ref
				var angle:float=start.signed_angle_to(end,direction)
				if absf(input)>0.001:body.apply_torque(direction*clampf(wrapf(deg_to_rad(v*input)-angle,-PI,PI)*maxf(absf(extra),1.0)-body.angular_velocity.dot(direction)*5.0,-5000,5000))
				m.out=rad_to_deg(angle)
			"Trajectory":
				var initial:Basis=m.basis
				if absf(input)<0.001:continue
				var goal:Vector3=m.origin+initial*local_axis*clampf(v,-20,20)*sin(clock*TAU/maxf(absf(extra),0.2))*input
				body.apply_central_force(((goal-body.global_position)*body.mass*18.0-body.linear_velocity*body.mass*6.0).limit_length(20000));m.out=body.global_position.distance_to(goal)
			"Spring","Rope","Piston":
				var pa:Vector3=body.to_global(m.p);var pb:Vector3=other.to_global(m.q);var d:Vector3=pb-pa
				if d.length()>0.001:
					var n:Vector3=d.normalized();var rest:float=float(m.rest)
					if m.kind=="Piston":rest=maxf(0.05,rest+input*clampf(extra,-10.0,10.0))
					var error:float=d.length()-rest
					if m.kind=="Rope" and error<0:continue
					var damping:float=8.0 if m.kind=="Piston" else absf(extra)
					var force:float=clampf(error*absf(v)+(other.linear_velocity-body.linear_velocity).dot(n)*damping,-10000,10000)* (1.0 if m.kind=="Piston" and absf(input)>0.001 else input)
					if m.kind=="Rope":force=maxf(0,force)
					body.apply_force(n*force,pa-body.global_position);other.apply_force(-n*force,pb-other.global_position);m.out=error
			"Gear pair":
				var other_axis:Vector3=other.global_basis.orthonormalized()*local_axis;var ratio:float=clampf(extra,-10,10)
				var error:float=body.angular_velocity.dot(direction)+other.angular_velocity.dot(other_axis)*ratio
				var torque:float=clampf(error*absf(v)*input,-3000,3000)
				body.apply_torque(-direction*torque);other.apply_torque(-other_axis*torque*ratio);m.out=error
	update_clock+=dt
	if update_clock>0.25:update_clock=0;refresh_display()
func refresh_display()->void:
	if is_instance_valid(listing):
		var lines:Array[String]=[]
		for id in modules:
			var m:Dictionary=modules[id];lines.append("#%d %s  |  A:%d B:%d  |  %.2f"%[id,m.kind,m.a,m.b,m.out])
		listing.text="\n".join(lines) if not lines.is_empty() else "No modules yet"
	if is_instance_valid(touch_bar):touch_bar.visible=host.player_mode and not host.frontend_active and not host.dock_visible and not host.ui_hidden and not (host.lan!=null and (host.lan.ready_for_clients or host.lan.world_ready))
	if not is_instance_valid(visual):return
	mesh.clear_surfaces()
	if not show_wires:return
	var lines3:Array[Vector3]=[]
	for id in modules:
		var m:Dictionary=modules[id]
		if not is_instance_valid(m.body):continue
		for source in [m.a,m.b]:
			if modules.has(source) and is_instance_valid(modules[source].body):lines3.append(m.body.global_position);lines3.append(modules[source].body.global_position)
		if is_instance_valid(m.other):lines3.append(m.body.to_global(m.p));lines3.append(m.other.to_global(m.q))
	if lines3.is_empty():return
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,mat)
	for point in lines3:mesh.surface_add_vertex(point)
	mesh.surface_end()
func _ai_value(program:Dictionary,field:String,args:Array,default_value:float)->float:
	if not program.has(field):return default_value
	var expr:Expression=program[field];var value:Variant=expr.execute(args,null,false)
	if expr.has_execute_failed() or not (value is float or value is int or value is bool):return default_value
	var v:float=float(value)
	return clampf(v,-10000.0,10000.0) if is_finite(v) else default_value
func ai_decide(id:int,brain)->bool:
	if not chips.has(id) or not modules.has(chips[id]):return false
	if host.session_mode in [3,4] or (host.lan!=null and (host.lan.ready_for_clients or host.lan.world_ready)):return false
	var m:Dictionary=modules[chips[id]]
	if not m.on:return false
	var b:Dictionary=host.sandbox.brains[id];var p:Vector3=host.runtime.center(id)
	var nearest:int=-1;var dist:float=1000.0;var visible_id:int=-1;var visible_dist:float=1000.0
	for other in host.sandbox.roles:
		if other==id or not host.sandbox._alive(other):continue
		var center:Vector3=host.runtime.center(other);var d:float=p.distance_to(center)
		if d<dist:dist=d;nearest=other
		if d<visible_dist and host.sandbox._visible(p+Vector3.UP*0.2,center+Vector3.UP*0.2):visible_dist=d;visible_id=other
	var args:Array=[float(modules.get(m.a,{}).get("out",0.0)),float(modules.get(m.b,{}).get("out",0.0)),clock,0.18,m.out,host.runtime.velocity(id).length(),dist,float(host.agents[id].health),float(b.get("fear",0)),float(b.get("anger",0)),float(nearest>=0),float(m.on),brain.energy(id),m.mem,float(nearest==visible_id and nearest>=0),float(host.agents[nearest].health) if nearest>=0 else 0.0]
	var program:Dictionary=m.program
	var target_mode:int=clampi(int(round(_ai_value(program,"target",args,0.0))),0,2)
	if target_mode==1:nearest=host.sandbox.hero if host.sandbox._alive(host.sandbox.hero) else -1
	elif target_mode==2:nearest=visible_id
	var target:Vector3=host.runtime.center(nearest) if nearest>=0 else p
	dist=p.distance_to(target) if nearest>=0 else 1000.0
	args[6]=dist;args[10]=float(nearest>=0);args[14]=float(nearest>=0 and host.sandbox._visible(p+Vector3.UP*0.2,target+Vector3.UP*0.2));args[15]=float(host.agents[nearest].health) if nearest>=0 else 0.0
	var out:float=_ai_value(program,"mode",args,0.0);var mode:int=clampi(int(round(out)),0,9)
	var range_limit:float=clampf(_ai_value(program,"range",args,absf(float(m.extra))),1.0,80.0)
	var pace:float=clampf(_ai_value(program,"pace",args,1.0),0.0,1.0)
	var run:bool=_ai_value(program,"run",args,1.0 if mode in [3,5] else 0.0)>0.5
	m.mem=_ai_value(program,"memory",args,float(m.mem));m.out=out
	if mode==0:return false
	b.state="Chip / %s"%[ ["Native","Idle","Follow","Flee","Patrol","Attack","Look","Wave","Guard","Call for help"][mode] ];b.move=Vector2.ZERO;b.run=false
	if mode==4:
		var home:Vector3=b.get("home",p);brain._go(id,b,p,home+Vector3(sin(clock*0.2),0,cos(clock*0.2))*range_limit,run)
	elif nearest>=0 and dist<=range_limit:
		match mode:
			2:brain._go(id,b,p,target if dist>1.7 else p,run)
			3:brain._go(id,b,p,p+(p-target).normalized()*5.0,run)
			5:
				if dist<1.6:brain.attack(id,nearest,"Punch","",0.55)
				else:brain._go(id,b,p,target,run)
			6:brain._look(id,target)
			7:brain.gesture(id,"Wave",nearest)
			8:brain.gesture(id,"Box guard",nearest)
			9:brain.gesture(id,"Call for help",nearest)
	b.move=Vector2(b.move)*pace
	return true
