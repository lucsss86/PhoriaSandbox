extends "res://scripts/studio.gd"
var ids:Array[int]=[]
var metrics:Dictionary={}
var ticks:int=0
var active:bool=false
var fails:int=0
func check(ok:bool,label:String)->void:
 print("CHECK ",label," ",ok);if not ok:fails+=1
func _ready()->void:
 super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
 _set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
 if is_instance_valid(frontend):frontend.root.hide()
 for old in agents.keys():selected=old;_remove_homer()
 select_character_model("Endorphin");check(selected_model=="Endorphin" and not creator_mods.entries.has("Endorphin"),"built-in selectable without any saved model")
 for body in ["Average","Small","Large","Lanky","Fat","Stocky","Custom"]:
  var custom:=PackedFloat32Array([1.1,1.3,1.15,1.2,1.1,1.05,90,0]) if body=="Custom" else PackedFloat32Array()
  _spawn_homer(Vector3(ids.size()*5,0,0),"Homer",body,0,custom)
  var id:int=selected
  if not agents.has(id) or id in ids:check(false,"spawn "+body);continue
  var a:Dictionary=agents[id];check(a.get("native_endorphin",false) and a.custom_skeleton.get_bone_count()==21,"native model "+body)
  ids.append(id);metrics[id]={"body":body,"upright":0,"finite":true,"idle":0};runtime.task(id,"balance")
 selected=-1;active=true;running=true
func _physics_process(dt:float)->void:
 super._physics_process(dt)
 if not active:return
 ticks+=1
 for id in ids:
  var f:PackedFloat32Array=runtime.part_frames(id);var m:Dictionary=metrics[id]
  if not rig_idle_driver.finite_packet(f):m.finite=false
  if not runtime.is_fallen(id):m.upright+=1
  if agents[id].player_idle_state.owned:m.idle+=1
  if ticks in [120,240,330]:runtime.impulse(id,10,Vector3(f[70],f[71],f[72]),Vector3(25,0,0) if ticks==120 else Vector3(-18,0,0) if ticks==240 else Vector3(0,20,0))
 if ticks>=420:
  active=false;running=false
  for id in ids:print("METRIC ",metrics[id]);check(metrics[id].finite,"finite "+metrics[id].body)
  call_deferred("cuts")
func cuts()->void:
 if ids.is_empty():get_tree().quit(1);return
 var id:int=ids[0];var a:Dictionary=agents[id]
 var original:Mesh=a.custom_model_node.mesh
 var f:PackedFloat32Array=runtime.part_frames(id)
 check(runtime.sever(id,16,Vector3(f[112],f[114],-f[113]),Vector3.ZERO)>=0 and runtime.is_severed(id,16),"native hand separation")
 _update_homer(id);check(a.custom_model_node.mesh!=original and a.endorphin_cut_mask!=0,"cut-aware mesh rebuilt")
 var groups:PackedInt32Array=endorphin_character.groups(a.endorphin_cut_mask)
 var valid:bool=true;var triangles:int=0
 for s in range(a.custom_model_node.mesh.get_surface_count()):
  var ar:Array=a.custom_model_node.mesh.surface_get_arrays(s);var idx:PackedInt32Array=ar[Mesh.ARRAY_INDEX];var b:PackedInt32Array=ar[Mesh.ARRAY_BONES];var w:PackedFloat32Array=ar[Mesh.ARRAY_WEIGHTS]
  for j in range(0,idx.size(),3):
   var group:int=-1;triangles+=1
   for k in range(3):
    for l in range(4):
     var at:int=idx[j+k]*4+l
     if w[at]<.0001:continue
     if group<0:group=groups[b[at]]
     elif group!=groups[b[at]]:valid=false
 check(valid and triangles>0,"every triangle confined to one native connected component")
 f=runtime.part_frames(id);check(runtime.sever(id,12,Vector3(f[84],f[86],-f[85]),Vector3.ZERO)>=0 and runtime.is_severed(id,12),"native head separation")
 _update_homer(id);check((a.endorphin_cut_mask&(1<<12))!=0,"head mesh separates too")
 var start:PackedFloat32Array=runtime.part_frames(id)
 running=true
 for i in range(30):await get_tree().physics_frame
 var after:PackedFloat32Array=runtime.part_frames(id)
 var sep_before:float=(rig_idle_driver.p(start,12)-rig_idle_driver.p(start,11)).length()
 var sep_after:float=(rig_idle_driver.p(after,12)-rig_idle_driver.p(after,11)).length()
 print("HEAD CENTER SEPARATION ",sep_before," -> ",sep_after)
 check(absf(sep_after-sep_before)>.02,"detached head physically moves relative to neck")
 check(rig_idle_driver.finite_packet(runtime.part_frames(id)),"detached native simulation remains finite")
 selected=id;_remove_homer();check(not agents.has(id),"native model teardown")
 print("NATIVE ENDORPHIN RESULT ",fails," failures");get_tree().quit(0 if fails==0 else 1)
