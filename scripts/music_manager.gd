extends Node
## Global, local-first soundtrack library. No audio is streamed from YouTube.
signal changed
const ROOT = "user://music_library/"
const CFG = "user://delirium_music.cfg"
const FORMATS = ["mp3", "ogg", "wav"]
const LIMIT = 64 * 1024 * 1024
var default_tracks:Array[String]=[]
var options:Dictionary = {"default_ost":true,"default_fade":3.0,"default_gap_min":10.0,"default_gap_max":40.0,"enabled":true,"menu":true,"normal":true,"fight":true,"mode":0,"volume":0.65,"gap":3.0,"shuffle":true,"repeat":true,"interrupt":true,"hold":12.0}
var tracks:Dictionary = {}
var saved_playlists:Dictionary = {}
var lists:Dictionary = {"menu":[],"normal":[],"fight":[]}
var player:AudioStreamPlayer
var context:String = "menu"
var current:String = ""
var last:String = ""
var fight_until:int = 0
var gap_left:float = 0.0
var paused:bool = false
var stopped:bool = false
var finished_cycle:bool = false
var played:Array = []
var pool_revision:int=0
var observed_pool_revision:int=-1
var pool_dirty:bool=true
var cached_pool:Array=[]
var pool_config:int=-1
var manual_preview:bool = false
var api_key:String = "" # session only
# API metadata is session-local; the soundtrack continues to use authorized local files.
var youtube_playlist_id:String=""
var youtube_playlist_items:Array[Dictionary]=[]
var downloading:bool = false
var download_status:String = ""
func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	player=AudioStreamPlayer.new()
	add_child(player)
	player.finished.connect(_finished)
	_load()
	_load_default_ost()
	_apply_volume()
func _load()->void:
	var cfg:=ConfigFile.new()
	if cfg.load(CFG)!=OK:return
	for key in options:options[key]=cfg.get_value("settings",key,options[key])
	var raw:Variant=cfg.get_value("library","tracks",{})
	if raw is Dictionary:
		for id in raw:
			var s:String=str(id)
			if _safe_id(s) and raw[id] is Dictionary and FileAccess.file_exists(ROOT+s):tracks[s]=raw[id]
	for lane in lists:
		var items:Variant=cfg.get_value("playlists",lane,[])
		if items is Array:
			for id in items:
				if tracks.has(id) and not lists[lane].has(id):lists[lane].append(id)
	var named:Variant=cfg.get_value("playlists","saved",{})
	if named is Dictionary:
		for name in named:
			if named[name] is Array:saved_playlists[str(name)]=named[name].filter(func(id):return tracks.has(id))
func save()->void:
	pool_dirty=true
	var cfg:=ConfigFile.new()
	for key in options:cfg.set_value("settings",key,options[key])
	var imported:Dictionary={}
	for id in tracks:
		if not bool(tracks[id].get("builtin",false)):imported[id]=tracks[id]
	cfg.set_value("library","tracks",imported)
	for lane in lists:cfg.set_value("playlists",lane,lists[lane])
	cfg.set_value("playlists","saved",saved_playlists)
	cfg.save(CFG)
func _safe_id(id:String)->bool:
	return id==id.get_file() and id.get_extension().to_lower() in FORMATS and id.length()>4 and not id.contains("..") and not id.contains("/") and not id.contains("\\")
func _load_default_ost()->void:
	var path:String="res://assets/ost/default.ost"
	if not FileAccess.file_exists(path):return
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not manifest is Dictionary:return
	for row in manifest.get("tracks",[]):
		if not row is Dictionary:continue
		var id:String=str(row.get("id",""));var pack:String=str(row.get("pack",""))
		if not _safe_id(id) or pack!=pack.get_file() or not FileAccess.file_exists("res://assets/ost/"+pack):continue
		var entry:Dictionary=row.duplicate();entry.builtin=true;entry.pack="res://assets/ost/"+pack
		tracks[id]=entry;default_tracks.append(id)
func _track_audio(id:String)->AudioStream:
	if not bool(tracks.get(id,{}).get("builtin",false)):return _audio(ROOT+id)
	var bytes:=PackedByteArray()
	var pieces:Array=tracks[id].get("pieces",[str(tracks[id].pack).get_file()])
	for piece in pieces:
		if str(piece)!=str(piece).get_file():return null
		var zip:=ZIPReader.new()
		if zip.open("res://assets/ost/"+str(piece))!=OK:return null
		bytes.append_array(zip.read_file(str(tracks[id].entry)));zip.close()
	if bytes.is_empty():return null
	var stream:=AudioStreamMP3.new();stream.data=bytes
	return stream
func _audio(path:String)->AudioStream:
	match path.get_extension().to_lower():
		"mp3":return AudioStreamMP3.load_from_file(path)
		"ogg":return AudioStreamOggVorbis.load_from_file(path)
		"wav":return AudioStreamWAV.load_from_file(path)
	return null
func import_file(path:String,lane:String)->String:
	if not lists.has(lane):return "Unknown playlist"
	var ext:String=path.uri_decode().get_extension().to_lower()
	if ext not in FORMATS:return "Unsupported file: "+path.get_file()
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:return "Cannot read "+path.get_file()
	if f.get_length()>LIMIT or f.get_length()==0:return "File is empty or larger than 64 MiB"
	var data:PackedByteArray=f.get_buffer(f.get_length())
	f.close()
	return import_bytes(data,path.uri_decode().get_file(),lane)
func import_bytes(data:PackedByteArray,name:String,lane:String)->String:
	var ext:String=name.get_extension().to_lower()
	if not lists.has(lane) or ext not in FORMATS or data.is_empty() or data.size()>LIMIT:return "Invalid audio file or playlist"
	var hash_ctx:=HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256);hash_ctx.update(data)
	var id:String=hash_ctx.finish().hex_encode()+"."+ext
	if not tracks.has(id):
		var f:=FileAccess.open(ROOT+id,FileAccess.WRITE)
		if f==null:return "Cannot write music library"
		f.store_buffer(data);f.close()
		var audio:AudioStream=_track_audio(id)
		if audio==null or audio.get_length()<=0.0:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ROOT+id));return "Invalid or unsupported audio data"
		tracks[id]={"name":name.get_file().get_basename(),"size":data.size(),"duration":audio.get_length()}
	assign(id,lane,true)
	return ""
func assign(id:String,lane:String,on:bool)->void:
	if not tracks.has(id) or bool(tracks[id].get("builtin",false)) or not lists.has(lane):return
	if on and not lists[lane].has(id):lists[lane].append(id)
	elif not on:lists[lane].erase(id)
	finished_cycle=false;save();changed.emit()
func delete_track(id:String)->void:
	if not tracks.has(id) or bool(tracks[id].get("builtin",false)) or not _safe_id(id):return
	if current==id:_reset_playback()
	var err:int=DirAccess.remove_absolute(ProjectSettings.globalize_path(ROOT+id))
	if err!=OK and FileAccess.file_exists(ROOT+id):
		download_status="Could not delete this music file";changed.emit();return
	for lane in lists:lists[lane].erase(id)
	for name in saved_playlists:saved_playlists[name].erase(id)
	tracks.erase(id);played.erase(id);save();changed.emit()
func save_playlist(title:String,lane:String)->void:
	var name:String=title.strip_edges().left(100)
	if name.is_empty() or not lists.has(lane):return
	saved_playlists[name]=lists[lane].duplicate();save();changed.emit()
func load_playlist(title:String,lane:String,append:bool)->void:
	if not saved_playlists.has(title) or not lists.has(lane):return
	if not append:lists[lane]=[]
	for id in saved_playlists[title]:
		if tracks.has(id) and not lists[lane].has(id):lists[lane].append(id)
	finished_cycle=false;save();changed.emit()
func remove_playlist(title:String)->void:
	saved_playlists.erase(title);save();changed.emit()
func clear_lane(lane:String)->void:
	if lists.has(lane):lists[lane].clear();save();changed.emit()
func move_track(id:String,lane:String,offset:int)->void:
	if not lists.has(lane):return
	var arr:Array=lists[lane]
	var i:int=arr.find(id)
	if i<0:return
	var j:int=clampi(i+offset,0,arr.size()-1)
	arr.remove_at(i);arr.insert(j,id);save();changed.emit()
func rename_track(id:String,new_name:String)->void:
	if tracks.has(id) and not bool(tracks[id].get("builtin",false)) and not new_name.strip_edges().is_empty():
		tracks[id]["name"]=new_name.strip_edges().left(160);save();changed.emit()
func set_option(key:String,value:Variant)->void:
	if not options.has(key):return
	options[key]=value;save();_apply_volume()
	if key in ["enabled","menu","normal","fight","mode","repeat","default_ost"]:
		finished_cycle=false
		if not _pool().has(current) and not current.is_empty():_reset_playback()
	changed.emit()
func default_fade_gain(position:float,length:float)->float:
	var seconds:float=maxf(0.0,float(options.default_fade))
	if seconds<=0.0:return 1.0
	seconds=minf(seconds,length*.25)
	return clampf(minf(position/maxf(.001,seconds),(length-position)/maxf(.001,seconds)),0.0,1.0)
func _apply_volume()->void:
	var gain:float=float(options.volume)
	if player.stream!=null and bool(tracks.get(current,{}).get("builtin",false)):
		gain*=default_fade_gain(player.get_playback_position(),player.stream.get_length())
	player.volume_db=-80.0 if gain<=0.0001 else linear_to_db(gain)
func combat_event()->void:
	if context!="menu":fight_until=Time.get_ticks_msec()+int(float(options.hold)*1000.0)
func set_context(menu:bool)->void:
	var new_context:String="menu" if menu else "game"
	if context!=new_context:
		context=new_context;fight_until=0
		if not bool(options.default_ost):
			finished_cycle=false;played.clear();_reset_playback()
		changed.emit()
func _pool()->Array:
	var config:int=int(bool(options.enabled)) | (int(bool(options.menu))<<1) | (int(bool(options.normal))<<2) | (int(bool(options.fight))<<3) | (int(options.mode)<<4) | (int(context=="menu")<<8) | (int(Time.get_ticks_msec()<fight_until)<<9) | (int(bool(options.default_ost))<<10)
	if pool_dirty or config!=pool_config:
		var fresh:Array=_build_pool()
		if fresh!=cached_pool:
			cached_pool=fresh;pool_revision+=1
		pool_dirty=false;pool_config=config
	return cached_pool
func _build_pool()->Array:
	if not options.enabled:return []
	if bool(options.default_ost):return default_tracks.duplicate()
	if context=="menu":return lists.menu.duplicate() if options.menu else []
	var normal:Array=lists.normal.duplicate() if options.normal else []
	var fight:Array=lists.fight.duplicate() if options.fight else []
	match int(options.mode):
		1:
			for id in fight:
				if not normal.has(id):normal.append(id)
			return normal
		2:return normal
		3:return fight
	if Time.get_ticks_msec()<fight_until and not fight.is_empty():return fight
	return normal
func _reset_playback()->void:
	player.stop();player.stream=null;current="";gap_left=0.0;manual_preview=false
func _finished()->void:
	var builtin:bool=bool(tracks.get(current,{}).get("builtin",false))
	last=current;current="";player.stream=null;manual_preview=false
	gap_left=randf_range(minf(float(options.default_gap_min),float(options.default_gap_max)),maxf(float(options.default_gap_min),float(options.default_gap_max))) if builtin else float(options.gap)
	changed.emit()
func _process(delta:float)->void:
	if paused or stopped:return
	if player.playing and bool(tracks.get(current,{}).get("builtin",false)):_apply_volume()
	var pool:Array=_pool()
	if observed_pool_revision!=pool_revision:
		observed_pool_revision=pool_revision;played.clear();finished_cycle=false
	if not manual_preview and not current.is_empty() and not pool.has(current) and (bool(options.interrupt) or not options.enabled or pool.is_empty()):
		_reset_playback();played.clear();finished_cycle=false;changed.emit()
	if pool.is_empty() or player.playing or finished_cycle:return
	gap_left=maxf(0.0,gap_left-delta)
	if gap_left>0.0:return
	var candidates:Array=pool.filter(func(id):return tracks.has(id) and not played.has(id))
	if candidates.is_empty():
		if not options.repeat:finished_cycle=true;return
		played.clear();candidates=pool.filter(func(id):return tracks.has(id))
	if candidates.size()>1:candidates.erase(last)
	if candidates.is_empty():return
	var priority:Array=candidates.filter(func(id):return bool(tracks[id].get("priority",false)))
	if not priority.is_empty():candidates=priority
	var next:String=str(candidates.pick_random() if options.shuffle else candidates[0])
	play_track(next,false)
func play_track(id:String,preview:bool=true)->void:
	if not tracks.has(id) or not options.enabled:return
	var audio:AudioStream=_track_audio(id)
	if audio==null:played.append(id);gap_left=1.0;return
	player.stop();player.stream=audio;current=id;last=id;manual_preview=preview
	if not played.has(id):played.append(id)
	paused=false;stopped=false;finished_cycle=false;player.stream_paused=false;_apply_volume();player.play();changed.emit()
func toggle_pause()->void:
	if stopped:stopped=false;finished_cycle=false;changed.emit();return
	paused=not paused;player.stream_paused=paused;changed.emit()
func stop()->void:
	stopped=true;paused=false;player.stream_paused=false;_reset_playback();changed.emit()
func skip()->void:
	stopped=false;paused=false;player.stream_paused=false;_reset_playback();finished_cycle=false;changed.emit()
func download_url(url:String,lane:String)->String:
	if downloading:return "A download is already running"
	var clean:String=url.strip_edges()
	var ext:String=clean.split("?")[0].get_extension().to_lower()
	if not clean.begins_with("https://") or ext not in FORMATS:return "Use a permitted HTTPS direct .mp3, .ogg or .wav file URL"
	var authority:String=clean.trim_prefix("https://").split("/")[0].to_lower()
	if authority.contains("youtube") or authority.contains("youtu.be") or authority.contains("googlevideo"):return "YouTube streams cannot be imported"
	downloading=true;download_status="Downloading audio…";changed.emit()
	var req:=HTTPRequest.new();add_child(req);req.body_size_limit=LIMIT;req.timeout=60.0;req.max_redirects=0
	var err:int=req.request(clean)
	var result:String="Could not start download"
	if err==OK:
		var response:Array=await req.request_completed
		result="Download failed: HTTP "+str(response[1])
		if int(response[0])==HTTPRequest.RESULT_SUCCESS and int(response[1])==200:
			result=import_bytes(response[3],clean.split("?")[0].get_file().uri_decode(),lane)
	req.queue_free();downloading=false;download_status="Imported successfully" if result.is_empty() else result;changed.emit()
	return result
