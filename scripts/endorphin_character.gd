extends RefCounted
## Built-in Endorphin. The packaged mesh and 21-body profile are authored assets,
## not a catalog entry; no GLB import, classifier, or auto-rig is run at spawn.
const B=preload("res://scripts/physical_binding.gd")
const A=preload("res://scripts/creator_authoring.gd")
const M=preload("res://scripts/creator_mods.gd")
const Idle=preload("res://scripts/rig_idle_driver.gd")
const PROFILE="res://assets/skins/endorphin_rig.json"
const MODEL="res://assets/skins/endorphin_mesh.res"
var host_ref:WeakRef
var host:
 get:return host_ref.get_ref()
var profile:Dictionary={}
var source_mesh:ArrayMesh
var neutral:Dictionary={}
var cut_cache:Dictionary={}
func _init(h):host_ref=weakref(h)
func _prepare()->bool:
 if not profile.is_empty():return source_mesh!=null
 var p:Variant=JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
 if not p is Dictionary or p.get("joints",[]).size()!=21:return false
 source_mesh=load(MODEL) as ArrayMesh
 if source_mesh==null:return false
 profile=p;return true
func _spawn(at:Vector3,body:String,seed:int,custom:PackedFloat32Array,edits:Array)->int:
 var joints:=PackedFloat32Array();var packed:=PackedFloat32Array()
 for p in profile.joints:joints.append_array(PackedFloat32Array([p[0],-float(p[2]),p[1]]))
 for row in edits:
  for v in row:packed.append(float(v))
 return host.runtime.spawn_bound(at,body,seed,custom,joints,float(profile.weight),packed)
func _neutral(body:String,seed:int,custom:PackedFloat32Array)->Dictionary:
 var edits:Array=[]
 for i in range(21):edits.append([0,0,0,1,1])
 var id:int=_spawn(Vector3.ZERO,body,seed,custom,edits)
 if id<0:return {}
 var f:PackedFloat32Array=host.runtime.part_frames(id);var dims:PackedFloat32Array=host.runtime.body_dimensions(id)
 host.runtime.remove(id)
 if not Idle.finite_packet(f) or dims.size()!=63:return {}
 return {"frames":f,"dims":dims}
func spawn_native(at:Vector3,body:String,custom:PackedFloat32Array,ref:Dictionary)->int:
 if not _prepare() or not host.runtime.has_method("spawn_bound"):return -1
 if neutral.is_empty():neutral=_neutral("Average",0,PackedFloat32Array())
 if neutral.is_empty():return -1
 var seed:int=randi();var pose:Dictionary=neutral if body=="Average" else _neutral(body,seed,custom)
 if pose.is_empty():return -1
 var edits:Array=profile.profiles.get(body,profile.profiles.Average)
 # A user-defined or random build uses the validated Average ratios rather than
 # silently running a model importer; its own native rest dimensions drive skin.
 if body in ["Random","Custom"]:edits=profile.profiles.Average
 ref.merge({"frames":neutral.frames,"dims":neutral.dims,"rig":host.rig,"pose_frames":pose.frames,"pose_dims":pose.dims,"collider_edits":edits},true)
 return _spawn(at,body,seed,custom,edits)
func attach(id:int,ref:Dictionary)->bool:
 var actor:Dictionary=host.agents[id]
 var frames:PackedFloat32Array=host.runtime.part_frames(id);var dims:PackedFloat32Array=host.runtime.body_dimensions(id)
 var sk:=Skeleton3D.new();sk.name="EndorphinSkeleton";actor.root.add_child(sk)
 for i in range(21):sk.add_bone(M.NAMES[i])
 var mi:=MeshInstance3D.new();mi.name="EndorphinSkin";mi.mesh=source_mesh;actor.root.add_child(mi);mi.skeleton=mi.get_path_to(sk)
 # The shared binding math is only a visual rest-space calibration of baked bones.
 var state:=B.configure_intelligent(sk,mi,ref,dims,frames,{"bones":profile.bones,"region_fit":true})
 if state.is_empty():sk.queue_free();mi.queue_free();return false
 for n in actor.nodes:
  n.set_meta("custom_proxy_layers",n.layers);n.layers=0;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 for eye in actor.face:eye.queue_free()
 actor.face=[];actor["native_endorphin"]=true;actor["custom_model_node"]=mi;actor["custom_skeleton"]=sk
 actor["physical_binding_state"]=state;actor["endorphin_cut_mask"]=0
 actor.erase("endorphin_visual_frames")
 actor["player_idle_state"]=Idle.fresh();actor.player_idle_state.source="gta4";actor.player_idle_state.endorphin_idle=true
 M.fit_actor_definition(actor,host.runtime,id,host.rig,ref)
 return true
func groups(mask:int)->PackedInt32Array:
 var g:=PackedInt32Array();g.resize(21)
 for i in range(1,21):
  var p:int=M.PARENTS[i]
  g[i]=i if (mask&(1<<i))!=0 and (mask&(1<<p))==0 else g[p]
 return g
func _group_mesh(mask:int)->ArrayMesh:
 if mask==0:return source_mesh
 if cut_cache.has(mask):return cut_cache[mask]
 var g:=groups(mask);var out:=ArrayMesh.new()
 for s in range(source_mesh.get_surface_count()):
  var a:Array=source_mesh.surface_get_arrays(s);var n:int=a[Mesh.ARRAY_VERTEX].size()
  var ids:PackedInt32Array=a[Mesh.ARRAY_BONES];var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
  var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  if idx.is_empty():
   idx.resize(n)
   for v in range(n):idx[v]=v
  var dst:Array=[];dst.resize(Mesh.ARRAY_MAX);var stride:=PackedInt32Array();stride.resize(Mesh.ARRAY_MAX)
  for slot in range(Mesh.ARRAY_INDEX):
   if a[slot]==null or a[slot].is_empty():continue
   dst[slot]=a[slot].duplicate();dst[slot].resize(0);stride[slot]=a[slot].size()/n
  var remap:Dictionary={};var next:int=0;var output:=PackedInt32Array()
  for t in range(0,idx.size(),3):
   var scores:Dictionary={}
   for k in range(3):
    var v:int=idx[t+k]
    for b in range(4):
     var key:int=g[ids[v*4+b]];scores[key]=float(scores.get(key,0.0))+w[v*4+b]
   var group:int=0;var best:float=-1
   for key in scores:
    if float(scores[key])>best:best=float(scores[key]);group=key
   for k in range(3):
    var v:int=idx[t+k];var key:int=v*21+group
    if not remap.has(key):
     remap[key]=next;next+=1
     for slot in range(Mesh.ARRAY_INDEX):
      if dst[slot]==null:continue
      for b in range(stride[slot]):dst[slot].append(a[slot][v*stride[slot]+b])
     var base:int=(next-1)*4;var total:float=0.0
     for b in range(4):
      if g[dst[Mesh.ARRAY_BONES][base+b]]!=group:
       dst[Mesh.ARRAY_WEIGHTS][base+b]=0.0;dst[Mesh.ARRAY_BONES][base+b]=group
      total+=dst[Mesh.ARRAY_WEIGHTS][base+b]
     if total<.00001:
      dst[Mesh.ARRAY_BONES][base]=group;dst[Mesh.ARRAY_WEIGHTS][base]=1.0
     else:
      for b in range(4):dst[Mesh.ARRAY_WEIGHTS][base+b]/=total
    output.append(remap[key])
  dst[Mesh.ARRAY_INDEX]=output
  out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,dst)
  out.surface_set_material(out.get_surface_count()-1,source_mesh.surface_get_material(s))
 if cut_cache.size()>=4:cut_cache.erase(cut_cache.keys()[0])
 cut_cache[mask]=out;return out
func update(id:int,actor:Dictionary,frames:PackedFloat32Array)->void:
 var mask:int=0
 for i in range(1,21):
  if host.runtime.is_severed(id,i):mask|=1<<i
 var cut_changed:bool=mask!=actor.endorphin_cut_mask
 if cut_changed:
  actor.custom_model_node.mesh=_group_mesh(mask);actor.endorphin_cut_mask=mask
 # Do not resubmit 63 bone transforms for an identical native packet.
 # Still poll the native cut mask on every update, including stationary bodies.
 if not cut_changed and frames==actor.get("endorphin_visual_frames",PackedFloat32Array()):return
 if frames.size()!=147:return
 B.drive(actor.custom_skeleton,frames,actor.physical_binding_state)
 actor["endorphin_visual_frames"]=frames
