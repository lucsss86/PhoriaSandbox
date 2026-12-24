extends SceneTree
const DrawnUI=preload("res://scripts/drawn_ui.gd")
func _initialize()->void:
	for viewport in [Vector2(1320,720),Vector2(898,404),Vector2(720,1280),Vector2(1920,1080)]:
		var scale:float=minf(viewport.x/1320.0,viewport.y/720.0)
		var offset:float=viewport.y/scale-720.0
		var tool:Rect2=DrawnUI.TOOL_RECTS["Tools"]
		for y in DrawnUI.PRIMARY_Y:
			var tab:=Rect2(0,y+offset,100,DrawnUI.PRIMARY_H)
			assert(not tab.intersects(tool),"Tools and bottom tab overlap")
			assert(tab.end.y*scale<=viewport.y,"Tab clipped")
		assert("Parameters" not in DrawnUI.PRIMARY_TABS)
	print("DRAWN_UI_LAYOUT_PASS")
	quit()
