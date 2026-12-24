extends "res://scripts/studio.gd"
var elapsed:float=0.0
var demo_body:RigidBody3D
var saved:bool=false
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("setup_demo")
func setup_demo()->void:
	_set_stage("Room")
	for id in agents.keys():selected=id;_remove_homer()
	_spawn_prop("Robot chassis",Vector3(0,0,0));demo_body=props.back()
	mechanisms.strength=45;mechanisms.secondary=12
	var module:int=mechanisms._create("Walking turret",demo_body,null,demo_body.global_position,demo_body.global_position)
	var m:Dictionary=mechanisms.modules[module];m.on=false
	# Display the actual four physical parts without a walking animation in this still.
	demo_body.freeze=true;demo_body.position.y-=0.16
	for leg_id in m.walk_joints:
		var leg:RigidBody3D=mechanisms.modules[leg_id].other;leg.freeze=true;leg.position.y-=0.16
	var pivot:Node3D=m.turret_visual;pivot.rotation.y=-0.35;pivot.get_node("AimHead").rotation.x=0.12
	_spawn_prop("Turret mount",Vector3(1.85,0,0.15));var prop:RigidBody3D=props.back();prop.freeze=true
	var fixed:int=mechanisms._create("Turret",prop,null,prop.global_position,prop.global_position)
	mechanisms.modules[fixed].turret_visual.rotation.y=-0.2
	ui_hidden=true;dock_visible=false;_update_layout();follow=false;render_scale=1.0;_resize_render()
	if is_instance_valid(restore_ui_button):restore_ui_button.hide()
	if is_instance_valid(player_vitals):player_vitals.hide()
func _process(dt:float)->void:
	super._process(dt)
	if not is_instance_valid(demo_body):return
	elapsed+=dt
	cam.global_position=Vector3(-2.1,1.9,-3.7);cam.look_at(Vector3(0.65,0.70,0),Vector3.UP);cam.fov=43.0
	if elapsed>0.8 and not saved:
		saved=true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://Delirium-Robot-Preview.png")
		get_tree().quit()
