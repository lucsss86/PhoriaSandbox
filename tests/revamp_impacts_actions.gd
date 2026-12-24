extends SceneTree
var h
var failed:int=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("REVAMP ","PASS " if ok else "FAIL ",label)
	if not ok:failed+=1
func reset_actors()->void:
	for id in h.agents.keys():h.selected=id;h._remove_homer()
	h.impact_response.clear()
func step(count:int)->void:
	for i in range(count):h.impact_response.before_step(1.0/60);h.runtime.step();h.impact_response.after_step(1.0/60)
func run()->void:
	h=load("res://main.tscn").instantiate();root.add_child(h)
	for i in range(12):await process_frame
	h.set_process(false);h.set_physics_process(false);h.frontend_active=false
	if is_instance_valid(h.frontend):h.frontend.hide()
	root.get_node("MusicManager").stop();h.running=false
	var impact=h.impact_response
	for row in [[3.99,0.0],[4,.04],[6,.06],[8,.08],[100,1.0],[500,1.0]]:check(is_equal_approx(impact.fall_fraction(row[0]),row[1]),"fall curve %.2f m"%row[0])
	check(not bool(h.presentation_settings.values.optimized_rendering),"optimized rendering default off")
	h._set_stage("Room");h.set_process(false);h.set_physics_process(false);reset_actors()
	for height in [2.0,6.0]:
		var id:int=h.sandbox.spawn("Civilian",Vector3(0,height,14));h.runtime.animated(id,0);h.runtime.network_enable(id,0);h.runtime.task(id,"relax")
		var hp:float=h.agents[id].health;step(270);var lost:float=hp-float(h.agents[id].health)
		print("DROP height=",height," lost=",lost," landing charges=",impact.counts.landings," center=",h.runtime.center(id),)
		check(lost==0 if height<4 else lost>hp*.04 and lost<hp*.09,"real fall damage and one landing")
		var landed:float=h.agents[id].health;step(90);check(is_equal_approx(landed,float(h.agents[id].health)),"resting contact does not repeat damage")
		reset_actors()
	check(impact.clouds.size()==8 and impact.sounds.bank.size()==8,"pooled impact effects and sound banks initialized")
	var pad=load("res://scripts/rotation_pad.gd").new();pad.axis=Vector3(.4,.7,.2)
	var original:Vector3=pad.world_axis(h.cam);var camera_saved:Basis=h.cam.basis
	h.cam.basis=Basis.from_euler(Vector3(.8,1.7,.3));check(pad.world_axis(h.cam).is_equal_approx(original) and original.is_equal_approx(pad.axis),"rotation axes stay fixed when view rotates");h.cam.basis=camera_saved;pad.free()
	impact.emit_hit(Vector3(0,1,14),Vector3.UP,"body",4)
	var mist=impact.body_mist;var slot:Dictionary=mist.slots[posmod(mist.cursor-1,mist.CAPACITY)]
	check(slot.node.visible and slot.material is ShaderMaterial,"body hit emits soft shader cloud")
	mist.tick(.12);var start_size:float=slot.node.scale.x
	check(float(slot.material.get_shader_parameter("age"))>0.2,"cloud fade advances with simulation time")
	mist.tick(.16);check(slot.node.scale.x>start_size,"mist billows outward")
	mist.tick(.3);check(not slot.node.visible,"mist fully disappears after half a second")
	var count:int=h.impact_fx.drops.size();impact.emit_hit(Vector3(0,1,14),Vector3.UP,"body",12)
	check(h.impact_fx.drops.size()>count,"large body impact emits blood droplets")
	var old_cursor:int=impact.cloud_cursor;impact.emit_hit(Vector3(0,1,14),Vector3.UP,"wood",4)
	check(impact.cloud_cursor!=old_cursor,"object contacts retain separate dust pool")
	for i in range(20):mist.emit(Vector3(0,1,14),Vector3.UP)
	check(mist.slots.size()==mist.CAPACITY,"rapid hits keep bounded mist pool")
	impact.clear();var hidden:bool=true
	for item in mist.slots:if item.node.visible:hidden=false
	check(hidden,"clearing scene clears every mist cloud")
	h.sandbox.weapon_fx.audio(Vector3(0,1,14),"pistol",-18)
	var gun_voice:AudioStreamPlayer3D=null
	for voice in impact.sounds.voices:
		if voice.bus==impact.sounds.gun_bus_name:gun_voice=voice;break
	check(gun_voice!=null and gun_voice.stream is AudioStreamOggVorbis,"updated recorded gun sound restored")
	if gun_voice!=null:
		check(is_equal_approx(gun_voice.volume_db,-13.0),"gun recording gain raised by 5 dB")
		check(gun_voice.attenuation_filter_cutoff_hz==18000 and gun_voice.attenuation_filter_db==-6,"gun transients retain high frequencies")
	check(impact.sounds.gun_eq.get_band_gain_db(4)==4.0 and impact.sounds.gun_reverb.wet<impact.sounds.reverb.wet,"gun crack emphasized and reverb reduced")
	impact.emit_hit(Vector3(0,1,14),Vector3.UP,"wood",4)
	var object_voice:AudioStreamPlayer3D=null
	for voice in impact.sounds.voices:
		if voice.bus==impact.sounds.bus_name and voice.stream in impact.sounds.bank.wood:object_voice=voice;break
	check(object_voice!=null and object_voice.attenuation_filter_cutoff_hz==5000,"impact voices retain original filtering")
	var colliders:int=h.static_boxes.size();var props:int=h.props.size()
	h.presentation_settings.values.optimized_rendering=true;h.static_map_batches.rebuild(h)
	check(h.static_map_batches.optimized and h.static_map_batches.stats.cell_size==h.static_map_batches.OPTIMIZED_CELL_SIZE,"camera-frustum chunks enabled")
	check(h.static_map_batches.stats.occluders>0 and h.render_view.use_occlusion_culling,"view-dependent occlusion enabled for opaque map surfaces")
	check(h.static_boxes.size()==colliders and h.props.size()==props,"batching preserves simulation objects")
	var geometry:int=h.static_map_batches.source_count;check(geometry>100,"real playroom geometry batched")
	h.cam.position=Vector3(0,45,15);h.cam.look_at(Vector3(-5,10,-25));h.cam.fov=80
	check(h.static_map_batches.source_count==geometry,"flying/FOV changes retain geometry and use engine culling")
	h.presentation_settings.values.optimized_rendering=false;h.static_map_batches.rebuild(h)
	# Monster get-up clip retargeting: exact native anchor positions at multiple phases.
	var monster:int=h.monsters.spawn("Mutated Homer",Vector3(9,0,14));var r:Array=h.agents[monster].rig
	check(h.recovery._scaled_rig(monster),"monster scaled rig recognized")
	for phase in [0.0,.5,1.0]:
		var f:PackedFloat32Array=h.recovery._sample_actor(monster,"front",phase);var gap:float=0
		for i in range(1,21):
			var parent:int=r[i].parent;var left:Vector3=h.recovery._p(f,i)+h.recovery._q(f,i)*h.recovery._vec(r[i].anchor);var right:Vector3=h.recovery._p(f,parent)+h.recovery._q(f,parent)*h.recovery._vec(r[i].anchor_parent);gap=maxf(gap,left.distance_to(right))
		check(gap<.0001,"scaled get-up anchors phase %.1f"%phase)
	# Start the real scaled get-up after a stable fall, then check the native handoff.
	var lay:PackedFloat32Array=h.runtime.part_frames(monster);var pivot:Vector3=h.recovery._p(lay,0);var turn:=Quaternion(Vector3.RIGHT,PI*.5)
	for i in range(21):
		var pos:Vector3=pivot+turn*(h.recovery._p(lay,i)-pivot);h.recovery._write(lay,i,pos,turn*h.recovery._q(lay,i))
	lay=h.recovery._ground_clip(lay,0,monster);h.recovery._apply(monster,lay,PackedFloat32Array(),0);h.runtime.animated(monster,0);h.runtime.network_enable(monster,0);h.runtime.task(monster,"relax")
	for i in range(90):h.runtime.step()
	var began:bool=h.recovery.begin(monster);check(began,"scaled monster get-up starts on clear floor")
	if began:
		var completed:bool=false
		for i in range(240):
			var result:String=h.recovery.tick(monster,1.0/60,true,false,PackedFloat32Array());h.runtime.step()
			if "complete" in result:completed=true
		check(completed,"monster get-up reaches animation completion and native handoff")
		check(not h.recovery.rising(monster) and not h.runtime.is_dead(monster),"scaled monster get-up returns to live physics")
	# Real directed timeline insertion, editing and prop impulse.
	h._set_session(3);h.set_process(false);h.set_physics_process(false);var a=h.animator;var d=a.directed
	var owner:String=""
	for k in a.bindings:
		if a.bindings[k].type=="actor":owner=k;break
	a.target_key=owner;a.length=8;a.playhead=0;d.quick_select(2);var id:int=a.bindings[owner].id;var point:Vector3=h.runtime.center(id)
	check(d.begin_pointer(point,Vector3.FORWARD),"drag key accepts selected body part")
	d.goal=point+Vector3(2,1,0);d.positioned=true;d.force_value=700;d.end_pointer()
	check(a.selected_key.get("event",{}).get("positioned",false) and a.selected_key.event.target==d.goal,"drag key stores absolute world target")
	d.force_value=910;d.update_selected();check(a.selected_key.event.force==910,"drag tuning persisted into timeline")
	check(a.workspace.action_toolbar!=null and a.workspace.action_toggle!=null,"expandable action toolbar exists")
	d.open_tuning();check(d.compact.visible,"hold tuning compact popup opens");d.compact.hide()
	var prop:=RigidBody3D.new();var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3.ONE;shape.shape=box;prop.add_child(shape);h.add_child(prop);prop.position=Vector3(0,2,15);h.props.append(prop);a._register_all()
	var prop_key:String=""
	for k in a.bindings:
		if a.bindings[k].type=="prop" and a.bindings[k].node==prop:prop_key=k
	a.target_key=prop_key;d.quick_select(0);check(d.begin_pointer(prop.global_position,Vector3.RIGHT),"push key accepts selected object");d.goal=prop.global_position+Vector3.RIGHT*2;d.positioned=true;d.end_pointer()
	check(a.selected_key.event.type=="impulse" and a.selected_key_track==prop_key,"object push key inserted")
	a.directed.dispatch_prop(prop_key,a.selected_key)
	await physics_frame;await physics_frame
	check(prop.linear_velocity.x>0,"object push applies real physical impulse")
	# Walking and dragging run through real native/rigid-body physics, not poses.
	d.release_all();a.target_key=owner;a.part=0;d.quick_select(1);var start:Vector3=h.runtime.center(id);d.begin_pointer(start,Vector3.FORWARD);d.goal=start+Vector3(0,0,-2);d.positioned=true
	var walk_event:Dictionary=d.event();var walk_row:Dictionary={"t":0.0,"end":2.0,"uid":9001,"kind":"reaction","event":walk_event,"task":"full euphoria","value":h.runtime.part_frames(id)}
	a._physics_start(owner,walk_row,h.runtime.part_frames(id))
	for i in range(121):d.tick(owner,id,{9001:walk_row},float(i)/60);h.runtime.step()
	check(h.runtime.center(id).distance_to(start)>.1,"walk key drives native locomotion")
	d.release_all();var hand:Vector3=h.runtime.center(id);d.quick_select(2);a.part=10;d.begin_pointer(hand,Vector3.RIGHT);d.goal=hand+Vector3(.7,.2,0);d.positioned=true;d.force_value=1400
	var drag_event:Dictionary=d.event();var drag_row:Dictionary={"t":0.0,"end":2.0,"uid":9002,"kind":"reaction","event":drag_event,"task":"full euphoria","value":h.runtime.part_frames(id)}
	a._physics_start(owner,drag_row,h.runtime.part_frames(id));var body_before:Vector3=h.runtime.center(id)
	for i in range(121):d.tick(owner,id,{9002:drag_row},float(i)/60);h.runtime.step()
	check(h.runtime.center(id).distance_to(body_before)>.05,"body drag uses physical force")
	d.release_all();prop.global_position=Vector3(0,3,15);prop.linear_velocity=Vector3.ZERO;prop.angular_velocity=Vector3.ZERO;prop.freeze=false;a.target_key=prop_key;d.quick_select(2);d.begin_pointer(prop.global_position,Vector3.RIGHT);d.goal=prop.global_position+Vector3(2,0,0);d.positioned=true;d.force_value=420
	var prop_event:Dictionary=d.event();var prop_row:Dictionary={"t":0.0,"end":2.0,"uid":9003,"kind":"reaction","event":prop_event};var prop_start:Vector3=prop.global_position;a.playing=true
	for i in range(121):d.tick_prop(prop_key,{9003:prop_row},float(i)/60);await physics_frame
	a.playing=false;d.release_all();check(prop.global_position.x>prop_start.x+.5,"object drag follows positioned key during physics playback")
	var save_path:String="user://revamp-action-regression.dat";a.project_path=save_path;a.save()
	var saved_file:=FileAccess.open(save_path,FileAccess.READ);var saved:Dictionary=saved_file.get_var(false);saved_file.close()
	var found_saved:bool=false
	for track in saved.tracks.values():
		for key in track["keys"]:
			if bool(key.get("event",{}).get("positioned",false)):found_saved=true
	check(found_saved,"absolute action keys survive file serialization")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var fx=h.sandbox.weapon_fx;fx.flash(1234,h.cam.global_position,Vector3.FORWARD,"pistol");fx.clear();check(fx.flash_meshes.size()==2 and fx.flash_materials.size()==2,"muzzle geometry/materials shared and reusable")
	a.dirty=false;a.save_pending=false
	print("REVAMP FAILURES ",failed);quit(1 if failed else 0)
