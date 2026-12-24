extends RefCounted
## Small smoke-like body-hit clouds, with deterministic expansion and alpha fade.
const SHADER=preload("res://assets/showcase/blood_mist.gdshader")
const CAPACITY:=12
const LIFETIME:=0.52
var host:Node3D
var slots:Array[Dictionary]=[]
var mesh:QuadMesh
var cursor:int=0
func _init(root:Node3D)->void:
 host=root;mesh=QuadMesh.new();mesh.size=Vector2.ONE
 for i in range(CAPACITY):
  var material:=ShaderMaterial.new();material.shader=SHADER
  var node:=MeshInstance3D.new();node.mesh=mesh;node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.hide();host.add_child(node)
  slots.append({"node":node,"material":material,"time":LIFETIME,"origin":Vector3.ZERO,"velocity":Vector3.ZERO,"size":0.34})
func emit(at:Vector3,normal:Vector3)->void:
 var slot:Dictionary=slots[cursor];cursor=(cursor+1)%CAPACITY
 var n:Vector3=normal.normalized() if normal.length_squared()>0.001 else Vector3.UP
 slot.time=0.0;slot.origin=at+n*0.055;slot.velocity=n*0.10+Vector3.UP*0.08;slot.size=randf_range(0.31,0.39)
 slot.node.global_position=slot.origin;slot.node.scale=Vector3.ONE*float(slot.size)*0.70
 slot.material.set_shader_parameter("age",0.0);slot.material.set_shader_parameter("seed",randf());slot.node.show()
func tick(dt:float)->void:
 for slot in slots:
  if not slot.node.visible:continue
  slot.time=float(slot.time)+dt
  var age:float=clampf(float(slot.time)/LIFETIME,0.0,1.0)
  if age>=1.0:slot.node.hide();continue
  slot.node.global_position=Vector3(slot.origin)+Vector3(slot.velocity)*float(slot.time)
  slot.node.scale=Vector3.ONE*float(slot.size)*lerpf(0.70,1.35,smoothstep(0.0,1.0,age))
  slot.material.set_shader_parameter("age",age)
func clear()->void:
 for slot in slots:slot.time=LIFETIME;slot.node.hide()
