extends Control
var animator
const LABEL_WIDTH=104.0
const ROW=20.0
var scroll_row:=0
var resize_key:Dictionary={}
var resize_track:String=""
var edge:int=0
var touch_index:int=-1
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP;custom_minimum_size.y=68
func _rows()->Array:
	if animator==null:return []
	return animator.bindings.keys()
func _width()->float:return maxf(1.0,size.x-LABEL_WIDTH-8.0)
func _x(t:float)->float:return LABEL_WIDTH+_width()*t/maxf(animator.length,1.0)
func _time(x:float)->float:return snappedf(clampf((x-LABEL_WIDTH)/_width(),0.0,1.0)*animator.length,1.0/animator.edit_fps) if animator.frame_mode else clampf((x-LABEL_WIDTH)/_width(),0.0,1.0)*animator.length
func _draw()->void:
	if animator==null:return
	var keys:Array=_rows();var font:Font=ThemeDB.fallback_font
	var n:int=maxi(1,floori(size.y/ROW));scroll_row=clampi(scroll_row,0,maxi(0,keys.size()-n))
	for i in range(mini(n,keys.size()-scroll_row)):
		var k:String=keys[scroll_row+i];var y:float=i*ROW
		draw_rect(Rect2(0,y,size.x,ROW-1),Color(0.55,0.75,0.91,0.34 if k==animator.target_key else 0.10))
		draw_string(font,Vector2(4,y+14),str(animator.tracks[k]["name"]),HORIZONTAL_ALIGNMENT_LEFT,LABEL_WIDTH-8,11,Color("e8f0fa"))
		var count:int=mini(240,ceili(animator.length*animator.edit_fps)) if animator.frame_mode else 10
		for j in range(count+1):
			var x:float=_x(animator.length*j/float(count));draw_line(Vector2(x,y),Vector2(x,y+ROW-1),Color(0.30,0.44,0.54,0.18))
		for f in animator.tracks[k]["keys"]:
			if not animator._is_range(f):continue
			var x:float=_x(float(f["t"]));var end:float=_x(animator._range_end(k,f))
			var reaction:bool=f.kind=="reaction"
			var yy:float=y+11 if reaction else y+2
			var hh:float=8 if reaction else 9
			var fill:Color=Color("6ea8c4") if reaction else Color("dca04f")
			draw_rect(Rect2(x,yy,maxf(1,end-x),hh),fill)
			for handle in [x,end]:draw_rect(Rect2(handle-2,yy,4,hh),fill.lightened(.3))
			if end-x>35:draw_string(font,Vector2(x+4,yy+hh-1),animator.range_label(f),HORIZONTAL_ALIGNMENT_LEFT,maxf(1,end-x-8),8,Color("192a3c"))
		for f in animator.tracks[k]["keys"]:
			if not animator._is_pose(f):continue
			var x:float=_x(float(f["t"]))
			if animator.frame_mode:
				draw_rect(Rect2(x,y+3,maxf(2,_width()/(animator.length*animator.edit_fps)),ROW-6),Color("8be5b4") if animator.tracks[k]["type"]=="camera" else (Color("f2c16b") if f["kind"]=="pose" else Color("ba96e5")));continue
			draw_colored_polygon(PackedVector2Array([Vector2(x,y+3),Vector2(x+5,y+10),Vector2(x,y+17),Vector2(x-5,y+10)]),Color("8be5b4") if animator.tracks[k]["type"]=="camera" else (Color(0.62,0.30,0.86) if f["kind"]=="muscle" else Color(0.50,0.82,1.0)))
	var x:float=_x(animator.playhead);draw_line(Vector2(x,0),Vector2(x,size.y),Color("f2c16b"),2)
func _begin(p:Vector2)->void:
	if animator.recording:return
	var keys:Array=_rows();var i:int=scroll_row+floori(p.y/ROW)
	if i>=0 and i<keys.size():
		var k:String=keys[i];animator.target_key=k;animator._refresh_tracks()
		if p.x>=LABEL_WIDTH-7:
			var best:float=10.0
			for key in animator.tracks[k]["keys"]:
				if not animator._is_range(key):continue
				if (fmod(p.y,ROW)>=10.0)!=(key.kind=="reaction"):continue
				for e in [0,1]:
					var dist:float=absf(p.x-_x(float(key["t"]) if e==0 else animator._range_end(k,key)))
					if dist<best:best=dist;resize_key=key;resize_track=k;edge=e
			if not resize_key.is_empty():animator.remember();animator.stop();return
	if p.x>=LABEL_WIDTH:
		animator.seek(_time(p.x))
		if animator.tracks.has(animator.target_key):
			var nearest:int=-1;var distance:float=10.0
			var rows:Array=animator.tracks[animator.target_key]["keys"]
			for j in range(rows.size()):
				var d:float=absf(p.x-_x(float(rows[j]["t"])))
				if d<distance:nearest=j;distance=d
			if nearest>=0:animator.key_view.select(nearest)
func _drag(p:Vector2)->void:
	if not resize_key.is_empty():animator.resize_range(resize_track,resize_key,edge,_time(p.x))
func _end()->void:
	if not resize_key.is_empty():animator.seek(float(resize_key["t"]) if edge==0 else float(resize_key["end"]))
	resize_key={};resize_track="";touch_index=-1;queue_redraw()
func _gui_input(event:InputEvent)->void:
	if animator==null:return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		scroll_row+=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1;queue_redraw();accept_event();return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:_begin(event.position)
		else:_end()
		accept_event()
	elif event is InputEventMouseMotion and not resize_key.is_empty():_drag(event.position);accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed and touch_index<0:touch_index=event.index;_begin(event.position)
		elif event.index==touch_index:_end()
		accept_event()
	elif event is InputEventScreenDrag and event.index==touch_index:_drag(event.position);accept_event()
	queue_redraw()
