@tool
extends EditorExportPlugin
const PACKED_JSON=["res://assets/animations/clips.json","res://assets/animations/clips-gta1040.json","res://assets/offboard/clips.json","res://assets/offboard/combat_emotes.json"]
func _get_name()->String:return "Phoria lossless asset pack"
func _export_file(path:String,_type:String,_features:PackedStringArray)->void:
	if not path in PACKED_JSON:return
	var raw:PackedByteArray=FileAccess.get_file_as_bytes(path)
	if raw.is_empty():return
	var packed:PackedByteArray=raw.compress(FileAccess.COMPRESSION_GZIP)
	if packed.is_empty() or packed.size()>=raw.size() or packed.decompress_dynamic(raw.size(),FileAccess.COMPRESSION_GZIP)!=raw:return
	add_file(path+".gz",packed,false)
	skip()
	print("Phoria lossless pack: ",path," ",raw.size()," -> ",packed.size())
