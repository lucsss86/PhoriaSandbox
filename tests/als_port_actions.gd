extends "res://scripts/studio.gd"
var ticks:=0
var hero:=-1
var channel_seen:=false
var full_seen:=false
var punch_seen:=false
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
	if ticks==40:off.request_gesture("GESTURE_CHANNEL_B_GSTR_WAVE_LEFT")
	if not off.emotes.gesture_base.is_empty() and off.emotes.gesture_time>0.0:channel_seen=true
	if ticks==115:off.cancel_gesture()
	if ticks==150:off.request_gesture("GESTURE_AIRGUITAR")
	if off.player_port.actions.full_body:full_seen=true
	if ticks==230:off.cancel_gesture();stick=Vector2(0,1)
	if ticks==260:sandbox.player_attack(false)
	if not off.gta_strike.is_empty():punch_seen=true
	if ticks==350:
		assert(channel_seen,"gesture channel was lost")
		assert(full_seen,"full-body gesture was lost")
		assert(punch_seen,"moving punch was lost")
		assert(off.player_port.samples>300 and off.legacy_movement_steps==0)
		print("ALS_PORT_ACTIONS_RESULT channel=",channel_seen," full_gesture=",full_seen," moving_punch=",punch_seen," source_samples=",off.player_port.samples)
		get_tree().quit()
