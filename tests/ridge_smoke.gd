extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();call_deferred("verify")
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
func block(at:Vector3,dimensions:Vector3)->StaticBody3D:
	var b:=StaticBody3D.new();add_child(b);b.position=at;b.collision_layer=1
	var c:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=dimensions;c.shape=box;b.add_child(c)
	var m:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=dimensions;m.mesh=mesh;b.add_child(m)
	return b
func capture_png(name:String)->void:
	if not OS.get_cmdline_user_args().has("screenshot"):return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/phoria66-"+name+".png")
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await frames(5)
	frontend_active=false;frontend_input_blocked=false;frontend.root.hide()
	_set_stage("Sunbreak Ridge");_set_session(6);frontend.previous_running=true;frontend._enter_game();running=true
	var g=direct_sandbox
	await frames(25)
	g.equip("Unarmed");g.third_person=true;g.player.set_third_person(true);g.yaw=0;g.pitch=-.12
	var p=g.player
	var vale
	for n in scene_nodes:
		if n.has_method("_course"):
			check(native_static_mesh,"native collision mesh")
			print("STATIC ",static_boxes.size())
			check(n.pendulums.size()==4,"four hammers")
			for child in n.get_children():
				if child.has_method("_gallery"):vale=child
	check(vale!=null,"Vale installed")
	if vale==null:get_tree().quit(1);return
	check(not vale.is_physics_processing(),"quiet water")
	var before=vale.env.sky
	for style in [0,1,2,3]:
		presentation_settings.select_style(style);presentation_settings.apply_graphics(self)
		await frames(3)
		check(vale.env.sky==before and vale.env.background_mode==Environment.BG_SKY,"sky retained "+str(style))
	p.global_position=Vector3(37,2,24)
	await frames(85)
	check(p.water_level>1 and p.global_position.y>.18,"player floats")
	var ball:=RigidBody3D.new()
	var collider:=CollisionShape3D.new()
	collider.shape=SphereShape3D.new()
	ball.add_child(collider)
	add_child(ball)
	ball.global_position=Vector3(40,2,24)
	await frames(80)
	check(ball.global_position.y>1 and vale.wet.has(ball),"floating prop")
	ball.queue_free()
	p.global_position=Vector3(0,1,0)
	await frames(12)
	check(not vale.is_physics_processing(),"quiet again")
	_set_stage("Empty")
	check(p.water_level<0,"water reset")
	print("RESULT ",failures)
	get_tree().quit(int(failures>0))
