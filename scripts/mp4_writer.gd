extends RefCounted
## ISO BMFF / MP4 muxer for JPEG samples. Streams frame data to disk; no external encoder required.
var file:FileAccess
var path:String
var dims:Vector2i
var fps:int
var mdat:int
var sizes:PackedInt32Array=PackedInt32Array()
var offsets:PackedInt64Array=PackedInt64Array()
func _u32(n:int)->PackedByteArray:
	return PackedByteArray([(n>>24)&255,(n>>16)&255,(n>>8)&255,n&255])
func _u16(n:int)->PackedByteArray:
	return PackedByteArray([(n>>8)&255,n&255])
func _zero(n:int)->PackedByteArray:
	var b:=PackedByteArray();b.resize(n);return b
func _join(items:Array)->PackedByteArray:
	var b:=PackedByteArray()
	for item in items:b.append_array(item)
	return b
func _box(kind:String,items:Array)->PackedByteArray:
	var payload:PackedByteArray=_join(items)
	return _join([_u32(payload.size()+8),kind.to_ascii_buffer(),payload])
func _full(kind:String,flags:int,items:Array)->PackedByteArray:
	return _box(kind,[_u32(flags)]+items)
func begin(filename:String,size:Vector2i,rate:int)->bool:
	path=filename;dims=size;fps=rate;sizes.clear();offsets.clear()
	if size.x<2 or size.y<2 or size.x>8192 or size.y>8192 or rate<1:return false
	file=FileAccess.open(path+".part",FileAccess.WRITE)
	if file==null:return false
	file.big_endian=true
	file.store_buffer(_box("ftyp",["isom".to_ascii_buffer(),_u32(512),"isomiso2mp41".to_ascii_buffer()]))
	mdat=file.get_position();file.store_32(0);file.store_buffer("mdat".to_ascii_buffer());return true
func frame(img:Image)->bool:
	if file==null:return false
	if img.get_size()!=dims:img.resize(dims.x,dims.y,Image.INTERPOLATE_BILINEAR)
	if img.get_format()!=Image.FORMAT_RGB8:img.convert(Image.FORMAT_RGB8)
	var bytes:PackedByteArray=img.save_jpg_to_buffer(0.88)
	if bytes.is_empty() or file.get_position()+bytes.size()>0xF0000000:return false
	offsets.append(file.get_position());sizes.append(bytes.size());file.store_buffer(bytes)
	return file.get_error()==OK
func _matrix()->PackedByteArray:
	return _join([_u32(65536),_u32(0),_u32(0),_u32(0),_u32(65536),_u32(0),_u32(0),_u32(0),_u32(1073741824)])
func _movie()->PackedByteArray:
	var n:int=sizes.size()
	var mvhd:PackedByteArray=_full("mvhd",0,[_zero(8),_u32(fps),_u32(n),_u32(65536),_u16(256),_zero(10),_matrix(),_zero(24),_u32(2)])
	var tkhd:PackedByteArray=_full("tkhd",7,[_zero(8),_u32(1),_zero(4),_u32(n),_zero(16),_matrix(),_u32(dims.x<<16),_u32(dims.y<<16)])
	var mdhd:PackedByteArray=_full("mdhd",0,[_zero(8),_u32(fps),_u32(n),_u16(0x55c4),_u16(0)])
	var hdlr:PackedByteArray=_full("hdlr",0,[_u32(0),"vide".to_ascii_buffer(),_zero(12),"Delirium Video".to_ascii_buffer(),_zero(1)])
	var vmhd:PackedByteArray=_full("vmhd",1,[_zero(8)])
	var dinf:PackedByteArray=_box("dinf",[_full("dref",0,[_u32(1),_full("url ",1,[])])])
	# MP4 visual sample entry with JPEG object type 0x6c (same OTI used by FFmpeg).
	var esds:PackedByteArray="0000002c6573647300000000038080801b000100048080800d6c1100000000030d4000027510068080800102".hex_decode()
	var compressor:PackedByteArray=_zero(32);compressor[0]=4
	for i in range(4):compressor[i+1]="JPEG".unicode_at(i)
	var entry:PackedByteArray=_box("mp4v",[_zero(6),_u16(1),_zero(16),_u16(dims.x),_u16(dims.y),_u32(0x00480000),_u32(0x00480000),_u32(0),_u16(1),compressor,_u16(24),_u16(65535),esds])
	var stsd:PackedByteArray=_full("stsd",0,[_u32(1),entry])
	var stts:PackedByteArray=_full("stts",0,[_u32(1),_u32(n),_u32(1)])
	var stsc:PackedByteArray=_full("stsc",0,[_u32(1),_u32(1),_u32(1),_u32(1)])
	var sz:=PackedByteArray();var off:=PackedByteArray()
	for i in range(n):sz.append_array(_u32(sizes[i]));off.append_array(_u32(offsets[i]))
	var stsz:PackedByteArray=_full("stsz",0,[_u32(0),_u32(n),sz])
	var stco:PackedByteArray=_full("stco",0,[_u32(n),off])
	var stbl:PackedByteArray=_box("stbl",[stsd,stts,stsc,stsz,stco])
	return _box("moov",[mvhd,_box("trak",[tkhd,_box("mdia",[mdhd,hdlr,_box("minf",[vmhd,dinf,stbl])])])])
func finish()->bool:
	if file==null or sizes.is_empty():abort();return false
	var end:int=file.get_position();file.seek(mdat);file.store_32(end-mdat);file.seek(end);file.store_buffer(_movie());file.flush()
	var ok:bool=file.get_error()==OK;file.close();file=null
	if not ok:abort();return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".part"),ProjectSettings.globalize_path(path))==OK
func abort()->void:
	if file!=null:file.close();file=null
	if not path.is_empty():DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".part"))
