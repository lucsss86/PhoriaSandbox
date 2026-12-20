extends Node
var h
var failed:int=0
func check(ok:bool,label:String)->void:
 print("LINUX SKATE ","PASS " if ok else "FAIL ",label)
 if not ok:failed+=1
func _ready()->void:run.call_deferred()
func poll_frame(timeout_ms:int=60000)->PackedFloat32Array:
 var deadline:int=Time.get_ticks_msec()+timeout_ms
 while Time.get_ticks_msec()<deadline:
  var f:PackedFloat32Array=h.runtime.skate_poll()
  if not f.is_empty():return f
  await get_tree().process_frame
 return PackedFloat32Array()
func run()->void:
 h=load("res://main.tscn").instantiate();get_tree().root.add_child(h)
 for i in range(4):await get_tree().process_frame
 h.set_process(false);h.set_physics_process(false);h.running=false
 h.skate.keep_warm=false
 check(OS.get_name()=="Linux","Linux executable")
 check(h.runtime.skate_ready(),"native library loaded through Godot bridge")
 if failed>0:get_tree().quit(failed);return
 var assets:Dictionary=h.skate._prepare_asset_root()
 check(str(assets.get("error","")).is_empty(),"packaged Skate assets validated/extracted")
 if failed>0:print(assets);get_tree().quit(failed);return
 var tri:=PackedFloat32Array([-20,0,-20,-20,0,20,20,0,20,-20,0,-20,20,0,20,20,0,-20])
 check(h.runtime.skate_open(str(assets.root),tri,PackedFloat32Array(),Vector3(0,1,0),0.0),"real Session creation requested")
 var first:PackedFloat32Array=await poll_frame()
 check(first.size()==206,"first native pose has complete bone/board/camera packet")
 if first.size()!=206:print("Native error: ",h.runtime.last_error());get_tree().quit(1);return
 var initial:int=h.runtime.skate_net_tick();var last:int=initial
 var finite:bool=true
 for i in range(120):
  var accepted:int=h.runtime.skate_step(1.0/60.0,4096 if i<90 else 0,0,0,0,0,0,0)
  if accepted<=0:check(false,"native step accepted");break
  var f:PackedFloat32Array=await poll_frame(10000)
  if f.size()!=206:check(false,"native step returned pose");break
  for value in f:
   if not is_finite(value):finite=false
  last=h.runtime.skate_net_tick()
 check(last>initial+60,"native engine advances simulation ticks")
 check(finite,"native pose/camera values remain finite")
 print("LINUX SKATE STATE ",h.runtime.skate_info(0)," ticks ",initial," -> ",last)
 check(h.runtime.skate_mount(Vector3(2,1,0),0.3)>0,"native remount accepted")
 var mounted:PackedFloat32Array=await poll_frame(10000);check(mounted.size()==206,"remount returns a full native frame")
 h.runtime.skate_close();check(h.runtime.skate_net_tick()==-1,"native session closes")
 print("LINUX SKATE FAILURES ",failed);get_tree().quit(failed)
