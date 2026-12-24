extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Room");_set_session(0);frontend_active=false
	if is_instance_valid(frontend):frontend.root.hide()
	sandbox.ai_enabled=false
	for id in agents.keys():selected=id;_remove_homer()
	_set_session(5)
	weapon_idx=sandbox._find_weapon("pistol")
	_sandbox_tool("Hero shoot")
	gun_two_hands=true
	sandbox.player_tools.first_person=true
	running=true;single_step=false
	pitch=0.0;follow=true
	ui_hidden=true;dock_visible=false;_update_layout();render_scale=1.0;_resize_render()
	for n in ui_root.get_children():
		if n is Control and n!=render_image:n.hide()
	render_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	print("CAPTURE session ",session_mode," hero ",sandbox.hero," weapon ",runtime.weapon_name(weapon_idx))
	for i in range(80):await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	print("CAPTURE pose ",offboard_sandbox.owns(sandbox.hero)," gun ",sandbox.equipped," camera ",cam.global_position)
	print("RUN ",running," feet ",recovery.feet_supported(sandbox.hero)," blocked ",sandbox.brain.blocked(sandbox.hero)," held ",agents[sandbox.hero].get("held_weapon_visual")," sim ",sandbox.simulation_time," state ",recovery.states.get(sandbox.hero,{}).get("kind","none"))
	render_view.get_texture().get_image().save_png("user://Delirium-FP-Pistol-Refined.png")
	weapon_idx=sandbox._find_weapon("ak47")
	print("CAPTURE weapon ",runtime.weapon_name(weapon_idx))
	for i in range(50):await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	render_view.get_texture().get_image().save_png("user://Delirium-FP-Rifle-Refined.png")
	var tools=sandbox.player_tools
	var failures:int=0
	var visual:Node3D=tools.fp_gun_mesh
	var active_ok:bool=is_instance_valid(visual) and visual.position.length()>0.10 and tools.fp_nodes.size()==6
	print("CHECK armed view active ",active_ok)
	if not active_ok:failures+=1
	tools.first_person=false
	for i in range(10):await get_tree().physics_frame
	var restored:bool=tools.fp_nodes.is_empty() and tools.fp_gun_mesh==null and is_instance_valid(visual) and visual.position.length()<0.001
	print("CHECK third person restores gun and arms ",restored)
	if not restored:failures+=1
	tools.first_person=true
	for i in range(20):await get_tree().physics_frame
	var reentered:bool=is_instance_valid(tools.fp_gun_mesh) and tools.fp_nodes.size()==6
	print("CHECK reentry ",reentered)
	if not reentered:failures+=1
	_sandbox_tool("Hero melee")
	for i in range(15):await get_tree().physics_frame
	var switched:bool=tools.fp_gun_mesh==null and sandbox.equipped=="Fists"
	print("CHECK switch to fists ",switched)
	if not switched:failures+=1
	print("RESULT ",failures," failures")
	get_tree().quit(1 if failures else 0)
