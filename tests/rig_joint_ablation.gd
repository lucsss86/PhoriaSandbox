extends SceneTree
const I=preload("res://scripts/rig_intelligence.gd")
var results:Array=[]
func _initialize()->void:run.call_deferred()
func visit(node:Node,name:String)->void:
 if node is Skeleton3D:
  var sk:Skeleton3D=node;var full:Dictionary=I.joint_profile(sk).mapping
  for role in full:
   var known:Dictionary=full.duplicate();known.erase(role)
   var target:int=full[role];var original:String=sk.get_bone_name(target)
   sk.set_bone_name(target,"joint_hidden_"+str(target))
   var result:=I.JointMapper.resolve(sk,known)
   results.append({"model":name,"role":role,"expected":target,"actual":result.mapping.get(role,-1),"inferred":result.inferred})
   sk.set_bone_name(target,original)
 for c in node.get_children():visit(c,name)
func run()->void:
 var assets=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("RIG_ASSET_MANIFEST")))
 for item in assets:
  var doc:=GLTFDocument.new();var state:=GLTFState.new()
  if doc.append_from_buffer(FileAccess.get_file_as_bytes(item.path),"",state)!=OK:continue
  var scene=doc.generate_scene(state)
  if scene!=null:visit(scene,item.name);scene.free()
 var correct:int=0;var wrong:Array=[];var skipped:int=0
 for r in results:
  if r.actual<0:skipped+=1
  elif r.actual==r.expected:correct+=1
  else:wrong.append(r)
 print("ABLATION ",JSON.stringify({"cases":results.size(),"correct":correct,"abstained":skipped,"wrong":wrong}))
 var f=FileAccess.open(OS.get_environment("RIG_REPORT"),FileAccess.WRITE);f.store_string(JSON.stringify(results,"  "));f.close();quit(0 if wrong.is_empty() else 1)
