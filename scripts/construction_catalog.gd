extends RefCounted
## Shared dimensions, finite masses and compound collision layouts.
const FURNITURE=["Chair","Table","Desk","Bench","Sofa","Bed","Cabinet","Bookshelf"]
const STRUCTURE=["Map block","Wall","Floor","Ceiling","Pillar","Stairs","Doorway","Window wall"]
const DIMS={
	"Block":Vector3(0.65,0.65,0.65),"Heavy block":Vector3(1.0,0.8,0.8),
	"Map block":Vector3.ONE,"Wall":Vector3(4,2.8,0.20),"Floor":Vector3(4,0.20,4),"Ceiling":Vector3(4,0.20,4),"Pillar":Vector3(0.45,2.8,0.45),"Stairs":Vector3(1.2,1.2,2.4),"Doorway":Vector3(2.4,2.8,0.20),"Window wall":Vector3(3,2.8,0.20),
	"Chair":Vector3(0.55,0.95,0.55),"Table":Vector3(1.4,0.78,0.85),"Desk":Vector3(1.35,0.8,0.65),"Bench":Vector3(1.5,0.48,0.48),"Sofa":Vector3(1.8,0.85,0.82),"Bed":Vector3(1.5,0.65,2.05),"Cabinet":Vector3(0.9,1.5,0.48),"Bookshelf":Vector3(0.9,1.65,0.34)}
const MASSES={"Block":12.0,"Heavy block":120.0,"Chair":8.0,"Table":24.0,"Desk":30.0,"Bench":16.0,"Sofa":38.0,"Bed":36.0,"Cabinet":34.0,"Bookshelf":27.0}
static func is_dynamic(kind:String)->bool:return MASSES.has(kind)
static func is_structure(kind:String)->bool:return kind in STRUCTURE
static func dimensions(kind:String)->Vector3:return DIMS.get(kind,Vector3.ONE)
static func mass_for(kind:String,dims:Vector3)->float:
	var base:Vector3=dimensions(kind)
	var scale_value:float=(dims.x*dims.y*dims.z)/maxf(0.001,base.x*base.y*base.z)
	return clampf(float(MASSES.get(kind,12.0))*scale_value,0.5,240.0)
static func sections(kind:String,dims:Vector3)->Array:
	# Unit-box fractions and offsets, scaled once for visuals and both collision engines.
	var specs:Array=[]
	match kind:
		"Stairs":
			for i in range(6):
				var h:float=float(i+1)/6.0
				specs.append([Vector3(1,h,1.0/6.0),Vector3(0,-0.5+h*0.5,-0.5+(float(i)+0.5)/6.0)])
		"Doorway":
			specs=[[Vector3(0.23,1,1),Vector3(-0.385,0,0)],[Vector3(0.23,1,1),Vector3(0.385,0,0)],[Vector3(0.54,0.22,1),Vector3(0,0.39,0)]]
		"Window wall":
			specs=[[Vector3(0.22,1,1),Vector3(-0.39,0,0)],[Vector3(0.22,1,1),Vector3(0.39,0,0)],[Vector3(0.56,0.32,1),Vector3(0,-0.34,0)],[Vector3(0.56,0.22,1),Vector3(0,0.39,0)]]
		"Chair","Table","Desk","Bench":
			var top:float=0.0 if kind=="Chair" else 0.44
			var thickness:float=0.12
			specs.append([Vector3(1,thickness,1),Vector3(0,top,0)])
			var h:float=top-thickness*0.5+0.5
			for x in [-0.40,0.40]:
				for z in [-0.40,0.40]:specs.append([Vector3(0.12,h,0.12),Vector3(x,-0.5+h*0.5,z)])
			if kind=="Chair":specs.append([Vector3(1,0.44,0.12),Vector3(0,0.28,0.44)])
		"Sofa":
			specs=[[Vector3(1,0.42,1),Vector3(0,-0.29,0)],[Vector3(1,0.58,0.23),Vector3(0,0.21,0.385)],[Vector3(0.15,0.28,0.77),Vector3(-0.425,0.06,-0.115)],[Vector3(0.15,0.28,0.77),Vector3(0.425,0.06,-0.115)]]
		"Bed":
			specs=[[Vector3(1,0.60,1),Vector3(0,-0.20,0)],[Vector3(1,0.40,0.10),Vector3(0,0.30,0.45)],[Vector3(0.85,0.25,0.72),Vector3(0,0.225,-0.06)]]
		"Bookshelf":
			specs=[[Vector3(0.10,1,1),Vector3(-0.45,0,0)],[Vector3(0.10,1,1),Vector3(0.45,0,0)],[Vector3(0.8,1,0.10),Vector3(0,0,0.45)]]
			for y in [-0.45,-0.15,0.15,0.45]:specs.append([Vector3(0.8,0.09,0.9),Vector3(0,y,-0.05)])
		_:specs=[[Vector3.ONE,Vector3.ZERO]]
	var out:Array=[]
	for spec in specs:out.append([Vector3(spec[0])*dims,Vector3(spec[1])*dims])
	return out
static func count_for(kind:String)->int:
	return sections(kind,Vector3.ONE).size() if kind in FURNITURE or is_structure(kind) else (4 if kind=="Traffic cone" else 5 if kind in ["Taxi","Police cruiser","Civic sedan","Utility wagon"] else 1)
static func rebuild(body:RigidBody3D,kind:String,dims:Vector3,material:Material)->void:
	for child in body.get_children():
		if child is CollisionShape3D or (child is MeshInstance3D and not child.is_in_group("showcase_contact_ao")):
			body.remove_child(child);child.queue_free()
	var specs:Array=sections(kind,dims)
	for spec in specs:
		var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=spec[0];col.shape=box;col.position=spec[1];body.add_child(col)
		var visual:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=spec[0];visual.mesh=mesh;visual.position=spec[1];visual.material_override=material;body.add_child(visual)
	body.set_meta("construction_parts",specs);body.set_meta("half",dims*0.5)
static func anchored(body:RigidBody3D)->bool:return bool(body.get_meta("map_geometry",false))
