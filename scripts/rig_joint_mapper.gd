extends RefCounted
## V7: source names, hierarchy and a small learned joint classifier cooperate.
## Unknown or ambiguous roles remain reviewable; a prediction never replaces a name.
const Model=preload("res://scripts/rig_joint_model.gd")
const REQUIRED=[0,1,2,3,4,5,6,12,14,15,16,18,19,20]
const P=[-1,0,1,2,0,4,5,0,7,8,9,10,11,10,13,14,15,10,17,18,19]
static func auxiliary(name:String)->bool:
 var n:=name.to_lower().replace(" ","_")
 for prefix in ["ik_","vb_","vb","ctrl","mch","org","socket","weapon"]:
  if n.begins_with(prefix):return true
 for token in ["捩","捻","髪","指","スカート","飾","補助","ＩＫ","ｉｋ","つま先","尻尾","skirt","ponytail","twist","roll","finger","thumb","pinky","toe","eyelid","jaw","headend","endjoint","_end","_nub","hair","lip","cheek","brow","eye","teeth","tongue","index","middlefinger","middle_","ring_","ringfinger","little","neck02","_handle","_offset","_attach","_target","_pole","_locator","_ctrl","_ik","_shade","_height","ear_","mouth","ribbon","tail","accessory","__phoria_jiggle"]:
  if token in n:return true
 return false
static func named_role(name:String)->int:
 var n:=name.to_lower().get_slice(":",name.count(":")).trim_prefix("valvebiped.").trim_prefix("valvebiped_")
 for prefix in ["phoria_","skel_","def_","bip01_","bip001_","j_bip_","cc_base_","mixamorig"]:
  n=n.trim_prefix(prefix)
 # Exported bone index is distinct from an anatomical spine number.
 var tokens:=n.replace(".","_").split("_",false)
 if tokens.size()>=2 and tokens[-1].is_valid_int() and (tokens.size()>=3 or tokens[0].right(1).is_valid_int() or tokens[-1].length()>1):tokens.remove_at(tokens.size()-1)
 n="".join(tokens).replace(" ","").replace("-","")
 var core:Dictionary={"pelvis":0,"hips":0,"hip":0,"waist":7,"spineroot":7,"spine":7,"spine1":8,"spine2":9,"spine3":10,"spine4":10,"chest":10,"upperchest":10,"neck":11,"neck1":11,"head":12,"head1":12}
 if core.has(n):return core[n]
 var limb:Dictionary={"thigh":1,"upperleg":1,"upleg":1,"calf":2,"knee":2,"shin":2,"lowerleg":2,"leg":2,"foot":3,"ankle":3,"clavicle":13,"shoulder":13,"upperarm":14,"arm":14,"forearm":15,"elbow":15,"lowerarm":15,"hand":16,"wrist":16}
 for side in ["left","right","l","r"]:
  var stem:String=n.trim_prefix(side) if n.begins_with(side) else n.trim_suffix(side) if n.ends_with(side) else ""
  if limb.has(stem):
   var r:int=limb[stem];return r+(0 if side in ["left","l"] else (3 if r<7 else 4))
 return -1
static func descriptors(sk:Skeleton3D,known:Dictionary)->Array:
 var points:Array[Vector3]=[];var tr:=preload("res://scripts/rig_architectures.gd").world_transform(sk)
 for i in range(sk.get_bone_count()):points.append(tr*sk.get_bone_global_rest(i).origin)
 if points.is_empty():return []
 var origin:Vector3=points[known[0]] if known.has(0) else Vector3.ZERO
 var left:=Vector3.RIGHT
 if known.has(14) and known.has(18):left=points[known[14]]-points[known[18]]
 elif known.has(1) and known.has(4):left=points[known[1]]-points[known[4]]
 left.y=0;left=left.normalized() if left.length_squared()>.000001 else Vector3.RIGHT
 var forward:=left.cross(Vector3.UP).normalized()
 var lo:float=points[0].y;var hi:float=lo
 for p in points:lo=minf(lo,p.y);hi=maxf(hi,p.y)
 if known.has(3) and known.has(6):lo=minf(points[known[3]].y,points[known[6]].y)
 if known.has(12):hi=points[known[12]].y
 var height:float=maxf(.001,hi-lo)
 if not known.has(0):origin=Vector3(0,lo,0)
 var reverse:Dictionary={}
 for role_id in known:reverse[known[role_id]]=role_id
 var result:Array=[]
 for i in range(points.size()):
  var parent:int=sk.get_bone_parent(i);var delta:Vector3=points[i]-points[parent] if parent>=0 else Vector3.ZERO
  var depth:int=0;var ancestor:int=parent
  while ancestor>=0 and depth<128:depth+=1;ancestor=sk.get_bone_parent(ancestor)
  var p:Vector3=(points[i]-origin)/height;delta/=height
  var row:Array=[p.dot(left),p.y,p.dot(forward),delta.dot(left),delta.y,delta.dot(forward),minf(depth/12.0,2.0),minf(sk.get_bone_children(i).size()/5.0,2.0),float(parent<0)]
  # The node's own label is excluded: only surrounding source topology is encoded.
  var parent_role:int=21;var at:int=parent;var steps:int=0
  while at>=0 and steps<128:
   if reverse.has(at):parent_role=reverse[at];break
   at=sk.get_bone_parent(at);steps+=1
  var child_role:int=21;var queue:Array=Array(sk.get_bone_children(i));var visits:int=0
  while not queue.is_empty() and visits<1024:
   var child:int=queue.pop_front();visits+=1
   if reverse.has(child):child_role=reverse[child];break
   queue.append_array(Array(sk.get_bone_children(child)))
  for role_id in range(22):row.append(1.0 if role_id==parent_role else 0.0)
  for role_id in range(22):row.append(1.0 if role_id==child_role else 0.0)
  result.append(row)
 return result
static func probabilities(x:Array)->PackedFloat32Array:
 if x.size()!=Model.W.size():
  var empty:=PackedFloat32Array();empty.resize(22);return empty
 var h:=PackedFloat32Array();h.resize(Model.H.size())
 for j in range(h.size()):
  var value:float=Model.H[j]
  for i in range(x.size()):value+=clampf(float(x[i]),-3,3)*Model.W[i][j]
  h[j]=tanh(value)
 var out:=PackedFloat32Array();var peak:float=-INF
 for k in range(22):
  var value:float=Model.C[k]
  for j in range(h.size()):value+=h[j]*Model.V[j][k]
  out.append(value);peak=maxf(peak,value)
 var total:float=0
 for k in range(22):out[k]=exp(out[k]-peak);total+=out[k]
 for k in range(22):out[k]/=maxf(total,.00001)
 return out
static func ancestor(sk:Skeleton3D,child:int,parent:int)->bool:
 var at:int=sk.get_bone_parent(child);var count:int=0
 while at>=0 and count<128:
  if at==parent:return true
  count+=1;at=sk.get_bone_parent(at)
 return false
static func resolve(sk:Skeleton3D,known:Dictionary)->Dictionary:
 var mapping:Dictionary=known.duplicate();var inferred:Array=[];var features:=descriptors(sk,known)
 # Predictions need a measured pelvis and bilateral calibration; otherwise use surface fitting.
 if not known.has(0) or known.size()<4:features=[]
 var candidates:Array=[]
 for i in range(features.size()):
  if i in mapping.values() or auxiliary(str(sk.get_bone_name(i))):continue
  var scores:=probabilities(features[i]);var role:int=0;var runner:float=0
  for k in range(1,22):
   if scores[k]>scores[role]:runner=scores[role];role=k
   else:runner=maxf(runner,scores[k])
  if role<21 and not mapping.has(role) and scores[role]>=.80 and scores[role]-runner>=.25:candidates.append({"bone":i,"role":role,"confidence":scores[role]})
 candidates.sort_custom(func(a,b):return a.confidence>b.confidence)
 for c in candidates:
  var r:int=c.role
  if mapping.has(r) or c.bone in mapping.values():continue
  var ambiguous:bool=false
  for other in candidates:
   if other.role==r and other.bone!=c.bone and absf(float(c.confidence)-float(other.confidence))<.15:ambiguous=true
  if ambiguous:continue
  # Names may skip spine joints, but limbs must descend from their parent chain.
  var parent:int=P[r]
  if r in REQUIRED and (parent<0 or not mapping.has(parent)):continue
  if parent>=0 and mapping.has(parent) and not ancestor(sk,c.bone,mapping[parent]):continue
  var valid:bool=true
  for child in range(21):
   if P[child]==r and mapping.has(child) and not ancestor(sk,mapping[child],c.bone):valid=false
  if not valid:continue
  mapping[r]=c.bone;inferred.append({"role":r,"bone":str(sk.get_bone_name(c.bone)),"confidence":c.confidence})
 var missing:Array=[]
 for r in REQUIRED:
  if not mapping.has(r):missing.append(r)
 return {"mapping":mapping,"named":known.size(),"inferred":inferred,"missing":missing,"ready":missing.is_empty(),"version":7}
