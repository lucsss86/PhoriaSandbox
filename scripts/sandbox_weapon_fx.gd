extends RefCounted
## Presentation profiles only; native weapon data still controls physical damage.
const Grip=preload("res://scripts/floating_weapon.gd")
const SUPPORTED=["PISTOL","DEAGLE","SHOTGUN","BARETTA","MICRO_UZI","MP5","AK47","M4","SNIPERRIFLE","M40A1"]
var host
var rng:=RandomNumberGenerator.new()
var streams:Dictionary={}
var last_shot:Dictionary={}
var live:Array[Node3D]=[]
var flash_pool:Array[Node3D]=[]
var flash_meshes:Array[CylinderMesh]=[]
var flash_materials:Array[StandardMaterial3D]=[]
func _init(studio)->void:
	host=studio;rng.randomize()
	for i in range(2):
		var mesh:=CylinderMesh.new();mesh.top_radius=0;mesh.bottom_radius=.35;mesh.height=1.8 if i==0 else .95;mesh.radial_segments=5;mesh.rings=1;flash_meshes.append(mesh)
		var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color(1,.57,.16,.86) if i==0 else Color(1,.96,.72,.94);mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD;flash_materials.append(mat)
	for i in range(4):_new_flash()
func _new_flash()->Node3D:
	var node:=Node3D.new();host.add_child(node)
	for i in range(2):
		var part:=MeshInstance3D.new();part.mesh=flash_meshes[i];part.material_override=flash_materials[i];part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_child(part)
	var light:=OmniLight3D.new();light.light_color=Color(1,.68,.32);light.omni_range=2.1;light.shadow_enabled=false;node.add_child(light);node.hide();flash_pool.append(node);return node
static func family(name:String)->String:
	match Grip.resolve_model(name):
		"ak47","sniper":return "rifle"
		"smg":return "smg"
		"shotgun":return "shotgun"
		"rpg":return "heavy"
	return "pistol"
static func cadence(name:String)->float:
	match Grip.resolve_model(name):
		"smg":return 0.14
		"ak47":return 0.19
		"sniper":return 0.85
		"shotgun":return 0.72
		"deagle":return 0.38
	return 0.28
func pulse(id:int)->float:
	return maxf(0.0,0.15-(Time.get_ticks_msec()*0.001-float(last_shot.get(id,-100.0))))
func forget(id:int)->void:last_shot.erase(id)
func clear()->void:
	last_shot.clear();live.clear()
	for node in flash_pool:
		if is_instance_valid(node):
			var old:Tween=node.get_meta("flash_tween") if node.has_meta("flash_tween") else null
			if old!=null and old.is_valid():old.kill()
			node.hide()
func flash(id:int,origin:Vector3,dir:Vector3,weapon_name:String)->void:
	if dir.length_squared()<.01:return
	last_shot[id]=Time.get_ticks_msec()*.001
	for i in range(live.size()-1,-1,-1):
		if not is_instance_valid(live[i]) or not live[i].visible:live.remove_at(i)
	var node:Node3D=null
	for candidate in flash_pool:
		if not candidate.visible:node=candidate;break
	if node==null:node=live.pop_front() if live.size()>=20 else _new_flash()
	var old:Tween=node.get_meta("flash_tween") if node.has_meta("flash_tween") else null
	if old!=null and old.is_valid():old.kill()
	node.show();node.scale=Vector3.ONE;node.global_transform=Transform3D(Grip.aim_basis(dir),origin);live.append(node)
	var magnitude:float=float({"pistol":.15,"smg":.18,"rifle":.25,"shotgun":.32,"heavy":.38}.get(family(weapon_name),.15))*rng.randf_range(.85,1.2)
	for i in range(2):
		var part:MeshInstance3D=node.get_child(i);part.scale=Vector3.ONE*magnitude;part.rotation=Vector3(-PI/2,0,rng.randf_range(-.3,.3));part.position=Vector3(0,0,-flash_meshes[i].height*magnitude*.5)
	var light:OmniLight3D=node.get_child(2);light.light_energy=1.8
	var tween:Tween=node.create_tween().set_parallel(true);node.set_meta("flash_tween",tween);tween.tween_property(node,"scale",Vector3(.15,.15,.42),.085);tween.tween_property(light,"light_energy",0,.065);tween.chain().tween_callback(node.hide)
func _sound_profile(family_name:String,variant:int)->AudioStreamWAV:
	var sr:int=22050
	var duration:float=float({"pistol":0.26,"smg":0.22,"rifle":0.34,"shotgun":0.43,"heavy":0.50}.get(family_name,0.28))
	var frames:int=int(sr*duration);var bytes:=PackedByteArray();bytes.resize(frames*2)
	var random:=RandomNumberGenerator.new();random.seed=1000+hash(family_name)+variant*73
	var low:float=0.0;var previous:float=0.0
	var power:float=float({"pistol":0.75,"smg":0.65,"rifle":0.9,"shotgun":1.0,"heavy":1.0}.get(family_name,0.8))
	var pitch:float=float({"pistol":155.0,"smg":190.0,"rifle":105.0,"shotgun":72.0,"heavy":52.0}.get(family_name,150.0))
	for i in range(frames):
		var t:float=float(i)/float(sr);var noise:float=random.randf_range(-1,1)
		low=lerpf(low,noise,0.09);var high:float=noise-previous*0.70;previous=noise
		var transient:float=high*exp(-t*105.0)*0.46
		var body:float=(low*0.75+sin(TAU*pitch*t)*0.25)*exp(-t*28.0)*power
		var tail:float=(noise*0.25+low*0.75)*exp(-t*11.0)*0.20
		var click:float=0.0
		if t>0.045 and t<0.067:click=high*exp(-(t-0.045)*175.0)*0.13
		var value:float=tanh((transient+body+tail+click)*1.8)*clampf((duration-t)*70.0,0.0,1.0)
		bytes.encode_s16(i*2,int(clampf(value,-0.98,0.98)*32767.0))
	var wav:=AudioStreamWAV.new();wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=sr;wav.stereo=false;wav.data=bytes
	return wav
func audio(origin:Vector3,family_name:String,volume:float)->void:
	var variant:int=rng.randi_range(0,2)
	var path:String="procedural:"+family_name+":"+str(variant)
	if not streams.has(path):streams[path]=_sound_profile(family_name,variant)
	var audio_stream:AudioStream=streams[path]
	if audio_stream==null:return
	var player:=AudioStreamPlayer3D.new();player.stream=audio_stream;player.volume_db=volume;player.pitch_scale=rng.randf_range(0.96,1.04);player.unit_size=5.0;player.max_distance=65.0
	host.add_child(player);player.global_position=origin;player.finished.connect(player.queue_free);player.play()
