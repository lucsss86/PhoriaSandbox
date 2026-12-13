extends "res://scripts/studio.gd"
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1;print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("verify_map")
func ray(a:Vector3,b:Vector3)->Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b))
func capture(file:String,focus:Vector3,d:float,y:float,p:float)->void:
	if DisplayServer.get_name()=="headless":return
	follow=false;target=focus;distance=d;yaw=y;pitch=p;_update_camera()
	await get_tree().process_frame;await get_tree().process_frame;await RenderingServer.frame_post_draw
	var im:Image=render_view.get_texture().get_image();im.save_png(file)
func verify_map()->void:
	if runtime==null:check(false,"native runtime");get_tree().quit(1);return
	if is_instance_valid(frontend):frontend.root.hide()
	frontend_active=false;running=false;follow=false;dock_visible=false;ui_hidden=true;_update_layout()
	set_physics_process(false)
	await get_tree().physics_frame;await get_tree().physics_frame
	check(stage=="Room" and floor_extent==160.0,"expanded default map")
	check(native_static_mesh,"native static triangle collider registered")
	var step_count:=0;var guards:=0;var peg_count:=0;var glass_node:Node3D
	for n in scene_nodes:
		if n.has_meta("playroom_stair"):step_count+=1
		if n.has_meta("playroom_stair_guard"):guards+=1
		if str(n.name).begins_with("PlinkoPeg_"):peg_count+=1
		if n.has_meta("plinko_glass"):glass_node=n
	check(step_count==120 and guards==240,"120 small stairs and both stepped guards")
	check(peg_count==15,"15 staggered cylindrical pegs")
	check(is_instance_valid(glass_node) and glass_node.get_child(1).material_override.albedo_color.a<0.3,"transparent glass material")
	var hit:=ray(Vector3(-18,35,-12.8),Vector3(-18,0,-12.8))
	check(not hit.is_empty() and absf(hit.position.y-4.5)<0.19,"Godot stair collision")
	hit=ray(Vector3(-1.5,40,-20),Vector3(-1.5,0,-20))
	check(not hit.is_empty() and hit.position.y>8 and hit.position.y<13,"solid central ramp collision")
	hit=ray(Vector3(-43,12,-14),Vector3(-43,12,-18))
	check(not hit.is_empty() and hit.collider==glass_node,"physical glass stops bodies")
	check(ray(Vector3(-43,1.5,-13),Vector3(-43,1.5,-20)).is_empty(),"open bottom exit")
	check(ray(Vector3(-43,25,-18),Vector3(-43,20.8,-18)).is_empty(),"open top entry")
	key_light.directional_shadow_max_distance=100
	key_light.shadow_bias=0.12;key_light.shadow_normal_bias=1.0
	await capture("/mnt/data/Playroom-Overview.png",Vector3(0,7,-12),128,0.36,0.68)
	await capture("/mnt/data/Playroom-Staircase.png",Vector3(-3,11,-27),70,-0.42,0.42)
	await capture("/mnt/data/Playroom-Plinko.png",Vector3(-43,11,-18),31,-0.12,0.12)
	# Native ragdoll dropped from top opening, no artificial scripted motion.
	for id in agents.keys():selected=id;_remove_homer()
	var id:int=runtime.spawn(Vector3(-42.75,22.3,-18),0.0)
	check(id>=0,"native drop actor spawn")
	if id>=0:
		runtime.task(id,"relax")
		var min_y:=100.0;var max_deviation:=0.0;var hits:=0;var good:=true;var start:Vector3=runtime.center(id)
		for i in range(900):
			if runtime.step()<0:good=false;break
			var c:Vector3=runtime.center(id);min_y=minf(min_y,c.y)
			if c.y>3.0 and c.y<21.6:
				max_deviation=maxf(max_deviation,absf(c.z+18.0))
				for part in range(21):
					if runtime.contact(id,part):hits+=1
			if not c.is_finite():good=false;break
			if c.y<2.7:break
		print("PLINKO start=",start," end=",runtime.center(id)," min_y=",min_y," contacts=",hits," max_z_offset=",max_deviation)
		check(good,"native drop simulation finite")
		check(hits>0,"native ragdoll contacts pegs")
		check(max_deviation<1.7,"native ragdoll stays inside glass")
		check(min_y<2.7,"native ragdoll reaches open exit")
		runtime.remove(id)
	# Native actors must land above ground on each landmark surface.
	for sample in [[Vector3(-18,6.2,-12.8),3.9,"stairs"],[Vector3(-1.5,13.0,-20),6.5,"ramp"]]:
		var actor:int=runtime.spawn(sample[0],0.0)
		var contacted:=false
		if actor>=0:
			runtime.task(actor,"relax")
			for i in range(180):
				runtime.step()
				if runtime.center(actor).y>sample[1]:
					for part in range(21):
						if runtime.contact(actor,part):contacted=true
				if contacted:break
			runtime.remove(actor)
		check(contacted,"native "+str(sample[2])+" surface contact")
	_set_stage("Empty");check(static_boxes.is_empty() and floor_extent==100.0,"other maps remain selectable")
	_set_stage("Room");check(native_static_mesh and static_boxes.size()>400,"Playroom reload native collision")
	print("RESULT ",checks-failures,"/",checks," passed");get_tree().quit(failures)
