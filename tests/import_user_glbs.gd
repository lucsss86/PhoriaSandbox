extends Node
const Mods=preload("res://scripts/creator_mods.gd")
func _ready()->void:
 var mods=Mods.new()
 var failures:=0
 for path in OS.get_cmdline_user_args():
  var data:Dictionary=mods.load_model(FileAccess.get_file_as_bytes(path),"character")
  if data.is_empty():
   print("FAIL ",path," ",mods.error);failures+=1;continue
  var fitted:Dictionary=Mods.Intelligence.fit(data,Mods.default_bones(data.bounds,data.hints))
  print("MODEL ",path.get_file()," vertices=",fitted.vertices," bounds=",data.bounds," named=",fitted.named," review=",fitted.review," surface=",data.surface_anatomy," mapping=",data.mapping_report)
  for key in data.hints:
   if str(key).begins_with("rigx_"):print(key," ",data.hints[key])
  if not data.mapping_report.is_empty():
   if not data.mapping_report[0].ready:failures+=1
   for id in [7,8,9,10,11]:
    if Mods.v(fitted.bones[id]).y<=Mods.v(fitted.bones[id-1 if id>7 else 0]).y:failures+=1
  var mesh=mods.make_mesh(data,fitted.bones,{"rig_intelligence":1,"rig_mapping_version":8})
  for s in mesh.get_surface_count():
   var a=mesh.surface_get_arrays(s)
   var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS];var ids:PackedInt32Array=a[Mesh.ARRAY_BONES]
   for v in a[Mesh.ARRAY_VERTEX].size():
    var sum:=0.0
    for k in 4:
     var at:int=v*4+k
     if ids[at]<0 or ids[at]>=21 or not is_finite(w[at]) or w[at]<0:failures+=1
     sum+=w[at]
    if absf(sum-1.0)>.001:failures+=1
    if data.surface_anatomy and Mods.Intelligence.Surface.material_role(data.surfaces[s])==12 and (ids[v*4]!=12 or w[v*4]<.999):failures+=1
 print("FAILURES ",failures);get_tree().quit(mini(1,failures))
