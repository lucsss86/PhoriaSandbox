extends Node
const PROFILE="user://server_profile.cfg"
const CREDENTIAL="user://creator.phoriadev"
const BANS="user://server_bans.cfg"
const AVATARS=["Fred","Wilma","Homer","Endorphin"]
const AVATAR_PATHS=["res://assets/skins/preview_fred.png","res://assets/skins/preview_wilma.png","res://assets/skins/preview_homer.png","res://assets/skins/preview_endorphin.png"]
const LEVELS=["Zero restriction","Minimum","Restrictive"]
const SEVERE=["nigger","nigga","faggot","kike","chink","spic","tranny","retard","macaco","viado","bicha"]
const SWEAR=["fuck","shit","bitch","cunt","asshole","motherfucker","whore","puta","caralho","merda","porra","fodase"]
const RESERVED=["creator","admin","moderator","developer","staff"]
var lan
var username="Player"
var avatar:=0
var custom_avatar:=PackedByteArray()
const AVATAR_SIZE:=96
const AVATAR_BYTES:=36864
var install_id=""
var credential:CryptoKey
var public_key:=CryptoKey.new()
var crypto:=Crypto.new()
var roster:Dictionary={}
var identities:Dictionary={}
var challenges:Dictionary={}
var bans:Dictionary={}
var last_chat:Dictionary={}
var last_admin:Dictionary={}
var restriction:=1
var blacklist:Array=[]
var history:Array[String]=[]
var layer:CanvasLayer
var bar:HBoxContainer
var panel:PanelContainer
var content:VBoxContainer
var active_page=""
var chat_text:LineEdit
var chat_log:RichTextLabel
var markers:Dictionary={}
var status=""
var join_dialog:ConfirmationDialog
var ui_clock:=0.0
var room_stamp=""
var textures:Dictionary={}
const PUBLIC_PEM = """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAhmf7WqLv4ZlbibhjtiPe
XGnXoy/dF8nwL69Aq3YvZdjnVKyYbI+VB3HIdqhcCTGUmWkGmMWPBzrmo7/QuXC2
gYu9SOc/OPL0USi020geJwT4mumHFaT2xAiABL3TJruME/7vpoYeDlxc81Un6IS1
eLA/3KnFdmqONLAlE8Vuzy+a8dJzWfAs6DnNfBhiVVjIdFJxr33y/l+MDmbP80no
9obw/qPkoKfikhh9JVfC3rBn1aMsRRbvhOFM53csh+YMCF4EM8bSLViaPeMNzZp5
33Q5s5XqaUnUdmkgB5k2m9UlgkRQhzLlBwBdwuqQKvkprHL/mJ7tKgyIDsZ4w6iv
fQIDAQAB
-----END PUBLIC KEY-----
"""
func setup(server)->void:
	lan=server
	public_key.load_from_string(PUBLIC_PEM,true)
	var cfg:=ConfigFile.new();cfg.load(PROFILE)
	username=str(cfg.get_value("profile","name","Player"))
	if not valid_name(username):username="Player"
	avatar=clampi(int(cfg.get_value("profile","avatar",0)),0,3)
	custom_avatar=cfg.get_value("profile","image",PackedByteArray())
	if custom_avatar.size()!=AVATAR_BYTES:custom_avatar=PackedByteArray()
	install_id=str(cfg.get_value("profile","id",""))
	if not valid_install(install_id):install_id=crypto.generate_random_bytes(16).hex_encode()
	_save_profile()
	var ban_cfg:=ConfigFile.new()
	if ban_cfg.load(BANS)==OK:
		var saved:Variant=ban_cfg.get_value("server","ids",{})
		if saved is Dictionary:bans=saved
	if FileAccess.file_exists(CREDENTIAL):_load_credential(FileAccess.get_file_as_string(CREDENTIAL))
func valid_install(id:String)->bool:return id.length()==32 and id.is_valid_hex_number()
func _save_profile()->void:
	var cfg:=ConfigFile.new()
	cfg.set_value("profile","image",custom_avatar);cfg.set_value("profile","name",username);cfg.set_value("profile","avatar",avatar);cfg.set_value("profile","id",install_id);cfg.save(PROFILE)
func _save_bans()->void:
	var cfg:=ConfigFile.new();cfg.set_value("server","ids",bans);cfg.save(BANS)
func normalized(value:String)->String:
	var out=""
	for ch in value.to_lower():
		var c:String={"0":"o","1":"i","3":"e","4":"a","5":"s","7":"t","@":"a","$":"s","á":"a","à":"a","ã":"a","é":"e","í":"i","ó":"o","ú":"u","ç":"c"}.get(ch,ch)
		if c in "abcdefghijklmnopqrstuvwxyz0123456789":out+=c
	return out
func _matches(value:String,words:Array)->bool:
	var text:=normalized(value)
	for word in words:
		var key:=normalized(str(word))
		if not key.is_empty() and text.contains(key):return true
	return false
func valid_name(value:String)->bool:
	if value.length()<1 or value.length()>20 or value!=value.strip_edges():return false
	for ch in value:
		if not ch in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 _-":return false
	return not _matches(value,SEVERE+SWEAR+RESERVED) and not normalized(value).is_empty()
func allowed_chat(value:String)->bool:
	if value.length()<1 or value.length()>240:return false
	for i in range(value.length()):
		if value.unicode_at(i)<32 or value.unicode_at(i)==127:return false
	return not _matches(value,blacklist) and (restriction<1 or not _matches(value,SEVERE)) and (restriction<2 or not _matches(value,SWEAR))
func _proof(nonce:String)->PackedByteArray:return ("phoria-dev-v1:"+nonce).sha256_buffer()
func _load_credential(pem:String)->bool:
	if pem.length()>8192:return false
	var key:=CryptoKey.new()
	if key.load_from_string(pem)!=OK or key.is_public_only():return false
	var proof:=_proof("local-credential-validation")
	if not crypto.verify(HashingContext.HASH_SHA256,proof,crypto.sign(HashingContext.HASH_SHA256,proof,key),public_key):return false
	credential=key;return true
func _button(parent:Node,title:String,action:Callable)->Button:
	var b:=Button.new();b.text=title;parent.add_child(b);b.pressed.connect(action);return b
func _label(parent:Node,title:String)->Label:
	var l:=Label.new();l.text=title;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(l);return l
func profile_controls(parent:VBoxContainer)->void:
	_label(parent,"Your multiplayer profile")
	var name_box:=LineEdit.new();name_box.max_length=20;name_box.text=username;parent.add_child(name_box)
	var picker:=OptionButton.new();parent.add_child(picker)
	for i in range(AVATARS.size()):picker.add_icon_item(avatar_texture(i),AVATARS[i])
	picker.select(avatar)
	var preview:=TextureRect.new();preview.custom_minimum_size=Vector2(96,96);preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;parent.add_child(preview)
	preview.texture=_round_avatar(avatar,custom_avatar)
	_button(parent,"Import and crop image",func():_pick_avatar(parent,preview))
	_button(parent,"Use default avatar",func():custom_avatar=PackedByteArray();preview.texture=_round_avatar(picker.selected,custom_avatar);_save_profile())
	picker.item_selected.connect(func(i):preview.texture=_round_avatar(i,custom_avatar))
	var hint:=_label(parent,"Creator credential loaded" if credential!=null else "Username: up to 20 characters")
	_button(parent,"Save profile",func():
		var n:=name_box.text.strip_edges()
		if not valid_name(n):hint.text="Name rejected. Choose a different name.";return
		username=n;avatar=picker.selected;_save_profile();hint.text="Profile saved; applies next time you join.")
	_button(parent,"Import Creator .phoriadev",func():
		var dialog:=FileDialog.new();dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.use_native_dialog=true;dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;dialog.filters=PackedStringArray(["*.* ; All files"]);parent.add_child(dialog)
		dialog.file_selected.connect(func(path:String):
			var f:=FileAccess.open(path,FileAccess.READ)
			if f==null or f.get_length()>8192:hint.text="Invalid credential file";dialog.queue_free();return
			var pem:=f.get_as_text();f.close()
			if _load_credential(pem):
				var out:=FileAccess.open(CREDENTIAL,FileAccess.WRITE)
				if out!=null:out.store_string(pem);out.close();hint.text="Creator credential verified. Rejoin to activate."
				else:hint.text="Verified for this session; could not save."
			else:hint.text="Invalid Creator credential."
			dialog.queue_free())
		dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.85))
	_button(parent,"Forget Creator credential",func():
		credential=null;DirAccess.remove_absolute(CREDENTIAL);hint.text="Credential removed; applies on next join.")
func avatar_texture(index:int)->Texture2D:
	index=clampi(index,0,3)
	if not textures.has(index):
		var path:String=AVATAR_PATHS[index]
		if ResourceLoader.exists(path):textures[index]=preload("res://scripts/profile_thumbnail.gd").texture(path)
		else:textures[index]=null
	return textures[index]
func start_host()->void:
	roster[1]={"name":username,"avatar":avatar,"image":custom_avatar,"creator":credential!=null,"actor":-1}
	identities[1]=install_id
	refresh_roster()
func admission(name_value:String,avatar_value:int,id:String)->String:
	if not valid_name(name_value) or not valid_install(id) or avatar_value<0 or avatar_value>=4:return "Invalid profile"
	if bans.has(id.sha256_text()):return "Banned from this server"
	for current in identities.values():
		if current==id:return "Profile is already connected"
	return ""
func add_guest(peer_id:int,name_value:String,avatar_value:int,id:String)->void:
	roster[peer_id]={"name":name_value,"avatar":avatar_value,"creator":false,"actor":-1}
	identities[peer_id]=id
	refresh_roster()
	var nonce:=crypto.generate_random_bytes(32).hex_encode()
	challenges[peer_id]={"nonce":nonce,"expires":Time.get_ticks_msec()+15000}
	_challenge.rpc_id(peer_id,nonce)
func remove_guest(peer_id:int)->void:
	roster.erase(peer_id);identities.erase(peer_id);challenges.erase(peer_id);last_chat.erase(peer_id);last_admin.erase(peer_id);refresh_roster()
func refresh_roster()->void:
	if not lan.is_host():return
	for id in roster:
		roster[id].actor=int(lan.host.sandbox.hero) if id==1 and not lan.skate_room else int(lan.guests.get(id,-1))
	for id in lan.guests:
		if roster.has(id):_receive_roster.rpc_id(id,roster,restriction)
	_refresh_page()
@rpc("authority","call_remote","reliable")
func _receive_roster(rows:Dictionary,level:int)->void:
	if not lan.is_client():return
	roster=rows
	if not avatar_sent:
		avatar_sent=true
		if not custom_avatar.is_empty():_upload_avatar.rpc_id(1,custom_avatar)
	restriction=clampi(level,0,2);_refresh_page()
@rpc("authority","call_remote","reliable")
func _challenge(nonce:String)->void:
	if not lan.is_client() or credential==null or nonce.length()!=64 or not nonce.is_valid_hex_number():return
	var sig:=crypto.sign(HashingContext.HASH_SHA256,_proof(nonce),credential)
	if not sig.is_empty():_claim.rpc_id(1,sig)
@rpc("any_peer","call_remote","reliable")
func _claim(sig:PackedByteArray)->void:
	var id:=multiplayer.get_remote_sender_id()
	if not lan.is_host() or not challenges.has(id) or not roster.has(id):return
	var pending:Dictionary=challenges[id];challenges.erase(id)
	if Time.get_ticks_msec()>int(pending.expires) or sig.size()>512:return
	if crypto.verify(HashingContext.HASH_SHA256,_proof(pending.nonce),sig,public_key):
		roster[id].creator=true;refresh_roster()
func display_name(id:int)->String:
	var row:Dictionary=roster.get(id,{})
	return str(row.get("name","Player"))+(" (Creator😛)" if bool(row.get("creator",false)) else "")
func is_creator(id:int)->bool:return bool(roster.get(id,{}).get("creator",false))
func _can_admin(id:int)->bool:return id==1 or (roster.has(id) and is_creator(id))
func _local_admin()->bool:return _can_admin(multiplayer.get_unique_id())
func _send_text()->void:
	if not is_instance_valid(chat_text):return
	var value:=chat_text.text.strip_edges();chat_text.clear()
	if lan.is_host():_handle_chat(1,value)
	else:_submit_chat.rpc_id(1,value)
@rpc("any_peer","call_remote","reliable")
func _submit_chat(value:String)->void:
	if lan.is_host():_handle_chat(multiplayer.get_remote_sender_id(),value)
func _handle_chat(id:int,value:String)->void:
	if not roster.has(id):return
	var now:=Time.get_ticks_msec()
	if now-int(last_chat.get(id,-10000))<1000:return
	last_chat[id]=now
	if not allowed_chat(value):
		if id==1:_append("Message blocked by server rules.")
		else:_notice.rpc_id(id,"Message blocked by server rules.")
		return
	var line:=display_name(id)+": "+value
	_append(line)
	for guest in lan.guests:
		if roster.has(guest):_deliver_chat.rpc_id(guest,line)
@rpc("authority","call_remote","reliable")
func _deliver_chat(line:String)->void:
	if lan.is_client():_append(line.left(300))
@rpc("authority","call_remote","reliable")
func _notice(message:String)->void:_append(message.left(150))
func _append(line:String)->void:
	history.append(line)
	if history.size()>50:history.pop_front()
	if is_instance_valid(chat_log):chat_log.text="\n".join(history);chat_log.scroll_to_line(chat_log.get_line_count()-1)
func _admin(kind:String,target:int,value:String="")->void:
	if lan.is_host():_handle_admin(1,kind,target,value)
	else:_admin_request.rpc_id(1,kind,target,value)
@rpc("any_peer","call_remote","reliable")
func _admin_request(kind:String,target:int,value:String)->void:
	if lan.is_host():_handle_admin(multiplayer.get_remote_sender_id(),kind,target,value)
func _handle_admin(sender:int,kind:String,target:int,value:String)->void:
	if not _can_admin(sender) or not roster.has(sender):return
	var now:=Time.get_ticks_msec()
	if now-int(last_admin.get(sender,-10000))<350:return
	last_admin[sender]=now
	match kind:
		"restriction":restriction=clampi(target,0,2);refresh_roster()
		"blacklist":
			if value.length()>1024:return
			blacklist=[]
			for word in value.split(",",false,31):
				var w:=word.strip_edges().left(48)
				if normalized(w).length()>=2:blacklist.append(w)
			refresh_roster()
		"kick","ban":
			if target<=1 or target==sender or not roster.has(target) or not identities.has(target):return
			if kind=="ban":bans[str(identities[target]).sha256_text()]=true;_save_bans()
			lan.peer.disconnect_peer(target)
		"clear_bans":
			if sender==1:bans.clear();_save_bans();_refresh_page()
func reset()->void:
	avatar_sent=false;round_textures.clear();roster.clear();identities.clear();challenges.clear();last_chat.clear();last_admin.clear();history.clear();blacklist.clear();restriction=1;active_page=""
	for marker in markers.values():
		if is_instance_valid(marker):marker.queue_free()
	markers.clear();_clear_hold_markers()
	if is_instance_valid(layer):layer.queue_free()
	layer=null;panel=null;chat_log=null;chat_text=null
func contains(event:InputEvent)->bool:
	if not is_instance_valid(layer) or not layer.visible:return false
	if event is InputEventKey and is_instance_valid(chat_text) and chat_text.has_focus():return true
	if event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventScreenTouch or event is InputEventScreenDrag:
		return (bar.visible and bar.get_global_rect().has_point(event.position)) or (is_instance_valid(panel) and panel.visible and panel.get_global_rect().has_point(event.position))
	return false
func _process(dt:float)->void:
	if lan==null:return
	var live:bool=(lan.ready_for_clients or lan.world_ready) and not lan.host.frontend_active
	if not live:
		if is_instance_valid(layer):layer.hide()
		for marker in markers.values():
			if is_instance_valid(marker):marker.hide()
		_clear_hold_markers()
		return
	if not is_instance_valid(layer):_build_ui()
	layer.show()
	bar.reset_size()
	bar.position=Vector2(maxf(8.0,lan.host.ui_root.size.x-bar.size.x-12.0),lan.overlay_top())
	panel.position=Vector2(maxf(8.0,lan.host.ui_root.size.x-panel.size.x-12.0),lan.overlay_top()+44.0)
	var obstructed:bool=not lan.overlay_available(bar.get_global_rect())
	bar.visible=not obstructed
	panel.visible=not obstructed and not active_page.is_empty()
	_update_markers()
	_update_held()
	ui_clock+=dt
	if ui_clock>1.0:
		ui_clock=0.0
		if active_page=="Servers" and not is_instance_valid(join_dialog):
			var stamp:String=JSON.stringify(lan.internet.rooms)
			if stamp!=room_stamp:room_stamp=stamp;_refresh_page()
func _build_ui()->void:
	layer=CanvasLayer.new();layer.layer=95;add_child(layer)
	bar=HBoxContainer.new();layer.add_child(bar)
	var menu:=MenuButton.new();menu.text="Multiplayer";bar.add_child(menu)
	menu.get_popup().about_to_popup.connect(func():
		var popup:=menu.get_popup();popup.clear()
		for page in ["Chat","Servers","Host panel","Creator panel","Main menu"]:
			if page=="Host panel" and not lan.is_host():continue
			if page=="Creator panel" and not is_creator(multiplayer.get_unique_id()):continue
			popup.add_item(page))
	menu.get_popup().id_pressed.connect(func(id):
		var page:String=menu.get_popup().get_item_text(menu.get_popup().get_item_index(id))
		if page=="Main menu":lan.host._open_main_menu()
		else:_open(page))
	panel=PanelContainer.new();layer.add_child(panel);panel.position=Vector2(12,95);panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT);panel.grow_horizontal=Control.GROW_DIRECTION_BEGIN;panel.offset_top=140;panel.offset_right=-12;panel.custom_minimum_size=Vector2(300,0);panel.hide()
	content=VBoxContainer.new();panel.add_child(content)
func _open(page:String)->void:
	if active_page==page:active_page="";panel.hide();return
	active_page=page;panel.show();_refresh_page()
func _refresh_page()->void:
	if not is_instance_valid(panel):return
	var creator_button=bar.get_node_or_null("CreatorPanel")
	if creator_button!=null:creator_button.visible=is_creator(multiplayer.get_unique_id())
	if active_page.is_empty() or active_page=="Chat" and is_instance_valid(chat_log):return
	for child in content.get_children():content.remove_child(child);child.queue_free()
	chat_log=null;chat_text=null
	_label(content,active_page)
	if active_page=="Chat":
		_label(content,"Server chat • "+LEVELS[restriction])
		chat_log=RichTextLabel.new();chat_log.bbcode_enabled=false;chat_log.custom_minimum_size=Vector2(280,180);chat_log.scroll_following=true;chat_log.text="\n".join(history);content.add_child(chat_log)
		chat_text=LineEdit.new();chat_text.placeholder_text="Message";chat_text.max_length=240;content.add_child(chat_text);chat_text.text_submitted.connect(func(_value):_send_text())
		_button(content,"Send",_send_text)
	elif active_page=="Servers":
		_label(content,"In this room: "+str(roster.size()))
		for id in roster:
			var row:=HBoxContainer.new();content.add_child(row)
			var pic:=TextureRect.new();pic.custom_minimum_size=Vector2(44,44);pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;pic.texture=_player_avatar(id);row.add_child(pic)
			_label(row,display_name(id))
		_button(content,"Refresh public rooms",func():lan.internet.refresh())
		var shown:=0
		for room in lan.internet.rooms.values():
			if shown>=6:break
			shown+=1
			var row:=HBoxContainer.new();content.add_child(row)
			_label(row,str(room.get("name","Room"))+" • "+str(room.get("players",0))+"/4")
			var address:String=str(room.get("address",""))
			var port:int=int(room.get("port",0))
			var button:=_button(row,"Join",func():_confirm_join(address,port))
			button.disabled=int(room.get("players",0))>=4
		_button(content,"Leave to server browser",func():lan.stop(true))
	elif _local_admin():
		var picker:=OptionButton.new();content.add_child(picker)
		for title in LEVELS:picker.add_item(title)
		picker.select(restriction);picker.item_selected.connect(func(i):_admin("restriction",i))
		var words:=LineEdit.new();words.placeholder_text="Custom blacklist, comma separated";words.max_length=1024;words.text=",".join(blacklist);content.add_child(words)
		_button(content,"Save blacklist",func():_admin("blacklist",0,words.text))
		for id in roster:
			if id==1 or id==multiplayer.get_unique_id():continue
			var row:=HBoxContainer.new();content.add_child(row);_label(row,display_name(id))
			_button(row,"Kick",_admin.bind("kick",id));_button(row,"Ban",_admin.bind("ban",id))
		if lan.is_host():_button(content,"Clear local bans",_admin.bind("clear_bans",0))
	else:_label(content,"Not authorized.")
func _confirm_join(address:String,port:int)->void:
	if is_instance_valid(join_dialog):return
	join_dialog=ConfirmationDialog.new();join_dialog.dialog_text="Leave this room and join the selected server?";layer.add_child(join_dialog)
	join_dialog.confirmed.connect(func():
		join_dialog.queue_free();join_dialog=null;lan.stop(true);lan.join_room(address,port))
	join_dialog.canceled.connect(func():join_dialog.queue_free();join_dialog=null)
	join_dialog.popup_centered()
func _update_markers()->void:
	if lan.skate_room:return
	var me:=multiplayer.get_unique_id()
	for id in markers.keys():
		if not roster.has(id) or id==me:
			markers[id].queue_free();markers.erase(id)
	for id in roster:
		if id==me:continue
		var playroom:bool=lan.room_mode==0
		var at:=Vector3.ZERO
		var orientation:=Basis.IDENTITY
		if playroom:
			if not lan.player_views.has(id):continue
			var view:Transform3D=lan.player_views[id];at=view.origin;orientation=view.basis
		else:
			var rid:int=int(roster[id].get("actor",-1))
			var actor:int=rid if lan.is_host() else int(lan.remote_actors.get(rid,-1))
			if not lan.host.agents.has(actor):
				if markers.has(id):markers[id].hide()
				continue
			var nodes:Array=lan.host.agents[actor]["nodes"]
			if nodes.size()<=12:continue
			at=nodes[12].global_position+Vector3.UP*.42
		if not markers.has(id):
			var root:=Node3D.new();lan.host.add_child(root);markers[id]=root
			var label:=Label3D.new();label.name="Username";label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.font_size=32;label.outline_size=8;label.pixel_size=.004;root.add_child(label);label.position.y=.28
			var face:=Sprite3D.new();face.name="Profile";face.billboard=BaseMaterial3D.BILLBOARD_DISABLED if playroom else BaseMaterial3D.BILLBOARD_ENABLED;face.pixel_size=.005 if playroom else .0014;root.add_child(face)
			if playroom:
				var rim:=MeshInstance3D.new();var cylinder:=CylinderMesh.new();cylinder.top_radius=.24;cylinder.bottom_radius=.24;cylinder.height=.055;cylinder.radial_segments=48;rim.mesh=cylinder;rim.rotation.x=PI/2
				var black:=StandardMaterial3D.new();black.albedo_color=Color.BLACK;black.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;rim.material_override=black;root.add_child(rim)
				face.position.z=.029
				var back:=Sprite3D.new();back.name="Back";back.pixel_size=.005;back.rotation.y=PI;back.position.z=-.029;root.add_child(back)
		var root:Node3D=markers[id];root.show();root.global_transform=Transform3D(orientation,at)
		var label:Label3D=root.get_node("Username");label.global_position=at+Vector3.UP*(.4 if playroom else .28);label.text=display_name(id);label.modulate=Color.BLACK if is_creator(id) else Color.WHITE;label.outline_modulate=Color.WHITE if is_creator(id) else Color.BLACK
		var sprite:Sprite3D=root.get_node("Profile");sprite.texture=_player_avatar(id)
		if playroom:root.get_node("Back").texture=sprite.texture

var hold_markers:Dictionary={}
func _clear_hold_markers()->void:
	for row in hold_markers.values():
		for node in row:
			if is_instance_valid(node):node.queue_free()
	hold_markers.clear()

func _update_held()->void:
	var desired:Dictionary={}
	if not lan.skate_room:
		for id in lan.held_props:
			if id==multiplayer.get_unique_id():continue
			var key:String=lan.held_props[id]
			var body:RigidBody3D
			if lan.is_host():
				for prop in lan.host.props:
					if is_instance_valid(prop) and str(prop.get_meta("map_id",""))==key:body=prop;break
			else:body=lan.remote_props.get(key)
			if is_instance_valid(body):desired[id]=body
	for id in hold_markers.keys():
		if not desired.has(id) or not is_instance_valid(hold_markers[id][0]) or hold_markers[id][0].get_parent()!=desired[id]:
			for node in hold_markers[id]:
				if is_instance_valid(node):node.queue_free()
			hold_markers.erase(id)
	for id in desired:
		if hold_markers.has(id):
			var existing:Label3D=hold_markers[id][0]
			existing.global_position=desired[id].global_position+Vector3.UP*(Vector3(desired[id].get_meta("half",Vector3.ONE*.5)).length()+.25)
			continue
		var body:RigidBody3D=desired[id]
		var nodes:Array=[]
		var title:=Label3D.new();title.text=display_name(id);title.billboard=BaseMaterial3D.BILLBOARD_ENABLED;title.font_size=32;title.outline_size=8;title.pixel_size=.004;body.add_child(title);title.global_position=body.global_position+Vector3.UP*(Vector3(body.get_meta("half",Vector3.ONE*.5)).length()+.25);nodes.append(title)
		var material:=StandardMaterial3D.new();material.albedo_color=Color.WHITE;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.cull_mode=BaseMaterial3D.CULL_FRONT;material.grow=true;material.grow_amount=.025
		for mesh in body.find_children("*","MeshInstance3D",true,false):
			var outline:=MeshInstance3D.new();outline.mesh=mesh.mesh;outline.material_override=material;outline.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mesh.add_child(outline);nodes.append(outline)
		hold_markers[id]=nodes

var avatar_sent:=false
var round_textures:Dictionary={}
@rpc("any_peer","call_remote","reliable")
func _upload_avatar(data:PackedByteArray)->void:
	var id:=multiplayer.get_remote_sender_id()
	if not lan.is_host() or not roster.has(id) or roster[id].has("image"):return
	if data.size()!=0 and data.size()!=AVATAR_BYTES:return
	roster[id].image=data
	refresh_roster()

func _player_avatar(id:int)->Texture2D:
	var row:Dictionary=roster.get(id,{})
	var data:PackedByteArray=row.get("image",PackedByteArray())
	return _round_avatar(int(row.get("avatar",0)),data)

func _round_avatar(index:int,data:PackedByteArray)->Texture2D:
	var key:=str(index)+":"+str(hash(data))
	if round_textures.has(key):return round_textures[key]
	var img:Image
	if data.size()==AVATAR_BYTES:
		img=Image.create_from_data(AVATAR_SIZE,AVATAR_SIZE,false,Image.FORMAT_RGBA8,data)
	else:
		var tex:=avatar_texture(index)
		if tex==null:return null
		img=tex.get_image()
		if img.is_compressed():img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(AVATAR_SIZE,AVATAR_SIZE,Image.INTERPOLATE_LANCZOS)
	for y in range(AVATAR_SIZE):
		for x in range(AVATAR_SIZE):
			var d:=Vector2(x+.5,y+.5).distance_to(Vector2(48,48))
			var color:=img.get_pixel(x,y)
			if d>=44.0:color=Color.WHITE
			color.a*=clampf(48.0-d,0.0,1.0)
			img.set_pixel(x,y,color)
	var result:=ImageTexture.create_from_image(img)
	if round_textures.size()>32:round_textures.clear()
	round_textures[key]=result
	return result

func _pick_avatar(parent:Control,preview:TextureRect)->void:
	var dialog:=FileDialog.new();dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;dialog.use_native_dialog=true;dialog.filters=PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Images"]);parent.add_child(dialog)
	dialog.file_selected.connect(func(path:String):
		var file:=FileAccess.open(path,FileAccess.READ)
		if file==null or file.get_length()>8388608:dialog.queue_free();return
		file.close()
		var img:=Image.new()
		if img.load(path)!=OK or img.is_empty():dialog.queue_free();return
		img.convert(Image.FORMAT_RGBA8)
		_crop_avatar(parent,preview,img)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free);dialog.popup_centered_ratio(.85)

func _crop_avatar(parent:Control,preview:TextureRect,img:Image)->void:
	var dialog:=ConfirmationDialog.new();dialog.title="Crop profile picture";dialog.ok_button_text="Use picture";parent.add_child(dialog)
	var box:=VBoxContainer.new();dialog.add_child(box)
	var picture:=TextureRect.new();picture.custom_minimum_size=Vector2(160,160);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;box.add_child(picture)
	var sliders:Array[HSlider]=[]
	for title in ["Zoom","Horizontal position","Vertical position"]:
		_label(box,title)
		var slider:=HSlider.new();slider.min_value=0;slider.max_value=1;slider.step=.01;slider.value=.5 if title!="Zoom" else 0.0;slider.custom_minimum_size=Vector2(220,36);box.add_child(slider);sliders.append(slider)
	var crop:=func()->PackedByteArray:
		var side:=maxi(1,int(mini(img.get_width(),img.get_height())/lerpf(1.0,4.0,sliders[0].value)))
		var x:=int((img.get_width()-side)*sliders[1].value)
		var y:=int((img.get_height()-side)*sliders[2].value)
		var result:=img.get_region(Rect2i(x,y,side,side))
		result.resize(AVATAR_SIZE,AVATAR_SIZE,Image.INTERPOLATE_LANCZOS)
		return result.get_data()
	for slider in sliders:slider.value_changed.connect(func(_v):picture.texture=_round_avatar(avatar,crop.call()))
	picture.texture=_round_avatar(avatar,crop.call())
	dialog.confirmed.connect(func():custom_avatar=crop.call();_save_profile();preview.texture=_round_avatar(avatar,custom_avatar);dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()
