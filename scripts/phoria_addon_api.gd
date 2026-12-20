extends RefCounted
## Trusted extension API. GDScript is not isolated: only use code from known authors.
var host:Node
var root:String
var id:String
var tabs:Dictionary={}
var catalog_tabs:Dictionary={}
var gamemodes:Dictionary={}
var clips:Array[String]=[]
var cleanup_actions:Array[Callable]=[]
func _init(studio:Node,folder:String,addon_id:String)->void:
 host=studio;root=folder;id=addon_id
func file(relative:String)->String:
 if relative.is_absolute_path() or ":" in relative or "\\" in relative or ".." in relative.split("/"):return ""
 return root.path_join(relative)
func register_cleanup(action:Callable)->void:
 cleanup_actions.append(action)
func register_tab(title:String,builder:Callable)->bool:
 if title.strip_edges().is_empty() or not builder.is_valid():return false
 tabs[title]=builder;return true
func register_catalog_tab(title:String,builder:Callable)->bool:
 if title.strip_edges().is_empty() or not builder.is_valid() or host.catalog==null:return false
 var key:String=id+":"+title
 if not host.catalog.add_addon_tab(key,title,builder):return false
 catalog_tabs[key]=true;return true
func register_gamemode(title:String,start:Callable)->bool:
 if title.strip_edges().is_empty() or not start.is_valid():return false
 gamemodes[title]=start;return true
func register_animation(name:String,clip:Dictionary)->bool:
 if host.recovery==null or not name.is_valid_identifier():return false
 var frames:Variant=clip.get("frames",[]);var duration:Variant=clip.get("duration",0)
 if not frames is Array or frames.size()<2 or frames.size()>1800 or not (duration is float or duration is int) or not is_finite(float(duration)) or duration<=0:return false
 for frame in frames:
  if not frame is Array or frame.size()!=147:return false
  for x in frame:
   if not (x is float or x is int) or not is_finite(float(x)):return false
 var key:String=id+"_"+name
 if host.recovery.clips.has(key):return false
 host.recovery.clips[key]=clip.duplicate(true);clips.append(key);return true
func cleanup()->void:
 for action in cleanup_actions:
  if action.is_valid():action.call()
 if is_instance_valid(host) and host.recovery!=null:
  for key in clips:host.recovery.clips.erase(key)
 if is_instance_valid(host) and host.catalog!=null:
  for key in catalog_tabs:host.catalog.remove_addon_tab(key)
 clips.clear();tabs.clear();catalog_tabs.clear();gamemodes.clear();cleanup_actions.clear()
