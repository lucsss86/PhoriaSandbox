extends Node3D
class Host extends Node3D:
	var target:=Vector3.ZERO
	var cam:Camera3D
	var floor_visual:MeshInstance3D
	var static_boxes:Array=[]
	var props:Array=[]
	var agents:Dictionary={}
func _ready()->void:
	call_deferred("run")
func require(ok:bool,message:String)->bool:
	if not ok:push_error(message);get_tree().quit(1)
	return ok
func mesh(parent:Node3D, material:Material)->MeshInstance3D:
	var m:=MeshInstance3D.new();m.mesh=BoxMesh.new();m.material_override=material;parent.add_child(m);return m
func run()->void:
	var h:=Host.new();add_child(h)
	var s=preload("res://scripts/presentation_settings.gd").new(false);s.select_style(3)
	var plain:=StandardMaterial3D.new()
	var floor:=ShaderMaterial.new();floor.shader=preload("res://assets/showcase/playroom_grid.gdshader")
	h.floor_visual=mesh(h,floor)
	var actor:=Node3D.new();actor.name="Fred_Test";h.add_child(actor)
	var body:=mesh(actor,plain);body.set_meta("flow_actor",1)
	var block:=Node3D.new();h.add_child(block);block.position=Vector3(1,0.5,0)
	var geom:=mesh(block,plain)
	h.static_boxes.append({"node":block,"half":Vector3.ONE*0.5})
	h.agents[1]={"nodes":[body],"rig":[{"radius":0.1,"half":0.2}]}
	s._refresh_spatial(h)
	if not require(body.material_overlay==s._spatial_style,"Body must use non-receiver style"):return
	if not require(geom.material_overlay==s._studio_receiver_style,"Geometry must receive AO"):return
	if not require(h.floor_visual.material_overlay==s._studio_grid_ao,"Grid must receive AO"):return
	s.tick_studio_ao(h,1.0)
	if not require(s._studio_ao.count==2,"Both actor and box must cast AO"):return
	if not require(not bool(s.graphics_value("ssao")) and not bool(s.graphics_value("shadows")) and not bool(s.graphics_value("contact")),"Legacy shadows must be disabled"):return
	s.select_style(0);s._refresh_spatial(h)
	if not require(body.material_overlay==null and geom.material_overlay==null and h.floor_visual.material_overlay==null,"Other styles must not retain AO"):return
	print("STUDIO_RECEIVER_AO_PASS")
	h.queue_free();get_tree().quit(0)
