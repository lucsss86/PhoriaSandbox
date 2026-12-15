extends SceneTree
# Originally made by R_4d. Controlled native-only weak-brace comparison.
# These scripted, infinite-mass box fixtures are not full gameplay or phone FPS.
# "weak_auto_no_grab" gates on the known fixture path; it is not new perception.
# Run with BRACE_REPORT=/absolute/output.json godot --headless --path . \
# --script res://tests/weak_brace_comparison.gd
var h
var report:Array=[]
func _initialize()->void:run.call_deferred()
func point(f:PackedFloat32Array,k:int)->Vector3:return Vector3(f[k*7],f[k*7+1],f[k*7+2])
func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 for i in range(8):await process_frame
 h.set_process(false);h.set_physics_process(false);h.frontend_active=false;h.running=false
 for id in h.agents.keys():h.selected=id;h._remove_homer()
 for scenario in ["none","chest","head","front_chest","front_head","miss"]:
  for mode in ["off","sdk","network_weak"]:
   run_case(scenario,mode)
 var path:String=OS.get_environment("BRACE_REPORT")
 if path.is_empty():path="user://weak-brace-comparison.json"
 FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
 var failed:=false
 for result in report:
  if not result.finite or int(result.get("tuning_rc",0))<0 or int(result.get("target_rc",0))<0:failed=true
 print("BRACE COMPARISON COMPLETE ",report.size()," finite/API checks ","FAIL" if failed else "PASS")
 quit(1 if failed else 0)
func run_case(scenario:String,mode:String)->void:
 var rt=ClassDB.instantiate("DeliriumRuntime")
 var ok:bool=rt.initialize_assets(FileAccess.get_file_as_string("res://assets/homer-gta1040.json"),ProjectSettings.globalize_path("res://assets/gtaiv/taskParams.txt"),"",FileAccess.get_file_as_string("res://assets/gtaiv/number_profiles/gta1040-expanded.txt"))
 if not ok:push_error("Native initialization failed");quit(1);return
 var id:int=rt.spawn(Vector3(0,0.015,0),0.0)
 rt.network_enable(id,0);rt.native_hazard(id,0,0);rt.reaction_flags(id,0)
 for i in range(90):rt.step()
 var neutral:PackedFloat32Array=rt.part_frames(id)
 var base_l:Vector3=point(neutral,16)-point(neutral,10)
 var base_r:Vector3=point(neutral,20)-point(neutral,10)
 var height:float=1.65 if scenario.ends_with("head") else 1.1
 var direction:float=-1.0 if scenario.begins_with("front") else 1.0
 var side:float=1.8 if scenario=="miss" else 0.0
 var result:Dictionary={"scenario":scenario,"mode":mode,"task_rc":-999,"finite":true,"precontact_arm_delta":0.0,"precontact_forward_reach":0.0,"max_pelvis_drift":0.0,"fallen_ticks":0,"balanced_ticks":0,"hazard_seen":false,"native_brace_weight":0.0,"samples":[]}
 if mode in ["sdk","network_weak"]:rt.network_enable(id,1);rt.native_hazard(id,1,2 if mode=="network_weak" else 1)
 var weak_started:=false
 var start:int=Time.get_ticks_usec()
 for tick in range(240):
  var y:float=(3.2-float(tick)/60.0*3.0)*direction
  if tick<100 and scenario!="none":
   rt.set_boxes(PackedFloat32Array([side,y,height,0,0,0,1,.25,.25,.25,0,-3.0*direction,0]));rt.box_spins(PackedFloat32Array([0,0,0]));rt.box_kinds(PackedFloat32Array([1]))
  else:rt.set_boxes(PackedFloat32Array());rt.box_spins(PackedFloat32Array());rt.box_kinds(PackedFloat32Array())
  # Start once, matching the Animator button. No per-frame task restart.
  if tick==0 and mode in ["weak_default","weak_targeted"]:
   result.task_rc=rt.task(id,"brace weak")
  if mode=="weak_auto_no_grab" and scenario!="none" and side<0.7 and tick==20:
   result.task_rc=rt.task(id,"brace weak");weak_started=result.task_rc>=0
   result.tuning_rc=rt.message(id,"braceForImpact grabStrength=0 grabDistance=0 grabDontLetGo=false grabHoldTimer=0")
  if (mode=="weak_targeted" or weak_started) and scenario!="none" and tick<100:
   # SDK instanceIndex 0 follows box-local position, including motion.
   result.target_rc=rt.message(id,"braceForImpact pos=0,0,0 look=0,0,0 instanceIndex=0")
  if (mode=="weak_targeted" or weak_started) and tick==100:
   rt.message(id,"braceForImpact start=false")
  if rt.step()<0:result.finite=false
  var f:PackedFloat32Array=rt.part_frames(id)
  for value in f:
   if not is_finite(value):result.finite=false
  if f.size()!=147:result.finite=false;break
  var l:Vector3=point(f,16)-point(f,10);var r:Vector3=point(f,20)-point(f,10)
  if tick<50:
   result.precontact_arm_delta=maxf(result.precontact_arm_delta,maxf(l.distance_to(base_l),r.distance_to(base_r)))
   result.precontact_forward_reach=maxf(result.precontact_forward_reach,maxf((l.y-base_l.y)*direction,(r.y-base_r.y)*direction))
  result.max_pelvis_drift=maxf(result.max_pelvis_drift,point(f,0).distance_to(point(neutral,0)))
  if rt.is_fallen(id):result.fallen_ticks+=1
  if rt.is_balancing(id):result.balanced_ticks+=1
  var status:PackedFloat32Array=rt.native_hazard_status(id)
  if status.size()==8:
   result.hazard_seen=result.hazard_seen or status[1]>=0.0 and status[3]>0.0
   result.native_brace_weight=maxf(result.native_brace_weight,maxf(status[5],status[6]))
  if tick%10==0 or OS.get_environment("BRACE_CAPTURE")=="1":result.samples.append({"tick":tick,"box_y":y,"frames":Array(f),"hazard_status":Array(status)})
 result.elapsed_ms=(Time.get_ticks_usec()-start)/1000.0
 result.final_balanced=rt.is_balancing(id);result.final_fallen=rt.is_fallen(id)
 result.final_task_running=rt.task_running(id)
 var last:PackedFloat32Array=rt.part_frames(id)
 result.final_physical_upright=(point(last,12)-point(last,0)).normalized().z
 result.final_pelvis_height=point(last,0).z
 report.append(result)
 var brief:Dictionary=result.duplicate();brief.erase("samples");print("BRACE ",JSON.stringify(brief))
 rt=null
