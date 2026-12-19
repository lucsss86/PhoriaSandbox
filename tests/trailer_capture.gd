extends "res://scripts/studio.gd"
# Capture-only harness: uses real native actors, stock scenes and the actual grab tool.
var output:String
var smoke:=false
var a:=-1
var b:=-1
var crate:RigidBody3D
var grip_origin:=Vector3.ZERO
var mechanism_id:=0
var scene_start:=Vector3.ZERO
var film_target:=Vector3.ZERO

func _ready()->void:
	super._ready()
	call_deferred("record_suite")

func pos(id:int,part:int)->Vector3:
	return sandbox.brain._p(runtime.part_frames(id),part)

func focus(at:Vector3,dist:float,angle:float=.30,tilt:float=.13)->void:
	follow=false;free_move=true;target=at;distance=dist;yaw=angle;pitch=tilt;film_target=at
	_update_camera()

func reset_scene(map_name:String)->void:
	_end_pointer()
	_set_session(0);_set_stage(map_name)
	frontend_active=false;running=false;sandbox.ai_enabled=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	_clear_props()
	for mid in mechanisms.modules.keys():mechanisms.remove(mid)
	select_character_model("Fred")
	dock_visible=false;ui_hidden=true;_update_layout()
	auto_recovery=true;auto_hazard=true;hazard_brace=true;extra_flags|=128
	tool="Grab";a=-1;b=-1;crate=null;mechanism_id=0
	floating_aim=false;stick=Vector2.ZERO;camera_slide=Vector2.ZERO
	running=true;single_step=false

func spawn_fred(where:Vector3,role:String="Homer",team:int=0,body:String="Average")->int:
	var id:int=sandbox.spawn(role,where,body,team)
	assert(id>=0 and agents.has(id),"Real native spawn failed: "+role)
	return id

func grab_actor(id:int,part:int)->void:
	selected=id;_release_native_authority(id)
	drag_id=id;drag_part=part;grip_origin=pos(id,part);drag_goal=grip_origin
	grab_smoothed=grip_origin;grab_anchor_local=Vector3.ZERO;drag_is_soft=false
	if runtime.grab(id,part,grip_origin,grip_origin)<0:_end_pointer()

func shoot_impulse(id:int,part:int,force:Vector3)->void:
	_release_native_authority(id)
	runtime.impulse(id,part,pos(id,part),force)

func setup(name:String)->void:
	reset_scene("Playroom" if name in ["wave","als","shove","box","ball","fighters","crowd","npc","mechanism","skate","network"] else ("Tower and stairs" if name=="stairs" else "Showcase plaza"))
	match name:
		"wave":
			a=spawn_fred(Vector3.ZERO);focus(Vector3(0,.95,0),5.4,.05)
		"als":
			select_character_model("ALS");a=spawn_fred(Vector3(-.55,0,0))
			assert(agents[a].has("als_skin"),"ALS must be its actual mesh")
			select_character_model("Fred");b=spawn_fred(Vector3(.85,0,0));focus(Vector3(.2,.9,0),6.2,.12)
		"shove":
			a=spawn_fred(Vector3(-1.1,0,0));b=spawn_fred(Vector3(.8,0,0));focus(Vector3(0,.95,0),6.5,.13)
		"box":
			a=spawn_fred(Vector3.ZERO);focus(Vector3(0,1,.35),6.4,.95)
			_spawn_prop("Heavy block",Vector3(0,0,2.0));crate=props.back()
			crate.freeze=true;crate.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC;crate.position=Vector3(0,1.0,2.0)
			crate.set_meta("map_motion",{"mode":1});crate.set_meta("map_velocity",Vector3.ZERO);crate.set_meta("map_angular",Vector3.ZERO)
		"ball":
			a=spawn_fred(Vector3.ZERO);focus(Vector3(0,.9,.35),6.0,.80)
			_spawn_prop("Ball",Vector3(0,0,1.7));crate=props.back()
			crate.freeze=true;crate.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC;crate.position=Vector3(0,1.15,1.7)
			crate.set_meta("map_motion",{"mode":1});crate.set_meta("map_velocity",Vector3.ZERO);crate.set_meta("map_angular",Vector3.ZERO)
		"fighters":
			a=spawn_fred(Vector3(-.85,0,0),"Fighter",1);b=spawn_fred(Vector3(.85,0,0),"Fighter",2)
			sandbox.ai_enabled=true;focus(Vector3(0,.9,0),6.8,.12)
		"npc":
			a=spawn_fred(Vector3(-1.25,0,0),"Fighter",1);b=spawn_fred(Vector3(1.25,0,0),"Fighter",2)
			spawn_fred(Vector3(0,0,-1.9),"Fighter",1);spawn_fred(Vector3(.1,0,1.85),"Fighter",2)
			sandbox.ai_enabled=true;focus(Vector3(0,.9,0),9.0,.23,.27)
		"crowd":
			for i in range(5):spawn_fred(Vector3((i-2)*.9,0,0),"Homer",0,["Average","Small","Large","Lanky","Stocky"][i])
			a=agents.keys()[0];focus(Vector3(0,.95,0),8.3,.12)
		"stairs":
			a=spawn_fred(Vector3(0,4.8,-15.5));focus(Vector3(0,4.2,-13),11.5,.65,.24)
		"map":
			a=spawn_fred(Vector3.ZERO);focus(Vector3(0,1,-3),13.0,.36,.28)
		"mechanism":
			a=spawn_fred(Vector3.ZERO);_spawn_prop("Heavy block",Vector3(-1.7,0,0));crate=props.back()
			mechanisms.axis=Vector3.UP;mechanisms.strength=100.0
			mechanism_id=mechanisms._create("Thruster",crate,null,crate.global_position,crate.global_position)
			focus(Vector3(-.55,1.0,0),7.3,.3)
		"network":
			a=spawn_fred(Vector3.ZERO);focus(Vector3(0,.9,0),5.5,.1)
			ui_hidden=false;presentation_settings.values.experimental_ui=true;touch_seen=true;_update_layout();_open_named("Network")
		"air":
			a=spawn_fred(Vector3.ZERO);focus(Vector3(0,1.7,0),7.5,.35)
		"skate":
			_set_session(4);if_skate_wait()
		_:
			a=spawn_fred(Vector3.ZERO);focus(Vector3(0,.9,0),6.0,.3)
	if a>=0:scene_start=runtime.center(a)

func if_skate_wait()->void:
	if skate==null or not skate.active:print("SKATE_UNAVAILABLE")

func action(name:String,i:int)->void:
	match name:
		"wave":
			if i==6:grab_actor(a,16)
			if i>=6 and i<65:
				var t:float=clampf((i-6)/25.0,0,1)
				drag_goal=grip_origin+Vector3(-.5*sin(t*PI/2),.85*t,.08)
			if i==65:_end_pointer()
		"als":
			if i==20:grab_actor(a,10)
			if i>=20 and i<60:drag_goal=grip_origin+Vector3(.95*clampf((i-20)/30.0,0,1),.25,0)
			if i==60:_end_pointer();shoot_impulse(a,10,Vector3(60,0,-20))
		"shove":
			if i==12:grab_actor(a,10)
			if i>=12 and i<65:drag_goal=grip_origin.lerp(Vector3(1.1,1.12,0),clampf((i-12)/34.0,0,1))
			if i==65:_end_pointer()
		"box","ball":
			if i>=12 and i<112 and is_instance_valid(crate):
				var phase:float=(i-12)/30.0
				var old:Vector3=crate.global_position
				var r:float=1.65-.95*sin(clampf(phase/2.6,0,1)*PI)
				var p:Vector3=Vector3(sin(phase*.7)*.38,1.05,r)
				crate.set_meta("map_velocity",(p-old)*30.0);crate.global_position=p
			if i==112:crate.set_meta("map_velocity",Vector3.ZERO)
		"crowd":
			if i==25:shoot_impulse(a,10,Vector3(125,0,0))
		"stairs":
			if i==18:shoot_impulse(a,10,Vector3(0,0,130))
			if agents.has(a):
				film_target=film_target.lerp(runtime.center(a)+Vector3.UP*.3,.055);target=film_target;_update_camera()
		"map":
			if i==16:shoot_impulse(a,10,Vector3(100,0,0))
			yaw=.36+float(i)*.0016;_update_camera()
		"mechanism":
			if i==18 and mechanism_id>0:mechanisms.trigger(mechanism_id,true)
			if i==75 and mechanism_id>0:mechanisms.trigger(mechanism_id,true)
		"air":
			if i==20:
				var center:Vector3=runtime.center(a)
				for k in range(21):
					var point:Vector3=pos(a,k);var m:float=float(agents[a].rig[k].mass)
					runtime.impulse(a,k,point,m*(Vector3(0,5.5,0)+Vector3.RIGHT.cross(point-center)*5.8))
		"skate":
			if skate.active and not skate.loading:
				if i==0:skate._hold("Push",true)
				if i==45:skate._flick("Ollie")
				if i==95:skate._hold("Push",false)
		_:pass

func record(name:String,frames:int)->void:
	setup(name)
	if name=="skate":
		if not skate.active:return
		for j in range(1500):
			if not skate.active or not skate.loading:break
			await get_tree().process_frame
		if not skate.active or skate.loading:
			print("SKATE_UNAVAILABLE: startup did not complete");return
	var folder:String=output.path_join(name)
	DirAccess.make_dir_recursive_absolute(folder)
	for j in range(18):await get_tree().process_frame
	var count:int=mini(frames,120) if smoke else frames
	for i in range(count):
		await get_tree().process_frame
		action(name,i)
		if not smoke:
			await RenderingServer.frame_post_draw
			var im:Image=get_viewport().get_texture().get_image()
			if im==null or im.is_empty():push_error("No actual rendered frame");get_tree().quit(2);return
			if im.get_size()!=Vector2i(1280,720):im.resize(1280,720,Image.INTERPOLATE_LANCZOS)
			var err:int=im.save_png(folder.path_join("%04d.png"%i))
			if err!=OK:push_error("Failed saving actual frame");get_tree().quit(3);return
	print("CAPTURE_DONE ",name," ",count," native=",runtime.core_version())
	_end_pointer()

func record_suite()->void:
	output=OS.get_environment("PHORIA_CAPTURE_OUT");if output.is_empty():output="/tmp/phoria-frames"
	smoke=OS.get_environment("PHORIA_CAPTURE_SMOKE")=="1"
	if runtime==null:push_error("Native runtime missing");get_tree().quit(1);return
	var cases:String=OS.get_environment("PHORIA_CAPTURE_CASES")
	if cases.is_empty():cases="wave,als,shove,box,ball,fighters,npc,crowd,stairs,map,mechanism,network,air,skate"
	for name in cases.split(","):
		if smoke and name=="skate":continue
		var frames:int=240 if name in ["fighters","npc","stairs"] else (90 if name=="wave" else 180)
		await record(name,frames)
	print("TRAILER_CAPTURE_COMPLETE")
	get_tree().quit()
