extends "res://scripts/studio.gd"
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1;print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	if runtime==null or sandbox==null:
		check(false,"native runtime initialized");get_tree().quit(1);return
	check(agents.has(selected) and agents[selected].get("character_model")=="Fred" and agents[selected].get("fred_skin",false),"initial actor is actual Fred")
	var preview:=preload("res://scripts/menu_homer.gd").new()
	add_child(preview)
	preview.setup(presentation_settings,null,rig,fred_skin)
	check(preview.fred_visual and preview.parts.size()==21 and preview.features.size()==2,"menu uses Fred's original 21 meshes and two eyes")
	check(preview.parts[12].mesh==fred_skin.mesh_for(12,rig[12]) and preview.features[0].get_parent()==preview.parts[12],"menu uses same head mesh and attaches eyes to head")
	check(preview.parts[12].material_override.albedo_color==fred_skin.NEUTRAL,"menu Fred has original neutral color")
	preview.queue_free()
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	check(fred_skin.ready_meshes(),"imported 21 body meshes and two eyes")
	check(selected_model=="Fred" and fred_skin.enabled and fred_skin.toggles.is_empty(),"Fred default and no stale checkbox")
	select_character_model("Homer")
	var old:int=sandbox.spawn("Homer",Vector3(-1.7,0,0));var dims:PackedFloat32Array=runtime.body_dimensions(old)
	select_character_model("Fred")
	var id:int=sandbox.spawn("Homer",Vector3.ZERO)
	check(bool(agents[id].get("fred_skin",false)) and not bool(agents[old].get("fred_skin",false)),"new spawns only")
	check(runtime.body_dimensions(id)==dims,"all 21 native body dimensions and masses unchanged")
	var a:Dictionary=agents[id]
	check(a.nodes[12].mesh is ArrayMesh and a.face.size()==2,"actual imported Fred head and eyes")
	check(a.face[0].get_parent()==a.nodes[12] and a.face[1].get_parent()==a.nodes[12],"eyes follow physical head")
	check(a.nodes[12].material_override.albedo_color.to_html(false)=="5c78c4","neutral exact hex")
	var head:MeshInstance3D=a.nodes[12]
	var f:Vector3=(head.basis*(Quaternion(a.rig[12].frame.rot[0],a.rig[12].frame.rot[1],a.rig[12].frame.rot[2],a.rig[12].frame.rot[3]).inverse()*Vector3(0,-1,0))).normalized()
	check((a.face[0].global_position-head.global_position).dot(f)>.075,"eyes face forward")
	_open_named("Spawn");catalog.set_expanded(true)
	catalog._category("Models");check(selected_model=="Fred" and catalog.category=="Models","expanded spawnmenu retains Fred selection")
	catalog._category("Homers");catalog.team=2
	catalog._spawn_item({"kind":"actor","role":"Homer","body":"Average","team":2,"custom":catalog.custom},Vector3(1.7,0,0))
	var red:int=selected
	check(agents[red].get("fred_skin",false) and agents[red].nodes[12].material_override.albedo_color==SpawnCatalog.COLORS[2],"team red overrides neutral")
	var npc:int=sandbox.spawn("Smart Civilian",Vector3(3.4,0,0))
	check(agents[npc].get("fred_skin",false) and agents[npc].nodes[0].material_override.albedo_color.to_html(false)=="5c78c4","NPC uses same skin and neutral color")
	catalog.set_expanded(false);check(selected_model=="Fred","compact mode retains model selection")
	select_character_model("Homer")
	var normal:int=sandbox.spawn("Homer",Vector3(-3.4,0,0))
	check(not agents[normal].get("fred_skin",false) and agents[id].get("fred_skin",false),"toggle off restores regular Homer spawn")
	var eye_local:Transform3D=a.face[0].transform
	running=true
	for i in range(35):await get_tree().physics_frame
	check(a.face[0].transform.is_equal_approx(eye_local),"eye alignment preserved during native stepping")
	check(a.nodes[12].material_override.albedo_color.to_html(false)=="5c78c4","neutral retained after stepping")
	if DisplayServer.get_name()!="headless":
		running=false
		for k in [normal,old,npc]:selected=k;_remove_homer()
		selected=id;dock_visible=false;_update_layout();target=Vector3(.85,0.86,0);yaw=0.0;pitch=.04;distance=3.7
		for i in range(8):await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/mnt/data/Delirium-Fred-Preview.png")
		_open_named("Spawn");catalog.set_expanded(true);select_character_model("Fred")
		for i in range(4):await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/mnt/data/Delirium-Fred-Spawnmenu.png")
	print("RESULT ",checks-failures,"/",checks," passed; ",failures," failures");get_tree().quit(1 if failures else 0)
