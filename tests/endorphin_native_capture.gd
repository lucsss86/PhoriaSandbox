extends "res://scripts/studio.gd"
var id:int=-1
var tick:int=0
var observer:Camera3D
var caption:Label
func _ready()->void:
 super._ready();frontend_active=false;call_deferred("start")
func start()->void:
 _set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
 if is_instance_valid(frontend):frontend.root.hide()
 for old in agents.keys():selected=old;_remove_homer()
 select_character_model("Endorphin");_spawn_homer(Vector3.ZERO,"Homer","Average",0);id=selected;runtime.task(id,"balance");selected=-1
 ui_hidden=true;dock_visible=false;_update_layout()
 environment.background_mode=Environment.BG_COLOR;environment.background_color=Color("25374a");environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.ambient_light_color=Color(.8,.85,1);environment.ambient_light_energy=.28;environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR
 key_light.light_energy=.55;fill_light.light_energy=.13
 var floor_mat:=StandardMaterial3D.new();floor_mat.albedo_color=Color("414e5e");floor_mat.roughness=1.0;floor_visual.material_override=floor_mat;grid_visual.hide()
 var vp:=SubViewport.new();vp.size=Vector2i(1280,720);vp.world_3d=get_world_3d();vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp)
 observer=Camera3D.new();observer.environment=environment;vp.add_child(observer);observer.make_current();observer.fov=40;observer.position=Vector3(.2,1.25,3.45);observer.look_at(Vector3(0,.85,0))
 var layer:=CanvasLayer.new();layer.layer=200;add_child(layer);var pic:=TextureRect.new();pic.texture=vp.get_texture();pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);layer.add_child(pic)
 caption=Label.new();caption.position=Vector2(28,22);caption.add_theme_font_size_override("font_size",23);caption.add_theme_color_override("font_color",Color("f1f6ff"));caption.add_theme_color_override("font_outline_color",Color("182435"));caption.add_theme_constant_override("outline_size",6);layer.add_child(caption)
 running=true
func _physics_process(dt:float)->void:
 if is_instance_valid(observer):running=true;frontend_active=false
 super._physics_process(dt)
 if not is_instance_valid(observer):return
 tick+=1
 var f:PackedFloat32Array=runtime.part_frames(id)
 caption.text="ENDORPHIN | BUILT-IN NATIVE EUPHORIA | "+("Balance" if tick<120 else "Impulse reaction" if tick<240 else "Native detached hand" if tick<360 else "Native detached head and hand")
 if tick==120:runtime.impulse(id,10,Vector3(f[70],f[71],f[72]),Vector3(25,0,0))
 if tick==240:
  runtime.sever(id,16,Vector3(f[112],f[114],-f[113]),Vector3(1.5,0,0));print("HAND CUT ",runtime.is_severed(id,16))
 if tick==360:
  runtime.sever(id,12,Vector3(f[84],f[86],-f[85]),Vector3.ZERO);print("HEAD CUT ",runtime.is_severed(id,12))
 if tick>=480:print("SIM TIME ",sim_elapsed);get_tree().quit()
