extends "res://scripts/studio.gd"
const Exchange=preload("res://scripts/map_exchange.gd")
var count:=0
var failed:=0
func check(ok:bool,label:String)->void:
	count+=1;print("CHECK ",label," ",ok)
	if not ok:failed+=1
func _ready()->void:
	super._ready();call_deferred("verify")
func verify()->void:
	if not is_instance_valid(frontend):_initialize_frontend()
	await get_tree().process_frame
	if runtime==null or not is_instance_valid(frontend):check(false,"runtime/frontend");get_tree().quit(1);return
	var ed=frontend.editor
	presentation_settings.values.experimental_ui=true;ed.open_map()
	await get_tree().process_frame;await get_tree().physics_frame
	check(ed.active and ed.root.theme==ed.experimental_theme,"dark editor skin")
	check(ed.placement_cards.size()>0,"existing drag catalog")
	ed._spawn_at("Map block",Vector3(1,0,0),Basis.IDENTITY)
	ed._spawn_at("Wall",Vector3(-2,0,0),Basis.IDENTITY)
	check(props.size()==2,"native map objects")
	map_maker._create_weld(props[0],props[1]);check(map_maker.welds.size()==1,"weld created")
	ed.name_field.text="Map exchange test "+str(Time.get_ticks_usec());map_maker.name_edit.text=ed.name_field.text
	target=Vector3(2,1,3);yaw=0.8;pitch=0.4;distance=10.0;_update_camera()
	var data:Dictionary=map_maker._map_data();check(map_maker.validate_map_data(data),"valid original map")
	if DisplayServer.get_name()!="headless":
		await get_tree().process_frame;await RenderingServer.frame_post_draw
		data.thumbnail=Exchange.preview(self)
		check(Exchange.decode_preview(data.thumbnail)!=null,"actual viewport thumbnail")
		get_viewport().get_texture().get_image().save_png("/mnt/data/Map-Editor-Experimental.png")
	else:
		var image:=Image.create(480,270,false,Image.FORMAT_RGB8);image.fill(Color.BLUE);data.thumbnail=Marshalls.raw_to_base64(image.save_png_to_buffer())
	var path:="user://exchange-test.phoriamap"
	check(Exchange.export_map(path,data),"portable export")
	var first:Dictionary=Exchange.import_map(path,map_maker);check(first.ok,"portable import")
	var second:Dictionary=Exchange.import_map(path,map_maker);check(second.ok and second.get("name")!=first.get("name"),"non-overwriting import")
	if first.ok:
		check(Exchange.texture_for(first.name)!=null,"installed thumbnail")
		var old_count:=props.size();check(old_count==2,"import does not mutate current map")
		var stored:Dictionary=Exchange.read_json(Exchange.FOLDER+first.name+".dmap.json")
		check(stored.camera==data.camera and stored.objects.size()==2,"camera and objects roundtrip")
		check(map_maker.restore_data(stored,false),"restored native map")
		check(props.size()==2 and map_maker.welds.size()==1,"restored weld and object count")
		Exchange.restore_camera(self,stored);check(target.is_equal_approx(Vector3(2,1,3)),"last camera restored")
		DirAccess.remove_absolute(Exchange.FOLDER+first.name+".dmap.json")
	if second.ok:DirAccess.remove_absolute(Exchange.FOLDER+second.name+".dmap.json")
	var broken:Dictionary=data.duplicate(true);broken.objects[0].position=["bad",0,0];Exchange.export_map(path,broken);check(not Exchange.import_map(path,map_maker).ok,"reject invalid object")
	broken=data.duplicate(true);broken.thumbnail="invalid";Exchange.export_map(path,broken);check(not Exchange.import_map(path,map_maker).ok,"reject invalid preview")
	DirAccess.remove_absolute(path)
	presentation_settings.values.experimental_ui=false;ed._apply_outline();check(ed.root.theme==ed.classic_theme,"classic editor restored")
	ed._exit();frontend._switch_tab("Settings");frontend._show_settings_category("Mods")
	check(frontend.settings_category_buttons.has("Mods") and frontend.settings_rows.get_child_count()>=3,"Mods import route")
	print("RESULT ",count-failed,"/",count," checks passed");get_tree().quit(1 if failed else 0)
