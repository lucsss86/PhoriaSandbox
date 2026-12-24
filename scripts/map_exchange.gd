extends RefCounted
## Data-only portable map bundle. Never loads scripts, scenes, or external resource paths.
const EXT=".phoriamap"
const FOLDER="user://maps/"
const LIMIT=2*1024*1024
const PREVIEW_SIZE=Vector2i(480,270)
static func camera(host)->Dictionary:
	return {"target":[host.target.x,host.target.y,host.target.z],"yaw":host.yaw,"pitch":host.pitch,"distance":host.distance}
static func camera_valid(value:Variant)->bool:
	if not value is Dictionary:return false
	var t:Variant=value.get("target")
	if not t is Array or t.size()!=3:return false
	for n in t+[value.get("yaw"),value.get("pitch"),value.get("distance")]:
		if not (n is int or n is float) or not is_finite(float(n)):return false
	return float(value.distance)>=0.2 and float(value.distance)<=300 and absf(float(value.pitch))<1.57 and Vector3(t[0],t[1],t[2]).length()<500
static func restore_camera(host,data:Dictionary)->void:
	var c:Variant=data.get("camera")
	if not camera_valid(c):return
	host.target=Vector3(c.target[0],c.target[1],c.target[2]);host.yaw=float(c.yaw);host.pitch=float(c.pitch);host.distance=float(c.distance);host._update_camera()
static func preview(host)->String:
	if DisplayServer.get_name()=="headless":return ""
	var img:Image=host.render_view.get_texture().get_image()
	if img==null or img.is_empty():return ""
	if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
	var source_size:=img.get_size()
	var factor:=maxf(float(PREVIEW_SIZE.x)/source_size.x,float(PREVIEW_SIZE.y)/source_size.y)
	var fit:=Vector2i(ceili(source_size.x*factor),ceili(source_size.y*factor))
	img.resize(fit.x,fit.y,Image.INTERPOLATE_LANCZOS)
	var excess:=fit-PREVIEW_SIZE
	var offset:=Vector2i(floori(excess.x/2.0),floori(excess.y/2.0))
	img=img.get_region(Rect2i(offset,PREVIEW_SIZE))
	return Marshalls.raw_to_base64(img.save_png_to_buffer())
static func decode_preview(value:Variant)->Image:
	if not value is String or value.is_empty() or value.length()>1024*1024:return null
	if value.length()%4!=0:return null
	var bytes:=Marshalls.base64_to_raw(value)
	if bytes.size()<33 or bytes.slice(0,8)!=PackedByteArray([137,80,78,71,13,10,26,10]) or bytes.slice(12,16).get_string_from_ascii()!="IHDR":return null
	var w:int=(int(bytes[16])<<24)|(int(bytes[17])<<16)|(int(bytes[18])<<8)|int(bytes[19])
	var h:int=(int(bytes[20])<<24)|(int(bytes[21])<<16)|(int(bytes[22])<<8)|int(bytes[23])
	if w!=PREVIEW_SIZE.x or h!=PREVIEW_SIZE.y:return null
	var img:=Image.new()
	if img.load_png_from_buffer(bytes)!=OK or img.is_empty():return null
	if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
	return img
static func read_json(path:String)->Dictionary:
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()>LIMIT:return {}
	var parsed:Variant=JSON.parse_string(f.get_as_text());f.close()
	return parsed if parsed is Dictionary else {}
static func write_json(path:String,data:Dictionary)->bool:
	var encoded:=JSON.stringify(data)
	if encoded.to_utf8_buffer().size()>LIMIT:return false
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if f==null:return false
	f.store_string(encoded);var result:=f.get_error();f.close()
	if result!=OK:return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK
static func export_map(path:String,data:Dictionary)->bool:
	return write_json(path if path.to_lower().ends_with(EXT) else path+EXT,{"format":"phoriamap","version":1,"map":data})
static func import_map(path:String,maker)->Dictionary:
	if not path.to_lower().ends_with(EXT):return {"ok":false,"message":"Choose a .phoriamap file."}
	var bundle:=read_json(path)
	if bundle.get("format","")!="phoriamap" or bundle.get("version",0)!=1 or not bundle.get("map") is Dictionary:return {"ok":false,"message":"Invalid or unsupported map package."}
	var data:Dictionary=bundle.map
	if not maker.validate_map_data(data):return {"ok":false,"message":"Invalid map data or native object budget exceeded."}
	if data.has("camera") and not camera_valid(data.camera):return {"ok":false,"message":"Invalid camera pose."}
	if not str(data.get("thumbnail","")).is_empty() and decode_preview(data.thumbnail)==null:return {"ok":false,"message":"Invalid preview image."}
	var base:String=str(data.get("name","Imported map")).strip_edges().validate_filename().left(64)
	if base.is_empty() or base in [".",".."]:base="Imported map"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var name:=base;var i:=2
	while FileAccess.file_exists(FOLDER+name+".dmap.json"):
		name=base+" (%d)"%i;i+=1
	data.name=name
	if not write_json(FOLDER+name+".dmap.json",data):return {"ok":false,"message":"Could not install map."}
	return {"ok":true,"name":name,"message":"Imported: "+name}
static func texture_for(name:String)->Texture2D:
	var data:=read_json(FOLDER+name+".dmap.json")
	var img:=decode_preview(data.get("thumbnail",""))
	return ImageTexture.create_from_image(img) if img!=null else null
