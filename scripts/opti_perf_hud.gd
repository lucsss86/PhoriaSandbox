extends CanvasLayer
# Originally made by R_4d. OptiPhoria diagnostics, idle while disabled.
var host:Node
var label:Label
var elapsed:=0.0
func _ready()->void:
	layer=119
	label=Label.new()
	label.position=Vector2(12,58)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color",Color.WHITE)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",4)
	add_child(label)
	set_enabled(false)
func set_enabled(enabled:bool)->void:
	visible=enabled
	set_process(enabled)
	elapsed=0.25
func _process(dt:float)->void:
	elapsed+=dt
	if elapsed<0.25 or not is_instance_valid(host):return
	elapsed=0.0
	label.text="OptiPhoria | %d FPS | %d characters\nPhysics %.2f ms | Host %.2f ms%s" % [Engine.get_frames_per_second(),host.agents.size(),host.native_live_ms,host.host_live_ms," | paused" if not host.running else ""]
