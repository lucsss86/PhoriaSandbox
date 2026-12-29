extends Node3D
const VM=preload("res://scripts/camera_viewmodel.gd")
const Weapon=preload("res://scripts/floating_weapon.gd")
var arms:Dictionary={}
var motion=VM.new()
func setup(player)->void:
	for i in [14,15,16,18,19,20]:
		var src:MeshInstance3D=player.fred.nodes[i]
		var copy:=MeshInstance3D.new();copy.mesh=src.mesh;copy.material_override=src.material_override;copy.layers=VM.VIEW_LAYER;copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(copy);arms[i]=copy
func tick(player,tool,item:String,yaw:float,pitch:float,dt:float,show_view:bool)->void:
	visible=show_view and item!="Physgun"
	if not visible:return
	var f:PackedFloat32Array=player.fred.frames_world()
	var armed:bool=item!="Unarmed"
	var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var mapping:Transform3D=VM.projection(f,armed,basis,1.0)
	transform=motion.motion(Vector2(yaw,pitch),dt,Vector2(player.velocity.x,player.velocity.z).length(),armed,1.0)
	for i in arms:arms[i].transform=mapping*VM.part(f,i)
	if armed:
		var grip:Vector3=Weapon.grip_points(player.weapon_name)[0] if item=="Gun" else Vector3(0,-.135,.08)
		var hand:Vector3=arms[20].position
		tool.transform=transform*Transform3D(Basis.IDENTITY,hand-grip+Vector3(0,0,tool.recoil*.035))
