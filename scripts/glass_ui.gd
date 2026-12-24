extends Node
## Shared scene capture; each visible glass region samples the same pre-HUD image.
const Backdrop=preload("res://assets/ui/glass/backdrop.gdshader")
const Batch=preload("res://scripts/glass_batch.gd")
var enabled:=true
func _ready()->void:
	get_tree().node_added.connect(_node_added)
func set_blur_enabled(on:bool)->void:
	enabled=on
	for n in get_tree().get_nodes_in_group("glass_backdrops"):n.visible=on
	for n in get_tree().get_nodes_in_group("glass_batches"):n.set_blur(on)
	for n in get_tree().get_nodes_in_group("glass_captures"):
		n.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT if on else BackBufferCopy.COPY_MODE_DISABLED
func capture(parent:Control,after:Control)->void:
	var copy:=BackBufferCopy.new()
	copy.name="GlassSceneCapture"
	copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT if enabled else BackBufferCopy.COPY_MODE_DISABLED
	parent.add_child(copy)
	parent.move_child(copy,after.get_index()+1)
	copy.add_to_group("glass_captures")
func _node_added(node:Node)->void:
	if node is Button or node is PanelContainer or node is Panel or node is TabContainer or node is LineEdit:
		_attach.call_deferred(node)
func _attach(node)->void:
	if not is_instance_valid(node) or not node.is_inside_tree() or node.has_meta("glass_backdrop"):return
	var key:String="normal" if node is BaseButton or node is LineEdit else "panel"
	var s:StyleBoxFlat=node.get_theme_stylebox(key) as StyleBoxFlat
	if s==null or not s.has_meta("glass_blur"):return
	var plate:=ColorRect.new()
	plate.name="FrostedBackdrop"
	plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
	plate.show_behind_parent=true
	var m:=ShaderMaterial.new()
	m.shader=Backdrop
	m.set_shader_parameter("corner",float(s.corner_radius_top_left))
	m.set_shader_parameter("blur_px",float(s.get_meta("glass_blur")))
	plate.material=m
	node.add_child(plate,false,Node.INTERNAL_MODE_FRONT)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.add_to_group("glass_backdrops")
	plate.visible=enabled
	node.set_meta("glass_backdrop",true)
	var resize_plate:=func():
		if is_instance_valid(plate):m.set_shader_parameter("dimensions",Vector2(maxf(1.0,plate.size.x),maxf(1.0,plate.size.y)))
	plate.resized.connect(resize_plate)
	resize_plate.call()
func batch(parent:Control)->Control:
	var b:=Batch.new()
	b.show_behind_parent=true
	parent.add_child(b,false,Node.INTERNAL_MODE_FRONT)
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.set_blur(enabled)
	return b
func tilt(name:String)->float:
	# Deterministic variation; never random per frame.
	var variants:Array[float]=[-5.0,3.0,-2.5,5.0,-3.5,2.0]
	return deg_to_rad(variants[absi(name.hash())%variants.size()])
func tool_button(b:Button,name:String)->void:
	b.set_meta("glass_tool",true)
	b.rotation=tilt(name)
	var pivot:=func():b.pivot_offset=b.size*0.5
	b.resized.connect(pivot)
	pivot.call()
