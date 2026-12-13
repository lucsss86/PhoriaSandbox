extends "res://scripts/studio.gd"
var count:=0
var failed:=0
func check(ok:bool,label:String)->void:
	count+=1;print("CHECK ",label," ",ok)
	if not ok:failed+=1
func _ready()->void:
	super._ready();call_deferred("verify")
func capture(path:String)->void:
	if DisplayServer.get_name()=="headless":return
	await get_tree().process_frame;await get_tree().process_frame;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await get_tree().process_frame
	if runtime==null or not is_instance_valid(frontend):check(false,"runtime/frontend");get_tree().quit(1);return
	presentation_settings.values.experimental_ui=false;frontend._apply_catalog_skin();frontend._switch_tab("Maps")
	await get_tree().process_frame
	var old_panel:Rect2=frontend.panel.get_rect()
	var old_card:Rect2=frontend.cards["Room"].get_rect()
	check(not frontend.catalog_backdrop.visible and frontend.panel.theme==null,"classic main menu unchanged")
	presentation_settings.values.experimental_ui=true;frontend._apply_catalog_skin()
	await get_tree().process_frame;await get_tree().process_frame
	check(frontend.catalog_backdrop.visible and frontend.panel.theme==frontend.dark_catalog_theme,"experimental skin active")
	check(frontend.panel.get_rect().is_equal_approx(old_panel),"original catalog layout")
	check(frontend.cards["Room"].get_rect().is_equal_approx(old_card),"original preview box dimensions")
	check(frontend.cards["Room"].get_theme_stylebox("normal").corner_radius_top_left==1,"sharp preview frame")
	check(frontend.catalog_backdrop.mouse_filter==Control.MOUSE_FILTER_IGNORE,"gradient does not intercept clicks")
	check(frontend.catalog_backdrop.material.get_shader_parameter("scene_source")!=null,"blur samples actual menu scene")
	await capture("/mnt/data/Experimental-Main-Menu-Maps.png")
	frontend._switch_tab("Settings");frontend._show_settings_category("Experimental Updates")
	await capture("/mnt/data/Experimental-Main-Menu-Settings.png")
	check(frontend.settings_category_buttons.has("Experimental Updates"),"settings catalog intact")
	frontend._switch_tab("Animator");await capture("/mnt/data/Experimental-Main-Menu-Animator.png")
	check(frontend.active_tab=="Animator","animation gallery intact")
	presentation_settings.values.experimental_ui=false;frontend._apply_catalog_skin();frontend._switch_tab("Maps")
	check(not frontend.catalog_backdrop.visible,"classic skin restored")
	frontend.root.hide();frontend_active=false;_set_session(0);_set_stage("Empty");running=false
	for id in agents.keys():selected=id;_remove_homer()
	var npc:int=sandbox.spawn("Smart Civilian",Vector3(0,0,0));var fighter:int=sandbox.spawn("Fighter",Vector3(3,0,0));var plain:int=sandbox.spawn("Homer",Vector3(-3,0,0));var weak:int=sandbox.spawn("Homer",Vector3(6,0,0));var strong:int=sandbox.spawn("Homer",Vector3(-6,0,0))
	check(npc>=0 and fighter>=0 and plain>=0 and weak>=0 and strong>=0,"actors created")
	check(injuries.can_bleed_out(npc) and not injuries.can_bleed_out(fighter) and not injuries.can_bleed_out(plain),"NPC-only eligibility")
	var hp:float=agents[npc].health;var fighter_hp:float=agents[fighter].health
	injuries.add_bleeding(npc,40);injuries.add_bleeding(fighter,40);injuries.add_bleeding(plain,40)
	for i in range(60):
		injuries._bleed_tick(npc,injuries.states[npc],1.0/60.0);injuries._bleed_tick(fighter,injuries.states[fighter],1.0/60.0)
	check(agents[npc].health<hp and agents[fighter].health==fighter_hp,"gradual NPC loss, fighter unchanged")
	check(float(injuries.states[plain].bleed_rate)==0.0,"plain sandbox actor excluded")
	var previous_rate:float=injuries.states[npc].bleed_rate;injuries.add_bleeding(npc,35)
	check(injuries.states[npc].bleed_rate>previous_rate,"multiple wounds accumulate")
	agents[npc].health=0.1;injuries._bleed_tick(npc,injuries.states[npc],1.0)
	check(runtime.is_dead(npc) and agents[npc].health==0.0,"NPC bleed-out uses native death cleanup")
	var wp:Vector3=sandbox.brain._p(runtime.part_frames(weak),12);var sp:Vector3=sandbox.brain._p(runtime.part_frames(strong),12)
	check(not runtime.is_dead(strong) and agents[strong].health>0.0,"strong test target alive initially")
	injuries.firearm_hit(weak,12,wp,10,12)
	check(not runtime.is_severed(weak,12) and injuries.health(weak,12)<1.0,"lighter game weapon does not instantly separate")
	var weapon:int=sandbox._find_weapon("deagle")
	check(weapon>=0,"native weapon available")
	check(runtime.weapon_shot(strong,weapon,12,sp,Vector3.BACK,agents[strong].health)>=0,"native weapon reaction accepted")
	injuries.firearm_hit(strong,12,sp,sandbox.weapon_damage(weapon),sandbox.weapon_power(weapon))
	check(runtime.is_severed(strong,12),"head separation succeeds on living native actor")
	check(agents[strong].health==0.0,"head separation immediately zeros game health")
	print("RESULT ",count-failed,"/",count," checks passed");get_tree().quit(1 if failed else 0)
