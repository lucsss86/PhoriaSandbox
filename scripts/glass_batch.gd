extends Control
## One canvas item for all touch backplates. No input ownership.
var shapes:Array=[]
var blank:ImageTexture
var blur_material:ShaderMaterial
var lite_material:ShaderMaterial
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var im:=Image.create(2,2,false,Image.FORMAT_RGBA8)
	im.fill(Color.WHITE)
	blank=ImageTexture.create_from_image(im)
	blur_material=ShaderMaterial.new()
	blur_material.shader=preload("res://assets/ui/glass/touch.gdshader")
	lite_material=ShaderMaterial.new()
	lite_material.shader=preload("res://assets/ui/glass/touch_lite.gdshader")
	add_to_group("glass_batches")
	set_blur(true)
func set_blur(on:bool)->void:
	material=blur_material if on else lite_material
func set_opacity(value:float)->void:
	blur_material.set_shader_parameter("hud_opacity",clampf(value,0.0,1.0))
	lite_material.set_shader_parameter("hud_opacity",clampf(value,0.0,1.0))
func begin()->void:
	shapes.clear()
func plate(at:Vector2,r:float,tint:Color,angle:float)->void:
	shapes.append([at,r,tint,angle])
func finish()->void:
	queue_redraw()
func _draw()->void:
	if blank==null:return
	for entry in shapes:
		var c:Vector2=entry[0]
		var r:float=entry[1]
		var a:float=entry[3]
		var points:=PackedVector2Array()
		for v in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			points.append(c+(v*r).rotated(a))
		draw_polygon(points,PackedColorArray([entry[2]]),PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]),blank)
