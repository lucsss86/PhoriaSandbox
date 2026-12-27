extends RefCounted
# Procedural wearable prototype. Native actor nodes provide attachment frames.
const ITEMS = {
	"Loose pants":[0,"pants",Color("33456c")],
	"Sneakers":[3,"shoe",Color("23428c")],
	"Santa hat": [12, "hat", Color.RED],
	"Traffic cone": [12, "hat", Color("#ff650d")],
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
# Lathed profiles in actor-local coordinates. The rings store height,
# half-width, half-depth and optional depth offset.
var patterns:Dictionary={}
func _pattern(rings:Array,folds:float)->ArrayMesh:
	var key:=str(rings,folds)
	if patterns.has(key):return patterns[key]
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES:=24
	for j in rings.size():
		var r:Array=rings[j]
		for i in SIDES:
			var t:=float(i)*TAU/SIDES
			var wave:=1.0+folds*sin(t*6.0+j*.47)*sin(PI*j/(rings.size()-1))
			st.add_vertex(Vector3(cos(t)*r[1]*wave,r[0],sin(t)*r[2]*wave+(float(r[3]) if r.size()>3 else 0.0)))
			if j==0:continue
			var a:=(j-1)*SIDES+i
			var b:=(j-1)*SIDES+(i+1)%SIDES
			for index in [a,b,a+SIDES,b,b+SIDES,a+SIDES]:st.add_index(index)
	st.generate_normals()
	var mesh:=st.commit();patterns[key]=mesh;return mesh

func _piece(parent:Node3D,rings:Array,color:Color,folds:float=0)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=_pattern(rings,folds)
	var mat:=StandardMaterial3D.new();mat.albedo_color=color;mat.roughness=.86
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	n.material_override=mat;parent.add_child(n);return n

func _trim(n:Node3D,at:Vector3,dims:Vector3,color:Color)->void:
	var m:=BoxMesh.new();m.size=dims
	var trim:=MeshInstance3D.new();trim.mesh=m;trim.position=at
	var mat:=StandardMaterial3D.new();mat.albedo_color=color;trim.material_override=mat;n.add_child(trim)

func equip(title:String)->void:
	var id:int=host.selected
	if not host.agents.has(id) or not ITEMS.has(title):return
	var actor:Dictionary=host.agents[id]
	var spec:Array=ITEMS[title]
	var color:Color=spec[2]
	var parts:Array=[spec[0]]
	var group:String=spec[1]
	if title=="Scarf":group="scarf"
	if group in ["hat","cap"]:group="headwear"
	if group=="cloth" and title!="Scarf":
		parts=[7,8,9,10,13,17,14,18]
		if title!="T-shirt":parts.append_array([15,19])
	if group=="pants":parts=[0,1,2,4,5]
	if group=="shoe":parts=[3,6]
	for j in range(worn.size()-1,-1,-1):
		if worn[j].id==id and worn[j].group==group:
			if is_instance_valid(worn[j].node):worn[j].node.queue_free()
			worn.remove_at(j)
	for i in parts:
		var parent:MeshInstance3D=actor.nodes[i]
		var box:=parent.mesh.get_aabb()
		var h:=box.size*.5
		var n:MeshInstance3D
		var rotation:=Basis.IDENTITY
		var white:=Color("f5f0e7")
		if group=="headwear":
			var crown:Array=[[.35,1.06,1.05],[.47,1.09,1.08],[.55,1.04,1.05],[.91,.96,.97],[1.18,.67,.68],[1.31,.3,.31],[1.33,0,0]]
			match title:
				"Traffic cone":crown=[[.06,1.12,1.12],[.06,1.7,1.7],[.18,1.7,1.7],[.18,1.22,1.22],[.30,1.20,1.20],[2.9,.26,.26],[2.95,.20,.20],[2.95,0,0]]
				"Top hat":crown=[[.42,1.55,1.48],[.5,1.56,1.49],[.52,1,1],[1.58,1.07,1.07],[1.64,1.02,1.02],[1.65,0,0]]
				"Bucket hat":crown=[[.25,1.44,1.42],[.32,1.46,1.44],[.68,1.05,1.04],[1.21,.93,.92],[1.26,.86,.85],[1.27,0,0]]
				"Helmet":crown=[[.12,1.12,1.14],[.3,1.19,1.23],[.45,1.13,1.15],[.9,1,1.01],[1.21,.64,.65],[1.34,0,0]]
				"Santa hat","Elf hat":crown=[[.36,1.1,1.09],[.72,1,1],[1.23,.81,.78,.12],[1.62,.49,.44,.54],[1.65,.27,.26,1.02],[1.29,.05,.06,1.43]]
				"Wizard hat","Party hat","Clown hat":
					var brim:=1.65 if title=="Wizard hat" else 1.07
					crown=[[.39,brim,brim],[.47,brim,brim],[.49,1.04,1.04],[1.1,.74,.74],[2.4 if title=="Wizard hat" else 1.95,.01,.01]]
			n=_piece(parent,crown,color)
			_piece(n,[[.39,1.09,1.09],[.43,1.14,1.14],[.61,1.13,1.13],[.66,1.05,1.05]],white if spec[1]=="hat" else color.lightened(.18))
			if title=="Traffic cone":
				_piece(n,[[.92,1.0,1.0],[1.43,.82,.82]],white)
			if title in ["Santa hat","Elf hat","Beanie","Clown hat"]:
				var pom:=_piece(n,[[-.23,0,0],[-.15,.2,.2],[0,.26,.26],[.15,.2,.2],[.23,0,0]],white)
				pom.position=Vector3(0,1.31,1.42) if title in ["Santa hat","Elf hat"] else Vector3.UP*(1.95 if title=="Clown hat" else 1.36)
		elif group=="shoe":
			n=_piece(parent,[[-1,1.14,1.07],[-.58,1.16,1.1],[.48,1.13,1.05],[.82,1.09,1.05,.02],[1.4,1.02,.71,.28],[1.5,.83,.55,.34]],color)
			_piece(n,[[-1.12,1.09,1.06],[-1.04,1.2,1.12],[-.55,1.2,1.12],[-.49,1.15,1.08]],white)
			for j in 4:_trim(n,Vector3(0,.95+j*.13,-.94+j*.14),Vector3(1.34,.105,.067),white)
		elif group=="pants" and i!=0:
			n=_piece(parent,[[-1,1.09,1.09],[-.95,1.22,1.21],[-.76,1.31,1.3],[-.57,1.23,1.24],[.2,1.26,1.26],[.84,1.17,1.18],[1,1.1,1.11]],color,.045)
		elif i in [14,15,18,19]:
			var cuff:float=-.02 if title=="T-shirt" else -.96
			n=_piece(parent,[[cuff,1.25,1.25],[cuff+.075,1.27,1.27],[.45,1.22,1.22],[.78,1.16,1.16],[1,.72,.72],[1.04,0,0]],color,.025)
		elif group=="pack":
			n=_piece(parent,[[-.9,.65,.39],[-.76,.8,.47],[.68,.78,.46],[.9,.61,.4],[.94,0,0]],color)
			_trim(n,Vector3(0,-.29,.41),Vector3(1.22,.62,.26),color.darkened(.18))
		else:
			if i in [0,7,8,9,10,13,17]:
				rotation=Basis(Vector3.BACK,-PI*.5);h=Vector3(h.y,h.x,h.z)
			var width:=1.18 if i in [7,8,9] else 1.09
			n=_piece(parent,[[-1.06,width,1.13],[-.91,width+.015,1.17],[.24,width,1.16],[.83,width,1.11],[1.02,.95,1.03],[1.05,.53,.59]],color,.021)
			if i==10:_piece(n,[[.96,.58,.65],[1.1,.54,.61],[1.12,.47,.55]],color.darkened(.14))
		n.transform=Transform3D(rotation.scaled_local(h),box.get_center())
		if i in [7,8,9,10,13,17]:n.scale*=Vector3(1.075,1.0,1.18)
		if i==0:n.scale*=Vector3(1.02,.86,1.01);n.position.x-=h.x*.13
		if i==7:
			_piece(n,[[ -1.38,1.42,1.43],[-1.29,1.44,1.46],[-1.19,1.41,1.43],[-.54,1.32,1.34],[.12,1.14,1.14]],color,.012)
		if group=="shoe":n.scale*=Vector3(1.06,1.14,1.12)
		if i in [14,18]:n.scale*=Vector3(1.04,1.10,1.05)
		if title=="Bow tie":
			n.scale*=Vector3(1.25,.45,.55);n.position.z-=h.z*1.18
		elif group=="pack":n.position.z+=h.z*1.2
		worn.append({"id":id,"group":group,"node":n,"last":n.global_position,"velocity":Vector3.ZERO,"damage":0.0,"age":0.0,"kind":spec[1]})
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
	var bounds:=visual.mesh.get_aabb()
	var box:=BoxShape3D.new();box.size=bounds.size*visual.scale.abs()
	shape.shape=box;shape.position=bounds.get_center()*visual.scale
	body.add_child(shape)
	body.linear_velocity = Vector3(item.velocity).limit_length(12.0)
	worn.remove_at(index)
func remove_selected() -> void:
	for i in range(worn.size()-1, -1, -1):
		if worn[i].id == host.selected:
			if is_instance_valid(worn[i].node): worn[i].node.queue_free()
			worn.remove_at(i)
