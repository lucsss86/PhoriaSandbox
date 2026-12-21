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
	if not require(s._studio_receiver_style.shader==preload("res://assets/showcase/studio_geometry_grade.gdshader"),"Only geometry receives SSAO"):return
	if not require(not s._spatial_style.shader.code.contains("studio_receiver_ao.gdshaderinc"),"Character overlay must not receive SSAO"):return
	if not require(is_equal_approx(float(s._studio_grid_ao.get_shader_parameter("studio_ao_radius")),0.20),"Short SSAO radius"):return
	if not require(is_equal_approx(float(s._studio_grid_ao.get_shader_parameter("studio_ao_max_darkness")),0.17),"Subtle SSAO cap"):return
	if not require(bool(s.graphics_value("ssao")) and not bool(s.graphics_value("shadows")) and not bool(s.graphics_value("contact")),"SSAO enabled, legacy shadows disabled"):return
	if not require(is_equal_approx(float(s._studio_grid_ao.get_shader_parameter("studio_ao_strength")),1.95),"Approved strength"):return
	var env:=Environment.new();var key:=DirectionalLight3D.new();var fill:=DirectionalLight3D.new();h.add_child(key);h.add_child(fill)
	s.lighting(env,key,fill,plain)
	if not require(not env.ssao_enabled,"Unrestricted SSAO stays disabled"):return
	s.values.ssao=false;s._refresh_spatial(h)
	if not require(not bool(s.graphics_value("ssao")),"Studio honors persisted SSAO setting"):return
	if not require(h.floor_visual.material_overlay==null and s._studio_receiver_style==null and s._studio_grid_ao==null,"Toggle off removes all depth-reading materials"):return
	if not require(geom.material_overlay==s._spatial_style and body.material_overlay==s._spatial_style,"Toggle off keeps grading without AO"):return
	s.values.ssao=true;s._refresh_spatial(h)
	if not require(geom.material_overlay==s._studio_receiver_style and h.floor_visual.material_overlay==s._studio_grid_ao,"Toggle on restores receiver-only AO"):return
	var vp:=SubViewport.new();vp.own_world_3d=true;h.add_child(vp)
	var hero=preload("res://scripts/menu_homer.gd").new();vp.add_child(hero)
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/homer-gta1040.json"))
	hero.setup(s,null,data.build)
	if not require(hero.floor_node.material_overlay==hero.studio_ao_material,"Menu AO enabled"):return
	if not require(is_equal_approx(float(hero.studio_ao_material.get_shader_parameter("studio_ao_radius")),0.20),"Menu matches approved radius"):return
	s.values.ssao=false;hero.refresh()
	if not require(hero.floor_node.material_overlay==null and hero.parts[0].material_overlay==hero.studio_body_material,"Menu toggle off preserves body gradient"):return
	s.values.ssao=true;hero.refresh()
	if not require(hero.floor_node.material_overlay==hero.studio_ao_material,"Menu toggle on restores AO"):return
	s.select_style(0);s._refresh_spatial(h)
	if not require(body.material_overlay==null and geom.material_overlay==null and h.floor_visual.material_overlay==null,"Other styles must not retain AO"):return
	print("STUDIO_RECEIVER_AO_PASS")
	h.queue_free();get_tree().quit(0)
