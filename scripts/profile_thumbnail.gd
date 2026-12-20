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
	if path.get_file()=="preview_endorphin.png":
		# This portrait has a two-tone floor and cast shadow. Mask its existing
		# silhouette, rather than allow the floor to bleed through.
		var silhouette:=PackedVector2Array([
			Vector2(79,9),Vector2(84,10),Vector2(87,13),Vector2(88,18),Vector2(87,23),Vector2(84,29),Vector2(83,35),Vector2(97,38),Vector2(101,40),Vector2(103,46),
			Vector2(109,57),Vector2(114,67),Vector2(115,75),Vector2(118,88),Vector2(119,93),Vector2(118,99),Vector2(120,106),Vector2(116,107),Vector2(114,101),Vector2(112,97),Vector2(113,92),Vector2(110,83),Vector2(108,73),Vector2(106,69),Vector2(99,54),Vector2(96,47),
			Vector2(94,63),Vector2(92,76),Vector2(91,86),Vector2(96,94),Vector2(98,112),Vector2(99,128),Vector2(98,135),Vector2(100,168),Vector2(98,172),Vector2(102,176),Vector2(101,181),Vector2(92,181),Vector2(91,176),Vector2(92,172),Vector2(90,168),Vector2(89,136),Vector2(87,131),Vector2(85,111),Vector2(82,97),Vector2(77,97),Vector2(74,111),Vector2(72,130),Vector2(70,136),Vector2(68,168),Vector2(66,172),Vector2(67,176),Vector2(65,181),Vector2(57,180),Vector2(56,176),Vector2(61,172),Vector2(58,168),Vector2(60,138),Vector2(60,130),Vector2(62,110),Vector2(64,94),Vector2(68,88),Vector2(67,76),Vector2(65,64),Vector2(61,48),Vector2(57,57),Vector2(52,68),Vector2(50,73),Vector2(48,82),Vector2(45,92),Vector2(45,97),Vector2(43,101),Vector2(42,106),Vector2(39,106),Vector2(40,99),Vector2(42,92),Vector2(42,86),Vector2(45,74),Vector2(46,68),Vector2(51,55),Vector2(58,40),Vector2(62,38),Vector2(75,35),Vector2(76,29),Vector2(73,25),Vector2(71,20),Vector2(72,14),Vector2(75,11)])
		image.convert(Image.FORMAT_RGBA8)
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				var alpha:=0.0
				for oy in [0.25,0.75]:
					for ox in [0.25,0.75]:
						if Geometry2D.is_point_in_polygon(Vector2((x+ox)*160.0/image.get_width(),(y+oy)*192.0/image.get_height()),silhouette):alpha+=0.25
				var c:=image.get_pixel(x,y);c.a*=alpha;image.set_pixel(x,y,c)
		var endo:=ImageTexture.create_from_image(image);cache[path]=endo;return endo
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
