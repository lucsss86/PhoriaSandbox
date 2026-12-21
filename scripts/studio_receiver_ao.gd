extends RefCounted
## Visual-only bounded analytic AO. No physics queries, native calls or screen passes.
const LIMIT := 32
const MOBILE_LIMIT := 20
const RANGE := 18.0
var centers := PackedVector4Array()
var extents := PackedVector4Array()
var count := 0
var clock := 1.0

func _capsule(items:Array, node:MeshInstance3D, rig:Dictionary, focus:Vector3)->void:
	if not is_instance_valid(node) or not node.is_inside_tree():return
	var p:=node.global_position
	var r:=maxf(float(rig.get("radius",0.08)),0.015)
	var half:=maxf(float(rig.get("half",0.0)),0.0)
	var box:Variant=rig.get("boxed")
	if box is Array and box.size()==3:
		r=maxf(float(box[0]),float(box[2]))
		half=maxf(float(box[1])-r,0.0)
	var axis:=node.global_basis.y.normalized()*half
	var distance:=p.distance_squared_to(focus)
	if distance>RANGE*RANGE:return
	items.append([distance*0.78,Vector4(p.x,p.y,p.z,r),Vector4(axis.x,axis.y,axis.z,0.0)])

func _box(items:Array, node:Node3D, half:Vector3, focus:Vector3)->void:
	if not is_instance_valid(node) or not node.is_visible_in_tree():return
	if half.length_squared()<0.0001:return
	# Non-axis-aligned boxes are not represented by a false encompassing AABB.
	# Their surfaces still receive AO from nearby valid occluders.
	var basis:=node.global_basis.orthonormalized()
	if maxf(absf(basis.x.x),maxf(absf(basis.x.y),absf(basis.x.z)))<0.999 or maxf(absf(basis.y.x),maxf(absf(basis.y.y),absf(basis.y.z)))<0.999 or maxf(absf(basis.z.x),maxf(absf(basis.z.y),absf(basis.z.z)))<0.999:return
	var e:=basis.x.abs()*half.x+basis.y.abs()*half.y+basis.z.abs()*half.z
	var p:=node.global_position
	var nearest:Vector3=(focus-p).abs()-e
	var d:=nearest.max(Vector3.ZERO).length_squared()
	if d>RANGE*RANGE:return
	items.append([d,Vector4(p.x,p.y,p.z,-1.0),Vector4(e.x,e.y,e.z,0.0)])

func _pack(items:Array,materials:Array, mobile:bool)->void:
	items.sort_custom(func(a,b):return a[0]<b[0])
	count=mini(items.size(),MOBILE_LIMIT if mobile else LIMIT)
	centers.resize(LIMIT);extents.resize(LIMIT)
	for i in range(LIMIT):
		centers[i]=items[i][1] if i<count else Vector4.ZERO
		extents[i]=items[i][2] if i<count else Vector4.ZERO
	for mat:ShaderMaterial in materials:
		if mat==null:continue
		mat.set_shader_parameter("studio_ao_centers",centers)
		mat.set_shader_parameter("studio_ao_extents",extents)
		mat.set_shader_parameter("studio_ao_count",count)

func update(host,delta:float,materials:Array,mobile:bool)->void:
	clock+=delta
	if clock<(0.12 if mobile else 0.055):return
	clock=0.0
	var focus:Vector3=host.target
	if is_instance_valid(host.cam):focus=host.cam.global_position.lerp(host.target,0.65)
	var items:Array=[]
	for id in host.agents:
		var actor:Dictionary=host.agents[id]
		var nodes:Array=actor.get("nodes",[])
		var rig:Array=actor.get("rig",[])
		for i in [3,6,2,5,0,9,10,12,15,16,19,20]:
			if i<nodes.size() and i<rig.size():_capsule(items,nodes[i],rig[i],focus)
	for row in host.static_boxes:
		if row.has("native_triangles"):continue
		_box(items,row.get("node"),row.get("half",Vector3.ZERO),focus)
	for prop in host.props:
		if is_instance_valid(prop) and prop.has_meta("half"):
			_box(items,prop,prop.get_meta("half"),focus)
	_pack(items,materials,mobile)

func update_menu(parts:Array,rig:Array,material:ShaderMaterial)->void:
	var items:Array=[]
	for i in [3,6,2,5,0,9,10,12,15,16,19,20]:
		if i<parts.size() and i<rig.size():_capsule(items,parts[i],rig[i],Vector3.ZERO)
	_pack(items,[material],true)
