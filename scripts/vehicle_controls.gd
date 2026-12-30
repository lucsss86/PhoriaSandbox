extends RefCounted
const PATH="user://phoria-vehicle-controls.cfg"
var device:=-1
var steering_axis:=0
var throttle_axis:=2
var brake_axis:=3
var clutch_axis:=1
var brake_button:=-1
var throttle_inverted:=true
var brake_inverted:=true
var clutch_inverted:=true
var manual:=false
var shift_up:=4
var shift_down:=5
var steering_deadzone:=.025
var gear_buttons:Array[int]=[-1,-1,-1,-1,-1,-1,-1]
var last_up:=false
var last_down:=false
func _init():
	var c:=ConfigFile.new()
	if c.load(PATH)==OK:
		for k in ["device","steering_axis","throttle_axis","brake_axis","clutch_axis","brake_button","throttle_inverted","brake_inverted","clutch_inverted","manual","shift_up","shift_down","steering_deadzone","gear_buttons"]:
			if c.has_section_key("wheel",k):set(k,c.get_value("wheel",k))
func save()->void:
	var c:=ConfigFile.new()
	for k in ["device","steering_axis","throttle_axis","brake_axis","clutch_axis","brake_button","throttle_inverted","brake_inverted","clutch_inverted","manual","shift_up","shift_down","steering_deadzone","gear_buttons"]:c.set_value("wheel",k,get(k))
	c.save(PATH)
func _pedal(axis:int,inverted:bool)->float:
	if axis<0:return 0
	var a:float=Input.get_joy_axis(device,axis);return clampf((1.0-a if inverted else a+1.0)*.5,0,1)
func sample()->Dictionary:
	if device<0 or not Input.get_connected_joypads().has(device):return {}
	var steer:=Input.get_joy_axis(device,steering_axis)
	if absf(steer)<steering_deadzone:steer=0
	var up:bool=Input.is_joy_button_pressed(device,shift_up);var down:bool=Input.is_joy_button_pressed(device,shift_down)
	var shift:int=int(up and not last_up)-int(down and not last_down);last_up=up;last_down=down
	var gear: int=-2
	for i in gear_buttons.size():
		if gear_buttons[i]>=0 and Input.is_joy_button_pressed(device,gear_buttons[i]):gear=i if i>0 else -1
	return {"steer":steer,"throttle":_pedal(throttle_axis,throttle_inverted),"brake":1.0 if brake_button>=0 and Input.is_joy_button_pressed(device,brake_button) else _pedal(brake_axis,brake_inverted),"clutch":_pedal(clutch_axis,clutch_inverted),"manual":manual,"shift":shift,"gear":gear}
func build(parent:Control,host)->void:
	host._heading(parent,"DRIVING INPUT")
	var pick:=OptionButton.new();parent.add_child(pick);pick.add_item("Keyboard / touch",-1)
	for id in Input.get_connected_joypads():pick.add_item(Input.get_joy_name(id),id)
	pick.select(0)
	for i in pick.item_count:
		if pick.get_item_id(i)==device:pick.select(i)
	pick.item_selected.connect(func(i:int):device=pick.get_item_id(i);save())
	for row in [["steering_axis","Steering axis",0,15],["throttle_axis","Throttle axis",-1,15],["brake_axis","Brake axis",-1,15],["clutch_axis","Clutch axis",-1,15],["brake_button","Brake button (−1 = axis)",-1,31],["shift_up","Shift up button",0,31],["shift_down","Shift down button",0,31]]:
		var k:String=row[0];host._slider(parent,row[1],row[2],row[3],get(k),func(v:float):set(k,int(v));save())
	for row in [["throttle_inverted","Invert throttle"],["brake_inverted","Invert brake"],["clutch_inverted","Invert clutch"],["manual","Manual transmission"]]:
		var k:String=row[0];host._check(parent,row[1],get(k),func(v:bool):set(k,v);save())
	for i in 7:
		host._slider(parent,"Reverse button" if i==0 else "Gear %d button"%i,-1,31,gear_buttons[i],func(v:float):gear_buttons[i]=int(v);save())
