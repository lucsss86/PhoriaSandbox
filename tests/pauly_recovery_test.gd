extends "res://scripts/studio.gd"
var failures:int=0
func _ready()->void:
 super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
 _set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
 if is_instance_valid(frontend):frontend.root.hide()
 for old in agents.keys():selected=old;_remove_homer()
 select_character_model("Fred")
 for side in ["front","back"]:
  _spawn_homer(Vector3.ZERO,"Homer","Average")
  var id:int=selected
  var entry:PackedFloat32Array=recovery._ground_clip(recovery._rise_sample(id,side,0),.02,id)
  runtime.task(id,"stop");runtime.animated(id,1)
  recovery._apply(id,entry,entry,.016);recovery._fresh(id,entry,entry,.016)
  runtime.task(id,"relax")
  for i in 100:
   _sync_primitive_poses();runtime.step()
   if i>=30 and recovery._grounded_for_getup(id,runtime.part_frames(id)):break
  var began:bool=recovery.begin(id)
  var chosen:String=recovery.states[id].clip if began else "none"
  var status:=""
  for i in 900:
   if not recovery.rising(id):break
   var note:String=recovery.tick(id,1.0/60,false,false,PackedFloat32Array())
   if not note.is_empty():status=note
   _sync_primitive_poses();runtime.step()
   if i%120==0 and recovery.rising(id):print("RISE STATE ",side," ",i," ",recovery.states[id].align," ",recovery.states[id].t)
  var completed:bool=recovery.completed_rise.has(id)
  for i in 45:_sync_primitive_poses();runtime.step()
  var ok:bool=began and chosen==side and completed and runtime.is_balancing(id) and not runtime.is_fallen(id)
  print("CHECK ",side," -> ",chosen," ",status," ",ok)
  if not ok:failures+=1
  # Interruption must leave the same live actor and erase clip ownership.
  runtime.task(id,"stop");runtime.animated(id,1)
  recovery._apply(id,entry,entry,.016);recovery._fresh(id,entry,entry,.016);runtime.task(id,"relax")
  for i in 100:
   _sync_primitive_poses();runtime.step()
   if i>=30 and recovery._grounded_for_getup(id,runtime.part_frames(id)):break
  var restarted:bool=recovery.begin(id)
  if restarted:recovery.tick(id,1.0/60,false,true,PackedFloat32Array())
  var interrupted:bool=restarted and not recovery.rising(id) and runtime.part_frames(id).size()==147
  print("CHECK ",side," held interruption ",interrupted)
  if not interrupted:failures+=1
  selected=id;_remove_homer()
 print("RISE RESULT ",failures," failures");get_tree().quit(failures)
