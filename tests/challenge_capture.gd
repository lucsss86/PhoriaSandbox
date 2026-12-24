extends "res://tests/physical_challenge_smoke.gd"
var viewer:Camera3D
func _ready()->void:
	super._ready()
	viewer=Camera3D.new();viewer.fov=49;viewer.near=.05;render_view.add_child(viewer);viewer.make_current()
func begin()->void:
	super.begin()
	ui_hidden=true;dock_visible=false;_update_layout()
	for n in ui_root.get_children():
		if n is Control and n!=render_image:n.hide()
	print("CAPTURE ROLE ",stage_idx," ",role_names[stage_idx])
func _process(dt:float)->void:
	super._process(dt)
	if not is_instance_valid(viewer) or not agents.has(subject_id) or not agents.has(hero_id):return
	var a:Vector3=runtime.center(hero_id);var b:Vector3=runtime.center(subject_id)
	var middle:Vector3=(a+b)*.5
	var axis:Vector3=b-a;axis.y=0
	if axis.length()<.1:axis=Vector3.FORWARD
	var side:Vector3=axis.normalized().cross(Vector3.UP)
	var distance_to_scene:float=maxf(4.0,axis.length()*1.05+1.7)
	viewer.global_position=middle+side*distance_to_scene+Vector3.UP*.55-axis.normalized()*.45
	viewer.look_at(middle+Vector3.UP*.07,Vector3.UP)
	viewer.make_current()
