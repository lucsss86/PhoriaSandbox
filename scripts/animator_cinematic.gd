extends RefCounted
## Project-scoped lights and sky, independent of Playroom presentation settings.
var a
var host
var sky_settings:Dictionary={}
var old_sky:Sky
var old_mode:int=0
var sky_active:=false
var custom_sky:Sky
func setup(anim)->void:
	a=anim;host=a.host
func enter()->void:
	if not sky_settings.is_empty():apply_sky()
	for n in a.lights.values():
		if is_instance_valid(n):n.show()
func leave()->void:
	restore_sky()
	for n in a.lights.values():
		if is_instance_valid(n):n.hide()
func clear()->void:
	restore_sky();sky_settings={}
	for n in a.lights.values():
		if is_instance_valid(n):n.hide();n.queue_free()
	a.lights.clear()
func restore_sky()->void:
	if not sky_active:return
	host.environment.sky=old_sky;host.environment.background_mode=old_mode;sky_active=false;custom_sky=null
func set_sky(settings:Dictionary)->void:
	sky_settings=settings.duplicate(true)
	if sky_settings.is_empty():restore_sky()
	elif a.entered:apply_sky()
func apply_sky()->void:
	if not sky_active:
		old_sky=host.environment.sky;old_mode=host.environment.background_mode;sky_active=true
	if custom_sky==null:
		custom_sky=Sky.new();custom_sky.radiance_size=Sky.RADIANCE_SIZE_64;custom_sky.sky_material=ProceduralSkyMaterial.new()
	var m:ProceduralSkyMaterial=custom_sky.sky_material
	m.sky_top_color=sky_settings.get("top",Color("86add7"));m.sky_horizon_color=sky_settings.get("horizon",Color("dce8f7"));m.ground_horizon_color=m.sky_horizon_color;m.ground_bottom_color=sky_settings.get("bottom",Color("738497"));m.sun_angle_max=0.0
	host.environment.sky=custom_sky;host.environment.background_mode=Environment.BG_SKY
func make_lamp(k:String,t:Transform3D,settings:Dictionary={}) -> Node3D:
	var n:=Node3D.new();n.name="AnimatorLamp_"+k;host.add_child(n);n.global_transform=t
	var spot:=SpotLight3D.new();spot.name="Spot";spot.spot_range=18.0;spot.spot_angle=42.0;spot.shadow_enabled=true;n.add_child(spot)
	var sun:=DirectionalLight3D.new();sun.name="Sun";sun.shadow_enabled=true;n.add_child(sun)
	var marker:=Node3D.new();marker.name="Marker";n.add_child(marker)
	var mesh:=MeshInstance3D.new();var body:=SphereMesh.new();body.radius=.10;body.height=.2;mesh.mesh=body
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("f8c664");mesh.material_override=mat;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;marker.add_child(mesh)
	var beam:=MeshInstance3D.new();var lines:=ImmediateMesh.new();lines.surface_begin(Mesh.PRIMITIVE_LINES,mat)
	lines.surface_add_vertex(Vector3.ZERO);lines.surface_add_vertex(Vector3(0,0,-.9))
	for v in [Vector3(.25,.25,-.55),Vector3(-.25,.25,-.55),Vector3(.25,-.25,-.55),Vector3(-.25,-.25,-.55)]:lines.surface_add_vertex(Vector3.ZERO);lines.surface_add_vertex(v)
	lines.surface_end();beam.mesh=lines;beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;marker.add_child(beam)
	a.lights[k]=n;configure(k,settings);return n
func configure(k:String,settings:Dictionary)->void:
	if not a.lights.has(k):return
	var n:Node3D=a.lights[k];var spot:SpotLight3D=n.get_node("Spot");var sun:DirectionalLight3D=n.get_node("Sun")
	var directional:bool=bool(settings.get("directional",false));spot.visible=not directional;sun.visible=directional
	for light in [spot,sun]:
		light.light_color=settings.get("color",Color("fff1dc"));light.light_energy=clampf(float(settings.get("energy",2.0)),0,12);light.shadow_enabled=bool(settings.get("shadows",true))
	spot.spot_range=clampf(float(settings.get("range",18.0)),1,100);spot.spot_angle=clampf(float(settings.get("angle",42.0)),5,85)
func properties(k:String)->Dictionary:
	if not a.lights.has(k):return {}
	var n:Node3D=a.lights[k];var spot:SpotLight3D=n.get_node("Spot");var sun:DirectionalLight3D=n.get_node("Sun")
	return {"directional":sun.visible,"color":spot.light_color,"energy":spot.light_energy,"shadows":spot.shadow_enabled,"range":spot.spot_range,"angle":spot.spot_angle}
func add_lamp()->void:
	if not a.entered or a.recording or a.playing:return
	var k:String=a._id();var t:Transform3D=host.cam.global_transform;t.origin+=-t.basis.z*1.5+Vector3.UP*.5
	make_lamp(k,t);a.tracks[k]={"name":"Lamp %d"%a.lights.size(),"type":"light","keys":[]};a.target_key=k;a._register_all();a._refresh_tracks();a.add_pose()
func update_markers(show:bool)->void:
	for n in a.lights.values():
		if is_instance_valid(n):n.get_node("Marker").visible=show
# glTF contains a real camera node with sampled translation and quaternion animation.
# BVH has no camera representation: write the companion file in the same export directory.
func export_camera()->String:
	if not a.cameras.has(a.camera_key):return ""
	var fps:int=a.edit_fps;var count:int=ceili(a.length*fps)+1
	var times:=PackedFloat32Array();var positions:=PackedFloat32Array();var rotations:=PackedFloat32Array();var prior:=Quaternion.IDENTITY
	for i in range(count):
		var t:float=minf(a.length,float(i)/fps);times.append(t)
		var pose:Transform3D=a._sample(a.camera_key,t).value
		var q:Quaternion=pose.basis.get_rotation_quaternion().normalized()
		if i>0 and prior.dot(q)<0:q=-q
		prior=q;positions.append_array(PackedFloat32Array([pose.origin.x,pose.origin.y,pose.origin.z]));rotations.append_array(PackedFloat32Array([q.x,q.y,q.z,q.w]))
	var buffer:=times.to_byte_array();var pos_offset:int=buffer.size();buffer.append_array(positions.to_byte_array());var rot_offset:int=buffer.size();buffer.append_array(rotations.to_byte_array())
	var doc:Dictionary={"asset":{"version":"2.0","generator":"Delirium Animator"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"name":"Cinematic Camera","camera":0,"translation":[positions[0],positions[1],positions[2]],"rotation":[rotations[0],rotations[1],rotations[2],rotations[3]]}],"cameras":[{"type":"perspective","perspective":{"yfov":deg_to_rad(host.cam.fov),"znear":host.cam.near,"zfar":host.cam.far}}],"buffers":[{"byteLength":buffer.size(),"uri":"data:application/octet-stream;base64,"+Marshalls.raw_to_base64(buffer)}],"bufferViews":[{"buffer":0,"byteOffset":0,"byteLength":pos_offset},{"buffer":0,"byteOffset":pos_offset,"byteLength":rot_offset-pos_offset},{"buffer":0,"byteOffset":rot_offset,"byteLength":buffer.size()-rot_offset}],"accessors":[{"bufferView":0,"componentType":5126,"count":count,"type":"SCALAR","min":[0.0],"max":[times[-1]]},{"bufferView":1,"componentType":5126,"count":count,"type":"VEC3"},{"bufferView":2,"componentType":5126,"count":count,"type":"VEC4"}],"animations":[{"name":"Cinematic Camera","samplers":[{"input":0,"output":1,"interpolation":"LINEAR"},{"input":0,"output":2,"interpolation":"LINEAR"}],"channels":[{"sampler":0,"target":{"node":0,"path":"translation"}},{"sampler":1,"target":{"node":0,"path":"rotation"}}]}]}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://animations/exports"))
	var path:String="user://animations/exports/"+a.project_title.validate_filename()+"_camera.gltf"
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:return ""
	f.store_string(JSON.stringify(doc));f.close();return ProjectSettings.globalize_path(path)
