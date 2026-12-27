# Originally made by R_4d.
extends Node3D
## Godot displays native Delirium transforms. There are NO Godot rigid bodies for Homer.
const PhysicalBinding = preload("res://scripts/physical_binding.gd")
const ZUP := Quaternion(Vector3.RIGHT, -PI / 2.0)
const MAX_AGENTS := 128
const CityMap=preload("res://scripts/living_city.gd")
var city
var actor_lod:Dictionary={}
var lod_next:float=0.0
const MobileControls = preload("res://scripts/mobile_controls.gd")
const PlayerSandbox = preload("res://scripts/player_sandbox.gd")
const SandboxWeaponFX=preload("res://scripts/sandbox_weapon_fx.gd")
const BevyFire=preload("res://scripts/bevy_fire.gd")
var fire_system
const EditorUI=preload("res://scripts/editor_theme.gd")
const SpawnCatalog = preload("res://scripts/spawn_catalog.gd")
var catalog
var phoria_addons=preload("res://scripts/phoria_addons.gd").new()
var creator_mods=preload("res://scripts/creator_mods.gd").new()
var rig_idle_driver=preload("res://scripts/rig_idle_driver.gd").new()
var creator_studio
func open_creator_studio(kind:String)->void:
	if is_instance_valid(creator_studio):return
	if lan!=null and (lan.is_client() or lan.ready_for_clients):_set_status("Creator Studio is local-only");return
	_cancel_physical_controls();_end_pointer();_cancel_click_walk()
	creator_studio=preload("res://scripts/creator_studio.gd").new()
	creator_studio.open(self,creator_mods,kind)
var session_mode:=0 # 0 Playroom, 1 GTA Hero, 2 Physical Homer, 3 Animator, 4 Skate 3, 5 Sandbox Player
const SESSION_NAMES=["Playroom","Retired","Physical Homer","Animator","Skate 3","Sandbox Player Mode"]
const PlayerMotion=preload("res://scripts/als_port/player_motion.gd")
const SandboxMeat=preload("res://scripts/hall_of_meat.gd")
const PlayerVitals=preload("res://scripts/player_vitals.gd")
const LanServer=preload("res://scripts/lan_server.gd")
var sandbox_meat
var player_vitals
var lan
var player_motion
const GestureWheel = preload("res://scripts/gesture_wheel.gd")
var gesture_wheel
var mode_choices:Dictionary={}
var mode_picker_status:Label
const SkateMode=preload("res://scripts/skate_mode.gd")
var skate
const Animator=preload("res://scripts/animator.gd")
var animator
var map_maker
var map_panel:VBoxContainer
var native_static_mesh:=false
var loading_animator_scene:=false
const MAX_PROPS := 40
const Recovery = preload("res://scripts/animated_motion.gd")
const Awareness = preload("res://scripts/delirium_awareness.gd")
const Morpheme = preload("res://scripts/morpheme_assist.gd")
const Face = preload("res://scripts/face.gd")
const ImpactFX = preload("res://scripts/impact_fx.gd")
const FloatingWeapon=preload("res://scripts/floating_weapon.gd")
const DrawnUI=preload("res://scripts/experimental_ui.gd")
var drawn_ui
var click_walk_id:=-1
var click_walk_point:=Vector3.INF
var gun_two_hands:=true
var gun_aim_strength:=0.94
var gun_audio_db:=-12.0
var combat_pace:=2.0
const Injuries=preload("res://scripts/homer_injuries.gd")
var injuries
const VoxelDamage=preload("res://scripts/voxel_damage.gd")
const TAXI_MODEL = "res://assets/taxi.glb"
const TaxiVehicle = preload("res://scripts/taxi_vehicle.gd")
var runtime
var sandbox
var monsters=preload("res://scripts/monster_sandbox.gd").new(self)
var player_mode := false
var mode_button: Button
var mode_title: Label
var sandbox_toolbar: HBoxContainer
var sandbox_state: Label
var rig: Array = []
var agents: Dictionary = {}
var props: Array[RigidBody3D] = []
var static_boxes: Array[Dictionary] = []
var cam: Camera3D
var base_camera_fov:float=55.0
var fp_fov_override:bool=false
var target := Vector3(0, 0.9, 0)
var yaw := 0.35
var pitch := 0.18
var distance := 4.8
var selected := -1
var upright_assist_id: int = -1
var tool := "Grab"
var revamp_fx=preload("res://scripts/revamp_explosion_fx.gd").new()
var revamp_tools=preload("res://scripts/playroom_revamp_tools.gd").new()
var revamp_move_basis:=Basis.IDENTITY
var revamp_move_offset:=Vector3.ZERO
var revamp_move_frozen:=false
var revamp_shake:=0.0
var revamp_blast_ground:Dictionary={}
var revamp_blast_radius:=3.0
var revamp_blast_strength:=40.0
var follow := true
var running := true
var single_step := false
var accumulator := 0.0
var speed := 1.0
var view_touches: Dictionary = {}
var control_touches: Dictionary = {}
var grab_touch := -1
var pending_touch := -1
var move_touch := -1
var touch_stick := Vector2.ZERO
var mobile_hud
var touch_seen := false
var mobile_controls_enabled := true
var mobile_top: PanelContainer
var mobile_mode_button: Button
var mobile_menu_button: Button
var mobile_pause_button: Button
var desktop_bottom_controls: HBoxContainer
var mobile_stats: Label
var reduced_shot_force := false
var drag_id := -1
var drag_part := -1
var drag_depth := 3.0
var drag_prop: RigidBody3D
var grab_prop_local:=Vector3.ZERO
var rotation_pad
var drag_goal := Vector3.ZERO
var pointer := Vector2.ZERO
var queued_pointer := false
var queued_ray_origin := Vector3.ZERO
var queued_ray_direction := Vector3.FORWARD
var mouse_down := false
var sandbox_free_cursor:=false
var sandbox_drag_look:=false
var body_parts_tool

var status: Label
var agent_label: Label
var message_picker: OptionButton
var parameter_picker: OptionButton
var message_line: LineEdit
var help_label: Label
var stick := Vector2.ZERO
var stick_buttons: Dictionary = {}
var live_ms := 0.0
var opti_perf_hud:CanvasLayer
var native_live_ms:=0.0
var host_live_ms:=0.0
var perf_clock:=0.2
var physics_steps_live:=0
var hud: CanvasLayer
var strength := 35.0
var material_body: StandardMaterial3D
var floor_material: StandardMaterial3D
var showcase_floor:ShaderMaterial
var showcase_sky:Sky
var traction_tick:=0
var floor_visual:MeshInstance3D
var shared_body_meshes:Dictionary={}
var soft_shadow_material:StandardMaterial3D
var soft_shadow_mesh:PlaneMesh
var block_shadow_material:StandardMaterial3D
var ao_clock:=0.0
var screen_ao:MeshInstance3D
var screen_ao_active:=false
var contact_shadows:=true
var studio_prop_shadows_only:=false
var contact_shadow_opacity:float=1.0
var contact_shadow_tint:Color=Color.WHITE
var contact_shadow_body_size:float=1.0
var contact_shadow_foot_size:float=1.0
var contact_shadow_prop_size:float=1.0
var contact_shadow_fade:float=1.0
var contact_shadow_offset:float=1.0
var contact_shadow_height:float=1.0
var render_scale:=0.65 if OS.has_feature("mobile") else 1.0
var box_cache_count:=-1
var prop_box_packets:Dictionary={}
# Static collision prefix is reused until the exact transforms or extents change.
# Native collision order, precision and dynamic packets are unchanged.
var static_box_signature:Array=[]
var static_box_data:=PackedFloat32Array()
var static_box_spins:=PackedFloat32Array()
var static_box_kinds:=PackedFloat32Array()
var static_box_masses:=PackedFloat32Array()
var box_cache:PackedFloat32Array=PackedFloat32Array()
var box_cache_spins:PackedFloat32Array=PackedFloat32Array()
var box_cache_kinds:PackedFloat32Array=PackedFloat32Array()
var box_cache_mass:PackedFloat32Array=PackedFloat32Array()
var dynamic_box_ready:bool=false
var box_owners:Array=[]
var environment: Environment
var key_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var grid_visual: MeshInstance3D
var scene_nodes: Array[Node3D] = []
var stage := "Room"
const PlayroomMaps=preload("res://scripts/playroom_maps.gd")
const ExpandedPlayroom=preload("res://scripts/expanded_playroom.gd")
var playroom_floor:ShaderMaterial
var recovery
var exact_character := false
var character_profile := "gta1040"
var face
var impact_fx
var impact_response
var voxel_damage
var floating_weapon
var floating_aim:=true
var floating_fixed:=false
var voxel_enabled:=true
var voxel_scale:=1.0
var ped_colors := 0
var body_alpha := 1.0
var faction_colors:=false
var show_bones:=false
var skeleton_style:=0 # upstream Lines, Muscles, Stick, Simple, Sticks only
var bone_only:=false
var debug_opacities: Array[float]=[1.0,1.0,1.0,1.0,1.0,1.0]
var debug_body_opacities:Array[float]=[0.55,0.55,0.55,0.55,0.55,0.55]
var previous_debug_style:int=0
var debug_body_slider:HSlider
var overlay_opacity_slider:HSlider
var shader_editor
var shader_panel:VBoxContainer
var floor_extent:float=100.0
var prop_traction:float=1.0
var body_shader_overrides:Dictionary={}
var bone_meshes:Dictionary={}
var bone_skin=preload("res://scripts/bone_skin.gd").new()
var grab_spring:=40.0
var grab_damping:=9.0
var grab_max:=25.0
var grab_length:=0.045
var homer_grab_force:=420.0
var homer_grab_response:=18.0
var homer_grab_damping:=24.0
var grab_anchor_local:=Vector3.ZERO
var grab_smoothed:=Vector3.ZERO
var grab_soft:=true
var drag_is_soft:=false
var taxi_speed:=14.0
var invert_camera_x:=false
var invert_camera_y:=false
var freecam_speed:=4.5
var morpheme_weight:=0.55
var morpheme_leg_weight:=0.48
var morpheme_gaze:=true
var morpheme_mode:=0
var morpheme_mode_picker:OptionButton
var support_stable:Dictionary={}
var native_pose_previous:Dictionary={}
var native_release_until:Dictionary={}
var native_move_inputs:Dictionary={}
var wilma_idle_owned:Dictionary={}
var blood_enabled:=true
var native_following:Dictionary={}
var advisor_ticks:=0
var native_hazard_only:=false
var native_recovery_assist:=true
var face_clock := 0.0
var sandbox_weapon_picker:OptionButton
var weapon_picker:OptionButton
var weapon_idx:=-1
var infinite_health:=true
var damage_mode:=true
var hit_marks: Dictionary = {}
var original_numbers := false
var number_profile := "gta1040-expanded"
var gta_task_holds:Dictionary = {}
var gta_tase_time:float = 2.0
var number_profile_label: Label
var character_profile_label: Label
var morpheme
var awareness_controller
var fighting_disabled:=false
var sdk_native_hazards:=true
var sdk_animals:Dictionary={}
var animal_drag_id:int=-1
var animal_drag_part:int=-1
var animal_drag_local:=Vector3.ZERO
var animal_drag_last:=Vector3.ZERO
var animal_drag_smooth:=Vector3.ZERO
var animal_contact_limits:Dictionary={}
var awareness_options:Dictionary={"native_network":true,"awareness":true,"hazard_avoidance":true,"airborne_balance":true,"airborne_balance_delay":1.0,"compact_reach":0.34,"compact_spacing":0.085,"low_curl":0.30,"protect_head":true,"balance_restore":true,"air_recovery":true,"air_upright":0.64,"air_max_impact":9.5,"air_max_spin":4.0,"air_pose_strength":0.42,"air_blend_time":0.45,"balance_look":true,"ledge_enabled":true,"prediction":0.95,"brace_range":0.85,"protect_time":0.18,"observe_time":0.55,"look_hold":0.75,"attention_duration":1.05,"attention_cooldown":4.0,"arm_response_weight":0.58,"torso_response_weight":0.36,"arm_response_blend":0.18,"arm_release_time":0.42,"look_down":0.20,"protect_speed":0.65,"support_margin":0.22,"look_speed":0.35,"restore_delay":1.0,"grab_reach":0.85,"grab_strength":600.0,"pedal_radius":0.30,"pedal_speed":8.0,"pedal_stiffness":10.0}
var auto_recovery := true
var auto_hazard := true
var hazard_look := true
var hazard_brace := true
var hazard_dodge := false
var hazard_time := 0.0
var hazard_cooldowns: Dictionary = {}
var balance_cooldowns: Dictionary = {}
var native_balance_assist := true
var native_hazard_assist := true
var step_assist_base:Dictionary={}
var extra_flags := 447
var taxi  # TaxiVehicle instance; keep script methods available
var taxi_drive := false
var taxi_player_health:float=-1.0
var taxi_holds:Dictionary={}
var taxi_hold_strength:=600.0
var taxi_hold_reach:=1.0
var taxi_hold_duration:=15.0
var taxi_handbrake:=false
var taxi_test_pending:Dictionary={}
var log_view: RichTextLabel
var log_lines: Array[String] = []
var drawer: PanelContainer
var drawer_tabs: TabContainer
var native_assist_status: Label
var free_move := false
var picked_floor := Vector3.ZERO
var has_floor_point := false
var dedicated_editor_active:bool=false
var frontend_active:bool=true
var frontend_input_blocked:bool=false
var presentation_settings
var playroom_graphics_toggle:CheckButton
var frontend
var menu_runtime # Dedicated native preview world; never registered in gameplay agents.
const PresentationSettings=preload("res://scripts/presentation_settings.gd")
const MainMenu=preload("res://scripts/main_menu.gd")
var shadows := true
var show_grid := false
var strength_scale := 1.0
var tool_label: Label
var mobile_status := ""
var render_view: SubViewport
var render_image: TextureRect
var nav_buttons: Dictionary = {}
var tab_index: Dictionary = {}
var dock_width := 340.0
var ui_root: Control
var dock_title: Label
var dock_state: Label
var pause_button: Button
var tool_buttons: Dictionary = {}
var param_current: Label
var param_value_edit: LineEdit
var part_inspector: RichTextLabel
var part_choice: OptionButton
var sim_elapsed := 0.0
var shot_force := 140.0
var camera_sensitivity := 1.0
var camera_slide := Vector2.ZERO
var freecam_velocity := Vector3.ZERO
var native_messages: Array[String] = []
var native_walk_enabled:=true
var gta_task_profile_active:=false
var gta_task_profile_label:Label
var native_walk_aim:Dictionary={}
var automatic_freefall:=true
var freefall_height:=1.75
var freefall_speed:=2.2
var freefall_actors:Dictionary={}
var freefall_cooldown:Dictionary={}
var morpheme_editor_behavior:OptionButton
var morpheme_editor_slot:OptionButton
var morpheme_editor_value:LineEdit
var morpheme_editor_info:Label
var morpheme_editor_data:PackedFloat32Array
var morpheme_joint:OptionButton
var morpheme_joint_slot:OptionButton
var morpheme_joint_value:LineEdit
var morpheme_joint_data:PackedFloat32Array
var task_profile_view:RichTextLabel

var behavior_search: LineEdit
var native_status: Label
var inspect_clock := 0.0
var last_tool := "Grab"
var ui_hidden := false
var dock_visible := true
var top_panel: PanelContainer
var bottom_panel: PanelContainer
var toggle_dock_button: Button
var last_view_size := Vector2i.ZERO
var release_after_pick := false
var orbit_mouse := false
var restore_ui_button: Button


const RadicalPark=preload("res://scripts/radical_skate_park.gd")
const SkatePark=preload("res://scripts/skate_park.gd")
const ComplexMechanisms=preload("res://scripts/complex_mechanisms.gd")
var mechanisms

func _ready() -> void:
	get_tree().root.set_layout_direction(Window.LAYOUT_DIRECTION_LTR)
	var startup_begin:int=Time.get_ticks_msec()
	presentation_settings=PresentationSettings.new()
	# Migrate the previous Pastel default once; subsequent user choices persist.
	var saved_graphics:=ConfigFile.new()
	if saved_graphics.load(PresentationSettings.PATH)!=OK or (int(saved_graphics.get_value("meta","revamp_style_revision",0))<1 and presentation_settings.style_index()==2):
		presentation_settings.select_style(PresentationSettings.STUDIO_STYLE)
		presentation_settings.save()
	GlassUI.set_blur_enabled(bool(presentation_settings.values.ui_blur))
	# Schedule the frontend even if a native SDK fails to initialize.
	if DisplayServer.get_name()=="headless" or "--studio-direct" in OS.get_cmdline_user_args():frontend_active=false
	else:call_deferred("_initialize_frontend")
	Engine.max_fps = 30 if OS.has_feature("mobile") else 60
	# At 30 FPS two 60 Hz steps are normal; allow one extra catch-up step.
	# Avoid an unbounded CPU backlog on a thermally constrained phone.
	if OS.has_feature("mobile"):Engine.max_physics_steps_per_frame=3
	fred_skin.set_enabled(selected_model=="Fred")
	_build_world()
	catalog=SpawnCatalog.new(self)
	animator=Animator.new(self)
	var maker_script:Script=load("res://scripts/map_maker.gd")
	if maker_script!=null and maker_script.can_instantiate():map_maker=maker_script.new(self)
	else:print("Map maker script unavailable; base game can still start")
	skate=SkateMode.new(self)
	mechanisms=ComplexMechanisms.new(self)
	_build_ui()
	mechanisms.install_hud()
	print("Delirium startup: world and UI ",Time.get_ticks_msec()-startup_begin," ms")
	if not ClassDB.class_exists("DeliriumRuntime"):
		_set_status("Native ARM64 bridge could not load. Check Godot version and library loader errors. No substitute physics is used.")
		return
	runtime = ClassDB.instantiate("DeliriumRuntime")
	# 0.72 defaults to the reconstructed reference from the user's 1.0.4.0 resources.
	# Each profile is loaded before native initialization; the SDK caches its rig globally.
	if FileAccess.file_exists("user://character-profile-072.txt"):
		character_profile = FileAccess.get_file_as_string("user://character-profile-072.txt").strip_edges()
	if character_profile not in ["gta1040", "mixed", "stock"]:
		character_profile = "gta1040"
	var asset_profile := "res://assets/homer-gta1040.json"
	if character_profile == "stock": asset_profile = "res://assets/homer-original.json"
	elif character_profile == "mixed": asset_profile = "res://assets/homer-gtaiv.json"
	exact_character = character_profile != "stock"
	var character_text := FileAccess.get_file_as_string(asset_profile)
	var parsed = JSON.parse_string(character_text)
	if not parsed is Dictionary or not parsed.has("build") or parsed["build"].size() != 21:
		_set_status("Character profile invalid; using No-Game fallback before SDK initialization")
		character_profile = "stock"
		exact_character = false
		character_text = FileAccess.get_file_as_string("res://assets/homer-original.json")
		parsed = JSON.parse_string(character_text)
	if not parsed is Dictionary or not parsed.has("build") or parsed["build"].size() != 21:
		_set_status("Native character data is invalid")
		runtime = null
		return
	rig = parsed["build"]
	if body_parts_tool!=null:body_parts_tool.populate()
	var task_path := ""
	if not FileAccess.file_exists("user://stock-task-profile.txt"):
		var task_file := FileAccess.open("user://gta-taskParams.txt",FileAccess.WRITE)
		if task_file != null:
			task_file.store_string(FileAccess.get_file_as_string("res://assets/gtaiv/taskParams.txt"));task_file.close()
			task_path = ProjectSettings.globalize_path("user://gta-taskParams.txt")
	var executable := FileAccess.get_file_as_string("user://gta-exe-path.txt").strip_edges() if exact_character and FileAccess.file_exists("user://gta-exe-path.txt") else ""
	if FileAccess.file_exists("user://number-profile-073.txt"):
		number_profile = FileAccess.get_file_as_string("user://number-profile-073.txt").strip_edges()
	if number_profile not in ["gta1040-expanded", "gta1040-candidates", "gta1040", "experimental", "matched", "stock"]:
		number_profile = "gta1040-expanded"
	var number_text := ""
	if number_profile != "stock":
		number_text = FileAccess.get_file_as_string("res://assets/gtaiv/number_profiles/" + number_profile + ".txt")
		if number_text.is_empty():
			number_profile = "stock"
	if runtime == null:return
	var native_begin:int=Time.get_ticks_msec()
	var initialized:bool=runtime.initialize_assets(character_text,task_path,executable,number_text)
	gta_task_profile_active=initialized and not task_path.is_empty()
	if not initialized and not task_path.is_empty():
		_set_status("GTA task profile rejected: "+str(runtime.last_error())+"; trying SDK defaults")
		initialized=runtime.initialize_assets(character_text,"",executable,number_text)
	if not initialized:
		_set_status("Native startup failed: "+str(runtime.last_error()));return
	if gta_task_profile_label!=null:gta_task_profile_label.text="Original GTA IV task file accepted" if gta_task_profile_active else "SDK default task profile"
	# Configure the preview with the exact accepted SDK profile, before any gameplay actor exists.
	# One separate runtime owns its own world/agent array; never step gameplay from the menu.
	if frontend_active:
		menu_runtime=ClassDB.instantiate("DeliriumRuntime")
		if menu_runtime==null or not menu_runtime.initialize_assets(character_text,task_path if gta_task_profile_active else "",executable,number_text):
			push_warning("Native menu preview unavailable; keeping the static rig")
			menu_runtime=null
	print("Delirium startup: native initialization ",Time.get_ticks_msec()-native_begin," ms")
	original_numbers=runtime.original_numbers()
	if number_profile_label != null:
		number_profile_label.text = "Active at launch: " + _number_profile_status() + " | SDK missing slots: " + str(runtime.missing_numbers())
	if character_profile_label != null:
		character_profile_label.text = "Active: " + _character_profile_status()+ (" / GTA IV tasks" if gta_task_profile_active else " / SDK tasks")
	var weapon_path:="user://gta-WeaponInfo.xml"
	var weapon_file:=FileAccess.open(weapon_path,FileAccess.WRITE)
	if weapon_file!=null:
		weapon_file.store_string(FileAccess.get_file_as_string("res://assets/gtaiv/WeaponInfo.xml"));weapon_file.close()
		var loaded:int=runtime.load_weapons(ProjectSettings.globalize_path(weapon_path))
		if loaded>=0:
			for i in range(runtime.weapon_count()):
				var weapon_name:String=str(runtime.weapon_name(i));weapon_picker.add_item(weapon_name,i)
				if is_instance_valid(sandbox_weapon_picker) and weapon_name.to_upper().trim_prefix("WEAPON_") in SandboxWeaponFX.SUPPORTED:sandbox_weapon_picker.add_item(weapon_name,i)
			weapon_picker.select(0)
			for i in range(runtime.weapon_count()):
				if str(runtime.weapon_name(i)).to_lower().contains("pistol"):
					weapon_idx=i;weapon_picker.select(i+1)
					if is_instance_valid(sandbox_weapon_picker):
						for j in range(sandbox_weapon_picker.item_count):
							if sandbox_weapon_picker.get_item_id(j)==i:sandbox_weapon_picker.select(j);break
					break
	face = Face.new()
	impact_fx = ImpactFX.new(self)
	impact_response=preload("res://scripts/impact_response.gd").new(self)
	voxel_damage=VoxelDamage.new()
	injuries=Injuries.new(self)
	floating_weapon=FloatingWeapon.new();add_child(floating_weapon);floating_weapon.hide()
	for p in rig:
		part_choice.add_item(str(p["name"]))
	recovery = Recovery.new(runtime,rig,character_profile == "gta1040")
	recovery.world=get_world_3d()
	sandbox=PlayerSandbox.new(self)
	player_motion=PlayerMotion.new(self)
	sandbox_meat=SandboxMeat.new(self);sandbox_meat.continuous=true
	var vitals_layer:=CanvasLayer.new();vitals_layer.layer=90;add_child(vitals_layer)
	player_vitals=PlayerVitals.new();vitals_layer.add_child(player_vitals);player_vitals.setup(self)
	lan=LanServer.new();lan.name="LanServer";add_child(lan);lan.setup(self)
	recovery.player_view_owner=sandbox.player_tools
	fire_system=BevyFire.new(self)
	if shader_editor!=null:shader_editor.add_fire_controls()
	morpheme = Morpheme.new(runtime,rig)
	awareness_controller=Awareness.new(self)
	for key in awareness_options:awareness_controller.set(key,awareness_options[key])
	for i in range(runtime.behavior_count()):
		native_messages.append(str(runtime.behavior_name(i)))
		message_picker.add_item(native_messages.back(), i)
	if message_picker.item_count > 0:
		message_picker.select(0)
		_choose_message(0)
	_sync_static_mesh()
	_sync_boxes()
	_spawn_homer()
	_set_runtime_mode(morpheme_mode)
	if skate!=null:skate.prepare_loading()
	if parameter_picker.selected>=0: _choose_parameter(parameter_picker.selected)
	_set_status("Open Delirium++ %s | ABI %s | %s | %s" % [runtime.core_version(),runtime.sdk_version(),_character_profile_status(),_number_profile_status()])
	if presentation_settings.style_index()!=0:presentation_settings.apply_graphics(self)
	print("Delirium startup: ready ",Time.get_ticks_msec()-startup_begin," ms")

func _material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.96
	m.metallic_specular=0.15
	return m

func _build_world() -> void:
	material_body = _material(Color(0.26,0.38,0.76))
	floor_material = _material(Color(0.46,0.48,0.51))
	var env := Environment.new()
	environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.78,0.79,0.81)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66,0.78,1.0)
	env.ambient_light_energy = 0.43
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	key_light = sun
	sun.rotation_degrees = Vector3(-45,-35,0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 18.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 0.35
	sun.shadow_blur=1.6
	add_child(sun)
	fill_light = DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-22,125,0)
	fill_light.light_color = Color(0.66,0.78,1.0)
	fill_light.light_energy = 0.30
	add_child(fill_light)
	_box_static(Vector3(0,-0.15,0),Vector3(100,0.3,100),floor_material,false)
	floor_visual=get_child(get_child_count()-1).get_child(1) as MeshInstance3D
	floor_visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	showcase_floor=ShaderMaterial.new();showcase_floor.shader=preload("res://assets/showcase/floor.gdshader")
	showcase_sky=Sky.new()
	var sky_material:=ProceduralSkyMaterial.new()
	sky_material.sky_top_color=Color(0.98,0.98,0.98);sky_material.sky_horizon_color=Color(0.98,0.98,0.98)
	sky_material.ground_horizon_color=Color(0.98,0.98,0.98);sky_material.ground_bottom_color=Color(0.98,0.98,0.98)
	sky_material.sun_angle_max=0.0
	showcase_sky.sky_material=sky_material
	soft_shadow_mesh=PlaneMesh.new();soft_shadow_mesh.size=Vector2.ONE
	soft_shadow_material=StandardMaterial3D.new()
	soft_shadow_material.albedo_texture=preload("res://assets/showcase/contact.png")
	soft_shadow_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	soft_shadow_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	soft_shadow_material.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	soft_shadow_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	block_shadow_material=soft_shadow_material.duplicate() as StandardMaterial3D
	block_shadow_material.albedo_texture=preload("res://assets/showcase/block_contact.png")
	var grid_mat:=ShaderMaterial.new();grid_mat.shader=preload("res://assets/showcase/antialiased_grid.gdshader");grid_mat.render_priority=-10
	var grid:=PlaneMesh.new();grid.size=Vector2(100,100)
	var grid_node:=MeshInstance3D.new();grid_node.mesh=grid;grid_node.material_override=grid_mat;grid_node.position.y=0.005
	grid_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid_visual = grid_node
	add_child(grid_node)
	_set_stage("Room")
	presentation_settings.lighting(environment,key_light,fill_light,floor_material)
	presentation_settings.material(material_body)
	grid_visual.hide()
	_refresh_shadow_mode()
	cam = Camera3D.new()
	cam.fov = 55
	cam.near = 0.08
	cam.far = 180
	add_child(cam)
	cam.current = true
	_update_camera()

func _box_static(p:Vector3,size:Vector3,mat:Material,send_native:bool) -> void:
	var b := StaticBody3D.new()
	b.position = p
	var surface:=PhysicsMaterial.new();surface.friction=1.0;surface.rough=true
	b.physics_material_override=surface
	add_child(b)
	var sh := BoxShape3D.new()
	sh.size = size
	var col := CollisionShape3D.new()
	col.shape = sh
	b.add_child(col)
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if send_native and mat is StandardMaterial3D and presentation_settings!=null and stage in presentation_settings.BASEPLATE_MAPS and mat!=floor_material:
		var tint:StandardMaterial3D=mat.duplicate();tint.albedo_color=presentation_settings.baseplate_color(p,size);tint.roughness=0.88;mi.material_override=tint
		mi.set_meta("baseplate_block",tint)
	b.add_child(mi)
	if send_native:
		b.set_meta("half",size*0.5)
		static_boxes.append({"node":b,"half":size*0.5})
		scene_nodes.append(b)
		if absf(p.y-size.y*0.5)<0.08:
			var shade:=_new_ao_shadow(b,block_shadow_material)
			shade.top_level=true
			shade.global_position=Vector3(p.x,0.020,p.z)
			_ao_scale(shade,Vector3(size.x+0.12,1.0,size.z+0.12),"prop");_ao_fade(shade,0.0)
			_ao_supported(shade,true)

func _set_screen_ao(enabled:bool,mobile_quality:bool=OS.has_feature("mobile"))->void:
	# Depth-based AO on Compatibility, with a smaller sample budget on mobile.
	var renderer:String=RenderingServer.get_current_rendering_method()
	var use_custom:bool=enabled and renderer=="gl_compatibility"
	screen_ao_active=enabled and renderer in ["gl_compatibility","forward_plus"]
	if use_custom and not is_instance_valid(screen_ao):
		screen_ao=MeshInstance3D.new();screen_ao.name="ScreenSpaceAO"
		var quad:=QuadMesh.new();quad.size=Vector2(2,2);screen_ao.mesh=quad
		var mat:=ShaderMaterial.new();mat.shader=preload("res://assets/showcase/contact_ssao.gdshader");mat.render_priority=100
		screen_ao.material_override=mat;screen_ao.extra_cull_margin=16384.0
		screen_ao.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(screen_ao)
	if is_instance_valid(screen_ao):
		var ao_mat:ShaderMaterial=screen_ao.material_override
		ao_mat.set_shader_parameter("mobile_quality",mobile_quality)
		screen_ao.visible=use_custom
	_refresh_shadow_mode()

func _new_ao_shadow(parent:Node3D,mat:StandardMaterial3D)->MeshInstance3D:
	var shade:=MeshInstance3D.new()
	shade.mesh=soft_shadow_mesh;shade.material_override=mat.duplicate() as StandardMaterial3D
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shade);shade.add_to_group("showcase_contact_ao")
	shade.hide();shade.set_meta("ao_supported",false)
	return shade

func _ao_fade(shade:MeshInstance3D,amount:float)->void:
	# Material alpha works in GL Compatibility; GeometryInstance transparency does not.
	shade.set_meta("ao_fade",amount)
	var m:StandardMaterial3D=shade.material_override
	var tint:Color=contact_shadow_tint
	var color:=Color(tint.r,tint.g,tint.b,clampf((1.0-clampf(amount*contact_shadow_fade,0.0,1.0))*contact_shadow_opacity,0.0,1.0))
	if not m.albedo_color.is_equal_approx(color):m.albedo_color=color
func _ao_scale(shade:MeshInstance3D,base:Vector3,kind:String)->void:
	shade.set_meta("ao_base_scale",base);shade.set_meta("ao_kind",kind)
	var factor:float=contact_shadow_body_size if kind=="body" else contact_shadow_foot_size if kind=="foot" else contact_shadow_prop_size
	var wanted:=Vector3(base.x*factor,base.y,base.z*factor)
	if not shade.scale.is_equal_approx(wanted):shade.scale=wanted
func _refresh_contact_tuning()->void:
	for node in get_tree().get_nodes_in_group("showcase_contact_ao"):
		var shade:MeshInstance3D=node as MeshInstance3D
		if shade==null:continue
		_ao_fade(shade,float(shade.get_meta("ao_fade",0.0)))
		if shade.has_meta("ao_base_scale"):_ao_scale(shade,shade.get_meta("ao_base_scale"),str(shade.get_meta("ao_kind","prop")))
	_refresh_shadow_mode()

func _ao_supported(shade:MeshInstance3D,on:bool)->void:
	if bool(shade.get_meta("ao_supported",false))!=on:shade.set_meta("ao_supported",on)
	var visible_now:bool=on and contact_shadows and not screen_ao_active and not studio_prop_shadows_only and not shade.get_meta("studio_geometry_only",false)
	if shade.visible!=visible_now:shade.visible=visible_now

func _refresh_shadow_mode()->void:
	# Directional shadows stay independent; fake contact planes are an SSAO-off fallback.
	key_light.shadow_enabled=shadows
	for n in get_tree().get_nodes_in_group("showcase_contact_ao"):
		n.visible=contact_shadows and not screen_ao_active and bool(n.get_meta("ao_supported",false)) and not studio_prop_shadows_only and not n.get_meta("studio_geometry_only",false)
	for id in agents:
		agents[id].erase("ao_frame")

var fred_skin=preload("res://scripts/fred_skin.gd").new(self)
var als_mannequin=preload("res://scripts/als_mannequin.gd").new(self)
var endorphin_character=preload("res://scripts/endorphin_character.gd").new(self)
var modern_fred=preload("res://scripts/modern_fred.gd").new(self)
var modern_wilma=preload("res://scripts/modern_fred.gd").new(self,true)
var selected_model:String="Fred"
var wilma_eye_style:String="Homer"
var wilma_character_text:String=""
var wilma_rig:Array=[]
func select_character_model(name:String)->void:
	if name not in ["Homer","Fred","Modern Fred","Wilma","Modern Wilma","ALS","Endorphin"] and not creator_mods.entries.has(name):return
	selected_model=name;fred_skin.set_enabled(name=="Fred")
func _load_wilma()->bool:
	if not wilma_rig.is_empty():return true
	wilma_character_text=FileAccess.get_file_as_string("res://assets/skins/wilma-character.json")
	var parsed:Variant=JSON.parse_string(wilma_character_text)
	if not parsed is Dictionary or not parsed.has("build") or parsed.build.size()!=21:return false
	wilma_rig=parsed.build
	return true

func _default_spawn_position(slot:int=0)->Vector3:
	# The clear forecourt stays in front of every Playroom-family ramp.
	if stage=="Room" or stage in PlayroomMaps.NAMES:
		return Vector3(float(slot%8)*1.25,0.015,12.0+float(slot/8)*1.6)
	return Vector3(0,0.015,0) if slot==0 else Vector3(1.1+float(slot%12)*1.1,0.015,-0.7-float(slot/12)*1.5)
func _spawn_homer(at:Vector3 = Vector3.INF, role_internal:String="", body:String="Average", team:int=0, custom:PackedFloat32Array=PackedFloat32Array()) -> void:
	if sandbox!=null and role_internal.is_empty():
		sandbox.spawn("Homer",at,body,team,custom)
		return
	if runtime == null or rig.is_empty(): return
	if agents.size() >= MAX_AGENTS-(1 if taxi_player_health>=0.0 else 0):
		_set_status("Native actor safety capacity reached")
		return
	var pos:Vector3=_default_spawn_position(agents.size())
	if at.is_finite(): pos = at + Vector3.UP*0.015
	var model:String=selected_model
	if role_internal in ["Mutated Homer","Distorted Homer"] and not (creator_mods.entries.has(model) and PhysicalBinding.enabled(creator_mods.entries[model])):model="Homer"
	var id:int=-1
	var custom_model:bool=model!="Endorphin" and creator_mods.entries.has(model) and creator_mods.entries[model].type=="character"
	var native_fitted:bool=false
	var bound_model:bool=custom_model and PhysicalBinding.enabled(creator_mods.entries[model])
	var binding_ref:Dictionary={}
	if custom_model and creator_mods.resources(model).is_empty():_set_status("Custom character import failed");return
	if model=="Wilma":
		if not _load_wilma() or not runtime.has_method("spawn_character"):
			_set_status("Wilma native rig unavailable — update the native bridge");return
		id=runtime.spawn_character(pos,0.0,wilma_character_text,body,randi(),custom)
	elif model=="Modern Fred":
		id=modern_fred.spawn_native(pos,body,custom,binding_ref)
	elif model=="ALS":
		id=als_mannequin.spawn_native(pos,body,custom)
	elif model=="Endorphin":
		id=endorphin_character.spawn_native(pos,body,custom,binding_ref)
	elif bound_model:
		var entry:Dictionary=creator_mods.entries[model]
		var seed:int=randi()
		binding_ref=creator_mods.collision_reference(runtime,model,rig,body,seed,custom)
		if binding_ref.is_empty():_set_status("Body binding needs the matching native SDK/bridge for authored edits");return
		id=PhysicalBinding.spawn(runtime,entry,pos,body,seed,custom,binding_ref)
		native_fitted=PhysicalBinding.manual(entry) or body!="Average"
	elif custom_model:
		if not runtime.has_method("spawn_fitted"):
			_set_status("Custom rigs require the updated native bridge");return
		body="Custom";native_fitted=true
		id=runtime.spawn_fitted(pos,creator_mods.native_joints(creator_mods.entries[model]),float(creator_mods.entries[model].get("weight",77)))
	else:id=runtime.spawn(pos,0.0) if body=="Average" else runtime.spawn_body(pos,0.0,body,randi(),custom)
	if id < 0:
		_set_status("Spawn failed: " + str(runtime.last_error()))
		return
	var root := Node3D.new()
	root.name = "Homer_%d" % id
	add_child(root)
	var nodes: Array[MeshInstance3D] = []
	if shared_body_meshes.size()>192:shared_body_meshes.clear()
	var dims:PackedFloat32Array=runtime.body_dimensions(id)
	var actor_rig:Array=(wilma_rig if model=="Wilma" else als_mannequin.authored_rig if model=="ALS" else rig).duplicate(true)
	if model=="Wilma":actor_rig[0]["model_slot"]="wilma"
	for part_index in range(actor_rig.size()):
		var p:Dictionary=actor_rig[part_index]
		if dims.size()==63 and (body!="Average" or model in ["Wilma","Endorphin","Modern Fred"] or bound_model):
			var ratio:float=dims[part_index*3+1]/maxf(float(p["radius"]),0.001)
			p["mass"]=dims[part_index*3];p["radius"]=dims[part_index*3+1];p["half"]=dims[part_index*3+2]
			if p.get("boxed")!=null:
				var h:Array=p["boxed"]
				p["boxed"]=[float(h[0])*ratio,float(h[1])*ratio,float(h[2])*ratio]
				if binding_ref.has("collider_edits"):
					var edit:Array=binding_ref.collider_edits[part_index]
					p["boxed"][1]*=float(edit[4])/maxf(float(edit[3]),.001)
		var visual := MeshInstance3D.new()
		var mesh_key:String=str(p.get("boxed",[]))+":"+str(p["radius"])+":"+str(p["half"])
		if not shared_body_meshes.has(mesh_key):
			if p.get("boxed")!=null:
				var box_mesh:=BoxMesh.new();var h:Array=p["boxed"]
				box_mesh.size=Vector3(h[0],h[1],h[2])*2.0
				shared_body_meshes[mesh_key]=box_mesh
			else:
				var capsule:=CapsuleMesh.new()
				capsule.radius=float(p["radius"]);capsule.height=2.0*(float(p["half"])+capsule.radius)
				capsule.radial_segments=16 if OS.has_feature("mobile") else 20
				capsule.rings=8 if OS.has_feature("mobile") else 10
				shared_body_meshes[mesh_key]=capsule
		visual.mesh=shared_body_meshes[mesh_key]
		visual.material_override = material_body.duplicate()
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(visual)
		nodes.append(visual)
	for part_index in range(nodes.size()):
		nodes[part_index].set_meta("flow_index",part_index)
		nodes[part_index].set_meta("flow_actor",id)
		nodes[part_index].set_meta("flow_part",actor_rig[part_index])
	agents[id] = {"root":root,"nodes":nodes,"face":face.create(root) if face != null else [],"health":200.0,"body":body,"team":team,"rig":actor_rig,"custom":custom.duplicate()}
	agents[id]["character_model"]=model
	if binding_ref.has("modern_centers"):
		agents[id]["modern_centers"]=binding_ref.modern_centers
	if binding_ref.has("modern_visual_rig"):
		agents[id]["modern_visual_rig"]=binding_ref.modern_visual_rig
	if binding_ref.has("modern_moving_hulls"):
		agents[id]["modern_moving_hulls"]=binding_ref.modern_moving_hulls
	if custom_model:
		agents[id]["native_fitted"]=native_fitted
		if not creator_mods.attach_character(self,id,model,binding_ref):
			runtime.remove(id);root.queue_free();agents.erase(id)
			_set_status("Custom character rig attachment failed");return
		if native_fitted or bound_model:creator_mods.fit_actor_definition(agents[id],runtime,id,rig,binding_ref)
	if model=="Endorphin":
		if not endorphin_character.attach(id,binding_ref):
			runtime.remove(id);root.queue_free();agents.erase(id);_set_status("Endorphin native binding failed");return
	elif model=="ALS":
		if not als_mannequin.attach(id):_set_status("ALS skin binding failed")
	elif model=="Fred":fred_skin.apply(id)
	elif model=="Modern Fred":modern_fred.apply(id)
	elif model=="Modern Wilma":modern_wilma.apply(id)
	elif model=="Wilma":
		root.name="Wilma_%d"%id
		agents[id]["wilma_eyes"]=wilma_eye_style
		if wilma_eye_style=="Fred":fred_skin.apply_eyes(id)
	injuries.register(id)
	var blob:=_new_ao_shadow(root,soft_shadow_material)
	blob.set_meta("ao_kind","body")
	agents[id]["contact_shadow"]=blob
	agents[id]["foot_shadows"]=[_new_ao_shadow(root,soft_shadow_material),_new_ao_shadow(root,soft_shadow_material)]
	for foot_shadow in agents[id]["foot_shadows"]:foot_shadow.set_meta("ao_kind","foot")
	if recovery!=null:
		if model=="Modern Fred" or (model in ["Homer","Fred"] and body!="Average"):
			var measured:Dictionary={"rig":actor_rig.duplicate(true)}
			creator_mods.fit_actor_definition(measured,runtime,id,rig,binding_ref)
			recovery.actor_rigs[id]=measured.rig
			if agents[id].get("moving_primitives",false):
				measured.rig[0].primitive_bind=agents[id].primitive_bind
		else:recovery.actor_rigs[id]=actor_rig
	_apply_body_palette(id)
	runtime.reaction_flags(id,_effective_reaction_flags())
	runtime.muscle_strength(id,strength_scale)
	selected = id
	if awareness_controller!=null:awareness_controller.remember_stance(id)
	_update_homer(id)

# Damage is cosmetic; its cleanup must never block native actor teardown.
func _discard_actor_voxels(nodes:Array) -> void:
	if not is_instance_valid(voxel_damage):return
	# Use the state dictionary directly, including with older voxel scripts.
	var cache:Variant=voxel_damage.get("states")
	if not cache is Dictionary:return
	for node in nodes:
		if is_instance_valid(node):cache.erase(node.get_instance_id())

func _remove_homer() -> void:
	if runtime == null or not agents.has(selected): return
	if map_maker!=null:map_maker.release_actor_pins(selected)
	if skate!=null and skate.actor==selected:
		skate.leave(false)
		if session_mode==4:_set_session(0)
	if player_motion!=null and player_motion.actor==selected:player_motion.leave()
	if sandbox_meat!=null and sandbox_meat.actor==selected:sandbox_meat.clear()
	if click_walk_id==selected:_cancel_click_walk()
	if fire_system!=null:fire_system.forget(selected)
	_gta_task_cancel(selected)
	_release_taxi_hold(selected)
	_end_pointer()
	if sandbox!=null:sandbox.remove(selected)
	freefall_actors.erase(selected);freefall_cooldown.erase(selected);native_walk_aim.erase(selected)
	if awareness_controller!=null:awareness_controller.erase(selected)
	if morpheme!=null:morpheme.remove_actor(selected)
	native_following.erase(selected)
	native_pose_previous.erase(selected);native_release_until.erase(selected);native_move_inputs.erase(selected);support_stable.erase(selected);wilma_idle_owned.erase(selected)
	bone_meshes.erase(selected)
	_discard_actor_voxels(agents[selected]["nodes"])
	if recovery != null: recovery.erase(selected)
	hazard_cooldowns.erase(selected)
	hit_marks.erase(selected)
	step_assist_base.erase(selected)
	if body_parts_tool!=null:body_parts_tool.remove_owner(selected)
	if injuries!=null:injuries.forget(selected)
	runtime.remove(selected)
	agents[selected]["root"].queue_free()
	actor_lod.erase(selected)
	if city!=null:city.cooldown.erase(selected);city.pools.erase(selected)
	monsters.humanoids.erase(selected)
	agents.erase(selected)
	selected = -1 if agents.is_empty() else int(agents.keys()[0])

var actor_ao_ray:=PhysicsRayQueryParameters3D.new()
var camera_wall_ray:=PhysicsRayQueryParameters3D.new()
func _update_homer(id:int) -> void:
	var frames:=PackedFloat32Array()
	# The visual actor uses the same connected ALS packet that was accepted
	# by Euphoria. Physical ownership and non-player actors use native frames.
	if session_mode==5 and player_motion!=null and player_motion.player_port!=null and player_motion.player_port.direct_pose_actor==id:
		frames=player_motion.player_port.render_pose(id)
	if frames.is_empty():frames=runtime.part_frames(id)
	if frames.size() != rig.size()*7:
		running = false
		_set_status("Native solver returned invalid transforms; paused.")
		return
	var nodes: Array = agents[id]["nodes"]
	if agents[id].has("custom_skeleton") and not rig_idle_driver.finite_packet(frames):return
	if frames!=agents[id].get("rendered_frames",PackedFloat32Array()) or agents[id].get("als_direct_refresh",false):
		agents[id].erase("als_direct_refresh")
		for i in range(nodes.size()):
			var j := i*7
			var q := Quaternion(frames[j+3],frames[j+4],frames[j+5],frames[j+6]).normalized()
			# Local geometry axes are exactly the SDK's; only change the world basis.
			nodes[i].transform = Transform3D(Basis(ZUP*q),Vector3(frames[j],frames[j+2],-frames[j+1]))
			if nodes[i].has_meta("flow_cut") and not runtime.is_severed(id,i):nodes[i].remove_meta("flow_cut")
		if agents[id].has("modern_profile"):agents[id].modern_profile.pose(agents[id],id)
		agents[id]["rendered_frames"]=frames
		if agents[id].has("custom_skeleton") and not agents[id].get("native_endorphin",false):creator_mods.update_character(agents[id],runtime,id,frames)
		if agents[id].has("als_skin") and not agents[id].get("als_direct_visual",false):als_mannequin.update(agents[id])
	if agents[id].get("native_endorphin",false):endorphin_character.update(id,agents[id],frames)
	var blob:MeshInstance3D=agents[id].get("contact_shadow")
	var shadow_due:bool=not agents[id].has("ao_frame") or Engine.get_physics_frames()-int(agents[id].get("ao_frame",0))>=(4 if OS.has_feature("mobile") else 2)
	if is_instance_valid(blob) and shadow_due and (not agents[id].get("ao_off",false) or (contact_shadows and not studio_prop_shadows_only and not screen_ao_active)):
		agents[id]["ao_off"]=not contact_shadows or studio_prop_shadows_only or screen_ao_active
		agents[id]["ao_frame"]=Engine.get_physics_frames()
		var low:float=minf(nodes[3].position.y,nodes[6].position.y)
		var center:Vector3=nodes[0].position
		var blob_supported:bool=false
		var feet:Array=agents[id].get("foot_shadows",[])
		var foot_supported:Array[bool]=[false,false]
		if contact_shadows and not studio_prop_shadows_only and not screen_ao_active and _debug_shell_alpha(id)>0.02:
			var space:PhysicsDirectSpaceState3D=get_world_3d().direct_space_state
			actor_ao_ray.from=center+Vector3.UP*0.25;actor_ao_ray.to=Vector3(center.x,low-1.0,center.z)
			var support:=space.intersect_ray(actor_ao_ray)
			if not support.is_empty() and Vector3(support["normal"]).y>0.65:
				var ground:Vector3=support["position"]
				var height:float=maxf(0.0,low-ground.y)
				if height<0.85*contact_shadow_height:
					# A broad AO pool, with only a tiny light-facing offset, not a projected silhouette.
					var light_dir:Vector3=-key_light.global_basis.z
					var offset:=Vector3(light_dir.x,0,light_dir.z)*0.075*contact_shadow_offset
					var normal:Vector3=Vector3(support["normal"]).normalized()
					blob.quaternion=Quaternion(Vector3.UP,normal)
					blob.position=ground+offset.slide(normal)*0.45+normal*0.022
					_ao_scale(blob,Vector3(0.55+height*0.12,1.0,0.46+height*0.12),"body")
					_ao_fade(blob,clampf(height*0.85,0.0,0.8))
					blob_supported=true
			for i in range(feet.size()):
				var foot:Vector3=nodes[[3,6][i]].position
				actor_ao_ray.from=foot+Vector3.UP*0.12;actor_ao_ray.to=foot-Vector3.UP*0.45
				var hit:=space.intersect_ray(actor_ao_ray)
				if hit.is_empty() or Vector3(hit["normal"]).y<0.65:continue
				var at:Vector3=hit["position"]
				var gap:float=maxf(0.0,foot.y-at.y-0.07)
				if gap>0.24*contact_shadow_height:continue
				var shade:MeshInstance3D=feet[i]
				shade.set_meta("ao_kind","foot")
				var normal:Vector3=Vector3(hit["normal"]).normalized()
				shade.quaternion=Quaternion(Vector3.UP,normal)
				shade.position=at+normal*0.026
				_ao_scale(shade,Vector3(0.19+gap*0.20,1.0,0.25+gap*0.20),"foot")
				_ao_fade(shade,clampf(0.06+gap*3.0,0.0,0.95))
				foot_supported[i]=true
		_ao_supported(blob,blob_supported)
		for i in range(feet.size()):_ao_supported(feet[i],foot_supported[i])
	_draw_bones(id,nodes)
	if sandbox!=null:sandbox.update_held_weapon(id)
	if agents[id].has("brain_label"):
		var tag:Label3D=agents[id]["brain_label"]
		tag.position=nodes[12].position+Vector3.UP*0.30
		var text_now:String=("NPC " if agents[id].has("smart_role") else "")+str(agents[id].get("role","Homer"))+" · "+str(sandbox.brains.get(id,{}).get("state","Idle"))
		if tag.text!=text_now:tag.text=text_now
	if bool(agents[id].get("fred_skin",false)) or agents[id].get("wilma_eyes", "") == "Fred":
		fred_skin.refresh_eyes(id)
	elif face != null and not agents[id].has("custom_skeleton") and not agents[id].has("als_skin"):
		var mood:float=0.0
		var emotion:=Vector4.ZERO
		if sandbox!=null:
			var b:Dictionary=sandbox.brains.get(id,{})
			emotion=Vector4(clampf(float(b.get("fear",0.0)),0.0,1.0),clampf(float(b.get("anger",0.0)),0.0,1.0),clampf(float(b.get("sadness",0.0)),0.0,1.0),clampf(float(b.get("joy",0.0)),0.0,1.0))
			mood=maxf(maxf(emotion.x,emotion.y),emotion.z*0.55)
			if float(b.get("pain_until",0.0))>sandbox.brain.time:mood=maxf(mood,0.65)
			if float(b.get("concern_until",0.0))>sandbox.brain.time:mood=maxf(mood,0.45)
		var mark:Dictionary=hit_marks.get(id,{})
		var pain:float=maxf(clampf(1.0-(face_clock-float(mark.get("time",-100.0)))/1.5,0,1),injuries.pain(id) if injuries!=null else 0.0)
		face.update(agents[id]["face"],nodes[12].transform,agents[id].get("rig",rig)[12],float(agents[id].get("rig",rig)[12]["radius"]),runtime.velocity(id),(runtime.is_dead(id) or float(agents[id]["health"])<=0.0),face_clock+id*1.7,pain,mark.get("point",Vector3.ZERO),not mark.is_empty() and face_clock-float(mark.get("time",-100.0))<2.5,mood,emotion)
		if (_xray_actor(id) or (show_bones and skeleton_style==1)) and _debug_shell_alpha(id)<=0.02:
			for eye in agents[id]["face"]:eye.hide()

func _can_add_prop(extra:int=1)->bool:
	if props.size()>=MAX_PROPS:return false
	var count:int=0 if native_static_mesh else static_boxes.size()
	for b in props:
		if is_instance_valid(b):count+=8 if b.get_meta("kind","")=="Spike" else _prop_collision_parts(b).size()
	return count+extra<=64

const Construction=preload("res://scripts/construction_catalog.gd")
func _spawn_prop(kind:String,at:Vector3=Vector3.INF) -> void:
	if kind.begins_with("mod_") and creator_mods.entries.has(kind):
		creator_mods.spawn_object(self,kind,at if at.is_finite() else Vector3(target.x,0,target.z));return
	if Construction.is_structure(kind) and kind!="Pillar":
		_set_status("Permanent geometry is available in Map Maker only");return
	if not _can_add_prop(Construction.count_for(kind)):
		_set_status("Prop limit reached")
		return
	if kind in ["Taxi","Police cruiser","Civic sedan","Utility wagon"]:
		_spawn_taxi(at,kind=="Police cruiser",kind)
		return
	var size := Vector3(0.65,0.65,0.65)
	var mass := 12.0
	var color := Color(0.30,0.57,0.78)
	match kind:
		"Mine": size=Vector3(.38,.09,.38);mass=2.0;color=Color(.25,.32,.18)
		"Banana peel": size=Vector3(.34,.035,.34);mass=.15;color=Color(.95,.8,.12)
		"Traffic cone": size=Vector3(.47,.47,.47);mass=.8;color=Color("#ff6615")
		"Ball": size = Vector3.ONE*0.5; mass = 2.0; color = Color(0.8,0.2,0.18)
		"Crate": size = Vector3.ONE*0.65; mass = 16.0; color = Color(0.69,0.46,0.25)
		"Barrel": size = Vector3(0.58,0.88,0.58); mass = 30.0; color = Color(0.24,0.4,0.65)
		"Wrecking ball": size = Vector3.ONE; mass = 150.0; color = Color(0.19,0.22,0.26)
		"Heavy block": size = Vector3(1.0,0.8,0.8); mass = 120.0; color = Color(0.4,0.45,0.49)
		"Ramp": size = Vector3(1.4,0.25,2.4); mass = 35.0; color = Color(0.55,0.57,0.59)
		"Small ball": size=Vector3.ONE*0.24;mass=0.6;color=Color(0.92,0.74,0.22)
		"Concrete slab": size=Vector3(1.6,0.22,0.85);mass=120.0;color=Color(0.5,0.51,0.53)
		"Wood plank": size=Vector3(0.28,0.13,2.5);mass=7.0;color=Color(0.61,0.38,0.19)
		"Steel beam": size=Vector3(0.35,0.35,2.2);mass=90.0;color=Color(0.27,0.3,0.34)
		"Pillar": size=Vector3(0.44,1.8,0.44);mass=40.0;color=Color(0.57,0.56,0.54)
		"Large ball": size=Vector3.ONE*1.6;mass=28.0;color=Color(0.27,0.68,0.32)
		"Traffic barrel": size=Vector3(0.6,0.9,0.6);mass=6.0;color=Color(0.95,0.35,0.06)
		"Vehicle chassis":size=Vector3(1.6,0.22,2.6);mass=60.0;color=Color(0.23,0.28,0.34)
		"Robot chassis":size=Vector3(0.85,0.42,0.95);mass=18.0;color=Color(0.30,0.42,0.52)
		"Robot limb":size=Vector3(0.16,0.65,0.18);mass=3.0;color=Color(0.36,0.48,0.57)
		"Exoskeleton frame":size=Vector3(0.68,1.1,0.20);mass=5.0;color=Color(0.31,0.46,0.55)
		"Seat":size=Vector3(0.55,0.20,0.55);mass=5.0;color=Color(0.16,0.20,0.24)
		"Tire":size=Vector3(0.70,0.25,0.70);mass=7.0;color=Color(0.12,0.13,0.14)
		"Steering wheel prop":size=Vector3(0.38,0.10,0.38);mass=2.0;color=Color(0.22,0.24,0.25)
		"Turbine housing":size=Vector3(0.55,0.65,0.55);mass=12.0;color=Color(0.55,0.58,0.64)
		"Jet nozzle":size=Vector3(0.45,0.80,0.45);mass=10.0;color=Color(0.36,0.38,0.42)
		"Turret mount":size=Vector3(0.52,0.42,0.62);mass=14.0;color=Color(0.32,0.38,0.30)
		"Pressure plate":size=Vector3(0.75,0.08,0.75);mass=4.0;color=Color(0.73,0.55,0.20)
		"Servo housing":size=Vector3(0.22,0.25,0.22);mass=3.0;color=Color(0.29,0.48,0.62)
		"Battery pack":size=Vector3(0.42,0.25,0.32);mass=6.0;color=Color(0.26,0.55,0.42)
		"Solar panel":size=Vector3(1.2,0.07,0.8);mass=8.0;color=Color(0.14,0.23,0.48)
	if Construction.is_dynamic(kind):
		size=Construction.dimensions(kind);mass=Construction.mass_for(kind,size)
		if kind in Construction.FURNITURE:color=Color(0.62,0.46,0.33)
	var b := RigidBody3D.new()
	b.mass = mass
	if Construction.is_dynamic(kind):
		b.set_meta("bounded_prop",true);b.linear_damp=0.45;b.angular_damp=0.75
	var surface:=PhysicsMaterial.new();surface.friction=1.0;surface.rough=true
	if kind=="Banana peel":surface.friction=.02;surface.rough=false
	b.physics_material_override=surface
	b.continuous_cd = true
	b.position = at+Vector3.UP*(size.y*0.5+0.02) if at.is_finite() else (picked_floor if has_floor_point else Vector3(target.x,0,target.z)) + Vector3(0.8,0.7+size.y*0.5,0)
	b.set_meta("half",size*0.5)
	b.set_meta("kind",kind)
	add_child(b)
	var c := CollisionShape3D.new()
	var mi := MeshInstance3D.new()
	if kind in ["Ball","Wrecking ball","Small ball","Large ball"]:
		var sphere := SphereShape3D.new(); sphere.radius = size.x*0.5; c.shape = sphere
		var sm := SphereMesh.new(); sm.radius = sphere.radius; sm.height = size.x; sm.radial_segments = 20; sm.rings = 10; mi.mesh = sm
	elif kind in ["Mine","Barrel","Traffic barrel","Tire","Steering wheel prop","Turbine housing","Jet nozzle"]:
		var cylinder := CylinderShape3D.new(); cylinder.radius = size.x*0.5; cylinder.height = size.y; c.shape = cylinder
		var cm := CylinderMesh.new(); cm.top_radius = cylinder.radius; cm.bottom_radius = cylinder.radius; cm.height = size.y; cm.radial_segments = 20; mi.mesh = cm
	else:
		var sh := BoxShape3D.new(); sh.size = size; c.shape = sh
		var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	b.add_child(c)
	mi.material_override = _material(color)
	b.add_child(mi)
	if kind=="Banana peel":
		mi.mesh=preload("res://scripts/physical_props.gd").peel();mi.material_override=null;mi.position.y=-size.y*.5
	if kind=="Traffic cone":
		mi.mesh=preload("res://scripts/physical_props.gd").cone();mi.material_override=null
		# Four tilted wall sections leave the base open for a character's head.
		b.remove_child(c);c.queue_free()
		var cone_sections:Array=[]
		for side in range(4):
			var turn:=Basis(Vector3.UP,side*PI*.5)
			var local:=Transform3D(turn*Basis(Vector3.RIGHT,-.29),turn*Vector3(0,0,.105))
			var wall:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.29,.46,.018)
			wall.shape=shape;wall.transform=local;b.add_child(wall)
			cone_sections.append([local,shape.size*.5])
		b.set_meta("cone_sections",cone_sections)
	if kind=="Steering wheel prop":
		var rim:=TorusMesh.new();rim.inner_radius=0.145;rim.outer_radius=0.19;mi.mesh=rim
		for angle in [0.0,TAU/3.0,TAU*2.0/3.0]:
			var spoke:=MeshInstance3D.new();var bar:=BoxMesh.new();bar.size=Vector3(0.028,0.025,0.16);spoke.mesh=bar;spoke.material_override=mi.material_override;spoke.rotation.y=angle;spoke.position=Vector3(sin(angle),0,cos(angle))*0.085;b.add_child(spoke)
	if kind in ["Turbine housing","Jet nozzle"]:
		var collar:=MeshInstance3D.new();var ring:=TorusMesh.new();ring.inner_radius=size.x*0.27;ring.outer_radius=size.x*0.48;collar.mesh=ring;collar.position=Vector3.UP*size.y*0.5;collar.material_override=_material(Color(0.18,0.21,0.25));b.add_child(collar)
		if kind=="Turbine housing":
			var rotor:=Node3D.new();rotor.name="TurbineRotor";b.add_child(rotor);rotor.position=Vector3.UP*(size.y*0.5+0.012)
			for blade_index in range(6):
				var angle:float=TAU*blade_index/6.0;var blade:=MeshInstance3D.new();var blade_mesh:=BoxMesh.new();blade_mesh.size=Vector3(0.055,0.025,size.x*0.34);blade.mesh=blade_mesh;blade.rotation.y=angle;blade.position=Vector3(sin(angle),0,cos(angle))*size.x*0.18;blade.material_override=mi.material_override;rotor.add_child(blade)
	if kind=="Seat":
		var back:=MeshInstance3D.new();var back_mesh:=BoxMesh.new();back_mesh.size=Vector3(0.55,0.56,0.10);back.mesh=back_mesh;back.position=Vector3(0,0.34,0.22);back.material_override=mi.material_override;b.add_child(back)
	if kind in ["Robot chassis","Robot limb","Turret mount"]:preload("res://scripts/robot_visuals.gd").dress(b,kind,mi)
	if kind == "Ramp": b.rotation.x = -0.25
	if kind in Construction.FURNITURE:Construction.rebuild(b,kind,size,mi.material_override)
	props.append(b)
	_attach_prop_shadow(b)
	if sandbox!=null:sandbox.undo_stack.append(["prop",b])
	_set_status("Spawned "+kind)

func _spawn_taxi(at:Vector3=Vector3.INF,police:bool=false,variant:String="Taxi") -> void:
	if not _can_add_prop(5):
		_set_status("Prop / native collider limit reached");return
	var count:=0
	for p in props:
		if is_instance_valid(p) and p is TaxiVehicle:count+=1
	if count>=4:
		_set_status("Taxi limit: 4");return
	var b:=TaxiVehicle.new()
	var location:Vector3=at
	if not location.is_finite():
		location=Vector3(target.x+2.6+count*2.2,0,target.z)
		if stage=="Street":location=Vector3(0,0,target.z+3.0+count*5.5)
	# The original vehicle faces +Z after model conversion. Orient the first taxi
	# along the street; the visual and physical wheels share the same axes.
	b.position=location+Vector3.UP*0.90
	add_child(b)
	b.setup(load(TAXI_MODEL) as PackedScene)
	if police:b.make_police()
	elif variant!="Taxi":b.make_variant(variant)
	props.append(b)
	_attach_prop_shadow(b)
	if sandbox!=null:sandbox.undo_stack.append(["prop",b])
	if not taxi_drive:taxi=b
	_sync_boxes()
	_set_status("Taxi spawned: four-wheel suspension, steering and traction. K / Taxi to drive.")

func _attach_prop_shadow(body:RigidBody3D)->void:
	var shade:=_new_ao_shadow(body,block_shadow_material)
	shade.top_level=true
	body.set_meta("ao_shadow",shade)

var prop_ao_ray:=PhysicsRayQueryParameters3D.new()
func _prop_ao_tick(delta:float)->void:
	ao_clock+=delta
	if ao_clock<(0.25 if OS.has_feature("mobile") else 0.10):return
	ao_clock=0.0
	if not contact_shadows or screen_ao_active or props.is_empty():return
	var space:PhysicsDirectSpaceState3D=get_world_3d().direct_space_state
	for body in props:
		if not is_instance_valid(body) or not body.has_meta("ao_shadow"):continue
		var shade:MeshInstance3D=body.get_meta("ao_shadow")
		var half:Vector3=body.get_meta("half",Vector3(0.90,0.70,2.5) if body.get_meta("kind","")=="Taxi" else Vector3.ONE*0.4)
		var at:Vector3=body.global_position
		if OS.has_feature("mobile") and cam!=null and at.distance_squared_to(cam.global_position)>625.0:
			_ao_supported(shade,false);continue
		prop_ao_ray.from=at+Vector3.UP*0.1;prop_ao_ray.to=at-Vector3.UP*(half.length()+0.8)
		prop_ao_ray.collision_mask=0xffffffff;prop_ao_ray.exclude=[body.get_rid()]
		var hit:=space.intersect_ray(prop_ao_ray)
		if hit.is_empty() or Vector3(hit["normal"]).y<0.65:
			_ao_supported(shade,false);continue
		var ground:Vector3=hit["position"]
		var gap:float=maxf(0.0,at.y-ground.y-half.y)
		if gap>0.8*contact_shadow_height:
			_ao_supported(shade,false);continue
		var normal:Vector3=Vector3(hit["normal"]).normalized()
		shade.global_position=ground+normal*0.020
		shade.global_basis=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,body.global_rotation.y)
		_ao_scale(shade,Vector3(half.x*2.0+0.10+gap*0.22,1.0,half.z*2.0+0.10+gap*0.22),"prop")
		_ao_fade(shade,clampf(gap,0.0,0.85))
		_ao_supported(shade,true)

func _clear_props() -> void:
	if map_maker!=null:map_maker.release_pins()
	revamp_tools.clear()
	if body_parts_tool!=null:body_parts_tool.clear()
	if taxi_drive and taxi_player_health>=0.0:
		taxi_drive=false;_restore_taxi_player()
	if fire_system!=null:fire_system.clear()
	if mechanisms!=null:mechanisms.clear_props()
	_release_all_taxi_holds()
	_end_pointer()
	if morpheme != null: morpheme.clear_props()
	for p in props: p.queue_free()
	props.clear()
	taxi = null
	taxi_drive = false
	_update_layout()
	if runtime != null: _sync_boxes()

func _sync_static_mesh()->void:
	if runtime==null or not agents.is_empty():return
	var triangles:=PackedFloat32Array()
	var faces:Array=[[0,2,1,0,3,2],[4,5,6,4,6,7],[0,1,5,0,5,4],[3,7,6,3,6,2],[0,4,7,0,7,3],[1,2,6,1,6,5]]
	for entry in static_boxes:
		if entry.has("native_triangles"):
			var custom_t:Transform3D=entry["node"].global_transform
			for local_v in entry["native_triangles"]:
				var world_v:Vector3=custom_t*local_v
				triangles.append_array(PackedFloat32Array([world_v.x,-world_v.z,world_v.y]))
			continue
		var h:Vector3=entry["half"]
		var corners:Array=[Vector3(-h.x,-h.y,-h.z),Vector3(h.x,-h.y,-h.z),Vector3(h.x,h.y,-h.z),Vector3(-h.x,h.y,-h.z),Vector3(-h.x,-h.y,h.z),Vector3(h.x,-h.y,h.z),Vector3(h.x,h.y,h.z),Vector3(-h.x,h.y,h.z)]
		var t:Transform3D=entry["node"].global_transform
		for face_indices in faces:
			for k in face_indices:
				var v:Vector3=t*corners[k]
				triangles.append_array(PackedFloat32Array([v.x,-v.z,v.y]))
	# SDK bridge installs a 60 m half-extent floor. Supply only the missing
	# outer ring for XL maps: no coplanar overlap with the original ground.
	if floor_extent>120.0:
		var edge:float=floor_extent*0.5
		for rect in [Rect2(-edge,-edge,edge-60.0,edge*2.0),Rect2(60.0,-edge,edge-60.0,edge*2.0),Rect2(-60.0,-edge,120.0,edge-60.0),Rect2(-60.0,60.0,120.0,edge-60.0)]:
			var corners:Array=[Vector2(rect.position.x,rect.position.y),Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.end.y),Vector2(rect.end.x,rect.position.y)]
			for k in [0,1,2,0,2,3]:
				var v:Vector2=corners[k];triangles.append_array(PackedFloat32Array([v.x,-v.y,0.0]))
	native_static_mesh=runtime.static_mesh(triangles)>=0
	box_cache_count=-1
	if not native_static_mesh:_set_status("Native mesh setup failed; using existing box contacts (XL outer ground unavailable)")

# Finite-mass SDK supplies actual solver impulses; bounded fallback is only for old libraries.
func _native_mass_supported()->bool:
	return runtime!=null and runtime.has_method("dynamic_box_support") and runtime.dynamic_box_support()
func _apply_native_box_impulses()->void:
	if not dynamic_box_ready:return
	var f:PackedFloat32Array=runtime.box_impulses(box_owners.size())
	if f.size()!=box_owners.size()*6:return
	var totals:Dictionary={}
	for i in range(box_owners.size()):
		var p:Variant=box_owners[i]
		if not is_instance_valid(p) or p.freeze:continue
		var j:int=i*6;var impulse:=Vector3(f[j],f[j+2],-f[j+1]);var torque:=Vector3(f[j+3],f[j+5],-f[j+4])
		if not impulse.is_finite() or not torque.is_finite():continue
		# Exact zero is a no-op and must not wake sleeping props. No epsilon is used.
		if impulse==Vector3.ZERO and torque==Vector3.ZERO:continue
		var row:Array=totals.get(p,[Vector3.ZERO,Vector3.ZERO]);row[0]+=impulse;row[1]+=torque;totals[p]=row
	for p in totals:
		if not is_instance_valid(p) or p.freeze:continue
		var impulse:Vector3=totals[p][0];var torque:Vector3=totals[p][1]
		if impulse!=Vector3.ZERO:p.apply_central_impulse(impulse)
		if torque!=Vector3.ZERO:p.apply_torque_impulse(torque)
func _bounded_prop_contacts(dt:float)->void:
	if dynamic_box_ready:_apply_native_box_impulses();return
	var movable:Array[RigidBody3D]=[]
	for p in props:
		if not is_instance_valid(p) or p.freeze or not bool(p.get_meta("bounded_prop",false)):continue
		p.mass=clampf(p.mass,0.5,240.0)
		p.linear_velocity=p.linear_velocity.limit_length(7.0);p.angular_velocity=p.angular_velocity.limit_length(6.0)
		movable.append(p)
	if movable.is_empty():return
	var pushes:Dictionary={}
	var geometry:Dictionary={}
	for id in agents:
		if _skate_owns(id) or runtime.is_dead(id):continue
		var center:Vector3=runtime.center(id);var nearby:Array[RigidBody3D]=[]
		for p in movable:
			var reach:float=Vector3(p.get_meta("half",Vector3.ONE)).length()+1.6
			if center.distance_squared_to(p.global_position)<reach*reach:
				nearby.append(p)
				if not geometry.has(p):
					var sections:Array=[]
					for section in _prop_collision_parts(p):
						var t:Transform3D=section[0];sections.append([t,section[1],t.affine_inverse()])
					geometry[p]=sections
		if nearby.is_empty():continue
		var frame:PackedFloat32Array=runtime.part_frames(id);var motion:PackedFloat32Array=runtime.part_motion(id)
		if frame.size()!=147 or motion.size()!=126:continue
		var body_rig:Array=agents[id].rig
		for j in range(21):
			if not runtime.contact(id,j) or runtime.is_severed(id,j):continue
			var at:=Vector3(frame[j*7],frame[j*7+2],-frame[j*7+1])
			var vel:=Vector3(motion[j*6],motion[j*6+2],-motion[j*6+1])
			var radius:float=clampf(float(body_rig[j].get("radius",0.08)),0.035,0.25)
			for p in nearby:
				var best:float=INF;var normal:=Vector3.ZERO
				for section in geometry[p]:
					var t:Transform3D=section[0];var half:Vector3=section[1];var local:Vector3=section[2]*at
					var nearest:Vector3=local.clamp(-half,half);var d:Vector3=nearest-local
					if d.length_squared()<0.000001:
						var remaining:Vector3=half-local.abs()
						var axis:int=remaining.min_axis_index();d=Vector3.ZERO;d[axis]=-signf(local[axis]) if absf(local[axis])>0.001 else 1.0
						d*=0.01
					var gap:float=d.length()
					if gap<best:best=gap;normal=(t.basis*d).normalized()
				if best>radius+0.035 or normal.length_squared()<0.1:continue
				var closing:float=(vel-p.linear_velocity).dot(normal)
				if closing<0.15:continue
				var effective:float=minf(float(body_rig[j].get("mass",3.0)),p.mass)
				var impulse:Vector3=normal*minf(closing*effective*0.35, p.mass*0.22)*clampf(dt*60.0,0.0,1.0)
				var prior:Vector3=pushes.get(p,Vector3.ZERO)
				if impulse.length_squared()>prior.length_squared():pushes[p]=impulse
	for p in pushes:
		if is_instance_valid(p) and not p.freeze:p.apply_central_impulse(Vector3(pushes[p]).limit_length(p.mass*0.22))

func _refresh_static_box_packets()->void:
	var entries:Array=[] if native_static_mesh else static_boxes
	var dirty:bool=entries.size()!=static_box_signature.size()
	if not dirty:
		for i in range(entries.size()):
			var entry:Dictionary=entries[i];var node:Node3D=entry["node"];var prior:Array=static_box_signature[i]
			if node.get_instance_id()!=prior[0] or node.global_transform!=prior[1] or entry["half"]!=prior[2]:
				dirty=true;break
	if not dirty:return
	static_box_signature.clear()
	static_box_data=PackedFloat32Array();static_box_spins=PackedFloat32Array()
	static_box_kinds=PackedFloat32Array();static_box_masses=PackedFloat32Array()
	for entry in entries:
		var node:Node3D=entry["node"];var t:Transform3D=node.global_transform;var half:Vector3=entry["half"]
		static_box_signature.append([node.get_instance_id(),t,half])
		_append_box(static_box_data,t,half,Vector3.ZERO)
		static_box_spins.append_array(PackedFloat32Array([0,0,0]))
		static_box_kinds.append(1.0)
		static_box_masses.append_array(PackedFloat32Array([0,0,0,0,0,0,0]))

func _sync_boxes() -> void:
	if runtime == null: return
	for id in taxi_holds.keys():
		var h:Dictionary=taxi_holds[id]
		if not is_instance_valid(h["car"]) or _taxi_box_index(h["car"])!=int(h["index"]):_release_taxi_hold(id)
	_refresh_static_box_packets()
	# A purely static scene can reuse the exact already-uploaded collision
	# packet. No solver settings, collision precision or update rates change.
	if props.is_empty() and box_cache_count==static_box_data.size() and box_cache==static_box_data and box_cache_spins==static_box_spins and box_cache_kinds==static_box_kinds and box_cache_mass==static_box_masses:
		if not prop_box_packets.is_empty() or box_owners.size()!=static_box_kinds.size():
			prop_box_packets.clear();box_owners.clear();box_owners.resize(static_box_kinds.size())
		return
	# Explicit copies leave the cached prefix immutable when dynamic boxes append.
	var data:PackedFloat32Array=static_box_data.duplicate()
	var spins:PackedFloat32Array=static_box_spins.duplicate()
	var kinds:PackedFloat32Array=static_box_kinds.duplicate()
	var masses:PackedFloat32Array=static_box_masses.duplicate()
	var owners:Array=[];owners.resize(kinds.size())
	var supported:bool=_native_mass_supported()
	var live_packets:Dictionary={}
	for p in props:
		if not is_instance_valid(p):continue
		if p.has_meta("appendage_owner"):continue
		if int(p.get_meta("native_drop_grace",0))>Engine.get_physics_frames():continue
		if p.has_meta("native_drop_owner"):
			var owner:int=int(p.get_meta("native_drop_owner"))
			if agents.has(owner) and p.global_position.distance_to(runtime.center(owner))<0.75:continue
			p.remove_meta("native_drop_owner")
		var key:int=p.get_instance_id()
		var body_transform:Transform3D=p.global_transform
		var velocity:Vector3=p.get_meta("map_velocity",p.linear_velocity) if p.freeze and int(p.get_meta("map_motion",{}).get("mode",0)) in [1,2] else p.linear_velocity
		var angular:Vector3=p.get_meta("map_angular",p.angular_velocity) if p.freeze and int(p.get_meta("map_motion",{}).get("mode",0)) in [1,2] else p.angular_velocity
		if not p.freeze and bool(p.get_meta("bounded_prop",false)):
			velocity=velocity.limit_length(7.0);angular=angular.limit_length(6.0)
		var cached:Dictionary=prop_box_packets.get(key,{})
		var spike_mask:int=map_maker.spike_collision_mask(p) if map_maker!=null and p.get_meta("kind","")=="Spike" else 0
		# Taxi collision sections can change, so always evaluate them.
		if cached.is_empty() or p is TaxiVehicle or cached.get("spike_mask",0)!=spike_mask or cached["transform"]!=body_transform or cached["velocity"]!=velocity or cached["angular"]!=angular or cached["half"]!=p.get_meta("half",Vector3.ZERO):
			var pd:=PackedFloat32Array();var ps:=PackedFloat32Array();var pk:=PackedFloat32Array()
			for section in _prop_collision_parts(p):
				var t:Transform3D=section[0]
				var v:Vector3=velocity+angular.cross(t.origin-body_transform.origin)
				_append_box(pd,t,section[1],v)
				ps.append_array(PackedFloat32Array([angular.x,-angular.z,angular.y]))
				pk.append(0.0 if p.get_meta("kind", "")=="Taxi" else 1.0)
			cached={"spike_mask":spike_mask,"transform":body_transform,"velocity":velocity,"angular":angular,"half":p.get_meta("half",Vector3.ZERO),"data":pd,"spins":ps,"kinds":pk}
		if data.size()+cached["data"].size()>64*13:continue
		live_packets[key]=cached
		data.append_array(cached["data"]);spins.append_array(cached["spins"]);kinds.append_array(cached["kinds"])
		var half:Vector3=p.get_meta("half",Vector3.ONE*0.5);var mass:float=0.0 if p.freeze or p is TaxiVehicle else maxf(0.1,p.mass)
		var local_com:Vector3=p.center_of_mass
		var section_count:int=cached["data"].size()/13
		# The geometry cache already includes world transform and half extents.
		# Rebuild mass/COM data only when its remaining exact inputs change.
		if not cached.has("mass_packet") or cached.get("packet_mass")!=mass or cached.get("packet_com")!=local_com:
			var inertia:=Vector3(half.y*half.y+half.z*half.z,half.x*half.x+half.z*half.z,half.x*half.x+half.y*half.y)*mass/3.0
			var com:Vector3=body_transform*local_com
			var entry:=PackedFloat32Array([mass,com.x,-com.z,com.y,maxf(0.001,inertia.x),maxf(0.001,inertia.y),maxf(0.001,inertia.z)])
			var packet:=PackedFloat32Array()
			for section in range(section_count):packet.append_array(entry)
			cached["mass_packet"]=packet;cached["packet_mass"]=mass;cached["packet_com"]=local_com
		masses.append_array(cached["mass_packet"])
		for section in range(section_count):owners.append(p if mass>0.0 else null)
	prop_box_packets=live_packets
	if data==box_cache and spins==box_cache_spins and kinds==box_cache_kinds and masses==box_cache_mass and box_cache_count==data.size():
		if dynamic_box_ready:box_owners=owners
		return
	var r: int = runtime.set_boxes(data)
	if r >= 0: r = runtime.box_spins(spins)
	if r >= 0: r = runtime.box_kinds(kinds)
	dynamic_box_ready=false
	if r>=0 and supported:
		dynamic_box_ready=runtime.box_mass_props(masses)>=0
		if dynamic_box_ready:box_owners=owners
	if r < 0:
		running = false
		_set_status("Native obstacle update failed: " + str(runtime.last_error()))
	else:
		box_cache=data;box_cache_spins=spins;box_cache_kinds=kinds;box_cache_mass=masses;box_cache_count=data.size()

func _prop_collision_parts(p:RigidBody3D)->Array:
	if p.has_meta("cone_sections"):
		var sections:Array=[]
		for spec in p.get_meta("cone_sections"):sections.append([p.global_transform*spec[0],spec[1]])
		return sections
	if p.get_meta("kind", "")=="Spike":
		var half:Vector3=p.get_meta("half")
		var sections:Array=[]
		var mask:int=map_maker.spike_collision_mask(p) if map_maker!=null else 0
		for i in range(8):
			if mask&(1<<i):continue
			var fraction:float=(float(i)+.5)/8.0
			var width:float=1.0-fraction
			sections.append([p.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,-half.y+2.0*half.y*fraction,0)),Vector3(half.x*width,half.y/8.0,half.z*width)])
		return sections
	if p is TaxiVehicle:
		var sections:Array=[]
		for spec in p.collision_parts():
			sections.append([p.global_transform*Transform3D(Basis(Vector3.RIGHT,float(spec[2])),spec[0]),Vector3(spec[1])*0.5])
		return sections
	if p.has_meta("construction_parts"):
		var sections:Array=[]
		for spec in p.get_meta("construction_parts"):sections.append([p.global_transform*Transform3D(Basis.IDENTITY,spec[1]),Vector3(spec[0])*0.5])
		return sections
	if p.has_meta("weapon_shapes"):
		var sections:Array=[]
		for spec in p.get_meta("weapon_shapes"):sections.append([p.global_transform*Transform3D(Basis.IDENTITY,spec[1]),Vector3(spec[0])*0.5])
		return sections
	return [[p.global_transform,p.get_meta("half")]]

func _append_box(data:PackedFloat32Array,t:Transform3D,half:Vector3,vel:Vector3) -> void:
	var p := t.origin
	var q := ZUP.inverse()*t.basis.get_rotation_quaternion()
	data.append_array(PackedFloat32Array([p.x,-p.z,p.y,q.x,q.y,q.z,q.w,half.x,half.y,half.z,vel.x,-vel.z,vel.y]))

func _player_upright_assist()->void:
	if presentation_settings!=null and revamp_tools.flying and session_mode==2 and player_mode:
		var motion:Vector2=(stick+touch_stick+Vector2(float(PCBindings.down("right"))-float(PCBindings.down("left")),float(PCBindings.down("forward"))-float(PCBindings.down("back")))).limit_length(1.0)
		var vertical:float=float(PCBindings.down("jump") or "Jump" in control_touches.values())-float(PCBindings.down("crouch") or "Crouch" in control_touches.values())
		revamp_tools.anchor(self,1.0/60.0,motion,vertical);return
	# Low-gain native stabilization only during eligible physical player locomotion.
	# It is released before the native step whenever a fall, grab, hazard or combat owns the actor.
	var id:int=sandbox.hero if sandbox!=null and player_mode and session_mode==2 else -1
	var eligible:bool=false
	if agents.has(id) and not free_move and not taxi_drive and not _awareness_busy(id) and drag_id!=id and not recovery.shot_locked(id) and not recovery.frozen.has(id) and not runtime.is_dead(id) and not runtime.is_fallen(id) and runtime.is_balancing(id) and not sandbox.brain.actions.has(id) and not sandbox.brain.manual_active.has(id) and not sandbox.brain.player_aiming.has(id):
		var motion:Vector2=stick+touch_stick+Vector2(float(PCBindings.down("right"))-float(PCBindings.down("left")),float(PCBindings.down("forward"))-float(PCBindings.down("back")))
		var hazard:bool=false
		if awareness_controller!=null and awareness_controller.states.has(id):hazard=bool(awareness_controller.states[id].get("brace_owned",false))
		var f:PackedFloat32Array=runtime.part_frames(id)
		if f.size()==rig.size()*7:
			var up:Vector3=(recovery._p(f,12)-recovery._p(f,0)).normalized()
			eligible=motion.length()>0.1 and not hazard and up.z>0.82 and recovery.feet_supported(id) and absf(runtime.velocity(id).y)<0.8
	if upright_assist_id>=0 and (not eligible or upright_assist_id!=id):
		if agents.has(upright_assist_id):runtime.message(upright_assist_id,"stayUpright start=false")
		upright_assist_id=-1
	if eligible and upright_assist_id!=id:
		if runtime.message(id,"stayUpright start=true stiffness=1.0 dampingScale=1.0")>=0:upright_assist_id=id

func _platform_traction()->void:
	# Native contacts identify stance feet; Godot verifies a real support surface.
	# Do not damp swing legs, walls, airborne actors, or native injury tasks.
	if prop_traction<=0.0 or (props.is_empty() and native_static_mesh):return
	for id in agents:
		if _skate_owns(id) or runtime.is_dead(id) or runtime.is_fallen(id) or not runtime.is_balancing(id) or runtime.task_running(id) or recovery.active(id) or recovery.frozen.has(id) or recovery.shot_locked(id) or drag_id==id or taxi_holds.has(id) or _awareness_busy(id) or _native_owns(id):continue
		if not runtime.contact(id,3) and not runtime.contact(id,6):continue
		var f:PackedFloat32Array=runtime.part_frames(id)
		var velocities:PackedFloat32Array=runtime.part_motion(id)
		if f.size()!=147 or velocities.size()!=126:continue
		for part in [3,6]:
			if runtime.is_severed(id,part) or not recovery._supported_part(id,f,part):continue
			var at:=Vector3(f[part*7],f[part*7+2],-f[part*7+1])
			var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.035,at-Vector3.UP*0.40)
			var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or not hit["collider"].has_meta("half"):continue
			var body:RigidBody3D=hit["collider"] as RigidBody3D
			if body==null and native_static_mesh:continue
			var normal:Vector3=hit["normal"]
			if normal.y<0.62:continue
			var point:Vector3=hit["position"]
			var v:=Vector3(velocities[part*6],velocities[part*6+2],-velocities[part*6+1])
			var surface_v:Vector3=Vector3.ZERO
			if body!=null:
				if not body.freeze:surface_v=body.linear_velocity+body.angular_velocity.cross(point-body.global_position)
				elif int(body.get_meta("map_motion",{}).get("mode",0)) in [1,2]:
					var linear:Vector3=body.get_meta("map_velocity",Vector3.ZERO);var angular:Vector3=body.get_meta("map_angular",Vector3.ZERO)
					surface_v=linear+angular.cross(point-body.global_position)
			v-=surface_v
			if absf(v.dot(normal))>0.75:continue
			var slide:Vector3=v-normal*v.dot(normal)
			if slide.length()<0.035 or slide.length()>4.0:continue
			var foot_mass:float=float(agents[id]["rig"][part]["mass"])
			var effective:float=foot_mass if body==null or body.freeze else (foot_mass*body.mass)/(foot_mass+body.mass)
			var impulse:Vector3=(-slide*effective*0.68*prop_traction).limit_length(3.0*minf(prop_traction,1.0))
			# Equal and opposite impulse on moveable props; no world-space pinning.
			runtime.impulse(id,part,at,impulse)
			if body!=null and not body.freeze:body.apply_impulse(-impulse,point-body.global_position)

func _sync_native_network()->void:
	# Always execute after all gameplay controllers and before native stepping.
	# The SDK independently preempts its network for native tasks/leashes/shot.
	var weak:bool=bool(presentation_settings.values.get("network_weak_brace",false)) and runtime.has_method("weak_brace_support") and runtime.weak_brace_support()
	var enabled:bool=(weak or bool(awareness_options.get("native_network",true))) and _delirium_awareness_active()
	if awareness_controller!=null:awareness_controller.native_network=weak or bool(awareness_options.get("native_network",true))
	for id in agents:
		if float(agents[id]["health"])<=0.0 or runtime.is_dead(id):
			var transitioning:bool=sandbox!=null and sandbox.brain.fatal_motion.has(id)
			runtime.native_hazard(id,0,0);runtime.network_enable(id,0)
			runtime.network_lock(id,0 if transitioning else 1)
			continue
		var foreign:bool=_skate_owns(id) or _native_owns(id) or taxi_holds.has(id) or gta_task_holds.has(id) or (player_motion!=null and player_motion.physical_actor==id and player_motion.pose_applied)
		foreign=foreign or (player_motion!=null and player_motion.physical_actor==id) or (runtime.has_method("native_jumping") and runtime.native_jumping(id))
		foreign=foreign or (fire_system!=null and fire_system.active(id)) or (injuries!=null and injuries.owns(id)) or native_following.has(id) or native_walk_aim.has(id)
		if recovery!=null:foreign=foreign or recovery.active(id) or recovery.frozen.has(id) or recovery.shot_locked(id) or recovery.action_states.has(id) or recovery.aim_states.has(id)
		if awareness_controller!=null and drag_id!=id:foreign=foreign or awareness_controller.busy(id)
		var fighter_animation:bool=false
		if sandbox!=null:
			var brain=sandbox.brain
			var action_kind:String=str(brain.actions.get(id,{}).get("kind",""))
			var sheriff:bool=str(sandbox.roles.get(id,""))=="Sheriff" or (id==sandbox.hero and sandbox.fighter_loadout=="Sheriff")
			var melee_pose:bool=action_kind=="Team swing" or (not brain.actions.has(id) and (agents[id].has("team_weapon") or agents[id].has("team_weapon_left")))
			var gun_pose:bool=sheriff and (action_kind in ["Gun aim","Threaten"] or brain.player_aiming.has(id) or sandbox.player_tools.owns(id))
			var gesture_pose:bool=brain.actions.has(id) and action_kind not in ["Dive","Flip attempt","Native wave","Fear curl","Tackle","Grapple","Nod","Shake head"]
			var social_pose:bool=brain.emotions.owns(id) or bool(brain.living.motion.physical_layers.get(id,{}).get("owned",false))
			var player_pose:bool=brain.manual_active.has(id) or brain.player_aiming.has(id) or sandbox.player_tools.owns(id)
			fighter_animation=not foreign and not brain.fatal_motion.has(id) and (melee_pose or gun_pose or gesture_pose or social_pose or player_pose or brain.restrained.has(id))
			foreign=foreign or brain.fatal_motion.has(id) or brain.actions.has(id) or brain.restrained.has(id) or brain.manual_active.has(id) or brain.player_aiming.has(id) or brain.emotions.owns(id) or sandbox.player_tools.owns(id) or social_pose
		# The old external-runtime choices continue owning their own actor controls.
		# Repeated enable is avoided in the bridge: only change when required.
		# PSAnimateStable treats the native network's external lock as a hard lock.
		# Temporarily disable autonomous decisions instead, leaving physical reactions intact.
		var manual_pose:bool=(player_motion!=null and player_motion.physical_actor==id and player_motion.pose_applied) or (sandbox!=null and sandbox.brain.custom_rise.has(id))
		var actor_network:bool=enabled and not ((fighter_animation and foreign) or manual_pose)
		var automatic:bool=actor_network and sdk_native_hazards and auto_hazard and bool(awareness_options.get("awareness",true))
		var brace_mode:int=int(hazard_brace and (extra_flags&128)!=0)
		var character_packet:Dictionary=awareness_controller.character_packet(id) if automatic and not foreign and awareness_controller!=null else {}
		if weak:
			# Release the weak task (and its borrowed balance options) when
			# the short live-hazard grace ends, without disabling other layers.
			brace_mode=2 if brace_mode!=0 and automatic and not foreign and awareness_controller!=null and (not character_packet.is_empty() or awareness_controller.weak_brace_allowed(id)) else 0
		runtime.native_hazard(id,int(automatic),brace_mode)
		runtime.network_enable(id,int(actor_network))
		runtime.network_lock(id,0 if fighter_animation or manual_pose else int(foreign or not enabled))
		var packet:Dictionary=awareness_controller.native_packet(id) if actor_network and not automatic and not foreign and awareness_controller!=null else {}
		if not character_packet.is_empty():packet=character_packet
		if packet.is_empty():runtime.network_hazard(id,0,PackedFloat32Array())
		else:runtime.network_hazard(id,int(packet["id"]),packet["data"])
		if agents[id].has("player_idle_state") and recovery!=null:
			var a:Dictionary=agents[id]
			var desired:Vector3=native_move_inputs.get(id,Vector3.ZERO)
			var moving:bool=desired.length()>=0.10
			var busy:bool=foreign or fighter_animation or manual_pose or not enabled or (runtime.task_running(id) and not runtime.is_balancing(id))
			if sandbox!=null:
				busy=busy or sandbox.brain.living.motion.owns(id) or sandbox.brain.living.motion.seated_actors.has(id) or sandbox.brain.living.vehicles.owns(id)
				var brain_move:Vector2=sandbox.brains.get(id,{}).get("move",Vector2.ZERO)
				moving=moving or brain_move.length()>=0.10
				if player_mode and id==sandbox.hero:
					moving=moving or (stick+touch_stick).length()>=0.10 or PCBindings.down("forward") or PCBindings.down("back") or PCBindings.down("left") or PCBindings.down("right")
			var active_idle:bool=bool(a.player_idle_state.owned)
			var eligible:bool=not busy and not moving and runtime.is_balancing(id) and not runtime.is_fallen(id) and runtime.velocity(id).length()<(0.46 if active_idle else 0.28)
			var f:=PackedFloat32Array()
			if eligible:
				f=runtime.part_frames(id)
				eligible=rig_idle_driver.finite_packet(f) and (rig_idle_driver.p(f,12)-rig_idle_driver.p(f,0)).normalized().z>0.82 and recovery.feet_supported(id,f) and not recovery.has_cuts(id)
			rig_idle_driver.tick(runtime,id,a.rig,a.player_idle_state,f,eligible,busy)
		if agents[id].has("custom_idle") and recovery!=null:
			var a:Dictionary=agents[id]
			var physical_role:bool=manual_pose or (sandbox!=null and sandbox.brain.physical(id))
			var desired:Vector3=native_move_inputs.get(id,Vector3.ZERO)
			var eligible:bool=not foreign and not fighter_animation and not physical_role and runtime.is_balancing(id) and not runtime.is_fallen(id) and desired.length()<0.10 and runtime.velocity(id).length()<0.35 and recovery.feet_supported(id) and not recovery.has_cuts(id) and (not runtime.task_running(id) or runtime.is_balancing(id))
			if eligible:
				var accepted:bool=creator_mods.Author.follow_idle(runtime,id,a.custom_rig_bones,a.custom_idle,a.custom_idle_bind,sim_elapsed+float(id)*0.73)
				if not accepted and a.get("custom_idle_owned",false):creator_mods.Author.stop_idle(runtime,id)
				a["custom_idle_owned"]=accepted
			elif a.get("custom_idle_owned",false):
				# Do not clear a new foreign owner's pose. The native short timeout handles handoff.
				if not foreign and not fighter_animation and not physical_role:creator_mods.Author.stop_idle(runtime,id)
				a["custom_idle_owned"]=false
		if (agents[id].has("als_skin") or agents[id].has("modern_profile")) and recovery!=null:
			var physical_role:bool=manual_pose or (sandbox!=null and (sandbox.brain.physical(id) or sandbox.brain.living.motion.owns(id) or sandbox.brain.living.vehicles.owns(id)))
			var desired:Vector3=native_move_inputs.get(id,Vector3.ZERO)
			var busy:bool=foreign or fighter_animation or physical_role or (runtime.task_running(id) and not runtime.is_balancing(id))
			var eligible:bool=not busy and runtime.is_balancing(id) and not runtime.is_fallen(id) and desired.length()<.10 and runtime.velocity(id).length()<.28
			var idle_frames:=PackedFloat32Array()
			if eligible:
				idle_frames=runtime.part_frames(id)
				eligible=idle_frames.size()==147 and recovery.feet_supported(id,idle_frames) and not recovery.has_cuts(id)
			if agents[id].has("als_skin"):
				als_mannequin.idle_tick(id,eligible,busy,sim_elapsed+float(id)*.73,idle_frames)
			elif agents[id].get("fred_skin",false):
				agents[id].modern_profile.idle(id,eligible,busy,sim_elapsed,idle_frames)
		# Idle supplies a low-priority native muscle target, not a kinematic pose.
		# Skip foreign animation owners; the native hazard controller can preempt
		# the arm weights on the very same step.
		if agents[id].get("character_model","")=="Wilma" and recovery!=null:
			var physical_role:bool=manual_pose or (sandbox!=null and (sandbox.brain.physical(id) or sandbox.brain.living.motion.owns(id) or sandbox.brain.living.vehicles.owns(id)))
			var desired:Vector3=native_move_inputs.get(id,Vector3.ZERO)
			var eligible:bool=not foreign and not fighter_animation and not physical_role and (not runtime.task_running(id) or runtime.is_balancing(id)) and runtime.is_balancing(id) and not runtime.is_fallen(id) and desired.length()<0.10 and runtime.velocity(id).length()<0.28 and recovery.feet_supported(id)
			if eligible and not recovery.has_cuts(id):
				var f:PackedFloat32Array=recovery.wilma_idle_target(id,runtime.part_frames(id),sim_elapsed+float(id)*0.73)
				var weight:float=minf(float(wilma_idle_owned.get(id,0.0))+0.045,0.64)
				if f.size()==147 and runtime.follow_arms(id,f,weight)>=0:wilma_idle_owned[id]=weight
			elif wilma_idle_owned.has(id):
				# Never clear another owner's new animation. PSAnimate's short
				# timeout and native reaction gate handle foreign handoff.
				if not foreign and not fighter_animation and not physical_role:runtime.follow_arms(id,PackedFloat32Array(),0.0)
				wilma_idle_owned.erase(id)

func _physics_process(delta:float) -> void:
	if is_instance_valid(creator_studio):return
	if lan!=null and lan.is_client() and not lan.skate_room:
		if catalog!=null:catalog.tick()
		lan.client_tick(delta);return
	if frontend_active:return
	if lan!=null:lan.process_world_commands()
	if catalog!=null:
		catalog.tick()
		catalog.accessories.tick(delta)
	revamp_tools.tick(self,delta)
	revamp_fx.tick(delta)
	if queued_pointer:
		queued_pointer = false
		_pick_pointer(queued_ray_origin,queued_ray_direction)
		if pending_touch>=0:
			if view_touches.has(pending_touch) and _holding():
				grab_touch=pending_touch
				pointer=view_touches[grab_touch]["pos"]
				_refresh_grab_target()
			pending_touch=-1
		if mouse_down and _holding():_refresh_grab_target()
		if release_after_pick:
			release_after_pick = false
			_end_pointer()
	for p in props:
		if is_instance_valid(p) and Construction.anchored(p) and not p.freeze:
			p.freeze=true;p.linear_velocity=Vector3.ZERO;p.angular_velocity=Vector3.ZERO
	if session_mode==3 and animator!=null:
		animator.tick(delta);_prop_ao_tick(delta);return
	_taxi_vehicle_tick(delta)
	if mechanisms!=null:mechanisms.tick(delta)
	if body_parts_tool!=null:body_parts_tool.tick(delta)
	if map_maker!=null:map_maker.tick(delta,running)
	_prop_ao_tick(delta)
	if runtime == null: return
	_update_actor_lod()
	if city!=null and running:city.tick(delta)
	if running and not monsters.spiders.is_empty():monsters.tick(delta)
	if agents.is_empty() and sdk_animals.is_empty() and not is_instance_valid(drag_prop):
		if fire_system!=null and running:fire_system.step(delta);fire_system.render()
		return
	if is_instance_valid(drag_prop):
		if tool=="Move":
			drag_prop.global_transform=Transform3D(revamp_move_basis,drag_goal+revamp_move_offset)
			drag_prop.linear_velocity=Vector3.ZERO;drag_prop.angular_velocity=Vector3.ZERO;box_cache_count=-1
		else:
			var force: Vector3 = ((drag_goal-drag_prop.global_position)*grab_spring-drag_prop.linear_velocity*grab_damping)*drag_prop.mass
			drag_prop.apply_central_force(force.limit_length(drag_prop.mass*grab_max))
		if sandbox!=null:sandbox.brain.cortex.perception.mark(drag_prop,sandbox.hero,"drag")
	if not running and not single_step: return
	if not sdk_animals.is_empty() and not _native_mass_supported():_sdk_prop_feedback()
	accumulator = minf(accumulator+delta*speed,3.0/60.0) if running else 1.0/60.0
	if sandbox!=null:PlayerSandbox.Fighters.tick_grips(self,delta)
	var start := Time.get_ticks_usec()
	var native_us:int=0
	var steps := 0
	while accumulator >= 1.0/60.0-0.00001 and steps < 3:
		native_move_inputs.clear()
		if sandbox!=null:sandbox.player_tools.begin_simulation_tick()
		if session_mode==4 and skate!=null:skate.tick(1.0/60.0)
		if not props.is_empty() or box_cache_count!=(0 if native_static_mesh else static_boxes.size()*13):_sync_boxes()
		if fire_system!=null:fire_system.gameplay(1.0/60.0)
		_slippery_props_tick(1.0/60.0)
		if selected >= 0:
			var keyboard := Vector2(float(PCBindings.down("right"))-float(PCBindings.down("left")),float(PCBindings.down("forward"))-float(PCBindings.down("back")))
			var move := Vector2.ZERO if (sandbox!=null and sandbox.brain.cortex.active()) or _expanded_spawn_active() or (is_instance_valid(mobile_hud) and mobile_hud.editing) or (is_instance_valid(gesture_wheel) and gesture_wheel.visible) else (keyboard+stick+touch_stick).limit_length(1.0)
			if session_mode==4 and skate!=null and skate.active:pass
			elif free_move:
				# Camera translation is handled once per real-time process frame, even while paused.
				if player_mode and sandbox!=null:sandbox.tick(1.0/60.0,Vector2.ZERO)
				else:runtime.walk(selected,0.0,0.0,yaw)
			elif taxi_drive:
				if player_mode and sandbox!=null:sandbox.tick(1.0/60.0,Vector2.ZERO)
				else:runtime.walk(selected,0.0,0.0,yaw)
			elif player_mode and sandbox!=null:
				if click_walk_id==sandbox.hero:move=_click_walk_input(move)
				sandbox.tick(1.0/60.0,move)
			elif click_walk_id!=selected and recovery != null and not recovery.rising(selected) and not recovery.shot_locked(selected) and (sandbox==null or not sandbox.brain.physical(selected)):
				_set_native_move(selected,move,yaw,3.75 if PCBindings.down("sprint") else 2.35)
				if _native_wants_control(selected):pass
				else:_walk_actor(selected,move,yaw,1.0/60.0,drag_id==selected,PCBindings.down("sprint") or (sandbox!=null and sandbox.sprint))
		if not player_mode and sandbox!=null:sandbox.brain.tick(1.0/60.0,Vector2.ZERO)
		_click_walk_tick(1.0/60.0)
		_animal_walk_tick()
		_gta_task_tick(1.0/60.0)
		_taxi_hold_tick(1.0/60.0)
		if _delirium_awareness_active():awareness_controller.tick(1.0/60.0)
		_player_upright_assist()
		if recovery!=null:
			for id in agents:
				if sandbox!=null and sandbox.brain.fatal_motion.has(id):continue
				if recovery.shot_locked(id) or float(recovery.native_reaction_hold.get(id,0.0))>0.0:recovery.settle_shot(id,1.0/60.0)
		if injuries!=null:injuries.prepare(1.0/60.0)
		if recovery != null:
			for id in agents:
				if sandbox!=null and (sandbox.brain.fatal_motion.has(id) or sandbox.brain.living.vehicles.owns(id) or sandbox.brain.living.motion.seated_actors.has(id) or sandbox.brain.living.motion.owns(id)):continue
				if (injuries!=null and injuries.owns(id) and not recovery.shot_locked(id)) or _skate_owns(id) or _native_owns(id) or freefall_actors.has(id) or runtime.is_dead(id) or (sandbox!=null and (sandbox.brain.actions.has(id) or sandbox.brain.restrained.has(id) or sandbox.brain.player_aiming.has(id) or sandbox.brain.manual_active.has(id) or sandbox.brain.emotions.owns(id) or sandbox.player_tools.owns(id))):continue
				if agents[id].get("native_fitted",false):
					if recovery.rising(id):recovery.tick(id,1.0/60.0,false,drag_id==id,PackedFloat32Array())
					continue
				if _awareness_busy(id) or (sandbox!=null and sandbox.brain.custom_rise.has(id)):continue
				if player_motion!=null and player_motion.physical_actor==id and player_motion.pose_applied:continue
				if not player_mode and recovery.active(id) and not recovery.rising(id) and (id!=selected or taxi_drive or free_move):recovery.cancel(id)
				if not player_mode:recovery.action_tick(id,1.0/60.0)
				var pose_override: PackedFloat32Array = PackedFloat32Array()
				# Original clip playback owns recovery. Morpheme is advisory only.
				var result_recovery: String = recovery.tick(id,1.0/60.0,auto_recovery and (injuries==null or injuries.mobility(id)>0.0) and (injuries==null or not injuries.enabled or not injuries._ai(id) or injuries.uses_animated_rise(id)) and float(agents[id]["health"])>0.0 and (monsters.humanoids.has(id) or not (_delirium_awareness_active() and awareness_controller.supported(id))),drag_id==id,pose_override)
				if result_recovery != "": _set_status("Homer %d: %s" % [id,result_recovery])
		_freefall_tick(1.0/60.0)
		_hazard_tick(1.0/60.0)
		if drag_id >= 0: _step_homer_grab(1.0/60.0)
		if animal_drag_id>=0:_sdk_step_animal_grab(1.0/60.0)
		_platform_traction()
		var voluntary_step:int=sandbox.player_tools.before_native_step() if sandbox!=null else -1
		if injuries!=null:injuries.before_step(1.0/60.0)
		if sandbox!=null:sandbox.brain.fatal_tick(1.0/60.0)
		if lan!=null:lan.drive_guests()
		# Fitted actors use live-proportion physical get-up, regardless of role.
		if sandbox!=null and recovery!=null:
			for id in agents:
				if agents[id].get("native_fitted",false):sandbox.brain._custom_body_rise(id,1.0/60.0)
		_sync_native_network()
		if sandbox!=null:sandbox.brain.cortex.perception.before_step()
		if impact_response!=null:impact_response.before_step(1.0/60.0)
		var native_start:=Time.get_ticks_usec()
		_tick_revamp_blast(1.0/60.0)
		_sync_primitive_poses()
		var result: int = runtime.step()
		native_us+=Time.get_ticks_usec()-native_start
		if impact_response!=null:impact_response.after_step(1.0/60.0)
		if injuries!=null:injuries.after_step()
		if sandbox!=null:sandbox.player_tools.after_native_step(voluntary_step)
		if result < 0:
			running = false
			_set_status("Native step failed: " + str(runtime.last_error()))
			break
		if session_mode==4 and skate!=null:skate.post_physics(1.0/60.0)
		if sandbox!=null:sandbox.brain.cortex.perception.after_step()
		_bounded_prop_contacts(1.0/60.0)
		_sandbox_meat_tick(1.0/60.0)
		accumulator -= 1.0/60.0
		steps += 1
		sim_elapsed += 1.0/60.0
		face_clock += 1.0/60.0
		if impact_fx != null:impact_fx.tick(1.0/60.0)
		if fire_system!=null:fire_system.step(1.0/60.0)
		if single_step: break
	single_step = false
	_sdk_update_animals()
	for id in agents:
		var level:int=actor_lod.get(id,0)
		var stride:int=4 if level==1 else int(agents[id].get("visual_stride",1))
		if level<2 and (stride==1 or posmod(Engine.get_physics_frames()+id,stride)==0 or id==selected or id==drag_id or (sandbox!=null and id==sandbox.hero)):_update_homer(id)
	if fire_system!=null and steps>0:fire_system.render()
	live_ms = (Time.get_ticks_usec()-start)/1000.0
	native_live_ms=native_us/1000.0
	host_live_ms=maxf(0.0,live_ms-native_live_ms)
	physics_steps_live=steps

func _update_actor_lod()->void:
	var now:float=Time.get_ticks_msec()*0.001
	if cam==null or now<lod_next:return
	lod_next=now+0.18
	var mobile:=OS.has_feature("mobile")
	var crowded:=agents.size()>=(4 if mobile else (2 if presentation_settings.pc_performance_enabled() else 8))
	var eye:Vector3=cam.global_position
	var forward:Vector3=-cam.global_basis.z
	for id in agents:
		var offset:Vector3=runtime.center(id)-eye
		var d:float=offset.length()
		var essential:bool=id==selected or id==drag_id or (sandbox!=null and id==sandbox.hero)
		var level:int=0 if essential or d<(20.0 if OS.has_feature("mobile") else 35.0) else (1 if d<(55.0 if OS.has_feature("mobile") else 90.0) else 2)
		if session_mode==3 or session_mode==4:level=0
		# Only thin visual submissions. Native actors, AI and contacts keep ticking.
		var stride:=1
		if crowded and not essential and session_mode not in [3,4] and level==0:
			if offset.dot(forward)<-2.0:stride=4
			elif d>(8.0 if mobile else 16.0):stride=2
		agents[id]["visual_stride"]=stride
		if int(actor_lod.get(id,0))!=level:
			agents[id].root.visible=level<2
			if level<2:_update_homer(id)
		actor_lod[id]=level

func _wants_mouse_capture()->bool:
	if sandbox!=null and sandbox.brain.cortex.active():return false
	return not OS.has_feature("mobile") and not DisplayServer.get_name()=="headless" and session_mode==5 and player_mode and not sandbox_free_cursor and not frontend_active and not frontend_input_blocked and not dock_visible and not (drawn_ui!=null and drawn_ui.enabled() and (drawn_ui.menu_open or drawn_ui.tool_tuning_open())) and not (gesture_wheel!=null and gesture_wheel.visible) and not (is_instance_valid(mobile_hud) and mobile_hud.editing) and not (is_instance_valid(player_vitals) and player_vitals.death_active)
func _sync_sandbox_mouse()->void:
	if OS.has_feature("mobile"):return
	if _wants_mouse_capture():
		if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	elif Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and session_mode!=4:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func _rotation_tick(dt:float)->void:
	if not is_instance_valid(rotation_pad):return
	var placing:bool=catalog!=null and is_instance_valid(catalog.preview)
	var held:bool=_holding()
	var experimental:bool=drawn_ui!=null and drawn_ui.enabled() and session_mode==0
	var k:float=clampf(ui_root.size.y/720.0,0.55,1.4)
	rotation_pad.configure_exact(experimental,k*0.70 if experimental else 1.0)
	rotation_pad.visible=OS.has_feature("mobile") and session_mode==0 and not frontend_active and not ui_hidden and not _expanded_spawn_active() and (experimental or (free_move and (placing or held)))
	var base_position:=Vector2(ui_root.size.x-354*k,ui_root.size.y-284*k) if experimental else Vector2(maxf(90,ui_root.size.x-160),maxf(80,ui_root.size.y-230))
	var requested:float=clampf(float(presentation_settings.values.get("touch_size",50.0))/50.0,0.02,2.0)
	var offset:Vector2=ui_root.size-base_position
	var fit:float=minf(ui_root.size.x/maxf(1.0,offset.x),ui_root.size.y/maxf(1.0,offset.y))
	var factor:float=minf(requested,maxf(1.0,fit))
	rotation_pad.scale=Vector2.ONE*factor
	rotation_pad.position=ui_root.size-offset*factor
	var axis:=Vector3.ZERO
	if OS.has_feature("mobile"):
		if not rotation_pad.visible:rotation_pad.clear();return
		axis=rotation_pad.world_axis(cam)
	elif session_mode==0 and not frontend_active and not ui_hidden and not _expanded_spawn_active() and not (get_viewport().gui_get_focus_owner() is LineEdit):
		axis=Vector3.UP*(float(PCBindings.down("room_rotate_right"))-float(PCBindings.down("room_rotate_left")))+cam.global_basis.x*(float(PCBindings.down("room_rotate_up"))-float(PCBindings.down("room_rotate_down")))
	if axis.length_squared()<0.001:return
	if placing:
		catalog.preview.global_basis=(Basis(axis.normalized(),axis.length()*dt*2.1)*catalog.preview.global_basis).orthonormalized();return
	if map_maker!=null and map_maker.dragging and map_maker._valid():
		map_maker.selected.global_rotate(axis.normalized(),axis.length()*dt*2.1);return
	if is_instance_valid(drag_prop) and not drag_prop.freeze:
		drag_prop.angular_velocity=drag_prop.angular_velocity.lerp(axis*3.2,clampf(dt*12.0,0.0,1.0));return
	if drag_id>=0 and agents.has(drag_id) and drag_part>=0:
		var f:PackedFloat32Array=runtime.part_frames(drag_id);var j:int=drag_part*7
		if f.size()<j+7:return
		var p:=Vector3(f[j],f[j+2],-f[j+1]);var d:Dictionary=agents[drag_id].rig[drag_part]
		var arm:Vector3=axis.normalized().cross(Vector3.UP if absf(axis.normalized().y)<0.9 else Vector3.RIGHT).normalized()*maxf(0.05,float(d.radius))
		var impulse:Vector3=axis.cross(arm).normalized()*axis.length()*clampf(float(d.mass)*dt*4.0,0.0,1.4)
		runtime.impulse(drag_id,drag_part,p+arm,impulse);runtime.impulse(drag_id,drag_part,p-arm,-impulse)
	if animal_drag_id>=0 and sdk_animals.has(animal_drag_id):
		var p:Vector3=_sdk_animal_pose(animal_drag_id,animal_drag_part).origin
		var arm:Vector3=axis.normalized().cross(Vector3.UP if absf(axis.normalized().y)<0.9 else Vector3.RIGHT).normalized()*0.09
		var impulse:Vector3=axis.cross(arm).normalized()*axis.length()*dt*9.0
		runtime.animal_hit(animal_drag_id,animal_drag_part,p+arm,impulse,0.0);runtime.animal_hit(animal_drag_id,animal_drag_part,p-arm,-impulse,0.0)
func _process(delta:float) -> void:
	if is_instance_valid(creator_studio):return
	_sync_sandbox_mouse()
	_rotation_tick(delta)
	MusicManager.set_context(frontend_active)
	if skate!=null and session_mode!=5:skate.background_tick()
	if mechanisms!=null and is_instance_valid(mechanisms.touch_bar):mechanisms.touch_bar.visible=player_mode and not frontend_active and not dock_visible and not ui_hidden and not (lan!=null and (lan.ready_for_clients or lan.world_ready))
	if frontend_active:
		camera_slide=Vector2.ZERO;freecam_velocity=Vector3.ZERO;return
	if camera_slide.length_squared()>0.000001:
		var step:=camera_slide*(1.0-exp(-18.0*delta))
		camera_slide-=step;_apply_orbit_delta(step)
	else:camera_slide=Vector2.ZERO
	perf_clock+=delta
	var refresh_stats:bool=perf_clock>=0.20
	if refresh_stats:
		perf_clock=0.0
		if drawn_ui!=null and drawn_ui.enabled():drawn_ui.refresh()
	if skate!=null:skate.ui_tick()
	if free_move and cam!=null and not _expanded_spawn_active() and not (sandbox!=null and sandbox.brain.cortex.active()):
		var keys:=Vector2(float(PCBindings.down("right"))-float(PCBindings.down("left")),float(PCBindings.down("forward"))-float(PCBindings.down("back")))
		var motion:Vector2=(keys+stick+touch_stick).limit_length(1.0)
		var vertical:=float(PCBindings.down("up"))-float(PCBindings.down("down"))
		if mobile_hud!=null:
			vertical+=float(mobile_hud.pressed_actions.has("Up"))-float(mobile_hud.pressed_actions.has("Down"))
		var vector:Vector3=(-cam.global_basis.z*motion.y+cam.global_basis.x*motion.x+Vector3.UP*vertical).limit_length(1.0)
		freecam_velocity=freecam_velocity.lerp(vector*freecam_speed,1.0-exp(-14.0*delta))
		target+=freecam_velocity*delta
	else:freecam_velocity=Vector3.ZERO
	if taxi_drive and not free_move and is_instance_valid(taxi):
		target=target.lerp(taxi.global_position+Vector3.UP*0.6,minf(delta*6.0,1.0))
	var focus_id:int=_camera_focus_actor()
	if runtime != null and agents.has(focus_id):
		if follow and not free_move and not taxi_drive:
			var focus:Vector3=runtime.center(focus_id)
			target=target.lerp(focus,minf(delta*6.0,1.0))
		if refresh_stats:agent_label.text = "Homer %d | %s | %d FPS | %.1f ms (SDK %.1f)" % [focus_id,"getting up" if recovery != null and recovery.rising(focus_id) else ("animated movement" if recovery != null and recovery.active(focus_id) else ("fallen" if runtime.is_fallen(focus_id) else ("balancing" if runtime.is_balancing(focus_id) else "active"))),Engine.get_frames_per_second(),live_ms,native_live_ms]
	# Apply only one camera transform per rendered frame. Native Skate camera or orbit, not both.
	if session_mode==4 and skate!=null:
		if not skate.camera_tick():_update_camera()
	else:
		_update_camera()
		if session_mode==3 and animator!=null:animator.camera_tick()
	if revamp_shake>0.001 and cam!=null:
		cam.global_position+=cam.global_basis*Vector3(randf_range(-1,1),randf_range(-1,1),0)*revamp_shake
		revamp_shake=maxf(0.0,revamp_shake-delta*.9)
	_update_floating_weapon(delta)
	if _holding():_refresh_grab_target()
	if sandbox!=null:
		sandbox.beam_tick()
		sandbox.player_tools.first_person_visual_tick(delta)
		sandbox.brain.cortex.ui_tick()
		if refresh_stats and player_mode and sandbox_state!=null and agents.has(sandbox.hero):
			var item:String=str(runtime.weapon_name(weapon_idx)) if sandbox.equipped=="Gun" and weapon_idx>=0 else sandbox.fighter_loadout if sandbox.equipped=="Fists" and sandbox.fighter_loadout not in ["Fighter","Sheriff"] else sandbox.equipped
			sandbox_state.text="HP %.0f · %s · %d" % [agents[sandbox.hero]["health"],item,agents.size()]
	if refresh_stats and dock_state != null and runtime != null and agents.has(selected):
		dock_state.text = "%s %d · %s" % [str(agents[selected].get("role","Homer")),selected, "getting up" if recovery != null and recovery.rising(selected) else ("animated movement" if recovery != null and recovery.active(selected) else ("fallen" if runtime.is_fallen(selected) else ("balancing" if runtime.is_balancing(selected) else "active")))]
	if pause_button != null and refresh_stats: pause_button.text = "Pause" if running else "Resume"
	if mobile_pause_button!=null and refresh_stats:mobile_pause_button.text="Ⅱ" if running else "▶"
	if mobile_hud!=null and mobile_hud.visible:
		var melee:bool=sandbox!=null and sandbox.equipped=="Fists" and sandbox.fighter_loadout not in ["Fighter","Sheriff"]
		var label:String=sandbox.fighter_loadout.to_upper() if melee else (str(runtime.weapon_name(weapon_idx)).to_upper().trim_prefix("WEAPON_").left(10) if sandbox!=null and sandbox.equipped=="Gun" and weapon_idx>=0 else str(sandbox.equipped).to_upper() if sandbox!=null else "WEAPONS")
		var remaining:float=player_motion.getup_remaining() if session_mode==5 else 0.0
		if absf(mobile_hud.getup_cooldown-remaining)>0.02 or (remaining==0.0 and mobile_hud.getup_cooldown>0.0):
			mobile_hud.getup_cooldown=remaining;mobile_hud.queue_redraw()
		if sandbox!=null and sandbox.equipped=="Gun" and player_mode:label=sandbox.ammo_label()
		mobile_hud.update_context(str(sandbox.equipped) if sandbox!=null else "Physgun",tool,_holding(),sandbox!=null and sandbox.sprint,melee,label)
		if sandbox!=null and mobile_hud.crouching!=sandbox.player_tools.crouched:
			mobile_hud.crouching=sandbox.player_tools.crouched;mobile_hud.queue_redraw()
		if sandbox!=null and sandbox.hero>=0:
			var value:float=sandbox.brain.energy(sandbox.hero)
			if absf(mobile_hud.stamina-value)>0.1:mobile_hud.stamina=value;mobile_hud.queue_redraw()
	if refresh_stats and mobile_stats!=null and mobile_stats.visible:
		mobile_stats.text=agent_label.text if not player_mode else ("%s  •  %s" % [sandbox_state.text,agent_label.text] if sandbox!=null else agent_label.text)
	if taxi_drive and is_instance_valid(taxi):
		var taxi_text:String="Taxi %.0f km/h • %s"%[taxi.linear_velocity.length()*3.6,"Hold active" if taxi_holds.has(selected) else "Hold: off"]
		if mobile_stats!=null and mobile_stats.visible:mobile_stats.text=taxi_text
		if agent_label!=null:agent_label.text=taxi_text
	inspect_clock += delta
	if inspect_clock >= 0.25:
		inspect_clock = 0.0
		_update_inspector()

func _camera_focus_actor()->int:
	if session_mode==4 and skate!=null and skate.active and agents.has(skate.actor):return skate.actor
	if player_mode and sandbox!=null and agents.has(sandbox.hero):return sandbox.hero
	return selected

func _update_camera() -> void:
	if cam == null: return
	if sandbox!=null and sandbox.player_tools.eye_camera():
		if session_mode==5:cam.fov=maxf(base_camera_fov,70.0);fp_fov_override=true
		return
	if fp_fov_override:cam.fov=base_camera_fov;fp_fov_override=false
	if session_mode==5 and player_mode and not free_move and not taxi_drive and sandbox!=null and sandbox._alive(sandbox.hero) and mechanisms!=null:
		var right:=Vector3(cos(yaw),0,-sin(yaw))
		var direction:=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
		var pivot:Vector3=target+Vector3.UP*0.45
		var aim:Vector3=pivot+right*mechanisms.shoulder_offset*mechanisms.shoulder_side
		var desired:Vector3=aim+direction*mechanisms.shoulder_distance
		camera_wall_ray.from=pivot;camera_wall_ray.to=desired
		var obstruction:Dictionary=get_world_3d().direct_space_state.intersect_ray(camera_wall_ray)
		if not obstruction.is_empty():desired=pivot+(desired-pivot).normalized()*maxf(0.10,pivot.distance_to(obstruction.position)-0.12)
		cam.global_position=desired;cam.look_at(desired-direction*10.0,Vector3.UP);return
	cam.position = target+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*distance
	cam.look_at(target,Vector3.UP)

func _expanded_spawn_active()->bool:
	return catalog!=null and catalog.expanded and is_instance_valid(drawer) and drawer.visible and drawer_tabs.current_tab==tab_index.get("Spawn",-1)

func _unhandled_input(event:InputEvent) -> void:
	if sandbox!=null and sandbox.brain.cortex.active():return
	if _expanded_spawn_active():return
	if frontend_active or frontend_input_blocked or (lan!=null and lan.is_client()) or (is_instance_valid(player_vitals) and player_vitals.death_active):return
	if session_mode==4 and skate!=null and event is InputEventKey and skate.key(event):return
	if event is InputEventKey and event.pressed and not event.echo:
		if session_mode==0 and PCBindings.resolve("Playroom",event)=="room_freeze":_freeze_target(true);return
		if player_mode and sandbox!=null and not free_move and not taxi_drive:
			if session_mode==2 and sandbox.equipped=="Fists":
				var punch:String=PCBindings.resolve("Physical fighter",event)
				if not punch.is_empty():
					if sandbox.fighter_attack():return
					sandbox.brain.player_direction({"direction":punch.trim_prefix("punch_").capitalize(),"power":0.65});return
			var action:String=PCBindings.resolve("Player Sandbox",event)
			match action:
				"spawn":_open_named("Spawn")
				"cycle":_cycle_sandbox_weapon()
				"freeze":sandbox.freeze_target(true)
				"unfreeze":sandbox.freeze_target(false)
				"rotate":sandbox.rotate_target(Vector3.UP,PI/12)
				"tilt":sandbox.rotate_target(cam.global_basis.x,PI/12)
				"rotate_reverse":sandbox.rotate_target(Vector3.UP,-PI/12)
				"tilt_reverse":sandbox.rotate_target(cam.global_basis.x,-PI/12)
				"crouch":
					if not (session_mode==5 and player_motion.flying):sandbox.player_tools.crouched=not sandbox.player_tools.crouched
				"undo":sandbox.undo()
				"throw":sandbox.throw_held()
				"unfreeze_all":sandbox.unfreeze_all()
				"reload":
					if sandbox.equipped=="Toolgun":_open_named("Body Parts" if tool in ["Attach Body Part","Spawn Body Part"] else "Complex Mechanisms")
					else:sandbox.reload_weapon()
				"attack":sandbox.player_attack(false)
				"guard":sandbox.player_special("Box guard")
				"suplex":sandbox.player_special("Suplex")
				"aim_fire":sandbox.player_attack(true)
				"jump":_hero_jump()
				"ride":
					if session_mode==5:mechanisms.advanced.ride()
				"climb":
					if session_mode==5:player_motion.request_climb()
				"ragdoll":
					if session_mode==5:player_motion.request_physical(false)
				"active":
					if session_mode==5:player_motion.request_active_physical()
				"dive":
					if session_mode==5:player_motion.request_physical(true)
				"getup":
					if session_mode==5:player_motion.request_getup()
				"release":
					if session_mode==5:player_motion.request_release()
				"curl":
					if session_mode==5:player_motion.request_gesture("G_BODYTWEAK_NB_CYC_CANNONBALL")
				"camera":_toggle_camera()
				"clean":_toggle_clean_view()
			return
		# Freecam/taxi use their own movement context, not player actions.
		if player_mode and PCBindings.resolve("Player Sandbox",event)=="camera":_toggle_camera();return
		if free_move and not PCBindings.resolve("Free camera / Editor",event).is_empty():return
		match PCBindings.resolve("Studio / Animator",event):
			"studio_clean": _toggle_clean_view()
			"studio_camera": _toggle_camera()
			"taxi": _toggle_taxi_drive()
			"taxi_hold": _toggle_taxi_hold()
			"play":
				if session_mode==3:animator.toggle_play()
				else:running = not running
			"step":
				running = false
				single_step = true
			"reset": _reset_selected()
			"stop": _task("stop")
			"next": _next_homer()
			"ball": _throw_kind("Ball")
			"block": _throw_kind("Block")
			"crate": _spawn_prop("Crate")
			"slow": speed = maxf(0.0625,speed*0.5)
			"fast": speed = minf(4.0,speed*2.0)
	if event is InputEventMouseButton and not OS.has_feature("mobile") and event.device!=-1:
		if not event.pressed or (not _wants_mouse_capture() and not _inside_view(event.position)):return
		var click_pos:Vector2=sandbox.player_tools.center_screen() if _wants_mouse_capture() else event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			mouse_down=true
			if session_mode==3 and animator!=null:
				animator.pointer_empty=false
				if mobile_hud.visible and mobile_hud.hit(event.position)=="Move":
					touch_stick=mobile_hud.movement(event.position);animator_mouse_stick=true;return
			if sandbox!=null and sandbox.player_tools.equipped():sandbox.player_tools.set_fire(true)
			else:_begin_pointer(click_pos)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			orbit_mouse=true
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var change:float=-0.4 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.4
			if _holding():_phys_distance(change)
			else:distance=clampf(distance+change,1.5,20.0)

var animator_mouse_stick:=false
func _desktop_owned_input(event:InputEvent)->bool:
	# Button ownership is independent. Capture release/motion even outside the view.
	if OS.has_feature("mobile") or event.device==-1:return false
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and mouse_down:
			mouse_down=false
			if animator_mouse_stick:
				animator_mouse_stick=false;touch_stick=Vector2.ZERO;mobile_hud.release_move();return true
			if sandbox!=null:sandbox.player_tools.fire_held=false
			if queued_pointer:release_after_pick=true
			else:_end_pointer()
			return true
		if event.button_index==MOUSE_BUTTON_RIGHT and orbit_mouse:
			orbit_mouse=false
			return true
	if event is InputEventMouseMotion and (mouse_down or orbit_mouse):
		# Update the held tool pointer first; orbit refreshes the ray in the new view.
		if animator_mouse_stick:
			touch_stick=mobile_hud.movement(event.position);return true
		if mouse_down:pointer=event.position
		if session_mode==3 and animator!=null and mouse_down and not queued_pointer and not _holding() and (animator.pointer_empty or animator.playing):
			_orbit_touch(event.relative);return true
		if orbit_mouse:_orbit_touch(event.relative)
		elif mouse_down:_refresh_grab_target()
		return true
	return false

func _holding()->bool:
	return revamp_tools.holding() or animal_drag_id>=0 or drag_id>=0 or is_instance_valid(drag_prop) or (session_mode==3 and animator!=null and animator.dragging) or (map_maker!=null and map_maker.dragging)
func _refresh_grab_target()->void:
	if cam==null or not _holding():return
	var vp:Vector2=Vector2(render_view.size)*0.5 if sandbox!=null and sandbox.player_tools.equipped() else _view_point(pointer)
	drag_goal=cam.project_ray_origin(vp)+cam.project_ray_normal(vp)*drag_depth
	if revamp_tools.holding():revamp_tools.drag(self)
	if map_maker!=null and map_maker.dragging:map_maker.drag_to(drag_goal)
	elif session_mode==3 and animator!=null and animator.dragging:animator.drag_to(drag_goal)
func _orbit_touch(relative:Vector2)->void:
	if cam==null:return
	var angular:=Vector2(-relative.x*0.006*camera_sensitivity*(-1.0 if invert_camera_x else 1.0),relative.y*0.006*camera_sensitivity*(-1.0 if invert_camera_y else 1.0))
	camera_slide=(camera_slide+angular*0.35).limit_length(0.20)
	_apply_orbit_delta(angular*0.65)
	_update_camera()
	_refresh_grab_target()
func _apply_orbit_delta(angular:Vector2)->void:
	if cam==null:return
	var previous:Vector3=cam.position
	yaw+=angular.x
	pitch=clampf(pitch+angular.y,-1.48,1.48)
	if free_move:target=previous-Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*distance
func _free_touch_ids()->Array:
	var ids:Array=[]
	for id in view_touches:
		if id!=grab_touch and id!=pending_touch:ids.append(id)
	return ids
func _touch_zoom(old_gap:float,new_gap:float)->void:
	if old_gap>10.0 and new_gap>10.0:
		distance=clampf(distance*old_gap/new_gap,1.2,25.0)
		_update_camera()
		_refresh_grab_target()
func _cancel_physical_controls()->void:
	if player_motion!=null:player_motion.set_pose_held(false)
	if sandbox!=null:
		sandbox.brain.reset_manual()
		if sandbox.player_tools.fire_held:_end_pointer()
		sandbox.player_tools.clear_input()
	if mobile_hud!=null:
		for id in control_touches.keys():
			var action:String=control_touches[id]
			if action in ["PunchStick","LeftHand","RightHand","BothHands","Guard","PhysFire","Crouch","Near","Far","Rotate","Tilt"]:
				mobile_hud.end_drag(action,true);control_touches.erase(id)
func _physical_touch(name:String,command:Dictionary={},on:bool=true)->void:
	if sandbox==null or session_mode!=2 or sandbox.equipped!="Fists":return
	if name=="PunchStick":sandbox.brain.player_direction(command)
	elif name in ["LeftHand","RightHand","BothHands","Guard"]:
		var v:Vector2=mobile_hud.drag_vectors.get(name,Vector2.ZERO)
		sandbox.brain.set_manual(name,v,on)
func _open_gesture_wheel() -> void:
	if session_mode != 5 or gesture_wheel == null or player_motion == null or sandbox == null or free_move or taxi_drive: return
	if not player_mode or not agents.has(sandbox.hero): return
	# Release only input ownership; don't leave stuck buttons/weapon fire when the modal opens.
	_cancel_physical_controls()
	_end_pointer()
	mouse_down = false
	orbit_mouse = false
	control_touches.clear()
	view_touches.clear()
	move_touch = -1
	touch_stick = Vector2.ZERO
	if mobile_hud != null: mobile_hud.reset_controls()
	sandbox.player_tools.set_fire(false)
	gesture_wheel.open_wheel(player_motion.core.mode == "Air")

func _open_pose_wheel()->void:
	if session_mode!=5 or gesture_wheel==null or sandbox==null or free_move or taxi_drive or not player_mode or not agents.has(sandbox.hero):return
	_open_gesture_wheel();gesture_wheel.open_poses()
func _open_weapon_wheel()->void:
	if not player_mode or sandbox==null or gesture_wheel==null or free_move or taxi_drive or not sandbox._alive(sandbox.hero):return
	_cancel_physical_controls();_end_pointer();mouse_down=false;orbit_mouse=false
	control_touches.clear();view_touches.clear();move_touch=-1;touch_stick=Vector2.ZERO
	if mobile_hud!=null:mobile_hud.reset_controls()
	sandbox.player_tools.set_fire(false);sandbox.brain.player_fire_pending=false
	var guns:Array=[]
	for i in range(runtime.weapon_count()):
		var weapon_name:String=str(runtime.weapon_name(i))
		if weapon_name.to_upper().trim_prefix("WEAPON_") in SandboxWeaponFX.SUPPORTED:guns.append([weapon_name.trim_prefix("WEAPON_").capitalize(),"Gun:"+str(i)])
	gesture_wheel.open_weapons({"Guns":guns})
func _select_wheel_weapon(key:String)->void:
	if not player_mode or not sandbox._alive(sandbox.hero):return
	if key.begins_with("Gun:"):
		var index:int=int(key.trim_prefix("Gun:"))
		if index<0 or index>=runtime.weapon_count():return
		sandbox.holster_player_weapons();sandbox.fighter_loadout="Fighter";weapon_idx=index;sandbox.firearm_owned(index);sandbox.ammo(index);_sandbox_tool("Hero shoot");return
	if key not in ["Fists","Physgun","Toolgun"]:return
	if player_motion!=null:
		player_motion.melee_action.clear();player_motion.melee_queued=false;player_motion.gta_strike.clear();player_motion.gta_queued=false
	sandbox.brain.finish(sandbox.hero);sandbox.holster_player_weapons();sandbox.fighter_loadout="Fighter"
	_sandbox_tool("Hero melee" if key=="Fists" else "Grab" if key=="Physgun" else "Complex Mechanisms")
func _open_sandbox_touch_editor()->void:
	if not player_mode or not is_instance_valid(mobile_hud):return
	_cancel_physical_controls();_end_pointer();mouse_down=false;orbit_mouse=false
	control_touches.clear();view_touches.clear();move_touch=-1;touch_stick=Vector2.ZERO
	mobile_controls_enabled=true;touch_seen=true;dock_visible=false;_update_layout();mobile_hud.show();mobile_hud.begin_edit()
func _wheel_gesture(kind: String, airborne: bool) -> void:
	if kind.begins_with("WEAPON_"):
		_select_wheel_weapon(kind.trim_prefix("WEAPON_"));return
	if session_mode != 5 or sandbox == null or not agents.has(sandbox.hero): return
	if kind.begins_with("HOLDPOSE_"):
		player_motion.select_pose(kind.trim_prefix("HOLDPOSE_"));return
	if kind=="CANCEL":
		player_motion.cancel_gesture();return
	if airborne:
		player_motion.request_gesture("G_BODYTWEAK_NB_CYC_" + kind)
	else:
		if player_motion.core.mode == "Air" or player_motion.core.mode in ["Catch", "Hang", "Mantle", "Settle"]: return
		if sandbox.equipped in ["Physgun","Gun","Toolgun"]:_select_wheel_weapon("Fists")
		player_motion.request_gesture("GESTURE_" + kind)

func _touch_action(name:String)->void:
	match name:
		"Gestures": _open_gesture_wheel()
		"PoseWheel": _open_pose_wheel()
		"HoldPose": player_motion.set_pose_held(true)
		"Flight": _toggle_physical_flight()
		"Ragdoll":
			if session_mode==5:player_motion.request_physical(false)
		"ActiveRagdoll":
			if session_mode==5:player_motion.request_active_physical()
		"Dive":
			if session_mode==5:player_motion.request_physical(true)
		"Climb":
			if session_mode == 5: player_motion.request_climb()
		"Release":
			if session_mode == 5: player_motion.request_release()
		"PhysFire":
			if sandbox!=null:sandbox.player_tools.set_fire(true)
		"Crouch":
			if sandbox!=null and not (session_mode==5 and player_motion.flying):sandbox.player_tools.crouched=not sandbox.player_tools.crouched
		"Near":_phys_distance(-0.5)
		"Far":_phys_distance(0.5)
		"Tilt":
			if sandbox!=null:sandbox.rotate_target(cam.global_basis.x,PI/12.0)
		"Grab":
			if not _holding():
				if player_mode:_sandbox_tool("Grab")
				else:_set_tool("Grab")
		"Shoot":_set_tool("Shoot")
		"Push":_set_tool("Push")
		"Camera":_toggle_camera()
		"Taxi":_toggle_taxi_drive()
		"TaxiGrab":_toggle_taxi_hold()
		"Brake":taxi_handbrake=true
		"Rise":_task("rise")
		"GetUp":
			if session_mode==5:player_motion.request_getup()
		"Throw":
			if sandbox!=null:sandbox.throw_held()
		"Rotate":_rotate_target()
		"Undo":_undo_spawn()
		"Unfreeze":_freeze_target(false)
		"Reload":
			if sandbox!=null and sandbox.equipped=="Toolgun":_open_named("Body Parts" if tool in ["Attach Body Part","Spawn Body Part"] else "Complex Mechanisms")
			elif sandbox!=null:sandbox.reload_weapon()
		"Attack":_player_attack()
		"Ride":
			if session_mode==5:mechanisms.advanced.ride()
		"Jump":_hero_jump()
		"Run":_sprint_toggle()
		"Equip": _open_weapon_wheel()
		"Layout": _open_sandbox_touch_editor()
		"Freeze":_freeze_target(true)
		"Spawn":_open_named("Spawn")
func _input(event:InputEvent)->void:
	if sandbox!=null and sandbox.brain.cortex.input_passthrough(event):return
	if is_instance_valid(creator_studio):return
	if frontend_active or frontend_input_blocked:return
	if lan!=null and lan.mode_panel_contains(event):return
	if catalog!=null and catalog.strip_input(event):get_viewport().set_input_as_handled();return
	if drawn_ui!=null and drawn_ui.strip_input(event):get_viewport().set_input_as_handled();return
	if is_instance_valid(rotation_pad) and rotation_pad.consume(event):get_viewport().set_input_as_handled();return
	if event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit and event.keycode!=KEY_ESCAPE:return
	if is_instance_valid(mobile_hud) and mobile_hud.editing and mobile_hud.editor_input(event):
		get_viewport().set_input_as_handled();return
	if session_mode==5 and not OS.has_feature("mobile") and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F2:
		sandbox_free_cursor=not sandbox_free_cursor;sandbox_drag_look=false;_end_pointer();mouse_down=false;orbit_mouse=false
		if sandbox!=null:sandbox.player_tools.fire_held=false
		_sync_sandbox_mouse();_set_status("Free cursor • drag left to look" if sandbox_free_cursor else "Mouse look • F2 releases cursor")
		get_viewport().set_input_as_handled();return
	if player_mode and not _expanded_spawn_active() and event is InputEventKey and event.pressed and not event.echo and PCBindings.resolve("Player Sandbox",event)=="weapons" and not (get_viewport().gui_get_focus_owner() is LineEdit):
		if gesture_wheel.visible:gesture_wheel.close_wheel()
		else:_open_weapon_wheel()
		get_viewport().set_input_as_handled();return
	if _expanded_spawn_active():
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode==KEY_ESCAPE or (PCBindings.resolve("Player Sandbox",event)=="spawn" and not (get_viewport().gui_get_focus_owner() is LineEdit))):
			catalog._return_to_world();get_viewport().set_input_as_handled();return
		# Leave UI events to Godot's GUI; no weapon or camera actions behind the menu.
		return
	if mechanisms!=null and is_instance_valid(mechanisms.touch_bar) and mechanisms.touch_bar.visible and (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton):
		if mechanisms.touch_bar.get_global_rect().has_point(event.position):return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		if gesture_wheel!=null and gesture_wheel.visible:
			gesture_wheel.close_wheel();get_viewport().set_input_as_handled();return
		if session_mode==4 and skate!=null and is_instance_valid(skate.touch_hud) and skate.touch_hud.gesture_menu:
			skate.touch_hud.close_gestures();get_viewport().set_input_as_handled();return
		if session_mode==4 and skate!=null and is_instance_valid(skate.touch_hud) and skate.touch_hud.editing:
			skate.touch_hud.cancel_editor();get_viewport().set_input_as_handled();return
		_open_main_menu();get_viewport().set_input_as_handled();return
	if is_instance_valid(player_vitals) and is_instance_valid(player_vitals.lan_button) and player_vitals.lan_button.is_visible_in_tree() and (event is InputEventMouseButton or event is InputEventScreenTouch) and player_vitals.lan_button.get_global_rect().has_point(event.position):return
	if is_instance_valid(player_vitals) and player_vitals.death_active:return
	if lan!=null and lan.is_client() and not lan.skate_room:
		if catalog!=null and catalog.input(event):get_viewport().set_input_as_handled();return
		if lan.client_event(event):get_viewport().set_input_as_handled();return
	# Release a held pose even if a modal menu intercepts the input.
	if session_mode==5 and player_motion!=null and event is InputEventKey and not event.pressed and PCBindings._base(PCBindings.event_code(event))==PCBindings._base(PCBindings.bindings["pose_hold"]):
		player_motion.set_pose_held(false)
	if gesture_wheel != null and gesture_wheel.visible and gesture_wheel.consume(event):
		get_viewport().set_input_as_handled()
		return
	if session_mode==5 and event is InputEventKey:
		var action:String=PCBindings.resolve("Player Sandbox",event)
		if not event.pressed and player_motion.pose_held and PCBindings._base(PCBindings.event_code(event))==PCBindings._base(PCBindings.bindings["pose_hold"]):
			player_motion.set_pose_held(false);get_viewport().set_input_as_handled();return
		if event.pressed and not event.echo:
			match action:
				"pose_hold":player_motion.set_pose_held(true);get_viewport().set_input_as_handled();return
				"flight":player_motion.toggle_flight();get_viewport().set_input_as_handled();return
				"poses":_open_pose_wheel();get_viewport().set_input_as_handled();return
				"gestures":_open_gesture_wheel();get_viewport().set_input_as_handled();return
	if session_mode==4 and skate!=null:
		if drawn_ui!=null and drawn_ui.enabled() and ((event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)) and drawn_ui.covers(event.position):return
		if event is InputEventScreenTouch and not touch_seen:
			touch_seen=true;_update_layout()
		if skate.input_touch(event):get_viewport().set_input_as_handled();return
		if skate.manual_camera_input(event):get_viewport().set_input_as_handled();return
		if event is InputEventMouseMotion:skate.mouse_motion(event)
	if session_mode==5 and not OS.has_feature("mobile") and not dock_visible and not (is_instance_valid(player_vitals) and player_vitals.death_active) and not (gesture_wheel!=null and gesture_wheel.visible):
		if event is InputEventMouseMotion and event.device!=-1 and (_wants_mouse_capture() or sandbox_drag_look):
			if _wants_mouse_capture():pointer=sandbox.player_tools.center_screen()
			_orbit_touch(event.relative);get_viewport().set_input_as_handled();return
		if sandbox_free_cursor and event is InputEventMouseButton and event.device!=-1 and event.button_index==MOUSE_BUTTON_LEFT:
			if not event.pressed and sandbox_drag_look:
				sandbox_drag_look=false;get_viewport().set_input_as_handled();return
			if event.pressed and _inside_view(event.position):
				sandbox_drag_look=true;get_viewport().set_input_as_handled();return
	if event is InputEventMouseMotion and _inside_view(event.position) and not orbit_mouse:pointer=event.position
	if catalog!=null and catalog.input(event):
		get_viewport().set_input_as_handled();return
	if _desktop_owned_input(event):
		get_viewport().set_input_as_handled()
		return
	# Touch IDs are independent of mouse emulation and the desktop input path.
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):return
	if mobile_hud==null or runtime==null:return
	if not touch_seen:
		touch_seen=true
		_update_layout()
	var id:int=int(event.get("index"))
	if event is InputEventScreenTouch:
		if event.pressed:
			if control_touches.has(id) or view_touches.has(id):return
			if drawn_ui!=null and drawn_ui.covers(event.position):return
			if drawer!=null and drawer.is_visible_in_tree() and drawer.get_global_rect().has_point(event.position):return
			if animator!=null and animator.covers(event.position):return
			if skate!=null and skate.covers(event.position):return
			var action:String=mobile_hud.hit(event.position) if mobile_hud.visible and (mobile_controls_enabled or free_move or taxi_drive) else ""
			if action=="Move" and move_touch>=0:action=""
			if action in ["PunchStick","LeftHand","RightHand","BothHands","Guard","HoldPose"] and action in control_touches.values():
				get_viewport().set_input_as_handled();return
			if not action.is_empty():
				control_touches[id]=action
				if action=="Move":
					move_touch=id;touch_stick=mobile_hud.movement(event.position)
				elif action in ["PunchStick","LeftHand","RightHand"]:
					var command:Dictionary=mobile_hud.start_drag(action,event.position);_physical_touch(action,command)
				elif action in ["BothHands","Guard"]:
					mobile_hud.set_action(action,true);_physical_touch(action)
				else:
					mobile_hud.set_action(action,true);_touch_action(action)
				get_viewport().set_input_as_handled()
				return
			if not _inside_view(event.position):return
			view_touches[id]={"pos":event.position,"start":event.position,"moved":false}
			# Any new thumb may acquire the grab; another thumb never cancels a pending pick.
			if tool in ["Grab","Move","Rope","Resize"] and not (sandbox!=null and sandbox.player_tools.equipped()) and not _holding() and pending_touch<0 and not queued_pointer:
				_begin_pointer(event.position)
				pending_touch=id if queued_pointer else -1
			get_viewport().set_input_as_handled()
		else:
			if control_touches.has(id):
				var action:String=control_touches[id]
				control_touches.erase(id)
				if id==move_touch:
					move_touch=-1;touch_stick=Vector2.ZERO;mobile_hud.release_move()
				elif action in ["PunchStick","LeftHand","RightHand"]:
					var command:Dictionary=mobile_hud.end_drag(action,event.canceled);_physical_touch(action,command,false)
				else:
					mobile_hud.set_action(action,false)
					if action in ["BothHands","Guard"]:_physical_touch(action,{},false)
					if action=="HoldPose" and player_motion!=null:player_motion.set_pose_held(false)
					if action=="Brake":taxi_handbrake=false
					if action=="PhysFire" and sandbox!=null:sandbox.player_tools.set_fire(false)
				get_viewport().set_input_as_handled()
				return
			if not view_touches.has(id):return
			var state:Dictionary=view_touches[id]
			view_touches.erase(id)
			if id==grab_touch or id==pending_touch:
				pointer=event.position
				_end_pointer()
			elif not bool(state["moved"]) and event.position.distance_to(state["start"])<=7.0 and not _holding() and tool not in ["Grab","Move","Camera"] and not event.canceled and _inside_view(event.position):
				_begin_pointer(event.position)
				if queued_pointer:release_after_pick=true
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if control_touches.has(id):
			if id==move_touch:touch_stick=mobile_hud.movement(event.position)
			elif str(control_touches[id]) in ["PunchStick","LeftHand","RightHand"]:
				var action:String=control_touches[id];var command:Dictionary=mobile_hud.update_drag(action,event.position)
				_physical_touch(action,command)
			get_viewport().set_input_as_handled()
			return
		if not view_touches.has(id):return
		var state:Dictionary=view_touches[id]
		var old:Vector2=state["pos"]
		state["pos"]=event.position
		if event.position.distance_to(state["start"])>7.0:state["moved"]=true
		if id==grab_touch and _holding():
			pointer=event.position
			_refresh_grab_target()
		elif id==pending_touch:
			# Keep the pick ray stable until the physics tick resolves the grab.
			pass
		elif bool(state["moved"]):
			var free:Array=_free_touch_ids()
			# Two deliberate drags pinch; a stationary second thumb can tap a tool
			# without interrupting the first thumb's camera drag.
			var active:Array=[]
			for finger in free:
				if bool(view_touches[finger]["moved"]):active.append(finger)
			if active.size()>=2 and id in [active[0],active[1]]:
				var other:int=active[1] if id==active[0] else active[0]
				var opposite:Vector2=view_touches[other]["pos"]
				_touch_zoom(old.distance_to(opposite),event.position.distance_to(opposite))
			elif active.size()==1:
				_orbit_touch(event.position-old)
		get_viewport().set_input_as_handled()
func _exit_tree()->void:
	if skate!=null:
		skate.invalidate_session();skate.join_asset_worker()

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST] and animator!=null and animator.entered:
		if animator.recording:animator.cancel_export()
		if animator.dirty:animator.save()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if player_motion!=null:player_motion.set_pose_held(false)
		if gesture_wheel != null: gesture_wheel.close_wheel()
		if skate!=null:skate.reset_touch()
		if catalog!=null:catalog.cancel()
		mouse_down=false;orbit_mouse=false;animator_mouse_stick=false
		view_touches.clear();control_touches.clear();move_touch=-1;touch_stick=Vector2.ZERO;stick=Vector2.ZERO;taxi_handbrake=false
		if mobile_hud!=null:
			mobile_hud.reset_controls()
		if sandbox!=null:sandbox.brain.reset_manual()
		_end_pointer()

func _begin_pointer(pos:Vector2) -> void:
	release_after_pick = false
	pointer = pos
	if runtime == null or cam == null or tool == "Camera": return
	if player_mode and sandbox!=null and tool in ["Hero shoot","Hero melee"]:
		sandbox.player_attack(tool=="Hero shoot",Vector2.INF if session_mode==5 and tool=="Hero shoot" else pos);return
	queued_pointer = true
	var vp_pos:=Vector2(render_view.size)*0.5 if player_mode and tool in ["Complex Mechanisms","Attach Body Part","Spawn Body Part"] else _view_point(pos)
	queued_ray_origin=cam.project_ray_origin(vp_pos)
	queued_ray_direction=cam.project_ray_normal(vp_pos)

func _pick_pointer(from:Vector3,direction:Vector3) -> void:
	if runtime == null or tool == "Camera": return
	if map_maker!=null and map_maker.pick(from,direction):return
	if session_mode==3 and animator!=null:
		animator.pick(from,direction);return
	var closest := 100.0
	var best_id := -1
	var best_part := -1
	var point := Vector3.ZERO
	for id in agents:
		if player_mode and sandbox!=null and id==sandbox.hero:continue
		var hit: PackedFloat32Array = _actor_ray_pick(id,from,from+direction*50.0)
		if hit.size() == 4:
			var p := Vector3(hit[1],hit[2],hit[3])
			var d := from.distance_to(p)
			if d < closest:
				closest = d
				best_id = id
				best_part = int(hit[0])
				point = p
	var query := PhysicsRayQueryParameters3D.create(from,from+direction*50.0)
	var object_hit := get_world_3d().direct_space_state.intersect_ray(query)
	if tool=="Remove" and revamp_tools.delete_balloon(self,from,direction,minf(closest,from.distance_to(object_hit.position) if not object_hit.is_empty() else 50.0)):return
	if tool in ["Balloon","Rope","Resize"]:
		revamp_tools.pick(self,from,direction,object_hit,best_id,best_part,point,closest);return
	if not object_hit.is_empty() and object_hit.collider.has_meta("monster_spider") and from.distance_to(object_hit.position)<closest and tool in ["Remove","Push","Shoot","Melee"]:
		var spider_id:int=int(object_hit.collider.get_meta("monster_spider"))
		if tool=="Remove":monsters.remove(spider_id)
		elif tool=="Push":monsters.damage(spider_id,0.0,direction*strength*.35)
		elif tool=="Shoot":monsters.damage(spider_id,sandbox.weapon_damage(weapon_idx) if weapon_idx>=0 else 20.0,direction*shot_force)
		else:monsters.damage(spider_id,12.0,direction*strength*.25)
		return
	if not object_hit.is_empty() and object_hit.collider.has_meta("sdk_animal") and from.distance_to(object_hit.position)<closest and tool in ["Grab","Push","Remove"]:
		var a:int=int(object_hit.collider.get_meta("sdk_animal"));var part:int=int(object_hit.collider.get_meta("sdk_part"))
		if sdk_animals.has(a):
			selected_animal=a
			if tool=="Remove":_sdk_remove_animal(a)
			elif tool=="Push":runtime.animal_hit(a,part,object_hit.position,direction*strength*0.35,0.0)
			else:_sdk_begin_animal_grab(a,part,object_hit.position,from)
			return
	if tool in ["Attach Body Part","Spawn Body Part"] and body_parts_tool!=null:
		if lan!=null and (lan.ready_for_clients or lan.world_ready):_set_status("Body parts are local-only");return
		if tool=="Attach Body Part":
			if not object_hit.is_empty() and object_hit.collider is RigidBody3D and object_hit.collider.has_meta("euphoria_part") and from.distance_to(object_hit.position)<closest:
				body_parts_tool.attach_to_body(object_hit.collider,object_hit.position,direction)
			elif best_id>=0 and (object_hit.is_empty() or closest<=from.distance_to(object_hit.position)):
				body_parts_tool.attach(best_id,best_part,point,direction)
			else:_set_status("Aim at a Homer or an extra body part")
		else:body_parts_tool.spawn_loose(object_hit.get("position",from+direction*4.0))
		return
	if tool=="Complex Mechanisms" and mechanisms!=null:
		if lan!=null and (lan.ready_for_clients or lan.world_ready):_set_status("Mechanisms are local single-player tools for now");return
		if player_mode:
			if sandbox==null or not sandbox.player_tools.active() or runtime.is_severed(sandbox.hero,20):return
			mechanisms.toolgun_pulse=0.22
			mechanisms.toolgun_hit=point if best_id>=0 and (object_hit.is_empty() or closest<from.distance_to(object_hit.position)) else object_hit.get("position",from+direction*20.0)
		mechanisms.pick(object_hit,best_id,closest);return
	if not object_hit.is_empty() and object_hit["collider"] is StaticBody3D:
		picked_floor = object_hit["position"]
		has_floor_point = true
	if tool not in ["Walk","Look"] and player_mode and sandbox!=null and sandbox.player_tools.equipped() and not object_hit.is_empty() and from.distance_to(object_hit["position"])<closest and object_hit["collider"] is StaticBody3D:return
	if best_id>=0 and _skate_owns(best_id) and tool in ["Grab","Push","Shoot","Melee","Blast"]:skate.bail("sandbox interaction")
	if best_id>=0 and player_motion!=null and tool in ["Grab","Push","Shoot","Melee","Blast"]:player_motion.interrupt(best_id)
	if tool=="Shoot" and sandbox!=null:
		var sound_at:Vector3=floating_weapon.muzzle() if floating_aim and is_instance_valid(floating_weapon) and floating_weapon.visible else from+direction*0.7
		sandbox.play_gun_audio(sound_at,weapon_idx)
	if tool in ["Walk","Look"]:
		var where:Vector3=object_hit.get("position",point if best_id>=0 else from+direction*5.0)
		if tool=="Walk" and not object_hit.is_empty() and object_hit.collider.has_meta("sdk_animal") and from.distance_to(where)<closest:
			selected_animal=int(object_hit.collider.get_meta("sdk_animal"));selected=-1;_set_status("Animal selected • choose Walk Here destination");return
		if tool=="Walk" and sdk_animals.has(selected_animal) and selected<0:
			if not object_hit.is_empty():animal_walk_targets[selected_animal]=where;_set_status("Animal Walk Here")
			return
		if agents.has(selected):
			if tool=="Look":runtime.look_at(selected,where)
			elif not object_hit.is_empty() or best_id>=0:
				_cancel_click_walk();click_walk_id=selected;click_walk_point=where
				_set_status("Walk Here: destination selected")
		return
	if tool=="Remove":
		if not object_hit.is_empty() and object_hit["collider"] is RigidBody3D and from.distance_to(object_hit["position"])<closest:
			var body:RigidBody3D=object_hit["collider"]
			if props.has(body):
				_release_all_taxi_holds();_end_pointer()
				if body==taxi:taxi=null;taxi_drive=false;taxi_handbrake=false;_restore_taxi_player();_update_layout()
				if sandbox!=null and sandbox.selected_prop==body:sandbox.selected_prop=null
				props.erase(body);body.queue_free();_sync_boxes()
		elif best_id>=0:
			selected=best_id;_remove_homer()
		return
	if tool == "Place":
		if has_floor_point: _spawn_homer(picked_floor)
		return
	if tool in ["Blast","Explosion"]:
		var blast_point: Vector3 = object_hit.get("position",point if best_id >= 0 else from+direction*4.0)
		revamp_explode(blast_point,revamp_blast_radius if tool=="Explosion" else 3.0,revamp_blast_strength if tool=="Explosion" else strength*0.12)
		return
	if not object_hit.is_empty() and object_hit["collider"] is RigidBody3D and from.distance_to(object_hit["position"]) < closest:
		var prop: RigidBody3D = object_hit["collider"]
		if sandbox!=null:sandbox.selected_prop=prop;sandbox.selected_body=-1
		if tool in ["Push","Shoot","Melee"]:
			if sandbox!=null:sandbox.brain.cortex.perception.mark(prop,sandbox.hero,"push" if tool!="Shoot" else "shot")
			if tool=="Shoot" and map_maker!=null:map_maker.range_hit(prop)
			if tool=="Shoot" and impact_response!=null:impact_response.emit_hit(object_hit.position,object_hit.normal,"generic",4)
			if tool=="Shoot" and sandbox!=null and weapon_idx>=0:sandbox.brain._prop_shot(prop,object_hit.position,direction*sandbox.weapon_power(weapon_idx))
			else:prop.apply_central_impulse(direction*strength*0.35)
		elif tool == "Look":
			if selected >= 0: runtime.look_at(selected,prop.global_position)
		else:
			if Construction.anchored(prop) and not (tool=="Move" and prop.get_meta("playroom_placed",false)):_set_status("Map geometry is anchored; edit it in Map Maker");return
			drag_prop = prop
			if tool=="Move":
				revamp_move_basis=prop.global_basis;revamp_move_frozen=prop.freeze
				revamp_move_offset=prop.global_position-object_hit.position
			grab_prop_local=prop.to_local(object_hit["position"])
			prop.freeze=false
			prop.sleeping=false
			drag_depth = from.distance_to(object_hit.position if tool=="Move" else prop.global_position)
			drag_goal = object_hit.position if tool=="Move" else prop.global_position
			if tool=="Move":prop.freeze=true
		return
	if best_id < 0: return
	_gta_task_cancel(best_id)
	_release_taxi_hold(best_id)
	if awareness_controller!=null and not recovery.shot_locked(best_id):awareness_controller.interrupt(best_id)
	selected = best_id
	_release_native_authority(best_id)
	if sandbox!=null:
		sandbox.selected_body=best_id;sandbox.selected_part=best_part;sandbox.selected_prop=null
		if tool in ["Grab","Move"]:sandbox.release_part_pin(best_id,best_part)
		if recovery.frozen.has(best_id):recovery.freeze(best_id,false)
		if recovery.action_states.has(best_id):recovery.interrupt_action(best_id)
	if tool == "Look":
		runtime.look_at(best_id,cam.global_position)
		return
	if tool=="Shoot" and monsters.relentless(best_id):
		monsters.bullet_hit(best_id,best_part,point,direction,sandbox.weapon_damage(weapon_idx) if weapon_idx>=0 else 20.0,sandbox.weapon_power(weapon_idx) if weapon_idx>=0 else shot_force,-1);return
	if recovery != null:
		if tool=="Shoot":
			if injuries!=null:injuries.before_hit(best_id)
			recovery.shot_interrupt(best_id)
		else:recovery.cancel(best_id)
	if tool == "Push":
		runtime.impulse(best_id,best_part,point,direction*strength)
	elif tool == "Shoot":
		if sandbox!=null and sandbox.brains.has(best_id):sandbox.brains[best_id]["last_attacker"]=-1
		if floating_aim and floating_weapon!=null and floating_weapon.visible:
			direction=(point-floating_weapon.muzzle()).normalized()
		if sandbox!=null and not sandbox._alive(best_id):
			runtime.impulse(best_id,best_part,point,direction*(sandbox.weapon_power(weapon_idx) if weapon_idx>=0 else shot_force))
			hit_marks[best_id]={"point":point,"time":face_clock}
			if impact_fx!=null:impact_fx.emit(point,-direction,14)
			if impact_response!=null:impact_response.emit_hit(point,-direction,"body",4)
			_voxel_hit(best_id,best_part,point,direction)
			if injuries!=null:injuries.firearm_hit(best_id,best_part,point,sandbox.weapon_damage(weapon_idx) if weapon_idx>=0 else shot_force*0.25,sandbox.weapon_power(weapon_idx) if weapon_idx>=0 else shot_force,weapon_idx)
			return
		var unlimited:bool=infinite_health and best_part!=12 and (sandbox==null or not sandbox.brain.physical(best_id))
		var hp:float=200.0 if unlimited else float(agents[best_id]["health"])
		var local_damage:float=0.0
		if best_part==12 and sandbox!=null and not unlimited:
			var head_hit:float=sandbox.brain.weapon_reaction(best_id,weapon_idx,best_part,point,direction,hp,0.0 if weapon_idx>=0 else shot_force,true)
			if head_hit>=0:
				local_damage=hp;agents[best_id]["health"]=0.0
		elif reduced_shot_force:
			var left:float=sandbox.brain.weapon_reaction(best_id,weapon_idx,best_part,point,direction,hp,shot_force) if sandbox!=null and not unlimited else runtime.reaction_shot(best_id,weapon_idx,best_part,point,direction,hp,shot_force)
			if left>=0:
				local_damage=maxf(0.0,hp-left)
				if not unlimited:agents[best_id]["health"]=left
		elif weapon_idx>=0:
			var left:float=sandbox.brain.weapon_reaction(best_id,weapon_idx,best_part,point,direction,hp) if sandbox!=null and not unlimited else runtime.weapon_shot(best_id,weapon_idx,best_part,point,direction,hp)
			if left>=0:
				local_damage=maxf(0.0,hp-left)
				if not unlimited:agents[best_id]["health"]=left
		else:
			if runtime.shot(best_id,best_part,point,direction,shot_force)>=0:local_damage=20.0
		if injuries!=null and local_damage>0.0:
			var tissue_damage:float=sandbox.weapon_damage(weapon_idx) if sandbox!=null and weapon_idx>=0 else shot_force*0.25
			injuries.firearm_hit(best_id,best_part,point,tissue_damage,sandbox.weapon_power(weapon_idx) if sandbox!=null and weapon_idx>=0 else shot_force,weapon_idx)
		hit_marks[best_id]={"point":point,"time":face_clock}
		if impact_fx != null:impact_fx.emit(point,-direction,14)
		if impact_response!=null:impact_response.emit_hit(point,-direction,"body",4)
		_voxel_hit(best_id,best_part,point,direction)
		if sandbox!=null and not unlimited and float(agents[best_id]["health"])<=0.0:sandbox.brain.fatal_hit(best_id,point,runtime.is_severed(best_id,12),best_part,direction)
	elif tool == "Melee":
		runtime.melee(best_id,point,direction*strength,cam.global_position)
		if sandbox!=null and sandbox.brain.physical(best_id):sandbox.brain._damage(best_id,clampf(strength*0.12,2.0,20.0),-1,point,true,best_part,true)
		hit_marks[best_id]={"point":point,"time":face_clock}
		if impact_fx != null:impact_fx.emit_blunt(point,-direction,clampf(strength*0.06,1.0,12.0))
	else:
		drag_id = best_id
		drag_part = best_part
		drag_depth = closest
		drag_goal = point
		drag_is_soft=grab_soft or (map_maker!=null and map_maker.actor_pinned(best_id))
		grab_smoothed=point
		var frames:PackedFloat32Array=runtime.part_frames(drag_id)
		var j:int=drag_part*7
		if frames.size()<j+7:_end_pointer();return
		var q:Quaternion=ZUP*Quaternion(frames[j+3],frames[j+4],frames[j+5],frames[j+6])
		var center:Vector3=Vector3(frames[j],frames[j+2],-frames[j+1])
		grab_anchor_local=q.inverse()*(point-center)
		if tool=="Move":
			revamp_move_basis=Basis(q);drag_is_soft=true;return
		if not drag_is_soft:
			var r:int=runtime.grab(drag_id,drag_part,point,point)
			if r<0:_end_pointer()

func _step_homer_grab(dt:float)->void:
	if not agents.has(drag_id):_end_pointer();return
	if tool=="Move":
		var f:PackedFloat32Array=runtime.part_frames(drag_id)
		if f.size()!=147 or drag_part<0 or drag_part>=21:return
		var q:Quaternion=revamp_move_basis.get_rotation_quaternion()
		var p:Vector3=drag_goal-q*grab_anchor_local
		var native_q:Quaternion=ZUP.inverse()*q
		recovery._write(f,drag_part,Vector3(p.x,-p.z,p.y),native_q)
		var mask:=PackedFloat32Array();mask.resize(21);mask[drag_part]=1.0
		runtime.part_pose(drag_id,recovery._state_array(f,PackedFloat32Array(),0.0),mask)
		return
	grab_smoothed=grab_smoothed.lerp(drag_goal,1.0-exp(-homer_grab_response*dt))
	if not drag_is_soft:
		runtime.move_grab(drag_id,drag_part,grab_smoothed)
		return
	var f:PackedFloat32Array=runtime.part_frames(drag_id)
	var v:PackedFloat32Array=runtime.part_motion(drag_id)
	var j:int=drag_part*7
	var k:int=drag_part*6
	if f.size()<j+7 or v.size()<k+6:_end_pointer();return
	var q:Quaternion=ZUP*Quaternion(f[j+3],f[j+4],f[j+5],f[j+6])
	var offset:Vector3=q*grab_anchor_local
	var anchor:=Vector3(f[j],f[j+2],-f[j+1])+offset
	var omega:=Vector3(v[k+3],v[k+5],-v[k+4])
	var velocity:=Vector3(v[k],v[k+2],-v[k+1])+omega.cross(offset)
	var error:Vector3=grab_smoothed-anchor
	var pull:Vector3=error.normalized()*maxf(0.0,error.length()-grab_length)
	var force:Vector3=(pull*homer_grab_force-velocity*homer_grab_damping).limit_length(homer_grab_force)
	runtime.impulse(drag_id,drag_part,anchor,force*dt)


func _end_pointer() -> void:
	revamp_tools.end(self)
	if sandbox!=null and is_instance_valid(sandbox.grab_overlay):sandbox.grab_overlay.hide()
	if map_maker!=null:map_maker.end_drag()
	if animator!=null:animator.end_drag()
	grab_touch=-1
	pending_touch=-1
	queued_pointer = false
	release_after_pick = false
	if runtime != null and drag_id >= 0:
		if morpheme!=null and morpheme.enabled:morpheme.release_pending[drag_id]=Time.get_ticks_msec()+6000;morpheme.recovery_requested.erase(drag_id)
		if not drag_is_soft:runtime.release(drag_id,drag_part)
	animal_drag_id=-1;animal_drag_part=-1
	drag_is_soft=false
	drag_id = -1
	drag_part = -1
	if tool=="Move" and is_instance_valid(drag_prop):drag_prop.freeze=revamp_move_frozen
	drag_prop = null

func _set_tool(which:String) -> void:
	_cancel_physical_controls()
	_end_pointer()
	if which!="Walk":_cancel_click_walk()
	if player_mode and sandbox!=null:
		if which=="Shoot":which="Hero shoot"
		elif which=="Melee":which="Hero melee"
		sandbox.equipped={"Hero shoot":"Gun","Hero melee":"Fists","Complex Mechanisms":"Toolgun","Attach Body Part":"Toolgun","Spawn Body Part":"Toolgun"}.get(which,"Physgun")
	tool = which
	if which=="Shoot":floating_aim=true
	if tool_label != null: tool_label.text = "Touch: "+tool
	for name in tool_buttons:
		tool_buttons[name].set_pressed_no_signal(name == tool)
	if drawn_ui!=null:drawn_ui.refresh()
	_set_status("Tool: "+which)

func _task(which:String) -> void:
	if runtime == null or selected < 0: return
	if fire_system!=null:
		if which=="fire":fire_system.ignite(selected);return
		if which=="swim" or which=="stop":fire_system.extinguish(selected)
		elif fire_system.active(selected):return
	_gta_task_cancel(selected)
	_release_taxi_hold(selected)
	if awareness_controller!=null:awareness_controller.interrupt(selected)
	_release_native_authority(selected)
	if which == "freefall":
		_start_freefall(selected)
		return
	freefall_actors.erase(selected)
	if which == "rise":
		if agents[selected].get("native_fitted",false) and sandbox!=null:
			sandbox.brain.custom_rise_retry.erase(selected)
			sandbox.brain.ground_wait[selected]=1.5
			sandbox.brain._custom_body_rise(selected,0.0,true)
			return
		if recovery != null:
			if recovery.begin(selected):_set_status("Adaptive get-up started")
			else:_set_status("Get-up unavailable: body must be lying on a supporting surface")
		return
	if recovery != null:
		recovery.interrupt_action(selected)
		recovery.cancel(selected)
	_clear_native_follow(selected)
	var r: int = runtime.task(selected,which)
	_set_status(which+": "+("sent" if r >= 0 else str(runtime.last_error())))

func _set_status(s:String) -> void:
	if status != null: status.text = s
	if drawn_ui!=null:drawn_ui.show_status(s)
	log_lines.append(s)
	if log_lines.size()>60: log_lines.pop_front()
	if log_view != null: log_view.text = "\n".join(log_lines)
	print(s)

func _button(parent:Control,label:String,action:Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(48,44 if OS.has_feature("mobile") else 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if parent is GridContainer else Control.SIZE_FILL
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	b.pressed.connect(action)
	return b

func _mobile_button(parent:Control,label:String,action:Callable)->Button:
	var b:=_button(parent,label,action)
	b.custom_minimum_size=Vector2(72,48)
	b.add_theme_font_size_override("font_size",20)
	EditorUI.tool_style(b);GlassUI.tool_button(b,label)
	return b

func _panel(parent:Control) -> PanelContainer:
	var p := PanelContainer.new()
	var style := EditorUI.card(Color(1,1,1,0.65))
	p.add_theme_stylebox_override("panel",style)
	parent.add_child(p)
	return p

func _heading(parent:Control, title:String) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_color_override("font_color",EditorUI.INK)
	parent.add_child(label)

func _check(parent:Control,label:String,on:bool,action:Callable) -> CheckButton:
	var c := CheckButton.new(); c.text = label; c.button_pressed = on; c.custom_minimum_size.y = 44 if OS.has_feature("mobile") else 28
	parent.add_child(c); c.toggled.connect(action)
	return c

func _slider(parent:Control,label:String,lo:float,hi:float,value:float,action:Callable,step:float=0.0) -> void:
	var l := Label.new(); l.text = "%s  %.2f" % [label,value]; parent.add_child(l)
	var sl := HSlider.new(); sl.min_value = lo; sl.max_value = hi; sl.step = step if step>0.0 else (hi-lo)/100.0; sl.value = value; sl.custom_minimum_size.y = 36 if OS.has_feature("mobile") else 22
	parent.add_child(sl)
	sl.value_changed.connect(func(v):
		l.text = "%s  %.2f" % [label,v]
		action.call(v))

func _tab(title:String) -> VBoxContainer:
	var page:=HBoxContainer.new();page.name=title.replace("/","-");drawer_tabs.add_child(page)
	tab_index[title]=drawer_tabs.get_tab_count()-1
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.scroll_deadzone=8;page.add_child(scroll)
	var bar:=scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x=10
	var track:=StyleBoxFlat.new();track.bg_color=Color(0,0,0,0.22);track.content_margin_left=5;track.content_margin_right=5
	var thumb:=track.duplicate() as StyleBoxFlat;thumb.bg_color=Color(1,1,1,0.35);thumb.content_margin_top=18;thumb.content_margin_bottom=18
	bar.add_theme_stylebox_override("scroll",track);bar.add_theme_stylebox_override("grabber",thumb);bar.add_theme_stylebox_override("grabber_highlight",thumb);bar.add_theme_stylebox_override("grabber_pressed",thumb)
	var v:=VBoxContainer.new();v.size_flags_horizontal=Control.SIZE_EXPAND_FILL;v.add_theme_constant_override("separation",6);scroll.add_child(v)
	return v

func _open_tab(index:int) -> void:
	if drawn_ui!=null and drawn_ui.route_tab(index):return
	sandbox_drag_look=false
	if catalog!=null and index!=tab_index.get("Spawn",-1):catalog.cancel()
	if catalog!=null and index==tab_index.get("Spawn",-1) and catalog.expanded:
		_cancel_physical_controls();_end_pointer();mouse_down=false;orbit_mouse=false
	drawer_tabs.current_tab = index
	if index==tab_index.get("Shader editor",-1):_load_shader_editor()
	if index==tab_index.get("Map maker",-1):
		if map_maker!=null and map_maker.panel==null:map_maker.build(map_panel)
		elif map_maker==null and map_panel.get_child_count()==0:_info(map_panel,"Map maker script failed to load; inspect Godot errors.")
	dock_visible = not (drawn_ui!=null and drawn_ui.embedded())
	ui_hidden = false
	_update_layout()
	for name in nav_buttons:
		nav_buttons[name].set_pressed_no_signal(tab_index.get(name,-1)==index)

func _load_shader_editor()->void:
	if shader_editor!=null or shader_panel==null:return
	var editor_script:Script=load("res://scripts/shader_editor.gd") as Script
	if editor_script==null or not editor_script.can_instantiate():
		_set_status("Shader editor unavailable; other modes unaffected")
		return
	for child in shader_panel.get_children():
		shader_panel.remove_child(child);child.queue_free()
	shader_editor=editor_script.new(self)
	shader_editor.build(shader_panel)
	if fire_system!=null:shader_editor.add_fire_controls()

func _open_named(name:String) -> void:
	if tab_index.has(name): _open_tab(tab_index[name])

func _inside_view(pos:Vector2) -> bool:
	if drawn_ui!=null and drawn_ui.covers(pos):return false
	if drawer!=null and drawer.is_visible_in_tree() and drawer.get_global_rect().has_point(pos):return false
	if animator!=null and animator.covers(pos):return false
	if skate!=null and skate.covers(pos):return false
	return render_image == null or render_image.get_global_rect().has_point(pos)

func _view_point(pos:Vector2) -> Vector2:
	if render_image == null or render_view == null: return pos
	var rect := render_image.get_global_rect()
	return (pos-rect.position)*Vector2(render_view.size)/rect.size.max(Vector2.ONE)

func _resize_render() -> void:
	if animator!=null and animator.recording:return
	if render_image == null or render_view == null: return
	var desired := Vector2i(render_image.size*render_scale).max(Vector2i(2,2))
	if desired != last_view_size:
		render_view.size = desired
		last_view_size = desired

func _update_layout() -> void:
	if ui_root == null or drawer == null: return
	var mobile:bool=OS.has_feature("mobile") or touch_seen
	var touch_hud:bool=mobile and (mobile_controls_enabled or free_move or taxi_drive)
	drawer.visible = dock_visible and not ui_hidden
	top_panel.visible = drawn_ui==null and not ui_hidden and not mobile
	if mobile_top!=null:mobile_top.visible=drawn_ui==null and mobile and not ui_hidden
	bottom_panel.visible = drawn_ui==null and not ui_hidden
	if desktop_bottom_controls!=null:desktop_bottom_controls.visible=not mobile
	if sandbox_toolbar!=null:sandbox_toolbar.visible=player_mode and not ui_hidden and not mobile
	if mobile_stats!=null:mobile_stats.visible=mobile and not ui_hidden and session_mode!=3
	if agent_label!=null:agent_label.visible=not mobile
	if status!=null:status.visible=not mobile
	if restore_ui_button != null: restore_ui_button.visible = ui_hidden
	var top_h := (62.0 if mobile else 82.0) if not ui_hidden else 0.0
	var bottom_h := (30.0 if mobile else (105.0 if player_mode else 68.0)) if not ui_hidden else 0.0
	var available_width:float=ui_root.size.x
	var actual_dock:float=minf(dock_width,available_width*0.62) if mobile else dock_width
	var wide_spawn:bool=drawer.visible and catalog!=null and catalog.expanded and drawer_tabs.current_tab==tab_index.get("Spawn",-1)
	var rail_w:float=0.0
	if drawn_ui!=null:
		drawn_ui.layout(ui_root,ui_hidden or session_mode==3)
		if not ui_hidden:rail_w=drawn_ui.rail_width;top_h=drawn_ui.header_height;bottom_h=drawn_ui.tab_height
	var inset_spawn:bool=wide_spawn and drawn_ui!=null and drawn_ui.enabled()
	if wide_spawn:actual_dock=available_width*0.90 if inset_spawn else maxf(available_width*0.91-rail_w,actual_dock)
	var left_w := rail_w+(actual_dock if drawer.visible else 0.0)
	drawer.offset_left=rail_w
	drawer.offset_top=top_h
	drawer.offset_right=rail_w+actual_dock
	drawer.offset_bottom=-bottom_h
	if inset_spawn:
		drawer.offset_left=(available_width-actual_dock)*0.5
		drawer.offset_right=drawer.offset_left+actual_dock
		drawer.offset_top=ui_root.size.y*0.05
		drawer.offset_bottom=-ui_root.size.y*0.05
	render_image.offset_left=0 if drawn_ui!=null or wide_spawn else left_w
	render_image.offset_top=0 if drawn_ui!=null else top_h
	render_image.offset_right=0
	render_image.offset_bottom=0 if drawn_ui!=null else -bottom_h
	bottom_panel.offset_top=-bottom_h
	if mobile_hud!=null:
		var anim_cam:bool=session_mode==3 and animator!=null and animator.entered and animator.freecam_enabled
		mobile_hud.joystick_only=session_mode==3
		mobile_hud.experimental_outline=session_mode!=3 and bool(presentation_settings.values.get("experimental_ui",false))
		mobile_hud.offset_left=72 if anim_cam else left_w+(drawn_ui.menu_shift() if drawn_ui!=null else 0.0)
		mobile_hud.offset_top=top_h
		mobile_hud.offset_right=0
		mobile_hud.offset_bottom=-maxf(bottom_h,255.0) if anim_cam else -bottom_h
		mobile_hud.visible=(session_mode!=4 or free_move) and touch_hud and (free_move or taxi_drive or (player_mode and not ui_hidden and not drawer.visible))
		if wide_spawn and drawn_ui!=null and drawn_ui.enabled():mobile_hud.hide()
		if session_mode==3:mobile_hud.visible=anim_cam and not ui_hidden and not drawer.visible
		mobile_hud.freecam_mode=free_move
		mobile_hud.taxi_mode=taxi_drive
		mobile_hud.physical_mode=session_mode==2
		mobile_hud.offboard_mode=session_mode==5
		mobile_hud.configure(player_mode and not free_move)
	if toggle_dock_button != null: toggle_dock_button.text = "Compact" if dock_visible else "Controls"
	if mobile_menu_button!=null:mobile_menu_button.text="Close" if dock_visible else "Menu"
	if mobile_mode_button!=null:mobile_mode_button.text="Mode: "+SESSION_NAMES[session_mode]
	if wide_spawn:catalog.update_layout()
	if animator!=null:
		if animator.workspace!=null:animator.workspace.update_visual_skin()
		animator.layout()
	if skate!=null:skate.layout()
	call_deferred("_resize_render")

func _toggle_dock() -> void:
	_cancel_physical_controls()
	if catalog!=null:catalog.cancel()
	dock_visible = not dock_visible
	_update_layout()

func _toggle_clean_view() -> void:
	_cancel_physical_controls()
	ui_hidden = not ui_hidden
	_update_layout()

func _set_fps(value:int) -> void:
	Engine.max_fps=value

func _toggle_camera() -> void:
	if session_mode==3 and animator!=null:
		animator.choose_tool("Camera");return
	_cancel_physical_controls()
	if player_mode and sandbox!=null and not taxi_drive:
		if not free_move and not sandbox.player_tools.first_person:
			sandbox.player_tools.first_person=true;pitch=0.0;follow=true;_update_camera();sandbox.player_tools.first_person_visual_tick(0.0);return
		if sandbox.player_tools.first_person:
			sandbox.player_tools.first_person=false;sandbox.player_tools.first_person_visual_tick(0.0)
	follow = not follow
	free_move = not follow
	if free_move:dock_visible=false
	_update_layout()

func _send_quick_message(msg:String) -> void:
	if runtime == null or not agents.has(selected): return
	_gta_task_cancel(selected)
	_release_taxi_hold(selected)
	if awareness_controller!=null:awareness_controller.interrupt(selected)
	freefall_actors.erase(selected)
	_release_native_authority(selected)
	if recovery != null: recovery.cancel(selected)
	_clear_native_follow(selected)
	var code: int = runtime.message(selected,msg)
	_set_status(msg if code >= 0 else str(runtime.last_error()))

func _throw_kind(kind:String) -> void:
	var count := props.size()
	_spawn_prop(kind)
	if props.size() > count: _launch_prop()

func _toggle_taxi_drive()->void:
	if session_mode==4:
		_set_status("Leave Skate 3 before driving a taxi.");return
	_cancel_physical_controls()
	if taxi_drive:
		taxi_drive=false;taxi_handbrake=false
		if is_instance_valid(taxi):taxi.park()
		_restore_taxi_player()
		_update_layout();_set_status("Taxi controls off")
		return
	if player_mode:
		if not agents.has(sandbox.hero):return
		var at:Vector3=runtime.center(sandbox.hero);var nearest:float=3.4;taxi=null
		for prop in props:
			if not is_instance_valid(prop) or prop.get_meta("kind","")!="Taxi" or prop.has_meta("npc_driver"):continue
			var gap:float=at.distance_to(prop.global_position)
			if gap<nearest:nearest=gap;taxi=prop
		if not is_instance_valid(taxi):_set_status("Approach a taxi and press K / Taxi to enter.");return
		taxi_player_health=float(agents[sandbox.hero]["health"])
		selected=sandbox.hero;_remove_homer()
	else:
		if not is_instance_valid(taxi) or not props.has(taxi):
			_set_status("Select or spawn a taxi first.");return
	_end_pointer()
	taxi.freeze=false;taxi.sleeping=false
	free_move=false;follow=true
	if mobile_hud!=null:mobile_hud.release_move()
	move_touch=-1;touch_stick=Vector2.ZERO;taxi_handbrake=false
	taxi_drive=true;dock_visible=false;distance=maxf(distance,6.5);_update_layout()
	_set_status("Taxi: WASD / joystick, Shift / Brake, V / Hold, K / Taxi to exit")

func _restore_taxi_player()->void:
	if taxi_player_health<0.0:return
	var hp:float=taxi_player_health;taxi_player_health=-1.0
	if not player_mode or sandbox==null:return
	var at:Vector3=taxi.global_position+taxi.global_basis.x*2.4 if is_instance_valid(taxi) else target
	var hit:Dictionary=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*2.0,at-Vector3.UP*5.0))
	if not hit.is_empty():at=hit["position"]
	var id:int=sandbox.spawn("Hero" if session_mode==5 else "Controlled Homer",at)
	if id>=0:agents[id]["health"]=hp;agents[id]["player_owned"]=true
func _taxi_vehicle_tick(delta:float)->void:
	if not taxi_drive:return
	if not is_instance_valid(taxi) or not props.has(taxi):
		taxi_drive=false;taxi_handbrake=false;_restore_taxi_player();_update_layout();return
	if not running or free_move or drag_prop==taxi:
		taxi.park();return
	var keys:=Vector2(float(PCBindings.down("right"))-float(PCBindings.down("left")),float(PCBindings.down("forward"))-float(PCBindings.down("back")))
	var move:Vector2=(keys+stick+touch_stick).limit_length(1.0)
	taxi.drive(move,taxi_speed,delta,taxi_handbrake or PCBindings.down("sprint"))

func _taxi_box_index(car:RigidBody3D)->int:
	var index:int=0 if native_static_mesh else static_boxes.size()
	for p in props:
		if not is_instance_valid(p):continue
		if p==car:return index
		index+=_prop_collision_parts(p).size()
	return -1

func _taxi_local_text(v:Vector3)->String:
	# Native obstacle-local coordinates are already in the box's local axes.
	return "%.5f,%.5f,%.5f"%[v.x,v.y,v.z]

func _taxi_body_part(f:PackedFloat32Array,i:int)->Vector3:
	return Vector3(f[7*i],f[7*i+2],-f[7*i+1])

func _taxi_hold_candidate(id:int)->Dictionary:
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=rig.size()*7:return {}
	var best:Dictionary={};var closest:float=taxi_hold_reach
	var chest:Vector3=_taxi_body_part(f,9)
	for car in props:
		if not is_instance_valid(car) or car.get_meta("kind", "")!="Taxi":continue
		var local:Vector3=car.to_local(chest)
		# Door/window sill and bumper are body-relative rails, not world pins.
		var rails:Array=[ [Vector3(0.89,0.14,-1.45),Vector3(0.89,0.14,0.75),Vector3.RIGHT], [Vector3(-0.89,0.14,-1.45),Vector3(-0.89,0.14,0.75),Vector3.LEFT], [Vector3(-0.72,-0.20,-2.48),Vector3(0.72,-0.20,-2.48),Vector3.FORWARD], [Vector3(-0.68,-0.10,2.39),Vector3(0.68,-0.10,2.39),Vector3.BACK] ]
		for rail in rails:
			var a:Vector3=rail[0];var b:Vector3=rail[1];var n:Vector3=rail[2]
			var line:Vector3=b-a
			var point:Vector3=a+line*clampf((local-a).dot(line)/line.length_squared(),0.0,1.0)
			if n.dot(local-point)<-0.12:continue
			var world_point:Vector3=car.to_global(point)
			var d:float=INF
			for shoulder in [14,18]:
				if not runtime.is_severed(id,shoulder) and not runtime.is_severed(id,shoulder+2):d=minf(d,world_point.distance_to(_taxi_body_part(f,shoulder)))
			if d<closest:
				closest=d;best={"car":car,"index":_taxi_box_index(car),"a":a,"b":b,"normal":n,"age":0.0,"lost":0.0,"pedal":false,"near":0.0}
	return best

func _toggle_taxi_hold()->void:
	if taxi_drive:return
	if runtime==null or not agents.has(selected):return
	if taxi_holds.has(selected):
		_release_taxi_hold(selected);_set_status("Taxi grip released");return
	if runtime.is_dead(selected) or recovery.shot_locked(selected) or recovery.frozen.has(selected):
		_set_status("Selected character cannot grab right now");return
	var id:int=selected
	var h:Dictionary=_taxi_hold_candidate(id)
	if h.is_empty():
		_set_status("Move the selected character close to a taxi door or bumper first, or use Taxi grab test");return
	_end_pointer()
	if awareness_controller!=null:awareness_controller.interrupt(id)
	_release_native_authority(id)
	recovery.interrupt_action(id);recovery.cancel(id);_clear_native_follow(id)
	freefall_actors.erase(id);runtime.walk(id,0.0,0.0,yaw)
	_sync_boxes()
	# Manual grip deliberately takes authority from the previous non-injury behavior.
	runtime.task(id,"stop");runtime.message(id,"stopAllBehaviours")
	var left:bool=not runtime.is_severed(id,14) and not runtime.is_severed(id,16)
	var right:bool=not runtime.is_severed(id,18) and not runtime.is_severed(id,20)
	var section_origin:Vector3=TaxiVehicle.COLLISION_PARTS[0][0]
	var a:String=_taxi_local_text(Vector3(h["a"])-section_origin);var b:String=_taxi_local_text(Vector3(h["b"])-section_origin);var n:String=_taxi_local_text(h["normal"])
	var cmd:String="grab start=true linegrab=true surfaceGrab=false useLeft="+str(left).to_lower()+" useRight="+str(right).to_lower()+" dontLetGo=true instanceIndex="+str(h["index"])+" pos1="+a+" pos2="+b+" pos3="+a+" pos4="+b+" normalL="+n+" normalR="+n+" grabStrength=%.3f reachDistance=%.3f grabDist=1.2 grabHoldMaxTimer=%.3f"%[taxi_hold_strength,taxi_hold_reach,taxi_hold_duration]
	if runtime.message(id,cmd)<0:
		_set_status("Native taxi grab rejected: "+str(runtime.last_error()));return
	taxi_holds[id]=h
	if not taxi_drive:taxi=h["car"]
	_set_status("Native taxi grab: hands reaching for moving taxi rail; V / Hold releases")

func _release_taxi_hold(id:int)->void:
	if not taxi_holds.has(id):return
	var h:Dictionary=taxi_holds[id]
	taxi_holds.erase(id)
	if runtime!=null and agents.has(id) and not runtime.is_dead(id) and not recovery.shot_locked(id):
		if bool(h.get("native_door",false)):
			runtime.task(id,"relax")
		else:
			runtime.message(id,"grab start=false")
			if bool(h["pedal"]):runtime.message(id,"pedalLegs start=false")
		recovery.native_reaction_hold[id]=0.25

func _release_all_taxi_holds()->void:
	taxi_test_pending.clear()
	for id in taxi_holds.keys():_release_taxi_hold(id)

func _taxi_hold_tick(dt:float)->void:
	if not taxi_test_pending.is_empty():
		taxi_test_pending["time"]=float(taxi_test_pending["time"])-dt
		if float(taxi_test_pending["time"])<=0.0:
			var test_id:int=taxi_test_pending["id"]
			var test_car:Variant=taxi_test_pending["car"]
			taxi_test_pending.clear()
			if selected==test_id and is_instance_valid(test_car) and props.has(test_car) and not taxi_holds.has(test_id):_toggle_taxi_hold()
	for id in taxi_holds.keys():
		var h:Dictionary=taxi_holds[id]
		if not agents.has(id) or not is_instance_valid(h["car"]) or runtime.is_dead(id) or recovery.shot_locked(id) or recovery.frozen.has(id) or drag_id==id:
			_release_taxi_hold(id);continue
		var car:RigidBody3D=h["car"]
		var f:PackedFloat32Array=runtime.part_frames(id)
		if f.size()!=rig.size()*7:_release_taxi_hold(id);continue
		h["age"]=float(h["age"])+dt
		if bool(h.get("native_door",false)):
			var car_speed:float=car.linear_velocity.length()
			if car_speed>0.5 or float(h.get("moving",0.0))>0.0:h["moving"]=float(h.get("moving",0.0))+dt
			# SDK releases to smartFall itself; leave that reaction intact.
			if float(h.get("moving",0.0))>6.15 or (car_speed>12.0 and float(h.get("moving",0.0))>0.05):
				taxi_holds.erase(id);continue
			if float(h["age"])>taxi_hold_duration:_release_taxi_hold(id);continue
			recovery.native_reaction_hold[id]=0.25
			continue
		var a:Vector3=car.to_global(h["a"]);var b:Vector3=car.to_global(h["b"]);var line:Vector3=b-a
		var near:bool=false
		for hand in [16,20]:
			if runtime.is_severed(id,hand):continue
			var pos:Vector3=_taxi_body_part(f,hand)
			var q:Vector3=a+line*clampf((pos-a).dot(line)/line.length_squared(),0.0,1.0)
			if pos.distance_to(q)<0.18:near=true
		h["near"]=float(h["near"])+dt if near else 0.0
		h["lost"]=0.0 if near else float(h["lost"])+dt
		if float(h["age"])>taxi_hold_duration or float(h["lost"])>1.5:
			_release_taxi_hold(id);_set_status("Taxi hold ended: timeout or out of reach");continue
		var suspended:bool=not runtime.contact(id,3) and not runtime.contact(id,6)
		if suspended and float(h["near"])>0.12 and not h["pedal"]:
			h["pedal"]=runtime.message(id,"pedalLegs start=true pedalLeftLeg=true pedalRightLeg=true radius=0.30 angularSpeed=8.0 legStiffness=10.0 adaptivePedal4Dragging=true")>=0
		elif not suspended and h["pedal"]:
			runtime.message(id,"pedalLegs start=false");h["pedal"]=false
		recovery.native_reaction_hold[id]=0.25

func _taxi_grab_test()->void:
	if runtime==null or not agents.has(selected):return
	if taxi_holds.has(selected):_release_taxi_hold(selected)
	var at:Vector3=runtime.center(selected)
	var before:int=props.size()
	_spawn_taxi(Vector3(at.x+1.35,0.0,at.z))
	if props.size()==before:return
	# Give the suspension and the native obstacle list time to settle. Never move Homer.
	taxi_test_pending={"time":0.40,"id":selected,"car":props.back()}
	_set_status("Taxi grab test: preparing native grip")

func _clear_taxis() -> void:
	if taxi_drive and taxi_player_health>=0.0:
		taxi_drive=false;_restore_taxi_player()
	_release_all_taxi_holds()
	_end_pointer()
	for i in range(props.size()-1,-1,-1):
		if props[i].get_meta("kind", "") == "Taxi":
			props[i].queue_free()
			props.remove_at(i)
	taxi = null
	taxi_drive = false
	_update_layout()
	if morpheme != null: morpheme.clear_props()
	_sync_boxes()

func _apply_body_palette(id:int) -> void:
	if not agents.has(id):return
	var nodes:Array=agents[id]["nodes"]
	for i in range(nodes.size()):
		var c:Color=material_body.albedo_color
		var alpha:=body_alpha
		var role:String=agents[id].get("role","Homer")
		if int(agents[id].get("team",0))>0:
			c=SpawnCatalog.COLORS[int(agents[id]["team"])]
		elif agents[id].get("character_model", "") == "Wilma":
			c=fred_skin.NEUTRAL
		elif bool(agents[id].get("fred_skin",false)):
			c=fred_skin.NEUTRAL
		elif faction_colors and player_mode and role!="Homer":
			c={"Hero":Color(0.24,0.69,0.43),"Cop":Color(0.21,0.36,0.78),"Bandit":Color(0.76,0.23,0.23),"Civilian":Color(0.76,0.65,0.40),"SWAT":Color(0.16,0.20,0.27),"Criminal":Color(0.47,0.29,0.55),"Terrorist":Color(0.38,0.42,0.30),"Bomber":Color(0.65,0.38,0.18)}.get(role,c)
		elif ped_colors<3:
			var part_name:String=rig[i]["name"]
			if ped_colors==2 or (ped_colors==0 and (part_name.ends_with("Left") or part_name.begins_with("Char_L_"))):c=Color(0.85,0.3,0.25)
			elif ped_colors==1 or (ped_colors==0 and (part_name.ends_with("Right") or part_name.begins_with("Char_R_"))):c=Color(0.3,0.45,0.9)
			else:c=Color(0.72,0.72,0.74)
		if not bool(agents[id].get("fred_skin",false)) and role in ["Mutated Homer","Distorted Homer"]:c=Color(.28,.50,.20) if role=="Mutated Homer" else Color(.49,.25,.58)
		alpha=minf(alpha,_debug_shell_alpha(id))
		c.a=alpha
		var mat:StandardMaterial3D=nodes[i].material_override
		mat.albedo_color=c;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA if alpha<0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
		for key in body_shader_overrides:mat.set(key,body_shader_overrides[key])
func _set_palette(value:int)->void:
	ped_colors=value
	for id in agents:_apply_body_palette(id)
func _set_body_color(color:Color) -> void:
	material_body.albedo_color=color;_set_palette(3)
func _set_body_alpha(value:float) -> void:
	body_alpha=value
	for id in agents:_apply_body_palette(id)

func _info(parent:Control,content:String) -> Label:
	var l := Label.new()
	l.text = content
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color",Color(0.30,0.37,0.44))
	parent.add_child(l)
	return l

func _not_ported(parent:Control,name:String) -> void:
	var b := Button.new()
	b.text = name + " · not ported"
	b.disabled = true
	b.custom_minimum_size.y = 28
	parent.add_child(b)

func _update_inspector() -> void:
	if part_inspector == null or runtime == null or not agents.has(selected): return
	if not (drawer.visible or (drawn_ui!=null and drawn_ui.embedded())) or drawer_tabs.current_tab != tab_index.get("Inspect",-1): return
	var c: Vector3 = runtime.center(selected)
	var v: Vector3 = runtime.velocity(selected)
	var total := 0.0
	for p in rig: total += float(p["mass"])
	var i := maxi(part_choice.selected,0)
	if i >= rig.size(): return
	var part: Dictionary = rig[i]
	var f: PackedFloat32Array = runtime.part_frames(selected)
	var xyz := Vector3.ZERO
	if f.size() == rig.size()*7: xyz = Vector3(f[i*7],f[i*7+2],-f[i*7+1])
	part_inspector.text = "SDK %s | %.2f s | %.2fx\nCOM %s\nVelocity %s | %.2f m/s\nMass %.2f kg | %d bodies\nProps %d | Colliders %d\n\n%s\nMass %.3f kg | radius %.3f m\nPosition %s\nContact: %s\nJoint limit: %s" % [runtime.sdk_version(),sim_elapsed,speed,c,v,v.length(),total,rig.size(),props.size(),static_boxes.size(),part["name"],part["mass"],part["radius"],xyz,"yes" if runtime.contact(selected,i) else "no",str(part["limit"])]

	part_inspector.append_text("\n\nSimulation: %.2f ms | SDK: %.2f ms | Host: %.2f ms | %d steps" % [live_ms,native_live_ms,host_live_ms,physics_steps_live])
	var net:PackedFloat32Array=runtime.network_status(selected)
	if net.size()==12:
		var states:Array[String]=["Idle","Disturbed","Airborne","Fallen","Get-up request"]
		part_inspector.append_text("\n\nCore %d | number schema %d | %s\nNative network: %s | %s\nSupport %.0f | Arms %.2f / %.2f | Shield %.2f / %.2f\nHazard %.2f | Get-up request %.0f | Shield pose missing %.0f" % [runtime.core_version(),runtime.number_schema(),"provisional" if runtime.numbers_provisional() else "original",states[clampi(int(net[0]),0,4)],"yielded" if net[10]>0.5 else "native",net[1],net[2],net[3],net[4],net[5],net[6],net[8],net[9]])

func _filter_behaviors(query:String) -> void:
	if runtime == null: return
	message_picker.clear()
	for i in range(native_messages.size()):
		if query.is_empty() or query.to_lower() in native_messages[i].to_lower(): message_picker.add_item(native_messages[i],i)
	if message_picker.item_count > 0:
		message_picker.select(0)
		_choose_message(0)
	else:
		parameter_picker.clear()
		help_label.text="No matching behaviors"

func _apply_parameter() -> void:
	if runtime == null or selected < 0 or message_picker.selected < 0 or parameter_picker.selected < 0: return
	var m := str(runtime.behavior_name(message_picker.get_selected_id()))
	var k := str(runtime.parameter_name(message_picker.get_selected_id(),parameter_picker.get_selected_id()))
	if runtime.parameter_used(message_picker.get_selected_id(),parameter_picker.get_selected_id())==0:
		_set_status("Parameter exists in the catalog but is not implemented by this SDK.");return
	var value:=param_value_edit.text.strip_edges()
	if value.is_empty():return
	var result:int=runtime.message(selected,m+" "+k+"="+value)
	_set_status("Live parameter applied: "+m+" / "+k if result>=0 else "Parameter rejected: "+str(runtime.last_error()))
	_choose_parameter(parameter_picker.selected)

func _build_ui() -> void:
	opti_perf_hud=preload("res://scripts/opti_perf_hud.gd").new()
	opti_perf_hud.host=self
	add_child(opti_perf_hud)
	var signature := SceneSignature.new()
	signature.name = "SceneSignature"
	add_child(signature)
	hud = CanvasLayer.new(); add_child(hud)
	var root := Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(root)
	ui_root = root
	root.theme = EditorUI.theme()
	# An independent render viewport shares the scene's World3D, but has its own camera and aspect ratio.
	render_view = SubViewport.new()
	render_view.audio_listener_enable_3d=true
	render_view.world_3d = get_world_3d()
	render_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	render_view.size = Vector2i(900,583)
	add_child(render_view)
	cam.reparent(render_view,true)
	cam.make_current()
	render_image = TextureRect.new(); render_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; render_image.stretch_mode = TextureRect.STRETCH_SCALE; render_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(render_image)
	render_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	render_image.texture = render_view.get_texture()
	render_image.resized.connect(_resize_render)
	GlassUI.capture(root,render_image)
	var top := _panel(root); top_panel=top; top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); top.offset_bottom = 82
	var rows := VBoxContainer.new(); rows.add_theme_constant_override("separation",2); top.add_child(rows)
	var row := HBoxContainer.new(); rows.add_child(row)
	var logo := TextureRect.new(); logo.texture=preload("res://assets/ui/phoria-emblem.png"); logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; logo.custom_minimum_size=Vector2(28,28); row.add_child(logo)
	var brand:=TextureRect.new();brand.texture=preload("res://assets/ui/phoria-wordmark.png");brand.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;brand.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;brand.custom_minimum_size=Vector2(104,38);row.add_child(brand)
	var subtitle := Label.new(); subtitle.text="/ Playroom"; row.add_child(subtitle);mode_title=subtitle
	mode_button=_button(row,"Mode: Playroom",_switch_mode)
	toggle_dock_button = _button(row,"Compact",_toggle_dock)
	_button(row,"Spawn ▾",func():_open_named("Spawn"))
	_button(row,"Freecam / Follow",_toggle_camera)
	for t in ["Grab","Push","Shoot","Camera"]:
		var b := _button(row,t,_set_tool.bind(t)); b.toggle_mode=true; tool_buttons[t]=b; b.set_pressed_no_signal(t==tool)
	var gap := Control.new(); gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(gap)
	pause_button = _button(row,"Pause",func():running=not running)
	_button(row,"Step",func():
		running=false
		single_step=true)
	_button(row,"Get up",_task.bind("rise"))
	var second := HBoxContainer.new(); rows.add_child(second)
	_button(second,"Reset pose",_reset_selected)
	_button(second,"Reset here",_reset_selected)
	_button(second,"Spawn character",_spawn_homer)
	_button(second,"Remove",_remove_homer)
	_button(second,"Next",_next_homer)
	_button(second,"Stop reactions",_task.bind("stop"))
	_button(second,"− speed",func():speed=maxf(0.0625,speed*0.5))
	_button(second,"+ speed",func():speed=minf(4.0,speed*2.0))
	_button(second,"1×",func():speed=1.0)
	var spacer := Control.new(); spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL; second.add_child(spacer)
	_button(second,"Log",_open_named.bind("Log"))
	drawer = _panel(root); drawer.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	drawer.add_theme_stylebox_override("panel",EditorUI.card(Color(1,1,1,0.65)))
	drawer.theme=EditorUI.theme()
	var dv := VBoxContainer.new(); dv.add_theme_constant_override("separation",5); drawer.add_child(dv)
	var stripe := HBoxContainer.new(); stripe.add_theme_constant_override("separation",0); dv.add_child(stripe)
	for color in [Color(1,0.55,0.39),Color(0.98,0.86,0.43),Color(0.47,0.88,0.69),Color(0.45,0.81,1),Color(0.73,0.61,0.98)]:
		var c := ColorRect.new(); c.color=color; c.custom_minimum_size.y=4; c.size_flags_horizontal=Control.SIZE_EXPAND_FILL; stripe.add_child(c)
	dock_state = Label.new(); dock_state.text="Fred · Ready"; dock_state.add_theme_font_size_override("font_size",19); dv.add_child(dock_state)
	native_status = _info(dv,"Delirium solver · standalone rig")
	var nav := GridContainer.new(); nav.columns=3; nav.add_theme_constant_override("h_separation",4); nav.add_theme_constant_override("v_separation",4); dv.add_child(nav)
	for name in ["Scene","Character","Reactions","Parameters","Interact","Graphics / Camera","Audio / Video","Inspect","Help","Spawn","Physics","Log","Player Sandbox","Complex Mechanisms"]:
		var b := _button(nav,name,_open_named.bind(name)); b.toggle_mode=true; b.add_theme_font_size_override("font_size",13); nav_buttons[name]=b
	nav.hide()
	stripe.hide()
	dock_state.hide();native_status.hide()
	var sep := HSeparator.new(); dv.add_child(sep);sep.hide()
	drawer_tabs = TabContainer.new(); drawer_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL; drawer_tabs.tabs_visible = false; drawer_tabs.add_theme_stylebox_override("panel",StyleBoxEmpty.new()); dv.add_child(drawer_tabs)
	var world_tab := _tab("Scene")
	_heading(world_tab,"LOCATION")
	var scenes := GridContainer.new(); scenes.columns=2; world_tab.add_child(scenes)
	for item in [[CityMap.NAME,CityMap.NAME],[RadicalPark.NAME,RadicalPark.NAME],["Sky towers XL","Sky towers XL"],["Mega ramps XL","Mega ramps XL"],["Ramp complex XL","Ramp complex XL"],["Showcase plaza","Showcase plaza"],["Industrial yard","Industrial yard"],["Tower and stairs","Tower and stairs"],["Large city block","Large city block"],["Training campus","Training campus"],["Metro district XL","Metro district XL"],["Freight terminal XL","Freight terminal XL"],["Adventure campus XL","Adventure campus XL"],["Construct Complex XL","Construct Complex XL"],["Canal Works XL","Canal Works XL"],["Playroom","Room"],["Big stairs","Stairs"],["Rooftop","High ledge"],["Low wall","Low wall"],["Railing","Railing"],["Street","Street"],["High ledge","High ledge"],["Wall","Wall"],["Ledge","Ledge"],["Obstacle course","Obstacle course"],["Ramp","Ramp"],["Delirium Skate District","Delirium Skate District"],["Skate park geometry","Skate park geometry"],["Empty","Empty"]]:
		_button(scenes,item[0],_set_stage.bind(item[1]))
	for name in PlayroomMaps.NAMES:_button(scenes,name,_set_stage.bind(name))
	_info(world_tab,"XL maps use a 200 m floor and native static-mesh collisions. Original Bevy maps are not bundled.")
	_slider(world_tab,"Prop foot grip",0.0,1.5,prop_traction,func(v):prop_traction=v)
	_heading(world_tab,"PEOPLE & VEHICLES")
	_button(world_tab,"Spawn character",_spawn_homer)
	_button(world_tab,"Add up to 4 characters",func():
		while agents.size()<(8 if player_mode else 4) and runtime != null:
			var before := agents.size()
			_spawn_homer()
			if agents.size()==before: break)
	_button(world_tab,"Add taxi",_spawn_taxi)
	_button(world_tab,"Drive / exit taxi",_toggle_taxi_drive)
	_button(world_tab,"Grab / release taxi (V)",_toggle_taxi_hold)
	_button(world_tab,"Taxi grab test",_taxi_grab_test)
	_button(world_tab,"Remove taxis",_clear_taxis)
	_heading(world_tab,"ORIGINAL SCENES NOT YET PORTED")
	for name in ["Coloured lights hall","Rope bridge","Trampoline","Earthquake","Mechanical bull","Taxi door test","Path tracing test"]: _not_ported(world_tab,name)
	var character := _tab("Character")
	_heading(character,"HOMER / ORIGINAL STANDALONE BODY")
	_info(character,"Original 21-part rig and joint parameters. No visual substitute solver.")
	_button(character,"Get up (original animation)",_task.bind("rise"))
	_button(character,"Return to balance",_task.bind("balance"))
	_button(character,"Reset here",_reset_selected)
	_button(character,"Next Homer",_next_homer)
	_check(character,"Automatic get-up",auto_recovery,func(on):auto_recovery=on)
	_check(character,"AI native muscle recovery / pain",true,func(on):
		if injuries!=null:injuries.enabled=on)
	_heading(character,"APPEARANCE")
	_button(character,"Red & blue",_set_palette.bind(0))
	_button(character,"All blue",_set_palette.bind(1))
	_button(character,"All red",_set_palette.bind(2))
	_check(character,"Faction body colors",false,func(on):
		faction_colors=on
		for id in agents:_apply_body_palette(id))
	var skeleton_check:=_check(character,"Show selected bone overlay",false,func(on):
		show_bones=on;bone_only=on and skeleton_style==5;_refresh_debug_views())
	var skeleton_picker:=OptionButton.new();skeleton_picker.fit_to_longest_item=false;character.add_child(skeleton_picker)
	for style in ["Lines / joints","Muscles","Stick","Simple","Sticks only","Anatomical Homer X-ray"]:skeleton_picker.add_item(style)
	var anatomy_check:=_check(character,"Anatomical Homer X-ray",false,func(on):pass)
	var overlay_label:=Label.new();overlay_label.text="Selected overlay opacity  100%";character.add_child(overlay_label)
	overlay_opacity_slider=HSlider.new();overlay_opacity_slider.min_value=0.0;overlay_opacity_slider.max_value=1.0;overlay_opacity_slider.step=0.01;overlay_opacity_slider.value=1.0;overlay_opacity_slider.custom_minimum_size.y=36;character.add_child(overlay_opacity_slider)
	var shell_label:=Label.new();shell_label.text="Body opacity in this overlay  55%";character.add_child(shell_label)
	debug_body_slider=HSlider.new();debug_body_slider.min_value=0.0;debug_body_slider.max_value=1.0;debug_body_slider.step=0.01;debug_body_slider.value=0.55;debug_body_slider.custom_minimum_size.y=36;character.add_child(debug_body_slider)
	overlay_opacity_slider.value_changed.connect(func(v):
		debug_opacities[skeleton_style]=v;overlay_label.text="Selected overlay opacity  %d%%"%roundi(v*100.0);_refresh_overlay_opacity();_refresh_debug_views())
	debug_body_slider.value_changed.connect(func(v):
		debug_body_opacities[skeleton_style]=v;shell_label.text="Body opacity in this overlay  %d%%"%roundi(v*100.0);_refresh_debug_views())
	var choose_style:Callable=func(index:int):
		if index!=5:previous_debug_style=index
		skeleton_style=index;bone_only=index==5;anatomy_check.set_pressed_no_signal(bone_only);skeleton_check.set_pressed_no_signal(true);show_bones=true
		skeleton_picker.select(index)
		overlay_opacity_slider.set_value_no_signal(debug_opacities[index]);overlay_label.text="Selected overlay opacity  %d%%"%roundi(debug_opacities[index]*100.0)
		debug_body_slider.set_value_no_signal(debug_body_opacities[index]);shell_label.text="Body opacity in this overlay  %d%%"%roundi(debug_body_opacities[index]*100.0)
		_refresh_overlay_opacity();_refresh_debug_views()
	skeleton_picker.item_selected.connect(choose_style)
	anatomy_check.toggled.connect(func(on):choose_style.call(5 if on else previous_debug_style))
	skeleton_check.toggled.connect(func(on):anatomy_check.set_pressed_no_signal(on and skeleton_style==5))
	_check(character,"Eyes",true,func(on):
		if face!=null:face.eyes=on)
	_check(character,"Eyebrows",true,func(on):
		if face!=null:face.brows=on)
	_button(character,"Inspect limb health",func():
		if injuries!=null and agents.has(selected):_set_status(injuries.summary(selected)))
	_check(character,"Voxel surface damage",true,func(on):voxel_enabled=on)
	_slider(character,"Voxel damage scale",0.25,4.0,voxel_scale,func(v):voxel_scale=v)
	_button(character,"Repair visual damage",func():
		if voxel_damage!=null:
			for id in agents:
				for node in agents[id]["nodes"]:voxel_damage.clear(node))
	_check(character,"Enable blood and wound visuals",true,func(on):
		blood_enabled=on
		if impact_fx!=null:
			impact_fx.enabled=on
			if not on:impact_fx.clear()
		if not on and voxel_damage!=null:
			for id in agents:
				for node in agents[id]["nodes"]:voxel_damage.clear(node))
	_check(character,"Blood particles",true,func(on):
		if impact_fx!=null:impact_fx.enabled=on and blood_enabled)
	_check(character,"Blood pools",true,func(on):
		if impact_fx!=null:impact_fx.pools=on)
	_button(character,"Clear blood",func():
		if impact_fx!=null:impact_fx.clear())
	var colors := GridContainer.new(); colors.columns=3; character.add_child(colors)
	for pair in [["Grey",Color(0.65,0.68,0.72)],["Blue",Color(0.22,0.49,0.8)],["Red",Color(0.77,0.28,0.26)],["White",Color(0.88,0.88,0.88)],["Green",Color(0.30,0.68,0.45)],["Gold",Color(0.87,0.67,0.28)]]:
		_button(colors,pair[0],_set_body_color.bind(pair[1]))
	_slider(character,"Body opacity",0.15,1.0,body_alpha,_set_body_alpha)
	_slider(character,"Muscle strength",0.3,2.5,strength_scale,func(v):
		strength_scale=v
		if runtime != null:
			for id in agents:runtime.muscle_strength(id,v))
	_heading(character,"MOVEMENT")
	_info(character,"Choose native Delirium joystick walking or original GTA IV clips. Native walking uses the live ragdoll, not the clip player. Full Morpheme retains its own locomotion authority.")
	_check(character,"Native Delirium physical walking",native_walk_enabled,func(on):
		native_walk_enabled=on
		if runtime!=null and recovery!=null:
			for id in agents:
				if recovery.active(id) and not recovery.rising(id):recovery.cancel(id)
				runtime.walk(id,0.0,0.0,yaw))
	_check(character,"Original animated movement",true,func(on):
		if recovery != null:recovery.enabled=on)
	_check(character,"Original animated idle (instead of standing balance)",false,func(on):
		if recovery != null:recovery.animated_idle=on)
	for gait in ["walk","run","sprint"]:
		_button(character,gait.capitalize(),func():
			if recovery != null:recovery.gait=gait)
	_button(character,"Jump",_task.bind("jump"))
	_button(character,"Jump roll",_task.bind("jump roll"))
	for name in ["Full original Hero mode","Custom body sizes"]: _not_ported(character,name)
	var react := _tab("Reactions")
	_heading(react,"NATIVE DELIRIUM TASKS")
	var task_grid := GridContainer.new(); task_grid.columns = 3; react.add_child(task_grid)
	for t in ["balance","brace","catch","highfall","freefall","fall","roll","rise","jump","jump roll","relax","pose","fire","swim","dry","stop"]:
		_button(task_grid,str(t).capitalize(),_task.bind(t))
	_heading(react,"NM REACTION TILES")
	var nm_tiles := GridContainer.new(); nm_tiles.columns=2; react.add_child(nm_tiles)
	for pair in [["Windmill arms","armsWindmillAdaptive"],["Pedal legs","pedalLegs"],["Writhe","bodyWrithe"],["Roll up","bodyRollUp"],["Tumble on stairs","rollDownStairs"],["Flinch","upperBodyFlinch"],["Look around","headLook"],["Point","pointArm"],["Lean","leanInDirection"],["Stay upright","stayUpright"],["Foetal curl","bodyFoetal"],["Grab","grab"],["Fall over wall","fallOverWall"]]:
		_button(nm_tiles,pair[0],_send_quick_message.bind(pair[1]+" start=true"))
	_heading(react,"AIRBORNE / GTA IV")
	_button(react,"Freefall and airborne settings",_open_named.bind("Airborne"))
	_button(react,"Extended native reaction tools",_open_named.bind("Motion Tools"))
	_button(react,"GTA IV original task presets",_open_named.bind("GTA IV Tasks"))
	_heading(react,"AUTONOMOUS REACTIONS")
	_button(react,"Enhanced Delirium awareness / recovery",_open_named.bind("Awareness"))
	_check(react,"Automatic animated get-up",true,func(on):auto_recovery=on)
	_check(react,"Moving hazard awareness",true,func(on):
		auto_hazard=on
		for id in agents:runtime.reaction_flags(id,_effective_reaction_flags()))
	_check(react,"Predictive hazard detection / avoidance",true,func(on):_awareness_option("hazard_avoidance",on))
	_check(react,"Sustained upright midair: native balance",true,func(on):_awareness_option("airborne_balance",on))
	_check(react,"Look toward hazard",hazard_look,func(on):hazard_look=on)
	_check(react,"Extended wall protection",hazard_brace,func(on):
		hazard_brace=on
		for id in agents:runtime.reaction_flags(id,_effective_reaction_flags()))
	_check(react,"Legacy dodge (only outside enhanced Delirium)",hazard_dodge,func(on):hazard_dodge=on)
	_heading(react,"MORE ORIGINAL NATIVE MESSAGES")
	_button(react,"Stop all behaviors",_send_quick_message.bind("stopAllBehaviours"))
	_button(react,"Reset balance configuration",_send_quick_message.bind("configureBalanceReset"))
	_button(react,"Start native shot behavior (message)",_send_quick_message.bind("shot start=true"))
	_button(react,"All SDK messages / parameters",_open_named.bind("Parameters"))
	for i in range(9):
		var labels := ["Adaptive windmill","Curl after fall","Curl reaction","Look at impact","Ledge grab","Smart fall","Dodge","Wall response","Arms out brace"]
		_check(react,labels[i],(extra_flags & (1<<i))!=0,_reaction_toggle.bind(i))
	var params := _tab("Parameters")
	_button(params,"Morpheme native behavior editor",_open_named.bind("Morpheme Tuning"))
	_heading(params,"FULL NATIVE MESSAGE CATALOG")
	behavior_search = LineEdit.new(); behavior_search.placeholder_text="Search behaviors"; params.add_child(behavior_search); behavior_search.text_changed.connect(_filter_behaviors)
	_heading(params,"NM MESSAGE EDITOR")
	message_picker = OptionButton.new(); message_picker.fit_to_longest_item=false; message_picker.custom_minimum_size.y = 48; params.add_child(message_picker); message_picker.item_selected.connect(_choose_message)
	parameter_picker = OptionButton.new(); parameter_picker.fit_to_longest_item=false; parameter_picker.custom_minimum_size.y = 48; params.add_child(parameter_picker); parameter_picker.item_selected.connect(_choose_parameter)
	help_label = Label.new(); help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; help_label.custom_minimum_size.y = 50; params.add_child(help_label)
	message_line = LineEdit.new(); message_line.placeholder_text = "behavior parameter=value"; message_line.custom_minimum_size.y = 42; params.add_child(message_line)
	_button(params,"Send native message",_send_message)
	_button(params,"Stop selected behavior",func():
		if runtime != null and selected >= 0 and message_picker.selected>=0: runtime.message(selected,str(runtime.behavior_name(message_picker.get_selected_id()))+" start=false"))
	_heading(params,"CURRENT PARAMETER")
	_info(params,"Native defaults and live values. Unimplemented SDK parameters are marked; changes are sent directly to the selected Delirium agent.")
	param_current = _info(params,"Select a parameter")
	param_value_edit = LineEdit.new(); param_value_edit.placeholder_text="value (number, bool, x,y,z)"; params.add_child(param_value_edit)
	_button(params,"Apply parameter",_apply_parameter)
	_button(params,"Use native default value",_use_native_default)
	_button(params,"Refresh value",func():
		if parameter_picker.selected>=0:_choose_parameter(parameter_picker.selected))
	_build_extra_tuning_tabs()
	_build_awareness_tab()
	var network_editor = preload("res://scripts/network_editor.gd").new()
	_tab("Network").add_child(network_editor)
	network_editor.build(self)
	var interact := _tab("Interact")
	_button(interact,"Complex Mechanisms / toolgun",_open_named.bind("Complex Mechanisms"))
	body_parts_tool=preload("res://scripts/body_parts_tool.gd").new(self)
	body_parts_tool.build(_tab("Body Parts"))
	_info(interact,"PC: F2 toggles free cursor. Customize all gameplay keys in Main Menu > Settings > PC Bindings.")
	_heading(interact,"TOUCH / LEFT CLICK")
	var tg := GridContainer.new(); tg.columns=2; interact.add_child(tg)
	for name in ["Grab","Push","Shoot","Melee","Blast","Walk","Look","Place","Camera"]: _button(tg,name,_set_tool.bind(name))
	_button(interact,"Gun tuning",_open_named.bind("Gun tuning"))
	_button(interact,"Grab tuning",_open_named.bind("Grab tuning"))
	_button(interact,"Push tuning",_open_named.bind("Push tuning"))
	var grab_tab:=_tab("Grab tuning")
	_heading(grab_tab,"PHYS GUN / DRAG TUNING")
	_slider(grab_tab,"Homer leash length / slack",0.015,0.5,grab_length,func(v):
		grab_length=v
		if runtime!=null:runtime.grab_length(v))
	_check(grab_tab,"Compliant Homer grab (tunable force)",true,func(on):
		_end_pointer();grab_soft=on)
	_slider(grab_tab,"Homer grab force (N)",40,1600,homer_grab_force,func(v):homer_grab_force=v)
	_slider(grab_tab,"Homer grab response (1/s)",2,60,homer_grab_response,func(v):homer_grab_response=v)
	_slider(grab_tab,"Homer grab damping",0,90,homer_grab_damping,func(v):homer_grab_damping=v)
	_slider(grab_tab,"Prop spring",5,150,grab_spring,func(v):grab_spring=v)
	_slider(grab_tab,"Prop damping",1,30,grab_damping,func(v):grab_damping=v)
	_slider(grab_tab,"Maximum prop acceleration",5,120,grab_max,func(v):grab_max=v)
	_heading(grab_tab,"NATIVE GRIP / TAXI")
	_slider(grab_tab,"Taxi grip strength",80,1200,taxi_hold_strength,func(v):taxi_hold_strength=v)
	_slider(grab_tab,"Taxi reach (m)",0.45,1.35,taxi_hold_reach,func(v):taxi_hold_reach=v)
	_slider(grab_tab,"Taxi hold time (s)",2,30,taxi_hold_duration,func(v):taxi_hold_duration=v)
	_button(grab_tab,"Ledge grip and pedal tuning",_open_named.bind("Awareness"))
	_button(grab_tab,"Freeze held object",_freeze_target.bind(true))
	_button(grab_tab,"Unfreeze target",_freeze_target.bind(false))
	_button(grab_tab,"Rotate held object",_rotate_target)
	_button(grab_tab,"Extend grab distance",_phys_distance.bind(0.5))
	_button(grab_tab,"Reduce grab distance",_phys_distance.bind(-0.5))
	var push_tab:=_tab("Push tuning")
	_heading(push_tab,"PUSH / IMPACT")
	_slider(push_tab,"Poke strength (N·s)",1,100,strength,func(v):strength=v)
	_button(push_tab,"Push selected from front",func():
		if runtime!=null and selected>=0:runtime.impulse(selected,0,runtime.center(selected),Vector3(0,0,-strength)))
	_button(push_tab,"Push selected from behind",func():
		if runtime!=null and selected>=0:runtime.impulse(selected,0,runtime.center(selected),Vector3(0,0,strength)))
	var gun_tab:=_tab("Gun tuning")
	_slider(gun_tab,"Native shot force",10,800,shot_force,func(v):shot_force=v)
	_heading(gun_tab,"ORIGINAL GAME WEAPON REACTIONS")
	_check(gun_tab,"Floating weapon (original models)",floating_aim,func(on):floating_aim=on)
	_check(gun_tab,"Keep floating weapon at current position",false,func(on):floating_fixed=on)
	weapon_picker=OptionButton.new();gun_tab.add_child(weapon_picker);weapon_picker.add_item("Custom impulse",-1)
	weapon_picker.item_selected.connect(func(i):weapon_idx=weapon_picker.get_item_id(i))
	_check(gun_tab,"Native shot task: reduced impact force",reduced_shot_force,func(on):reduced_shot_force=on)
	_check(gun_tab,"Unlimited body-hit health",true,func(on):infinite_health=on)
	_check(gun_tab,"Health-based limb separation",damage_mode,func(on):damage_mode=on)
	_heading(gun_tab,"PHYSICAL AIM / AUDIO")
	_check(gun_tab,"Allow two-handed support",gun_two_hands,func(on):gun_two_hands=on)
	_slider(gun_tab,"Aim muscle blend",0.35,1.0,gun_aim_strength,func(v):gun_aim_strength=v)
	_slider(gun_tab,"Shot volume (dB)",-35,-3,gun_audio_db,func(v):gun_audio_db=v)
	_button(gun_tab,"Select gun tool",func():
		if player_mode:_sandbox_tool("Hero shoot")
		else:_set_tool("Shoot"))
	_button(gun_tab,"Gun spawn catalog",_open_named.bind("Spawn"))
	_heading(interact,"THROW OBJECTS")
	for name in ["Ball","Block","Crate","Barrel","Wrecking ball"]: _button(interact,"Throw "+name,_throw_kind.bind(name))
	_button(interact,"Clear objects",_clear_props)
	_heading(interact,"IMPACT TESTS")
	_button(interact,"Push from front",func():
		if runtime != null and selected>=0:
			_release_native_authority(selected)
			runtime.impulse(selected,0,runtime.center(selected),Vector3(0,0,-strength)))
	_button(interact,"Push from behind",func():
		if runtime != null and selected>=0:
			_release_native_authority(selected)
			runtime.impulse(selected,0,runtime.center(selected),Vector3(0,0,strength)))
	_button(interact,"Fast box",_throw_kind.bind("Block"))
	_button(interact,"Spawn taxi",_spawn_taxi)
	_button(interact,"Drive / exit taxi",_toggle_taxi_drive)
	_button(interact,"Grab / release taxi (V)",_toggle_taxi_hold)
	_button(interact,"Taxi grab test",_taxi_grab_test)
	_slider(interact,"Taxi grip strength",80,1200,taxi_hold_strength,func(v):taxi_hold_strength=v)
	_slider(interact,"Taxi reach (m)",0.45,1.35,taxi_hold_reach,func(v):taxi_hold_reach=v)
	_slider(interact,"Taxi hold time (s)",2,30,taxi_hold_duration,func(v):taxi_hold_duration=v)
	_button(interact,"Freeze held object",_freeze_target.bind(true))
	_button(interact,"Unfreeze target",_freeze_target.bind(false))
	_button(interact,"Throw held object",func():
		if sandbox!=null:sandbox.throw_held())
	_button(interact,"Rotate held object",_rotate_target)
	_button(interact,"Undo last spawn",_undo_spawn)
	_button(interact,"Jump roll",_task.bind("jump roll"))
	_heading(interact,"BEVY FIRE")
	_button(interact,"Ignite selected Homer",_task.bind("fire"))
	_button(interact,"Extinguish selected",func():
		if fire_system!=null:fire_system.extinguish(selected))
	_button(interact,"Spawn fire at cursor",func():
		if fire_system!=null:fire_system.add(picked_floor if has_floor_point else Vector3(1.5,0,0)))
	_button(interact,"Clear fires",func():
		if fire_system!=null:fire_system.clear())
	_check(interact,"Voxel fire (original Delirium default)",true,func(on):
		if fire_system!=null:fire_system.voxel=on)
	_check(interact,"Smoke",true,func(on):
		if fire_system!=null:fire_system.smoke=on)
	_slider(interact,"Fire radius (m)",0.2,1.5,1.2,func(v):
		if fire_system!=null:fire_system.radius=v)
	_slider(interact,"Burn time (s)",2,30,6.0,func(v):
		if fire_system!=null:fire_system.duration=v)
	_slider(interact,"Fire damage / second",0,40,25.0,func(v):
		if fire_system!=null:fire_system.damage_per_second=v)
	_button(interact,"Swim reaction",_task.bind("swim"))
	_button(interact,"Exit water",_task.bind("dry"))
	_button(interact,"Catch fall",_task.bind("catch"))
	_button(interact,"High fall reaction",_task.bind("highfall"))
	_heading(interact,"ORIGINAL PLAYROOM SYSTEMS")
	for name in ["Tied ropes / wall wrapping","Portal runtime"]: _not_ported(interact,name)
	_info(interact,"Delirium Skate District (160 m square) and Skate park geometry are available in Scene. Choose Skate 3 from the main Mode menu. Its native Android library and converted assets are bundled.")
	var look := _tab("Graphics / Camera")
	_button(look,"Open full shader editor",_open_named.bind("Shader editor"))
	_heading(look,"LIVE GRAPHICS / CAMERA")
	_button(look,"Main menu settings",_open_main_menu)
	_info(look,"Permanent graphics preferences are in Main menu > Settings. Live shader controls remain available here.")
	_check(look,"Shadows",shadows,func(on):
		shadows=on
		_refresh_shadow_mode())
	_check(look,"Soft contact shadows",contact_shadows,func(on):
		contact_shadows=on
		_refresh_shadow_mode())
	_check(look,"Floor grid",false,func(on):
		show_grid=on
		grid_visual.visible=on and stage not in ["Room","Construct Complex XL"])
	_slider(look,"Sun intensity",0.25,2.0,0.82,func(v):key_light.light_energy=v)
	_slider(look,"Fill light",0.0,0.8,0.20,func(v):fill_light.light_energy=v)
	_slider(look,"Sun elevation",15,80,52,func(v):key_light.rotation_degrees.x=-v)
	_check(look,"60 FPS render limit",false,func(on):Engine.max_fps=60 if on else 30)
	_heading(look,"CAMERA")
	_button(look,"Follow / Freecam",_toggle_camera)
	_button(look,"Hide panels / photo view",_toggle_clean_view)
	_slider(look,"Camera sensitivity",0.25,2.0,1.0,func(v):camera_sensitivity=v)
	_check(look,"Invert horizontal camera",false,func(on):invert_camera_x=on)
	_check(look,"Invert vertical camera",false,func(on):invert_camera_y=on)
	_slider(look,"Freecam flight speed",0.5,20,freecam_speed,func(v):freecam_speed=v)
	_slider(look,"Field of view",35,90,55,func(v):base_camera_fov=v;cam.fov=v)
	_slider(look,"Camera distance",1.5,20,4.8,func(v):distance=v)
	_slider(look,"Dock width",340,480,dock_width,func(v):
		dock_width=v
		_update_layout())
	_check(look,"Fog",false,func(on):environment.fog_enabled=on)
	for name in ["Ray tracing / DLSS / FSR3","Water refraction / caustics","Hall of Meat"]: _not_ported(look,name)
	shader_panel=_tab("Shader editor")
	_info(shader_panel,"Open Shader editor to load live parameter controls.")
	var av := _tab("Audio / Video")
	_heading(av,"GRAPHICS QUALITY")
	for fps in [30,45,60]: _button(av,"%d FPS cap"%fps,_set_fps.bind(fps))
	_slider(av,"3D resolution scale",0.60,1.0,render_scale,func(v):
		render_scale=v;_resize_render())
	_check(av,"Projected shadows",shadows,func(on):
		shadows=on
		_refresh_shadow_mode())
	_check(av,"4× MSAA",false,func(on):render_view.msaa_3d=Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED)
	_slider(av,"Ambient light",0.05,1.0,0.60,func(v):environment.ambient_light_energy=v)
	_info(av,"OpenGL ES Compatibility · mobile safe defaults. Full desktop graphics features are not available in this renderer.")
	_heading(av,"AUDIO")
	for name in ["Original sound bank","Ambient themes"]: _not_ported(av,name)
	_button(av,"Sound effect credits",func():_mode_notice(FileAccess.get_file_as_string("res://assets/sfx/CREDITS.md")))
	var inspect := _tab("Inspect")
	_heading(inspect,"NATIVE RUNTIME DIAGNOSTICS")
	_info(inspect,"Open Delirium++ 0.9.3 • native network states, support, arm placement, shield request and ownership. ABI version is separate from core version.")
	part_choice = OptionButton.new(); inspect.add_child(part_choice)
	part_inspector=RichTextLabel.new(); part_inspector.custom_minimum_size.y=270; inspect.add_child(part_inspector)
	_button(inspect,"Refresh",_update_inspector)
	_heading(inspect,"EXECUTABLE COMPATIBILITY")
	number_profile_label = _info(inspect,"Reading executable profile…")
	_info(inspect,"1.0.4.0: 104 local matches (including 6 newly located). 7 differing candidates remain unverified; 602 slots lack matching evidence. The default preserves unresolved stand-ins. No EXE is needed at launch.")
	_button(inspect,"GTA IV 1.0.4.0 expanded (next launch)",_save_number_profile.bind("gta1040-expanded"))
	_button(inspect,"EXPERIMENTAL: 7 differing candidates",_save_number_profile.bind("gta1040-candidates"))
	_button(inspect,"Previous matched profile",_save_number_profile.bind("gta1040"))
	_button(inspect,"Legacy experimental (2 unverified changes)",_save_number_profile.bind("experimental"))
	_button(inspect,"Embedded Arena stand-ins (next launch)",_save_number_profile.bind("stock"))
	_heading(inspect,"CHARACTER / TASK PROFILE")
	character_profile_label = _info(inspect,"Reading character profile…")
	_button(inspect,"GTA IV 1.0.4.0 physical reference (next launch)",_save_character_profile.bind("gta1040"))
	_button(inspect,"Legacy mixed GTA IV rig (next launch)",_save_character_profile.bind("mixed"))
	_button(inspect,"Original No-Game rig (next launch)",_save_character_profile.bind("stock"))
	_info(inspect,"The new rig uses the supplied Fred.art joint data, PC body bounds and idle reference. Animation library retargeted to this profile. Experimental physical alignment; Android behavior not yet verified.")
	_info(inspect,"Live SDK data, physical part transforms, mass, limits and contact; not the original joint-drive graph.")
	var help := _tab("Help")
	_heading(help,"PHORIA:SANDBOX — POWERED BY DELIRIUM")
	_info(help,"Touch Grab to pull Homer or props. Drag empty view to orbit, even with another thumb holding an object. Tap to use Shoot, Push or other tools, including while another thumb moves the camera. Pinch with two moving free fingers to zoom. On PC, left click uses tools and right drag moves the camera. Joystick or D-pad moves Homer or freecam. Spawn opens the object menu. Get up plays the original front/back clip; Reset explicitly respawns.")
	_info(help,"Keyboard: H hide panels, C follow/freecam, Space pause, . step, R reset, X stop, N next Homer, 1/2/3 throw/place, [ ] change speed. Tap Compact to hide the dock.")
	_info(help,"The original Bevy UI is recreated in Godot. Controls marked not ported are not functional in this version.")
	var spawn := _tab("Spawn")
	catalog.build(spawn)
	var compact_spawn_extras:=VBoxContainer.new();spawn.add_child(compact_spawn_extras);catalog.compact_extras=compact_spawn_extras
	_heading(compact_spawn_extras,"HOMER")
	_button(compact_spawn_extras,"Remove selected",_remove_homer)
	_button(compact_spawn_extras,"Undo spawn",_undo_spawn)
	_button(compact_spawn_extras,"Clear props / taxis",_clear_props)
	_button(compact_spawn_extras,"Drive / exit taxi (K)",_toggle_taxi_drive)
	_slider(compact_spawn_extras,"Taxi top speed (m/s)",3,25,taxi_speed,func(v):taxi_speed=v)
	_button(compact_spawn_extras,"Launch last prop toward Homer",_launch_prop)
	var phys := _tab("Physics")
	_heading(phys,"SOLVER / PLAYBACK")
	_slider(phys,"Push impulse",5,180,strength,func(v):strength=v)
	_slider(phys,"Muscle strength multiplier",0.3,2.5,strength_scale,func(v):
		strength_scale=v
		if runtime != null:
			for id in agents: runtime.muscle_strength(id,v))
	_slider(phys,"Time scale",0.0625,4.0,1.0,func(v):speed=v)
	_info(phys,"Original get-up is clip playback, followed by native Euphoria balance; no learned network.")
	_heading(phys,"MORPHEME EUPHORIA SUPPLEMENT")
	var native_desc := Label.new(); native_desc.text = "Runtime ownership presets. Delirium retains physical contacts and ShotTask. Morpheme contributes native balance, hazard and recovery outputs; Full Morpheme runs the native proxy as pose/physics authority (experimental); Delirium handles protected interactions. The worlds are separate."; native_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; phys.add_child(native_desc)
	morpheme_mode_picker=OptionButton.new()
	for name in ["Full Delirium","Hybrid Delirium → Morpheme","Hybrid Morpheme → Delirium","Full Morpheme (native proxy)"]:morpheme_mode_picker.add_item(name)
	morpheme_mode_picker.select(morpheme_mode)
	phys.add_child(morpheme_mode_picker)
	morpheme_mode_picker.item_selected.connect(_set_runtime_mode)
	_button(phys,"Retry selected native mode",func():_set_runtime_mode(morpheme_mode))
	_button(phys,"Native Morpheme parameter editor",_open_named.bind("Morpheme Tuning"))
	_info(phys,"Morpheme does not replace original get-up clips.")
	_check(phys,"Native balance / fall feedback",true,func(on):
		native_balance_assist=on
		if not on:_restore_all_steps())
	_check(phys,"Native hazard pose assistance",true,func(on):native_hazard_assist=on)
	_check(phys,"Native object gaze / head look",true,func(on):morpheme_gaze=on)
	_check(phys,"Native support / held-release recovery",true,func(on):native_recovery_assist=on)
	_check(phys,"Morpheme hazards only (no Delirium substitute)",false,func(on):native_hazard_only=on)
	_slider(phys,"Morpheme actor budget (restart advisor)",1.0,8.0,4.0,func(v):
		if morpheme!=null:morpheme.budget=int(v))
	_slider(phys,"Morpheme upper body blend",0.0,1.0,morpheme_weight,func(v):morpheme_weight=v)
	_slider(phys,"Morpheme balance leg blend",0.0,1.0,morpheme_leg_weight,func(v):morpheme_leg_weight=v)
	native_assist_status = Label.new(); native_assist_status.text = "Advisor off • Delirium only"; native_assist_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; phys.add_child(native_assist_status)
	_button(phys,"Reset selected Homer (explicit)",_reset_selected)
	_build_sandbox_tab()
	mechanisms.build(_tab("Complex Mechanisms"))
	var logs := _tab("Log")
	_heading(logs,"RUNTIME EVENTS")
	log_view = RichTextLabel.new(); log_view.custom_minimum_size.y = 360; log_view.scroll_following = true; logs.add_child(log_view)
	_button(logs,"Clear log",func():
		log_lines.clear()
		log_view.clear())
	bottom_panel = _panel(root); bottom_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); bottom_panel.offset_top=-68
	var info := VBoxContainer.new(); info.add_theme_constant_override("separation",2); bottom_panel.add_child(info)
	var controls := HBoxContainer.new(); info.add_child(controls); desktop_bottom_controls=controls
	tool_label = Label.new(); tool_label.text="Touch: Grab"; controls.add_child(tool_label)
	for t in ["Grab","Shoot","Push","Camera","Melee","Blast","Look","Place"]: _button(controls,t,_set_tool.bind(t))
	_button(controls,"−",func():distance=maxf(1.2,distance-0.5))
	_button(controls,"+",func():distance=minf(25.0,distance+0.5))
	var gap2 := Control.new(); gap2.size_flags_horizontal=Control.SIZE_EXPAND_FILL; controls.add_child(gap2)
	for pair in [["←",Vector2(-1,0)],["↑",Vector2(0,1)],["↓",Vector2(0,-1)],["→",Vector2(1,0)]]:
		var b := Button.new(); b.text=pair[0]; b.custom_minimum_size=Vector2(45,29); b.focus_mode=Control.FOCUS_NONE; controls.add_child(b)
		var direction:Vector2=pair[1]
		b.button_down.connect(func():stick+=direction)
		b.button_up.connect(func():stick-=direction)
	sandbox_toolbar=HBoxContainer.new();info.add_child(sandbox_toolbar)
	for item in [["Weapons",_open_weapon_wheel],["Attack",func():_player_attack()],["Freeze",func():_freeze_target(true)],["Unfreeze",func():_freeze_target(false)],["Rotate",func():_rotate_target()],["Undo",func():_undo_spawn()],["Sprint",func():_sprint_toggle()],["Jump",func():_hero_jump()],["Fly",_toggle_physical_flight],["Ride",func():mechanisms.advanced.ride()]]:
		_button(sandbox_toolbar,item[0],item[1])
	sandbox_state=Label.new();sandbox_toolbar.add_child(sandbox_state);sandbox_toolbar.hide()
	var stats := HBoxContainer.new(); info.add_child(stats)
	agent_label=Label.new(); agent_label.text="No active agent"; stats.add_child(agent_label)
	status=Label.new(); status.text="Starting native runtime…"; status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; status.size_flags_horizontal=Control.SIZE_EXPAND_FILL; stats.add_child(status)
	mobile_stats=Label.new();mobile_stats.text="Ready";mobile_stats.add_theme_font_size_override("font_size",14);mobile_stats.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;mobile_stats.hide();info.add_child(mobile_stats)
	mobile_top=_panel(root);mobile_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE);mobile_top.offset_bottom=62
	var touch_row:=HBoxContainer.new();touch_row.add_theme_constant_override("separation",8);mobile_top.add_child(touch_row)
	mobile_mode_button=_mobile_button(touch_row,"Mode: Playroom",_switch_mode)
	mobile_menu_button=_mobile_button(touch_row,"Menu",_toggle_dock)
	_mobile_button(touch_row,"Spawn +",func():_open_named("Spawn"))
	_mobile_button(touch_row,"View",_toggle_camera)
	var touch_gap:=Control.new();touch_gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL;touch_row.add_child(touch_gap)
	_mobile_button(touch_row,"Tools",func():_open_named("Player Sandbox" if player_mode else "Interact"))
	mobile_pause_button=_mobile_button(touch_row,"Ⅱ",func():running=not running)
	mobile_top.hide()
	restore_ui_button = _button(root,"Show UI",_toggle_clean_view)
	restore_ui_button.position=Vector2(8,8)
	restore_ui_button.hide()
	mobile_hud=MobileControls.new()
	root.add_child(mobile_hud)
	mobile_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mobile_hud.hide()
	rotation_pad=preload("res://scripts/rotation_pad.gd").new();root.add_child(rotation_pad);rotation_pad.freeze_requested.connect(_freeze_target.bind(true));rotation_pad.hide()
	gesture_wheel = GestureWheel.new()
	root.add_child(gesture_wheel)
	gesture_wheel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gesture_wheel.chosen.connect(_wheel_gesture)
	var quick:=_tab("Quick controls")
	_heading(quick,"TOOLS & SESSION")
	_button(quick,"Main menu",_open_main_menu)
	_button(quick,"Music",_open_named.bind("Music"))
	for name in ["Grab","Push","Shoot","Melee","Blast","Look","Place","Camera"]:_button(quick,name,_set_tool.bind(name))
	_button(quick,"Change mode",_switch_mode)
	_button(quick,"Step",func():running=false;single_step=true)
	_button(quick,"Reset selected",_reset_selected)
	_button(quick,"Remove selected",_remove_homer)
	_button(quick,"Next Homer",_next_homer)
	_button(quick,"Get up",_task.bind("rise"))
	_button(quick,"Stop reactions",_task.bind("stop"))
	_button(quick,"Freecam / follow",_toggle_camera)
	_button(quick,"Hide UI",_toggle_clean_view)
	_button(quick,"1× simulation speed",func():speed=1.0)
	_slider(quick,"Combat animation pace",0.8,3.5,combat_pace,func(v):combat_pace=v)
	var animation_tab:=_tab("Animator")
	animator.build(animation_tab,root)
	map_panel=_tab("Map maker")
	var skate_tab:=_tab("Skate 3")
	skate.build(skate_tab,root)
	var music_tab:=_tab("Music")
	var music_panel=preload("res://scripts/music_panel.gd").new()
	music_tab.add_child(music_panel);music_panel.setup()
	_build_mode_picker()
	drawn_ui=DrawnUI.new(self);drawn_ui.build(root)
	_open_named("Reactions")
	dock_visible=false
	root.resized.connect(_update_layout)
	_update_layout()

func _next_homer() -> void:
	if agents.is_empty():return
	var keys := agents.keys()
	selected = int(keys[(keys.find(selected)+1)%keys.size()])

func _reset_selected() -> void:
	if runtime == null or selected<0:return
	var p:Vector3 = runtime.center(selected)
	var role:String=agents[selected].get("role","Homer")
	var body:String=agents[selected].get("body","Average")
	var team:int=agents[selected].get("team",0)
	var custom:PackedFloat32Array=agents[selected].get("custom",PackedFloat32Array())
	var model:String=agents[selected].get("character_model","Homer")
	var previous_model:String=selected_model
	_remove_homer()
	select_character_model(model)
	if sandbox!=null:sandbox.spawn(role,Vector3(p.x,0,p.z),body,team,custom)
	else:_spawn_homer(Vector3(p.x,0,p.z))
	select_character_model(previous_model)

func _reaction_toggle(on:bool,index:int) -> void:
	if on: extra_flags |= 1<<index
	else: extra_flags &= ~(1<<index)
	if runtime != null:
		for id in agents: runtime.reaction_flags(id,_effective_reaction_flags())

func _launch_prop() -> void:
	if props.is_empty() or selected<0:return
	var p:RigidBody3D=props.back()
	if Construction.anchored(p):return
	var direction:Vector3=(runtime.center(selected)-p.global_position).normalized()
	p.linear_velocity=direction*7.0+Vector3.UP*0.5

var static_map_batches:Node3D
func _set_stage(which:String) -> void:
	if lan!=null and (lan.ready_for_clients or lan.world_ready):_set_status("Leave the LAN room before changing maps");return
	if impact_response!=null:impact_response.clear()
	if is_instance_valid(static_map_batches):static_map_batches.clear()
	_sdk_clear_animals();monsters.clear()
	if sandbox_meat!=null:sandbox_meat.clear()
	taxi_player_health=-1.0
	if player_motion!=null:player_motion.leave()
	if skate!=null:
		if skate.active:skate.leave()
		# Keep the old session until its geometry key can be compared on entry.
	if runtime!=null and not loading_animator_scene:
		if animator!=null:animator.before_map_change()
		if map_maker!=null:map_maker.before_map_change()
		_clear_props()
		for id in agents.keys():
			selected=id;_remove_homer()
		if sandbox!=null:sandbox.clear()
	elif map_maker!=null:map_maker.before_map_change()
	_cancel_click_walk()
	if fire_system!=null:fire_system.clear()
	_release_all_taxi_holds()
	if city!=null:city.clear();city=null
	actor_lod.clear();lod_next=0.0
	stage=which
	_set_floor_extent(PlayroomMaps.FLOOR_EXTENT if which in PlayroomMaps.NAMES else ExpandedPlayroom.EXTENT if which=="Room" else (400.0 if which==CityMap.NAME else (120.0 if which=="Construct Complex XL" else (200.0 if which.ends_with(" XL") else 100.0))))
	for n in scene_nodes:
		remove_child(n)
		n.queue_free()
	scene_nodes.clear();static_boxes.clear()
	if morpheme != null: morpheme.clear_props()
	var mat := _material(Color(0.72,0.74,0.78))
	if which in PlayroomMaps.NAMES:PlayroomMaps.new(self).build(which)
	match which:
		CityMap.NAME:
			city=CityMap.new(self);city.build()
		"Construct Complex XL":
			preload("res://scripts/construct_rebuilt.gd").new(self).build()
		"Canal Works XL":
			preload("res://scripts/construct_complex.gd").build(self,true)
		"Showcase plaza":
			_box_static(Vector3(0,1.6,-10),Vector3(18,3.2,0.5),mat,true)
			for x in [-12.0,12.0]:_box_static(Vector3(x,0.45,-2),Vector3(0.5,0.9,12),mat,true)
			for x in [-7.0,7.0]:_box_static(Vector3(x,0.65,-5),Vector3(3,1.3,3),mat,true)
		"Industrial yard":
			for side in [-1,1]:
				for i in range(5):_box_static(Vector3(side*9.0,1.4,-14+i*6),Vector3(4.5,2.8,4),mat,true)
			for i in range(6):_box_static(Vector3(-5+i*2,0.45,-17),Vector3(1.2,0.9,1.2),mat,true)
			_box_static(Vector3(0,2.0,-24),Vector3(24,4,0.5),mat,true)
		"Tower and stairs":
			for i in range(16):
				var h:float=0.30*(i+1)
				_box_static(Vector3(0,h*0.5,-3-i*0.55),Vector3(4,h,0.55),mat,true)
			_box_static(Vector3(0,2.4,-15.5),Vector3(12,4.8,8),mat,true)
			for x in [-5.8,5.8]:_box_static(Vector3(x,5.25,-15.5),Vector3(0.18,0.9,8),mat,true)
			_box_static(Vector3(0,5.25,-19.4),Vector3(12,0.9,0.18),mat,true)
			for x in [-8.0,8.0]:_box_static(Vector3(x,1.0,-7),Vector3(3,2,3),mat,true)
		"Large city block":
			for side in [-1,1]:
				_box_static(Vector3(side*6.5,0.14,0),Vector3(4,0.28,44),mat,true)
				for i in range(4):
					var h:float=4.0+2.0*(i%3)
					_box_static(Vector3(side*13.0,h/2,-16+i*10),Vector3(8,h,7),mat,true)
				for i in range(6):_box_static(Vector3(side*4.7,0.5,-20+i*7),Vector3(0.35,1,0.35),mat,true)
		"Training campus":
			for i in range(10):
				var h:float=0.45+0.17*(i%5)
				_box_static(Vector3(-10+i*2.2,h*0.5,-7),Vector3(1.5,h,1.5),mat,true)
			for side in [-1,1]:
				_box_static(Vector3(side*10.0,1.35,-17),Vector3(0.4,2.7,12),mat,true)
				_box_static(Vector3(side*5.0,0.85,-19),Vector3(5,0.3,4),mat,true)
				scene_nodes.back().rotation.x=0.32*side
			_box_static(Vector3(0,1.5,-23),Vector3(20,3,0.5),mat,true)
		"Metro district XL":
			for side in [-1,1]:
				for row in range(4):
					var z:float=-54.0+row*34.0
					_box_static(Vector3(side*10.0,0.15,z),Vector3(5,0.3,28),mat,true)
					for column in [0,1]:
						var h:float=6.0+float((row+column)%4)*3.0
						_box_static(Vector3(side*(25.0+column*30.0),h*0.5,z),Vector3(19,h,23),mat,true)
					_box_static(Vector3(side*8.0,0.7,z+11),Vector3(0.45,1.4,0.45),mat,true)
			for x in [-48.0,48.0]:_box_static(Vector3(x,0.3,68),Vector3(26,0.6,10),mat,true)
		"Freight terminal XL":
			for side in [-1,1]:
				for i in range(7):
					var z:float=-62.0+i*19.0
					_box_static(Vector3(side*24.0,1.45,z),Vector3(12,2.9,7),mat,true)
					if i%2==0:_box_static(Vector3(side*24.0,4.35,z),Vector3(12,2.9,7),mat,true)
				_box_static(Vector3(side*65.0,4.0,0),Vector3(18,8,110),mat,true)
			for i in range(15):
				var h:float=0.26*(i+1)
				_box_static(Vector3(0,h/2,-38.0-i*0.6),Vector3(8,h,0.6),mat,true)
			_box_static(Vector3(0,1.95,-58),Vector3(26,3.9,24),mat,true)
		"Adventure campus XL":
			for i in range(12):
				var h:float=0.4+0.23*float(i%6)
				_box_static(Vector3(-24.0+i*4.0,h*0.5,-15),Vector3(2.2,h,2.5),mat,true)
			for side in [-1,1]:
				for row in range(3):
					var z:float=-54.0+row*42.0
					_box_static(Vector3(side*44.0,0.875,z),Vector3(15,1.75,13),mat,true)
					for step_i in range(5):
						var h:float=0.35*(step_i+1)
						_box_static(Vector3(side*44.0,h*0.5,z+9.65-step_i*0.7),Vector3(5,h,0.7),mat,true)
			for x in [-12.0,12.0]:
				_box_static(Vector3(x,1.5,-50),Vector3(6,0.35,13),mat,true)
				scene_nodes.back().rotation.x=0.22
		"Room":
			ExpandedPlayroom.new(self).build()
		"Stairs":
			for i in range(8):
				var height:float=0.21*(i+1)
				_box_static(Vector3(0,height/2,-2.0-i*0.37),Vector3(3.0,height,0.37),mat,true)
		"Low wall": _box_static(Vector3(0,0.35,-2.5),Vector3(6,0.7,0.35),mat,true)
		"Railing":
			_box_static(Vector3(0,0.93,-2.5),Vector3(6,0.12,0.12),mat,true)
			for i in range(5):_box_static(Vector3(i*1.5-3,0.5,-2.5),Vector3(0.12,1,0.12),mat,true)
		"Street":
			_box_static(Vector3(-5,0.16,0),Vector3(3,0.32,20),mat,true)
			_box_static(Vector3(5,0.16,0),Vector3(3,0.32,20),mat,true)
		"Wall": _box_static(Vector3(0,1.3,-2.5),Vector3(6,2.6,0.35),mat,true)
		"Ledge": _box_static(Vector3(0,0.8,-3.2),Vector3(5,1.6,3),mat,true)
		"High ledge":
			_box_static(Vector3(0,2,-3.5),Vector3(5,4,3.0),mat,true)
			for i in range(12):
				var h:float=0.333*(i+1)
				_box_static(Vector3(3.4,h/2,0.7-i*0.35),Vector3(1.5,h,0.35),mat,true)
		"Obstacle course":
			for i in range(5): _box_static(Vector3((i%2)*1.5-0.75,0.2+i*0.12,-2.0-i*1.1),Vector3(1.1,0.4+i*0.24,0.8),mat,true)
		RadicalPark.NAME:
			RadicalPark.build(self)
		"Delirium Skate District":
			SkatePark.build(self)
		"Skate park geometry":
			_box_static(Vector3(0,0.65,-3.5),Vector3(3.2,0.25,3.6),mat,true)
			scene_nodes.back().rotation.x=0.32
			_box_static(Vector3(0,0.65,3.5),Vector3(3.2,0.25,3.6),mat,true)
			scene_nodes.back().rotation.x=-0.32
			_box_static(Vector3(2.7,0.28,0),Vector3(0.16,0.12,4),mat,true)
			for i in [-1,1]:_box_static(Vector3(2.7,0.14,i*1.7),Vector3(0.12,0.28,0.12),mat,true)
		"Sky towers XL":
			for x in [-32.0,32.0]:
				for level in range(5):
					var h:float=level*10.0+5.0
					for side in [-1,1]:_box_static(Vector3(x+side*7,h,-28),Vector3(2,10,16),mat,true)
					_box_static(Vector3(x,h+5,-28),Vector3(16,0.6,16),mat,true)
					if level<4:SkatePark._bank(self,x,-20,-36,h-5,h+5,5,mat)
			_box_static(Vector3(0,50,-28),Vector3(64,0.8,8),mat,true)
		"Mega ramps XL":
			for x in [-36.0,0.0,36.0]:
				SkatePark._bank(self,x,55,-28,0,22,18,mat)
				_box_static(Vector3(x,21.7,-40),Vector3(18,0.6,24),mat,true)
				SkatePark._bank(self,x,-52,-85,22,0,18,mat)
		"Ramp complex XL":
			for level in range(5):
				var h:float=level*6.0
				_box_static(Vector3(0,h-0.3,-36),Vector3(46,0.6,34),mat,true)
				if level<4:
					SkatePark._bank(self,-26 if level%2==0 else 26,-18,-54,h,h+6,6,mat)
			for x in [-22.0,22.0]:_box_static(Vector3(x,12,-36),Vector3(2,24,2),mat,true)
		"Ramp":
			_box_static(Vector3(0,0.65,-3.0),Vector3(3,0.25,4),mat,true)
			scene_nodes.back().rotation.x=0.29
	_refresh_showcase_floor()
	if runtime != null:
		_sync_static_mesh();_sync_boxes()
		if not loading_animator_scene:
			if player_mode:_adopt_player()
			elif session_mode!=4:_spawn_homer()
			if session_mode==3 and animator!=null:animator.enter()
			if session_mode==4 and skate!=null:
				if not skate.enter():
					_skate_failed(skate.last_message);return
				running=true
	if skate!=null:skate.request_prewarm()
	_set_status("Scene: "+("Playroom" if which=="Room" else which))

func _set_floor_extent(extent:float)->void:
	floor_extent=extent
	if not is_instance_valid(floor_visual):return
	var floor_body:StaticBody3D=floor_visual.get_parent()
	var shape:BoxShape3D=floor_body.get_child(0).shape
	shape.size=Vector3(extent,0.3,extent)
	var mesh:BoxMesh=floor_visual.mesh
	mesh.size=shape.size
	if showcase_floor!=null:showcase_floor.set_shader_parameter("map_scale",extent/100.0)

func _refresh_showcase_floor()->void:
	if not is_instance_valid(floor_visual) or showcase_floor==null:return
	var district:bool=stage==SkatePark.NAME
	# Exact Mobile floor materials: original center plus standard-material extensions.
	floor_visual.material_override=floor_material
	if stage=="Room" or stage in PlayroomMaps.NAMES:
		if playroom_floor==null:playroom_floor=ExpandedPlayroom.grid(Color("#e9e9e9"),Color("#d6d7d9"))
		playroom_floor.set_shader_parameter("surface_color",Color("#e9e9e9"))
		playroom_floor.set_shader_parameter("grid_color",Color("#d6d7d9"))
		playroom_floor.set_shader_parameter("studio_white",presentation_settings.is_soft_studio())
		floor_visual.material_override=playroom_floor
	floor_visual.visible=stage!="Construct Complex XL"
	floor_visual.position.y=0.0
	if stage==RadicalPark.NAME or stage==CityMap.NAME:
		floor_visual.material_override=_material(Color(.32,.36,.38) if stage==RadicalPark.NAME else Color(.47,.49,.43))
		# Offset only the visible base in the city, not native or Godot collision.
		if stage==CityMap.NAME:floor_visual.position.y=-.12
	if is_instance_valid(grid_visual):grid_visual.visible=show_grid and stage!="Room" and stage not in PlayroomMaps.NAMES and stage!=CityMap.NAME and stage!=RadicalPark.NAME and stage!="Construct Complex XL"
	for entry in static_boxes:
		var n:Node3D=entry["node"]
		if n.has_meta("skate_floor_extension"):
			var surface:MeshInstance3D=n.get_child(1)
			surface.material_override=floor_material
			surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Keep the existing map geometry and camera ranges independent of lighting preferences.
	if is_instance_valid(cam):cam.far=(160.0 if OS.has_feature("mobile") else 320.0) if floor_extent>100.0 else (180.0 if OS.has_feature("mobile") else (260.0 if district else 180.0))
	if presentation_settings!=null:
		presentation_settings.style_world(self)
		presentation_settings._refresh_spatial(self)
	if is_instance_valid(key_light):_refresh_shadow_mode()
	if not is_instance_valid(static_map_batches):
		static_map_batches=preload("res://scripts/static_map_batches.gd").new();add_child(static_map_batches)
	static_map_batches.rebuild(self)

func _initialize_frontend()->void:
	if not is_instance_valid(hud):return
	# All global preferences are applied to the same objects the live studio uses.
	presentation_settings.load_awareness(awareness_options)
	if skate!=null:skate.prepare_loading()
	frontend=MainMenu.new();add_child(frontend);frontend.setup(self,presentation_settings)
	phoria_addons.start_enabled(self)

func _open_main_menu()->void:
	if drawn_ui!=null and drawn_ui.menu_open:drawn_ui._close_menu()
	sandbox_drag_look=false
	if not is_instance_valid(frontend):return
	if frontend.busy:return
	if animator!=null and animator.recording:
		_set_status("Stop recording before returning to the main menu.");return
	if gesture_wheel!=null:gesture_wheel.close_wheel()
	if catalog!=null:catalog.cancel()
	_end_pointer();mouse_down=false;orbit_mouse=false;animator_mouse_stick=false;control_touches.clear();view_touches.clear();move_touch=-1;touch_stick=Vector2.ZERO;stick=Vector2.ZERO
	if mobile_hud!=null:mobile_hud.reset_controls()
	frontend.show_menu()

func _set_runtime_mode(mode:int)->void:
	if runtime==null or morpheme==null:return
	if awareness_controller!=null:
		for id in agents:awareness_controller.interrupt(id)
	for id in native_following.keys():_clear_native_follow(id)
	for id in native_pose_previous.keys():_release_native_authority(id)
	_restore_all_steps()
	support_stable.clear()
	morpheme_mode=mode
	_enable_morpheme(mode!=0)
	for id in agents:runtime.reaction_flags(id,_effective_reaction_flags())
	if morpheme_mode_picker!=null:morpheme_mode_picker.select(mode)
	_set_status(["Full Delirium","Delirium-led hybrid","Morpheme-led hybrid","Morpheme native-proxy authority"][morpheme_mode]+" | "+morpheme.status)

func _enable_morpheme(on:bool) -> void:
	if morpheme == null:return
	if on:
		var ok:bool=morpheme.start()
		native_assist_status.text=morpheme.status
		_set_status(morpheme.status)
		if not ok:
			native_assist_status.text="Requested mode inactive • "+morpheme.status+" • Delirium fallback. Retry below."
			return
	else:
		_restore_all_steps()
		for id in native_following.keys():_clear_native_follow(id)
		morpheme.stop(); native_assist_status.text="Advisor off • Delirium only"

func _clear_native_follow(id:int)->void:
	if native_following.has(id) or native_walk_aim.has(id):
		native_walk_aim.erase(id)
		if agents.has(id):runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0)
		native_following.erase(id)
func _hazard_tick(dt:float)->void:
	if _delirium_awareness_active():return
	hazard_time+=dt
	advisor_ticks+=1
	var due:bool=hazard_time>=0.10
	if due:hazard_time=0.0
	var native_live:bool=morpheme!=null and morpheme.enabled and morpheme_mode!=0
	if native_live:
		if due or morpheme.slots.is_empty():
			var blocked:Dictionary={}
			for id in agents:blocked[id]=(player_motion!=null and player_motion.holds_physical_pose(id)) or (sandbox!=null and sandbox.brain.fatal_motion.has(id)) or _skate_owns(id) or (injuries!=null and injuries.owns(id)) or (sandbox!=null and (sandbox.brain.actions.has(id) or sandbox.brain.manual_active.has(id) or sandbox.brain.player_aiming.has(id) or sandbox.brain.emotions.owns(id) or sandbox.player_tools.owns(id))) or (fire_system!=null and fire_system.active(id)) or gta_task_holds.has(id) or taxi_holds.has(id) or freefall_actors.has(id) or recovery.frozen.has(id) or recovery.shot_locked(id) or runtime.is_dead(id)
			morpheme.gaze_enabled=morpheme_gaze
			morpheme.recovery_enabled=native_recovery_assist
			var ids:Array=agents.keys()
			if ids.has(selected):ids.erase(selected);ids.push_front(selected)
			morpheme.prepare(ids,drag_id,props,static_boxes,blocked,native_move_inputs)
		morpheme.advance(agents.keys(),morpheme_mode==3 or advisor_ticks%3==0)
		if morpheme_mode==3:
			for id in agents:
				if player_motion!=null and player_motion.holds_physical_pose(id):continue
				if _skate_owns(id) or (injuries!=null and injuries.owns(id)) or (sandbox!=null and sandbox.brain.fatal_motion.has(id)):continue
				if sandbox!=null and (sandbox.brain.actions.has(id) or sandbox.brain.manual_active.has(id) or sandbox.brain.player_aiming.has(id) or sandbox.brain.emotions.owns(id) or sandbox.player_tools.owns(id)):
					if _native_owns(id):_release_native_authority(id)
					continue
				if fire_system!=null and fire_system.active(id):continue
				if _native_owns(id) and (recovery.shot_locked(id) or recovery.frozen.has(id) or recovery.active(id) or recovery.action_states.has(id) or drag_id==id or runtime.is_dead(id)):
					_release_native_authority(id)
				if agents[id].get("native_fitted",false):
					if _native_owns(id):_release_native_authority(id)
					continue
				var frame:PackedFloat32Array=morpheme.native_targets.get(id,PackedFloat32Array())
				if frame.size()!=rig.size()*7:
					if _native_owns(id):_release_native_authority(id)
					continue
				if not _native_owns(id):
					if gta_task_holds.has(id) or taxi_holds.has(id) or freefall_actors.has(id) or Time.get_ticks_msec()<int(native_release_until.get(id,0)) or recovery.active(id) or recovery.action_states.has(id) or recovery.frozen.has(id) or recovery.shot_locked(id) or drag_id==id or runtime.is_dead(id) or (runtime.task_running(id) and not runtime.is_balancing(id)):continue
					_clear_native_follow(id);_restore_step(id)
					morpheme.authority[id]=true
					runtime.animated(id,1)
				var prev:PackedFloat32Array=native_pose_previous[id] if native_pose_previous.has(id) else runtime.part_frames(id)
				if recovery._apply(id,frame,prev,1.0/60.0):native_pose_previous[id]=frame
				else:_release_native_authority(id)
		if not due:return
		for id in agents:
			if player_motion!=null and player_motion.holds_physical_pose(id):continue
			if sandbox!=null and (sandbox.brain.actions.has(id) or sandbox.brain.manual_active.has(id) or sandbox.brain.player_aiming.has(id) or sandbox.brain.emotions.owns(id) or sandbox.player_tools.owns(id)):continue
			if _native_owns(id):
				morpheme.sample(id)
				if id==selected:native_assist_status.text="Native Morpheme proxy owns Homer • "+morpheme.status
				continue
			if gta_task_holds.has(id) or taxi_holds.has(id) or (fire_system!=null and fire_system.active(id)):continue
			if agents[id].get("native_fitted",false):continue
			var audit:PackedFloat32Array=morpheme.sample(id)
			if id==selected:native_assist_status.text=morpheme.status
			if native_walk_aim.has(id):
				_restore_step(id);continue
			if audit.size()!=16 or freefall_actors.has(id) or recovery.frozen.has(id) or recovery.shot_locked(id) or runtime.is_dead(id) or drag_id==id:
				_clear_native_follow(id);_restore_step(id);support_stable.erase(id);continue
			var flags:int=int(audit[7])
			var supported:bool=audit[0]>=1
			var threat:bool=native_hazard_assist and auto_hazard and (flags&31)!=0
			var body:PackedFloat32Array=runtime.part_frames(id)
			var body_up:float=(recovery._p(body,12)-recovery._p(body,0)).normalized().z if body.size()==rig.size()*7 else 0.0
			var upright:bool=supported and audit[2]>0.77 and body_up>0.77 and runtime.velocity(id).length()<0.85 and (runtime.contact(id,3) or runtime.contact(id,6))
			var busy:bool=recovery.active(id) or recovery.action_states.has(id)
			if native_recovery_assist and not busy and upright and not runtime.is_balancing(id):
				support_stable[id]=float(support_stable.get(id,0.0))+0.10
				if float(support_stable[id])>=0.30 and (morpheme.release_pending.has(id) or not runtime.task_running(id)):
					var reattached:bool=recovery._fresh(id,body,PackedFloat32Array(),0.0) if morpheme.release_pending.has(id) else runtime.task(id,"balance")>=0
					if reattached:
						morpheme.release_pending.erase(id);support_stable.erase(id);_set_status("Morpheme support confirmed: Delirium balance reattached")
			else:support_stable.erase(id)
			if morpheme.release_pending.has(id) and Time.get_ticks_msec()>int(morpheme.release_pending[id]):morpheme.release_pending.erase(id)
			# Native hazard output can initiate real Delirium reactions; don't merely copy a pose.
			if threat and not recovery.rising(id) and (not runtime.task_running(id) or runtime.is_balancing(id)):
				var now:float=Time.get_ticks_msec()/1000.0
				if now>=float(hazard_cooldowns.get(id,0.0)):
					if (flags&3)!=0 and hazard_brace and morpheme.gaze_active.get(id,false):
						if recovery.active(id):recovery.cancel(id)
						if recovery.action_states.has(id):recovery.interrupt_action(id)
						runtime.task(id,"brace");hazard_cooldowns[id]=now+0.65
						recovery.native_reaction_hold[id]=0.35
					elif (flags&16)!=0 and morpheme.gaze_active.get(id,false) and not busy:
						runtime.look_at(id,morpheme.gaze_points.get(id,runtime.center(id)))
			if recovery.active(id) or recovery.action_states.has(id):
				_clear_native_follow(id);_restore_step(id);continue
			var pose:PackedFloat32Array=morpheme.target_for(id)
			var balancing:bool=runtime.is_balancing(id)
			var task_active:bool=runtime.task_running(id) and not balancing
			var u:float=0.0;var l:float=0.0;var g:float=0.0
			var pressure:float=clampf(maxf(0.0,-audit[1])*4.0+runtime.velocity(id).length()*0.12,0.0,1.0)
			if native_balance_assist and balancing:
				l=lerpf(morpheme_leg_weight*0.35,morpheme_leg_weight,pressure) if morpheme_mode==1 else lerpf(0.55,0.92,pressure)
				# Preserve Delirium arm windmilling in both hybrids.
				u=0.0
				_adaptive_steps(id)
			else:_restore_step(id)
			if threat and not task_active and not balancing:u=morpheme_weight if morpheme_mode==1 else 0.80
			if morpheme_gaze and morpheme.gaze_active.get(id,false) and not task_active:g=morpheme_weight*0.65
			if morpheme_mode==3:u=0.0;l=0.0;g=0.0
			if task_active:u=0.0;l=0.0;g=0.0
			if pose.size()==rig.size()*7 and (u>0.0 or l>0.0 or g>0.0):
				var result:int=runtime.follow_mask(id,pose,u,l,g)
				if result>=0:native_following[id]=true
				else:
					runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0);native_following.erase(id)
					if id==selected:native_assist_status.text="Native follow rejected: "+str(runtime.last_error())
			else:_clear_native_follow(id)
		if native_hazard_only:return
	elif not due:return
	# Explicit optional old Delirium avoidance; never silently replace Morpheme.
	for id in agents:
		if player_motion!=null and player_motion.holds_physical_pose(id):continue
		if (fire_system!=null and fire_system.active(id)) or taxi_holds.has(id) or _native_owns(id) or freefall_actors.has(id) or recovery.frozen.has(id) or recovery.shot_locked(id) or recovery.active(id) or drag_id==id:continue
		if not auto_hazard or (native_live and float(hazard_cooldowns.get(id,0.0))>Time.get_ticks_msec()/1000.0):continue
		var center:Vector3=runtime.center(id)
		var now:float=Time.get_ticks_msec()/1000.0
		if now<float(hazard_cooldowns.get(id,0.0)):continue
		for prop in props:
			if not is_instance_valid(prop):continue
			var v:Vector3=prop.linear_velocity-runtime.velocity(id)
			if v.length_squared()<0.8:continue
			var diff:Vector3=center-prop.global_position
			var t:float=diff.dot(v)/v.length_squared()
			if t<0 or t>0.7 or (diff-v*t).length()>0.8:continue
			hazard_cooldowns[id]=now+0.65
			if hazard_dodge:runtime.hazard(id,prop.global_position,prop.linear_velocity,1)
			elif hazard_brace:runtime.look_at(id,prop.global_position)
			elif hazard_look:runtime.look_at(id,prop.global_position)
			break

func _choose_message(index:int) -> void:
	if runtime == null: return
	var id := message_picker.get_item_id(index)
	message_line.text = str(runtime.behavior_name(id))+" start=true"
	parameter_picker.clear()
	for p in range(runtime.parameter_count(id)):
		parameter_picker.add_item(str(runtime.parameter_name(id,p))+(" [unused]" if runtime.parameter_used(id,p)==0 else ""),p)
	if parameter_picker.item_count > 0:
		parameter_picker.select(0)
		_choose_parameter(0)
	else:
		help_label.text = "No parameters"

func _choose_parameter(index:int) -> void:
	if runtime == null or message_picker.selected < 0: return
	var m := message_picker.get_selected_id()
	var p := parameter_picker.get_item_id(index)
	help_label.text = str(runtime.parameter_doc(m,p))+ (" • Not implemented by this SDK" if runtime.parameter_used(m,p)==0 else "")
	if param_current != null and selected >= 0:
		var vals: PackedFloat32Array = runtime.parameter_value(selected,str(runtime.behavior_name(m)),str(runtime.parameter_name(m,p)))
		var defaults:PackedFloat32Array=runtime.parameter_default(m,p)
		var string_value:String="" if not vals.is_empty() else str(runtime.parameter_string(selected,str(runtime.behavior_name(m)),str(runtime.parameter_name(m,p))))
		param_current.text = ("Live: "+str(vals) if not vals.is_empty() else "Live text: "+string_value if not string_value.is_empty() else "No readable value")+"\nDefault: "+str(defaults)
		param_value_edit.text=string_value
		if not vals.is_empty():
			var parts: PackedStringArray = []
			for value in vals: parts.append(str(value))
			param_value_edit.text = ",".join(parts)
	message_line.placeholder_text = str(runtime.behavior_name(m))+" "+str(runtime.parameter_name(m,p))+"=value"

func _send_message() -> void:
	if runtime == null or selected < 0:return
	_gta_task_cancel(selected)
	_release_taxi_hold(selected)
	_release_native_authority(selected)
	if recovery != null: recovery.cancel(selected)
	var r: int = runtime.message(selected,message_line.text)
	_set_status("Native message sent" if r >= 0 else "Native error: "+str(runtime.last_error()))

func _adaptive_steps(id:int)->void:
	var v:Vector3=runtime.velocity(id)
	var audit:PackedFloat32Array=morpheme.sample(id)
	if audit.size()!=16:return
	var struggling:bool=audit[0]>0 and audit[1] < -0.11 and Vector2(v.x,v.z).length()>0.45 and runtime.is_balancing(id)
	if struggling and not step_assist_base.has(id):
		var old:PackedFloat32Array=runtime.parameter_value(id,"configureBalance","stepClampScale")
		if old.size()==1 and is_finite(old[0]) and old[0]>0.0:
			var value:float=old[0]*1.15
			if runtime.message(id,"configureBalance stepClampScale=%.4f"%value)>=0:step_assist_base[id]=old[0]
	elif not struggling and step_assist_base.has(id) and (audit[1] > -0.04 or not runtime.is_balancing(id)):
		_restore_step(id)

func _restore_step(id:int)->void:
	if step_assist_base.has(id):
		runtime.message(id,"configureBalance stepClampScale=%.4f"%float(step_assist_base[id]))
		step_assist_base.erase(id)

func _restore_all_steps()->void:
	for id in step_assist_base.keys():_restore_step(id)


func _number_profile_status() -> String:
	if original_numbers:
		return "SDK-verified executable constants"
	match number_profile:
		"gta1040-expanded": return "1.0.4.0: 104 local matches; 602 not semantically mapped"
		"gta1040-candidates": return "EXPERIMENTAL: 7 differing local candidates; unverified"
		"gta1040": return "1.0.4.0 previous partial constants (98 locally matched)"
		"experimental": return "Experimental PC relocation (2 tentative changes)"
		"matched": return "Matched PC data (98 matching slots, defaults otherwise)"
		_: return "Embedded Arena stand-in constants (0.9.3 migration)"

func _save_number_profile(profile: String) -> void:
	var f := FileAccess.open("user://number-profile-073.txt", FileAccess.WRITE)
	if f == null:
		_set_status("Unable to save numerical profile")
		return
	f.store_string(profile)
	f.close()
	_set_status("Next launch: " + profile + ". Fully stop the running project before restarting.")

func _character_profile_status() -> String:
	match character_profile:
		"gta1040": return "GTA IV 1.0.4.0 reconstructed physical reference"
		"mixed": return "Legacy mixed GTA IV character"
		_: return "Original No-Game character"

func _save_character_profile(profile: String) -> void:
	var f := FileAccess.open("user://character-profile-072.txt", FileAccess.WRITE)
	if f == null:
		_set_status("Unable to save character profile")
		return
	f.store_string(profile)
	f.close()
	_set_status("Next launch: " + profile + ". Fully stop the project before restarting.")

func _switch_mode()->void:
	# Every visible Mode control opens the same explicit chooser.
	_refresh_mode_picker()
	_open_named("Gamemodes")

func _build_mode_picker()->void:
	var tab:=_tab("Gamemodes")
	_heading(tab,"CHOOSE GAMEMODE")
	mode_picker_status=_info(tab,"Select a mode. Your scene and other Homers are preserved.")
	var descriptions:Array[String]=["Original Delirium physics playroom", "GTA IV animated player and combat", "Native physical player", "Animation editor and timeline", "Native Skate 3 skating, off-board movement and Hall of Meat", "ALS player locomotion, parkour, fists, physgun and gun"]
	for i in range(SESSION_NAMES.size()):
		if i==1:continue
		var b:=_button(tab,SESSION_NAMES[i],_set_session.bind(i))
		b.custom_minimum_size.y=48
		b.toggle_mode=true
		b.set_meta("experimental_mode_title",true)
		mode_choices[i]=b
		_info(tab,descriptions[i]).set_meta("experimental_mode_description",true)
	_button(tab,"Skate 3 settings / status",_open_named.bind("Skate 3"))
	_refresh_mode_picker()

func _refresh_mode_picker()->void:
	for i in mode_choices:
		var b:Button=mode_choices[i]
		b.set_pressed_no_signal(i==session_mode)
		b.text=SESSION_NAMES[i]+("  •  Current" if i==session_mode else "")
	if mode_button!=null:mode_button.text="Mode: "+SESSION_NAMES[session_mode]
	if mobile_mode_button!=null:mobile_mode_button.text="Mode: "+SESSION_NAMES[session_mode]
	if mode_title!=null:mode_title.text="/ "+SESSION_NAMES[session_mode]

func _mode_notice(message:String)->void:
	if is_instance_valid(mode_picker_status):mode_picker_status.text=message
	_set_status(message)

func _skate_failed(message:String)->void:
	if lan!=null and lan.skate_room:lan.stop(false)
	if session_mode==4:_set_session(0)
	if skate!=null:skate.invalidate_session()
	_open_named("Gamemodes")
	_mode_notice(message)
	if skate!=null:skate._label(message)


func _adopt_player()->void:
	if taxi_drive:return
	if agents.has(sandbox.hero):
		selected=sandbox.hero;return
	var at:Vector3=_default_spawn_position()
	for id in agents:
		if runtime.center(id).distance_to(at)<1.8:at.x+=1.8
	var id:int=sandbox.spawn("Hero" if session_mode==5 else "Controlled Homer",at)
	if id>=0:
		selected=id;agents[id]["player_owned"]=true

func _set_session(next:int)->void:
	if lan!=null and (lan.ready_for_clients or lan.world_ready) and next!=lan.room_mode:
		_set_status("Leave the LAN room before changing modes");return
	if sandbox_meat!=null and next!=5:sandbox_meat.clear()
	if gesture_wheel != null: gesture_wheel.close_wheel()
	if is_instance_valid(mobile_hud) and mobile_hud.editing:mobile_hud.cancel_editor()
	if next==1:next=5 # migrate retired mode ID without renumbering saves
	if next<0 or next>=SESSION_NAMES.size():return
	if runtime==null or sandbox==null:
		_mode_notice("Native Delirium runtime is not initialized. Check the Android ARM64 library and startup log.");return
	if next==session_mode and (next!=4 or (skate!=null and skate.active)):
		dock_visible=false;_update_layout();return
	if next==5 and (player_motion==null or not player_motion.ready()):
		_mode_notice("Sandbox Player action clips are unavailable. Check assets/offboard in the project.");return
	if next==4 and (skate==null or not skate.can_enter()):
		_open_named("Gamemodes")
		_mode_notice("Selected Skate backend unavailable: "+str(runtime.last_error()))
		return
	_cancel_click_walk()
	if catalog!=null:catalog.cancel()
	_end_pointer()
	mouse_down=false;orbit_mouse=false;animator_mouse_stick=false;sandbox_drag_look=false
	view_touches.clear();control_touches.clear();touch_stick=Vector2.ZERO;move_touch=-1
	if mobile_hud!=null:mobile_hud.reset_controls()
	sandbox.brain.reset_manual()
	sandbox.player_tools.reset()
	if session_mode==5 and player_motion!=null:player_motion.leave()
	if session_mode==4 and skate!=null and skate.active:skate.leave()
	if map_maker!=null:map_maker.release_pins()
	if session_mode==3:
		animator.leave()
		if drawer_tabs.current_tab==tab_index.get("Animator",-1):dock_visible=false
	if taxi_drive:_toggle_taxi_drive()
	if agents.has(sandbox.hero):
		selected=sandbox.hero;_remove_homer()
	if drawn_ui!=null and drawn_ui.menu_open:drawn_ui._close_menu()
	session_mode=next;player_mode=next in [2,5]
	if skate!=null:
		if next==5:
			if skate.warm_pending or not skate.warm_stage.is_empty():skate.invalidate_session()
			skate.preload_status="Suspended in ALS Player Sandbox"
		elif next!=4 and skate.keep_warm:
			skate.prewarm_assets();skate.request_prewarm()
	infinite_health=not player_mode
	stick=Vector2.ZERO
	_refresh_mode_picker()
	if next==4:
		if taxi_drive:
			taxi_drive=false;taxi_handbrake=false
			if is_instance_valid(taxi):taxi.park()
		_set_tool("Grab")
		if not skate.enter():
			_skate_failed(skate.last_message);return
		running=true;single_step=false
		dock_visible=false
		_mode_notice("Skate 3: loading native engine…")
	elif next==3:
		_set_tool("Grab");animator.enter();dock_visible=false
	elif player_mode:
		free_move=false;follow=true
		_adopt_player()
		if not agents.has(sandbox.hero):
			player_mode=false;session_mode=0;_refresh_mode_picker();_mode_notice("No free player slot");return
		_set_tool("Grab")
		if next in [2,5]:_sandbox_tool("Hero melee")
	else:
		_set_tool("Grab")
	if next!=3 and next!=4 and drawer_tabs.current_tab==tab_index.get("Gamemodes",-1):dock_visible=false
	_update_layout()
	if next!=4:_mode_notice(SESSION_NAMES[next]+": scene preserved")

func _toggle_skate()->void:
	_set_session(0 if session_mode==4 else 4)

func _toggle_animator()->void:
	_set_session(0 if session_mode==3 else 3)

func _sandbox_spawn(role:String)->void:
	if not player_mode:_set_session(5)
	if player_mode and sandbox!=null:sandbox.spawn(role,picked_floor if has_floor_point else Vector3.INF)
func _sandbox_tool(which:String)->void:
	if which=="Shoot":which="Hero shoot"
	if not player_mode:_set_session(5)
	if sandbox!=null:
		if which!="Hero melee" and sandbox.fighter_loadout not in ["Fighter","Sheriff"] and sandbox._alive(sandbox.hero):
			sandbox.brain.finish(sandbox.hero);sandbox.drop_held_weapons(sandbox.hero);sandbox.fighter_loadout="Fighter"
		sandbox.brain.reset_manual()
		sandbox.equipped={"Grab":"Physgun","Hero melee":"Fists","Hero shoot":"Gun","Complex Mechanisms":"Toolgun"}.get(which,which)
	_set_tool(which)
func _cycle_sandbox_weapon()->void:
	if not is_instance_valid(sandbox_weapon_picker) or sandbox_weapon_picker.item_count<=0:return
	var index:int=posmod(sandbox_weapon_picker.selected+1,sandbox_weapon_picker.item_count)
	sandbox_weapon_picker.select(index);sandbox_weapon_picker.item_selected.emit(index)
func _player_attack()->void:
	if sandbox!=null and sandbox.brain.cortex.active():return
	if player_mode and sandbox!=null:
		if sandbox.equipped=="Toolgun":_begin_pointer(sandbox.player_tools.center_screen())
		else:sandbox.player_attack(sandbox.equipped=="Gun")
func _freeze_target(on:bool)->void:
	if sandbox!=null:sandbox.freeze_target(on)
func _rotate_target()->void:
	if sandbox!=null:sandbox.rotate_target(Vector3.UP,PI/12.0)
func _phys_distance(delta:float)->void:
	drag_depth=clampf(drag_depth+delta,0.8,24.0)
	if cam!=null and _holding():_refresh_grab_target()
func _undo_spawn()->void:
	if lan!=null and lan.is_client():lan.request_undo();return
	if sandbox!=null:sandbox.undo()
func _sprint_toggle()->void:
	if player_mode and sandbox!=null:sandbox.sprint=not sandbox.sprint
func _toggle_physical_flight()->void:
	if session_mode==2:
		revamp_tools.flying=not revamp_tools.flying;revamp_tools.anchor_id=-1;revamp_tools.jump_time=0.0
	elif session_mode==5:player_motion.toggle_flight()
func _hero_jump()->void:
	if session_mode==2 and revamp_tools.flying:return
	if session_mode==5 and player_motion!=null:
		player_motion.request_jump();return
	if player_mode and sandbox!=null and agents.has(sandbox.hero) and not recovery.shot_locked(sandbox.hero):
		_release_native_authority(sandbox.hero);recovery.interrupt_action(sandbox.hero);recovery.cancel(sandbox.hero);runtime.task(sandbox.hero,"jump")
func _build_sandbox_tab()->void:
	var tab:=_tab("Player Sandbox")
	_heading(tab,"PLAYER SANDBOX")
	_info(tab,"Choose the movement authority independently. Switching modes preserves the current scene.")
	_button(tab,"Choose gamemode",_switch_mode)
	for i in range(SESSION_NAMES.size()):
		if i!=1:_button(tab,SESSION_NAMES[i],_set_session.bind(i))
	_button(tab,"Open drag-and-drop catalog",_open_named.bind("Spawn"))
	_button(tab,"Respawn player",func():
		if player_mode and sandbox!=null and not taxi_drive:
			if agents.has(sandbox.hero):selected=sandbox.hero;_remove_homer()
			_adopt_player())
	_check(tab,"Autonomous AI",true,func(on):
		if sandbox!=null:sandbox.ai_enabled=on)
	_check(tab,"Social interactions",true,func(on):
		if sandbox!=null:sandbox.brain.social=on)
	_check(tab,"Fear / fleeing",true,func(on):
		if sandbox!=null:sandbox.brain.fear_enabled=on)
	_check(tab,"Dynamic threat responses",true,func(on):
		if sandbox!=null:sandbox.brain.threats.enabled=on)
	_check(tab,"Hear gunfire",true,func(on):
		if sandbox!=null:sandbox.brain.threats.hearing=on)
	_check(tab,"Surrender and pleading",true,func(on):
		if sandbox!=null:sandbox.brain.threats.surrender=on)
	_check(tab,"Expanded emotional gestures",true,func(on):
		if sandbox!=null:sandbox.brain.threats.reactions=on)
	_check(tab,"AI weapon pickups",true,func(on):
		if sandbox!=null:sandbox.brain.gun_pickup=on)
	_slider(tab,"Team aggression",0,1,0.65,func(v):
		if sandbox!=null:sandbox.brain.aggression=v)
	_check(tab,"Use optional walk.net network",false,func(on):
		if sandbox!=null:sandbox.brain.use_learned=on)
	_slider(tab,"Shared physical walk pace",0.35,1.0,1.0,func(v):
		if sandbox!=null:sandbox.brain.walk_pace=v)
	_check(tab,"Emotional memories",true,func(on):
		if sandbox!=null:sandbox.brain.emotional_memory=on)
	_button(tab,"Inspect selected Homer's memories",func():
		if sandbox!=null and agents.has(selected):
			var dialog:=AcceptDialog.new();dialog.title="Homer memories";dialog.dialog_text=sandbox.brain.memory_summary(selected)
			add_child(dialog);dialog.confirmed.connect(dialog.queue_free);dialog.canceled.connect(dialog.queue_free);dialog.popup_centered())
	_slider(tab,"Combat animation pace",0.8,3.5,combat_pace,func(v):combat_pace=v)
	_button(tab,"Inspect selected combat learning",func():
		if sandbox!=null and agents.has(selected):_set_status(sandbox.brain.combat_summary(selected)))
	var net_path:=LineEdit.new();net_path.placeholder_text="Path to compatible walk.net";tab.add_child(net_path)
	_button(tab,"Load walk network",func():
		if sandbox!=null:sandbox.brain.set_network(net_path.text.strip_edges()))
	_check(tab,"Squeaky Homer voices",true,func(on):
		if sandbox!=null:sandbox.brain.voice.enabled=on)
	_slider(tab,"Voice volume (dB)",-30,0,-12,func(v):
		if sandbox!=null:sandbox.brain.voice.volume=v)
	_check(tab,"Witness personalities",true,func(on):
		if sandbox!=null:sandbox.brain.witness_reactions=on)
	_check(tab,"Bandit witness conflicts",true,func(on):
		if sandbox!=null:sandbox.brain.bandit_threats=on)
	_heading(tab,"LIVING NPCS")
	_button(tab,"Inspect / edit Smart NPC",_living_personality_editor)
	_button(tab,"Incident board",func():
		if sandbox==null:return
		var lines:=PackedStringArray()
		for e in sandbox.brain.living.incidents:lines.append("Report %d · Level %d · %s · %d officers"%[e.id,e.severity,"Closed" if e.closed else "Open",e.assigned.size()])
		var dialog:=AcceptDialog.new();dialog.title="Living NPC incident board";dialog.dialog_text="No reported incidents" if lines.is_empty() else "\n".join(lines);add_child(dialog);dialog.confirmed.connect(dialog.queue_free);dialog.canceled.connect(dialog.queue_free);dialog.popup_centered())
	_heading(tab,"TEST SELECTED AI")
	_button(tab,"Preview gunshot hearing",_test_brain_action.bind("Gunshot hearing preview"))
	for reaction in ["Startled","Hands up","Scared trembling","Plead","Give up","Relief","Reassure","Apologize","Shrug","Celebrate","Wipe tears","Call for help","Disbelief","Encourage","Worried","Exhausted"]:_button(tab,reaction,_test_brain_action.bind(reaction))
	_button(tab,"Preview witness injury reaction",_test_brain_action.bind("Witness preview"))
	_button(tab,"Native gun threat",_test_brain_action.bind("Threaten"))
	_button(tab,"Native physical gun aim",_test_brain_action.bind("Gun aim"))
	for action in ["Wave","Gesture","Sad","Fear curl","Handhold","Hug","Fist bump","Box guard","Punch","Slap","Boxing","Tackle","Grapple","Arrest","Dive","Flip attempt","Hands head","Hand mouth","Hands mouth","Cross arms","Nod","Shake head","Suplex","Grapple hold"]:_button(tab,action,_test_brain_action.bind(action))
	_info(tab,"Physical fallback is native stick-controlled stepping. A compatible user://walk.net is needed for learned gait. No trained network is bundled.")
	_heading(tab,"PHYSGUN")
	var tools_grid:=GridContainer.new();tools_grid.columns=2;tab.add_child(tools_grid)
	_button(tools_grid,"Grab / move",_sandbox_tool.bind("Grab"))
	_button(tools_grid,"Native tackle",func():
		if sandbox!=null:sandbox.tackle_target())
	_button(tools_grid,"Freeze",_freeze_target.bind(true))
	_button(tools_grid,"Unfreeze",_freeze_target.bind(false))
	for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
		_button(tools_grid,"Rotate %s" % str(axis),func():
			if sandbox!=null:sandbox.rotate_target(axis,PI/12))
	_button(tools_grid,"Closer",_phys_distance.bind(-0.5));_button(tools_grid,"Farther",_phys_distance.bind(0.5))
	_button(tools_grid,"Undo spawn",_undo_spawn)
	_button(tools_grid,"Throw held",func():
		if sandbox!=null:sandbox.throw_held())
	_button(tools_grid,"Unfreeze all",func():
		if sandbox!=null:sandbox.unfreeze_all())
	_button(tools_grid,"Remove selected",_remove_homer)
	_heading(tab,"VEHICLES")
	_button(tab,"Drive / exit taxi (K)",_toggle_taxi_drive)
	_button(tab,"Grab / release taxi (V)",_toggle_taxi_hold)
	_button(tab,"Taxi grab test",_taxi_grab_test)
	_heading(tab,"MOBILE CONTROLS")
	_button(tab,"Edit Sandbox touch layout",_open_sandbox_touch_editor)
	_button(tab,"Weapon wheel",_open_weapon_wheel)
	_check(tab,"On-screen joystick and action buttons",true,func(on):
		mobile_controls_enabled=on;_update_layout())
	_slider(tab,"Touch button size (%)",1.0,100.0,float(presentation_settings.values.touch_size),func(v):
		presentation_settings.values.touch_size=v;presentation_settings.save()
		if mobile_hud!=null:mobile_hud.button_size=v/50.0;mobile_hud.configure(player_mode)
		_update_layout(),1.0)
	_slider(tab,"Touch button opacity",0.35,1.0,0.72,func(v):
		if mobile_hud!=null:mobile_hud.opacity=v;mobile_hud.queue_redraw())
	_check(tab,"Left-handed controls",false,func(on):
		if mobile_hud!=null:mobile_hud.left_handed=on;mobile_hud.configure(player_mode))
	_info(tab,"Drag empty view to orbit. Hold a prop or Homer with one finger and orbit with another. Tap to use tools while a second thumb moves the camera. Pinch with two moving free fingers to zoom. Joystick stays independent.")
	_heading(tab,"PHYSICAL COMBAT")
	_info(tab,"Physical Homer + fists: swipe the large fist pad in four directions. Faster swipes give faster, stronger game strikes. Return to center or change direction to enter combos. Down → Up → Right queues a native tackle. Drag L/R hand pads independently to reach and grip nearby surfaces, props or other Homers. Keep the pads held to retain a grip; raise the stick to pull upward. Crouch toggles leg flexion. Shield holds a physical guard. The white bar is stamina.")
	_button(tab,"Inspect stamina",func():
		if sandbox!=null and agents.has(selected):_set_status("Stamina: %.0f / 100"%sandbox.brain.energy(selected)))
	_heading(tab,"COMPLEX MECHANISMS")
	_button(tab,"Open mechanisms / wiring / AI editor",_open_named.bind("Complex Mechanisms"))
	_button(tab,"Equip toolgun",_sandbox_tool.bind("Complex Mechanisms"))
	_heading(tab,"SITUATIONAL AI")
	_check(tab,"Learn from machinery and social encounters",true,func(on):
		if sandbox!=null:sandbox.brain.situational_learning=on)
	_button(tab,"Inspect learned machine experience",func():
		if sandbox!=null and sandbox.brains.has(selected):_set_status(sandbox.brain.situations.summary(selected)))
	_heading(tab,"HERO COMBAT")
	_button(tab,"Equip fists",_select_wheel_weapon.bind("Fists"))
	_button(tab,"Attack",_player_attack)
	for action in ["Box guard","Suplex","Grapple hold","Arrest"]:_button(tab,action,_player_special.bind(action))

	_button(tab,"Jump",_hero_jump)
	_button(tab,"Ride / exit seat",func():mechanisms.advanced.ride())
	_button(tab,"Native ragdoll (N)",func():
		if session_mode==5:player_motion.request_physical(false))
	_button(tab,"Active Euphoria ragdoll (R)",func():
		if session_mode==5:player_motion.request_active_physical())
	_button(tab,"Native dive (V)",func():
		if session_mode==5:player_motion.request_physical(true))
	_button(tab,"Offboard ready pose",func():
		if session_mode==5:player_motion.request_ready())
	_button(tab,"Offboard climb / pull up (O)",func():
		if session_mode==5:player_motion.request_climb())
	_button(tab,"Offboard release ledge (X)",func():
		if session_mode==5:player_motion.request_release())
	for gesture_name in ["CANNONBALL","FLAIL","JUMPKICK","SWAN_DIVE","TORPEDO"]:
		_button(tab,"Air gesture: "+gesture_name,func():
			if session_mode==5:player_motion.request_gesture("G_BODYTWEAK_NB_CYC_"+gesture_name))
	_button(tab,"Sprint toggle",_sprint_toggle)
	_info(tab,"Weapons use Gun tuning and original WeaponInfo.xml. Hold the gun icon for tuning. Q opens spawn, F freezes, G unfreezes, E rotates, I tilts, Ctrl crouches, C cycles camera, Z undoes, T melee, Y gun, J jump. WASD or arrows move. Left click uses the selected tool; right drag orbits, including while holding an object. F freezes instead of right click.")

func _skate_visual_actor(id:int)->bool:
	return session_mode!=4 or (skate!=null and skate.active and skate.actor==id)

func _meat_for(id:int):
	if session_mode==5 and sandbox_meat!=null and sandbox_meat.actor==id:return sandbox_meat
	if session_mode==4 and skate!=null and skate.meat.actor==id:return skate.meat
	return null
func _sandbox_meat_tick(dt:float)->void:
	if sandbox_meat==null:return
	if session_mode!=5 or sandbox==null or not agents.has(sandbox.hero):
		if sandbox_meat.actor>=0:sandbox_meat.clear()
		return
	var id:int=sandbox.hero
	if sandbox_meat.actor!=id:sandbox_meat.start(id,runtime.velocity(id).length(),false)
	if player_motion.owns(id) or recovery.rising(id) or recovery.frozen.has(id):sandbox_meat.refresh_motion(dt);return
	sandbox_meat.sample(dt,false)
	if sandbox_meat.last_damage>0.0 and not infinite_health and float(agents[id]["health"])>0.0:
		# Scored collision injuries cost bounded health, using the same real
		# native impact measurements. The fatal controller owns the death handoff.
		agents[id]["health"]=maxf(0.0,float(agents[id]["health"])-minf(35.0,sandbox_meat.last_damage))
func _xray_actor(id:int)->bool:
	var meat=_meat_for(id)
	return _skate_visual_actor(id) and (bone_only or (show_bones and skeleton_style==5) or (meat!=null and meat.xray(id)))

func _debug_shell_alpha(id:int)->float:
	var meat=_meat_for(id)
	if meat!=null and meat.xray(id):return minf(debug_body_opacities[5],0.10)
	return debug_body_opacities[5 if _xray_actor(id) else skeleton_style] if _skate_visual_actor(id) and (show_bones or _xray_actor(id)) else 1.0

func _refresh_debug_views()->void:
	if runtime==null:return
	for id in agents:_draw_bones(id,agents[id]["nodes"])

func _debug_material(c:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.no_depth_test=true
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a=debug_opacities[skeleton_style]
	return m

func _refresh_overlay_opacity()->void:
	for group in bone_meshes.values():
		if not is_instance_valid(group):continue
		for mesh_node in group.find_children("*","MeshInstance3D",true,false):
			var material:StandardMaterial3D=mesh_node.material_override
			if material!=null:material.albedo_color.a=debug_opacities[skeleton_style]
	bone_skin.set_opacity(debug_opacities[5])

func _debug_mesh(mesh:Mesh,mat:Material)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

const ReferenceMuscles=preload("res://scripts/muscle_reference.gd")

func _draw_bones(id:int,nodes:Array)->void:
	var xray:=_xray_actor(id)
	var ghost:bool=(show_bones or xray) and _skate_visual_actor(id)
	var shell:float=_debug_shell_alpha(id) if xray or show_bones or bone_only else 1.0
	# Restore original palette/opacity when debug views are turned off. Avoid modifying a shared material.
	if float(agents[id].get("debug_shell",-1.0))!=shell:
		agents[id]["debug_shell"]=shell
		_apply_body_palette(id)
	var actor:Dictionary=agents[id]
	if show_bones and skeleton_style==1 and shell<=.02:
		for detail in actor.get("face",[]):
			if is_instance_valid(detail):detail.hide()
	var imported:bool=(actor.has("custom_skeleton") and is_instance_valid(actor.get("custom_model_node"))) or actor.has("als_skin")
	if imported:
		# Keep attachment children (weapons, effects) alive without rendering Homer proxies.
		if actor.has("als_skin"):actor.als_skin.mesh.visible=not xray and not actor.get("als_direct_visual",false)
		else:actor.custom_model_node.visible=not xray
		var proxy_debug:bool=ghost and shell>0.02
		for n in nodes:
			if not n.visible:n.visible=true
			var wanted_layers:int=int(n.get_meta("custom_proxy_layers",1)) if proxy_debug else 0
			if n.layers!=wanted_layers:n.layers=wanted_layers
			if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		for n in nodes:
			if n.visible!=(not xray or ghost):n.visible=not xray or ghost
	var meat=_meat_for(id)
	var overlay:bool=show_bones and not xray and debug_opacities[skeleton_style]>0.001 and _skate_visual_actor(id)
	if not xray and not overlay and (meat==null or not meat.enabled or meat.hit_flash.is_empty()):
		if agents[id].has("bone_skin_root") and agents[id]["bone_skin_root"].visible:agents[id]["bone_skin_root"].hide()
		if bone_meshes.has(id) and bone_meshes[id].visible:bone_meshes[id].hide()
		return
	var levels:=PackedInt32Array();levels.resize(nodes.size());levels.fill(-1)
	var highlighted:=false
	var alphas:=PackedFloat32Array();alphas.resize(nodes.size())
	if meat!=null and meat.enabled:
		for i in range(nodes.size()):
			levels[i]=meat.visual_level(id,i)
			alphas[i]=meat.visual_alpha(id,i)
			if levels[i]>=2 and alphas[i]>0.0:highlighted=true
	# Only recent damage is highlighted; cumulative scoring remains unchanged.
	bone_skin.update(agents[id],(xray and debug_opacities[5]>0.001) or highlighted,levels,xray,alphas)
	if not show_bones or xray or debug_opacities[skeleton_style]<=0.001 or not _skate_visual_actor(id):
		if bone_meshes.has(id):bone_meshes[id].hide()
		return
	if not bone_meshes.has(id):
		var group:=Node3D.new();agents[id]["root"].add_child(group);bone_meshes[id]=group
		var mat:=_debug_material(Color.WHITE);mat.vertex_color_use_as_albedo=true
		var lines:=_debug_mesh(ImmediateMesh.new(),mat);lines.name="Lines";group.add_child(lines)
		var sphere:=SphereMesh.new();sphere.radius=1.0;sphere.height=2.0;sphere.radial_segments=8;sphere.rings=4
		var joint_sphere:=SphereMesh.new();joint_sphere.radius=1.0;joint_sphere.height=2.0;joint_sphere.radial_segments=16;joint_sphere.rings=8
		var cone:=CylinderMesh.new();cone.top_radius=0.72;cone.bottom_radius=1.0;cone.height=1.0;cone.radial_segments=4;cone.rings=1
		var red:=_debug_material(Color(.48,.002,.001));var yellow:=_debug_material(Color(1.0,.86,.015))
		for material in [red,yellow]:material.shading_mode=BaseMaterial3D.SHADING_MODE_PER_PIXEL;material.roughness=1.0;material.metallic_specular=0.0
		red.render_priority=1;yellow.render_priority=2
		for i in range(nodes.size()):
			var part:=Node3D.new();group.add_child(part)
			part.add_child(_debug_mesh(sphere,_debug_material(Color.WHITE)))
			part.add_child(_debug_mesh(sphere,_debug_material(Color.WHITE)))
			part.add_child(_debug_mesh(cone,red));part.add_child(_debug_mesh(cone,red));part.add_child(_debug_mesh(joint_sphere,yellow))
	var root:Node3D=bone_meshes[id];root.show()
	var parts:Array=agents[id].get("rig",rig);var joints:Array[Vector3]=[]
	# One pass through topology replaces a full parent scan for every bone.
	var has_child:=PackedByteArray();has_child.resize(parts.size())
	for part in parts:
		var parent_value:Variant=part.get("parent")
		var parent:int=-1 if parent_value==null else int(parent_value)
		if parent>=0 and parent<has_child.size():has_child[parent]=1
	for i in range(nodes.size()):
		var p:Dictionary=parts[i];var a:Array=p.get("anchor",[0,0,0]);var point:Vector3=nodes[i].transform*Vector3(a[0],a[1],a[2]) if i>0 else nodes[i].position
		joints.append(point)
	var lines_node:MeshInstance3D=root.get_node("Lines");var mesh:ImmediateMesh=lines_node.mesh;mesh.clear_surfaces()
	var muscle:bool=skeleton_style==1;lines_node.visible=not muscle
	if not muscle:mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var tint:=Color(1.0,0.85,0.1) if skeleton_style==2 else (Color(0.35,0.55,1.0) if ped_colors==1 else (Color(1.0,0.35,0.3) if ped_colors==2 else Color.WHITE))
	for i in range(nodes.size()):
		var group:Node3D=root.get_child(i+1)
		var ball:MeshInstance3D=group.get_child(0);var extra:MeshInstance3D=group.get_child(1);var segment:MeshInstance3D=group.get_child(2);var end_seg:MeshInstance3D=group.get_child(3);var joint_ball:MeshInstance3D=group.get_child(4)
		for n in group.get_children():n.hide()
		var part_name:String=str(parts[i]["name"]);var c:=Color(0.9,0.25,0.2) if (part_name.ends_with("Left") or part_name.begins_with("Char_L_")) else (Color(0.25,0.45,0.95) if (part_name.ends_with("Right") or part_name.begins_with("Char_R_")) else Color(0.95,0.8,0.15))
		if ped_colors!=0 or skeleton_style==2:c=tint
		var par:int=int(parts[i]["parent"]) if i>0 else -1
		if par>=0 and runtime.is_severed(id,i) and not runtime.is_severed(id,par):par=-1
		var leaf:bool=has_child[i]==0
		var tip:Vector3=nodes[i].position*2.0-joints[i]
		if muscle:
			ReferenceMuscles.update(group,nodes[i],parts[i],parts)
			continue
		if par>=0 and par<joints.size():
			mesh.surface_set_color(tint);mesh.surface_add_vertex(joints[par]);mesh.surface_add_vertex(joints[i])
		if leaf and par>=0:
			mesh.surface_set_color(tint);mesh.surface_add_vertex(joints[i]);mesh.surface_add_vertex(tip)
			if skeleton_style<3:extra.position=tip;extra.scale=Vector3.ONE*0.015;extra.material_override.albedo_color=Color(c.r,c.g,c.b,debug_opacities[skeleton_style]);extra.show()
		if skeleton_style==4:continue
		ball.position=joints[i];ball.scale=Vector3.ONE*(0.018 if skeleton_style==3 else 0.022);ball.material_override.albedo_color=Color(c.r,c.g,c.b,debug_opacities[skeleton_style]);ball.show()
		if skeleton_style<3 and runtime.contact(id,i):
			extra.position=nodes[i].position;extra.scale=Vector3.ONE*0.045;extra.material_override.albedo_color=Color(1.0,0.85,0.1,debug_opacities[skeleton_style]);extra.show()
	if not muscle:mesh.surface_end()

func _voxel_hit(id:int,part:int,point:Vector3,dir:Vector3)->void:
	if not blood_enabled or not voxel_enabled or voxel_damage==null or not agents.has(id) or part<0 or part>=rig.size():return
	voxel_damage.hit(agents[id]["nodes"][part],agents[id].get("rig",rig)[part],point,dir,voxel_scale)

func _update_floating_weapon(dt:float)->void:
	if floating_weapon==null:return
	floating_weapon.visible=floating_aim and tool=="Shoot" and not player_mode
	if not floating_weapon.visible:return
	var weapon_name:String=str(runtime.weapon_name(weapon_idx)) if weapon_idx>=0 else "pistol"
	floating_weapon.set_model(weapon_name)
	var vp:Vector2=_view_point(pointer) if _inside_view(pointer) else Vector2(render_view.size)*0.5
	var origin:Vector3=cam.project_ray_origin(vp)
	var dir:Vector3=cam.project_ray_normal(vp)
	var closest:float=60.0
	var aimed:int=-1
	for id in agents:
		var hit:PackedFloat32Array=_actor_ray_pick(id,origin,origin+dir*closest)
		if hit.size()==4:
			var gap:float=origin.distance_to(Vector3(hit[1],hit[2],hit[3]))
			if gap<closest:closest=gap;aimed=id
	floating_weapon.aim_from(origin,dir,origin+dir*closest,dt,floating_fixed)
	if aimed>=0 and sandbox!=null and running and _inside_view(pointer):
		var obstruction:Dictionary=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin+dir*closest))
		if obstruction.is_empty():sandbox.brain.threats.floating_aim(aimed,origin)

func _skate_owns(id:int)->bool:
	return skate!=null and skate.owns(id)

func _native_owns(id:int)->bool:
	return morpheme!=null and morpheme.enabled and morpheme_mode==3 and morpheme.authority.has(id)

func _native_wants_control(id:int)->bool:
	if agents.get(id,{}).get("native_fitted",false):return false
	if sandbox!=null and sandbox.brain.fatal_motion.has(id):return false
	if _skate_owns(id) or (player_motion!=null and player_motion.owns(id)) or (injuries!=null and injuries.owns(id)):return false
	if fire_system!=null and fire_system.active(id):return false
	if sandbox!=null and (sandbox.brain.player_aiming.has(id) or sandbox.brain.manual_active.has(id) or sandbox.brain.actions.has(id) or sandbox.brain.emotions.owns(id) or sandbox.player_tools.owns(id)):return false
	if taxi_holds.has(id):return false
	if _native_owns(id):return true
	if morpheme_mode!=3 or morpheme==null or not morpheme.enabled:return false
	if freefall_actors.has(id) or Time.get_ticks_msec()<int(native_release_until.get(id,0)) or recovery.rising(id) or recovery.action_states.has(id) or recovery.shot_locked(id) or recovery.frozen.has(id) or drag_id==id or runtime.is_dead(id):return false
	if runtime.task_running(id) and not runtime.is_balancing(id) and not recovery.active(id):return false
	if not morpheme.slots.has(id) and morpheme.slots.size()>=morpheme.budget:return false
	if morpheme.mirror_failures.has(id):return false
	if morpheme.slots.has(id) and not morpheme.native_targets.has(id) and advisor_ticks>6:return false
	if recovery.active(id):recovery.cancel(id)
	return true

func _set_native_move(id:int,move:Vector2,heading:float,pace:float)->void:
	if injuries!=null:move*=injuries.mobility(id)
	var forward:=Vector3(-sin(heading),0,-cos(heading))
	var right:=Vector3(cos(heading),0,-sin(heading))
	native_move_inputs[id]=(forward*move.y+right*move.x)*pace

func _release_native_authority(id:int)->void:
	if morpheme==null or not morpheme.authority.has(id):return
	morpheme.authority.erase(id);native_pose_previous.erase(id);native_release_until[id]=Time.get_ticks_msec()+1000
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=rig.size()*7 or not recovery._resume_motion(id,f):
		runtime.animated(id,0)
		runtime.task(id,"balance")


func _cancel_click_walk()->void:
	if runtime!=null and agents.has(click_walk_id):runtime.walk(click_walk_id,0.0,0.0,yaw)
	click_walk_id=-1;click_walk_point=Vector3.INF

func _click_walk_input(manual:Vector2)->Vector2:
	if click_walk_id<0:return manual
	if manual.length()>0.1 or not agents.has(click_walk_id) or click_walk_id!=selected or runtime.is_dead(click_walk_id):
		_cancel_click_walk();return manual
	var delta:Vector3=click_walk_point-runtime.center(click_walk_id);delta.y=0.0
	if delta.length()<0.45:_cancel_click_walk();return Vector2.ZERO
	if _awareness_busy(click_walk_id) or recovery.shot_locked(click_walk_id) or recovery.rising(click_walk_id) or recovery.frozen.has(click_walk_id) or drag_id==click_walk_id:return Vector2.ZERO
	var dir:Vector3=delta.normalized()
	var forward:=Vector3(-sin(yaw),0,-cos(yaw));var right:=Vector3(cos(yaw),0,-sin(yaw))
	return Vector2(dir.dot(right),dir.dot(forward))*clampf(delta.length(),0.35,1.0)

func _click_walk_tick(dt:float)->void:
	if click_walk_id<0:return
	var id:int=click_walk_id
	if not agents.has(id) or runtime.is_dead(id) or id!=selected or free_move or taxi_drive:
		_cancel_click_walk();return
	if touch_stick.length()>0.1 or stick.length()>0.1 or PCBindings.down("forward") or PCBindings.down("left") or PCBindings.down("back") or PCBindings.down("right"):
		_cancel_click_walk();return
	if player_mode and sandbox!=null and id==sandbox.hero:return # already consumed by the actual player locomotion controller
	if _awareness_busy(id) or recovery.shot_locked(id) or recovery.rising(id) or recovery.frozen.has(id) or drag_id==id:return
	var direction:Vector3=click_walk_point-runtime.center(id);direction.y=0.0
	if direction.length()<0.45:_cancel_click_walk();return
	var heading:float=atan2(-direction.x,-direction.z)
	var move:=Vector2(0,clampf(direction.length(),0.35,1.0))
	_set_native_move(id,move,heading,2.35)
	if _native_wants_control(id):return
	if sandbox!=null and sandbox.brain.physical(id):sandbox.brain.move(id,move,heading,false)
	elif player_mode and sandbox!=null and id==sandbox.hero and session_mode==1:
		recovery.locomotion(id,move,heading,dt,false,get_world_3d())
	else:_walk_actor(id,move,heading,dt,false)

func _walk_actor(id:int,move:Vector2,heading:float,dt:float,held:bool,run:bool=false)->void:
	if sandbox!=null and sandbox.brain.custom_rise.has(id):return
	if float(agents[id]["health"])<=0.0:return
	if injuries!=null:
		var mobility:float=injuries.mobility(id)
		move*=mobility
		if mobility<0.75:run=false
	if _awareness_busy(id):
		if native_walk_aim.has(id):_clear_native_follow(id)
		runtime.walk(id,0.0,0.0,heading)
		return
	if held or recovery.shot_locked(id) or recovery.rising(id) or recovery.frozen.has(id) or freefall_actors.has(id) or runtime.is_dead(id):
		if native_walk_aim.has(id):_clear_native_follow(id)
		runtime.walk(id,0.0,0.0,heading);return
	# No native walk or animation acquisition without actual foot support.
	# In particular, an upright actor at the apex of a throw must keep falling.
	if not recovery.active(id) and not recovery.feet_supported(id):
		if native_walk_aim.has(id):_clear_native_follow(id)
		runtime.walk(id,0.0,0.0,heading)
		return
	if native_walk_enabled or not recovery.enabled or agents[id].get("body","Average")!="Average":
		# The native stick API drives the real Delirium step controller. Upper-body gun aim remains available in clip mode.
		if recovery.active(id):recovery.cancel(id)
		if recovery.action_states.has(id) and not recovery.action_states[id].get("upper",false):
			runtime.walk(id,0.0,0.0,heading);return
		if runtime.task_running(id) and not runtime.is_balancing(id):
			runtime.walk(id,0.0,0.0,heading);return
		if move.length()>0.10 and not runtime.is_fallen(id) and not runtime.is_balancing(id) and not runtime.task_running(id):runtime.task(id,"balance")
		if sandbox!=null and move.length()>0.10 and not runtime.is_fallen(id):
			var frame:PackedFloat32Array=runtime.part_frames(id)
			sandbox.brain.locomotion.drive(id,move*sandbox.brain.walk_pace if not run else move,heading,run,frame)
		else:runtime.walk(id,move.x,move.y,heading)
		if recovery.aim_states.has(id) or (recovery.action_states.has(id) and recovery.action_states[id].get("upper",false)):
			var frame:PackedFloat32Array=runtime.part_frames(id)
			if frame.size()==rig.size()*7:
				var upper:PackedFloat32Array=recovery._upper_layer(id,frame)
				if runtime.follow_arms(id,upper,0.80)>=0:native_walk_aim[id]=true
		elif native_walk_aim.has(id):
			runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0);native_walk_aim.erase(id)
	else:
		if native_walk_aim.has(id):
			runtime.follow_mask(id,PackedFloat32Array(),0.0,0.0,0.0);native_walk_aim.erase(id)
		runtime.walk(id,0.0,0.0,heading)
		recovery.gait="run" if run else "walk"
		recovery.locomotion(id,move,heading,dt,held,get_world_3d())

func _start_freefall(id:int)->void:
	if not agents.has(id) or runtime.is_dead(id) or recovery.shot_locked(id):return
	if awareness_controller!=null:awareness_controller.interrupt(id)
	_release_native_authority(id)
	recovery.interrupt_action(id);recovery.cancel(id);_clear_native_follow(id)
	runtime.walk(id,0.0,0.0,yaw)
	var result:int=runtime.task(id,"freefall")
	if result>=0:
		freefall_actors[id]=0.0
		_set_status("Native GTA IV high-fall task started")
	else:_set_status("Freefall rejected: "+str(runtime.last_error()))

func _freefall_tick(dt:float)->void:
	for id in agents:
		if runtime.has_method("native_jumping") and runtime.native_jumping(id):continue
		if sandbox!=null and sandbox.brain.fatal_motion.has(id):continue
		if sandbox!=null and sandbox.brain.has_hand_support(id):continue
		if _awareness_busy(id):continue
		freefall_cooldown[id]=maxf(0.0,float(freefall_cooldown.get(id,0.0))-dt)
		if recovery.shot_locked(id) or recovery.frozen.has(id) or drag_id==id or runtime.is_dead(id):
			freefall_actors.erase(id);continue
		if freefall_actors.has(id):
			freefall_actors[id]=float(freefall_actors[id])+dt
			if (float(freefall_actors[id])>0.30 and not runtime.task_running(id)) or float(freefall_actors[id])>12.0:
				freefall_actors.erase(id);freefall_cooldown[id]=0.75
			continue
		if not automatic_freefall or float(freefall_cooldown[id])>0.0 or _native_owns(id) or recovery.rising(id) or recovery.active(id) or recovery.action_states.has(id) or (runtime.task_running(id) and not runtime.is_balancing(id)):continue
		var v:Vector3=runtime.velocity(id)
		if v.y>-freefall_speed:continue
		var center:Vector3=runtime.center(id)
		var ray:=PhysicsRayQueryParameters3D.create(center,center-Vector3.UP*freefall_height)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
		if runtime.contact(id,3) or runtime.contact(id,6):continue
		_start_freefall(id)

func _build_extra_tuning_tabs()->void:
	var balloon:=_tab("Balloon tuning")
	_slider(balloon,"Lift",1.0,150.0,revamp_tools.lift,func(v):revamp_tools.lift=v)
	var rope:=_tab("Rope tuning")
	_slider(rope,"Slack",1.0,2.5,revamp_tools.slack,func(v):revamp_tools.slack=v)
	_check(rope,"Rigid metal",false,func(v):revamp_tools.rigid=v)
	var explosion:=_tab("Explosion tuning")
	_slider(explosion,"Radius",0.5,12.0,revamp_blast_radius,func(v):revamp_blast_radius=v)
	_slider(explosion,"Strength",1.0,150.0,revamp_blast_strength,func(v):revamp_blast_strength=v)
	var air:=_tab("Airborne")
	_button(air,"Back to Reactions",_open_named.bind("Reactions"))
	_heading(air,"NATIVE FREEFALL / HIGH FALL")
	_info(air,"Uses Delirium's high-fall task and the original NMHFall parameter set. Automatic onset is a Godot-side height and velocity gate, not GTA IV's full gameplay state machine.")
	_check(air,"Automatic freefall",automatic_freefall,func(on):automatic_freefall=on)
	_slider(air,"Minimum clearance (m)",0.8,8.0,freefall_height,func(v):freefall_height=v)
	_slider(air,"Minimum falling speed (m/s)",0.5,12.0,freefall_speed,func(v):freefall_speed=v)
	_button(air,"Spawn Homer at 6 m",func():_spawn_homer(Vector3(0,6,0)))
	_button(air,"Spawn Homer at 12 m",func():_spawn_homer(Vector3(0,12,0)))
	_heading(air,"AIRBORNE BALANCE PREPARATION")
	_info(air,"Uses the settled native BodyBalance stance as relative muscle targets in the air. Gravity and momentum stay active. No get-up or animation lock in midair; BodyBalance begins only after supported foot contact.")
	_check(air,"Prepare balance pose in midair",true,func(on):_awareness_option("air_recovery",on))
	_slider(air,"Minimum upright alignment",0.35,0.95,0.64,func(v):_awareness_option("air_upright",v))
	_slider(air,"Maximum predicted landing speed",3.0,15.0,9.5,func(v):_awareness_option("air_max_impact",v))
	_slider(air,"Maximum pelvis spin (rad/s)",1.0,9.0,4.0,func(v):_awareness_option("air_max_spin",v))
	_slider(air,"Stance muscle blend",0.1,1.0,0.42,func(v):_awareness_option("air_pose_strength",v))
	_slider(air,"Stance blend time (s)",0.08,0.7,0.45,func(v):_awareness_option("air_blend_time",v))
	_button(air,"Test: upright 2 m drop",func():_spawn_homer(Vector3(0,2,0)))
	_button(air,"Start native freefall now",_task.bind("freefall"))
	_button(air,"Weak high-fall preset",_task.bind("highfall weak"))
	_button(air,"Catch fall",_task.bind("catch"))
	_button(air,"Stop task",_task.bind("stop"))
	var motion:=_tab("Motion Tools")
	_button(motion,"Back to Reactions",_open_named.bind("Reactions"))
	_info(motion,"Native message registry from the Delirium SDK. Context-dependent tools require real targets; no synthetic dummy targets are supplied.")
	for group in [["BALANCE / STUMBLE",["bodyBalance","stayUpright","armsWindmillAdaptive","pedalLegs","bodyFoetal","bodyRollUp","rollDownStairs"]],["IMPACT / RECOVERY",["catchFall","highFall","bodyWrithe","bodyRelax","upperBodyFlinch","braceForImpact"]],["MORE NATIVE MOTORS",["armsWindmill","balancerCollisionsReaction","staggerFall","stumble","smartFall","teeter","wave","breathe","learnedCrawl","yanked","dragged","dangle","carried","armHang","crushReaction","electrocute"]]]:
		_heading(motion,group[0])
		for name in group[1]:
			_button(motion,name,_try_native_tool.bind(name))
	_heading(motion,"TARGETED TOOLS")
	for name in ["Grab","Push","Melee","Look","Place","Camera"]:_button(motion,name,_set_tool.bind(name))
	_button(motion,"Throw last prop",_launch_prop)
	_button(motion,"Freeze target",_freeze_target.bind(true))
	_button(motion,"Unfreeze target",_freeze_target.bind(false))
	_button(motion,"Rotate target",_rotate_target)
	_button(motion,"Stop native behaviors",_send_quick_message.bind("stopAllBehaviours"))
	var gta:=_tab("GTA IV Tasks")
	_button(gta,"Back to Reactions",_open_named.bind("Reactions"))
	_heading(gta,"ORIGINAL DMS TASK PARAMETERS")
	_info(gta,"Values from your GTA IV taskParams.txt. By default the SDK attempts to load this file without changing the character rig. The exact native message editor remains under Parameters.")
	gta_task_profile_label=_info(gta,"Checking native task profile...")
	_check(gta,"Load GTA IV task profile on next launch",not FileAccess.file_exists("user://stock-task-profile.txt"),func(on):
		if on:
			if FileAccess.file_exists("user://stock-task-profile.txt"):DirAccess.remove_absolute(ProjectSettings.globalize_path("user://stock-task-profile.txt"))
		else:
			var f:=FileAccess.open("user://stock-task-profile.txt",FileAccess.WRITE)
			if f!=null:f.store_string("stock");f.close()
		_set_status("Restart to load chosen task profile."))
	for pair in [["Standard balance","balance"],["Original high fall","highfall"],["Weak high fall","highfall weak"],["Original brace","brace"],["Weak brace","brace weak"],["Original catch","catch"],["Original roll","roll"]]:_button(gta,pair[0],_task.bind(pair[1]))
	_heading(gta,"TARGETED GTA IV TASK LAB")
	_info(gta,"Uses original named task sets and native SDK controllers. Threat is selected prop or camera. Physical tasks temporarily own movement; no animation lock.")
	for pair in [["Targeted standard balance","balance targeted"],["Aggressive balance / turn to threat","balance aggressive"],["Weak balance","balance weak"],["Melee balance","balance melee"],["Protective flinch","flinch standard"],["Melee flinch","flinch melee"],["Passive melee recoil / lean away","flinch passive"],["Near-miss protection test (no dive)","near miss"],["Native dive","dive"],["Native scripted reaction (3 s)","script"]]:_button(gta,pair[0],_gta_context_task.bind(pair[1]))
	_slider(gta,"Electrocution duration (s)",0.5,10.0,2.0,func(v):gta_tase_time=v)
	_button(gta,"Timed native electrocution",_gta_context_task.bind("tase"))
	_button(gta,"Native vehicle door hang / pedal",_gta_native_door)
	_button(gta,"Release native taxi grip",func():_release_taxi_hold(selected))
	_button(gta,"Cancel GTA task",_gta_stop_task)
	var sections:=OptionButton.new();sections.fit_to_longest_item=false;gta.add_child(sections)
	var text:=FileAccess.get_file_as_string("res://assets/gtaiv/taskParams.txt")
	var blocks:=text.split("}",false)
	var profiles:Array[String]=[]
	for block in blocks:
		if "{" not in block:continue
		var header:String=block.split("{")[0].strip_edges().get_slice("\n",block.split("{")[0].strip_edges().get_slice_count("\n")-1).strip_edges()
		if header.is_empty():continue
		sections.add_item(header);profiles.append(block.split("{")[1].strip_edges())
	task_profile_view=RichTextLabel.new();task_profile_view.fit_content=true;task_profile_view.scroll_active=false;task_profile_view.bbcode_enabled=false;gta.add_child(task_profile_view)
	sections.item_selected.connect(func(i):task_profile_view.text=profiles[i])
	if not profiles.is_empty():sections.select(0);task_profile_view.text=profiles[0]
	var edit:=_tab("Morpheme Tuning")
	_button(edit,"Back to Parameters",_open_named.bind("Parameters"))
	_heading(edit,"NATIVE MORPHEME PARAMETER EDITOR")
	_info(edit,"Select Homer and activate a Morpheme mode first. Reads and writes the native proxy's editor values. The binary exposes two numbered banks per behavior; unlabelled slots are shown by index.")
	morpheme_editor_behavior=OptionButton.new();morpheme_editor_behavior.fit_to_longest_item=false;edit.add_child(morpheme_editor_behavior)
	var names:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/euphoria/editor_behaviors.json"))
	if names is Dictionary:
		for id in range(1,30):
			if not names.has(str(id)):continue
			morpheme_editor_behavior.add_item(str(names[str(id)])+" / bank A",id*2)
			morpheme_editor_behavior.add_item(str(names[str(id)])+" / bank B",id*2+1)
	morpheme_editor_behavior.item_selected.connect(func(_i):_morpheme_editor_refresh())
	morpheme_editor_slot=OptionButton.new();morpheme_editor_slot.fit_to_longest_item=false;edit.add_child(morpheme_editor_slot)
	morpheme_editor_slot.item_selected.connect(_morpheme_editor_choose)
	morpheme_editor_value=LineEdit.new();morpheme_editor_value.placeholder_text="Native numeric value";edit.add_child(morpheme_editor_value)
	morpheme_editor_info=_info(edit,"Activate a Morpheme mode and tap Read selected actor.")
	_button(edit,"Read selected actor / bank",_morpheme_editor_refresh)
	_button(edit,"Apply native value",_morpheme_editor_apply)
	_button(edit,"Clear selected bank overrides",_morpheme_editor_clear)
	_heading(edit,"NATIVE JOINT EDITOR")
	_info(edit,"Native joint IDs are not Homer bone IDs. The 10 fields are raw native editor slots; change carefully.")
	morpheme_joint=OptionButton.new();edit.add_child(morpheme_joint)
	morpheme_joint.item_selected.connect(func(_i):_morpheme_joint_read())
	morpheme_joint_slot=OptionButton.new();edit.add_child(morpheme_joint_slot)
	for i in range(10):morpheme_joint_slot.add_item("Field %d"%i,i)
	morpheme_joint_slot.item_selected.connect(func(i):
		if i<morpheme_joint_data.size():morpheme_joint_value.text=str(morpheme_joint_data[i]))
	morpheme_joint_value=LineEdit.new();morpheme_joint_value.placeholder_text="Native joint field value";edit.add_child(morpheme_joint_value)
	_button(edit,"Scan native joints",_morpheme_joint_scan)
	_button(edit,"Read joint",_morpheme_joint_read)
	_button(edit,"Apply joint field",_morpheme_joint_apply)
	_button(edit,"Reset joint overrides",_morpheme_joint_reset)

func _try_native_tool(name:String)->void:
	if name in ["yanked","dragged","dangle","carried","armHang","crushReaction","electrocute"]:
		_set_status("Requires an actual matching context/target. Use the native parameter catalog to configure it.");return
	if name not in native_messages:
		_set_status("Unavailable in the packaged Delirium SDK: "+name);return
	_send_quick_message(name+" start=true")

func _morpheme_editor_select()->bool:
	if runtime==null or morpheme==null or not morpheme.enabled or not morpheme.slots.has(selected):
		morpheme_editor_info.text="No active Morpheme proxy for selected Homer.";return false
	if not runtime.advisor_select(int(morpheme.slots[selected])):
		morpheme_editor_info.text="Could not select native proxy.";return false
	return true

func _morpheme_editor_refresh()->void:
	morpheme_editor_slot.clear();morpheme_editor_data=PackedFloat32Array()
	if morpheme_editor_behavior.selected<0 or not _morpheme_editor_select():return
	var bank:int=morpheme_editor_behavior.get_selected_id()
	morpheme_editor_data=runtime.advisor_editor_values(bank)
	for i in range(morpheme_editor_data.size()):morpheme_editor_slot.add_item("Slot %d"%i,i)
	morpheme_editor_info.text="Actor %d • %d readable native slots"%[selected,morpheme_editor_data.size()]
	if morpheme_editor_slot.item_count>0:
		morpheme_editor_slot.select(0);_morpheme_editor_choose(0)

func _morpheme_editor_choose(i:int)->void:
	if i>=0 and i<morpheme_editor_data.size():morpheme_editor_value.text=str(morpheme_editor_data[i])

func _morpheme_editor_apply()->void:
	if morpheme_editor_behavior.selected<0 or morpheme_editor_slot.selected<0 or not _morpheme_editor_select():return
	if not morpheme_editor_value.text.is_valid_float():morpheme_editor_info.text="Enter a finite number.";return
	var value:=morpheme_editor_value.text.to_float()
	if not is_finite(value):return
	var bank:=morpheme_editor_behavior.get_selected_id();var slot:=morpheme_editor_slot.get_selected_id()
	var ok:bool=runtime.advisor_editor_set(bank,slot,value)
	_morpheme_editor_refresh()
	if slot<morpheme_editor_slot.item_count:morpheme_editor_slot.select(slot);_morpheme_editor_choose(slot)
	morpheme_editor_info.text="Native edit accepted; readback shown." if ok else "Native edit rejected."

func _morpheme_editor_clear()->void:
	if morpheme_editor_behavior.selected<0 or not _morpheme_editor_select():return
	var ok:bool=runtime.advisor_editor_clear(morpheme_editor_behavior.get_selected_id())
	_morpheme_editor_refresh();morpheme_editor_info.text="Native bank overrides cleared." if ok else "Native reset unavailable or rejected."

func _use_native_default()->void:
	if runtime==null or message_picker.selected<0 or parameter_picker.selected<0:return
	var values:PackedFloat32Array=runtime.parameter_default(message_picker.get_selected_id(),parameter_picker.get_selected_id())
	if values.is_empty():_set_status("No numeric SDK default exposed.");return
	var words:PackedStringArray=[]
	for value in values:words.append(str(value))
	param_value_edit.text=",".join(words)

func _morpheme_joint_scan()->void:
	if not _morpheme_editor_select():return
	morpheme_joint.clear()
	for id in range(128):
		var values:PackedFloat32Array=runtime.advisor_joint(id)
		if values.size()!=10:break
		morpheme_joint.add_item("Joint %d"%id,id)
	if morpheme_joint.item_count>0:morpheme_joint.select(0);_morpheme_joint_read()
	else:morpheme_editor_info.text="No native joints exposed."

func _morpheme_joint_read()->void:
	if morpheme_joint.selected<0 or not _morpheme_editor_select():return
	morpheme_joint_data=runtime.advisor_joint(morpheme_joint.get_selected_id())
	var slot:int=maxi(morpheme_joint_slot.selected,0)
	if morpheme_joint_data.size()==10:morpheme_joint_value.text=str(morpheme_joint_data[slot])
	morpheme_editor_info.text="Joint read: "+str(morpheme_joint_data)

func _morpheme_joint_apply()->void:
	if morpheme_joint.selected<0 or morpheme_joint_slot.selected<0 or not _morpheme_editor_select():return
	if not morpheme_joint_value.text.is_valid_float():return
	var ok:bool=runtime.advisor_joint_set(morpheme_joint.get_selected_id(),morpheme_joint_slot.get_selected_id(),morpheme_joint_value.text.to_float())
	_morpheme_joint_read()
	if not ok:morpheme_editor_info.text="Native joint change rejected."

func _morpheme_joint_reset()->void:
	if morpheme_joint.selected<0 or not _morpheme_editor_select():return
	var ok:bool=runtime.advisor_joint_clear(morpheme_joint.get_selected_id())
	_morpheme_joint_read()
	if not ok:morpheme_editor_info.text="Native joint reset rejected."

func _delirium_awareness_active()->bool:
	return awareness_controller!=null and (morpheme_mode==0 or morpheme==null or not morpheme.enabled)

func _awareness_busy(id:int)->bool:
	return (player_motion!=null and player_motion.holds_physical_pose(id)) or _skate_owns(id) or (fire_system!=null and fire_system.active(id)) or gta_task_holds.has(id) or taxi_holds.has(id) or (_delirium_awareness_active() and awareness_controller.busy(id))

func _effective_reaction_flags()->int:
	# Native extras are independently enabled; enhanced controller uses bounded gaze/protection.
	var flags:int=extra_flags
	if _delirium_awareness_active() and auto_hazard:
		if hazard_brace:flags &= ~128
		if bool(awareness_options.get("hazard_avoidance",true)):flags &= ~64
	return flags

func _awareness_option(key:String,value:Variant)->void:
	awareness_options[key]=value
	if awareness_controller!=null:awareness_controller.set(key,value)
	if key in ["hazard_avoidance","native_network"] and runtime!=null:
		for id in agents:runtime.reaction_flags(id,_effective_reaction_flags())

func _build_awareness_tab()->void:
	var panel:=_tab("Awareness")
	_button(panel,"Back to Reactions",_open_named.bind("Reactions"))
	_heading(panel,"OPEN DELIRIUM++ • NATIVE NETWORK")
	_check(panel,"SDK automatic native hazard perception",sdk_native_hazards,func(on):sdk_native_hazards=on)
	_info(panel,"Native prediction and contact cushioning; switch off for the previous manual-packet path. No automatic dodge in the new SDK.")
	_check(panel,"Native 0.9.3 behavioral network",bool(awareness_options.get("native_network",true)),func(on):_awareness_option("native_network",on))
	_info(panel,"Default: native ArmPlacement, hazard requests and same-body balance recovery. Legacy compact wall and automatic dodge controls apply only with the native network disabled. Existing gaze, airborne preparation, ledge and get-up hosts remain available.")
	_heading(panel,"DELIRIUM • OBJECT AWARENESS")
	_info(panel,"Full Delirium is the default. Extended native wall-style protection predicts nearby surfaces and uses justbrace contacts, rather than full-body braceForImpact. Native gaze resumes after attention. Original brace tasks remain available manually.")
	_check(panel,"Predict objects / coordinated protection",true,func(on):_awareness_option("awareness",on))
	_check(panel,"Close head threat: cover with both arms",true,func(on):_awareness_option("protect_head",on))
	_slider(panel,"Prediction time (s)",0.2,1.3,0.75,func(v):_awareness_option("prediction",v))
	_slider(panel,"Brace activation range (m)",0.35,1.4,0.65,func(v):_awareness_option("brace_range",v))
	_slider(panel,"Compact hand reach (m)",0.18,0.43,0.34,func(v):_awareness_option("compact_reach",v))
	_slider(panel,"Brace half-spacing (m)",0.045,0.15,0.085,func(v):_awareness_option("compact_spacing",v))
	_slider(panel,"Low-object spine curl",0.0,0.50,0.30,func(v):_awareness_option("low_curl",v))
	_slider(panel,"Protect time to impact (s)",0.08,0.40,0.18,func(v):_awareness_option("protect_time",v))
	_slider(panel,"Observe time to impact (s)",0.20,1.20,0.55,func(v):_awareness_option("observe_time",v))
	_slider(panel,"Protect minimum closing speed",0.4,4.0,1.2,func(v):_awareness_option("protect_speed",v))
	_slider(panel,"Look hold after motion (s)",0.0,1.5,0.75,func(v):_awareness_option("look_hold",v))
	_slider(panel,"Object glance time (s)",0.3,2.5,1.05,func(v):_awareness_option("attention_duration",v))
	_slider(panel,"Object reinterest cooldown (s)",1.0,10.0,4.0,func(v):_awareness_option("attention_cooldown",v))
	_slider(panel,"Protective arm blend",0.15,0.85,0.58,func(v):_awareness_option("arm_response_weight",v))
	_slider(panel,"Protective torso blend",0.0,0.55,0.36,func(v):_awareness_option("torso_response_weight",v))
	_slider(panel,"Arm response blend time (s)",0.05,0.5,0.18,func(v):_awareness_option("arm_response_blend",v))
	_slider(panel,"Arm release blend time (s)",0.1,0.6,0.26,func(v):_awareness_option("arm_release_time",v))
	_slider(panel,"Look downward offset (m)",0.0,0.7,0.20,func(v):_awareness_option("look_down",v))
	_slider(panel,"Support margin (m)",0.1,0.5,0.22,func(v):_awareness_option("support_margin",v))
	_button(panel,"Inspect selected awareness state",func():
		if awareness_controller!=null and selected>=0:
			var st:Dictionary=awareness_controller.state(selected)
			_set_status("Awareness: %s | upright %.2fs | supported %.2fs | ledge attempts %d"%[st["phase"],float(st.get("upright_time",0.0)),st["support"],st["attempts"]]))
	_heading(panel,"BALANCE RE-ENGAGEMENT")
	_info(panel,"Native network: instant catch on real foot contact with a viable posture. No upright timer; native fall decisions retain priority. Timed controls below apply only to the legacy network.")
	_check(panel,"Recover native idle balance (upright / held)",true,func(on):_awareness_option("balance_restore",on))
	_slider(panel,"Legacy only: upright confirmation (s)",1.0,8.0,1.0,func(v):_awareness_option("restore_delay",v))
	_slider(panel,"Legacy only: airborne confirmation (s)",1.0,5.0,1.0,func(v):_awareness_option("airborne_balance_delay",v))
	_check(panel,"Return to native BodyBalance head look",true,func(on):_awareness_option("balance_look",on))
	_slider(panel,"Look activation speed (m/s)",0.1,1.5,0.35,func(v):_awareness_option("look_speed",v))
	_heading(panel,"NATIVE LEDGE GRAB / LEG PEDAL")
	_check(panel,"Automatic ledge grabbing",true,func(on):_awareness_option("ledge_enabled",on))
	_slider(panel,"Ledge reach (m)",0.4,1.1,0.85,func(v):_awareness_option("grab_reach",v))
	_slider(panel,"Ledge grip strength",80,1000,600,func(v):_awareness_option("grab_strength",v))
	_slider(panel,"Pedal radius (m)",0.08,0.5,0.30,func(v):_awareness_option("pedal_radius",v))
	_slider(panel,"Pedal angular speed",1,12,8,func(v):_awareness_option("pedal_speed",v))
	_slider(panel,"Pedal stiffness",3,16,10,func(v):_awareness_option("pedal_stiffness",v))
	_button(panel,"Release ledge / stop assistance",func():
		if awareness_controller!=null and selected>=0:awareness_controller.interrupt(selected))
	_button(panel,"Load high ledge scene",_set_stage.bind("High ledge"))
	_button(panel,"Test: drop beside high ledge",func():
		_set_stage("High ledge")
		_spawn_homer(Vector3(0,3.45,-1.55)))
	_button(panel,"Launch last prop at Homer",_launch_prop)


func _gta_task_cancel(id:int)->void:
	if not gta_task_holds.has(id):return
	var state:Dictionary=gta_task_holds[id]
	gta_task_holds.erase(id)
	if runtime==null or not agents.has(id):return
	if state["kind"]=="tase":runtime.gta_context(id,"tase",Vector3.ZERO,Vector3.ZERO,0,0.0)
	if state["kind"]=="flinch" and not recovery.shot_locked(id):
		runtime.message(id,"leanInDirection start=false")

func _gta_task_tick(dt:float)->void:
	for id in gta_task_holds.keys():
		var st:Dictionary=gta_task_holds[id]
		if not agents.has(id) or runtime.is_dead(id) or recovery.shot_locked(id) or recovery.frozen.has(id) or drag_id==id:
			_gta_task_cancel(id);continue
		st["remaining"]=float(st["remaining"])-dt
		if float(st["remaining"])<=0.0:
			_gta_task_cancel(id);continue
		# Update the target without repeatedly restarting upperBodyFlinch.
		if st["kind"]=="flinch" and is_instance_valid(st.get("prop")):
			var pos:Vector3=st["prop"].global_position
			st["update"]=float(st["update"])-dt
			if float(st["update"])<=0.0:
				st["update"]=0.08
				runtime.message(id,"upperBodyFlinch pos=%.5f,%.5f,%.5f"%[pos.x,-pos.z,pos.y])

func _active_ragdoll(id:int,direction:Vector3)->void:
	# FallDown is intended for ledges and can decline on flat ground. The
	# active CatchFall path deliberately loses standing support, not muscle tone.
	if runtime.task(id,"fall")>0:return
	runtime.message(id,"bodyBalance start=false")
	runtime.task(id,"catch")
	var f:PackedFloat32Array=runtime.part_frames(id)
	if f.size()!=147:return
	direction.y=0.0
	if direction.length_squared()<0.001:direction=Vector3.FORWARD
	runtime.impulse(id,12,_taxi_body_part(f,12),direction.normalized()*85.0)

func _gta_prepare(id:int)->bool:
	if runtime==null or not agents.has(id) or recovery==null:return false
	if runtime.is_dead(id) or recovery.shot_locked(id) or recovery.frozen.has(id):return false
	_gta_task_cancel(id)
	_release_taxi_hold(id)
	_end_pointer()
	if awareness_controller!=null:awareness_controller.interrupt(id)
	_release_native_authority(id)
	recovery.interrupt_action(id);recovery.cancel(id);_clear_native_follow(id)
	freefall_actors.erase(id);runtime.walk(id,0.0,0.0,yaw)
	return true

func _gta_context_task(which:String)->void:
	var id:int=selected
	if not _gta_prepare(id):_set_status("Native task requires a live, available actor");return
	if which.begins_with("balance") and not recovery.feet_supported(id):_set_status("Balance task requires supported feet");return
	var threat:Vector3=cam.global_position
	var obj:Node3D=null
	if sandbox!=null and is_instance_valid(sandbox.selected_prop):obj=sandbox.selected_prop;threat=obj.global_position
	var direction:Vector3=(-cam.global_basis.z).normalized()
	var value:float=gta_tase_time if which=="tase" else 3.0
	if which=="near miss":
		var frame:PackedFloat32Array=runtime.part_frames(id)
		if frame.size()!=rig.size()*7:return
		var head:Vector3=_taxi_body_part(frame,12)
		var side:Vector3=cam.global_basis.x.normalized()
		threat=head+side*0.30-direction*2.0
	var code:int=runtime.gta_context(id,which,threat,direction,0,value)
	if code<0:_set_status("Native task rejected: "+str(runtime.last_error()));return
	var hold:float=0.35
	var kind:String="task"
	if which.begins_with("flinch"):
		kind="flinch";hold=0.95 if which=="flinch passive" else 1.4
	elif which=="tase":kind="tase";hold=gta_tase_time
	elif which=="script":hold=value
	elif which=="dive" or which=="near miss":hold=0.8
	elif which.begins_with("balance"):hold=0.35
	gta_task_holds[id]={"kind":kind,"remaining":hold,"prop":obj,"update":0.0}
	_set_status("Native GTA task: "+which+ (" (miss outside SDK threshold)" if which=="near miss" and code==0 else ""))

func _gta_native_door()->void:
	var id:int=selected
	if runtime==null or not agents.has(id):return
	var h:Dictionary=_taxi_hold_candidate(id)
	if h.is_empty():_set_status("Move Homer within reach of a taxi first");return
	if not _gta_prepare(id):return
	_sync_boxes()
	var car:RigidBody3D=h["car"]
	var a:Vector3=h["a"];var b:Vector3=h["b"]
	# Original door task anchors in world coordinates; the native SDK tracks the instance.
	var point:Vector3=car.to_global((a+b)*0.5)
	var code:int=runtime.gta_context(id,"car door",point,Vector3.ZERO,int(h["index"]),0.0)
	if code<0:_set_status("Native car door task rejected: "+str(runtime.last_error()));return
	h["native_door"]=true;h["moving"]=0.0;taxi_holds[id]=h
	if not taxi_drive:taxi=car
	_set_status("Native door task: hang, then pedal as the taxi moves; native smartFall on release")


func _gta_stop_task()->void:
	if runtime==null or not agents.has(selected) or recovery.shot_locked(selected):return
	_task("stop")
	runtime.message(selected,"stopAllBehaviours")
	_set_status("Native GTA task stopped")

func _catalog_prop_size(kind:String)->Vector3:
	if creator_mods.entries.has(kind) and creator_mods.entries[kind].type=="object":
		var res:Dictionary=creator_mods.resources(kind)
		if not res.is_empty():return res.bounds.size
	if Construction.DIMS.has(kind) and kind!="Pillar":return Construction.dimensions(kind)
	return {"Ball":Vector3.ONE*0.5,"Wrecking ball":Vector3.ONE,"Small ball":Vector3.ONE*0.24,"Large ball":Vector3.ONE*1.6,"Barrel":Vector3(0.58,0.88,0.58),"Traffic barrel":Vector3(0.6,0.9,0.6),"Heavy block":Vector3(1,0.8,0.8),"Ramp":Vector3(1.4,0.25,2.4),"Concrete slab":Vector3(1.6,0.22,0.85),"Wood plank":Vector3(0.28,0.13,2.5),"Steel beam":Vector3(0.35,0.35,2.2),"Pillar":Vector3(0.44,1.8,0.44),"Taxi":Vector3(1.8,1.5,4.3),"Police cruiser":Vector3(1.8,1.5,4.3),"Vehicle chassis":Vector3(1.6,0.22,2.6),"Robot chassis":Vector3(0.85,0.42,0.95),"Robot limb":Vector3(0.16,0.65,0.18),"Exoskeleton frame":Vector3(0.68,1.1,0.20),"Seat":Vector3(0.55,0.76,0.55),"Tire":Vector3(0.70,0.25,0.70),"Steering wheel prop":Vector3(0.38,0.10,0.38),"Turbine housing":Vector3(0.55,0.65,0.55),"Jet nozzle":Vector3(0.45,0.80,0.45),"Turret mount":Vector3(0.52,0.42,0.62),"Pressure plate":Vector3(0.75,0.08,0.75),"Servo housing":Vector3(0.22,0.25,0.22),"Battery pack":Vector3(0.42,0.25,0.32),"Solar panel":Vector3(1.2,0.07,0.8)}.get(kind,Vector3.ONE*0.65)

func _spawn_weapon(index:int,at:Vector3)->void:
	if runtime==null or index<0 or index>=runtime.weapon_count() or not _can_add_prop(1):return
	var weapon_name:String=str(runtime.weapon_name(index));var large:bool=weapon_name.to_lower().contains("rifle") or weapon_name.to_lower().contains("shotgun") or weapon_name.to_lower().contains("ak")
	var size:=Vector3(0.10,0.12,0.75 if large else 0.30)
	var b:=RigidBody3D.new();b.mass=3.0 if large else 0.8;b.position=at+Vector3.UP*0.12
	b.set_meta("half",size*0.5);b.set_meta("kind","Gun");b.set_meta("weapon_index",index);add_child(b)
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=size;c.shape=sh;b.add_child(c)
	var gun=FloatingWeapon.new();b.add_child(gun);gun.set_model(weapon_name)
	props.append(b);sandbox.undo_stack.append(["prop",b]);_set_status(weapon_name+" spawned as a pickup")

func _test_brain_action(action:String)->void:
	if sandbox==null or not agents.has(selected):return
	if action=="Witness preview":sandbox.brain._witness(selected,false);return
	if action=="Gunshot hearing preview":
		sandbox.play_gun_audio(runtime.center(selected)+Vector3(2.5,0.5,0.0),weapon_idx);return
	if not sandbox.brain.physical(selected):
		_set_status("Select a physical AI or controlled Homer first");return
	var nearest:int=-1;var best:float=7.0 if action in ["Threaten","Gun aim"] else 2.5
	for other in agents:
		if other==selected or not sandbox._alive(other):continue
		var d:float=runtime.center(selected).distance_to(runtime.center(other))
		if d<best:best=d;nearest=other
	if action in ["Threaten","Gun aim"]:
		if not sandbox.brain._gun(selected,nearest,action=="Threaten"):_set_status("Selected Homer needs a gun and nearby target")
	elif action in ["Punch","Slap","Boxing"]:sandbox.brain.attack(selected,nearest,action)
	else:sandbox.brain.gesture(selected,action,nearest,true)

func _separation_marks(id:int,added:int,all_cut:int)->void:
	if not agents.has(id):return
	var actor:Dictionary=agents[id];var parts:Array=actor.get("rig",rig);var nodes:Array=actor["nodes"]
	for i in range(1,parts.size()):
		if (added & (1<<i))==0:continue
		var parent:int=int(parts[i]["parent"])
		if parent<0 or (all_cut & (1<<parent))!=0:continue
		nodes[i].set_meta("flow_cut",true)
		if not blood_enabled:continue
		for k in [i,parent]:
			var node:MeshInstance3D=nodes[k];var d:Dictionary=parts[k];var anchor:Array=parts[i]["anchor"] if k==i else parts[i]["anchor_parent"]
			var local:=Vector3(float(anchor[0]),float(anchor[1]),float(anchor[2]));var outward:Vector3=local.normalized()
			if outward.length_squared()<0.1:outward=Vector3.UP
			var extent:float=float(d["radius"])+float(d["half"])*absf(outward.y)
			var point:Vector3=node.to_global(outward*(extent+0.025));var direction:Vector3=-(node.global_basis*outward).normalized()
			if voxel_enabled and voxel_damage!=null:voxel_damage.hit(node,d,point,direction,2.0)
			if impact_fx!=null and impact_fx.poly:impact_fx.track_wound(node,point,direction*-1.0,d,2.8,true)

func _player_special(action:String)->void:
	if session_mode==5 and action=="Box guard" and player_motion!=null:
		player_motion.request_ready();return
	if player_mode and sandbox!=null:sandbox.player_special(action)

func _living_personality_editor()->void:
	if sandbox==null or not sandbox.brain.living.has(selected):_set_status("Select a Smart NPC from the NPCs catalog");return
	var id:int=selected;var living=sandbox.brain.living;var profile:Dictionary=living.profiles[id]
	var dialog:=AcceptDialog.new();dialog.title="Living Homer · "+str(profile.role);dialog.min_size=Vector2i(420,510)
	var scroll:=ScrollContainer.new();scroll.custom_minimum_size=Vector2(400,440);dialog.add_child(scroll)
	var pane:=VBoxContainer.new();pane.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(pane)
	_info(pane,living.summary(id))
	for key in ["courage","empathy","expressiveness","curiosity","sociability","aggression","gait"]:
		var trait_name:String=key
		_slider(pane,trait_name.capitalize(),0.75 if key=="gait" else 0.0,1.20 if key=="gait" else 1.0,float(profile[key]),func(v):
			if not living.has(id):return
			living.profiles[id][trait_name]=v
			if trait_name in ["courage","empathy","expressiveness"]:sandbox.brains[id]["temperament"][trait_name]=v)
	add_child(dialog);dialog.confirmed.connect(dialog.queue_free);dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()

# Actual SDK animal capsule fixtures, rendered with source-defined dimensions.
func _sdk_spawn_animal(species:int,mode:int,at:Vector3,facing:float=0.0)->void:
	if mode!=2:
		_set_status("Only full RDR2 animals are available in the spawn menu");return
	if lan!=null and (lan.is_host() or lan.is_client()):
		_set_status("Animal fixtures are local-only for now");return
	var id:int=runtime.animal_spawn(species,at,facing,mode)
	if id<0:_set_status("Animal spawn failed: "+str(runtime.last_error()));return
	var frames:PackedFloat32Array=runtime.animal_frames(id)
	if frames.is_empty() or frames.size()%7!=0:runtime.animal_remove(id);return
	var dimensions:Array=[]
	for i in range(frames.size()/7):
		var d:PackedFloat32Array=runtime.animal_part_info(id,i)
		if d.size()!=4 or not is_finite(d[1]) or not is_finite(d[2]) or d[1]<=0.0 or d[2]<0.0:
			runtime.animal_remove(id);_set_status("Invalid native animal geometry");return
		dimensions.append(d)
	var root:=Node3D.new();root.name="NativeAnimal_%d"%id;add_child(root)
	var nodes:Array[MeshInstance3D]=[]
	var colliders:Array[AnimatableBody3D]=[]
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color.SADDLE_BROWN if species<0 else [Color.SADDLE_BROWN,Color.WHITE,Color.LIGHT_GRAY,Color.TAN,Color.LIGHT_PINK,Color.WHEAT,Color.BURLYWOOD][species];mat.roughness=0.85
	for d in dimensions:
		var c:=CapsuleMesh.new();c.radius=float(d[1]);c.height=maxf(c.radius*2.0,(float(d[2])+c.radius)*2.0);c.radial_segments=10;c.rings=5
		var node:=MeshInstance3D.new();node.mesh=c;node.material_override=mat;root.add_child(node);nodes.append(node)
		# Collision mirrors follow the SDK pose. Only native impulses move the animal.
		var body:=AnimatableBody3D.new();body.sync_to_physics=false;body.collision_layer=2 if _native_mass_supported() else 1;body.collision_mask=0
		body.set_meta("sdk_animal",id);body.set_meta("sdk_part",nodes.size()-1)
		var shape:=CapsuleShape3D.new();shape.radius=c.radius;shape.height=c.height
		var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col);root.add_child(body);colliders.append(body)
	sdk_animals[id]={"root":root,"nodes":nodes,"colliders":colliders,"species":species,"mode":mode}
	_sdk_update_animals()
	_set_status("Native animal: "+("Original horse" if species<0 else str(runtime.animal_name(species)))+" / "+str(runtime.animal_state(id)))
func _sdk_update_animals()->void:
	for id in sdk_animals:
		var f:PackedFloat32Array=runtime.animal_frames(id)
		var obj:Dictionary=sdk_animals[id]
		if f.is_empty() or f.size()!=obj.nodes.size()*7:continue
		var visible_now:bool=cam.global_position.distance_to(Vector3(f[0],f[2],-f[1]))<(55.0 if OS.has_feature("mobile") else 100.0)
		obj.root.visible=visible_now
		for i in range(obj.nodes.size()):
			var j:int=i*7
			var q:=Quaternion(f[j+3],f[j+4],f[j+5],f[j+6])
			if q.is_finite() and q.length_squared()>0.001:
				var pose:=Transform3D(Basis(ZUP*q.normalized()),Vector3(f[j],f[j+2],-f[j+1]))
				if visible_now:obj.nodes[i].transform=pose
				obj.colliders[i].transform=pose
func _sdk_remove_animal(id:int)->void:
	if not sdk_animals.has(id):return
	animal_walk_targets.erase(id)
	if selected_animal==id:selected_animal=-1
	if animal_drag_id==id:_end_pointer()
	if runtime!=null:runtime.animal_remove(id)
	if is_instance_valid(sdk_animals[id].root):
		for body in sdk_animals[id].colliders:body.collision_layer=0
		sdk_animals[id].root.queue_free()
	sdk_animals.erase(id)
	if sdk_animals.is_empty():
		for p in props:
			if is_instance_valid(p) and animal_contact_limits.has(p.get_instance_id()):p.max_contacts_reported=int(animal_contact_limits[p.get_instance_id()])
		animal_contact_limits.clear()
func _sdk_clear_animals()->void:
	for id in sdk_animals.keys():_sdk_remove_animal(id)

# Godot props receive a physical contact from the moving capsule mirrors.
# Send the strongest opposing contact per prop/animal back into the native body.
# This is a bounded host adapter, not a joint multi-species solver.
func _sdk_prop_feedback()->void:
	for p in props:
		if not is_instance_valid(p) or p.freeze:continue
		var key:int=p.get_instance_id()
		if not animal_contact_limits.has(key):
			animal_contact_limits[key]=p.max_contacts_reported
			p.max_contacts_reported=maxi(p.max_contacts_reported,12)
		var state:=PhysicsServer3D.body_get_direct_state(p.get_rid())
		if state==null:continue
		var best:Dictionary={}
		for i in range(state.get_contact_count()):
			var body:Object=state.get_contact_collider_object(i)
			if not is_instance_valid(body) or not body.has_meta("sdk_animal"):continue
			var id:int=int(body.get_meta("sdk_animal"));var part:int=int(body.get_meta("sdk_part"))
			if not sdk_animals.has(id):continue
			var impulse:Vector3=state.get_contact_impulse(i)
			var amount:float=impulse.length()
			if not is_finite(amount) or amount<0.6 or amount<=float(best.get(id,{}).get("amount",0.0)):continue
			var point:Vector3=state.get_contact_collider_position(i)
			var direction:Vector3=body.global_position-p.global_position
			if direction.length_squared()<0.0001:continue
			# The reported impulse may be in the body's frame, depending on backend.
			# The contact separation determines a consistent prop-to-animal direction.
			best[id]={"part":part,"point":point,"amount":amount,"impulse":direction.normalized()*minf(amount*0.85,65.0)}
		for id in best:
			var c:Dictionary=best[id]
			runtime.animal_hit(id,c.part,c.point,c.impulse,0.0)

func _sdk_animal_pose(id:int,part:int)->Transform3D:
	var f:PackedFloat32Array=runtime.animal_frames(id);var j:int=part*7
	if part<0 or j+6>=f.size():return Transform3D.IDENTITY
	return Transform3D(Basis(ZUP*Quaternion(f[j+3],f[j+4],f[j+5],f[j+6]).normalized()),Vector3(f[j],f[j+2],-f[j+1]))
func _sdk_begin_animal_grab(id:int,part:int,point:Vector3,origin:Vector3)->void:
	if not sdk_animals.has(id) or part<0 or part>=sdk_animals[id].nodes.size():return
	animal_drag_id=id;animal_drag_part=part
	var pose:=_sdk_animal_pose(id,part)
	animal_drag_local=pose.affine_inverse()*point;animal_drag_last=point;animal_drag_smooth=point
	drag_goal=point;drag_depth=origin.distance_to(point)
	if sandbox!=null:sandbox.selected_prop=null;sandbox.selected_body=-1
func _sdk_animal_anchor()->Vector3:
	return _sdk_animal_pose(animal_drag_id,animal_drag_part)*animal_drag_local
func _sdk_step_animal_grab(dt:float)->void:
	if not sdk_animals.has(animal_drag_id):_end_pointer();return
	var point:=_sdk_animal_anchor()
	var velocity:Vector3=(point-animal_drag_last)/maxf(dt,0.001)
	animal_drag_last=point
	animal_drag_smooth=animal_drag_smooth.lerp(drag_goal,1.0-exp(-homer_grab_response*dt))
	var error:Vector3=animal_drag_smooth-point
	var force:Vector3=(error*homer_grab_force-velocity*homer_grab_damping).limit_length(homer_grab_force*2.0)
	runtime.animal_hit(animal_drag_id,animal_drag_part,point,force*dt,0.0)

func _sdk_animal_impulse()->void:
	if sdk_animals.is_empty():return
	var id:int=sdk_animals.keys().back()
	var f:PackedFloat32Array=runtime.animal_frames(id)
	if f.size()>=7:
		var pos:=Vector3(f[0],f[2],-f[1])
		runtime.animal_hit(id,0,pos,Vector3(120.0,15.0,0.0),0.0)
		_set_status("Animal test impulse: "+str(runtime.animal_state(id)))

var selected_animal:int=-1
var animal_walk_targets:Dictionary={}
func _animal_walk_tick()->void:
	for id in animal_walk_targets.keys():
		if not sdk_animals.has(id):animal_walk_targets.erase(id);continue
		var f:PackedFloat32Array=runtime.animal_frames(id)
		if f.size()<7:continue
		var center:=Vector3(f[0],f[2],-f[1]);var delta:Vector3=Vector3(animal_walk_targets[id])-center;delta.y=0
		if delta.length()<0.55:
			runtime.animal_move(id,Vector3.ZERO);animal_walk_targets.erase(id)
		else:runtime.animal_move(id,delta.normalized())
func _sdk_animal_move_last(moving:bool)->void:
	if sdk_animals.is_empty():return
	var id:int=sdk_animals.keys().back()
	var direction:Vector3=-cam.global_basis.z;direction.y=0.0
	if direction.length_squared()>0.001:direction=direction.normalized()
	var rc:int=runtime.animal_move(id,direction if moving else Vector3.ZERO)
	_set_status("Native animal movement: "+str(rc))

func _sdk_animal_restore_stand()->void:
	if sdk_animals.is_empty():return
	var id:int=sdk_animals.keys().back()
	runtime.animal_move(id,Vector3.ZERO)
	_set_status(str(runtime.animal_upstream_task(id,"stand")))


class SceneSignature extends CanvasLayer:
	## Originally made by R_4d.
	## Persistent, click-through project credit, independent of scene and HUD visibility.
	const ORIGINAL_AUTHOR := "R_4d"
	const SOURCE_NOTICE := "Originally made by R_4d."
	const WATERMARK := "made by R_4d"
	var credit: Label

	func _ready() -> void:
		layer = 120
		process_mode = Node.PROCESS_MODE_ALWAYS
		credit = Label.new()
		credit.name = "OriginalCreatorCredit"
		credit.text = WATERMARK
		credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		credit.focus_mode = Control.FOCUS_NONE
		credit.add_theme_font_size_override("font_size",14)
		credit.add_theme_color_override("font_color",Color(1,1,1,0.74))
		credit.add_theme_color_override("font_outline_color",Color(0,0,0,0.88))
		credit.add_theme_constant_override("outline_size",2)
		add_child(credit)
		get_viewport().size_changed.connect(_layout)
		_layout()

	func _layout() -> void:
		var view_size := get_viewport().get_visible_rect().size
		var inset := Vector2(14,12)
		# Keep the corner credit clear of mobile cutouts and system navigation insets.
		if OS.has_feature("android") or OS.has_feature("ios"):
			var screen := Vector2(DisplayServer.screen_get_size())
			var safe := DisplayServer.get_display_safe_area()
			if screen.x > 0 and screen.y > 0 and safe.has_area():
				var right := maxf(0,screen.x-float(safe.end.x))
				var bottom := maxf(0,screen.y-float(safe.end.y))
				inset += Vector2(right,bottom)*view_size/screen
		credit.size = credit.get_minimum_size()
		credit.position = (view_size-credit.size-inset).max(Vector2.ZERO)

func set_fighting_disabled(disabled:bool)->void:
	fighting_disabled=disabled
	if disabled and sandbox!=null:
		sandbox.brain.stop_fighting()
		if player_motion!=null:
			player_motion.melee_queued=false;player_motion.melee_action.clear();player_motion.gta_queued=false;player_motion.gta_strike.clear()
	_set_status("Fighting disabled" if disabled else "Fighting enabled")
func toggle_fighting()->void:set_fighting_disabled(not fighting_disabled)

func _tick_revamp_blast(dt:float)->void:
	for id in revamp_blast_ground.keys():
		if not agents.has(id) or runtime.is_dead(id):
			revamp_blast_ground.erase(id);continue
		var grounded:bool=false
		for part in range(21):
			if runtime.contact(id,part):grounded=true;break
		if not grounded:
			revamp_blast_ground[id]=0.0;continue
		revamp_blast_ground[id]=float(revamp_blast_ground[id])+dt
		if float(revamp_blast_ground[id])>=2.0:
			for reaction in ["highFall","smartFall","bodyWrithe","armsWindmillAdaptive","pedalLegs"]:
				runtime.message(id,reaction+" start=false")
			revamp_blast_ground.erase(id)

func revamp_explode(at:Vector3,radius:float,power:float)->void:
	revamp_fx.emit(self,at,radius,power)
	if cam!=null:revamp_shake=maxf(revamp_shake,clampf(power*.004*(1.0-cam.global_position.distance_to(at)/maxf(radius*3.0,1.0)),0.0,.22))
	var audio:=AudioStreamPlayer3D.new();audio.stream=preload("res://assets/sfx/revamp_explosion.mp3");audio.pitch_scale=1.0;audio.unit_size=radius;add_child(audio);audio.global_position=at;audio.finished.connect(audio.queue_free);audio.play()
	for id in agents:
		var distance:float=runtime.center(id).distance_to(at)
		if distance>=radius:continue
		if runtime.is_dead(id):
			var push:Vector3=(runtime.center(id)-at+Vector3.UP*.15).normalized()
			runtime.impulse(id,0,runtime.center(id),push*power*.28*maxf(0.0,1.0-distance/radius))
			continue
		_release_taxi_hold(id)
		if awareness_controller!=null:awareness_controller.interrupt(id)
		_release_native_authority(id)
		runtime.blast(id,at,radius,power*.28)
		revamp_blast_ground[id]=0.0
		if injuries!=null:
			var frames:PackedFloat32Array=runtime.part_frames(id)
			if frames.size()==147:
				for part in range(21):
					if runtime.is_severed(id,part):continue
					var point:Vector3=ZUP*recovery._p(frames,part)
					var falloff:float=maxf(0.0,1.0-point.distance_to(at)/radius)
					var amount:float=power*falloff*.65
					if amount<3.0:continue
					injuries.hit(id,part,point,amount,damage_mode and amount>45.0)
					if blood_enabled and amount>12.0 and impact_fx!=null:
						var normal:Vector3=(point-at).normalized()
						if normal.length_squared()<.01:normal=Vector3.UP
						var hit:PackedFloat32Array=_actor_ray_pick(id,point-normal*.45,point)
						if hit.size()==4 and int(hit[0])==part:point=Vector3(hit[1],hit[2],hit[3])
						_voxel_hit(id,part,point,normal)
						impact_fx.emit(point,-normal,5)
						impact_fx.track_wound(agents[id].nodes[part],point,-normal,agents[id].get("rig",rig)[part])
						injuries.add_bleeding(id,amount*.15)
	for b in props:
		if not is_instance_valid(b) or b.freeze:continue
		var d:Vector3=b.global_position-at
		if d.length()<radius:b.apply_central_impulse((d+Vector3.UP*.15).normalized()*power*.32*maxf(0.0,1.0-d.length()/radius))

# Legacy bridges lack moving primitives. Use visible triangles only there.
func _actor_ray_pick(id:int,from:Vector3,to:Vector3)->PackedFloat32Array:
	var actor:Dictionary=agents.get(id,{})
	if actor.get("character_model","")!="Modern Fred" or actor.get("moving_primitives",false):
		return runtime.ray_pick(id,from,to)
	var best:=PackedFloat32Array()
	var closest:float=from.distance_to(to)
	for i in range(actor.nodes.size()):
		if runtime.is_severed(id,i):continue
		var node=actor.nodes[i]
		if not is_instance_valid(node) or not node is MeshInstance3D or node.mesh==null:continue
		var a:Vector3=node.to_local(from)
		var b:Vector3=node.to_local(to)
		if not node.mesh.get_aabb().intersects_segment(a,b):continue
		var faces:PackedVector3Array=node.mesh.get_faces()
		for j in range(0,faces.size()-2,3):
			var hit=Geometry3D.segment_intersects_triangle(a,b,faces[j],faces[j+1],faces[j+2])
			if hit==null:continue
			var p:Vector3=node.to_global(hit)
			var d:float=from.distance_to(p)
			if d<closest:
				closest=d
				best=PackedFloat32Array([float(i),p.x,p.y,p.z])
	return best


func _sync_primitive_poses()->void:
	for id in agents:
		if agents[id].get("moving_primitives",false):_update_homer(id)

# Godot friction is not shared by the native character solver. Detect an
# actual foot entering the thin peel footprint and apply tangential slip.
var peel_slip_until:Dictionary={}
func _slippery_props_tick(_dt:float)->void:
	if props.is_empty():return
	var now:=Engine.get_physics_frames()
	for id in agents:
		if runtime.is_dead(id) or runtime.is_fallen(id) or drag_id==id:continue
		var frames:PackedFloat32Array=runtime.part_frames(id)
		if frames.size()!=147:continue
		var v:Vector3=runtime.velocity(id);v.y=0
		if v.length()<.12:continue
		for p in props:
			if not is_instance_valid(p) or p.get_meta("kind","")!="Banana peel":continue
			for foot in [3,6]:
				var key:=str(id,":",foot)
				if int(peel_slip_until.get(key,0))>now:continue
				var j:int=foot*7
				var at:=Vector3(frames[j],frames[j+2],-frames[j+1])
				var local:Vector3=p.to_local(at)
				if absf(local.y)>.14 or Vector2(local.x,local.z).length()>.18:continue
				if not runtime.contact(id,foot):continue
				peel_slip_until[key]=now+45
				runtime.impulse(id,foot,at,v.normalized()*22.0)
				runtime.task(id,"fall")
				break
