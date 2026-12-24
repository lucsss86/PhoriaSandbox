extends RefCounted
## Motion channels extracted from the supplied Mixamo FBX collection.
const SOURCE="res://assets/animations/mixamo-motion-channels.json"
var clips:Dictionary={}
func _init()->void:
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if not data is Dictionary or not data.get("clips") is Dictionary:return
	for name in data.clips:
		var row:Dictionary=data.clips[name].duplicate()
		var bytes:PackedByteArray=Marshalls.base64_to_raw(str(row.get("data","")))
		if int(row.get("frames",0))<2 or bytes.size()!=int(row.frames)*12:continue
		row["bytes"]=bytes;clips[name]=row
func duration(name:String)->float:return float(clips.get(name,{}).get("duration",0.7))
func sample(name:String,phase:float,left:bool,mirror_right:bool=false)->Array:
	if not clips.has(name):return []
	var c:Dictionary=clips[name];var bytes:PackedByteArray=c.bytes;var n:int=int(c.frames)
	var x:float=clampf(phase,0.0,1.0)*float(n-1);var a:int=floori(x);var b:int=mini(a+1,n-1)
	var offset:int=0 if left and not mirror_right else 6
	var sign_value:float=-1.0 if left and mirror_right else 1.0
	var result:Array=[]
	for j in [0,3]:
		var v:=Vector3(float(bytes.decode_s8(a*12+offset+j)),float(bytes.decode_s8(a*12+offset+j+1)),float(bytes.decode_s8(a*12+offset+j+2)))/127.0
		var w:=Vector3(float(bytes.decode_s8(b*12+offset+j)),float(bytes.decode_s8(b*12+offset+j+1)),float(bytes.decode_s8(b*12+offset+j+2)))/127.0
		var q:Vector3=v.lerp(w,x-float(a));q.x*=sign_value;result.append(q)
	return result
