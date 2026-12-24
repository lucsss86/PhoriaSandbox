extends SceneTree
# Run with Godot 4.4 ARM64: --headless --path . --script res://scripts/sandbox_smoke.gd
func _initialize()->void:
	if not ClassDB.class_exists("DeliriumRuntime"):
		printerr("Native extension not available");quit(1);return
	var runtime=ClassDB.instantiate("DeliriumRuntime")
	if not runtime.initialize_assets(FileAccess.get_file_as_string("res://assets/homer-original.json"),"","",""):
		printerr(runtime.last_error());quit(2);return
	var id:int=runtime.spawn(Vector3(0,0.07,0),0.0)
	if id<0:quit(3);return
	var data=JSON.parse_string(preload("res://scripts/lossless_asset.gd").text("res://assets/animations/clips.json"))
	for clip in ["front","back"]:
		var raw:=PackedFloat32Array(data[clip]["frames"].back())
		var state:=PackedFloat32Array()
		for i in range(21):
			var j:=i*7
			state.append_array(PackedFloat32Array([raw[j],raw[j+1],raw[j+2]+1.03,raw[j+3],raw[j+4],raw[j+5],raw[j+6],0,0,0,0,0,0]))
		if runtime.animated(id,1)<0 or runtime.animation_pose(id,state)<0 or runtime.handoff(id,state)<0:
			printerr("Handoff failed ",clip," ",runtime.last_error());quit(4);return
		for n in range(120):
			if runtime.step()<0:printerr(runtime.last_error());quit(5);return
		if runtime.part_frames(id).size()!=147:quit(6);return
		print(clip," balance=",runtime.is_balancing(id)," fallen=",runtime.is_fallen(id)," com=",runtime.center(id))
	runtime.remove(id);quit()
