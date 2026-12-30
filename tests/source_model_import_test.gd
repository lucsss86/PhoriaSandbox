extends SceneTree
const Source=preload("res://scripts/source_model_import.gd")
func _initialize()->void:
 var args:=OS.get_cmdline_user_args();var base:=args[0] if not args.is_empty() else "/tmp/source_fixture"
 var importer:=Source.new()
 assert(not importer.open_file(base+"/bad.gma"))
 assert(importer.open_file(base+"/fixture.gma"),importer.error)
 assert(importer.models.size()==1)
 assert(not importer.files.has("lua/autorun/ignored.lua"))
 var meta:=importer.metadata(importer.models[0])
 assert(meta.skins==2 and meta.bodygroups.size()==1)
 for skin in [0,1]:
  var result:=importer.convert(importer.models[0],[],skin)
  if result.is_empty():push_error(importer.error);quit(1);return
  var doc:=GLTFDocument.new();var state:=GLTFState.new()
  assert(doc.append_from_buffer(result.glb,"",state)==OK)
  print("SOURCE fixture skin ",skin," bytes ",result.glb.size()," warnings ",result.warnings)
  var scene:=doc.generate_scene(state)
  var meshes:=scene.find_children("*","MeshInstance3D",true,false)
  assert(meshes.size()==1)
  var mesh:MeshInstance3D=meshes[0]
  var material:StandardMaterial3D=mesh.get_active_material(0)
  assert(material.albedo_texture!=null)
  var color:=material.albedo_texture.get_image().get_pixel(0,0)
  assert(color.r>.9 if skin==0 else color.b>.9)
  assert(mesh.skin!=null and mesh.skin.get_bind_count()==1)
  scene.free()
 assert(importer.open_file(base+"/models/test.mdl"),importer.error)
 assert(not importer.convert(importer.models[0]).is_empty(),importer.error)
 print("SOURCE PASS");quit()
