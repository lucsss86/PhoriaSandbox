extends SceneTree
var h
func _initialize()->void:run.call_deferred()
func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 for j in range(8):await process_frame
 h.set_process(false);h.set_physics_process(false);h.running=false;h._set_stage("Empty");h.sandbox.ai_enabled=false
 for id in h.agents.keys():h.selected=id;h._remove_homer()
 var assets=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("RIG_ASSET_MANIFEST")))
 var report:Array=[];var case_index:int=0
 for item in assets:
  var row:Dictionary={"name":item.name,"cases":[]};var bytes=FileAccess.get_file_as_bytes(item.path)
  var data:Dictionary=h.creator_mods.load_model(bytes,"character")
  if data.is_empty():row.error=h.creator_mods.error;report.append(row);continue
  var fitted:Dictionary=h.creator_mods.Intelligence.fit(data,h.creator_mods.default_bones(data.bounds,data.hints))
  var bones:Array=preload("res://scripts/rig_region_anatomy.gd").fit_bones(fitted.bones)
  var d:Dictionary={"id":"rigstress_"+str(case_index),"version":1,"type":"character","name":item.name,"bones":bones,"rig_intelligence":1,"region_fit":true,"weight":77.0,"rig_mapping_version":7 if data.has("mapping_report") else (6 if data.surface_anatomy else 5),"body_template":fitted.get("body_template",""),"idle_mode":"gta4","physical_binding":h.creator_mods.Binding.fresh()}
  if OS.get_environment("RIG_NO_AUTOFIT")=="1":d.auto_collision_fit=false
  if not h.creator_mods.save_mod(d,bytes):row.error=h.creator_mods.error;report.append(row);continue
  row.anatomical_normalization=data.get("anatomical_normalization",false);row.named=fitted.named;row.review=fitted.review;row.mapping=data.get("mapping_report",[])
  var mesh=h.creator_mods.make_mesh(data,bones,d);var bad_weights:int=0;var vertices:int=0
  for s in range(mesh.get_surface_count()):
   var a:Array=mesh.surface_get_arrays(s);var ids:PackedInt32Array=a[Mesh.ARRAY_BONES];var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
   for v in range(a[Mesh.ARRAY_VERTEX].size()):
    vertices+=1;var sum:float=0.0
    for k in range(4):
     var index:int=v*4+k
     if ids[index]<0 or ids[index]>=21 or not is_finite(w[index]) or w[index]<0:bad_weights+=1
     sum+=w[index]
    if absf(sum-1.0)>.001:bad_weights+=1
  row.vertices=vertices;row.invalid_weights=bad_weights
  var presets:Array=["Average"] if OS.get_environment("RIG_QUICK")=="1" else ["Average","Small","Large","Lanky","Fat","Stocky","Custom"]
  for body in presets:
   h.selected_model=d.id;h._spawn_homer(Vector3(0,0,0),"Homer",body,0,PackedFloat32Array([1.1,1.2,.9,1.05,1.0,1.0,77,0]) if body=="Custom" else PackedFloat32Array())
   var id:int=h.selected
   if not h.agents.has(id):row.cases.append({"body":body,"error":"spawn failed"});continue
   var actor:Dictionary=h.agents[id];var upright:int=0;var finite:bool=true;var accepted:int=0;var release:bool=true
   var state:Dictionary=actor.get("player_idle_state",{})
   for frame in range(360):
    var f:PackedFloat32Array=h.runtime.part_frames(id)
    if OS.get_environment("RIG_TRACE")=="1" and frame in [0,1,10,60,240,359]:print("TRACE ",item.name," ",body," ",frame," pelvis=",h.rig_idle_driver.p(f,0)," head=",h.rig_idle_driver.p(f,12)," fallen=",h.runtime.is_fallen(id)," balancing=",h.runtime.is_balancing(id)," vel=",h.runtime.velocity(id))
    if not h.rig_idle_driver.finite_packet(f):finite=false;break
    if not h.runtime.is_fallen(id):upright+=1
    if frame==240:h.runtime.impulse(id,10,h.rig_idle_driver.p(f,10),Vector3(12,0,0))
    if not state.is_empty():
     var eligible:bool=not h.runtime.is_fallen(id) and h.runtime.is_balancing(id) and h.runtime.velocity(id).length()<(.46 if state.owned else .28) and (h.runtime.contact(id,3) or h.runtime.contact(id,6))
     if frame>=240 and frame<255:eligible=false
     h.rig_idle_driver.tick(h.runtime,id,actor.rig,state,f,eligible,frame>=240 and frame<255)
     if frame==245 and state.owned:release=false
    h.runtime.step()
   accepted=int(state.get("accepted",0));h._update_homer(id)
   row.cases.append({"body":body,"finite":finite,"upright_ticks":upright,"total_ticks":360,"idle_accepted":accepted,"releases_on_impact":release})
   h.selected=id;h._remove_homer()
  h.creator_mods.remove_mod(d.id);report.append(row);case_index+=1
  print("RIG CORPUS ",JSON.stringify(row))
 var out=FileAccess.open(OS.get_environment("RIG_REPORT"),FileAccess.WRITE);out.store_string(JSON.stringify(report,"  "));out.close();quit()
