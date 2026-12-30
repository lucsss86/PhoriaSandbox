extends SceneTree
const V=preload("res://scripts/camera_visibility.gd")
func _initialize():
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	cam.far=180.0
	call_deferred("check",cam)
func box(p:Vector3)->AABB:return AABB(p-Vector3.ONE*.5,Vector3.ONE)
func check(cam:Camera3D):
	var planes:=cam.get_frustum()
	assert(V.intersects(planes,box(Vector3(0,0,-5))))
	assert(not V.intersects(planes,box(Vector3(0,0,5))))
	assert(not V.intersects(planes,box(Vector3(50,0,-5))))
	assert(V.intersects(planes,box(Vector3(0,0,-120))))
	assert(not V.intersects(planes,box(Vector3(0,0,-200))))
	cam.position=Vector3(0,60,0)
	cam.look_at(Vector3.ZERO,Vector3.FORWARD)
	assert(V.intersects(cam.get_frustum(),box(Vector3.ZERO)))
	cam.look_at(Vector3(0,60,-10),Vector3.UP)
	assert(not V.intersects(cam.get_frustum(),box(Vector3.ZERO)))
	print("7 camera-frustum checks passed: front, behind, edge, distance, far plane, flight, turn")
	cam.queue_free();quit()
