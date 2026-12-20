extends Control
## Lightweight screen-space indicator. No 3D geometry, texture, or input capture.
var anchor:=Vector2.ZERO
var finger:=Vector2.ZERO
var marker_scale:=1.0
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	z_index=2
	clip_contents=true
	hide()
func update_grab(from:Vector2,to:Vector2,scale_factor:float=1.0)->void:
	if not from.is_finite() or not to.is_finite():
		hide();return
	anchor=from;finger=to;marker_scale=clampf(scale_factor,0.65,1.5)
	show();queue_redraw()
func dot_positions(from:Vector2,to:Vector2,scale_factor:float=1.0)->PackedVector2Array:
	var result:=PackedVector2Array()
	var displacement:=to-from
	var distance:=displacement.length()
	var space:=7.0*scale_factor
	var length_to_draw:=maxf(0.0,distance-15.0*scale_factor)
	if distance<0.001:return result
	var direction:=displacement/distance
	# Limit the workload when a grabbed limb moves outside the view.
	var start:=0.0
	if length_to_draw>4000.0:
		start=length_to_draw-4000.0
	for index in range(mini(600,ceili((length_to_draw-start)/space))):
		result.append(from+direction*(start+float(index)*space))
	return result
func _draw()->void:
	var s:=marker_scale
	for point in dot_positions(anchor,finger,s):
		draw_circle(point,1.75*s,Color.WHITE,true,-1.0,true)
	draw_circle(finger,14.0*s,Color(0,0,0,0.19),true,-1.0,true)
	draw_arc(finger,14.0*s,0.0,TAU,48,Color(1,1,1,.92),1.35*s,true)
	draw_arc(finger,8.3*s,0.0,TAU,36,Color(1,1,1,.95),1.2*s,true)
	draw_circle(finger,3.1*s,Color.WHITE,true,-1.0,true)
