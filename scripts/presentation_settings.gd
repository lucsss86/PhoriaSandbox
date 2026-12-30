extends RefCounted
## Persistent frontend preferences. No gameplay simulation or animation data is owned here.
const PATH="user://delirium-presentation.cfg"
const GROUPS={
	"Graphics": [
		["ui_blur","Frosted UI background blur",true],
		["ambient","Ambient fill",0.46,0.0,1.0,0.01], ["sun","Key light intensity",0.77,0.0,2.0,0.01], ["fill","Fill light intensity",0.17,0.0,0.8,0.01], ["elevation","Sun elevation",48.0,15.0,80.0,1.0], ["azimuth","Sun azimuth",-38.0,-180.0,180.0,1.0],
		["floor","Floor lightness",0.80,0.35,1.0,0.01], ["background","Background lightness",0.94,0.4,1.0,0.01], ["roughness","Body roughness",0.90,0.1,1.0,0.01], ["specular","Body specular",0.15,0.0,1.0,0.01],
		["shadows","Projected shadows",true], ["contact","Contact shadows",true], ["shadow_blur","Shadow softness",1.8,0.0,5.0,0.1], ["shadow_bias","Shadow bias",0.045,0.0,0.2,0.005], ["normal_bias","Shadow normal bias",0.35,0.0,2.0,0.05], ["shadow_distance","Shadow distance",24.0,10.0,100.0,1.0], ["contact_opacity","Contact shadow opacity",0.88,0.0,1.0,0.01], ["contact_body","Body contact size",1.0,0.25,2.5,0.05], ["contact_foot","Foot contact size",1.0,0.25,2.5,0.05], ["contact_prop","Prop contact size",1.0,0.25,2.5,0.05], ["contact_fade","Contact height fade",1.0,0.1,2.0,0.05], ["contact_offset","Contact shadow offset",1.0,0.0,2.0,0.05], ["contact_height","Contact height range",1.0,0.25,2.0,0.05], ["grid","Floor grid",true],["clouds","Sky cloud coverage",0.55,0.0,1.0,0.01],["outdoor_sky","Blue gradient sky",true], ["fog","Distance fog",false], ["ssao","Screen-space ambient occlusion",true], ["msaa","4x MSAA",false]],
	"Quality": [["pc_performance","Low-cost PC graphics (NoAVX default)",false],["vignette","Vignette",true],["shadow_atlas","Projected shadow resolution (0 default, 1 low, 2 medium, 3 high)",0.0,0.0,3.0,1.0],["texture_mip_bias","Texture quality (lower = sharper)",0.0,-0.5,2.0,0.25],["quality_mesh_lod","Mesh detail (lower = finer)",1.0,0.5,4.0,0.25],["quality_anisotropy","Texture anisotropy (0 default, 1 2x, 2 4x, 3 8x, 4 16x)",0.0,0.0,4.0,1.0],["render_scale","3D resolution scale",1.0,0.6,1.0,0.05],["fps","Frame limit",60.0,30.0,120.0,15.0],["vsync","VSync",true]],
	"Controls": [["camera_sensitivity","Camera sensitivity",1.0,0.25,2.0,0.01],["invert_camera_x","Invert horizontal camera",false],["invert_camera_y","Invert vertical camera",false],["freecam_speed","Freecam speed",4.5,0.5,20.0,0.1],["fov","Field of view",55.0,35.0,90.0,1.0],["mobile_controls_enabled","Touch controls",true],["touch_size","Touch button size (%)",50.0,1.0,100.0,1.0],["touch_opacity","Touch opacity",0.72,0.35,1.0,0.01],["touch_left","Left-handed controls",false],["dock_width","In-game dock width",340.0,340.0,480.0,5.0]],
	"Physics": [["strength","Push impulse",35.0,5.0,180.0,1.0],["strength_scale","Muscle strength",1.0,0.3,2.5,0.01],["speed","Simulation time scale",1.0,0.0625,4.0,0.0625],["prop_traction","Prop foot grip",1.0,0.0,1.5,0.05],["grab_spring","Prop grab spring",40.0,5.0,150.0,1.0],["grab_damping","Prop grab damping",9.0,0.0,40.0,1.0],["grab_max","Grab force cap",25.0,5.0,100.0,1.0],["homer_grab_force","Homer grab force",420.0,50.0,1000.0,10.0],["homer_grab_response","Homer grab response",18.0,2.0,45.0,1.0],["homer_grab_damping","Homer grab damping",24.0,2.0,60.0,1.0],["grab_length","Homer leash slack",0.045,0.015,0.5,0.005],["grab_soft","Compliant Homer grab",true],["taxi_hold_strength","Taxi grip strength",600.0,80.0,1200.0,10.0],["taxi_hold_reach","Taxi grip reach",1.0,0.45,1.35,0.01],["taxi_hold_duration","Taxi hold time",15.0,2.0,30.0,0.5]],
	"Reactions": [["auto_recovery","Automatic animated get-up",true],["automatic_freefall","Automatic freefall",true],["freefall_height","Freefall height",1.75,0.5,8.0,0.05],["freefall_speed","Freefall speed",2.2,0.5,10.0,0.1],["injuries","AI native muscle recovery / pain",true],["gta_tase_time","Electrocution duration",2.0,0.5,10.0,0.1]],
	"AI": [["ai_enabled","Autonomous AI",true],["social","Social interactions",true],["fear_enabled","Fear and fleeing",true],["threats_enabled","Dynamic threat responses",true],["hearing","Hear gunfire",true],["surrender","Surrender and pleading",true],["threat_reactions","Emotional gestures",true],["gun_pickup","Weapon pickups",true],["aggression","Team aggression",0.65,0.0,1.0,0.01],["walk_pace","Physical walking pace",1.0,0.35,1.0,0.01],["emotional_memory","Emotional memories",true],["witness_reactions","Witness personalities",true],["bandit_threats","Bandit witness conflicts",true],["use_learned","Use optional walk.net",false]],
	"Gameplay": [["violence_level","Violence level",0.0,0.0,2.0,1.0],["dismemberment_enabled","Allow dismemberment",true],["blood_enabled","Blood effects",true],["voxel_enabled","Voxel damage",true],["damage_mode","Damage enabled",true],["gun_two_hands","Two-handed weapons",true],["gun_aim_strength","Weapon aim strength",0.94,0.0,1.0,0.01],["combat_pace","Combat animation pace",2.0,0.8,3.5,0.05],["shot_force","Shot impulse",140.0,10.0,800.0,5.0],["reduced_shot_force","Reduced native shot force",false],["fire_voxel","Voxel fire",true],["fire_smoke","Fire smoke",true],["fire_radius","Fire radius",1.2,0.2,1.5,0.05],["fire_duration","Burn time",6.0,2.0,30.0,0.5]],
	"Experimental Updates": [["christmas_theme","Christmas theme",true],["revamp_spine_anchor","Physical spine anchor (experimental)",true],["opti_full_graphics","Keep full mobile graphics",true],["opti_show_cpu","Performance overlay",false],["optimized_rendering","Optimized rendering",true],["experimental_ui","Experimental outline UI",true],["poly_blood","Low-poly fluid effects",true],["poly_wounds","Low-poly wound marks",true]],
	"Audio": [["master_volume","Master volume",1.0,0.0,1.0,0.01],["gun_audio_db","Gun audio (dB)",-12.0,-40.0,0.0,1.0],["voice_enabled","Homer voices",true],["voice_volume","Voice volume (dB)",-12.0,-30.0,0.0,1.0]],
	"General": [["menu_animation","Menu entrance animations",true],["homer_animation","Menu Fred wave",true]]}
# Original Playroom 0.9.3 palette and sun; light energy is a Godot approximation.
const PLAYROOM_DEFAULTS={"ambient":0.12,"sun":0.82,"fill":0.0,"elevation":59.0,"azimuth":56.3,"floor":0.59,"background":0.79,"roughness":0.60,"specular":0.50,"shadows":true,"contact":false,"ssao":false,"shadow_blur":1.0,"shadow_bias":0.12,"normal_bias":1.0,"shadow_distance":18.0,"grid":true,"outdoor_sky":true,"fog":false,"msaa":true}
const STYLE_NAMES=["Basic","0.9.3 Playroom","Pastel Playroom","Euphoria Studio"]
const SHOWCASE_DEFAULTS={"ambient":0.68,"sun":0.58,"fill":0.0,"floor":0.80,"background":0.88,"roughness":1.0,"specular":0.0,"shadows":false,"contact":true,"contact_opacity":0.35,"ssao":false,"msaa":false,"outdoor_sky":false,"fog":false,"grid":false,"ui_blur":false}
const STUDIO_STYLE=3
const STUDIO_AO_RADIUS=0.20
const STUDIO_AO_STRENGTH=1.95
const STUDIO_AO_MAX_DARKNESS=0.17
const STUDIO_DEFAULTS={"ambient":0.46,"sun":0.77,"fill":0.17,"elevation":75.0,"azimuth":-15.0,"floor":1.0,"background":1.0,"roughness":1.0,"specular":0.0,"shadows":false,"ssao":false,"contact":false,"contact_opacity":0.18,"contact_prop":1.35,"contact_height":1.0,"contact_fade":1.0,"grid":true,"outdoor_sky":false,"fog":false,"msaa":false,"ui_blur":false}
var shader_styles=preload("res://scripts/shader_styles.gd").new()
var _spatial_style:ShaderMaterial
var _studio_receiver_style:ShaderMaterial
var _studio_grid_ao:ShaderMaterial
var _style_root:Node
var _target_styles:Dictionary={}
var _original_overlays:Dictionary={}
var _styled_meshes:Dictionary={}
func style_names()->Array:
	var names:Array=STYLE_NAMES.duplicate()
	for d in shader_styles.entries:names.append(d.name)
	return names
const PASTEL_DEFAULTS={"ambient":0.38,"sun":0.82,"fill":0.10,"elevation":53.0,"azimuth":-38.0,"floor":0.82,"background":0.92,"roughness":0.88,"specular":0.14,"shadows":true,"contact":true,"ssao":false,"shadow_blur":1.25,"shadow_bias":0.065,"normal_bias":0.55,"shadow_distance":24.0,"contact_opacity":0.36,"contact_body":0.80,"contact_foot":0.80,"contact_prop":0.85,"grid":true,"clouds":0.0,"outdoor_sky":true,"fog":false,"msaa":true}
const BASEPLATE_MAPS=["Room","Empty","Showcase plaza","Industrial yard","Tower and stairs","Large city block","Training campus","Metro district XL","Freight terminal XL","Adventure campus XL","Stairs","High ledge","Low wall","Railing","Street","Wall","Ledge","Obstacle course","Ramp","Delirium Skate District","Skate park geometry","Sky towers XL","Mega ramps XL","Ramp complex XL"]
const BLOCK_PALETTE=[Color("#db8849"),Color("#efb47f"),Color("#a95b32"),Color("#a9a9aa"),Color("#74777b"),Color("#d8d8da")]
var values:Dictionary={}
var awareness_defaults:Dictionary={}
var _quality_shadow_size:int=-1
var _quality_initial_anisotropy:int=-1
var mobile_profile:bool=OS.has_feature("mobile")
func _init(use_mobile:bool=OS.has_feature("mobile"))->void:
	mobile_profile=use_mobile
	reset()
	var cfg:=ConfigFile.new()
	if cfg.load(PATH)==OK:
		for key in values:
			var v:Variant=cfg.get_value("preferences",key,values[key])
			if typeof(v)==typeof(values[key]) or (v is float and values[key] is int):values[key]=v
		# Enable camera-spatial optimization once for older installs.
		if int(cfg.get_value("meta","camera_visibility_revision",0))<1:values.optimized_rendering=true
		# Old builds stored the multiplier, not a percentage.
		if int(cfg.get_value("meta","touch_size_percent_revision",0))<1 and cfg.has_section_key("preferences","touch_size"):
			values.touch_size=clampf(float(cfg.get_value("preferences","touch_size",1.0))*50.0,1.0,100.0)
		values.touch_size=clampf(float(values.touch_size),1.0,100.0)
		values.graphics_style=clampi(int(cfg.get_value("preferences","graphics_style",1 if bool(cfg.get_value("preferences","playroom_look",false)) else STUDIO_STYLE)),0,style_names().size()-1)
		if int(cfg.get_value("meta","style_revision",0))<1 and int(values.graphics_style)>=3:values.graphics_style=3
		var saved_id:String=str(cfg.get_value("preferences","shader_style_id",""))
		if not saved_id.is_empty():
			values.graphics_style=0
			for i in range(shader_styles.entries.size()):
				if shader_styles.entries[i].id==saved_id:values.graphics_style=i+STYLE_NAMES.size();break
		values.playroom_look=int(values.graphics_style)==1
		# Migrate only prior defaults, retaining intentional custom graphics settings.
		if int(cfg.get_value("meta","outdoor_revision",0))<1:
			for k in {"ambient":[0.48,0.57],"sun":[0.86,0.98],"floor":[0.84,0.91],"grid":[false,true]}:
				var pair:Array={"ambient":[0.48,0.57],"sun":[0.86,0.98],"floor":[0.84,0.91],"grid":[false,true]}[k]
				if values[k]==pair[0]:values[k]=pair[1]
		if int(cfg.get_value("meta","shadow_revision",0))<1:
			for k in {"shadow_blur":[2.2,1.6],"shadow_bias":[0.045,0.08],"normal_bias":[0.35,0.65],"shadow_distance":[32.0,24.0]}:
				var pair:Array={"shadow_blur":[2.2,1.6],"shadow_bias":[0.045,0.08],"normal_bias":[0.35,0.65],"shadow_distance":[32.0,24.0]}[k]
				if is_equal_approx(float(values[k]),float(pair[0])):values[k]=pair[1]
		if int(cfg.get_value("meta","contact_revision",0))<1:
			# Repair defaults introduced by Bright Combat; preserve other custom choices.
			var prior:int=int(cfg.get_value("meta","playroom_revision",0))
			if prior>0:
				for k in {"floor":[.70,.80],"background":[.86,.94],"grid":[false,true],"outdoor_sky":[false,true]}:
					var pair:Array={"floor":[.70,.80],"background":[.86,.94],"grid":[false,true],"outdoor_sky":[false,true]}[k]
					if values[k]==pair[0]:values[k]=pair[1]
			var defaults:Dictionary={"floor":[.91,.80],"ambient":[.50,.64,.57,.46],"sun":[.72,.86,.98,1.03,.77],"fill":[.18,.28,.22,.20,.17],"shadow_blur":[3.0,1.6,1.0,1.8],"shadow_bias":[.08,.045],"normal_bias":[.65,.35],"contact_opacity":[.52,.60,.88],"contact_body":[1.35,1.0]}
			for k in defaults:
				if values[k] in defaults[k]:values[k]=defaults[k][-1]
			values.ssao=true
		# Previous mobile builds forcibly disabled AO. Restore it once, then honor user toggles.
		if mobile_profile and int(cfg.get_value("meta","mobile_shading_revision",0))<1:
			values.ssao=true
			# Retune only inherited graphics defaults, not custom values.
			for k in {"ambient":[0.46,0.36],"sun":[0.77,0.60],"fill":[0.17,0.14],"shadow_bias":[0.045,0.09],"normal_bias":[0.35,0.65]}:
				var pair:Array={"ambient":[0.46,0.36],"sun":[0.77,0.60],"fill":[0.17,0.14],"shadow_bias":[0.045,0.09],"normal_bias":[0.35,0.65]}[k]
				if is_equal_approx(float(values[k]),float(pair[0])):values[k]=pair[1]
func style_index()->int:return clampi(int(values.get("graphics_style",STUDIO_STYLE)),0,style_names().size()-1)
func select_style(index:int)->void:
	values.graphics_style=clampi(index,0,style_names().size()-1);values.playroom_look=style_index()==1
	values.shader_style_id=shader_styles.entries[style_index()-STYLE_NAMES.size()].id if style_index()>=STYLE_NAMES.size() else ""
func graphics_value(key:String)->Variant:
	var value:Variant=_graphics_value_base(key)
	if OS.has_feature("web") and key in ["ssao","msaa","contact","ui_blur"]:
		return bool(values.get(key,false))
	if pc_performance_enabled():
		match key:
			"ssao","msaa","ui_blur","contact":return false
			"render_scale":return minf(float(value),0.75)
			"shadow_atlas":return 1
			"shadow_distance":return minf(float(value),18.0)
			"quality_mesh_lod":return maxf(float(value),2.0)
			"quality_anisotropy":return 1
	if mobile_profile and key=="render_scale" and not bool(values.get("opti_full_graphics",true)):
		return minf(float(value),0.90)
	return value
func pc_performance_enabled()->bool:
	return not mobile_profile and bool(values.get("pc_performance",false))
func _style_environment()->Dictionary:
	return shader_styles.environment_for(style_index()-STYLE_NAMES.size())
func _graphics_value_base(key:String)->Variant:
	var custom:Dictionary=_style_environment()
	var graphics:Variant=custom.get("graphics",{})
	if graphics is Dictionary and graphics.has(key) and values.has(key) and GROUPS.Graphics.any(func(row):return row[0]==key):
		var v:Variant=graphics[key]
		var original:Variant=values[key]
		if original is bool and v is bool:return v
		if (original is float or original is int) and (v is float or v is int):
			for group in [GROUPS.Graphics]:
				for row in group:
					if row[0]==key and row.size()>=5:return clampf(float(v),float(row[3]),float(row[4]))

	if key=="playroom_look":return style_index()==1
	if key=="ssao" and is_soft_studio():return bool(values.get("ssao",true))
	var preset:Dictionary=PLAYROOM_DEFAULTS if style_index()==1 else PASTEL_DEFAULTS if style_index()==2 else STUDIO_DEFAULTS if is_soft_studio() else {}
	if preset.has(key):
		if mobile_profile and key=="msaa":return false
		if mobile_profile and style_index()==2 and key=="shadow_distance":return 16.0
		return preset[key]
	return values.get(key)
func is_soft_studio()->bool:return style_index()==STUDIO_STYLE
func baseplate_color(p:Vector3,size:Vector3)->Color:
	# Stairs/platforms use neutral shades; rails and barriers use warm accents.
	var thin:bool=minf(size.x,size.z)<0.55
	var low:bool=size.y<0.50
	var slender:bool=maxf(size.x,size.z)<1.0
	if thin and not slender and size.y>0.50:return BLOCK_PALETTE[0 if size.y<1.5 else 1]
	if slender and size.y>0.9:return BLOCK_PALETTE[2]
	if low:return BLOCK_PALETTE[5]
	if size.y>3.0:return BLOCK_PALETTE[4 if posmod(roundi(p.x/10.0+p.z/10.0),3)==0 else 3]
	if size.x<2.8 and size.z<2.8:return BLOCK_PALETTE[posmod(roundi(p.x+p.z),3)]
	return BLOCK_PALETTE[3]
func apply_filter(image:TextureRect)->void:
	if not is_instance_valid(image):return
	var mat:ShaderMaterial
	if style_index()==2:
		mat=ShaderMaterial.new()
		mat.shader=preload("res://assets/showcase/pastel_filter.gdshader")
	elif style_index()>=STYLE_NAMES.size():
		mat=shader_styles.material_for(style_index()-STYLE_NAMES.size(),"canvas_item")
	if is_soft_studio() and bool(values.get("vignette",true)):
		mat=ShaderMaterial.new()
		var shader:=Shader.new()
		shader.code="shader_type canvas_item; void fragment(){vec4 c=texture(TEXTURE,UV);float d=length((UV-vec2(0.5))*vec2(1.0,0.85));float edge=smoothstep(0.18,0.68,d);c.rgb=clamp(c.rgb*(1.075-0.245*edge),0.0,1.0);COLOR=c;}"
		mat.shader=shader
	image.material=mat
func _apply_style_mesh(node:Node)->void:
	if not is_instance_valid(node):return
	if is_soft_studio() and node.is_in_group("phoria_mod_visual"):return
	if is_instance_valid(_style_root) and _style_root.map_graphics!=null and bool(_style_root.map_graphics.config.get("enabled",false)):return
	if node.is_in_group("vehicle_color") or node.is_in_group("showcase_contact_ao") or node.is_in_group("placement_preview") or node.is_in_group("shadow19_internal") or node.name=="ScreenSpaceAO":return
	if not node is GeometryInstance3D or node.material_overlay!=null:return
	var base:Material
	if node is MeshInstance3D and node.mesh!=null:base=node.get_active_material(0)
	elif is_soft_studio() and node is MultiMeshInstance3D and node.multimesh!=null:base=node.material_override
	else:return
	var target:String="floor" if node==_style_root.floor_visual else "objects"
	var ancestor:Node=node
	while ancestor!=null and ancestor!=_style_root:
		if ancestor.is_in_group("map_authored"):return
		if ancestor.is_in_group("studio_menu_managed"):return
		if ancestor.has_meta("flow_actor") or ancestor.has_meta("body_part") or ancestor.name.to_lower().contains("homer") or ancestor.name.to_lower().contains("fred"):
			target="body";break
		if ancestor.name.to_lower().contains("floor"):target="floor"
		ancestor=ancestor.get_parent()
	var chosen:ShaderMaterial
	var opaque:bool=base is BaseMaterial3D and base.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
	if is_soft_studio():
		if target=="body" and opaque:chosen=_spatial_style
		elif target!="body" and opaque:chosen=_studio_receiver_style if bool(graphics_value("ssao")) else _spatial_style
		elif target!="body" and bool(graphics_value("ssao")) and base is ShaderMaterial and base.shader==preload("res://assets/showcase/playroom_grid.gdshader"):chosen=_studio_grid_ao
	elif opaque or (node==_style_root.floor_visual and _target_styles.has("floor")):
		chosen=_target_styles.get(target,_spatial_style)
	if chosen==null:return
	node.material_overlay=chosen
	_original_overlays[node.get_instance_id()]=chosen
	_styled_meshes[node.get_instance_id()]=weakref(node)

# Shared by the in-game geometry and menu Fred. Match the approved render.
func configure_studio_ao(receiver:ShaderMaterial)->void:
	receiver.set_shader_parameter("studio_ao_mobile",mobile_profile)
	receiver.set_shader_parameter("studio_ao_radius",STUDIO_AO_RADIUS)
	receiver.set_shader_parameter("studio_ao_strength",STUDIO_AO_STRENGTH)
	receiver.set_shader_parameter("studio_ao_max_darkness",STUDIO_AO_MAX_DARKNESS)

func _style_new_node(node:Node)->void:
	if is_instance_valid(_style_root) and _style_root.is_ancestor_of(node):_apply_style_mesh.call_deferred(node)
func _refresh_spatial(host:Node)->void:
	for ref in _styled_meshes.values():
		var mesh=ref.get_ref()
		if is_instance_valid(mesh) and mesh.material_overlay==_original_overlays.get(mesh.get_instance_id()):mesh.material_overlay=null
	_styled_meshes.clear();_original_overlays.clear();_target_styles.clear()
	_studio_receiver_style=null;_studio_grid_ao=null
	_spatial_style=shader_styles.material_for(style_index()-STYLE_NAMES.size(),"spatial") if style_index()>=STYLE_NAMES.size() else null
	if style_index()>=STYLE_NAMES.size():
		for target in ["body","objects","floor"]:
			var mat:ShaderMaterial=shader_styles.material_for(style_index()-STYLE_NAMES.size(),target)
			if mat!=null:_target_styles[target]=mat
	if is_soft_studio():
		_spatial_style=ShaderMaterial.new();_spatial_style.shader=preload("res://assets/showcase/soft_studio_overhead.gdshader")
		if bool(graphics_value("ssao")):
			_studio_receiver_style=ShaderMaterial.new();_studio_receiver_style.shader=preload("res://assets/showcase/studio_geometry_grade.gdshader")
			_studio_grid_ao=ShaderMaterial.new();_studio_grid_ao.shader=preload("res://assets/showcase/studio_receiver_ao.gdshader")
			for receiver in [_studio_receiver_style,_studio_grid_ao]:configure_studio_ao(receiver)
	_style_root=host
	if not host.get_tree().node_added.is_connected(_style_new_node):host.get_tree().node_added.connect(_style_new_node)
	if _spatial_style!=null or not _target_styles.is_empty():
		for node in host.find_children("*","MeshInstance3D",true,false):_apply_style_mesh(node)
		if is_soft_studio():
			for node in host.find_children("*","MultiMeshInstance3D",true,false):_apply_style_mesh(node)
func load_awareness(defaults:Dictionary)->void:
	awareness_defaults=defaults.duplicate(true)
	var cfg:=ConfigFile.new();cfg.load(PATH)
	for key in awareness_defaults:
		var name:String="awareness_"+key
		values[name]=cfg.get_value("preferences",name,awareness_defaults[key])
		if int(cfg.get_value("meta","awareness_revision",0))<1:
			var old:Dictionary={"prediction":0.75,"brace_range":0.65,"protect_speed":1.2,"arm_release_time":0.26}
			if old.has(key) and is_equal_approx(float(values[name]),float(old[key])):values[name]=awareness_defaults[key]
func reset()->void:
	values={"map":"Room","mode":0,"graphics_style":STUDIO_STYLE,"shader_style_id":"","playroom_look":false}
	for key in awareness_defaults:values["awareness_"+key]=awareness_defaults[key]
	for group in GROUPS:
		for row in GROUPS[group]:values[row[0]]=row[2]
	values.pc_performance=OS.has_feature("noavx")
	if mobile_profile:
		values.fps=30.0;values.render_scale=0.65;values.ui_blur=false;values.shadow_distance=14.0;values.fire_smoke=false;values.contact_foot=1.0;values.ssao=true
		values.ambient=0.36;values.sun=0.60;values.fill=0.14;values.shadow_bias=0.09;values.normal_bias=0.65
	if OS.has_feature("web"):
		values.ssao=false;values.msaa=false;values.ui_blur=false;values.contact=false;values.fire_smoke=false
		values.render_scale=0.75;values.shadow_atlas=1.0;values.shadow_distance=16.0;values.quality_mesh_lod=2.0;values.quality_anisotropy=1.0
func save()->void:
	var cfg:=ConfigFile.new()
	for key in values:cfg.set_value("preferences",key,values[key])
	cfg.set_value("meta","camera_visibility_revision",1);cfg.set_value("meta","revamp_style_revision",1);cfg.set_value("meta","style_revision",1);cfg.set_value("meta","touch_size_percent_revision",1);cfg.set_value("meta","mobile_shading_revision",1);cfg.set_value("meta","contact_revision",1);cfg.set_value("meta","outdoor_revision",1);cfg.set_value("meta","shadow_revision",1);cfg.set_value("meta","awareness_revision",1);cfg.save(PATH)
func get_value(key:String)->Variant:return values.get(key)
func background()->Color:
	if is_soft_studio():return Color.WHITE
	var x:float=float(graphics_value("background"))
	return Color(x-0.01,x,x+0.02,1.0) if bool(graphics_value("playroom_look")) else Color(x*0.97,x*0.99,x,1.0)
func floor_color()->Color:
	if is_soft_studio():return Color.from_string(str(_style_environment().get("floor_color","")),Color("#e9e9e9"))
	var x:float=float(graphics_value("floor"))
	return Color(x-0.01,x,x+0.02,1.0) if bool(graphics_value("playroom_look")) else Color(x*0.99,x,x*1.015,1.0)
func material(mat:StandardMaterial3D)->void:
	mat.roughness=float(graphics_value("roughness"));mat.metallic=0.0;mat.metallic_specular=float(graphics_value("specular"))
func lighting(env:Environment,key:DirectionalLight3D,fill:DirectionalLight3D,floor_mat:StandardMaterial3D)->void:
	env.background_color=background()
	var playroom:bool=style_index()==1
	var pastel:bool=style_index()==2
	if bool(graphics_value("outdoor_sky")) and playroom:
		if env.sky==null or not env.sky.sky_material is ShaderMaterial or env.sky.sky_material.shader!=preload("res://assets/showcase/playroom_sky.gdshader"):
			var physical:=ShaderMaterial.new();physical.shader=preload("res://assets/showcase/playroom_sky.gdshader")
			var sky:=Sky.new();sky.radiance_size=Sky.RADIANCE_SIZE_128;sky.sky_material=physical;env.sky=sky
		env.background_mode=Environment.BG_SKY
	elif bool(graphics_value("outdoor_sky")):
		if env.sky==null or not env.sky.sky_material is ShaderMaterial or env.sky.sky_material.shader!=preload("res://assets/showcase/outdoor_sky.gdshader"):
			var sky:=Sky.new();var new_material:=ShaderMaterial.new();new_material.shader=preload("res://assets/showcase/outdoor_sky.gdshader");sky.sky_material=new_material;env.sky=sky
		var sky_mat:ShaderMaterial=env.sky.sky_material
		sky_mat.set_shader_parameter("clouds",float(graphics_value("clouds")));var tone:float=float(graphics_value("background"))/0.94
		sky_mat.set_shader_parameter("horizon",Color("#dce8f7") if pastel else Color(0.81*tone,0.88*tone,0.93*tone,1.0))
		sky_mat.set_shader_parameter("zenith",Color("#87acd6") if pastel else Color(0.47,0.68,0.85,1.0))
		env.background_mode=Environment.BG_SKY
	else:env.background_mode=Environment.BG_COLOR
	if style_index()>=STYLE_NAMES.size():
		var custom_sky:ShaderMaterial=shader_styles.material_for(style_index()-STYLE_NAMES.size(),"sky")
		if custom_sky!=null:
			var sky:=Sky.new();sky.sky_material=custom_sky;env.sky=sky;env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#9db7e7") if pastel else Color(0.85,0.90,1.0) if playroom else Color(0.90,0.94,1.0);env.ambient_light_energy=float(graphics_value("ambient"))
	env.ambient_light_sky_contribution=0.0 if playroom or pastel or is_soft_studio() else 1.0
	env.fog_enabled=bool(graphics_value("fog"));env.fog_light_color=background();env.fog_density=0.008
	env.ssao_enabled=not is_soft_studio() and bool(graphics_value("ssao")) and RenderingServer.get_current_rendering_method()=="forward_plus"
	env.ssao_radius=0.40;env.ssao_intensity=0.85
	key.rotation_degrees=Vector3(-float(graphics_value("elevation")),float(graphics_value("azimuth")),0);key.light_color=Color("#fff3e8") if pastel else Color.WHITE if playroom else Color(1.0,0.98,0.96);key.light_energy=float(graphics_value("sun"))
	key.shadow_enabled=bool(graphics_value("shadows"));key.shadow_blur=float(graphics_value("shadow_blur"));key.shadow_bias=float(graphics_value("shadow_bias"));key.shadow_normal_bias=float(graphics_value("normal_bias"));key.directional_shadow_max_distance=float(graphics_value("shadow_distance"))
	# A single stable shadow projection removes cascade seams and a second
	# shadow draw pass. Keep the range slider for larger custom maps.
	key.shadow_opacity=0.78 if pastel else 1.0
	key.light_angular_distance=0.0
	key.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_fade_start=0.85
	fill.rotation_degrees=Vector3(-25,135,0);fill.light_color=Color(0.82,0.90,1.0);fill.light_energy=float(graphics_value("fill"))
	var custom:Dictionary=_style_environment()
	env.background_color=Color.from_string(str(custom.get("background_color","")),env.background_color)
	env.ambient_light_color=Color.from_string(str(custom.get("ambient_color","")),env.ambient_light_color)
	env.fog_light_color=Color.from_string(str(custom.get("fog_color","")),env.fog_light_color)
	env.fog_density=clampf(float(custom.get("fog_density",0.008)),0.0,1.0)
	key.light_color=Color.from_string(str(custom.get("sun_color","")),key.light_color)
	fill.light_color=Color.from_string(str(custom.get("fill_color","")),fill.light_color)
	floor_mat.albedo_color=Color.from_string(str(custom.get("floor_color","")),floor_color());floor_mat.roughness=1.0 if playroom else 0.98;floor_mat.metallic_specular=0.5 if playroom else 0.08
func style_world(host)->void:
	if is_instance_valid(host.playroom_floor):
		host.playroom_floor.set_shader_parameter("surface_color",Color.from_string(str(_style_environment().get("floor_color","")),Color("#e9e9e9")))
		host.playroom_floor.set_shader_parameter("grid_color",Color.from_string(str(_style_environment().get("grid_color","")),Color("#d6d7d9")))
		host.playroom_floor.set_shader_parameter("studio_white",is_soft_studio())
	var playroom:bool=style_index()==1
	var pastel:bool=style_index()==2
	if is_instance_valid(host.grid_visual):
		var grid:ShaderMaterial=host.grid_visual.material_override
		grid.set_shader_parameter("spacing",0.5 if playroom or pastel else 1.0)
		grid.set_shader_parameter("half_extent",10.0 if playroom else 50.0)
		grid.set_shader_parameter("line_color",Color(0.82,0.83,0.84,0.35) if is_soft_studio() else Color(0.45,0.47,0.52,0.26) if pastel else Color(0.35,0.36,0.40,0.35) if playroom else Color(0.52,0.56,0.60,0.65))
	for entry in host.static_boxes:
		var node:Node3D=entry["node"]
		if not is_instance_valid(node) or node.get_child_count()<2:continue
		var mesh:=node.get_child(1) as MeshInstance3D
		if mesh!=null and mesh.has_meta("playroom_block"):
			mesh.material_override=mesh.get_meta("playroom_block" if playroom else "sandbox_block")
		if mesh!=null and mesh.has_meta("baseplate_block"):mesh.material_override=mesh.get_meta("baseplate_block")
func apply_graphics(host)->void:
	var quality_index:int=clampi(int(graphics_value("shadow_atlas")),0,3)
	var shadow_size:int=int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size",4096)) if quality_index==0 else [0,1024,2048,4096][quality_index]
	if shadow_size!=_quality_shadow_size:
		RenderingServer.directional_shadow_atlas_set_size(shadow_size,true)
		_quality_shadow_size=shadow_size
	if is_instance_valid(host.render_view):
		if _quality_initial_anisotropy<0:_quality_initial_anisotropy=int(host.render_view.anisotropic_filtering_level)
		host.render_view.texture_mipmap_bias=float(values.texture_mip_bias)
		host.render_view.mesh_lod_threshold=float(graphics_value("quality_mesh_lod"))
		var anisotropy:int=clampi(int(graphics_value("quality_anisotropy")),0,4)
		host.render_view.anisotropic_filtering_level=_quality_initial_anisotropy if anisotropy==0 else anisotropy
	if is_instance_valid(host.opti_perf_hud):host.opti_perf_hud.set_enabled(bool(values.get("opti_show_cpu",false)))
	GlassUI.set_blur_enabled(bool(graphics_value("ui_blur")))
	lighting(host.environment,host.key_light,host.fill_light,host.floor_material)
	style_world(host)
	apply_filter(host.render_image)
	_refresh_spatial(host)
	material(host.material_body)
	host.body_shader_overrides["roughness"]=float(graphics_value("roughness"));host.body_shader_overrides["metallic_specular"]=float(graphics_value("specular"))
	for id in host.agents:host._apply_body_palette(id)
	var projection=host.get_node_or_null("Shadow19Projection")
	if projection!=null:
		projection.set_enabled(false)
		projection.queue_free()
	host.studio_prop_shadows_only=is_soft_studio()
	host.shadows=bool(graphics_value("shadows"));host.contact_shadows=bool(graphics_value("contact"));host.contact_shadow_opacity=float(graphics_value("contact_opacity"))
	host.contact_shadow_body_size=float(graphics_value("contact_body"));host.contact_shadow_foot_size=float(graphics_value("contact_foot"));host.contact_shadow_prop_size=float(graphics_value("contact_prop"))
	host.contact_shadow_fade=float(graphics_value("contact_fade"));host.contact_shadow_offset=float(graphics_value("contact_offset"));host.contact_shadow_height=float(graphics_value("contact_height"))
	host.show_grid=bool(graphics_value("grid"));host.grid_visual.visible=host.show_grid and host.stage not in (["Room","Living City XXL","Radical Skate Park XL","Construct Complex XL","Morning Vale","Sunbreak Ridge"]+preload("res://scripts/playroom_maps.gd").NAMES);host._refresh_contact_tuning();host._set_screen_ao(not is_soft_studio() and bool(graphics_value("ssao")),mobile_profile)
	host.render_scale=float(graphics_value("render_scale"));host.render_view.msaa_3d=Viewport.MSAA_4X if bool(graphics_value("msaa")) else Viewport.MSAA_DISABLED;host._resize_render()
	if host.map_graphics!=null and (not host.map_graphics.config.is_empty() or not host.props.is_empty()):host.map_graphics.apply()

func apply(host)->void:
	apply_graphics(host)
	Engine.max_fps=int(values.fps);DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(values.vsync) else DisplayServer.VSYNC_DISABLED)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.0001,float(values.master_volume))));AudioServer.set_bus_mute(0,float(values.master_volume)<=0.0)
	for group in ["Controls","Physics","Reactions","Gameplay","Audio"]:
		for row in GROUPS[group]:
			var k:String=row[0]
			if k in ["violence_level","dismemberment_enabled","fov","touch_size","touch_opacity","touch_left","injuries","master_volume","voice_enabled","voice_volume","morpheme_mode","morpheme_budget","fire_voxel","fire_smoke","fire_radius","fire_duration"]:continue
			host.set(k,int(values[k]) if k=="extra_flags" else values[k])
	var violence:int=clampi(int(values.violence_level),0,2)
	host.blood_enabled=violence>0 and bool(values.blood_enabled)
	host.voxel_enabled=violence==2 and bool(values.voxel_enabled)
	if host.injuries!=null:host.injuries.dismemberment_enabled=bool(values.dismemberment_enabled)
	if host.impact_fx!=null:
		host.impact_fx.set_violence_level(violence)
		host.impact_fx.poly=bool(values.poly_blood)
		host.impact_fx.enabled=host.blood_enabled
	if host.voxel_damage!=null:
		host.voxel_damage.low_poly=bool(values.poly_wounds)
		host.voxel_damage.fx=host.impact_fx
	host.cam.fov=float(values.fov)
	if host.mobile_hud!=null:
		host.mobile_hud.button_size=float(values.touch_size)/50.0;host.mobile_hud.opacity=float(values.touch_opacity);host.mobile_hud.left_handed=bool(values.touch_left);host.mobile_hud.configure(host.player_mode)
	if host.runtime!=null and host.morpheme!=null:
		host.runtime.grab_length(host.grab_length)
		for id in host.agents:
			host.runtime.muscle_strength(id,host.strength_scale);host.runtime.reaction_flags(id,host._effective_reaction_flags())
	if host.injuries!=null:host.injuries.enabled=bool(values.injuries)
	if host.fire_system!=null:
		host.fire_system.voxel=bool(values.fire_voxel);host.fire_system.smoke=bool(values.fire_smoke);host.fire_system.radius=float(values.fire_radius);host.fire_system.duration=float(values.fire_duration)
	if host.sandbox!=null:
		var b=host.sandbox.brain
		host.sandbox.ai_enabled=bool(values.ai_enabled)
		for row in GROUPS.AI:
			var k:String=row[0]
			if k not in ["ai_enabled","threats_enabled","hearing","surrender","threat_reactions"]:b.set(k,values[k])
		b.threats.enabled=bool(values.threats_enabled);b.threats.hearing=bool(values.hearing);b.threats.surrender=bool(values.surrender);b.threats.reactions=bool(values.threat_reactions)
		b.voice.enabled=bool(values.voice_enabled);b.voice.volume=float(values.voice_volume)
	for k in host.awareness_options:
		var stored:String="awareness_"+k
		if values.has(stored):host._awareness_option(k,values[stored])
	host._update_layout()
