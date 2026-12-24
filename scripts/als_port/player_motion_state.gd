extends RefCounted
var clips: Dictionary = {}
var velocity:= Vector3.ZERO
var yaw:= 0.0
var speed:= 0.0
var phase:= 0.0
var air_time:= 0.0
var mode:= "Stand"
var jump_clip:= "JNB_STAND_0_TO_BIG_GRND_0"
func horizontal(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
func duration(name: String) -> float:
	var c: Dictionary = clips.get(name, {})
	return maxf(0.001, float(c.get("frames", 2) - 1) / float(c.get("fps", 60)))
func begin_air(moving: bool) -> void:
	mode = "Air"; air_time = 0.0
	var desired: String = "JNB_RUN_FWD_0_TO_BIG_FWD_25" if moving else "JNB_STAND_0_TO_BIG_GRND_0"
	jump_clip = desired if clips.has(desired) else "JNB_STAND_0_TO_BIG_GRND_0"
func begin_land() -> void:
	mode = "Land"; velocity.y = 0.0
func find_ledge(q: Callable, feet: Vector3, d: Vector3, low_vault: bool = false) -> Dictionary:
	var wall: Dictionary = {}
	for height in [1.15, 0.65, 1.65]:
		var chest: Vector3 = feet + Vector3.UP * float(height)
		var candidate: Dictionary = q.call(chest, chest + d * 2.6, 0.0)
		if not candidate.is_empty() and absf(candidate.normal.y) <= 0.2 and candidate.normal.dot(d) <= -0.65:
			wall = candidate; break
	if wall.is_empty(): return {}
	var f: Vector3 = - horizontal(wall.normal).normalized(); var side:= Vector3.UP.cross(f); var probe: Vector3 = wall.position + f * 0.12
	var top: Dictionary = q.call(Vector3(probe.x, feet.y + 2.75, probe.z), Vector3(probe.x, feet.y + 0.35, probe.z), 0.0)
	if top.is_empty() or top.normal.y < 0.95: return {}
	var anchor:= Vector3(wall.position.x, top.position.y + 0.025, wall.position.z) + f * 0.055
	var landing:= Vector3(wall.position.x, top.position.y + 0.015, wall.position.z) + f * 0.62
	var palms: Array [Vector3] = []
	for sign_value in [1, -1]:
		var p: Vector3 = wall.position + f * 0.08 + side * 0.3 * sign_value; p.y = top.position.y
		var hit: Dictionary = q.call(p + Vector3.UP * 0.15, p - Vector3.UP * 0.15, 0.0)
		if hit.is_empty() or hit.normal.y < 0.95 or absf(hit.position.y - top.position.y) > 0.06: return {}
		palms.append(hit.position + hit.normal * 0.005)
	var l: Dictionary = {"anchor": anchor, "landing": landing, "forward": f, "palms": palms}
	if not clear_ledge(q, l): return {}
	var outside: Vector3 = anchor - f * 0.32
	var bottom: Vector3 = outside - Vector3.UP * 1.25
	if low_vault: bottom.y = maxf(bottom.y, feet.y + 0.23)
	if not q.call(bottom, outside + Vector3.UP * 0.55, 0.2).is_empty(): return {}
	return l
func clear_ledge(q: Callable, l: Dictionary) -> bool:
	var forward: Vector3 = l.forward; var side: Vector3 = Vector3.UP.cross(forward)
	for offset in [Vector3.ZERO, side * 0.25, - side * 0.25, forward * 0.25, - forward * 0.25]:
		var p: Vector3 = l.landing + offset; var g: Dictionary = q.call(p + Vector3.UP * 0.15, p - Vector3.UP * 0.15, 0.0)
		if g.is_empty() or absf(g.position.y - l.landing.y) > 0.06 or g.normal.y < 0.95: return false
		if not q.call(p + Vector3.UP * 0.35, p + Vector3.UP * 1.55, 0.25).is_empty(): return false
	return q.call(l.anchor + Vector3.UP * 0.65 - forward * 0.32, l.landing + Vector3.UP * 0.65, 0.22).is_empty()
