extends SceneTree
const Bank=preload("res://scripts/offboard_pose_bank.gd")
func _initialize()->void:
	var bank=Bank.new()
	if not bank.ready():
		push_error("Pose bank failed to initialize");quit(1);return
	var raw:PackedFloat32Array=FileAccess.get_file_as_bytes("res://assets/offboard/human_poses.f32").to_float32_array()
	for at in range(0,raw.size(),Bank.CHUNK_FLOATS):
		var block:PackedFloat32Array=bank._read_block(at)
		var expected:PackedFloat32Array=raw.slice(at,mini(at+Bank.CHUNK_FLOATS,raw.size()))
		if block!=expected:
			push_error("Pose block mismatch at %d"%at);quit(1);return
	if bank.frame_cache.size()>Bank.CACHE_CHUNKS:
		push_error("Cache exceeded its limit");quit(1);return
	for clip in bank.clips:
		var c:Dictionary=bank.clips[clip]
		var samples:Array[float]=[0.0,0.5/float(c.fps),float(int(c.frames)-1)/float(c.fps)]
		for t in samples:
			if bank.sample_raw(clip,t,false).size()!=25:
				push_error("Invalid sample: "+str(clip));quit(1);return
	print("PASS: every pose block matches the original float32 data; cache bounded; all clips sampled")
	quit(0)
