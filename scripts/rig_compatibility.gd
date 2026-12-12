extends RefCounted
## Conservative opt-in naming profiles. Never replace a working V3 mapping.
const CORE={"pelvis":0,"hips":0,"hip":0,"spine":7,"spineroot":7,"spine0":7,"spine00":7,"spine01":7,"spine1":8,"spine02":8,"spine2":9,"spine03":9,"spine3":10,"spine04":10,"waist":7,"lowerchest":8,"chest":10,"upperchest":10,"neck":11,"neck0":11,"neck01":11,"head":12}
const LIMBS={"thigh":1,"upperleg":1,"upleg":1,"hip":1,"calf":2,"shin":2,"lowerleg":2,"leg":2,"knee":2,"foot":3,"ankle":3,"clavicle":13,"collar":13,"shoulder":13,"upperarm":14,"arm":14,"forearm":15,"lowerarm":15,"elbow":15,"hand":16,"wrist":16}
const PREFIXES=["valvebipedbip01","valvebipedbip","ccbase","jbip","bip001","bip01","bip02","skel","def"]
static func role(name:String,aux:bool=false)->int:
	var c:=name.to_lower().get_slice(":",name.count(":")).replace("_","").replace("-","").replace(" ","").replace(".","")
	var recognized:=false
	for prefix in PREFIXES:
		if c.begins_with(prefix):c=c.trim_prefix(prefix);recognized=true;break
	if not recognized:return -1
	if c.begins_with("ik") or c.begins_with("ctrl") or c.begins_with("mch") or c.begins_with("org"):return -1
	if c.ends_with("end") or c.ends_with("nub"):return -1
	if c.begins_with("c") and CORE.has(c.substr(1)):c=c.substr(1)
	if CORE.has(c):return CORE[c]
	# Rigify numbering: spine, spine.001 ... spine.006.
	if c.begins_with("spine") and c.substr(5).is_valid_int():
		var n:int=int(c.substr(5))
		if n<=6:return [7,8,9,10,11,11,12][n]
	var side:int=-1
	for token in ["left","right","l","r"]:
		var s:int=0 if token in ["left","l"] else 1
		if c.begins_with(token):
			var rest:String=c.substr(token.length())
			if LIMBS.has(rest) or _aux_role(rest)>=0:side=s;c=rest;break
		if c.ends_with(token):
			var rest:String=c.left(-token.length())
			if LIMBS.has(rest) or _aux_role(rest)>=0:side=s;c=rest;break
	if side<0:return -1
	var i:int=int(LIMBS.get(c,-1))
	if i<0 and aux:i=_aux_role(c)
	if i<0:return -1
	return i+side*(3 if i<7 else 4)
static func _aux_role(c:String)->int:
	if c.begins_with("toe") or c.begins_with("ball"):return 3
	for finger in ["finger","thumb","index","middle","ring","pinky","little"]:
		if c.begins_with(finger):return 16
	for limb in LIMBS:
		if c.begins_with(limb) and ("twist" in c or "roll" in c):return LIMBS[limb]
	return -1
static func landmarks(hints:Dictionary)->Dictionary:
	var out:Dictionary={}
	for k in hints:
		var i:=role(str(k))
		if i>=0 and not out.has(i):out[i]=hints[k]
	return out
static func complete(n:Dictionary)->bool:
	for i in [0,1,2,3,4,5,6,12,14,15,16,18,19,20]:
		if not n.has(i):return false
	return true
static func fill_missing_core(named:Dictionary,b:Array)->void:
	# Only interpolate missing spine pivots on the new profile path.
	var chain:=[0,7,8,9,10,11,12]
	for at in range(1,chain.size()-1):
		var i:int=chain[at]
		if named.has(i):continue
		var lo:int=at-1;var hi:int=at+1
		while lo>0 and not named.has(chain[lo]):lo-=1
		while hi<chain.size()-1 and not named.has(chain[hi]):hi+=1
		var a:Vector3=named[chain[lo]];var z:Vector3=named[chain[hi]]
		var p:=a.lerp(z,float(at-lo)/float(hi-lo));b[i]=[p.x,p.y,p.z]
	for i in [13,17]:
		if named.has(i):continue
		var c:Vector3=Vector3(float(b[10][0]),float(b[10][1]),float(b[10][2]));var shoulder:Vector3=named[i+1]
		var p:=c.lerp(shoulder,.32);b[i]=[p.x,p.y,p.z]
