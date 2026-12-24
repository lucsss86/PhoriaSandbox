extends SceneTree
func _initialize():
 call_deferred("_run")
func _run():
 var p=load("res://scripts/presentation_settings.gd").new(false)
 print("DEFAULTS ",p.values.poly_blood," ",p.values.network_weak_brace," ",p.values.poly_wounds," ",p.values.touch_size)
 assert(p.values.poly_blood and p.values.network_weak_brace and p.values.poly_wounds and p.values.touch_size==50.0)
 var sc=load("res://main.tscn").instantiate();root.add_child(sc);current_scene=sc
 await process_frame
 var hud=sc.mobile_hud
 hud.size=Vector2(1280,720);hud.experimental_outline=true;hud.configure(true)
 hud.button_size=1.0;hud._layout()
 var baseline:Dictionary=hud.actions.duplicate(true)
 var radius:float=hud.radius
 for factor in [0.02,0.5,1.0,1.5,2.0]:
  hud.button_size=factor;hud._layout()
  assert(hud.actions.keys()==baseline.keys())
  assert(is_equal_approx(hud.radius/radius,hud.effective_button_scale))
  print("TOUCH ",factor," actual ",hud.effective_button_scale," actions ",hud.actions.size())
  for name in hud.actions:
   assert(is_equal_approx(float(hud.actions[name][1]),float(baseline[name][1])*hud.effective_button_scale))
 var fx=sc.impact_fx
 assert(fx.impact_mist==sc.impact_response.body_mist)
 fx.set_violence_level(1);fx.emit(Vector3(0,2,0),Vector3.UP,8)
 assert(fx.drops.is_empty())
 var active:int=0
 for slot in fx.impact_mist.slots:
  if slot.node.visible:active+=1
 assert(active==1)
 sc.impact_response.emit_hit(Vector3(0,2,0),Vector3.UP,"body",10)
 assert(fx.drops.is_empty())
 active=0
 for slot in fx.impact_mist.slots:
  if slot.node.visible:active+=1
 assert(active==2)
 fx.set_violence_level(0)
 for slot in fx.impact_mist.slots:assert(not slot.node.visible)
 print("PASS mist shared pool")
 quit()
