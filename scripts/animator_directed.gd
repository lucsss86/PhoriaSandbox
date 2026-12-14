extends RefCounted
## Native, timeline-owned directional behaviors; editor guides never enter the render viewport.
const NAMES=["Push key","Walk key","Drag key"]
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
var quick_mode:=false
var goal:=Vector3.ZERO
var positioned:=false
var handle_mode:="target"
var held_kind:=""
var hold_started:float=0.0
var hold_opened:=false
var compact:PopupPanel
var compact_fields:Dictionary={}
var updating_fields:=false
var coordinates:Array[SpinBox]=[]
var damping_value:float=24.0
var force_value:float=420.0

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
	if not quick_mode:positioned=false
	var typ:String=kind();controls.visible=not typ.is_empty()
	walk_row.visible=typ=="walk_direction";drag_row.visible=typ=="drag_direction";response_row.visible=typ=="drag_direction"
	if not typ.is_empty():
		w.shot_direction.text="0,0,-1"
		w.target_label.text="Pick a body part or object, position its target, then add a key."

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
	if kind().is_empty() or not a.bindings.has(a.target_key) or a.bindings[a.target_key].type not in ["actor","prop"]:return false
	if kind()=="walk_direction" and a.bindings[a.target_key].type!="actor":a._note("Walk keys require a character");return false
	if a.bindings[a.target_key].type=="prop":
		anchor_track=a.target_key;anchor_part=0;anchor_world=point;anchor_local=a.bindings[anchor_track].node.to_local(point);pointer_active=true;a.dragging=true;host.drag_depth=maxf(.1,host.cam.global_position.distance_to(point));goal=point+ray*2;positioned=quick_mode;handle_mode="tip";return true
	var id:int=a.bindings[a.target_key].id
	var f:PackedFloat32Array=host.runtime.part_frames(id)
	if f.size()!=147 or a.part<0 or a.part>=21:return false
	anchor_track=a.target_key;anchor_part=a.part;anchor_world=point
	anchor_local=host.recovery._q(f,anchor_part).inverse()*(a._native(point)-host.recovery._p(f,anchor_part))
	pointer_active=true;a.dragging=true;host.drag_depth=maxf(0.1,host.cam.global_position.distance_to(point));goal=point+ray*2;positioned=quick_mode;handle_mode="tip"
	w.target_label.text="Drag the arrow tip, then release. Direction can also be edited numerically."
	if direction()==Vector3.ZERO:w.shot_direction.text="%.4f,%.4f,%.4f"%[ray.x,ray.y,ray.z]
	return true

func drag_pointer(p:Vector3)->bool:
	if not pointer_active:return false
	if positioned:
		if handle_mode=="origin":
			var delta_move:Vector3=p-anchor_world;anchor_world=p;goal+=delta_move;_update_local_anchor()
		else:goal=p
	var delta:Vector3=p-anchor_world
	if kind()=="walk_direction":delta.y=0.0
	if delta.length()>0.035:
		var v:Vector3=delta.normalized()
		w.shot_direction.text="%.5f,%.5f,%.5f"%[v.x,v.y,v.z]
		if kind()=="drag_direction":distance.value=clampf(delta.length(),distance.min_value,distance.max_value)
		if positioned and kind()=="impulse":w.strength.value=clampf(delta.length()*35,.1,1000)
	return true

func end_pointer()->bool:
	if not pointer_active:return false
	pointer_active=false;a.dragging=false
	w.target_label.text="Target positioned. Add a key or update the selected key."
	if quick_mode:
		if not a.selected_key.is_empty() and a.selected_key_track==anchor_track and absf(float(a.selected_key.t)-a.playhead)<.008 and TYPES.has(a.selected_key.get("event",{}).get("type","")):update_selected()
		else:add()
	return true

func event()->Dictionary:
	var typ:String=kind()
	if typ.is_empty() or not a.bindings.has(a.target_key) or a.bindings[a.target_key].type not in ["actor","prop"]:return {}
	var binding:Dictionary=a.bindings[a.target_key]
	if typ=="walk_direction" and binding.type!="actor":a._note("Walk keys require a character");return {}
	var dir:Vector3=direction()
	if dir==Vector3.ZERO:a._note("Enter a nonzero direction");return {}
	var part:int=anchor_part if anchor_track==a.target_key else a.part
	var local:Vector3=anchor_local if anchor_track==a.target_key else Vector3.ZERO
	if binding.type=="actor" and (part<0 or part>=21 or (host.runtime.is_severed(binding.id,part) and not positioned)):return {}
	var at:Vector3=_anchor_point(a.target_key,part,local)
	var ev:Dictionary={"type":typ,"part":part,"local_point":local,"point":at,"direction":dir,"strength":w.strength.value,"speed":speed.value/100.0,"distance":distance.value,"response":response.value}
	if positioned:
		ev.merge({"positioned":true,"target":goal,"force":force_value,"damping":damping_value},true)
		var axis:Vector3=goal-at
		if typ=="walk_direction":axis.y=0
		if axis.length_squared()>.00001:ev.direction=axis.normalized()
	return ev

func add()->void:
	var ev:Dictionary=event()
	if ev.is_empty():return
	a.physics_duration.value=w.duration.value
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
	positioned=bool(ev.get("positioned",false));goal=ev.get("target",_anchor_point(anchor_track,anchor_part,anchor_local)+v*distance.value);force_value=float(ev.get("force",420));damping_value=float(ev.get("damping",24))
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
	if host.runtime.is_severed(id,part) and not bool(ev.get("positioned",false)):return 0
	return host.runtime.impulse(id,part,_world_point(id,part,ev.get("local_point",Vector3.ZERO)),Vector3(ev.direction).normalized()*float(ev.strength))

func _release(k:String)->void:
	if not active.has(k):return
	var state:Dictionary=active[k]
	if state.has("node"):active.erase(k);return
	var id:int=state.id
	if host.agents.has(id):
		if state.has("drag") and not bool(state.drag.get("positioned",false)):host.runtime.release(id,int(state.drag.part))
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
	if host.runtime.is_dead(id):walk.clear()
	if not active.has(k) and walk.is_empty() and drag.is_empty():return
	if not active.has(k):active[k]={"id":id}
	var state:Dictionary=active[k]
	if state.has("walk") and walk.is_empty():
		host.runtime.walk(id,0.0,0.0,float(state.walk.heading));state.erase("walk")
	if not walk.is_empty():
		var ev:Dictionary=walk.event;var dir:Vector3=ev.direction;dir.y=0.0
		if dir.length_squared()>0.000001:
			if bool(ev.get("positioned",false)):
				dir=Vector3(ev.target)-host.runtime.center(id);dir.y=0
			var heading:float=atan2(-dir.x,-dir.z)
			host.runtime.walk(id,0.0,clampf(float(ev.speed),0.0,1.0)*(clampf(dir.length()/.3,0,1) if bool(ev.get("positioned",false)) else 1.0),heading);state["walk"]={"heading":heading}
	if state.has("drag") and (drag.is_empty() or state.drag.uid!=drag.get("uid",drag.t) or (host.runtime.is_severed(id,int(state.drag.part)) and not bool(state.drag.get("positioned",false)))):
		if not bool(state.drag.get("positioned",false)):host.runtime.release(id,int(state.drag.part))
		state.erase("drag")
	if not drag.is_empty():
		var ev:Dictionary=drag.event;var part:int=int(ev.part)
		if bool(ev.get("positioned",false)) or not host.runtime.is_severed(id,part):
			if not state.has("drag"):
				var p:Vector3=_world_point(id,part,ev.get("local_point",Vector3.ZERO))
				var rc:int=0 if bool(ev.get("positioned",false)) else host.runtime.grab(id,part,p,p)
				if rc>=0:state["drag"]={"uid":drag.get("uid",drag.t),"part":part,"origin":p,"current":p,"last_t":t,"last_point":p,"positioned":bool(ev.get("positioned",false))}
				else:a._report_behavior(k,drag.get("uid",drag.t),rc,"Directed drag")
			if state.has("drag"):
				var d:Dictionary=state.drag
				var span:float=maxf(1.0/a.FRAME_RATE,a._range_end(k,drag)-float(drag.t))
				var progress:float=clampf((t-float(drag.t))/span,0.0,1.0)
				var destination:Vector3=Vector3(ev.target) if bool(ev.get("positioned",false)) else Vector3(d.origin)+Vector3(ev.direction).normalized()*float(ev.distance)
				var drag_goal:Vector3=Vector3(d.origin).lerp(destination,progress)
				var dt:float=maxf(0.0,t-float(d.last_t));d.last_t=t
				d.current=Vector3(d.current).lerp(drag_goal,1.0-exp(-float(ev.response)*dt))
				if bool(ev.get("positioned",false)):
					var at:Vector3=_world_point(id,part,ev.get("local_point",Vector3.ZERO));var velocity:Vector3=(at-Vector3(d.last_point))/maxf(dt,.00001);d.last_point=at
					var force:Vector3=((Vector3(d.current)-at)*float(ev.get("force",420))-velocity*float(ev.get("damping",24))).limit_length(float(ev.get("force",420)))
					if dt>0:host.runtime.impulse(id,part,at,force*dt)
				else:host.runtime.move_grab(id,part,d.current)
	if not state.has("drag") and not state.has("walk"):active.erase(k)

func draw_guide(canvas:Control)->void:
	if w==null or kind().is_empty() or a.tool_name!="Behavior" or a.recording or a.playing or a.preview_camera or not a.bindings.has(a.target_key) or a.bindings[a.target_key].type not in ["actor","prop"]:return
	var dir:Vector3=direction()
	if dir==Vector3.ZERO:return
	var p:int=anchor_part if anchor_track==a.target_key else a.part
	var local:Vector3=anchor_local if anchor_track==a.target_key else Vector3.ZERO
	var origin:Vector3=_anchor_point(a.target_key,p,local)
	var typ:String=kind()
	var extent:float=distance.value if typ=="drag_direction" else maxf(0.5,speed.value/35.0) if typ=="walk_direction" else clampf(w.strength.value/35.0,0.4,6.0)
	var target:Vector3=goal if positioned else origin+dir*extent
	if host.cam.is_position_behind(origin) or host.cam.is_position_behind(target):return
	var ratio:Vector2=host.render_image.size/Vector2(host.render_view.size)
	var start:Vector2=host.render_image.position+host.cam.unproject_position(origin)*ratio
	var finish:Vector2=host.render_image.position+host.cam.unproject_position(target)*ratio
	var axis:Vector2=(finish-start).normalized()
	if axis.length_squared()<0.001:return
	var col:Color=Color("#ffae50") if typ=="impulse" else Color("#71e8a5") if typ=="walk_direction" else Color("#64cfff")
	var side:Vector2=axis.orthogonal()
	canvas.draw_circle(finish,9.0,col,false,2.0,true)
	canvas.draw_line(start,finish,col,3.0,true)
	canvas.draw_circle(start,5.0,col)
	canvas.draw_colored_polygon(PackedVector2Array([finish,finish-axis*14+side*7,finish-axis*14-side*7]),col)


func _anchor_point(k:String,part:int,local:Vector3)->Vector3:
	if not a.bindings.has(k):return anchor_world
	var binding:Dictionary=a.bindings[k]
	return _world_point(binding.id,part,local) if binding.type=="actor" else binding.node.to_global(local)
func _update_local_anchor()->void:
	if not a.bindings.has(anchor_track):return
	var binding:Dictionary=a.bindings[anchor_track]
	if binding.type=="actor":
		var f:PackedFloat32Array=host.runtime.part_frames(binding.id);anchor_local=host.recovery._q(f,anchor_part).inverse()*(a._native(anchor_world)-host.recovery._p(f,anchor_part))
	else:anchor_local=binding.node.to_local(anchor_world)
func quick_select(index:int)->void:
	quick_mode=true;w.behavior.select(index);selection_changed();a.choose_tool("Behavior");w.inspector.hide();a._note(NAMES[index]+": select a body part or object, drag the target. Hold icon to tune.")
func begin_hold(index:int)->void:
	quick_select(index);held_kind=TYPES[index];hold_started=Time.get_ticks_msec()*.001;hold_opened=false
func end_hold()->void:held_kind=""
func ui_tick()->void:
	if not held_kind.is_empty() and not hold_opened and Time.get_ticks_msec()*.001-hold_started>.38:
		hold_opened=true;open_tuning()
func try_handle(_from:Vector3,_dir:Vector3)->bool:
	if not positioned or not quick_mode or a.tool_name!="Behavior" or a.playing or a.recording:return false
	if not a.bindings.has(anchor_track):return false
	var target:Vector3=anchor_world if handle_mode=="origin" else goal
	if host.cam.is_position_behind(target):return false
	var ratio:Vector2=host.render_image.size/Vector2(host.render_view.size);var xy:Vector2=host.render_image.position+host.cam.unproject_position(target)*ratio
	if xy.distance_to(host.pointer)>22:return false
	a.target_key=anchor_track;pointer_active=true;a.dragging=true;host.drag_depth=maxf(.1,host.cam.global_position.distance_to(target));return true
func _field_changed(value:float,key:String)->void:
	if updating_fields:return
	match key:
		"Force (N)":force_value=value
		"Push impulse":w.strength.value=value
		"Response":response.value=value
		"Damping":damping_value=value
		"Walk speed (%)":speed.value=value
		"Duration (s)":w.duration.value=value
func open_tuning()->void:
	if compact==null:
		compact=PopupPanel.new();w.add_child(compact);var box:=VBoxContainer.new();compact.add_child(box)
		var title:=Label.new();title.text="POSITIONED KEY TUNING";box.add_child(title)
		for item in [["Force (N)",1,3000,1],["Push impulse",0,1000,1],["Response",.5,30,.5],["Damping",0,100,1],["Walk speed (%)",0,100,1],["Duration (s)",.05,120,.05]]:
			var row:=HBoxContainer.new();box.add_child(row);var label:=Label.new();label.text=item[0];row.add_child(label);var field:=SpinBox.new();field.min_value=item[1];field.max_value=item[2];field.step=item[3];field.custom_minimum_size.x=90;row.add_child(field);compact_fields[item[0]]=field;field.value_changed.connect(_field_changed.bind(item[0]))
		var coordinate_label:=Label.new();coordinate_label.text="Target X / Y / Z";box.add_child(coordinate_label)
		var coordinate_row:=HBoxContainer.new();box.add_child(coordinate_row)
		for axis in range(3):
			var spin:=SpinBox.new();spin.min_value=-2000;spin.max_value=2000;spin.step=.05;spin.custom_minimum_size.x=80;coordinate_row.add_child(spin);coordinates.append(spin);spin.value_changed.connect(_coordinate_changed.bind(axis))
		w.button(box,"Place target at camera",place_camera_target)
		w.button(box,"Move target / rotate arrow tip",func():handle_mode="tip";compact.hide())
		w.button(box,"Move arrow origin",func():handle_mode="origin";compact.hide())
		w.button(box,"Add key",func():add();compact.hide());w.button(box,"Update selected key",func():update_selected();compact.hide())
	updating_fields=true
	for key in compact_fields:
		var field:SpinBox=compact_fields[key];field.set_value_no_signal(force_value if key=="Force (N)" else w.strength.value if key=="Push impulse" else response.value if key=="Response" else damping_value if key=="Damping" else speed.value if key=="Walk speed (%)" else w.duration.value)
		field.get_parent().visible=(key in ["Force (N)","Response","Damping","Duration (s)"] if kind()=="drag_direction" else key in ["Push impulse","Duration (s)"] if kind()=="impulse" else key in ["Walk speed (%)","Duration (s)"])
	for axis in range(coordinates.size()):coordinates[axis].set_value_no_signal(goal[axis])
	updating_fields=false;compact.popup(Rect2i(Vector2i(152,75),Vector2i(240,250)))
func dispatch_prop(k:String,row:Dictionary)->void:
	if row.get("event",{}).get("type","")!="impulse":return
	var prop:RigidBody3D=a.bindings[k].node;var ev:Dictionary=row.event;prop.freeze=false;prop.sleeping=false;prop.apply_impulse(Vector3(ev.direction).normalized()*float(ev.strength),prop.to_global(ev.get("local_point",Vector3.ZERO))-prop.global_position)
func tick_prop(k:String,rows:Dictionary,t:float)->void:
	var row:Dictionary={}
	for item in rows.values():
		if item.get("event",{}).get("type","")=="drag_direction" and (row.is_empty() or float(item.t)>float(row.t)):row=item
	if row.is_empty():active.erase(k);return
	var prop:RigidBody3D=a.bindings[k].node
	if not active.has(k):active[k]={"node":prop,"origin":prop.to_global(row.event.get("local_point",Vector3.ZERO)),"last_t":t}
	var state:Dictionary=active[k];var dt:float=maxf(0,t-float(state.last_t));state.last_t=t
	if dt<=0 or not a.playing:return
	var ev:Dictionary=row.event;var progress:float=clampf((t-float(row.t))/maxf(.001,a._range_end(k,row)-float(row.t)),0,1);var origin:Vector3=state.origin
	var target:Vector3=origin.lerp(Vector3(ev.get("target",origin+Vector3(ev.direction)*float(ev.get("distance",3)))),progress)
	var point:Vector3=prop.to_global(ev.get("local_point",Vector3.ZERO));var force:Vector3=((target-point)*float(ev.get("force",420))-prop.linear_velocity*float(ev.get("damping",24))).limit_length(float(ev.get("force",420)))
	prop.freeze=false;prop.sleeping=false;prop.apply_impulse(force*dt,point-prop.global_position)

func _coordinate_changed(value:float,axis:int)->void:
	if updating_fields:return
	goal[axis]=value;positioned=true
func place_camera_target()->void:
	if not a.bindings.has(a.target_key):return
	if anchor_track!=a.target_key:
		anchor_track=a.target_key;anchor_part=a.part if a.bindings[a.target_key].type=="actor" else 0;anchor_local=Vector3.ZERO;anchor_world=_anchor_point(anchor_track,anchor_part,anchor_local)
	goal=host.cam.global_position;positioned=true
	if compact!=null:compact.hide()
