extends Control
## Independent touch IDs: a second thumb can orbit the editor while flying.
var experimental_outline:=false
var axis:=Vector2.ZERO
var lift:=0.0
var move_id:=-1
var lift_ids:Dictionary={}
var center:=Vector2(64,64)
var radius:=58.0
var ink:=Color(0.20,0.28,0.35,0.96)
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func clear()->void:
	axis=Vector2.ZERO;lift=0.0;move_id=-1;lift_ids.clear();queue_redraw()
func _local(p:Vector2)->Vector2:
	return get_global_transform_with_canvas().affine_inverse()*p
func _vector(p:Vector2)->Vector2:
	var v:Vector2=((p-center)/radius).limit_length(1.0)
	return Vector2(v.x,-v.y) if v.length()>0.08 else Vector2.ZERO
func _vertical()->void:
	lift=0.0
	for v in lift_ids.values():lift+=float(v)
	lift=clampf(lift,-1.0,1.0)
func consume(e:InputEvent)->bool:
	if not is_visible_in_tree():return false
	if e is InputEventScreenTouch:
		var id:int=e.index
		if not e.pressed:
			if move_id==id:move_id=-1;axis=Vector2.ZERO;queue_redraw();return true
			if lift_ids.erase(id):_vertical();queue_redraw();return true
			return false
		var p:Vector2=_local(e.position)
		if p.distance_to(center)<=radius+7.0 and move_id<0:
			move_id=id;axis=_vector(p);queue_redraw();return true
		for direction in [1,-1]:
			var at:=Vector2(153,34 if direction==1 else 96)
			if p.distance_to(at)<28.0:lift_ids[id]=direction;_vertical();queue_redraw();return true
	if e is InputEventScreenDrag:
		if e.index==move_id:axis=_vector(_local(e.position));queue_redraw();return true
		if lift_ids.has(e.index):return true
	return false
func _draw()->void:
	if experimental_outline:
		preload("res://scripts/experimental_ui.gd").draw_round_stick(self,center,radius,Vector2(axis.x,-axis.y))
		for direction in [1,-1]:
			var at:=Vector2(153,34 if direction==1 else 96);draw_texture_rect(preload("res://assets/ui/experimental_exact/rail_2.png"),Rect2(at-Vector2.ONE*31,Vector2.ONE*62),false)
			var tip:Vector2=at-Vector2(0,12*direction);draw_line(at+Vector2(0,12*direction),tip,Color.WHITE,2,true);draw_polyline(PackedVector2Array([tip+Vector2(-9,8*direction),tip,tip+Vector2(9,8*direction)]),Color.WHITE,2,true)
		return
	draw_circle(center,radius,Color(0.94,0.98,1.0,0.57),true,-1,true)
	draw_arc(center,radius-1,0,TAU,40,ink,2.2,true)
	for i in range(4):
		var d:Vector2=Vector2.RIGHT.rotated(PI*0.5*i)
		draw_line(center+d*45,center+d*51,ink,2,true)
	var knob:Vector2=center+Vector2(axis.x,-axis.y)*radius*0.66
	draw_circle(knob,23,Color(0.70,0.85,0.96,0.84),true,-1,true)
	draw_arc(knob,23,0,TAU,24,ink,2,true)
	for direction in [1,-1]:
		var at:=Vector2(153,34 if direction==1 else 96)
		draw_circle(at,26,Color(0.70,0.85,0.96,0.84) if lift*direction>0 else Color(0.94,0.98,1.0,0.70),true,-1,true)
		draw_arc(at,26,0,TAU,24,ink,2,true)
		var tip:Vector2=at-Vector2(0,12*direction)
		draw_line(at+Vector2(0,12*direction),tip,ink,3,true)
		draw_polyline(PackedVector2Array([tip+Vector2(-9,8*direction),tip,tip+Vector2(9,8*direction)]),ink,3,true)
