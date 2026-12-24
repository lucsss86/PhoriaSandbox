extends RefCounted
## Shared pale-blue UI; original hand-drawn icon assets remain the glyph source.
const INK=Color(0.17,0.22,0.27)
const BLUE=Color(0.48,0.74,0.95)
static func card(color:Color=Color(1,1,1,0.65),active:bool=false,tool:bool=false,solid:bool=false)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=color if solid else Color(0.78,0.9,1.0,0.62) if active else Color(1,1,1,0.45 if tool else minf(color.a,0.65))
	s.set_corner_radius_all(4 if tool else 9)
	s.set_border_width_all(2 if active else 1)
	s.border_color=BLUE if active else Color(0.75,0.84,0.91,0.96)
	s.shadow_color=Color(0.20,0.29,0.38,0.18);s.shadow_size=3;s.shadow_offset=Vector2(0,2)
	s.content_margin_left=8;s.content_margin_right=8;s.content_margin_top=5;s.content_margin_bottom=5
	if not solid:s.set_meta("glass_blur",10.0 if tool else 14.0)
	return s
static func tool_style(b:Button)->void:
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		b.add_theme_stylebox_override(state,card(Color.WHITE,state in ["pressed","hover_pressed"],true))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
static func theme()->Theme:
	var t:=Theme.new();t.default_font_size=15
	for cls in ["Label","Button","OptionButton","CheckButton","CheckBox","LineEdit","SpinBox","TabContainer","PopupMenu"]:
		for key in ["font_color","font_hover_color","font_pressed_color","font_selected_color","font_focus_color"]:t.set_color(key,cls,INK)
		t.set_color("font_disabled_color",cls,Color(0.48,0.53,0.58))
	for cls in ["Button","OptionButton","CheckButton","CheckBox"]:
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:t.set_stylebox(state,cls,card(Color(0.84,0.92,0.99) if state in ["pressed","hover_pressed"] else Color(0.96,0.97,0.98),state in ["pressed","hover_pressed"]))
		t.set_stylebox("focus",cls,StyleBoxEmpty.new())
	for cls in ["PanelContainer","Panel","PopupMenu","TabContainer"]:t.set_stylebox("panel",cls,card())
	for state in ["tab_selected","tab_hovered","tab_unselected","tab_disabled"]:t.set_stylebox(state,"TabContainer",card(Color(0.86,0.93,0.99) if state=="tab_selected" else Color(0.95,0.96,0.97),state=="tab_selected"))
	for state in ["normal","read_only","focus"]:t.set_stylebox(state,"LineEdit",card(Color(0.91,0.93,0.95),state=="focus"))
	return t
