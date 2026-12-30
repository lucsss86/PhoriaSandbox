extends RefCounted
const Original=preload("res://scripts/experimental_ui.gd")
static func tile(active:bool=false)->StyleBoxFlat:
	var s:=Original.outline(active,false,false)
	s.bg_color=Color(.15,.16,.17,.98) if active else Color(.035,.04,.045,.97);s.border_color=Color(1,1,1,.19 if active else .095);s.set_corner_radius_all(1);s.set_content_margin_all(7)
	return s
static func panel()->StyleBoxFlat:
	var s:=tile();s.bg_color=Color(0,0,0,.88);s.set_content_margin_all(11);return s
static func theme()->Theme:
	var t:=Theme.new();var f:=SystemFont.new();f.font_names=PackedStringArray(["Noto Sans","Roboto","Arial"]);f.font_weight=600;t.default_font=f;t.default_font_size=14
	for cls in ["Label","Button","OptionButton","CheckButton","CheckBox","LineEdit","SpinBox","TabContainer","PopupMenu"]:
		for key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color","font_selected_color","default_color"]:t.set_color(key,cls,Color.WHITE)
		t.set_color("font_placeholder_color",cls,Color(1,1,1,.42))
		for state in ["normal","hover","pressed","hover_pressed","disabled","read_only","focus"]:t.set_stylebox(state,cls,tile(state in ["hover","pressed","hover_pressed"]))
	for cls in ["PanelContainer","Panel","PopupMenu","TabContainer"]:t.set_stylebox("panel",cls,panel())
	return t
static func restyle(node:Node)->void:
	if node is Label:
		node.add_theme_color_override("font_color",Color(1,1,1,.82))
	if node is Button:
		for k in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:node.add_theme_color_override(k,Color.WHITE)
		for k in ["normal","hover","pressed","hover_pressed","disabled"]:node.add_theme_stylebox_override(k,tile(k in ["pressed","hover_pressed","hover"]))
	for kid in node.get_children():restyle(kid)
