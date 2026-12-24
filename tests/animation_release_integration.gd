extends SceneTree
var h
var failures:=0
func check(ok:bool,label:String)->void:
 print("RELEASE CHECK ",label," ",ok)
 if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 for i in range(8):await process_frame
 h.set_process(false);h.set_physics_process(false);h.frontend_active=false;h.running=false
 h._set_stage("Empty");h._set_session(0)
 for id in h.agents.keys():h.selected=id;h._remove_homer()
 for i in range(3):await physics_frame
 var id:int=h.sandbox.spawn("Homer",Vector3.ZERO)
 for i in range(120):h.runtime.step()
 var pose:PackedFloat32Array=h.runtime.part_frames(id)
 var prev:PackedFloat32Array=pose.duplicate()
 for p in range(21):prev[p*7]-=3.0
 h.animator.bindings["release_fixture"]={"type":"actor","id":id}
 h.animator.tracks["release_fixture"]={"keys":[],"name":"Fixture"}
 h.animator._physics_start("release_fixture",{"t":0.0,"kind":"physics","task":"relax","value":pose},prev)
 check(h.runtime.velocity(id).length()<0.05,"Animator scrubbing displacement does not become launch speed")
 h.runtime.task(id,"relax")
 h.runtime.impulse(id,10,h.runtime.center(id),Vector3(120,0,0))
 for i in range(300):h.runtime.step()
 print("GETUP FIXTURE grounded=",h.recovery._grounded_for_getup(id,h.runtime.part_frames(id))," clear=",h.recovery.recovery_clear(id,h.runtime.part_frames(id)))
 var laid:PackedFloat32Array=h.runtime.part_frames(id)
 # Lift the interior probes slightly above superficial floor penetration.
 for p in range(21):laid[p*7+2]+=.035
 h.runtime.handoff(id,h.recovery._state_array(laid,PackedFloat32Array(),0))
 print("GETUP PLACED grounded=",h.recovery._grounded_for_getup(id,laid)," clear=",h.recovery.recovery_clear(id,laid))
 var started:bool=h.recovery.begin(id)
 check(started,"actual supported get-up starts")
 var finished:=false
 var completed:=false
 var peak:=0.0
 for i in range(360):
  var notice:String=h.recovery.tick(id,1.0/60.0,false,false,PackedFloat32Array())
  if not notice.is_empty():print("GETUP NOTICE ",notice)
  if notice.begins_with("Original get_up_fast complete"):completed=true
  h._sync_native_network()
  h.runtime.step()
  if not h.recovery.rising(id):
   finished=true
   peak=maxf(peak,h.runtime.velocity(id).length())
 check(started and finished and completed,"get-up completes into same native actor")
 check(peak<5.0,"get-up release stays below launch speeds")
 check(h.runtime.is_balancing(id),"native balance resumes after get-up")
 print("RELEASE RESULT ",failures," failures; peak=",peak)
 quit(1 if failures else 0)
