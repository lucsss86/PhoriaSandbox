extends VBoxContainer
## Main menu panel: click a binding, then press a physical key or chord.
var capture_action:=""
var capture_modifier:int=0
var capture_button:Button
var status:Label
var buttons:Dictionary={}
func setup()->void:
	var intro:=Label.new();intro.text="Click a key to change it. Press Esc to cancel. Changes save immediately. F2 is reserved for free cursor; Esc opens the menu. Mouse and touch controls are unchanged.";intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(intro)
	status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(status)
	var reset:=Button.new();reset.text="Reset PC bindings only";reset.focus_mode=Control.FOCUS_NONE;add_child(reset);reset.pressed.connect(func():cancel();PCBindings.reset_all();refresh();status.text="Default PC controls restored.")
	for group in PCBindings.GROUPS:
		var title:=Label.new();title.text=group;title.add_theme_font_size_override("font_size",21);add_child(title)
		for spec in PCBindings.GROUPS[group]:
			var action:String=spec[0];var row:=HBoxContainer.new();add_child(row)
			var l:=Label.new();l.text=spec[1];l.size_flags_horizontal=Control.SIZE_EXPAND_FILL;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;row.add_child(l)
			var b:=Button.new();b.custom_minimum_size=Vector2(140,36);b.focus_mode=Control.FOCUS_NONE;row.add_child(b);buttons[action]=b
			b.pressed.connect(begin_capture.bind(action))
	refresh()
func refresh()->void:
	for action in buttons:
		buttons[action].text=PCBindings.text_for(action)
func cancel()->void:
	capture_action="";capture_modifier=0;capture_button=null;refresh()
func begin_capture(action:String)->void:
	cancel();capture_action=action;capture_button=buttons[action];capture_button.text="Press a key…";status.text="Rebinding: "+str(PCBindings.titles[action])
func _finish(code:int)->void:
	var result:String=PCBindings.set_binding(capture_action,code)
	if not result.is_empty():status.text=result;capture_modifier=0;return
	status.text=str(PCBindings.titles[capture_action])+" → "+PCBindings.label(code)+" (saved)";cancel()
func _input(event:InputEvent)->void:
	if capture_action.is_empty():return
	if not is_visible_in_tree():cancel();return
	if not event is InputEventKey:return
	get_viewport().set_input_as_handled()
	if event.echo:return
	var code:int=PCBindings.event_code(event)
	if event.pressed:
		if code==KEY_ESCAPE:cancel();status.text="Binding change cancelled.";return
		if code in [KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META]:capture_modifier=code;return
		_finish(code)
	elif capture_modifier==code and code!=0:_finish(code)
