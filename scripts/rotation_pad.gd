extends Control
## Screen-aligned XYZ rotation, independent of the placement/grab pointer.
signal freeze_requested
var experimental:=false
var show_freeze:=true
var exact_scale:=1.0
var freeze_center:=Vector2(132,49)
var freeze_radius:=40.0
var freeze_finger:=-2
var freeze_art:Texture2D
var axis:=Vector3.ZERO
var finger:int=-2
var kind:int=0
var center:=Vector2(49,49)
var radius:float=43.0
const INK=Color(0.20,0.29,0.37,0.96)
func _ready()->void:mouse_filter=Control.MOUSE_FILTER_IGNORE;size=Vector2(145,102)
func clear()->void:finger=-2;freeze_finger=-2;kind=0;axis=Vector3.ZERO;queue_redraw()
func configure_exact(on:bool,k:float=1.0,with_freeze:bool=true)->void:
	if experimental==on and is_equal_approx(exact_scale,k) and show_freeze==with_freeze:return
	experimental=on;exact_scale=k;show_freeze=with_freeze;clear()
	if on:
		center=(Vector2(87,186) if show_freeze else Vector2(87,88))*k;radius=77*k;freeze_center=Vector2(132,49)*k;freeze_radius=40*k;size=(Vector2(180,278) if show_freeze else Vector2(175,177))*k
	else:center=Vector2(49,49);radius=43;size=Vector2(145,102)
func _direction(p:Vector2)->Vector3:
	var v:=p-center
	if v.length()<radius*.19 or v.length()>radius*1.2:return Vector3.ZERO
	if absf(v.x)>absf(v.y):return Vector3(0,signf(v.x),0)
	return Vector3(-signf(v.y),0,0)
func _local(p:Vector2)->Vector2:return get_global_transform_with_canvas().affine_inverse()*p
func _update_vector(p:Vector2)->void:
	if experimental and kind==1:
		axis=_direction(p)
	elif kind==1:
		var v:Vector2=((p-center)/radius).limit_length(1.0)
		axis=Vector3(-v.y,v.x,0.0) if v.length()>0.08 else Vector3.ZERO
	queue_redraw()
func _press(p:Vector2,id:int)->bool:
	var local:Vector2=_local(p)
	if experimental and show_freeze and local.distance_to(freeze_center)<=freeze_radius:
		if freeze_finger==-2:freeze_finger=id;freeze_requested.emit();queue_redraw()
		return true
	if finger!=-2:return false
	if experimental:
		if local.distance_to(center)>radius+4*exact_scale:return false
		kind=1;finger=id;_update_vector(local);return true
	if local.distance_to(center)<=radius+4.0:kind=1;finger=id;_update_vector(local);return true
	for direction in [-1,1]:
		if local.distance_to(Vector2(122,26 if direction<0 else 72))<20.0:
			kind=2;finger=id;axis=Vector3(0,0,float(direction));queue_redraw();return true
	return false
func consume(e:InputEvent)->bool:
	if not is_visible_in_tree():return false
	if e is InputEventScreenTouch:
		if e.pressed:return _press(e.position,e.index)
		if freeze_finger==e.index:freeze_finger=-2;queue_redraw();return true
		if finger==e.index:finger=-2;kind=0;axis=Vector3.ZERO;queue_redraw();return true
	elif e is InputEventScreenDrag:
		if freeze_finger==e.index:return true
		if finger==e.index:_update_vector(_local(e.position));return true
	elif e is InputEventMouseButton and e.device!=-1 and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:return _press(e.position,-1)
		if freeze_finger==-1:freeze_finger=-2;queue_redraw();return true
		if finger==-1:finger=-2;kind=0;axis=Vector3.ZERO;queue_redraw();return true
	elif e is InputEventMouseMotion and e.device!=-1 and finger==-1:_update_vector(_local(e.position));return true
	return false
func world_axis(camera:Camera3D)->Vector3:
	return (camera.global_basis.x*axis.x+camera.global_basis.y*axis.y-camera.global_basis.z*axis.z).limit_length(1.0)
func _draw()->void:
	if experimental:
		var wh:=Vector2(175,177)*exact_scale
		draw_texture_rect(preload("res://assets/ui/experimental_exact/rotation.png"),Rect2(center-wh*.5,wh),false)
		for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			var dir:Vector2=d;var at:=center+dir*radius*.55;var side:=dir.orthogonal();var active:bool=axis.dot(Vector3(-dir.y,dir.x,0))>0.5
			var color:=Color(0.65,0.82,1.0) if active else Color.WHITE
			var tip:=at+dir*radius*.13;draw_line(at-dir*radius*.16,tip,color,maxf(1.0,2.3*exact_scale),true)
			draw_polyline(PackedVector2Array([tip-dir*radius*.12+side*radius*.11,tip,tip-dir*radius*.12-side*radius*.11]),color,maxf(1.0,2.3*exact_scale),true)
		if show_freeze:
			var sz:=Vector2(97,98)*exact_scale
			draw_texture_rect(preload("res://assets/ui/experimental_exact/freeze.png"),Rect2(freeze_center-sz*.5,sz),false,Color(0.78,0.78,0.78) if freeze_finger!=-2 else Color.WHITE)
			# Existing Freeze artwork, recentered and reduced; only the glyph is recolored.
			if freeze_art==null:freeze_art=preload("res://scripts/experimental_ui.gd").white_art(preload("res://assets/ui/polished/exact_Freeze.png"))
			var glyph:=Vector2.ONE*freeze_radius*.85
			draw_texture_rect(freeze_art,Rect2(freeze_center-glyph*.5,glyph),false)
		return
	draw_circle(center,radius,Color(0.94,0.98,1,0.74),true,-1,true);draw_arc(center,radius-1,0,TAU,32,INK,2,true)
	for i in range(4):
		var d:Vector2=Vector2.RIGHT.rotated(i*PI*0.5);draw_line(center+d*32,center+d*39,INK,2,true)
	var knob:Vector2=center+Vector2(axis.y,-axis.x)*radius*0.62
	draw_circle(knob,19,Color(0.65,0.83,0.94,0.91),true,-1,true);draw_arc(knob,19,0,TAU,24,INK,2,true)
	var font:Font=ThemeDB.fallback_font
	draw_string(font,center+Vector2(-22,4),"XYZ",HORIZONTAL_ALIGNMENT_CENTER,44,12,INK)
	for direction in [-1,1]:
		var p:=Vector2(122,26 if direction<0 else 72);draw_circle(p,18,Color(0.65,0.83,0.94,0.9) if axis.z*direction>0 else Color(0.94,0.98,1,0.74),true,-1,true)
		draw_arc(p,18,0,TAU,24,INK,2,true);draw_string(font,p+Vector2(-15,4),"Z−" if direction<0 else "Z+",HORIZONTAL_ALIGNMENT_CENTER,30,12,INK)
