extends "res://scripts/studio.gd"
var failures:int=0
func check(ok:bool,title:String)->void:
 print("CHECK ",title," ",ok)
 if not ok:failures+=1
func _ready()->void:
 super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
 _set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
 if is_instance_valid(frontend):frontend.root.hide()
 for old in agents.keys():selected=old;_remove_homer()
 for key in Pauly.LABELS:
  select_character_model("Pauly/"+key)
  for body in ["Average","Small","Large","Custom"]:
   var custom:=PackedFloat32Array([1.1,1.1,1.05,1.2,1.0,1.0,82,0]) if body=="Custom" else PackedFloat32Array()
   _spawn_homer(Vector3.ZERO,"Homer",body,2,custom)
   var id:int=selected
   if not agents.has(id):
    check(false,key+" "+body+" spawn");continue
   var a:Dictionary=agents[id];var model=_pauly(a.character_model)
   if body=="Average" and OS.get_environment("PAULY_PREVIEW")=="1":dump_preview(key,a)
   check(a.has("pauly_variant") and a.custom_skeleton.get_bone_count()==21,key+" "+body+" native body")
   check(a.pauly_torso.albedo_color==SpawnCatalog.COLORS[2],key+" torso color")
   var mesh:Mesh=a.custom_model_node.mesh
   var rigid:bool=true
   for s in range(mesh.get_surface_count()):
    var ar:Array=mesh.surface_get_arrays(s);var indices:PackedInt32Array=ar[Mesh.ARRAY_INDEX];var b:PackedInt32Array=ar[Mesh.ARRAY_BONES];var w:PackedFloat32Array=ar[Mesh.ARRAY_WEIGHTS]
    for i in range(0,indices.size(),3):
     var first:int=b[indices[i]*4]
     if first in [7,8,9,11,13,17]:rigid=false
     for k in range(3):
      if b[indices[i+k]*4]!=first or w[indices[i+k]*4]!=1.0:rigid=false
   check(rigid,key+" rigid no visible connectors")
   for i in 30:runtime.step();_update_homer(id)
   check(rig_idle_driver.finite_packet(runtime.part_frames(id)),key+" finite")
   if body=="Average":
    var f:PackedFloat32Array=runtime.part_frames(id)
    check(runtime.sever(id,16,Vector3(f[112],f[114],-f[113]),Vector3.ZERO)>=0 and runtime.is_severed(id,16),key+" native dismember")
    _update_homer(id);check(a.custom_model_node.mesh==mesh,key+" no cut mesh rebuild")
   selected=id;_remove_homer()
  # Store measured native fit profiles for the built-in model.
  var model=_pauly("Pauly/"+key)
  if OS.get_environment("PAULY_BAKE_PROFILES")=="1":
   var out:=FileAccess.open(Pauly.DIR+key+".json",FileAccess.WRITE)
   out.store_string(JSON.stringify(model.profile))
 print("PAULY RESULT ",failures," failures");get_tree().quit(0 if failures==0 else 1)

func dump_preview(key:String,a:Dictionary)->void:
 var mi:MeshInstance3D=a.custom_model_node;var sk:Skeleton3D=a.custom_skeleton
 sk.force_update_all_bone_transforms()
 var out:Array=[]
 for si in range(mi.mesh.get_surface_count()):
  var ar:Array=mi.mesh.surface_get_arrays(si);var vertices:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=ar[Mesh.ARRAY_NORMAL];var bone:PackedInt32Array=ar[Mesh.ARRAY_BONES];var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV];var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
  var ps:Array=[];var ns:Array=[];var us:Array=[]
  for i in range(vertices.size()):
   var b:int=bone[i*4]
   var tr:Transform3D=sk.get_bone_global_pose(b)*mi.skin.get_bind_pose(b)
   var p:Vector3=tr*vertices[i];var n:Vector3=(tr.basis.inverse().transposed()*normals[i]).normalized()
   ps.append([p.x,p.y,p.z]);ns.append([n.x,n.y,n.z]);us.append([uv[i].x,uv[i].y])
  out.append({"v":ps,"n":ns,"uv":us,"i":Array(ix)})
 var f:=FileAccess.open("/tmp/pauly_bake/"+key+"_preview.json",FileAccess.WRITE);f.store_string(JSON.stringify(out))
