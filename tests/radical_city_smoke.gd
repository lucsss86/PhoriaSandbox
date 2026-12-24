extends "res://scripts/studio.gd"
var failures:=0
func check(ok:bool,label:String)->void:
	print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	_set_stage("Radical Skate Park XL")
	check(floor_extent==200.0 and native_static_mesh,"200m park native collision mesh")
	var high:=0.0;var rails:=0
	for e in static_boxes:
		var n:Node3D=e.node;high=maxf(high,n.position.y+Vector3(e.half).y)
		if n.has_meta("skate_grind_rail"):rails+=1
	check(high>=16.0,"16m drop tower")
	check(rails>=8,"rail and coping colliders")
	var geo:Array=skate._geometry()
	check(geo[0].size()>0 and geo[0].size()<=24000 and geo[0].size()%9==0,"standalone Skate native input within bridge capacity")
	print("PARK BOXES ",static_boxes.size()," TRIANGLES ",geo[0].size()/9)
	_set_stage("Living City XXL")
	check(native_static_mesh and city!=null,"redesigned city native collision mesh")
	check(city.benches.size()==8,"existing bench interactions retained")
	check(city.detail_count>3000,"batched urban and foliage detail")
	geo=skate._geometry()
	check(geo[0].size()>0 and geo[0].size()<=24000 and geo[0].size()%9==0,"400m city Skate input within bridge capacity")
	print("CITY BOXES ",static_boxes.size()," TRIANGLES ",geo[0].size()/9," DECOR INSTANCES ",city.detail_count)
	print("RESULT ",failures," failures");get_tree().quit(1 if failures else 0)
