extends SceneTree
func _initialize():
 call_deferred("_run")
func _run():
 var p=load("res://scripts/presentation_settings.gd").new(false)
 print("DEFAULTS ",p.values.poly_blood," ",p.values.network_weak_brace," ",p.values.poly_wounds)
 assert(p.values.poly_blood and p.values.network_weak_brace)
 var sc=load("res://main.tscn").instantiate();root.add_child(sc);current_scene=sc
 await process_frame
 sc.frontend_active=false;sc._set_stage("Empty");sc._set_session(0);sc.sandbox.ai_enabled=false
 for id in sc.agents.keys():sc.selected=id;sc._remove_homer()
 sc.select_character_model("Fred");sc._set_session(5);sc.frontend_active=false;sc.running=true;sc.stick=Vector2(0,.85)
 var port=sc.player_motion.player_port
 for i in range(120):await physics_frame
 print("RELEASE_SMOKE samples=",port.samples," failures=",port.failures)
 quit(0 if port.samples>0 and port.failures==0 else 1)
