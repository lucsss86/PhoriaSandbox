extends RefCounted
## Android platform AVC encoder via Godot's JavaClassWrapper. No extra native ABI libraries.
var error:=""
var path:=""
var part:=""
var bridge
var codec
var muxer
var info
var flags_field
var size_field
var started:=false
var codec_started:=false
var track:=-1
var dimensions:=Vector2i.ZERO
var fps:=30
var frames:=0
var planar:=false
var eos:=false
func fail(message:String)->bool:
	error=message;return false
func exception()->bool:
	return bridge!=null and bridge.get_exception()!=null
func begin(filename:String,size:Vector2i,rate:int)->bool:
	path=filename;part=ProjectSettings.globalize_path(path)+".part.mp4";fps=rate
	if not Engine.has_singleton("JavaClassWrapper"):return fail("Android Java API unavailable")
	bridge=Engine.get_singleton("JavaClassWrapper")
	var scale:float=minf(1.0,1280.0/maxi(size.x,size.y));dimensions=Vector2i(maxi(2,int(size.x*scale)/2*2),maxi(2,int(size.y*scale)/2*2))
	var mc=bridge.wrap("android.media.MediaCodec");var mf=bridge.wrap("android.media.MediaFormat");var mm=bridge.wrap("android.media.MediaMuxer");var bi=bridge.wrap("android.media.MediaCodec$BufferInfo")
	codec=mc.createEncoderByType("video/avc")
	if codec==null or exception():return fail("No Android AVC encoder available")
	var format=mf.createVideoFormat("video/avc",dimensions.x,dimensions.y)
	# Common byte-buffer layouts: planar I420 or NV12. Prefer the advertised format.
	var capabilities=codec.getCodecInfo().getCapabilitiesForType("video/avc")
	var cls=bridge.wrap("java.lang.Class")
	var formats=cls.forName("android.media.MediaCodecInfo$CodecCapabilities").getField("colorFormats").get(capabilities)
	var color_format:int=21
	if formats!=null and not exception():
		if 21 in formats:color_format=21
		elif 19 in formats:color_format=19
		else:abort();return fail("Device AVC encoder does not expose a supported YUV byte-buffer layout")
	planar=color_format==19
	format.setInteger("color-format",color_format);format.setInteger("bitrate",maxi(1000000,dimensions.x*dimensions.y*5));format.setInteger("frame-rate",fps);format.setInteger("i-frame-interval",1)
	codec.configure(format,null,null,1)
	if exception():abort();return fail("Android AVC encoder configuration failed")
	codec.start()
	if exception():abort();return fail("Android AVC encoder could not start")
	codec_started=true;muxer=mm.MediaMuxer(part,0);info=bi.BufferInfo()
	if muxer==null or info==null or exception():abort();return fail("Android MP4 muxer could not start")
	var ic=cls.forName("android.media.MediaCodec$BufferInfo");flags_field=ic.getField("flags");size_field=ic.getField("size")
	if flags_field==null or size_field==null or exception():abort();return fail("Cannot read codec output metadata")
	return true
func _yuv(img:Image)->PackedByteArray:
	if img.get_size()!=dimensions:img.resize(dimensions.x,dimensions.y,Image.INTERPOLATE_BILINEAR)
	if img.get_format()!=Image.FORMAT_RGB8:img.convert(Image.FORMAT_RGB8)
	var rgb:PackedByteArray=img.get_data();var w:int=dimensions.x;var h:int=dimensions.y;var n:int=w*h
	var out:=PackedByteArray();out.resize(n+n/2)
	for y in range(0,h,2):
		for x in range(0,w,2):
			var sr:int=0;var sg:int=0;var sb:int=0
			for dy in range(2):
				for dx in range(2):
					var p:int=(y+dy)*w+x+dx;var i:int=p*3;var r:int=rgb[i];var g:int=rgb[i+1];var b:int=rgb[i+2]
					out[p]=clampi(((66*r+129*g+25*b+128)>>8)+16,16,235);sr+=r;sg+=g;sb+=b
			var u:int=clampi(((-38*sr-74*sg+112*sb+512)>>10)+128,16,240);var v:int=clampi(((112*sr-94*sg-18*sb+512)>>10)+128,16,240)
			var c:int=(y/2)*(w/2)+x/2
			if planar:out[n+c]=u;out[n+n/4+c]=v
			else:out[n+2*c]=u;out[n+2*c+1]=v
	return out
func drain(wait:int=0)->bool:
	for i in range(128):
		var index:int=codec.dequeueOutputBuffer(info,wait if i==0 else 0)
		if exception():return fail("AVC output error")
		if index==-1:return true
		if index==-2:
			if started:return fail("AVC output format changed unexpectedly")
			track=muxer.addTrack(codec.getOutputFormat());muxer.start();started=true
			if exception():return fail("MP4 track could not start")
		elif index>=0:
			var flags:int=flags_field.getInt(info);var count:int=size_field.getInt(info)
			if count>0 and (flags&2)==0:
				if not started:return fail("Missing AVC track")
				muxer.writeSampleData(track,codec.getOutputBuffer(index),info)
				if exception():return fail("MP4 sample write failed")
			codec.releaseOutputBuffer(index,false)
			if (flags&4)!=0:eos=true;return true
	return true
func queue(data:PackedByteArray,end:bool)->bool:
	for i in range(100):
		if not drain():return false
		var index:int=codec.dequeueInputBuffer(10000)
		if exception():return fail("AVC input error")
		if index<0:continue
		if not end:
			var buf=codec.getInputBuffer(index);buf.clear()
			if int(buf.remaining())<data.size():return fail("AVC input buffer too small")
			buf.put(data)
			if exception():return fail("Cannot copy YUV frame into codec")
		codec.queueInputBuffer(index,0,data.size(),int(frames*1000000.0/fps),4 if end else 0)
		if exception():return fail("Cannot queue AVC frame")
		return drain()
	return fail("AVC input timed out")
func frame(image:Image)->bool:
	if not queue(_yuv(image),false):return false
	frames+=1;return true
func finish()->bool:
	if frames==0 or not queue(PackedByteArray(),true):abort();return false
	for i in range(200):
		if eos:break
		if not drain(10000):abort();return false
	if not eos or not started:abort();return fail("AVC encoder did not finish")
	muxer.stop()
	if exception():abort();return fail("MP4 finalization failed")
	started=false;release_codec()
	if DirAccess.rename_absolute(part,ProjectSettings.globalize_path(path))!=OK:return fail("Cannot save MP4")
	return true
func release_codec()->void:
	if codec!=null:
		if codec_started:codec.stop()
		codec.release();codec=null;codec_started=false
	if muxer!=null:
		if started:muxer.stop()
		muxer.release();muxer=null;started=false
func abort()->void:
	release_codec()
	if not part.is_empty():DirAccess.remove_absolute(part)
func publish(filename:String)->String:
	if not Engine.has_singleton("JavaClassWrapper") or not Engine.has_singleton("AndroidRuntime"):error="Android storage API unavailable";return ""
	bridge=Engine.get_singleton("JavaClassWrapper")
	var runtime=Engine.get_singleton("AndroidRuntime");var activity=runtime.getActivity();var resolver=activity.getContentResolver()
	var cv=bridge.wrap("android.content.ContentValues");var values=cv.ContentValues();var uri_class=bridge.wrap("android.net.Uri")
	values.put("_display_name",filename.get_file());values.put("mime_type","video/mp4");values.put("relative_path","Movies/Delirium");values.put("is_pending",1)
	var uri=resolver.insert(uri_class.parse("content://media/external/video/media"),values)
	if uri==null or exception():error="Cannot create gallery video (Android 10+ required)";return ""
	var stream=resolver.openOutputStream(uri);var source:=FileAccess.open(filename,FileAccess.READ)
	if stream==null or source==null or exception():resolver.delete(uri,null,null);error="Cannot open gallery output";return ""
	while source.get_position()<source.get_length():
		stream.write(source.get_buffer(65536))
		if exception():stream.close();source.close();resolver.delete(uri,null,null);error="Gallery copy failed";return ""
	stream.close();source.close();values.clear();values.put("is_pending",0);resolver.update(uri,values,null,null)
	if exception():resolver.delete(uri,null,null);error="Gallery update failed";return ""
	return str(uri.toString())
func share(uri:String)->void:
	if bridge==null:bridge=Engine.get_singleton("JavaClassWrapper")
	var activity=Engine.get_singleton("AndroidRuntime").getActivity();var ic=bridge.wrap("android.content.Intent");var uc=bridge.wrap("android.net.Uri")
	var intent=ic.Intent("android.intent.action.SEND");intent.setType("video/mp4");intent.putExtra("android.intent.extra.STREAM",uc.parse(uri));intent.addFlags(1);activity.startActivity(ic.createChooser(intent,"Share animation"))
