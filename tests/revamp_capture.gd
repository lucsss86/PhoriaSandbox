extends "res://scripts/studio.gd"
func _ready()->void:
	super._ready();call_deferred("capture")
func capture()->void:
	await get_tree().physics_frame
	_set_stage("Room");_set_session(0);running=false
	presentation_settings.values["experimental_ui"]=true
	drawn_ui.tools_open=true;drawn_ui.slide=1.0;drawn_ui.revamp_open=true;drawn_ui.revamp_slide=1.0
	_update_layout();drawn_ui.refresh()
	drawn_ui._close_menu();sandbox.spawn("Homer",Vector3(0,0,0))
	var b:RigidBody3D=map_maker.spawn_geometry("Map block",Vector3(1.6,0,0))
	revamp_tools.resize_body=b;revamp_tools.resize_gizmo=revamp_tools._line_node(self,Color(.25,.85,1));revamp_tools._draw_resize()
	follow=false;target=Vector3(.6,1.0,0);distance=4.5;yaw=.35;pitch=.22
	for i in range(12):await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/mnt/data/Phoria-Stage7-preview.png")
	get_tree().quit()
