extends RefCounted
## Raw project assets remain available; exported games can carry byte-identical gzip data.
static func text(path:String)->String:
	if FileAccess.file_exists(path):return FileAccess.get_file_as_string(path)
	var packed:PackedByteArray=FileAccess.get_file_as_bytes(path+".gz")
	if packed.is_empty():return ""
	return packed.decompress_dynamic(32*1024*1024,FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
