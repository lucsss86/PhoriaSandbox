extends RefCounted
## Conservative camera-frustum test. Negative plane distance is inside.
static func intersects(planes:Array[Plane],bounds:AABB)->bool:
	var center:=bounds.get_center()
	var half:=bounds.size*0.5
	for plane in planes:
		var r:=plane.normal.abs().dot(half)
		if plane.distance_to(center)>r:return false
	return true
