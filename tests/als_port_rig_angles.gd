extends "res://scripts/studio.gd"
var hero:=-1
var ticks:=0
var errors:Dictionary={}
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(5);hero=sandbox.hero;sandbox.ai_enabled=false;running=true;auto_recovery=false
	if is_instance_valid(frontend):frontend.root.hide()
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero<0:return
	ticks+=1
	var off=offboard_sandbox;var port=off.player_port
	if ticks==45:stick=Vector2(0,1)
	if ticks>60 and port.active:
		var map=port.mapping;var f:PackedFloat32Array=off.previous_pose
		for i in [1,2,4,5,13,14,15,17,18,19]:
			var child:int=map.CHILD[i]
			var actual:Vector3=(recovery._q(f,i)*(map.anchors[child]-map.own[i])).normalized()
			var source:Vector3=map.native(map.skeleton.global_basis*(map.current[child].origin-map.current[i].origin)).normalized()
			errors[i]=maxf(float(errors.get(i,0)),rad_to_deg(actual.angle_to(source)))
	if ticks==180:
		print("ALS_RIG_DIRECTION_ERRORS_DEGREES ",errors)
		for i in [13,14,15,17,18,19]:assert(float(errors[i])<.1,"arm directions differ from source")
		get_tree().quit()
