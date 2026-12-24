extends SceneTree
const Intelligence=preload("res://scripts/rig_intelligence.gd")
const Arch=preload("res://scripts/rig_architectures.gd")
var records:Array=[]
func _initialize()->void:run.call_deferred()
func visit(n:Node,family:String)->void:
 if n is Skeleton3D:
  var sk:Skeleton3D=n;var profile:Dictionary=Intelligence.joint_profile(sk).mapping
  var features:Array=Intelligence.JointMapper.descriptors(sk,profile)
  var reverse:Dictionary={}
  for r in profile:reverse[profile[r]]=r
  var rows:Array=[];var tr:Transform3D=Arch.world_transform(sk)
  for i in range(sk.get_bone_count()):
   var p:Vector3=tr*sk.get_bone_global_rest(i).origin
   rows.append({"name":str(sk.get_bone_name(i)),"parent":sk.get_bone_parent(i),"position":[p.x,p.y,p.z],"role":reverse.get(i,21),"features":features[i]})
  records.append({"family":family,"bones":rows,"known":profile.size()})
 for child in n.get_children():visit(child,family)
func run()->void:
 var assets=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("RIG_ASSET_MANIFEST")))
 for item in assets:
  var doc:=GLTFDocument.new();var state:=GLTFState.new()
  if doc.append_from_buffer(FileAccess.get_file_as_bytes(item.path),"",state)!=OK:continue
  var scene=doc.generate_scene(state)
  if scene!=null:visit(scene,item.name);scene.free()
 var f=FileAccess.open(OS.get_environment("RIG_CORPUS_OUTPUT"),FileAccess.WRITE);f.store_string(JSON.stringify(records));f.close()
 print("EXTRACTED SKELETONS ",records.size());quit()
