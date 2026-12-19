extends "res://scripts/studio.gd"
var failed:=0
func check(ok:bool,name:String)->void:
 print("CHECK ",name," ",ok)
 if not ok:failed+=1
func _ready()->void:
 super._ready();call_deferred("run_test")
func run_test()->void:
 await get_tree().process_frame
 _set_stage("Room");_set_session(0);sandbox.ai_enabled=false;running=false
 presentation_settings.select_style(4);presentation_settings.apply_graphics(self)
 check(presentation_settings.style_names()[4]=="Soft Studio Overhead","official style")
 check(not key_light.shadow_enabled and not screen_ao_active and not environment.ssao_enabled,"projected shadows and AO disabled")
 check(key_light.light_energy>0 and environment.ambient_light_energy>0,"lighting retained")
 check(environment.background_color==Color.WHITE and environment.background_mode==Environment.BG_COLOR,"white sky")
 check(playroom_floor.get_shader_parameter("surface_color")==Color.WHITE and playroom_floor.get_shader_parameter("grid_color")==Color("#dedfe1"),"white pale grid")
 check(studio_prop_shadows_only and contact_shadows and contact_shadow_opacity<0.2,"soft props only")
 for id in agents.keys():selected=id;_remove_homer()
 select_character_model("Wilma");var actor:int=sandbox.spawn("Homer",Vector3.ZERO)
 check(actor>=0,"Wilma spawn")
 if actor>=0:
  _apply_body_palette(actor)
  check(agents[actor].nodes[10].material_override.albedo_color.is_equal_approx(fred_skin.NEUTRAL),"Fred neutral color")
  var first:PackedFloat32Array=recovery._sample_actor(actor,"idle",0.0)
  var mid:PackedFloat32Array=recovery._sample_actor(actor,"idle",.43)
  check(first.size()==147 and mid.size()==147 and first!=mid,"retargeted Homer idle moves")
  check(first==recovery._sample_actor(actor,"wilma_idle",0.0),"Wilma idle alias")
  check(not agents[actor].contact_shadow.visible,"no added actor pool")
  running=true
  for i in range(60):await get_tree().physics_frame
  check(runtime.velocity(actor).is_finite(),"Wilma physical frames")
  running=false
 phoria_addons.start_enabled(self)
 var package:="user://test.phoriaaddon"
 var z:=ZIPPacker.new();z.open(package)
 z.start_file("manifest.json");z.write_file(JSON.stringify({"format":"phoriaaddon","version":1,"id":"smoke_example","name":"Smoke example","packages":[],"entrypoint":"main.gd"}).to_utf8_buffer());z.close_file()
 z.start_file("main.gd");z.write_file("extends Node\nfunc phoria_start(api):\n api.host.set_meta(\"addon_started\", true)\n api.register_tab(\"Smoke\",func(parent): pass)\n api.register_catalog_tab(\"New items\",func(parent): pass)\n api.register_gamemode(\"Custom mode\",func(host): pass)\nfunc phoria_stop():\n get_parent().set_meta(\"addon_stopped\",true)\n".to_utf8_buffer());z.close_file();z.close()
 if phoria_addons.entries.has("smoke_example"):phoria_addons.remove("smoke_example")
 var id:=phoria_addons.install(package)
 check(id=="smoke_example" and not phoria_addons.entries[id].enabled,"ZIP import defaults off")
 check(not phoria_addons.enable(id),"untrusted script cannot run")
 check(phoria_addons.enable(id,true) and get_meta("addon_started",false),"trusted start")
 check(phoria_addons.disable(id) and get_meta("addon_stopped",false),"trusted stop")
 check(phoria_addons.remove(id),"remove")
 var bomb:=ZIPPacker.new();bomb.open(package);bomb.start_file("../escape.txt");bomb.write_file("x".to_utf8_buffer());bomb.close_file();bomb.close()
 check(phoria_addons.install(package).is_empty(),"path traversal rejected")
 presentation_settings.select_style(0);presentation_settings.apply_graphics(self)
 check(not studio_prop_shadows_only,"original style restored")
 print("RESULT ",failed," failures");get_tree().quit(1 if failed else 0)
