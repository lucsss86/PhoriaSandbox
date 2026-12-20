extends RefCounted
const DIR = "user://shader_styles"
const MAX_BYTES = 4194304
const TARGETS = {"spatial":"spatial","body":"spatial","objects":"spatial","floor":"spatial","sky":"sky","canvas_item":"canvas_item"}
var entries: Array[Dictionary] = []
var error := ""
func _init() -> void: refresh()
func refresh() -> void:
	entries.clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	var files := DirAccess.get_files_at(DIR)
	files.sort()
	for file in files:
		if file.ends_with(".json"):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join(file)))
			if d is Dictionary and d.has("name") and d.has("id") and (d.has("code") or d.has("shaders")):
				entries.append(d)
func passes(d:Dictionary)->Array:
	if d.has("shaders"):return d.shaders
	var code:String=str(d.get("code",""))
	for kind in ["canvas_item","spatial","sky"]:
		if code.contains("shader_type "+kind+";"):return [{"target":kind,"code":code,"uniforms":{}}]
	return []
func validate(d:Dictionary)->bool:
	var shaders:Variant=d.get("shaders",[])
	if not shaders is Array or shaders.size()>12:
		error="Expected up to 12 shader passes";return false
	var single:Dictionary={}
	for p in shaders:
		if not p is Dictionary or not TARGETS.has(str(p.get("target",""))) or not p.get("code","") is String:
			error="Invalid shader target or code";return false
		var code:String=p.code
		var target:String=p.target
		if code.length()>262144 or "#include" in code or not code.contains("shader_type "+TARGETS[target]+";"):
			error="Invalid standalone shader for "+target;return false
		if target in ["sky","canvas_item"] and single.has(target):
			error="Only one sky and one screen shader can run at a time";return false
		single[target]=true
		if not p.get("uniforms",{}) is Dictionary:error="Uniforms must be an object";return false
	if not d.get("environment",{}) is Dictionary:error="Environment must be an object";return false
	return true
func save_style(d:Dictionary,id:String="")->bool:
	error=""
	d=d.duplicate(true);d["shaders"]=passes(d);d.erase("code")
	if not validate(d):return false
	d.name=str(d.get("name","Imported style")).strip_edges().left(64)
	if d.name.is_empty():d.name="Imported style"
	if id.is_empty():id=JSON.stringify(d).sha256_text().left(24)
	if not id.is_valid_hex_number() or id.length()!=24:error="Invalid style ID";return false
	d.id=id
	var out:=FileAccess.open(DIR.path_join(id+".json"),FileAccess.WRITE)
	if out==null:error="Could not save style";return false
	out.store_string(JSON.stringify(d));out.close();refresh();return true
func remove_style(id:String)->bool:
	if not id.is_valid_hex_number() or id.length()!=24:return false
	if DirAccess.remove_absolute(DIR.path_join(id+".json"))!=OK:return false
	refresh();return true
func import_style(path:String,addon_namespace:String="")->bool:
	error=""
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()>MAX_BYTES:error="Style exceeds 4 MB or cannot be opened";return false
	f.close()
	var d:Dictionary={}
	if path.get_extension().to_lower()=="gdshader":
		d={"name":path.get_file().get_basename(),"code":FileAccess.get_file_as_string(path)}
		if passes(d).is_empty():error="Unknown shader type";return false
	else:
		var index:=preload("res://scripts/phoria_zip.gd").index(path)
		if not index.has("manifest.json") or int(index["manifest.json"])>65536:error="Invalid style ZIP";return false
		var zip:=ZIPReader.new()
		if zip.open(path)!=OK:error="Invalid style ZIP";return false
		var m:Variant=JSON.parse_string(zip.read_file("manifest.json").get_string_from_utf8())
		if not m is Dictionary:zip.close();error="Invalid manifest";return false
		d={"name":str(m.get("name",path.get_file().get_basename())),"shaders":[],"environment":m.get("environment",{})}
		var rows:Variant=m.get("shaders",[])
		if not rows is Array or rows.size()>12:zip.close();error="Invalid shader list";return false
		if rows.is_empty() and m.has("shader"):rows=[{"file":m.shader}]
		elif rows.is_empty() and index.has("style.gdshader"):rows=[{"file":"style.gdshader"}]
		for p in rows:
			if not p is Dictionary:zip.close();error="Invalid shader entry";return false
			var file:String=str(p.get("file",""))
			if file!=file.get_file() or not file.ends_with(".gdshader") or not index.has(file) or int(index[file])>262144:zip.close();error="Invalid shader file";return false
			var code:String=zip.read_file(file).get_string_from_utf8()
			var target:String=str(p.get("target",""))
			if target.is_empty():
				for kind in ["spatial","sky","canvas_item"]:
					if code.contains("shader_type "+kind+";"):target=kind;break
			d.shaders.append({"target":target,"code":code,"uniforms":p.get("uniforms",{})})
		zip.close()
	var fingerprint:String=JSON.stringify(d)
	if d.has("code"):fingerprint=d.code
	elif d.shaders.size()==1 and d.environment.is_empty() and d.shaders[0].get("uniforms",{}).is_empty():fingerprint=d.shaders[0].code
	var id:String=fingerprint.sha256_text().left(24) if addon_namespace.is_empty() else (addon_namespace+":"+fingerprint).sha256_text().left(24)
	return save_style(d,id)
func environment_for(index:int)->Dictionary:
	return entries[index].get("environment",{}) if index>=0 and index<entries.size() else {}
func material_for(index:int,kind:String)->ShaderMaterial:
	if index<0 or index>=entries.size():return null
	var first:ShaderMaterial
	var tail:ShaderMaterial
	for p in passes(entries[index]):
		if p.target!=kind:continue
		var shader:=Shader.new();shader.code=p.code
		var mat:=ShaderMaterial.new();mat.shader=shader
		for key in p.get("uniforms",{}):
			var v:Variant=p.uniforms[key]
			if v is Array:
				if v.size()==2:v=Vector2(v[0],v[1])
				elif v.size()==3:v=Vector3(v[0],v[1],v[2])
				elif v.size()==4:v=Vector4(v[0],v[1],v[2],v[3])
			mat.set_shader_parameter(key,v)
		if first==null:first=mat
		else:tail.next_pass=mat
		tail=mat
	return first
