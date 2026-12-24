extends "res://scripts/studio.gd"
var hero:=-1
var ticks:=0
var results:Dictionary={}
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(5);hero=sandbox.hero;sandbox.ai_enabled=false;auto_recovery=false;running=true
	if is_instance_valid(frontend):frontend.root.hide()
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero<0:return
	ticks+=1
	var p=offboard_sandbox.player_port
	if ticks==40:p.walk_requested=true;stick=Vector2(0,1)
	if ticks==90:results.walk=p.driver.ground_velocity.length();assert(absf(float(results.walk)-1.75)<.03)
	if ticks==100:p.walk_requested=false
	if ticks==150:results.run=p.driver.ground_velocity.length();assert(absf(float(results.run)-3.75)<.03)
	if ticks==160:sandbox.sprint=true
	if ticks==230:results.sprint=p.driver.ground_velocity.length();assert(absf(float(results.sprint)-6.5)<.05)
	if ticks==240:sandbox.sprint=false;sandbox.player_tools.crouched=true
	if ticks==300:
		results.crouch=p.driver.ground_velocity.length();assert(absf(float(results.crouch)-2.0)<.03)
		assert(offboard_sandbox.legacy_movement_steps==0)
		print("ALS_PORT_SPEEDS_RESULT ",JSON.stringify(results))
		get_tree().quit()
