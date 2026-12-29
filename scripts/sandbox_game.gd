extends RefCounted
const Avatar=preload("res://scripts/sandbox_avatar.gd")
const Tools=preload("res://scripts/sandbox_tools_visual.gd")
const VM=preload("res://scripts/camera_viewmodel.gd")
var host
var player:CharacterBody3D
var viewmodel:Node3D
var hud:Control
var status:Label
var aim:Label
var yaw:=0.0
var pitch:=0.0
var enabled:=false
var jump_held:=false
var touch_crouch:=false
var touch_move:=Vector2.ZERO
var move_id:=-1
var look_id:=-1
var touch_origin:=Vector2.ZERO
var pending:Array[String]=[]
var equipped:="Physgun"
var third_person:=false
var ragdoll:=-1
var reaction_age:=0.0
var next_fire:=0.0
var mag:=17
var reserve:=68
var reload_time:=0.0
var fire_held:=false
var vehicle:RigidBody3D
var cursor_free:=false
func _init(h):host=h
func enter(at:Vector3=Vector3.INF)->bool:
	if enabled:leave()
	player=Avatar.new();host.add_child(player)
	player.global_position=at if at.is_finite() else host._default_spawn_position(2)
	if not player.setup():player.queue_free();player=null;return false
	yaw=0;pitch=0;player.view_yaw=yaw;third_person=false;jump_held=false;touch_crouch=false;mag=17;reserve=68;reload_time=0;next_fire=0
	viewmodel=Tools.new();host.cam.add_child(viewmodel);viewmodel.setup();viewmodel.equip("Physgun")
	host.cam.cull_mask|=VM.VIEW_LAYER
	host.free_move=false;host.follow=false;host.infinite_health=false
	host._set_tool("Grab");equipped="Physgun";enabled=true
	_build_hud();host._update_layout()
	return true
func leave()->void:
	if not enabled:return
	enabled=false;host._end_pointer();pending.clear()
	if is_instance_valid(vehicle):vehicle.park()
	vehicle=null
	if ragdoll>=0 and host.agents.has(ragdoll):host.selected=ragdoll;host._remove_homer()
	ragdoll=-1
	if is_instance_valid(player):player.queue_free()
	if is_instance_valid(viewmodel):viewmodel.queue_free()
	if is_instance_valid(hud):hud.queue_free()
	player=null;viewmodel=null;hud=null;move_id=-1;look_id=-1;touch_move=Vector2.ZERO;fire_held=false;cursor_free=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func _build_hud()->void:
	hud=Control.new();host.ui_root.add_child(hud);hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	aim=Label.new();aim.text="+";aim.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;aim.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;hud.add_child(aim);aim.set_anchors_and_offsets_preset(Control.PRESET_CENTER);aim.position-=Vector2(8,12);aim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	status=Label.new();hud.add_child(status);status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT);status.position=Vector2(20,hud.size.y-62);status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if OS.has_feature("mobile"):
		for spec in [["Spawn","spawn",Vector2(.84,.08)],["Jump","jump",Vector2(.82,.73)],["Crouch","crouch",Vector2(.72,.83)],["Use","use",Vector2(.86,.60)],["Fire","fire",Vector2(.91,.45)],["Switch","switch",Vector2(.67,.09)],["Reload","reload",Vector2(.93,.73)]]:
			var b:=Button.new();b.text=spec[0];hud.add_child(b);b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);b.anchor_left=spec[2].x;b.anchor_right=spec[2].x;b.anchor_top=spec[2].y;b.anchor_bottom=spec[2].y;b.size=Vector2(78,46);b.focus_mode=Control.FOCUS_NONE
			var key:String=spec[1]
			b.button_down.connect(func():_action(key,true))
			b.button_up.connect(func():_action(key,false))
func menu_open()->bool:return host.frontend_active or host.frontend_input_blocked or host.dock_visible or (host.drawn_ui!=null and host.drawn_ui.menu_open)
func capture()->bool:return enabled and not menu_open() and not cursor_free and not OS.has_feature("mobile") and DisplayServer.get_name()!="headless"
func _action(key:String,down:bool)->void:
	if key=="jump":jump_held=down;return
	if key=="fire":fire_held=down;pending.append("fire" if down else "release");return
	if not down:return
	match key:
		"spawn":
			host._end_pointer();fire_held=false
			if host.dock_visible:host.catalog._return_to_world()
			else:host._open_named("Spawn");host.catalog.set_expanded(true)
		"crouch":touch_crouch=not touch_crouch
		"switch":equip(["Physgun","Toolgun","Gun","Unarmed"][(["Physgun","Toolgun","Gun","Unarmed"].find(equipped)+1)%4])
		"camera":third_person=not third_person;player.set_third_person(third_person)
		"free":cursor_free=not cursor_free
		_:pending.append(key)
func input(event:InputEvent)->bool:
	if not enabled:return false
	if event is InputEventKey:
		if event.keycode==KEY_ESCAPE and event.pressed:
			if host.dock_visible:host.catalog._return_to_world();return true
			return false
		if event.pressed and not event.echo and PCBindings.resolve("Player Sandbox",event)=="spawn":_action("spawn",true);return true
	if menu_open():return false
	if event is InputEventKey:
		var action:String=PCBindings.resolve("Player Sandbox",event)
		if action=="jump":_action("jump",event.pressed);return true
		if not event.pressed or event.echo:return true
		match event.keycode:
			KEY_1:equip("Physgun")
			KEY_2:equip("Toolgun")
			KEY_3:equip("Gun")
			KEY_4:equip("Unarmed")
			KEY_F2:_action("free",true)
			_:
				match action:
					"ride":_action("use",true)
					"reload":_action("reload",true)
					"camera":_action("camera",true)
					"undo":_action("undo",true)
					"weapons":_action("switch",true)
					"ragdoll":_action("physical",true)
		return true
	if event is InputEventMouseMotion and capture():
		look(event.relative);return true
	if event is InputEventMouseButton and not cursor_free:
		match event.button_index:
			MOUSE_BUTTON_LEFT:_action("fire",event.pressed);return true
			MOUSE_BUTTON_RIGHT:
				if event.pressed:pending.append("freeze")
				return true
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:pending.append("closer")
				return true
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:pending.append("farther")
				return true
	if event is InputEventScreenTouch:
		if not event.pressed:
			if move_id==event.index:move_id=-1;touch_move=Vector2.ZERO;return true
			if look_id==event.index:look_id=-1;return true
		elif event.position.x<host.ui_root.size.x*.40 and event.position.y>host.ui_root.size.y*.48:
			if move_id<0:move_id=event.index;touch_origin=event.position;return true
		elif event.position.x<host.ui_root.size.x*.65 and look_id<0:look_id=event.index;return true
	if event is InputEventScreenDrag:
		if move_id==event.index:
			touch_move=Vector2(event.position.x-touch_origin.x,touch_origin.y-event.position.y).limit_length(65)/65.0;return true
		if look_id==event.index:look(event.relative);return true
	return false
func look(relative:Vector2)->void:
	yaw-=relative.x*.003*host.camera_sensitivity*(-1.0 if host.invert_camera_x else 1.0)
	pitch=clampf(pitch-relative.y*.003*host.camera_sensitivity*(-1.0 if host.invert_camera_y else 1.0),-1.49,1.49)
func equip(value:String)->void:
	host._end_pointer();equipped=value
	player.armed=value!="Unarmed"
	if value=="Gun" and not viewmodel.items.has("Gun"):
		var model=preload("res://scripts/floating_weapon.gd").new()
		viewmodel.set_firearm(model)
		model.set_model(str(host.runtime.weapon_name(host.weapon_idx)) if host.weapon_idx>=0 else "pistol")
		for node in model.find_children("*","GeometryInstance3D",true,false):node.layers=VM.VIEW_LAYER;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	viewmodel.equip(value)
	host._set_tool("Shoot" if value=="Gun" else "Melee" if value=="Unarmed" else "Grab" if value=="Physgun" else "Complex Mechanisms")
func _ray()->Dictionary:
	var from:Vector3=host.cam.global_position
	return {"from":from,"dir":-host.cam.global_basis.z}
func _fire()->void:
	if next_fire>0 or reload_time>0:return
	var ray:=_ray()
	if equipped=="Gun":
		if mag<=0:_reload();return
		mag-=1;next_fire=.16;viewmodel.recoil=1;player.recoil=1;host._pick_pointer(ray.from,ray.dir)
	elif equipped=="Unarmed":
		next_fire=.36;host._pick_pointer(ray.from,ray.dir)
	else:host._pick_pointer(ray.from,ray.dir);next_fire=.2
func _reload()->void:
	if equipped=="Gun" and reserve>0 and mag<17 and reload_time<=0:reload_time=1.05;viewmodel.reload=1;player.reload=1
func _native_reaction()->void:
	if ragdoll>=0 or not is_instance_valid(player) or host.agents.size()>=host.MAX_AGENTS:return
	var prior:String=host.selected_model
	host.select_character_model("ALS")
	var id:int=host.sandbox.spawn("Homer",player.global_position)
	host.select_character_model(prior)
	if id<0:return
	var f:PackedFloat32Array=player.pose_for_native(host.agents[id].rig)
	if f.size()!=147:
		host.selected=id;host._remove_homer();return
	var s:PackedFloat32Array=host.recovery._state_array(f,PackedFloat32Array(),0.0)
	var vel:=Vector3(player.velocity.x,-player.velocity.z,player.velocity.y)
	for i in 21:
		var j:=i*13;s[j+7]=vel.x;s[j+8]=vel.y;s[j+9]=vel.z
	if host.runtime.handoff(id,s)<0:
		host.selected=id;host._remove_homer();return
	host.runtime.task(id,"stop");host.runtime.message(id,"smartFall start=true");host.recovery.native_reaction_hold[id]=.3
	ragdoll=id;reaction_age=0;player.hide();player.shape.disabled=true
func _recover_native(dt:float)->void:
	if ragdoll<0:return
	reaction_age+=dt
	if host.agents.has(ragdoll):
		if reaction_age<1.0:return
		if not host.runtime.is_balancing(ragdoll) and reaction_age<12 and not host.runtime.is_dead(ragdoll):return
		var p:Vector3=host.runtime.center(ragdoll)
		var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.5,p-Vector3.UP*3.0,1,[player.get_rid()])
		var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():player.global_position=hit.position+Vector3.UP*.03
		else:player.global_position=p+Vector3.UP*.1
		host.selected=ragdoll;host._remove_homer()
	ragdoll=-1;player.show();player.shape.disabled=false;player.velocity=Vector3.ZERO
func physics(dt:float)->void:
	if not enabled or not is_instance_valid(player) or host.frontend_active:return
	if ragdoll>=0:_recover_native(dt);return
	var open:=menu_open()
	next_fire=maxf(0,next_fire-dt)
	if reload_time>0:
		reload_time=maxf(0,reload_time-dt)
		if reload_time==0:var added:int=mini(17-mag,reserve);mag+=added;reserve-=added
	var move:=Vector2(float(PCBindings.down("right"))-float(PCBindings.down("left")),float(PCBindings.down("forward"))-float(PCBindings.down("back")))+touch_move
	if open:move=Vector2.ZERO;fire_held=false
	for key in pending:
		match key:
			"fire":if not open:_fire()
			"release":host._end_pointer()
			"freeze":host._freeze_target(true);host._end_pointer()
			"closer":host._phys_distance(-.4)
			"farther":host._phys_distance(.4)
			"reload":_reload()
			"undo":host._undo_spawn()
			"physical":_native_reaction()
			"use":_use_vehicle()
	pending.clear()
	if ragdoll>=0:return
	if is_instance_valid(vehicle):
		var wheel_input:Dictionary=host.vehicle_controls.sample()
		if wheel_input.is_empty():vehicle.drive(move,32.0,dt,PCBindings.down("jump"))
		else:vehicle.control(wheel_input,50.0,dt,PCBindings.down("jump"))
		player.global_position=vehicle.global_position+Vector3.UP*.65
		return
	player.view_yaw=yaw;player.view_pitch=pitch
	player.motor(dt,move,not open and (jump_held or PCBindings.down("jump")),PCBindings.down("sprint"),PCBindings.down("walk"),touch_crouch or PCBindings.down("crouch"))
	if player.last_impact>13.5:_native_reaction()
	if fire_held and equipped=="Gun" and not open:_fire()
	if player.global_position.y< -25:player.global_position=host._default_spawn_position(2);player.velocity=Vector3.ZERO
func _use_vehicle()->void:
	if is_instance_valid(vehicle):
		var exit:Vector3=vehicle.global_position+vehicle.global_basis.x*1.6
		vehicle.park();vehicle=null;player.global_position=exit;player.shape.disabled=false;player.show();return
	var best:float=3.2
	for p in host.props:
		if is_instance_valid(p) and p.has_method("drive"):
			var d:float=p.global_position.distance_to(player.global_position)
			if d<best:best=d;vehicle=p
	if is_instance_valid(vehicle):vehicle.freeze=false;vehicle.sleeping=false;player.shape.disabled=true;player.hide()
func camera(dt:float)->void:
	if not enabled or not is_instance_valid(player):return
	var pivot:Vector3=player.global_position+Vector3.UP*player.eye_height
	if ragdoll>=0 and host.agents.has(ragdoll):pivot=host.runtime.center(ragdoll)+Vector3.UP*.45
	if is_instance_valid(vehicle):pivot=vehicle.global_position+Vector3.UP*.85
	var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	host.cam.global_transform=Transform3D(basis,pivot+basis.z*(3.8 if third_person or ragdoll>=0 else 0))
	host.cam.fov=maxf(74,host.base_camera_fov)
	host.cam.cull_mask|=VM.VIEW_LAYER
	viewmodel.visible=not third_person and ragdoll<0 and not is_instance_valid(vehicle)
	viewmodel.update_pose(yaw,pitch,dt,Vector2(player.velocity.x,player.velocity.z).length(),host._holding(),host.tool)
	hud.visible=not menu_open();status.text=("%s    %d / %d"%[equipped,mag,reserve] if equipped=="Gun" else equipped)+"    •    "+("Q  Spawn  |  E  Drive  |  C  Camera" if not OS.has_feature("mobile") else "")
