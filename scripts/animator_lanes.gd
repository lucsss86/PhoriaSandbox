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
var trajectory_hold:=false
var trajectory_timer:Timer
var hold_origin:=Vector2.ZERO
var frame_offset:=0
var frame_scroll_active:=false
var frame_scroll_origin:=0.0
var frame_scroll_initial:=0
const FRAME_CELL:=40.0
const FRAME_HEADER:=38.0
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP;custom_minimum_size.y=68
	trajectory_timer=Timer.new();trajectory_timer.one_shot=true;trajectory_timer.wait_time=.45;add_child(trajectory_timer)
	trajectory_timer.timeout.connect(func():
		if trajectory_hold and animator.selected_key.get("event",{}).get("type","")=="phys_trajectory":
			animator.workspace.trajectory_settings(animator.selected_key)
			trajectory_hold=false)
func _rows()->Array:
	if animator==null:return []
	return animator.bindings.keys()
func _width()->float:return maxf(1.0,size.x-LABEL_WIDTH-8.0)
func _x(t:float)->float:
	if animator.frame_mode:return (t*animator.edit_fps-frame_offset)*FRAME_CELL
	return LABEL_WIDTH+_width()*t/maxf(animator.length,1.0)
func _time(x:float)->float:
	if animator.frame_mode:return clampf(roundf(frame_offset+x/FRAME_CELL)/animator.edit_fps,0.0,animator.length)
	return clampf((x-LABEL_WIDTH)/_width(),0.0,1.0)*animator.length
func _visible_frames()->int:return maxi(1,floori(size.x/FRAME_CELL))
func show_frame(index:int)->void:
	if animator==null or not animator.frame_mode:return
	if index<frame_offset:frame_offset=index
	elif index>=frame_offset+_visible_frames():frame_offset=index-_visible_frames()+1
	frame_offset=clampi(frame_offset,0,maxi(0,animator.frame_count()-_visible_frames()))
	queue_redraw()
func _draw_frame_strip()->void:
	var font:Font=ThemeDB.fallback_font
	var count:int=animator.frame_count()
	frame_offset=clampi(frame_offset,0,maxi(0,count-_visible_frames()))
	var selected:int=animator.display_frame(animator.preview_target if animator.preview_baking else animator.playhead)
	# All objects contribute to the same frame card. The selected track's ranges
	# appear below the cards, with each duration divided into integer frames.
	var marks:Dictionary={}
	for track in animator.tracks.values():
		for row in track.keys:
			if not animator._is_pose(row):continue
			var i:int=clampi(roundi(float(row.t)*animator.edit_fps),0,count-1)
			if i<frame_offset or i>frame_offset+_visible_frames():continue
			var types:Dictionary=marks.get(i,{})
			types["camera" if track.type in ["camera","light"] else row.kind]=true
			marks[i]=types
	for i in range(frame_offset,mini(count,frame_offset+_visible_frames()+1)):
		var x:float=(i-frame_offset)*FRAME_CELL
		var box:=Rect2(x+1,1,FRAME_CELL-2,FRAME_HEADER-3)
		draw_rect(box,Color("486f98") if i==selected else Color("28394b"))
		if i==selected:draw_rect(box,Color("f2c16b"),false,2.0)
		draw_string(font,Vector2(x+4,16),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,FRAME_CELL-8,12,Color.WHITE)
		var types:Dictionary=marks.get(i,{})
		var j:int=0
		for kind in ["pose","muscle","camera"]:
			if not types.has(kind):continue
			var col:Color={"pose":Color("f2c16b"),"muscle":Color("ba96e5"),"camera":Color("8be5b4")}[kind]
			draw_rect(Rect2(x+4+j*10,24,8,6),col);j+=1
		var sample:int=roundi(float(i)*animator.FRAME_RATE/animator.edit_fps)
		if animator._cached_frame(sample):draw_rect(Rect2(x+3,FRAME_HEADER-5,FRAME_CELL-6,2),Color("78cfa3"))
	var k:String=animator.target_key
	if not animator.tracks.has(k):return
	for row in animator.tracks[k].keys:
		if not animator._is_range(row):continue
		var start:float=_x(float(row.t));var end:float=_x(animator._range_end(k,row))
		if end<=0.0 or start>=size.x:continue
		var y:float=FRAME_HEADER+2.0 if row.kind=="physics" else FRAME_HEADER+16.0
		var col:Color=Color("dca04f") if row.kind=="physics" else Color("6ea8c4")
		var l:float=maxf(0.0,start);var r:float=minf(size.x,end)
		draw_rect(Rect2(l,y,maxf(1.0,r-l),12),col)
		var first:int=maxi(frame_offset,roundi(float(row.t)*animator.edit_fps))
		var last:int=mini(frame_offset+_visible_frames()+1,roundi(animator._range_end(k,row)*animator.edit_fps))
		for j in range(first,last+1):
			var x:float=(j-frame_offset)*FRAME_CELL
			draw_line(Vector2(x,y),Vector2(x,y+12),Color(0.08,0.12,0.17,0.45),1.0)
		if start>=0.0:draw_rect(Rect2(start,y,4,12),Color.WHITE)
		if end<=size.x:draw_rect(Rect2(end-4,y,4,12),Color.WHITE)
		if animator.selected_key_track==k and is_same(row,animator.selected_key):draw_rect(Rect2(l,y,maxf(1.0,r-l),12),Color.WHITE,false,1.5)
		if r-l>50:
			draw_string(font,Vector2(l+6,y+10),animator.range_label(row)+" · "+str(roundi((animator._range_end(k,row)-float(row.t))*animator.edit_fps))+"f",HORIZONTAL_ALIGNMENT_LEFT,r-l-10,10,Color("192a3c"))
func _begin_frame(p:Vector2)->void:
	var k:String=animator.target_key
	if p.y>=FRAME_HEADER and animator.tracks.has(k):
		var keys:Array=animator.tracks[k].keys
		for i in range(keys.size()-1,-1,-1):
			var row:Dictionary=keys[i]
			if not animator._is_range(row):continue
			var y:float=FRAME_HEADER+2.0 if row.kind=="physics" else FRAME_HEADER+16.0
			var start:float=_x(float(row.t));var end:float=_x(animator._range_end(k,row))
			if p.y<y-2 or p.y>y+13 or p.x<start-5 or p.x>end+5:continue
			animator.select_timeline_key(k,i,false)
			if minf(absf(p.x-start),absf(p.x-end))<=7:
				resize_key=row;resize_track=k;edge=0 if absf(p.x-start)<=absf(p.x-end) else 1;resize_origin=p
			animator.seek(float(clampi(frame_offset+floori(p.x/FRAME_CELL),0,animator.frame_count()-1))/animator.edit_fps)
			return
	animator.clear_key_selection()
	var frame:int=clampi(frame_offset+floori(p.x/FRAME_CELL),0,animator.frame_count()-1)
	var at:float=float(frame)/animator.edit_fps
	if animator.tracks.has(k):
		var rows:Array=animator.tracks[k].keys
		for i in range(rows.size()):
			if animator._is_pose(rows[i]) and clampi(roundi(float(rows[i].t)*animator.edit_fps),0,animator.frame_count()-1)==frame:
				animator.select_timeline_key(k,i,false);break
	animator.seek(at)
func _draw()->void:
	if animator==null:return
	if animator.frame_mode:_draw_frame_strip();return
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
			var fill:Color=Color("#69d9bd") if f.get("event",{}).get("type","")=="phys_trajectory" else Color("6ea8c4") if reaction else Color("dca04f")
			draw_rect(Rect2(x,yy,maxf(1,end-x),hh),fill)
			if k==animator.selected_key_track and is_same(f,animator.selected_key):draw_rect(Rect2(x-2,yy-1,maxf(5,end-x+4),hh+2),Color.WHITE,false,2)
			for handle in [x,end]:draw_rect(Rect2(handle-2,yy,4,hh),fill.lightened(.3))
			if end-x>35:draw_string(font,Vector2(x+4,yy+hh-1),animator.range_label(f),HORIZONTAL_ALIGNMENT_LEFT,maxf(1,end-x-8),8,Color("192a3c"))
		for f in animator.tracks[k]["keys"]:
			if not animator._is_pose(f):continue
			var x:float=_x(float(f["t"]));var yy:float=_pose_y(y,f)
			var color:Color=Color("8be5b4") if animator.tracks[k]["type"] in ["camera","light"] else (Color("ba96e5") if f.kind=="muscle" else Color("f2c16b"))
			if f.kind=="joint_mode":color=Color("#d51c45") if f.get("physical",false) else Color("#ffc044")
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
	if animator.frame_mode:
		_begin_frame(p)
		frame_scroll_active=resize_key.is_empty() and p.y<FRAME_HEADER
		frame_scroll_origin=p.x;frame_scroll_initial=frame_offset
		return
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
	if trajectory_hold and p.distance_to(hold_origin)>5.0:trajectory_hold=false;trajectory_timer.stop()
	if frame_scroll_active and animator.frame_mode:
		frame_offset=clampi(frame_scroll_initial+roundi((frame_scroll_origin-p.x)/FRAME_CELL),0,maxi(0,animator.frame_count()-_visible_frames()))
		queue_redraw();return
	if resize_key.is_empty():return
	if not resizing:
		if p.distance_to(resize_origin)<4.0:return
		animator.remember();animator.stop();resizing=true
	animator.resize_range(resize_track,resize_key,edge,_time(p.x))
func _end()->void:
	trajectory_hold=false;trajectory_timer.stop()
	if resizing and not resize_key.is_empty():animator.seek(float(resize_key["t"]) if edge==0 else float(resize_key["end"]))
	resize_key={};resize_track="";resizing=false;frame_scroll_active=false;touch_index=-1;queue_redraw()
func _gui_input(event:InputEvent)->void:
	if animator==null:return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if animator.frame_mode:
			frame_offset=clampi(frame_offset+(4 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -4),0,maxi(0,animator.frame_count()-_visible_frames()))
		else:scroll_row+=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
		queue_redraw();accept_event();return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:_begin(event.position);_arm_trajectory_hold(event.position)
		else:_end()
		accept_event()
	elif event is InputEventMouseMotion and (not resize_key.is_empty() or frame_scroll_active or trajectory_hold):_drag(event.position);accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed and touch_index<0:touch_index=event.index;_begin(event.position);_arm_trajectory_hold(event.position)
		elif event.index==touch_index:_end()
		accept_event()
	elif event is InputEventScreenDrag and event.index==touch_index:_drag(event.position);accept_event()
	queue_redraw()

func _arm_trajectory_hold(p:Vector2)->void:
	if animator.selected_key.get("event",{}).get("type","")!="phys_trajectory" or not resize_key.is_empty():return
	trajectory_hold=true;hold_origin=p;trajectory_timer.start()
