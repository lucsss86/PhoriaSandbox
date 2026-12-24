extends Node3D
## Original Delirium GUN_MODELS geometry, local forward = -Z.
const MODELS={
	"revolver":[[[[0.039,0.045,0.19],[0,0.024,-0.015],0],[[0.065,0.067,0.07],[0,0.016,0.038],0],[[0.033,0.095,0.050],[0,-0.038,0.045],-0.25]],0.11],
	"pistol":[[[[0.03,0.035,0.19],[0,0.02,-0.015],0],[[0.028,0.11,0.045],[0,-0.045,0.045],-0.25],[[0.006,0.025,0.04],[0,-0.01,-0.01],0]],0.11],
	"deagle":[[[[0.035,0.045,0.27],[0,0.025,-0.04],0],[[0.032,0.12,0.05],[0,-0.05,0.05],-0.2],[[0.006,0.03,0.045],[0,-0.01,-0.015],0]],0.175],
	"smg":[[[[0.045,0.06,0.36],[0,0.02,-0.08],0],[[0.02,0.02,0.10],[0,0.02,-0.31],0],[[0.05,0.05,0.14],[0,0.005,-0.2],0],[[0.025,0.14,0.035],[0,-0.08,-0.06],0.25],[[0.03,0.10,0.04],[0,-0.05,0.06],-0.25],[[0.02,0.05,0.18],[0,0,0.19],0]],0.36],
	"ak47":[[[[0.05,0.07,0.42],[0,0.02,-0.05],0],[[0.02,0.02,0.3],[0,0.035,-0.4],0],[[0.05,0.05,0.2],[0,0.01,-0.3],0],[[0.03,0.2,0.05],[0,-0.1,-0.12],0.4],[[0.03,0.1,0.04],[0,-0.05,0.08],-0.3],[[0.04,0.08,0.26],[0,-0.01,0.3],0.1]],0.55],
	"sniper":[[[[0.05,0.07,0.45],[0,0,0],0],[[0.022,0.022,0.6],[0,0.01,-0.52],0],[[0.04,0.04,0.3],[0,0.08,-0.02],0],[[0.03,0.08,0.06],[0,-0.06,-0.05],0],[[0.045,0.12,0.3],[0,-0.03,0.35],0.15]],0.82],
	"shotgun":[[[[0.03,0.03,0.75],[0,0.03,-0.32],0],[[0.045,0.04,0.2],[0,-0.005,-0.42],0],[[0.05,0.07,0.2],[0,0.01,0.04],0],[[0.045,0.1,0.32],[0,-0.04,0.3],0.2]],0.7],
	"rpg":[[[[0.09,0.09,1],[0,0.03,-0.1],0],[[0.12,0.12,0.22],[0,0.03,-0.7],0],[[0.03,0.1,0.04],[0,-0.05,0.05],-0.2],[[0.03,0.09,0.04],[0,-0.04,-0.18],0],[[0.02,0.06,0.04],[0,0.1,-0.25],0]],0.82],
	"grenade":[[[[0.06,0.07,0.06],[0,0,-0.03],0],[[0.015,0.03,0.015],[0,0.045,-0.03],0]],0.06],
	"molotov":[[[[0.075,0.075,0.17],[0,0,-0.1],0],[[0.03,0.03,0.09],[0,0,-0.22],0],[[0.02,0.02,0.05],[0,0,-0.28],0]],0.3],
	"bat":[[[[0.035,0.035,0.3],[0,0,-0.15],0],[[0.06,0.06,0.51],[0,0,-0.555],0]],0.81],
	"knife":[[[[0.025,0.03,0.11],[0,0,-0.055],0],[[0.004,0.03,0.22],[0,0,-0.22],0]],0.33],
	"taser":[[[[0.035,0.045,0.15],[0,0.02,-0.01],0],[[0.028,0.1,0.045],[0,-0.045,0.045],-0.25]],0.1],
	"baton":[[[[0.035,0.035,0.25],[0,0,-0.125],0],[[0.04,0.04,0.4],[0,0,-0.45],0],[[0.008,0.008,0.05],[0.012,0,-0.675],0],[[0.008,0.008,0.05],[-0.012,0,-0.675],0]],0.7],
	"flamethrower":[[[[0.13,0.13,0.28],[0,0,-0.68],0],[[0.155,0.155,0.04],[0,0,-0.83],0],[[0.04,0.04,0.72],[0,0,-0.2],0],[[0.12,0.12,0.26],[0,-0.12,-0.02],0],[[0.09,0.09,0.2],[0,-0.12,-0.25],0],[[0.105,0.105,0.03],[0,-0.12,-0.36],0],[[0.016,0.22,0.016],[0,-0.11,-0.44],0],[[0.016,0.016,0.5],[0,-0.22,-0.68],0],[[0.035,0.035,0.07],[0,-0.2,-0.94],0.4],[[0.06,0.08,0.17],[0,0,0.23],0],[[0.035,0.12,0.05],[0,-0.08,0.27],-0.35],[[0.01,0.06,0.08],[0,-0.05,0.19],0],[[0.016,0.24,0.016],[0,-0.17,0.33],0.3]],0.85]
}
var model: String=""
var muzzle_distance:=0.11
var aim:=Vector3.ZERO
var placed:=false
func _v(a:Array)->Vector3:
	return Vector3(a[0],a[1],a[2])
static func resolve_model(name:String)->String:
	name=name.to_lower().trim_prefix("weapon_")
	var aliases:Dictionary={"mp5":"smg","sniperrifle":"sniper","rlauncher":"rpg","baseballbat":"bat","rifle":"ak47","micro_uzi":"smg","m4":"ak47","baretta":"shotgun","m40a1":"sniper","fthrower":"flamethrower"}
	name=aliases.get(name,name)
	if not MODELS.has(name):name="pistol"
	return name
static func grip_points(name:String)->Array:
	if name in ["physgun","toolgun"]:return [Vector3(0,-0.05,0.035),Vector3(0,-0.035,-0.18)]
	match resolve_model(name):
		"pistol","deagle","taser":return [Vector3(0,-0.045,0.045),Vector3(-0.036,-0.045,0.015)]
		"ak47":return [Vector3(0,-0.05,0.08),Vector3(0,-0.055,-0.16)]
		"smg":return [Vector3(0,-0.05,0.06),Vector3(0,-0.065,-0.17)]
		"sniper":return [Vector3(0,-0.06,-0.05),Vector3(0,-0.055,-0.20)]
		"shotgun":return [Vector3(0,-0.025,0.04),Vector3(0,-0.005,-0.23)]
		"rpg":return [Vector3(0,-0.05,0.05),Vector3(0,-0.04,-0.18)]
		_:return [Vector3(0,-0.045,0.045),Vector3(0,-0.05,-0.12)]
static func aim_basis(direction:Vector3)->Basis:
	return Basis.looking_at(direction.normalized(),Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP))>0.98 else Vector3.UP)
static func grip_transform(name:String,hand:Vector3,direction:Vector3)->Transform3D:
	var basis:=aim_basis(direction)
	var grip:Vector3=grip_points(name)[0]
	return Transform3D(basis,hand-basis*grip)
static func model_muzzle_distance(name:String)->float:
	if name=="toolgun":return 0.30
	return float(MODELS[resolve_model(name)][1])
func set_model(name:String)->void:
	name=resolve_model(name)
	if name==model:return
	model=name
	for child in get_children():remove_child(child);child.queue_free()
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(0.20,0.20,0.20,1.0);mat.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED;mat.shading_mode=BaseMaterial3D.SHADING_MODE_PER_PIXEL;mat.roughness=1.0;mat.metallic=0.0;mat.metallic_specular=0.0;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var data:Array=MODELS[name];muzzle_distance=float(data[1])
	for part in data[0]:
		var node:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=_v(part[0]);node.mesh=box;node.material_override=mat;add_child(node);node.position=_v(part[1]);node.rotation.x=float(part[2])
func aim_from(origin:Vector3,dir:Vector3,point:Vector3,dt:float,fixed:bool)->void:
	if not fixed or not placed:global_position=origin+dir*clampf(origin.distance_to(point)-1.2,0.15,3.0)
	aim=point
	var want:Vector3=(aim-global_position).normalized()
	if want.length_squared()<0.01:return
	var old:Vector3=-global_basis.z
	var toward:Vector3=want if not placed else old.lerp(want,1.0-exp(-14.0*dt)).normalized()
	if absf(toward.dot(Vector3.UP))>0.99:look_at(global_position+toward,Vector3.RIGHT)
	else:look_at(global_position+toward,Vector3.UP)
	placed=true
func muzzle()->Vector3:
	return global_position-global_basis.z*muzzle_distance
