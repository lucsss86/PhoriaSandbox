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
	_set_stage("Empty");_set_session(6);frontend.previous_running=true;frontend._enter_game();running=true
	var g=direct_sandbox
	await frames(25)
	g.equip("Unarmed");g.third_person=true;g.player.set_third_person(true);g.yaw=0;g.pitch=-.12
	var p=g.player
	var origin:Vector3=p.global_position
	check(p.fred.idx.has("als/sprint_N") and p.fred.idx.has("als/mantle_high"),"ALS direct bank loaded")
	g.touch_move=Vector2(0,1);g.touch_run=true
	await frames(25)
	check(p.state=="move" and p.gait_clock>0,"sprint gait advances")
	check(Vector2(p.velocity.x,p.velocity.z).length()>5.5,"actual sprint speed")
	await capture_png("sprint")
	g.touch_move=Vector2.ZERO;g.touch_run=false;await frames(35)
	p.global_position=origin;p.velocity=Vector3.ZERO;await frames(10)
	var stair:=block(origin+Vector3(0,.10,-1.15),Vector3(2,.20,1.2))
	var step2:=block(origin+Vector3(0,.20,-2.0),Vector3(2,.40,.5))
	await frames(2);g.touch_move=Vector2(0,1);await frames(23)
	print("STAIR ",origin," ",p.global_position," ",p.velocity," floor ",p.is_on_floor())
	check(p.global_position.y>origin.y+.12,"walkable stair rise")
	await capture_png("stairs")
	g.touch_move=Vector2.ZERO;stair.queue_free();step2.queue_free();p.global_position=origin;p.velocity=Vector3.ZERO;await frames(12)
	var ledge:=block(origin+Vector3(0,.72,-1.0),Vector3(2,1.44,1.2))
	await frames(2);g.touch_move=Vector2.ZERO;g.jump_held=true;await frames(8)
	print("MANTLE ",origin," ",p.global_position," ",p.velocity," floor ",p.is_on_floor()," len ",p.mantle_length)
	check(p.mantle_length>0,"mantle geometry detected")
	await capture_png("mantle")
	g.jump_held=false;g.touch_move=Vector2.ZERO;await frames(90)
	check(p.global_position.y>origin.y+.65,"mantle arrives above ledge")
	ledge.queue_free();p.global_position=origin;p.velocity=Vector3.ZERO;await frames(10)
	g.touch_action("Flight",true);g.jump_held=true;await frames(30)
	check(p.flying and p.global_position.y>origin.y+.5,"flight toggle and ascent")
	await capture_png("flight")
	g.jump_held=false;g.touch_action("Flight",true);await frames(10)
	check(not p.flying,"flight toggle off")
	print("RESULT ",failures," failures");get_tree().quit(int(failures>0))
