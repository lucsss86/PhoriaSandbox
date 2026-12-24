extends RefCounted
## Recorded sound bank and reusable spatial voices. No waveform synthesis in a shot.
var host
var voices:Array[AudioStreamPlayer3D]=[]
var bank:Dictionary={}
var bus_name:String
var gun_bus_name:String
var gun_reverb:AudioEffectReverb
var gun_eq:AudioEffectEQ6
const GUN_GAIN_DB:=5.0
var reverb:AudioEffectReverb
var acoustic_next:float=0.0
var ray:=PhysicsRayQueryParameters3D.new()
var rng:=RandomNumberGenerator.new()
func _init(studio)->void:
	host=studio;rng.randomize();bus_name="Delirium Effects "+str(host.get_instance_id())
	AudioServer.add_bus();var index:int=AudioServer.bus_count-1;AudioServer.set_bus_name(index,bus_name)
	reverb=AudioEffectReverb.new();reverb.room_size=.38;reverb.damping=.65;reverb.wet=.12;reverb.dry=1.0;AudioServer.add_bus_effect(index,reverb)
	gun_bus_name=bus_name+" Guns"
	AudioServer.add_bus();var gun_index:int=AudioServer.bus_count-1;AudioServer.set_bus_name(gun_index,gun_bus_name)
	# Preserve the recordings: emphasize their crack without reshaping impacts.
	gun_eq=AudioEffectEQ6.new();gun_eq.set_band_gain_db(1,-1.5);gun_eq.set_band_gain_db(3,1.5);gun_eq.set_band_gain_db(4,4.0);gun_eq.set_band_gain_db(5,2.5);AudioServer.add_bus_effect(gun_index,gun_eq)
	gun_reverb=AudioEffectReverb.new();gun_reverb.room_size=.38;gun_reverb.damping=.45;gun_reverb.wet=.06;gun_reverb.dry=1.0;AudioServer.add_bus_effect(gun_index,gun_reverb)
	for family_name in ["body","wood","metal","generic","pistol","rifle","shotgun","sniper"]:
		var rows:Array[AudioStream]=[]
		for i in range(3):rows.append(load("res://assets/sfx/%s_%d.ogg"%[family_name,i]))
		bank[family_name]=rows
	for i in range(16):_voice()
	host.tree_exiting.connect(dispose)
func _voice()->AudioStreamPlayer3D:
	var voice:=AudioStreamPlayer3D.new();voice.bus=bus_name;voice.max_distance=70;host.add_child(voice);voices.append(voice);return voice
func _acoustics(at:Vector3)->void:
	var now:float=Time.get_ticks_msec()*.001
	if now<acoustic_next or not host.is_inside_tree():return
	acoustic_next=now+.5;var walls:int=0;var distance:float=0.0
	for dir in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK,Vector3.UP]:
		ray.from=at;ray.to=at+dir*12;ray.collision_mask=1
		var hit:Dictionary=host.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():walls+=1;distance+=at.distance_to(hit.position)
	reverb.wet=lerpf(.09,.25,clampf(float(walls)/5.0,0,1));reverb.room_size=clampf(.25+distance/60.0,.25,.75)
func play(kind:String,at:Vector3,volume:float,pitch:float=1.0)->void:
	var gun:bool=kind in ["pistol","smg","rifle","shotgun","sniper","heavy"]
	var family_name:String=kind
	if kind=="smg":family_name="rifle";pitch*=1.10
	if kind=="heavy":family_name="shotgun";pitch*=.80
	if not bank.has(family_name):family_name="generic"
	var voice:AudioStreamPlayer3D=null
	for item in voices:
		if not item.playing:voice=item;break
	# Reuse voices without dropping a simultaneous audible event.
	if voice==null:voice=_voice()
	voice.stream=bank[family_name][rng.randi_range(0,2)];voice.global_position=at;voice.volume_db=volume+(GUN_GAIN_DB if gun else 0.0);voice.pitch_scale=pitch*rng.randf_range(.97,1.03);voice.unit_size=5 if kind in ["pistol","smg","rifle","shotgun","sniper","heavy"] else 2.5
	voice.bus=gun_bus_name if gun else bus_name
	# Default 5 kHz distance filtering softened even nearby gun transients.
	voice.attenuation_filter_cutoff_hz=18000.0 if gun else 5000.0
	voice.attenuation_filter_db=-6.0 if gun else -24.0
	_acoustics(at)
	if gun:
		gun_reverb.room_size=reverb.room_size;gun_reverb.wet=reverb.wet*.45
	voice.play()
func clear()->void:
	for voice in voices:
		if is_instance_valid(voice):voice.stop()
func dispose()->void:
	for name in [gun_bus_name,bus_name]:
		var index:int=AudioServer.get_bus_index(name)
		if index>=0:AudioServer.remove_bus(index)
