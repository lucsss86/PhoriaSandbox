extends RefCounted
## Screen-size independent local-axis handles. Shared by mouse and touch.
const AXES: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
const COLORS: Array[Color] = [Color("ff616e"), Color("73df85"), Color("70adff")]
const STEPS: int = 48
var tool: String = "Move"
var active: int = -1
var origin := Vector3.ZERO
var basis := Basis.IDENTITY
var size: float = 0.25
var start_mouse := Vector2.ZERO
var start_value: float = 0.0
var start_rotation := Quaternion.IDENTITY
var previous_angle: float = 0.0
var angle: float = 0.0
var guides: Array = []
var draw_origin:=Vector3.ZERO

func refresh(cam: Camera3D, at: Vector3, q: Quaternion) -> void:
	if active < 0:
		origin = at
		basis = Basis(q)
	draw_origin=at if tool=="Move" else origin
	var depth: float = maxf(0.05, (origin - cam.position).dot(-cam.global_basis.z))
	var screen_height: float = maxf(1.0, cam.get_viewport().get_visible_rect().size.y)
	var height: float = cam.size if cam.projection == Camera3D.PROJECTION_ORTHOGONAL else 2.0 * depth * tan(deg_to_rad(cam.fov) * 0.5)
	if active<0:size = maxf(0.025, height * 76.0 / screen_height)
	guides.clear()
	if cam.is_position_behind(draw_origin):return
	for i in range(3):
		var axis: Vector3 = basis * AXES[i]
		var points := PackedVector2Array()
		if tool == "Rotate":
			var a: Vector3 = basis * AXES[(i + 1) % 3]
			var b: Vector3 = axis.cross(a).normalized()
			for j in range(STEPS + 1):
				var t: float = TAU * float(j) / STEPS
				points.append(cam.unproject_position(draw_origin + (a * cos(t) + b * sin(t)) * size))
		else:
			points.append(cam.unproject_position(draw_origin))
			points.append(cam.unproject_position(draw_origin + axis * size))
		guides.append(points)

func draw(canvas: Control, font: Font) -> void:
	for i in range(guides.size()):
		var points: PackedVector2Array = guides[i]
		var color: Color = COLORS[i].lightened(0.3) if i == active else COLORS[i]
		canvas.draw_polyline(points, Color(0.04, 0.05, 0.08, 0.86), 5.0, true)
		canvas.draw_polyline(points, color, 2.5, true)
		if tool == "Rotate":continue
		var end: Vector2 = points[1]
		var dir: Vector2 = (end - points[0]).normalized()
		if dir.length_squared() < 0.1:continue
		if tool == "Resize":
			canvas.draw_rect(Rect2(end - Vector2(5,5), Vector2(10,10)), color)
		else:
			canvas.draw_colored_polygon(PackedVector2Array([end + dir * 4, end - dir * 10 + dir.orthogonal() * 6, end - dir * 10 - dir.orthogonal() * 6]), color)
		canvas.draw_string(font, end + dir * 11 + Vector2(0,4), ["X","Y","Z"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)

func hit(pos: Vector2) -> int:
	var best: float = 12.0
	var found: int = -1
	for i in range(guides.size()):
		var points: PackedVector2Array = guides[i]
		if tool != "Rotate":
			var length: float = points[0].distance_to(points[1])
			if length < 9.0:continue
			# Leave the centre free for the existing part-selection handle.
			var start: Vector2 = points[0].lerp(points[1], 0.24)
			var d: float = pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, start, points[1]))
			if d < best:best = d;found = i
		else:
			for j in range(points.size()-1):
				var d: float = pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, points[j], points[j+1]))
				if d < best:best = d;found = i
	return found

func _ring_angle(cam: Camera3D, pos: Vector2) -> float:
	var axis: Vector3 = basis * AXES[active]
	var a: Vector3 = basis * AXES[(active+1)%3]
	var b: Vector3 = axis.cross(a).normalized()
	var ray: Vector3 = cam.project_ray_normal(pos)
	var from: Vector3 = cam.project_ray_origin(pos)
	var den: float = axis.dot(ray)
	if absf(den) > 0.12:
		var t: float = axis.dot(origin-from)/den
		var v: Vector3 = from + ray*t - origin
		if v.length_squared() > 0.000001:return atan2(v.dot(b),v.dot(a))
	return NAN

func begin(cam: Camera3D, pos: Vector2, axis: int, value: float, rotation: Quaternion) -> void:
	active = axis
	start_mouse = pos
	start_value = value
	start_rotation = rotation
	angle = 0.0
	previous_angle = _ring_angle(cam,pos) if tool == "Rotate" else 0.0

func linear_delta(cam: Camera3D, pos: Vector2) -> float:
	var a: Vector2 = cam.unproject_position(origin)
	var d: Vector2 = cam.unproject_position(origin+basis*AXES[active]*size)-a
	return (pos-start_mouse).dot(d)/maxf(d.length_squared(), 1.0)*size

func rotate_delta(cam: Camera3D, pos: Vector2, old: Vector2) -> Quaternion:
	var now: float = _ring_angle(cam,pos)
	if is_finite(now) and is_finite(previous_angle):
		angle += wrapf(now-previous_angle,-PI,PI)
	else:
		# Edge-on ring: drag along its on-screen tangent instead of jumping.
		var centre: Vector2 = cam.unproject_position(origin)
		var radial: Vector2 = old-centre
		var tangent: Vector2 = radial.orthogonal().normalized()
		if tangent.length_squared()<0.1:tangent=Vector2.RIGHT
		var facing: float = (basis*AXES[active]).dot(cam.global_basis.z)
		angle += (pos-old).dot(tangent)/76.0*(1.0 if facing >= 0 else -1.0)
	previous_angle = now
	return (start_rotation*Quaternion(AXES[active],angle)).normalized()

func finish() -> void:
	active = -1
