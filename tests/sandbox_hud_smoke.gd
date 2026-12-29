extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();call_deferred("verify")
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
func touch(id:int,p:Vector2,down:bool)->void:
	var e:=InputEventScreenTouch.new();e.index=id;e.position=p;e.pressed=down;direct_sandbox.input(e)
func drag(id:int,p:Vector2,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new();e.index=id;e.position=p;e.relative=relative;direct_sandbox.input(e)
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await frames(5)
	frontend_active=false;frontend_input_blocked=false;frontend.root.hide()
	_set_stage("Empty");_set_session(6);frontend.previous_running=true;frontend._enter_game();running=true
	touch_seen=true;_update_layout()
	await frames(35)
	var g=direct_sandbox;g.camera(.016)
	check(mobile_hud.visible and mobile_hud.direct_mode and mobile_hud.sandbox_mode,"shared HUD")
	check(mobile_hud.actions.has("PhysFire") and mobile_hud.actions.has("Equip") and mobile_hud.actions.has("Jump"),"shared context buttons")
	var c:Vector2=mobile_hud.position+mobile_hud.center
	touch(0,c,true);drag(0,c-Vector2(0,40),Vector2(0,-40))
	check(g.touch_move.y>.1,"joystick analog input")
	var old_yaw:float=g.yaw
	var at:Vector2=ui_root.size*Vector2(.65,.43)
	touch(1,at,true);drag(1,at+Vector2(70,0),Vector2(70,0));touch(1,at,false)
	check(g.yaw!=old_yaw and g.touch_move.y>.1,"independent look")
	touch(0,c,false);check(g.touch_move==Vector2.ZERO and not mobile_hud.move_active,"release")
	var p:Vector2=mobile_hud.position+Vector2(mobile_hud.actions["PhysFire"][0])
	touch(2,p,true);check(g.fire_held,"hold button");touch(2,p,false);check(not g.fire_held,"release button")
	var vm=g.viewmodel
	vm.update_pose(0,0,.016,4,false,"Grab",0,true)
	var old:Vector3=vm.position
	for i in 20:vm.update_pose(0,0,.016,5,false,"Grab",0,true)
	check(vm.position.distance_to(old)>.003,"movement bounce")
	vm.update_pose(0,0,.016,2,true,"Grab",4,false)
	check(vm.spring_vel.length()>.05,"pickup and jump recoil")
	for i in 25:vm.update_pose(0,0,.016,2,true,"Grab",0,true,7)
	check(vm.glow>.8 and vm.halo.visible,"charge glow")
	vm.update_beam(cam.global_position-cam.global_basis.z*3,true);check(vm.beam.visible,"beam visible")
	vm.update_beam(Vector3.ZERO,false);check(not vm.beam.visible,"beam released")
	for i in 50:vm.update_pose(0,0,.016,0,false,"Grab",0,true)
	check(vm.glow<.01 and not vm.halo.visible,"release glow")
	g.damage(45);await frames(20)
	check(g.health==155 and g.vitals.hp<195 and g.vitals.bones.get_bone_count()==g.player.skeleton.get_bone_count(),"live portrait and health")
	g.touch_action("Equip",true);check(gesture_wheel.visible and gesture_wheel.weapon_mode,"shared weapon wheel");gesture_wheel.close_wheel()
	g.equip("Gun");g.camera(.016);check(mobile_hud.actions.has("Attack") and mobile_hud.actions.has("Reload"),"weapon-aware layout")
	if OS.get_cmdline_user_args().has("screenshot"):
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/phoria-hud.png")
		g.equip("Physgun");await get_tree().create_timer(.5).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/phoria-physgun.png")
	_set_session(0);await frames(2);check(not mobile_hud.direct_mode,"legacy controls restored")
	print("RESULT ",failures," failures");get_tree().quit(int(failures>0))
