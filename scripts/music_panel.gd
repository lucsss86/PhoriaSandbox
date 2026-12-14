extends VBoxContainer
const MAX_RESULTS=15
var manager
var library:VBoxContainer
var now:Label
var lane:OptionButton
var status:Label
var results:VBoxContainer
var query:LineEdit
var search_type:OptionButton
var key:LineEdit
var search_button:Button
var requests:Array[HTTPRequest]=[]
var generation:int=0
var library_filter:String=""
var library_stamp:String=""
var controls:Dictionary={}
var pages:Array[VBoxContainer]=[]
var page_picker:OptionButton
var progress:HSlider
var elapsed:Label
var progress_clock:float=0.0
var slider_labels:Dictionary={}
var slider_titles:Dictionary={}
var dragging:bool=false
var playlist_picker:OptionButton
var playlist_stamp:String=""
var youtube_playlist:LineEdit
var youtube_lane:OptionButton
var imported_youtube:Array[Dictionary]=[]
var imported_playlist_id:String=""
func setup()->void:
	manager=get_node("/root/MusicManager")
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",8)
	_label(self,"MUSIC STUDIO",23)
	_label(self,"Your soundtrack · local audio · three independent theme queues",13)
	now=_label(self,"Nothing playing",16)
	var transport:=HFlowContainer.new();add_child(transport)
	_button(transport,"Play / pause",manager.toggle_pause)
	_button(transport,"Next",manager.skip)
	_button(transport,"Stop",manager.stop)
	elapsed=_label(self,"0:00 / 0:00",12)
	progress=HSlider.new();progress.min_value=0.0;progress.max_value=1.0;progress.step=0.001;progress.custom_minimum_size.y=28;add_child(progress)
	progress.drag_started.connect(func():dragging=true)
	progress.drag_ended.connect(func(_changed):
		dragging=false
		if manager.player.stream!=null:manager.player.seek(progress.value*manager.player.stream.get_length()))
	page_picker=OptionButton.new();page_picker.fit_to_longest_item=false;add_child(page_picker)
	for title in ["Playback & theme rules","Music library & imports","YouTube / import playlist","Default OST"]:
		page_picker.add_item(title)
		var page:=VBoxContainer.new();page.size_flags_horizontal=Control.SIZE_EXPAND_FILL;page.add_theme_constant_override("separation",8);add_child(page);pages.append(page)
	page_picker.item_selected.connect(_show_page)
	var playback:VBoxContainer=pages[0]
	var files_page:VBoxContainer=pages[1]
	var youtube:VBoxContainer=pages[2]
	_build_default_ost(pages[3])
	_check("Enable music","enabled")
	_check("Main menu theme","menu")
	_check("Normal gameplay themes","normal")
	_check("Fight themes","fight")
	var mode:=OptionButton.new();mode.fit_to_longest_item=false;playback.add_child(mode)
	for title in ["Context: normal / combat","Mix normal + fight anytime","Normal only","Fight only"]:mode.add_item(title)
	controls["mode"]=mode
	mode.select(int(manager.options.mode));mode.item_selected.connect(func(i):manager.set_option("mode",i))
	_check("Switch immediately when context changes","interrupt")
	_check("Shuffle queue","shuffle")
	_check("Repeat queue","repeat")
	_slider("Music volume", "volume", 0.0, 1.0, 0.01)
	_slider("Silence between tracks (seconds)", "gap", 0, 120, 1)
	_slider("Combat music hold (seconds)", "hold", 2, 90, 1)
	_label(files_page,"IMPORT & LIBRARY",19)
	lane=OptionButton.new();files_page.add_child(lane)
	for title in ["Main menu","Normal gameplay","Fight"]:lane.add_item(title)
	lane.select(1);lane.item_selected.connect(func(_i):_refresh_library())
	_label(files_page,"Saved playlists",16)
	playlist_picker=OptionButton.new();playlist_picker.fit_to_longest_item=false;files_page.add_child(playlist_picker)
	var playlist_actions:=HFlowContainer.new();files_page.add_child(playlist_actions)
	_button(playlist_actions,"Save theme as playlist",_save_playlist)
	_button(playlist_actions,"Replace theme",func():manager.load_playlist(_saved_name(),_lane(),false))
	_button(playlist_actions,"Append to theme",func():manager.load_playlist(_saved_name(),_lane(),true))
	_button(playlist_actions,"Delete playlist",func():manager.remove_playlist(_saved_name()))
	_button(playlist_actions,"Clear theme",func():manager.clear_lane(_lane()))
	var imports:=HFlowContainer.new();files_page.add_child(imports)
	_button(imports,"Import audio files",_import_files)
	_button(imports,"Import folder",_import_folder)
	_button(imports,"Import M3U playlist",_import_playlist)
	_button(imports,"Delete all library tracks",_delete_all)
	if OS.has_feature("pc"):_button(imports,"Open library folder",func():OS.shell_open(ProjectSettings.globalize_path(manager.ROOT)))
	var url:=LineEdit.new();url.placeholder_text="Authorized direct HTTPS audio URL";files_page.add_child(url)
	_button(files_page,"Download audio to selected theme",func():
		var message:String=await manager.download_url(url.text,_lane())
		if is_instance_valid(status):status.text="Imported" if message.is_empty() else message)
	var batch:=TextEdit.new();batch.placeholder_text="Authorized direct audio URLs, one per line";batch.custom_minimum_size.y=74;files_page.add_child(batch)
	_button(files_page,"Download URL playlist",func():_download_batch(batch.text))
	status=_label(self,"MP3, OGG and WAV · 64 MiB per file",13)
	var filter:=LineEdit.new();filter.placeholder_text="Filter music library";files_page.add_child(filter)
	filter.text_changed.connect(func(v):library_filter=v;_refresh_library())
	library=VBoxContainer.new();files_page.add_child(library)
	_label(youtube,"YOUTUBE · API KEY & PLAYLISTS",19)
	_label(youtube,"Paste your own YouTube Data API v3 key. Public/unlisted playlists can be imported as video links; use local authorized audio for the in-game soundtrack. Private playlists need account authorization.",13)
	key=LineEdit.new();key.secret=true;key.placeholder_text="Paste YouTube Data API key";key.text=manager.api_key;key.custom_minimum_size.y=44;youtube.add_child(key)
	key.text_changed.connect(func(v):manager.api_key=v.strip_edges())
	var key_actions:=HFlowContainer.new();youtube.add_child(key_actions)
	_button(key_actions,"Show / hide key",func():key.secret=not key.secret)
	_button(key_actions,"Clear key",func():key.clear();manager.api_key="")
	_button(key_actions,"Get an API key",func():OS.shell_open("https://console.cloud.google.com/apis/credentials"))
	imported_playlist_id=manager.youtube_playlist_id
	imported_youtube.assign(manager.youtube_playlist_items)
	youtube_playlist=LineEdit.new();youtube_playlist.placeholder_text="Paste YouTube playlist URL or ID";youtube_playlist.text=imported_playlist_id;youtube_playlist.custom_minimum_size.y=44;youtube.add_child(youtube_playlist)
	youtube_lane=OptionButton.new();youtube.add_child(youtube_lane)
	for title in ["Main menu","Normal gameplay","Fight"]:youtube_lane.add_item(title)
	youtube_lane.select(1)
	_button(youtube,"Import YouTube playlist",func():_import_youtube_playlist(youtube_playlist.text))
	youtube_playlist.text_submitted.connect(func(v):_import_youtube_playlist(v))
	_button(youtube,"Open imported playlist",func():
		if not imported_playlist_id.is_empty():OS.shell_open("https://www.youtube.com/playlist?list="+imported_playlist_id))
	_button(youtube,"Import authorized audio into selected theme",func():lane.select(youtube_lane.selected);_import_files())
	_label(youtube,"API key stays in this session; imported links are not downloaded audio.",12)
	query=LineEdit.new();query.placeholder_text="Search songs, artists or playlists";youtube.add_child(query)
	search_type=OptionButton.new();search_type.add_item("Videos");search_type.add_item("Playlists");youtube.add_child(search_type)
	search_button=_button(youtube,"Search YouTube",_search)
	_button(youtube,"Open search on YouTube (no API key)",func():OS.shell_open("https://www.youtube.com/results?search_query="+query.text.uri_encode()))
	query.text_submitted.connect(func(_v):_search())
	_button(youtube,"Clear temporary search cache",_clear_results)
	results=VBoxContainer.new();youtube.add_child(results)
	var shortcut:=Button.new();shortcut.text="YouTube API key / import playlist";shortcut.custom_minimum_size.y=42;add_child(shortcut);move_child(shortcut,3)
	shortcut.pressed.connect(func():page_picker.select(2);_show_page(2))
	_show_page(0)
	manager.changed.connect(_on_change)
	visibility_changed.connect(func():
		if not is_visible_in_tree():_clear_results()
		else:_on_change())
	_on_change()
func _show_page(index:int)->void:
	for i in range(pages.size()):pages[i].visible=i==index
	if index!=2:_clear_results()
	elif not imported_youtube.is_empty():_show_imported_page(0)
func _process(delta:float)->void:
	if not is_visible_in_tree() or not is_instance_valid(progress):return
	progress_clock+=delta
	if progress_clock<0.25:return
	progress_clock=0.0
	var duration:float=manager.player.stream.get_length() if manager.player.stream!=null else 0.0
	var position:float=manager.player.get_playback_position() if duration>0.0 else 0.0
	if not dragging:progress.set_value_no_signal(clampf(position/maxf(duration,0.001),0.0,1.0))
	elapsed.text="%d:%02d / %d:%02d"%[int(position)/60,int(position)%60,int(duration)/60,int(duration)%60]
func _label(parent:Control,title:String,sz:int=15)->Label:
	var l:=Label.new();l.text=title;l.add_theme_font_size_override("font_size",sz);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(l);return l
func _button(parent:Control,title:String,action:Callable)->Button:
	var b:=Button.new();b.text=title;b.custom_minimum_size.y=36;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;parent.add_child(b);b.pressed.connect(action);return b
func _check(title:String,setting:String)->void:
	var b:=CheckButton.new();b.text=title;b.button_pressed=bool(manager.options[setting]);controls[setting]=b;pages[0].add_child(b);b.toggled.connect(func(v):manager.set_option(setting,v))
func _slider(title:String,setting:String,lo:float,hi:float,step:float)->void:
	var l:=_label(pages[0],"%s · %.2f"%[title,float(manager.options[setting])])
	var s:=HSlider.new();s.min_value=lo;s.max_value=hi;s.step=step;s.value=float(manager.options[setting]);s.custom_minimum_size.y=28;controls[setting]=s;slider_labels[setting]=l;slider_titles[setting]=title;pages[0].add_child(s)
	s.value_changed.connect(func(v):l.text="%s · %.2f"%[title,v];manager.set_option(setting,v))
func _lane()->String:return ["menu","normal","fight"][maxi(0,lane.selected)]
func _on_change()->void:
	if not is_instance_valid(now):return
	now.text=("Paused · " if manager.paused else "Playing · ")+str(manager.tracks.get(manager.current,{}).get("name","No track")) if not manager.current.is_empty() else "No track playing"
	if not manager.download_status.is_empty():status.text=manager.download_status
	for setting in controls:
		var control=controls[setting]
		if control is CheckButton:control.set_pressed_no_signal(bool(manager.options[setting]))
		elif control is OptionButton:control.select(int(manager.options[setting]))
		elif control is HSlider:
			control.set_value_no_signal(float(manager.options[setting]))
			slider_labels[setting].text="%s · %.2f"%[slider_titles[setting],float(manager.options[setting])]
	var names:String=str(manager.saved_playlists.keys())
	if names!=playlist_stamp:
		var chosen:String=_saved_name();playlist_picker.clear()
		for title in manager.saved_playlists:playlist_picker.add_item(title)
		for i in range(playlist_picker.item_count):
			if playlist_picker.get_item_text(i)==chosen:playlist_picker.select(i)
		playlist_stamp=names
	var stamp:String=str(manager.tracks)+str(manager.lists)
	if stamp!=library_stamp:library_stamp=stamp;_refresh_library()
func _saved_name()->String:
	if not is_instance_valid(playlist_picker) or playlist_picker.selected<0:return ""
	return playlist_picker.get_item_text(playlist_picker.selected)
func _save_playlist()->void:
	var d:=ConfirmationDialog.new();d.title="Save selected theme as playlist"
	var field:=LineEdit.new();field.placeholder_text="Playlist name";field.custom_minimum_size.x=240;d.add_child(field);add_child(d)
	var selected:String=_lane()
	d.confirmed.connect(func():manager.save_playlist(field.text,selected);d.queue_free())
	d.canceled.connect(d.queue_free);d.popup_centered()
func _refresh_library()->void:
	if not is_instance_valid(library):return
	for child in library.get_children():library.remove_child(child);child.queue_free()
	var total:int=0
	var imported_count:int=0
	for id in manager.tracks:
		if not bool(manager.tracks[id].get("builtin",false)):total+=int(manager.tracks[id].get("size",0));imported_count+=1
	_label(library,"%d files · %.1f MiB"%[imported_count,total/1048576.0],13)
	var ordered:Array=manager.lists[_lane()].duplicate()
	for id in manager.tracks:
		if not ordered.has(id):ordered.append(id)
	for id in ordered:
		if bool(manager.tracks[id].get("builtin",false)):continue
		var name:String=str(manager.tracks[id].get("name",id))
		if not library_filter.is_empty() and not name.to_lower().contains(library_filter.to_lower()):continue
		var card:=VBoxContainer.new();library.add_child(card)
		_label(card,"%s · %.0fs"%[name,float(manager.tracks[id].get("duration",0))],15)
		var row:=HFlowContainer.new();card.add_child(row)
		for tag in ["menu","normal","fight"]:
			var check:=CheckBox.new();check.text=tag.capitalize();check.button_pressed=manager.lists[tag].has(id);row.add_child(check);check.toggled.connect(func(on):manager.assign(id,tag,on))
		_button(row,"Play",func():manager.play_track(id))
		_button(row,"↑",func():manager.move_track(id,_lane(),-1))
		_button(row,"↓",func():manager.move_track(id,_lane(),1))
		_button(row,"Rename",_rename.bind(id,name))
		_button(row,"Delete",_confirm_delete.bind(id,name))
		card.add_child(HSeparator.new())
func _download_batch(text:String)->void:
	var selected:String=_lane();var count:int=0;var failed:int=0
	for line in text.split("\n"):
		if line.strip_edges().is_empty():continue
		var message:String=await manager.download_url(line,selected)
		if message.is_empty():count+=1
		else:failed+=1
	if is_instance_valid(status):status.text="Playlist: %d imported, %d failed"%[count,failed]
func _dialog(mode:int)->FileDialog:
	var d:=FileDialog.new();d.access=FileDialog.ACCESS_FILESYSTEM;d.file_mode=mode;d.use_native_dialog=true;d.title="Choose music";add_child(d);d.canceled.connect(d.queue_free);return d
func _import_files()->void:
	var d:=_dialog(FileDialog.FILE_MODE_OPEN_FILES);d.filters=PackedStringArray(["*.mp3, *.ogg, *.wav ; Audio files"])
	d.files_selected.connect(func(files):_import_many(files);d.queue_free());d.popup_centered_ratio(0.88)
func _import_many(files:PackedStringArray)->void:
	var count:int=0;var failed:int=0;var selected:String=_lane()
	for file in files:
		if manager.import_file(file,selected).is_empty():count+=1
		else:failed+=1
	status.text="Imported %d · failed %d"%[count,failed]
func _import_folder()->void:
	var d:=_dialog(FileDialog.FILE_MODE_OPEN_DIR)
	d.dir_selected.connect(func(path):
		var files:=PackedStringArray()
		for file in DirAccess.get_files_at(path):
			if file.get_extension().to_lower() in manager.FORMATS:files.append(path.path_join(file))
		if files.is_empty():status.text="No accessible audio files in this folder. Try selecting individual files."
		else:_import_many(files)
		d.queue_free())
	d.popup_centered_ratio(0.88)
func _import_playlist()->void:
	var d:=_dialog(FileDialog.FILE_MODE_OPEN_FILE);d.filters=PackedStringArray(["*.m3u, *.m3u8 ; Local playlists"])
	d.file_selected.connect(func(path):
		var files:=PackedStringArray()
		for line in FileAccess.get_file_as_string(path).split("\n"):
			var item:String=line.strip_edges()
			if item.is_empty() or item.begins_with("#") or item.contains("://"):continue
			files.append(item if item.is_absolute_path() else path.get_base_dir().path_join(item))
		_import_many(files);d.queue_free())
	d.popup_centered_ratio(0.88)
func _confirm_delete(id:String,name:String)->void:
	var d:=ConfirmationDialog.new();d.dialog_text="Delete the imported copy of %s from every playlist? Original files stay untouched."%name;add_child(d);d.confirmed.connect(func():manager.delete_track(id);d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()
func _delete_all()->void:
	var d:=ConfirmationDialog.new();d.dialog_text="Delete ALL imported music copies and clear the three playlists?";add_child(d);d.confirmed.connect(func():
		for id in manager.tracks.keys():manager.delete_track(id)
		d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()
func _rename(id:String,name:String)->void:
	var d:=ConfirmationDialog.new();d.title="Rename track";var input:=LineEdit.new();input.text=name;input.custom_minimum_size.x=240;d.add_child(input);add_child(d);d.confirmed.connect(func():manager.rename_track(id,input.text);d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()
func _clear_results()->void:
	generation+=1
	for request in requests:
		if is_instance_valid(request):request.cancel_request();request.queue_free()
	requests.clear()
	if is_instance_valid(results):
		for child in results.get_children():results.remove_child(child);child.queue_free()
	if is_instance_valid(search_button):search_button.disabled=false
func _http_get(url:String,limit:int)->Array:
	var r:=HTTPRequest.new();add_child(r);requests.append(r);r.timeout=15;r.body_size_limit=limit
	if r.request(url)!=OK:requests.erase(r);r.queue_free();return []
	var response:Array=await r.request_completed
	requests.erase(r);r.queue_free();return response
func _search()->void:
	if manager.api_key.is_empty() or query.text.strip_edges().is_empty():status.text="Enter an API key and a search query first";return
	var kind:String="video" if search_type.selected==0 else "playlist"
	var url:String="https://www.googleapis.com/youtube/v3/search?part=snippet&maxResults=%d&type=%s&q=%s&key=%s"%[MAX_RESULTS,kind,query.text.uri_encode(),manager.api_key.uri_encode()]
	_fetch_results(url,false)
func _fetch_results(url:String,is_playlist:bool)->void:
	_clear_results();var token:int=generation;search_button.disabled=true
	_label(results,"Loading YouTube results…",13)
	var response:Array=await _http_get(url,1024*1024)
	if token!=generation:return
	search_button.disabled=false
	for child in results.get_children():results.remove_child(child);child.queue_free()
	if response.size()!=4 or int(response[0])!=HTTPRequest.RESULT_SUCCESS or int(response[1])!=200:
		_label(results,"YouTube search failed. Check connection, API key and quota.");return
	var json:Variant=JSON.parse_string(response[3].get_string_from_utf8())
	if not json is Dictionary:return
	for item in json.get("items",[]):
		if token!=generation:return
		var snippet:Dictionary=item.get("snippet",{})
		var ids:Dictionary=snippet.get("resourceId",{}) if is_playlist else item.get("id",{})
		var id:String=str(ids.get("videoId",ids.get("playlistId","")))
		if id.is_empty():continue
		var playlist:bool=ids.has("playlistId")
		var row:=HBoxContainer.new();results.add_child(row)
		var thumb:=TextureRect.new();thumb.custom_minimum_size=Vector2(96,58);thumb.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;row.add_child(thumb)
		var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(body)
		_label(body,str(snippet.get("title","Untitled")),14);_label(body,str(snippet.get("channelTitle","YouTube")),12)
		var link:String="https://www.youtube.com/playlist?list="+id if playlist else "https://www.youtube.com/watch?v="+id
		_button(body,"Open on YouTube",func():OS.shell_open(link))
		if playlist:_button(body,"Import playlist links",func():_import_youtube_playlist(id))
		var thumbnail:String=str(snippet.get("thumbnails",{}).get("default",{}).get("url",""))
		if thumbnail.begins_with("https://i.ytimg.com/"):_thumbnail(thumbnail,thumb,token)
	var next:String=str(json.get("nextPageToken",""))
	if not next.is_empty():_button(results,"Next results",func():_fetch_results(url.split("&pageToken=")[0]+"&pageToken="+next.uri_encode(),is_playlist))
	if is_playlist:_button(results,"Back to search",_search)
func _thumbnail(url:String,target:TextureRect,token:int)->void:
	var response:Array=await _http_get(url,512*1024)
	if token!=generation or not is_instance_valid(target) or response.size()!=4 or int(response[0])!=HTTPRequest.RESULT_SUCCESS or int(response[1])!=200:return
	var img:=Image.new()
	if img.load_jpg_from_buffer(response[3])==OK:target.texture=ImageTexture.create_from_image(img)
func _exit_tree()->void:
	for request in requests:
		if is_instance_valid(request):request.cancel_request()
	requests.clear()

# Accept an explicit public/unlisted playlist ID or YouTube URL only. Never log the key.
func _playlist_id(text:String)->String:
	var value:=text.strip_edges()
	if value.contains("://"):
		if not value.begins_with("https://www.youtube.com/") and not value.begins_with("https://youtube.com/") and not value.begins_with("https://music.youtube.com/") and not value.begins_with("https://m.youtube.com/") and not value.begins_with("https://youtu.be/"):return ""
		var args:=value.split("?",true,1)
		if args.size()!=2:return ""
		value=""
		for pair in args[1].split("&"):
			if pair.begins_with("list="):value=pair.trim_prefix("list=").split("#")[0].uri_decode();break
	if value.length()<2 or value.length()>160:return ""
	for c in value:
		if not c in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-":return ""
	return value
func _import_youtube_playlist(text:String)->void:
	if manager.api_key.is_empty():status.text="Enter your YouTube API key first";return
	var id:=_playlist_id(text)
	if id.is_empty():status.text="Invalid YouTube playlist URL or ID";return
	_clear_results();var token:int=generation;search_button.disabled=true
	_label(results,"Importing playlist links…",13)
	var next:="";var loaded:Array[Dictionary]=[];var seen:Dictionary={}
	for page in range(20):
		var url:String="https://www.googleapis.com/youtube/v3/playlistItems?part=snippet&maxResults=50&playlistId="+id.uri_encode()+"&key="+manager.api_key.uri_encode()
		if not next.is_empty():url+="&pageToken="+next.uri_encode()
		var response:Array=await _http_get(url,4*1024*1024)
		if token!=generation:return
		if response.size()!=4 or int(response[0])!=HTTPRequest.RESULT_SUCCESS or int(response[1])!=200:
			search_button.disabled=false;status.text="Playlist request failed. Check key, quota, network or playlist visibility."
			for child in results.get_children():results.remove_child(child);child.queue_free()
			_label(results,status.text,13);return
		var data:Variant=JSON.parse_string(response[3].get_string_from_utf8())
		if not data is Dictionary:search_button.disabled=false;status.text="Invalid playlist response";return
		for item in data.get("items",[]):
			var snippet:Dictionary=item.get("snippet",{});var video:String=str(snippet.get("resourceId",{}).get("videoId",""))
			if video.is_empty() or seen.has(video):continue
			seen[video]=true;loaded.append({"id":video,"title":str(snippet.get("title","Untitled")),"channel":str(snippet.get("videoOwnerChannelTitle",snippet.get("channelTitle","YouTube")))})
		next=str(data.get("nextPageToken",""))
		if next.is_empty():break
	imported_youtube=loaded;imported_playlist_id=id;youtube_playlist.text=id
	manager.youtube_playlist_id=id;manager.youtube_playlist_items.assign(loaded)
	for child in results.get_children():results.remove_child(child);child.queue_free()
	search_button.disabled=false
	status.text="Imported %d video links%s"%[loaded.size()," (first 1,000 items)" if not next.is_empty() else ""]
	_label(results,"YouTube playlist · %d videos (links only)"%loaded.size(),16)
	_show_imported_page(0)
func _show_imported_page(index:int)->void:
	for child in results.get_children():results.remove_child(child);child.queue_free()
	var count:int=imported_youtube.size();var start:int=clampi(index,0,maxi(0,count-1))
	_label(results,"YouTube · %d imported links"%count,16)
	for i in range(start,mini(start+20,count)):
		var item:Dictionary=imported_youtube[i]
		var body:=VBoxContainer.new();results.add_child(body)
		_label(body,str(item.title),14);_label(body,str(item.channel),12)
		var video:String=str(item.id)
		_button(body,"Open on YouTube",func():OS.shell_open("https://www.youtube.com/watch?v="+video))
	if start>0:_button(results,"Previous tracks",func():_show_imported_page(maxi(0,start-20)))
	if start+20<count:_button(results,"Next tracks",func():_show_imported_page(start+20))

func _build_default_ost(page:VBoxContainer)->void:
	_label(page,"DEFAULT OST",23)
	_label(page,"14 built-in tracks (original numbers; 6, 11, 12, 13, 16 and 20 excluded) · original MP3 audio, no re-encoding · the same queue in every situation",13)
	var enable:=CheckButton.new();enable.text="Use Default OST";enable.button_pressed=bool(manager.options.default_ost);page.add_child(enable);controls["default_ost"]=enable
	enable.toggled.connect(func(on):manager.set_option("default_ost",on))
	for spec in [["default_fade","Fade in / out (seconds)",0.0,10.0],["default_gap_min","Random pause: minimum seconds",0.0,120.0],["default_gap_max","Random pause: maximum seconds",0.0,180.0]]:
		var key:String=spec[0];var title:String=spec[1]
		var label:=_label(page,title+" · "+str(manager.options[key]),13)
		var slider:=HSlider.new();slider.min_value=float(spec[2]);slider.max_value=float(spec[3]);slider.step=.5;slider.value=float(manager.options[key]);slider.custom_minimum_size.y=28;page.add_child(slider)
		controls[key]=slider;slider_labels[key]=label;slider_titles[key]=title
		slider.value_changed.connect(func(value):manager.set_option(key,value))
	_label(page,"A fade closes each track, then a fresh random pause begins. Pause/stop and the master volume still apply.",13)
	for id in manager.default_tracks:
		var row:=HBoxContainer.new();page.add_child(row)
		var info:Dictionary=manager.tracks[id]
		var label:=_label(row,str(info.name)+" · %d:%02d"%[int(info.duration)/60,int(info.duration)%60],13);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_button(row,"Play",func():manager.play_track(id))
