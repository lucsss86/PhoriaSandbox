extends "res://scripts/studio.gd"
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1;print("CHECK ",label," ",ok)
	if not ok:failures+=1
func _ready()->void:
	super._ready();frontend_active=false;call_deferred("begin")
func begin()->void:
	if runtime==null:check(false,"runtime");get_tree().quit(1);return
	_set_stage("Empty");_set_session(0);sandbox.ai_enabled=false;running=false
	for id in agents.keys():selected=id;_remove_homer()
	catalog._category("Models");check(catalog.category=="Models" and not catalog.npc_bar.visible,"Models tab")
	select_character_model("Homer");var h:int=sandbox.spawn("Homer",Vector3(-2,0,0))
	select_character_model("Fred");var f:int=sandbox.spawn("Homer",Vector3(0,0,0))
	select_character_model("Wilma");wilma_eye_style="Homer";var w:int=sandbox.spawn("Homer",Vector3(2,0,0))
	check(h>=0 and f>=0 and w>=0,"three native actors")
	if h<0 or f<0 or w<0:get_tree().quit(1);return
	check(agents[h].character_model=="Homer" and agents[f].character_model=="Fred" and agents[w].character_model=="Wilma","existing model unchanged")
	var hd:PackedFloat32Array=runtime.body_dimensions(h);var wd:PackedFloat32Array=runtime.body_dimensions(w)
	check(hd.size()==63 and wd.size()==63 and absf(wd[1]-.110237)<.00001 and absf(wd[4]-.07)<.00001 and hd!=wd,"Wilma native distinct collision dimensions")
	check(agents[w].nodes[12].material_override.albedo_color.to_html(false)=="d9c5f2","Wilma lilac")
	check(agents[w].face.size()==8,"Homer eyes option")
	wilma_eye_style="Fred";var wf:int=sandbox.spawn("Smart Civilian",Vector3(4,0,0))
	check(wf>=0 and agents[wf].face.size()==2 and not agents[wf].get("fred_skin",false),"Wilma Fred eyes without reskin")
	catalog._category("Animals");check(catalog.npc_bar.visible and catalog.items.size()>0,"unified NPC tabs")
	for item in catalog.items:check(item.data.mode==2,"full RDR2 animal only")
	running=true
	for i in range(45):await get_tree().physics_frame
	for id in [h,f,w,wf]:
		check(runtime.part_frames(id).size()==147 and runtime.center(id).is_finite(),"native stepping "+str(id))
	for id in [h,f,w,wf]:print("MODEL STATUS ",agents[id].character_model," center ",runtime.center(id)," fallen ",runtime.is_fallen(id)," balancing ",runtime.is_balancing(id))
	print("RESULT ",checks-failures,"/",checks," passed; ",failures," failures");get_tree().quit(1 if failures else 0)
