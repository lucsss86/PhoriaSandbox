# Originally made by R_4d.
extends Control

const ICON=preload("res://assets/delirium-icon.png")
const WORDMARK=preload("res://assets/ui/delirium-wordmark-white.svg")
const ICON_SIZE=Vector2(132,132)
const ICON_LEFT=Vector2(-224,0)
const MAIN_SCENE="res://main.tscn"

# Small, local 2D effect. Positions/colors come from actual opaque icon pixels.
class IconDrops extends Node2D:
	var drops:Array[Dictionary]=[]
	var age:float=0.0
	var lifetime:float=0.6
	var samples:Array[Dictionary]=[]
	func sample(texture:Texture2D)->void:
		var image:=texture.get_image()
		if image==null or image.is_empty():return
		if image.is_compressed() and image.decompress()!=OK:return
		# The grid samples the face as well as the blue left and red right pads.
		# Explicit edge samples preserve the smaller colored pads.
		var uv_samples:Array[Vector2]=[Vector2(.10,.46),Vector2(.12,.51),Vector2(.10,.56),Vector2(.88,.45),Vector2(.90,.50),Vector2(.88,.56),Vector2(.33,.15),Vector2(.48,.13),Vector2(.64,.18),Vector2(.23,.30),Vector2(.42,.29),Vector2(.60,.31),Vector2(.73,.34),Vector2(.25,.54),Vector2(.45,.57),Vector2(.63,.53),Vector2(.75,.57),Vector2(.33,.72),Vector2(.52,.72),Vector2(.65,.76),Vector2(.46,.89),Vector2(.56,.90)]
		for uv in uv_samples:
			var px:=Vector2i(int(uv.x*image.get_width()),int(uv.y*image.get_height()))
			var tint:=image.get_pixelv(px)
			if tint.a<0.8:continue
			samples.append({"offset":uv-Vector2(.5,.5),"color":tint})
	func burst(center:Vector2,icon_scale:float,angle:float,exiting:bool)->void:
		age=0.0;lifetime=0.62 if exiting else 0.72;drops.clear()
		for i in range(samples.size()):
			var entry:Dictionary=samples[i]
			var offset:Vector2=entry.offset*132.0*icon_scale
			offset=offset.rotated(angle)
			var direction:Vector2=offset.normalized()
			if direction.length_squared()<0.01:direction=Vector2.RIGHT.rotated(float(i)*2.4)
			var speed:float=(72.0 if exiting else 98.0)+float(i%5)*12.0
			drops.append({"p":center+offset,"v":direction*speed,"color":entry.color,"r":2.2+float(i%4)*0.65})
		set_process(true);queue_redraw()
	func _process(delta:float)->void:
		age+=delta;queue_redraw()
		if age>=lifetime:set_process(false)
	func _draw()->void:
		if age>=lifetime:return
		var t:float=clampf(age/lifetime,0.0,1.0)
		for drop in drops:
			var velocity:Vector2=drop.v
			var p:Vector2=drop.p+velocity*age+Vector2(0,24.0*age*age)
			var tint:Color=drop.color
			tint.a*=1.0-smoothstep(.18,1.0,t)
			var r:float=float(drop.r)*lerpf(1.0,.4,t)
			var direction:Vector2=velocity.normalized()
			# Rounded head with a tapered tail aligned to the motion.
			draw_colored_polygon(PackedVector2Array([p-direction*r*2.6,p+direction.orthogonal()*r*.8,p+direction*r*.4,p-direction.orthogonal()*r*.8]),tint)
			draw_circle(p,r,tint,true,-1.0,true)

func _ready()->void:
	get_tree().root.set_layout_direction(Window.LAYOUT_DIRECTION_LTR)
	if OS.get_name()=="Android":DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	if OS.get_name()=="Linux" and "--verify-linux-skate" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://linux_skate_check.tscn")
		return
	var tree:=get_tree()
	tree.root.set_meta("phoria_boot_cover",true)
	var cover:=CanvasLayer.new();cover.layer=1000;add_child(cover)
	var background:=ColorRect.new();background.color=Color.BLACK;cover.add_child(background);background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# An anchored origin makes the animation stay centered on all viewports.
	var center:=Control.new();background.add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_CENTER);center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var drops:=IconDrops.new();center.add_child(drops);drops.set_process(false);drops.sample(ICON)
	var icon:=TextureRect.new();icon.texture=ICON;icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;center.add_child(icon);icon.size=ICON_SIZE;icon.pivot_offset=ICON_SIZE*.5;icon.position=-ICON_SIZE*.5;icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",1);center.add_child(stack);stack.position=Vector2(-142,-62);stack.custom_minimum_size.x=416;stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var heavy:=FontVariation.new();heavy.base_font=ThemeDB.fallback_font;heavy.variation_embolden=0.9
	var title:=Label.new();title.text="Powered by";title.add_theme_font_override("font",heavy);title.add_theme_font_size_override("font_size",36);title.add_theme_color_override("font_color",Color("f7f8fb"));stack.add_child(title)
	var word:=TextureRect.new();word.texture=WORDMARK;word.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;word.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;word.custom_minimum_size=Vector2(416,64);word.mouse_filter=Control.MOUSE_FILTER_IGNORE;stack.add_child(word)
	var sub:=Label.new();sub.text="by PVCPC";sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;sub.add_theme_font_override("font",heavy);sub.add_theme_font_size_override("font_size",22);sub.add_theme_color_override("font_color",Color("f7f8fb"));stack.add_child(sub)
	title.modulate.a=0.0;word.modulate.a=0.0;sub.modulate.a=0.0
	icon.scale=Vector2.ONE*.12;icon.modulate.a=0.0
	var pop:=create_tween().set_parallel(true)
	pop.tween_property(icon,"modulate:a",1.0,.16)
	pop.tween_property(icon,"scale",Vector2.ONE,.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Burst during the overshoot, from the artwork's actual color regions.
	pop.tween_callback(func():drops.burst(Vector2.ZERO,icon.scale.x,0.0,false)).set_delay(.18)
	await pop.finished
	var slide:=create_tween();slide.tween_interval(.15);slide.tween_property(icon,"position",ICON_LEFT-ICON_SIZE*.5,.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await slide.finished
	var reveal:=create_tween()
	reveal.tween_property(title,"modulate:a",1.0,.22)
	reveal.tween_property(word,"modulate:a",1.0,.28)
	reveal.tween_property(sub,"modulate:a",1.0,.22)
	await reveal.finished
	# Hold the full engine credit while the scene loads; never uncover a gray frame.
	var start:int=Time.get_ticks_msec()
	var err:=ResourceLoader.load_threaded_request(MAIN_SCENE)
	if err!=OK:
		sub.text="Project loading failed.";tree.root.remove_meta("phoria_boot_cover");return
	while ResourceLoader.load_threaded_get_status(MAIN_SCENE)==ResourceLoader.THREAD_LOAD_IN_PROGRESS or Time.get_ticks_msec()-start<1500:
		await tree.process_frame
	if ResourceLoader.load_threaded_get_status(MAIN_SCENE)!=ResourceLoader.THREAD_LOAD_LOADED:
		sub.text="Project loading failed.";tree.root.remove_meta("phoria_boot_cover");return
	var scene:=ResourceLoader.load_threaded_get(MAIN_SCENE) as PackedScene
	if scene==null:
		sub.text="Project loading failed.";tree.root.remove_meta("phoria_boot_cover");return
	var main:=scene.instantiate()
	tree.root.add_child(main)
	tree.current_scene=main
	await tree.process_frame
	await tree.process_frame
	var recenter:=create_tween().set_parallel(true)
	recenter.tween_property(stack,"modulate:a",0.0,.25)
	recenter.tween_property(icon,"position",-ICON_SIZE*.5,.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await recenter.finished
	# No swirl: a short turn, then the icon collapses into matching colored drops.
	var turn:=create_tween().set_parallel(true)
	turn.tween_property(icon,"rotation",deg_to_rad(32.0),.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	turn.tween_property(icon,"scale",Vector2.ONE*.74,.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await turn.finished
	drops.burst(Vector2.ZERO,icon.scale.x,icon.rotation,true)
	var collapse:=create_tween().set_parallel(true)
	collapse.tween_property(icon,"rotation",deg_to_rad(52.0),.19)
	collapse.tween_property(icon,"scale",Vector2.ONE*.04,.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	collapse.tween_property(icon,"modulate:a",0.0,.18)
	await collapse.finished
	var outro:=create_tween();outro.tween_property(background,"modulate:a",0.0,.46)
	await outro.finished
	tree.root.remove_meta("phoria_boot_cover")
	queue_free()
