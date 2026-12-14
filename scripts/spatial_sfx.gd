extends RefCounted
## Recorded sound bank and reusable spatial voices. No waveform synthesis in a shot.
var host
var voices:Array[AudioStreamPlayer3D]=[]
var bank:Dictionary={}
var bus_name:String
var reverb:AudioEffectReverb
var acoustic_next:float=0.0
var ray:=PhysicsRayQueryParameters3D.new()
var rng:=RandomNumberGenerator.new()
func _init(studio)->void:
	host=studio;rng.randomize();bus_name="Delirium Effects "+str(host.get_instance_id())
	AudioServer.add_bus();var index:int=AudioServer.bus_count-1;AudioServer.set_bus_name(index,bus_name)
	reverb=AudioEffectReverb.new();reverb.room_size=.38;reverb.damping=.65;reverb.wet=.12;reverb.dry=1.0;AudioServer.add_bus_effect(index,reverb)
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
	var family_name:String=kind
	if kind=="smg":family_name="rifle";pitch*=1.10
	if kind=="heavy":family_name="shotgun";pitch*=.80
	if not bank.has(family_name):family_name="generic"
	var voice:AudioStreamPlayer3D=null
	for item in voices:
		if not item.playing:voice=item;break
	# Reuse voices without dropping a simultaneous audible event.
	if voice==null:voice=_voice()
	voice.stream=bank[family_name][rng.randi_range(0,2)];voice.global_position=at;voice.volume_db=volume;voice.pitch_scale=pitch*rng.randf_range(.97,1.03);voice.unit_size=5 if kind in ["pistol","smg","rifle","shotgun","sniper","heavy"] else 2.5
	_acoustics(at);voice.play()
func clear()->void:
	for voice in voices:
		if is_instance_valid(voice):voice.stop()
func dispose()->void:
	var index:int=AudioServer.get_bus_index(bus_name)
	if index>=0:AudioServer.remove_bus(index)
