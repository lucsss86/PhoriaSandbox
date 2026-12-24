extends SceneTree
var failed:=false
func _initialize()->void:run.call_deferred()
func settle()->void:
	for i in range(5):await process_frame
	await RenderingServer.frame_post_draw
func run()->void:
	var h=load("res://main.tscn").instantiate();root.add_child(h)
	for i in range(12):await process_frame
	h.set_process(false);h.set_physics_process(false);h.running=false
	root.get_node("MusicManager").stop()
	if is_instance_valid(h.frontend):h.frontend.hide()
	h.frontend_active=false;h.ui_hidden=true;h._update_layout()
	for map_name in ["Room"]+h.PlayroomMaps.NAMES:
		h._set_stage(map_name);h.set_process(false);h.set_physics_process(false)
		h.cam.position=Vector3(80,65,85);h.cam.look_at(Vector3(0,8,-42))
		var batches=h.static_map_batches
		var original_count:int=h.scene_nodes.size();var original_boxes:int=h.static_boxes.size()
		batches.clear()
		await settle()
		var before:int=h.render_view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var img:Image=h.render_view.get_texture().get_image();img.save_png("user://"+map_name.replace(" ","_")+"-before.png")
		batches.rebuild(h)
		await settle()
		var after:int=h.render_view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		h.render_view.get_texture().get_image().save_png("user://"+map_name.replace(" ","_")+"-after.png")
		var preserved:bool=original_count==h.scene_nodes.size() and original_boxes==h.static_boxes.size()
		print("BATCH ",map_name," calls ",before," -> ",after," boxes ",batches.source_count," batches ",batches.get_child_count()," collision preserved ",preserved)
		if not preserved or batches.source_count<10 or after>=before:failed=true
	print("RENDER RESULT ","FAIL" if failed else "PASS");quit(1 if failed else 0)
