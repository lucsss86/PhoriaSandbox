extends RefCounted
const MAX_ARCHIVE=128*1024*1024
const MAX_FILE=64*1024*1024
const MAX_TOTAL=256*1024*1024
const MAX_ENTRIES=512
static func _safe_path(path:String)->bool:
 if path.is_empty() or path.length()>240 or path.begins_with("/") or "\\" in path or ":" in path:return false
 for piece in path.split("/"):
  if piece.is_empty() or piece in [".",".."] or piece.validate_filename()!=piece:return false
 return not path.ends_with("/")
static func index(path:String)->Dictionary:
 # Check the central directory BEFORE decompression; reject encrypted, symlink,
 # ZIP64, duplicate/case-colliding and traversal entries.
 var f:=FileAccess.open(path,FileAccess.READ)
 if f==null or f.get_length()<22 or f.get_length()>MAX_ARCHIVE:return {}
 var end:int=f.get_length();var tail_size:int=mini(end,65557)
 f.seek(end-tail_size);var tail:=f.get_buffer(tail_size);var e:=-1
 for i in range(tail.size()-22,-1,-1):
  if tail.decode_u32(i)==0x06054b50 and i+22+tail.decode_u16(i+20)==tail.size():e=i;break
 if e<0 or tail.decode_u16(e+4)!=0 or tail.decode_u16(e+6)!=0:return {}
 var count:int=tail.decode_u16(e+10);var offset:int=tail.decode_u32(e+16);var length:int=tail.decode_u32(e+12)
 if count<1 or count>MAX_ENTRIES or tail.decode_u16(e+8)!=count or offset+length!=end-tail_size+e:return {}
 f.seek(offset);var cd:=f.get_buffer(length);var cursor:=0;var total:=0;var names:Dictionary={};var lower:Dictionary={}
 for i in range(count):
  if cursor+46>cd.size() or cd.decode_u32(cursor)!=0x02014b50:return {}
  var flags:int=cd.decode_u16(cursor+8);var method:int=cd.decode_u16(cursor+10);var size:int=cd.decode_u32(cursor+24)
  var n:int=cd.decode_u16(cursor+28);var extra:int=cd.decode_u16(cursor+30);var comment:int=cd.decode_u16(cursor+32)
  var pos:int=cursor+46+n+extra+comment
  if pos>cd.size() or flags&1 or method not in [0,8] or size>MAX_FILE:return {}
  var unix_type:int=(cd.decode_u32(cursor+38)>>16)&0xf000
  if unix_type not in [0,0x8000,0x4000]:return {}
  var name:String=cd.slice(cursor+46,cursor+46+n).get_string_from_utf8()
  cursor=pos
  if name.ends_with("/"):
   if not _safe_path(name.trim_suffix("/")) or size!=0: return {}
   continue
  if not _safe_path(name) or lower.has(name.to_lower()):return {}
  if name=="manifest.json" and size>65536:return {}
  lower[name.to_lower()]=true;names[name]=size;total+=size
  if total>MAX_TOTAL:return {}
 if cursor!=cd.size():return {}
 return names
