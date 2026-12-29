extends "res://scripts/studio.gd"
var ticks:int=0
var hero_id:int=-1
var failures:int=0
var start:Vector3
var max_distance:float=0.0
func check(ok:bool,label:String)->void:
 print("CHECK ",label," ",ok)
 if not ok:failures+=1
func _ready()->void:
 super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
 _set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
 if is_instance_valid(frontend):frontend.root.hide()
 for old in agents.keys():selected=old;_remove_homer()
 select_character_model("Pauly/base")
 catalog._category("Models")
 var menus:Array=catalog.listing.find_children("*","MenuButton",true,false)
 check(menus.size()==1 and menus[0].get_popup().item_count==6,"six-model disclosure menu")
 _set_session(5);hero_id=sandbox.hero
 if not agents.has(hero_id):get_tree().quit(1);return
 check(agents[hero_id].get("pauly_variant","")=="base","Pauly selected as player")
 start=runtime.center(hero_id);yaw=0;pitch=0;running=true
func _physics_process(dt:float)->void:
 super._physics_process(dt)
 if hero_id<0:return
 ticks+=1
 if ticks==30:stick=Vector2(0,1)
 if ticks==100:sandbox.sprint=true
 if ticks==160:sandbox.sprint=false;stick=Vector2(1,0)
 if ticks==200:stick=Vector2.ZERO
 max_distance=maxf(max_distance,runtime.center(hero_id).distance_to(start))
 if ticks==240:
  var port=player_motion.player_port
  check(port.samples>150,"ALS samples produced")
  check(max_distance>2.0,"player walks/runs")
  check(port.failures==0,"ALS no controller failures")
  check(rig_idle_driver.finite_packet(runtime.part_frames(hero_id)),"finite physical packet")
  print("PAULY PLAYER RESULT ",failures," failures; samples=",port.samples," distance=",max_distance," mean_us=",port.sample_total_us/maxi(port.samples,1))
  get_tree().quit(failures)
