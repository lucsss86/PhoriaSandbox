extends RefCounted
# Procedural wearable prototype. Native actor nodes provide attachment frames.
const ITEMS = {
	"Santa hat": [12, "hat", Color.RED],
	"Elf hat": [12, "hat", Color.GREEN],
	"Beanie": [12, "cap", Color.DARK_BLUE],
	"Top hat": [12, "cap", Color.BLACK],
	"Helmet": [12, "cap", Color.GRAY],
	"Christmas sweater": [10, "cloth", Color.DARK_GREEN],
	"T-shirt": [10, "cloth", Color.WHITE],
	"Hoodie": [10, "cloth", Color.DARK_BLUE],
	"Jacket": [10, "cloth", Color.BROWN],
	"Scarf": [11, "cloth", Color.RED],
	"Backpack": [10, "pack", Color.BROWN],
	"Party hat": [12, "hat", Color.HOT_PINK],
	"Wizard hat": [12, "hat", Color.PURPLE],
	"Clown hat": [12, "hat", Color.YELLOW],
	"Winter coat": [10, "cloth", Color.DARK_RED],
	"Santa coat": [10, "cloth", Color.RED],
	"Elf tunic": [10, "cloth", Color.GREEN],
	"Denim jacket": [10, "cloth", Color.STEEL_BLUE],
	"Suit jacket": [10, "cloth", Color.BLACK],
	"Bow tie": [11, "pack", Color.RED],
	"Bucket hat": [12, "cap", Color.BEIGE]
}
var host
var worn: Array[Dictionary] = []
func _init(studio):
	host = studio
func build(panel: VBoxContainer) -> void:
	host._info(panel, "Select a character, then equip an accessory.")
	for title in ITEMS:
		host._button(panel, title, equip.bind(title))
	host._button(panel, "Remove accessories", remove_selected)
func equip(title: String) -> void:
	var id: int = host.selected
	if not host.agents.has(id): return
	var spec: Array = ITEMS[title]
	var anchor: Node3D = host.agents[id].nodes[spec[0]]
	var actor: Dictionary = host.agents[id]
	var part: Dictionary = actor.rig[spec[0]]
	var radius: float = maxf(0.025, float(part.get("radius", 0.12)))
	var half: float = maxf(0.0, float(part.get("half", 0.0)))
	var bounds := AABB(Vector3(-radius,-radius,-radius-half),Vector3(radius*2.0,radius*2.0,(radius+half)*2.0))
	if part.has("boxed"):
		var h: Array = part["boxed"]
		if h.size() >= 3:
			var extent := Vector3(float(h[0]),float(h[1]),float(h[2]))
			bounds = AABB(-extent,extent*2.0)
	if actor.get("modern_moving_hulls",false) and anchor is MeshInstance3D:
		var skin := anchor as MeshInstance3D
		if skin.mesh != null: bounds = skin.mesh.get_aabb()
	var center := bounds.get_center()
	var size := bounds.size
	var clearance := 0.012
	var visual := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.12 if spec[1] == "hat" else 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 32
	visual.mesh = mesh
	var height: float = size.z + clearance*2.0
	if spec[1] in ["hat","cap"]: height = size.z * (0.8 if spec[1] == "hat" else 0.4)
	visual.scale = Vector3(size.x*0.5+clearance,height,size.y*0.5+clearance)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = spec[2]
	mat.roughness = 0.95
	visual.material_override = mat
	anchor.add_child(visual)
	visual.rotation.x = PI / 2.0
	visual.position = center
	if spec[1] in ["hat", "cap"]: visual.position.z = bounds.end.z + height*0.5 - clearance
	worn.append({"id":id, "node":visual, "last":visual.global_position, "velocity":Vector3.ZERO, "damage":0.0, "age":0.0, "kind":spec[1]})
func tick(delta: float) -> void:
	if delta <= 0.0: return
	for i in range(worn.size()-1, -1, -1):
		var item: Dictionary = worn[i]
		var node: MeshInstance3D = item.node
		if not is_instance_valid(node):
			worn.remove_at(i)
			continue
		var velocity: Vector3 = (node.global_position - Vector3(item.last)) / delta
		var acceleration: float = velocity.distance_to(item.velocity) / delta
		item.age += delta
		item.last = node.global_position
		item.velocity = velocity
		if item.age > 0.25 and item.kind in ["hat", "cap"] and acceleration > 160.0:
			detach(i)
func damage(id: int, part: int, amount: float) -> void:
	for i in range(worn.size()-1, -1, -1):
		var item: Dictionary = worn[i]
		if item.id != id or not is_instance_valid(item.node): continue
		if host.agents[id].nodes[part] != item.node.get_parent(): continue
		item.damage += maxf(amount, 0.0)
		if item.damage >= 40.0: detach(i)
		elif item.kind == "cloth":
			var material: StandardMaterial3D = item.node.material_override
			material.albedo_color = material.albedo_color.darkened(0.08)
func detach(index: int) -> void:
	var item: Dictionary = worn[index]
	var visual: MeshInstance3D = item.node
	var pose: Transform3D = visual.global_transform
	var body := RigidBody3D.new()
	body.mass = 0.15
	host.add_child(body)
	body.global_transform = pose.orthonormalized()
	visual.reparent(body, true)
	var shape := CollisionShape3D.new()
	var hull := visual.mesh.create_convex_shape()
	var points := hull.points
	for j in range(points.size()): points[j] *= visual.scale
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	body.linear_velocity = Vector3(item.velocity).limit_length(12.0)
	worn.remove_at(index)
func remove_selected() -> void:
	for i in range(worn.size()-1, -1, -1):
		if worn[i].id == host.selected:
			if is_instance_valid(worn[i].node): worn[i].node.queue_free()
			worn.remove_at(i)
