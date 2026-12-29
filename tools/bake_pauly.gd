extends SceneTree
func _initialize()->void:
 var image:=Image.load_from_file("/tmp/pauly_bake/face.png")
 var texture:=ImageTexture.create_from_image(image)
 for key in ["base","action_figure","action_figure_slim","tubby","athlete","slim"]:
  var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("/tmp/pauly_bake/"+key+".json"))
  var mesh:=ArrayMesh.new()
  for part in ["head","white","torso"]:
   var p:Dictionary=data.surfaces[part]
   var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array();var bones:=PackedInt32Array();var weights:=PackedFloat32Array();var indices:=PackedInt32Array()
   var seen:Dictionary={}
   for i in range(p.v.size()):
    var k:String=str([p.v[i],p.n[i],p.uv[i],p.bone[i]])
    if not seen.has(k):
     seen[k]=vertices.size()
     vertices.append(Vector3(p.v[i][0],p.v[i][1],p.v[i][2]))
     normals.append(Vector3(p.n[i][0],p.n[i][1],p.n[i][2]))
     uv.append(Vector2(p.uv[i][0],p.uv[i][1]))
     bones.append_array(PackedInt32Array([p.bone[i],0,0,0]))
     weights.append_array(PackedFloat32Array([1,0,0,0]))
    indices.append(seen[k])
   var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
   arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_BONES]=bones;arrays[Mesh.ARRAY_WEIGHTS]=weights;arrays[Mesh.ARRAY_INDEX]=indices
   mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
   var mat:=StandardMaterial3D.new();mat.resource_name=part;mat.roughness=.8;mat.albedo_color=Color.WHITE;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
   if part=="head":mat.albedo_texture=texture
   mesh.surface_set_material(mesh.get_surface_count()-1,mat)
  var path:String="res://assets/skins/pauly/"+key
  assert(ResourceSaver.save(mesh,path+".res",ResourceSaver.FLAG_COMPRESS)==OK)
  var f:=FileAccess.open(path+".json",FileAccess.WRITE)
  f.store_string(JSON.stringify({"bones":data.bones,"joints":data.bones,"weight":77,"profiles":{}}))
 quit()
