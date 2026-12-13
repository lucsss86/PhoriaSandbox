extends "res://scripts/studio.gd"
var count:=0
var failed:=0
func check(ok:bool,desc:String)->void:
	count+=1;print("CHECK ",desc," ",ok)
	if not ok:failed+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("verify")
func capture(path:String)->void:
	if DisplayServer.get_name()=="headless":return
	await get_tree().process_frame;await get_tree().process_frame;await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
func verify()->void:
	if runtime==null:check(false,"runtime");get_tree().quit(1);return
	presentation_settings.values.experimental_ui=false;_update_layout();check(drawn_ui.overlay.visible and not drawn_ui.layer.visible,"classic available by default")
	presentation_settings.values.experimental_ui=true;touch_seen=true;dock_visible=false;follow=false;free_move=true;running=false;target=Vector3(0,6,-12);distance=58;yaw=0.18;pitch=.31;_update_camera();_update_layout();await get_tree().process_frame
	check(drawn_ui.layer.visible and not drawn_ui.overlay.visible,"experimental setting activates outline")
	check(mobile_hud.experimental_outline and mobile_hud.visible,"original touch joystick skinned")
	var stick_center:Vector2=mobile_hud.get_global_rect().position+mobile_hud.center
	check(mobile_hud.hit(stick_center)=="Move","round joystick center hit")
	check(mobile_hud.hit(stick_center+Vector2.RIGHT*mobile_hud.radius*.8)=="Move","round joystick edge hit")
	check(mobile_hud.hit(stick_center+Vector2.ONE*mobile_hud.radius*.9)=="","old square corner is not interactive")
	var motion:Vector2=mobile_hud.movement(stick_center+Vector2.RIGHT*mobile_hud.radius*1.4)
	check(motion.is_equal_approx(Vector2.RIGHT),"round joystick retains clamped analog input")
	await capture("/mnt/data/Reference-UI-Active.png")
	mobile_hud.release_move()
	check(mobile_hud.joystick==Vector2.ZERO and not mobile_hud.move_active,"round joystick recenters on release")
	check(mobile_hud.actions.is_empty(),"no incorrect up/down or jump controls")
	_rotation_tick(0.0)
	check(rotation_pad.experimental and rotation_pad.visible and rotation_pad.show_freeze,"actual rotation and freeze pair")
	check(drawn_ui.exp_controls.Menu.get_theme_stylebox("normal") is StyleBoxTexture and drawn_ui.exp_tools.Grab.get_theme_stylebox("normal") is StyleBoxTexture,"reference textures used instead of procedural buttons")
	_spawn_prop("Block",Vector3(1,3,0));var block:RigidBody3D=props.back();block.freeze=false;drag_prop=block
	var right:Vector2=rotation_pad.get_global_transform_with_canvas()*(rotation_pad.center+Vector2.RIGHT*rotation_pad.radius*.55)
	check(rotation_pad._press(right,94) and rotation_pad.axis==Vector3.UP,"right direction uses discrete yaw")
	_rotation_tick(.1);check(block.angular_velocity.length()>.01,"direction rotates actual held body")
	var up:Vector2=rotation_pad.get_global_transform_with_canvas()*(rotation_pad.center+Vector2.UP*rotation_pad.radius*.55)
	rotation_pad._update_vector(rotation_pad._local(up));check(rotation_pad.axis==Vector3.RIGHT,"up direction uses discrete pitch")
	var left:Vector2=rotation_pad.get_global_transform_with_canvas()*(rotation_pad.center+Vector2.LEFT*rotation_pad.radius*.55)
	rotation_pad._update_vector(rotation_pad._local(left));check(rotation_pad.axis==Vector3.DOWN,"left direction reverses yaw")
	var down:Vector2=rotation_pad.get_global_transform_with_canvas()*(rotation_pad.center+Vector2.DOWN*rotation_pad.radius*.55)
	rotation_pad._update_vector(rotation_pad._local(down));check(rotation_pad.axis==Vector3.LEFT,"down direction reverses pitch")
	var release:=InputEventScreenTouch.new();release.index=94;release.pressed=false;release.position=down
	check(rotation_pad.consume(release) and rotation_pad.axis==Vector3.ZERO,"rotation stops on touch release")
	rotation_pad.clear()
	var f:Vector2=rotation_pad.get_global_transform_with_canvas()*rotation_pad.freeze_center
	check(rotation_pad._press(f,95) and block.freeze,"small freeze button freezes held object")
	rotation_pad.clear();props.erase(block);block.queue_free()
	check(drawn_ui.exp_tools.size()==6,"six primary tool buttons")
	var hud_scale:float=clampf(drawn_ui.layer.size.y/720.0,0.55,1.4)
	check(is_equal_approx(drawn_ui.exp_controls.Menu.size.x,87*hud_scale*.85),"header buttons compact reference scale")
	check(is_equal_approx(drawn_ui.exp_tools.Grab.size.x,74*hud_scale*.85),"tool buttons compact reference scale")
	check(is_equal_approx(rotation_pad.exact_scale,hud_scale*.70),"rotation and freeze controls compact")
	check(drawn_ui.menu_tabs.Settings.get_theme_font_size("font_size")==12,"compact menu tabs")
	var brand:Node=drawn_ui.menu_panel.find_child("CompactBrand",true,false)
	check(brand!=null and brand.find_child("MainMenuWordmark",true,false)!=null and brand.find_child("BrandDivider",true,false)!=null and brand.find_child("MenuTitle",true,false).get_theme_font_size("font_size")==20,"full main menu brand with white divider and compact title")
	await capture("/mnt/data/Reference-UI-Playroom.png")
	var before:float=mobile_hud.offset_left
	drawn_ui.exp_controls.Menu.pressed.emit();await get_tree().create_timer(.4).timeout
	check(drawn_ui.menu_open and drawn_ui.menu_fraction>.99,"menu animated open")
	check(not drawn_ui.fade.visible and drawn_ui.fade.color.a==0.0,"world never dimmed")
	check(drawn_ui.menu_blur.visible and drawn_ui.menu_blur.position==drawn_ui.menu_panel.position and drawn_ui.menu_blur.size==drawn_ui.menu_panel.size,"blur restricted to menu rectangle")
	check(is_equal_approx(float(drawn_ui.menu_blur.material.get_shader_parameter("reveal")),1.0),"blur follows reveal")
	await capture("/mnt/data/Experimental-Light-Menu.png")
	var gradient_style:=drawn_ui.menu_panel.get_theme_stylebox("panel") as StyleBoxTexture
	check(gradient_style!=null and is_equal_approx(gradient_style.modulate_color.a,1.0),"menu background fully revealed")
	var gradient_image:=gradient_style.texture.get_image()
	check(gradient_image.get_pixel(0,0).a>.62 and gradient_image.get_pixel(0,0).a<.66 and gradient_image.get_pixel(140,0).a>.62,"left panel lighter and stable")
	check(gradient_image.get_pixel(180,0).a>gradient_image.get_pixel(215,0).a and gradient_image.get_pixel(215,0).a>gradient_image.get_pixel(245,0).a,"right edge gradually fades across panel")
	check(gradient_image.get_pixel(255,0).a==0.0,"panel edge fully transparent")
	check(drawn_ui.speed_panel.get_theme_stylebox("panel") is StyleBoxFlat,"speed picker remains unchanged")
	check(mobile_hud.offset_left>before+100,"joystick moves beside menu")
	check(drawn_ui.covers(drawn_ui.menu_panel.global_position+Vector2(20,90)),"menu intercepts viewport clicks")
	drawn_ui._category("Commands");check(drawn_ui.menu_rows.get_child(0).text=="Clean Up Blood","blood cleanup command")
	await capture("/mnt/data/Reference-UI-Menu.png")
	drawn_ui.selected_catalog_tab="Scene";drawn_ui._category("Tabs");await get_tree().process_frame;await get_tree().process_frame
	check(drawn_ui.tab_buttons_catalog.size()==tab_index.size(),"all original tabs retained")
	print("CATALOG CHECK ",drawer_tabs.get_parent()==drawn_ui.content_slot," drawer ",drawer.visible," tab ",drawer_tabs.current_tab," expected ",tab_index.Scene," selected ",drawn_ui.selected_catalog_tab)
	check(drawer_tabs.get_parent()==drawn_ui.content_slot and not drawer.visible and drawer_tabs.current_tab==tab_index.Scene,"original tab controls embedded in menu")
	check(drawn_ui.tab_strip.size.x<=drawn_ui.menu_width() and drawn_ui.tab_strip.get_h_scroll_bar().max_value>drawn_ui.tab_strip.size.x,"horizontal strip fits menu and overflows horizontally")
	var strip:ScrollContainer=drawn_ui.tab_strip
	var start:Vector2=strip.global_position+Vector2(strip.size.x*.75,strip.size.y*.5)
	var touch:=InputEventScreenTouch.new();touch.index=71;touch.pressed=true;touch.position=start
	check(drawn_ui.strip_input(touch),"strip captures touch")
	var drag:=InputEventScreenDrag.new();drag.index=71;drag.position=start-Vector2(110,0);drag.relative=Vector2(-110,0)
	drawn_ui.strip_input(drag);touch.pressed=false;touch.position=drag.position;drawn_ui.strip_input(touch)
	print("SWIPE CHECK ",strip.scroll_horizontal," tab ",drawer_tabs.current_tab," expected ",tab_index.Scene)
	check(strip.scroll_horizontal>0 and drawer_tabs.current_tab==tab_index.Scene,"swipe scrolls without activating tab")
	strip.scroll_horizontal=0;await get_tree().process_frame
	var char_button:Button=drawn_ui.tab_buttons_catalog.Character
	var tap_at:Vector2=char_button.get_global_rect().get_center()
	var mouse:=InputEventMouseButton.new();mouse.button_index=MOUSE_BUTTON_LEFT;mouse.pressed=true;mouse.position=tap_at
	check(drawn_ui.strip_input(mouse),"mouse press captured by strip")
	mouse.pressed=false;drawn_ui.strip_input(mouse);await get_tree().process_frame;await get_tree().process_frame
	check(drawer_tabs.current_tab==tab_index.Character and drawn_ui.embedded(),"selecting tab changes embedded full page")
	await capture("/mnt/data/Experimental-Light-Tabs.png")
	drawn_ui._category("Settings");drawn_ui._settings_subpage("Graphics");await get_tree().process_frame;await get_tree().process_frame
	check(drawn_ui.back_row.visible and drawn_ui.menu_rows.get_child_count()>presentation_settings.GROUPS.Graphics.size(),"full graphics options in menu")
	await capture("/mnt/data/Experimental-Light-Graphics.png")
	var old_sun:float=presentation_settings.values.sun
	drawn_ui._change_graphics(.67,"sun");check(is_equal_approx(float(presentation_settings.values.sun),.67),"graphics edits shared persistent settings")
	drawn_ui._change_graphics(old_sun,"sun")
	drawn_ui._graphics_section("Style");check(drawn_ui.menu_rows.get_child_count()==1+presentation_settings.STYLE_NAMES.size(),"all graphics styles")
	drawn_ui._settings_back();drawn_ui._settings_subpage("Music");await get_tree().process_frame
	check(drawer_tabs.current_tab==tab_index.Music and drawn_ui.embedded(),"full original Music page")
	await capture("/mnt/data/Experimental-Light-Music.png")
	drawn_ui._settings_back();drawn_ui._settings_subpage("Game Mode");await get_tree().process_frame
	check(drawer_tabs.current_tab==tab_index.Gamemodes and drawn_ui.embedded(),"full original game mode page")
	check(mode_choices[0].get_theme_color("font_color").r<.9,"mode titles slightly darker than white descriptions")
	await capture("/mnt/data/Reference-UI-Mode.png")
	drawn_ui._settings_back();check(not drawn_ui.embedded() and not drawn_ui.back_row.visible,"back restores Settings catalog and original drawer")
	_open_named("Spawn");await get_tree().process_frame
	check(drawn_ui.embedded() and drawn_ui.category=="Tabs" and drawer_tabs.current_tab==tab_index.Spawn and catalog.expand_button.visible and catalog.catalog_skin,"spawn shortcut opens compact redesigned catalog")
	await get_tree().process_frame;await get_tree().process_frame
	check(catalog.primary_strip.visible and catalog.secondary_strip.visible and not catalog.category_bar.visible,"two horizontal spawn category strips")
	check(catalog.items[0].button.icon!=null and catalog.items[0].button.custom_minimum_size.y>=70,"compact preview height preserved")
	await capture("/mnt/data/Spawnmenu-Compact-New.png")
	var spawn_strip:ScrollContainer=catalog.primary_strip
	var sp:Vector2=spawn_strip.get_global_rect().get_center()
	var st:=InputEventScreenTouch.new();st.index=88;st.pressed=true;st.position=sp
	check(catalog.strip_input(st),"spawn category captures touch")
	var sd:=InputEventScreenDrag.new();sd.index=88;sd.position=sp-Vector2(100,0)
	catalog.strip_input(sd);st.position=sd.position;st.pressed=false;catalog.strip_input(st)
	check(spawn_strip.scroll_horizontal>0 and catalog.category=="Homers","spawn swipe never activates category")
	catalog._primary("Objects");await get_tree().process_frame;await get_tree().process_frame
	var card:Button=catalog.items[0].button
	check(catalog._pick(card.get_global_rect().get_center()).get("kind")=="prop","compact catalog retains drag pick")
	catalog._toggle_expanded();await get_tree().process_frame;await get_tree().process_frame
	check(catalog.expanded and drawn_ui.expanded_spawn_skin and drawer.visible and not drawn_ui.embedded(),"expanded spawn catalog opens in dark drawer")
	check(catalog.primary_strip.visible and catalog.tools_panel.visible and drawer.get_theme_stylebox("panel").bg_color.r<.1,"full spawn dark theme and tools")
	_rotation_tick(0.0)
	check(not mobile_hud.visible and not rotation_pad.visible and drawer.size.x<ui_root.size.x-10 and drawer.position.x>0 and drawer.position.y>0,"inset spawn has visible margins and no overlapping gameplay HUD")
	await capture("/mnt/data/Spawnmenu-Full-New.png")
	catalog._toggle_expanded();await get_tree().process_frame
	check(not catalog.expanded and drawn_ui.embedded() and catalog.catalog_skin,"full catalog returns to compact")
	drawn_ui._category("Settings");check(catalog.expand_button.visible,"classic spawn expansion restored")
	drawn_ui._close_menu();check(not drawn_ui.menu_open and is_equal_approx(mobile_hud.offset_left,before),"menu closes and joystick returns")
	drawn_ui.exp_controls.Reveal.pressed.emit();await get_tree().create_timer(.4).timeout
	check(not drawn_ui.tools_open and not drawn_ui.exp_tools.Grab.visible,"rail hidden")
	drawn_ui.exp_controls.Reveal.pressed.emit();await get_tree().create_timer(.4).timeout
	check(drawn_ui.tools_open and drawn_ui.exp_tools.Remove.visible,"rail revealed")
	drawn_ui.exp_controls.Speed.pressed.emit();check(drawn_ui.speed_panel.visible and drawn_ui.speed_rows.get_child_count()==7,"seven speed choices")
	await capture("/tmp/catalog-Playroom-Round-Speed.png")
	for i in range(drawn_ui.SPEEDS.size()):drawn_ui.speed_rows.get_child(i).pressed.emit();check(is_equal_approx(speed,float(drawn_ui.SPEEDS[i])),"speed "+str(speed))
	drawn_ui._speed(1.0);var prev:bool=running;drawn_ui.exp_controls.Pause.pressed.emit();check(running!=prev,"pause button works");running=false
	var old:bool=free_move;drawn_ui.exp_controls.Camera.pressed.emit();check(free_move!=old,"follow/freecam switches")
	drawn_ui.exp_tools.Push.pressed.emit();check(tool=="Push","original tool callback")
	presentation_settings.values.experimental_ui=false;_update_layout();check(drawn_ui.overlay.visible and not drawn_ui.layer.visible and not mobile_hud.experimental_outline,"classic restored without restart")
	presentation_settings.values.experimental_ui=true;_update_layout()
	# Enter Animator during a Playroom menu animation: it must not leak into the editor.
	drawn_ui.exp_controls.Menu.pressed.emit();_set_session(3);await get_tree().process_frame;await get_tree().process_frame
	check(animator.entered and not drawn_ui.layer.is_visible_in_tree() and not drawn_ui.overlay.is_visible_in_tree(),"Animator has neither gameplay HUD")
	check(not drawn_ui.enabled() and not drawn_ui.menu_open and drawn_ui.menu_fraction==0.0,"Animator excluded from experimental HUD and menu animation")
	check(animator.workspace.header.position==Vector2(8,8) and animator.workspace.rail.position==Vector2(10,62),"Animator original header and left rail positions")
	check(animator.workspace.visual_skin_active and animator.panel.get_theme_stylebox("panel").corner_radius_top_left==0,"Animator experimental skin only")
	check(animator.workspace.skin_blurs[animator.panel].visible,"Animator timeline blur")
	check(animator.workspace.toggle.get_parent().visible and animator.workspace.tools.visible,"Animator original toolbar toggle")
	check(absf(animator.workspace.buttons["Pose"].rotation-GlassUI.tilt("Grab"))<.001,"Animator original artwork tilt")
	check(not mobile_hud.experimental_outline and not mobile_hud.visible,"Animator normal mode no experimental touch controls")
	animator.choose_tool("Camera");await get_tree().process_frame
	check(mobile_hud.visible and mobile_hud.joystick_only and not mobile_hud.experimental_outline and mobile_hud.actions.is_empty() and mobile_hud.offset_left==72.0,"Animator original joystick only in Freecam")
	await capture("/tmp/catalog-Animator-Round-Regression.png")
	animator.choose_tool("Pose");check(animator.freecam_enabled and mobile_hud.visible,"switching Animator tool preserves Freecam")
	animator.choose_tool("Camera");check(not mobile_hud.visible,"Animator camera toggle hides joystick")
	presentation_settings.values.experimental_ui=false;_update_layout();check(not drawn_ui.layer.visible and not drawn_ui.overlay.visible and not mobile_hud.experimental_outline,"Animator unchanged with experimental setting off");check(not animator.workspace.visual_skin_active and animator.panel.get_theme_stylebox("panel").corner_radius_top_left==7,"classic Animator restored")
	presentation_settings.values.experimental_ui=true;_update_layout();_set_session(0);await get_tree().process_frame
	check(drawn_ui.layer.visible and mobile_hud.experimental_outline,"Playroom compact HUD returns after Animator")
	await capture("/tmp/catalog-Playroom-Round-Joystick-Return.png")
	_set_session(5);await get_tree().process_frame;await get_tree().process_frame
	check(session_mode==5 and mobile_hud.experimental_outline and mobile_hud.sandbox_mode,"player sandbox inherits experimental touch skin")
	check(mobile_hud.actions.has("Jump") and mobile_hud.actions.has("Run"),"player retains jump and run actions")
	await capture("/mnt/data/Player-Ergonomic-Offboard.png")
	_check_ergonomic("offboard")
	_set_session(0);await get_tree().process_frame
	# Exercise actual Player Sandbox touch layout, with both movement and combat controls.
	_set_session(2);await get_tree().process_frame;await get_tree().process_frame
	check(session_mode==2 and mobile_hud.experimental_outline and mobile_hud.sandbox_mode,"Player Sandbox uses experimental control styling")
	check(mobile_hud.actions.has("Jump") and mobile_hud.actions.has("Camera"),"Player Sandbox retains jump and player camera")
	await capture("/mnt/data/Player-Ergonomic-Physical.png")
	_check_ergonomic("physical")
	mobile_hud.update_context("Fists","Grab",false,false);_check_ergonomic("physical fists")
	mobile_hud.update_context("Physgun","Grab",true,false);_check_ergonomic("physical physgun")
	mobile_hud.update_context("Gun","Grab",false,false);_check_ergonomic("physical gun")
	mobile_hud.left_handed=true;mobile_hud._layout();_check_ergonomic("left-handed gun")
	mobile_hud.left_handed=false;mobile_hud._layout()
	presentation_settings.values.experimental_ui=false;_update_layout();check(not mobile_hud.experimental_outline,"Player Sandbox classic skin restored")
	presentation_settings.values.experimental_ui=true;_set_session(0);_update_layout()
	var editor=preload("res://scripts/dedicated_editor.gd").new();add_child(editor);editor.setup(self,null);editor.root.show();editor._apply_outline()
	check(editor.outline_active and editor.outline_rail.anchor_left==1.0 and editor.fly_pad.experimental_outline,"standalone map editor outline rail and stick")
	check(editor.rotate_pad.experimental and not editor.rotate_pad.show_freeze,"map editor directional rotation uses exact shell with its own freeze panel")
	editor._toggle_outline_tools();await get_tree().create_timer(.35).timeout;check(not editor.outline_rail.visible,"map editor rail can collapse")
	editor._toggle_outline_tools();await get_tree().create_timer(.35).timeout;check(editor.outline_rail.visible,"map editor rail can reveal")
	presentation_settings.values.experimental_ui=false;editor._apply_outline();check(not editor.outline_active and editor.outline_rail.anchor_left==0.0,"map editor classic layout restored")
	editor.queue_free()
	print("RESULT ",count-failed,"/",count," passed");get_tree().quit(failed)

func _check_ergonomic(label:String)->void:
	var hud=mobile_hud
	var clear:=true
	for a in hud.actions:
		var data:Array=hud.actions[a];var at:Vector2=data[0];var r:float=data[1]
		if hud.hit(hud.get_global_rect().position+at)!=a:clear=false;print("HIT COLLISION ",label," ",a)
		if at.distance_to(hud.center)<r+hud.radius:clear=false;print("STICK OVERLAP ",label," ",a)
		for b in hud.actions:
			if a>=b:continue
			var other:Array=hud.actions[b]
			if at.distance_to(other[0])<r+float(other[1])+3:clear=false;print("OVERLAP ",label," ",a," ",b)
	check(clear,"separated ergonomic controls "+label)
