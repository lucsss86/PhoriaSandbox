extends "res://scripts/studio.gd"
var names:Array=["Endorphin_GTAIV","Deadpool","ALS_Mannequin","TABS_Unit_Team_Colors","Hatsune_Miku","Male_07","Tung_Tung_Tung_Sahur","Boykisser","Niko_Bellic","Hat_Kid"]
func _ready()->void:
 super._ready();frontend_active=false;call_deferred("run_test")
func run_test()->void:
 running=false
 var dataset:Array=[]
 var assets:String=OS.get_environment("RIG_TRAIN_ASSETS")
 if assets.is_empty():assets="/tmp/v35assets"
 var output:String=OS.get_environment("RIG_TRAIN_OUTPUT")
 if output.is_empty():output="/tmp/rig36_dataset.json"
 for name in names:
  var data:Dictionary=creator_mods.load_model(FileAccess.get_file_as_bytes(assets+"/"+name+".glb"),"character")
  var result:Dictionary=creator_mods.Intelligence.fit(data,creator_mods.default_bones(data.bounds,data.hints))
  var d:Dictionary={"bones":result.bones,"rig_intelligence":1,"rig_mapping_version":6,"body_template":result.get("body_template","")}
  var mesh:Mesh=creator_mods.make_mesh(data,d.bones,d)
  var rows:Array=[];var counts:Array=[];counts.resize(21);counts.fill(0)
  for si in range(mesh.get_surface_count()):
   var a:Array=mesh.surface_get_arrays(si);var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=a[Mesh.ARRAY_BONES];var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
   for j in range(pts.size()):
    var k:int=0
    for n in range(1,4):
     if w[j*4+n]>w[j*4+k]:k=n
    var i:int=ids[j*4+k];counts[i]+=1
    if i in [0,7,8,9,10,11,12,13,17]:
     rows.append([pts[j].x,pts[j].y,pts[j].z,i,w[j*4+k]])
  print("DATA ",name," ",counts," bones=",d.bones)
  dataset.append({"name":name,"bones":d.bones,"rows":rows,"counts":counts})
 var f:=FileAccess.open(output,FileAccess.WRITE);f.store_string(JSON.stringify(dataset));f.close();get_tree().quit()
