extends RefCounted
## Version 5 import extensions. Source skeletons, not model filenames, select this path.
const Compat=preload("res://scripts/rig_compatibility.gd")
const CORE={"pelvis":0,"hips":0,"hip":0,"spine":7,"spine1":8,"spine2":9,"spine3":10,"spine4":10,"chest":10,"neck":11,"neck1":11,"head":12,"head1":12}
const LIMBS={"thigh":1,"shin":2,"calf":2,"foot":3,"clavicle":13,"shoulder":13,"upperarm":14,"forearm":15,"hand":16}
static func strip_number(s:String)->String:
 var at:=s.rfind("_")
 if at>=0 and s.substr(at+1).is_valid_int():return s.left(at)
 return s
static func compact(s:String)->String:return s.to_lower().replace("_","").replace("-","").replace(".","").replace(" ","")
static func numbered_role(name:String)->int:
 var s:=name.to_lower();var base:=strip_number(s)
 if base==s:return -1
 if base.begins_with("valvebiped."):
  var k:=compact(base.trim_prefix("valvebiped.bip01_"))
  if CORE.has(k):return CORE[k]
  if k.length()>1 and k[0] in ["l","r"]:
   var part:int=LIMBS.get(k.substr(1),-1)
   if part>=0 and k.substr(1)!="shoulder":return part+(0 if k[0]=="l" else (3 if part<7 else 4))
 if base.begins_with("bip_"):
  var k:=compact(base.trim_prefix("bip_"))
  if k=="spine01":return 7
  if k=="spine02":return 10
  if k=="neck":return 11
  if k=="head01":return 12
  for side in ["l","r"]:
   var arm:int=13 if side=="l" else 17;var leg:int=1 if side=="l" else 4
   for j in range(3):
    if k=="arm"+side+"0"+str(j+1):return arm+j
   if k=="hand"+side+"base":return arm+3
   if k=="leg"+side+"01":return leg
   if k=="leg"+side+"02":return leg+1
   if k=="foot"+side+"01":return leg+2
 # Sketchfab exports often append two node indices. Require an exact anatomical token.
 var k:=compact(strip_number(base))
 if CORE.has(k):return CORE[k]
 for side in ["l","r"]:
  if not k.ends_with(side):continue
  var part:int=LIMBS.get(k.left(-1),-1)
  if part>=0:return part+(0 if side=="l" else (3 if part<7 else 4))
 return -1
static func positions(sk:Skeleton3D)->Array[Vector3]:
 var p:Array[Vector3]=[]
 for i in range(sk.get_bone_count()):p.append(sk.get_bone_global_rest(i).origin)
 return p
static func complete(m:Dictionary)->bool:
 for i in [0,1,2,3,4,5,6,12,14,15,16,18,19,20]:
  if not m.has(i):return false
 return true
static func profile(sk:Skeleton3D)->Dictionary:
 var roles:Dictionary={};var hat:=false;var corrupt:int=0
 for i in range(sk.get_bone_count()):
  var name:=str(sk.get_bone_name(i));var role:=numbered_role(name)
  if role>=0:roles[role]=i
  if name.to_lower().begins_with("bip_arml01_"):hat=true
  if "�" in name:corrupt+=1
 if hat and roles.has(1) and roles.has(4):
  roles[0]=sk.get_bone_parent(roles[1])
 if complete(roles):return roles
 if corrupt<12:return {}
 # Damaged labels: use the actual parent graph and bilateral side markers.
 # Identify paired chains with four successive joints; arms have a branching hand,
 # legs end at a short toe chain. Select by the central attachment height.
 var p:=positions(sk);var candidates:Array=[]
 for i in range(sk.get_bone_count()):
  var n:=strip_number(str(sk.get_bone_name(i)).to_lower());var side:=0 if n.ends_with(".l") else 1 if n.ends_with(".r") else -1
  if side<0:continue
  var par:=sk.get_bone_parent(i)
  if par<0 or strip_number(str(sk.get_bone_name(par)).to_lower()).ends_with(".l") or strip_number(str(sk.get_bone_name(par)).to_lower()).ends_with(".r"):continue
  var chain:Array[int]=[i]
  while chain.size()<4:
   var kids:=sk.get_bone_children(chain[-1]);var best:int=-1;var length:float=0
   for child in kids:
    if not strip_number(str(sk.get_bone_name(child)).to_lower()).ends_with(".l" if side==0 else ".r"):continue
    var d:=p[child].distance_to(p[chain[-1]])
    if d>length:best=child;length=d
   if best<0:break
   chain.append(best)
  if chain.size()!=4:continue
  # Measure in world-aligned skeleton basis (source may be Z-up locally).
  var t:=world_transform(sk);var start:Vector3=t*p[i];var end:Vector3=t*p[chain[-1]]
  candidates.append({"side":side,"chain":chain,"parent":par,"y":start.y,"horizontal":absf(end.x-start.x),"drop":start.y-end.y})
 for side in [0,1]:
  var arm:Dictionary={};var leg:Dictionary={}
  for c in candidates:
   if c.side!=side:continue
   if c.horizontal>c.drop*.8 and (arm.is_empty() or c.y>arm.y):arm=c
   if c.drop>c.horizontal*2.0 and (leg.is_empty() or c.drop>leg.drop):leg=c
  if arm.is_empty() or leg.is_empty():return {}
  for j in range(4):roles[13+side*4+j]=arm.chain[j]
  for j in range(3):roles[1+side*3+j]=leg.chain[j]
  if side==0:
   roles[0]=leg.parent;roles[10]=arm.parent
   var chain:Array[int]=[];var q:int=arm.parent
   while q>=0 and q!=leg.parent:
    chain.append(q);q=sk.get_bone_parent(q)
   if chain.size()>=3:roles[9]=chain[1]
   # The pelvis and lowest source spine helper may be coincident; interpolate instead.
   # Find the central neck/head chain branching above the clavicles.
   for child in sk.get_bone_children(arm.parent):
    if child==arm.chain[0] or not "�" in str(sk.get_bone_name(child)):continue
    var n:=strip_number(str(sk.get_bone_name(child)).to_lower())
    if n.ends_with(".l") or n.ends_with(".r"):continue
    var kids:=sk.get_bone_children(child)
    if kids.size()==1:roles[11]=child;roles[12]=kids[0];break
 return roles if complete(roles) else {}
static func world_transform(n:Node)->Transform3D:
 var t:=Transform3D.IDENTITY
 while n!=null:
  if n is Node3D:t=n.transform*t
  n=n.get_parent()
 return t
static func part(sk:Skeleton3D,bone:int,reverse:Dictionary)->int:
 while bone>=0:
  if reverse.has(bone):return reverse[bone]
  bone=sk.get_bone_parent(bone)
 return 0
static func landmarks(hints:Dictionary)->Dictionary:
 var m:Dictionary={}
 for i in range(21):
  if hints.has("rigx_"+str(i)):m[i]=hints["rigx_"+str(i)]
 return m if complete(m) else {}
static func bake(node:MeshInstance3D,a:Array,sk:Skeleton3D,mesh_tr:Transform3D)->bool:
 # Rest-pose skin matrices fix imported meshes whose raw node transforms do not
 # agree with their skeleton. Bake only if bind matrices differ materially.
 if node.skin==null or a[Mesh.ARRAY_BONES]==null or a[Mesh.ARRAY_WEIGHTS]==null:return false
 var transforms:Array[Transform3D]=[];var changed:=false;var st:=world_transform(sk)
 for i in range(node.skin.get_bind_count()):
  var b:=node.skin.get_bind_bone(i)
  if b<0:b=sk.find_bone(node.skin.get_bind_name(i))
  var t:=mesh_tr if b<0 else st*sk.get_bone_global_rest(b)*node.skin.get_bind_pose(i)
  if not t.is_finite():return false
  transforms.append(t)
  if not t.is_equal_approx(mesh_tr):changed=true
 if not changed:return false
 var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=a[Mesh.ARRAY_BONES];var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
 var stride:=ids.size()/maxi(1,pts.size())
 if stride not in [4,8] or w.size()!=ids.size():return false
 var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
 var nb:Array[Basis]=[]
 for t in transforms:nb.append(t.basis.inverse().transposed())
 for i in range(pts.size()):
  var v:=Vector3.ZERO;var normal:=Vector3.ZERO;var sum:=0.0
  for j in range(stride):
   var k:=i*stride+j;var id:=ids[k];var weight:=w[k]
   if id<0 or id>=transforms.size() or weight<=0:continue
   v+=(transforms[id]*pts[i])*weight;sum+=weight
   if not normals.is_empty():normal+=(nb[id]*normals[i])*weight
  pts[i]=v/sum if sum>.0001 else mesh_tr*pts[i]
  if not normals.is_empty():normals[i]=normal.normalized() if sum>.0001 else (mesh_tr.basis.inverse().transposed()*normals[i]).normalized()
 a[Mesh.ARRAY_VERTEX]=pts
 if not normals.is_empty():a[Mesh.ARRAY_NORMAL]=normals
 return true
