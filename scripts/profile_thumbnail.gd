extends RefCounted
static var cache:Dictionary={}
static func texture(path:String)->Texture2D:
	if cache.has(path):return cache[path]
	if not ResourceLoader.exists(path):return null
	var original:=load(path) as Texture2D
	if original==null:return null
	if not path.get_file() in ["preview_fred.png","preview_homer.png","preview_wilma.png","preview_endorphin.png"]:return original
	var image:=original.get_image()
	if image==null or image.is_empty():return original
	if image.is_compressed():image.decompress()
	var h:int=mini(image.get_height(),320)
	image.resize(maxi(1,roundi(float(image.get_width())*h/image.get_height())),h,Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGBA8)
	var w:=image.get_width()
	h=image.get_height()
	var bg:=image.get_pixel(0,0)
	var corners: Array[Color]=[bg,image.get_pixel(w-1,0),image.get_pixel(0,h-1),image.get_pixel(w-1,h-1)]
	var seen:=PackedByteArray();seen.resize(w*h)
	var queue:=PackedInt32Array()
	for x in range(w):queue.append(x);queue.append((h-1)*w+x)
	for y in range(h):queue.append(y*w);queue.append(y*w+w-1)
	var next:=0
	while next<queue.size():
		var i:int=queue[next];next+=1
		if seen[i]!=0:continue
		seen[i]=1
		var x:int=i%w;var y:int=floori(float(i)/w)
		var c:=image.get_pixel(x,y)
		var distance:=1.0
		for corner in corners:distance=minf(distance,maxf(absf(c.r-corner.r),maxf(absf(c.g-corner.g),absf(c.b-corner.b))))
		if distance>0.11:continue
		c.a=0.0 if distance<0.045 else smoothstep(0.045,0.11,distance)
		image.set_pixel(x,y,c)
		if x>0:queue.append(i-1)
		if x<w-1:queue.append(i+1)
		if y>0:queue.append(i-w)
		if y<h-1:queue.append(i+w)
	var result:=ImageTexture.create_from_image(image)
	cache[path]=result;return result
