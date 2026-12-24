extends RefCounted
## Existing gestures/combat remain additive actions; they never drive player travel.
var full_body:=false
func apply(off,f:PackedFloat32Array,dt:float,armed:bool,traversing:bool)->PackedFloat32Array:
	full_body=false
	var h=off.host;var rig:Array=h.agents[off.actor].rig
	var channel:Dictionary=off.emotes.tick(dt,not armed and not traversing and off.core.mode in ["Stand","Walk","Run","Sprint"],off.core.speed>.1)
	var gesture:String=off.gesture
	if traversing or armed:return f
	if channel.is_empty() and gesture.is_empty():return f
	var base:PackedFloat32Array=off.retarget("NB_STAND_0_CYC",off.age,true)
	var layer:=PackedFloat32Array()
	if not channel.is_empty():
		layer=off.retarget("NB_STAND_0_CYC",off.age,true,"",0.0,0.0,channel)
	elif gesture.begins_with("GESTURE_"):
		if off.core.speed>.2:off.gesture="";return f
		var duration:float=off.core.duration(gesture)
		off.gesture_time+=dt
		if off.gesture_time>duration:off.gesture="";return f
		layer=off.retarget(gesture,off.gesture_time,false);full_body=true
	elif off.core.mode=="Air":
		off.gesture_time+=dt
		layer=off.retarget("NB_STAND_0_CYC",off.age,true,gesture,off.gesture_time,minf(1.0,off.gesture_time/.15))
		full_body=true
	else:off.gesture=""
	if base.size()!=147 or layer.size()!=147:return f
	var original:PackedFloat32Array=f.duplicate()
	for i in range(21):
		var par:int=-1 if i==0 else int(rig[i].parent)
		var old_base:Quaternion=h.recovery._q(base,i)
		var old_layer:Quaternion=h.recovery._q(layer,i)
		var target:Quaternion=h.recovery._q(original,i)
		if par>=0:
			old_base=h.recovery._q(base,par).inverse()*old_base
			old_layer=h.recovery._q(layer,par).inverse()*old_layer
			target=h.recovery._q(original,par).inverse()*target
		var q:Quaternion=(old_layer*old_base.inverse()*target).normalized()
		if par>=0:q=(h.recovery._q(f,par)*q).normalized()
		h.recovery._write(f,i,h.recovery._p(f,i),q)
		if i>0:h.sandbox.player_tools._reattach(f,f,rig,i,true)
	if bool(channel.get("strike",false)):
		f=off.steer_punch(f,channel)
		if off.emotes.action.has("contact_plane"):f=off.respect_strike_plane(f,off.emotes.action.contact_plane)
		if bool(channel.get("contact",false)) and not bool(off.emotes.action.get("hit",true)):f=off.strike_contact(off.actor,off.previous_pose,f,dt,str(channel.get("family","")))
	return f
