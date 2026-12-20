extends Node
const ENDPOINT="https://phoria-directory.pages.dev/workshop"
const MAX_BYTES=50*1024*1024
const MAX_PREVIEW_BYTES=8*1024*1024
const RAW_CHUNK=360000
const TRANSFER_BATCH=8
const LIBRARY="user://workshop.cfg"
const TYPES=["phoriaaddon","phoriamod","phoriastyle"]
var menu
var host
var page:="Addons"
var status:Label
var grid:GridContainer
var index:=0
var installed:Dictionary={}
var request:HTTPRequest
var busy:=false
var transferring:=false
var selected_path:=""
var preview:=PackedByteArray()

func setup(frontend)->void:
	menu=frontend;host=menu.host
	var cfg:=ConfigFile.new()
	if cfg.load(LIBRARY)==OK:installed=cfg.get_value("workshop","installed",{})
	request=HTTPRequest.new();request.timeout=40;request.body_size_limit=12*1024*1024;add_child(request)

func _save()->void:
	var cfg:=ConfigFile.new();cfg.set_value("workshop","installed",installed);cfg.save(LIBRARY)

func build(parent:Control)->void:
	var tabs:=HFlowContainer.new();parent.add_child(tabs)
	for title in ["Addons","Library","Upload","Dev log"]:
		if title=="Dev log" and host.lan.social.credential==null:continue
		var b:Button=menu._button(tabs,title,_select.bind(title));b.toggle_mode=true;b.set_pressed_no_signal(title==page)
	status=menu._label(parent,"",14)
	if page=="Dev log" and host.lan.social.credential==null:page="Addons"
	var content:VBoxContainer=menu._scroll(parent)
	match page:
		"Addons":
			var navigation:=HBoxContainer.new();content.add_child(navigation)
			var prev:Button=menu._button(navigation,"Previous",func():index=maxi(0,index-24);_select("Addons"));prev.disabled=index==0
			menu._button(navigation,"Refresh",func():_select("Addons"))
			menu._button(navigation,"Next",func():index+=24;_select("Addons"))
			grid=GridContainer.new();grid.columns=2;grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;content.add_child(grid)
			_fetch_catalog()
		"Library":_library(content)
		"Upload":_upload(content)
		"Dev log":_reports(content)

func _select(title:String)->void:
	if busy or transferring:return
	page=title;menu._switch_tab("Workshop")

func _notice(message:String)->void:
	if is_instance_valid(status):status.text=message

func _call(payload:Dictionary={},suffix:String="")->Dictionary:
	if busy:return {"error":"Another Workshop request is in progress"}
	busy=true;_notice("Connecting to Workshop…")
	var method:=HTTPClient.METHOD_GET if payload.is_empty() else HTTPClient.METHOD_POST
	var err:=request.request(ENDPOINT+suffix,PackedStringArray(["Content-Type: application/json"]),method,"" if payload.is_empty() else JSON.stringify(payload))
	if err!=OK:
		busy=false;return {"error":"Request failed to start"}
	var response:Array=await request.request_completed
	busy=false
	if response[0]!=HTTPRequest.RESULT_SUCCESS:return {"error":"Workshop connection failed"}
	var body:Variant=JSON.parse_string(response[3].get_string_from_utf8())
	if not body is Dictionary:return {"error":"Workshop server unavailable (HTTP %d)"%response[1]}
	if response[1]!=200:return {"error":str(body.get("error","Request failed"))}
	return body

func _fetch_catalog()->void:
	var result:Dictionary=await _call({},"?v=2&offset="+str(index))
	if not is_instance_valid(grid) or menu.active_tab!="Workshop" or page!="Addons":return
	if result.has("error"):_notice(result.error);return
	_notice("No addons on this page." if result.get("addons",[]).is_empty() else "Community addons")
	for row in result.get("addons",[]):
		if row is Dictionary:_card(row)

func _card(row:Dictionary)->void:
	var id:String=str(row.get("id",""))
	if id.length()!=32 or not id.is_valid_hex_number():return
	var card:=PanelContainer.new();card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;grid.add_child(card)
	var box:=VBoxContainer.new();card.add_child(box)
	var pic:=TextureRect.new();pic.custom_minimum_size=Vector2(120,100);pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;box.add_child(pic)
	var encoded:String=str(row.get("preview",""))
	if encoded.length()<=100000:
		var image:=Image.new()
		if image.load_png_from_buffer(Marshalls.base64_to_raw(encoded))==OK:pic.texture=ImageTexture.create_from_image(image)
	menu._label(box,str(row.get("name","Addon")),18)
	menu._label(box,str(row.get("kind",""))+" • "+str(row.get("author","Player")),13)
	menu._label(box,str(row.get("description","")).left(500),14)
	menu._label(box,"★ %.1f (%d)"%[float(row.get("rating",0)),int(row.get("votes",0))],14)
	var buttons:=HFlowContainer.new();box.add_child(buttons)
	var downloaded:bool=installed.has(id) and host.phoria_addons.entries.has(installed[id])
	var b:Button=menu._button(buttons,"Downloaded" if downloaded else "Download",_download.bind(row));b.disabled=downloaded
	menu._button(buttons,"Rate ★",_rate.bind(id))
	menu._button(buttons,"Report",_report.bind(id))
	if host.lan.social.credential!=null:menu._button(buttons,"Delete",_delete.bind(id))

func _package(path:String)->bool:
	var names:Dictionary=preload("res://scripts/phoria_zip.gd").index(path)
	if not names.has("manifest.json") or int(names["manifest.json"])>65536:return false
	var zip:=ZIPReader.new()
	if zip.open(path)!=OK:return false
	var manifest:Variant=JSON.parse_string(zip.read_file("manifest.json").get_string_from_utf8());zip.close()
	if not manifest is Dictionary:return false
	match path.get_extension().to_lower():
		"phoriaaddon":return host.phoria_addons._valid_manifest(manifest,names)
		"phoriamod":return names.has("model.glb") and names.size()==2 and host.creator_mods.valid(manifest)
		"phoriastyle":return names.has("style.gdshader") or manifest.has("shaders") or manifest.has("shader")
	return false

func _download(row:Dictionary)->void:
	var id:String=row.id
	var kind:String=str(row.get("kind",""))
	if not kind in TYPES:return
	if busy or transferring:return
	transferring=true
	var temp:String="user://workshop_download."+kind
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if file==null:transferring=false;_notice("Cannot save package");return
	var part:=0
	var total:=0
	var failure:=""
	while true:
		var result:Dictionary=await _call({},"?id="+id+"&part="+str(part))
		if result.has("error"):failure=str(result.error);break
		var parts:Variant=result.get("parts")
		if not parts is Array or parts.is_empty() or parts.size()>TRANSFER_BATCH:failure="Invalid download response";break
		for encoded in parts:
			var chunk:=Marshalls.base64_to_raw(str(encoded))
			if chunk.is_empty() or chunk.size()>RAW_CHUNK or total+chunk.size()>MAX_BYTES:failure="Invalid package size";break
			file.store_buffer(chunk);total+=chunk.size()
		if not failure.is_empty():break
		_notice("Downloading %.1f MB…" % (float(total)/1048576.0))
		var next:Variant=result.get("next")
		if next==null:break
		if int(next)!=part+parts.size():failure="Invalid download sequence";break
		part=int(next)
	file.close();transferring=false
	if not failure.is_empty() or total<4:DirAccess.remove_absolute(temp);_notice(failure if not failure.is_empty() else "Invalid package");return
	if not _package(temp):DirAccess.remove_absolute(temp);_notice("Invalid package");return
	var archive:=temp
	if kind!="phoriaaddon":
		archive="user://workshop_download.phoriaaddon"
		var zip:=ZIPPacker.new()
		if zip.open(archive)!=OK:DirAccess.remove_absolute(temp);_notice("Cannot create library package");return
		var member:="package."+kind
		zip.start_file("manifest.json");zip.write_file(JSON.stringify({"format":"phoriaaddon","version":1,"id":"workshop_"+id,"name":str(row.name).left(80),"packages":[member]}).to_utf8_buffer());zip.close_file()
		zip.start_file(member);zip.write_file(FileAccess.get_file_as_bytes(temp));zip.close_file();zip.close()
	var local:String=host.phoria_addons.install(archive)
	DirAccess.remove_absolute(temp)
	if archive!=temp:DirAccess.remove_absolute(archive)
	if local.is_empty():_notice(host.phoria_addons.error);return
	installed[id]=local;_save()
	if menu.active_tab=="Workshop":_select("Library");_notice("Downloaded. Enable it when you are ready.")

func _library(parent:VBoxContainer)->void:
	var manager=host.phoria_addons
	for id in installed.keys():
		var key:String=installed[id]
		if not manager.entries.has(key):installed.erase(id);continue
		var row:=HBoxContainer.new();parent.add_child(row)
		var item:Dictionary=manager.entries[key]
		var label:Label=menu._label(row,str(item.name)+(" • Enabled" if item.enabled else " • Disabled"),16);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		menu._button(row,"Disable" if item.enabled else "Enable",_toggle.bind(key))
		menu._button(row,"Remove",_remove.bind(id,key))
	_save()
	if installed.is_empty():menu._label(parent,"Your downloaded addons will appear here.",16)

func _toggle(key:String)->void:
	var manager=host.phoria_addons
	if manager.entries[key].enabled:
		var ok:bool=manager.disable(key);_select("Library");if_not_ok(ok,manager.error);return
	if not str(manager.entries[key].manifest.get("entrypoint","")).is_empty():
		_confirm("This addon contains executable code. Only enable code you trust; it can access your files and network.",func():_enable(key,true),"Trust and enable")
	else:_enable(key,false)

func if_not_ok(ok:bool,message:String)->void:
	if not ok:_notice(message)
func _enable(key:String,trust:bool)->void:
	var ok:bool=host.phoria_addons.enable(key,trust);_select("Library");if_not_ok(ok,host.phoria_addons.error)
func _remove(id:String,key:String)->void:
	_confirm("Remove this addon from your device?",func():
		if host.phoria_addons.remove(key):installed.erase(id);_save();_select("Library")
		else:_notice(host.phoria_addons.error),"Remove")

func _confirm(message:String,action:Callable,title:String)->void:
	var dialog:=ConfirmationDialog.new();dialog.dialog_text=message;dialog.ok_button_text=title;menu.root.add_child(dialog)
	dialog.confirmed.connect(func():dialog.queue_free();action.call());dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()

func _file(filters:PackedStringArray,action:Callable)->void:
	var dialog:=FileDialog.new();dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;dialog.use_native_dialog=true;dialog.filters=filters if OS.get_name()!="Android" else PackedStringArray(["*.* ; All files"]);menu.root.add_child(dialog)
	dialog.file_selected.connect(func(path:String):dialog.queue_free();action.call(path));dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.85)

func _upload(parent:VBoxContainer)->void:
	var name_box:=LineEdit.new();name_box.placeholder_text="Addon name";name_box.max_length=80;parent.add_child(name_box)
	var desc:=TextEdit.new();desc.placeholder_text="Description";desc.custom_minimum_size.y=100;parent.add_child(desc)
	var filename:Label=menu._label(parent,"No package selected" if selected_path.is_empty() else selected_path.get_file(),14)
	menu._button(parent,"Choose addon file",func():_file(PackedStringArray(["*.phoriaaddon,*.phoriamod,*.phoriastyle ; Phoria packages"]),func(path:String):
		var f:=FileAccess.open(path,FileAccess.READ)
		if f==null or f.get_length()>MAX_BYTES or not path.get_extension().to_lower() in TYPES:_notice("Choose a Phoria package of up to 50 MB");return
		f.close()
		if not _package(path):_notice("Invalid Phoria package");return
		selected_path=path;filename.text=path.get_file()))
	var pic:=TextureRect.new();pic.custom_minimum_size=Vector2(160,90);pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;parent.add_child(pic)
	menu._button(parent,"Choose rectangular preview",func():_file(PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Images"]),func(path:String):
		var f:=FileAccess.open(path,FileAccess.READ)
		if f==null or f.get_length()>MAX_PREVIEW_BYTES:_notice("Image too large");return
		f.close()
		var img:=Image.new()
		if img.load(path)!=OK or img.is_empty():_notice("Invalid image");return
		var width:=mini(img.get_width(),int(img.get_height()*16.0/9.0))
		var height:=mini(img.get_height(),int(img.get_width()*9.0/16.0))
		if width<1 or height<1:return
		img=img.get_region(Rect2i((img.get_width()-width)/2,(img.get_height()-height)/2,width,height));img.resize(320,180,Image.INTERPOLATE_LANCZOS)
		preview=img.save_png_to_buffer()
		while preview.size()>74000:
			img.resize(160,90,Image.INTERPOLATE_NEAREST);img.resize(320,180,Image.INTERPOLATE_NEAREST);preview=img.save_png_to_buffer()
			break
		pic.texture=ImageTexture.create_from_image(img)))
	menu._label(parent,"Maximum package size: 50 MB. Only upload addons and images you have permission to share. Your username is public.",13)
	menu._button(parent,"Publish addon",func():
		if name_box.text.strip_edges().is_empty() or desc.text.strip_edges().is_empty() or selected_path.is_empty() or preview.is_empty():_notice("Choose a package, preview, name and description.");return
		if busy or transferring:return
		var source:=FileAccess.open(selected_path,FileAccess.READ)
		if source==null or source.get_length()<4 or source.get_length()>MAX_BYTES:_notice("Package unavailable or too large");return
		var size:int=source.get_length()
		var install:String=host.lan.social.install_id
		transferring=true
		var result:Dictionary=await _call({"action":"upload_begin","install":install,"author":host.lan.social.username,"name":name_box.text,"description":desc.text.left(500),"kind":selected_path.get_extension().to_lower(),"size":size,"preview":Marshalls.raw_to_base64(preview)})
		if not result.has("error"):
			var id:String=str(result.get("id",""))
			var token:String=str(result.get("token",""))
			var part:=0
			while source.get_position()<size:
				var chunks:Array[String]=[]
				for i in range(TRANSFER_BATCH):
					if source.get_position()>=size:break
					var chunk:=source.get_buffer(mini(RAW_CHUNK,size-source.get_position()))
					if chunk.is_empty():break
					chunks.append(Marshalls.raw_to_base64(chunk))
				if chunks.is_empty():result={"error":"Could not read package"};break
				result=await _call({"action":"upload_parts","install":install,"id":id,"token":token,"start":part,"parts":chunks})
				if result.has("error"):break
				part+=chunks.size()
				_notice("Uploading %d%%…" % int(100.0*source.get_position()/size))
			if not result.has("error"):result=await _call({"action":"upload_finish","install":install,"id":id,"token":token})
		source.close();transferring=false
		if result.has("error"):_notice(result.error);return
		selected_path="";preview=PackedByteArray();index=0
		if menu.active_tab=="Workshop":_select("Addons"))

func _rate(id:String)->void:
	var dialog:=ConfirmationDialog.new();dialog.title="Rate addon";menu.root.add_child(dialog)
	var stars:=OptionButton.new();for_star_options(stars);dialog.add_child(stars)
	dialog.confirmed.connect(func():
		var value:=stars.selected+1;dialog.queue_free()
		var result:Dictionary=await _call({"action":"rate","install":host.lan.social.install_id,"id":id,"stars":value})
		if result.has("error"):_notice(result.error)
		else:_select("Addons"))
	dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()

func for_star_options(stars:OptionButton)->void:
	for n in range(1,6):stars.add_item("★".repeat(n))
func _report(id:String)->void:
	var dialog:=ConfirmationDialog.new();dialog.title="Report addon";menu.root.add_child(dialog)
	var box:=VBoxContainer.new();dialog.add_child(box)
	var reason:=OptionButton.new();box.add_child(reason)
	for text in ["Inappropriate content","Malicious or broken addon","Copyright","Spam","Other"]:reason.add_item(text)
	var details:=LineEdit.new();details.placeholder_text="Optional details";details.max_length=500;box.add_child(details)
	dialog.confirmed.connect(func():
		var payload:Dictionary={"action":"report","install":host.lan.social.install_id,"id":id,"reason":reason.get_item_text(reason.selected),"detail":details.text};dialog.queue_free()
		var result:Dictionary=await _call(payload)
		_notice(str(result.get("error","Report sent to the developer."))))
	dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()

func _dev_payload(action:String,id:String)->Dictionary:
	var social=host.lan.social
	if social.credential==null:return {}
	var timestamp:=int(Time.get_unix_time_from_system())
	var message:="phoria-workshop-v1:%s:%s:%d"%[action,id,timestamp]
	var proof:PackedByteArray=social.crypto.sign(HashingContext.HASH_SHA256,message.sha256_buffer(),social.credential)
	return {"action":action,"id":id,"time":timestamp,"signature":Marshalls.raw_to_base64(proof)}

func _delete(id:String)->void:
	_confirm("Permanently remove this addon from the community Workshop? Installed copies are unaffected.",func():
		var payload:=_dev_payload("delete",id)
		if payload.is_empty():return
		var result:Dictionary=await _call(payload)
		if result.has("error"):_notice(result.error)
		else:_select(page),"Delete")

func _reports(parent:VBoxContainer)->void:
	var payload:=_dev_payload("reports","all")
	if payload.is_empty():return
	var result:Dictionary=await _call(payload)
	if not is_instance_valid(parent):return
	if result.has("error"):_notice(result.error);return
	_notice("No reports" if result.get("reports",[]).is_empty() else "Community reports")
	for row in result.get("reports",[]):
		var box:=VBoxContainer.new();parent.add_child(box)
		menu._label(box,str(row.get("name","Deleted addon"))+" • "+str(row.reason),17)
		menu._label(box,str(row.detail),14)
		if row.get("name")!=null:menu._button(box,"Delete addon",_delete.bind(str(row.addon)))
