extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();call_deferred("verify")
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await frames(5)
	frontend_active=false;frontend_input_blocked=false;frontend.root.hide()
	_set_stage("Empty");_set_session(6);frontend.previous_running=true;frontend._enter_game();running=true
	var g=direct_sandbox
	await frames(30)
	check(g.player.fred.nodes.size()==21 and not is_instance_valid(g.player.find_child("Skeleton3D",true,false)),"Fred rigid native body")
	var old:Basis=g.player.fred.nodes[12].global_basis
	g.yaw=.6;g.pitch=.30
	await frames(10)
	check(old.get_rotation_quaternion().angle_to(g.player.fred.nodes[12].global_basis.get_rotation_quaternion())>.1,"head follows view")
	g.touch_move=Vector2(0,1);g.jump_held=true
	await frames(35)
	var a:float=Vector2(g.player.velocity.x,g.player.velocity.z).length()
	await frames(100)
	var b:float=Vector2(g.player.velocity.x,g.player.velocity.z).length()
	print("bhop ",a," -> ",b)
	check(b>a+.3,"chain hopping gains speed")
	g.touch_move=Vector2.ZERO;g.jump_held=false
	await frames(45)
	g.equip("Unarmed")
	await frames(15)
	var hand_idle:Vector3=g.player.fred.nodes[20].position
	g.next_fire=0;g._fire()
	await frames(8)
	check(g.player.action_serial>0 and g.player.fred.nodes[20].position.distance_to(hand_idle)>.025,"direct punch gesture moves Fred hand")
	if OS.get_cmdline_user_args().has("screenshot"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/phoria-punch.png")
	await frames(20)
	g.touch_move=Vector2(1,0);await frames(20)
	g.next_fire=0;g._fire();await frames(5)
	check(g.player.action_name.begins_with("punch") and g.player.state=="move","gesture plays during side locomotion")
	g.touch_move=Vector2.ZERO;await frames(20)
	g.select_weapon("Gun:"+str(sandbox._find_weapon("ak47")));g.camera(.016)
	check(g.equipped=="Gun" and g.capacity()==30 and g.fred_view.arms.size()==6 and g.fred_view.visible,"existing firearms with Fred camera arms")
	var old_mag:int=g.mag
	g.next_fire=0;g._fire();await frames(5)
	check(g.player.action_name=="shoot" and g.player.action_stance=="rifle" and g.mag==old_mag-1 and g.viewmodel.recoil>0,"rifle-specific firing activity")
	if OS.get_cmdline_user_args().has("screenshot"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/phoria-fire.png")
	check(g.fred_view.transform.is_equal_approx(g.viewmodel.transform),"shared camera spring")
	g._reload();await frames(5)
	check(g.player.action_name=="reload","reload gesture")
	g.third_person=true;g.player.set_third_person(true);g.camera(.016)
	var shoulder:Vector3=cam.global_position-(g.player.global_position+Vector3.UP*g.player.eye_height)
	check(shoulder.dot(Basis(Vector3.UP,g.yaw).x)>.3,"over-shoulder camera offset")
	g.third_person=false;g.player.set_third_person(false)
	g.equip("Physgun");g.camera(.016)
	check(g.fred_view.visible and g.fred_view.arms[15].visible and not g.fred_view.arms[16].visible and g.viewmodel.items.Physgun.find_children("*","MeshInstance3D",true,false).size()>20,"rounded physgun")
	var box_pos:Vector3=cam.global_position-cam.global_basis.z*3
	_spawn_prop("Crate",box_pos);var obj:RigidBody3D=props.back()
	obj.freeze=true;drag_prop=obj;grab_prop_local=Vector3(.15,0,0);g.camera(.016)
	check(g.grab_visual.highlights.size()==1 and g.grab_visual.endpoint.distance_to(obj.to_global(grab_prop_local))<.01 and g.viewmodel.beam.visible,"actual collision/beam anchor")
	_end_pointer();g.camera(.016)
	check(g.grab_visual.highlights.is_empty() and not g.viewmodel.beam.visible,"grab release")
	# Q uses expanded catalog even if experimental overlay is enabled.
	presentation_settings.values.experimental_ui=true
	var event:=InputEventKey.new();event.keycode=KEY_Q;event.pressed=true
	g.input(event);await frames(15)
	check(catalog.expanded and catalog.dark_mode and drawer.visible and catalog.side_column.visible and catalog.search.visible,"Q fullscreen catalog")
	catalog._category("Objects");await frames(5)
	catalog.search.text="crate";catalog._filter_items("crate")
	check(catalog.items.filter(func(v):return v.button.visible).size()==1,"catalog search")
	catalog.search.text="";catalog._filter_items("")
	catalog._choose_tool("Weld")
	check(mechanisms.chosen=="Weld" and g.equipped=="Toolgun" and catalog.expanded,"spawnmenu tool selection")
	if OS.get_cmdline_user_args().has("screenshot"):
		await get_tree().create_timer(1.5).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/phoria-catalog.png")
	g.input(event);await frames(5)
	check(not drawer.visible,"Q close")
	# Images of direct Fred and its weapon view in the same live scene.
	if OS.get_cmdline_user_args().has("screenshot"):
		g.equip("Gun");await get_tree().create_timer(.5).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/phoria-hud.png")
		g.equip("Physgun");await get_tree().create_timer(.5).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/phoria-physgun.png")
		g.third_person=true;g.player.set_third_person(true);g.pitch=-.15
		await get_tree().create_timer(.5).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/phoria-fred.png")
	print("RESULT ",failures," failures");get_tree().quit(int(failures>0))
