extends RefCounted
const DIR = "user://shader_styles"
const MAX_BYTES = 4194304
var entries: Array[Dictionary] = []
var error := ""
func _init() -> void:
	refresh()
func refresh() -> void:
	entries.clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	var files := DirAccess.get_files_at(DIR)
	files.sort()
	for file in files:
		if file.ends_with(".json"):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join(file)))
			if d is Dictionary and d.has("name") and d.has("code") and d.has("id"):
				entries.append(d)
func import_style(path: String, addon_namespace: String = "") -> bool:
	error = ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		error = "Cannot open style, or package exceeds 4 MB"; return false
	f.close()
	var d: Dictionary = {}
	if path.get_extension().to_lower() == "gdshader":
		d = {"name":path.get_file().get_basename(), "code":FileAccess.get_file_as_string(path)}
	else:
		var index:=preload("res://scripts/phoria_zip.gd").index(path)
		if not index.has("manifest.json") or int(index["manifest.json"])>65536:
			error="Invalid shader style ZIP or manifest";return false
		var zip := ZIPReader.new()
		if zip.open(path) != OK:
			error = "Invalid shader style ZIP"; return false
		var manifest: Variant = JSON.parse_string(zip.read_file("manifest.json").get_string_from_utf8())
		if not manifest is Dictionary:
			zip.close(); error = "Missing manifest.json"; return false
		var shader_file: String = str(manifest.get("shader", "style.gdshader"))
		if shader_file != shader_file.get_file() or not shader_file.ends_with(".gdshader") or not index.has(shader_file) or int(index[shader_file])>262144 or not zip.file_exists(shader_file):
			zip.close(); error = "Invalid shader filename"; return false
		d = {"name":str(manifest.get("name",path.get_file().get_basename())), "code":zip.read_file(shader_file).get_string_from_utf8()}
		zip.close()
	var code: String = d.code
	if code.length() > 262144 or "#include" in code or not ("shader_type canvas_item;" in code or "shader_type spatial;" in code or "shader_type sky;" in code):
		error = "Expected a self-contained canvas_item, spatial or sky shader"; return false
	d.name = str(d.name).strip_edges().substr(0,64)
	if d.name.is_empty(): d.name = "Imported style"
	d.id = (addon_namespace + ":" + code).sha256_text().substr(0,24) if not addon_namespace.is_empty() else code.sha256_text().substr(0,24)
	var out := FileAccess.open(DIR.path_join(d.id + ".json"), FileAccess.WRITE)
	if out == null:
		error = "Could not save style"; return false
	out.store_string(JSON.stringify(d)); out.close(); refresh(); return true
func material_for(index: int, kind: String) -> ShaderMaterial:
	if index < 0 or index >= entries.size(): return null
	var code: String = entries[index].code
	if not ("shader_type " + kind + ";") in code: return null
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat
