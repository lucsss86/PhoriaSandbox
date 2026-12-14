extends RefCounted
## Native, timeline-owned directional behaviors; editor guides never enter the render viewport.
const NAMES=["Directed impulse","Directed walk","Directed drag"]
const TYPES=["impulse","walk_direction","drag_direction"]
var a
var w
var host
var controls:VBoxContainer
var speed:SpinBox
var distance:SpinBox
var response:SpinBox
var walk_row:HBoxContainer
var drag_row:HBoxContainer
var response_row:HBoxContainer
var anchor_track:=""
var anchor_part:=0
var anchor_local:=Vector3.ZERO
var anchor_world:=Vector3.ZERO
var pointer_active:=false
var active:Dictionary={}

func _init(anim)->void:
	a=anim;host=a.host

func _field(label:String,lo:float,hi:float,step:float,initial:float)->SpinBox:
	var row:=HBoxContainer.new();controls.add_child(row)
	var l:=Label.new();l.text=label;l.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(l)
	var spin:=SpinBox.new();spin.min_value=lo;spin.max_value=hi;spin.step=step;spin.value=initial;spin.custom_minimum_size.x=95;row.add_child(spin)
	return spin

func setup(workspace,parent:VBoxContainer)->void:
	w=workspace;controls=VBoxContainer.new();parent.add_child(controls)
	speed=_field("Walk speed (%)",0,100,1,65);walk_row=speed.get_parent()
	distance=_field("Drag distance (m)",0.05,50,0.05,3);drag_row=distance.get_parent()
	response=_field("Drag response",0.5,30,0.5,12);response_row=response.get_parent()
	w.button(controls,"Load selected key",load_selected)
	w.button(controls,"Update selected key",update_selected)
	controls.hide()

func kind()->String:
	if w==null or w.behavior.selected<0:return ""
	var idx:int=NAMES.find(w.behavior.get_item_text(w.behavior.selected))
	return TYPES[idx] if idx>=0 else ""

func selection_changed()->void:
	var typ:String=kind();controls.visible=not typ.is_empty()
	walk_row.visible=typ=="walk_direction";drag_row.visible=typ=="drag_direction";response_row.visible=typ=="drag_direction"
	if not typ.is_empty():
		w.shot_direction.text="0,0,-1"
		w.target_label.text="Drag from a body part to draw an arrow; or enter X,Y,Z. Add behavior to key it."

func direction()->Vector3:
	var values:PackedStringArray=w.shot_direction.text.split(",",false)
	if values.size()!=3:return Vector3.ZERO
	for v in values:
		if not v.strip_edges().is_valid_float():return Vector3.ZERO
	var v:=Vector3(values[0].to_float(),values[1].to_float(),values[2].to_float())
	if kind()=="walk_direction":v.y=0.0
	return v.normalized() if v.is_finite() and v.length_squared()>0.000001 else Vector3.ZERO

func _world_point(id:int,part:int,local:Vector3)->Vector3:
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147 or part<0 or part>=21:return host.runtime.center(id)
	var p:Vector3=host.recovery._p(f,part)+host.recovery._q(f,part)*local
	return Vector3(p.x,p.z,-p.y)

func begin_pointer(point:Vector3,ray:Vector3)->bool:
	if kind().is_empty() or not a.bindings.has(a.target_key) or a.bindings[a.target_key].type!="actor":return false
	var id:int=a.bindings[a.target_key].id
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147 or a.part<0 or a.part>=21:return false
	anchor_track=a.target_key;anchor_part=a.part;anchor_world=point
	anchor_local=host.recovery._q(f,anchor_part).inverse()*(a._native(point)-host.recovery._p(f,anchor_part))
	pointer_active=true;a.dragging=true;host.drag_depth=maxf(0.1,host.cam.global_position.distance_to(point))
	w.target_label.text="Drag the arrow tip, then release. Direction can also be edited numerically."
	if direction()==Vector3.ZERO:w.shot_direction.text="%.4f,%.4f,%.4f"%[ray.x,ray.y,ray.z]
	return true

func drag_pointer(p:Vector3)->bool:
	if not pointer_active:return false
	var delta:Vector3=p-anchor_world
	if kind()=="walk_direction":delta.y=0.0
	if delta.length()>0.035:
		var v:Vector3=delta.normalized()
		w.shot_direction.text="%.5f,%.5f,%.5f"%[v.x,v.y,v.z]
		if kind()=="drag_direction":distance.value=clampf(delta.length(),distance.min_value,distance.max_value)
	return true

func end_pointer()->bool:
	if not pointer_active:return false
	pointer_active=false;a.dragging=false
	w.target_label.text="Direction set. Add behavior, or update the selected key."
	return true

func event()->Dictionary:
	var typ:String=kind()
	if typ.is_empty() or not a.bindings.has(a.target_key) or a.bindings[a.target_key].type!="actor":return {}
	var dir:Vector3=direction()
	if dir==Vector3.ZERO:a._note("Enter a nonzero X,Y,Z direction");return {}
	var id:int=a.bindings[a.target_key].id
	var p:int=anchor_part if anchor_track==a.target_key else a.part
	var local:Vector3=anchor_local if anchor_track==a.target_key else Vector3.ZERO
	if p<0 or p>=21 or host.runtime.is_severed(id,p):a._note("Select an attached body part");return {}
	if typ=="impulse" and w.strength.value<=0:a._note("Impulse force must be positive");return {}
	return {"type":typ,"part":p,"local_point":local,"point":_world_point(id,p,local),"direction":dir,"strength":w.strength.value,"speed":speed.value/100.0,"distance":distance.value,"response":response.value}

func add()->void:
	var ev:Dictionary=event()
	if ev.is_empty():return
	a.event_data=ev;a._insert("reaction","full euphoria");a.event_data.clear()

func load_selected()->void:
	var ev:Dictionary=a.selected_key.get("event",{})
	var idx:int=TYPES.find(ev.get("type",""))
	if idx<0 or a.selected_key_track!=a.target_key:a._note("Select a directed behavior timeline key");return
	w.behavior.select(idx);w._select_behavior(idx)
	anchor_track=a.target_key;anchor_part=int(ev.get("part",0));anchor_local=ev.get("local_point",Vector3.ZERO)
	var v:Vector3=ev.get("direction",Vector3.FORWARD)
	w.shot_direction.text="%.5f,%.5f,%.5f"%[v.x,v.y,v.z]
	w.strength.value=float(ev.get("strength",65));speed.value=float(ev.get("speed",0.65))*100.0;distance.value=float(ev.get("distance",3));response.value=float(ev.get("response",12))
	w.duration.value=a._range_end(a.target_key,a.selected_key)-float(a.selected_key.t)
	a._note("Loaded directed key; edit parameters, then Update selected key")

func update_selected()->void:
	if a.playing or a.recording or a.selected_key_track!=a.target_key or not TYPES.has(a.selected_key.get("event",{}).get("type","")):a._note("Select a directed timeline key first");return
	var ev:Dictionary=event()
	if ev.is_empty():return
	a.remember();a.selected_key["event"]=ev
	a.selected_key["end"]=minf(a.length,float(a.selected_key.t)+w.duration.value)
	a._changed(float(a.selected_key.t));a._note("Directed behavior updated")

func impulse(id:int,ev:Dictionary)->int:
	var part:int=int(ev.part)
	if host.runtime.is_severed(id,part):return 0
	return host.runtime.impulse(id,part,_world_point(id,part,ev.get("local_point",Vector3.ZERO)),Vector3(ev.direction).normalized()*float(ev.strength))

func _release(k:String)->void:
	if not active.has(k):return
	var state:Dictionary=active[k];var id:int=state.id
	if host.agents.has(id):
		if state.has("drag"):host.runtime.release(id,int(state.drag.part))
		if state.has("walk"):host.runtime.walk(id,0.0,0.0,float(state.walk.heading))
	active.erase(k)

func release_all()->void:
	for k in active.keys():_release(k)

func tick(k:String,id:int,rows:Dictionary,t:float)->void:
	var walk:Dictionary={};var drag:Dictionary={}
	for uid in rows:
		var row:Dictionary=rows[uid];var typ:String=row.get("event",{}).get("type","")
		if typ=="walk_direction" and (walk.is_empty() or float(row.t)>=float(walk.t)):walk=row
		if typ=="drag_direction" and (drag.is_empty() or float(row.t)>=float(drag.t)):drag=row
	if host.runtime.is_dead(id):_release(k);return
	if not active.has(k) and walk.is_empty() and drag.is_empty():return
	if not active.has(k):active[k]={"id":id}
	var state:Dictionary=active[k]
	if state.has("walk") and walk.is_empty():
		host.runtime.walk(id,0.0,0.0,float(state.walk.heading));state.erase("walk")
	if not walk.is_empty():
		var ev:Dictionary=walk.event;var dir:Vector3=ev.direction;dir.y=0.0
		if dir.length_squared()>0.000001:
			var heading:float=atan2(-dir.x,-dir.z)
			host.runtime.walk(id,0.0,clampf(float(ev.speed),0.0,1.0),heading);state["walk"]={"heading":heading}
	if state.has("drag") and (drag.is_empty() or state.drag.uid!=drag.get("uid",drag.t) or host.runtime.is_severed(id,int(state.drag.part))):
		host.runtime.release(id,int(state.drag.part));state.erase("drag")
	if not drag.is_empty():
		var ev:Dictionary=drag.event;var part:int=int(ev.part)
		if not host.runtime.is_severed(id,part):
			if not state.has("drag"):
				var p:Vector3=_world_point(id,part,ev.get("local_point",Vector3.ZERO))
				var rc:int=host.runtime.grab(id,part,p,p)
				if rc>=0:state["drag"]={"uid":drag.get("uid",drag.t),"part":part,"origin":p,"current":p,"last_t":t}
				else:a._report_behavior(k,drag.get("uid",drag.t),rc,"Directed drag")
			if state.has("drag"):
				var d:Dictionary=state.drag
				var span:float=maxf(1.0/a.FRAME_RATE,a._range_end(k,drag)-float(drag.t))
				var progress:float=clampf((t-float(drag.t))/span,0.0,1.0)
				var goal:Vector3=Vector3(d.origin)+Vector3(ev.direction).normalized()*float(ev.distance)*progress
				var dt:float=maxf(0.0,t-float(d.last_t));d.last_t=t
				d.current=Vector3(d.current).lerp(goal,1.0-exp(-float(ev.response)*dt))
				host.runtime.move_grab(id,part,d.current)
	if not state.has("drag") and not state.has("walk"):active.erase(k)

func draw_guide(canvas:Control)->void:
	if w==null or kind().is_empty() or a.tool_name!="Behavior" or a.recording or a.playing or a.preview_camera or not a.bindings.has(a.target_key) or a.bindings[a.target_key].type!="actor":return
	var id:int=a.bindings[a.target_key].id
	var dir:Vector3=direction()
	if dir==Vector3.ZERO:return
	var p:int=anchor_part if anchor_track==a.target_key else a.part
	var local:Vector3=anchor_local if anchor_track==a.target_key else Vector3.ZERO
	var origin:Vector3=_world_point(id,p,local)
	var typ:String=kind()
	var extent:float=distance.value if typ=="drag_direction" else maxf(0.5,speed.value/35.0) if typ=="walk_direction" else clampf(w.strength.value/35.0,0.4,6.0)
	var target:Vector3=origin+dir*extent
	if host.cam.is_position_behind(origin) or host.cam.is_position_behind(target):return
	var ratio:Vector2=host.render_image.size/Vector2(host.render_view.size)
	var start:Vector2=host.render_image.position+host.cam.unproject_position(origin)*ratio
	var finish:Vector2=host.render_image.position+host.cam.unproject_position(target)*ratio
	var axis:Vector2=(finish-start).normalized()
	if axis.length_squared()<0.001:return
	var col:Color=Color("#ffae50") if typ=="impulse" else Color("#71e8a5") if typ=="walk_direction" else Color("#64cfff")
	var side:Vector2=axis.orthogonal()
	canvas.draw_line(start,finish,col,3.0,true)
	canvas.draw_circle(start,5.0,col)
	canvas.draw_colored_polygon(PackedVector2Array([finish,finish-axis*14+side*7,finish-axis*14-side*7]),col)
