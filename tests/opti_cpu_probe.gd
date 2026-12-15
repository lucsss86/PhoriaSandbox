extends SceneTree
var h
func _initialize()->void:run.call_deferred()
func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 for i in range(8):await process_frame
 h.frontend_active=false;h.set_process(false);h.set_physics_process(false);h.auto_recovery=true
 h.runtime.snapshot_cache(int(OS.get_environment("OPTI_CACHE")))
 var report:Array=[]
 for scenario in [["Empty",2],["Room",2],["Room",8]]:
  var stage:String=scenario[0]
  seed(7193);h.sandbox.rng.seed=7193
  h._set_stage(stage);h._set_session(0);h.sandbox.ai_enabled=true
  for id in h.agents.keys():h.selected=id;h._remove_homer()
  h.select_character_model("Fred")
  for x in range(int(scenario[1])):h.sandbox.spawn("Homer",Vector3(x*2.0,0,12),"Average",0)
  h.running=true;h.speed=1.0;h.accumulator=0.0
  var totals:Array[float]=[];var natives:Array[float]=[];var hosts:Array[float]=[]
  for frame in range(180):
   await physics_frame
   h._physics_process(1.0/60.0)
   if frame==29:h.opti_probe.clear()
   if frame>=30:totals.append(h.live_ms);natives.append(h.native_live_ms);hosts.append(h.host_live_ms)
  totals.sort();natives.sort();hosts.sort()
  var r:Dictionary={"stage":stage,"actors":h.agents.size(),"p50_ms":totals[75],"p95_ms":totals[142],"native_p50_ms":natives[75],"host_p50_ms":hosts[75],"profile_us_per_tick":{}}
  for k in h.opti_probe:r.profile_us_per_tick[k]=float(h.opti_probe[k])/150
  report.append(r);print("OPTI PROFILE ",JSON.stringify(r))
 var destination:String=OS.get_environment("OPTI_PROFILE")
 if destination.is_empty():destination="user://opti-probe.json"
 FileAccess.open(destination,FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
 quit()
