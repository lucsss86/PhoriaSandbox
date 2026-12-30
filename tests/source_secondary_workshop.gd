extends Node
const Source=preload("res://scripts/source_model_import.gd")
const Mods=preload("res://scripts/creator_mods.gd")
const Secondary=preload("res://scripts/rig_secondary_motion.gd")
var failures:=0
func check(ok:bool,label:String)->void:
 if not ok:failures+=1
 print("SECONDARY ", "PASS " if ok else "FAIL ",label)
func _ready()->void:
 var mods=Mods.new()
 for path in OS.get_cmdline_user_args():
  var bytes:PackedByteArray
  if path.ends_with(".zip"):
   var s:=Source.new()
   if not s.open_file(path):check(false,s.error);continue
   var model:=""
   for p in s.models:
    if p.ends_with("/spice.mdl") or p.ends_with("/jane_pm.mdl"):model=p
   if model.is_empty():check(false,"model missing");continue
   var result:=s.convert(model)
   if result.is_empty():check(false,s.error);continue
   print("SOURCE ",model," warnings=",result.warnings);bytes=result.glb
  else:bytes=FileAccess.get_file_as_bytes(path)
  var data:Dictionary=mods.load_model(bytes,"character")
  if data.is_empty():check(false,mods.error);continue
  var fitted:=Mods.Intelligence.fit(data,Mods.default_bones(data.bounds,data.hints))
  var desc:Array=data.get("secondary",[])
  print("WORKSHOP ",path.get_file()," ",data.mapping_report," secondary=",desc.size()," vertices=",fitted.vertices)
  check(data.mapping_report.size()>0 and data.mapping_report[0].ready,"core mapping")
  check(desc.size()>0,"extra bones preserved")
  if desc.is_empty():continue
  var d={"rig_intelligence":1,"rig_mapping_version":8}
  var mesh:=mods.make_mesh(data,fitted.bones,d,true)
  var verts:=0;var bad:=0
  for surf in mesh.get_surface_count():
   var a:=mesh.surface_get_arrays(surf);var ids:PackedInt32Array=a[Mesh.ARRAY_BONES];var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
   for j in a[Mesh.ARRAY_VERTEX].size():
    var sum:=0.;var dynamic:=false
    for k in 4:
     var at:int=j*4+k;sum+=w[at];dynamic=dynamic or (w[at]>0. and ids[at]>=21)
     if ids[at]<0 or ids[at]>=21+desc.size() or not is_finite(w[at]):bad+=1
    if dynamic:verts+=1
    if absf(sum-1.)>.001:bad+=1
  check(verts>0,"secondary-weighted vertices="+str(verts));check(bad==0,"normalized valid weights")
  var sk:=Skeleton3D.new();add_child(sk)
  var mi:=MeshInstance3D.new();add_child(mi);mi.mesh=mesh;mi.skeleton=mi.get_path_to(sk);mi.skin=Skin.new()
  for b in 21:
   var p:=Mods.v(fitted.bones[b]);sk.add_bone("Core_"+str(b));sk.set_bone_rest(b,Transform3D(Basis.IDENTITY,p));sk.set_bone_pose_position(b,p);mi.skin.add_bind(b,Transform3D(Basis.IDENTITY,-p))
  var state:=Secondary.attach(sk,mi,desc)
  check(not state.is_empty() and mi.skin.get_bind_count()==21+desc.size(),"skin bind extension")
  var max_angle:=0.
  for frame in 120:
   if frame<20:sk.position.x=sin(frame*.2)*.25
   Secondary.tick(sk,state,1./60.)
   for j in desc.size():
    var pose:=sk.get_bone_pose(21+j)
    if not pose.is_finite():bad+=1
    max_angle=maxf(max_angle,pose.basis.get_rotation_quaternion().get_angle())
  check(bad==0,"120 finite spring steps");check(max_angle>.005,"spring motion="+str(max_angle))
  sk.queue_free();mi.queue_free()
 print("SECONDARY FAILURES ",failures);get_tree().quit(mini(failures,1))
