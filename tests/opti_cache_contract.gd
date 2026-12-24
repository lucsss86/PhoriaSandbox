extends SceneTree
var h
func _initialize()->void:run.call_deferred()
func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 for i in range(8):await process_frame
 h.frontend_active=false;h.set_process(false);h.set_physics_process(false);h._set_stage("Empty")
 h._spawn_homer(Vector3(0,0,0),"Homer","Average",0);var id:int=h.selected
 assert(h.runtime.has_method("snapshot_cache"));h.runtime.snapshot_cache(1)
 var original_center:Vector3=h.runtime.center(id)
 var original_velocity:Vector3=h.runtime.velocity(id)
 var base:PackedFloat32Array=h.runtime.part_frames(id);var altered:PackedFloat32Array=h.runtime.part_frames(id);altered[0]+=100
 assert(h.runtime.part_frames(id)==base,"COW write altered cached packet")
 for mode in [0,1]:
  h.runtime.snapshot_cache(mode)
  var start:int=Time.get_ticks_usec()
  for i in range(20000):
   var f:PackedFloat32Array=h.runtime.part_frames(id)
   assert(f==base)
  print("OPTI PACKET mode=",mode," us=",float(Time.get_ticks_usec()-start)/20000)
 h.runtime.snapshot_cache(1);var pose:PackedFloat32Array=base.duplicate()
 for part in range(21):pose[part*7+2]+=.4
 assert(h.recovery._fresh(id,pose,PackedFloat32Array(),0))
 var moved:PackedFloat32Array=h.runtime.part_frames(id)
 assert(absf(moved[2]-base[2])>.3,"Immediate handoff returned stale packet")
 assert(h.runtime.center(id).distance_to(original_center)>.3,"Immediate COM cache was stale")
 for i in range(10):
  h.runtime.step()
  var cached:PackedFloat32Array=h.runtime.part_frames(id)
  var cached_center:Vector3=h.runtime.center(id)
  var cached_velocity:Vector3=h.runtime.velocity(id)
  h.runtime.snapshot_cache(0)
  assert(h.runtime.part_frames(id)==cached,"Step cache differs from native packet")
  assert(h.runtime.center(id)==cached_center,"Cached center differs from SDK")
  assert(h.runtime.velocity(id)==cached_velocity,"Cached velocity differs from SDK")
  h.runtime.snapshot_cache(1)
 h.selected=id;h._remove_homer();h._spawn_homer(Vector3(3,0,0),"Homer","Average",0)
 assert(h.selected==id);assert(h.runtime.part_frames(id)[0]>2,"Reused actor id returned stale packet")
 var control:PackedFloat32Array=h.runtime.part_frames(id);h.runtime.snapshot_cache(0)
 assert(h.runtime.part_frames(id)==control,"Cache differs from uncached SDK")
 # Mutations invalidate immediately, including the detached transform path.
 h.runtime.snapshot_cache(1)
 var part:int=16
 var point:=Vector3(control[part*7],control[part*7+2],-control[part*7+1])
 assert(h.runtime.sever(id,part,point,Vector3(1,0,0))>=0)
 for i in range(8):
  h.runtime.step()
  var detached:PackedFloat32Array=h.runtime.part_frames(id)
  h.runtime.snapshot_cache(0)
  assert(h.runtime.part_frames(id)==detached,"Detached part packet cache differs from SDK")
  h.runtime.snapshot_cache(1)
 assert(h.runtime.is_severed(id,part))
 # Exercise settings against the real viewport and optional overlay.
 h.presentation_settings.mobile_profile=true
 h.presentation_settings.select_style(0)
 h.presentation_settings.values.render_scale=1.0
 h.presentation_settings.values.opti_full_graphics=false
 h.presentation_settings.values.opti_show_cpu=true
 h.presentation_settings.apply_graphics(h)
 assert(is_equal_approx(h.render_scale,0.9))
 assert(h.opti_perf_hud.visible and h.opti_perf_hud.is_processing())
 h.presentation_settings.values.opti_full_graphics=true
 h.presentation_settings.values.opti_show_cpu=false
 h.presentation_settings.apply_graphics(h)
 assert(is_equal_approx(h.render_scale,1.0))
 assert(not h.opti_perf_hud.visible and not h.opti_perf_hud.is_processing())
 print("OPTI CACHE CONTRACT PASS")
 quit()
