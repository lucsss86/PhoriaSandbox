extends RefCounted
## Geometry-only humanoid templates and surface-connected binding (mapping v6).
## Nothing is voxel-filled and the source mesh is never rebuilt.
const P=[-1,0,1,2,0,4,5,0,7,8,9,10,11,10,13,14,15,10,17,18,19]
const N=[7,2,3,-1,5,6,-1,8,9,10,11,12,-1,14,15,16,-1,18,19,20,-1]
# Fractions of standing height: pelvis, knee, ankle, chest, neck, head pivot, shoulder.
const CATALOG={"human":[.49,.25,.055,.73,.83,.88,.78],"slender":[.49,.25,.055,.73,.84,.88,.78],"compact":[.43,.23,.055,.65,.73,.80,.69],"column":[.38,.205,.045,.61,.70,.75,.67]}
static func xyz(p:Vector3)->Array:return [p.x,p.y,p.z]
static func point(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
static func eligible(data:Dictionary)->bool:
	if data.get("universal_rig",false) and not data.get("mapping_report",[]).is_empty():
		var usable:int=0
		for report in data.mapping_report:usable=maxi(usable,int(report.named))
		if usable<4:return true
	if not data.hints.is_empty():return false
	for s in data.surfaces:
		if not s.get("original",{}).is_empty():return false
	return true
static func median(a:Array)->float:
	if a.is_empty():return 0.0
	a.sort();return float(a[a.size()/2])
static func slice_center(pts:PackedVector3Array,y:float,tol:float,x:float,rx:float,z:float,rz:float,fallback:Vector3)->Vector3:
	var xs:Array=[];var zs:Array=[]
	for p in pts:
		if absf(p.y-y)<=tol and absf(p.x-x)<=rx and absf(p.z-z)<=rz:xs.append(p.x);zs.append(p.z)
	return Vector3(median(xs),y,median(zs)) if xs.size()>=3 else fallback
# Named material shells can be separate meshes (common in anime OBJ-to-GLB exports).
# Only exact semantic tokens qualify; do not infer from a character's filename.
static func material_role(surface:Dictionary)->int:
	var material:Material=surface.get("material")
	if material==null:return -1
	var name:=material.resource_name.to_lower().replace("-","_").replace(" ","_")
	var tokens:=name.split("_",false)
	for token in ["hair","ponytail","face","eyelash","eyelashes","eyebrow","eyebrows","eyes"]:
		if token in tokens:return 12
	return -1
static func fit(data:Dictionary,seed:Array)->Dictionary:
	var bounds:AABB=data.bounds;var h:float=bounds.size.y;var floor_y:float=bounds.position.y
	var pts:=PackedVector3Array();var topx:Array=[];var topz:Array=[];var total_vertices:=0
	for s in data.surfaces:
		total_vertices+=s.a[Mesh.ARRAY_VERTEX].size()
		if material_role(s)!=12:pts.append_array(s.a[Mesh.ARRAY_VERTEX])
	if pts.size()<32:
		pts.clear()
		for s in data.surfaces:pts.append_array(s.a[Mesh.ARRAY_VERTEX])
	for s in data.surfaces:
		for p in s.a[Mesh.ARRAY_VERTEX]:
			if p.y>floor_y+h*.85:topx.append(p.x);topz.append(p.z)
	var cx:float=median(topx);var cz:float=median(topz)
	var head_width:Array=[];var trunk_width:Array=[];var left_reach:float=0.;var right_reach:float=0.
	for p in pts:
		if p.y>floor_y+h*.80:head_width.append(absf(p.x-cx))
		if p.y>floor_y+h*.48 and p.y<floor_y+h*.62 and absf(p.x-cx)<h*.18:trunk_width.append(absf(p.x-cx))
		if p.y>floor_y+h*.45 and p.y<floor_y+h*.85:
			left_reach=maxf(left_reach,p.x-cx);right_reach=maxf(right_reach,cx-p.x)
	var reach:float=minf(left_reach,right_reach)
	var half:float=clampf(median(trunk_width)*1.65,h*.055,h*.17)
	var head:float=median(head_width)*2.0/h
	var profile:String="column" if reach<h*.29 and bounds.size.z>h*.34 else ("compact" if head>.20 else ("slender" if half<h*.085 else "human"))
	var f:Array=CATALOG[profile];var wide:bool=reach>h*.32
	if profile=="column":
		var top_min:=Vector3(INF,INF,INF);var top_max:=Vector3(-INF,-INF,-INF)
		for p in pts:
			if p.y>floor_y+h*.88:top_min=top_min.min(p);top_max=top_max.max(p)
		cx=(top_min.x+top_max.x)*.5;cz=(top_min.z+top_max.z)*.5;half=(top_max.x-top_min.x)*.5
	var b:Array=seed.duplicate(true);var center:=Vector3(cx,floor_y,cz)
	var pelvis:=slice_center(pts,floor_y+h*f[0],h*.035,cx,half,cz,h*.15,center+Vector3.UP*h*f[0]);var chest:=slice_center(pts,floor_y+h*f[3],h*.035,cx,half,cz,h*.16,center+Vector3.UP*h*f[3]);var neck:=slice_center(pts,floor_y+h*f[4],h*.035,cx,half*.8,cz,h*.14,center+Vector3.UP*h*f[4])
	if profile=="column":
		pelvis.x=cx;pelvis.z=cz;chest.x=cx;chest.z=cz;neck.x=cx;neck.z=cz
	b[0]=xyz(pelvis);b[10]=xyz(chest);b[11]=xyz(neck);b[12]=xyz(slice_center(pts,floor_y+h*f[5],h*.045,cx,h*.14,cz,h*.16,center+Vector3.UP*h*f[5]))
	if profile=="column":b[12]=xyz(Vector3(cx,floor_y+h*f[5],cz))
	for i in [7,8,9]:b[i]=xyz(pelvis.lerp(chest,float(i-6)/4.))
	# Prefer bilateral lower-leg samples close to the body center; a held prop
	# may enlarge the AABB without changing the actual anatomy.
	var leg_width:float=clampf(half*(.65 if profile=="column" else .65),h*.045,h*.115)
	for side in [1.,-1.]:
		var l:int=1 if side>0 else 4;var a:int=13 if side>0 else 17
		var hip:=Vector3(cx+side*leg_width,pelvis.y,pelvis.z)
		var knee_y:float=floor_y+h*f[1];var foot_y:float=floor_y+h*f[2]
		var knee:=slice_center(pts,knee_y,h*.045,hip.x,leg_width*.70,cz,h*.14,Vector3(hip.x,knee_y,pelvis.z))
		var foot:=slice_center(pts,foot_y,h*.035,hip.x,leg_width*.85,cz,h*.16,Vector3(hip.x,foot_y,pelvis.z))
		if profile=="column":
			knee.x=hip.x;knee.z=cz;foot.x=hip.x;foot.z=cz
		b[l]=xyz(hip);b[l+1]=xyz(knee);b[l+2]=xyz(foot)
		var shoulder_y:float=floor_y+h*f[6];var sx:float=clampf(half*1.25,h*.075,h*.17)
		if profile=="column":sx=half*1.05
		var shoulder:=slice_center(pts,shoulder_y,h*.045,cx+side*sx,h*.04,cz,h*.15,Vector3(cx+side*sx,shoulder_y,chest.z))
		var wrist_x:float=maxf(sx+h*.025,reach-h*.045) if wide else maxf(sx+h*.025,reach-h*.02)
		var wrist_y:float=floor_y+h*(.66 if wide else f[0]+.015)
		if profile=="column":wrist_x=maxf(sx+.015,reach-h*.018);wrist_y=floor_y+h*.38
		if wide:
			var ys:Array=[];var zs:Array=[]
			for p in pts:
				if absf(p.x-(cx+side*wrist_x))<h*.055 and p.y>floor_y+h*.50:ys.append(p.y);zs.append(p.z)
			if ys.size()>=3:wrist_y=median(ys)
		var wrist:=slice_center(pts,wrist_y,h*.055,cx+side*wrist_x,h*.045,cz,h*.19,Vector3(cx+side*wrist_x,wrist_y,shoulder.z))
		if profile=="column":
			shoulder.z=cz;wrist.z=cz
		var mid:=shoulder.lerp(wrist,.51);var elbow:=slice_center(pts,mid.y,h*.05,mid.x,h*.035,mid.z,h*.10,mid)
		b[a]=xyz(chest.lerp(shoulder,.46));b[a+1]=xyz(shoulder);b[a+2]=xyz(elbow);b[a+3]=xyz(wrist)
	return {"bones":b,"named":0,"vertices":total_vertices,"review":0,"body_template":profile}
static func distance(p:Vector3,a:Vector3,b:Vector3)->float:
	var d:=b-a;return p.distance_to(a+d*clampf((p-a).dot(d)/maxf(d.length_squared(),.00000001),0.,1.))
static func root(par:PackedInt32Array,i:int)->int:
	while par[i]!=i:i=par[i]
	return i
static func adjacent(a:int,b:int,span:int=1)->bool:
	if a==b or P[a]==b or P[b]==a:return true
	return span>=2 and ((P[a]>=0 and P[P[a]]==b) or (P[b]>=0 and P[P[b]]==a))
static func push(heap:Array,e:Array)->void:
	heap.append(e);var k:int=heap.size()-1
	while k>0:
		var p:int=(k-1)/2
		if heap[p][0]<=e[0]:break
		heap[k]=heap[p];k=p
	heap[k]=e
static func pop(heap:Array)->Array:
	var e:Array=heap[0];var last:Array=heap.pop_back()
	if heap.is_empty():return e
	var i:int=0
	while i*2+1<heap.size():
		var c:int=i*2+1
		if c+1<heap.size() and heap[c+1][0]<heap[c][0]:c+=1
		if heap[c][0]>=last[0]:break
		heap[i]=heap[c];i=c
	heap[i]=last;return e
static func weights(surface:Dictionary,centers:PackedVector3Array,profile:String="",radius_scale:float=1.,span:int=1)->Dictionary:
	var pts:PackedVector3Array=surface.a[Mesh.ARRAY_VERTEX]
	if material_role(surface)==12 and surface.get("original",{}).is_empty():
		var rigid_ids:=PackedInt32Array();var rigid_weights:=PackedFloat32Array()
		rigid_ids.resize(pts.size()*4);rigid_ids.fill(12);rigid_weights.resize(pts.size()*4)
		for i in pts.size():rigid_weights[i*4]=1.0
		return {"ids":rigid_ids,"weights":rigid_weights,"components":1,"surface_bound":true}
	var index:PackedInt32Array=surface.a[Mesh.ARRAY_INDEX] if surface.a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
	if index.is_empty():
		index.resize(pts.size());for i in range(pts.size()):index[i]=i
	# Weld only coincident positions on this surface; no links across empty space.
	var table:Dictionary={};var group:=PackedInt32Array();group.resize(pts.size());var pos:=PackedVector3Array();var links:Array=[]
	for i in range(pts.size()):
		var key:=Vector3i((pts[i]*100000.).round())
		if not table.has(key):table[key]=pos.size();pos.append(pts[i]);links.append({})
		group[i]=table[key]
	var n:int=pos.size();var parent:=PackedInt32Array();parent.resize(n)
	for i in range(n):parent[i]=i
	for t in range(0,index.size()-2,3):
		for k in range(3):
			var a:int=group[index[t+k]];var b:int=group[index[t+(k+1)%3]]
			if a==b:continue
			links[a][b]=true;links[b][a]=true
			var ra:int=root(parent,a);var rb:int=root(parent,b)
			if ra!=rb:parent[maxi(ra,rb)]=mini(ra,rb)
	var comps:Dictionary={};var ends:=PackedVector3Array()
	for i in range(21):ends.append(centers[N[i]] if N[i]>=0 else centers[i]+(centers[i]-centers[P[i]])*.35)
	for i in range(n):
		var c:int=root(parent,i);parent[i]=c
		if not comps.has(c):comps[c]=[]
		comps[c].append(i)
	var labels:=PackedInt32Array();labels.resize(n);labels.fill(-1);var cost:=PackedFloat64Array();cost.resize(n);cost.fill(INF);var heap:Array=[];var locked:=PackedByteArray();locked.resize(n)
	for component in comps.values():
		var box:=AABB(pos[component[0]],Vector3.ZERO)
		for i in component:box=box.expand(pos[i])
		# Long hair attached above the neck, or a face piece, stays with head.
		var rigid:int=-1
		if box.end.y>centers[12].y and box.position.y<centers[10].y and box.size.x<.40 and box.size.y>.55:rigid=12
		elif box.position.y>centers[11].y and box.size.y<.45:rigid=12
		elif box.position.y>centers[0].y-.12 and box.end.y<centers[10].y and box.position.x<centers[0].x and box.end.x>centers[0].x and box.size.y<.32:rigid=0
		var best_i:int=component[0];var best_part:int=0;var best_d:float=INF;var count:int=0
		for i in component:
			if rigid>=0:labels[i]=rigid;locked[i]=1;cost[i]=0.;continue
			var p:Vector3=pos[i];var d:float=INF;var part:int=0
			var core:bool=p.y>=centers[0].y-.015 and absf(p.x-centers[0].x)<absf(centers[14].x-centers[0].x)*(.99 if profile=="column" else .72)
			if core and (profile!="column" or absf(p.z-centers[0].z)<.24):
				for j in [0,7,8,9,10,11,12]:
					var dd:float=distance(p,centers[j],ends[j])
					if dd<d:d=dd;part=j
				labels[i]=part;cost[i]=0.;push(heap,[0.,i]);count+=1;continue
			for j in range(21):
				# No opposite-side limb seeds. No arm seed inside the central torso strip.
				if j in [1,2,3,14,15,16] and p.x<centers[0].x-.015:continue
				if j in [4,5,6,18,19,20] and p.x>centers[0].x+.015:continue
				if j in [1,2,3,4,5,6] and p.y>centers[0].y+.025:continue
				if profile=="column" and j in [1,2,3,4,5,6] and (absf(p.x-centers[j].x)>.09 or absf(p.z-centers[j].z)>.16):continue
				if j in [14,15,16,18,19,20] and p.y<centers[10].y and p.y>centers[0].y and absf(p.x-centers[0].x)<absf(centers[14].x-centers[0].x)*.72:continue
				var dd:float=distance(p,centers[j],ends[j])
				if dd<d:d=dd;part=j
			if d<best_d:best_d=d;best_i=i;best_part=part
			# Seeds only near the actual body; distant geometry inherits via triangles.
			var radius:float=.085 if part in [1,2,3,4,5,6,14,15,16,18,19,20] else (.25 if profile=="column" and part in [0,7,8,9,10,11,12] else .13)
			if d<=radius:labels[i]=part;cost[i]=d*1.7;push(heap,[cost[i],i]);count+=1
		if rigid<0 and count==0:labels[best_i]=best_part;cost[best_i]=best_d;push(heap,[best_d,best_i])
	while not heap.is_empty():
		var e:Array=pop(heap);var i:int=e[1]
		if e[0]>cost[i]+.000001:continue
		for j in links[i]:
			if locked[j]:continue
			var c:float=cost[i]+pos[i].distance_to(pos[j])
			if c<cost[j]-.000001:cost[j]=c;labels[j]=labels[i];push(heap,[c,j])
	# Distances from each anatomical region along real triangle edges. Unlike
	# fixed-pass smoothing this has the same physical transition width on dense
	# and sparse meshes. No diffusion across disconnected shells.
	var blend:Array=[]
	for i in range(n):blend.append({maxi(0,labels[i]):1.0})
	for part in range(21):
		var distances:=PackedFloat64Array();distances.resize(n);distances.fill(INF);heap.clear()
		var width:float=clampf(centers[part].distance_to(ends[part])*.38,.045,.13)*radius_scale
		for i in range(n):
			if locked[i] or labels[i]!=part:continue
			for j in links[i]:
				if labels[j]!=part and adjacent(part,labels[j],span) and not locked[j]:
					distances[i]=0.;push(heap,[0.,i]);break
		while not heap.is_empty():
			var e:Array=pop(heap);var i:int=e[1]
			if e[0]>distances[i]+.000001:continue
			for j in links[i]:
				if locked[j] or not adjacent(part,labels[j],span):continue
				var d:float=distances[i]+pos[i].distance_to(pos[j])
				if d<distances[j] and d<width:distances[j]=d;push(heap,[d,j])
		for i in range(n):
			if labels[i]==part or distances[i]>=width or locked[i]:continue
			var x:float=1.-distances[i]/width
			blend[i][part]=x*x*(3.-2.*x)
	var ids:=PackedInt32Array();var w:=PackedFloat32Array();ids.resize(pts.size()*4);w.resize(pts.size()*4)
	for i in range(pts.size()):
		var v:Dictionary=blend[group[i]];var keys:Array=v.keys();keys.sort_custom(func(a,b):return v[a]>v[b]);var sum:float=0.
		for k in range(mini(4,keys.size())):sum+=v[keys[k]]
		for k in range(4):ids[i*4+k]=keys[k] if k<keys.size() else keys[0];w[i*4+k]=v[keys[k]]/maxf(sum,.00001) if k<keys.size() else 0.
	return {"ids":ids,"weights":w,"components":comps.size(),"surface_bound":true}
