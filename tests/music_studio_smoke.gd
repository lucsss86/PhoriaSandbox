extends SceneTree
# Run with: godot --headless --path . -s res://tests/music_studio_smoke.gd
# Uses a uniquely generated test tone, removes only its own imported copy.
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	var m=root.get_node_or_null("MusicManager")
	if m==null:
		printerr("MusicManager autoload missing");quit(1);return
	var old_options:Dictionary=m.options.duplicate(true)
	var old_lists:Dictionary=m.lists.duplicate(true)
	var old_saved:Dictionary=m.saved_playlists.duplicate(true)
	m.stop()
	var path:String="user://music_smoke_%s.wav"%str(Time.get_ticks_usec())
	var tone:=AudioStreamWAV.new();tone.format=AudioStreamWAV.FORMAT_16_BITS;tone.mix_rate=16000
	var data:=PackedByteArray();data.resize(3200)
	for i in range(1600):data.encode_s16(i*2,int(sin(float(i)*0.17)*1000.0))
	tone.data=data
	assert(tone.save_to_wav(path)==OK)
	var before:Array=m.tracks.keys()
	assert(m.import_file(path,"menu")=="")
	var id:String=""
	for candidate in m.tracks:
		if not before.has(candidate):id=candidate
	assert(not id.is_empty())
	assert(m.import_file(path,"normal")=="")
	assert(m.tracks.size()==before.size()+1)
	m.assign(id,"fight",true)
	m.lists.menu=[id];m.lists.normal=[id];m.lists.fight=[id]
	m.save_playlist("Smoke test temporary", "normal")
	assert(m.saved_playlists["Smoke test temporary"]==[id])
	m.set_context(true);assert(m._pool()==[id])
	m.set_context(false);m.combat_event();assert(m.fight_until>Time.get_ticks_msec())
	m.set_option("enabled",false);assert(m._pool().is_empty())
	m.delete_track(id);assert(not m.tracks.has(id));assert(not FileAccess.file_exists(m.ROOT+id))
	m.options=old_options;m.lists=old_lists;m.saved_playlists=old_saved;m.save()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Music import, dedup, assignment, context, playlists and deletion passed")
	quit()
