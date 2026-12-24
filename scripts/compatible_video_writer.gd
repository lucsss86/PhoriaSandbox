extends RefCounted
## Desktop uses FFmpeg for AVC. Android uses the platform codec, not an MJPEG file renamed MP4.
var error:=""
var path:=""
var temporary:=""
var writer
var android:bool=false
var ffmpeg:=""
func begin(filename:String,size:Vector2i,rate:int)->bool:
	path=filename;android=OS.get_name()=="Android"
	if android:
		writer=load("res://scripts/android_video_writer.gd").new()
		var ok:bool=writer.begin(path,size,rate);error=writer.error;return ok
	ffmpeg=OS.get_environment("DELIRIUM_FFMPEG")
	if ffmpeg.is_empty():ffmpeg="ffmpeg"
	var out:Array=[]
	if OS.execute(ffmpeg,["-version"],out,true)!=0:error="H.264 export requires FFmpeg on this PC (or DELIRIUM_FFMPEG).";return false
	temporary=filename+".source.mp4";writer=load("res://scripts/mp4_writer.gd").new()
	if not writer.begin(temporary,size,rate):error="Cannot open temporary video";return false
	return true
func frame(image:Image)->bool:
	var ok:bool=writer.frame(image)
	if not ok:error=writer.error if android else "Cannot write source video frame"
	return ok
func finish()->bool:
	if android:
		var ok:bool=writer.finish();error=writer.error;return ok
	if not writer.finish():error="Cannot finalize temporary video";abort();return false
	var out:Array=[];var final:String=ProjectSettings.globalize_path(path)+".part.mp4"
	var code:int=OS.execute(ffmpeg,["-hide_banner","-loglevel","error","-y","-i",ProjectSettings.globalize_path(temporary),"-vf","scale=iw:ih:in_range=full:out_range=tv,pad=ceil(iw/2)*2:ceil(ih/2)*2,format=yuv420p","-c:v","libx264","-preset","fast","-crf","20","-pix_fmt","yuv420p","-color_range","tv","-movflags","+faststart",final],out,true)
	if code!=0:error="H.264 encoding failed: "+str(out).left(240);DirAccess.remove_absolute(final);abort();return false
	var ok:bool=DirAccess.rename_absolute(final,ProjectSettings.globalize_path(path))==OK
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
	if not ok:error="Cannot save final video";DirAccess.remove_absolute(final)
	return ok
func abort()->void:
	if writer!=null:writer.abort()
	if not temporary.is_empty():DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
