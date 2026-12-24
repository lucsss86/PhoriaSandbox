extends "res://scripts/studio.gd"
var frame:=0
var hero:=-1
var ghost:Node3D
var ghost_skeleton:Skeleton3D
var observer:Camera3D
var title:Label
var source_label:Label3D
var target_label:Label3D
var short_run:=false
var mantle_demo:=false
var high_demo:=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(0);running=false
	for old in agents.keys():selected=old;_remove_homer()
	mantle_demo="--mantle" in OS.get_cmdline_user_args();high_demo="--high" in OS.get_cmdline_user_args()
	if mantle_demo:
		var height:float=1.65 if high_demo else .8
		for x in [0.0,2.4]:_box_static(Vector3(x,height*.5,-1.3),Vector3(2,height,1.6),_material(Color(.5,.6,.7)),true)
		_sync_static_mesh()
	if is_instance_valid(frontend):frontend.root.hide()
	_set_session(5);sandbox.ai_enabled=false;auto_recovery=false;hero=sandbox.hero
	ui_hidden=true;dock_visible=false;_update_layout()
	observer=Camera3D.new();render_view.add_child(observer);observer.make_current();observer.fov=50.0
	var layer:=CanvasLayer.new();add_child(layer);title=Label.new();title.position=Vector2(18,16);title.add_theme_font_size_override("font_size",21);title.add_theme_color_override("font_shadow_color",Color.BLACK);title.add_theme_constant_override("shadow_outline_size",6);layer.add_child(title)
	for is_source in [false,true]:
		var label:=Label3D.new();label.font_size=30;label.pixel_size=.002;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.no_depth_test=true;label.text="Supplied ALS reference" if is_source else "Phoria native physical rig";add_child(label)
		if is_source:source_label=label
		else:target_label=label
	short_run="--short" in OS.get_cmdline_user_args();yaw=0;pitch=0;running=true
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero<0:return
	frame+=1
	var port=offboard_sandbox.player_port
	if frame==45:stick=Vector2(0,1)
	if mantle_demo:
		if frame>=45 and frame<80:offboard_sandbox.request_climb()
		elif frame>=80:stick=Vector2.ZERO
	if not short_run and not mantle_demo:
		if frame==120:sandbox.sprint=true
		if frame==180:sandbox.sprint=false;stick=Vector2.ZERO
		if frame==230:_select_wheel_weapon("Gun:"+str(sandbox._find_weapon("ak47")));stick=Vector2(1,0)
		if frame==300:stick=Vector2(0,-1)
		if frame==370:sandbox.player_tools.crouched=true;stick=Vector2(-.7,.7)
		if frame==450:stick=Vector2.ZERO
		if frame==510:sandbox.player_tools.crouched=false;_select_wheel_weapon("Fists")
	if is_instance_valid(port.driver):
		var skeleton:Skeleton3D=port.driver.feet.skeleton
		if not is_instance_valid(ghost):
			ghost=load("res://addons/godot_als/character/als_character.glb").instantiate();add_child(ghost);ghost_skeleton=ghost.get_node("ALS/Skeleton3D");ghost.get_node("AnimationPlayer").stop()
		ghost.global_transform=port.driver.locomotion.model.global_transform;ghost.global_position+=Vector3(2.4,0,0)
		for i in range(skeleton.get_bone_count()):ghost_skeleton.set_bone_pose(i,skeleton.get_bone_pose(i))
		var target:Vector3=runtime.center(hero)
		var midpoint:Vector3=target+Vector3(1.2,.2,0)
		observer.global_position=midpoint+Vector3(.5,1.2,5.8);observer.look_at(midpoint,Vector3.UP)
		source_label.global_position=port.driver.global_position+Vector3(2.4,2.05,0)
		target_label.global_position=Vector3(target.x,port.driver.global_position.y+2.05,target.z)
		title.text="Provided Godot ALS 0.3.3 motor + graph\n"+port.driver.gait+" | Native physical animation preserved"
	if frame==(360 if mantle_demo else 180 if short_run else 600):
		print("ALS_PORT_CAPTURE_RESULT samples=",port.samples," old_adapter_samples=",offboard_sandbox.legacy_movement_steps," modes=",port.modes.keys())
		get_tree().quit()
