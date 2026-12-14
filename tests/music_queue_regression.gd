extends SceneTree
var failed:=false
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failed=true
func _initialize()->void:run.call_deferred()
func run()->void:
	var m=load("res://scripts/music_manager.gd").new();root.add_child(m);m.set_process(false)
	m.options.default_ost=false;m.options.enabled=true;m.options.menu=true;m.options.normal=true;m.options.fight=true
	m.tracks={"a.mp3":{"name":"A"},"b.mp3":{"name":"B"},"c.mp3":{"name":"C"}}
	m.lists={"menu":["a.mp3"],"normal":["b.mp3"],"fight":["b.mp3","c.mp3"]};m.pool_dirty=true
	check(m._pool()==["a.mp3"],"menu playlist preserved")
	m.set_context(false);m.options.mode=0
	check(m._pool()==["b.mp3"],"normal playlist preserved")
	m.combat_event();check(m._pool()==["b.mp3","c.mp3"],"combat queue invalidates cache")
	m.fight_until=0;check(m._pool()==["b.mp3"],"expired combat queue invalidates cache")
	m.options.mode=1;check(m._pool()==["b.mp3","c.mp3"],"combined mode keeps order and removes duplicates")
	m.options.mode=2;check(m._pool()==["b.mp3"],"normal-only mode")
	m.options.mode=3;check(m._pool()==["b.mp3","c.mp3"],"fight-only mode")
	m.lists.fight.append("a.mp3");m.pool_dirty=true;check(m._pool()==["b.mp3","c.mp3","a.mp3"],"playlist edits invalidate cache")
	var rev:int=m.pool_revision;m.pool_dirty=true;m.options.volume=.5;m._pool()
	check(m.pool_revision==rev,"volume changes preserve shuffle history")
	m.options.enabled=false;check(m._pool().is_empty(),"disabled music clears queue")
	check(m.default_tracks.size()==14,"selected OST restored alongside custom queues")
	m.queue_free();await process_frame
	print("MUSIC RESULT ","FAIL" if failed else "PASS");quit(1 if failed else 0)
