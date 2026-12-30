extends RefCounted
const Avatar=preload("res://scripts/sandbox_avatar.gd")
const Tools=preload("res://scripts/sandbox_tools_visual.gd")
const VM=preload("res://scripts/camera_viewmodel.gd")
var host
var player:CharacterBody3D
var viewmodel:Node3D
var fred_view:Node3D
var grab_visual:Node3D
var gun_index:=-1
var ammo_by_gun:Dictionary={}
var rotate_held:=false
var vehicle_heading:=0.0
var previous_vehicle:RigidBody3D
var hud:Control
var vitals:Control
var health:=200.0
var touch_run:=false
var touch_buttons:Dictionary={}
var death_wait:=0.0
var net_weapon:="Physgun"
var net_hp:=200.0
var net_mag:=17
var net_reserve:=68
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
	health=200;death_wait=0;touch_run=false;touch_buttons.clear();yaw=0;pitch=0;player.view_yaw=yaw;third_person=false;jump_held=false;touch_crouch=false;mag=17;reserve=68;reload_time=0;next_fire=0
	viewmodel=Tools.new();host.cam.add_child(viewmodel);viewmodel.setup();viewmodel.equip("Physgun")
	fred_view=preload("res://scripts/sandbox_fred_viewmodel.gd").new();host.cam.add_child(fred_view);fred_view.setup(player)
	grab_visual=preload("res://scripts/sandbox_grab_visual.gd").new();host.add_child(grab_visual)
	gun_index=host.sandbox._find_weapon("pistol");ammo_by_gun.clear()
	host.cam.cull_mask|=VM.VIEW_LAYER
	host.free_move=false;host.follow=false;host.infinite_health=false
	host._set_tool("Grab");equipped="Physgun";enabled=true
	_build_hud();host._update_layout()
	return true
func leave()->void:
	if not enabled:return
	enabled=false;host._end_pointer();pending.clear()
	if host.catalog!=null and host.catalog.expanded:host.catalog.set_expanded(false)
	if is_instance_valid(vehicle):vehicle.park()
	vehicle=null
	if ragdoll>=0 and host.agents.has(ragdoll) and not _client():host.selected=ragdoll;host._remove_homer()
	ragdoll=-1
	if is_instance_valid(player):player.queue_free()
	if is_instance_valid(viewmodel):viewmodel.queue_free()
	if is_instance_valid(hud):hud.queue_free()
	if is_instance_valid(fred_view):fred_view.queue_free()
	if is_instance_valid(grab_visual):grab_visual.queue_free()
	if is_instance_valid(host.mobile_hud):host.mobile_hud.reset_controls()
	touch_buttons.clear();player=null;viewmodel=null;hud=null;move_id=-1;look_id=-1;touch_move=Vector2.ZERO;fire_held=false;cursor_free=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func _build_hud()->void:
	hud=Control.new();host.ui_root.add_child(hud);hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	aim=Label.new();aim.text="+";aim.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;aim.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;hud.add_child(aim);aim.set_anchors_and_offsets_preset(Control.PRESET_CENTER);aim.position-=Vector2(8,12);aim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	vitals=preload("res://scripts/sandbox_status_hud.gd").new();hud.add_child(vitals);vitals.setup(self)
func holding()->bool:
	if host.lan!=null and host.lan.is_client():return not host.lan.local_held.is_empty()
	return host._holding()
func reset_touch()->void:
	touch_buttons.clear();look_id=-1;move_id=-1;touch_move=Vector2.ZERO;jump_held=false;fire_held=false
	if is_instance_valid(host.mobile_hud):host.mobile_hud.reset_controls()
func touch_action(name:String,down:bool)->void:
	if name in ["PhysFire","Attack","Grab"]: _action("fire",down);return
	if name in ["Jump","Brake"]:_action("jump",down);return
	if not down:return
	match name:
		"Equip":_action("switch",true)
		"Run":touch_run=not touch_run
		"Flight":_action("flight",true)
		"Camera":_action("camera",true)
		"Spawn":_action("spawn",true)
		"Crouch":_action("crouch",true)
		"Taxi","Ride":_action("use",true)
		"Reload":
			if equipped=="Toolgun":_action("spawn",true)
			else:_action("reload",true)
		"Freeze":pending.append("freeze")
		"Unfreeze":pending.append("unfreeze")
		"Undo":pending.append("undo")
		"Near":pending.append("closer")
		"Far":pending.append("farther")
		"Rotate","Tilt":pending.append("rotate")
		"Layout":reset_touch();host._open_sandbox_touch_editor()
		"Ragdoll":pending.append("physical")
func _touch(event:InputEvent)->bool:
	var mobile=host.mobile_hud
	if not is_instance_valid(mobile):return false
	if mobile.editing:return mobile.editor_input(event)
	if not host.touch_seen:host.touch_seen=true;host._update_layout()
	var id:int=event.index
	if event is InputEventScreenTouch:
		if not event.pressed:
			if touch_buttons.has(id):
				var name:String=touch_buttons[id];touch_buttons.erase(id)
				if name=="Move":move_id=-1;touch_move=Vector2.ZERO;mobile.release_move()
				else:mobile.set_action(name,false);touch_action(name,false)
				return true
			if id==look_id:look_id=-1;return true
			return false
		if menu_open() or not host._inside_view(event.position):return false
		var action:String=mobile.hit(event.position)
		if action=="Move":
			if move_id>=0:return true
			move_id=id;touch_buttons[id]=action;touch_move=mobile.movement(event.position);return true
		if not action.is_empty():
			if action in touch_buttons.values():return true
			touch_buttons[id]=action;mobile.set_action(action,true);touch_action(action,true);return true
		if look_id<0:look_id=id;return true
	elif event is InputEventScreenDrag:
		if id==move_id:touch_move=mobile.movement(event.position);return true
		if id==look_id:look(event.relative);return true
		if touch_buttons.has(id):return true
	return false
func damage(amount:float)->void:
	if amount<=0 or health<=0:return
	health=maxf(0.0,health-amount)
	player.reaction.z+=minf(amount*.012,.5)
	if health<=0:death_wait=2.0;pending.append("physical")
func menu_open()->bool:return host.frontend_active or host.frontend_input_blocked or host.dock_visible or (is_instance_valid(host.gesture_wheel) and host.gesture_wheel.visible) or (host.drawn_ui!=null and (host.drawn_ui.menu_open or host.drawn_ui.tool_tuning_open()))
func capture()->bool:return enabled and not menu_open() and not cursor_free and not OS.has_feature("mobile") and DisplayServer.get_name()!="headless"
func _action(key:String,down:bool)->void:
	if key=="jump":jump_held=down;return
	if key=="fire":fire_held=down;pending.append("fire" if down else "release");return
	if not down:return
	match key:
		"spawn":
			host._end_pointer();if_client_release();reset_touch()
			if host.dock_visible:host.catalog._return_to_world()
			else:
				host.drawn_ui._close_menu()
				host.drawn_ui.in_menu_route=true;host._open_named("Spawn");host.drawn_ui.in_menu_route=false
				host.catalog.set_expanded(true);host.catalog.pop_open()
		"crouch":touch_crouch=not touch_crouch
		"flight":
			if ragdoll<0 and not is_instance_valid(vehicle):
				player.toggle_flight()
				if _client():host.lan.direct_action("flight")
		"switch":_open_weapon_selector()
		"cycle":equip(["Physgun","Toolgun","Gun","Unarmed"][(["Physgun","Toolgun","Gun","Unarmed"].find(equipped)+1)%4])
		"camera":third_person=not third_person;player.set_third_person(third_person)
		"free":cursor_free=not cursor_free
		_:pending.append(key)
func _open_weapon_selector()->void:
	if host.gesture_wheel==null:return
	host._end_pointer();if_client_release();reset_touch()
	var guns:Array=[]
	for i in host.runtime.weapon_count():
		var name:String=str(host.runtime.weapon_name(i))
		if name.to_upper().trim_prefix("WEAPON_") in preload("res://scripts/sandbox_weapon_fx.gd").SUPPORTED:guns.append([name.trim_prefix("WEAPON_").capitalize(),"Gun:"+str(i)])
	host.gesture_wheel.open_weapons({"Guns":guns})
func select_weapon(key:String)->void:
	if key.begins_with("Gun:"):
		var index:int=host.sandbox._find_weapon("pistol") if key=="Gun:direct" else int(key.trim_prefix("Gun:"))
		select_gun(index);equip("Gun")
	elif key=="Fists":equip("Unarmed")
	elif key in ["Physgun","Toolgun"]:equip(key)
func input(event:InputEvent)->bool:
	if not enabled:return false
	if is_instance_valid(host.gesture_wheel) and host.gesture_wheel.visible:return host.gesture_wheel.consume(event)
	if is_instance_valid(host.mobile_hud) and host.mobile_hud.editing:return host.mobile_hud.editor_input(event)
	if event is InputEventScreenTouch or event is InputEventScreenDrag:return _touch(event)
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device==-1:return not menu_open()
	if event is InputEventKey:
		if event.keycode==KEY_ESCAPE and event.pressed:
			if host.dock_visible:host.catalog._return_to_world();return true
			return false
		if event.pressed and not event.echo and not host.get_viewport().gui_get_focus_owner() is LineEdit and PCBindings.resolve("Player Sandbox",event)=="spawn":_action("spawn",true);return true
	if menu_open():return false
	if event is InputEventKey:
		var action:String=PCBindings.resolve("Player Sandbox",event)
		if action=="jump":_action("jump",event.pressed);return true
		if event.keycode==KEY_E and holding() and equipped=="Physgun":rotate_held=event.pressed;return true
		if not event.pressed or event.echo:return true
		match (event.physical_keycode if event.physical_keycode!=0 else event.keycode):
			KEY_1:equip("Unarmed")
			KEY_2:equip("Gun")
			KEY_3:cycle_gun()
			KEY_4:cycle_gun()
			KEY_5:equip("Physgun")
			KEY_6:equip("Toolgun")
			KEY_F2:_action("free",true)
			_:
				match action:
					"ride":_action("use",true)
					"reload":_action("reload",true)
					"camera":_action("camera",true)
					"undo":_action("undo",true)
					"weapons":_action("switch",true)
					"ragdoll":_action("physical",true)
					"flight":_action("flight",true)
		return true
	if event is InputEventMouseMotion and capture():
		look(event.relative);return true
	if event is InputEventMouseButton and not cursor_free:
		match event.button_index:
			MOUSE_BUTTON_LEFT:_action("fire",event.pressed);return true
			MOUSE_BUTTON_RIGHT:
				if event.pressed and equipped=="Physgun":rotate_held=false;pending.append("freeze")
				return true
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					if holding():pending.append("closer")
					else:cycle_slot(-1)
				return true
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					if holding():pending.append("farther")
					else:cycle_slot(1)
				return true
	return false
func look(relative:Vector2)->void:
	if rotate_held and holding():
		if not _client():host.sandbox.rotate_target(Vector3.UP,relative.x*.006)
		return
	yaw-=relative.x*.003*host.camera_sensitivity*(-1.0 if host.invert_camera_x else 1.0)
	pitch=clampf(pitch-relative.y*.003*host.camera_sensitivity*(-1.0 if host.invert_camera_y else 1.0),-1.49,1.49)
func if_client_release()->void:
	if _client():host.lan.local_held=""
func capacity()->int:
	return host.sandbox._capacity(gun_index)
func select_gun(index:int)->void:
	if index<0 or index>=host.runtime.weapon_count() or index==gun_index:return
	var name:String=str(host.runtime.weapon_name(index))
	if name.to_upper().trim_prefix("WEAPON_") not in preload("res://scripts/sandbox_weapon_fx.gd").SUPPORTED:return
	if gun_index>=0:ammo_by_gun[gun_index]=Vector2i(mag,reserve)
	gun_index=index
	var a:Vector2i=ammo_by_gun.get(index,Vector2i(capacity(),capacity()*4));mag=a.x;reserve=a.y;reload_time=0
	player.weapon_name=name
func cycle_gun()->void:
	for j in range(1,host.runtime.weapon_count()+1):
		var n:int=(gun_index+j)%host.runtime.weapon_count()
		if str(host.runtime.weapon_name(n)).to_upper().trim_prefix("WEAPON_") in preload("res://scripts/sandbox_weapon_fx.gd").SUPPORTED:select_gun(n);equip("Gun");return
func cycle_slot(direction:int)->void:
	var slots:=["Unarmed","Gun","Physgun","Toolgun"];equip(slots[posmod(slots.find(equipped)+direction,slots.size())])
func equip(value:String)->void:
	host._end_pointer();if_client_release();rotate_held=false
	equipped=value;player.equipment=value;player.armed=value!="Unarmed"
	if value=="Gun":
		if gun_index<0:gun_index=host.sandbox._find_weapon("pistol")
		host.weapon_idx=gun_index
		player.weapon_name=str(host.runtime.weapon_name(gun_index))
		var model=preload("res://scripts/floating_weapon.gd").new()
		model.set_model(player.weapon_name);viewmodel.set_firearm(model)
	viewmodel.equip(value)
	host._set_tool("Shoot" if value=="Gun" else "Melee" if value=="Unarmed" else "Grab" if value=="Physgun" else "Complex Mechanisms")
func _ray()->Dictionary:
	var from:Vector3=host.cam.global_position
	return {"from":from,"dir":-host.cam.global_basis.z}
func _client()->bool:return host.lan!=null and host.lan.is_client() and host.lan.world_ready
func network_move()->Vector2:
	if menu_open() or host.mobile_hud.editing:return Vector2.ZERO
	return (Vector2(float(PCBindings.down("right"))-float(PCBindings.down("left")),float(PCBindings.down("forward"))-float(PCBindings.down("back")))+touch_move+host.stick).limit_length(1)
func _fire()->void:
	if next_fire>0 or reload_time>0 or health<=0:return
	if _client():
		if equipped=="Gun":
			if mag<=0:_reload();return
			next_fire=host.sandbox.weapon_interval(gun_index);viewmodel.recoil=1;player.trigger_attack(false);host.sandbox.play_gun_audio(host.cam.global_position,gun_index);host.lan.direct_action("fire_gun")
		elif equipped=="Unarmed":next_fire=.36;player.trigger_attack(true);host.lan.direct_action("fire_melee")
		elif equipped=="Physgun":
			host.lan._pick_remote_prop(host.render_image.get_global_rect().get_center());next_fire=.2
		else:
			var action:String=host.tool
			if action in ["Push","Freeze","Unfreeze","Rotate","Remove"]:host.lan.direct_tool(action)
			else:host._set_status("Select a synchronized tool in the catalog")
		return
	var ray:=_ray()
	if equipped=="Gun":
		if mag<=0:_reload();return
		mag-=1;next_fire=host.sandbox.weapon_interval(gun_index);viewmodel.recoil=1;player.trigger_attack(false)
		if host.lan.direct_room==null or not host.lan.direct_room.fire(self,ray.from,ray.dir,false):host._pick_pointer(ray.from,ray.dir)
		else:host.sandbox.play_gun_audio(ray.from,gun_index)
		if viewmodel.items.has("Gun"):host.sandbox.weapon_fx.flash(-1,viewmodel.items.Gun.muzzle(),ray.dir,player.weapon_name)
	elif equipped=="Unarmed":
		next_fire=.36;player.trigger_attack(true)
		if host.lan.direct_room==null or not host.lan.direct_room.fire(self,ray.from,ray.dir,true):host._pick_pointer(ray.from,ray.dir)
	else:host._pick_pointer(ray.from,ray.dir);next_fire=.2
func _reload()->void:
	if _client():
		if equipped=="Gun" and mag<capacity() and reserve>0:host.lan.direct_action("reload");viewmodel.reload=1;player.trigger_reload()
		return
	if equipped=="Gun" and reserve>0 and mag<capacity() and reload_time<=0:reload_time=1.05;viewmodel.reload=1;player.trigger_reload()
func _native_reaction()->void:
	if _client():host.lan.direct_action("physical");return
	if ragdoll>=0 or not is_instance_valid(player) or host.agents.size()>=host.MAX_AGENTS:return
	var saved:int=host.selected
	var prior:String=host.selected_model
	host.select_character_model("Fred")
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
	host.agents[id]["health"]=health;host.agents[id]["lan_guest"]=-1
	if host.agents.has(saved):host.selected=saved
	ragdoll=id;reaction_age=0;player.hide();player.shape.disabled=true
func _recover_native(dt:float)->void:
	if ragdoll<0:return
	reaction_age+=dt
	if host.agents.has(ragdoll):
		if reaction_age<1.0 or (host.runtime.velocity(ragdoll).y < -3.0 and not host.recovery.feet_supported(ragdoll)):return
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
	if death_wait>0:
		death_wait=maxf(0,death_wait-dt)
		if death_wait==0:
			if ragdoll>=0 and host.agents.has(ragdoll):host.selected=ragdoll;host._remove_homer()
			ragdoll=-1;player.show();player.shape.disabled=false
			health=200;player.global_position=host._default_spawn_position(2);player.velocity=Vector3.ZERO
	if _client() and not player.visible and not is_instance_valid(vehicle):return
	if ragdoll>=0:
		if _client():return
		if host.agents.has(ragdoll):
			health=minf(health,float(host.agents[ragdoll]["health"]))
			if health<=0 and death_wait<=0:death_wait=2.0
		_recover_native(dt);return
	var open:=menu_open()
	next_fire=maxf(0,next_fire-dt)
	if reload_time>0:
		reload_time=maxf(0,reload_time-dt)
		if reload_time==0:var added:int=mini(capacity()-mag,reserve);mag+=added;reserve-=added
	var move:=network_move()
	if open or host.mobile_hud.editing:
		move=Vector2.ZERO
		if fire_held or holding():host._end_pointer();if_client_release()
		if not host.mobile_hud.editing:reset_touch()
	for key in pending:
		if _client() and key not in ["fire","reload","physical","use"]:
			match key:
				"release":host.lan.local_held=""
				"freeze":host.lan.direct_tool("Freeze");host.lan.local_held=""
				"unfreeze":host.lan.direct_tool("Unfreeze")
				"rotate":host.lan.direct_tool("Rotate")
				"undo":host.lan.request_undo()
				"closer":host.lan.held_depth=maxf(.8,host.lan.held_depth-.4)
				"farther":host.lan.held_depth=minf(15,host.lan.held_depth+.4)
			continue
		match key:
			"fire":if not open:_fire()
			"release":host._end_pointer()
			"freeze":host._freeze_target(true);host._end_pointer()
			"unfreeze":host._freeze_target(false)
			"rotate":host._rotate_target()
			"closer":host._phys_distance(-.4)
			"farther":host._phys_distance(.4)
			"reload":
				if equipped=="Physgun":host._freeze_target(false)
				else:_reload()
			"undo":host._undo_spawn()
			"physical":_native_reaction()
			"use":_use_vehicle()
	pending.clear()
	if ragdoll>=0:return
	if is_instance_valid(vehicle):
		if _client():return
		var wheel_input:Dictionary=host.vehicle_controls.sample()
		if wheel_input.is_empty():vehicle.drive(move,32.0,dt,(jump_held or PCBindings.down("jump")))
		else:vehicle.control(wheel_input,50.0,dt,jump_held or PCBindings.down("jump"))
		player.global_position=vehicle.global_position+Vector3.UP*.65
		return
	player.view_yaw=yaw;player.view_pitch=pitch
	player.motor(dt,move,not open and (jump_held or PCBindings.down("jump")),touch_run or PCBindings.down("sprint"),PCBindings.down("walk"),touch_crouch or PCBindings.down("crouch"))
	if not _client() and player.last_impact>8.5:damage((player.last_impact-8.5)*4.0)
	if not _client() and (player.last_impact>13.5 or (not player.grounded and not player.flying and player.mantle_length<=0 and player.velocity.y < -10.5)):
		_native_reaction()
		if ragdoll>=0:return
	if fire_held and equipped=="Gun" and not open and preload("res://scripts/floating_weapon.gd").resolve_model(player.weapon_name) in ["smg","ak47"]:_fire()
	if player.global_position.y< -25:player.global_position=host._default_spawn_position(2);player.velocity=Vector3.ZERO
func _use_vehicle()->void:
	if _client():host.lan.direct_action("use");return
	if is_instance_valid(vehicle):
		var exit:Vector3=vehicle.global_position+vehicle.global_basis.x*1.6
		vehicle.park();vehicle=null;player.global_position=exit;player.shape.disabled=false;player.show();host._update_layout();return
	var best:float=3.2
	for p in host.props:
		if is_instance_valid(p) and p.has_method("drive") and not p.has_meta("direct_driver") and not p.has_meta("npc_driver"):
			var d:float=p.global_position.distance_to(player.global_position)
			if d<best:best=d;vehicle=p
	if is_instance_valid(vehicle):vehicle.freeze=false;vehicle.sleeping=false;player.shape.disabled=true;player.hide();host._update_layout()
func camera(dt:float)->void:
	if not enabled or not is_instance_valid(player):return
	var pivot:Vector3=player.global_position+Vector3.UP*player.eye_height
	if ragdoll>=0 and host.agents.has(ragdoll):pivot=host.runtime.center(ragdoll)+Vector3.UP*.45
	if is_instance_valid(vehicle):
		var forward:Vector3=vehicle.global_basis.z
		var heading:float=atan2(-forward.x,-forward.z)
		if vehicle!=previous_vehicle:
			yaw=heading;pitch=0;previous_vehicle=vehicle
		else:yaw+=wrapf(heading-vehicle_heading,-PI,PI)
		vehicle_heading=heading
		pivot=vehicle.to_global(Vector3(.36,.38,-.12)) if not third_person else vehicle.global_position+Vector3.UP*1.2
	else:previous_vehicle=null
	var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var camera_pos:Vector3=pivot+basis.z*(5.2 if is_instance_valid(vehicle) and third_person else 3.8 if third_person or ragdoll>=0 else 0)
	if third_person and ragdoll<0 and not is_instance_valid(vehicle):
		camera_pos=pivot+basis.z*1.85+Basis(Vector3.UP,yaw).x*.56+Vector3.UP*.08
		var ray:=PhysicsRayQueryParameters3D.create(pivot,camera_pos,1,[player.get_rid()])
		var hit:Dictionary=player.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():camera_pos=hit.position+(pivot-hit.position).normalized()*.15
	host.cam.global_transform=Transform3D(basis,camera_pos)
	host.cam.fov=maxf(74,host.base_camera_fov)
	host.cam.cull_mask|=VM.VIEW_LAYER
	viewmodel.visible=not third_person and ragdoll<0 and not is_instance_valid(vehicle)
	if third_person:player.show_equipment(equipped)
	viewmodel.update_pose(yaw,pitch,dt,Vector2(player.velocity.x,player.velocity.z).length(),holding(),host.mechanisms.chosen if equipped=="Toolgun" else host.tool,player.velocity.y,player.grounded,player.last_impact,player.crouched)
	if holding() and not _client():host._refresh_grab_target()
	fred_view.tick(player,viewmodel,equipped,yaw,pitch,dt,viewmodel.visible)
	var endpoint:Vector3=grab_visual.update_bound(host,_client(),holding() and equipped=="Physgun")
	viewmodel.update_beam(endpoint,holding())
	hud.visible=not menu_open() and not host.ui_hidden and not host.mobile_hud.editing
	if is_instance_valid(host.mobile_hud) and host.mobile_hud.visible and not host.mobile_hud.editing:
		host.mobile_hud.update_context("Fists" if equipped=="Unarmed" else equipped,host.tool,holding(),touch_run,false,str(mag)+"/"+str(reserve) if equipped=="Gun" else equipped.to_upper());host.mobile_hud.crouching=touch_crouch;host.mobile_hud.flying=player.flying
