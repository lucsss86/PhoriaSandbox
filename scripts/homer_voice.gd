extends RefCounted
## Original procedural nonsense syllables, spatialized per character.
var host
var streams:Dictionary={}
var players:Dictionary={}
var pitch:Dictionary={}
var until:Dictionary={}
var priority:Dictionary={}
var enabled:=true
var volume:float=-12.0
var rng:=RandomNumberGenerator.new()
func _init(h)->void:
	host=h;rng.randomize()
func remove(id:int)->void:
	if is_instance_valid(players.get(id)):players[id].queue_free()
	players.erase(id);pitch.erase(id);until.erase(id);priority.erase(id)
func clear()->void:
	for id in players.keys():remove(id)
func speak(id:int,kind:String,rank:int=0)->void:
	if not enabled or not host.agents.has(id):return
	var now:float=Time.get_ticks_msec()*0.001
	if now<float(until.get(id,0.0)) and rank<=int(priority.get(id,0)):return
	if not players.has(id) or not is_instance_valid(players[id]):
		var player:=AudioStreamPlayer3D.new();player.max_distance=18.0;player.unit_size=3.0;player.max_polyphony=1
		host.agents[id]["nodes"][12].add_child(player);players[id]=player;pitch[id]=rng.randf_range(0.80,1.27)
	var path:String="res://assets/voices/%s_%d.wav"%[kind,rng.randi_range(0,4)]
	if not streams.has(path):streams[path]=load(path)
	var stream:AudioStream=streams[path]
	if stream==null:return
	var player:AudioStreamPlayer3D=players[id]
	player.stop();player.stream=stream;player.pitch_scale=float(pitch[id])*rng.randf_range(0.92,1.10);player.volume_db=volume;player.play()
	until[id]=now+stream.get_length()/player.pitch_scale+0.45;priority[id]=rank
