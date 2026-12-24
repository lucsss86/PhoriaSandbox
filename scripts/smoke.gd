extends SceneTree
# Native smoke test; run only after building the host-platform GDExtension.
func _initialize() -> void:
	if not ClassDB.class_exists("DeliriumRuntime"):
		printerr("Native Delirium extension did not load")
		quit(1)
		return
	var engine = ClassDB.instantiate("DeliriumRuntime")
	if not engine.initialize():
		printerr(engine.last_error())
		quit(2)
		return
	var id: int = engine.spawn(Vector3(0,0.07,0),0.0)
	if id < 0 or engine.behavior_count() <= 0:
		printerr("Spawn/catalog failed")
		quit(3)
		return
	for frame in range(240):
		if frame == 90:
			engine.impulse(id,10,Vector3(0,1.4,0),Vector3(12,0,0))
		if engine.step() < 0 or engine.part_frames(id).size() != 147:
			printerr("Native step failed at ",frame,": ",engine.last_error())
			quit(4)
			return
	print("Native Delirium smoke test: 240 ticks, 21 parts, behavior catalog, impulse")
	quit(0)
