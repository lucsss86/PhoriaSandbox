extends SceneTree
var failed:=false
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failed=true
func _initialize()->void:run.call_deferred()
func run()->void:
	var host=load("res://main.tscn").instantiate();root.add_child(host)
	for i in range(12):await process_frame
	if not is_instance_valid(host.frontend):host._initialize_frontend()
	for i in range(4):await process_frame
	check(host.frontend.cards.size()>=36,"frontend creates all 36 built-in map cards")
	for name in host.MainMenu.MAPS:
		check(host.frontend.cards.has(name),"map card visible: "+name)
	host.frontend._switch_tab("Settings");host.frontend._switch_tab("Maps")
	check(host.frontend.cards.size()>=36,"map cards survive switching away and back")
	host.frontend.hide();host.frontend_active=false
	host.set_physics_process(false);host.sandbox.ai_enabled=false;host.selected_model="Homer"
	var music=root.get_node("MusicManager");music.stop()
	check(music.default_tracks.size()==14,"14 selected built-in OST tracks")
	for number in range(1,21):
		check(music.default_tracks.has("default-ost-%02d.mp3"%number)==(number not in [6,11,12,13,16,20]),"correct OST selection %02d"%number)
	for id in music.default_tracks:
		var stream:AudioStream=music._track_audio(id)
		check(stream!=null and stream.get_length()>30.0,"readable packed audio "+id)
	music.options.default_fade=3.0
	check(music.default_fade_gain(0,100)==0 and music.default_fade_gain(50,100)==1 and music.default_fade_gain(100,100)==0,"OST fade envelope")
	music.options.default_ost=true;music.options.enabled=true
	music.context="menu";var queue:Array=music._pool().duplicate();music.set_context(false);music.combat_event()
	check(queue==music._pool(),"OST queue survives context/combat transitions")
	var gaps:Dictionary={}
	for i in range(12):
		music.current=music.default_tracks[0];music._finished();gaps[music.gap_left]=true
		check(music.gap_left>=10 and music.gap_left<=40,"random pause bounds")
	check(gaps.size()>1,"fresh random pauses")
	music.current="";music.options.enabled=false
	var ui=host.drawn_ui;host.presentation_settings.values.experimental_ui=true;host._update_layout();ui._close_menu()
	ui._toggle_tool_tuning("Push tuning")
	for i in range(45):await process_frame
	check(ui.tool_tuning_open() and ui.tuning_tool=="Push" and host.tool=="Push","Push opens the real compact tuning tab")
	check(ui.tuning_panel.get_global_rect().end.x<ui.exp_tools.Push.get_global_rect().position.x,"Push panel stays beside tool")
	ui._close_tool_tuning()
	host._set_stage("Room")
	for i in range(3):await physics_frame
	var start:Vector3=host._default_spawn_position()
	check(start.z>=10.0,"Playroom default spawn is in the clear forecourt")
	var outputs:Dictionary={}
	for name in host.PlayroomMaps.NAMES:
		var preview:String="res://assets/ui/map_previews/%02d.svg"%(28+host.PlayroomMaps.NAMES.find(name))
		check(FileAccess.get_file_as_string(preview).contains("<title>"+name+"</title>"),name+" matching map preview")
		host._set_stage(name)
		for i in range(3):await physics_frame
		check(host.scene_nodes.size()>=140,name+" contains a detailed obstacle campus")
		check(host.native_static_mesh,name+" native triangle collision installed")
		var geometry:Array=[]
		for item in host.static_boxes:
			var n:Node3D=item.node;var half:Vector3=item.half
			var material:Material=null
			for child in n.get_children():
				if child is MeshInstance3D:material=child.material_override;break
			var tint:Color=Color(.65,.66,.68)
			if material is ShaderMaterial:tint=material.get_shader_parameter("surface_color")
			geometry.append({"p":[n.position.x,n.position.y,n.position.z],"half":[half.x,half.y,half.z],"color":tint.to_html(false),"name":n.name})
		for slot in [0,7,15,31]:
			var p:Vector3=host._default_spawn_position(slot)
			var query:=PhysicsShapeQueryParameters3D.new();var box:=BoxShape3D.new();box.size=Vector3(.7,1.5,.7);query.shape=box;query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*1.0);query.collide_with_areas=false
			check(host.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),name+" clear spawn "+str(slot))
		outputs[name]=geometry
	var file:=FileAccess.open("../task-v31/map-geometry.json",FileAccess.WRITE);file.store_string(JSON.stringify(outputs));file.close()
	host._set_stage("Room")
	for variant in range(4):
		var id:int=host.sandbox.spawn("Civilian",Vector3(-5+variant*3,0,16))
		for i in range(90):host.runtime.step()
		var f:PackedFloat32Array=host.runtime.part_frames(id);var point:=Vector3(f[84],f[86],-f[85]);var height:float=f[2]
		var brain=host.sandbox.brain
		var result:float=brain.weapon_reaction(id,host.sandbox._find_weapon("pistol"),12,point,Vector3(0,0,-1),200.0,40.0,true)
		check(result==0 and not host.runtime.is_dead(id),"headshot preserves a live physical transition "+str(variant))
		brain.fatal_hit(id,point,false,12,Vector3(0,0,-1),variant)
		if variant>0:check(brain.fatal_motion.has(id) and int(brain.fatal_motion[id].variant)==variant,"distinct terminal variant "+str(variant))
		for i in range(240):brain.fatal_tick(1.0/60.0);host._sync_native_network();host.runtime.step()
		var after:PackedFloat32Array=host.runtime.part_frames(id)
		print("DEATH HEIGHT ",variant," ",height," -> ",after[2])
		check(host.runtime.is_dead(id) and brain.death_finalized.has(id),"fatal transition completes "+str(variant))
		check(after[2]<height-.15,"headshot collapses instead of standing "+str(variant))
		check(not host.runtime.is_balancing(id),"dead actor cannot restart balance "+str(variant))
	host.show_bones=true;host.skeleton_style=1;host.debug_opacities[1]=.4;host._refresh_debug_views()
	var muscle_segments:int=0
	for id in host.bone_meshes:
		for mesh in host.bone_meshes[id].find_children("*","MeshInstance3D",true,false):
			check(is_equal_approx(mesh.material_override.albedo_color.a,.4),"muscle overlay opacity preserved")
			if mesh.mesh is CylinderMesh and mesh.visible:muscle_segments+=1
		break
	check(muscle_segments>0,"muscle segments render with a null root parent")
	print("V31 RESULT ","FAIL" if failed else "PASS");quit(1 if failed else 0)
