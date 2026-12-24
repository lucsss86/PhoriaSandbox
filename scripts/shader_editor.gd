extends RefCounted
## In-game parameter editor. No shader compilation or renderer switch on startup.
var host
var advanced:VBoxContainer
var rows:VBoxContainer
var selector:OptionButton
var advanced_toggle:CheckButton
var fire_ready:bool=false
var active:bool=false
var selected_name:String="Body material"
const TARGETS:Array[String]=["Body material","Floor material","Selected prop","Sun","Fill light","Environment","Flame shader","Smoke shader","Shadow tuning"]
func _init(studio)->void:host=studio
func build(tab:VBoxContainer)->void:
	host._heading(tab,"SHADER / LIGHTING STUDIO")
	host._info(tab,"Live controls. No rendering quality is reduced automatically. Some advanced effects require Forward+ and have no visual effect in the current mobile Compatibility renderer.")
	host._heading(tab,"QUICK LOOK")
	_color(tab,"Homer color",host.material_body.albedo_color,host._set_body_color)
	_numeric(tab,"Homer opacity",host.body_alpha,0.0,1.0,0.01,host._set_body_alpha)
	_color(tab,"Floor pigment",host.floor_material.albedo_color,_quick_floor)
	_color(tab,"Sun color",host.key_light.light_color,_set_prop.bind(host.key_light,"light_color","Sun"))
	_numeric(tab,"Sun intensity",host.key_light.light_energy,0.0,4.0,0.01,_set_prop.bind(host.key_light,"light_energy","Sun"))
	_numeric(tab,"Fill intensity",host.fill_light.light_energy,0.0,3.0,0.01,_set_prop.bind(host.fill_light,"light_energy","Fill light"))
	_numeric(tab,"Ambient intensity",host.environment.ambient_light_energy,0.0,3.0,0.01,_set_prop.bind(host.environment,"ambient_light_energy","Environment"))
	_color(tab,"Ambient color",host.environment.ambient_light_color,_set_prop.bind(host.environment,"ambient_light_color","Environment"))
	host._check(tab,"Shadows",host.shadows,func(on):host.shadows=on;host._refresh_shadow_mode())
	host._check(tab,"Soft contact shadows",host.contact_shadows,func(on):host.contact_shadows=on;host._refresh_shadow_mode())
	host._check(tab,"Fog",host.environment.fog_enabled,_set_prop.bind(host.environment,"fog_enabled","Environment"))
	advanced_toggle=host._check(tab,"Advanced parameter editor",false,_toggle_advanced)
	advanced=VBoxContainer.new();tab.add_child(advanced);advanced.hide()
	selector=OptionButton.new();selector.fit_to_longest_item=false;advanced.add_child(selector)
	for name in TARGETS:selector.add_item(name)
	selector.item_selected.connect(_select)
	host._button(advanced,"Refresh parameter values",_rebuild)
	rows=VBoxContainer.new();advanced.add_child(rows)
	host._button(tab,"Shadow tuning",_open_shadows)
func _open_shadows()->void:
	active=true;advanced_toggle.set_pressed_no_signal(true);advanced.show();selected_name="Shadow tuning";selector.select(TARGETS.find(selected_name));_rebuild()
func _contact_value(value:Variant,key:String)->void:
	host.set(key,value);host._refresh_contact_tuning()
func _shadow_controls()->void:
	host._heading(rows,"PROJECTED SUN SHADOWS")
	host._info(rows,"Controls the real directional-light shadow map in the shared lighting profile. Renderer-dependent options may have no visible effect in Compatibility.")
	host._check(rows,"Enable shadows",host.shadows,func(on):host.shadows=on;host._refresh_shadow_mode())
	_object_properties(host.key_light,true)
	host._heading(rows,"SOFT CONTACT SHADOWS")
	host._check(rows,"Enable contact shadows",host.contact_shadows,func(on):host.contact_shadows=on;host._refresh_shadow_mode())
	_numeric(rows,"Contact opacity",host.contact_shadow_opacity,0.0,1.0,0.01,_contact_value.bind("contact_shadow_opacity"))
	_color(rows,"Contact tint",host.contact_shadow_tint,_contact_value.bind("contact_shadow_tint"))
	_numeric(rows,"Body pool size",host.contact_shadow_body_size,0.3,2.5,0.01,_contact_value.bind("contact_shadow_body_size"))
	_numeric(rows,"Foot contact size",host.contact_shadow_foot_size,0.3,2.5,0.01,_contact_value.bind("contact_shadow_foot_size"))
	_numeric(rows,"Prop / block shadow size",host.contact_shadow_prop_size,0.3,2.5,0.01,_contact_value.bind("contact_shadow_prop_size"))
	_numeric(rows,"Height fade strength",host.contact_shadow_fade,0.0,3.0,0.01,_contact_value.bind("contact_shadow_fade"))
	_numeric(rows,"Light-direction offset",host.contact_shadow_offset,0.0,4.0,0.01,_contact_value.bind("contact_shadow_offset"))
	_numeric(rows,"Maximum contact height multiplier",host.contact_shadow_height,0.25,2.0,0.01,_contact_value.bind("contact_shadow_height"))
	host._button(rows,"Reset contact shadow tuning",_reset_contacts)
func _reset_contacts()->void:
	for key in ["contact_shadow_opacity","contact_shadow_body_size","contact_shadow_foot_size","contact_shadow_prop_size","contact_shadow_fade","contact_shadow_offset","contact_shadow_height"]:host.set(key,1.0)
	host.contact_shadow_tint=Color.WHITE;host._refresh_contact_tuning();_rebuild()
func add_fire_controls()->void:
	fire_ready=true
	if active and selected_name in ["Flame shader","Smoke shader"]:_rebuild()
func _quick_floor(value:Color)->void:
	host.floor_material.albedo_color=value
	host.showcase_floor.set_shader_parameter("floor_tint",value)
func _toggle_advanced(on:bool)->void:
	active=on;advanced.visible=on
	if on:_rebuild()
func _select(index:int)->void:
	selected_name=TARGETS[index];_rebuild()
func _clear_rows()->void:
	for child in rows.get_children():rows.remove_child(child);child.queue_free()
func _color(parent:Control,label:String,value:Color,action:Callable)->void:
	var line:=HBoxContainer.new();parent.add_child(line)
	var title:=Label.new();title.text=label;title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(title)
	var picker:=ColorPickerButton.new();picker.color=value;picker.custom_minimum_size=Vector2(72,38);line.add_child(picker);picker.color_changed.connect(action)
func _numeric(parent:Control,label:String,value:float,lo:float,hi:float,step:float,action:Callable,integer:bool=false)->void:
	var title:=Label.new();title.text=label;title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(title)
	var line:=HBoxContainer.new();parent.add_child(line)
	var slider:=HSlider.new();slider.min_value=lo;slider.max_value=hi;slider.step=step;slider.value=value;slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;slider.custom_minimum_size.y=32;line.add_child(slider)
	var number:=SpinBox.new();number.min_value=lo;number.max_value=hi;number.step=step;number.value=value;number.custom_minimum_size.x=105;line.add_child(number)
	slider.value_changed.connect(func(v):number.set_value_no_signal(v);action.call(int(v) if integer else v))
	number.value_changed.connect(func(v):slider.set_value_no_signal(v);action.call(int(v) if integer else v))
func _set_prop(value:Variant,obj:Object,key:String,target:String)->void:
	if not is_instance_valid(obj):return
	if target=="Body material" and key=="albedo_color":host._set_body_color(value);return
	obj.set(key,value)
	if target=="Body material":
		host.body_shader_overrides[key]=value
		for id in host.agents:
			for node in host.agents[id]["nodes"]:node.material_override.set(key,value)
func _set_uniform(value:Variant,material:ShaderMaterial,key:String)->void:
	if is_instance_valid(material):material.set_shader_parameter(key,value)
func _set_center(value:float,component:int)->void:
	var center:Variant=host.showcase_floor.get_shader_parameter("map_center")
	if not center is Vector2:center=Vector2.ZERO
	center[component]=value;host.showcase_floor.set_shader_parameter("map_center",center)
func _uniform(material:ShaderMaterial,key:String,fallback:Variant)->Variant:
	var value:Variant=material.get_shader_parameter(key)
	return fallback if value==null else value
func _uniform_float(material:ShaderMaterial,key:String,label:String,value:float,lo:float,hi:float,step:float=0.01)->void:
	_numeric(rows,label,float(_uniform(material,key,value)),lo,hi,step,_set_uniform.bind(material,key))
func _uniform_color(material:ShaderMaterial,key:String,label:String,value:Color)->void:
	_color(rows,label,_uniform(material,key,value),_set_uniform.bind(material,key))
func _uniform_bool(material:ShaderMaterial,key:String,label:String,value:bool)->void:
	host._check(rows,label,bool(_uniform(material,key,value)),_set_uniform.bind(material,key))
func _rebuild()->void:
	if not active:return
	_clear_rows()
	var obj:Object=null
	match selected_name:
		"Shadow tuning":_shadow_controls();return
		"Body material":obj=host.material_body
		"Floor material":obj=host.floor_material
		"Selected prop":
			if host.sandbox!=null and is_instance_valid(host.sandbox.selected_prop):
				for child in host.sandbox.selected_prop.get_children():
					if child is MeshInstance3D and child.material_override is StandardMaterial3D:obj=child.material_override;break
			if obj==null:host._info(rows,"Select a spawned prop, then refresh.");return
		"Sun":obj=host.key_light
		"Fill light":obj=host.fill_light
		"Environment":obj=host.environment
		"Sky":obj=host.showcase_sky.sky_material
		"Showcase floor shader":
			var material:ShaderMaterial=host.showcase_floor
			_uniform_color(material,"floor_tint","Floor pigment",Color(0.77,0.76,0.82))
			_uniform_color(material,"horizon_tint","Horizon pigment",Color(0.98,0.98,0.98))
			_uniform_bool(material,"horizon_gradient","Enable horizon gradient",true)
			_uniform_float(material,"gradient_start","Gradient start",19.0,0.0,100.0,0.1)
			_uniform_float(material,"gradient_end","Gradient end",47.0,0.1,150.0,0.1)
			_uniform_float(material,"gradient_shape","Gradient shape",4.0,1.0,12.0)
			_uniform_float(material,"map_scale","Map scale",host.floor_extent/100.0,0.25,4.0)
			var center:Vector2=_uniform(material,"map_center",Vector2.ZERO)
			_numeric(rows,"Center X",center.x,-100.0,100.0,0.1,_set_center.bind(0))
			_numeric(rows,"Center Z",center.y,-100.0,100.0,0.1,_set_center.bind(1))
			return
		"Flame shader","Smoke shader":
			if not fire_ready or host.fire_system==null:host._info(rows,"Fire renderer initializes after native startup.");return
			var material:ShaderMaterial=host.fire_system.flame_mat if selected_name=="Flame shader" else host.fire_system.smoke_mat
			_uniform_color(material,"tint","Color tint",Color.WHITE)
			_uniform_float(material,"opacity","Opacity",1.0,0.0,1.0)
			if selected_name=="Flame shader":
				_uniform_float(material,"brightness","Brightness",1.25,0.0,4.0)
				host._check(rows,"Voxel flame mode",host.fire_system.voxel,func(on):host.fire_system.voxel=on)
			else:
				_uniform_float(material,"noise_scale","Noise scale",3.0,0.1,10.0)
				host._check(rows,"Render smoke",host.fire_system.smoke,func(on):host.fire_system.smoke=on)
			return
	if obj!=null:_object_properties(obj)
func _supported(obj:Object,key:String)->bool:
	if obj is StandardMaterial3D:
		# Texture slots need resources rather than a number. Keep alpha ownership
		# with the body/X-ray controller and expose material feature groups.
		if key in ["albedo_color","metallic","metallic_specular","roughness","shading_mode","diffuse_mode","specular_mode","cull_mode","disable_receive_shadows","vertex_color_use_as_albedo","vertex_color_is_srgb","no_depth_test","uv1_triplanar","uv2_triplanar","uv1_scale","uv1_offset","uv2_scale","uv2_offset","texture_filter"]:return true
		for prefix in ["emission_","rim_","clearcoat_","anisotropy_","ao_","normal_","heightmap_","subsurf_scatter_","backlight_","refraction_","detail_","grow_","proximity_fade_","distance_fade_"]:
			if key.begins_with(prefix):return true
		return key in ["emission","rim","clearcoat","anisotropy","backlight","refraction","grow"]
	if obj is Environment:
		for prefix in ["background_","ambient_light_","reflected_light_","tonemap_","adjustment_","fog_","volumetric_fog_","ssao_","ssil_","glow_","ssr_","sdfgi_"]:
			if key.begins_with(prefix):return true
		return false
	if obj is DirectionalLight3D:
		return key.begins_with("light_") or key.begins_with("shadow_") or key.begins_with("directional_shadow_")
	if obj is ProceduralSkyMaterial:return key.begins_with("sky_") or key.begins_with("ground_") or key.begins_with("sun_")
	return false
func _set_component(value:float,obj:Object,key:String,target:String,component:int)->void:
	if not is_instance_valid(obj):return
	var vector:Variant=obj.get(key)
	if vector is Vector2 or vector is Vector3:
		vector[component]=value;_set_prop(vector,obj,key,target)
func _object_properties(obj:Object,shadow_only:bool=false)->void:
	var count:int=0
	if obj is DirectionalLight3D and not shadow_only:
		var light:DirectionalLight3D=obj
		_numeric(rows,"Elevation",-light.rotation_degrees.x,-90.0,90.0,0.5,func(v):light.rotation_degrees.x=-v)
		_numeric(rows,"Azimuth",light.rotation_degrees.y,-180.0,180.0,0.5,func(v):light.rotation_degrees.y=v)
	for spec in obj.get_property_list():
		var key:String=str(spec["name"])
		if not _supported(obj,key):continue
		if shadow_only and (key=="shadow_enabled" or not (key.begins_with("shadow_") or key.begins_with("directional_shadow_") or key=="light_angular_distance")):continue
		var type:int=int(spec["type"])
		if type not in [TYPE_BOOL,TYPE_COLOR,TYPE_INT,TYPE_FLOAT,TYPE_VECTOR2,TYPE_VECTOR3]:continue
		var hint:int=int(spec["hint"]);var hint_text:String=str(spec["hint_string"])
		var value:Variant=obj.get(key);var label:String=key.replace("_"," ").capitalize()
		var action:Callable=_set_prop.bind(obj,key,selected_name)
		if type==TYPE_BOOL:host._check(rows,label,bool(value),action)
		elif type==TYPE_COLOR:_color(rows,label,value,action)
		elif type in [TYPE_VECTOR2,TYPE_VECTOR3]:
			for i in range(2 if type==TYPE_VECTOR2 else 3):
				var v:float=float(value[i]);_numeric(rows,label+" "+["X","Y","Z"][i],v,minf(-10.0,v),maxf(10.0,v),0.01,_set_component.bind(obj,key,selected_name,i))
		elif hint==PROPERTY_HINT_ENUM:
			_enum_row(label,int(value),hint_text,action)
		elif hint==PROPERTY_HINT_RANGE:
			var limits:PackedStringArray=hint_text.split(",")
			if limits.size()<2 or not limits[0].is_valid_float() or not limits[1].is_valid_float():continue
			var lo:float=float(limits[0]);var hi:float=float(limits[1]);var step:float=float(limits[2]) if limits.size()>2 and limits[2].is_valid_float() else (1.0 if type==TYPE_INT else 0.01)
			if hi<=lo:continue
			_numeric(rows,label,float(value),minf(lo,float(value)),maxf(hi,float(value)),maxf(step,0.0001),action,type==TYPE_INT)
		else:continue
		count+=1
	host._info(rows,"%d editable scalar, color, toggle and enum properties. Texture/resource slots and renderer-specific unsupported effects are not replaced by mock controls."%count)
func _enum_row(label:String,value:int,options:String,action:Callable)->void:
	var l:=Label.new();l.text=label;rows.add_child(l)
	var picker:=OptionButton.new();picker.fit_to_longest_item=false;rows.add_child(picker)
	var current:int=0
	for entry in options.split(","):
		var pieces:PackedStringArray=entry.split(":")
		if pieces.size()>1 and pieces[1].is_valid_int():current=int(pieces[1])
		picker.add_item(pieces[0],current)
		if current==value:picker.select(picker.item_count-1)
		current+=1
	picker.item_selected.connect(func(index):action.call(picker.get_item_id(index)))
