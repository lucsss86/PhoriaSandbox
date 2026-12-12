extends "res://scripts/studio.gd"
var fails:int=0
var checks:int=0
func check(ok:bool,label:String)->void:
 checks+=1;print("CATALOG ","PASS " if ok else "FAIL ",label);if not ok:fails+=1
func _ready()->void:
 super._ready();frontend_active=false;call_deferred("run_test")
func run_test()->void:
 running=false;open_creator_studio("character");await get_tree().process_frame
 var ed=creator_studio
 var buf:=FileAccess.get_file_as_bytes("/tmp/v35assets/TABS_Unit_Team_Colors.glb")
 if not ed.load_bytes(buf,"Catalog Test"):get_tree().quit(1);return
 ed.draft.idle_mode="gta4";ed.draft.weight=85.0;ed.draft.region_fit=true;ed.draft.physical_binding.edits[10][0]=.02
 check(ed._save(),"save initial model")
 var id:String=ed.draft.id;var saved:Dictionary=ed.draft.duplicate(true);var source:String=creator_mods.ROOT+"/"+id+"/model.glb"
 var hash:=FileAccess.get_sha256(source)
 ed.close();await get_tree().process_frame
 open_creator_studio("character");await get_tree().process_frame;ed=creator_studio
 ed.show_catalog();check(ed.catalog_list.item_count==1,"catalog contains saved model")
 ed._catalog_edit();check(ed.draft==saved and ed.editing_id==id,"reopen exact saved settings and ID")
 ed.draft.name="Renamed TABS";ed.draft.weight=91.0;ed.draft.physical_binding.edits[10][0]=.03
 check(ed._save(),"update saved model");check(creator_mods.entries.size()==1 and creator_mods.entries[id].name=="Renamed TABS","same ID no duplicate")
 check(FileAccess.get_sha256(source)==hash,"original GLB preserved")
 var fresh=load("res://scripts/creator_mods.gd").new();check(fresh.entries.has(id) and float(fresh.entries[id].weight)==91.0 and is_equal_approx(float(fresh.entries[id].physical_binding.edits[10][0]),.03),"edited settings persist on registry reload")
 select_character_model(id);check(creator_mods.resources(id).has("mesh"),"edited model resource builds")
 ed.show_catalog();ed._catalog_remove();check(creator_mods.entries.has(id),"confirmation does not remove before approval")
 ed.catalog_confirm.confirmed.emit();await get_tree().process_frame;check(not creator_mods.entries.has(id) and not creator_mods.cache.has(id),"remove registry and resource cache")
 check(selected_model=="Homer" and ed.draft.is_empty(),"safe selection fallback and draft cleared")
 fresh.refresh();check(not fresh.entries.has(id) and not FileAccess.file_exists(source),"removal persists across reload")
 var backup:=DirAccess.get_directories_at("user://phoria_mod_trash");check(backup.size()==1 and FileAccess.get_sha256("user://phoria_mod_trash/"+backup[0]+"/model.glb")==hash,"recoverable original model")
 ed.close();await get_tree().process_frame;open_creator_studio("object");await get_tree().process_frame;ed=creator_studio
 check(ed.load_bytes(buf,"Catalog Object"),"object import")
 check(ed._save(),"object save");id=ed.draft.id;ed.show_catalog();check(ed.catalog_list.item_count==1,"object catalog filters type")
 check(ed._open_catalog_entry(id),"object reopen");ed.draft.mass=21.0;check(ed._save() and float(creator_mods.entries[id].mass)==21.0,"object edit");check(ed._remove_catalog_entry(id),"object remove")
 print("CATALOG RESULT ",checks-fails,"/",checks);get_tree().quit(0 if fails==0 else 1)
