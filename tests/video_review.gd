extends SceneTree
func _initialize()->void:
	var w=preload("res://scripts/compatible_video_writer.gd").new()
	if not w.begin("user://review-test.mp4",Vector2i(320,180),24):print(w.error);quit(1);return
	var frame:=Image.create(320,180,false,Image.FORMAT_RGB8)
	for i in 24:
		frame.fill(Color.from_hsv(i/24.0,.75,.85))
		if not w.frame(frame):print(w.error);quit(1);return
	var ok:bool=w.finish()
	print("VIDEO ",ok," ",w.error," ",ProjectSettings.globalize_path(w.path))
	quit(0 if ok else 1)
