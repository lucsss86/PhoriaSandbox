extends SceneTree
const Advanced=preload("res://scripts/advanced_mesh_tools.gd")
func _initialize()->void:
 var mesh:=BoxMesh.new()
 var path:="user://advanced-roundtrip.glb"
 var err:=Advanced.export_mesh(mesh,path)
 var doc:=GLTFDocument.new()
 var state:=GLTFState.new()
 var ok:=err==OK and doc.append_from_file(path,state)==OK
 print("Advanced GLB round trip: ",ok)
 quit(0 if ok else 1)
