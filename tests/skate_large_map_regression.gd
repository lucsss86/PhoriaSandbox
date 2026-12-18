extends SceneTree
func _initialize():run.call_deferred()
func run():
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 for i in range(4):await process_frame
 h.set_process(false);h.set_physics_process(false);h.running=false;h.skate.keep_warm=false
 var a:Dictionary=h.skate._prepare_asset_root()
 if not a.has("root"):print(a);quit(1);return
 var failures:=0
 for map in ["Room"]+preload("res://scripts/playroom_maps.gd").NAMES:
  h._set_stage(map)
  await process_frame
  var g:Array=h.skate._geometry()
  h.runtime.skate_close()
  var ok:bool=h.runtime.skate_open(str(a.root),g[0],g[1],h._default_spawn_position(),0.0)
  var deadline:int=Time.get_ticks_msec()+45000
  var frame:=PackedFloat32Array()
  if ok:
   while Time.get_ticks_msec()<deadline:
    frame=h.runtime.skate_poll()
    if not frame.is_empty():break
    await create_timer(0.02).timeout
  var good:bool=ok and frame.size()==206
  if good:
   var step:int=h.runtime.skate_step(1.0/60.0,4096,0,0,0,0,0,0)
   frame=PackedFloat32Array()
   if step>0:
    while Time.get_ticks_msec()<deadline:
     frame=h.runtime.skate_poll()
     if not frame.is_empty():break
     await create_timer(0.02).timeout
   good=step>0 and frame.size()==206
  print("MAP ",map," floats=",g[0].size()," opened=",ok," physics=",good," error=",h.runtime.last_error())
  if not good:failures+=1
  h.runtime.skate_close()
 var bad:=PackedFloat32Array();bad.resize(180009)
 var rejected:bool=not h.runtime.skate_open(str(a.root),bad,PackedFloat32Array(),Vector3.ZERO,0.0) and not str(h.runtime.last_error()).is_empty()
 print("OVERLIMIT rejected with diagnostic=",rejected," ",h.runtime.last_error())
 if not rejected:failures+=1
 print("LARGE MAP FAILURES ",failures)
 quit(failures)
