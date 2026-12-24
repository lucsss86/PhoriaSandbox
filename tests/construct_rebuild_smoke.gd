extends "res://scripts/studio.gd"
var failures:=0
var ticks:=0
var started:=false
var shots:=0
var render_mode:=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func begin()->void:
	_set_stage("Construct Complex XL")
	check(native_static_mesh,"native triangle registration")
	check(static_boxes.size()>100,"architectural collision geometry")
	check(not grid_visual.visible,"no baseplate grid")
	for id in agents.keys():selected=id;_remove_homer()
	running=false;single_step=false;ui_hidden=true;dock_visible=false;_update_layout();follow=false
	if is_instance_valid(restore_ui_button):restore_ui_button.hide()
	if is_instance_valid(player_vitals):player_vitals.hide()
	if is_instance_valid(frontend):frontend.root.hide()
	render_mode=DisplayServer.get_name()!="headless"
	started=true
func hit(a:Vector3,b:Vector3)->Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b))
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if not started:return
	ticks+=1
	if ticks==4:
		check(hit(Vector3(0,1.4,-15),Vector3(0,1.4,-35)).is_empty(),"hangar entrance clear")
		check(not hit(Vector3(0,10,-31),Vector3(0,1,-31)).is_empty(),"hangar roof solid")
		check(hit(Vector3(-20,1.3,3),Vector3(-28,1.3,3)).is_empty(),"bunker entrance clear")
		check(hit(Vector3(-28,1.3,-25),Vector3(-39,1.3,-25)).is_empty(),"dark room entrance clear")
		check(hit(Vector3(-28,1.3,-13),Vector3(-39,1.3,-13)).is_empty(),"white room entrance clear")
		var roof:=hit(Vector3(-37,7,-12),Vector3(-37,0,-12));check(not roof.is_empty() and absf(roof.position.y-4.7)<0.1,"raised grass roof physical")
		var basin:=hit(Vector3(37,4,26),Vector3(37,-1,26));check(not basin.is_empty() and absf(basin.position.y)<0.1,"recessed basin bottom")
		var bank:=hit(Vector3(25,5,26),Vector3(25,-1,26));check(not bank.is_empty() and absf(bank.position.y-2.4)<0.1,"raised pond banks")
		var terrace:=hit(Vector3(35,16,-22),Vector3(35,10,-22));check(not terrace.is_empty() and absf(terrace.position.y-12.9)<0.1,"brick building roof physical")
		check(not hit(Vector3(0,1,44),Vector3(0,1,50)).is_empty(),"perimeter wall")
		var slope:=hit(Vector3(-19,8,-13),Vector3(-19,-1,-13));check(not slope.is_empty() and absf(slope.position.y-2.36)<0.1,"solid sloped terrain collision")
		check(hit(Vector3(16,1.4,-26),Vector3(32,1.4,-26)).is_empty(),"connected service tunnel")
		print("STRUCTURAL BOXES ",static_boxes.size())
		if not render_mode:
			_set_stage("Canal Works XL");check(native_static_mesh and static_boxes.size()>100,"canal still works")
			_set_stage("Empty");check(static_boxes.is_empty(),"map cleanup")
			print("CONSTRUCT FAILURES ",failures);get_tree().quit(1 if failures else 0)
func _process(dt:float)->void:
	super._process(dt)
	if not started or not render_mode:return
	var views:Array=[ [Vector3(8,12,38),Vector3(0,2,-13)], [Vector3(8,2,21),Vector3(-8,2,-23)], [Vector3(-20,2.1,3),Vector3(-28,2.1,-5)], [Vector3(37,5,41),Vector3(37,1.4,19)], [Vector3(-27.2,1.8,-13),Vector3(-42,1.7,-13)], [Vector3(0,2,-22),Vector3(0,2,-43)], [Vector3(-35,1.7,-26),Vector3(-44,1.7,-27)], [Vector3(44,60,70),Vector3(0,0,-4)] ]
	if shots>=views.size():return
	cam.global_position=views[shots][0];cam.look_at(views[shots][1],Vector3.UP);cam.fov=70
	if ticks>=20+shots*25:
		var n:=shots;shots+=1
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/mnt/data/Delirium-Construct-"+str(n)+".png")
		if shots==views.size():get_tree().quit(1 if failures else 0)
