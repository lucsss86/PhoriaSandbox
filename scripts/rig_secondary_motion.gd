extends RefCounted
## Secondary skinned bones are visual spring constraints, not extra native
## Euphoria bodies. No changes to the 21-joint SDK contract or collision fit.
const MAX_BONES=192
const MARKER="__phoria_jiggle"
const Arch=preload("res://scripts/rig_architectures.gd")
static func explicit(name:String)->bool:
 return MARKER in name.to_lower()
static func category(name:String)->String:
 var n:=name.to_lower()
 if explicit(n):return "jiggle"
 for token in ["_handle","_offset","_attach","_target","_pole","_locator","_ctrl","_ik","_end","_nub","socket","weapon","eyelid","eyebrow","cheek","mouth","tongue","finger","thumb","twist","roll","deform_"]:
  if token in n:return ""
 for token in ["skirt","dress","coat","cape","cloth","jacket","ribbon","tie","pendant","pendent","strap","hair","ponytail","bangs","tail","ear_","accessory","dyn_","jiggle","bust"]:
  if token in n:return "cloth" if token in ["skirt","dress","coat","cape","cloth","jacket"] else "spring"
 return ""
static func profile(sk:Skeleton3D,mapping:Dictionary,descriptors:Array)->Dictionary:
 if not Arch.complete(mapping):return {}
 if sk.has_meta("phoria_secondary_profile"):return sk.get_meta("phoria_secondary_profile")
 var reverse:Dictionary={}
 for role in mapping:reverse[mapping[role]]=role
 var local:Dictionary={}
 var tr:=Arch.world_transform(sk)
 for i in sk.get_bone_count():
  if reverse.has(i):continue
  var name:=str(sk.get_bone_name(i));var kind:=category(name)
  if kind.is_empty():
   # A weighted rigid descendant of a dynamic chain must follow that chain.
   var p:=sk.get_bone_parent(i)
   if not local.has(p):continue
   if any_helper(name):continue
   kind="follow"
  if descriptors.size()>=MAX_BONES:break
  var parent:=sk.get_bone_parent(i);var bind_parent:=-1
  while parent>=0:
   if local.has(parent):bind_parent=local[parent];break
   if reverse.has(parent):bind_parent=reverse[parent];break
   parent=sk.get_bone_parent(parent)
  if bind_parent<0:continue
  var pivot:Vector3=tr*sk.get_bone_global_rest(i).origin
  var direction:=Vector3.ZERO
  for child in sk.get_bone_children(i):
   if any_helper(str(sk.get_bone_name(child))):continue
   var delta:Vector3=tr*sk.get_bone_global_rest(child).origin-pivot
   if delta.length_squared()>direction.length_squared():direction=delta
  if direction.length_squared()<.0000001 and parent>=0:
   direction=pivot-tr*sk.get_bone_global_rest(parent).origin
  if direction.length_squared()<.0000001:direction=Vector3.DOWN*.06
  if not pivot.is_finite() or not direction.is_finite():continue
  var idx:int=21+descriptors.size()
  local[i]=idx
  descriptors.append({"name":name,"parent":bind_parent,"pivot":pivot,"direction":direction,"kind":kind})
 sk.set_meta("phoria_secondary_profile",local)
 return local
static func any_helper(name:String)->bool:
 if explicit(name):return false
 var n:=name.to_lower()
 for token in ["_handle","_offset","_target","_pole","_locator","_ik","_ctrl","socket","_end","_nub"]:
  if token in n:return true
 return false
static func bind_map(node:MeshInstance3D,sk:Skeleton3D,local:Dictionary,base:PackedInt32Array)->PackedInt32Array:
 if local.is_empty() or node.skin==null:return PackedInt32Array()
 var out:=base.duplicate()
 for i in range(node.skin.get_bind_count()):
  var bone:=node.skin.get_bind_bone(i)
  if bone<0:bone=sk.find_bone(node.skin.get_bind_name(i))
  var at:=bone
  while at>=0:
   if local.has(at):
    out[i]=local[at];break
   # Stop at a primary mapped joint, which must never inherit a spring.
   if category(str(sk.get_bone_name(at))).is_empty() and at==bone and not any_helper(str(sk.get_bone_name(at))):break
   at=sk.get_bone_parent(at)
 return out
static func normalize(descriptors:Array,rotation:Basis,center:Vector3,scale:float)->void:
 for item in descriptors:
  item.pivot=(rotation*Vector3(item.pivot)-center)*scale
  var direction:Vector3=rotation*Vector3(item.direction)*scale
  item.direction=direction.normalized()*clampf(direction.length(),.035,.45)
static func remap(surface:Dictionary,ids:PackedInt32Array,weights:PackedFloat32Array,overrides:PackedByteArray)->void:
 var src:Dictionary=surface.get("original",{});var map:PackedInt32Array=surface.get("secondary_map",PackedInt32Array())
 if map.is_empty() or src.is_empty():return
 var count:int=ids.size()/4;var stride:int=src.ids.size()/maxi(1,count)
 if stride not in [4,8] or src.weights.size()!=src.ids.size():return
 for vertex in count:
  if overrides.size()>vertex*2 and overrides[vertex*2]!=255:continue
  var values:Dictionary={};var dynamic:=false
  for j in stride:
   var at:int=vertex*stride+j;var raw:int=src.ids[at]
   if raw<0 or raw>=map.size():continue
   var index:int=map[raw];var weight:float=src.weights[at]
   if index<0 or weight<=0. or not is_finite(weight):continue
   dynamic=dynamic or index>=21;values[index]=float(values.get(index,0.))+weight
  if not dynamic:continue
  var keys:Array=values.keys();keys.sort_custom(func(a,b):return values[a]>values[b])
  var total:=0.
  for k in mini(keys.size(),4):total+=float(values[keys[k]])
  for k in 4:
   ids[vertex*4+k]=int(keys[k]) if k<keys.size() else 0
   weights[vertex*4+k]=float(values[keys[k]])/maxf(total,.00001) if k<keys.size() else 0.
static func attach(skeleton:Skeleton3D,mesh:MeshInstance3D,descriptors:Array)->Dictionary:
 if descriptors.is_empty() or skeleton.get_bone_count()!=21 or mesh.skin==null or mesh.skin.get_bind_count()!=21:return {}
 var skin:Skin=mesh.skin.duplicate()
 for i in descriptors.size():
  var d:Dictionary=descriptors[i];var index:=21+i
  skeleton.add_bone("Secondary_"+str(i)+"_"+str(d.name).replace(":","_").replace("/","_"))
  skeleton.set_bone_rest(index,Transform3D(Basis.IDENTITY,d.pivot))
  skin.add_bind(index,Transform3D(Basis.IDENTITY,-Vector3(d.pivot)))
 mesh.skin=skin;mesh.custom_aabb=mesh.custom_aabb.merge(AABB(Vector3(-4,-4,-4),Vector3(8,8,8)))
 var states:Array=[]
 for d in descriptors:states.append({"ready":false,"tip":Vector3.ZERO,"velocity":Vector3.ZERO,"anchor":Vector3.ZERO})
 var state:Dictionary={"descriptors":descriptors,"skin":skin,"states":states,"frame":-1}
 tick(skeleton,state,0.)
 return state
static func tick(skeleton:Skeleton3D,state:Dictionary,dt:float)->void:
 if state.is_empty():return
 var skin:Skin=state.skin;var world:=skeleton.global_transform if skeleton.is_inside_tree() else skeleton.transform
 var inverse:=world.affine_inverse();var transforms:Array[Transform3D]=[]
 for i in 21:transforms.append(skeleton.get_bone_pose(i)*skin.get_bind_pose(i))
 for i in state.descriptors.size():
  var d:Dictionary=state.descriptors[i];var s:Dictionary=state.states[i];var parent:Transform3D=transforms[d.parent]
  var pivot:Vector3=parent*Vector3(d.pivot)
  var anchor:Vector3=world*pivot
  var target:Vector3=world*(pivot+parent.basis*Vector3(d.direction))
  var length:float=anchor.distance_to(target)
  var tip:Vector3=target
  if length>.0001 and d.kind!="follow":
   if not s.ready or dt<=0. or anchor.distance_to(s.anchor)>1.5:
    s.tip=target;s.velocity=Vector3.ZERO;s.ready=true
   else:
    var stiffness:float=75. if d.kind=="cloth" else 105. if d.kind=="jiggle" else 65.
    var damping:float=2.*sqrt(stiffness)*.78
    var gravity:Vector3=Vector3.DOWN*(1.8 if d.kind=="jiggle" else 3.5)
    var step_count:=clampi(ceili(dt*120.),1,8);var step:=dt/step_count
    for j in step_count:
     s.velocity=(Vector3(s.velocity)+(target-Vector3(s.tip))*stiffness*step+gravity*step)*exp(-damping*step)
     s.tip=Vector3(s.tip)+Vector3(s.velocity)*step
     var rest_dir:Vector3=(target-anchor)/length
     var dir:Vector3=(Vector3(s.tip)-anchor).normalized()
     if dir.length_squared()<.001:dir=rest_dir
     var angle:=rest_dir.angle_to(dir);var limit:float=.70 if d.kind=="cloth" else .52 if d.kind=="jiggle" else .85
     if angle>limit:dir=rest_dir.slerp(dir,limit/maxf(angle,.0001)).normalized()
     s.tip=anchor+dir*length
    tip=s.tip
  s.anchor=anchor
  var basis:Basis=parent.basis
  if length>.0001 and tip.distance_squared_to(target)>.00000001:
   var from:Vector3=(inverse*target-pivot).normalized();var to:Vector3=(inverse*tip-pivot).normalized()
   if from.length_squared()>.001 and to.length_squared()>.001:basis=Basis(Quaternion(from,to))*basis
  var pose:=Transform3D(basis,pivot)
  skeleton.set_bone_pose(21+i,pose)
  transforms.append(pose*skin.get_bind_pose(21+i))
