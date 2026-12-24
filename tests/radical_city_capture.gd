extends "res://scripts/studio.gd"
var viewer:Camera3D
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func clean()->void:
	frontend_active=false;hud.show();render_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	if is_instance_valid(frontend):frontend.root.hide()
	for id in agents.keys():selected=id;_remove_homer()
	ui_hidden=true;dock_visible=false;_update_layout();follow=false;render_scale=1.0;_resize_render()
	for n in ui_root.get_children():
		if n is Control and n!=render_image:n.hide()
func shots(items:Array)->void:
	for s in items:
		viewer.global_position=s[1];viewer.look_at(s[2],Vector3.UP);viewer.fov=s[3];viewer.make_current()
		if city!=null:
			city.next_lod=INF
			for n in city.decor:
				if is_instance_valid(n):n.show()
		for i in range(4):await get_tree().process_frame
		await RenderingServer.frame_post_draw
		render_view.get_texture().get_image().save_png("/mnt/data/Delirium-Radical-%s.png"%s[0])
		print("CAPTURED ",s[0])
func begin()->void:
	_set_stage("Radical Skate Park XL");_set_session(0);clean()
	viewer=Camera3D.new();viewer.fov=65;viewer.near=.2;viewer.far=1000;render_view.add_child(viewer);viewer.make_current()
	await shots([["Park",Vector3(135,135,150),Vector3(0,0,0),62.0],["MegaRamp",Vector3(-15,27,90),Vector3(-46,4,15),69.0],["Superpipe",Vector3(5,15,-19),Vector3(43,2,-44),66.0]])
	_set_stage("Living City XXL");clean()
	await shots([["City",Vector3(220,230,220),Vector3(0,0,0),61.0],["Plaza",Vector3(25,10,16),Vector3(0,3,-12),65.0],["Library",Vector3(-138,7,-56),Vector3(-160,3,-90),65.0],["District",Vector3(188,25,110),Vector3(160,2,80),62.0]])
	get_tree().quit()
