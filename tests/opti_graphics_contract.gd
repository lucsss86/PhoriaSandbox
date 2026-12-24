extends SceneTree
func _initialize()->void:
 var settings=load("res://scripts/presentation_settings.gd").new(true)
 settings.reset()
 assert(settings.values.opti_full_graphics)
 assert(not settings.values.opti_show_cpu)
 for style in range(3):
  settings.select_style(style)
  settings.values.render_scale=1.0
  var selected:Dictionary={}
  for row in settings.GROUPS.Graphics:selected[row[0]]=settings.graphics_value(row[0])
  settings.values.opti_full_graphics=false
  for key in selected:
   if key=="render_scale":assert(is_equal_approx(float(settings.graphics_value(key)),0.9))
   else:assert(settings.graphics_value(key)==selected[key])
  settings.values.opti_full_graphics=true
  for key in selected:assert(settings.graphics_value(key)==selected[key])
 settings.values.render_scale=0.65;settings.values.opti_full_graphics=false
 assert(is_equal_approx(float(settings.graphics_value("render_scale")),0.65))
 settings.mobile_profile=false;settings.values.render_scale=1.0
 assert(is_equal_approx(float(settings.graphics_value("render_scale")),1.0))
 print("OPTI GRAPHICS CONTRACT PASS")
 quit()
