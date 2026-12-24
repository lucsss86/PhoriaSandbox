extends SceneTree
## Run with godot --headless --path . --script tests/creator_smoke.gd
func _initialize()->void:
	var animator_script:Script=load("res://scripts/animator.gd")
	var maker_script:Script=load("res://scripts/map_maker.gd")
	var writer_script:Script=load("res://scripts/mp4_writer.gd")
	if animator_script==null or maker_script==null or writer_script==null:
		push_error("Creator smoke FAILED: load");quit(1);return
	var animator=animator_script.new(null);animator.length=10.0
	var block:Dictionary={"t":2.0,"end":6.0,"kind":"physics"}
	animator.tracks={"a":{"keys":[block,{"t":4.0,"kind":"pose","parts":[16]}]}}
	if animator._active_range("a",4.0).is_empty() or not animator._active_range("a",6.0).is_empty():
		push_error("Creator smoke FAILED: range");quit(1);return
	animator.resize_range("a",block,1,8.5)
	if not is_equal_approx(animator._range_end("a",block),8.5):push_error("Creator smoke FAILED: resize");quit(1);return
	var maker=maker_script.new(null)
	var row:Dictionary={"position":[1,2,3],"rotation":[0,30,0],"size":[1,2,3],"motion":{"a":{"position":[1,2,3],"rotation":[0,30,0]},"waypoints":[[1,0,2],[4,0,5]]}}
	if not maker._valid_row(row) or maker._decode(row).origin!=Vector3(1,2,3):push_error("Creator smoke FAILED: map");quit(1);return
	var writer=writer_script.new()
	var path:String="user://creator-smoke.mp4"
	if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not writer.begin(path,Vector2i(96,64),30):push_error("Creator smoke FAILED: writer start");quit(1);return
	for i in range(30):
		var image:=Image.create(96,64,false,Image.FORMAT_RGB8);image.fill(Color(float(i)/30.0,0.5,0.2))
		if not writer.frame(image):writer.abort();push_error("Creator smoke FAILED: frame");quit(1);return
	if not writer.finish() or not FileAccess.file_exists(path):push_error("Creator smoke FAILED: MP4 finish");quit(1);return
	print("Creator smoke passed: ",ProjectSettings.globalize_path(path));quit()
