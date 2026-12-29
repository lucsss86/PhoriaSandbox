extends RefCounted
## ZIP-based packages. An executable add-on is deliberately NOT a sandbox.
const ROOT="user://phoria_addons"
const MAX_ARCHIVE=128*1024*1024
const MAX_FILE=64*1024*1024
const MAX_TOTAL=256*1024*1024
const MAX_ENTRIES=512
const Exchange=preload("res://scripts/map_exchange.gd")
const API=preload("res://scripts/phoria_addon_api.gd")
var entries:Dictionary={}
var live:Dictionary={}
var error:=""
var host
func _init()->void:
 refresh()
func refresh()->void:
 entries.clear();DirAccess.make_dir_recursive_absolute(ROOT)
 for id in DirAccess.get_directories_at(ROOT):
  if not id.is_valid_identifier():continue
  var d:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT.path_join(id).path_join("installed.json")))
  if d is Dictionary and d.get("id","")==id:entries[id]=d
func _valid_manifest(d:Variant,names:Dictionary)->bool:
 if not d is Dictionary or d.get("format","")!="phoriaaddon" or d.get("version",0)!=1:return false
 var id:Variant=d.get("id");var title:Variant=d.get("name")
 if not id is String or not id.is_valid_identifier() or id.length()>64 or not title is String or title.strip_edges().is_empty() or title.length()>80:return false
 var packages:Variant=d.get("packages",[])
 if not packages is Array or packages.size()>64:return false
 var seen:Dictionary={}
 for p in packages:
  if not p is String or not names.has(p) or p.get_extension().to_lower() not in ["phoriamod","phoriastyle","phoriamap"] or seen.has(p):return false
  seen[p]=true
 var entry:Variant=d.get("entrypoint","")
 if not entry is String or (not entry.is_empty() and (not names.has(entry) or not entry.ends_with(".gd") or int(names[entry])>262144)):return false
 return true
func _write_state(d:Dictionary)->bool:
 var path:String=ROOT.path_join(d.id).path_join("installed.json")
 var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
 if f==null:return false
 f.store_string(JSON.stringify(d));var ok:=f.get_error()==OK;f.close()
 return ok and DirAccess.rename_absolute(path+".tmp",path)==OK
func _delete_tree(path:String)->void:
 for file in DirAccess.get_files_at(path):DirAccess.remove_absolute(path.path_join(file))
 for dir in DirAccess.get_directories_at(path):_delete_tree(path.path_join(dir))
 DirAccess.remove_absolute(path)
func install(path:String)->String:
 error=""
 var names:=preload("res://scripts/phoria_zip.gd").index(path)
 if not names.has("manifest.json"):error="Invalid or oversized add-on ZIP";return ""
 var zip:=ZIPReader.new()
 if zip.open(path)!=OK:error="Cannot open ZIP";return ""
 var manifest:Variant=JSON.parse_string(zip.read_file("manifest.json").get_string_from_utf8())
 if not _valid_manifest(manifest,names):zip.close();error="Invalid add-on manifest";return ""
 var id:String=manifest.id
 var folder:String=ROOT.path_join(id)
 if DirAccess.dir_exists_absolute(folder):zip.close();error="Add-on ID is already installed; remove it first";return ""
 DirAccess.make_dir_recursive_absolute(folder.path_join("files"))
 for file in names:
  var target:String=folder.path_join("files").path_join(file)
  DirAccess.make_dir_recursive_absolute(target.get_base_dir())
  var bytes:=zip.read_file(file)
  var out:=FileAccess.open(target,FileAccess.WRITE)
  if bytes.size()!=int(names[file]) or out==null:
   zip.close();_delete_tree(folder);error="Incomplete add-on extraction";return ""
  out.store_buffer(bytes);var ok:=out.get_error()==OK;out.close()
  if not ok:zip.close();_delete_tree(folder);error="Could not save add-on";return ""
 zip.close()
 var d:Dictionary={"id":id,"name":manifest.name,"manifest":manifest,"enabled":false,"trusted":false,"receipts":[]}
 if not _write_state(d):_delete_tree(folder);error="Could not save add-on registry";return ""
 entries[id]=d;return id
func _refresh_catalogs()->void:
 if not is_instance_valid(host):return
 host.creator_mods.cache.clear();host.creator_mods.refresh()
 if host.selected_model not in ["Homer","Fred","Modern Fred","Wilma","Modern Wilma","ALS","Endorphin"] and not host.Pauly.is_pauly(host.selected_model) and not host.creator_mods.entries.has(host.selected_model):host.select_character_model("Fred")
 var settings=host.presentation_settings
 var selected:String=str(settings.values.get("shader_style_id",""))
 settings.shader_styles.refresh()
 if not selected.is_empty():
  settings.select_style(0)
  for i in range(settings.shader_styles.entries.size()):
   if settings.shader_styles.entries[i].id==selected:settings.select_style(settings.STYLE_NAMES.size()+i);break
  settings.save()
func _remove_receipts(d:Dictionary)->void:
 # Only generated registrations belong to the add-on. Keep originals and the
 # immutable package; remove generated copies on disable, restoring from ZIP on enable.
 for row in d.receipts:
  var path:String=row.path
  if row.kind=="character":_delete_tree(path)
  else:DirAccess.remove_absolute(path)
 d.receipts=[]
 _refresh_catalogs()
func _move_receipts(d:Dictionary,activate:bool)->bool:
 var folder:String=ROOT.path_join(d.id).path_join("inactive")
 DirAccess.make_dir_recursive_absolute(folder)
 var moved:Array=[]
 for i in range(d.receipts.size()):
  var row:Dictionary=d.receipts[i]
  var original:String=row.path
  var parked:String=folder.path_join(str(i))
  var source:String=parked if activate else original
  var target:String=original if activate else parked
  if not FileAccess.file_exists(source) and not DirAccess.dir_exists_absolute(source):continue
  if FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target) or DirAccess.rename_absolute(source,target)!=OK:
   for pair in moved:DirAccess.rename_absolute(pair[1],pair[0])
   error="Could not move generated add-on entry without overwriting existing data";return false
  moved.append([source,target])
 _refresh_catalogs()
 return true
func _provision(d:Dictionary)->bool:
 if not d.receipts.is_empty():return _move_receipts(d,true)
 for file in d.manifest.get("packages",[]):
  var path:String=ROOT.path_join(d.id).path_join("files").path_join(file)
  match file.get_extension().to_lower():
   "phoriamod":
    var key:String=host.creator_mods.import_mod(path)
    if key.is_empty():error=host.creator_mods.error;_remove_receipts(d);return false
    d.receipts.append({"kind":"character","path":host.creator_mods.ROOT.path_join(key)})
   "phoriastyle":
    var prior:Dictionary={}
    for style in host.presentation_settings.shader_styles.entries:prior[style.id]=true
    if not host.presentation_settings.shader_styles.import_style(path,d.id):error=host.presentation_settings.shader_styles.error;_remove_receipts(d);return false
    for style in host.presentation_settings.shader_styles.entries:
     if not prior.has(style.id):d.receipts.append({"kind":"style","path":host.presentation_settings.shader_styles.DIR.path_join(style.id+".json")})
   "phoriamap":
    if host.map_maker==null:error="Map maker not available";_remove_receipts(d);return false
    var result:=Exchange.import_map(path,host.map_maker)
    if not result.ok:error=result.message;_remove_receipts(d);return false
    d.receipts.append({"kind":"map","path":Exchange.FOLDER.path_join(result.name+".dmap.json")})
 return true
func _start_code(d:Dictionary)->bool:
 var entry:String=d.manifest.get("entrypoint","")
 if entry.is_empty() or live.has(d.id):return true
 if not d.trusted:error="Executable add-on requires explicit trust";return false
 var base:String=ROOT.path_join(d.id).path_join("files")
 var script:=GDScript.new()
 script.source_code=FileAccess.get_file_as_string(base.path_join(entry))
 if script.reload()!=OK or not script.can_instantiate():error="Add-on GDScript failed to compile";return false
 var instance:Variant=script.new()
 if not instance is Node:
  if instance is Object and not instance is RefCounted:instance.free()
  error="Entry script must extend Node";return false
 if not instance.has_method("phoria_start"):
  instance.free();error="Missing phoria_start(api)";return false
 var api=API.new(host,base,d.id)
 live[d.id]={"node":instance,"api":api}
 host.add_child(instance);instance.phoria_start(api)
 return true
func start_enabled(studio)->void:
 host=studio
 if OS.get_cmdline_user_args().has("--no-addons"):return
 for id in entries:
  var d:Dictionary=entries[id]
  if d.enabled and (not _provision(d) or not _start_code(d)):
   push_warning("Add-on "+id+": "+error);d.enabled=false;_remove_receipts(d);_write_state(d)
func enable(id:String,trust:bool=false)->bool:
 error=""
 if not entries.has(id) or not is_instance_valid(host):return false
 var d:Dictionary=entries[id]
 if d.enabled:return true
 if not str(d.manifest.get("entrypoint","")).is_empty() and not trust:error="Explicit trust required";return false
 d.trusted=trust
 if not _provision(d):return false
 # Save before executing. If the script fails/crashes, user can clear enabled state from installed.json.
 d.enabled=true
 if not _write_state(d):d.enabled=false;_remove_receipts(d);error="Could not persist settings";return false
 if not _start_code(d):
  d.enabled=false;_remove_receipts(d);_write_state(d);return false
 _refresh_catalogs();return true
func disable(id:String)->bool:
 if not entries.has(id):return false
 var d:Dictionary=entries[id]
 if live.has(id):
  var obj:Node=live[id].node
  if is_instance_valid(obj):
   if obj.has_method("phoria_stop"):obj.phoria_stop()
   obj.queue_free()
  live[id].api.cleanup();live.erase(id)
 if not _move_receipts(d,false):return false
 d.enabled=false;d.trusted=false;return _write_state(d)
func remove(id:String)->bool:
 if not entries.has(id) or not disable(id):return false
 _delete_tree(ROOT.path_join(id));entries.erase(id);return true
