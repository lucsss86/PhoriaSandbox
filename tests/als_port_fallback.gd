extends "res://scripts/studio.gd"
var ticks:=0
var hero:=-1
var before:=0
var legacy_before:=0
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Empty");_set_session(5);hero=sandbox.hero;sandbox.ai_enabled=false;auto_recovery=false;running=true
	if is_instance_valid(frontend):frontend.root.hide()
func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if hero<0:return
	ticks+=1
	var off=offboard_sandbox
	if ticks==45:
		assert(off.player_port.samples>20 and off.legacy_movement_steps==0)
		off.set_als_enabled(false);before=off.player_port.samples;legacy_before=off.legacy_movement_steps;stick=Vector2(0,1)
	if ticks>45 and ticks<100:
		assert(off.player_port.samples==before and not off.player_port.active)
		assert(off.player_port.driver.collision_mask==0 and off.player_port.driver._collider.disabled)
	if ticks==100:
		assert(off.legacy_movement_steps>legacy_before)
		off.set_als_enabled(true);before=off.player_port.samples;legacy_before=off.legacy_movement_steps
	if ticks==160:
		assert(off.player_port.samples>before and off.legacy_movement_steps==legacy_before)
		print("ALS_PORT_FALLBACK_RESULT original_steps=",off.legacy_movement_steps," source_samples=",off.player_port.samples)
		get_tree().quit()
