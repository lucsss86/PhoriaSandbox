extends Control
var animator
const LABEL_WIDTH=104.0
const ROW=20.0
var scroll_row:=0
var resize_key:Dictionary={}
var resize_track:String=""
var edge:int=0
var touch_index:int=-1
var resize_origin:Vector2
var resizing:=false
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
			if k==animator.selected_key_track and is_same(f,animator.selected_key):draw_rect(Rect2(x-2,yy-1,maxf(5,end-x+4),hh+2),Color.WHITE,false,2)
			for handle in [x,end]:draw_rect(Rect2(handle-2,yy,4,hh),fill.lightened(.3))
			if end-x>35:draw_string(font,Vector2(x+4,yy+hh-1),animator.range_label(f),HORIZONTAL_ALIGNMENT_LEFT,maxf(1,end-x-8),8,Color("192a3c"))
		for f in animator.tracks[k]["keys"]:
			if not animator._is_pose(f):continue
			var x:float=_x(float(f["t"]));var yy:float=_pose_y(y,f)
			var color:Color=Color("8be5b4") if animator.tracks[k]["type"] in ["camera","light"] else (Color("ba96e5") if f.kind=="muscle" else Color("f2c16b"))
			var picked:bool=k==animator.selected_key_track and is_same(f,animator.selected_key)
			if animator.frame_mode:
				var rect:=Rect2(x,yy-4,_cell_width(),8);draw_rect(rect,color)
				if picked:draw_rect(rect.grow(1),Color.WHITE,false,2)
			else:
				var polygon:=PackedVector2Array([Vector2(x,yy-4),Vector2(x+5,yy),Vector2(x,yy+4),Vector2(x-5,yy)])
				draw_colored_polygon(polygon,color)
				if picked:polygon.append(polygon[0]);draw_polyline(polygon,Color.WHITE,2,true)
	var x:float=_x(animator.playhead);draw_line(Vector2(x,0),Vector2(x,size.y),Color("f2c16b"),2)
func _pose_y(y:float,f:Dictionary)->float:return y+(14.0 if f.kind=="muscle" else 6.0)
func _cell_width()->float:return maxf(2.0,_width()/maxf(1.0,animator.length*animator.edit_fps))
func _begin(p:Vector2)->void:
	if animator.recording:return
	resize_key={};resize_track="";resizing=false
	var keys:Array=_rows();var i:int=scroll_row+floori(p.y/ROW)
	if i<0 or i>=keys.size() or p.x<LABEL_WIDTH-6:
		animator.clear_key_selection()
		if i>=0 and i<keys.size():animator.target_key=keys[i];animator._refresh_tracks()
		if p.x>=LABEL_WIDTH:animator.seek(_time(p.x))
		return
	var k:String=keys[i];var y:float=floorf(p.y/ROW)*ROW;var rows:Array=animator.tracks[k]["keys"]
	var candidates:Array=[]
	# Pose/muscle glyphs are hit-tested independently of the range beneath them.
	for j in range(rows.size()-1,-1,-1):
		var f:Dictionary=rows[j];var x:float=_x(float(f.t))
		if animator._is_pose(f):
			var yy:float=_pose_y(y,f)
			if absf(p.y-yy)<=5.0 and (p.x>=x-3 and p.x<=x+_cell_width()+2 if animator.frame_mode else absf(p.x-x)<=6.0):candidates.append(j)
	for j in range(rows.size()-1,-1,-1):
		var f:Dictionary=rows[j]
		if not animator._is_range(f):continue
		var x:float=_x(float(f.t));var e:float=_x(animator._range_end(k,f));var yy:float=y+(11.0 if f.kind=="reaction" else 2.0)
		if p.y>=yy-1 and p.y<=yy+10 and p.x>=x-5 and p.x<=e+5:candidates.append(j)
	if candidates.is_empty():
		animator.clear_key_selection();animator.target_key=k;animator._refresh_tracks();animator.seek(_time(p.x));return
	# Repeated taps on overlapping items cycle through them instead of deleting an arbitrary item.
	var index:int=candidates[0]
	if animator.selected_key_track==k:
		var prior:int=candidates.find(animator.selected_key_index())
		if prior>=0 and candidates.size()>1:index=candidates[(prior+1)%candidates.size()]
	animator.select_timeline_key(k,index,false)
	var f:Dictionary=rows[index]
	if animator._is_range(f):
		var start:float=absf(p.x-_x(float(f.t)));var finish:float=absf(p.x-_x(animator._range_end(k,f)))
		if minf(start,finish)<=5.0:resize_key=f;resize_track=k;edge=0 if start<=finish else 1;resize_origin=p
	animator.seek(_time(p.x) if animator._is_range(f) else float(f.t));animator._refresh_keys()
func _drag(p:Vector2)->void:
	if resize_key.is_empty():return
	if not resizing:
		if p.distance_to(resize_origin)<4.0:return
		animator.remember();animator.stop();resizing=true
	animator.resize_range(resize_track,resize_key,edge,_time(p.x))
func _end()->void:
	if resizing and not resize_key.is_empty():animator.seek(float(resize_key["t"]) if edge==0 else float(resize_key["end"]))
	resize_key={};resize_track="";resizing=false;touch_index=-1;queue_redraw()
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
