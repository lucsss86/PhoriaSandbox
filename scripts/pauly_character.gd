extends "res://scripts/endorphin_character.gd"
## A rigid-section built-in model. A single batched mesh with one influence per
## triangle; joints which are only connectors never receive visible triangles.
const LABELS={"base":"Pauly","action_figure":"Action Figure","action_figure_slim":"Action Figure Slim","tubby":"Tubby","athlete":"Athlete","slim":"Slim"}
const PREFIX="Pauly/"
const DIR="res://assets/skins/pauly/"
var variant:String
func _init(h,key:String="base"):
 super(h)
 variant=key
static func is_pauly(name:String)->bool:
 return name.begins_with(PREFIX) and LABELS.has(name.trim_prefix(PREFIX))
func _prepare()->bool:
 if not profile.is_empty():return source_mesh!=null
 var p:Variant=JSON.parse_string(FileAccess.get_file_as_string(DIR+variant+".json"))
 if not p is Dictionary or p.get("joints",[]).size()!=21:return false
 source_mesh=load(DIR+variant+".res") as ArrayMesh
 if source_mesh==null:return false
 profile=p
 return true
func spawn_native(at:Vector3,body:String,custom:PackedFloat32Array,ref:Dictionary)->int:
 if not _prepare() or not host.runtime.has_method("spawn_bound"):return -1
 if neutral.is_empty():neutral=_neutral("Average",0,PackedFloat32Array())
 if neutral.is_empty():return -1
 var seed:int=randi()
 var pose:Dictionary=neutral if body=="Average" else _neutral(body,seed,custom)
 if pose.is_empty():return -1
 # Built-in profile calibrated once for each shape, never a GLB scan at spawn.
 var edits:Array=profile.profiles.get(body,profile.profiles.get("Average",[]))
 if edits.is_empty():
  var result:Dictionary=B.intelligent_skin({"rig":host.rig,"dims":neutral.dims,"frames":neutral.frames},pose.dims,pose.frames,{"bones":profile.bones})
  edits=B.mesh_collider_edits(source_mesh,result.skin,pose.frames,pose.dims,host.rig,{},true)
  if body not in ["Custom","Random"]:profile.profiles[body]=edits
 if edits.size()!=21:return -1
 ref.merge({"frames":neutral.frames,"dims":neutral.dims,"rig":host.rig,"pose_frames":pose.frames,"pose_dims":pose.dims,"collider_edits":edits},true)
 return _spawn(at,body,seed,custom,edits)
func attach(id:int,ref:Dictionary)->bool:
 if not super.attach(id,ref):return false
 var actor:Dictionary=host.agents[id]
 actor["pauly_variant"]=variant
 var mi:MeshInstance3D=actor.custom_model_node
 mi.name="PaulyRigidSections"
 # Independent actor torso override; shared white limbs/face stay untouched.
 var torso:StandardMaterial3D=source_mesh.surface_get_material(2).duplicate()
 mi.set_surface_override_material(2,torso)
 actor["pauly_torso"]=torso
 return true
func palette(actor:Dictionary,c:Color)->void:
 var mat:StandardMaterial3D=actor.pauly_torso
 mat.albedo_color=Color(c.r,c.g,c.b,1)
func update(id:int,actor:Dictionary,frames:PackedFloat32Array)->void:
 # Rigid triangle ownership means native severing already separates geometry.
 # No cut-mesh allocation and no native sever polling on the render hot path.
 if frames==actor.get("endorphin_visual_frames",PackedFloat32Array()):return
 if frames.size()!=147:return
 B.drive(actor.custom_skeleton,frames,actor.physical_binding_state)
 actor["endorphin_visual_frames"]=frames
