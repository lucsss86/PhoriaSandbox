extends RefCounted
## Independent anatomical torso allocation. Network predicts ordered regions;
## native joint topology remains 21 bodies. Original non-core weights are retained.
const Model=preload("res://scripts/rig_region_model.gd")
const CORE=[0,7,8,9,10]
static func shoulder_fraction(b:PackedVector3Array)->float:
 return clampf(((b[14].y+b[18].y)*.5-b[0].y)/maxf(.03,b[11].y-b[0].y),.72,.98)
static func predict(t:float,s:float)->int:
 var hidden:=PackedFloat32Array();hidden.resize(16)
 for i in range(16):hidden[i]=tanh((t-.45)*3.0*Model.W[0][i]+(s-.85)*8.0*Model.W[1][i]+Model.H[i])
 var best:int=0;var top:float=-INF
 for k in range(5):
  var z:float=Model.C[k]
  for i in range(16):z+=hidden[i]*Model.V[i][k]
  if z>top:top=z;best=k
 return best
static func boundaries(b:PackedVector3Array)->PackedFloat32Array:
 var s:float=shoulder_fraction(b);var out:=PackedFloat32Array([.12,.32,.52,s-.19]);var prev:int=0
 for j in range(101):
  var t:float=float(j)/100.0;var k:int=predict(t,s)
  if k==prev+1 and k<=4:out[k-1]=t;prev=k
 # Guard against extrapolation and collapsed regions; monotonically ordered.
 for i in range(4):
  var expected:float=[.12,.32,.52,s-.19][i]
  out[i]=clampf(out[i],expected-.035,expected+.035)
  if i>0:out[i]=maxf(out[i],out[i-1]+.085)
 return out
static func fit_bones(bones:Array)->Array:
 var b:=PackedVector3Array()
 for a in bones:b.append(Vector3(a[0],a[1],a[2]))
 if b.size()!=21 or b[11].y-b[0].y<.08:return bones
 var cuts:=boundaries(b);var result:Array=bones.duplicate(true);var span:float=b[11].y-b[0].y
 for k in range(4):
  var i:int=CORE[k+1];var y:float=b[0].y+span*cuts[k]
  # Use the source's spine curve, not a straight line through its mesh.
  var p:Vector3=b[0].lerp(b[11],cuts[k]);var last:int=0
  for next in [7,8,9,10,11]:
   if b[next].y>=y and b[next].y>b[last].y+.001:
    p=b[last].lerp(b[next],clampf((y-b[last].y)/(b[next].y-b[last].y),0,1));break
   last=next
  p.y=y;result[i]=[p.x,p.y,p.z]
 return result
static func reassign(points:PackedVector3Array,b:PackedVector3Array,ids:PackedInt32Array,weights:PackedFloat32Array)->Dictionary:
 if b.size()!=21 or b[11].y-b[0].y<.08:return {"ids":ids,"weights":weights}
 var cuts:=boundaries(b);var span:float=b[11].y-b[0].y
 for j in range(points.size()):
  var values:Dictionary={};var total_core:float=0.0
  for k in range(4):
   var w:float=weights[j*4+k];var part:int=ids[j*4+k]
   if w<=0:continue
   if part in CORE:total_core+=w
   else:values[part]=float(values.get(part,0.0))+w
  if total_core<.00001:continue
  var t:float=(points[j].y-b[0].y)/span;var region:int=0
  while region<4 and t>=cuts[region]:region+=1
  var lower:int=region;var upper:int=region;var mix:float=0.0
  # Only adjacent torso regions share a seam; preserve total core weight.
  for k in range(4):
   if absf(t-cuts[k])<.035:
    lower=k;upper=k+1;mix=smoothstep(cuts[k]-.035,cuts[k]+.035,t);break
  values[CORE[lower]]=total_core*(1.0-mix)
  if upper!=lower:values[CORE[upper]]=total_core*mix
  var keys:Array=values.keys();keys.sort_custom(func(a,b):return values[a]>values[b]);var norm:float=0.0
  for k in range(mini(4,keys.size())):norm+=float(values[keys[k]])
  for k in range(4):
   ids[j*4+k]=int(keys[k]) if k<keys.size() else int(keys[0]);weights[j*4+k]=float(values[keys[k]])/maxf(.00001,norm) if k<keys.size() else 0.0
 return {"ids":ids,"weights":weights}
