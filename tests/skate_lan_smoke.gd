extends SceneTree
# Run with Godot 4.4: godot --headless --path . --script tests/skate_lan_smoke.gd
func _initialize()->void:
	var lan=load("res://scripts/lan_server.gd").new()
	var body:=PackedFloat32Array()
	for i in range(21):body.append_array(PackedFloat32Array([1,2,3,0,0,0,1]))
	var frame:Dictionary={"sequence":1,"tick":123,"body":body,"board":PackedFloat32Array(),"state":"Skating","trick":"","bail":false}
	assert(lan._valid_skate_frame(frame))
	var t:Transform3D=lan._skate_transform(body,0,true)
	assert(t.origin.is_equal_approx(Vector3(1,3,-2)))
	var invalid:Dictionary=frame.duplicate(true);invalid["sequence"]=0
	assert(not lan._valid_skate_frame(invalid))
	invalid=frame.duplicate(true);invalid["body"][0]=INF
	assert(not lan._valid_skate_frame(invalid))
	invalid=frame.duplicate(true);invalid["board"]=PackedFloat32Array([0,0,0])
	assert(not lan._valid_skate_frame(invalid))
	var reported:Dictionary=frame.duplicate(true)
	reported["report"]={"total":500,"best":200,"hom":0,"injury":PackedInt32Array()}
	assert(lan._valid_skate_frame(reported))
	reported["report"]["best"]=501
	assert(not lan._valid_skate_frame(reported))
	lan.free();print("Skate LAN packet and coordinate smoke checks passed");quit()
