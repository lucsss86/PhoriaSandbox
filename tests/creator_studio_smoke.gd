extends "res://scripts/studio.gd"
const Binding=preload("res://scripts/physical_binding.gd")
var failures:int=0
func _ready()->void:
	super._ready();call_deferred("run_test")
func check(ok:bool,msg:String)->void:
	print("CHECK ",msg," ",ok)
	if not ok:failures+=1
func run_test()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
	for old_id in agents.keys():selected=old_id;_remove_homer()
	var bytes:=FileAccess.get_file_as_bytes("res://assets/skins/fred.glb")
	open_creator_studio("character");await get_tree().process_frame
	var editor=creator_studio
	check(editor!=null,"character studio opens")
	if not editor.load_bytes(bytes,"Test Fred"):check(false,"GLB import: "+creator_mods.error);get_tree().quit(1);return
	check(editor.draft.bones.size()==21,"21 auto rig handles")
	check(editor.ghost_reference.get_child_count()==41,"original Homer volumes and joints")
	editor._fit_ghost();check(editor.ghost_fitted.get_child_count()==21,"fitted native ghost volumes")
	editor._set_mode("Mesh Rig");editor.selected=12;editor._select_surface();editor._assign_selection(false)
	var mesh: ArrayMesh=creator_mods.make_mesh(editor.data,editor.draft.bones,editor.draft)
	var a:Array=mesh.surface_get_arrays(0);var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS];var ids:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var rigid:bool=true
	for i in range(0,ids.size(),4):
		if ids[i]!=12 or absf(weights[i]-1.0)>0.0001:rigid=false;break
	check(rigid,"rigid mesh selection actually affects skin weights")
	editor.assignment_strength=0.5;editor.selected=10;editor._assign_selection(false)
	mesh=creator_mods.make_mesh(editor.data,editor.draft.bones,editor.draft);a=mesh.surface_get_arrays(0);weights=a[Mesh.ARRAY_WEIGHTS];ids=a[Mesh.ARRAY_BONES]
	var mixed:bool=true
	for i in range(0,ids.size(),4):
		if absf(weights[i]+weights[i+1]+weights[i+2]+weights[i+3]-1.0)>0.0001 or not (10 in ids.slice(i,i+4)):mixed=false;break
	check(mixed,"blended assignment normalized")
	editor._undo();editor._clear_selection();editor._set_mode("Idle");editor._move_point(16,creator_mods.v(editor.pose_points[16])+Vector3(0,-0.08,0.10));editor._save_idle("a")
	editor._move_point(20,creator_mods.v(editor.pose_points[20])+Vector3(0,-0.06,0.03));editor._save_idle("b")
	check(creator_mods.Author.valid(editor.draft),"authored idle manifest valid")
	editor._load_idle("a");check(editor._pose_rotations()==editor.draft.idle.a,"idle A restores exact authored rotations")
	var invalid:Dictionary=editor.draft.duplicate(true);invalid.idle.strength=2.0;check(not creator_mods.valid(invalid),"reject invalid idle strength")
	editor._set_mode("Pose");check(is_instance_valid(editor.pose_skeleton),"pose mesh built")
	var original_length:float=creator_mods.v(editor.draft.bones[15]).distance_to(creator_mods.v(editor.draft.bones[16]))
	editor._move_point(16,creator_mods.v(editor.pose_points[16])+Vector3(0,0.06,0.1))
	check(absf(creator_mods.v(editor.pose_points[15]).distance_to(creator_mods.v(editor.pose_points[16]))-original_length)<0.001,"hand IK preserves limb length")
	editor._set_mode("Rig");var pt:Vector3=creator_mods.v(editor.draft.bones[16]);editor._move_point(16,pt+Vector3(0.04,0,0));check(creator_mods.v(editor.draft.bones[16]).distance_to(pt)>0.03,"manual rig edit")
	check(editor._save(),"character saved")
	var key:String=editor.draft.id
	check(creator_mods.export_mod(key,"user://test_character.phoriamod"),"mod export")
	var copied:String=creator_mods.import_mod("user://test_character.phoriamod");check(not copied.is_empty(),"mod reimport")
	var roundtrip:bool=not copied.is_empty()
	if roundtrip:
		var restored:Dictionary=creator_mods.entries[copied]
		roundtrip=restored.mesh_weights==editor.draft.mesh_weights
		for keyframe in ["a","b"]:
			for bone in range(21):
				for component in range(4):
					if absf(float(restored.idle[keyframe][bone][component])-float(editor.draft.idle[keyframe][bone][component]))>0.000001:roundtrip=false
	check(roundtrip,"idle and mesh assignments round trip")
	var fresh=preload("res://scripts/creator_mods.gd").new();check(fresh.entries.has(key),"persistent catalog after registry reload")
	editor._set_mode("Simulate");editor._start_test();check(editor.test_id>=0,"native simulator initialized")
	var follow_ok:bool=false;var finite:bool=true
	for frame in range(120):
		if editor.test_id<0:break
		await get_tree().physics_frame
		if editor.test_idle_owned:follow_ok=true
		var f:PackedFloat32Array=editor.test_runtime.part_frames(editor.test_id)
		for v in f:
			if not is_finite(v):finite=false
		if frame==70:editor._push_test()
	check(follow_ok,"native idle muscle target accepted in simulation")
	check(finite,"idle and push native simulation finite")
	editor.close();await get_tree().process_frame
	select_character_model(key);var id:int=sandbox.spawn("Homer",Vector3(2,0,0),"Average")
	check(id>=0 and agents[id].has("custom_skeleton"),"native actor with imported skeleton")
	if id>=0:
		var f:PackedFloat32Array=runtime.part_frames(id);check(f.size()==147,"native body transforms")
		check(agents[id].body=="Custom","native body sizing applied")
		check(agents[id].get("native_fitted",false),"native fitted rig selected")
		check(runtime.rig_pose(id).size()==87,"native rig returns rotations and root")
		check(agents[id].has("custom_idle") and not agents[id].custom_idle_bind.is_empty(),"spawned native actor carries idle")
		check(agents[id].custom_model_node.skin.get_bind_count()==21,"21 skin bindings")
		running=true
		var live_owned:bool=false
		for i in range(100):
			await get_tree().physics_frame
			if agents[id].get("custom_idle_owned",false):live_owned=true
		check(live_owned,"spawned sandbox actor uses native idle target")
		running=false
	# Physical binding uses the real native body and never changes existing legacy mod entries.
	var bound:Dictionary=creator_mods.entries[copied].duplicate(true)
	bound.id="test_physical_bound";bound.name="Bound smoke";bound.physical_binding=Binding.fresh()
	check(runtime.has_method("spawn_bound") and runtime.has_method("soft_idle"),"new bridge methods present")
	var bad:Dictionary=bound.duplicate(true);bad.physical_binding.edits[14][3]=3.0
	check(not creator_mods.valid(bad),"invalid collider scale rejected")
	bad=bound.duplicate(true);bad.idle.tone=-1.0
	check(not creator_mods.valid(bad),"invalid idle tone rejected")
	var baseline:int=Binding.spawn(runtime,bound,Vector3(12,0,0),"Average",1)
	check(baseline>=0,"native stock physical binding")
	var before_dims:PackedFloat32Array=runtime.body_dimensions(baseline) if baseline>=0 else PackedFloat32Array()
	if baseline>=0:runtime.remove(baseline)
	bound.physical_binding.edits[14]=[0.01,0.0,0.0,1.2,1.1]
	var edited:int=Binding.spawn(runtime,bound,Vector3(12,0,0),"Average",1)
	check(edited>=0,"native edited collider spawn")
	if edited>=0:
		var dim:PackedFloat32Array=runtime.body_dimensions(edited)
		check(before_dims.size()==63 and dim.size()==63 and absf(dim[43]/before_dims[43]-1.2)<0.01,"native radial edit applied")
		runtime.remove(edited)
	check(creator_mods.save_mod(bound,bytes),"bound mod saved")
	select_character_model(bound.id)
	var bound_id:int=sandbox.spawn("Homer",Vector3(5,0,0),"Large")
	check(bound_id>=0 and agents[bound_id].has("physical_binding_state"),"bound mod uses native preset and skin")
	if bound_id>=0:
		check(agents[bound_id].body=="Large","requested body type preserved")
		check(agents[bound_id].has("custom_idle"),"bound authored idle installed")
		check(agents[bound_id].custom_model_node.skin.get_bind_count()==21,"bound skin topology")
		running=true
		var owned:bool=false
		for i in range(120):
			await get_tree().physics_frame
			if agents[bound_id].get("custom_idle_owned",false):owned=true
		check(owned,"bound soft idle accepted")
		running=false
		select_character_model("Homer")
		var normal:int=sandbox.spawn("Homer",Vector3(8,0,0),"Average")
		check(normal>=0 and not agents[normal].has("custom_idle"),"normal Homer has no custom idle controller")
	open_creator_studio("object");await get_tree().process_frame
	editor=creator_studio
	check(editor.load_bytes(bytes,"Test object"),"object GLB import")
	editor._auto_compound();check(editor.draft.boxes.size()>=2,"automatic compound collision fitted")
	editor._fit_box();editor._add_box();check(editor.draft.boxes.size()==2,"compound collision edited")
	editor._set_mode("Simulate");editor._start_test();check(is_instance_valid(editor.test_body),"object test physics")
	await get_tree().physics_frame;await get_tree().physics_frame
	editor._stop_test();check(editor._save(),"object saved");key=editor.draft.id;editor.close();await get_tree().process_frame
	var before:int=props.size();_spawn_prop(key,Vector3(4,0,0));check(props.size()==before+1,"custom object spawned")
	if props.size()>before:check(_prop_collision_parts(props.back()).size()==2,"two native collision proxies")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
