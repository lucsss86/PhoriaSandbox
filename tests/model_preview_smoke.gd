extends "res://scripts/studio.gd"
var failures:int=0
func _ready()->void:
	super._ready();call_deferred("run_test")
func check(ok:bool,msg:String)->void:
	print("CHECK ",msg," ",ok)
	if not ok:failures+=1
func run_test()->void:
	_set_stage("Empty");_set_session(0);running=false
	var keys:Array[String]=[]
	for path in OS.get_cmdline_user_args():
		var key:String=creator_mods.import_mod(path)
		check(not key.is_empty(),"import "+path.get_file())
		if not key.is_empty():keys.append(key)
	catalog._category("Models")
	for i in range(240):
		await get_tree().process_frame
		if not catalog.model_preview_busy and catalog.model_preview_queue.is_empty():break
	var cards:GridContainer
	for child in catalog.listing.get_children():
		if child is GridContainer:cards=child
	check(is_instance_valid(cards) and cards.get_child_count()==3+keys.size(),"all characters share one grid")
	for key in keys:
		var path:String=catalog._preview_path(key)
		var image:=Image.load_from_file(path)
		check(image!=null and image.get_size()==Vector2i(160,192),"rendered preview "+key)
		if image!=null:
			var used:=image.get_used_rect()
			check(used.size.x>15 and used.size.y>30,"nonempty character pixels")
			image.save_png("user://"+str(creator_mods.entries[key].name).validate_filename()+"-Catalog.png")
		catalog._select_model(key)
		check(selected_model==key,"model selection")
		check(catalog._cached_model_preview(key)!=null,"thumbnail cache survives refresh")
		var d:Dictionary=creator_mods.entries[key]
		var bytes:=FileAccess.get_file_as_bytes(creator_mods.ROOT+"/"+key+"/model.glb")
		check(creator_mods.save_mod(d,bytes) and not FileAccess.file_exists(path),"saving invalidates preview cache")
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
