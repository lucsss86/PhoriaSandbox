extends RefCounted
## Optional, serialized per-map overrides. Empty config leaves the original
## presentation pipeline and every existing shader byte-for-byte untouched.
const SURFACE=preload("res://assets/map_graphics/surface.gdshader")
const PRESETS=["Grid","Concrete","Brick","Wood","Metal","Grass","Asphalt","Solid","Imported"]
const MAX_TEXTURE_BYTES=512*1024
const DEFAULT={"enabled":false,"style":0,"sun":0.77,"ambient":0.46,"fill":0.17,"elevation":75.0,"azimuth":-15.0,"sky":"e9eaed","sun_color":"fff4e8","ambient_color":"dce8ff","shadow":0,"softness":1.8,"floor":"Grid","custom_style":""}
var host
var config:Dictionary={}
var textures:Dictionary={}
var materials:Dictionary={}
var original:Dictionary={}
var floor_original:Material
var controls:Dictionary={}
var surface_controls:Dictionary={}
var applying:=false
func _init(h):host=h
static func valid_surface(d:Variant)->bool:
	if not d is Dictionary:return false
	if not d.get("name","Grid") in PRESETS:return false
	for k in ["scale","rotation","roughness","metallic"]:
		if d.has(k) and (not (d[k] is float or d[k] is int) or not is_finite(float(d[k]))):return false
	if d.has("tint") and (not d.tint is String or not Color.html_is_valid(d.tint)):return false
	if d.get("name","")=="Imported":
		if not d.get("png","") is String or d.png.length()>MAX_TEXTURE_BYTES*2:return false
		var raw:=Marshalls.base64_to_raw(d.png)
		# Reject oversized/invalid PNG before decoding (header dimensions).
		if raw.size()<24 or raw.size()>MAX_TEXTURE_BYTES or raw.slice(0,8)!=PackedByteArray([137,80,78,71,13,10,26,10]):return false
		var w:int=(raw[16]<<24)|(raw[17]<<16)|(raw[18]<<8)|raw[19]
		var h:int=(raw[20]<<24)|(raw[21]<<16)|(raw[22]<<8)|raw[23]
		if w<1 or h<1 or w>1024 or h>1024:return false
	return true
static func valid_config(d:Variant)->bool:
	if not d is Dictionary:return false
	for k in ["sun","ambient","fill","elevation","azimuth","softness","style","shadow"]:
		if d.has(k) and (not (d[k] is int or d[k] is float) or not is_finite(float(d[k]))):return false
	for k in ["sky","sun_color","ambient_color"]:
		if d.has(k) and (not d[k] is String or not Color.html_is_valid(d[k])):return false
	return d.get("enabled",false) is bool and d.get("floor","Grid") in PRESETS.slice(0,8) and d.get("custom_style","") is String
func values()->Dictionary:
	var d:=DEFAULT.duplicate();d.merge(config,true);return d
func _texture(d:Dictionary)->Texture2D:
	var name:String=d.get("name","Grid")
	var key:String=name if name!="Imported" else str(d.png).sha256_text()
	if textures.has(key):return textures[key]
	var im:Image
	if name=="Imported":
		im=Image.new()
		if im.load_png_from_buffer(Marshalls.base64_to_raw(d.png))!=OK:return null
	else:
		im=Image.create(128,128,false,Image.FORMAT_RGB8)
		var rng:=RandomNumberGenerator.new();rng.seed=236
		for y in range(128):
			for x in range(128):
				var noise:float=rng.randf_range(-0.055,0.055)
				var c:=Color("#adaba5")
				match name:
					"Brick":
						var yy:int=y%32;var xx:int=(x+(64 if (y/32)%2 else 0))%64
						c=Color("#b9b3aa") if yy<3 or xx<3 else Color("#a45e48").lightened(float((x/64+y/32)%3)*0.035)
					"Wood":
						c=Color("#996e43").lightened(sin(float(y)*0.61+sin(x*0.09))*0.07)
						if y%32<2:c=Color("#52402b")
					"Metal":c=Color("#959da3").lightened(sin(y*2.4)*0.035)
					"Grass":c=Color("#658052").lightened(rng.randf_range(-0.13,0.13))
					"Asphalt":c=Color("#4c5053").lightened(rng.randf_range(-0.07,0.07))
				im.set_pixel(x,y,Color(clampf(c.r+noise,0,1),clampf(c.g+noise,0,1),clampf(c.b+noise,0,1)))
	im.generate_mipmaps()
	var t:=ImageTexture.create_from_image(im)
	if textures.size()>=24:textures.clear()
	textures[key]=t;return t
func material(d:Dictionary)->ShaderMaterial:
	var key:=JSON.stringify(d)+":"+str(values().style)
	if materials.has(key):return materials[key]
	var mat:=ShaderMaterial.new();mat.shader=SURFACE
	var name:String=d.get("name","Grid")
	mat.set_shader_parameter("grid",name=="Grid")
	mat.set_shader_parameter("tint",Color.html(str(d.get("tint","e9e9e9" if name=="Grid" else "ffffff"))))
	mat.set_shader_parameter("tiles_per_metre",clampf(float(d.get("scale",1.0)),0.1,16.0))
	mat.set_shader_parameter("rotation_angle",deg_to_rad(float(d.get("rotation",0.0))))
	mat.set_shader_parameter("roughness_value",clampf(float(d.get("roughness",0.9)),0.0,1.0))
	mat.set_shader_parameter("metallic_value",clampf(float(d.get("metallic",0.0)),0.0,1.0))
	mat.set_shader_parameter("shading",clampi(int(values().style),0,2))
	var textured:bool=name not in ["Grid","Solid"]
	if textured:
		var tex:=_texture(d);mat.set_shader_parameter("surface_texture",tex);textured=tex!=null
	mat.set_shader_parameter("textured",textured)
	if materials.size()>=96:materials.clear()
	materials[key]=mat;return mat
func _meshes(node:Node)->Array[MeshInstance3D]:
	var out:Array[MeshInstance3D]=[]
	for child in node.get_children():
		if child is MeshInstance3D and not child.is_in_group("showcase_contact_ao"):out.append(child)
	return out
func apply_surface(body:RigidBody3D,d:Dictionary)->void:
	if not is_instance_valid(body) or not valid_surface(d):return
	body.set_meta("map_surface",d.duplicate(true))
	for mesh in _meshes(body):
		mesh.material_override=material(d);mesh.material_overlay=null
func reset_for_stage()->void:
	config.clear();original.clear();floor_original=null;materials.clear();sync_ui()
func apply()->void:
	if applying or not is_instance_valid(host.floor_visual):return
	applying=true
	var d:=values()
	if is_instance_valid(host.static_map_batches):host.static_map_batches.clear()
	# Restore base material overrides before applying a different preset.
	for obj in original:
		if is_instance_valid(obj):obj.material_override=original[obj]
	original.clear()
	if floor_original!=null:host.floor_visual.material_override=floor_original
	floor_original=null
	if bool(d.enabled):
		floor_original=host.floor_visual.material_override
		host.floor_visual.material_override=material({"name":d.floor})
		host.floor_visual.material_overlay=null;host.grid_visual.hide()
		host.environment.background_mode=Environment.BG_COLOR
		host.environment.background_color=Color.html(d.sky)
		host.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		host.environment.ambient_light_color=Color.html(d.ambient_color)
		host.environment.ambient_light_energy=clampf(float(d.ambient),0,4)
		host.key_light.light_energy=clampf(float(d.sun),0,4)
		host.fill_light.light_energy=clampf(float(d.fill),0,4)
		host.key_light.light_color=Color.html(d.sun_color)
		host.key_light.rotation_degrees=Vector3(-clampf(float(d.elevation),0,90),float(d.azimuth),0)
		host.key_light.shadow_blur=clampf(float(d.softness),0,5)
		host.shadows=int(d.shadow)==0;host.contact_shadows=int(d.shadow)==1
		host.studio_prop_shadows_only=false
		host._set_screen_ao(false,false);host._refresh_shadow_mode()
		# Only geometry and character overlays are changed, never shader source.
		for body in host.scene_nodes:
			if not is_instance_valid(body):continue
			for mesh in _meshes(body):
				mesh.material_overlay=null
		for id in host.agents:
			for mesh in host.agents[id].root.find_children("*","MeshInstance3D",true,false):
				if not mesh.is_in_group("showcase_contact_ao"):mesh.material_overlay=null
		var idx:int=-1
		var styles=host.presentation_settings.shader_styles
		for i in range(styles.entries.size()):
			if str(styles.entries[i].id)==str(d.custom_style):idx=i;break
		if idx>=0:
			for body in host.scene_nodes:
				if is_instance_valid(body):
					for mesh in _meshes(body):mesh.material_overlay=styles.material_for(idx,"objects")
			host.floor_visual.material_overlay=styles.material_for(idx,"floor")
			for id in host.agents:
				for mesh in host.agents[id].root.find_children("*","MeshInstance3D",true,false):
					if not mesh.is_in_group("showcase_contact_ao"):mesh.material_overlay=styles.material_for(idx,"body")
	for b in host.props:
		if is_instance_valid(b) and b.has_meta("map_surface"):apply_surface(b,b.get_meta("map_surface"))
	if is_instance_valid(host.static_map_batches):host.static_map_batches.rebuild(host)
	applying=false
func _set_config(k:String,v:Variant)->void:
	config[k]=v;materials.clear()
	if k=="enabled" and not v:
		if floor_original!=null:host.floor_visual.material_override=floor_original;floor_original=null
		host._refresh_showcase_floor();host.presentation_settings.apply_graphics(host)
	else:apply()
func sync_ui()->void:
	var d:=values()
	for k in controls:
		var c:Control=controls[k]
		if not is_instance_valid(c):continue
		if c is CheckButton:c.set_pressed_no_signal(bool(d[k]))
		elif c is SpinBox:c.set_value_no_signal(float(d[k]))
		elif c is ColorPickerButton:c.color=Color.html(d[k])
		elif c is OptionButton:
			if k=="floor":c.select(PRESETS.find(d[k]))
			elif k=="custom_style":
				c.select(0)
				for i in c.item_count:
					if c.get_item_metadata(i)==d[k]:c.select(i)
			else:c.select(int(d[k]))
func _option(parent:Control,title:String,items:Array)->OptionButton:
	host._info(parent,title)
	var o:=OptionButton.new();parent.add_child(o)
	for v in items:o.add_item(str(v))
	return o
func build(tab:VBoxContainer,maker)->void:
	host._heading(tab,"MAP GRAPHICS")
	var check:=CheckButton.new();check.text="Use map-specific graphics";tab.add_child(check);controls.enabled=check
	check.toggled.connect(func(on:bool):_set_config("enabled",on))
	for row in [["style","Shading",["Lit","Toon","Unlit"]],["shadow","Shadows",["Projected","Contact / procedural","Off"]],["floor","Floor material",PRESETS.slice(0,8)]]:
		var k:String=row[0];var o:=_option(tab,row[1],row[2]);controls[k]=o
		o.item_selected.connect(func(i:int):_set_config(k,PRESETS[i] if k=="floor" else i))
	var custom:=_option(tab,"Local imported shader style",["None"]);custom.set_item_metadata(0,"");controls.custom_style=custom
	for entry in host.presentation_settings.shader_styles.entries:
		custom.add_item(entry.name);custom.set_item_metadata(custom.item_count-1,entry.id)
	custom.item_selected.connect(func(i:int):_set_config("custom_style",custom.get_item_metadata(i)))
	for row in [["sun","Sun energy",0,4,0.05],["ambient","Ambient energy",0,4,0.05],["fill","Fill energy",0,4,0.05],["elevation","Sun elevation",0,90,1],["azimuth","Sun azimuth",-180,180,1],["softness","Shadow softness",0,5,.1]]:
		var k:String=row[0];var n:SpinBox=maker._number(tab,row[1],row[2],row[3],DEFAULT[k],row[4]);controls[k]=n;n.value_changed.connect(func(v:float):_set_config(k,v))
	for row in [["sky","Sky color"],["sun_color","Sun color"],["ambient_color","Ambient color"]]:
		var k:String=row[0];host._info(tab,row[1]);var cp:=ColorPickerButton.new();tab.add_child(cp);controls[k]=cp;cp.color_changed.connect(func(c:Color):_set_config(k,c.to_html(false)))
	host._heading(tab,"SURFACE MATERIAL")
	var pick:=_option(tab,"Selected object texture",PRESETS.slice(0,8));surface_controls.name=pick
	var scale_box:SpinBox=maker._number(tab,"Tiles / metre",.1,16,1,.1);surface_controls.scale=scale_box
	var rot:SpinBox=maker._number(tab,"Texture rotation",-180,180,0,1);surface_controls.rotation=rot
	var rough:SpinBox=maker._number(tab,"Roughness",0,1,.9,.05);surface_controls.roughness=rough
	var metal:SpinBox=maker._number(tab,"Metallic",0,1,0,.05);surface_controls.metallic=metal
	var tint:=ColorPickerButton.new();tint.color=Color.WHITE;tab.add_child(tint);surface_controls.tint=tint
	var get_surface:=func()->Dictionary:return {"name":PRESETS[pick.selected],"scale":scale_box.value,"rotation":rot.value,"roughness":rough.value,"metallic":metal.value,"tint":tint.color.to_html(false)}
	host._button(tab,"Apply material to selected object",func():
		if maker._valid():apply_surface(maker.selected,get_surface.call());maker._edited())
	host._button(tab,"Import texture PNG…",func():
		if not maker._valid():return
		var target=maker.selected;var dialog:=FileDialog.new();dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;dialog.filters=PackedStringArray(["*.png ; PNG texture"]);tab.add_child(dialog)
		dialog.file_selected.connect(func(path:String):
			var file:=FileAccess.open(path,FileAccess.READ)
			if file!=null and file.get_length()<=MAX_TEXTURE_BYTES and is_instance_valid(target):
				var d:Dictionary=get_surface.call();d.name="Imported";d.png=Marshalls.raw_to_base64(file.get_buffer(file.get_length()))
				if valid_surface(d):apply_surface(target,d);maker._edited()
				else:maker._note("PNG must be at most 1024 × 1024 and 512 KiB")
			dialog.queue_free())
		dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.8))
	sync_ui()
