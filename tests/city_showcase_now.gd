extends "res://scripts/studio.gd"
var viewer:Camera3D
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Living City XXL");_set_session(0)
	for id in agents.keys():selected=id;_remove_homer()
	ui_hidden=true;dock_visible=false;_update_layout();follow=false;render_scale=1.0;_resize_render()
	for n in ui_root.get_children():
		if n is Control and n!=render_image:n.hide()
	viewer=Camera3D.new();viewer.fov=65;viewer.near=.08;viewer.far=1000;render_view.add_child(viewer);viewer.make_current()
	var shots:Array=[
		["Overview",Vector3(225,245,225),Vector3(0,0,0),58.0],
		["Plaza",Vector3(25,12,16),Vector3(0,2,-12),65.0],
		["Street",Vector3(35,3,-60),Vector3(42,3,-105),70.0],
		["Park",Vector3(-57,15,24),Vector3(-81,1,0),66.0],
		["Arena",Vector3(25,22,105),Vector3(0,2,80),62.0],
		["Pool",Vector3(110,20,29),Vector3(80,1,0),60.0],
		["Pit",Vector3(22,22,-53),Vector3(0,1,-80),58.0]]
	for s in shots:
		viewer.global_position=s[1];viewer.look_at(s[2],Vector3.UP);viewer.fov=s[3];viewer.make_current()
		for i in range(3):await get_tree().process_frame
		await RenderingServer.frame_post_draw
		render_view.get_texture().get_image().save_png("/mnt/data/Delirium-City-%s.png"%s[0])
		print("CAPTURED ",s[0])
	get_tree().quit()
