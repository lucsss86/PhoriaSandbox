extends Node
# Run: godot --headless --path . res://tests/fred_menu_preview_smoke.tscn
const MenuFred=preload("res://scripts/menu_homer.gd")
const FredSkin=preload("res://scripts/fred_skin.gd")
const Settings=preload("res://scripts/presentation_settings.gd")
var failures:=0
var checks:=0
func _ready()->void:
	call_deferred("_test")
func check(ok:bool,message:String)->void:
	checks+=1
	print("CHECK ",message," ",ok)
	if not ok:failures+=1
func _test()->void:
	var path:="res://assets/homer-gta1040.json"
	var data:=FileAccess.get_file_as_string(path)
	var definition:Array=JSON.parse_string(data).build
	var skin=FredSkin.new(null)
	var settings=Settings.new()
	settings.select_style(2)
	var viewport:=SubViewport.new();viewport.own_world_3d=true;add_child(viewport)
	var preview:=MenuFred.new();viewport.add_child(preview)
	var native
	if ClassDB.class_exists("DeliriumRuntime"):
		native=ClassDB.instantiate("DeliriumRuntime")
		if not native.initialize_assets(data,"","",""):
			push_warning("Native init failed: "+str(native.last_error()))
			native=null
	preview.setup(settings,native,definition,skin)
	check(preview.fred_visual and preview.parts.size()==21 and preview.features.size()==2,"actual Fred body mesh and eyes")
	if preview.fred_visual:
		for i in range(21):
			check(preview.parts[i].mesh==skin.mesh_for(i,definition[i]),"original Fred mesh "+str(i))
		check(preview.features[0].get_parent()==preview.parts[12] and preview.features[1].get_parent()==preview.parts[12],"eyes are head-local")
		check(preview.parts[12].material_override.albedo_color==FredSkin.NEUTRAL,"Fred neutral color")
		if preview.native_available():
			var eye_pose:Transform3D=preview.features[0].transform
			preview.set_menu_active(true)
			for i in range(45):await get_tree().physics_frame
			check(preview.native_available() and native.part_frames(preview.actor).size()==147,"native preview keeps stepping")
			check(preview.features[0].transform.is_equal_approx(eye_pose),"eyes remain attached while physics steps")
			preview.set_menu_active(false)
		else:print("Native preview unavailable; checked static Fred fallback only")
	print("RESULT ",checks-failures,"/",checks)
	get_tree().quit(1 if failures else 0)
