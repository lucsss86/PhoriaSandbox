extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func tap_action(name:String)->void:
	assert(mobile_hud.actions.has(name),"missing HUD action "+name)
	var at:Vector2=mobile_hud.get_global_rect().position+Vector2(mobile_hud.actions[name][0])
	assert(mobile_hud.hit(at)==name,"touch overlap: "+name+" hits "+mobile_hud.hit(at))
	assert(drawn_ui==null or not drawn_ui.covers(at),"HUD covered by UI: "+name)
	var event:=InputEventScreenTouch.new();event.index=19;event.position=at;event.pressed=true;_input(event)
	event.pressed=false;_input(event)
func begin()->void:
	_set_stage("Empty");running=false
	if is_instance_valid(frontend):frontend.root.hide()
	select_character_model("ALS");_set_session(5);sandbox.ai_enabled=false;auto_recovery=false
	frontend_active=false;frontend_input_blocked=false;touch_seen=true;mobile_controls_enabled=true;dock_visible=false
	_update_layout();await get_tree().process_frame
	var hero:int=sandbox.hero;var a:Dictionary=agents[hero];var data:Dictionary=a.als_skin
	var mapping=als_mannequin.Rig.new();assert(mapping.bind(als_mannequin.source,a.rig))
	var target:PackedFloat32Array=als_mannequin.idle_target(hero,0.0)
	var seam:=0.0
	for i in [7,8,9,10,11,12,13,14,15,16,17,18,19,20]:
		var parent:int=a.rig[i].parent;var source_joint:Vector3=mapping.source_rest[i].origin
		var p:Transform3D=als_mannequin._frame(target,parent);var c:Transform3D=als_mannequin._frame(target,i)
		p.origin+=p.basis*data.fit.anchors[parent];c.origin+=c.basis*data.fit.anchors[i]
		p.basis=p.basis.scaled_local(data.fit.sizes[parent]);c.basis=c.basis.scaled_local(data.fit.sizes[i])
		var err:float=(p*data.fit.skin.get_bind_pose(parent)*source_joint).distance_to(c*data.fit.skin.get_bind_pose(i)*source_joint)
		print("V4_SEAM ",i," ",err)
		if i in [7,8,9,10,11]:seam=maxf(seam,err)
	print("V4_SPINE_SEAM_MAX ",seam)
	assert(seam<.001,"spine joint bind mismatch")
	var mask:int=cam.cull_mask;var layers:int=data.mesh.layers
	assert(not sandbox.player_tools.first_person)
	_toggle_camera();assert(sandbox.player_tools.first_person)
	var fp=sandbox.player_tools;assert(is_instance_valid(fp.fp_arms));assert(fp.fp_arms.mesh.get_surface_count()>0)
	var arm_vertices:int=0
	for i in range(fp.fp_arms.mesh.get_surface_count()):arm_vertices+=fp.fp_arms.mesh.surface_get_array_len(i)
	assert(arm_vertices<10269);print("V4_FP_ARM_VERTICES ",arm_vertices)
	assert(cam.cull_mask&data.mesh.layers==0,"local body must not render to eye camera")
	assert(cam.cull_mask&fp.fp_arms.layers!=0,"arms must still be visible")
	for i in range(4):await get_tree().process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://als_v4_first_person.png")
	fp.first_person=false;fp.first_person_visual_tick(0.0)
	assert(cam.cull_mask==mask and data.mesh.layers==layers,"camera/body layer restoration")
	# Actual touch events and ALS controller, not just checking that names exist.
	running=true
	for i in range(40):await get_tree().physics_frame
	tap_action("Crouch")
	for i in range(40):await get_tree().physics_frame
	assert(sandbox.player_tools.crouched and offboard_sandbox.player_port.driver.locomotion.crouched,"crouch motor not reached")
	tap_action("Crouch")
	for i in range(40):await get_tree().physics_frame
	assert(not sandbox.player_tools.crouched)
	_select_wheel_weapon("Physgun");await get_tree().process_frame
	tap_action("Gestures");assert(gesture_wheel.visible)
	gesture_wheel._geometry()
	var at:Vector2=gesture_wheel.global_position+gesture_wheel.hub+Vector2.UP*(gesture_wheel.inner+gesture_wheel.outer)*.5
	var ev:=InputEventScreenTouch.new();ev.index=20;ev.position=at;ev.pressed=true;_input(ev);ev.pressed=false;_input(ev)
	assert(not gesture_wheel.visible and sandbox.equipped=="Fists")
	var seen:=false
	for i in range(35):
		await get_tree().physics_frame
		seen=seen or offboard_sandbox.player_port.actions.full_body
	assert(seen,"gesture did not reach ALS controller")
	print("ALS_V4_MOBILE_RESULT FP mesh layers, arms, restoration, crouch motor, touch gesture playback passed")
	get_tree().quit()
