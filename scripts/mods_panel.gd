extends RefCounted
const Exchange=preload("res://scripts/map_exchange.gd")
var menu
var host
var current:="All"
func _init(frontend)->void:
 menu=frontend;host=menu.host
func build(parent:VBoxContainer)->void:
 menu._label(parent,"Mods",22)
 var imports:=HFlowContainer.new();parent.add_child(imports)
 menu._button(imports,"Import .phoriaaddon",_choose.bind("addon"))
 menu._button(imports,"Import character / object",_choose.bind("model"))
 menu._button(imports,"Import shader style",_choose.bind("style"))
 menu._button(imports,"Import map",_choose.bind("map"))
 menu._label(parent,"Installed mods",18)
 var filters:=HFlowContainer.new();parent.add_child(filters)
 for tab in ["All","Add-ons","Characters","Objects","Styles","Maps"]:
  var button:Button=menu._button(filters,tab,_filter.bind(tab));button.toggle_mode=true;button.set_pressed_no_signal(tab==current)
 if current in ["All","Add-ons"]:
  for id in host.phoria_addons.entries:
   var d:Dictionary=host.phoria_addons.entries[id]
   var row:=HBoxContainer.new();parent.add_child(row)
   var title:Label=menu._label(row,str(d.name)+("  •  On" if d.enabled else "  •  Off"),16);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   menu._button(row,"Disable" if d.enabled else "Enable",_toggle.bind(id))
   menu._button(row,"Remove",_remove.bind(id))
 if current in ["All","Characters","Objects"]:
  for key in host.creator_mods.entries:
   var d:Dictionary=host.creator_mods.entries[key]
   if current=="Characters" and d.type!="character" or current=="Objects" and d.type!="object":continue
   menu._label(parent,str(d.name)+"  •  "+str(d.type).capitalize()+"  •  Installed",16)
 if current in ["All","Styles"]:
  for i in range(host.presentation_settings.shader_styles.entries.size()):
   var d:Dictionary=host.presentation_settings.shader_styles.entries[i]
   var row:=HBoxContainer.new();parent.add_child(row)
   var label:Label=menu._label(row,d.name+"  •  Shader style",16);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
   menu._button(row,"Use",_use_style.bind(i))
 if current in ["All","Maps"]:
  for name in DirAccess.get_files_at("user://maps"):
   if name.ends_with(".dmap.json"):menu._label(parent,name.trim_suffix(".dmap.json")+"  •  Map",16)
 if current in ["All","Add-ons"]:
  for id in host.phoria_addons.live:
   var api=host.phoria_addons.live[id].api
   for title in api.tabs:
    var section:=VBoxContainer.new();parent.add_child(section);menu._label(section,title,18);api.tabs[title].call(section)
func _filter(tab:String)->void:
 current=tab;menu._show_settings_category("Mods")
func _notice(message:String)->void:
 var d:=AcceptDialog.new();d.dialog_text=message;menu.root.add_child(d);d.confirmed.connect(d.queue_free);d.canceled.connect(d.queue_free);d.popup_centered()
func _refresh()->void:
 menu._apply_preferences();menu._show_settings_category("Mods")
func _use_style(i:int)->void:
 host.presentation_settings.select_style(host.presentation_settings.STYLE_NAMES.size()+i);host.presentation_settings.save();_refresh()
func _choose(kind:String)->void:
 if kind=="map" and not menu.editor.ensure_maker():return
 var d:=FileDialog.new();d.access=FileDialog.ACCESS_FILESYSTEM;d.use_native_dialog=true;d.file_mode=FileDialog.FILE_MODE_OPEN_FILE
 d.title="Import "+kind;d.filters=PackedStringArray({"addon":["*.phoriaaddon ; Phoria add-on ZIP","*.zip ; Phoria add-on ZIP"],"model":["*.phoriamod ; Character or object"],"style":["*.phoriastyle ; Shader style","*.gdshader ; Godot shader"],"map":["*.phoriamap ; Phoria map"]}[kind])
 # Custom extensions often have no registered MIME type on Android.
 if OS.get_name()=="Android":d.filters=PackedStringArray(["*.* ; All files"])
 var downloads:=OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
 if not downloads.is_empty() and DirAccess.dir_exists_absolute(downloads):d.current_dir=downloads
 menu.root.add_child(d)
 d.file_selected.connect(func(path:String):
  var message:=""
  match kind:
   "addon":
    var key:String=host.phoria_addons.install(path)
    message=host.phoria_addons.error if key.is_empty() else "Installed disabled. Enable it from Add-ons."
   "model":
    var key:String=host.creator_mods.import_mod(path)
    message=host.creator_mods.error if key.is_empty() else "Imported model."
   "style":
    var s=host.presentation_settings.shader_styles
    var active:String=str(host.presentation_settings.values.get("shader_style_id",""))
    message="Imported shader style." if s.import_style(path) else s.error
    if not active.is_empty():
     for i in range(s.entries.size()):
      if s.entries[i].id==active:host.presentation_settings.select_style(host.presentation_settings.STYLE_NAMES.size()+i);break
   "map":
    var result:=Exchange.import_map(path,host.map_maker);message=result.message
  d.queue_free();_refresh();_notice(message))
 d.canceled.connect(d.queue_free);d.popup_centered_ratio(.85)
func _toggle(id:String)->void:
 var manager=host.phoria_addons
 if manager.entries[id].enabled:
  if not manager.disable(id):_notice(manager.error)
  _refresh();return
 if not str(manager.entries[id].manifest.get("entrypoint","")).is_empty():
  var dialog:=ConfirmationDialog.new();dialog.dialog_text="This add-on contains executable GDScript. It can access your files, network and game state with all of the game's permissions. Only enable code you trust.";dialog.ok_button_text="Trust and enable";menu.root.add_child(dialog)
  dialog.confirmed.connect(func():dialog.queue_free();_enable(id,true))
  dialog.canceled.connect(dialog.queue_free);dialog.popup_centered();return
 _enable(id,false)
func _enable(id:String,trust:bool)->void:
 if not host.phoria_addons.enable(id,trust):_notice(host.phoria_addons.error)
 _refresh()
func _remove(id:String)->void:
 var d:=ConfirmationDialog.new();d.dialog_text="Remove this add-on and its generated catalog entries?";menu.root.add_child(d)
 d.confirmed.connect(func():host.phoria_addons.remove(id);d.queue_free();_refresh())
 d.canceled.connect(d.queue_free);d.popup_centered()
