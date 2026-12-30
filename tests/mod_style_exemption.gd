extends Node
const Settings=preload("res://scripts/presentation_settings.gd")
func _ready()->void:
 var config:=Settings.new(false)
 config.values.graphics_style=config.STUDIO_STYLE
 var mi:=MeshInstance3D.new();mi.mesh=BoxMesh.new();mi.add_to_group("phoria_mod_visual")
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color.RED;mi.material_override=mat
 config._apply_style_mesh(mi)
 assert(mi.material_overlay==null and mi.material_override==mat)
 mi.free()
 print("MOD STYLE EXEMPTION PASS");get_tree().quit()
