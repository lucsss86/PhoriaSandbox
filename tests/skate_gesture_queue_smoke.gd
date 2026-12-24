extends SceneTree
const Skate=preload("res://scripts/skate_mode.gd")
func _initialize()->void:
	var skate=Skate.new(null)
	skate.queue_gesture("Gesture Up")
	skate.queue_gesture("Gesture Up")
	skate.queue_gesture("Gesture Left")
	if skate.gesture_queue!=[1,1,4]:push_error("Gesture queue lost a tap");quit(1);return
	skate._accept_gesture_step()
	if not skate.gesture_release_pending or skate.gesture_queue!=[1,4]:push_error("Accepted press did not reserve a release step");quit(1);return
	skate._accept_gesture_step()
	if skate.gesture_release_pending or skate.gesture_queue!=[1,4]:push_error("Neutral step consumed the next gesture");quit(1);return
	skate._accept_gesture_step();skate._accept_gesture_step();skate._accept_gesture_step();skate._accept_gesture_step()
	if not skate.gesture_queue.is_empty() or skate.gesture_release_pending:push_error("Gesture sequence failed to drain");quit(1);return
	print("PASS: native gesture tap queue and neutral-step sequencing")
	quit(0)
