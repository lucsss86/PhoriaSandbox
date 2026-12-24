extends VBoxContainer
## Live state/layer graph; the native classifier remains authoritative.
const Profile = preload("res://scripts/network_profile.gd")
const SAVE_PATH = "user://delirium-network.json"
var host: Node
var profile: Dictionary = Profile.default_profile()
var state_index := 0
var path: Array = []
var tree: Tree
var graph: GraphEdit
var graph_states: Array[GraphNode] = []
var graph_weights: Dictionary = {}
var active_state := -1
var status: Label
var name_edit: LineEdit
var weight_edit: SpinBox
var picker: OptionButton
var params_edit: LineEdit
var change_button: Button
var state_picker: OptionButton
var remove_button: Button
var add_group_button: Button
var add_behavior_button: Button
var apply_button: Button
var reset_button: Button
var syncing := false

func _button(parent: Control, text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 36
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	b.pressed.connect(fn)
	return b

func build(owner: Node) -> void:
	host = owner
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = "DELIRIUMNETWORK"
	title.add_theme_color_override("font_color",Color(0.53,0.35,0.84))
	title.add_theme_font_size_override("font_size",18)
	add_child(title)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	state_picker = OptionButton.new()
	for state in Profile.STATES:
		state_picker.add_item(state)
	add_child(state_picker)
	state_picker.item_selected.connect(func(i: int): state_index=i;path=[];_refresh_tree())
	tree = Tree.new()
	tree.custom_minimum_size.y = 220
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree.columns = 2
	tree.set_column_titles_visible(true)
	tree.set_column_title(0,"Container / behavior")
	tree.set_column_title(1,"Weight")
	tree.set_column_expand(1,false)
	tree.set_column_custom_minimum_width(1,62)
	add_child(tree)
	tree.hide()
	tree.item_selected.connect(_select)
	graph=GraphEdit.new()
	graph.custom_minimum_size=Vector2(280,390)
	graph.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	graph.show_minimap_button=true
	graph.minimap_enabled=true
	graph.zoom=0.7
	add_child(graph)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Node name"
	name_edit.max_length = 80
	add_child(name_edit)
	name_edit.text_submitted.connect(func(value: String):
		if not syncing and _node_at(path).kind=="group" and not value.strip_edges().is_empty():
			_node_at(path).name=value.strip_edges();_refresh_tree())
	weight_edit = SpinBox.new()
	weight_edit.min_value=0.0;weight_edit.max_value=1.0;weight_edit.step=0.05
	weight_edit.custom_minimum_size.y=36
	weight_edit.prefix="Weight "
	add_child(weight_edit)
	weight_edit.value_changed.connect(func(v: float):
		if not syncing:
			_node_at(path).weight=v
			var item := tree.get_selected()
			if item != null: item.set_text(1,"%.2f" % v)
			var key:=str(path)
			if graph_weights.has(key):graph_weights[key].text="Weight %.2f" % v)
	picker = OptionButton.new()
	if host.runtime!=null:
		for i in host.runtime.behavior_count():picker.add_item(host.runtime.behavior_name(i),i)
	add_child(picker)
	change_button=_button(self,"Change selected behavior",_change_behavior)
	params_edit=LineEdit.new()
	params_edit.placeholder_text='Parameters (JSON object)'
	add_child(params_edit)
	params_edit.text_submitted.connect(func(value:String):
		var parsed:Variant=JSON.parse_string(value)
		if _node_at(path).kind=="native" and parsed is Dictionary:_node_at(path).params=parsed
		else:status.text="Enter a JSON parameter object.")
	add_group_button=_button(self,"+ Layered container",_add_group)
	add_behavior_button=_button(self,"+ Native behavior",_add_behavior)
	remove_button=_button(self,"Remove selected node",_remove)
	var files := HBoxContainer.new()
	add_child(files)
	_button(files,"Save",_save)
	_button(files,"Load",_load)
	_button(files,"Defaults",func():profile=Profile.default_profile();path=[];_refresh_tree())
	apply_button=_button(self,"Apply to selected character",_apply)
	reset_button=_button(self,"Restore native defaults",_reset)
	var timer := Timer.new()
	timer.wait_time=0.25
	timer.autostart=true
	add_child(timer)
	timer.timeout.connect(_poll)
	_refresh_tree()
	_poll()

func _node_at(at: Array) -> Dictionary:
	var n: Dictionary = profile.states[state_index]
	for index in at:
		n=n.children[int(index)]
	return n

func _append_tree(n: Dictionary, parent: TreeItem, at: Array) -> void:
	var item := tree.create_item(parent)
	item.set_text(0,("▸ " if n.kind=="group" else "  ")+str(n.name))
	item.set_text(1,"%.2f" % float(n.weight))
	item.set_metadata(0,at)
	if at==path:item.select(0)
	if n.kind=="group":
		for i in n.children.size():
			var child_path: Array=at.duplicate()
			child_path.append(i)
			_append_tree(n.children[i],item,child_path)

func _refresh_tree() -> void:
	syncing=true
	tree.clear()
	_append_tree(profile.states[state_index],null,[])
	syncing=false
	_refresh_graph()
	_sync_inspector()

# Connections mirror native state classification and the selected state's actual
# nested profile. State transitions are selected by the SDK's physical sensors,
# not by an editable host-side imitation.
func _graph_node(node_name:String, title:String, at:Vector2, color:Color, left:bool, right:bool, caption:String) -> GraphNode:
	var n:=GraphNode.new()
	n.name=node_name
	n.title=title
	n.position_offset=at
	n.custom_minimum_size=Vector2(180,76)
	var panel:=StyleBoxFlat.new()
	panel.bg_color=Color(0.10,0.13,0.19,0.97)
	panel.border_color=color
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(5)
	n.add_theme_stylebox_override("panel",panel)
	var label:=Label.new()
	label.text=caption
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size=Vector2(156,48)
	n.add_child(label)
	n.set_slot(0,left,0,color,right,0,color)
	graph.add_child(n)
	return n

func _select_graph_state(index:int) -> void:
	state_index=index
	state_picker.select(index)
	path=[]
	_refresh_tree()

func _select_graph_path(at:Array) -> void:
	path=at.duplicate()
	_sync_inspector()

func _append_graph(n:Dictionary, at:Array, parent:GraphNode, depth:int, row:Array) -> void:
	var color:=Color("a899ee") if n.kind=="group" else Color("79c6ec")
	var node:=_graph_node("layer_"+str(row[0]),str(n.name),Vector2(490+depth*230,row[0]*110),color,true,n.kind=="group","")
	row[0]+=1
	var label:=node.get_child(0) as Label
	label.text="Weight %.2f" % float(n.weight)
	graph_weights[str(at)]=label
	node.gui_input.connect(func(event:InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:_select_graph_path(at))
	graph.connect_node(parent.name,0,node.name,0)
	if n.kind=="group":
		for i in n.children.size():
			var sub:=at.duplicate()
			sub.append(i)
			_append_graph(n.children[i],sub,node,depth+1,row)

func _refresh_graph() -> void:
	if not is_instance_valid(graph):return
	graph.clear_connections()
	for n in graph.get_children():
		if n is GraphNode:
			graph.remove_child(n)
			n.queue_free()
	graph_states.clear()
	graph_weights.clear()
	var classifier:=_graph_node("classifier","Native state machine",Vector2(0,0),Color("e2b66c"),false,true,"Support · motion · contact")
	var conditions:=["Supported, stable ≥ 0.2 s","Supported, not stable","No foot or body contact","Unsupported / body contact","Settled ≥ 0.35 s"]
	for i in Profile.STATES.size():
		var state_node:=_graph_node("state_"+str(i),Profile.STATES[i],Vector2(230,i*110),Color("8b7ac3"),true,true,conditions[i])
		graph_states.append(state_node)
		var idx:=i
		state_node.gui_input.connect(func(event:InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:_select_graph_state(idx))
		graph.connect_node(classifier.name,0,state_node.name,0)
	var selected_state:GraphNode=graph_states[state_index]
	var row:Array=[0]
	_append_graph(profile.states[state_index],[],selected_state,0,row)
	_mark_live()

func _mark_live() -> void:
	for i in graph_states.size():
		var n:=graph_states[i]
		n.modulate=Color(0.76,1.0,0.78) if i==active_state else (Color.WHITE if i==state_index else Color(0.77,0.80,0.92))

func _select() -> void:
	if syncing:return
	var item:=tree.get_selected()
	if item==null:return
	path=item.get_metadata(0)
	_sync_inspector()

func _sync_inspector() -> void:
	syncing=true
	var n:=_node_at(path)
	name_edit.text=str(n.name) if n.kind!="behavior" else Profile.LANES[int(n.lane)]
	name_edit.editable=n.kind=="group"
	change_button.disabled=n.kind!="native"
	params_edit.visible=n.kind=="native"
	params_edit.text=JSON.stringify(n.get("params",{}))
	weight_edit.value=float(n.weight)
	var is_group:bool=n.kind=="group"
	add_group_button.disabled=not is_group or path.size()>=Profile.MAX_DEPTH
	add_behavior_button.disabled=not is_group or path.size()>=Profile.MAX_DEPTH
	remove_button.disabled=path.is_empty()
	syncing=false

func _add(n: Dictionary) -> void:
	var parent:=_node_at(path)
	if parent.kind!="group":return
	parent.children.append(n)
	if Profile.compile(profile).is_empty():
		parent.children.pop_back()
		status.text="Node/depth limit reached."
		return
	path.append(parent.children.size()-1)
	_refresh_tree()

func _add_group() -> void:
	_add({"kind":"group","name":"Layered container","weight":1.0,"children":[]})

func _add_behavior() -> void:
	if picker.selected<0:return
	_add({"kind":"native","name":picker.get_item_text(picker.selected),"params":{},"weight":1.0})

func _change_behavior()->void:
	if picker.selected<0 or _node_at(path).kind!="native":return
	_node_at(path).name=picker.get_item_text(picker.selected)
	_node_at(path).params={}
	_refresh_tree()

func _remove() -> void:
	if path.is_empty():return
	var index:int=path.pop_back()
	_node_at(path).children.remove_at(index)
	_refresh_tree()

func _save() -> void:
	var file:=FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if file==null:
		status.text="Cannot save network profile."
		return
	file.store_string(JSON.stringify(profile,"\t"))
	status.text="Saved to "+SAVE_PATH

func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		status.text="No saved network profile."
		return
	if FileAccess.get_file_as_bytes(SAVE_PATH).size()>65536:
		status.text="Profile too large."
		return
	var candidate:Variant=JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if Profile.compile(candidate).is_empty():
		status.text="Invalid profile — current graph unchanged."
		return
	profile=candidate
	path=[]
	_refresh_tree()
	status.text="Loaded. Apply to use it."

func _available() -> bool:
	return host!=null and host.runtime!=null and host.runtime.has_method("network_layers_support") and host.runtime.network_layers_support() and host.runtime.has_method("network_program_support") and host.runtime.network_program_support()

func _poll() -> void:
	if not is_visible_in_tree():return
	var available:=_available()
	var selected:bool=host!=null and host.selected>=0 and host.agents.has(host.selected)
	apply_button.disabled=not available or not selected
	reset_button.disabled=not available or not selected
	if not available:
		status.text="Authoring only: native SDK/network bridge update required."
	elif not selected:
		status.text="Select a character to apply a profile."
	else:
		var net:PackedFloat32Array=host.runtime.network_status(host.selected)
		if net.size()==12:
			active_state=clampi(int(net[0]),0,4)
			_mark_live()
			status.text="Live: %s%s · arms %.2f / %.2f" % [Profile.STATES[clampi(int(net[0]),0,4)]," (grabbing)" if net[10]>0.5 else "",net[2],net[3]]

func _apply() -> void:
	if not _available() or host.selected<0 or not host.agents.has(host.selected):return
	var values:=Profile.compile(profile)
	if values.is_empty():
		status.text="Invalid profile; nothing applied."
		return
	var result:int=host.runtime.network_program(host.selected,Profile.program(profile))
	if result==0:result=host.runtime.network_layers(host.selected,values)
	host._set_status("DeliriumNetwork layers applied to selected character." if result==0 else "Native network profile rejected.")

func _reset() -> void:
	if not _available() or host.selected<0 or not host.agents.has(host.selected):return
	var result:int=host.runtime.network_program(host.selected,"[[],[],[],[],[]]")
	if result==0:result=host.runtime.network_layers(host.selected,PackedFloat32Array())
	host._set_status("Native network defaults restored." if result==0 else "Reset rejected.")
