extends SceneTree
class TestPanel extends "res://scripts/music_panel.gd":
	var calls:=0
	func _http_get(url:String,_limit:int)->Array:
		calls+=1
		assert(url.begins_with("https://www.googleapis.com/youtube/v3/playlistItems?"))
		assert(url.contains("playlistId=PL_TEST"))
		var items:Array=[{"snippet":{"resourceId":{"videoId":"videoA"},"title":"First track"}}]
		if calls==1:return [HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify({"items":items,"nextPageToken":"page2"}).to_utf8_buffer()]
		assert(url.contains("pageToken=page2"))
		items.append({"snippet":{"resourceId":{"videoId":"videoB"},"title":"Second track"}})
		return [HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify({"items":items}).to_utf8_buffer()]
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var manager=root.get_node("MusicManager")
	var old_key:String=manager.api_key
	manager.api_key="test-key-only"
	var panel=TestPanel.new();root.add_child(panel);panel.setup()
	assert(panel.key.secret and panel.key.text=="test-key-only")
	assert(panel._playlist_id("https://www.youtube.com/playlist?list=PL_TEST") == "PL_TEST")
	assert(panel._playlist_id("https://evil.example/playlist?list=PL_TEST").is_empty())
	assert(panel._playlist_id("PL_TEST") == "PL_TEST")
	panel._show_page(2)
	await panel._import_youtube_playlist("https://music.youtube.com/playlist?list=PL_TEST")
	assert(panel.calls==2 and panel.imported_youtube.size()==2)
	assert(manager.youtube_playlist_id=="PL_TEST" and manager.youtube_playlist_items.size()==2)
	assert(not panel.status.text.contains("test-key-only"))
	panel.free()
	var next=TestPanel.new();root.add_child(next);next.setup();next._show_page(2)
	assert(next.imported_youtube.size()==2 and next.youtube_playlist.text=="PL_TEST")
	manager.api_key=old_key;manager.youtube_playlist_id="";manager.youtube_playlist_items.clear()
	print("Music YouTube settings, URL validation, paginated playlist import, dedup and session retention passed (mock API responses).")
	quit()
