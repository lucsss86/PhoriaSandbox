extends SceneTree
var h
var failures:=0
func check(ok:bool,text:String)->void:
 print("FEATURE CHECK ",text," ",ok)
 if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 for i in range(8):await process_frame
 h.set_process(false);h.set_physics_process(false);h.frontend_active=false;h.running=false
 h._set_stage("Empty");h._set_session(0)
 for id in h.agents.keys():h.selected=id;h._remove_homer()
 var a:int=h.sandbox.spawn("Fighter",Vector3(0,0,0),"Average",1)
 var b:int=h.sandbox.spawn("Fighter",Vector3(0,0,1),"Average",2)
 for i in range(120):h.runtime.step()
 check(h.runtime.weak_brace_support(),"native weak brace capability")
 check(not h.presentation_settings.values.network_weak_brace,"weak brace is opt-in")
 h.set_fighting_disabled(true)
 check(not h.sandbox.brain.hostile(a,b),"combat hostility disabled")
 check(h.monsters._nearest(Vector3.ZERO)==-1,"creature combat targeting disabled")
 check(not h.sandbox.brain.attack(a,b),"player/NPC punch gate")
 check(not h.sandbox.Fighters.start_attack(h.sandbox.brain,a,b,"Fighter",20,"jab"),"team attack gate")
 check(not h.sandbox.brain._gun(a,b),"NPC firearm gate")
 h.sandbox.brain.gesture(a,"Grapple",b,true)
 check(not h.sandbox.brain.actions.has(a),"explicit combat gesture gate")
 check(not h.sandbox.brain._melee_contact(b,10,h.runtime.center(b),Vector3(20,0,0),5.0,10.0,a),"queued melee contact gate")
 h.offboard_sandbox.owned=true;h.offboard_sandbox.melee_queued=false;h.offboard_sandbox.request_melee()
 check(not h.offboard_sandbox.melee_queued,"offboard player melee gate")
 h.offboard_sandbox.owned=false
 h.set_fighting_disabled(false)
 check(h.sandbox.Fighters.enemies(h,a,b),"fighting can be re-enabled")
 # An editing warp must not become an inferred throw.
 var prior:PackedFloat32Array=h.runtime.part_frames(a)
 var warped:PackedFloat32Array=prior.duplicate()
 for part in range(21):warped[part*7]+=4.0
 var warp_state:PackedFloat32Array=h.recovery._handoff_state(a,warped,prior,1.0/60.0)
 check(Vector3(warp_state[7],warp_state[8],warp_state[9]).length()<.001,"animator placement warp carries no fake launch velocity")
 # Dynamic release must preserve the same native actor and injuries.
 var f:PackedFloat32Array=h.runtime.part_frames(a)
 var states:PackedFloat32Array=h.recovery._state_array(f,PackedFloat32Array(),0)
 states[7]=3.0
 for i in range(21):
  var j:int=i*13
  states[j+7]=3.0+(9.0 if i%2 else -9.0);states[j+10]=24.0
 states[7]=3.0
 var safe:PackedFloat32Array=h.recovery._safe_handoff_state(states)
 check(absf(safe[7]-3.0)<.001,"release preserves root travel")
 var bounded:=true
 for i in range(21):
  var j:int=i*13
  if Vector3(safe[j+7]-3.0,safe[j+8],safe[j+9]).length()>2.001 or Vector3(safe[j+10],safe[j+11],safe[j+12]).length()>6.001:bounded=false
 check(bounded,"release bounds local motion and spin")
 h.runtime.native_hazard(a,0,0);h.runtime.network_enable(a,0)
 check(h.runtime.handoff(a,safe)>=0,"same-actor dynamic handoff")
 var finite:=true;var peak:=0.0
 for i in range(60):
  h.runtime.step();peak=maxf(peak,h.runtime.velocity(a).length())
  for value in h.runtime.part_frames(a):
   if not is_finite(value):finite=false
 check(finite and peak<12.0,"released body stays finite without launch")
 var hand:Vector3=h.recovery._p(h.runtime.part_frames(b),16)
 check(h.runtime.sever(b,16,Vector3(hand.x,hand.z,-hand.y),Vector3.ZERO)>=0,"cut setup")
 var cut_pose:PackedFloat32Array=h.runtime.part_frames(b)
 check(h.runtime.handoff(b,h.recovery._state_array(cut_pose,PackedFloat32Array(),0))>=0 and h.runtime.is_severed(b,16),"handoff does not rebuild or heal cut limbs")
 h.drawn_ui.refresh();h._update_layout()
 check(h.drawn_ui.controls.has("Fighting"),"classic HUD fight toggle")
 if h.drawn_ui.get("exp_controls")!=null:check(h.drawn_ui.exp_controls.has("Fighting"),"outline HUD fight toggle")
 print("FEATURE RESULT ",failures," failures")
 quit(1 if failures else 0)
