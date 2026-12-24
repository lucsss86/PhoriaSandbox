extends "res://scripts/studio.gd"
const Binding=preload("res://scripts/physical_binding.gd")
const Author=preload("res://scripts/creator_authoring.gd")
var failures:int=0
func _ready()->void:
	super._ready();call_deferred("run_test")
func check(ok:bool,msg:String)->void:
	print("CHECK ",msg," ",ok)
	if not ok:failures+=1
func run_test()->void:
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
	for id in agents.keys():selected=id;_remove_homer()
	open_creator_studio("character");await get_tree().process_frame
	var ed=creator_studio
	if not ed.load_bytes(FileAccess.get_file_as_bytes("res://assets/skins/fred.glb"),"Gizmo Fred"):
		check(false,"GLB import");get_tree().quit(1);return
	ed._set_mode("Body Binding");ed._binding_toggle(true);ed._select(14);ed._view("3D")
	await get_tree().process_frame
	check(ed.binding_toolbar.visible and ed.binding_buttons.size()==3 and not ed.binding_buttons["Rotate"].disabled,"additive transform toolbar with native rotation")
	var draft:Dictionary=ed.draft
	var before:Dictionary=Binding.capture_reference(runtime,draft)
	var old_q:Quaternion=Author.physical_rot(before.frames,14)
	var old_pos:Vector3=Author.physical_pos(before.frames,14)
	ed._binding_tool("Move");ed._binding_guides()
	var line:PackedVector2Array=ed.binding_gizmo.guides[0]
	var at:Vector2=line[1];var out:Vector2=at+(at-line[0]).normalized()*18.0
	check(ed._hit(at)=="binding_gizmo" and ed.binding_gizmo.active==0,"move X handle picks")
	ed._drag_binding(out,at);ed._end_drag()
	check(absf(float(draft.physical_binding.edits[14][0]))>0.01,"drag moves collider offset")
	ed._binding_tool("Resize");ed._binding_guides();line=ed.binding_gizmo.guides[1];at=line[1];out=at+(at-line[0]).normalized()*20.0
	check(ed._hit(at)=="binding_gizmo" and ed.binding_gizmo.active==1,"resize Y handle picks")
	ed._drag_binding(out,at);ed._end_drag()
	check(float(draft.physical_binding.edits[14][4])>1.05,"resize changes collider length")
	ed._binding_tool("Rotate");ed._binding_guides()
	var ring:PackedVector2Array=ed.binding_gizmo.guides[2]
	var pick:int=-1
	for k in range(48):
		if ed.binding_gizmo.hit(ring[k])==2:pick=k;break
	check(pick>=0,"rotation Z ring pickable")
	if pick>=0:
		at=ring[pick];out=ring[(pick+4)%48];check(ed._hit(at)=="binding_gizmo","rotation handle drag starts")
		ed._drag_binding(out,at);ed._end_drag()
	var turn:Quaternion=Binding.rotation(draft,14)
	check(turn.angle_to(Quaternion.IDENTITY)>0.05,"ring drag records a collider rotation")
	var after:Dictionary=Binding.capture_reference(runtime,draft)
	check(not after.is_empty(),"edited native collider spawns")
	if not after.is_empty():
		var native_q:Quaternion=Author.physical_rot(after.frames,14)
		check(native_q.angle_to((old_q*turn).normalized())<0.01,"rotation affects real native collider orientation")
		check(Author.physical_pos(after.frames,14).distance_to(old_pos)>0.01,"native offset is applied")
		check(float(after.dims[44])>float(before.dims[44])*1.05,"native length change applied")
		check(ed.ghost_fitted.get_child(14).quaternion.angle_to(native_q)<0.01,"live preview matches native orientation")
	check(creator_mods.valid(draft),"new optional rotation valid")
	var invalid:Dictionary=draft.duplicate(true);invalid.physical_binding.rotations[14]=[0,0,0,0]
	check(not creator_mods.valid(invalid),"invalid rotation rejected")
	check(ed._save(),"rotated mod saved")
	var key:String=draft.id
	check(creator_mods.export_mod(key,"user://gizmo_test.phoriamod"),"rotated mod exported")
	var copy:String=creator_mods.import_mod("user://gizmo_test.phoriamod")
	check(not copy.is_empty() and Binding.rotation(creator_mods.entries[copy],14).angle_to(turn)<0.01,"rotation round trip")
	ed._set_mode("Simulate");ed._start_test()
	check(ed.test_id>=0,"rotated collider simulation starts")
	var finite:bool=ed.test_id>=0
	for i in range(45):
		if not finite:break
		await get_tree().physics_frame
		for v in ed.test_runtime.part_frames(ed.test_id):
			if not is_finite(v):finite=false
	check(finite,"rotated actor remains finite through native physics")
	ed._set_mode("Mesh Rig");await get_tree().process_frame
	check(ed.paint.node.visible and not ed.show_vertex_dots and ed.paint.mesh!=null,"surface preview on and legacy dots optional")
	ed._clear_selection();ed._select_surface()
	check(ed.paint.colors[3]>0,"selected area surface color uploaded")
	ed._assign_selection(false);ed._clear_selection()
	check(ed.paint.colors[3]>0,"assigned area remains highlighted")
	var updates:int=ed.paint.color_updates
	ed._camera();ed._refresh_paint();check(ed.paint.color_updates==updates,"orbit does not rebuild paint colors")
	var pts:PackedVector3Array=ed.data.surfaces[ed.mesh_surface].a[Mesh.ARRAY_VERTEX]
	var point:Vector2=ed.camera.unproject_position(pts[0]);ed.brush_through=true;ed._brush(point)
	check(ed.paint.projected and ed._selection_for(ed.mesh_surface).has(1),"cached brush selects surface vertices")
	var stable_mesh:Mesh=ed.paint.mesh;ed.brush_erase=true;ed._brush(point)
	check(ed.paint.mesh==stable_mesh and not ed._selection_for(ed.mesh_surface).has(1),"erase updates the same mesh")
	ed.close();await get_tree().process_frame
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
